--!strict
--[[
	CombatController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.CombatController (ModuleScript)
	File:        src/client/Controllers/CombatController.luau

	The client side of combat (GDD §7.5, §7.6). It only asks; the server decides.
	  - Owns the BasicAttack action (InputController:BindAction).
	  - Sends CombatAction:FireServer("BasicAttack", targetId?) at most as fast as the combo
	    allows, using the same ComboRules as the server.
	  - Input buffer: an attack pressed up to InputBufferSeconds too early is remembered and
	    sent as soon as it is allowed, so quick presses do not drop the combo.
	  - Sends the locked target's id (TargetLockController) when it is within aim range, so the
	    server turns the attack towards it. The server re-checks that target every time.
	  - Shows a short see-through box where the server will check for hits (swing preview).
	  - Receives CombatFeedback from the server and passes it on through AttackResult and
	    Rejected, which the HUD listens to.
	M6 adds Dodge and Skill1.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ComboRules = require(ReplicatedStorage.Shared.Combat.ComboRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local InputController = require(script.Parent.InputController)
local TargetLockController = require(script.Parent.TargetLockController)

local localPlayer = Players.LocalPlayer

local PREVIEW_SECONDS = 0.12
local PREVIEW_COLOR = Color3.fromRGB(255, 255, 255)

export type Hit = { TargetId: string, Model: Model?, Damage: number }

local combatAction: RemoteEvent? = nil
local combo = ComboRules.newState()
local bufferedAttack = false

local attackResult: Signal.Signal<number, { Hit }> = Signal.new()
local rejected: Signal.Signal<string> = Signal.new()

local CombatController = {}

-- (step, hits) after the server resolves one of our attacks.
CombatController.AttackResult = attackResult
-- (reason) when the server refuses a request (for the debug panel).
CombatController.Rejected = rejected

local function getRoot(): BasePart?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- The locked target, if it is close enough to aim at: (id, position) or nil.
local function getAimTarget(root: BasePart): (string?, Vector3?)
	local model = TargetLockController:GetTarget()
	local id = TargetLockController:GetTargetId()
	if not model or not id or not model.PrimaryPart then
		return nil, nil
	end
	local position = model.PrimaryPart.Position
	if (position - root.Position).Magnitude > CombatConfig.BasicAttack.AimRange then
		return nil, nil
	end
	return id, position
end

-- Client-only visual: never used for hit detection. Faces the same way the server will:
-- towards the aim target if there is one, else where the character faces.
local function showSwingPreview(root: BasePart, aimPosition: Vector3?)
	local config = CombatConfig.BasicAttack
	local direction = if aimPosition then aimPosition - root.Position else root.CFrame.LookVector
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	local position = root.Position
	local preview = Instance.new("Part")
	preview.Name = "SwingPreview"
	preview.Anchored = true
	preview.CanCollide = false
	preview.CanQuery = false
	preview.CanTouch = false
	preview.CastShadow = false
	preview.Material = Enum.Material.ForceField
	preview.Color = PREVIEW_COLOR
	preview.Transparency = 0.6
	preview.Size = config.HitboxSize
	preview.CFrame = CFrame.lookAt(position, position + flat.Unit) * CFrame.new(0, 0, -config.HitboxForwardOffset)
	preview.Parent = workspace
	Debris:AddItem(preview, PREVIEW_SECONDS)
end

local function sendAttack(): boolean
	local remote = combatAction
	local root = getRoot()
	if not remote or not root then
		return false
	end
	local allowed, result = ComboRules.tryAttack(combo, os.clock(), CombatConfig.BasicAttack.Combo, 0)
	if not allowed then
		return false
	end
	combo = result :: ComboRules.State
	local targetId, aimPosition = getAimTarget(root)
	if CombatConfig.ShowSwingPreview then
		showSwingPreview(root, aimPosition)
	end
	if targetId then
		remote:FireServer("BasicAttack", targetId)
	else
		remote:FireServer("BasicAttack")
	end
	return true
end

local function onBasicAttack()
	if sendAttack() or bufferedAttack then
		return
	end
	-- Too early. If it is only a little early, remember it and send it when allowed.
	local delaySeconds = ComboRules.readyAt(combo, CombatConfig.BasicAttack.Combo) - os.clock()
	if delaySeconds > 0 and delaySeconds <= CombatConfig.InputBufferSeconds then
		bufferedAttack = true
		task.delay(delaySeconds, function()
			bufferedAttack = false
			sendAttack()
		end)
	end
end

local function onFeedback(kind: unknown, payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: any }
	if kind == "AttackResult" and type(data.Step) == "number" and type(data.Hits) == "table" then
		attackResult:Fire(data.Step, data.Hits)
	elseif kind == "Rejected" and type(data.Reason) == "string" then
		rejected:Fire(data.Reason)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CombatController:Init()
	InputController:BindAction("BasicAttack", onBasicAttack)
end

-- Runs once after every controller has finished Init(). Connect events and start loops here.
function CombatController:Start()
	-- Remotes.get waits for the server to create the remotes.
	local feedback = Remotes.get("CombatFeedback")
	feedback.OnClientEvent:Connect(onFeedback)
	combatAction = Remotes.get("CombatAction")

	-- A new character starts a new combo.
	localPlayer.CharacterAdded:Connect(function()
		combo = ComboRules.newState()
	end)
end

return CombatController
