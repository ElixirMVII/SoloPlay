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
	  - In M1 bots do not fight and cannot be hurt; nothing targets them. Combat comes in
	    P3c-M2, downed bots and revives in P3c-M3. Bots never get rewards.
]]

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local BotBrain = require(ServerScriptService.ServerModules.BotBrain)
local EnemyFactory = require(ServerScriptService.ServerModules.EnemyFactory)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local DungeonService = require(script.Parent.DungeonService)
local EnemyService = require(script.Parent.EnemyService)

type Bot = {
	Index: number, -- 1 or 2: its name, colour and side
	Name: string,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Owner: Player,
	SessionId: string, -- the run's id, also its ContextId
	Brain: BotBrain.State,
	LastPosition: Vector3,
	LastAction: BotBrain.Action?,
	Removed: boolean,
}

local BOT_GROUP = "VoidraBots"
local CHARACTER_GROUP = "VoidraCharacters"
-- Shown above a bot. Bots cannot be hurt until P3c-M3.
local SHOWN_HEALTH = 100
-- A bot's root floats this high above the ground (EnemyFactory: hip height 2 + half root 1).
local ROOT_HEIGHT = 3
local GROUND_SEARCH = 20

local botsFolder: Folder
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

local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { botsFolder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	return params
end

-- Where a bot may appear next to the player: its spot if no wall is in the way, else where
-- the player stands (bots and players do not collide, so that is safe).
local function arrivalPoint(index: number, root: BasePart): Vector3
	local slot = slotPosition(index, root)
	local hit = workspace:Raycast(root.Position, slot - root.Position, rayParams())
	return if hit then root.Position else slot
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
	view.HealthText.Text = string.format("%d / %d", SHOWN_HEALTH, SHOWN_HEALTH)
	for _, descendant in model:GetDescendants() do
		setGroup(descendant, BOT_GROUP)
	end
	model.Parent = botsFolder
	-- The server simulates the bot; no client can move or fling it.
	botRoot:SetNetworkOwner(nil)

	return {
		Index = index,
		Name = name,
		Model = model,
		Humanoid = humanoid,
		Root = botRoot,
		Owner = owner,
		SessionId = sessionId,
		Brain = BotBrain.newState(os.clock()),
		LastPosition = botRoot.Position,
		LastAction = nil,
		Removed = false,
	}
end

local function removeBot(bot: Bot)
	if bot.Removed then
		return
	end
	bot.Removed = true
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
	local root = ownerRoot(bot)
	local position = bot.Root.Position
	local facts: BotBrain.Facts = {
		OwnerAvailable = root ~= nil,
		DistanceToOwner = if root then (root.Position - position).Magnitude else math.huge,
		DistanceToSlot = if root then flat(slotPosition(bot.Index, root) - position).Magnitude else 0,
		Moved = flat(position - bot.LastPosition).Magnitude,
	}
	bot.LastPosition = position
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
