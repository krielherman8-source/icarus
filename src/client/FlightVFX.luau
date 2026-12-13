--!strict
-- Local flight atmosphere, splashdown, and milestone-pass flashes.
-- Kept cheap: one atmosphere lerp, short-lived emitters, no blur or depth of field.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))

local FlightVFX = {}

local atmosphere: Atmosphere? = nil
local correction: ColorCorrectionEffect? = nil
local clouds: Clouds? = nil
local baseDensity = 0.28
local baseHaze = 1.05
local baseOffset = 0.18
local baseAtmoColor = Color3.fromRGB(198, 214, 228)
local baseDecay = Color3.fromRGB(196, 156, 112)
local baseTint = Color3.fromRGB(255, 244, 228)
local baseCover = 0.42
local baseCloudColor = Color3.fromRGB(255, 250, 244)
local ready = false

local WARM = Color3.fromRGB(255, 176, 110)
local HAZE = Color3.fromRGB(255, 196, 140)

local function capture()
	local foundAtmo = Lighting:FindFirstChild("ICARUS_Atmosphere")
	local foundColor = Lighting:FindFirstChild("ICARUS_ColorCorrectionEffect")
	local foundClouds = Lighting:FindFirstChild("ICARUS_Clouds")
	if foundAtmo and foundAtmo:IsA("Atmosphere") then
		atmosphere = foundAtmo
		baseDensity = foundAtmo.Density
		baseHaze = foundAtmo.Haze
		baseOffset = foundAtmo.Offset
		baseAtmoColor = foundAtmo.Color
		baseDecay = foundAtmo.Decay
	end
	if foundColor and foundColor:IsA("ColorCorrectionEffect") then
		correction = foundColor
		baseTint = foundColor.TintColor
	end
	if foundClouds and foundClouds:IsA("Clouds") then
		clouds = foundClouds
		baseCover = foundClouds.Cover
		baseCloudColor = foundClouds.Color
	end
	ready = atmosphere ~= nil
end

function FlightVFX.start()
	task.spawn(function()
		Lighting:WaitForChild("ICARUS_Atmosphere", 20)
		capture()
	end)
end

function FlightVFX.setHeat(alpha: number, altitude: number)
	if not ready then
		capture()
	end
	local heat = math.clamp(alpha, 0, 1)
	local high = math.clamp((altitude - 40) / 160, 0, 1)
	local warm = math.clamp(heat * 0.85 + high * heat * 0.25, 0, 1)
	local atmo = atmosphere
	if atmo then
		atmo.Density = baseDensity + warm * 0.08
		atmo.Haze = baseHaze + warm * 1.15
		atmo.Offset = baseOffset + high * 0.08
		atmo.Color = baseAtmoColor:Lerp(HAZE, warm * 0.55)
		atmo.Decay = baseDecay:Lerp(Palette.ember, warm * 0.7)
	end
	local grade = correction
	if grade then
		grade.TintColor = baseTint:Lerp(WARM, warm * 0.42)
		grade.Saturation = 0.12 + warm * 0.08
	end
	local deck = clouds
	if deck then
		deck.Cover = math.clamp(baseCover + high * 0.12, 0, 0.7)
		deck.Color = baseCloudColor:Lerp(Color3.fromRGB(255, 214, 170), warm * 0.65)
	end
end

function FlightVFX.clearHeat()
	FlightVFX.setHeat(0, 0)
end

local function burstEmitter(
	parent: BasePart,
	color: Color3,
	rateTexture: string,
	count: number,
	speed: NumberRange,
	accel: Vector3,
	size: number
)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = rateTexture
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.35, 0.8)
	emitter.Speed = speed
	emitter.Acceleration = accel
	emitter.SpreadAngle = Vector2.new(28, 28)
	emitter.Rotation = NumberRange.new(0, 180)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.LightEmission = 0.35
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, size * 0.15),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(color)
	emitter.Parent = parent
	emitter:Emit(count)
end

function FlightVFX.splash(position: Vector3)
	local host = Instance.new("Part")
	host.Name = "Splash"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.Position = Vector3.new(position.X, Config.World.SeaLevel + 0.6, position.Z)
	host.Parent = workspace
	burstEmitter(
		host,
		Palette.foam,
		"rbxasset://textures/particles/smoke_main.dds",
		28,
		NumberRange.new(6, 14),
		Vector3.new(0, -12, 0),
		2.4
	)
	burstEmitter(
		host,
		Palette.sea,
		"rbxasset://textures/particles/sparkles_main.dds",
		18,
		NumberRange.new(4, 10),
		Vector3.new(0, -18, 0),
		0.8
	)
	Debris:AddItem(host, 2)
end

function FlightVFX.hazardBurst(position: Vector3, color: Color3)
	local host = Instance.new("Part")
	host.Name = "SkyBoltHit"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.Position = position
	host.Parent = workspace
	burstEmitter(
		host,
		color,
		"rbxasset://textures/particles/sparkles_main.dds",
		22,
		NumberRange.new(8, 18),
		Vector3.new(0, 4, 0),
		1.3
	)
	burstEmitter(
		host,
		Palette.cream,
		"rbxasset://textures/particles/smoke_main.dds",
		10,
		NumberRange.new(2, 6),
		Vector3.new(0, 2, 0),
		2.2
	)
	Debris:AddItem(host, 1.4)
end

function FlightVFX.celebrate(distance: number)
	local world = workspace:FindFirstChild(Config.Names.WorldFolder)
	local course = world and world:FindFirstChild("Course")
	if not course then
		return
	end
	for _, child in course:GetChildren() do
		if child:GetAttribute("Distance") ~= distance then
			continue
		end
		for _, desc in child:GetDescendants() do
			if desc:IsA("ParticleEmitter") and desc.Name == "Celebrate" then
				desc:Emit(22)
			elseif desc:IsA("PointLight") and desc.Name == "PassLight" then
				desc.Brightness = 4
				local token = desc
				task.delay(0.45, function()
					if token.Parent then
						token.Brightness = 0.15
					end
				end)
			elseif desc:IsA("BasePart") and desc.Name == "Lintel" then
				local original = desc.Color
				desc.Color = Palette.goldBright
				TweenService:Create(desc, TweenInfo.new(0.7), { Color = original }):Play()
			end
		end
	end
end

return FlightVFX
