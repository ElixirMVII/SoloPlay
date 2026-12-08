--!strict
--[[
	TargetValidator (server)
	Roblox path: ServerScriptService.ServerModules.TargetValidator (ModuleScript)
	File:        src/server/ServerModules/TargetValidator.luau

	Checks a target id that came from a client (GDD §7.5, §14.5). The target must:
	  1. exist (a known CombatantId)
	  2. be alive
	  3. be in the attacker's context (same arena / same dungeon session)
	  4. be within range of the attacker's position on the SERVER, plus a small tolerance
	Returns the record, or nil and the reason.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)

local TargetValidator = {}

function TargetValidator.check(
	targetId: unknown,
	attackerContextId: string,
	attackerPosition: Vector3,
	maxRange: number
): (CombatantRegistry.Combatant?, string?)
	local target = CombatantRegistry.get(targetId)
	if not target then
		return nil, "UnknownTarget"
	end
	if not target.Alive then
		return nil, "TargetDead"
	end
	if target.ContextId ~= attackerContextId then
		return nil, "WrongContext"
	end
	local distance = (CombatantRegistry.positionOf(target) - attackerPosition).Magnitude
	if distance > maxRange then
		return nil, "TargetOutOfRange"
	end
	return target, nil
end

return TargetValidator
