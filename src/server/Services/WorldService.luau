--!strict
--[[
	WorldService (server)
	Roblox path: ServerScriptService.Services.WorldService (ModuleScript)
	File:        src/server/Services/WorldService.luau

	The overworld (GDD §5.1, P4-M1). Workspace.Overworld is a graybox region south of the test
	arena: the Hunter Hub (safe zone, spawn), a road, and the Outskirts (Grunts and a Gate).

	  - Reads the invisible boxes in Workspace.Overworld.Areas once at startup. Each has an
	    AreaName attribute (shown on the HUD) and a Safe attribute. The rules are in
	    Shared.World.WorldRules; the boxes must not be rotated (a warning names any that are).
	  - Every player (re)spawns at Workspace.Overworld.HubSpawn (Player.RespawnLocation).
	  - WorldConfig.AreaUpdateRate times a second it sets two player attributes from the
	    character's position: AreaName (the area's name, "" outside every area) and SafeZone
	    (true in a safe area). Clients only read them: the HUD label, and the client skips
	    attacks it knows would be refused.
	  - In a safe area nobody fights. The server checks the position at that moment, not the
	    attribute: CombatService refuses attacks and skills (Reason "SafeZone"; dodging is
	    allowed), and EnemyService neither targets nor hits a player there.

	Nothing here trusts the client: the areas are server data and positions come from the
	server's view of the character.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local WorldRules = require(ReplicatedStorage.Shared.World.WorldRules)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

-- How far from straight a box may be turned before it counts as rotated.
local STRAIGHT_DOT = 0.999

local areas: { WorldRules.Area } = {}
local hubSpawn: SpawnLocation? = nil
local shownArea: { [Player]: string } = {}
local updateTimer = 0

local areaChanged: Signal.Signal<Player, string> = Signal.new()

local WorldService = {}

-- Fires when a player's area changes: (player, areaName). areaName is "" outside every area.
WorldService.AreaChanged = areaChanged

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- True if nobody may fight at `position` (it is in a safe area).
function WorldService:IsSafePosition(position: Vector3): boolean
	return WorldRules.isSafe(areas, position.X, position.Y, position.Z)
end

-- True if the player's character stands in a safe area now.
function WorldService:IsInSafeZone(player: Player): boolean
	local root = rootOf(player)
	return root ~= nil and WorldService:IsSafePosition(root.Position)
end

-- The name of the area at `position`, or nil outside every area.
function WorldService:GetAreaName(position: Vector3): string?
	local area = WorldRules.areaAt(areas, position.X, position.Y, position.Z)
	return if area then area.Name else nil
end

local function readAreas(folder: Instance)
	for _, box in folder:GetChildren() do
		if box:IsA("BasePart") then
			local name = box:GetAttribute("AreaName")
			local safe = box:GetAttribute("Safe") == true
			local cframe = box.CFrame
			if
				cframe.RightVector:Dot(Vector3.xAxis) < STRAIGHT_DOT
				or cframe.UpVector:Dot(Vector3.yAxis) < STRAIGHT_DOT
			then
				warn(`[VOIDRA][World] Area {box.Name} is rotated; it is used as if it were not`)
			end
			local position, size = cframe.Position, box.Size
			local area = if type(name) == "string" and name ~= ""
				then WorldRules.fromBox(name, safe, position.X, position.Y, position.Z, size.X, size.Y, size.Z)
				else nil
			if area then
				table.insert(areas, area)
			else
				warn(`[VOIDRA][World] Area {box.Name}: needs an AreaName attribute and a size above 0`)
			end
		end
	end
end

local function setSpawn(player: Player)
	if hubSpawn then
		player.RespawnLocation = hubSpawn
	end
end

local function updateAreas(deltaTime: number)
	updateTimer += deltaTime
	if updateTimer < 1 / WorldConfig.AreaUpdateRate then
		return
	end
	updateTimer = 0
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local area = if root then WorldRules.areaAt(areas, root.Position.X, root.Position.Y, root.Position.Z) else nil
		local name = if area then area.Name else ""
		local safe = area ~= nil and area.Safe
		if player:GetAttribute("SafeZone") ~= safe then
			player:SetAttribute("SafeZone", safe)
		end
		if shownArea[player] ~= name then
			shownArea[player] = name
			player:SetAttribute("AreaName", name)
			areaChanged:Fire(player, name)
		end
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function WorldService:Init() end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function WorldService:Start()
	Players.PlayerAdded:Connect(setSpawn)
	Players.PlayerRemoving:Connect(function(player: Player)
		shownArea[player] = nil
	end)

	local overworld = workspace:WaitForChild("Overworld", WorldConfig.WaitSeconds)
	if not overworld then
		warn("[VOIDRA][World] Workspace.Overworld not found; no areas or Hub spawn")
		return
	end
	local areaFolder = overworld:FindFirstChild("Areas")
	if areaFolder then
		readAreas(areaFolder)
	else
		warn("[VOIDRA][World] Workspace.Overworld.Areas not found; there is no safe zone")
	end
	local spawn = overworld:FindFirstChild("HubSpawn")
	if spawn and spawn:IsA("SpawnLocation") then
		hubSpawn = spawn
	else
		warn("[VOIDRA][World] Workspace.Overworld.HubSpawn (a SpawnLocation) not found")
	end
	for _, player in Players:GetPlayers() do
		setSpawn(player)
	end
	print(`[VOIDRA][World] Read {#areas} area(s)`)

	RunService.Heartbeat:Connect(updateAreas)
end

return WorldService
