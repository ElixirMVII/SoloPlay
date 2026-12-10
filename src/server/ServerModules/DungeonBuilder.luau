--!strict
--[[
	DungeonBuilder (server)
	Roblox path: ServerScriptService.ServerModules.DungeonBuilder (ModuleScript)
	File:        src/server/ServerModules/DungeonBuilder.luau

	Builds the graybox pieces of Phase 3a in code (GDD §5.2, §9):
	  buildGate(marker, ...)       the Gate portal in the test arena, with its ProximityPrompts
	                               (Enter, and Bots since P3c-M1)
	  buildArea(dungeon, origin)   one run's rooms and corridors, the exit portal in the first
	                               room, and where each enemy stands
	                               P3a-M2: a sealed door on the far side of every room with
	                               enemies (DungeonBuilder.openDoor opens it)
	  buildFinalExit(area)         P3a-M2: an exit portal in the last room once a run is cleared
	  sealEntrance(area, index)    P3a-M3: closes the way into a room (the boss arena) while
	                               the boss fights; openEntrance opens it again
	  setRuleSign(panel, text)     P5-M5: a second sign above a Gate with its special rule

	It only builds. DungeonService decides who may enter and what happens in a run.
	When real art exists, areas can become templates in ServerStorage (GDD §5.2).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DungeonConfig = require(ReplicatedStorage.Shared.Config.DungeonConfig)
local DungeonRules = require(ReplicatedStorage.Shared.Dungeon.DungeonRules)

export type EnemySpot = {
	Type: string,
	GroundPosition: Vector3,
	Facing: Vector3, -- a point the enemy looks towards when it spawns
}

export type RoomArea = {
	Name: string,
	Centre: Vector3, -- on the floor
	Size: Vector3, -- inside the walls (Y is the wall height)
	Enemies: { EnemySpot },
	Door: BasePart?, -- the sealed door on the far side (P3a-M2); nil when open or none
	Entrance: BasePart?, -- the door sealing the way in (P3a-M3, boss arena); nil when open
}

export type Area = {
	Model: Model,
	EntryCFrame: CFrame, -- where players appear (a character's root)
	ExitPrompt: ProximityPrompt,
	ExitPanel: BasePart, -- the exit portal's panel (for the server's distance check)
	Rooms: { RoomArea },
}

export type Gate = {
	Model: Model,
	Prompt: ProximityPrompt,
	BotsPrompt: ProximityPrompt, -- chooses 0-2 bot companions (P3c-M1)
	Panel: BasePart, -- the portal's panel (for the server's distance check)
	ReturnCFrame: CFrame, -- where players appear when they come back (a character's root)
}

local FLOOR_COLOR = Color3.fromRGB(70, 72, 82)
local WALL_COLOR = Color3.fromRGB(105, 108, 120)
local CORRIDOR_COLOR = Color3.fromRGB(60, 62, 70)
local FRAME_COLOR = Color3.fromRGB(40, 40, 48)
local GATE_COLOR = Color3.fromRGB(150, 90, 255)
local EXIT_COLOR = Color3.fromRGB(90, 200, 255)
local DOOR_COLOR = Color3.fromRGB(150, 40, 50)
local DOOR_OPEN_SECONDS = 1
-- A character's root stands about this high above the ground.
local ROOT_HEIGHT = 3.5

local DungeonBuilder = {}

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A see-through part players can walk through and that hits and sight lines ignore.
local function makeGhost(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function keyCode(name: string): Enum.KeyCode
	local ok, value = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	assert(ok and typeof(value) == "EnumItem", `[VOIDRA][Dungeon] unknown key "{name}" in DungeonConfig.Gate`)
	return value :: Enum.KeyCode
end

-- `keys` picks the prompt's buttons: "Main" (enter, leave) or "Bots" (P3c-M1).
local function makePrompt(
	parent: BasePart,
	actionText: string,
	objectText: string,
	holdSeconds: number,
	keys: ("Main" | "Bots")?
)
	local config = DungeonConfig.Gate
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdSeconds
	prompt.MaxActivationDistance = config.PromptDistance
	prompt.RequiresLineOfSight = false
	if keys == "Bots" then
		prompt.KeyboardKeyCode = keyCode(config.BotsKeyboardKey)
		prompt.GamepadKeyCode = keyCode(config.BotsGamepadKey)
	else
		prompt.KeyboardKeyCode = keyCode(config.KeyboardKey)
		prompt.GamepadKeyCode = keyCode(config.GamepadKey)
	end
	prompt.Parent = parent
	return prompt
end

-- Two pillars, a top bar and a glowing panel. `base` is on the ground, facing -Z (forward).
local function buildPortal(name: string, base: CFrame, width: number, height: number, color: Color3): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local half = width / 2 + 1
	makePart("PillarLeft", Vector3.new(2, height, 2), base * CFrame.new(-half, height / 2, 0), FRAME_COLOR, model)
	makePart("PillarRight", Vector3.new(2, height, 2), base * CFrame.new(half, height / 2, 0), FRAME_COLOR, model)
	makePart("Top", Vector3.new(width + 4, 2, 2), base * CFrame.new(0, height + 1, 0), FRAME_COLOR, model)
	local panel = makePart("Panel", Vector3.new(width, height, 0.6), base * CFrame.new(0, height / 2, 0), color, model)
	panel.Material = Enum.Material.Neon
	panel.Transparency = 0.35
	makeGhost(panel)
	model.PrimaryPart = panel
	return model, panel
end

-- A sign above a portal.
local function addSign(adornee: BasePart, text: string, color: Color3)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Sign"
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.StudsOffset = Vector3.new(0, adornee.Size.Y / 2 + 3, 0)
	billboard.MaxDistance = 120
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = billboard
	billboard.Parent = adornee
end

-- P5-M5: a Gate's special rule, on a second sign above its first one ("RuleSign"). nil takes
-- the sign away.
local RULE_COLOR = Color3.fromRGB(255, 150, 60)
function DungeonBuilder.setRuleSign(panel: BasePart, text: string?)
	local old = panel:FindFirstChild("RuleSign")
	if old then
		old:Destroy()
	end
	if text == nil then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "RuleSign"
	billboard.Size = UDim2.fromOffset(220, 36)
	billboard.StudsOffset = Vector3.new(0, panel.Size.Y / 2 + 6.5, 0)
	billboard.MaxDistance = 120
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = RULE_COLOR
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = billboard
	billboard.Parent = panel
end

-- The Gate at a marker part in the test arena (P3a-M1). The marker's attribute
-- FacingDegrees turns the Gate (0 = facing -Z, 90 = facing -X).
function DungeonBuilder.buildGate(
	marker: BasePart,
	dungeonId: string,
	dungeon: DungeonConfig.Dungeon,
	rankName: string,
	minPower: number,
	parent: Instance
): Gate
	local degrees = marker:GetAttribute("FacingDegrees")
	local angle = if type(degrees) == "number" then math.rad(degrees) else 0
	local ground = marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)
	local base = CFrame.new(ground) * CFrame.Angles(0, angle, 0)

	local model, panel = buildPortal("Gate_" .. dungeonId, base, 10, 13, GATE_COLOR)
	-- Read by the Gate card on the client (display only; the server checks again on entry).
	panel:SetAttribute("GateName", dungeon.DisplayName)
	panel:SetAttribute("GateRank", rankName)
	panel:SetAttribute("GateMinPower", minPower)
	-- P6-M5: a Gate may also need a level and a Hunter rank (the server checks both).
	if dungeon.MinLevel then
		panel:SetAttribute("GateMinLevel", dungeon.MinLevel)
	end
	if dungeon.MinHunterRank then
		panel:SetAttribute("GateMinRank", dungeon.MinHunterRank)
	end
	local levelText = if dungeon.MinLevel then ` · Level {dungeon.MinLevel}+` else ""
	addSign(panel, `{rankName} Gate · Power {minPower}+{levelText}`, GATE_COLOR)
	local prompt = makePrompt(panel, "Enter", `{rankName} Gate`, DungeonConfig.Gate.EnterHoldSeconds)
	prompt.Name = "EnterPrompt"
	-- The client shows each player's own choice on this prompt (DungeonController).
	local botsPrompt = makePrompt(panel, "Bots", "Companions", 0, "Bots")
	botsPrompt.Name = "BotsPrompt"
	model.Parent = parent

	local returnPosition = (base * CFrame.new(0, ROOT_HEIGHT, -DungeonConfig.Gate.ReturnDistance)).Position
	return {
		Model = model,
		Prompt = prompt,
		BotsPrompt = botsPrompt,
		Panel = panel,
		ReturnCFrame = CFrame.lookAt(returnPosition, returnPosition + base.LookVector),
	}
end

-- A wall along X with an optional doorway of `gap` studs in the middle.
local function buildCrossWall(name: string, centre: Vector3, width: number, gap: number, parent: Instance)
	local build = DungeonConfig.Build
	local height, thickness = build.WallHeight, build.WallThickness
	if gap <= 0 then
		makePart(name, Vector3.new(width, height, thickness), CFrame.new(centre), WALL_COLOR, parent)
		return
	end
	local side = (width - gap) / 2
	local offset = gap / 2 + side / 2
	local size = Vector3.new(side, height, thickness)
	makePart(name .. "Left", size, CFrame.new(centre - Vector3.new(offset, 0, 0)), WALL_COLOR, parent)
	makePart(name .. "Right", size, CFrame.new(centre + Vector3.new(offset, 0, 0)), WALL_COLOR, parent)
end

local function buildRoom(
	room: DungeonConfig.Room,
	centre: Vector3,
	hasPrevious: boolean,
	hasNext: boolean,
	parent: Model
): BasePart?
	local build = DungeonConfig.Build
	local width, depth = room.Size.X, room.Size.Z
	local height, thickness, floorThickness = build.WallHeight, build.WallThickness, build.FloorThickness
	local folder = Instance.new("Folder")
	folder.Name = room.Name
	folder.Parent = parent

	-- The floor also runs under the walls, so the corners are closed.
	makePart(
		"Floor",
		Vector3.new(width + 2 * thickness, floorThickness, depth + 2 * thickness),
		CFrame.new(centre - Vector3.new(0, floorThickness / 2, 0)),
		FLOOR_COLOR,
		folder
	)
	local wallY = height / 2
	local sideSize = Vector3.new(thickness, height, depth + 2 * thickness)
	local sideX = width / 2 + thickness / 2
	makePart("WallLeft", sideSize, CFrame.new(centre + Vector3.new(-sideX, wallY, 0)), WALL_COLOR, folder)
	makePart("WallRight", sideSize, CFrame.new(centre + Vector3.new(sideX, wallY, 0)), WALL_COLOR, folder)

	local crossZ = depth / 2 + thickness / 2
	local doorway = build.CorridorWidth
	buildCrossWall(
		"WallBack",
		centre + Vector3.new(0, wallY, crossZ),
		width,
		if hasPrevious then doorway else 0,
		folder
	)
	buildCrossWall("WallFront", centre + Vector3.new(0, wallY, -crossZ), width, if hasNext then doorway else 0, folder)

	-- A room with enemies is sealed on its far side until they are all defeated (P3a-M2).
	if hasNext and #room.Enemies > 0 then
		local door = makePart(
			"Door",
			Vector3.new(doorway, height, thickness),
			CFrame.new(centre + Vector3.new(0, wallY, -crossZ)),
			DOOR_COLOR,
			folder
		)
		door.Material = Enum.Material.ForceField
		return door
	end
	return nil
end

-- The corridor between a room's front wall (fromZ) and the next room's back wall (toZ).
local function buildCorridor(name: string, x: number, y: number, fromZ: number, toZ: number, parent: Model)
	local build = DungeonConfig.Build
	local length = fromZ - toZ
	local midZ = (fromZ + toZ) / 2
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	makePart(
		"Floor",
		Vector3.new(build.CorridorWidth, build.FloorThickness, length),
		CFrame.new(x, y - build.FloorThickness / 2, midZ),
		CORRIDOR_COLOR,
		folder
	)
	local wallSize = Vector3.new(build.WallThickness, build.WallHeight, length)
	local wallX = build.CorridorWidth / 2 + build.WallThickness / 2
	local wallY = y + build.WallHeight / 2
	makePart("WallLeft", wallSize, CFrame.new(x - wallX, wallY, midZ), WALL_COLOR, folder)
	makePart("WallRight", wallSize, CFrame.new(x + wallX, wallY, midZ), WALL_COLOR, folder)
end

-- Builds one run's area. `origin` is the floor centre of the first room. Not parented: the
-- caller parents the model when it is ready.
function DungeonBuilder.buildArea(dungeon: DungeonConfig.Dungeon, origin: Vector3, name: string): Area
	local build = DungeonConfig.Build
	local model = Instance.new("Model")
	model.Name = name

	local sizes = {}
	for index, room in dungeon.Rooms do
		sizes[index] = room.Size
	end
	local centres = DungeonRules.roomCentres(sizes, build.CorridorLength)
	local count = #dungeon.Rooms

	local rooms: { RoomArea } = {}
	for index, room in dungeon.Rooms do
		local centre = origin + Vector3.new(0, 0, centres[index])
		local door = buildRoom(room, centre, index > 1, index < count, model)

		if index < count then
			-- From the outside of this room's front wall to the outside of the next back wall.
			local fromZ = centre.Z - room.Size.Z / 2 - build.WallThickness
			local nextRoom = dungeon.Rooms[index + 1]
			local toZ = origin.Z + centres[index + 1] + nextRoom.Size.Z / 2 + build.WallThickness
			buildCorridor(`Corridor{index}`, origin.X, origin.Y, fromZ, toZ, model)
		end

		-- Enemies face the way players come in.
		local entrance = centre + Vector3.new(0, 0, room.Size.Z / 2)
		local spots: { EnemySpot } = {}
		for _, placement in room.Enemies do
			table.insert(spots, {
				Type = placement.Type,
				GroundPosition = centre + Vector3.new(placement.X, 0, placement.Z),
				Facing = entrance,
			})
		end
		table.insert(rooms, {
			Name = room.Name,
			Centre = centre,
			Size = Vector3.new(room.Size.X, build.WallHeight, room.Size.Z),
			Enemies = spots,
			Door = door,
		})
	end

	-- The exit portal stands against the first room's back wall and faces into the room.
	local first = rooms[1]
	local exitBase = CFrame.new(first.Centre + Vector3.new(0, 0, first.Size.Z / 2 - 1))
	local exitModel, exitPanel = buildPortal("Exit", exitBase, 8, 10, EXIT_COLOR)
	exitModel.Parent = model
	addSign(exitPanel, "Exit", EXIT_COLOR)
	local exitPrompt = makePrompt(exitPanel, "Leave", "Leave dungeon", DungeonConfig.Gate.LeaveHoldSeconds)

	-- Players appear a little in front of the exit, looking into the dungeon.
	local entryPosition = first.Centre + Vector3.new(0, ROOT_HEIGHT, first.Size.Z / 2 - 8)
	model.PrimaryPart = exitPanel

	return {
		Model = model,
		EntryCFrame = CFrame.lookAt(entryPosition, entryPosition - Vector3.new(0, 0, 1)),
		ExitPrompt = exitPrompt,
		ExitPanel = exitPanel,
		Rooms = rooms,
	}
end

-- Sinks a door into the floor, then removes it. `instant` skips the animation.
local function sink(door: BasePart, instant: boolean)
	-- Enemies can see through it and players can walk through it at once.
	door.CanQuery = false
	door.CanCollide = false
	if instant then
		door:Destroy()
		return
	end
	local tween = TweenService:Create(
		door,
		TweenInfo.new(DOOR_OPEN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = door.CFrame - Vector3.new(0, door.Size.Y, 0) }
	)
	tween:Play()
	task.delay(DOOR_OPEN_SECONDS, function()
		door:Destroy()
	end)
end

-- Opens room `index`'s far door (P3a-M2). `instant` skips the animation (a room whose
-- enemies could not be spawned).
function DungeonBuilder.openDoor(area: Area, index: number, instant: boolean)
	local room = area.Rooms[index]
	local door = room and room.Door
	if door then
		room.Door = nil
		sink(door, instant)
	end
end

-- Seals the way into room `index` (P3a-M3: the boss arena while the boss fights). The door
-- rises out of the floor. Does nothing for the first room or if it is already sealed.
function DungeonBuilder.sealEntrance(area: Area, index: number)
	local room = area.Rooms[index]
	if index <= 1 or not room or room.Entrance then
		return
	end
	local build = DungeonConfig.Build
	local height, thickness = build.WallHeight, build.WallThickness
	local final = CFrame.new(room.Centre + Vector3.new(0, height / 2, room.Size.Z / 2 + thickness / 2))
	local door = makePart(
		"Entrance",
		Vector3.new(build.CorridorWidth, height, thickness),
		final - Vector3.new(0, height, 0),
		DOOR_COLOR,
		area.Model
	)
	door.Material = Enum.Material.ForceField
	room.Entrance = door
	TweenService:Create(door, TweenInfo.new(DOOR_OPEN_SECONDS, Enum.EasingStyle.Quad), { CFrame = final }):Play()
end

-- Where a character's root stands just inside room `index`'s way in, facing into the room
-- (P3b-M2: teammates are brought into the boss arena when it seals). Nil for unknown rooms.
function DungeonBuilder.entranceCFrame(area: Area, index: number): CFrame?
	local room = area.Rooms[index]
	if not room then
		return nil
	end
	local inset = math.min(6, room.Size.Z / 4)
	local position = room.Centre + Vector3.new(0, ROOT_HEIGHT, room.Size.Z / 2 - inset)
	return CFrame.lookAt(position, position - Vector3.new(0, 0, 1))
end

-- Opens a sealed way in again (P3a-M3: the boss is defeated).
function DungeonBuilder.openEntrance(area: Area, index: number)
	local room = area.Rooms[index]
	local door = room and room.Entrance
	if door then
		room.Entrance = nil
		sink(door, false)
	end
end

-- An exit portal against the far wall of the last room, facing into the room (P3a-M2: built
-- when the run is cleared). Returns its prompt and panel.
function DungeonBuilder.buildFinalExit(area: Area): (ProximityPrompt, BasePart)
	local last = area.Rooms[#area.Rooms]
	local position = last.Centre - Vector3.new(0, 0, last.Size.Z / 2 - 1)
	local base = CFrame.new(position) * CFrame.Angles(0, math.pi, 0)
	local model, panel = buildPortal("FinalExit", base, 8, 10, EXIT_COLOR)
	addSign(panel, "Exit", EXIT_COLOR)
	local prompt = makePrompt(panel, "Leave", "Leave dungeon", DungeonConfig.Gate.LeaveHoldSeconds)
	model.Parent = area.Model
	return prompt, panel
end

return DungeonBuilder
