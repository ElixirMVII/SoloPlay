--!strict
--[[
	EconomyConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.EconomyConfig (ModuleScript)
	File:        src/shared/Config/EconomyConfig.luau

	Gold, the Market and the Forge (GDD §17.8, §24). Players sell crafting materials at the
	Market in the Hunter Hub for Gold (P5-M1) and craft Monster Cores at the Forge (P5-M2). The
	client reads this to show prices and costs; the server decides every sale and every craft
	(CraftingService). Every name and number is a placeholder to tune in playtests.

	  CurrencyName   what the HUD and screens call Gold
	  MaxGold        most Gold a player can hold; a sale that would pass it is refused
	  SellPrices     material type (an ItemConfig.Materials key) → Gold for one
	  MaxSellAmount  most of one material sold in one request
	  MarketRange    how close (studs) to the Market counter a player must stand to sell; a bit
	                 more than the prompt's reach, so a player at the edge of it is not refused
	  CoreRecipes    Core type (a CoreConfig.Cores key) → what crafting one costs: Materials
	                 (material type → amount) and Gold (P5-M2)
	  RecipeOrder    the order the Forge screen lists the recipes in
	  ForgeRange     like MarketRange, for the Forge's anvil
	  RerollGold     Gold to re-roll the quality of the socketed Core at the Forge (P5-M3)

	P6-M9: Rift Crystal (only from the C Rank Gate) sells for more, and the Bastion Core's
	recipe needs it, so the C Gate is the way to the fourth Core.

	tests/SellRules.spec.luau and tests/CraftRules.spec.luau check this file against ItemConfig
	and CoreConfig.
]]

export type Recipe = {
	Materials: { [string]: number },
	Gold: number,
}

local EconomyConfig = {}

EconomyConfig.CurrencyName = "Gold"
EconomyConfig.MaxGold = 10_000_000

EconomyConfig.SellPrices = table.freeze({
	MagicStone = 5,
	MonsterRemains = 8,
	RiftCrystal = 25, -- P6-M9
} :: { [string]: number })

EconomyConfig.MaxSellAmount = 9999

-- The Market's ProximityPrompt reaches 10 studs (CraftingService).
EconomyConfig.MarketRange = 16

-- P5-M2: every Core costs the same for now (about 3–4 D runs of materials, GDD §17.8).
local ANY_CORE: Recipe = table.freeze({
	Materials = table.freeze({ MagicStone = 9, MonsterRemains = 6 } :: { [string]: number }),
	Gold = 60,
})

EconomyConfig.CoreRecipes = table.freeze({
	EchoCore = ANY_CORE,
	EmberCore = ANY_CORE,
	QuakeCore = ANY_CORE,
	-- P6-M9: about 2–3 C runs of Rift Crystal, and more of everything else.
	BastionCore = table.freeze({
		Materials = table.freeze({ MagicStone = 12, MonsterRemains = 8, RiftCrystal = 4 } :: { [string]: number }),
		Gold = 120,
	}),
} :: { [string]: Recipe })

EconomyConfig.RecipeOrder = table.freeze({ "EchoCore", "EmberCore", "QuakeCore", "BastionCore" })

-- The Forge's ProximityPrompt reaches 10 studs too.
EconomyConfig.ForgeRange = 16

-- P5-M3: cheaper than a new Core (60 Gold and materials), so trying for a better roll is the
-- main Gold sink after the first Cores.
EconomyConfig.RerollGold = 40

return table.freeze(EconomyConfig)
