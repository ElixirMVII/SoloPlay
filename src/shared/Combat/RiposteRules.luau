--!strict
--[[
	RiposteRules (shared, pure logic: no Roblox services, so Lune can test it)
	Roblox path: ReplicatedStorage.Shared.Combat.RiposteRules (ModuleScript)
	File:        src/shared/Combat/RiposteRules.luau

	The Duelist's passive, Riposte (GDD §17.9, P6-M3). An enemy hit that lands during the
	player's dodge (EnemyService.PlayerEvaded) opens a window; the next sword swing that hits
	something deals more damage and closes the window. A swing that hits nothing keeps it open.
	CombatService runs these on the server with os.clock() times; the HUD uses `remaining`
	with the server time in the "RiposteUntil" player attribute.

	  local untilTime = RiposteRules.openUntil(os.clock(), ClassConfig.Riposte)
	  if RiposteRules.isOpen(untilTime, os.clock()) then
	      damage = RiposteRules.damage(damage, ClassConfig.Riposte)
	  end
]]

local RiposteRules = {}

export type Config = {
	WindowSeconds: number,
	DamageBonus: number,
}

-- When a window opened at `now` closes.
function RiposteRules.openUntil(now: number, config: Config): number
	return now + config.WindowSeconds
end

-- Whether the window that closes at `untilTime` (nil = none) is still open at `now`.
function RiposteRules.isOpen(untilTime: number?, now: number): boolean
	return untilTime ~= nil and now <= untilTime
end

-- Seconds left in the window, 0 when it is closed (for the HUD).
function RiposteRules.remaining(untilTime: number?, now: number): number
	if untilTime == nil then
		return 0
	end
	return math.max(untilTime - now, 0)
end

-- A sword hit's damage with the Riposte bonus, rounded to a whole number and never less than
-- the hit without it.
function RiposteRules.damage(base: number, config: Config): number
	return math.max(math.floor(base * (1 + config.DamageBonus) + 0.5), base)
end

-- What is wrong with the config, if anything (shown as warnings at startup and in tests).
function RiposteRules.checkConfig(config: Config): { string }
	local problems: { string } = {}
	local window = config.WindowSeconds
	if type(window) ~= "number" or window ~= window or window <= 0 or window > 10 then
		table.insert(problems, "Riposte.WindowSeconds must be more than 0 and at most 10")
	end
	local bonus = config.DamageBonus
	if type(bonus) ~= "number" or bonus ~= bonus or bonus <= 0 or bonus > 5 then
		table.insert(problems, "Riposte.DamageBonus must be more than 0 and at most 5")
	end
	return problems
end

return RiposteRules
