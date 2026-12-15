--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuiUtil = require(script.Parent.GuiUtil)
local ClientData = require(script.Parent.ClientData)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UpgradeMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UpgradeMath"))

local ShopUI = {}

local palette = GuiUtil.Palette

local screen: ScreenGui
local statusLabel: TextLabel
local rows: { [UpgradeMath.UpgradeId]: { level: TextLabel, effect: TextLabel, buy: TextButton } } = {}
local wingRows: { [number]: { effect: TextLabel, buy: TextButton } } = {}
local wingList: ScrollingFrame
local upgradeList: ScrollingFrame
local busy = false
local shopTitle: TextLabel
local shopSubtitle: TextLabel
local openTab: (string) -> ()

local function setStatus(text: string, bad: boolean)
	statusLabel.Text = text
	statusLabel.TextColor3 = if bad then palette.heat else palette.good
end

local function refreshBoard()
	local world = workspace:FindFirstChild(Config.Names.WorldFolder)
	local board = world and world:FindFirstChild(Config.Names.ShopBoard, true)
	if not board then
		return
	end
	local snapshot = ClientData.current()
	for _, id in Config.UpgradeOrder do
		local def = Config.Upgrades[id]
		local level = snapshot.upgrades[id]
		local price = UpgradeMath.cost(id, level)
		local text = def.DisplayName .. "   Lv " .. tostring(level)
		if price then
			text ..= "    " .. GuiUtil.formatInt(price)
		else
			text ..= "    MAX"
		end
		for _, desc in board:GetDescendants() do
			if desc:IsA("TextLabel") and desc.Name == "Row_" .. id then
				desc.Text = text
			end
		end
	end
end

local refreshWings: () -> ()

local function refresh()
	local snapshot = ClientData.current()
	for _, id in Config.UpgradeOrder do
		local row = rows[id]
		local def = Config.Upgrades[id]
		local level = snapshot.upgrades[id]
		row.level.Text = "Lv " .. tostring(level) .. " / " .. tostring(def.MaxLevel)
		row.effect.Text = def.Blurb .. " " .. UpgradeMath.describe(id, level)
		local price = UpgradeMath.cost(id, level)
		if not snapshot.ready then
			row.buy.Text = "..."
			row.buy.AutoButtonColor = false
		elseif not price then
			row.buy.Text = "MAX"
			row.buy.BackgroundColor3 = palette.panel
			row.buy.TextColor3 = palette.dim
		elseif snapshot.coins < price then
			row.buy.Text = GuiUtil.formatInt(price)
			row.buy.BackgroundColor3 = palette.panel
			row.buy.TextColor3 = palette.dim
		else
			row.buy.Text = GuiUtil.formatInt(price)
			row.buy.BackgroundColor3 = palette.gold
			row.buy.TextColor3 = palette.ink
			row.buy.AutoButtonColor = true
		end
	end
	refreshBoard()
	refreshWings()
end

function refreshWings()
	local snapshot = ClientData.current()
	for _, def in Config.WingTiers do
		local row = wingRows[def.Id]
		if not row then
			continue
		end
		row.effect.Text = def.Blurb .. " " .. UpgradeMath.wingSummary(def.Id)
		local owned = snapshot.ownedWing
		local equipped = snapshot.equippedWing
		if not snapshot.ready then
			row.buy.Text = "..."
			row.buy.BackgroundColor3 = palette.panel
			row.buy.TextColor3 = palette.dim
		elseif def.Id == equipped then
			row.buy.Text = "WORN"
			row.buy.BackgroundColor3 = palette.good
			row.buy.TextColor3 = palette.ink
		elseif def.Id <= owned then
			row.buy.Text = "WEAR"
			row.buy.BackgroundColor3 = palette.gold
			row.buy.TextColor3 = palette.ink
		elseif def.Id == owned + 1 then
			row.buy.Text = GuiUtil.formatInt(def.Cost)
			if snapshot.coins < def.Cost then
				row.buy.BackgroundColor3 = palette.panel
				row.buy.TextColor3 = palette.dim
			else
				row.buy.BackgroundColor3 = palette.gold
				row.buy.TextColor3 = palette.ink
			end
		else
			row.buy.Text = "LOCKED"
			row.buy.BackgroundColor3 = palette.panel
			row.buy.TextColor3 = palette.dim
		end
	end
end

local function purchase(id: UpgradeMath.UpgradeId)
	if busy then
		return
	end
	local snapshot = ClientData.current()
	if not snapshot.ready then
		setStatus("Still warming the wax.", true)
		return
	end
	local price = UpgradeMath.cost(id, snapshot.upgrades[id])
	if not price then
		setStatus("That one is finished.", true)
		return
	end
	if snapshot.coins < price then
		setStatus("Need " .. GuiUtil.formatInt(price) .. " coins.", true)
		return
	end

	busy = true
	setStatus("Working the wax...", false)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local purchaseRemote = remotes:WaitForChild("Purchase")
	assert(purchaseRemote:IsA("RemoteFunction"))
	local ok, result = pcall(function()
		return purchaseRemote:InvokeServer(id)
	end)
	busy = false
	if not ok or typeof(result) ~= "table" then
		setStatus("The wingwright didn't answer.", true)
		return
	end
	if result.ok == true then
		ClientData.apply(result.snapshot)
		setStatus("Wax set.", false)
	else
		local message = result.error
		setStatus(if typeof(message) == "string" then message else "Couldn't buy that.", true)
	end
	refresh()
end

local function invokeWing(remoteName: string, argument: any?)
	if busy then
		return
	end
	busy = true
	setStatus("Working the wax...", false)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild(remoteName)
	assert(remote:IsA("RemoteFunction"))
	local ok, result = pcall(function()
		return remote:InvokeServer(argument)
	end)
	busy = false
	if not ok or typeof(result) ~= "table" then
		setStatus("The wingwright didn't answer.", true)
		return
	end
	if result.ok == true then
		ClientData.apply(result.snapshot)
		setStatus("Wings set.", false)
	else
		local message = result.error
		setStatus(if typeof(message) == "string" then message else "Couldn't do that.", true)
	end
	refresh()
end

local function chooseWing(tier: number)
	local snapshot = ClientData.current()
	if not snapshot.ready then
		setStatus("Still warming the wax.", true)
		return
	end
	if tier <= snapshot.ownedWing then
		if tier ~= snapshot.equippedWing then
			invokeWing("EquipWing", tier)
		end
		return
	end
	if tier ~= snapshot.ownedWing + 1 then
		setStatus("Buy the pair before that one.", true)
		return
	end
	local def = UpgradeMath.wingDef(tier)
	if snapshot.coins < def.Cost then
		setStatus("Need " .. GuiUtil.formatInt(def.Cost) .. " coins.", true)
		return
	end
	invokeWing("PurchaseWing", nil)
end

function ShopUI.open(tab: string?)
	local which = if tab == "upgrades" then "upgrades" else "wings"
	if openTab then
		openTab(which)
	end
	if shopTitle then
		shopTitle.Text = if which == "upgrades" then "WINGWRIGHT" else "WING STALL"
	end
	if shopSubtitle then
		shopSubtitle.Text = if which == "upgrades"
			then "Levels stack on the wings you wear."
			else "Buy a pair, dye it, and wear it."
	end
	screen.Enabled = true
	setStatus("", false)
	refresh()
end

function ShopUI.close()
	screen.Enabled = false
end

local function mountBestBoard(board: BasePart)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local bestLabels: { TextLabel } = {}
	local coinLabels: { TextLabel } = {}
	local function face(normal: Enum.NormalId)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "BestReadout"
		gui.Adornee = board
		gui.Face = normal
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 42
		gui.LightInfluence = 0.15
		gui.Parent = playerGui

		local root = Instance.new("Frame")
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 1)
		root.Parent = gui

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.28)
		title.Font = Enum.Font.GothamBold
		title.Text = "BEST FLIGHT"
		title.TextColor3 = palette.gold
		title.TextScaled = true
		title.Parent = root

		local distance = Instance.new("TextLabel")
		distance.BackgroundTransparency = 1
		distance.Position = UDim2.fromScale(0, 0.3)
		distance.Size = UDim2.fromScale(1, 0.34)
		distance.Font = Enum.Font.GothamBold
		distance.Text = "0 m"
		distance.TextColor3 = palette.cream
		distance.TextScaled = true
		distance.Parent = root
		table.insert(bestLabels, distance)

		local coins = Instance.new("TextLabel")
		coins.BackgroundTransparency = 1
		coins.Position = UDim2.fromScale(0, 0.66)
		coins.Size = UDim2.fromScale(1, 0.26)
		coins.Font = Enum.Font.Gotham
		coins.Text = "0 coins"
		coins.TextColor3 = palette.gold
		coins.TextScaled = true
		coins.Parent = root
		table.insert(coinLabels, coins)
	end

	face(Enum.NormalId.Front)
	face(Enum.NormalId.Back)

	ClientData.onChanged(function(snapshot)
		local distanceText = GuiUtil.formatInt(snapshot.bestDistance) .. " m"
		local coinText = GuiUtil.formatInt(snapshot.coins) .. " coins"
		for _, label in bestLabels do
			label.Text = distanceText
		end
		for _, label in coinLabels do
			label.Text = coinText
		end
	end)
end

function ShopUI.start()
	local guiParent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = Instance.new("ScreenGui")
	screen.Name = "ICARUSShop"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 20
	screen.Parent = guiParent

	local dimmer = Instance.new("TextButton")
	dimmer.Name = "Dimmer"
	dimmer.BackgroundColor3 = palette.ink
	dimmer.BackgroundTransparency = 0.35
	dimmer.BorderSizePixel = 0
	dimmer.Text = ""
	dimmer.Size = UDim2.fromScale(1, 1)
	dimmer.AutoButtonColor = false
	dimmer.Parent = screen
	dimmer.MouseButton1Click:Connect(function()
		ShopUI.close()
	end)

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(0.92, 0.84)
	card.BackgroundColor3 = palette.panel
	card.BorderSizePixel = 0
	card.Parent = screen
	GuiUtil.corner(card, 16)
	GuiUtil.stroke(card, palette.gold, 1.5)
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(560, 640)
	cap.Parent = card

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(20, 14)
	title.Size = UDim2.new(1, -80, 0, 32)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 26
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = palette.gold
	title.Text = "WINGWRIGHT"
	title.Parent = card
	shopTitle = title

	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BackgroundColor3 = palette.gold
	rule.BackgroundTransparency = 0.25
	rule.BorderSizePixel = 0
	rule.Position = UDim2.fromOffset(20, 68)
	rule.Size = UDim2.new(1, -40, 0, 2)
	rule.Parent = card

	local subtitle = Instance.new("TextLabel")
	subtitle.BackgroundTransparency = 1
	subtitle.Position = UDim2.fromOffset(20, 44)
	subtitle.Size = UDim2.new(1, -40, 0, 20)
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextSize = 14
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.TextColor3 = palette.dim
	subtitle.Text = "The shrine keeps what the flight brought back."
	subtitle.Parent = card
	shopSubtitle = subtitle

	local closeButton = Instance.new("TextButton")
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -12, 0, 12)
	closeButton.Size = UDim2.fromOffset(36, 36)
	closeButton.BackgroundColor3 = palette.ink
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextSize = 18
	closeButton.TextColor3 = palette.cream
	closeButton.Text = "X"
	closeButton.Parent = card
	GuiUtil.corner(closeButton, 8)
	closeButton.MouseButton1Click:Connect(function()
		ShopUI.close()
	end)

	local function tabButton(text: string, x: number): TextButton
		local button = Instance.new("TextButton")
		button.Name = text
		button.Position = UDim2.fromOffset(x, 74)
		button.Size = UDim2.fromOffset(120, 28)
		button.Font = Enum.Font.GothamBold
		button.TextSize = 14
		button.Text = text
		button.Parent = card
		GuiUtil.corner(button, 8)
		return button
	end
	local wingsTab = tabButton("WINGS", 16)
	local upgradesTab = tabButton("UPGRADES", 144)
	local function showTab(which: string)
		wingList.Visible = which == "wings"
		upgradeList.Visible = which == "upgrades"
		wingsTab.BackgroundColor3 = if which == "wings" then palette.gold else palette.ink
		wingsTab.TextColor3 = if which == "wings" then palette.ink else palette.cream
		upgradesTab.BackgroundColor3 = if which == "upgrades" then palette.gold else palette.ink
		upgradesTab.TextColor3 = if which == "upgrades" then palette.ink else palette.cream
	end
	wingsTab.MouseButton1Click:Connect(function()
		showTab("wings")
	end)
	upgradesTab.MouseButton1Click:Connect(function()
		showTab("upgrades")
	end)

	local function scrolling(name: string): ScrollingFrame
		local frame = Instance.new("ScrollingFrame")
		frame.Name = name
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(16, 110)
		frame.Size = UDim2.new(1, -32, 1, -160)
		frame.ScrollBarThickness = 6
		frame.ScrollBarImageColor3 = palette.gold
		frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		frame.CanvasSize = UDim2.new()
		frame.Parent = card
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = frame
		return frame
	end
	wingList = scrolling("Wings")
	upgradeList = scrolling("Upgrades")
	openTab = showTab
	showTab("wings")

	local dyeRow = Instance.new("Frame")
	dyeRow.Name = "Dyes"
	dyeRow.LayoutOrder = 0
	dyeRow.Size = UDim2.new(1, 0, 0, 52)
	dyeRow.BackgroundColor3 = palette.ink
	dyeRow.BackgroundTransparency = 0.15
	dyeRow.BorderSizePixel = 0
	dyeRow.Parent = wingList
	GuiUtil.corner(dyeRow, 10)
	local dyeLabel = Instance.new("TextLabel")
	dyeLabel.BackgroundTransparency = 1
	dyeLabel.Position = UDim2.fromOffset(10, 4)
	dyeLabel.Size = UDim2.fromOffset(48, 44)
	dyeLabel.Font = Enum.Font.GothamBold
	dyeLabel.TextSize = 13
	dyeLabel.TextColor3 = palette.cream
	dyeLabel.Text = "DYE"
	dyeLabel.Parent = dyeRow
	for _, entry in Config.WingColors do
		local swatch = Instance.new("TextButton")
		swatch.Name = entry.Name
		swatch.Position = UDim2.fromOffset(58 + entry.Id * 42, 8)
		swatch.Size = UDim2.fromOffset(36, 36)
		swatch.BackgroundColor3 = entry.Color
		swatch.Text = ""
		swatch.AutoButtonColor = true
		swatch.Parent = dyeRow
		GuiUtil.corner(swatch, 8)
		GuiUtil.stroke(swatch, palette.gold, 1)
		local colorId = entry.Id
		swatch.MouseButton1Click:Connect(function()
			invokeWing("SetWingColor", colorId)
		end)
	end

	for index, def in Config.WingTiers do
		local row = Instance.new("Frame")
		row.Name = def.Name
		row.LayoutOrder = index
		row.Size = UDim2.new(1, 0, 0, 96)
		row.BackgroundColor3 = palette.ink
		row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		row.Parent = wingList
		GuiUtil.corner(row, 10)

		local nameLabel = Instance.new("TextLabel")
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromOffset(12, 8)
		nameLabel.Size = UDim2.new(1, -130, 0, 22)
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 18
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextColor3 = palette.cream
		nameLabel.Text = def.Name
		nameLabel.Parent = row

		local effect = Instance.new("TextLabel")
		effect.BackgroundTransparency = 1
		effect.Position = UDim2.fromOffset(12, 32)
		effect.Size = UDim2.new(1, -120, 0, 56)
		effect.Font = Enum.Font.Gotham
		effect.TextSize = 13
		effect.TextXAlignment = Enum.TextXAlignment.Left
		effect.TextYAlignment = Enum.TextYAlignment.Top
		effect.TextWrapped = true
		effect.TextColor3 = palette.dim
		effect.Text = def.Blurb
		effect.Parent = row

		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0)
		buy.Position = UDim2.new(1, -10, 0, 10)
		buy.Size = UDim2.fromOffset(96, 36)
		buy.Font = Enum.Font.GothamBold
		buy.TextSize = 14
		buy.TextColor3 = palette.ink
		buy.BackgroundColor3 = palette.gold
		buy.Text = "0"
		buy.Parent = row
		GuiUtil.corner(buy, 8)
		local tierId = def.Id
		buy.MouseButton1Click:Connect(function()
			chooseWing(tierId)
		end)
		wingRows[def.Id] = { effect = effect, buy = buy }
	end

	for index, id in Config.UpgradeOrder do
		local def = Config.Upgrades[id]
		local row = Instance.new("Frame")
		row.Name = id
		row.LayoutOrder = index
		row.Size = UDim2.new(1, 0, 0, 108)
		row.BackgroundColor3 = palette.ink
		row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		row.Parent = upgradeList
		GuiUtil.corner(row, 10)

		local nameLabel = Instance.new("TextLabel")
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromOffset(12, 8)
		nameLabel.Size = UDim2.new(1, -130, 0, 22)
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 18
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextColor3 = palette.cream
		nameLabel.Text = def.DisplayName
		nameLabel.Parent = row

		local level = Instance.new("TextLabel")
		level.BackgroundTransparency = 1
		level.Position = UDim2.fromOffset(12, 30)
		level.Size = UDim2.new(1, -130, 0, 16)
		level.Font = Enum.Font.Gotham
		level.TextSize = 13
		level.TextXAlignment = Enum.TextXAlignment.Left
		level.TextColor3 = palette.gold
		level.Text = "Lv 0"
		level.Parent = row

		local effect = Instance.new("TextLabel")
		effect.BackgroundTransparency = 1
		effect.Position = UDim2.fromOffset(12, 48)
		effect.Size = UDim2.new(1, -120, 0, 52)
		effect.Font = Enum.Font.Gotham
		effect.TextSize = 13
		effect.TextXAlignment = Enum.TextXAlignment.Left
		effect.TextYAlignment = Enum.TextYAlignment.Top
		effect.TextWrapped = true
		effect.TextColor3 = palette.dim
		effect.Text = def.Blurb
		effect.Parent = row

		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0)
		buy.Position = UDim2.new(1, -10, 0, 10)
		buy.Size = UDim2.fromOffset(96, 36)
		buy.Font = Enum.Font.GothamBold
		buy.TextSize = 16
		buy.TextColor3 = palette.ink
		buy.BackgroundColor3 = palette.gold
		buy.Text = "0"
		buy.Parent = row
		GuiUtil.corner(buy, 8)
		buy.MouseButton1Click:Connect(function()
			purchase(id)
		end)

		rows[id] = { level = level, effect = effect, buy = buy }
	end

	statusLabel = Instance.new("TextLabel")
	statusLabel.BackgroundTransparency = 1
	statusLabel.AnchorPoint = Vector2.new(0, 1)
	statusLabel.Position = UDim2.new(0, 20, 1, -14)
	statusLabel.Size = UDim2.new(1, -40, 0, 22)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 14
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.TextColor3 = palette.cream
	statusLabel.Text = ""
	statusLabel.Parent = card

	ClientData.onChanged(function()
		if screen.Enabled then
			refresh()
		else
			refreshBoard()
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if player ~= Players.LocalPlayer then
			return
		end
		if prompt.Name == Config.Names.ShopPrompt or prompt.Name == Config.Names.WingPrompt then
			local tab = if prompt.Name == Config.Names.WingPrompt then "wings" else "upgrades"
			if screen.Enabled then
				ShopUI.close()
			else
				ShopUI.open(tab)
			end
		end
	end)

	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 20)
		if not remotes then
			return
		end
		local getState = remotes:WaitForChild("GetState", 10)
		if getState and getState:IsA("RemoteFunction") then
			local ok, snapshot = pcall(function()
				return getState:InvokeServer()
			end)
			if ok then
				ClientData.apply(snapshot)
			end
		end
		-- The board is streamed in with the server-built world.
		local world = workspace:WaitForChild(Config.Names.WorldFolder, 20)
		if world then
			world:WaitForChild(Config.Names.ShopBoard, 10)
			refreshBoard()
			local bestPart = world:FindFirstChild(Config.Names.BestBoard, true)
			if bestPart and bestPart:IsA("BasePart") then
				mountBestBoard(bestPart)
			end
		end
	end)
end

return ShopUI
