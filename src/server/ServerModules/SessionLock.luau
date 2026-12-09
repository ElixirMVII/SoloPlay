--!strict
--[[
	SessionLock (server)
	Roblox path: ServerScriptService.ServerModules.SessionLock (ModuleScript)
	File:        src/server/ServerModules/SessionLock.luau

	The rules that stop two servers from using the same player's save at the same time
	(GDD §14.7). Without them, a player who joins a second server before the first one has
	saved could duplicate items or lose progress.

	Each saved record remembers which server is using it ("Session"). The functions below
	run INSIDE DataStore:UpdateAsync, which applies them atomically: Roblox makes sure no other
	server changes the record in between. They must not yield. Returning nil means "do not
	write anything". Pure logic: unit-tested with Lune.

	Record format (what is stored under one player's key):
	  {
	    Format = 1,
	    Data = <profile, see ProfileSchema> or nil (new player, not saved yet),
	    Session = { ServerId, PlaceId, JobId, LockedAt, Heartbeat } or nil (nobody using it),
	    SavedAt = os.time() of the last write,
	  }
	A server keeps its Heartbeat fresh with every autosave. A session whose Heartbeat is older
	than `staleSeconds` belongs to a server that crashed, and may be taken over.
]]

local SessionLock = {}

SessionLock.FORMAT = 1

-- The server asking for the lock. ServerId is a new GUID per server (Studio's JobId is empty).
export type Owner = { ServerId: string, PlaceId: number, JobId: string }

export type Session = {
	ServerId: string,
	PlaceId: number,
	JobId: string,
	LockedAt: number,
	Heartbeat: number,
}

export type Record = {
	Format: number,
	Data: any,
	Session: Session?,
	SavedAt: number,
}

-- "New": no record yet. "Acquired": free, or already ours. "Stolen": the old session was stale.
-- "LockedElsewhere": another live server has it. "BadRecord": not a record we understand.
export type AcquireResult = "New" | "Acquired" | "Stolen" | "LockedElsewhere" | "BadRecord"

-- "Saved", "Released": written. "LockLost": another server owns it now (or it was deleted).
export type CommitResult = "Saved" | "Released" | "LockLost" | "BadRecord"

local function isRecord(value: unknown): boolean
	return type(value) == "table" and (value :: any).Format == SessionLock.FORMAT
end

local function newSession(owner: Owner, now: number): Session
	return {
		ServerId = owner.ServerId,
		PlaceId = owner.PlaceId,
		JobId = owner.JobId,
		LockedAt = now,
		Heartbeat = now,
	}
end

local function sessionOf(record: any): Session?
	local session = record.Session
	if type(session) == "table" and type(session.ServerId) == "string" and type(session.Heartbeat) == "number" then
		return session
	end
	return nil
end

-- Try to take the lock. Returns (record to write or nil, result).
function SessionLock.acquire(old: unknown, owner: Owner, now: number, staleSeconds: number): (Record?, AcquireResult)
	if old == nil then
		return { Format = SessionLock.FORMAT, Data = nil, Session = newSession(owner, now), SavedAt = now }, "New"
	end
	if not isRecord(old) then
		return nil, "BadRecord"
	end
	local record = old :: any
	local session = sessionOf(record)
	local result: AcquireResult = "Acquired"
	if session and session.ServerId ~= owner.ServerId then
		local age = now - session.Heartbeat
		-- A heartbeat from the "future" (clocks differ a little between servers) counts as fresh.
		if age < staleSeconds then
			return nil, "LockedElsewhere"
		end
		result = "Stolen"
	end
	return {
		Format = SessionLock.FORMAT,
		Data = record.Data,
		Session = newSession(owner, now),
		SavedAt = if type(record.SavedAt) == "number" then record.SavedAt else now,
	},
		result
end

-- Save `data`, only if we still own the lock. With `release`, also give the lock up.
-- Returns (record to write or nil, result).
function SessionLock.commit(
	old: unknown,
	owner: Owner,
	data: any,
	now: number,
	release: boolean
): (Record?, CommitResult)
	if old == nil then
		return nil, "LockLost"
	end
	if not isRecord(old) then
		return nil, "BadRecord"
	end
	local session = sessionOf(old :: any)
	if not session or session.ServerId ~= owner.ServerId then
		return nil, "LockLost"
	end
	local newRecord: Record = {
		Format = SessionLock.FORMAT,
		Data = data,
		Session = nil,
		SavedAt = now,
	}
	if not release then
		newRecord.Session = {
			ServerId = session.ServerId,
			PlaceId = session.PlaceId,
			JobId = session.JobId,
			LockedAt = session.LockedAt,
			Heartbeat = now,
		}
	end
	return newRecord, if release then "Released" else "Saved"
end

-- Give the lock up WITHOUT changing the saved data (used when this server must not write the
-- data, e.g. it was saved by a newer version of the game).
function SessionLock.releaseUntouched(old: unknown, owner: Owner): (Record?, CommitResult)
	if not isRecord(old) then
		return nil, "BadRecord"
	end
	local record = old :: any
	local session = sessionOf(record)
	if not session or session.ServerId ~= owner.ServerId then
		return nil, "LockLost"
	end
	return { Format = SessionLock.FORMAT, Data = record.Data, Session = nil, SavedAt = record.SavedAt }, "Released"
end

return SessionLock
