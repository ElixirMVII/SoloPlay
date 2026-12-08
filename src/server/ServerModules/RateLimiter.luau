--!strict
--[[
	RateLimiter (server)
	Roblox path: ServerScriptService.ServerModules.RateLimiter (ModuleScript)
	File:        src/server/ServerModules/RateLimiter.luau

	Limits how often each player may send a request (GDD §7.5, §14.6), using a "token bucket":
	each player has a bucket of up to `burst` tokens; every request uses one token; tokens
	come back at `refillPerSecond`. A normal player never runs out; a spamming client does,
	and its extra requests are refused before any other work is done.

	  local limiter = RateLimiter.new(10, 8)
	  if not limiter:allow(player) then return end   -- refuse
	  limiter:forget(player)                          -- when the player leaves

	Pure Luau (no Roblox services), so tests/RateLimiter.spec.luau can test it with Lune.
	The clock can be replaced in tests; the game uses os.clock().
]]

export type RateLimiter = {
	allow: (self: RateLimiter, key: any) -> boolean,
	forget: (self: RateLimiter, key: any) -> (),
}

type Bucket = {
	tokens: number,
	updatedAt: number,
}

local RateLimiter = {}

function RateLimiter.new(burst: number, refillPerSecond: number, clock: (() -> number)?): RateLimiter
	assert(burst >= 1, "burst must be at least 1")
	assert(refillPerSecond > 0, "refillPerSecond must be above 0")
	local now = clock or os.clock
	local buckets: { [any]: Bucket } = {}

	local limiter: RateLimiter = {
		allow = function(_self: RateLimiter, key: any): boolean
			local t = now()
			local bucket = buckets[key]
			if bucket == nil then
				bucket = { tokens = burst, updatedAt = t }
				buckets[key] = bucket
			else
				-- Give back the tokens earned since the last request, up to `burst`.
				local earned = (t - bucket.updatedAt) * refillPerSecond
				bucket.tokens = math.min(burst, bucket.tokens + earned)
				bucket.updatedAt = t
			end
			if bucket.tokens >= 1 then
				bucket.tokens -= 1
				return true
			end
			return false
		end,

		forget = function(_self: RateLimiter, key: any)
			buckets[key] = nil
		end,
	}
	return limiter
end

return table.freeze(RateLimiter)
