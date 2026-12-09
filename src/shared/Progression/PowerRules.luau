--!strict
--[[
	PowerRules (shared)
	Roblox path: ReplicatedStorage.Shared.Progression.PowerRules (ModuleScript)
	File:        src/shared/Progression/PowerRules.luau

	The Power formula (GDD §6.4, §29, P2-M5). Pure functions, unit-tested with Lune.
	Only the server's result counts (PowerService); the client just shows it.

	  Power = Base + PerLevel × (level − 1) + PerAttributePoint × spent attribute points
	          + PerAttack × Attack + PerDefense × Defense + CorePower
	Unspent stat points do not count: spending them raises Power.
	P4-M4: CorePower is the socketed Monster Core's Power (CoreConfig, through
	Shared.Inventory.CoreRules.power); no Core adds 0.
]]

local PowerRules = {}

export type Config = {
	Base: number,
	PerLevel: number,
	PerAttributePoint: number,
	PerAttack: number,
	PerDefense: number,
}

export type Inputs = {
	Level: number,
	-- Points spent per attribute, for example { STR = 2, VIT = 1 }.
	Attributes: { [string]: number },
	Attack: number,
	Defense: number,
	-- The socketed Core's Power (P4-M4); nil counts as 0.
	CorePower: number?,
}

-- A value that is not a whole number of at least 0 counts as 0.
local function whole(value: unknown): number
	if type(value) == "number" and value >= 0 and value % 1 == 0 then
		return value
	end
	return 0
end

function PowerRules.calculate(inputs: Inputs, config: Config): number
	local level = math.max(whole(inputs.Level), 1)
	local spent = 0
	for _, points in inputs.Attributes do
		spent += whole(points)
	end
	return config.Base
		+ config.PerLevel * (level - 1)
		+ config.PerAttributePoint * spent
		+ config.PerAttack * whole(inputs.Attack)
		+ config.PerDefense * whole(inputs.Defense)
		+ whole(inputs.CorePower)
end

return table.freeze(PowerRules)
