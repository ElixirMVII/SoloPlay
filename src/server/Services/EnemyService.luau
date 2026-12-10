--!strict
--[[
	EnemyService (server)
	Roblox path: ServerScriptService.Services.EnemyService (ModuleScript)
	File:        src/server/Services/EnemyService.luau

	Owns enemies: spawning, health, the AI loop, attacks on players, defeat, respawn
	(GDD §8, §14.4). Spawns one enemy for every part in Workspace.TestArena.EnemySpawns with an
	EnemyType attribute ("TrainingDummy", or since P4-M6 any fighter that is not a boss, like
	"Grunt"). A marker may also have a ContextId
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

	P3a-M1: DungeonService spawns enemies inside a run with SpawnEnemy (in the run's context,
	never respawning) and removes them all with DespawnContext when the run ends. A defeated
	enemy that does not respawn is removed after EnemyConfig.DefeatedDespawnSeconds.

	P3a-M3: enemies with an Attacks list (the HollowWarden boss) pick one attack per telegraph
	(ServerModules.EnemyAttacks): a box in front, a circle around it, or a line it charges
	along. Each has its own telegraph and recovery time. EnemyEngaged fires when an enemy
	notices a player (DungeonService seals the boss arena then).

	P3c-M2: allies (bot companions, BotService) are fighters on the players' side. Enemies
	notice, chase and hit them like players (AddAlly / RemoveAlly; a target is a Player or an
	Ally). An ally's hits go through ApplyDamage with its player as the attacker (EXP) and the
	ally as the one the enemy turns on. GetFighters lists the living enemies of a run for the
	bots, and DangerAt tells a bot how to step out of a red area.

	P4-M1: enemies also spawn at the markers in Workspace.Overworld.EnemySpawns (the
	Outskirts). A marker's FacingDegrees attribute turns the enemy as it spawns (0 = facing -Z,
	90 = facing -X, like a Gate); without it the enemy faces the middle of the test arena.
	A player in a safe zone (WorldService, the Hunter Hub) is never noticed, chased or hit.

	P4-M4: PlayerEvaded(player, enemy) fires when an enemy hit lands on a player during their
	dodge (and does no damage). CombatService gives the Echo Core's mana then.

	P5-M5: a dungeon enemy's strength may also make it walk faster (a special rule's Speed),
	never faster than its MaxWalkSpeed (DungeonRules.ruleWalkSpeed).
	P4-M6: any fighter in EnemyConfig (not a boss) can stand on an EnemySpawns marker. Two new
	Outskirts enemies use the Attacks list: the Rift Spitter shoots from a distance (a Shot:
	the red strip stops at the first wall, and it only shoots when it can see the target) and
	steps back after attacking a player who is too close (RetreatRange); the Rift Hound runs
	fast and charges (Dash).

	P6-M6: the C Rank enemies (GDD §17.9). The Shield Brute has a Guard (ServerModules.GuardRules):
	its shield blocks basic sword hits from the front. ApplyDamage takes an optional HitInfo
	(the kind of hit, where it came from, whether it was a Riposte hit); a blocked hit does no
	damage and the attacker gets CombatFeedback "Guard" { Result = "Blocked" }. A Riposte hit
	from the front breaks the guard for Guard.BreakSeconds ({ Result = "Broken" }; the shield
	fades until the guard is back). Skills and Core effects send no HitInfo and are never
	blocked. The Rift Caster's Rift Circle is a Circle with AtTarget: the red circle is placed
	on the ground under its target when the telegraph starts and stays there.

	P6-M8: a boss with Phase2 (the Rift Tyrant; rules in ServerModules.BossPhases) enters its
	second phase once, when a hit leaves it at or below Phase2.HealthFraction of its max
	health: it walks faster (never above the dungeon cap), rests less after each attack, can
	also use Phase2.Attacks, and turns Phase2Color. Its model's BossPhase attribute (1, then
	2) lets the client show the phase; the server never reads it back.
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
local DungeonRules = require(ReplicatedStorage.Shared.Dungeon.DungeonRules)
local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local EnemyBrain = require(ServerScriptService.ServerModules.EnemyBrain)
local EnemyAttacks = require(ServerScriptService.ServerModules.EnemyAttacks)
local EnemyFactory = require(ServerScriptService.ServerModules.EnemyFactory)
local BossPhases = require(ServerScriptService.ServerModules.BossPhases)
local GuardRules = require(ServerScriptService.ServerModules.GuardRules)
local HitQuery = require(ServerScriptService.ServerModules.HitQuery)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local WorldService = require(script.Parent.WorldService)

type Combatant = CombatantRegistry.Combatant

-- A fighter on the players' side that is not a player (P3c-M2: a bot companion).
export type Ally = {
	Name: string,
	ContextId: string,
	Root: BasePart,
	CanBeTargeted: () -> boolean, -- false while down or removed
	TakeHit: (damage: number, enemy: Combatant) -> (),
}

-- P6-M6: what kind of hit this is, for enemies with a Guard (the Shield Brute). Callers that
-- send none are never blocked (skills, Core effects).
export type HitInfo = {
	Kind: GuardRules.HitKind,
	From: Vector3, -- where the hit came from (the attacker's position)
	BreaksGuard: boolean?, -- a Riposte hit (P6-M3)
}

-- A living enemy that moves and fights, for bot companions (P3c-M2).
export type FighterInfo = {
	Record: Combatant,
	Position: Vector3,
	Radius: number, -- about half its width (studs)
	IsBoss: boolean,
	Target: any, -- the player or ally it is fighting, or nil
}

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
	aggressor: any, -- last player or ally (P3c-M2) who hit it, until the next AI tick
	attackCFrame: CFrame?, -- where the current attack will land (fixed when the telegraph starts)
	telegraph: BasePart?, -- the red area on the ground during a telegraph
	telegraphAt: number?, -- os.clock() when the current telegraph started (P3c-M2)
	-- Players who damaged it in this life (P2-M2: they share the EXP on defeat).
	contributors: { [Player]: boolean },
	respawns: boolean, -- false for dungeon enemies (P3a-M1): removed after defeat instead
	removed: boolean, -- true once despawned; nothing may touch it after that
	-- Enemies with several attacks (P3a-M3):
	attack: EnemyAttacks.Attack?, -- the attack being telegraphed
	lastAttack: string?, -- the one used before (not repeated when another fits)
	attackDistance: number?, -- how far the target was when the telegraph started
	attackLength: number?, -- P4-M6: the strip's real length (a Shot stops at a wall)
	retreating: boolean?, -- P4-M6: stepping back from its target (RetreatRange)
	damageScale: number, -- P3b-M4: dungeon enemies hit harder with more players (1 otherwise)
	walkSpeed: number, -- P5-M5: config.WalkSpeed, faster under a special rule
	shield: BasePart?, -- P6-M6: the Shield Brute's shield (enemies with a Guard)
	guardBrokenUntil: number?, -- P6-M6: os.clock() when a broken guard comes back
	phase: number, -- P6-M8: 1, or 2 once a boss with Phase2 drops to half health
	maxWalkSpeed: number, -- P6-M8: phase 2 never walks faster than this (dungeon cap)
}

-- Health and damage multipliers for a dungeon enemy (P3b-M4, DungeonRules.enemyScale).
-- P5-M5: Speed multiplies its walk speed (a special rule), up to MaxWalkSpeed.
export type EnemyScale = {
	Health: number,
	Damage: number,
	Speed: number?,
	MaxWalkSpeed: number?,
}

local SPAWN_WAIT_SECONDS = 10
-- Workspace children whose EnemySpawns folder is read at startup (P4-M1: the overworld too).
local SPAWN_PLACES = { "TestArena", "Overworld" }
-- Boss hit areas reach this high above the ground (studs).
local ATTACK_HEIGHT = 8
-- A charging enemy stops this far before a wall (studs).
local DASH_WALL_MARGIN = 3
local EYE_OFFSET = Vector3.new(0, 2, 0)
local DEFEATED_TRANSPARENCY = 0.7
-- P4-M6: a shot's red strip is never shorter than this (studs), even with a wall in front.
local MIN_SHOT_LENGTH = 2
-- P4-M6: the bolt that flashes along a shot when it hits: thickness (studs) and how long.
local SHOT_THICKNESS = 0.8
local SHOT_SHOW_SECONDS = 0.15
-- P4-M6: how far ahead a retreating enemy walks each AI tick (studs).
local RETREAT_STEP = 8
-- P6-M6: how far down the ground under a target is looked for (an AtTarget circle), and how
-- far below the target's root it is assumed to be when nothing is found (studs).
local GROUND_SEARCH_DEPTH = 30
local GROUND_FALLBACK_DROP = 3

local enemiesFolder: Folder
local combatFeedback: RemoteEvent
local enemies: { [Combatant]: Enemy } = {}
local aiEnemies: { Enemy } = {}
local aiTimer = 0

local enemyDefeated: Signal.Signal<Combatant, { Player }> = Signal.new()
local enemyEngaged: Signal.Signal<Combatant, Player?> = Signal.new()
local playerEvaded: Signal.Signal<Player, Combatant> = Signal.new()
-- P3b-M3: asked before a hit that would bring a player to 0 HP. Returns true if it handled
-- the hit (ReviveService downs the player); the hit then does no damage.
local lethalHitHandler: ((Player, Humanoid) -> boolean)? = nil
-- Folders that enemies see and charge through (P3c-M1: bot companions, BotService).
local seeThrough: { Instance } = {}
-- Fighters on the players' side that are not players (P3c-M2).
local allies: { [Ally]: boolean } = {}
-- Bots are about as wide as a player's root; this much is added to their point when
-- checking whether a hit area reaches them (studs).
local ALLY_SLACK = 1
local ENGAGED_STATES = { Detect = true, Chase = true, Telegraph = true, Recover = true }

local EnemyService = {}

-- Fires once per enemy life when it is defeated: (record, players who damaged it and are
-- still in the game).
EnemyService.EnemyDefeated = enemyDefeated

-- Fires when an enemy notices a player and starts to fight (P3a-M3): (record, player).
EnemyService.EnemyEngaged = enemyEngaged

-- Fires when an enemy hit lands during a player's dodge and does no damage (P4-M4):
-- (player, enemy record). Handlers run inside the enemy's attack: keep them short.
EnemyService.PlayerEvaded = playerEvaded

-- The player's context (GDD §14.5). Phase 1: "TestArena" unless the M7 test changes it.
local function playerContext(player: Player): string
	return PlayerCombatState.getContext(player, CombatConfig.DefaultContextId)
end

-- The player's character root, if they are still in the game, alive, not downed (P3b-M3:
-- enemies ignore downed players) and not in a safe zone (P4-M1).
local function livingRoot(player: Player?): BasePart?
	if not player or player.Parent ~= Players or PlayerCombatState.isDowned(player) then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		if WorldService:IsSafePosition(root.Position) then
			return nil
		end
		return root
	end
	return nil
end

-- P3c-M2: a target is a Player or an Ally.
local function isPlayer(target: any): boolean
	return typeof(target) == "Instance"
end

-- The target's root while it can be fought, or nil.
local function targetRoot(target: any): BasePart?
	if target == nil then
		return nil
	end
	if isPlayer(target) then
		return livingRoot(target :: Player)
	end
	local ally = target :: Ally
	if allies[ally] and ally.CanBeTargeted() and ally.Root.Parent then
		return ally.Root
	end
	return nil
end

local function targetContext(target: any): string?
	if target == nil then
		return nil
	end
	if isPlayer(target) then
		return playerContext(target :: Player)
	end
	return (target :: Ally).ContextId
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

-- What enemy rays ignore: characters, enemies and the see-through folders.
local function rayIgnoreList(): { Instance }
	local exclude = allCharacters()
	table.insert(exclude, enemiesFolder)
	for _, folder in seeThrough do
		table.insert(exclude, folder)
	end
	return exclude
end

-- True if no wall is between the enemy's eyes and the player.
local function canSee(enemyRoot: BasePart, playerRoot: BasePart): boolean
	local origin = enemyRoot.Position + EYE_OFFSET
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = rayIgnoreList()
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

local function register(model: Model, enemyType: string, contextId: string, maxHealth: number): Combatant
	local record = CombatantRegistry.registerEnemy(model, enemyType, contextId, maxHealth)
	return record
end

-- A multiplier from a scale, or 1 if it is missing or not a sensible number.
local function multiplier(value: number?): number
	return if type(value) == "number" and value > 0 and value < math.huge then value else 1
end

-- The name shown above the enemy. The M7 test dummy (a marker with its own ContextId) is
-- labelled "Other context" so testers can tell it apart.
local function titleFor(record: Combatant, config: any, otherContextLabel: boolean): string
	if otherContextLabel then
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

-- The point an enemy spawned at `marker` looks towards: FacingDegrees turns it (0 = facing -Z,
-- 90 = facing -X). Without the attribute it faces the middle of the test arena (Phase 1).
local function facingPoint(marker: BasePart): Vector3
	local degrees = marker:GetAttribute("FacingDegrees")
	if type(degrees) ~= "number" or degrees ~= degrees or math.abs(degrees) == math.huge then
		return Vector3.zero
	end
	local radians = math.rad(degrees)
	return groundUnder(marker) + Vector3.new(-math.sin(radians), 0, -math.cos(radians)) * 10
end

local function spawnDummy(groundPosition: Vector3, contextId: string, otherContextLabel: boolean): Combatant
	local config = EnemyConfig.TrainingDummy
	local model, body = EnemyFactory.buildDummy(groundPosition, config.Color)
	local record = register(model, "TrainingDummy", contextId, config.MaxHealth)
	local view = EnemyFactory.addHealthDisplay(model, body, titleFor(record, config, otherContextLabel), 4.5, false)
	local enemy: Enemy = {
		record = record,
		view = view,
		config = config,
		baseColor = config.Color,
		contributors = {},
		respawns = true, -- dummies always reset
		removed = false,
		damageScale = 1,
		walkSpeed = 0, -- dummies never move
		phase = 1,
		maxWalkSpeed = 0,
	}
	enemies[record] = enemy
	refreshDisplay(enemy)
	model.Parent = enemiesFolder
	return record
end

-- An enemy that moves and fights with EnemyBrain: any EnemyConfig entry with a WalkSpeed
-- ("Grunt", "HollowWarden" since P3a-M3, "RiftSpitter" and "RiftHound" since P4-M6,
-- "ShieldBrute" and "RiftCaster" since P6-M6).
local function spawnFighter(
	enemyType: string,
	groundPosition: Vector3,
	facing: Vector3,
	contextId: string,
	respawns: boolean,
	otherContextLabel: boolean,
	strength: EnemyScale?
): Combatant
	local config = (EnemyConfig :: any)[enemyType]
	local scale = config.Scale or 1
	local maxHealth = math.max(1, math.floor(config.MaxHealth * multiplier(strength and strength.Health) + 0.5))
	local model, _, humanoid, root = EnemyFactory.buildGrunt(groundPosition, facing, config.Color, scale, enemyType)
	-- P6-M6: the Shield Brute's shield, before the health display so it fades with the body.
	local shield = if config.Guard then EnemyFactory.addShield(model, root, scale, config.ShieldColor) else nil
	local walkSpeed = config.WalkSpeed
	if strength and strength.Speed then
		walkSpeed = DungeonRules.ruleWalkSpeed(walkSpeed, strength.Speed, strength.MaxWalkSpeed or walkSpeed)
	end
	humanoid.WalkSpeed = walkSpeed
	local record = register(model, enemyType, contextId, maxHealth)
	local title = titleFor(record, config, otherContextLabel)
	local view = EnemyFactory.addHealthDisplay(model, root, title, 5.5 * scale, EnemyConfig.ShowAIStateInStudio)
	view.Alert = EnemyFactory.addAlert(root, 8 * scale)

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
		respawns = respawns,
		removed = false,
		damageScale = multiplier(strength and strength.Damage),
		walkSpeed = walkSpeed,
		shield = shield,
		phase = 1,
		maxWalkSpeed = if strength and strength.MaxWalkSpeed
			then strength.MaxWalkSpeed
			else DungeonConfig.MaxEnemyWalkSpeed,
	}
	enemies[record] = enemy
	table.insert(aiEnemies, enemy)
	if config.Phase2 then
		-- P6-M8: for the client's boss bar only.
		model:SetAttribute("BossPhase", 1)
	end
	refreshDisplay(enemy)

	model.Parent = enemiesFolder
	-- The server simulates the grunt's physics; clients cannot move it (GDD §8, §21).
	root:SetNetworkOwner(nil)
	return record
end

local function clearTelegraph(enemy: Enemy)
	if enemy.telegraph then
		enemy.telegraph:Destroy()
		enemy.telegraph = nil
	end
	enemy.attackCFrame = nil
	enemy.attack = nil
	enemy.attackLength = nil
	enemy.telegraphAt = nil
end

-- Takes an enemy out of the game for good: no more AI, hits or targeting (P3a-M1).
local function removeEnemy(enemy: Enemy)
	if enemy.removed then
		return
	end
	enemy.removed = true
	local record = enemy.record
	record.Alive = false
	clearTelegraph(enemy)
	enemies[record] = nil
	local index = table.find(aiEnemies, enemy)
	if index then
		table.remove(aiEnemies, index)
	end
	CombatantRegistry.unregister(record)
	record.Model:Destroy()
end

-- ===== Grunt behaviour (called by the AI loop) =====

local function perceive(enemy: Enemy): EnemyBrain.Perception
	local root = enemy.root :: BasePart
	local brain = enemy.brain :: EnemyBrain.State
	local record = enemy.record
	local config = enemy.config

	local target = brain.Target
	local currentRoot = if targetContext(target) == record.ContextId then targetRoot(target) else nil
	local targetDistance = if currentRoot then (currentRoot.Position - root.Position).Magnitude else math.huge

	-- Looking for a new target is only needed while idle, or while fighting without a valid
	-- target (P3c-M2: turn to someone else instead of going home). Allies count too.
	local fighting = brain.Name == "Chase" or brain.Name == "Recover"
	local nearest: any = nil
	if brain.Name == "Idle" or (fighting and currentRoot == nil) then
		local nearestDistance = config.DetectRange
		local function consider(candidate: any, candidateRoot: BasePart?)
			if candidateRoot then
				local distance = (candidateRoot.Position - root.Position).Magnitude
				if distance <= nearestDistance and canSee(root, candidateRoot) then
					nearest, nearestDistance = candidate, distance
				end
			end
		end
		for _, player in Players:GetPlayers() do
			consider(player, if playerContext(player) == record.ContextId then livingRoot(player) else nil)
		end
		for ally in allies do
			consider(ally, if ally.ContextId == record.ContextId then targetRoot(ally) else nil)
		end
	end

	local aggressor = enemy.aggressor
	enemy.aggressor = nil
	if aggressor and not targetRoot(aggressor) then
		aggressor = nil
	end

	-- P4-M6: a ranged enemy only shoots at a target it can see (one ray, only when it could).
	local visible: boolean? = nil
	if config.NeedsSightToAttack and brain.Name == "Chase" and currentRoot and targetDistance <= config.AttackRange then
		visible = canSee(root, currentRoot)
	end

	return {
		Alive = record.Alive,
		TargetValid = currentRoot ~= nil,
		TargetDistance = targetDistance,
		NearestTarget = nearest,
		Aggressor = aggressor,
		DistanceFromSpawn = flatDistance(root.Position, (enemy.spawnCFrame :: CFrame).Position),
		TargetVisible = visible,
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
	local root = targetRoot(brain.Target)
	if root then
		face(enemy, root.Position)
	end
end

-- The ground under an enemy that has a Humanoid.
local function groundY(enemy: Enemy): number
	local root = enemy.root :: BasePart
	local humanoid = enemy.humanoid :: Humanoid
	return root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
end

-- The way the enemy faces, flat on the ground.
local function flatForward(root: BasePart): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude < 0.01 then Vector3.new(0, 0, -1) else flat.Unit
end

local function makeTelegraphPart(enemy: Enemy): Part
	local area = Instance.new("Part")
	area.Name = "Telegraph"
	area.Anchored = true
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	area.CastShadow = false
	area.Material = Enum.Material.Neon
	area.Color = enemy.config.TelegraphAreaColor
	area.Transparency = 0.45
	return area
end

-- The length of the strip being telegraphed: a Shot may be cut short by a wall (P4-M6).
local function attackLength(enemy: Enemy): number
	local attack = enemy.attack
	return enemy.attackLength or (attack and attack.Length) or 0
end

-- P4-M6: how far a shot along `direction` goes before the first wall or door.
local function shotLength(enemy: Enemy, direction: Vector3, length: number): number
	local root = enemy.root :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = rayIgnoreList()
	local result = workspace:Raycast(root.Position, direction * length, params)
	return EnemyAttacks.shotLength(length, if result then result.Distance else nil, MIN_SHOT_LENGTH)
end

-- P6-M6: the ground under `position` (walls, floors), ignoring fighters.
local function groundBelow(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = rayIgnoreList()
	local result = workspace:Raycast(position, Vector3.new(0, -GROUND_SEARCH_DEPTH, 0), params)
	return if result then result.Position else position - Vector3.new(0, GROUND_FALLBACK_DROP, 0)
end

-- Chooses a boss attack for the current target and shows its area (P3a-M3).
local function startBossTelegraph(enemy: Enemy, attacks: { EnemyAttacks.Attack })
	local root = enemy.root :: BasePart
	local brain = enemy.brain :: EnemyBrain.State
	local aimRoot = targetRoot(brain.Target)
	local distance = if aimRoot then flatDistance(aimRoot.Position, root.Position) else 0
	local attack = EnemyAttacks.choose(attacks, distance, enemy.lastAttack, math.random()) or attacks[1]
	enemy.attack = attack
	enemy.lastAttack = attack.Name
	enemy.attackDistance = distance
	-- This telegraph lasts as long as this attack needs (EnemyBrain reads Duration).
	brain.Duration = attack.TelegraphSeconds

	local forward = flatForward(root)
	local foot = Vector3.new(root.Position.X, groundY(enemy), root.Position.Z)
	local base = CFrame.lookAt(foot, foot + forward)
	local area = makeTelegraphPart(enemy)
	if attack.Shape == "Circle" then
		local radius = attack.Radius or 0
		-- P6-M6: an AtTarget circle (the Rift Caster) lies on the ground under the target.
		local centre = if attack.AtTarget and aimRoot then groundBelow(aimRoot.Position) else foot
		local circleBase = CFrame.lookAt(centre, centre + forward)
		enemy.attackCFrame = circleBase
		-- A cylinder lies along its X axis; turn it to stand like a flat disc.
		area.Shape = Enum.PartType.Cylinder
		area.Size = Vector3.new(0.2, radius * 2, radius * 2)
		area.CFrame = circleBase * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2)
	else
		-- "Box" and "Line": a strip from the enemy forwards. A Shot stops at a wall (P4-M6).
		local width, length = attack.Width or 0, attack.Length or 0
		if attack.Shot then
			length = shotLength(enemy, forward, length)
		end
		enemy.attackLength = length
		enemy.attackCFrame = base * CFrame.new(0, 0, -length / 2)
		area.Size = Vector3.new(width, 0.2, length)
		area.CFrame = (enemy.attackCFrame :: CFrame) * CFrame.new(0, 0.1, 0)
	end
	area.Parent = enemy.record.Model
	enemy.telegraph = area
	enemy.telegraphAt = os.clock()
end

-- Fixes where the attack will land and shows it as a red area on the ground.
local function startTelegraph(enemy: Enemy)
	local config = enemy.config
	if config.Attacks then
		-- P6-M8: in phase 2 a boss with Phase2 also uses its phase 2 attacks.
		startBossTelegraph(enemy, BossPhases.attacks(config.Attacks, config.Phase2, enemy.phase))
		return
	end
	local root = enemy.root :: BasePart
	local attackCFrame = CFrame.lookAt(root.Position, root.Position + flatForward(root))
		* CFrame.new(0, 0, -config.HitboxForwardOffset)
	enemy.attackCFrame = attackCFrame

	local area = makeTelegraphPart(enemy)
	area.Size = Vector3.new(config.HitboxSize.X, 0.2, config.HitboxSize.Z)
	local position = attackCFrame.Position
	area.CFrame = CFrame.new(position.X, groundY(enemy) + 0.1, position.Z) * attackCFrame.Rotation
	area.Parent = enemy.record.Model
	enemy.telegraph = area
	enemy.telegraphAt = os.clock()
end

-- Living players in the enemy's context with a part inside the box.
local function playersInBox(enemy: Enemy, cframe: CFrame, size: Vector3): { [Player]: Humanoid }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = allCharacters()
	local found: { [Player]: Humanoid } = {}
	for _, part in workspace:GetPartBoundsInBox(cframe, size, params) do
		local character = part:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if
			player
			and not found[player]
			and playerContext(player) == enemy.record.ContextId
			and not PlayerCombatState.isDowned(player)
			and not WorldService:IsInSafeZone(player)
		then
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				found[player] = humanoid
			end
		end
	end
	return found
end

-- Living players in the enemy's context whose root is inside a circle on the ground.
local function playersInCircle(enemy: Enemy, centre: Vector3, radius: number): { [Player]: Humanoid }
	local found: { [Player]: Humanoid } = {}
	for _, player in Players:GetPlayers() do
		local root = if playerContext(player) == enemy.record.ContextId then livingRoot(player) else nil
		if root then
			local position = root.Position
			local inside = EnemyAttacks.inCircle(centre.X, centre.Z, radius, position.X, position.Z)
			if inside and math.abs(position.Y - centre.Y) <= ATTACK_HEIGHT then
				local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
				if humanoid then
					found[player] = humanoid
				end
			end
		end
	end
	return found
end

-- True if `point` is inside the box (with `slack` studs to spare on every side).
local function insideBox(cframe: CFrame, size: Vector3, point: Vector3, slack: number): boolean
	local offset = cframe:PointToObjectSpace(point)
	return math.abs(offset.X) <= size.X / 2 + slack
		and math.abs(offset.Y) <= size.Y / 2 + slack
		and math.abs(offset.Z) <= size.Z / 2 + slack
end

-- Allies (P3c-M2) in the enemy's context that the attack area reaches.
local function alliesHit(enemy: Enemy, attackCFrame: CFrame): { Ally }
	local attack = enemy.attack
	local found: { Ally } = {}
	for ally in allies do
		local root = if ally.ContextId == enemy.record.ContextId then targetRoot(ally) else nil
		if root then
			local position = root.Position
			local inside: boolean
			if attack and attack.Shape == "Circle" then
				local centre = attackCFrame.Position
				inside = EnemyAttacks.inCircle(
					centre.X,
					centre.Z,
					(attack.Radius or 0) + ALLY_SLACK,
					position.X,
					position.Z
				) and math.abs(position.Y - centre.Y) <= ATTACK_HEIGHT
			elseif attack then
				local size = Vector3.new(attack.Width or 0, ATTACK_HEIGHT, attackLength(enemy))
				inside = insideBox(attackCFrame * CFrame.new(0, ATTACK_HEIGHT / 2, 0), size, position, ALLY_SLACK)
			else
				inside = insideBox(attackCFrame, enemy.config.HitboxSize, position, ALLY_SLACK)
			end
			if inside then
				table.insert(found, ally)
			end
		end
	end
	return found
end

-- A charge (P3a-M3): the enemy moves along the line, stopping at the target's distance and
-- before any wall or door.
local function dash(enemy: Enemy, attack: EnemyAttacks.Attack)
	local root = enemy.root :: BasePart
	local direction = flatForward(root)
	local start = root.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = rayIgnoreList()
	local result = workspace:Raycast(start, direction * (attack.Length or 0), params)
	local length = EnemyAttacks.dashLength(
		attack.Length or 0,
		enemy.attackDistance or 0,
		if result then result.Distance else nil,
		DASH_WALL_MARGIN
	)
	if length > 0 then
		local destination = start + direction * length
		enemy.record.Model:PivotTo(CFrame.lookAt(destination, destination + direction))
	end
end

-- P4-M6: a bolt flashes along a shot's strip, at the height of the enemy's body, as it hits.
local function showShot(enemy: Enemy, attackCFrame: CFrame, length: number)
	local root = enemy.root :: BasePart
	local bolt = makeTelegraphPart(enemy)
	bolt.Name = "Shot"
	bolt.Color = enemy.config.TelegraphColor
	bolt.Transparency = 0.1
	bolt.Size = Vector3.new(SHOT_THICKNESS, SHOT_THICKNESS, length)
	bolt.CFrame = attackCFrame * CFrame.new(0, root.Position.Y - attackCFrame.Position.Y, 0)
	bolt.Parent = enemy.record.Model
	task.delay(SHOT_SHOW_SECONDS, function()
		bolt:Destroy()
	end)
end

-- The hit: every player (same context) inside the area takes damage once,
-- unless they are dodging (invulnerable, M6). Armor's Defense (P2-M4) takes some off.
local function performAttack(enemy: Enemy)
	local attackCFrame = enemy.attackCFrame
	if not attackCFrame then
		return
	end
	local config = enemy.config
	local attack = enemy.attack
	local damage: number
	local hits: { [Player]: Humanoid }
	if attack then
		damage = attack.Damage * enemy.damageScale
		if attack.Shape == "Circle" then
			hits = playersInCircle(enemy, attackCFrame.Position, attack.Radius or 0)
		else
			local length = attackLength(enemy)
			local size = Vector3.new(attack.Width or 0, ATTACK_HEIGHT, length)
			hits = playersInBox(enemy, attackCFrame * CFrame.new(0, ATTACK_HEIGHT / 2, 0), size)
			if attack.Shot then
				showShot(enemy, attackCFrame, length)
			end
		end
	else
		damage = config.Damage * enemy.damageScale
		hits = playersInBox(enemy, attackCFrame, config.HitboxSize)
	end

	damage = math.floor(damage + 0.5)
	local allyHits = alliesHit(enemy, attackCFrame)
	local now = os.clock()
	for player, humanoid in hits do
		-- Downing the last player standing fails the run at once (P3b-M3), which removes this
		-- enemy: the rest of its attack must not touch players who were sent back.
		if enemy.removed then
			return
		end
		if PlayerCombatState.isInvulnerable(player, now) then
			-- Dodged through the hit: no damage. Tell the player it worked.
			combatFeedback:FireClient(player, "Evaded", { EnemyId = enemy.record.Id })
			playerEvaded:Fire(player, enemy.record)
		else
			local defense = PlayerCombatState.getAttributePoints(player, "Defense")
			local amount = InventoryRules.damageTaken(damage, defense)
			-- P6-M9: the Bastion Core's skill shield takes the hit first.
			amount = PlayerCombatState.absorbHit(player, amount, now)
			-- P3b-M3: in a party run a hit that would defeat the player downs them instead.
			-- Nothing happens when the shield took all of it.
			local handler = lethalHitHandler
			if amount > 0 and not (amount >= humanoid.Health and handler and handler(player, humanoid)) then
				humanoid:TakeDamage(amount)
			end
		end
	end
	-- Allies have no armor and cannot dodge through a hit (P3c-M2); they step out instead.
	for _, ally in allyHits do
		if enemy.removed then
			return
		end
		ally.TakeHit(damage, enemy.record)
	end

	if attack and attack.Dash and not enemy.removed then
		dash(enemy, attack)
	end
end

local function setDefeatedLook(enemy: Enemy, defeated: boolean)
	for _, part in enemy.view.Parts do
		part.Transparency = if defeated then DEFEATED_TRANSPARENCY else 0
	end
	local root = enemy.root :: BasePart
	root.CanCollide = not defeated -- players can walk through a defeated enemy
end

-- P6-M6: the shield fades while the guard is broken (only on a living enemy: a defeated one
-- keeps the faded defeated look).
local function setShieldLook(enemy: Enemy, broken: boolean)
	local shield = enemy.shield
	if shield and enemy.record.Alive then
		shield.Transparency = if broken then enemy.config.ShieldBrokenTransparency or 0.75 else 0
	end
end

-- P6-M6: a broken guard comes back after Guard.BreakSeconds.
local function refreshGuard(enemy: Enemy, now: number)
	local brokenUntil = enemy.guardBrokenUntil
	if brokenUntil and GuardRules.isUp(brokenUntil, now) then
		enemy.guardBrokenUntil = nil
		setShieldLook(enemy, false)
	end
end

-- P6-M8: a boss's second phase, entered once (BossPhases.shouldEnter).
local function enterPhase2(enemy: Enemy)
	local phase2 = enemy.config.Phase2
	enemy.phase = 2
	-- move() applies the new walk speed on the next AI tick.
	enemy.walkSpeed = BossPhases.walkSpeed(enemy.walkSpeed, phase2.WalkSpeedMultiplier, enemy.maxWalkSpeed)
	enemy.baseColor = enemy.config.Phase2Color or enemy.baseColor
	enemy.record.Model:SetAttribute("BossPhase", 2)
	print(`[VOIDRA][Enemy] {enemy.record.Id} enters phase 2 (walk speed {enemy.walkSpeed})`)
end

local function respawn(enemy: Enemy)
	local record = enemy.record
	local root = enemy.root :: BasePart
	record.Health = record.MaxHealth
	record.Alive = true
	table.clear(enemy.contributors)
	-- P6-M6: a new life starts with the guard up (setDefeatedLook shows the shield again).
	enemy.guardBrokenUntil = nil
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
		local target = (enemy.brain :: EnemyBrain.State).Target
		enemyEngaged:Fire(enemy.record, if isPlayer(target) then target :: Player else nil)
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
		local attack = enemy.attack
		performAttack(enemy)
		clearTelegraph(enemy)
		if attack then
			-- The pause after this attack (EnemyBrain reads Duration in Recover); shorter in a
			-- boss's phase 2 (P6-M8).
			(enemy.brain :: EnemyBrain.State).Duration =
				BossPhases.recoverSeconds(attack.RecoverSeconds, enemy.phase, enemy.config.Phase2)
		end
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
		if not enemy.respawns then
			-- A dungeon enemy stays defeated; it is removed after DefeatedDespawnSeconds.
			return
		end
		respawn(enemy)
		humanoid.AutoRotate = true
	end
	refreshDisplay(enemy)
end

-- P4-M6: a ranged enemy steps back from a target who is too close while it recovers
-- (EnemyBrain.shouldRetreat), and stops when the target is far enough.
local function retreat(enemy: Enemy, brain: EnemyBrain.State)
	local humanoid = enemy.humanoid :: Humanoid
	local root = enemy.root :: BasePart
	local fromRoot = targetRoot(brain.Target)
	local distance = if fromRoot then flatDistance(fromRoot.Position, root.Position) else math.huge
	if fromRoot and EnemyBrain.shouldRetreat(brain, distance, enemy.config) then
		local away = root.Position - fromRoot.Position
		away = Vector3.new(away.X, 0, away.Z)
		local direction = if away.Magnitude > 0.1 then away.Unit else -flatForward(root)
		humanoid.WalkSpeed = enemy.walkSpeed
		humanoid:MoveTo(root.Position + direction * RETREAT_STEP)
		enemy.retreating = true
	elseif enemy.retreating then
		enemy.retreating = false
		stopMoving(enemy)
	end
end

-- Continuous movement for the current state.
local function move(enemy: Enemy, now: number)
	local brain = enemy.brain :: EnemyBrain.State
	local humanoid = enemy.humanoid :: Humanoid
	if brain.Name ~= "Recover" then
		enemy.retreating = false
	end
	if brain.Name == "Recover" then
		if enemy.config.RetreatRange then
			retreat(enemy, brain)
		end
	elseif brain.Name == "Chase" then
		local chaseRoot = targetRoot(brain.Target)
		if chaseRoot then
			humanoid.WalkSpeed = enemy.walkSpeed
			humanoid:MoveTo(chaseRoot.Position)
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
	-- A copy: an enemy may be removed while the loop runs (a run ending, P3a-M1).
	for _, enemy in table.clone(aiEnemies) do
		if enemy.removed then
			continue
		end
		if enemy.guardBrokenUntil then
			refreshGuard(enemy, now)
		end
		local nextState, event = EnemyBrain.step(enemy.brain :: EnemyBrain.State, perceive(enemy), now, enemy.config)
		enemy.brain = nextState
		if event then
			onEvent(enemy, event)
		end
		if not enemy.removed then
			move(enemy, now)
		end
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
	-- The test arena (Phase 1) and the overworld (P4-M1) both have an EnemySpawns folder.
	local dummies = 0
	local fighters: { [string]: number } = {}
	for _, placeName in SPAWN_PLACES do
		local place = workspace:WaitForChild(placeName, SPAWN_WAIT_SECONDS)
		local spawns = place and place:FindFirstChild("EnemySpawns")
		if not spawns then
			warn(`[VOIDRA][Enemy] Workspace.{placeName}.EnemySpawns not found; no enemies spawned there`)
			continue
		end
		for _, marker in spawns:GetChildren() do
			if marker:IsA("BasePart") then
				local enemyType = marker:GetAttribute("EnemyType")
				local contextId = markerContext(marker)
				local otherContext = contextId ~= CombatConfig.DefaultContextId
				local config = if type(enemyType) == "string" then (EnemyConfig :: any)[enemyType] else nil
				if enemyType == "TrainingDummy" then
					spawnDummy(groundUnder(marker), contextId, otherContext)
					dummies += 1
				elseif type(config) == "table" and config.WalkSpeed ~= nil and not config.IsBoss then
					-- Fighters outside dungeons come back after defeat (P4-M6: any type, not bosses).
					spawnFighter(enemyType, groundUnder(marker), facingPoint(marker), contextId, true, otherContext)
					fighters[enemyType] = (fighters[enemyType] or 0) + 1
				else
					warn(`[VOIDRA][Enemy] {placeName}.EnemySpawns.{marker.Name}: cannot spawn "{enemyType}" here`)
				end
			end
		end
	end
	local names: { string } = {}
	local total = 0
	for enemyType in fighters do
		table.insert(names, enemyType)
	end
	table.sort(names)
	for index, enemyType in names do
		total += fighters[enemyType]
		names[index] = `{enemyType} {fighters[enemyType]}`
	end
	print(`[VOIDRA][Enemy] Spawned {dummies} training dummies and {total} fighter(s): {table.concat(names, ", ")}`)

	-- Config check (P3a-M3): an enemy with several attacks needs one for every distance.
	for name, config in EnemyConfig :: any do
		if type(config) == "table" and config.Attacks then
			if not EnemyAttacks.coversRange(config.Attacks, config.AttackRange) then
				warn(`[VOIDRA][Enemy] {name}: Attacks do not cover 0-{config.AttackRange} studs`)
			end
			-- P6-M6: AtTarget only works on a Circle.
			local bad = EnemyAttacks.badAtTarget(config.Attacks)
			if bad then
				warn(`[VOIDRA][Enemy] {name}: attack {bad} has AtTarget but is not a Circle`)
			end
		end
		-- P6-M8: a boss's second phase: sensible numbers, and AtTarget only on a Circle.
		if type(config) == "table" and config.Phase2 ~= nil then
			local problem = BossPhases.checkConfig(config.Phase2, config.Attacks or {})
			if problem then
				warn(`[VOIDRA][Enemy] {name}: Phase2: {problem}`)
			elseif EnemyAttacks.badAtTarget(config.Phase2.Attacks) then
				warn(`[VOIDRA][Enemy] {name}: Phase2 attack has AtTarget but is not a Circle`)
			end
		end
		-- P6-M6: a Guard needs a usable front angle and break time.
		if type(config) == "table" and config.Guard ~= nil then
			local problem = GuardRules.checkConfig(config.Guard)
			if problem then
				warn(`[VOIDRA][Enemy] {name}: Guard: {problem}`)
			end
		end
	end

	RunService.Heartbeat:Connect(updateAI)
end

-- P3c-M1: enemies see and charge through everything in `folder` (BotService's bots), so a
-- bot never hides the player from an enemy or stops a charge short. Call during Init.
function EnemyService:SeeThrough(folder: Instance)
	if not table.find(seeThrough, folder) then
		table.insert(seeThrough, folder)
	end
end

-- P3b-M3: ReviveService sets the function asked before a hit would defeat a player.
function EnemyService:SetLethalHitHandler(handler: (Player, Humanoid) -> boolean)
	lethalHitHandler = handler
end

-- Lowers a combatant's health. Returns the damage actually dealt (0 if it was already
-- defeated). Only server code calls this, with damage the server calculated.
-- P3c-M2: `ally` is the bot that hit (the enemy turns on it); `attacker` is still the player
-- who gets the EXP (the bot's player).
-- P6-M6: `hit` says what kind of hit it is; an enemy with a Guard (the Shield Brute) blocks a
-- sword hit from the front (returns 0), and a Riposte hit from the front breaks the guard.
function EnemyService:ApplyDamage(
	record: Combatant,
	amount: number,
	attacker: Player?,
	ally: Ally?,
	hit: HitInfo?
): number
	local enemy = enemies[record]
	if not enemy or not record.Alive or amount ~= amount or amount <= 0 then
		return 0
	end
	local guard = enemy.config.Guard
	local root = enemy.root
	if guard and hit and root then
		local forward = flatForward(root)
		local toAttacker = hit.From - root.Position
		local frontal = GuardRules.isFrontal(forward.X, forward.Z, toAttacker.X, toAttacker.Z, guard.HalfAngleDegrees)
		local outcome, brokenUntil =
			GuardRules.resolve(hit.Kind, frontal, hit.BreaksGuard == true, enemy.guardBrokenUntil, os.clock(), guard)
		-- Feedback goes to a player who swung, not for a bot's swing.
		local feedbackTo = if attacker and not ally then attacker else nil
		if outcome == "Blocked" then
			-- Blocked: no damage, but the enemy still turns on whoever hit it.
			enemy.aggressor = if ally then ally else attacker
			if feedbackTo then
				combatFeedback:FireClient(feedbackTo, "Guard", { Result = "Blocked", EnemyId = record.Id })
			end
			return 0
		elseif outcome == "Break" then
			enemy.guardBrokenUntil = brokenUntil
			setShieldLook(enemy, true)
			print(`[VOIDRA][Enemy] {record.Id} guard broken by {if attacker then attacker.Name else "?"}`)
			if feedbackTo then
				combatFeedback:FireClient(feedbackTo, "Guard", { Result = "Broken", EnemyId = record.Id })
			end
		end
	end
	local dealt = math.min(amount, record.Health)
	record.Health -= dealt
	enemy.aggressor = if ally then ally else attacker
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

		if not enemy.respawns then
			-- A dungeon enemy: shown as defeated for a moment, then removed (P3a-M1).
			task.delay(EnemyConfig.DefeatedDespawnSeconds, removeEnemy, enemy)
		elseif not enemy.brain then
			-- A training dummy resets by itself; grunts respawn through their AI (EnemyBrain).
			task.delay(enemy.config.ResetSeconds, function()
				if not enemy.removed and record.Model.Parent then
					record.Health = record.MaxHealth
					record.Alive = true
					table.clear(enemy.contributors)
					refreshDisplay(enemy)
				end
			end)
		end
	end
	-- P6-M8: a boss with Phase2 enters its second phase the first time it drops to half health.
	local phase2 = enemy.config.Phase2
	if record.Alive and phase2 and BossPhases.shouldEnter(enemy.phase, record.Health, record.MaxHealth, phase2) then
		enterPhase2(enemy)
	end
	refreshDisplay(enemy)
	return dealt
end

-- Spawns one enemy for a dungeon run (P3a-M1): `enemyType` is the EnemyConfig key of an enemy
-- that fights ("Grunt", or "HollowWarden" since P3a-M3). It stands on `groundPosition`, looks
-- towards `facing` and belongs to `contextId`. It never respawns. Returns its record, or nil
-- for an unknown type. P3b-M4: `strength` multiplies its health and damage (party size).
function EnemyService:SpawnEnemy(
	enemyType: string,
	groundPosition: Vector3,
	facing: Vector3,
	contextId: string,
	strength: EnemyScale?
): Combatant?
	local config = (EnemyConfig :: any)[enemyType]
	if type(config) == "table" and config.WalkSpeed ~= nil then
		return spawnFighter(enemyType, groundPosition, facing, contextId, false, false, strength)
	end
	warn(`[VOIDRA][Enemy] SpawnEnemy: unknown enemy type "{enemyType}"`)
	return nil
end

-- Removes every enemy in `contextId` at once (a run ended). Returns how many were removed.
function EnemyService:DespawnContext(contextId: string): number
	local found = {}
	for record, enemy in enemies do
		if record.ContextId == contextId then
			table.insert(found, enemy)
		end
	end
	for _, enemy in found do
		removeEnemy(enemy)
	end
	return #found
end

-- P3c-M2: enemies notice, chase and hit `ally` like a player until RemoveAlly.
function EnemyService:AddAlly(ally: Ally)
	allies[ally] = true
end

function EnemyService:RemoveAlly(ally: Ally)
	allies[ally] = nil
end

-- P3c-M2: the living enemies that move and fight in `contextId`, for bot companions.
function EnemyService:GetFighters(contextId: string): { FighterInfo }
	local list: { FighterInfo } = {}
	for _, enemy in aiEnemies do
		local record = enemy.record
		local root = enemy.root
		local brain = enemy.brain
		if not enemy.removed and record.Alive and record.ContextId == contextId and root and brain then
			table.insert(list, {
				Record = record,
				Position = root.Position,
				Radius = 1.3 * (enemy.config.Scale or 1),
				IsBoss = enemy.config.IsBoss == true,
				Target = if ENGAGED_STATES[brain.Name] then brain.Target else nil,
			})
		end
	end
	return list
end

-- The area of the attack an enemy is telegraphing: shape, width, length, radius.
local function areaOf(enemy: Enemy): (EnemyAttacks.Shape, number, number, number)
	local attack = enemy.attack
	if attack then
		return attack.Shape, attack.Width or 0, attackLength(enemy), attack.Radius or 0
	end
	local size = enemy.config.HitboxSize
	return "Box", size.X, size.Z, 0
end

-- P3c-M2: if `position` is inside the red area of an attack in `contextId` that has shown for
-- at least `shownFor` seconds, returns where to step to leave it (`margin` studs outside) and
-- a key for that telegraph (the same key until a new telegraph starts); otherwise nil.
function EnemyService:DangerAt(
	contextId: string,
	position: Vector3,
	shownFor: number,
	margin: number
): (Vector3?, string?)
	local now = os.clock()
	for _, enemy in aiEnemies do
		local cframe = enemy.attackCFrame
		local since = enemy.telegraphAt
		if
			not enemy.removed
			and cframe
			and since
			and enemy.record.ContextId == contextId
			and now - since >= shownFor
		then
			local offset = cframe:PointToObjectSpace(position)
			if math.abs(offset.Y) <= ATTACK_HEIGHT then
				local shape, width, length, radius = areaOf(enemy)
				local dx, dz = EnemyAttacks.sidestep(shape, offset.X, offset.Z, width, length, radius, margin)
				if dx and dz then
					local step = cframe:VectorToWorldSpace(Vector3.new(dx, 0, dz))
					return position + Vector3.new(step.X, 0, step.Z), `{enemy.record.Id}:{since}`
				end
			end
		end
	end
	return nil, nil
end

-- How many enemies in `contextId` are still alive.
function EnemyService:CountAlive(contextId: string): number
	local count = 0
	for record in enemies do
		if record.ContextId == contextId and record.Alive then
			count += 1
		end
	end
	return count
end

return EnemyService
