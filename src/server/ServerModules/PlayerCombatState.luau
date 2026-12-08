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
]]

local PlayerCombatState = {}

local invulnerableUntil: { [Player]: number } = {}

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

function PlayerCombatState.setMana(player: Player, mana: number)
	local clamped = math.clamp(mana, 0, PlayerCombatState.getMaxMana(player))
	if clamped ~= PlayerCombatState.getMana(player) then
		player:SetAttribute("Mana", clamped)
	end
end

function PlayerCombatState.forget(player: Player)
	invulnerableUntil[player] = nil
end

return PlayerCombatState
