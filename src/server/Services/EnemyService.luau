--!strict
--[[
	EnemyService (server)
	Roblox path: ServerScriptService.Services.EnemyService (ModuleScript)
	File:        src/server/Services/EnemyService.luau

	Owns enemies: spawning, health, the AI loop, attacks on players, defeat, respawn
	(GDD §8, §14.4). Spawns one enemy for every part in Workspace.TestArena.EnemySpawns with an
	EnemyType attribute ("TrainingDummy" or "Grunt"). A marker may also have a ContextId
	attribute (the purple test dummy uses "OtherContext").

	  TrainingDummy (M3): never moves; resets ResetSeconds after its health reaches 0.
	  Grunt (M5): fights back. One central loop (EnemyConfig.AIUpdateRate times per second)
	              updates every grunt with ServerModules.EnemyBrain. The server owns its
	              physics (SetNetworkOwner(nil)), so no client can move or fling it.

	Health is server-owned. The model's attributes (Health, MaxHealth, AIState) are copies for
	clients to read. Models are built in code by ServerModules.EnemyFactory.

	P2-M2: every player who damages an enemy is remembered until it is defeated, healed or
	respawned. On defeat (exactly once per life) EnemyDefeated fires with that list, and
	ProgressionService gives each of them EXP once.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EnemyConfig = require(ReplicatedStorage.Shared.Config.EnemyConfig)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local InventoryRules = require(ReplicatedStorage.Shared.Inventory.InventoryRules)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local EnemyBrain = require(ServerScriptService.ServerModules.EnemyBrain)
local EnemyFactory = require(ServerScriptService.ServerModules.EnemyFactory)
local HitQuery = require(ServerScriptService.ServerModules.HitQuery)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)

type Combatant = CombatantRegistry.Combatant

-- Everything the service knows about one enemy.
type Enemy = {
	record: Combatant,
	view: EnemyFactory.View,
	config: any, -- this enemy's EnemyConfig entry
	baseColor: Color3,
	-- Only for enemies with AI (Grunt):
	brain: EnemyBrain.State?,
	humanoid: Humanoid?,
	root: BasePart?,
	spawnCFrame: CFrame?,
	aggressor: Player?, -- last player who hit it, until the next AI tick
	attackCFrame: CFrame?, -- where the current attack will land (fixed when the telegraph starts)
	telegraph: BasePart?, -- the red area on the ground during a telegraph
	-- Players who damaged it in this life (P2-M2: they share the EXP on defeat).
	contributors: { [Player]: boolean },
}

local SPAWN_WAIT_SECONDS = 10
local EYE_OFFSET = Vector3.new(0, 2, 0)
local DEFEATED_TRANSPARENCY = 0.7

local enemiesFolder: Folder
local combatFeedback: RemoteEvent
local enemies: { [Combatant]: Enemy } = {}
local aiEnemies: { Enemy } = {}
local aiTimer = 0

local enemyDefeated: Signal.Signal<Combatant, { Player }> = Signal.new()

local EnemyService = {}

-- Fires once per enemy life when it is defeated: (record, players who damaged it and are
-- still in the game).
EnemyService.EnemyDefeated = enemyDefeated

-- The player's context (GDD §14.5). Phase 1: "TestArena" unless the M7 test changes it.
local function playerContext(player: Player): string
	return PlayerCombatState.getContext(player, CombatConfig.DefaultContextId)
end

-- The player's character root, if they are still in the game and alive.
local function livingRoot(player: Player?): BasePart?
	if not player or player.Parent ~= Players then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function allCharacters(): { Instance }
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	return characters
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- True if no wall is between the enemy's eyes and the player.
local function canSee(enemyRoot: BasePart, playerRoot: BasePart): boolean
	local origin = enemyRoot.Position + EYE_OFFSET
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = allCharacters()
	table.insert(exclude, enemiesFolder)
	params.FilterDescendantsInstances = exclude
	return workspace:Raycast(origin, playerRoot.Position - origin, params) == nil
end

local function refreshDisplay(enemy: Enemy)
	local record = enemy.record
	local view = enemy.view
	record.Model:SetAttribute("Health", record.Health)
	view.Bar.Size = UDim2.fromScale(record.Health / record.MaxHealth, 1)
	view.HealthText.Text = string.format("%d / %d", record.Health, record.MaxHealth)

	local stateName = if enemy.brain then enemy.brain.Name else nil
	if stateName then
		record.Model:SetAttribute("AIState", stateName)
	end
	if view.StateText then
		view.StateText.Text = stateName or ""
	end

	local color = enemy.baseColor
	if not record.Alive then
		color = enemy.config.DefeatedColor
	elseif stateName == "Telegraph" then
		color = enemy.config.TelegraphColor
	end
	for _, part in view.Parts do
		if not part:GetAttribute("KeepColor") then
			part.Color = color
		end
	end
end

local function register(model: Model, enemyType: string, contextId: string, config: any): Combatant
	local record = CombatantRegistry.registerEnemy(model, enemyType, contextId, config.MaxHealth)
	return record
end

local function titleFor(record: Combatant, config: any): string
	if record.ContextId ~= CombatConfig.DefaultContextId then
		return "Other context  " .. record.Id
	end
	return config.DisplayName .. "  " .. record.Id
end

local function markerContext(marker: BasePart): string
	local value = marker:GetAttribute("ContextId")
	return if type(value) == "string" then value else CombatConfig.DefaultContextId
end

local function groundUnder(marker: BasePart): Vector3
	return marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)
end

local function spawnDummy(marker: BasePart)
	local config = EnemyConfig.TrainingDummy
	local model, body = EnemyFactory.buildDummy(groundUnder(marker), config.Color)
	local record = register(model, "TrainingDummy", markerContext(marker), config)
	local view = EnemyFactory.addHealthDisplay(model, body, titleFor(record, config), 4.5, false)
	local enemy: Enemy = {
		record = record,
		view = view,
		config = config,
		baseColor = config.Color,
		contributors = {},
	}
	enemies[record] = enemy
	refreshDisplay(enemy)
	model.Parent = enemiesFolder
end

local function spawnGrunt(marker: BasePart)
	local config = EnemyConfig.Grunt
	-- Face the middle of the arena when it spawns.
	local model, _, humanoid, root = EnemyFactory.buildGrunt(groundUnder(marker), Vector3.zero, config.Color)
	humanoid.WalkSpeed = config.WalkSpeed
	local record = register(model, "Grunt", markerContext(marker), config)
	local view =
		EnemyFactory.addHealthDisplay(model, root, titleFor(record, config), 5.5, EnemyConfig.ShowAIStateInStudio)
	view.Alert = EnemyFactory.addAlert(root, 8)

	local enemy: Enemy = {
		record = record,
		view = view,
		config = config,
		baseColor = config.Color,
		brain = EnemyBrain.newState(os.clock()),
		humanoid = humanoid,
		root = root,
		spawnCFrame = root.CFrame,
		contributors = {},
	}
	enemies[record] = enemy
	table.insert(aiEnemies, enemy)
	refreshDisplay(enemy)

	model.Parent = enemiesFolder
	-- The server simulates the grunt's physics; clients cannot move it (GDD §8, §21).
	root:SetNetworkOwner(nil)
end

-- ===== Grunt behaviour (called by the AI loop) =====

local function perceive(enemy: Enemy): EnemyBrain.Perception
	local root = enemy.root :: BasePart
	local brain = enemy.brain :: EnemyBrain.State
	local record = enemy.record
	local config = enemy.config

	local target = brain.Target :: Player?
	local targetRoot = if target and playerContext(target) == record.ContextId then livingRoot(target) else nil
	local targetDistance = if targetRoot then (targetRoot.Position - root.Position).Magnitude else math.huge

	-- Looking for a new target is only needed while idle.
	local nearest: Player? = nil
	if brain.Name == "Idle" then
		local nearestDistance = config.DetectRange
		for _, player in Players:GetPlayers() do
			local playerRoot = if playerContext(player) == record.ContextId then livingRoot(player) else nil
			if playerRoot then
				local distance = (playerRoot.Position - root.Position).Magnitude
				if distance <= nearestDistance and canSee(root, playerRoot) then
					nearest, nearestDistance = player, distance
				end
			end
		end
	end

	local aggressor = enemy.aggressor
	enemy.aggressor = nil
	if aggressor and not livingRoot(aggressor) then
		aggressor = nil
	end

	return {
		Alive = record.Alive,
		TargetValid = targetRoot ~= nil,
		TargetDistance = targetDistance,
		NearestTarget = nearest,
		Aggressor = aggressor,
		DistanceFromSpawn = flatDistance(root.Position, (enemy.spawnCFrame :: CFrame).Position),
	}
end

local function stopMoving(enemy: Enemy)
	local humanoid = enemy.humanoid :: Humanoid
	local root = enemy.root :: BasePart
	humanoid:MoveTo(root.Position)
end

-- Turns the enemy to look at a point (left/right only).
local function face(enemy: Enemy, point: Vector3)
	local root = enemy.root :: BasePart
	local from = root.Position
	local flat = Vector3.new(point.X, from.Y, point.Z)
	if (flat - from).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(from, flat)
	end
end

local function faceTarget(enemy: Enemy)
	local brain = enemy.brain :: EnemyBrain.State
	local targetRoot = livingRoot(brain.Target :: Player?)
	if targetRoot then
		face(enemy, targetRoot.Position)
	end
end

local function clearTelegraph(enemy: Enemy)
	if enemy.telegraph then
		enemy.telegraph:Destroy()
		enemy.telegraph = nil
	end
	enemy.attackCFrame = nil
end

-- Fixes where the attack will land and shows it as a red area on the ground.
local function startTelegraph(enemy: Enemy)
	local root = enemy.root :: BasePart
	local humanoid = enemy.humanoid :: Humanoid
	local config = enemy.config
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local attackCFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
		* CFrame.new(0, 0, -config.HitboxForwardOffset)
	enemy.attackCFrame = attackCFrame

	local groundY = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
	local area = Instance.new("Part")
	area.Name = "Telegraph"
	area.Anchored = true
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	area.CastShadow = false
	area.Material = Enum.Material.Neon
	area.Color = config.TelegraphAreaColor
	area.Transparency = 0.45
	area.Size = Vector3.new(config.HitboxSize.X, 0.2, config.HitboxSize.Z)
	local position = attackCFrame.Position
	area.CFrame = CFrame.new(position.X, groundY + 0.1, position.Z) * attackCFrame.Rotation
	area.Parent = enemy.record.Model
	enemy.telegraph = area
end

-- The hit: every player (same context) inside the area takes damage once,
-- unless they are dodging (invulnerable, M6).
local function performAttack(enemy: Enemy)
	local attackCFrame = enemy.attackCFrame
	if not attackCFrame then
		return
	end
	local config = enemy.config
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = allCharacters()
	local alreadyHit: { [Player]: boolean } = {}
	local now = os.clock()
	for _, part in workspace:GetPartBoundsInBox(attackCFrame, config.HitboxSize, params) do
		local character = part:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and not alreadyHit[player] and playerContext(player) == enemy.record.ContextId then
			alreadyHit[player] = true
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				if PlayerCombatState.isInvulnerable(player, now) then
					-- Dodged through the hit: no damage. Tell the player it worked.
					combatFeedback:FireClient(player, "Evaded", { EnemyId = enemy.record.Id })
				else
					-- Armor's Defense (P2-M4, set by InventoryService) takes some damage off.
					local defense = PlayerCombatState.getAttributePoints(player, "Defense")
					humanoid:TakeDamage(InventoryRules.damageTaken(config.Damage, defense))
				end
			end
		end
	end
end

local function setDefeatedLook(enemy: Enemy, defeated: boolean)
	for _, part in enemy.view.Parts do
		part.Transparency = if defeated then DEFEATED_TRANSPARENCY else 0
	end
	local root = enemy.root :: BasePart
	root.CanCollide = not defeated -- players can walk through a defeated enemy
end

local function respawn(enemy: Enemy)
	local record = enemy.record
	local root = enemy.root :: BasePart
	record.Health = record.MaxHealth
	record.Alive = true
	table.clear(enemy.contributors)
	record.Model:PivotTo(enemy.spawnCFrame :: CFrame)
	root.AssemblyLinearVelocity = Vector3.zero
	setDefeatedLook(enemy, false)
	print(`[VOIDRA][Enemy] {record.Id} respawned`)
end

local function onEvent(enemy: Enemy, event: string)
	local humanoid = enemy.humanoid :: Humanoid
	local alert = enemy.view.Alert

	if event == "Detect" then
		if alert then
			alert.Enabled = true
		end
		stopMoving(enemy)
		faceTarget(enemy)
	elseif event == "Lost" or event == "Chase" or event == "Return" then
		if alert then
			alert.Enabled = false
		end
		humanoid.AutoRotate = true
	elseif event == "Telegraph" then
		stopMoving(enemy)
		humanoid.AutoRotate = false
		faceTarget(enemy)
		startTelegraph(enemy)
	elseif event == "Attack" then
		performAttack(enemy)
		clearTelegraph(enemy)
		humanoid.AutoRotate = true
	elseif event == "Reset" then
		-- Back home: full health again, so earlier damage no longer counts for EXP.
		enemy.record.Health = enemy.record.MaxHealth
		table.clear(enemy.contributors)
		stopMoving(enemy)
	elseif event == "Defeated" then
		clearTelegraph(enemy)
		if alert then
			alert.Enabled = false
		end
		stopMoving(enemy)
		setDefeatedLook(enemy, true)
	elseif event == "Respawn" then
		respawn(enemy)
		humanoid.AutoRotate = true
	end
	refreshDisplay(enemy)
end

-- Continuous movement for the current state.
local function move(enemy: Enemy, now: number)
	local brain = enemy.brain :: EnemyBrain.State
	local humanoid = enemy.humanoid :: Humanoid
	if brain.Name == "Chase" then
		local targetRoot = livingRoot(brain.Target :: Player?)
		if targetRoot then
			humanoid.WalkSpeed = enemy.config.WalkSpeed
			humanoid:MoveTo(targetRoot.Position)
		end
	elseif brain.Name == "Return" then
		local home = enemy.spawnCFrame :: CFrame
		if now - brain.Since > enemy.config.ReturnTimeoutSeconds then
			-- Stuck on the way home: move it there so it cannot stay stuck forever.
			enemy.record.Model:PivotTo(home)
		else
			humanoid.WalkSpeed = enemy.config.ReturnWalkSpeed
			humanoid:MoveTo(home.Position)
		end
	end
end

local function updateAI(deltaTime: number)
	aiTimer += deltaTime
	if aiTimer < 1 / EnemyConfig.AIUpdateRate then
		return
	end
	aiTimer = 0
	local now = os.clock()
	for _, enemy in aiEnemies do
		local nextState, event = EnemyBrain.step(enemy.brain :: EnemyBrain.State, perceive(enemy), now, enemy.config)
		enemy.brain = nextState
		if event then
			onEvent(enemy, event)
		end
		move(enemy, now)
	end
end

-- ===== Service =====

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function EnemyService:Init()
	local runtime = workspace:FindFirstChild("Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = workspace
	end
	local folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = runtime
	enemiesFolder = folder
	HitQuery.setSearchFolders({ folder })
	combatFeedback = Remotes.get("CombatFeedback")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function EnemyService:Start()
	local arena = workspace:WaitForChild("TestArena", SPAWN_WAIT_SECONDS)
	local spawns = arena and arena:FindFirstChild("EnemySpawns")
	if not spawns then
		warn("[VOIDRA][Enemy] Workspace.TestArena.EnemySpawns not found; no enemies spawned")
		return
	end
	local counts = { TrainingDummy = 0, Grunt = 0 }
	for _, marker in spawns:GetChildren() do
		if marker:IsA("BasePart") then
			local enemyType = marker:GetAttribute("EnemyType")
			if enemyType == "TrainingDummy" then
				spawnDummy(marker)
				counts.TrainingDummy += 1
			elseif enemyType == "Grunt" then
				spawnGrunt(marker)
				counts.Grunt += 1
			end
		end
	end
	print(`[VOIDRA][Enemy] Spawned {counts.TrainingDummy} training dummies and {counts.Grunt} grunt(s)`)

	RunService.Heartbeat:Connect(updateAI)
end

-- Lowers a combatant's health. Returns the damage actually dealt (0 if it was already
-- defeated). Only server code calls this, with damage the server calculated.
function EnemyService:ApplyDamage(record: Combatant, amount: number, attacker: Player?): number
	local enemy = enemies[record]
	if not enemy or not record.Alive or amount ~= amount or amount <= 0 then
		return 0
	end
	local dealt = math.min(amount, record.Health)
	record.Health -= dealt
	enemy.aggressor = attacker
	if attacker and dealt > 0 then
		enemy.contributors[attacker] = true
	end

	if record.Health <= 0 then
		-- Defeated: runs exactly once, because Alive is now false and stops any later damage.
		record.Health = 0
		record.Alive = false
		local attackerName = if attacker then attacker.Name else "?"
		print(`[VOIDRA][Enemy] {record.Id} defeated by {attackerName}`)

		local players: { Player } = {}
		for player in enemy.contributors do
			if player.Parent == Players then
				table.insert(players, player)
			end
		end
		table.clear(enemy.contributors)
		enemyDefeated:Fire(record, players)

		if not enemy.brain then
			-- A training dummy resets by itself; grunts respawn through their AI (EnemyBrain).
			task.delay(enemy.config.ResetSeconds, function()
				if record.Model.Parent then
					record.Health = record.MaxHealth
					record.Alive = true
					table.clear(enemy.contributors)
					refreshDisplay(enemy)
				end
			end)
		end
	end
	refreshDisplay(enemy)
	return dealt
end

return EnemyService
