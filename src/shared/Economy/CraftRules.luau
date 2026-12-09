--!strict
--[[
	CraftRules (shared, pure logic: no Roblox services, so Lune can test it)
	Roblox path: ReplicatedStorage.Shared.Economy.CraftRules (ModuleScript)
	File:        src/shared/Economy/CraftRules.luau

	Crafting Monster Cores at the Forge (GDD §17.8, P5-M2), and paying to re-roll the quality
	of the socketed Core there (P5-M3). CraftingService runs `craft` on the server and applies
	the result in the same step that grants the Core, so crafting can never take the cost
	without giving the Core (or the other way round). The client runs `craft` too, only to
	grey out the Craft buttons the player cannot use.

	  local result, problem = CraftRules.craft(profile.Materials, profile.Gold, #profile.Cores,
	      EconomyConfig.CoreRecipes.EmberCore, CoreConfig.MaxCores)
	  -- result = { Materials = <new table>, Gold = <new total> }, or nil and why:
	  -- "UnknownRecipe", "CoreLimit", "NotEnough", "NotEnoughGold"
]]

local CraftRules = {}

export type Recipe = {
	Materials: { [string]: number },
	Gold: number,
}

export type Problem = "UnknownRecipe" | "CoreLimit" | "NotEnough" | "NotEnoughGold" | "NoCore"

export type Result = {
	Materials: { [string]: number }, -- a new table; the old one is not changed
	Gold: number,
}

local function isWhole(value: unknown, min: number): boolean
	return type(value) == "number" and value == value and value >= min and value % 1 == 0 and value < 2 ^ 53
end

-- Pays for one Core made from `recipe` (nil: there is no such recipe). `coreCount` is how many
-- Cores the player owns now. Returns the new materials and Gold, or nil and the reason, in
-- this order: no recipe, Core limit reached, not enough materials, not enough Gold. Never
-- changes `materials`.
function CraftRules.craft(
	materials: { [string]: number },
	gold: number,
	coreCount: number,
	recipe: Recipe?,
	maxCores: number
): (Result?, Problem?)
	if recipe == nil then
		return nil, "UnknownRecipe"
	end
	if coreCount >= maxCores then
		return nil, "CoreLimit"
	end
	for materialType, amount in recipe.Materials do
		if (materials[materialType] or 0) < amount then
			return nil, "NotEnough"
		end
	end
	if gold < recipe.Gold then
		return nil, "NotEnoughGold"
	end
	local updated = table.clone(materials)
	for materialType, amount in recipe.Materials do
		local left = (updated[materialType] or 0) - amount
		updated[materialType] = if left > 0 then left else nil
	end
	return { Materials = updated, Gold = gold - recipe.Gold }, nil
end

-- Pays for re-rolling the socketed Core's quality (P5-M3). Returns the new Gold total, or nil
-- and why: "NoCore" (nothing usable in the socket) or "NotEnoughGold".
function CraftRules.reroll(gold: number, hasSocketedCore: boolean, cost: number): (number?, Problem?)
	if not hasSocketedCore then
		return nil, "NoCore"
	end
	if gold < cost then
		return nil, "NotEnoughGold"
	end
	return gold - cost, nil
end

-- Problems in the recipes (empty when they are fine): every recipe makes a known Core, uses
-- known materials in whole amounts above 0, costs a whole amount of Gold from 0 and costs
-- something; `order` lists every recipe exactly once.
function CraftRules.check(
	recipes: { [string]: Recipe },
	order: { string },
	cores: { [string]: any },
	materials: { [string]: any }
): { string }
	local problems = {}
	for coreType, recipe in recipes do
		if cores[coreType] == nil then
			table.insert(problems, `CoreRecipes.{coreType}: unknown Core`)
		end
		local costsMaterials = false
		for materialType, amount in recipe.Materials do
			costsMaterials = true
			if materials[materialType] == nil then
				table.insert(problems, `CoreRecipes.{coreType}: unknown material {materialType}`)
			end
			if not isWhole(amount, 1) then
				table.insert(problems, `CoreRecipes.{coreType}.{materialType}: must be a whole number above 0`)
			end
		end
		if not isWhole(recipe.Gold, 0) then
			table.insert(problems, `CoreRecipes.{coreType}.Gold: must be a whole number from 0`)
		elseif not costsMaterials and recipe.Gold == 0 then
			table.insert(problems, `CoreRecipes.{coreType}: costs nothing`)
		end
	end
	local listed: { [string]: boolean } = {}
	for _, coreType in order do
		if listed[coreType] then
			table.insert(problems, `RecipeOrder: {coreType} is listed twice`)
		elseif recipes[coreType] == nil then
			table.insert(problems, `RecipeOrder: {coreType} has no recipe`)
		end
		listed[coreType] = true
	end
	for coreType in recipes do
		if not listed[coreType] then
			table.insert(problems, `RecipeOrder: {coreType} is missing`)
		end
	end
	return problems
end

return CraftRules
