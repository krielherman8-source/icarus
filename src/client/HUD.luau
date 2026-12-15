--!strict

local UserInputService = game:GetService("UserInputService")

local GuiUtil = require(script.Parent.GuiUtil)
local ClientData = require(script.Parent.ClientData)

local HUD = {}

local palette = GuiUtil.Palette

local coinsLabel: TextLabel
local bestLabel: TextLabel
local sessionLabel: TextLabel
local distanceLabel: TextLabel
local altLabel: TextLabel
local hintLabel: TextLabel
local heatFill: Frame
local heatLabel: TextLabel
local heatGlowTop: Frame
local heatGlowBottom: Frame
local chargeFrame: Frame
local chargeFill: Frame
local chargeText: TextLabel
local flightCluster: Frame
local statusLabel: TextLabel
local flapButton: TextButton
local flapFill: Frame
local touchCluster: Frame

local pitchHold = 0
local yawHold = 0
local flapCallback: (() -> ())? = nil
local dodgeCallback: ((number) -> ())? = nil

local GROUND_HINT = "Cross the arch to the slingshot  ·  Hold to pull  ·  Release to fly"
local FLIGHT_HINT = "W/S pitch   A/D weave   Q/E dodge   Space flap"

local function pill(parent: Instance, position: UDim2, size: UDim2, anchor: Vector2): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = palette.panel
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	frame.AnchorPoint = anchor
	frame.Parent = parent
	GuiUtil.corner(frame, 14)
	GuiUtil.stroke(frame, palette.gold, 1.25)
	return frame
end

local function readout(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	font: Enum.Font,
	textSize: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = font
	label.TextSize = textSize
	label.TextColor3 = color
	label.TextStrokeColor3 = palette.ink
	label.TextStrokeTransparency = 0.45
	label.Parent = parent
	return label
end

local function holdPad(parent: Instance, text: string, position: UDim2, apply: (boolean) -> ())
	local button = Instance.new("TextButton")
	button.Name = text
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = position
	button.Size = UDim2.fromOffset(54, 54)
	button.BackgroundColor3 = palette.panel
	button.BackgroundTransparency = 0.08
	button.Font = Enum.Font.GothamBold
	button.TextSize = 18
	button.TextColor3 = palette.cream
	button.Text = text
	button.AutoButtonColor = true
	button.Parent = parent
	GuiUtil.corner(button, 12)
	GuiUtil.stroke(button, palette.gold, 1)
	local down = false
	local function setDown(nextDown: boolean)
		if down == nextDown then
			return
		end
		down = nextDown
		apply(nextDown)
	end
	button.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			setDown(true)
		end
	end)
	button.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			setDown(false)
		end
	end)
end

function HUD.stickPitch(): number
	return math.clamp(pitchHold, -1, 1)
end

function HUD.stickYaw(): number
	return math.clamp(yawHold, -1, 1)
end

function HUD.onFlap(callback: () -> ())
	flapCallback = callback
end

function HUD.onDodge(callback: (number) -> ())
	dodgeCallback = callback
end

function HUD.setFlap(visible: boolean, ratio: number)
	if not flapButton then
		return
	end
	flapButton.Visible = visible
	local ready = ratio >= 0.98
	flapFill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	flapButton.Text = if ready then "FLAP" else "···"
	flapButton.TextColor3 = if ready then palette.ink else palette.cream
	flapButton.BackgroundColor3 = if ready then palette.gold else palette.panel
end

function HUD.start()
	local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ICARUSHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local coinPill = pill(gui, UDim2.fromOffset(16, 12), UDim2.fromOffset(220, 62), Vector2.zero)
	coinsLabel = readout(
		coinPill,
		UDim2.fromOffset(14, 6),
		UDim2.new(1, -24, 0, 28),
		Enum.Font.GothamBold,
		22,
		palette.gold
	)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.Text = "0 coins"
	coinsLabel.TextStrokeTransparency = 1

	bestLabel = readout(
		coinPill,
		UDim2.fromOffset(14, 34),
		UDim2.new(1, -24, 0, 20),
		Enum.Font.Gotham,
		14,
		palette.dim
	)
	bestLabel.TextXAlignment = Enum.TextXAlignment.Left
	bestLabel.Text = "Best 0 m"
	bestLabel.TextStrokeTransparency = 1

	sessionLabel =
		readout(gui, UDim2.fromOffset(16, 78), UDim2.fromOffset(320, 18), Enum.Font.Gotham, 13, palette.gold)
	sessionLabel.TextXAlignment = Enum.TextXAlignment.Left
	sessionLabel.Text = ""
	sessionLabel.Visible = false

	flightCluster = Instance.new("Frame")
	flightCluster.BackgroundColor3 = palette.ink
	flightCluster.BackgroundTransparency = 0.38
	flightCluster.AnchorPoint = Vector2.new(0.5, 0)
	flightCluster.Position = UDim2.new(0.5, 0, 0, 8)
	flightCluster.Size = UDim2.fromOffset(280, 96)
	flightCluster.Visible = false
	flightCluster.Parent = gui
	GuiUtil.corner(flightCluster, 16)
	GuiUtil.stroke(flightCluster, palette.gold, 1.25)

	distanceLabel = readout(
		flightCluster,
		UDim2.fromOffset(8, 4),
		UDim2.new(1, -16, 0, 48),
		Enum.Font.GothamBold,
		40,
		palette.cream
	)
	distanceLabel.TextScaled = true
	distanceLabel.Text = "0 m"

	altLabel = readout(
		flightCluster,
		UDim2.fromOffset(8, 52),
		UDim2.new(1, -16, 0, 20),
		Enum.Font.Gotham,
		15,
		palette.sea
	)
	altLabel.Text = "ALT 0    AIR 0"

	statusLabel = readout(
		flightCluster,
		UDim2.fromOffset(8, 72),
		UDim2.new(1, -16, 0, 18),
		Enum.Font.GothamBold,
		14,
		palette.heat
	)
	statusLabel.Text = ""

	local heatHolder = Instance.new("Frame")
	heatHolder.Name = "Heat"
	heatHolder.AnchorPoint = Vector2.new(1, 0.5)
	heatHolder.Position = UDim2.new(1, -16, 0.55, 0)
	heatHolder.Size = UDim2.new(0, 28, 0.34, 0)
	heatHolder.BackgroundColor3 = palette.ink
	heatHolder.BackgroundTransparency = 0.15
	heatHolder.BorderSizePixel = 0
	heatHolder.Visible = false
	heatHolder.Parent = gui
	GuiUtil.corner(heatHolder, 10)
	GuiUtil.stroke(heatHolder, palette.gold, 1)

	heatFill = Instance.new("Frame")
	heatFill.Name = "Fill"
	heatFill.AnchorPoint = Vector2.new(0, 1)
	heatFill.Position = UDim2.new(0, 4, 1, -4)
	heatFill.Size = UDim2.new(1, -8, 0, 0)
	heatFill.BackgroundColor3 = palette.sea
	heatFill.BorderSizePixel = 0
	heatFill.Parent = heatHolder
	GuiUtil.corner(heatFill, 8)
	GuiUtil.gradient(heatFill, palette.seaBright, palette.heat, 90)

	local heatTitle = readout(
		heatHolder,
		UDim2.new(0.5, -36, 0, -22),
		UDim2.fromOffset(72, 16),
		Enum.Font.GothamBold,
		13,
		palette.cream
	)
	heatTitle.Name = "HeatTitle"
	heatTitle.AnchorPoint = Vector2.new(0, 0)
	heatTitle.TextXAlignment = Enum.TextXAlignment.Center
	heatTitle.Text = "HEAT"
	heatTitle.Visible = false
	heatLabel = heatTitle

	heatGlowTop = Instance.new("Frame")
	heatGlowTop.BackgroundColor3 = palette.heat
	heatGlowTop.BackgroundTransparency = 1
	heatGlowTop.BorderSizePixel = 0
	heatGlowTop.Size = UDim2.fromScale(1, 0.1)
	heatGlowTop.Visible = false
	heatGlowTop.Parent = gui

	heatGlowBottom = Instance.new("Frame")
	heatGlowBottom.BackgroundColor3 = palette.heat
	heatGlowBottom.BackgroundTransparency = 1
	heatGlowBottom.BorderSizePixel = 0
	heatGlowBottom.AnchorPoint = Vector2.new(0, 1)
	heatGlowBottom.Position = UDim2.fromScale(0, 1)
	heatGlowBottom.Size = UDim2.fromScale(1, 0.08)
	heatGlowBottom.Visible = false
	heatGlowBottom.Parent = gui

	chargeFrame = Instance.new("Frame")
	chargeFrame.AnchorPoint = Vector2.new(0.5, 1)
	chargeFrame.Position = UDim2.new(0.5, 0, 1, -28)
	chargeFrame.Size = UDim2.new(0.56, 0, 0, 18)
	chargeFrame.BackgroundColor3 = palette.ink
	chargeFrame.BackgroundTransparency = 0.12
	chargeFrame.BorderSizePixel = 0
	chargeFrame.Visible = false
	chargeFrame.Parent = gui
	GuiUtil.corner(chargeFrame, 9)
	GuiUtil.stroke(chargeFrame, palette.gold, 1)

	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(460, 18)
	constraint.Parent = chargeFrame

	chargeFill = Instance.new("Frame")
	chargeFill.Size = UDim2.fromScale(0, 1)
	chargeFill.BackgroundColor3 = palette.gold
	chargeFill.BorderSizePixel = 0
	chargeFill.Parent = chargeFrame
	GuiUtil.corner(chargeFill, 9)
	GuiUtil.gradient(chargeFill, palette.gold, palette.heat, 0)

	chargeText = readout(
		gui,
		UDim2.new(0.5, -160, 1, -78),
		UDim2.fromOffset(320, 22),
		Enum.Font.GothamBold,
		16,
		palette.cream
	)
	chargeText.AnchorPoint = Vector2.new(0, 0)
	chargeText.TextXAlignment = Enum.TextXAlignment.Center
	chargeText.Text = "Hold to pull back"
	chargeText.Visible = false

	hintLabel =
		readout(gui, UDim2.new(0.5, 0, 1, -8), UDim2.new(0.92, 0, 0, 22), Enum.Font.Gotham, 14, palette.cream)
	hintLabel.AnchorPoint = Vector2.new(0.5, 1)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Center
	hintLabel.TextTransparency = 0.05
	hintLabel.Text = GROUND_HINT
	hintLabel.Parent = gui

	flapButton = Instance.new("TextButton")
	flapButton.Name = "Flap"
	flapButton.AnchorPoint = Vector2.new(0, 1)
	flapButton.Position = UDim2.new(0, 18, 1, -24)
	flapButton.Size = UDim2.fromOffset(84, 84)
	flapButton.BackgroundColor3 = palette.gold
	flapButton.Font = Enum.Font.GothamBold
	flapButton.TextSize = 18
	flapButton.TextColor3 = palette.ink
	flapButton.Text = "FLAP"
	flapButton.Visible = false
	flapButton.Parent = gui
	GuiUtil.corner(flapButton, 18)
	GuiUtil.stroke(flapButton, palette.goldBright, 1.5)
	flapFill = Instance.new("Frame")
	flapFill.Name = "Ready"
	flapFill.Size = UDim2.fromScale(1, 1)
	flapFill.BackgroundColor3 = palette.cream
	flapFill.BackgroundTransparency = 0.82
	flapFill.BorderSizePixel = 0
	flapFill.ZIndex = 0
	flapButton.ZIndex = 1
	flapFill.Parent = flapButton
	GuiUtil.corner(flapFill, 18)
	flapButton.MouseButton1Click:Connect(function()
		if flapCallback then
			flapCallback()
		end
	end)

	touchCluster = Instance.new("Frame")
	touchCluster.Name = "Steer"
	touchCluster.AnchorPoint = Vector2.new(0, 1)
	touchCluster.Position = UDim2.new(0, 118, 1, -28)
	touchCluster.Size = UDim2.fromOffset(168, 168)
	touchCluster.BackgroundTransparency = 1
	touchCluster.Visible = false
	touchCluster.Parent = gui
	holdPad(touchCluster, "W", UDim2.fromOffset(84, 28), function(down)
		pitchHold += if down then 1 else -1
	end)
	holdPad(touchCluster, "S", UDim2.fromOffset(84, 140), function(down)
		pitchHold += if down then -1 else 1
	end)
	holdPad(touchCluster, "A", UDim2.fromOffset(28, 84), function(down)
		yawHold += if down then -1 else 1
	end)
	holdPad(touchCluster, "D", UDim2.fromOffset(140, 84), function(down)
		yawHold += if down then 1 else -1
	end)
	local function dodgePad(text: string, position: UDim2, dir: number)
		local button = Instance.new("TextButton")
		button.Name = "Dodge" .. text
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = position
		button.Size = UDim2.fromOffset(64, 36)
		button.BackgroundColor3 = palette.gold
		button.Font = Enum.Font.GothamBold
		button.TextSize = 14
		button.TextColor3 = palette.ink
		button.Text = text
		button.Parent = touchCluster
		GuiUtil.corner(button, 10)
		button.MouseButton1Click:Connect(function()
			if dodgeCallback then
				dodgeCallback(dir)
			end
		end)
	end
	dodgePad("◀", UDim2.fromOffset(42, 196), -1)
	dodgePad("▶", UDim2.fromOffset(126, 196), 1)
	touchCluster.Size = UDim2.fromOffset(168, 220)

	ClientData.onChanged(function(snapshot)
		coinsLabel.Text = GuiUtil.formatInt(snapshot.coins) .. " coins"
		bestLabel.Text = "Best " .. GuiUtil.formatInt(snapshot.bestDistance) .. " m"
		sessionLabel.Visible = snapshot.sessionOnly
		sessionLabel.Text = if snapshot.sessionOnly
			then "Studio session — progress stays on this server only"
			else ""
		if not snapshot.ready then
			hintLabel.Text = "Warming the wax..."
		elseif not flightCluster.Visible and not chargeFrame.Visible then
			hintLabel.Text = GROUND_HINT
		end
	end)
end

function HUD.setHint(text: string)
	hintLabel.Text = text
	hintLabel.Visible = true
end

function HUD.setCharge(visible: boolean, alpha: number)
	chargeFrame.Visible = visible
	chargeText.Visible = visible
	hintLabel.Visible = not visible
	if not visible then
		if not flightCluster.Visible then
			local snapshot = ClientData.current()
			hintLabel.Text = if snapshot.ready then GROUND_HINT else "Warming the wax..."
			hintLabel.Visible = true
		end
		return
	end
	local clamped = math.clamp(alpha, 0, 1)
	chargeFill.Size = UDim2.fromScale(clamped, 1)
	local percent = tostring(math.floor(clamped * 100 + 0.5))
	if clamped < 0.18 then
		chargeText.Text = "Too light — let it rise"
	elseif clamped > 0.82 then
		chargeText.Text = "PEAK — release!  " .. percent .. "%"
	else
		chargeText.Text = "Timing  " .. percent .. "%"
	end
end

function HUD.setFlightVisible(visible: boolean)
	flightCluster.Visible = visible
	heatFill.Parent.Visible = visible
	heatLabel.Visible = visible
	heatGlowTop.Visible = visible
	heatGlowBottom.Visible = visible
	flapButton.Visible = visible
	touchCluster.Visible = visible and UserInputService.TouchEnabled
	hintLabel.Visible = true
	if not visible then
		pitchHold = 0
		yawHold = 0
		heatGlowTop.BackgroundTransparency = 1
		heatGlowBottom.BackgroundTransparency = 1
		local snapshot = ClientData.current()
		hintLabel.Text = if snapshot.ready then GROUND_HINT else "Warming the wax..."
	else
		hintLabel.Text = if UserInputService.TouchEnabled
			then "Weave, dodge, flap, and drag the right side"
			else FLIGHT_HINT
	end
end

function HUD.setFlightReadout(
	distance: number,
	altitude: number,
	speed: number,
	heat: number,
	maxHeat: number,
	status: string
)
	distanceLabel.Text = GuiUtil.formatInt(distance) .. " m"
	altLabel.Text = string.format("ALT %d     AIR %d", math.floor(altitude + 0.5), math.floor(speed + 0.5))
	statusLabel.Text = status
	local alpha = if maxHeat <= 0 then 0 else math.clamp(heat / maxHeat, 0, 1)
	heatFill.Size = UDim2.new(1, -8, alpha, 0)
	local haze = if alpha < 0.62 then 1 else 0.42 + 0.32 * (1 - alpha)
	heatGlowTop.BackgroundTransparency = haze
	heatGlowBottom.BackgroundTransparency = math.clamp(haze + 0.08, 0, 1)
end

return HUD
