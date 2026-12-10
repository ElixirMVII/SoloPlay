--!strict
-- Unit tests for src/shared/Util/FifoLimit.luau. Run: lune run tests/FifoLimit.spec.luau

local Harness = require("./Harness")
local FifoLimit = require("../src/shared/Util/FifoLimit")

local test, equal, throws = Harness.test, Harness.equal, Harness.throws

print("FifoLimit")

test("under the limit nothing is returned", function()
	local limit = FifoLimit.new(3)
	equal(FifoLimit.add(limit, "a"), nil, "a")
	equal(FifoLimit.add(limit, "b"), nil, "b")
	equal(FifoLimit.add(limit, "c"), nil, "c")
	equal(FifoLimit.count(limit), 3, "three")
end)

test("one too many returns the oldest, and the count stays at Max", function()
	local limit = FifoLimit.new(2)
	FifoLimit.add(limit, "a")
	FifoLimit.add(limit, "b")
	equal(FifoLimit.add(limit, "c"), "a", "oldest out")
	equal(FifoLimit.add(limit, "d"), "b", "next oldest out")
	equal(FifoLimit.count(limit), 2, "two")
end)

test("an item that ended on its own is no longer counted", function()
	local limit = FifoLimit.new(2)
	local a, b = {}, {}
	FifoLimit.add(limit, a)
	FifoLimit.add(limit, b)
	FifoLimit.remove(limit, a)
	equal(FifoLimit.count(limit), 1, "one left")
	equal(FifoLimit.add(limit, {}), nil, "room again")
	FifoLimit.remove(limit, a) -- already gone: ignored
	equal(FifoLimit.count(limit), 2, "still two")
end)

test("new refuses a limit below 1 or not whole", function()
	throws(function()
		FifoLimit.new(0)
	end, "whole number")
	throws(function()
		FifoLimit.new(2.5)
	end, "whole number")
end)

Harness.finish("FifoLimit")
