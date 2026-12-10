--!strict
--[[
	TargetLockController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.TargetLockController (ModuleScript)
	File:        src/client/Controllers/TargetLockController.luau

	Soft target lock (GDD §7.3). The camera stays under the player's control.
	  - LockTarget: lock on to the best enemy in front of the camera; press again to release.
	  - CycleTarget: switch to the next enemy to the right (locks on if nothing is locked).
	  - While locked, the character turns to face the target (moving sideways circles it).
	  - The lock is released when the target is defeated, too far, hidden behind a wall for a
	    moment, or no longer exists on this device (for example streamed out).
	The rules live in Shared.Combat.TargetSelection; this controller measures the world.
	The server never trusts the lock: CombatService re-checks the target on every attack.

	Other controllers:
	  TargetLockController:GetTarget()   -> Model?
	  TargetLockController:GetTargetId() -> string? (the CombatantId attribute)
	  TargetLockController.TargetChanged:Connect(function(model, reason) end)
	      reason: "Locked", "Cycled", "Released", "Gone", "TargetDied", "OutOfRange", "LostSight"
	  TargetLockController.LockFailed:Connect(function(reason) end)   reason: "NoTarget"
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local TargetSelection = require(ReplicatedStorage.Shared.Combat.TargetSelection)
local InputController = require(script.Parent.InputController)

local localPlayer = Players.LocalPlayer
local config = CombatConfig.Lock

local RENDER_STEP_NAME = "VoidraFaceTarget"
-- Run just after the camera, so facing the target wins over Shift Lock's own turning.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1
local EYE_HEIGHT = Vector3.new(0, 1.5, 0)
local WAIT_SECONDS = 15

local enemiesFolder: Instance? = nil
local current: Model? = nil
local lostSightSince: number? = nil
local checkTimer = 0

local targetChanged: Signal.Signal<Model?, string> = Signal.new()
local lockFailed: Signal.Signal<string> = Signal.new()

local TargetLockController = {}

TargetLockController.TargetChanged = targetChanged
TargetLockController.LockFailed = lockFailed

local function getCharacterParts(): (BasePart?, Humanoid?)
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		return root, humanoid
	end
	return nil, nil
end

-- The point we aim at on an enemy, or nil if it is not (or no longer) on this device.
local function aimPoint(model: Model): Vector3?
	if not model.Parent or not model.PrimaryPart then
		return nil
	end
	return model.PrimaryPart.Position
end

local function isAlive(model: Model): boolean
	local health = model:GetAttribute("Health")
	return type(health) == "number" and health > 0
end

-- True if no wall is between the character's eyes and the point.
-- Characters (other players) and enemies never block the view.
local function hasLineOfSight(root: BasePart, point: Vector3): boolean
	local origin = root.Position + EYE_HEIGHT
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if localPlayer.Character then
		table.insert(exclude, localPlayer.Character)
	end
	if enemiesFolder then
		table.insert(exclude, enemiesFolder)
	end
	params.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(origin, point - origin, params)
	if not result then
		return true
	end
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Left/right angle between the camera's view and the direction to `point`, in degrees.
-- 0 = straight ahead, positive = to the right.
local function viewAngle(camera: Camera, point: Vector3): number
	local look = camera.CFrame.LookVector
	local toPoint = point - camera.CFrame.Position
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local flatTo = Vector3.new(toPoint.X, 0, toPoint.Z)
	if flatLook.Magnitude < 1e-3 or flatTo.Magnitude < 1e-3 then
		return 0
	end
	flatLook, flatTo = flatLook.Unit, flatTo.Unit
	return -math.deg(math.atan2(flatLook:Cross(flatTo).Y, flatLook:Dot(flatTo)))
end

-- Measures every enemy in the player's context. Returns the candidates and a lookup by id.
local function gatherCandidates(root: BasePart): ({ TargetSelection.Candidate }, { [string]: Model })
	local candidates: { TargetSelection.Candidate } = {}
	local models: { [string]: Model } = {}
	local camera = workspace.CurrentCamera
	local folder = enemiesFolder
	if not camera or not folder then
		return candidates, models
	end
	-- Our context comes from the server (Player attribute). The server checks it again on attack.
	local ownContext = localPlayer:GetAttribute("ContextId")
	local contextId = if type(ownContext) == "string" then ownContext else CombatConfig.DefaultContextId
	for _, child in folder:GetChildren() do
		local id = child:GetAttribute("CombatantId")
		if
			child:IsA("Model")
			and type(id) == "string"
			and child:GetAttribute("ContextId") == contextId
			and isAlive(child)
		then
			local point = aimPoint(child)
			if point then
				models[id] = child
				table.insert(candidates, {
					Id = id,
					Angle = viewAngle(camera, point),
					Distance = (point - root.Position).Magnitude,
					Visible = hasLineOfSight(root, point),
				})
			end
		end
	end
	return candidates, models
end

local function setTarget(model: Model?, reason: string)
	if current == model then
		return
	end
	current = model
	lostSightSince = nil
	if not model then
		local _, humanoid = getCharacterParts()
		if humanoid then
			humanoid.AutoRotate = true
		end
	end
	targetChanged:Fire(model, reason)
end

local function onLockTarget()
	if current then
		setTarget(nil, "Released")
		return
	end
	local root = getCharacterParts()
	if not root then
		return
	end
	local candidates, models = gatherCandidates(root)
	local best = TargetSelection.pickBest(candidates, config.AcquireRange, config.ConeHalfAngle, config.DistanceWeight)
	if best then
		setTarget(models[best.Id], "Locked")
	else
		lockFailed:Fire("NoTarget")
	end
end

local function onCycleTarget()
	local root = getCharacterParts()
	if not root then
		return
	end
	local candidates, models = gatherCandidates(root)
	local currentId = TargetLockController:GetTargetId()
	local nextTarget = TargetSelection.pickNext(
		candidates,
		currentId,
		config.AcquireRange,
		config.CycleConeHalfAngle,
		config.DistanceWeight
	)
	if nextTarget then
		setTarget(models[nextTarget.Id], if current then "Cycled" else "Locked")
	elseif not current then
		lockFailed:Fire("NoTarget")
	end
	-- Locked with no other target: keep the current one.
end

-- Runs often (every CheckInterval): release the target if a rule says so.
local function checkCurrent(deltaTime: number)
	checkTimer += deltaTime
	if checkTimer < config.CheckInterval then
		return
	end
	checkTimer = 0

	local model = current
	if not model then
		return
	end
	local root = getCharacterParts()
	local point = aimPoint(model)
	if not root then
		setTarget(nil, "Released")
		return
	end
	local exists = point ~= nil
	local distance = if point then (point - root.Position).Magnitude else 0
	local visible = if point then hasLineOfSight(root, point) else false
	local reason, since =
		TargetSelection.checkRelease(exists, isAlive(model), distance, visible, lostSightSince, os.clock(), config)
	lostSightSince = since
	if reason then
		setTarget(nil, reason)
	end
end

-- Runs every frame while locked: turn the character to face the target (left/right only).
local function faceTarget()
	local model = current
	if not model then
		return
	end
	local root, humanoid = getCharacterParts()
	local point = aimPoint(model)
	if not root or not humanoid or not point or humanoid.Health <= 0 then
		return
	end
	if humanoid.AutoRotate then
		humanoid.AutoRotate = false
	end
	local position = root.Position
	local flatTarget = Vector3.new(point.X, position.Y, point.Z)
	if (flatTarget - position).Magnitude > 0.5 then
		root.CFrame = CFrame.lookAt(position, flatTarget)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function TargetLockController:Init()
	InputController:BindAction("LockTarget", onLockTarget)
	InputController:BindAction("CycleTarget", onCycleTarget)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function TargetLockController:Start()
	localPlayer.CharacterAdded:Connect(function()
		setTarget(nil, "Released")
	end)
	-- Moved to another context (M7 test; later: entering or leaving a dungeon): the old target
	-- is no longer ours to fight.
	localPlayer:GetAttributeChangedSignal("ContextId"):Connect(function()
		if current then
			setTarget(nil, "Gone")
		end
	end)
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, faceTarget)
	RunService.Heartbeat:Connect(checkCurrent)

	-- The server creates Workspace.Runtime.Enemies; wait for it to reach this device.
	local runtime = workspace:WaitForChild("Runtime", WAIT_SECONDS)
	enemiesFolder = runtime and runtime:WaitForChild("Enemies", WAIT_SECONDS)
	if not enemiesFolder then
		warn("[VOIDRA][Lock] Workspace.Runtime.Enemies not found; target lock has nothing to lock on to")
	end
end

function TargetLockController:GetTarget(): Model?
	return current
end

function TargetLockController:GetTargetId(): string?
	local model = current
	if not model then
		return nil
	end
	local id = model:GetAttribute("CombatantId")
	return if type(id) == "string" then id else nil
end

return TargetLockController
