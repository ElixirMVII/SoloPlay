--!strict
--[[
	CombatController (client)
	Roblox path: StarterPlayer.StarterPlayerScripts.Controllers.CombatController (ModuleScript)
	File:        src/client/Controllers/CombatController.luau

	The client side of combat (GDD §7.5, §7.6). It only asks; the server decides.
	Owns three actions (InputController:BindAction):

	  BasicAttack  Sends CombatAction:FireServer("BasicAttack", targetId?) at most as fast as the
	               combo allows (same ComboRules as the server). An attack pressed up to
	               InputBufferSeconds too early is remembered and sent when allowed.
	               targetId = the locked target (TargetLockController) when within aim range.
	  Dodge        Dashes the character right away (the client owns its own movement), then
	               tells the server, which opens the invulnerability window and the cooldown.
	  Skill1       Spin Slash. Checks mana and cooldown first so the player gets instant
	               feedback; the server checks both again and is the one that counts.

	Mana and cooldowns are read from the server's player attributes (Mana, DodgeReadyAt,
	Skill1ReadyAt). Short visuals (swing box, spin ring) play at once on this device only.
	Animations (AnimationController) also start at once; other players see them too.

	P4-M1: in a safe zone (the server's SafeZone player attribute, the Hunter Hub) attacks and
	the skill are not sent at all; dodging still works. The server checks the position itself.

	Signals for the HUD:
	  AttackResult(action, step, hits, riposte)
	                                    the server resolved one of our attacks; riposte is true
	                                    when the Duelist's Riposte bonus was dealt (P6-M3)
	  Rejected(reason)                  the server refused a request
	  Blocked(action, reason)           this client did not send (reason: "Cooldown", "NotEnoughMana",
	                                    "SafeZone")
	  Evaded()                          an enemy hit landed during our dodge and did no damage
	  CoreEffect(coreType, mana)        P4-M4: the socketed Core gave something back (the Echo
	                                    Core: mana after a dodge that avoided a hit)
	The Ember and Quake Cores' hits arrive as AttackResult with Action "CoreBurn" /
	"CoreShockwave" (their areas are server parts everyone sees).
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local ComboRules = require(ReplicatedStorage.Shared.Combat.ComboRules)
local AttributeRules = require(ReplicatedStorage.Shared.Progression.AttributeRules)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local AnimationController = require(script.Parent.AnimationController)
local InputController = require(script.Parent.InputController)
local TargetLockController = require(script.Parent.TargetLockController)

local localPlayer = Players.LocalPlayer

local PREVIEW_SECONDS = 0.12
local PREVIEW_COLOR = Color3.fromRGB(255, 255, 255)
local SPIN_SECONDS = 0.25
local SPIN_COLOR = Color3.fromRGB(150, 200, 255)
-- Strong enough to move the character sideways; up/down is left to gravity.
local DASH_FORCE = 1e6
-- Our own cooldown guess is used only this long after a press. By then the server's answer
-- (the ReadyAt attribute) has arrived; if the server refused, the HUD stops showing a cooldown.
local PREDICTION_SECONDS = 1

export type Hit = { TargetId: string, Model: Model?, Damage: number }

local combatAction: RemoteEvent? = nil
local combo = ComboRules.newState()
local bufferedAttack = false
-- Our own guess of when Dodge / Skill1 are ready (server time), so a quick second press is not
-- sent before the server's new cooldown reaches us.
local predictedReadyAt: { [string]: number } = {}
local predictionEndsAt: { [string]: number } = {}

local attackResult: Signal.Signal<string, number, { Hit }, boolean> = Signal.new()
local rejected: Signal.Signal<string> = Signal.new()
local blocked: Signal.Signal<string, string> = Signal.new()
local evaded: Signal.Signal<()> = Signal.new()
local coreEffect: Signal.Signal<string, number> = Signal.new()

local CombatController = {}

CombatController.AttackResult = attackResult
CombatController.Rejected = rejected
CombatController.Blocked = blocked
CombatController.Evaded = evaded
CombatController.CoreEffect = coreEffect

-- Nil while downed too (P3b-M3): a downed player cannot act. The server checks again.
local function getRoot(): BasePart?
	if localPlayer:GetAttribute("Downed") == true then
		return nil
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getHumanoid(): Humanoid?
	local character = localPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function numberAttribute(name: string): number
	local value = localPlayer:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- When an action is ready again, in server time (workspace:GetServerTimeNow()).
function CombatController:GetReadyAt(action: string): number
	local fromServer = numberAttribute(action .. "ReadyAt")
	local predicted = predictedReadyAt[action]
	if predicted and workspace:GetServerTimeNow() < (predictionEndsAt[action] or 0) then
		return math.max(fromServer, predicted)
	end
	return fromServer
end

-- Full cooldown of an action in seconds, as the server will set it (AGI shortens Dodge, P2-M3).
-- Only used to predict and draw the cooldown; the server decides.
function CombatController:GetCooldownSeconds(action: string): number
	if action == "Dodge" then
		local agi = numberAttribute("AGI")
		return AttributeRules.dodgeCooldown(
			CombatConfig.Dodge.CooldownSeconds,
			agi,
			ProgressionConfig.Attributes :: any
		)
	elseif action == "Skill1" then
		return CombatConfig.Skill1.CooldownSeconds
	end
	return 0
end

local function isReady(action: string): boolean
	return workspace:GetServerTimeNow() >= CombatController:GetReadyAt(action)
end

local function predictCooldown(action: string, seconds: number)
	local now = workspace:GetServerTimeNow()
	predictedReadyAt[action] = now + seconds
	predictionEndsAt[action] = now + PREDICTION_SECONDS
end

-- ===== BasicAttack =====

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
	AnimationController:Play("Attack" .. tostring(combo.Step))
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

-- True in a safe zone, as the server last told us (P4-M1). The server checks again.
local function inSafeZone(): boolean
	return localPlayer:GetAttribute("SafeZone") == true
end

local function onBasicAttack()
	if inSafeZone() then
		blocked:Fire("BasicAttack", "SafeZone")
		return
	end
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

-- ===== Dodge =====

-- Moves the character DashDistance studs in `direction` over DashSeconds.
local function dash(root: BasePart, direction: Vector3)
	local config = CombatConfig.Dodge
	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"
	attachment.Parent = root

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "Dash"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	velocity.MaxAxesForce = Vector3.new(DASH_FORCE, 0, DASH_FORCE)
	velocity.VectorVelocity = direction * (config.DashDistance / config.DashSeconds)
	velocity.Parent = root

	task.delay(config.DashSeconds, function()
		velocity:Destroy()
		attachment:Destroy()
	end)
end

local function onDodge()
	local remote = combatAction
	local root = getRoot()
	local humanoid = getHumanoid()
	if not remote or not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	if not isReady("Dodge") then
		blocked:Fire("Dodge", "Cooldown")
		return
	end

	-- Dash where the player is moving; if standing still, dash backwards.
	local moving = humanoid.MoveDirection
	local direction = Vector3.new(moving.X, 0, moving.Z)
	if direction.Magnitude < 0.1 then
		local look = root.CFrame.LookVector
		direction = -Vector3.new(look.X, 0, look.Z)
	end
	if direction.Magnitude < 0.01 then
		return
	end

	predictCooldown("Dodge", CombatController:GetCooldownSeconds("Dodge"))
	AnimationController:Play("Dodge")
	dash(root, direction.Unit)
	-- Same as the server: a dodge ends the current combo.
	combo = ComboRules.newState()
	remote:FireServer("Dodge")
end

-- ===== Skill1: Spin Slash =====

-- Client-only visual: a ring that grows to the skill's radius around the character.
local function showSpin(root: BasePart)
	local radius = CombatConfig.Skill1.Radius
	local ring = Instance.new("Part")
	ring.Name = "SpinPreview"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.ForceField
	ring.Color = SPIN_COLOR
	ring.Transparency = 0.3
	-- A cylinder's round faces point along its X axis; turn it so it lies flat.
	ring.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Size = Vector3.new(1, 2, 2)
	ring.Parent = workspace
	local info = TweenInfo.new(SPIN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(1, radius * 2, radius * 2), Transparency = 0.8 }):Play()
	Debris:AddItem(ring, SPIN_SECONDS)
end

local function onSkill1()
	local remote = combatAction
	local root = getRoot()
	local humanoid = getHumanoid()
	if not remote or not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	if inSafeZone() then
		blocked:Fire("Skill1", "SafeZone")
		return
	end
	if not isReady("Skill1") then
		blocked:Fire("Skill1", "Cooldown")
		return
	end
	if numberAttribute("Mana") < CombatConfig.Skill1.ManaCost then
		blocked:Fire("Skill1", "NotEnoughMana")
		return
	end
	predictCooldown("Skill1", CombatController:GetCooldownSeconds("Skill1"))
	AnimationController:Play("SpinSlash")
	showSpin(root)
	remote:FireServer("Skill1")
end

-- ===== Server feedback =====

local function onFeedback(kind: unknown, payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: any }
	if kind == "AttackResult" and type(data.Step) == "number" and type(data.Hits) == "table" then
		local action = if type(data.Action) == "string" then data.Action else "BasicAttack"
		attackResult:Fire(action, data.Step, data.Hits, data.Riposte == true)
	elseif kind == "Rejected" and type(data.Reason) == "string" then
		rejected:Fire(data.Reason)
	elseif kind == "Evaded" then
		evaded:Fire()
	elseif kind == "CoreEffect" and type(data.Core) == "string" and type(data.Mana) == "number" then
		coreEffect:Fire(data.Core, data.Mana)
	end
end

-- Runs once at startup, before any Start(). Set up state here. Must not yield.
function CombatController:Init()
	InputController:BindAction("BasicAttack", onBasicAttack)
	InputController:BindAction("Dodge", onDodge)
	InputController:BindAction("Skill1", onSkill1)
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
