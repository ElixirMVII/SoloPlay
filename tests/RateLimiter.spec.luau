--!strict
-- Unit tests for src/server/ServerModules/RateLimiter.luau. Run: lune run tests/RateLimiter.spec.luau

local Harness = require("./Harness")
local RateLimiter = require("../src/server/ServerModules/RateLimiter")

local test, equal = Harness.test, Harness.equal

-- A fake clock we move by hand, so the tests do not depend on real time.
local function fakeClock()
	local now = 0
	return function()
		return now
	end, function(seconds: number)
		now += seconds
	end
end

local function countAllowed(limiter, key, tries: number): number
	local allowed = 0
	for _ = 1, tries do
		if limiter:allow(key) then
			allowed += 1
		end
	end
	return allowed
end

print("RateLimiter")

test("a burst of 50 requests at once lets only `burst` through", function()
	local clock = fakeClock()
	local limiter = RateLimiter.new(10, 8, clock)
	equal(countAllowed(limiter, "player", 50), 10, "allowed")
end)

test("tokens come back at refillPerSecond", function()
	local clock, advance = fakeClock()
	local limiter = RateLimiter.new(10, 8, clock)
	countAllowed(limiter, "player", 10)
	advance(0.5) -- 4 tokens back
	equal(countAllowed(limiter, "player", 10), 4, "allowed after 0.5 s")
end)

test("tokens never exceed burst, even after a long wait", function()
	local clock, advance = fakeClock()
	local limiter = RateLimiter.new(10, 8, clock)
	limiter:allow("player")
	advance(60)
	equal(countAllowed(limiter, "player", 50), 10, "allowed")
end)

test("50 requests per second for 3 seconds: about refillPerSecond per second get through", function()
	local clock, advance = fakeClock()
	local limiter = RateLimiter.new(10, 8, clock)
	local allowed = 0
	for _ = 1, 150 do
		if limiter:allow("player") then
			allowed += 1
		end
		advance(0.02)
	end
	-- 10 at the start, then 8 per second for 3 seconds = 34 at most.
	equal(allowed <= 34, true, "allowed <= 34 (was " .. allowed .. ")")
	equal(allowed >= 32, true, "allowed >= 32 (was " .. allowed .. ")")
end)

test("a normal player (4 requests per second) is never refused", function()
	local clock, advance = fakeClock()
	local limiter = RateLimiter.new(10, 8, clock)
	for i = 1, 100 do
		equal(limiter:allow("player"), true, "request " .. i)
		advance(0.25)
	end
end)

test("players have separate buckets", function()
	local clock = fakeClock()
	local limiter = RateLimiter.new(3, 1, clock)
	countAllowed(limiter, "spammer", 10)
	equal(limiter:allow("other"), true, "other player")
end)

test("forget resets a player's bucket", function()
	local clock = fakeClock()
	local limiter = RateLimiter.new(3, 1, clock)
	countAllowed(limiter, "player", 10)
	limiter:forget("player")
	equal(limiter:allow("player"), true, "after forget")
end)

Harness.finish("RateLimiter")
