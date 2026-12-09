--!strict
--[[
	ProgressionService (server)
	Roblox path: ServerScriptService.Services.ProgressionService (ModuleScript)
	File:        src/server/Services/ProgressionService.luau

	EXP, levels and attributes (GDD §6.1, §6.2, §14.4). The server owns every change; the
	client only sees copies as player attributes:
	  Level, Exp (EXP towards the next level), StatPoints, STR, VIT, AGI, INT.
	The HUD draws the EXP bar and shows "Level up!" when Level goes up.

	EXP comes from defeating enemies: EnemyService.EnemyDefeated lists every player who
	damaged the enemy in that life; each gets the enemy's ExpReward (EnemyConfig) once.
	Each level-up gives StatPointsPerLevel stat points (spent in P2-M3), raises max mana
	(GDD §6.2) and refills mana.

	Stat points (P2-M3) are spent with the AttributeRequest remote:
	  AttributeRequest:FireServer(attributeName, amount)   -- for example ("STR", 1)
	The server checks, in order: rate limit, exactly 2 values, profile loaded, a known
	attribute, a whole amount from 1 to MaxSpendPerRequest, enough points. A refused request
	changes nothing and is logged (at most once per second per player and reason).
	Effects (AttributeRules): STR and INT are read by CombatService for damage, AGI for the
	dodge cooldown; VIT is applied here to the character's Humanoid.MaxHealth.
	Points cannot be taken back by players yet; ResetAttributes is a server-only test tool.

	Progress lives in the player's profile (PlayerDataService), so it is saved with it.
	A player whose profile has not loaded yet gets no EXP (the log says so).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EnemyConfig = require(ReplicatedStorage.Shared.Config.EnemyConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local AttributeRules = require(ReplicatedStorage.Shared.Progression.AttributeRules)
local LevelRules = require(ReplicatedStorage.Shared.Progression.LevelRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local RateLimiter = require(ServerScriptService.ServerModules.RateLimiter)
local EnemyService = require(script.Parent.EnemyService)
local PlayerDataService = require(script.Parent.PlayerDataService)

-- Largest single EXP grant accepted (a safety net against a wrong number in a config).
local MAX_GRANT = 100000

-- AttributeRequest limits: a short burst of clicks, then a few per second.
local REQUEST_BURST = 6
local REQUEST_REFILL_PER_SECOND = 4
local LOG_INTERVAL_SECONDS = 1
local MAX_LOGGED_TEXT = 20

local config: LevelRules.Config = ProgressionConfig :: any
local attributeConfig: AttributeRules.Config = ProgressionConfig.Attributes :: any

local attributeRequest: RemoteEvent
local limiter = RateLimiter.new(REQUEST_BURST, REQUEST_REFILL_PER_SECOND)
local lastRejectLog: { [Player]: { [string]: number } } = {}

local ProgressionService = {}

-- VIT: sets the living character's max HP. Max HP gained is added to current HP too, so a
-- point spent mid-fight helps at once. `fill` (a new character) starts at full HP.
local function applyMaxHealth(player: Player, fill: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local vit = PlayerCombatState.getAttributePoints(player, "VIT")
	local maxHealth = AttributeRules.maxHealth(CombatConfig.PlayerHealth.Max, vit, attributeConfig)
	local gained = maxHealth - humanoid.MaxHealth
	humanoid.MaxHealth = maxHealth
	if fill then
		humanoid.Health = maxHealth
	elseif gained > 0 then
		humanoid.Health = math.min(humanoid.Health + gained, maxHealth)
	end
end

-- Copies the profile's progress to the player's attributes and applies what depends on it:
-- max mana for the level, max HP for VIT.
local function publish(player: Player, profile: ProfileSchema.Profile)
	player:SetAttribute("Level", profile.Level)
	player:SetAttribute("Exp", profile.Exp)
	player:SetAttribute("StatPoints", profile.StatPoints)
	for _, name in ProfileSchema.ATTRIBUTE_NAMES do
		player:SetAttribute(name, profile.Attributes[name] or 0)
	end
	PlayerCombatState.setMaxMana(player, LevelRules.maxMana(profile.Level, CombatConfig.Mana.Max, config))
	applyMaxHealth(player, false)
end

-- Every stat point the profile's level gives (level 1 has none).
local function totalPoints(level: number): number
	return (level - 1) * config.StatPointsPerLevel
end

local function onProfileLoaded(player: Player, profile: ProfileSchema.Profile)
	-- Saved values may be outside the current rules (for example after ExpToNext changed).
	local level, exp = LevelRules.repair(profile.Level, profile.Exp, config)
	if level ~= profile.Level or exp ~= profile.Exp then
		warn(
			string.format(
				"[VOIDRA][Progress] %s: level %d, EXP %d adjusted to level %d, EXP %d",
				player.Name,
				profile.Level,
				profile.Exp,
				level,
				exp
			)
		)
		profile.Level, profile.Exp = level, exp
	end
	-- Spent + unspent points must match the level (they may not after a config change).
	local attributes, statPoints, fixed =
		AttributeRules.repairPoints(profile.Attributes, profile.StatPoints, totalPoints(profile.Level), attributeConfig)
	if fixed then
		warn(
			string.format(
				"[VOIDRA][Progress] %s: stat points did not match level %d (%s); now %d unspent",
				player.Name,
				profile.Level,
				fixed,
				statPoints
			)
		)
		profile.Attributes, profile.StatPoints = attributes, statPoints
	end
	publish(player, profile)
end

-- Gives EXP to a player. Server only. Returns true if it was added.
function ProgressionService:GrantExp(player: Player, amount: number, reason: string): boolean
	if not Validate.isIntegerInRange(amount, 1, MAX_GRANT) then
		warn(string.format("[VOIDRA][Progress] Refused EXP %s for %s (%s)", tostring(amount), player.Name, reason))
		return false
	end
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		warn(string.format("[VOIDRA][Progress] %s gets no EXP for %s: data not loaded", player.Name, reason))
		return false
	end

	local level, exp, gained = LevelRules.addExp(profile.Level, profile.Exp, amount, config)
	profile.Level, profile.Exp = level, exp
	print(string.format("[VOIDRA][Progress] %s +%d EXP (%s)", player.Name, amount, reason))
	if gained > 0 then
		profile.StatPoints += gained * config.StatPointsPerLevel
		print(string.format("[VOIDRA][Progress] %s reached level %d", player.Name, level))
	end
	publish(player, profile)
	if gained > 0 then
		-- A level-up refills mana.
		PlayerCombatState.setMana(player, PlayerCombatState.getMaxMana(player))
	end
	return true
end

-- Logs a refused AttributeRequest, at most once per second per player and reason.
local function rejectRequest(player: Player, reason: string, detail: string?)
	local now = os.clock()
	local times = lastRejectLog[player]
	if not times then
		times = {}
		lastRejectLog[player] = times
	end
	local last = times[reason]
	if last and now - last < LOG_INTERVAL_SECONDS then
		return
	end
	times[reason] = now
	warn(
		string.format("[VOIDRA][Progress] Rejected attribute request from %s: %s%s", player.Name, reason, detail or "")
	)
end

-- A short, safe description of a value a client sent, for the log.
local function describeValue(value: unknown): string
	if type(value) == "string" then
		return string.format("%q", string.sub(value, 1, MAX_LOGGED_TEXT))
	elseif type(value) == "number" then
		return string.sub(tostring(value), 1, MAX_LOGGED_TEXT)
	end
	return typeof(value)
end

local function onAttributeRequest(player: Player, ...: unknown)
	if not limiter:allow(player) then
		rejectRequest(player, "RateLimited")
		return
	end
	local count = select("#", ...)
	if count ~= 2 then
		rejectRequest(player, "BadArgCount", string.format(" count=%d", count))
		return
	end
	local name, amount = ...
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		rejectRequest(player, "DataNotLoaded")
		return
	end

	local current = if AttributeRules.isName(name, attributeConfig) then profile.Attributes[name :: string] or 0 else 0
	local value, left, problem = AttributeRules.spend(current, profile.StatPoints, name, amount, attributeConfig)
	if value == nil or left == nil then
		rejectRequest(
			player,
			problem or "Refused",
			string.format(" attribute=%s amount=%s", describeValue(name), describeValue(amount))
		)
		return
	end

	local attributeName = name :: string
	profile.Attributes[attributeName] = value
	profile.StatPoints = left
	print(
		string.format(
			"[VOIDRA][Progress] %s spent %d point(s) on %s (now %d, %d left)",
			player.Name,
			amount :: number,
			attributeName,
			value,
			left
		)
	)
	publish(player, profile)
end

-- Server only, a test tool (no remote reaches it): gives back every spent stat point.
-- Returns false if the player's data has not loaded.
-- Gives back every spent attribute point. Server only: ClassService calls it for the
-- Trainer's free respec (P6-M1, Hub only); also a test tool. Does not yield.
function ProgressionService:ResetAttributes(player: Player): boolean
	local profile = PlayerDataService:GetProfile(player)
	if not profile then
		return false
	end
	local refunded = 0
	for _, name in ProfileSchema.ATTRIBUTE_NAMES do
		refunded += profile.Attributes[name] or 0
		profile.Attributes[name] = 0
	end
	profile.StatPoints += refunded
	print(string.format("[VOIDRA][Progress] %s: attributes reset, %d point(s) given back", player.Name, refunded))
	publish(player, profile)
	return true
end

local function onCharacterAdded(player: Player, character: Model)
	-- The Humanoid is normally there already; wait a little in case it is not.
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and player.Character == character then
		applyMaxHealth(player, true)
	end
end

local function watchCharacters(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		onCharacterAdded(player, character)
	end)
	local character = player.Character
	if character then
		task.spawn(onCharacterAdded, player, character)
	end
end

local function onEnemyDefeated(record: CombatantRegistry.Combatant, players: { Player })
	local enemyConfig = (EnemyConfig :: any)[record.EnemyType]
	local reward = if type(enemyConfig) == "table" then enemyConfig.ExpReward else nil
	if type(reward) ~= "number" or reward <= 0 then
		return
	end
	local reason = string.format("%s %s", record.EnemyType, record.Id)
	for _, player in players do
		ProgressionService:GrantExp(player, reward, reason)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function ProgressionService:Init()
	attributeRequest = Remotes.get("AttributeRequest")
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function ProgressionService:Start()
	PlayerDataService.ProfileLoaded:Connect(onProfileLoaded)
	EnemyService.EnemyDefeated:Connect(onEnemyDefeated)
	attributeRequest.OnServerEvent:Connect(onAttributeRequest)
	Players.PlayerAdded:Connect(watchCharacters)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		lastRejectLog[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		watchCharacters(player)
	end
	-- Profiles that finished loading before this Start ran.
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService:GetProfile(player)
		if profile then
			onProfileLoaded(player, profile)
		end
	end
end

return ProgressionService
