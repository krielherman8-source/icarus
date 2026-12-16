--!strict
-- Recolors the local character's wings as the wax heats. The server owns the
-- moment the panels detach; this paints the approach and pops the melt burst.

local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))

local WingsVisual = {}

local lastAlpha = -1

local CREAM = Palette.feather
local EMBER = Palette.ember
local ASH = Palette.ash
local HOT = Palette.heat

local function waxColor(alpha: number): Color3
	if alpha < 0.45 then
		return CREAM:Lerp(EMBER, alpha / 0.45)
	elseif alpha < 0.78 then
		return EMBER:Lerp(HOT, (alpha - 0.45) / 0.33)
	end
	return HOT:Lerp(ASH, (alpha - 0.78) / 0.22)
end

local function eachWing(callback: (Model) -> ())
	local character = Players.LocalPlayer.Character
	if not character or character:GetAttribute("WingsMelted") == true then
		return
	end
	for _, child in character:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, -4) == "Wing" then
			callback(child)
		end
	end
end

local function paint(wing: Model, alpha: number, bursting: boolean)
	local color = if bursting then ASH else waxColor(alpha)
	local dripRate = if bursting then 70 elseif alpha < 0.28 then 0 else (alpha - 0.28) * 64
	local smokeRate = if bursting then 28 elseif alpha < 0.42 then 0 else (alpha - 0.42) * 22
	local emberRate = if bursting then 48 elseif alpha < 0.62 then 0 else (alpha - 0.62) * 40
	local glow = if bursting then 2.4 else alpha * 1.8
	for _, desc in wing:GetDescendants() do
		if desc:IsA("BasePart") then
			local role = desc:GetAttribute("Role")
			local base = desc:GetAttribute("BaseColor")
			local dyed = if typeof(base) == "Color3" then base else nil
			if role == "Feather" or role == "Wax" then
				if dyed and not bursting then
					local heat = math.clamp((alpha - 0.28) / 0.62, 0, 1)
					desc.Color = dyed:Lerp(color, heat)
				else
					desc.Color = color
				end
				if bursting then
					desc.Material = Enum.Material.Slate
				elseif alpha > 0.72 then
					desc.Material = Enum.Material.Neon
				else
					desc.Material = Enum.Material.SmoothPlastic
				end
			elseif role == "Trim" and (alpha > 0.4 or dyed) then
				if alpha > 0.4 then
					local from = dyed or Palette.gold
					desc.Color = from:Lerp(HOT, (alpha - 0.4) / 0.6)
					desc.Material = if alpha > 0.62 then Enum.Material.Neon else Enum.Material.Metal
				elseif dyed then
					desc.Color = dyed
					local stored = desc:GetAttribute("BaseMaterial")
					if stored == "Neon" then
						desc.Material = Enum.Material.Neon
					elseif stored == "Wood" then
						desc.Material = Enum.Material.Wood
					elseif stored == "SmoothPlastic" then
						desc.Material = Enum.Material.SmoothPlastic
					elseif typeof(stored) == "string" then
						desc.Material = Enum.Material.Metal
					end
				end
			end
		elseif desc:IsA("ParticleEmitter") then
			if desc.Name == "Drip" then
				desc.Rate = dripRate
				if bursting then
					desc:Emit(16)
				end
			elseif desc.Name == "Smoke" then
				desc.Rate = smokeRate
				if bursting then
					desc:Emit(12)
				end
			elseif desc.Name == "Ember" then
				desc.Rate = emberRate
				if bursting then
					desc:Emit(18)
				end
			end
		elseif desc:IsA("PointLight") and desc.Name == "HeatLight" then
			local base = desc:GetAttribute("GlowBase")
			local baseBrightness = if typeof(base) == "number" then base else 0
			desc.Brightness = baseBrightness + glow
			desc.Color = Palette.gold:Lerp(HOT, alpha)
			desc.Enabled = desc.Brightness > 0.02
		elseif desc:IsA("Trail") and alpha > 0.55 then
			desc.Color = ColorSequence.new(EMBER, HOT)
		end
	end
end

function WingsVisual.apply(alpha: number)
	local clamped = math.clamp(alpha, 0, 1)
	if math.abs(clamped - lastAlpha) < 0.02 then
		return
	end
	lastAlpha = clamped
	eachWing(function(wing)
		paint(wing, clamped, false)
	end)
end

function WingsVisual.melt()
	lastAlpha = -1
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	for _, child in character:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, -4) == "Wing" then
			paint(child, 1, true)
		end
	end
end

function WingsVisual.setTrails(enabled: boolean)
	eachWing(function(wing)
		for _, desc in wing:GetDescendants() do
			if desc:IsA("Trail") then
				desc.Enabled = enabled
			elseif desc:IsA("ParticleEmitter") and desc.Name == "Streak" then
				desc.Rate = if enabled then 5 else 0
			end
		end
	end)
end

return WingsVisual
