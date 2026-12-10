--!strict
--[[
	PlayerCombatState (server)
	Roblox path: ServerScriptService.ServerModules.PlayerCombatState (ModuleScript)
	File:        src/server/ServerModules/PlayerCombatState.luau

	Combat facts about players that more than one service needs:
	  - dodge invulnerability ("i-frames"): CombatService opens the window when it accepts a
	    dodge; EnemyService checks it before an enemy hit damages a player.
	  - mana: kept in the player's "Mana" and "MaxMana" attributes. Only the server's value
	    counts; a client that changes its own copy changes nothing on the server.
	  - attributes (P2-M3): STR, VIT, AGI, INT player attributes, set only by
	    ProgressionService from the saved profile. CombatService reads them for damage and
	    cooldowns.
	  - equipment totals (P2-M4): Attack and Defense player attributes, set only by
	    InventoryService. CombatService adds Attack to sword hits; EnemyService takes Defense
	    off enemy hits.
	  - context (GDD §14.5, M7): the player's "ContextId" attribute, set only by the server.
	    Players act only on enemies in the same context. Phase 1 puts everyone in "TestArena";
	    the M7 test moves a player to "OtherContext" with the server Command Bar.
	    P3a-M1: DungeonService moves players into a run's context and back with setContext.
	  - socketed Monster Core (P4-M4): the "Core" player attribute (a CoreConfig key, or nil),
	    set only by InventoryService. CombatService applies its effect; PowerService adds its
	    Power. P5-M3: its quality is the "CoreQuality" attribute (a whole percent, or nil).
	  - class (P6-M3): the "Class" player attribute (a ClassConfig key), set only by
	    ClassService. CombatService gives the class's passive (the Duelist's Riposte).
	  - downed (P3b-M3): set only by ReviveService. A downed player cannot act
	    (CombatService refuses) and enemies ignore them (EnemyService). Mirrored in the
	    player's "Downed" attribute so every client can show it.
	  - skill shield (P6-M9): CombatService gives one when a skill is used with the Bastion
	    Core (CoreRules.skillShield); EnemyService takes enemy hits from it first (absorbHit).
	    Its points are mirrored in the player's "SkillShield" attribute (nil when there is
	    none) for the HUD. A shield ends at its time even if no hit used it up: absorbHit
	    ignores an old shield, and CombatService calls clearShieldIfOver when it should end.
]]

local PlayerCombatState = {}

type Shield = { amount: number, untilTime: number }

local invulnerableUntil: { [Player]: number } = {}
local downed: { [Player]: boolean } = {}
local shields: { [Player]: Shield } = {}

function PlayerCombatState.setInvulnerableUntil(player: Player, time: number)
	invulnerableUntil[player] = time
end

-- `now` uses the same clock as setInvulnerableUntil (os.clock on the server).
function PlayerCombatState.isInvulnerable(player: Player, now: number): boolean
	local untilTime = invulnerableUntil[player]
	return untilTime ~= nil and now < untilTime
end

function PlayerCombatState.getMana(player: Player): number
	local mana = player:GetAttribute("Mana")
	return if type(mana) == "number" then mana else 0
end

function PlayerCombatState.getMaxMana(player: Player): number
	local maxMana = player:GetAttribute("MaxMana")
	return if type(maxMana) == "number" then maxMana else 0
end

-- Sets the max (it grows with level, P2-M2). Mana above the new max is cut down to it.
function PlayerCombatState.setMaxMana(player: Player, maxMana: number)
	if player:GetAttribute("MaxMana") ~= maxMana then
		player:SetAttribute("MaxMana", maxMana)
	end
	PlayerCombatState.setMana(player, PlayerCombatState.getMana(player))
end

function PlayerCombatState.setMana(player: Player, mana: number)
	local clamped = math.clamp(mana, 0, PlayerCombatState.getMaxMana(player))
	if clamped ~= PlayerCombatState.getMana(player) then
		player:SetAttribute("Mana", clamped)
	end
end

-- A whole-number stat the server keeps as a player attribute: "STR", "VIT", "AGI", "INT",
-- "Attack", "Defense". 0 before the profile has loaded or if the value is not a whole number
-- of at least 0.
function PlayerCombatState.getAttributePoints(player: Player, name: string): number
	local value = player:GetAttribute(name)
	if type(value) == "number" and value >= 0 and value % 1 == 0 then
		return value
	end
	return 0
end

-- The type of the player's socketed Core (a CoreConfig key the server set), or nil.
function PlayerCombatState.getCore(player: Player): string?
	local core = player:GetAttribute("Core")
	return if type(core) == "string" and core ~= "" then core else nil
end

-- The player's class as ClassService set it (P6-M3), or nil before the profile has loaded.
function PlayerCombatState.getClass(player: Player): string?
	local class = player:GetAttribute("Class")
	return if type(class) == "string" and class ~= "" then class else nil
end

-- The quality of the player's socketed Core (P5-M3) as the server set it, or nil. Callers
-- check it with CoreRules.quality, which gives the base quality for nil or a bad value.
function PlayerCombatState.getCoreQuality(player: Player): number?
	local quality = player:GetAttribute("CoreQuality")
	return if type(quality) == "number" then quality else nil
end

-- The player's context, or `default` if the server has not set one (or set a non-string).
function PlayerCombatState.getContext(player: Player, default: string): string
	local contextId = player:GetAttribute("ContextId")
	return if type(contextId) == "string" and contextId ~= "" then contextId else default
end

-- Moves the player to another context. Only DungeonService (P3a-M1) and CombatService (on
-- join) call this.
function PlayerCombatState.setContext(player: Player, contextId: string)
	if player:GetAttribute("ContextId") ~= contextId then
		player:SetAttribute("ContextId", contextId)
	end
end

function PlayerCombatState.isDowned(player: Player): boolean
	return downed[player] == true
end

-- Only ReviveService calls this (P3b-M3).
function PlayerCombatState.setDowned(player: Player, isDowned: boolean)
	downed[player] = if isDowned then true else nil
	local value = if isDowned then true else nil
	if player:GetAttribute("Downed") ~= value then
		player:SetAttribute("Downed", value)
	end
end

local function showShield(player: Player, amount: number)
	local value = if amount > 0 then amount else nil
	if player:GetAttribute("SkillShield") ~= value then
		player:SetAttribute("SkillShield", value)
	end
end

-- P6-M9: a shield of `amount` points until `untilTime` (the os.clock clock), in place of any
-- shield the player had (shields do not add up).
function PlayerCombatState.setShield(player: Player, amount: number, untilTime: number)
	if not (amount > 0 and amount < math.huge) then
		return
	end
	shields[player] = { amount = amount, untilTime = untilTime }
	showShield(player, amount)
end

-- The shield points the player has at `now` (0 when none or it has ended).
function PlayerCombatState.getShield(player: Player, now: number): number
	local shield = shields[player]
	if shield and now < shield.untilTime then
		return shield.amount
	end
	return 0
end

-- Takes an enemy hit of `damage` (after Defense) from the player's shield first. Returns the
-- damage left for the player's health (0 when the shield took all of it).
function PlayerCombatState.absorbHit(player: Player, damage: number, now: number): number
	local shield = shields[player]
	if not shield or not (damage > 0) then
		return damage
	end
	if now >= shield.untilTime then
		shields[player] = nil
		showShield(player, 0)
		return damage
	end
	if damage < shield.amount then
		shield.amount -= damage
		showShield(player, shield.amount)
		return 0
	end
	shields[player] = nil
	showShield(player, 0)
	return damage - shield.amount
end

-- Removes the player's shield if it has ended by `now` (a newer shield that lasts longer is
-- kept).
function PlayerCombatState.clearShieldIfOver(player: Player, now: number)
	local shield = shields[player]
	if shield and now >= shield.untilTime then
		shields[player] = nil
		showShield(player, 0)
	end
end

function PlayerCombatState.forget(player: Player)
	invulnerableUntil[player] = nil
	downed[player] = nil
	shields[player] = nil
end

return PlayerCombatState
