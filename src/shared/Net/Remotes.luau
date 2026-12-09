--!strict
--[[
	Remotes
	Roblox path: ReplicatedStorage.Shared.Net.Remotes (ModuleScript)
	File:        src/shared/Net/Remotes.luau

	The one list of RemoteEvents in the game (GDD §14.2). The server creates them at startup in
	ReplicatedStorage.Remotes; the client waits for them.

	  Server (Bootstrap, before services start):  Remotes.createAll()
	  Either side:                                local remote = Remotes.get("CombatAction")

	Directions: "ClientToServer" = the client asks (the server validates everything);
	            "ServerToClient" = the server tells.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"
local CLIENT_WAIT_SECONDS = 15

local Remotes = {}

Remotes.Directions = table.freeze({
	-- (actionName: string, targetId: string?)  GDD §7.5
	CombatAction = "ClientToServer",
	-- (kind: string, payload: table)  hit results and rejections
	CombatFeedback = "ServerToClient",
	-- (attributeName: string, amount: number)  spend stat points, GDD §6.2 (P2-M3)
	AttributeRequest = "ClientToServer",
	-- ("Equip", itemId) / ("Unequip", slot) / ("Sync")  equipment, GDD §10 (P2-M4)
	InventoryRequest = "ClientToServer",
	-- (kind: string, payload: table)  the player's own data, for example ("Inventory", {...})
	PlayerStateSync = "ServerToClient",
	-- ("Invite" | "Accept" | "Decline" | "Kick", userId) / ("Leave") / ("Sync")  GDD §12 (P3b-M1)
	PartyRequest = "ClientToServer",
	-- ("Sell", materialType, amount)  sell materials at the Market, GDD §17.8 (P5-M1)
	-- ("Craft", coreType)             craft one Monster Core at the Forge (P5-M2)
	-- ("Reroll")                      re-roll the socketed Core's quality at the Forge (P5-M3)
	CraftingRequest = "ClientToServer",
	-- ("SetClass", classId)  change class at the Trainer, GDD §17.9 (P6-M1)
	-- ("ResetAttributes")    give back every spent attribute point at the Trainer (P6-M1)
	ClassRequest = "ClientToServer",
})

-- Server only. Creates ReplicatedStorage.Remotes and one RemoteEvent per entry above.
function Remotes.createAll()
	assert(RunService:IsServer(), "Remotes.createAll() is server-only")
	if ReplicatedStorage:FindFirstChild(FOLDER_NAME) then
		error(`[VOIDRA][Remotes] ReplicatedStorage.{FOLDER_NAME} already exists; remove it from the place`, 0)
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for name in Remotes.Directions do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

-- Returns the RemoteEvent called `name`. On the client this may wait (call it from Start()).
function Remotes.get(name: string): RemoteEvent
	if Remotes.Directions[name] == nil then
		error(`[VOIDRA][Remotes] unknown remote "{name}"`, 2)
	end
	local remote: Instance?
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		remote = folder and folder:FindFirstChild(name)
	else
		local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, CLIENT_WAIT_SECONDS)
		remote = folder and folder:WaitForChild(name, CLIENT_WAIT_SECONDS)
	end
	if not remote or not remote:IsA("RemoteEvent") then
		error(`[VOIDRA][Remotes] RemoteEvent "{name}" not found`, 2)
	end
	return remote
end

return table.freeze(Remotes)
