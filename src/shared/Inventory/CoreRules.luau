--!strict
--[[
	CoreRules
	Roblox path: ReplicatedStorage.Shared.Inventory.CoreRules (ModuleScript)
	File:        src/shared/Inventory/CoreRules.luau

	Monster Core rules (GDD §24, P4-M4). Pure Luau: the Core list (CoreConfig.Cores) is passed
	in, so tests/CoreRules.spec.luau can test it with Lune. The server decides with these
	(InventoryService for socketing, CombatService for effects, PowerService for Power); the
	client uses the display helpers only.

	  - One socket. Only a Core the player owns, of a type the config knows, can go in.
	  - A socketed Core whose type the config no longer knows is taken out when the profile
	    loads (the Core itself is kept), like equipment (InventoryRules.repair).
	  - The Echo effect (DodgeMana) pays at most once per dodge, however many hits it avoids.
]]

export type Effect = "DodgeMana" | "BurnArea" | "Shockwave"

export type Definition = {
	DisplayName: string,
	Description: string,
	Effect: Effect,
	Power: number,
	Mana: number?,
	Radius: number?,
	Seconds: number?,
	TickSeconds: number?,
	Damage: number?,
	Width: number?,
	Length: number?,
	DamageScale: number?,
}

export type Catalog = { [string]: Definition }

-- An owned Core, as the profile keeps it.
export type Core = { Id: string, Type: string }

export type SocketProblem = "NotOwned" | "UnknownType" | "AlreadySocketed"

-- Numbers each effect needs (all finite and above 0).
local EFFECT_FIELDS: { [string]: { string } } = {
	DodgeMana = { "Mana" },
	BurnArea = { "Radius", "Seconds", "TickSeconds", "Damage" },
	Shockwave = { "Width", "Length", "DamageScale" },
}

-- Most burn ticks one Spin Slash may cause (a safety limit for a bad config).
local MAX_BURN_TICKS = 40

local CoreRules = {}

CoreRules.MAX_BURN_TICKS = MAX_BURN_TICKS

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

-- The owned Core with this Id, or nil.
function CoreRules.find(cores: { Core }, id: unknown): Core?
	if type(id) ~= "string" then
		return nil
	end
	for _, core in cores do
		if core.Id == id then
			return core
		end
	end
	return nil
end

-- Can the Core `coreId` go into the socket? Nil means yes.
function CoreRules.checkSocket(cores: { Core }, socketed: string?, coreId: unknown, catalog: Catalog): SocketProblem?
	local core = CoreRules.find(cores, coreId)
	if not core then
		return "NotOwned"
	end
	if not catalog[core.Type] then
		return "UnknownType"
	end
	if socketed == core.Id then
		return "AlreadySocketed"
	end
	return nil
end

-- The type of the socketed Core, or nil if the socket is empty, the Core is not owned or its
-- type is unknown.
function CoreRules.socketedType(cores: { Core }, socketed: string?, catalog: Catalog): string?
	local core = CoreRules.find(cores, socketed)
	if core and catalog[core.Type] then
		return core.Type
	end
	return nil
end

-- The socket after loading: the same Id, or nil if that Core cannot work. The second value
-- is true when a Core had to be taken out.
function CoreRules.repair(cores: { Core }, socketed: string?, catalog: Catalog): (string?, boolean)
	if socketed == nil then
		return nil, false
	end
	if CoreRules.socketedType(cores, socketed, catalog) then
		return socketed, false
	end
	return nil, true
end

-- Power a socketed Core of this type adds (0 for none or an unknown type).
function CoreRules.power(coreType: string?, catalog: Catalog): number
	local def = if coreType then catalog[coreType] else nil
	if def and isPositive(def.Power) and def.Power % 1 == 0 then
		return def.Power
	end
	return 0
end

-- Mana a dodge that avoided a hit gives back: the Core's Mana if it is a DodgeMana Core and
-- this dodge (`dodgeNumber`) has not paid yet (`paidFor` is the last dodge that paid), else 0.
function CoreRules.dodgeMana(def: Definition?, dodgeNumber: number, paidFor: number?): number
	if not def or def.Effect ~= "DodgeMana" or dodgeNumber == paidFor or not isPositive(def.Mana) then
		return 0
	end
	return def.Mana :: number
end

-- How many times a BurnArea Core's area burns (Seconds / TickSeconds, at least 1, at most
-- MAX_BURN_TICKS). 0 for any other Core.
function CoreRules.burnTicks(def: Definition?): number
	if not def or def.Effect ~= "BurnArea" or not isPositive(def.Seconds) or not isPositive(def.TickSeconds) then
		return 0
	end
	local ticks = math.floor((def.Seconds :: number) / (def.TickSeconds :: number) + 0.5)
	return math.clamp(ticks, 1, MAX_BURN_TICKS)
end

-- Shockwave damage for a last combo hit of `hitDamage` (rounded, at least 1). 0 for any other
-- Core.
function CoreRules.shockwaveDamage(def: Definition?, hitDamage: number): number
	if not def or def.Effect ~= "Shockwave" or not isPositive(def.DamageScale) or not isPositive(hitDamage) then
		return 0
	end
	return math.max(1, math.floor(hitDamage * (def.DamageScale :: number) + 0.5))
end

local function formatNumber(value: number?): string
	local n = value or 0
	if n % 1 == 0 then
		return tostring(n)
	end
	return string.format("%.1f", n)
end

-- A short line with the effect's numbers, for the Core screen.
function CoreRules.detail(def: Definition): string
	local effect
	if def.Effect == "DodgeMana" then
		effect = `Dodge an enemy hit: +{formatNumber(def.Mana)} mana`
	elseif def.Effect == "BurnArea" then
		local damage, tick, seconds = formatNumber(def.Damage), formatNumber(def.TickSeconds), formatNumber(def.Seconds)
		effect = `Burns {damage} every {tick}s for {seconds}s`
	else
		effect = `Shockwave {formatNumber(def.Length)} studs, {math.floor((def.DamageScale or 0) * 100 + 0.5)}% damage`
	end
	return `{effect} · Power +{formatNumber(def.Power)}`
end

-- Owned Cores in display order: by `order` (unknown types last), then by Id.
function CoreRules.sorted(cores: { Core }, order: { string }): { Core }
	local rank: { [string]: number } = {}
	for index, coreType in order do
		rank[coreType] = index
	end
	local list = table.clone(cores)
	table.sort(list, function(a: Core, b: Core): boolean
		local ra, rb = rank[a.Type] or math.huge, rank[b.Type] or math.huge
		if ra ~= rb then
			return ra < rb
		end
		return a.Id < b.Id
	end)
	return list
end

-- Problems with the config (empty when it is fine). Every Core needs a name, a description,
-- a known effect with its numbers and a whole Power of at least 0; `order` must list every
-- Core exactly once.
function CoreRules.checkConfig(catalog: Catalog, order: { string }): { string }
	local problems: { string } = {}
	for coreType, def in catalog do
		if type(def.DisplayName) ~= "string" or def.DisplayName == "" then
			table.insert(problems, `{coreType}: no DisplayName`)
		end
		if type(def.Description) ~= "string" or def.Description == "" then
			table.insert(problems, `{coreType}: no Description`)
		end
		local power = def.Power
		if type(power) ~= "number" or power ~= power or power < 0 or power % 1 ~= 0 then
			table.insert(problems, `{coreType}: Power must be a whole number of at least 0`)
		end
		local fields = EFFECT_FIELDS[def.Effect]
		if not fields then
			table.insert(problems, `{coreType}: unknown Effect {tostring(def.Effect)}`)
		else
			for _, field in fields do
				if not isPositive((def :: any)[field]) then
					table.insert(problems, `{coreType}: {def.Effect} needs {field} above 0`)
				end
			end
		end
	end
	local seen: { [string]: boolean } = {}
	for _, coreType in order do
		if not catalog[coreType] then
			table.insert(problems, `Order lists unknown Core {coreType}`)
		elseif seen[coreType] then
			table.insert(problems, `Order lists {coreType} twice`)
		end
		seen[coreType] = true
	end
	for coreType in catalog do
		if not seen[coreType] then
			table.insert(problems, `Order misses {coreType}`)
		end
	end
	return problems
end

return table.freeze(CoreRules)
