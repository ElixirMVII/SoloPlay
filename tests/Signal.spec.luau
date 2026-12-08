--!strict
-- Unit tests for src/shared/Util/Signal.luau. Run: lune run tests/Signal.spec.luau

local Harness = require("./Harness")
local Signal = require("../src/shared/Util/Signal")

local test, equal = Harness.test, Harness.equal

print("Signal")

test("Fire passes every argument to the handler", function()
	local signal = Signal.new()
	local gotA, gotB, gotC
	signal:Connect(function(a, b, c)
		gotA, gotB, gotC = a, b, c
	end)
	signal:Fire("Dodge", 2, true)
	equal(gotA, "Dodge", "a")
	equal(gotB, 2, "b")
	equal(gotC, true, "c")
end)

test("handlers run in the order they were connected", function()
	local signal = Signal.new()
	local order = {}
	signal:Connect(function()
		table.insert(order, "first")
	end)
	signal:Connect(function()
		table.insert(order, "second")
	end)
	signal:Fire()
	equal(table.concat(order, ","), "first,second", "order")
end)

test("Disconnect stops the handler and sets Connected to false", function()
	local signal = Signal.new()
	local calls = 0
	local connection = signal:Connect(function()
		calls += 1
	end)
	signal:Fire()
	connection:Disconnect()
	signal:Fire()
	equal(calls, 1, "calls")
	equal(connection.Connected, false, "Connected")
	connection:Disconnect() -- a second Disconnect is harmless
end)

test("a handler disconnected during Fire does not run later in the same Fire", function()
	local signal = Signal.new()
	local secondCalls = 0
	local second
	signal:Connect(function()
		second:Disconnect()
	end)
	second = signal:Connect(function()
		secondCalls += 1
	end)
	signal:Fire()
	equal(secondCalls, 0, "second handler calls")
end)

test("a handler connected during Fire runs from the next Fire", function()
	local signal = Signal.new()
	local lateCalls = 0
	local added = false
	signal:Connect(function()
		if not added then
			added = true
			signal:Connect(function()
				lateCalls += 1
			end)
		end
	end)
	signal:Fire()
	equal(lateCalls, 0, "late calls after first Fire")
	signal:Fire()
	equal(lateCalls, 1, "late calls after second Fire")
end)

test("DisconnectAll removes every handler", function()
	local signal = Signal.new()
	local calls = 0
	local a = signal:Connect(function()
		calls += 1
	end)
	signal:Connect(function()
		calls += 1
	end)
	signal:DisconnectAll()
	signal:Fire()
	equal(calls, 0, "calls")
	equal(a.Connected, false, "Connected")
end)

test("two signals do not share handlers", function()
	local one, two = Signal.new(), Signal.new()
	local calls = 0
	one:Connect(function()
		calls += 1
	end)
	two:Fire()
	equal(calls, 0, "calls")
end)

Harness.finish("Signal")
