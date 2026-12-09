--!strict
--[[
	SellRules (shared, pure logic: no Roblox services, so Lune can test it)
	Roblox path: ReplicatedStorage.Shared.Economy.SellRules (ModuleScript)
	File:        src/shared/Economy/SellRules.luau

	Selling materials for Gold at the Market (GDD §17.8, P5-M1). CraftingService runs `sell`
	on the server and applies the result in one step, so a sale can never give Gold without
	taking the materials (or the other way round). The client uses `value` to show prices.

	  local result, problem = SellRules.sell(profile.Materials, profile.Gold, "MagicStone", 4,
	      EconomyConfig.SellPrices, EconomyConfig.MaxGold)
	  -- result = { Materials = <new table>, Gold = <new total>, Earned = 20 }, or nil and why:
	  -- "NotForSale", "BadAmount", "NotEnough", "GoldFull"
]]

local SellRules = {}

export type Problem = "NotForSale" | "BadAmount" | "NotEnough" | "GoldFull"

export type Result = {
	Materials: { [string]: number }, -- a new table; the old one is not changed
	Gold: number,
	Earned: number,
}

local function isWhole(value: unknown, min: number): boolean
	return type(value) == "number" and value == value and value >= min and value % 1 == 0 and value < 2 ^ 53
end

-- Gold for `amount` of `materialType`, or nil if the Market does not buy it.
function SellRules.value(prices: { [string]: number }, materialType: string, amount: number): number?
	local price = prices[materialType]
	if price == nil then
		return nil
	end
	return price * amount
end

-- Sells `amount` of `materialType`. Returns the new materials, the new Gold total and what
-- was earned, or nil and the reason. Never changes `materials`.
function SellRules.sell(
	materials: { [string]: number },
	gold: number,
	materialType: string,
	amount: number,
	prices: { [string]: number },
	maxGold: number
): (Result?, Problem?)
	local price = prices[materialType]
	if type(price) ~= "number" then
		return nil, "NotForSale"
	end
	if not isWhole(amount, 1) then
		return nil, "BadAmount"
	end
	local have = materials[materialType] or 0
	if have < amount then
		return nil, "NotEnough"
	end
	local earned = price * amount
	if gold + earned > maxGold then
		return nil, "GoldFull"
	end
	local updated = table.clone(materials)
	local left = have - amount
	updated[materialType] = if left > 0 then left else nil
	return { Materials = updated, Gold = gold + earned, Earned = earned }, nil
end

-- Problems in a price list (empty when it is fine): every priced material must exist, and
-- every price must be a whole number above 0.
function SellRules.checkConfig(prices: { [string]: number }, materials: { [string]: any }): { string }
	local problems = {}
	for materialType, price in prices do
		if materials[materialType] == nil then
			table.insert(problems, `SellPrices.{materialType}: unknown material`)
		end
		if not isWhole(price, 1) then
			table.insert(problems, `SellPrices.{materialType}: price must be a whole number above 0`)
		end
	end
	return problems
end

return SellRules
