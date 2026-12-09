--!strict
--[[
	PlayerDataService (server)
	Roblox path: ServerScriptService.Services.PlayerDataService (ModuleScript)
	File:        src/server/Services/PlayerDataService.luau

	Loads, locks and saves each player's profile (GDD §14.4, §14.7).

	  - Join:   load the profile and take the session lock (ProfileSession). If another server
	            still has the player (for example, they just switched servers), wait up to about
	            30 seconds for it to save; if it does not, the player is asked to rejoin.
	  - Play:   other services read and change the profile on the server only, through
	            GetProfile(player). Nothing is ever loaded from or trusted from the client.
	  - Every AUTOSAVE_SECONDS: save (this also proves the server is alive).
	  - SaveSoon(player) (P4-M5): an extra save soon after something worth keeping at once (a
	    promotion, a once-ever Core), at most one per player every EARLY_SAVE_GAP_SECONDS.
	  - Leave:  save and release the lock.
	  - Server closing (game:BindToClose): save and release everyone, within the time limit.

	If a save finds that another server has taken the lock, this server stops saving that
	player and removes them, so the same items can never exist on two servers.

	Studio: DataStores need a published place with "Enable Studio Access to API Services"
	turned on (Game Settings → Security). Without it, Studio uses MemoryStore: the game runs,
	but nothing is saved, and Output says so. A live server never falls back to memory; if
	loading fails there, the player is asked to rejoin instead of playing on an empty profile
	(which would overwrite their real save).
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local MemoryStore = require(ServerScriptService.ServerModules.MemoryStore)
local ProfileSchema = require(ServerScriptService.ServerModules.ProfileSchema)
local ProfileSession = require(ServerScriptService.ServerModules.ProfileSession)
local SessionLock = require(ServerScriptService.ServerModules.SessionLock)

type Profile = ProfileSchema.Profile

local STORE_NAME = "PlayerProfiles"
local AUTOSAVE_SECONDS = 60
-- Seconds to wait for the DataStore request budget before trying anyway.
local MAX_BUDGET_WAIT_SECONDS = 10
-- SaveSoon (P4-M5): the shortest time between two early saves of one player.
local EARLY_SAVE_GAP_SECONDS = 15
-- Roblox gives BindToClose at most 30 seconds.
local CLOSE_TIMEOUT_SECONDS = 25

local SESSION_OPTIONS: ProfileSession.Options = {
	now = os.time,
	sleep = function(seconds: number)
		task.wait(seconds)
	end,
	-- Three missed autosaves: the other server has crashed.
	staleSeconds = AUTOSAVE_SECONDS * 3,
	lockRetries = 10,
	lockRetryDelay = 3,
	errorRetries = 3,
	errorRetryDelay = 1,
}

local KICK_LOCKED = "Your data is still being saved on another server. Please wait a minute and rejoin."
local KICK_LOAD_FAILED = "Your data could not be loaded right now. Please rejoin in a few minutes."
local KICK_LOCK_LOST = "Your data was opened on another server. Please rejoin."

-- This server's identity in session locks. game.JobId is empty in Studio, so use a new GUID.
local owner: SessionLock.Owner = {
	ServerId = HttpService:GenerateGUID(false),
	PlaceId = game.PlaceId,
	JobId = game.JobId,
}

local store: ProfileSession.Store
local usingMemory = false
local profiles: { [Player]: Profile } = {}
-- UserIds with a load or save in progress on this server: the next one waits its turn.
local busyUsers: { [number]: boolean } = {}
local activeSaves = 0
local closing = false
-- SaveSoon: when each player's last early save started (os.clock), and who has one waiting.
local lastEarlySave: { [Player]: number } = {}
local earlySaveWaiting: { [Player]: boolean } = {}

local profileLoaded: Signal.Signal<Player, Profile> = Signal.new()

local PlayerDataService = {}

-- Fires when a player's profile is ready: (player, profile).
PlayerDataService.ProfileLoaded = profileLoaded

local function keyFor(userId: number): string
	return "Player_" .. tostring(userId)
end

-- Adapter: the real DataStore with the same `update` method as MemoryStore.
local function dataStoreAdapter(dataStore: DataStore): ProfileSession.Store
	local adapter = {}
	function adapter.update(
		_self: any,
		key: string,
		transform: (old: any) -> any,
		userIds: { number }?
	): (boolean, string?)
		-- Respect the request budget so a busy server does not get its requests throttled.
		local waited = 0
		while
			DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync) < 1
			and waited < MAX_BUDGET_WAIT_SECONDS
		do
			task.wait(1)
			waited += 1
		end
		local ok, err = pcall(function()
			dataStore:UpdateAsync(key, function(old: any): (any, { number }?)
				local new = transform(old)
				if new == nil then
					return nil
				end
				-- The player's UserId is attached to the key, so Roblox can find their data
				-- for data-removal requests.
				return new, userIds
			end)
		end)
		if ok then
			return true, nil
		end
		return false, tostring(err)
	end
	return adapter :: any
end

local function lockUser(userId: number)
	while busyUsers[userId] do
		task.wait(0.1)
	end
	busyUsers[userId] = true
end

local function unlockUser(userId: number)
	busyUsers[userId] = nil
end

local function describe(player: Player): string
	return string.format("%s (%d)", player.Name, player.UserId)
end

-- Saves one profile. With `release`, also gives the lock up. Returns the save status.
local function saveProfile(
	player: Player,
	userId: number,
	profile: Profile,
	release: boolean
): ProfileSession.SaveStatus
	activeSaves += 1
	lockUser(userId)
	local ok, status =
		pcall(ProfileSession.save, store, keyFor(userId), userId, owner, profile, release, SESSION_OPTIONS)
	unlockUser(userId)
	activeSaves -= 1
	if not ok then
		warn(string.format("[VOIDRA][Data] Save error for %s: %s", describe(player), tostring(status)))
		return "Error"
	end
	if status == "Error" or status == "BadRecord" then
		warn(string.format("[VOIDRA][Data] Could not save %s: %s", describe(player), status))
	elseif status == "LockLost" then
		warn(
			string.format("[VOIDRA][Data] %s is now on another server; this server stops saving them", describe(player))
		)
	end
	return status
end

local function onPlayerAdded(player: Player)
	if closing then
		return
	end
	local userId = player.UserId
	lockUser(userId)
	local ok, result = pcall(ProfileSession.load, store, keyFor(userId), userId, owner, SESSION_OPTIONS)
	unlockUser(userId)

	if not ok then
		warn(string.format("[VOIDRA][Data] Load error for %s: %s", describe(player), tostring(result)))
		player:Kick(KICK_LOAD_FAILED)
		return
	end
	local loaded = result :: ProfileSession.LoadResult

	if loaded.Status ~= "Loaded" or not loaded.Profile then
		warn(
			string.format(
				"[VOIDRA][Data] Could not load %s: %s%s",
				describe(player),
				loaded.Status,
				if loaded.Error then " (" .. loaded.Error .. ")" else ""
			)
		)
		player:Kick(if loaded.Status == "Locked" then KICK_LOCKED else KICK_LOAD_FAILED)
		return
	end
	local profile = loaded.Profile

	-- The player left while we were loading: give the lock straight back.
	if player.Parent ~= Players or closing then
		saveProfile(player, userId, profile, true)
		return
	end

	for _, problem in loaded.Problems do
		warn(string.format("[VOIDRA][Data] Repaired %s's profile: %s", describe(player), problem))
	end
	if loaded.Stolen then
		warn(
			string.format("[VOIDRA][Data] Took over %s's lock from a server that stopped responding", describe(player))
		)
	end

	profile.Stats.Joins += 1
	profile.Stats.LastJoinAt = os.time()
	profiles[player] = profile
	player:SetAttribute("DataLoaded", true)
	print(
		string.format(
			"[VOIDRA][Data] Loaded %s: %s profile, joins %d, level %d%s",
			describe(player),
			if loaded.IsNew then "new" else "saved",
			profile.Stats.Joins,
			profile.Level,
			if usingMemory then " (memory only, not saved)" else ""
		)
	)
	profileLoaded:Fire(player, profile)
end

local function onPlayerRemoving(player: Player)
	lastEarlySave[player] = nil
	earlySaveWaiting[player] = nil
	local profile = profiles[player]
	if not profile then
		return
	end
	profiles[player] = nil
	local status = saveProfile(player, player.UserId, profile, true)
	if status == "Released" then
		print(string.format("[VOIDRA][Data] Saved %s on leave", describe(player)))
	end
end

-- A copy of the current profiles, so the table can change (players joining and leaving)
-- while we wait for saves.
local function snapshot(): { { player: Player, profile: Profile } }
	local list = {}
	for player, profile in profiles do
		table.insert(list, { player = player, profile = profile })
	end
	return list
end

local function autosaveAll()
	for _, entry in snapshot() do
		local player, profile = entry.player, entry.profile
		-- Skip players who left (their leave save handles them).
		if profiles[player] ~= profile then
			continue
		end
		local status = saveProfile(player, player.UserId, profile, false)
		if status == "LockLost" and profiles[player] == profile then
			profiles[player] = nil
			player:Kick(KICK_LOCK_LOST)
		end
		-- Spread the requests out a little.
		task.wait(0.5)
	end
end

local function onClose()
	closing = true
	for _, entry in snapshot() do
		profiles[entry.player] = nil
		task.spawn(saveProfile, entry.player, entry.player.UserId, entry.profile, true)
	end
	-- Wait for every save in progress (including ones started by players leaving).
	local started = os.clock()
	while activeSaves > 0 and os.clock() - started < CLOSE_TIMEOUT_SECONDS do
		task.wait(0.1)
	end
	if activeSaves > 0 then
		warn(string.format("[VOIDRA][Data] Server closed with %d save(s) unfinished", activeSaves))
	end
end

-- The profile of a player whose data has loaded, or nil (still loading, or failed).
-- Server only. Change it only from server code; it is saved as it is.
function PlayerDataService:GetProfile(player: Player): Profile?
	return profiles[player]
end

-- Server only (P4-M5): saves this player's profile soon, without waiting for the autosave,
-- after something worth keeping at once (a promotion, a once-ever Core). At most one early
-- save per player every EARLY_SAVE_GAP_SECONDS: a request inside that gap is saved when it
-- ends, and requests while one is waiting add nothing. Never yields. Does nothing for a
-- player whose data has not loaded, while the server closes, or without DataStores.
function PlayerDataService:SaveSoon(player: Player)
	if usingMemory or closing or not profiles[player] or earlySaveWaiting[player] then
		return
	end
	earlySaveWaiting[player] = true
	local last = lastEarlySave[player]
	local delay = if last then math.max(0, last + EARLY_SAVE_GAP_SECONDS - os.clock()) else 0
	task.delay(delay, function()
		earlySaveWaiting[player] = nil
		local profile = profiles[player]
		-- Left (the leave save covers it) or closing (the close save covers it).
		if not profile or closing then
			return
		end
		lastEarlySave[player] = os.clock()
		local status = saveProfile(player, player.UserId, profile, false)
		if status == "Saved" then
			print(string.format("[VOIDRA][Data] Saved %s early", describe(player)))
		elseif status == "LockLost" and profiles[player] == profile then
			profiles[player] = nil
			player:Kick(KICK_LOCK_LOST)
		end
	end)
end

-- True in Studio when DataStores are not available (nothing is saved).
function PlayerDataService:IsMemoryOnly(): boolean
	return usingMemory
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function PlayerDataService:Init()
	local ok, dataStoreOrError = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = dataStoreAdapter(dataStoreOrError)
	else
		-- Only happens in Studio (for example, the place was never published).
		usingMemory = true
		store = MemoryStore.new() :: any
		warn("[VOIDRA][Data] DataStore unavailable (" .. tostring(dataStoreOrError) .. ")")
	end
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function PlayerDataService:Start()
	-- In Studio, check once that DataStores can be used; if not, run on memory.
	if RunService:IsStudio() and not usingMemory then
		local probeOk = pcall(function()
			local dataStore = DataStoreService:GetDataStore(STORE_NAME)
			dataStore:GetAsync("__studio_access_check")
		end)
		if not probeOk then
			usingMemory = true
			store = MemoryStore.new() :: any
		end
	end
	if usingMemory then
		warn(
			"[VOIDRA][Data] Studio without DataStore access: nothing will be saved. To test saving, publish the"
				.. " place and turn on Game Settings → Security → Enable Studio Access to API Services."
		)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Players already here (Studio Play Solo can be quicker than the server scripts). Deferred,
	-- so every other service has connected to ProfileLoaded first.
	for _, player in Players:GetPlayers() do
		task.defer(onPlayerAdded, player)
	end
	game:BindToClose(onClose)

	task.spawn(function()
		while not closing do
			task.wait(AUTOSAVE_SECONDS)
			if not closing then
				autosaveAll()
			end
		end
	end)
end

return PlayerDataService
