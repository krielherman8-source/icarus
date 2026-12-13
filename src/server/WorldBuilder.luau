--!strict
-- Lobby plaza, launch headland, slingshot, shrine, ocean, and the run to the sun.
-- The map exists only after the server starts (press Play), not in the empty place file.
-- Parts stay large and few so low-end laptops and phones can hold the course.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))

local WorldBuilder = {}

export type World = {
	folder: Folder,
	pouch: BasePart,
	spawnPad: SpawnLocation,
	launchOrigin: Vector3,
	shopPrompt: ProximityPrompt,
	catapultPrompt: ProximityPrompt,
}

type PartOptions = {
	name: string?,
	size: Vector3,
	cframe: CFrame?,
	position: Vector3?,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
	shape: Enum.PartType?,
	parent: Instance,
}

local function part(options: PartOptions): Part
	local created = Instance.new("Part")
	created.Name = options.name or "Part"
	created.Anchored = true
	created.Size = options.size
	if options.cframe then
		created.CFrame = options.cframe
	else
		created.Position = options.position or Vector3.zero
	end
	created.Color = options.color
	created.Material = options.material or Enum.Material.SmoothPlastic
	created.Transparency = options.transparency or 0
	local collides = if options.canCollide == nil then true else options.canCollide
	created.CanCollide = collides
	created.CanQuery = collides
	created.CanTouch = false
	created.TopSurface = Enum.SurfaceType.Smooth
	created.BottomSurface = Enum.SurfaceType.Smooth
	if options.shape then
		created.Shape = options.shape
	end
	created.Parent = options.parent
	return created
end

local function decor(options: PartOptions): Part
	local created = part(options)
	created.CanCollide = false
	created.CanQuery = false
	created.CanTouch = false
	created.CastShadow = false
	return created
end

local function surfaceText(host: BasePart, face: Enum.NormalId, text: string, textColor: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 42
	gui.LightInfluence = 0.15
	gui.Parent = host

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = textColor
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui
	return label
end

local function surfaceY(): number
	return Config.World.LaunchDeckY + 2
end

local function applyLighting()
	Lighting.ClockTime = 14.7
	Lighting.Brightness = 2.45
	Lighting.GeographicLatitude = 34
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(148, 136, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(196, 184, 164)
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.FogColor = Color3.fromRGB(196, 214, 224)
	Lighting.FogEnd = 100000
	Lighting.FogStart = 0

	local function one(className: string): Instance
		local found = Lighting:FindFirstChild("ICARUS_" .. className)
		if found then
			return found
		end
		local created = Instance.new(className)
		created.Name = "ICARUS_" .. className
		created.Parent = Lighting
		return created
	end

	local atmosphere = one("Atmosphere") :: Atmosphere
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.16
	atmosphere.Color = Color3.fromRGB(186, 214, 228)
	atmosphere.Decay = Color3.fromRGB(214, 170, 120)
	atmosphere.Glare = 0.28
	atmosphere.Haze = 1.05

	local bloom = one("BloomEffect") :: BloomEffect
	bloom.Intensity = 0.22
	bloom.Size = 16
	bloom.Threshold = 1.35

	local sunrays = one("SunRaysEffect") :: SunRaysEffect
	sunrays.Intensity = 0.07
	sunrays.Spread = 0.72

	local color = one("ColorCorrectionEffect") :: ColorCorrectionEffect
	color.TintColor = Color3.fromRGB(255, 244, 226)
	color.Saturation = 0.12
	color.Contrast = 0.05
	color.Brightness = 0.02

	local clouds = one("Clouds") :: Clouds
	clouds.Cover = 0.42
	clouds.Density = 0.3
	clouds.Color = Color3.fromRGB(255, 250, 244)
end

local function column(parent: Instance, position: Vector3, height: number, radius: number, collide: boolean)
	local base = part({
		name = "ColumnBase",
		size = Vector3.new(radius * 2.3, 1.1, radius * 2.3),
		position = position + Vector3.new(0, 0.55, 0),
		color = Palette.marbleDark,
		material = Enum.Material.Limestone,
		canCollide = collide,
		parent = parent,
	})
	local shaft = part({
		name = "Column",
		size = Vector3.new(height, radius * 2, radius * 2),
		position = position + Vector3.new(0, 1.1 + height * 0.5, 0),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		canCollide = collide,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
	shaft.CFrame = CFrame.new(shaft.Position) * CFrame.Angles(0, 0, math.rad(90))
	part({
		name = "Capital",
		size = Vector3.new(radius * 2.6, 1, radius * 2.6),
		position = position + Vector3.new(0, 1.1 + height + 0.5, 0),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		canCollide = collide,
		parent = parent,
	})
	return base
end

local function brazier(parent: Instance, position: Vector3)
	part({
		name = "Brazier",
		size = Vector3.new(2.4, 1.5, 1.5),
		color = Palette.stoneDark,
		material = Enum.Material.Cobblestone,
		canCollide = false,
		shape = Enum.PartType.Cylinder,
		cframe = CFrame.new(position + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		parent = parent,
	})
	local bowl = decor({
		name = "Bowl",
		size = Vector3.new(2.2, 0.6, 2.2),
		position = position + Vector3.new(0, 2.6, 0),
		color = Palette.bronze,
		material = Enum.Material.Metal,
		parent = parent,
	})
	local flame = decor({
		name = "Flame",
		size = Vector3.new(0.9, 0.9, 0.9),
		position = position + Vector3.new(0, 3.3, 0),
		color = Palette.ember,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = Palette.gold
	light.Range = 18
	light.Brightness = 1.15
	light.Parent = flame
	local spark = Instance.new("ParticleEmitter")
	spark.Name = "Flame"
	spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spark.Rate = 5
	spark.Lifetime = NumberRange.new(0.25, 0.55)
	spark.Speed = NumberRange.new(0.6, 1.6)
	spark.Acceleration = Vector3.new(0, 3.5, 0)
	spark.SpreadAngle = Vector2.new(12, 12)
	spark.LightEmission = 0.7
	spark.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	spark.Color = ColorSequence.new(Palette.goldBright, Palette.heat)
	spark.Parent = bowl
end

local function olive(parent: Instance, position: Vector3)
	local trunk = decor({
		name = "OliveTrunk",
		size = Vector3.new(4.2, 0.7, 0.7),
		cframe = CFrame.new(position + Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color = Palette.woodDark,
		material = Enum.Material.Wood,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
	decor({
		name = "Olive",
		size = Vector3.new(4.2, 3.2, 4.2),
		position = position + Vector3.new(0, 5.2, 0),
		color = Palette.leaf,
		material = Enum.Material.Grass,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
	decor({
		name = "OliveShade",
		size = Vector3.new(2.6, 2.2, 2.6),
		position = position + Vector3.new(0.6, 5.8, 0.4),
		color = Palette.leafDark,
		material = Enum.Material.Grass,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
	trunk.CastShadow = false
end

local function buildOcean(parent: Instance, sea: number)
	local geometry = Instance.new("Folder")
	geometry.Name = "Ocean"
	geometry.Parent = parent

	local chunk = 1800
	local thickness = 48
	local minX = Config.World.OceanMinX
	local maxX = Config.World.OceanMaxX
	local half = Config.World.OceanHalfWidth
	local x = minX
	while x < maxX do
		local sizeX = math.min(chunk, maxX - x)
		local z = -half
		while z < half do
			local sizeZ = math.min(chunk, half - z)
			local center = Vector3.new(x + sizeX * 0.5, sea - thickness * 0.5, z + sizeZ * 0.5)
			local checker = (math.floor(x / chunk) + math.floor(z / chunk)) % 2 == 0
			local tile = part({
				name = "Water",
				size = Vector3.new(sizeX, thickness, sizeZ),
				position = center,
				color = if checker then Palette.seaBright else Palette.seaDeep,
				material = Enum.Material.Glass,
				transparency = 0.38,
				parent = geometry,
			})
			tile.Reflectance = 0.22
			tile.CastShadow = false
			z += chunk
		end
		x += chunk
	end
end

local function buildHeadland(parent: Instance, surface: number): SpawnLocation
	local folder = Instance.new("Folder")
	folder.Name = "LaunchIsland"
	folder.Parent = parent

	-- Strata under the marble, stepped so the cliff reads as cut limestone.
	part({
		name = "CliffDeep",
		size = Vector3.new(168, 22, 108),
		position = Vector3.new(-48, surface - 28, 0),
		color = Palette.stoneDeep,
		material = Enum.Material.Slate,
		parent = folder,
	})
	part({
		name = "CliffMid",
		size = Vector3.new(156, 16, 92),
		position = Vector3.new(-46, surface - 14, 0),
		color = Palette.stoneDark,
		material = Enum.Material.Limestone,
		parent = folder,
	})
	part({
		name = "CliffUpper",
		size = Vector3.new(148, 12, 78),
		position = Vector3.new(-44, surface - 6.2, 0),
		color = Palette.stone,
		material = Enum.Material.Limestone,
		parent = folder,
	})
	part({
		name = "Nose",
		size = Vector3.new(28, 34, 36),
		position = Vector3.new(32, surface - 18, 0),
		color = Palette.stoneDark,
		material = Enum.Material.Limestone,
		parent = folder,
	})

	part({
		name = "Plaza",
		size = Vector3.new(76, 2.2, 62),
		position = Vector3.new(-80, surface - 1.1, 0),
		color = Palette.marble,
		material = Enum.Material.Marble,
		parent = folder,
	})
	part({
		name = "PlazaInlay",
		size = Vector3.new(68, 0.2, 2.2),
		position = Vector3.new(-78, surface + 0.12, 0),
		color = Palette.gold,
		material = Enum.Material.Metal,
		canCollide = false,
		parent = folder,
	})
	part({
		name = "Runway",
		size = Vector3.new(88, 2.2, 20),
		position = Vector3.new(-2, surface - 1.1, 0),
		color = Palette.marbleDark,
		material = Enum.Material.Marble,
		parent = folder,
	})
	part({
		name = "RunwayGold",
		size = Vector3.new(78, 0.16, 1.4),
		position = Vector3.new(2, surface + 0.1, 0),
		color = Palette.gold,
		material = Enum.Material.Neon,
		canCollide = false,
		parent = folder,
	})
	part({
		name = "Kick",
		size = Vector3.new(10, 2.6, 16),
		position = Vector3.new(36, surface - 0.5, 0),
		color = Palette.marble,
		material = Enum.Material.Marble,
		parent = folder,
	})

	local sea = Config.World.SeaLevel
	decor({
		name = "Foam",
		size = Vector3.new(150, 0.4, 8),
		position = Vector3.new(-40, sea + 0.3, 40),
		color = Palette.foam,
		material = Enum.Material.SmoothPlastic,
		transparency = 0.35,
		parent = folder,
	})
	decor({
		name = "Foam",
		size = Vector3.new(150, 0.4, 8),
		position = Vector3.new(-40, sea + 0.3, -40),
		color = Palette.foam,
		material = Enum.Material.SmoothPlastic,
		transparency = 0.35,
		parent = folder,
	})

	for _, spot in
		{
			Vector3.new(-100, 0, -22),
			Vector3.new(-100, 0, 22),
			Vector3.new(-48, 0, -22),
			Vector3.new(-48, 0, 22),
		}
	do
		column(folder, Vector3.new(spot.X, surface, spot.Z), 11, 1.15, true)
	end
	-- Gateway onto the runway. The opening along Z = 0 stays clear.
	column(folder, Vector3.new(-44, surface, -8.5), 9.5, 1.05, true)
	column(folder, Vector3.new(-44, surface, 8.5), 9.5, 1.05, true)
	local lintel = part({
		name = "Gateway",
		size = Vector3.new(3.2, 1.3, 20),
		position = Vector3.new(-44, surface + 11.6, 0),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		canCollide = false,
		parent = folder,
	})
	surfaceText(lintel, Enum.NormalId.Back, "TO THE SUN", Palette.gold)
	surfaceText(lintel, Enum.NormalId.Front, "TO THE SUN", Palette.gold)

	for step = 0, 4 do
		decor({
			name = "Chevron",
			size = Vector3.new(1.5, 0.18, 2.8),
			cframe = CFrame.new(-30 + step * 8, surface + 0.16, 0) * CFrame.Angles(0, 0, math.rad(-16)),
			color = Palette.gold,
			material = Enum.Material.Neon,
			parent = folder,
		})
	end

	for _, z in { -24, 24 } do
		part({
			name = "Curb",
			size = Vector3.new(70, 1.6, 1.2),
			position = Vector3.new(-4, surface + 0.8, z * 0.42),
			color = Palette.marble,
			material = Enum.Material.Limestone,
			parent = folder,
		})
	end

	brazier(folder, Vector3.new(-92, surface, -14))
	brazier(folder, Vector3.new(-92, surface, 14))
	brazier(folder, Vector3.new(-36, surface, -12))
	brazier(folder, Vector3.new(-36, surface, 12))
	olive(folder, Vector3.new(-108, surface, 8))
	olive(folder, Vector3.new(-88, surface, -26))
	olive(folder, Vector3.new(-88, surface, 26))

	local bannerColor = Palette.banner
	decor({
		name = "Banner",
		size = Vector3.new(0.2, 5.5, 2.2),
		cframe = CFrame.new(-100, surface + 8, -22) * CFrame.Angles(0, 0, math.rad(8)),
		color = bannerColor,
		material = Enum.Material.Fabric,
		parent = folder,
	})
	decor({
		name = "Banner",
		size = Vector3.new(0.2, 5.5, 2.2),
		cframe = CFrame.new(-100, surface + 8, 22) * CFrame.Angles(0, 0, math.rad(-8)),
		color = bannerColor,
		material = Enum.Material.Fabric,
		parent = folder,
	})

	local seal = decor({
		name = "Seal",
		size = Vector3.new(12, 0.18, 12),
		position = Vector3.new(-80, surface + 0.14, 0),
		color = Palette.marbleDark,
		material = Enum.Material.Marble,
		parent = folder,
	})
	surfaceText(seal, Enum.NormalId.Top, "ICARUS", Palette.gold)

	local plaque = decor({
		name = "Plaque",
		size = Vector3.new(0.5, 4.2, 8),
		cframe = CFrame.new(-52, surface + 3.4, -14),
		color = Palette.ink,
		material = Enum.Material.Wood,
		parent = folder,
	})
	surfaceText(plaque, Enum.NormalId.Right, "Fly for the sun.\nDon't melt.", Palette.cream)
	surfaceText(plaque, Enum.NormalId.Left, "Fly for the sun.\nDon't melt.", Palette.cream)

	-- Beside the path, in view as you walk to the arch, so a relaunch is a short turn.
	local controls = part({
		name = Config.Names.ControlsBoard,
		size = Vector3.new(7.5, 6.5, 0.45),
		cframe = CFrame.new(-62, surface + 4.2, -20),
		color = Palette.ink,
		material = Enum.Material.Wood,
		parent = folder,
	})
	local controlsCopy = table.concat({
		"CONTROLS",
		"",
		"E   climb in  /  shrine",
		"Hold   pull the sling",
		"Release   launch",
		"W S   pitch    A D   bank",
		"Space   wing flap",
		"Drag the right side",
		"",
		"Dive to cool the wax.",
	}, "\n")
	surfaceText(controls, Enum.NormalId.Front, controlsCopy, Palette.cream)
	surfaceText(controls, Enum.NormalId.Back, controlsCopy, Palette.cream)

	part({
		name = Config.Names.BestBoard,
		size = Vector3.new(6.5, 5.2, 0.45),
		cframe = CFrame.new(-52, surface + 3.8, -20),
		color = Palette.ink,
		material = Enum.Material.Wood,
		parent = folder,
	})

	local spawnPos = Vector3.new(-66, surface + 0.55, 2)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = Config.Names.Spawn
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.lookAt(spawnPos, spawnPos + Vector3.xAxis)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Material = Enum.Material.Marble
	spawn.Color = Palette.marbleDark
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = folder

	-- A short colonnade marks the launch cliff without blocking the pouch.
	column(folder, Vector3.new(8, surface, -14), 8, 0.9, true)
	column(folder, Vector3.new(22, surface, -14), 8, 0.9, true)
	part({
		name = "TempleLintel",
		size = Vector3.new(18, 1.1, 2.2),
		position = Vector3.new(15, surface + 9.4, -14),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		canCollide = false,
		parent = folder,
	})

	return spawn
end

local function buildCatapult(parent: Instance, surface: number): (BasePart, ProximityPrompt)
	local folder = Instance.new("Folder")
	folder.Name = "Catapult"
	folder.Parent = parent

	local pouchPos = Vector3.new(14, surface + 0.5, 0)
	local pouch = part({
		name = Config.Names.Pouch,
		size = Vector3.new(4.4, 0.7, 3.6),
		position = pouchPos,
		color = Palette.leather,
		material = Enum.Material.Wood,
		canCollide = false,
		parent = folder,
	})
	pouch.CanQuery = true

	decor({
		name = "Cradle",
		size = Vector3.new(1.2, 1.5, 3.8),
		position = pouchPos + Vector3.new(-1.5, 0.7, 0),
		color = Palette.woodDark,
		material = Enum.Material.Wood,
		parent = folder,
	})
	local bronze = decor({
		name = "CradleTrim",
		size = Vector3.new(4.6, 0.28, 3.9),
		position = pouchPos + Vector3.new(0, 0.35, 0),
		color = Palette.bronze,
		material = Enum.Material.Metal,
		parent = folder,
	})
	local chargeLight = Instance.new("PointLight")
	chargeLight.Name = "ChargeLight"
	chargeLight.Color = Palette.gold
	chargeLight.Range = 14
	chargeLight.Brightness = 0.15
	chargeLight.Parent = pouch
	local cradle = folder:FindFirstChild("Cradle")
	if cradle and cradle:IsA("BasePart") then
		cradle:SetAttribute("PouchOffset", pouch.CFrame:ToObjectSpace(cradle.CFrame))
	end
	bronze:SetAttribute("PouchOffset", pouch.CFrame:ToObjectSpace(bronze.CFrame))

	part({
		name = "Plinth",
		size = Vector3.new(8, 1.4, 30),
		position = Vector3.new(26, surface + 0.7, 0),
		color = Palette.marbleDark,
		material = Enum.Material.Marble,
		canCollide = false,
		parent = folder,
	})

	local function arm(name: string, z: number): Part
		local tilt = if z > 0 then -6 else 6
		local post = part({
			name = name,
			size = Vector3.new(1.35, 9.5, 1.35),
			cframe = CFrame.new(26, surface + 5.4, z) * CFrame.Angles(math.rad(tilt), 0, 0),
			color = Palette.wood,
			material = Enum.Material.Wood,
			canCollide = false,
			parent = folder,
		})
		local cap = decor({
			name = name .. "Cap",
			size = Vector3.new(1.8, 1.8, 1.8),
			position = Vector3.new(26, surface + 10.3, z),
			color = Palette.bronze,
			material = Enum.Material.Metal,
			shape = Enum.PartType.Ball,
			parent = folder,
		})
		cap.CFrame = CFrame.new(26, surface + 10.3, z)
		decor({
			name = name .. "Band",
			size = Vector3.new(1.7, 0.35, 1.7),
			position = Vector3.new(26, surface + 8.6, z),
			color = Palette.gold,
			material = Enum.Material.Metal,
			parent = folder,
		})
		return post
	end

	-- Wide enough that gilded feathers clear the forks.
	local leftPost = arm("PostLeft", -14)
	local rightPost = arm("PostRight", 14)
	part({
		name = "Crossbeam",
		size = Vector3.new(1.1, 1.1, 30),
		position = Vector3.new(26, surface + 2.2, 0),
		color = Palette.woodDark,
		material = Enum.Material.Wood,
		canCollide = false,
		parent = folder,
	})

	local function band(from: BasePart, fromOffset: Vector3, toOffset: Vector3, name: string, width: number)
		local a0 = Instance.new("Attachment")
		a0.Name = name .. "Start"
		a0.Position = fromOffset
		a0.Parent = from
		local a1 = Instance.new("Attachment")
		a1.Name = name .. "End"
		a1.Position = toOffset
		a1.Parent = pouch
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = width
		beam.Width1 = width * 0.7
		beam.FaceCamera = true
		beam.Segments = 12
		beam.CurveSize0 = 1.3
		beam.CurveSize1 = -0.5
		beam.Color = ColorSequence.new(Palette.leather)
		beam.Transparency = NumberSequence.new(0.04)
		beam.Parent = pouch
	end

	band(leftPost, Vector3.new(0, 4.4, 0), Vector3.new(0, 0.4, -1.3), "BandLeft", 0.34)
	band(rightPost, Vector3.new(0, 4.4, 0), Vector3.new(0, 0.4, 1.3), "BandRight", 0.34)
	band(leftPost, Vector3.new(0, 4.1, 0), Vector3.new(0, 0.35, -0.7), "CordLeft", 0.12)
	band(rightPost, Vector3.new(0, 4.1, 0), Vector3.new(0, 0.35, 0.7), "CordRight", 0.12)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Config.Names.CatapultPrompt
	prompt.ActionText = "Climb in"
	prompt.ObjectText = "Slingshot"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = pouch

	local highlight = Instance.new("Highlight")
	highlight.Name = "Cue"
	highlight.FillColor = Palette.gold
	highlight.OutlineColor = Palette.gold
	highlight.FillTransparency = 0.82
	highlight.OutlineTransparency = 0.2
	highlight.Parent = pouch

	return pouch, prompt
end

local function buildShrine(parent: Instance, surface: number): ProximityPrompt
	local folder = Instance.new("Folder")
	folder.Name = "Shop"
	folder.Parent = parent

	local origin = Vector3.new(-58, surface, 20)
	column(folder, origin + Vector3.new(-4.2, 0, -1.5), 7.2, 0.7, true)
	column(folder, origin + Vector3.new(4.2, 0, -1.5), 7.2, 0.7, true)
	local pediment = part({
		name = "Pediment",
		size = Vector3.new(12, 1, 3.2),
		position = origin + Vector3.new(0, 8.4, -1.2),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		canCollide = false,
		parent = folder,
	})
	surfaceText(pediment, Enum.NormalId.Front, "WINGWRIGHT", Palette.gold)
	surfaceText(pediment, Enum.NormalId.Back, "WINGWRIGHT", Palette.gold)

	local counter = part({
		name = "Counter",
		size = Vector3.new(8, 3.6, 3),
		position = origin + Vector3.new(0, 1.8, 0),
		color = Palette.marble,
		material = Enum.Material.Marble,
		parent = folder,
	})
	part({
		name = "CounterTrim",
		size = Vector3.new(8.4, 0.28, 3.3),
		position = origin + Vector3.new(0, 3.7, 0),
		color = Palette.gold,
		material = Enum.Material.Metal,
		canCollide = false,
		parent = folder,
	})
	local board = part({
		name = Config.Names.ShopBoard,
		size = Vector3.new(9.5, 6.4, 0.45),
		cframe = CFrame.new(origin + Vector3.new(0, 4.6, 2.4)),
		color = Palette.ink,
		material = Enum.Material.Wood,
		parent = folder,
	})
	decor({
		name = "Awning",
		size = Vector3.new(10, 0.28, 4.2),
		position = origin + Vector3.new(0, 7.2, 0.4),
		color = Palette.banner,
		material = Enum.Material.Fabric,
		parent = folder,
	})
	brazier(folder, origin + Vector3.new(-6.5, 0, -1))
	brazier(folder, origin + Vector3.new(6.5, 0, -1))

	local function columnGui(face: Enum.NormalId)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Prices"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 42
		gui.LightInfluence = 0.2
		gui.Parent = board

		local root = Instance.new("Frame")
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 1)
		root.Parent = gui

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.2)
		title.Font = Enum.Font.GothamBold
		title.Text = "WINGWRIGHT"
		title.TextColor3 = Palette.gold
		title.TextScaled = true
		title.Parent = root

		for index, id in Config.UpgradeOrder do
			local row = Instance.new("TextLabel")
			row.Name = "Row_" .. id
			row.BackgroundTransparency = 1
			row.Position = UDim2.fromScale(0.06, 0.24 + (index - 1) * 0.16)
			row.Size = UDim2.fromScale(0.88, 0.14)
			row.Font = Enum.Font.Gotham
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = Palette.cream
			row.TextScaled = true
			row.Text = Config.Upgrades[id].DisplayName
			row.Parent = root
		end
	end

	columnGui(Enum.NormalId.Front)
	columnGui(Enum.NormalId.Back)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Config.Names.ShopPrompt
	prompt.ActionText = "Browse upgrades"
	prompt.ObjectText = "Wingwright"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	return prompt
end

local function buildArch(parent: Instance, x: number, sea: number, distance: number)
	local model = Instance.new("Model")
	model.Name = "Arch"
	model:SetAttribute("Distance", distance)
	model.Parent = parent

	local halfGap = 16
	local height = 58
	for _, side in { -1, 1 } do
		local z = side * (halfGap + 1.6)
		part({
			name = "Stack",
			size = Vector3.new(7, 16, 7),
			position = Vector3.new(x, sea + 6, z),
			color = Palette.stoneDark,
			material = Enum.Material.Limestone,
			canCollide = false,
			parent = model,
		})
		local shaft = part({
			name = "Pillar",
			size = Vector3.new(height, 3.2, 3.2),
			position = Vector3.new(x, sea + 14 + height * 0.5, z),
			color = Palette.marble,
			material = Enum.Material.Limestone,
			canCollide = false,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
		shaft.CFrame = CFrame.new(shaft.Position) * CFrame.Angles(0, 0, math.rad(90))
	end

	local top = sea + 14 + height
	local lintel = part({
		name = "Lintel",
		size = Vector3.new(4, 2.4, halfGap * 2 + 8),
		position = Vector3.new(x, top + 1.2, 0),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		canCollide = false,
		parent = model,
	})
	local sign = decor({
		name = "ArchSign",
		size = Vector3.new(0.4, 3.2, 8),
		position = Vector3.new(x, top + 4.2, 0),
		color = Palette.ink,
		material = Enum.Material.Wood,
		parent = model,
	})
	local label = tostring(distance) .. " m"
	surfaceText(sign, Enum.NormalId.Left, label, Palette.gold)
	surfaceText(sign, Enum.NormalId.Right, label, Palette.gold)

	local light = Instance.new("PointLight")
	light.Name = "PassLight"
	light.Color = Palette.gold
	light.Range = 28
	light.Brightness = 0.2
	light.Parent = lintel

	local celebrate = Instance.new("ParticleEmitter")
	celebrate.Name = "Celebrate"
	celebrate.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	celebrate.Rate = 0
	celebrate.Lifetime = NumberRange.new(0.4, 0.9)
	celebrate.Speed = NumberRange.new(4, 10)
	celebrate.Acceleration = Vector3.new(0, -6, 0)
	celebrate.SpreadAngle = Vector2.new(40, 40)
	celebrate.LightEmission = 0.6
	celebrate.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	celebrate.Color = ColorSequence.new(Palette.goldBright, Palette.cream)
	celebrate.Parent = lintel
end

local function buildCourse(parent: Instance, originX: number, sea: number)
	local folder = Instance.new("Folder")
	folder.Name = "Course"
	folder.Parent = parent

	local distance = Config.World.MarkerSpacing
	while distance <= Config.World.MarkerMaxDistance do
		local x = originX + distance
		if distance % Config.World.ArchSpacing == 0 then
			buildArch(folder, x, sea, distance)
		else
			local pole = part({
				name = "Marker_" .. tostring(distance),
				size = Vector3.new(0.45, 16, 0.45),
				position = Vector3.new(x, sea + 8, 0),
				color = Palette.marble,
				material = Enum.Material.Limestone,
				canCollide = false,
				parent = folder,
			})
			pole.CastShadow = false
			part({
				name = "Buoy",
				size = Vector3.new(1.3, 2.8, 2.8),
				cframe = CFrame.new(x, sea + 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
				color = Palette.bronze,
				material = Enum.Material.Metal,
				canCollide = false,
				shape = Enum.PartType.Cylinder,
				parent = folder,
			})
			decor({
				name = "BuoyRing",
				size = Vector3.new(0.35, 3.6, 3.6),
				cframe = CFrame.new(x, sea + 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
				color = Palette.gold,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Cylinder,
				parent = folder,
			})
			local sign = decor({
				name = "MarkerSign",
				size = Vector3.new(0.35, 2.4, 6.2),
				position = Vector3.new(x, sea + 15.2, 0),
				color = Palette.ink,
				material = Enum.Material.Wood,
				parent = folder,
			})
			local label = tostring(distance) .. " m"
			surfaceText(sign, Enum.NormalId.Left, label, Palette.gold)
			surfaceText(sign, Enum.NormalId.Right, label, Palette.gold)
		end
		distance += Config.World.MarkerSpacing
	end

	local islands = {
		{ 240, 120, 36, 6 },
		{ 520, -160, 48, 7 },
		{ 980, 80, 40, 5 },
		{ 1460, -100, 64, 9 },
		{ 2100, 170, 46, 6 },
		{ 2860, -40, 82, 8 },
		{ 3700, 130, 52, 6 },
		{ 4700, -150, 72, 10 },
		{ 5900, 50, 50, 6 },
		{ 7300, -90, 92, 9 },
		{ 8800, 100, 58, 7 },
	}
	for index, spot in islands do
		local x, z, radius, lift = spot[1], spot[2], spot[3], spot[4]
		local rockHeight = 10 + lift
		local rockCenterY = sea - 2
		local rockTop = rockCenterY + rockHeight * 0.5
		part({
			name = "IsleRock_" .. tostring(index),
			size = Vector3.new(radius, rockHeight, radius * 0.78),
			position = Vector3.new(originX + x, rockCenterY, z),
			color = Palette.stone,
			material = Enum.Material.Limestone,
			parent = folder,
		})
		part({
			name = "IsleSand_" .. tostring(index),
			size = Vector3.new(radius * 0.72, 1.6, radius * 0.55),
			position = Vector3.new(originX + x, rockTop + 0.8, z),
			color = Palette.sand,
			material = Enum.Material.Sand,
			parent = folder,
		})
		if index % 2 == 0 then
			local ruinHeight = 6 + (index % 3) * 2
			local ruin = decor({
				name = "Ruin",
				size = Vector3.new(ruinHeight, 1.4, 1.4),
				color = Palette.marble,
				material = Enum.Material.Limestone,
				shape = Enum.PartType.Cylinder,
				parent = folder,
			})
			ruin.CFrame = CFrame.new(originX + x, rockTop + ruinHeight * 0.5 + 1, z)
				* CFrame.Angles(0, 0, math.rad(90))
		else
			decor({
				name = "IsleGrass",
				size = Vector3.new(radius * 0.4, 1.2, radius * 0.32),
				position = Vector3.new(originX + x, rockTop + 2.2, z),
				color = Palette.leaf,
				material = Enum.Material.Grass,
				parent = folder,
			})
		end
	end

	for index = 1, 8 do
		local x = originX + 480 + index * 1100
		local side = if index % 2 == 0 then 1 else -1
		local height = 110 + (index % 3) * 36
		part({
			name = "Horizon",
			size = Vector3.new(160 + index * 16, height, 120),
			position = Vector3.new(x, sea + height * 0.22, side * (Config.World.OceanHalfWidth - 120)),
			color = Palette.stoneDark,
			material = Enum.Material.Limestone,
			canCollide = false,
			parent = folder,
		})
	end

	-- Scenic stacks and a light cloud deck. None of these collide or count as ground.
	local stacks = {
		{ 360, 220, 28 },
		{ 1400, -240, 34 },
		{ 2500, 260, 24 },
		{ 4100, -220, 40 },
		{ 6400, 240, 30 },
		{ 8600, -260, 36 },
	}
	for index, spot in stacks do
		decor({
			name = "SeaStack",
			size = Vector3.new(spot[3], 46 + (index % 3) * 10, spot[3] * 0.8),
			position = Vector3.new(originX + spot[1], sea + 16, spot[2]),
			color = Palette.stone,
			material = Enum.Material.Limestone,
			parent = folder,
		})
	end

	local clouds = {
		{ 180, 90, 40 },
		{ 700, 70, -80 },
		{ 1300, 130, 60 },
		{ 2200, 86, -30 },
		{ 3000, 150, 90 },
		{ 3900, 78, -70 },
		{ 4800, 120, 20 },
		{ 5600, 96, -100 },
		{ 6700, 140, 50 },
		{ 7800, 84, -40 },
		{ 9000, 110, 80 },
		{ 2400, 190, -120 },
		{ 4200, 200, 140 },
		{ 6100, 176, -90 },
	}
	for index, spot in clouds do
		local center = Vector3.new(originX + spot[1], sea + spot[2], spot[3])
		local scale = 18 + (index % 4) * 6
		decor({
			name = "Cloud",
			size = Vector3.new(scale * 1.8, scale * 0.45, scale),
			position = center,
			color = if spot[2] > 160 then Color3.fromRGB(255, 220, 190) else Palette.foam,
			material = Enum.Material.SmoothPlastic,
			transparency = 0.28,
			shape = Enum.PartType.Ball,
			parent = folder,
		})
		decor({
			name = "Cloud",
			size = Vector3.new(scale, scale * 0.4, scale * 0.7),
			position = center + Vector3.new(scale * 0.45, 1.2, 2),
			color = Palette.cream,
			material = Enum.Material.SmoothPlastic,
			transparency = 0.35,
			shape = Enum.PartType.Ball,
			parent = folder,
		})
	end
end

local function buildSun(parent: Instance, originX: number, sea: number)
	local folder = Instance.new("Folder")
	folder.Name = "Sun"
	folder.Parent = parent

	local center = Vector3.new(originX + 4200, sea + 620, 0)
	local sun = decor({
		name = "Sun",
		size = Vector3.new(200, 200, 200),
		position = center,
		color = Color3.fromRGB(255, 186, 74),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		parent = folder,
	})
	decor({
		name = "SunHaze",
		size = Vector3.new(320, 320, 320),
		position = center,
		color = Color3.fromRGB(255, 220, 150),
		material = Enum.Material.Neon,
		transparency = 0.68,
		shape = Enum.PartType.Ball,
		parent = folder,
	})
	decor({
		name = "Corona",
		size = Vector3.new(8, 280, 280),
		cframe = CFrame.new(center) * CFrame.Angles(0, math.rad(20), math.rad(90)),
		color = Color3.fromRGB(255, 210, 120),
		material = Enum.Material.Neon,
		transparency = 0.78,
		shape = Enum.PartType.Cylinder,
		parent = folder,
	})
	local glow = Instance.new("PointLight")
	glow.Color = Palette.goldBright
	glow.Range = 240
	glow.Brightness = 3.2
	glow.Parent = sun

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "SunLabel"
	billboard.Size = UDim2.fromOffset(240, 64)
	billboard.StudsOffset = Vector3.new(0, 140, 0)
	billboard.MaxDistance = 12000
	billboard.LightInfluence = 0
	billboard.Parent = sun
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = "THE SUN"
	label.TextColor3 = Color3.fromRGB(255, 236, 196)
	label.TextStrokeColor3 = Palette.ink
	label.TextStrokeTransparency = 0.5
	label.TextScaled = true
	label.Parent = billboard

	for index = 1, 6 do
		local angle = (index / 6) * math.pi * 2
		local orbit = Vector3.new(math.cos(angle) * 180, -40 + (index % 3) * 16, math.sin(angle) * 180)
		decor({
			name = "SunCloud",
			size = Vector3.new(70, 18, 46),
			position = center + orbit,
			color = Color3.fromRGB(255, 228, 196),
			material = Enum.Material.SmoothPlastic,
			transparency = 0.32,
			shape = Enum.PartType.Ball,
			parent = folder,
		})
	end
end

function WorldBuilder.build(): World
	applyLighting()

	local existing = workspace:FindFirstChild(Config.Names.WorldFolder)
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = Config.Names.WorldFolder
	folder.Parent = workspace

	local debris = Instance.new("Folder")
	debris.Name = Config.Names.Debris
	debris.Parent = folder

	local sea = Config.World.SeaLevel
	local surface = surfaceY()
	buildOcean(folder, sea)
	local spawnPad = buildHeadland(folder, surface)
	local pouch, catapultPrompt = buildCatapult(folder, surface)
	local shopPrompt = buildShrine(folder, surface)
	local origin = pouch.Position
	buildCourse(folder, origin.X, sea)
	buildSun(folder, origin.X, sea)

	print("[ICARUS] Lobby and launch headland ready. The sun is downrange.")

	return {
		folder = folder,
		pouch = pouch,
		spawnPad = spawnPad,
		launchOrigin = origin,
		shopPrompt = shopPrompt,
		catapultPrompt = catapultPrompt,
	}
end

return WorldBuilder
