--!strict
--[[
	RevivePrompt (server)
	Roblox path: ServerScriptService.ServerModules.RevivePrompt (ModuleScript)
	File:        src/server/ServerModules/RevivePrompt.luau

	The revive ProximityPrompt on a downed player (ReviveService, P3b-M3) or a downed bot
	(BotService, P3c-M3), and the hold, which the server measures itself (GDD §9.1).

	  - Roblox tells the server who holds the prompt (PromptButtonHoldBegan /
	    PromptButtonHoldEnded / Triggered), so no custom remote is needed.
	  - The owner of the prompt decides with Shared/Dungeon/ReviveRules through callbacks:
	      Allow(reviver)               rate limit; false ignores the event
	      Start(reviver, otherHolding) the hold begins: true if this player may start
	                                   (ReviveRules.checkStart); otherHolding is true while
	                                   someone else is holding
	      Finish(reviver, heldSeconds) the hold completed: heldSeconds is how long the server
	                                   saw this player hold, nil if it never saw them start
	                                   (ReviveRules.checkFinish)
	  - A client that fires Triggered without holding gets nil or a hold that is too short.
	  - The client's ReviveController labels every prompt named "RevivePrompt" with the mana
	    it costs.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)

export type Callbacks = {
	Allow: (reviver: Player) -> boolean,
	Start: (reviver: Player, otherHolding: boolean) -> boolean,
	Finish: (reviver: Player, heldSeconds: number?) -> (),
}

export type Handle = {
	Prompt: ProximityPrompt,
	-- Removes the prompt and stops listening.
	Destroy: () -> (),
	-- Ends a hold this player started (for example, they left the run).
	Forget: (player: Player) -> (),
}

type Hold = {
	Reviver: Player,
	StartedAt: number, -- os.clock()
	EndedAt: number?, -- set when the button is released
}

local RevivePrompt = {}

RevivePrompt.NAME = "RevivePrompt"

local REVIVE = DungeonConfig.Revive
-- A released hold still counts for a Triggered that arrives this soon after (the two events
-- can arrive in either order when the hold completes).
local HOLD_GRACE_SECONDS = 1

local function keyCode(name: string): Enum.KeyCode
	local ok, value = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok and typeof(value) == "EnumItem" then value :: Enum.KeyCode else Enum.KeyCode.F
end

-- Puts a revive prompt on `parent` (the downed one's root part). `objectText` names them.
function RevivePrompt.create(parent: BasePart, objectText: string, callbacks: Callbacks): Handle
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = RevivePrompt.NAME
	prompt.ActionText = "Revive"
	prompt.ObjectText = objectText
	prompt.HoldDuration = REVIVE.HoldSeconds
	prompt.MaxActivationDistance = REVIVE.Distance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = keyCode(DungeonConfig.Gate.KeyboardKey)
	prompt.GamepadKeyCode = keyCode(DungeonConfig.Gate.GamepadKey)
	prompt.Parent = parent

	local hold: Hold? = nil
	local connections: { RBXScriptConnection } = {}

	local function otherHolding(reviver: Player): boolean
		local current = hold
		return current ~= nil
			and current.Reviver ~= reviver
			and current.EndedAt == nil
			and os.clock() - current.StartedAt < REVIVE.HoldSeconds + HOLD_GRACE_SECONDS
	end

	table.insert(
		connections,
		prompt.PromptButtonHoldBegan:Connect(function(reviver: Player)
			if not callbacks.Allow(reviver) then
				return
			end
			if callbacks.Start(reviver, otherHolding(reviver)) then
				hold = { Reviver = reviver, StartedAt = os.clock(), EndedAt = nil }
			end
		end)
	)
	table.insert(
		connections,
		prompt.PromptButtonHoldEnded:Connect(function(reviver: Player)
			local current = hold
			if current and current.Reviver == reviver and current.EndedAt == nil then
				current.EndedAt = os.clock()
			end
		end)
	)
	table.insert(
		connections,
		prompt.Triggered:Connect(function(reviver: Player)
			if not callbacks.Allow(reviver) then
				return
			end
			-- How long this reviver held, as the server saw it.
			local current = hold
			local held: number? = nil
			if current and current.Reviver == reviver then
				local clock = os.clock()
				local endedAt = current.EndedAt
				if endedAt == nil then
					held = clock - current.StartedAt
				elseif clock - endedAt <= HOLD_GRACE_SECONDS then
					held = endedAt - current.StartedAt
				end
				hold = nil
			end
			callbacks.Finish(reviver, held)
		end)
	)

	local handle: Handle = {
		Prompt = prompt,
		Destroy = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			hold = nil
			prompt:Destroy()
		end,
		Forget = function(player: Player)
			local current = hold
			if current and current.Reviver == player then
				hold = nil
			end
		end,
	}
	return handle
end

return table.freeze(RevivePrompt)
