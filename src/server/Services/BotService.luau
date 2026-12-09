--!strict
--[[
	BotService (server)
	Roblox path: ServerScriptService.Services.BotService (ModuleScript)
	File:        src/server/Services/BotService.luau

	Bot companions (GDD §25, Phase 3c).

	P3c-M1 (spawn and follow):
	  - The player chooses 0-2 bots at the Gate (DungeonService, the "Bots" prompt). They come
	    only into a one-player run of a player with no party.
	  - When that player is inside the run (DungeonService.PlayerEnteredRun) the bots appear
	    next to them. They are server-owned models (graybox bodies from EnemyFactory) in
	    Workspace.Runtime.Bots, in the run's context (ContextId attribute), and the server
	    simulates their physics (SetNetworkOwner(nil)), so no client can move them.
	  - One loop updates every bot BotConfig.UpdateRate times per second; ServerModules.BotBrain
	    decides: stand, walk or run to its spot behind the player, jump when stuck, or appear
	    next to the player when far away or stuck for long.
	  - Bots never block players: bot bodies do not collide with player characters
	    (collision groups), and enemies see and charge through them (EnemyService:SeeThrough).
	  - When the player leaves the run (DungeonService.PlayerLeftRun, also when the run ends)
	    the bots are removed at once.

	P3c-M2 (combat):
	  - Every bot is an EnemyService ally: enemies notice, chase and hit it like a player. It has
	    its own health (BotConfig.Combat.MaxHealth, shown above it); at 0 it is down: it stops,
	    fades and enemies ignore it. Reviving bots comes in P3c-M3.
	  - Before following, a bot fights (BotBrain.chooseTarget / combatAction): it steps out of
	    a red area that has shown for ReactSeconds (with DodgeChance per telegraph), then hits
	    an enemy within AttackRange every AttackInterval, or goes to it. Only enemies within
	    EngageRange of the player that the player can see, and none while the player cannot be
	    followed, so bots never clear rooms ahead of the player or hit a boss alone.
	  - A hit deals DamageShare of the player's sword damage per second (BotBrain.hitDamage,
	    with the player's Attack and STR). It goes through EnemyService:ApplyDamage with the
	    player as the attacker, so it counts for the player's EXP; the enemy turns on the bot.
	  - Bots never get rewards (RewardService only rewards players in the run).
]]

local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local AttributeRules = require(ReplicatedStorage.Shared.Progression.AttributeRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local BotBrain = require(ServerScriptService.ServerModules.BotBrain)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local EnemyFactory = require(ServerScriptService.ServerModules.EnemyFactory)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local DungeonService = require(script.Parent.DungeonService)
local EnemyService = require(script.Parent.EnemyService)

type Combatant = CombatantRegistry.Combatant

type Bot = {
	Index: number, -- 1 or 2: its name, colour and side
	Name: string,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	View: EnemyFactory.View,
	Ally: EnemyService.Ally,
	Owner: Player,
	SessionId: string, -- the run's id, also its ContextId
	Brain: BotBrain.State,
	LastPosition: Vector3,
	LastAction: string?, -- a BotBrain.Action or BotBrain.CombatAction
	Removed: boolean,
	-- P3c-M2:
	Health: number,
	MaxHealth: number,
	Down: boolean,
	Target: Combatant?,
	NextAttackAt: number,
	DodgeKey: string?, -- the telegraph the bot last decided about
	WillDodge: boolean,
}

local BOT_GROUP = "VoidraBots"
local CHARACTER_GROUP = "VoidraCharacters"
-- A bot's root floats this high above the ground (EnemyFactory: hip height 2 + half root 1).
local ROOT_HEIGHT = 3
local GROUND_SEARCH = 20
local DOWN_TRANSPARENCY = 0.6
local SWING_SECONDS = 0.15
local BAR_COLOR = Color3.fromRGB(90, 210, 110)
local BAR_DOWN_COLOR = Color3.fromRGB(120, 120, 130)
local attributeConfig: AttributeRules.Config = ProgressionConfig.Attributes :: any

local botsFolder: Folder
local enemiesFolder: Instance?
local stateSync: RemoteEvent
local bots: { Bot } = {}
local bySession: { [string]: { Bot } } = {}
local updateTimer = 0

local BotService = {}

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatLook(root: BasePart): Vector3
	local look = flat(root.CFrame.LookVector)
	return if look.Magnitude < 0.01 then Vector3.new(0, 0, -1) else look.Unit
end

local function colorOf(index: number): Color3
	local rgb = BotConfig.Colors[index] or BotConfig.Colors[1]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- The owner's character root while the bots can follow them: in the game, alive, not downed
-- and still in this run.
local function ownerRoot(bot: Bot): BasePart?
	local owner = bot.Owner
	if owner.Parent ~= Players or PlayerCombatState.isDowned(owner) then
		return nil
	end
	if owner:GetAttribute("ContextId") ~= bot.SessionId then
		return nil
	end
	local character = owner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- The bot's own spot behind the player: bot 1 on the left, bot 2 on the right.
local function slotPosition(index: number, root: BasePart): Vector3
	local follow = BotConfig.Follow
	local side = if index % 2 == 1 then -1 else 1
	local look = flatLook(root)
	local right = look:Cross(Vector3.yAxis)
	return root.Position - look * follow.SlotBack + right * (side * follow.SlotSide)
end

-- Rays that only stop at walls and floors: characters, bots and enemies are ignored.
local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { botsFolder }
	if enemiesFolder then
		table.insert(exclude, enemiesFolder)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	return params
end

local function clearPath(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, rayParams()) == nil
end

-- Where a bot may appear next to the player: its spot if no wall is in the way, else where
-- the player stands (bots and players do not collide, so that is safe).
local function arrivalPoint(index: number, root: BasePart): Vector3
	local slot = slotPosition(index, root)
	return if clearPath(root.Position, slot) then slot else root.Position
end

local function teleport(bot: Bot, root: BasePart)
	local point = arrivalPoint(bot.Index, root)
	local look = flatLook(root)
	bot.Model:PivotTo(CFrame.lookAt(point, point + look))
	bot.Root.AssemblyLinearVelocity = Vector3.zero
	bot.Humanoid:MoveTo(point)
	bot.LastPosition = point
end

local function setGroup(instance: Instance, group: string)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = group
	end
end

local function refreshDisplay(bot: Bot)
	local view = bot.View
	local max = math.max(1, bot.MaxHealth)
	view.Bar.Size = UDim2.fromScale(math.clamp(bot.Health / max, 0, 1), 1)
	view.Bar.BackgroundColor3 = if bot.Down then BAR_DOWN_COLOR else BAR_COLOR
	view.HealthText.Text = if bot.Down then "Down" else string.format("%d / %d", bot.Health, bot.MaxHealth)
end

-- One bot hit: DamageShare of the player's sword damage per second (GDD §25).
local function hitDamage(owner: Player): number
	local attack = PlayerCombatState.getAttributePoints(owner, "Attack")
	local str = PlayerCombatState.getAttributePoints(owner, "STR")
	local basic = CombatConfig.BasicAttack
	local combo: { number } = {}
	for index, base in basic.Damage do
		combo[index] = AttributeRules.swordDamage(base + attack, str, attributeConfig)
	end
	local combat = BotConfig.Combat
	return BotBrain.hitDamage(combo, basic.Combo.HitInterval, combat.DamageShare, combat.AttackInterval)
end

local function notifyOwner(bot: Bot, reason: string)
	if bot.Owner.Parent == Players then
		stateSync:FireClient(bot.Owner, "DungeonNotice", { Reason = reason, Name = bot.Name, Power = 0, Required = 0 })
	end
end

-- Health 0: the bot stops and fades, and enemies ignore it (revives come in P3c-M3).
local function knockDown(bot: Bot)
	bot.Down = true
	bot.Target = nil
	bot.Humanoid:MoveTo(bot.Root.Position)
	bot.LastAction = "Stand"
	for _, part in bot.View.Parts do
		part.Transparency = DOWN_TRANSPARENCY
	end
	refreshDisplay(bot)
	print(`[VOIDRA][Bot] {bot.Name} is down in {bot.SessionId}`)
	notifyOwner(bot, "BotDown")
end

-- An enemy hit the bot (EnemyService, through the bot's Ally). Damage the server worked out.
local function takeHit(bot: Bot, damage: number)
	if bot.Down or bot.Removed or damage ~= damage or damage <= 0 then
		return
	end
	bot.Health = math.max(0, bot.Health - math.floor(damage + 0.5))
	refreshDisplay(bot)
	if bot.Health <= 0 then
		knockDown(bot)
	end
end

local function buildBot(index: number, owner: Player, sessionId: string, root: BasePart): Bot
	local name = BotConfig.Names[index] or `Bot {index}`
	local point = arrivalPoint(index, root)
	local below = workspace:Raycast(point, Vector3.new(0, -GROUND_SEARCH, 0), rayParams())
	local ground = if below then below.Position else point - Vector3.new(0, ROOT_HEIGHT, 0)
	local look = flatLook(root)

	local model, _, humanoid, botRoot =
		EnemyFactory.buildGrunt(ground, ground + look * 10, colorOf(index), 1, `Bot_{name}`)
	humanoid.WalkSpeed = BotConfig.Follow.WalkSpeed
	model:SetAttribute("IsBot", true)
	model:SetAttribute("BotOwner", owner.UserId)
	model:SetAttribute("ContextId", sessionId)
	local view = EnemyFactory.addHealthDisplay(model, botRoot, `{name} · Bot`, 5.5, false)
	for _, descendant in model:GetDescendants() do
		setGroup(descendant, BOT_GROUP)
	end
	model.Parent = botsFolder
	-- The server simulates the bot; no client can move or fling it.
	botRoot:SetNetworkOwner(nil)

	local maxHealth = BotConfig.Combat.MaxHealth
	local bot: Bot
	local ally: EnemyService.Ally = {
		Name = name,
		ContextId = sessionId,
		Root = botRoot,
		CanBeTargeted = function(): boolean
			return not bot.Down and not bot.Removed
		end,
		TakeHit = function(damage: number, _enemy: Combatant)
			takeHit(bot, damage)
		end,
	}
	bot = {
		Index = index,
		Name = name,
		Model = model,
		Humanoid = humanoid,
		Root = botRoot,
		View = view,
		Ally = ally,
		Owner = owner,
		SessionId = sessionId,
		Brain = BotBrain.newState(os.clock()),
		LastPosition = botRoot.Position,
		LastAction = nil,
		Removed = false,
		Health = maxHealth,
		MaxHealth = maxHealth,
		Down = false,
		Target = nil,
		NextAttackAt = 0,
		DodgeKey = nil,
		WillDodge = false,
	}
	refreshDisplay(bot)
	EnemyService:AddAlly(ally)
	return bot
end

local function removeBot(bot: Bot)
	if bot.Removed then
		return
	end
	bot.Removed = true
	EnemyService:RemoveAlly(bot.Ally)
	local index = table.find(bots, bot)
	if index then
		table.remove(bots, index)
	end
	local group = bySession[bot.SessionId]
	if group then
		local at = table.find(group, bot)
		if at then
			table.remove(group, at)
		end
		if #group == 0 then
			bySession[bot.SessionId] = nil
		end
	end
	bot.Model:Destroy()
end

local function removeSession(sessionId: string)
	local group = bySession[sessionId]
	if not group then
		return
	end
	local count = #group
	for _, bot in table.clone(group) do
		removeBot(bot)
	end
	print(`[VOIDRA][Bot] Removed {count} bot(s) from {sessionId}`)
end

-- A player is inside a run: bring their bots in next to them (once per run).
local function onPlayerEnteredRun(player: Player, sessionId: string)
	local run = DungeonService:GetRun(player)
	if not run or run.Id ~= sessionId or run.Bots <= 0 or bySession[sessionId] then
		return
	end
	local count = math.clamp(run.Bots, 0, BotConfig.MaxBots)
	local group: { Bot } = {}
	for index = 1, count do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			break
		end
		local built, result = pcall(buildBot, index, player, sessionId, root)
		if built then
			local bot = result :: Bot
			table.insert(group, bot)
			table.insert(bots, bot)
		else
			warn(`[VOIDRA][Bot] Could not build bot {index} for {sessionId}: {result}`)
		end
	end
	if #group > 0 then
		bySession[sessionId] = group
	end
	print(`[VOIDRA][Bot] {player.Name} brought {#group} bot(s) into {sessionId}`)
end

local function onPlayerLeftRun(player: Player, sessionId: string)
	local group = bySession[sessionId]
	if group and group[1] and group[1].Owner == player then
		removeSession(sessionId)
	end
end

local function stop(bot: Bot)
	if bot.LastAction ~= "Stand" and bot.LastAction ~= "Hold" and bot.LastAction ~= "Attack" then
		bot.Humanoid:MoveTo(bot.Root.Position)
	end
end

-- Turns the bot to look at a point (left/right only).
local function face(bot: Bot, point: Vector3)
	local from = bot.Root.Position
	local target = Vector3.new(point.X, from.Y, point.Z)
	if (target - from).Magnitude > 0.1 then
		bot.Root.CFrame = CFrame.lookAt(from, target)
	end
end

-- A short flash in front of the bot, so players can see it hit (bots have no animations).
local function showSwing(bot: Bot, toward: Vector3)
	local origin = bot.Root.Position
	local direction = flat(toward - origin)
	direction = if direction.Magnitude < 0.01 then flatLook(bot.Root) else direction.Unit
	local swing = Instance.new("Part")
	swing.Name = "BotSwing"
	swing.Anchored = true
	swing.CanCollide = false
	swing.CanQuery = false
	swing.CanTouch = false
	swing.CastShadow = false
	swing.Material = Enum.Material.Neon
	swing.Color = colorOf(bot.Index)
	swing.Transparency = 0.3
	swing.Size = Vector3.new(3.5, 0.3, 2)
	swing.CFrame = CFrame.lookAt(origin + direction * 2.5, origin + direction * 5)
	swing.Parent = botsFolder
	Debris:AddItem(swing, SWING_SECONDS)
end

-- Fighting (P3c-M2). Returns true if the bot did something, false to follow the player.
local function fight(bot: Bot, root: BasePart?, now: number): boolean
	local combat = BotConfig.Combat
	local position = bot.Root.Position

	-- 1. Is it standing in a red area? Decide once per telegraph whether it steps out.
	local escape, key = EnemyService:DangerAt(bot.SessionId, position, combat.ReactSeconds, combat.DodgeMargin)
	if key and key ~= bot.DodgeKey then
		bot.DodgeKey = key
		bot.WillDodge = math.random() < combat.DodgeChance
	end
	local dodging = escape ~= nil and bot.WillDodge

	-- 2. Which enemy to fight: near the player and visible to them.
	local candidates: { BotBrain.Candidate } = {}
	local found: { [Combatant]: EnemyService.FighterInfo } = {}
	local edgeDistance: { [Combatant]: number } = {}
	if root then
		for _, info in EnemyService:GetFighters(bot.SessionId) do
			local toOwner = (info.Position - root.Position).Magnitude
			if toOwner <= combat.EngageRange and clearPath(root.Position, info.Position) then
				local edge = math.max(0, flat(info.Position - position).Magnitude - info.Radius)
				found[info.Record] = info
				edgeDistance[info.Record] = edge
				table.insert(candidates, {
					Id = info.Record,
					DistanceToBot = edge,
					DistanceToOwner = toOwner,
					AttackingOwner = info.Target == bot.Owner,
				})
			end
		end
	end
	local chosen = BotBrain.chooseTarget(candidates, bot.Target, root ~= nil, combat)
	local target: Combatant? = if chosen then chosen :: Combatant else nil
	bot.Target = target
	local info = if target then found[target] else nil

	local action = BotBrain.combatAction({
		Dodge = dodging,
		HasTarget = info ~= nil,
		TargetDistance = if target then edgeDistance[target] or math.huge else math.huge,
		ReadyToAttack = now >= bot.NextAttackAt,
	}, combat)
	if not action then
		return false
	end

	local humanoid = bot.Humanoid
	local follow = BotConfig.Follow
	if action == "Dodge" and escape then
		humanoid.WalkSpeed = follow.RunSpeed
		humanoid:MoveTo(escape)
	elseif action == "Approach" and info then
		local far = (edgeDistance[info.Record] or 0) > follow.CatchUpDistance
		humanoid.WalkSpeed = if far then follow.RunSpeed else follow.WalkSpeed
		humanoid:MoveTo(info.Position)
	elseif action == "Hold" and info then
		stop(bot)
		face(bot, info.Position)
	elseif action == "Attack" and info and root then
		stop(bot)
		face(bot, info.Position)
		bot.NextAttackAt = now + combat.AttackInterval
		-- root is set: the player is in the run and can fight, so a boss may be hit (GDD §25).
		EnemyService:ApplyDamage(info.Record, hitDamage(bot.Owner), bot.Owner, bot.Ally)
		showSwing(bot, info.Position)
	end
	bot.LastAction = action
	return true
end

local function act(bot: Bot, action: BotBrain.Action, root: BasePart?)
	local humanoid = bot.Humanoid
	if action == "Stand" then
		if bot.LastAction ~= "Stand" then
			humanoid:MoveTo(bot.Root.Position)
		end
	elseif action == "Teleport" then
		if root then
			teleport(bot, root)
		end
	elseif root then
		local follow = BotConfig.Follow
		humanoid.WalkSpeed = if action == "Run" then follow.RunSpeed else follow.WalkSpeed
		humanoid:MoveTo(slotPosition(bot.Index, root))
		if action == "Jump" then
			humanoid.Jump = true
		end
	end
	bot.LastAction = action
end

local function updateBot(bot: Bot, now: number)
	if not bot.Root.Parent then
		-- Destroyed under the bot (for example fallen out of the world).
		warn(`[VOIDRA][Bot] {bot.Name} in {bot.SessionId} was lost`)
		removeBot(bot)
		return
	end
	if bot.Down then
		return
	end
	local root = ownerRoot(bot)
	local position = bot.Root.Position
	local moved = flat(position - bot.LastPosition).Magnitude
	bot.LastPosition = position
	local toOwner = if root then (root.Position - position).Magnitude else math.huge

	-- Far from the player (a fall, a sealed door): back next to them before anything else.
	if root and toOwner > BotConfig.Follow.TeleportDistance then
		teleport(bot, root)
		bot.Brain = BotBrain.newState(now)
		bot.LastAction = "Teleport"
		return
	end
	if fight(bot, root, now) then
		-- Following starts afresh after fighting (no stale "stuck" time).
		bot.Brain = BotBrain.newState(now)
		return
	end

	local facts: BotBrain.Facts = {
		OwnerAvailable = root ~= nil,
		DistanceToOwner = toOwner,
		DistanceToSlot = if root then flat(slotPosition(bot.Index, root) - position).Magnitude else 0,
		Moved = moved,
	}
	local nextState, action = BotBrain.step(bot.Brain, facts, now, BotConfig.Follow)
	bot.Brain = nextState
	act(bot, action, root)
end

local function update(deltaTime: number)
	updateTimer += deltaTime
	if updateTimer < 1 / BotConfig.UpdateRate then
		return
	end
	updateTimer = 0
	-- A run that ended without telling us (should not happen): its bots go too.
	for sessionId, group in bySession do
		local owner = group[1] and group[1].Owner
		local run = owner and DungeonService:GetRun(owner)
		if not run or run.Id ~= sessionId then
			removeSession(sessionId)
		end
	end
	local now = os.clock()
	for _, bot in table.clone(bots) do
		if not bot.Removed then
			updateBot(bot, now)
		end
	end
end

-- Bot bodies do not collide with player characters, so a bot never blocks a doorway.
local function setUpCollisionGroups()
	local ok, problem = pcall(function()
		for _, name in { BOT_GROUP, CHARACTER_GROUP } do
			if not PhysicsService:IsCollisionGroupRegistered(name) then
				PhysicsService:RegisterCollisionGroup(name)
			end
		end
		PhysicsService:CollisionGroupSetCollidable(BOT_GROUP, CHARACTER_GROUP, false)
	end)
	if not ok then
		warn(`[VOIDRA][Bot] Collision groups not set up; bots may bump into players: {problem}`)
	end
end

local function onCharacterAdded(character: Model)
	for _, descendant in character:GetDescendants() do
		setGroup(descendant, CHARACTER_GROUP)
	end
	character.DescendantAdded:Connect(function(descendant: Instance)
		setGroup(descendant, CHARACTER_GROUP)
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function BotService:Init()
	local runtime = workspace:FindFirstChild("Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = workspace
	end
	local folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = runtime
	botsFolder = folder
	-- EnemyService (listed above) has created it in its own Init.
	enemiesFolder = runtime:FindFirstChild("Enemies")
	stateSync = Remotes.get("PlayerStateSync")
	EnemyService:SeeThrough(folder)
	setUpCollisionGroups()
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function BotService:Start()
	DungeonService.PlayerEnteredRun:Connect(onPlayerEnteredRun)
	DungeonService.PlayerLeftRun:Connect(onPlayerLeftRun)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	RunService.Heartbeat:Connect(update)
end

-- How many bots are in run `sessionId` (0 if none).
function BotService:CountBots(sessionId: string): number
	local group = bySession[sessionId]
	return if group then #group else 0
end

return BotService
