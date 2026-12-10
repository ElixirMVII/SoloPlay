--!strict
--[[
	ForgePanel (client, used by ShopController)
	Roblox path: StarterPlayer.StarterPlayerScripts.Hud.ForgePanel (ModuleScript)
	File:        src/client/Hud/ForgePanel.luau

	The Forge screen (GDD §17.8, P5-M2): the player's Gold, materials and Core count, and one
	row per Core recipe (EconomyConfig.RecipeOrder) with what the Core does, what it costs and
	a "Craft" button. A button is greyed out when the player cannot pay or owns the most Cores
	(CraftRules.craft, the same rule the server uses). P5-M3: a last row re-rolls the quality of
	the Core in the weapon's socket for EconomyConfig.RerollGold. It only draws what it is told
	and reports clicks; ShopController sends the requests and the server decides.

	  local panel = ForgePanel.create(screenGui, {
	      onClose = function() end,
	      onCraft = function(coreType) end,
	      onReroll = function() end,
	  })
	  panel.update({ Gold = 80, Materials = { MagicStone = 9, MonsterRemains = 6 },
	      Owned = { EchoCore = 1 }, CoreCount = 1, MaxCores = 50,
	      Socketed = { Type = "EchoCore", Quality = 100 } })
	  panel.setStatus("Crafted Ember Core", false)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreConfig = require(ReplicatedStorage.Shared.Config.CoreConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local CraftRules = require(ReplicatedStorage.Shared.Economy.CraftRules)

local ForgePanel = {}

export type View = {
	Gold: number,
	Materials: { [string]: number },
	Owned: { [string]: number }, -- Core type → how many the player owns
	CoreCount: number,
	MaxCores: number,
	Socketed: { Type: string, Quality: number }?, -- the Core in the socket (P5-M3)
}

export type Callbacks = {
	onClose: () -> (),
	onCraft: (coreType: string) -> (),
	onReroll: () -> (),
}

export type Panel = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	update: (view: View) -> (),
	setStatus: (message: string, isProblem: boolean) -> (),
	setScale: (scale: number) -> (),
	-- The first Craft (or Re-roll) button that can be pressed, else the close button.
	firstButton: () -> GuiButton,
	contains: (object: Instance?) -> boolean,
}

-- P6-M9: wider for the Bastion Core's cost (three materials and Gold).
local WIDTH = 540
local PADDING = 12
local TITLE_HEIGHT = 32
local LINE_HEIGHT = 22
local ROW_HEIGHT = 64
local ROW_GAP = 6
local BUTTON_WIDTH = 84

local PANEL_COLOR = Color3.fromRGB(16, 18, 26)
local ROW_COLOR = Color3.fromRGB(32, 36, 50)
local BUTTON_COLOR = Color3.fromRGB(46, 52, 74)
local CRAFT_COLOR = Color3.fromRGB(170, 100, 50)
local DISABLED_COLOR = Color3.fromRGB(60, 62, 70)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local DIM_TEXT_COLOR = Color3.fromRGB(170, 175, 190)
local GOLD_COLOR = Color3.fromRGB(240, 200, 70)
local DONE_COLOR = Color3.fromRGB(120, 220, 140)
local PROBLEM_COLOR = Color3.fromRGB(240, 120, 110)

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function text(parent: GuiObject, name: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function button(parent: GuiObject, name: string, label: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.BuilderSansBold
	b.TextSize = 16
	b.TextColor3 = TEXT_COLOR
	b.Text = label
	corner(b, 6)
	b.Parent = parent
	return b
end

local function materialName(materialType: string): string
	local def = ItemConfig.Materials[materialType]
	return if def then def.DisplayName else materialType
end

-- "9 Magic Stone · 6 Monster Remains · 60 Gold": materials in the bag's order, then any
-- others by name, then Gold.
local function costText(recipe: EconomyConfig.Recipe): string
	local parts: { string } = {}
	local shown: { [string]: boolean } = {}
	for _, materialType in ItemConfig.MaterialOrder do
		local amount = recipe.Materials[materialType]
		if amount then
			table.insert(parts, `{amount} {materialName(materialType)}`)
			shown[materialType] = true
		end
	end
	local others: { string } = {}
	for materialType in recipe.Materials do
		if not shown[materialType] then
			table.insert(others, materialType)
		end
	end
	table.sort(others)
	for _, materialType in others do
		table.insert(parts, `{recipe.Materials[materialType]} {materialName(materialType)}`)
	end
	if recipe.Gold > 0 then
		table.insert(parts, `{recipe.Gold} {EconomyConfig.CurrencyName}`)
	end
	return table.concat(parts, " · ")
end

type Row = {
	title: TextLabel,
	cost: TextLabel,
	craft: TextButton,
	coreType: string,
	canCraft: boolean,
}

function ForgePanel.create(screenGui: ScreenGui, callbacks: Callbacks): Panel
	local recipeOrder: { string } = {}
	for _, coreType in EconomyConfig.RecipeOrder do
		if CoreConfig.Cores[coreType] and EconomyConfig.CoreRecipes[coreType] then
			table.insert(recipeOrder, coreType)
		end
	end

	-- The recipes, then the re-roll row (P5-M3).
	local rowCount = #recipeOrder + 1
	local height = PADDING * 2 + TITLE_HEIGHT + 2 * LINE_HEIGHT + rowCount * (ROW_HEIGHT + ROW_GAP) + LINE_HEIGHT
	local window = Instance.new("Frame")
	window.Name = "ForgePanel"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WIDTH, height)
	window.BackgroundColor3 = PANEL_COLOR
	window.BackgroundTransparency = 0.08
	window.BorderSizePixel = 0
	window.Active = true
	window.Visible = false
	corner(window, 10)
	window.Parent = screenGui
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(PADDING, PADDING)
	inner.Size = UDim2.new(1, -2 * PADDING, 1, -2 * PADDING)
	inner.BackgroundTransparency = 1
	inner.Parent = window

	local title = text(inner, "Title", 22, TEXT_COLOR)
	title.Size = UDim2.new(1, -40, 0, TITLE_HEIGHT)
	title.Text = "Forge"

	local close = button(inner, "Close", "X", BUTTON_COLOR)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(TITLE_HEIGHT + 4, TITLE_HEIGHT)
	close.TextSize = 18
	-- While the screen is open the mouse is free, even in Shift Lock or first person.
	close.Modal = true
	close.Activated:Connect(function()
		callbacks.onClose()
	end)

	local y = TITLE_HEIGHT
	local goldLine = text(inner, "Gold", 17, GOLD_COLOR)
	goldLine.Position = UDim2.fromOffset(0, y)
	goldLine.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT
	local materialsLine = text(inner, "Materials", 15, DIM_TEXT_COLOR)
	materialsLine.Position = UDim2.fromOffset(0, y)
	materialsLine.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	y += LINE_HEIGHT

	local rows: { Row } = {}
	for order, coreType in recipeOrder do
		local core = CoreConfig.Cores[coreType]
		local recipe = EconomyConfig.CoreRecipes[coreType]
		local frame = Instance.new("Frame")
		frame.Name = coreType
		frame.Position = UDim2.fromOffset(0, y)
		frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		frame.BackgroundColor3 = ROW_COLOR
		frame.BorderSizePixel = 0
		frame.LayoutOrder = order
		corner(frame, 6)
		frame.Parent = inner
		local textWidth = -(BUTTON_WIDTH + 22)
		local rowTitle = text(frame, "Title", 16, TEXT_COLOR)
		rowTitle.Position = UDim2.fromOffset(10, 4)
		rowTitle.Size = UDim2.new(1, textWidth, 0, 20)
		local description = text(frame, "Description", 13, DIM_TEXT_COLOR)
		description.Position = UDim2.fromOffset(10, 24)
		description.Size = UDim2.new(1, textWidth, 0, 17)
		description.Text = core.Description
		local cost = text(frame, "Cost", 13, GOLD_COLOR)
		cost.Position = UDim2.fromOffset(10, 42)
		cost.Size = UDim2.new(1, textWidth, 0, 17)
		cost.Text = costText(recipe)

		local craftButton = button(frame, "Craft", "Craft", CRAFT_COLOR)
		craftButton.AnchorPoint = Vector2.new(1, 0.5)
		craftButton.Position = UDim2.new(1, -8, 0.5, 0)
		craftButton.Size = UDim2.fromOffset(BUTTON_WIDTH, ROW_HEIGHT - 20)

		local row: Row = {
			title = rowTitle,
			cost = cost,
			craft = craftButton,
			coreType = coreType,
			canCraft = false,
		}
		craftButton.Activated:Connect(function()
			if row.canCraft then
				callbacks.onCraft(row.coreType)
			end
		end)
		table.insert(rows, row)
		y += ROW_HEIGHT + ROW_GAP
	end

	-- P5-M3: re-roll the socketed Core's quality.
	local rerollFrame = Instance.new("Frame")
	rerollFrame.Name = "Reroll"
	rerollFrame.Position = UDim2.fromOffset(0, y)
	rerollFrame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	rerollFrame.BackgroundColor3 = ROW_COLOR
	rerollFrame.BorderSizePixel = 0
	corner(rerollFrame, 6)
	rerollFrame.Parent = inner
	local rerollWidth = -(BUTTON_WIDTH + 22)
	local rerollTitle = text(rerollFrame, "Title", 16, TEXT_COLOR)
	rerollTitle.Position = UDim2.fromOffset(10, 4)
	rerollTitle.Size = UDim2.new(1, rerollWidth, 0, 20)
	local rerollDescription = text(rerollFrame, "Description", 13, DIM_TEXT_COLOR)
	rerollDescription.Position = UDim2.fromOffset(10, 24)
	rerollDescription.Size = UDim2.new(1, rerollWidth, 0, 17)
	rerollDescription.Text =
		`Rolls a new quality ({CoreConfig.MinQuality}–{CoreConfig.MaxQuality}%) for the Core in your socket.`
	local rerollCost = text(rerollFrame, "Cost", 13, GOLD_COLOR)
	rerollCost.Position = UDim2.fromOffset(10, 42)
	rerollCost.Size = UDim2.new(1, rerollWidth, 0, 17)
	rerollCost.Text = `{EconomyConfig.RerollGold} {EconomyConfig.CurrencyName}`
	local rerollButton = button(rerollFrame, "Reroll", "Re-roll", CRAFT_COLOR)
	rerollButton.AnchorPoint = Vector2.new(1, 0.5)
	rerollButton.Position = UDim2.new(1, -8, 0.5, 0)
	rerollButton.Size = UDim2.fromOffset(BUTTON_WIDTH, ROW_HEIGHT - 20)
	local canReroll = false
	rerollButton.Activated:Connect(function()
		if canReroll then
			callbacks.onReroll()
		end
	end)
	y += ROW_HEIGHT + ROW_GAP

	local status = text(inner, "Status", 15, DIM_TEXT_COLOR)
	status.Position = UDim2.fromOffset(0, y)
	status.Size = UDim2.new(1, 0, 0, LINE_HEIGHT)
	status.Text = "Choose a Core to craft."

	local function setEnabled(target: TextButton, enabled: boolean)
		target.AutoButtonColor = enabled
		target.BackgroundColor3 = if enabled then CRAFT_COLOR else DISABLED_COLOR
		target.TextColor3 = if enabled then TEXT_COLOR else DIM_TEXT_COLOR
	end

	local panel: Panel = {
		setOpen = function(open: boolean)
			window.Visible = open
		end,

		isOpen = function(): boolean
			return window.Visible
		end,

		update = function(view: View)
			goldLine.Text = `{EconomyConfig.CurrencyName}: {view.Gold}   ·   Cores {view.CoreCount}/{view.MaxCores}`
			local parts: { string } = {}
			for _, materialType in ItemConfig.MaterialOrder do
				table.insert(parts, `{materialName(materialType)} {view.Materials[materialType] or 0}`)
			end
			materialsLine.Text = table.concat(parts, "   ·   ")
			for _, row in rows do
				local core = CoreConfig.Cores[row.coreType]
				local owned = view.Owned[row.coreType] or 0
				row.title.Text = if owned > 0 then `{core.DisplayName}  (own {owned})` else core.DisplayName
				local result = CraftRules.craft(
					view.Materials,
					view.Gold,
					view.CoreCount,
					EconomyConfig.CoreRecipes[row.coreType],
					view.MaxCores
				)
				row.canCraft = result ~= nil
				row.cost.TextColor3 = if row.canCraft then GOLD_COLOR else PROBLEM_COLOR
				setEnabled(row.craft, row.canCraft)
			end

			local socketed = view.Socketed
			local socketedCore = if socketed then CoreConfig.Cores[socketed.Type] else nil
			if socketed and socketedCore then
				rerollTitle.Text = `Re-roll: {socketedCore.DisplayName}  ·  {socketed.Quality}%`
			else
				rerollTitle.Text = "Re-roll: no Core in your socket"
			end
			canReroll = CraftRules.reroll(view.Gold, socketedCore ~= nil, EconomyConfig.RerollGold) ~= nil
			rerollCost.TextColor3 = if canReroll then GOLD_COLOR else PROBLEM_COLOR
			setEnabled(rerollButton, canReroll)
		end,

		setStatus = function(message: string, isProblem: boolean)
			status.Text = message
			status.TextColor3 = if isProblem then PROBLEM_COLOR else DONE_COLOR
		end,

		setScale = function(value: number)
			-- P6-M9: never taller than the screen (five rows on a phone held sideways).
			local screenHeight = screenGui.AbsoluteSize.Y
			local fit = if screenHeight > 0 then (screenHeight - 2 * PADDING) / height else value
			windowScale.Scale = math.max(0.5, math.min(value, fit))
		end,

		firstButton = function(): GuiButton
			for _, row in rows do
				if row.canCraft then
					return row.craft
				end
			end
			return if canReroll then rerollButton else close
		end,

		contains = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(window)
		end,
	}
	return panel
end

return ForgePanel
