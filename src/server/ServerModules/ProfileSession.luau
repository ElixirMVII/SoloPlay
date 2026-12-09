--!strict
--[[
	ProfileSession (server)
	Roblox path: ServerScriptService.ServerModules.ProfileSession (ModuleScript)
	File:        src/server/ServerModules/ProfileSession.luau

	Loads and saves one player's profile through a store, with the session lock (SessionLock)
	and the profile rules (ProfileSchema). It does not touch Roblox directly: the store, the
	clock and the waiting function are passed in, so the Lune tests can run every case
	(another server holding the lock, a crashed server, DataStore errors) without Roblox.
	PlayerDataService connects it to the real DataStore and to players.

	  local result = ProfileSession.load(store, key, userId, owner, options)
	  result.Status: "Loaded" | "Locked" | "Error" | "BadRecord" | "TooNew"

	  local status = ProfileSession.save(store, key, userId, owner, profile, release, options)
	  status: "Saved" | "Released" | "LockLost" | "Error" | "BadRecord"
]]

local ProfileSchema = require(script.Parent.ProfileSchema)
local SessionLock = require(script.Parent.SessionLock)

local ProfileSession = {}

-- Anything with this method: MemoryStore, or PlayerDataService's DataStore adapter.
export type Store = {
	update: (self: any, key: string, transform: (old: any) -> any, userIds: { number }?) -> (boolean, string?),
}

export type Options = {
	now: () -> number, -- os.time on Roblox
	sleep: (seconds: number) -> (), -- task.wait on Roblox
	staleSeconds: number, -- a lock older than this belongs to a crashed server
	lockRetries: number, -- tries while another server holds the lock
	lockRetryDelay: number, -- seconds between those tries
	errorRetries: number, -- tries when the DataStore call fails
	errorRetryDelay: number, -- seconds before the 2nd try; doubles each time
}

export type LoadStatus = "Loaded" | "Locked" | "Error" | "BadRecord" | "TooNew"

export type LoadResult = {
	Status: LoadStatus,
	Profile: ProfileSchema.Profile?,
	IsNew: boolean, -- no saved data yet
	Stolen: boolean, -- took over the lock of a server that stopped responding
	Problems: { string }, -- repairs made to the saved data
	Error: string?,
}

export type SaveStatus = "Saved" | "Released" | "LockLost" | "Error" | "BadRecord"

-- Calls store:update, trying again with a growing wait when the call fails.
local function updateWithRetries(
	store: Store,
	key: string,
	transform: (old: any) -> any,
	userIds: { number },
	options: Options
): (boolean, string?)
	local delaySeconds = options.errorRetryDelay
	local lastError: string? = nil
	for attempt = 1, options.errorRetries do
		local ok, err = store:update(key, transform, userIds)
		if ok then
			return true, nil
		end
		lastError = err
		if attempt < options.errorRetries then
			options.sleep(delaySeconds)
			delaySeconds *= 2
		end
	end
	return false, lastError
end

local function result(status: LoadStatus): LoadResult
	return { Status = status, Profile = nil, IsNew = false, Stolen = false, Problems = {}, Error = nil }
end

function ProfileSession.load(
	store: Store,
	key: string,
	userId: number,
	owner: SessionLock.Owner,
	options: Options
): LoadResult
	local userIds = { userId }
	for attempt = 1, options.lockRetries do
		-- Set by the transform. UpdateAsync may run it more than once; the last run counts.
		local decision: SessionLock.AcquireResult = "BadRecord"
		local savedData: any = nil
		local ok, err = updateWithRetries(store, key, function(old: any): any
			local record, acquireResult = SessionLock.acquire(old, owner, options.now(), options.staleSeconds)
			decision = acquireResult
			savedData = if type(old) == "table" then old.Data else nil
			return record
		end, userIds, options)

		if not ok then
			local failed = result("Error")
			failed.Error = err
			return failed
		end

		if decision == "LockedElsewhere" then
			if attempt < options.lockRetries then
				options.sleep(options.lockRetryDelay)
			end
		elseif decision == "BadRecord" then
			return result("BadRecord")
		else
			-- We hold the lock now.
			local profile, problems = ProfileSchema.normalize(savedData, options.now())
			if not profile then
				-- Saved by a newer version of the game: give the lock back and do not write.
				updateWithRetries(store, key, function(old: any): any
					return (SessionLock.releaseUntouched(old, owner))
				end, userIds, options)
				local tooNew = result("TooNew")
				tooNew.Problems = problems
				return tooNew
			end
			return {
				Status = "Loaded",
				Profile = profile,
				IsNew = savedData == nil,
				Stolen = decision == "Stolen",
				Problems = problems,
				Error = nil,
			}
		end
	end
	return result("Locked")
end

-- Writes the profile if this server still holds the lock. With `release`, gives the lock up
-- (the player left, or the server is closing).
function ProfileSession.save(
	store: Store,
	key: string,
	userId: number,
	owner: SessionLock.Owner,
	profile: ProfileSchema.Profile,
	release: boolean,
	options: Options
): SaveStatus
	local status: SaveStatus = "BadRecord"
	local ok = updateWithRetries(store, key, function(old: any): any
		local record, commitResult = SessionLock.commit(old, owner, profile, options.now(), release)
		status = commitResult
		return record
	end, { userId }, options)
	if not ok then
		return "Error"
	end
	return status
end

return ProfileSession
