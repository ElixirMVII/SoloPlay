--!strict
--[[
	ProgressionService (server)
	Roblox path: ServerScriptService.Services.ProgressionService (ModuleScript)
	File:        src/server/Services/ProgressionService.luau

	EXP and levels (GDD §6.1, §14.4). The server owns every change; the client only sees
	copies as player attributes:
	  Level, Exp (EXP towards the next level), StatPoints.
	The HUD draws the EXP bar and shows "Level up!" when Level goes up.

	EXP comes from defeating enemies: EnemyService.EnemyDefeated lists every player who
	damaged the enemy in that life; each gets the enemy's ExpReward (EnemyConfig) once.
	Each level-up gives StatPointsPerLevel stat points (spent in P2-M3), raises max mana
	(GDD §6.2) and refills mana.

	Progress lives in the player's profile (PlayerDataService), so it is saved with it.
	A player whose profile has not loaded yet gets no EXP (the log says so).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EnemyConfig = require(ReplicatedStorage.Shared.Config.EnemyConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local LevelRules = require(ReplicatedStorage.Shared.Progression.LevelRules)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local PlayerCombatState = require(ServerScriptService.ServerModules.PlayerCombatState)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local EnemyService = require(script.Parent.EnemyService)
local PlayerDataService = require(script.Parent.PlayerDataService)

-- Largest single EXP grant accepted (a safety net against a wrong number in a config).
local MAX_GRANT = 100000

local config: LevelRules.Config = ProgressionConfig :: any

local ProgressionService = {}

-- Copies the profile's progress to the player's attributes and sets max mana for the level.
local function publish(player: Player, profile: ProfileSchema.Profile)
	player:SetAttribute("Level", profile.Level)
	player:SetAttribute("Exp", profile.Exp)
	player:SetAttribute("StatPoints", profile.StatPoints)
	PlayerCombatState.setMaxMana(player, LevelRules.maxMana(profile.Level, CombatConfig.Mana.Max, config))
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
function ProgressionService:Init() end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function ProgressionService:Start()
	PlayerDataService.ProfileLoaded:Connect(onProfileLoaded)
	EnemyService.EnemyDefeated:Connect(onEnemyDefeated)
	-- Profiles that finished loading before this Start ran.
	for _, player in Players:GetPlayers() do
		local profile = PlayerDataService:GetProfile(player)
		if profile then
			onProfileLoaded(player, profile)
		end
	end
end

return ProgressionService
