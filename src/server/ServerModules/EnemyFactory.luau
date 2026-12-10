--!strict
--[[
	EnemyFactory (server)
	Roblox path: ServerScriptService.ServerModules.EnemyFactory (ModuleScript)
	File:        src/server/ServerModules/EnemyFactory.luau

	Builds graybox enemy models in code (no Studio models or animations needed in Phase 1),
	and the health display above them. EnemyService uses this; BotService (P3c-M1) builds bot
	companions with buildGrunt and addHealthDisplay too.

	  buildDummy(groundPosition)          -> Model, body part   (anchored, never moves)
	  buildGrunt(groundPosition, facing)  -> Model, body part, Humanoid, root part
	                                         (P3a-M3: optional scale and name, for the boss)
	  addShield(model, root, scale, color) -> Part   (P6-M6: the Shield Brute's shield, on the
	                                         front; add it before addHealthDisplay)
	  addHealthDisplay(model, adornee, title, height, showState) -> View
]]

local RunService = game:GetService("RunService")

local EnemyFactory = {}

export type View = {
	Bar: Frame,
	HealthText: TextLabel,
	StateText: TextLabel?, -- Studio only
	Alert: BillboardGui?, -- the "!" shown while an enemy notices a player
	Parts: { BasePart }, -- visible parts, faded when defeated
}

local BAR_FULL_COLOR = Color3.fromRGB(90, 210, 110)
local BAR_BACK_COLOR = Color3.fromRGB(30, 30, 36)
local EYE_COLOR = Color3.fromRGB(20, 20, 20)

-- Grunt body: the root floats GRUNT_HIP_HEIGHT above the ground (the Humanoid keeps it there).
local GRUNT_HIP_HEIGHT = 2
local GRUNT_ROOT_SIZE = Vector3.new(2, 2, 1)

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Attaches `part` to `root` so they move together. The part adds no weight and does not collide.
local function attach(part: BasePart, root: BasePart, collide: boolean)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = collide
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

function EnemyFactory.buildDummy(groundPosition: Vector3, color: Color3): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "TrainingDummy"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- stream in/out as one (GDD §14.8)

	local base = makePart(
		"Base",
		Vector3.new(3, 0.6, 3),
		CFrame.new(groundPosition + Vector3.new(0, 0.3, 0)),
		BAR_BACK_COLOR,
		model
	)
	base.Anchored = true
	base:SetAttribute("KeepColor", true) -- only the body changes colour
	local body =
		makePart("Body", Vector3.new(2, 5, 1.2), CFrame.new(groundPosition + Vector3.new(0, 3.1, 0)), color, model)
	body.Anchored = true
	model.PrimaryPart = body
	return model, body
end

-- `facing` is a point the grunt looks towards when it spawns.
function EnemyFactory.buildGrunt(
	groundPosition: Vector3,
	facing: Vector3,
	color: Color3,
	scale: number?,
	name: string?
): (Model, BasePart, Humanoid, BasePart)
	local model = Instance.new("Model")
	model.Name = name or "Grunt"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	-- Every size and offset below is multiplied by the scale (1 for a grunt).
	local k = scale or 1
	local hipHeight = GRUNT_HIP_HEIGHT * k
	local rootSize = GRUNT_ROOT_SIZE * k
	local rootHeight = hipHeight + rootSize.Y / 2
	local rootPosition = groundPosition + Vector3.new(0, rootHeight, 0)
	local lookAt = Vector3.new(facing.X, rootPosition.Y, facing.Z)
	if (lookAt - rootPosition).Magnitude < 0.1 then
		lookAt = rootPosition + Vector3.new(0, 0, -1)
	end
	local rootCFrame = CFrame.lookAt(rootPosition, lookAt)

	-- The Humanoid moves the whole model by its root, which must be named HumanoidRootPart.
	local root = makePart("HumanoidRootPart", rootSize, rootCFrame, color, model)
	root.Transparency = 1
	root.CanCollide = true
	model.PrimaryPart = root

	-- Visible parts, placed relative to the root (front of the model is -Z).
	local legs = makePart("Legs", Vector3.new(1.8, 2, 0.9) * k, rootCFrame * CFrame.new(0, -2 * k, 0), color, model)
	local body = makePart("Body", Vector3.new(2.6, 2.8, 1.6) * k, rootCFrame * CFrame.new(0, 0.6 * k, 0), color, model)
	local head =
		makePart("HeadPart", Vector3.new(1.6, 1.6, 1.6) * k, rootCFrame * CFrame.new(0, 2.8 * k, 0), color, model)
	-- A dark band on the front of the head shows which way the grunt faces.
	local eye = makePart(
		"Eye",
		Vector3.new(1.2, 0.3, 0.2) * k,
		rootCFrame * CFrame.new(0, 3.0 * k, -0.85 * k),
		EYE_COLOR,
		model
	)
	attach(legs, root, false)
	attach(body, root, true)
	attach(head, root, false)
	attach(eye, root, false)
	-- The eye keeps its own colour when the body changes colour.
	eye:SetAttribute("KeepColor", true)

	local humanoid = Instance.new("Humanoid")
	-- A custom body: R15 rig type makes the Humanoid use HipHeight to stand.
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = hipHeight
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.AutoJumpEnabled = false
	-- Health lives in CombatantRegistry, not in the Humanoid; hide Roblox's own name and bar.
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	-- The Humanoid must never die or fall over on its own.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid.Parent = model

	return model, body, humanoid, root
end

-- P6-M6: a flat shield on the front of a grunt-shaped enemy (the Shield Brute). It keeps its
-- own colour; EnemyService fades it while the guard is broken. Call before addHealthDisplay,
-- so the shield fades with the body when the enemy is defeated.
function EnemyFactory.addShield(model: Model, root: BasePart, scale: number?, color: Color3): Part
	local k = scale or 1
	-- In front of the body (the body's front face is 0.8 studs ahead of the root at scale 1).
	local shield =
		makePart("Shield", Vector3.new(3.2, 3.6, 0.5) * k, root.CFrame * CFrame.new(0, 0.4 * k, -1.2 * k), color, model)
	shield.Material = Enum.Material.Metal
	attach(shield, root, false)
	shield:SetAttribute("KeepColor", true)
	return shield
end

-- Name, health bar and (in Studio) AI state above an enemy. `height` is studs above `adornee`.
function EnemyFactory.addHealthDisplay(
	model: Model,
	adornee: BasePart,
	title: string,
	height: number,
	showState: boolean
): View
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthDisplay"
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(170, 64)
	billboard.StudsOffset = Vector3.new(0, height, 0)
	billboard.MaxDistance = 80
	billboard.Parent = adornee

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(1, 0, 0, 20)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.BuilderSansBold
	titleLabel.TextSize = 16
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.TextStrokeTransparency = 0.5
	titleLabel.Text = title
	titleLabel.Parent = billboard

	local back = Instance.new("Frame")
	back.Name = "BarBack"
	back.Position = UDim2.fromOffset(0, 22)
	back.Size = UDim2.new(1, 0, 0, 18)
	back.BackgroundColor3 = BAR_BACK_COLOR
	back.BorderSizePixel = 0
	back.Parent = billboard

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = BAR_FULL_COLOR
	bar.BorderSizePixel = 0
	bar.Parent = back

	local healthText = Instance.new("TextLabel")
	healthText.Name = "HealthText"
	healthText.Size = UDim2.fromScale(1, 1)
	healthText.BackgroundTransparency = 1
	healthText.Font = Enum.Font.BuilderSansBold
	healthText.TextSize = 14
	healthText.TextColor3 = Color3.new(1, 1, 1)
	healthText.TextStrokeTransparency = 0.4
	healthText.ZIndex = 2
	healthText.Parent = back

	local stateText: TextLabel? = nil
	if showState and RunService:IsStudio() then
		local label = Instance.new("TextLabel")
		label.Name = "AIState"
		label.Position = UDim2.fromOffset(0, 42)
		label.Size = UDim2.new(1, 0, 0, 18)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.Code
		label.TextSize = 14
		label.TextColor3 = Color3.fromRGB(200, 220, 255)
		label.TextStrokeTransparency = 0.4
		label.Parent = billboard
		stateText = label
	end

	local parts: { BasePart } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Transparency < 1 then
			table.insert(parts, descendant)
		end
	end

	return { Bar = bar, HealthText = healthText, StateText = stateText, Alert = nil, Parts = parts }
end

-- A red "!" above an enemy, hidden until it notices a player.
function EnemyFactory.addAlert(adornee: BasePart, height: number): BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Alert"
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(40, 40)
	billboard.StudsOffset = Vector3.new(0, height, 0)
	billboard.AlwaysOnTop = true
	-- P7-M3: like the health display, not drawn from far away (it shows through walls).
	billboard.MaxDistance = 80
	billboard.Enabled = false

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 36
	label.TextColor3 = Color3.fromRGB(255, 60, 60)
	label.TextStrokeTransparency = 0.2
	label.Text = "!"
	label.Parent = billboard

	billboard.Parent = adornee
	return billboard
end

return EnemyFactory
