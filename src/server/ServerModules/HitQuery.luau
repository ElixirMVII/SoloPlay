--!strict
--[[
	HitQuery (server)
	Roblox path: ServerScriptService.ServerModules.HitQuery (ModuleScript)
	File:        src/server/ServerModules/HitQuery.luau

	Server-side hit detection (GDD §7.5). The server looks for enemy parts inside an area
	around the attacker's SERVER position; the client never says what it hit.

	Returns each combatant at most once, only if it is alive and in the given context.
	Phase 1 only searches Workspace.Runtime.Enemies (players cannot hit players).
]]

local ServerScriptService = game:GetService("ServerScriptService")

local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)

type Combatant = CombatantRegistry.Combatant

local HitQuery = {}

local searchFolders: { Instance } = {}

-- Called once by EnemyService when it has created Workspace.Runtime.Enemies.
function HitQuery.setSearchFolders(folders: { Instance })
	searchFolders = folders
end

local function collect(parts: { BasePart }, contextId: string): { Combatant }
	local found: { [Combatant]: boolean } = {}
	local results: { Combatant } = {}
	for _, part in parts do
		local record = CombatantRegistry.fromPart(part)
		if record and not found[record] and record.Alive and record.ContextId == contextId then
			found[record] = true
			table.insert(results, record)
		end
	end
	return results
end

local function makeParams(): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = searchFolders
	return params
end

-- A box: `cframe` is the box centre and facing, `size` is width, height, depth.
function HitQuery.box(cframe: CFrame, size: Vector3, contextId: string): { Combatant }
	return collect(workspace:GetPartBoundsInBox(cframe, size, makeParams()), contextId)
end

-- A sphere around `position` (for area skills, M6).
function HitQuery.radius(position: Vector3, radius: number, contextId: string): { Combatant }
	return collect(workspace:GetPartBoundsInRadius(position, radius, makeParams()), contextId)
end

return HitQuery
