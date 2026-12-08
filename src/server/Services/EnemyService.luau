--!strict
--[[
	EnemyService (server)
	Roblox path: ServerScriptService.Services.EnemyService (ModuleScript)
	File:        src/server/Services/EnemyService.luau

	Owns enemies: spawning, health, defeat, reset (GDD §8, §14.4).
	M3: training dummies. For every part in Workspace.TestArena.EnemySpawns with the attribute
	EnemyType = "TrainingDummy", a dummy is built in Workspace.Runtime.Enemies.
	A spawn marker may also have a ContextId attribute (used by the "other context" test dummy).
	M5 adds the first real enemy and the central AI loop.

	Health is server-owned. The health bar above a dummy is built and updated by the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EnemyConfig = require(ReplicatedStorage.Shared.Config.EnemyConfig)
local CombatantRegistry = require(ServerScriptService.ServerModules.CombatantRegistry)
local HitQuery = require(ServerScriptService.ServerModules.HitQuery)

type Combatant = CombatantRegistry.Combatant

local SPAWN_WAIT_SECONDS = 10
local BAR_FULL_COLOR = Color3.fromRGB(90, 210, 110)
local BAR_BACK_COLOR = Color3.fromRGB(30, 30, 36)

local enemiesFolder: Folder

-- Parts of each dummy that we update when health changes.
type DummyParts = {
	body: BasePart,
	bar: Frame,
	healthText: TextLabel,
}
local dummyParts: { [Combatant]: DummyParts } = {}

local EnemyService = {}

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true -- a training dummy never moves
	part.Parent = parent
	return part
end

local function makeHealthDisplay(body: BasePart, title: string): (Frame, TextLabel)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthDisplay"
	billboard.Adornee = body
	billboard.Size = UDim2.fromOffset(170, 46)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.MaxDistance = 80
	billboard.Parent = body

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
	back.Position = UDim2.fromOffset(0, 24)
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

	return bar, healthText
end

local function refreshDisplay(record: Combatant)
	local parts = dummyParts[record]
	if not parts then
		return
	end
	record.Model:SetAttribute("Health", record.Health)
	parts.bar.Size = UDim2.fromScale(record.Health / record.MaxHealth, 1)
	parts.healthText.Text = string.format("%d / %d", record.Health, record.MaxHealth)
	local config = EnemyConfig.TrainingDummy
	parts.body.Color = if record.Alive then config.Color else config.DefeatedColor
end

local function spawnDummy(marker: BasePart)
	local config = EnemyConfig.TrainingDummy
	local contextAttribute = marker:GetAttribute("ContextId")
	local contextId = if type(contextAttribute) == "string" then contextAttribute else CombatConfig.DefaultContextId

	-- Stand on the ground under the marker (the marker is a thin pad on the floor).
	local ground = marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)

	local model = Instance.new("Model")
	model.Name = "TrainingDummy"
	-- Stream the whole dummy in or out at once (GDD §14.8).
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	makePart("Base", Vector3.new(3, 0.6, 3), CFrame.new(ground + Vector3.new(0, 0.3, 0)), BAR_BACK_COLOR, model)
	local body =
		makePart("Body", Vector3.new(2, 5, 1.2), CFrame.new(ground + Vector3.new(0, 3.1, 0)), config.Color, model)
	model.PrimaryPart = body

	local record = CombatantRegistry.registerEnemy(model, "TrainingDummy", contextId, config.MaxHealth)
	local title = config.DisplayName .. "  " .. record.Id
	if contextId ~= CombatConfig.DefaultContextId then
		title = "Other context  " .. record.Id
	end
	local bar, healthText = makeHealthDisplay(body, title)
	dummyParts[record] = { body = body, bar = bar, healthText = healthText }
	refreshDisplay(record)

	model.Parent = enemiesFolder
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function EnemyService:Init()
	local runtime = workspace:FindFirstChild("Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Runtime"
		runtime.Parent = workspace
	end
	local folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = runtime
	enemiesFolder = folder
	HitQuery.setSearchFolders({ folder })
end

-- Runs once after every service has finished Init(). Connect events and start loops here.
function EnemyService:Start()
	local arena = workspace:WaitForChild("TestArena", SPAWN_WAIT_SECONDS)
	local spawns = arena and arena:FindFirstChild("EnemySpawns")
	if not spawns then
		warn("[VOIDRA][Enemy] Workspace.TestArena.EnemySpawns not found; no enemies spawned")
		return
	end
	local count = 0
	for _, marker in spawns:GetChildren() do
		if marker:IsA("BasePart") and marker:GetAttribute("EnemyType") == "TrainingDummy" then
			spawnDummy(marker)
			count += 1
		end
	end
	print(`[VOIDRA][Enemy] Spawned {count} training dummies`)
end

-- Lowers a combatant's health. Returns the damage actually dealt (0 if it was already
-- defeated). Only server code calls this, with damage the server calculated.
function EnemyService:ApplyDamage(record: Combatant, amount: number, attacker: Player?): number
	if not record.Alive or amount ~= amount or amount <= 0 then
		return 0
	end
	local dealt = math.min(amount, record.Health)
	record.Health -= dealt
	if record.Health <= 0 then
		-- Defeated: this runs exactly once, because Alive is now false and stops later damage.
		record.Health = 0
		record.Alive = false
		local attackerName = if attacker then attacker.Name else "?"
		print(`[VOIDRA][Enemy] {record.Id} defeated by {attackerName}`)
		task.delay(EnemyConfig.TrainingDummy.ResetSeconds, function()
			if record.Model.Parent then
				record.Health = record.MaxHealth
				record.Alive = true
				refreshDisplay(record)
			end
		end)
	end
	refreshDisplay(record)
	return dealt
end

return EnemyService
