--!strict
-- Layered feather wings on the torso. Hinges are Motor6Ds so every client can
-- flap them locally. Upgrade levels change the tier the next time wings grow.
-- The server detaches the panels when the wax gives way.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterUtil = require(script.Parent.CharacterUtil)
local DataService = require(script.Parent.DataService)
local WingMeshes = require(script.Parent.WingMeshes)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))
local UpgradeMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UpgradeMath"))

local WingsService = {}

type FeatherSpec = {
	len: number,
	width: number,
	y: number,
	z: number,
	roll: number,
	pitch: number,
}

type TierSpec = {
	span: number,
	feathers: { FeatherSpec },
	gilded: boolean,
}

local TIERS: { [number]: TierSpec } = {
	[0] = {
		span = 5.4,
		gilded = false,
		feathers = {
			{ len = 5.1, width = 1.7, y = 0.1, z = 0.22, roll = 8, pitch = -7 },
			{ len = 4.2, width = 1.35, y = -0.06, z = -0.48, roll = 14, pitch = -2 },
			{ len = 3.3, width = 1.1, y = 0.26, z = 0.7, roll = 4, pitch = -12 },
		},
	},
	[1] = {
		span = 6.2,
		gilded = true,
		feathers = {
			{ len = 5.8, width = 1.55, y = 0.12, z = 0.28, roll = 7, pitch = -8 },
			{ len = 5.0, width = 1.3, y = 0.0, z = -0.15, roll = 11, pitch = -4 },
			{ len = 4.1, width = 1.15, y = -0.08, z = -0.58, roll = 16, pitch = -1 },
			{ len = 3.2, width = 0.95, y = 0.28, z = 0.72, roll = 3, pitch = -13 },
		},
	},
	[2] = {
		span = 7.1,
		gilded = true,
		feathers = {
			{ len = 6.6, width = 1.45, y = 0.14, z = 0.32, roll = 6, pitch = -9 },
			{ len = 5.8, width = 1.25, y = 0.04, z = 0.0, roll = 10, pitch = -5 },
			{ len = 4.9, width = 1.12, y = -0.06, z = -0.38, roll = 14, pitch = -2 },
			{ len = 4.0, width = 0.98, y = -0.1, z = -0.7, roll = 18, pitch = 1 },
			{ len = 3.1, width = 0.86, y = 0.3, z = 0.74, roll = 3, pitch = -14 },
		},
	},
	[3] = {
		span = 8.0,
		gilded = true,
		feathers = {
			{ len = 7.4, width = 1.38, y = 0.16, z = 0.36, roll = 5, pitch = -10 },
			{ len = 6.6, width = 1.22, y = 0.06, z = 0.08, roll = 9, pitch = -6 },
			{ len = 5.7, width = 1.08, y = -0.02, z = -0.22, roll = 12, pitch = -3 },
			{ len = 4.8, width = 0.96, y = -0.08, z = -0.5, roll = 16, pitch = 0 },
			{ len = 3.8, width = 0.84, y = -0.12, z = -0.78, roll = 20, pitch = 2 },
			{ len = 2.9, width = 0.74, y = 0.32, z = 0.76, roll = 3, pitch = -14 },
		},
	},
	[4] = {
		span = 8.6,
		gilded = true,
		feathers = {
			{ len = 8.2, width = 1.3, y = 0.18, z = 0.4, roll = 4, pitch = -11 },
			{ len = 7.2, width = 1.16, y = 0.08, z = 0.12, roll = 8, pitch = -7 },
			{ len = 6.2, width = 1.02, y = 0, z = -0.16, roll = 12, pitch = -4 },
			{ len = 5.2, width = 0.9, y = -0.08, z = -0.44, roll = 16, pitch = -1 },
			{ len = 4.1, width = 0.8, y = -0.12, z = -0.72, roll = 20, pitch = 2 },
			{ len = 3.1, width = 0.7, y = 0.34, z = 0.78, roll = 2, pitch = -15 },
		},
	},
	[5] = {
		span = 9.4,
		gilded = true,
		feathers = {
			{ len = 9.1, width = 1.22, y = 0.2, z = 0.46, roll = 3, pitch = -12 },
			{ len = 8.0, width = 1.1, y = 0.1, z = 0.16, roll = 7, pitch = -8 },
			{ len = 6.9, width = 0.98, y = 0.02, z = -0.12, roll = 11, pitch = -5 },
			{ len = 5.8, width = 0.86, y = -0.06, z = -0.4, roll = 15, pitch = -2 },
			{ len = 4.6, width = 0.76, y = -0.12, z = -0.68, roll = 19, pitch = 1 },
			{ len = 3.4, width = 0.66, y = 0.36, z = 0.82, roll = 2, pitch = -16 },
		},
	},
}

local LOOK = {
	[0] = {
		frame = Palette.wood,
		trim = Palette.woodDark,
		feather = Palette.feather,
		shade = Palette.featherShade,
		trailA = Palette.cream,
		trailB = Palette.sand,
	},
	[1] = {
		frame = Palette.bronze,
		trim = Palette.bronze,
		feather = Palette.feather,
		shade = Color3.fromRGB(214, 186, 150),
		trailA = Palette.cream,
		trailB = Palette.bronze,
	},
	[2] = {
		frame = Palette.marble,
		trim = Palette.seaBright,
		feather = Color3.fromRGB(236, 244, 248),
		shade = Color3.fromRGB(186, 214, 220),
		trailA = Palette.sea,
		trailB = Palette.cream,
	},
	[3] = {
		frame = Palette.ember,
		trim = Palette.heat,
		feather = Color3.fromRGB(255, 214, 170),
		shade = Color3.fromRGB(255, 150, 80),
		trailA = Palette.ember,
		trailB = Palette.heat,
	},
	[4] = {
		frame = Palette.gold,
		trim = Palette.goldBright,
		feather = Color3.fromRGB(255, 236, 196),
		shade = Palette.gold,
		trailA = Palette.goldBright,
		trailB = Palette.cream,
	},
	[5] = {
		frame = Palette.goldBright,
		trim = Color3.fromRGB(255, 244, 210),
		feather = Color3.fromRGB(255, 250, 236),
		shade = Palette.goldBright,
		trailA = Color3.fromRGB(255, 244, 210),
		trailB = Palette.heat,
	},
}

local function tierFor(player: Player): number
	local profile = DataService.get(player)
	if not profile then
		return 0
	end
	return UpgradeMath.clampWing(profile.data.equippedWing)
end

local function colorFor(player: Player): number
	local profile = DataService.get(player)
	if not profile then
		return 0
	end
	return UpgradeMath.clampColor(profile.data.wingColor)
end

local TIP: { [number]: { color: Color3, material: Enum.Material } } = {
	[0] = { color = Palette.feather, material = Enum.Material.Wood },
	[1] = { color = Palette.bronze, material = Enum.Material.Metal },
	[2] = { color = Color3.fromRGB(52, 58, 70), material = Enum.Material.SmoothPlastic },
	[3] = { color = Color3.fromRGB(255, 196, 60), material = Enum.Material.Neon },
	[4] = { color = Palette.goldBright, material = Enum.Material.Metal },
	[5] = { color = Color3.fromRGB(255, 236, 160), material = Enum.Material.Neon },
}

-- Back harness colour per tier (Blender "Harness" piece, colorKey "strap").
local STRAP: { [number]: Color3 } = {
	[0] = Color3.fromRGB(104, 72, 44),
	[1] = Color3.fromRGB(92, 58, 36),
	[2] = Color3.fromRGB(60, 66, 78),
	[3] = Color3.fromRGB(110, 34, 24),
	[4] = Color3.fromRGB(120, 82, 30),
	[5] = Color3.fromRGB(235, 225, 205),
}

local function blankPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local created = Instance.new("Part")
	created.Name = name
	created.Size = size
	created.Color = color
	created.Material = material
	created.Anchored = false
	created.CanCollide = false
	created.CanTouch = false
	created.CanQuery = false
	created.Massless = true
	created.CastShadow = false
	created.TopSurface = Enum.SurfaceType.Smooth
	created.BottomSurface = Enum.SurfaceType.Smooth
	return created
end

local function hinge(part0: BasePart, part1: BasePart, name: string, c0: CFrame): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = CFrame.identity
	motor.Parent = part1
	part1.CFrame = part0.CFrame * c0
	return motor
end

local function emitter(
	parent: BasePart,
	name: string,
	texture: string,
	color: Color3,
	speed: NumberRange,
	accel: Vector3,
	size0: number
): ParticleEmitter
	local drip = Instance.new("ParticleEmitter")
	drip.Name = name
	drip.Texture = texture
	drip.Rate = 0
	drip.Lifetime = NumberRange.new(0.35, 0.85)
	drip.Speed = speed
	drip.Acceleration = accel
	drip.SpreadAngle = Vector2.new(16, 16)
	drip.Rotation = NumberRange.new(0, 180)
	drip.RotSpeed = NumberRange.new(-30, 30)
	drip.LightEmission = 0.4
	drip.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size0),
		NumberSequenceKeypoint.new(1, size0 * 0.12),
	})
	drip.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	drip.Color = ColorSequence.new(color, Palette.ash)
	drip.Enabled = true
	drip.Parent = parent
	return drip
end

local function addTrail(
	feather: BasePart,
	side: number,
	length: number,
	colorA: Color3,
	colorB: Color3,
	along: number?,
	leadZ: number?
)
	local span = along or 0.35
	local z = leadZ or 0
	local lead = Instance.new("Attachment")
	lead.Name = "TrailLead"
	lead.Position = Vector3.new(side * length * span, 0.05, z)
	lead.Parent = feather
	local tail = Instance.new("Attachment")
	tail.Name = "TrailTail"
	tail.Position = Vector3.new(side * length * span, -0.05, 0.15)
	tail.Parent = feather
	local trail = Instance.new("Trail")
	trail.Name = "Ribbon"
	trail.Attachment0 = lead
	trail.Attachment1 = tail
	trail.Lifetime = 0.5
	trail.MinLength = 0.05
	trail.FaceCamera = true
	trail.LightEmission = 0.85
	trail.Enabled = false
	trail.Color = ColorSequence.new(colorA, colorB)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	trail.Parent = feather
end

local function clearAttached(character: Model)
	for _, child in character:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, -4) == "Wing" then
			child:Destroy()
		end
	end
end

function WingsService.regrow(character: Model)
	clearAttached(character)
	local torso = CharacterUtil.torso(character)
	if not torso then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	local tier = if player then tierFor(player) else 0
	local spec = TIERS[tier] or TIERS[0]
	local look = LOOK[tier] or LOOK[0]
	local dye = if player then UpgradeMath.wingColor(colorFor(player)) else Palette.feather
	local featherColor = look.feather:Lerp(dye, 0.62)
	local shadeColor = look.shade:Lerp(dye, 0.45)
	local trailA = dye:Lerp(look.trailA, 0.35)
	character:SetAttribute("WingTier", tier)
	character:SetAttribute("WingColor", if player then colorFor(player) else 0)

	for _, side in { -1, 1 } do
		local model = Instance.new("Model")
		model.Name = if side < 0 then "LeftWing" else "RightWing"
		model:SetAttribute("Side", side)
		model:SetAttribute("Tier", tier)

		local bone = blankPart("Bone", Vector3.new(0.55, 0.55, 0.7), look.frame, Enum.Material.Metal)
		bone:SetAttribute("Role", "Frame")
		bone.Parent = model
		-- Blender wings root on the upper back (shoulder blades); the old part wings keep their shoulder hinge.
		local meshSet = if Config.Wings.UseBlenderMeshes then WingMeshes.get(tier, side) else nil
		local hingeAt = if meshSet then CFrame.new(meshSet.hinge) else CFrame.new(side * 1.05, 0.42, 0.15)
		hinge(torso, bone, "WingHinge", hingeAt * CFrame.Angles(0, 0, math.rad(side * 8)))

		local light = Instance.new("PointLight")
		light.Name = "HeatLight"
		local glowBase = if tier >= 5 then 0.65 elseif tier >= 4 then 0.4 elseif tier >= 3 then 0.18 else 0
		light.Color = look.trim:Lerp(dye, 0.4)
		light.Range = 10
		light.Brightness = glowBase
		light.Enabled = glowBase > 0
		light:SetAttribute("GlowBase", glowBase)
		light.Parent = bone

		if meshSet then
			bone.Transparency = 1
			model:SetAttribute("MeshWings", true)
			local hand =
				blankPart("Hand", Vector3.new(0.2, 0.2, 0.2), look.frame, Enum.Material.SmoothPlastic)
			hand.Transparency = 1
			hand:SetAttribute("Role", "Frame")
			hand.Parent = model
			hinge(bone, hand, "Feather1", CFrame.new(meshSet.wrist))

			local tip = TIP[tier] or TIP[0]
			local function colorForKey(colorKey: string): Color3
				if colorKey == "strap" then
					return STRAP[tier] or STRAP[0]
				elseif colorKey == "shade" then
					return shadeColor
				elseif colorKey == "frame" then
					return look.frame
				elseif colorKey == "wax" then
					return Palette.cream
				elseif colorKey == "tip" then
					return if tier == 0 then look.trim else tip.color
				end
				return featherColor
			end
			local function materialForKey(colorKey: string): Enum.Material
				if colorKey == "strap" then
					return Enum.Material.Leather
				elseif colorKey == "frame" then
					return if tier == 0 then Enum.Material.Wood else Enum.Material.Metal
				elseif colorKey == "tip" then
					return tip.material
				end
				return Enum.Material.SmoothPlastic
			end

			local waxPart: BasePart? = nil
			local primaryPart: BasePart? = nil
			local primarySize = Vector3.zero
			for _, template in meshSet.templates do
				local piece = template.piece
				local panel = template.part:Clone()
				local color = colorForKey(piece.colorKey)
				local material = materialForKey(piece.colorKey)
				panel.Color = color
				panel.Material = material
				panel:SetAttribute("BaseColor", color)
				panel:SetAttribute("BaseMaterial", material.Name)
				panel.Parent = model
				local parent: BasePart = if piece.joint == "wrist"
					then hand
					elseif piece.joint == "torso" then torso
					else bone
				local motor = hinge(parent, panel, "Mesh" .. piece.name, CFrame.identity)
				motor.C1 = template.c1
				panel.CFrame = parent.CFrame * motor.C0 * motor.C1:Inverse()
				if piece.name == "Wax" then
					waxPart = panel
				elseif piece.name == "Primaries" then
					primaryPart = panel
					primarySize = piece.size
				end
			end
			local effectHost = waxPart or bone
			emitter(
				effectHost,
				"Drip",
				"rbxasset://textures/particles/sparkles_main.dds",
				Palette.gold,
				NumberRange.new(1, 3),
				Vector3.new(0, -46, 0),
				0.36
			)
			emitter(
				effectHost,
				"Smoke",
				"rbxasset://textures/particles/smoke_main.dds",
				Color3.fromRGB(90, 80, 74),
				NumberRange.new(0.4, 1.4),
				Vector3.new(0, 2, 0),
				1.1
			)
			emitter(
				effectHost,
				"Ember",
				"rbxasset://textures/particles/sparkles_main.dds",
				Palette.heat,
				NumberRange.new(2, 6),
				Vector3.new(0, 1, 0),
				0.28
			)
			local streakHost = primaryPart or effectHost
			local streakSpan = if primaryPart then primarySize.X else 1
			addTrail(streakHost, side, streakSpan, trailA, look.trailB, 0.45, 0.15)
			local streak = Instance.new("ParticleEmitter")
			streak.Name = "Streak"
			streak.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			streak.Rate = 0
			streak.Lifetime = NumberRange.new(0.18, 0.35)
			streak.Speed = NumberRange.new(0, 0.4)
			streak.LightEmission = 0.85
			streak.LockedToPart = true
			streak.Size = NumberSequence.new(0.35, 0.05)
			streak.Transparency = NumberSequence.new(0.2, 1)
			streak.Color = ColorSequence.new(trailA, look.trailB)
			streak.Parent = streakHost
		else
			local spar =
				blankPart("Spar", Vector3.new(spec.span, 0.16, 0.16), look.frame, Enum.Material.Metal)
			spar:SetAttribute("Role", "Frame")
			spar.Parent = model
			hinge(bone, spar, "SparHinge", CFrame.new(side * spec.span * 0.48, 0.02, 0))

			local trim =
				blankPart("Trim", Vector3.new(spec.span * 0.92, 0.08, 0.22), look.trim, Enum.Material.Metal)
			trim:SetAttribute("Role", "Trim")
			trim.Parent = model
			hinge(bone, trim, "TrimHinge", CFrame.new(side * spec.span * 0.46, 0.14, -0.02))

			for index, feather in spec.feathers do
				local shade = if index % 2 == 0 then shadeColor else featherColor
				local panel = blankPart(
					"Feather" .. tostring(index),
					Vector3.new(feather.len, 0.1, feather.width),
					shade,
					Enum.Material.SmoothPlastic
				)
				panel:SetAttribute("Role", "Feather")
				panel.Parent = model
				local c0 = CFrame.new(side * (feather.len * 0.42 + 0.35), feather.y, feather.z)
					* CFrame.Angles(math.rad(feather.pitch), 0, math.rad(side * feather.roll))
				hinge(bone, panel, "Feather" .. tostring(index), c0)
				if index == 1 then
					emitter(
						panel,
						"Drip",
						"rbxasset://textures/particles/sparkles_main.dds",
						Palette.gold,
						NumberRange.new(1, 3),
						Vector3.new(0, -46, 0),
						0.36
					)
					emitter(
						panel,
						"Smoke",
						"rbxasset://textures/particles/smoke_main.dds",
						Color3.fromRGB(90, 80, 74),
						NumberRange.new(0.4, 1.4),
						Vector3.new(0, 2, 0),
						1.1
					)
					emitter(
						panel,
						"Ember",
						"rbxasset://textures/particles/sparkles_main.dds",
						Palette.heat,
						NumberRange.new(2, 6),
						Vector3.new(0, 1, 0),
						0.28
					)
					addTrail(panel, side, feather.len, trailA, look.trailB)
					local streak = Instance.new("ParticleEmitter")
					streak.Name = "Streak"
					streak.Texture = "rbxasset://textures/particles/sparkles_main.dds"
					streak.Rate = 0
					streak.Lifetime = NumberRange.new(0.18, 0.35)
					streak.Speed = NumberRange.new(0, 0.4)
					streak.LightEmission = 0.85
					streak.LockedToPart = true
					streak.Size = NumberSequence.new(0.35, 0.05)
					streak.Transparency = NumberSequence.new(0.2, 1)
					streak.Color = ColorSequence.new(trailA, look.trailB)
					streak.Parent = panel
				end
			end

			if spec.gilded then
				local tipLen = spec.feathers[1].len
				local tip = blankPart("Tip", Vector3.new(0.7, 0.08, 0.42), look.trim, Enum.Material.Metal)
				tip:SetAttribute("Role", "Trim")
				tip.Parent = model
				hinge(
					bone,
					tip,
					"TipHinge",
					CFrame.new(side * (tipLen * 0.82 + 0.4), spec.feathers[1].y, spec.feathers[1].z)
				)
			end

			for bead = 1, 3 do
				local wax = blankPart(
					"Wax" .. tostring(bead),
					Vector3.new(0.28, 0.22, 0.28),
					Palette.cream,
					Enum.Material.SmoothPlastic
				)
				wax.Shape = Enum.PartType.Ball
				wax:SetAttribute("Role", "Wax")
				wax.Parent = model
				hinge(
					bone,
					wax,
					"Wax" .. tostring(bead),
					CFrame.new(side * (0.8 + bead * spec.span * 0.22), -0.12, 0.08)
				)
			end
		end

		model.Parent = character
	end
	character:SetAttribute("WingsMelted", false)
end

function WingsService.setTrails(character: Model, enabled: boolean)
	for _, child in character:GetChildren() do
		if not (child:IsA("Model") and string.sub(child.Name, -4) == "Wing") then
			continue
		end
		for _, desc in child:GetDescendants() do
			if desc:IsA("Trail") then
				desc.Enabled = enabled
			end
		end
	end
end

local function shedBit(origin: CFrame, side: number, parent: Instance)
	local bit = Instance.new("Part")
	bit.Name = "ShedFeather"
	bit.Size = Vector3.new(0.9, 0.06, 0.32)
	bit.Color = Palette.feather
	bit.Material = Enum.Material.SmoothPlastic
	bit.CanCollide = false
	bit.CanQuery = false
	bit.CanTouch = false
	bit.Anchored = false
	bit.CFrame = origin
	bit.Parent = parent
	bit.AssemblyLinearVelocity = Vector3.new(side * 12, 7 + math.random() * 6, (math.random() - 0.5) * 16)
	bit.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		* 8
	Debris:AddItem(bit, 2.6)
end

function WingsService.melt(character: Model)
	if character:GetAttribute("WingsMelted") == true then
		return
	end
	character:SetAttribute("WingsMelted", true)
	WingsService.setTrails(character, false)

	local world = workspace:FindFirstChild(Config.Names.WorldFolder)
	local debrisFolder = world and world:FindFirstChild(Config.Names.Debris)
	local parent: Instance = if debrisFolder and debrisFolder:IsA("Folder") then debrisFolder else workspace

	for _, child in character:GetChildren() do
		if not (child:IsA("Model") and string.sub(child.Name, -4) == "Wing") then
			continue
		end
		local sideAttr = child:GetAttribute("Side")
		local outward = if typeof(sideAttr) == "number" then sideAttr else 1
		local welds = {}
		local motors = {}
		local parts = {}
		local drips = {}
		for _, desc in child:GetDescendants() do
			if desc:IsA("WeldConstraint") or desc:IsA("Weld") then
				table.insert(welds, desc)
			elseif desc:IsA("Motor6D") then
				table.insert(motors, desc)
			elseif desc:IsA("BasePart") then
				table.insert(parts, desc)
			elseif desc:IsA("ParticleEmitter") then
				table.insert(drips, desc)
			end
		end
		for _, joint in welds do
			joint:Destroy()
		end
		for _, joint in motors do
			joint:Destroy()
		end
		for _, panel in parts do
			if panel:GetAttribute("Role") == "Feather" or panel:GetAttribute("Role") == "Wax" then
				panel.Color = Palette.ash
				panel.Material = Enum.Material.Slate
			end
			panel.Massless = false
			panel.CanCollide = true
			panel.CanQuery = false
			panel.Anchored = false
			panel.AssemblyLinearVelocity = Vector3.new(
				outward * (8 + math.random() * 8),
				5 + math.random() * 7,
				(math.random() - 0.5) * 10
			)
			panel.AssemblyAngularVelocity = Vector3.new(
				math.random() - 0.5,
				math.random() - 0.5,
				math.random() - 0.5
			) * 7
		end
		for _, drip in drips do
			drip.Rate = 50
			drip:Emit(14)
			task.delay(0.4, function()
				if drip.Parent then
					drip.Rate = 6
				end
			end)
		end
		if parts[1] then
			for _ = 1, 2 do
				shedBit(parts[1].CFrame, outward, parent)
			end
		end
		child.Parent = parent
		Debris:AddItem(child, 8)
	end
end

local function onCharacter(player: Player, character: Model)
	task.spawn(function()
		local torso = character:WaitForChild("UpperTorso", 8) or character:WaitForChild("Torso", 4)
		if torso and character.Parent then
			WingsService.regrow(character)
		end
	end)
	character:SetAttribute("OwnerUserId", player.UserId)
end

local function refreshTier(player: Player)
	if player:GetAttribute("InRun") == true or player:GetAttribute("InCatapult") == true then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local tier = UpgradeMath.clampWing(profile.data.equippedWing)
	local colorIndex = UpgradeMath.clampColor(profile.data.wingColor)
	if character:GetAttribute("WingTier") ~= tier or character:GetAttribute("WingColor") ~= colorIndex then
		WingsService.regrow(character)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

function WingsService.start()
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	DataService.onChanged(refreshTier)
end

return WingsService
