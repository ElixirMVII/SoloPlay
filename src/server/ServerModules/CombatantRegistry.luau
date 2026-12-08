--!strict
--[[
	CombatantRegistry (server)
	Roblox path: ServerScriptService.ServerModules.CombatantRegistry (ModuleScript)
	File:        src/server/ServerModules/CombatantRegistry.luau

	The server's list of things that can be hit (GDD §14.2). Each one gets a short id such as
	"E1". The id is the only thing a client may send to name a target (CombatAction targetId).
	Phase 1: enemies only. Players and bots are added in later phases.

	The record is the server's truth. The model gets copies as attributes so clients can show
	them (CombatantId, ContextId, Health, MaxHealth). Clients cannot change server values:
	attribute changes made on a client never reach the server.

	Who changes what: EnemyService registers enemies and changes their health.
	CombatService, TargetValidator and HitQuery only read.
]]

export type Combatant = {
	Id: string,
	Kind: "Enemy",
	EnemyType: string,
	Model: Model,
	ContextId: string,
	MaxHealth: number,
	Health: number,
	Alive: boolean,
}

local CombatantRegistry = {}

local nextNumber = 0
local byId: { [string]: Combatant } = {}
local byModel: { [Model]: Combatant } = {}

-- Adds an enemy model. Returns its record.
function CombatantRegistry.registerEnemy(
	model: Model,
	enemyType: string,
	contextId: string,
	maxHealth: number
): Combatant
	assert(byModel[model] == nil, "model is already registered")
	nextNumber += 1
	local record: Combatant = {
		Id = "E" .. nextNumber,
		Kind = "Enemy",
		EnemyType = enemyType,
		Model = model,
		ContextId = contextId,
		MaxHealth = maxHealth,
		Health = maxHealth,
		Alive = true,
	}
	byId[record.Id] = record
	byModel[model] = record

	model:SetAttribute("CombatantId", record.Id)
	model:SetAttribute("ContextId", contextId)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Health", maxHealth)
	return record
end

function CombatantRegistry.unregister(record: Combatant)
	byId[record.Id] = nil
	byModel[record.Model] = nil
end

-- Looks up a record by id. Safe to call with any value a client sent.
function CombatantRegistry.get(id: unknown): Combatant?
	if type(id) ~= "string" then
		return nil
	end
	return byId[id :: string]
end

-- Finds the record for a part that belongs to a combatant's model (for hit detection).
function CombatantRegistry.fromPart(part: BasePart): Combatant?
	local current: Instance? = part.Parent
	while current do
		if current:IsA("Model") then
			local record = byModel[current]
			if record then
				return record
			end
		end
		current = current.Parent
	end
	return nil
end

-- The point used for range checks.
function CombatantRegistry.positionOf(record: Combatant): Vector3
	return record.Model:GetPivot().Position
end

return CombatantRegistry
