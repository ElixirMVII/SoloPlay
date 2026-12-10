--!strict
--[[
	CoreConfig
	Roblox path: ReplicatedStorage.Shared.Config.CoreConfig (ModuleScript)
	File:        src/shared/Config/CoreConfig.luau

	Monster Cores (GDD §24, §29). A Core is socketed into the weapon and changes how it plays,
	not only its numbers. P4-M3 gives the first one (EchoCore) for clearing the Tutorial Gate,
	exactly once. P4-M4: three Cores, socketing (one socket) and their effects. P5-M2: every
	Core can be crafted at the Forge (recipes in EconomyConfig.CoreRecipes). P5-M3: each owned
	Core has a quality (MinQuality to MaxQuality percent) that scales the numbers below.
	P6-M9: a fourth Core (BastionCore) whose recipe needs Rift Crystal from the C Rank Gate.

	Cores are owned like items: the profile keeps { Id, Type, Quality } (ProfileSchema version
	3; Quality from version 5) and Type is a key here. Only the server grants Cores
	(InventoryService:GrantCore) and only the server applies their effects (CombatService). The
	client reads this file to show names and numbers. Names are placeholders until the story is
	written. Plain data only (no Roblox types), so the Lune tests can load it;
	Shared.Inventory.CoreRules checks it.

	Effects (each Core has one; CombatService applies it while the Core is socketed):
	  DodgeMana  a dodge that avoids an enemy hit gives Mana back, once per dodge.
	  BurnArea   Spin Slash leaves a burning circle (Radius) for Seconds: every TickSeconds,
	             each enemy inside takes Damage (raised by INT like the skill).
	  Shockwave  the last hit of the sword combo also hits a strip Width wide and Length long in
	             front of the normal hit box, for DamageScale × that hit's damage. An enemy the
	             hit already struck is not hit again.
	  SkillShield (P6-M9) using a skill (Spin Slash or Lunge) gives a shield of Shield points
	             for Seconds. Enemy hits take from the shield first (after Defense). A new
	             skill sets the shield again (it does not add up).

	Quality (P5-M3) scales Power and the strength of each effect: DodgeMana's Mana, BurnArea's
	Damage and Radius, Shockwave's DamageScale and Length, SkillShield's Shield. Timings and
	widths stay the same.
]]

export type Effect = "DodgeMana" | "BurnArea" | "Shockwave" | "SkillShield"

export type Core = {
	DisplayName: string,
	Description: string, -- what it does, shown to players
	Effect: Effect,
	-- Power a socketed Core adds (GDD §6.4).
	Power: number,
	-- DodgeMana
	Mana: number?,
	-- BurnArea
	Radius: number?,
	Seconds: number?,
	TickSeconds: number?,
	Damage: number?,
	-- Shockwave
	Width: number?,
	Length: number?,
	DamageScale: number?,
	-- SkillShield (P6-M9; it uses Seconds above too)
	Shield: number?,
}

local CoreConfig = {}

-- Most Cores one player can own (gameplay limit; ProfileSchema.MAX_CORES is the safety limit).
CoreConfig.MaxCores = 50

local cores: { [string]: Core } = {
	-- The first Monster Core (P4-M3), from the Tutorial Gate.
	EchoCore = table.freeze({
		DisplayName = "Echo Core",
		Description = "A well-timed dodge restores mana.",
		Effect = "DodgeMana" :: Effect,
		Power = 20,
		Mana = 15,
	}),
	-- P4-M4. Crafted at the Forge (P5-M2).
	EmberCore = table.freeze({
		DisplayName = "Ember Core",
		Description = "Spin Slash leaves a burning area.",
		Effect = "BurnArea" :: Effect,
		Power = 20,
		Radius = 9,
		Seconds = 3,
		TickSeconds = 0.5,
		Damage = 4,
	}),
	-- P4-M4. Crafted at the Forge (P5-M2).
	QuakeCore = table.freeze({
		DisplayName = "Quake Core",
		Description = "The last hit of the combo sends a shockwave forward.",
		Effect = "Shockwave" :: Effect,
		Power = 20,
		Width = 6,
		Length = 14,
		DamageScale = 0.5,
	}),
	-- P6-M9. Crafted at the Forge with Rift Crystal from the C Rank Gate.
	BastionCore = table.freeze({
		DisplayName = "Bastion Core",
		Description = "Using a skill gives a short shield.",
		Effect = "SkillShield" :: Effect,
		Power = 25,
		Shield = 20,
		Seconds = 4,
	}),
}
CoreConfig.Cores = table.freeze(cores)

-- Display order in lists.
CoreConfig.Order = table.freeze({ "EchoCore", "EmberCore", "QuakeCore", "BastionCore" })

-- P5-M3: every owned Core has a quality, a whole percent that scales its effect's strength
-- and its Power (CoreRules.scaled). Crafted and re-rolled Cores roll from MinQuality to
-- MaxQuality; the tutorial's Echo Core and Cores saved before P5-M3 have BaseQuality.
CoreConfig.MinQuality = 90
CoreConfig.MaxQuality = 110
CoreConfig.BaseQuality = 100

-- Server only: how the burning area and the shockwave look (RGB 0-255), and how long the
-- shockwave stays visible (seconds).
CoreConfig.Look = table.freeze({
	BurnColor = table.freeze({ 255, 120, 40 }),
	ShockwaveColor = table.freeze({ 220, 190, 130 }),
	ShockwaveShowSeconds = 0.3,
})

return table.freeze(CoreConfig)
