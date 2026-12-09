--!strict
--[[
	EconomyConfig (shared)
	Roblox path: ReplicatedStorage.Shared.Config.EconomyConfig (ModuleScript)
	File:        src/shared/Config/EconomyConfig.luau

	Gold and the Market (GDD §17.8, §24, P5-M1). Players sell crafting materials at the Market
	in the Hunter Hub for Gold. The client reads this to show prices; the server decides every
	sale (CraftingService). Every name and number is a placeholder to tune in playtests.

	  CurrencyName   what the HUD and screens call Gold
	  MaxGold        most Gold a player can hold; a sale that would pass it is refused
	  SellPrices     material type (an ItemConfig.Materials key) → Gold for one
	  MaxSellAmount  most of one material sold in one request
	  MarketRange    how close (studs) to the Market counter a player must stand to sell; a bit
	                 more than the prompt's reach, so a player at the edge of it is not refused

	tests/SellRules.spec.luau checks this file against ItemConfig.
]]

local EconomyConfig = {}

EconomyConfig.CurrencyName = "Gold"
EconomyConfig.MaxGold = 10_000_000

EconomyConfig.SellPrices = table.freeze({
	MagicStone = 5,
	MonsterRemains = 8,
} :: { [string]: number })

EconomyConfig.MaxSellAmount = 9999

-- The Market's ProximityPrompt reaches 10 studs (CraftingService).
EconomyConfig.MarketRange = 16

return table.freeze(EconomyConfig)
