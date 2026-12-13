--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))

local GuiUtil = {}

GuiUtil.Palette = Palette

function GuiUtil.corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
	return corner
end

function GuiUtil.stroke(parent: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function GuiUtil.gradient(parent: Instance, fromColor: Color3, toColor: Color3, rotation: number)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(fromColor, toColor)
	gradient.Rotation = rotation
	gradient.Parent = parent
	return gradient
end

function GuiUtil.formatInt(value: number): string
	local digits = tostring(math.max(0, math.floor(value + 0.5)))
	local reversed = digits:reverse():gsub("(%d%d%d)", "%1,")
	local formatted = reversed:reverse()
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return formatted
end

return GuiUtil
