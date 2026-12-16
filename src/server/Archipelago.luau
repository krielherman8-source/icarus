--!strict
-- Islands, reefs, and vents along the glide. Landable tops are solid and low
-- enough to soar over. Tall ruins, boats' masts, reefs, and foam do not query
-- or collide, so they cannot trap you or end a run by themselves.
-- Vents are marked SkyLauncher; HazardService arms them when a pilot is near.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))

local Archipelago = {}

local REEF = Color3.fromRGB(78, 214, 186)
local REEF_DEEP = Color3.fromRGB(36, 150, 158)
local WHITE = Color3.fromRGB(244, 239, 230)
local BASALT = Color3.fromRGB(38, 36, 44)
local CYPRESS = Color3.fromRGB(28, 72, 48)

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
	if not collides then
		created.CastShadow = false
	end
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

local function upright(
	parent: Instance,
	name: string,
	position: Vector3,
	height: number,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	collide: boolean
): Part
	local created = part({
		name = name,
		size = Vector3.new(height, diameter, diameter),
		color = color,
		material = material,
		canCollide = collide,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
	created.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	if not collide then
		created.CanQuery = false
		created.CastShadow = false
	end
	return created
end

local function shallows(
	parent: Instance,
	sea: number,
	x: number,
	z: number,
	sizeX: number,
	sizeZ: number,
	deep: boolean
)
	decor({
		name = "Reef",
		size = Vector3.new(sizeX, 2.4, sizeZ),
		position = Vector3.new(x, sea - 1.6, z),
		color = if deep then REEF_DEEP else REEF,
		material = Enum.Material.Glass,
		transparency = 0.38,
		parent = parent,
	})
end

-- Returns the walkable top Y. The sand cap is the surface a dive lands on.
local function isle(
	parent: Instance,
	sea: number,
	x: number,
	z: number,
	radius: number,
	lift: number,
	rock: Color3,
	cap: Color3,
	capMaterial: Enum.Material
): number
	local top = sea + lift
	local rockHeight = lift + 10
	part({
		name = "IsleRock",
		size = Vector3.new(radius, rockHeight, radius * 0.8),
		position = Vector3.new(x, top - rockHeight * 0.5, z),
		color = rock,
		material = Enum.Material.Limestone,
		parent = parent,
	})
	part({
		name = "IsleCap",
		size = Vector3.new(radius * 0.72, 2, radius * 0.56),
		position = Vector3.new(x, top + 1, z),
		color = cap,
		material = capMaterial,
		parent = parent,
	})
	decor({
		name = "ReefRing",
		size = Vector3.new(0.5, radius * 2.3, radius * 2.3),
		cframe = CFrame.new(x, sea - 0.4, z) * CFrame.Angles(0, 0, math.rad(90)),
		color = REEF,
		material = Enum.Material.Glass,
		transparency = 0.42,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
	decor({
		name = "Foam",
		size = Vector3.new(0.35, radius * 1.35, radius * 1.35),
		cframe = CFrame.new(x, sea + 0.45, z) * CFrame.Angles(0, 0, math.rad(90)),
		color = Palette.foam,
		material = Enum.Material.SmoothPlastic,
		transparency = 0.45,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
	return top + 2
end

local function olive(parent: Instance, position: Vector3)
	upright(
		parent,
		"OliveTrunk",
		position + Vector3.new(0, 2.2, 0),
		4.4,
		0.7,
		Palette.woodDark,
		Enum.Material.Wood,
		false
	)
	decor({
		name = "Olive",
		size = Vector3.new(4.4, 3, 4.4),
		position = position + Vector3.new(0, 5.2, 0),
		color = Palette.leaf,
		material = Enum.Material.Grass,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
end

local function cypress(parent: Instance, position: Vector3)
	upright(parent, "Cypress", position + Vector3.new(0, 6, 0), 12, 1.6, CYPRESS, Enum.Material.Grass, false)
end

local function house(parent: Instance, position: Vector3)
	decor({
		name = "House",
		size = Vector3.new(6, 4.2, 5),
		position = position + Vector3.new(0, 2.1, 0),
		color = WHITE,
		material = Enum.Material.Limestone,
		parent = parent,
	})
	local roof = decor({
		name = "Roof",
		size = Vector3.new(7, 0.4, 6),
		color = Palette.banner,
		material = Enum.Material.Wood,
		parent = parent,
	})
	roof.CFrame = CFrame.new(position + Vector3.new(0, 4.6, 0)) * CFrame.Angles(math.rad(16), 0, 0)
end

local function boat(parent: Instance, sea: number, x: number, z: number)
	part({
		name = "Boat",
		size = Vector3.new(22, 2.4, 6),
		position = Vector3.new(x, sea + 1.4, z),
		color = Palette.wood,
		material = Enum.Material.Wood,
		parent = parent,
	})
	upright(parent, "Mast", Vector3.new(x, sea + 8, z), 12, 0.4, Palette.woodDark, Enum.Material.Wood, false)
	decor({
		name = "Sail",
		size = Vector3.new(0.2, 6, 4.5),
		position = Vector3.new(x + 0.4, sea + 8, z),
		color = Palette.cream,
		material = Enum.Material.Fabric,
		parent = parent,
	})
end

local function flyArch(parent: Instance, sea: number, x: number, gap: number)
	for _, side in { -1, 1 } do
		upright(
			parent,
			"SeaArch",
			Vector3.new(x, sea + 18, side * (gap * 0.5 + 2)),
			36,
			4,
			Palette.stone,
			Enum.Material.Limestone,
			false
		)
	end
	decor({
		name = "SeaArchLintel",
		size = Vector3.new(5, 3, gap + 8),
		position = Vector3.new(x, sea + 38, 0),
		color = Palette.stoneDark,
		material = Enum.Material.Limestone,
		parent = parent,
	})
end

local function vent(parent: Instance, sea: number, x: number, z: number, distance: number, kind: string)
	local color = if kind == "fire" then BASALT elseif kind == "ash" then Palette.stoneDeep else Palette.bronze
	local pad = part({
		name = Config.Names.Launcher,
		size = Vector3.new(7, 1.4, 7),
		position = Vector3.new(x, sea + 1.2, z),
		color = color,
		material = if kind == "bolt" then Enum.Material.Metal else Enum.Material.Slate,
		canCollide = false,
		parent = parent,
	})
	pad:SetAttribute("Distance", distance)
	pad:SetAttribute("Kind", kind)
	local light = Instance.new("PointLight")
	light.Name = "VentLight"
	light.Color = if kind == "bolt" then Palette.gold else Palette.ember
	light.Range = 22
	light.Brightness = 0.35
	light.Parent = pad
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "LaunchFlash"
	flash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	flash.Rate = 0
	flash.Lifetime = NumberRange.new(0.25, 0.55)
	flash.Speed = NumberRange.new(4, 10)
	flash.SpreadAngle = Vector2.new(20, 20)
	flash.LightEmission = 0.7
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	flash.Color = ColorSequence.new(if kind == "bolt" then Palette.goldBright else Palette.heat)
	flash.Parent = pad
	decor({
		name = "VentRing",
		size = Vector3.new(0.4, 8, 8),
		cframe = CFrame.new(x, sea + 2.1, z) * CFrame.Angles(0, 0, math.rad(90)),
		color = if kind == "bolt" then Palette.gold else Palette.ember,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		parent = parent,
	})
end

local function aqueduct(parent: Instance, sea: number, x: number, z: number)
	for step = 0, 4 do
		upright(
			parent,
			"AqueductPier",
			Vector3.new(x + step * 16, sea + 14, z),
			22,
			2.2,
			Palette.marble,
			Enum.Material.Limestone,
			false
		)
	end
	decor({
		name = "Aqueduct",
		size = Vector3.new(68, 2.2, 3.2),
		position = Vector3.new(x + 32, sea + 26, z),
		color = Palette.marbleDark,
		material = Enum.Material.Limestone,
		parent = parent,
	})
end

local function temple(parent: Instance, x: number, z: number, top: number)
	for _, side in { -1, 1 } do
		for _, along in { -1, 1 } do
			upright(
				parent,
				"TempleColumn",
				Vector3.new(x + along * 5, top + 6, z + side * 4),
				12,
				1.3,
				Palette.marble,
				Enum.Material.Limestone,
				false
			)
		end
	end
	decor({
		name = "Pediment",
		size = Vector3.new(14, 1.2, 12),
		position = Vector3.new(x, top + 13, z),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		parent = parent,
	})
end

local function monolith(parent: Instance, sea: number, x: number, z: number)
	decor({
		name = "Monolith",
		size = Vector3.new(10, 48, 6),
		position = Vector3.new(x, sea + 28, z),
		color = Palette.sand,
		material = Enum.Material.Limestone,
		parent = parent,
	})
	decor({
		name = "MonolithGold",
		size = Vector3.new(10.4, 3, 6.4),
		position = Vector3.new(x, sea + 46, z),
		color = Palette.gold,
		material = Enum.Material.Metal,
		parent = parent,
	})
end

local function colossus(parent: Instance, sea: number, x: number, z: number)
	decor({
		name = "Colossus",
		size = Vector3.new(14, 36, 8),
		position = Vector3.new(x, sea + 28, z),
		color = Palette.marbleDark,
		material = Enum.Material.Limestone,
		parent = parent,
	})
	decor({
		name = "ColossusHead",
		size = Vector3.new(8, 8, 8),
		position = Vector3.new(x, sea + 50, z),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
	decor({
		name = "ColossusArm",
		size = Vector3.new(18, 3, 3),
		cframe = CFrame.new(x + 12, sea + 34, z) * CFrame.Angles(0, 0, math.rad(20)),
		color = Palette.marble,
		material = Enum.Material.Limestone,
		parent = parent,
	})
end

local function basaltCracks(parent: Instance, position: Vector3)
	local crack = decor({
		name = "Crack",
		size = Vector3.new(0.4, 6, 0.4),
		position = position,
		color = Palette.ember,
		material = Enum.Material.Neon,
		parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = Palette.heat
	light.Range = 18
	light.Brightness = 0.8
	light.Parent = crack
end

local function cloud(parent: Instance, position: Vector3, scale: number, warm: boolean)
	decor({
		name = "Cloud",
		size = Vector3.new(scale * 1.8, scale * 0.4, scale),
		position = position,
		color = if warm then Color3.fromRGB(255, 220, 186) else Palette.foam,
		material = Enum.Material.SmoothPlastic,
		transparency = 0.3,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
	decor({
		name = "Cloud",
		size = Vector3.new(scale, scale * 0.35, scale * 0.7),
		position = position + Vector3.new(scale * 0.4, 1, 2),
		color = Palette.cream,
		material = Enum.Material.SmoothPlastic,
		transparency = 0.38,
		shape = Enum.PartType.Ball,
		parent = parent,
	})
end

function Archipelago.build(parent: Instance, originX: number, sea: number)
	local folder = Instance.new("Folder")
	folder.Name = "Archipelago"
	folder.Parent = parent

	local function at(distance: number, z: number): (number, number)
		return originX + distance, z
	end

	-- Broad shallows under the lane so the sea is not one flat blue.
	for _, band in
		{
			{ 500, 0, false },
			{ 1800, 40, false },
			{ 3400, -30, true },
			{ 5200, 20, true },
			{ 7400, -40, true },
			{ 9200, 10, true },
		}
	do
		local x, z = at(band[1], band[2])
		shallows(folder, sea, x, z, 640, 380, band[3])
	end

	-- Early course: coves, boats, a fly-through arch. First vent is past the opening glide.
	local x, z = at(260, 110)
	local top = isle(folder, sea, x, z, 46, 8, Palette.stone, Palette.sand, Enum.Material.Sand)
	olive(folder, Vector3.new(x - 6, top, z))
	olive(folder, Vector3.new(x + 8, top, z + 4))
	house(folder, Vector3.new(x + 2, top, z - 6))

	x, z = at(480, -150)
	isle(folder, sea, x, z, 34, 6, Palette.stone, Palette.leaf, Enum.Material.Grass)
	isle(folder, sea, x + 28, z - 18, 22, 12, Palette.stoneDark, Palette.sand, Enum.Material.Sand)
	cypress(folder, Vector3.new(x, sea + 8, z))

	x, z = at(760, 40)
	isle(folder, sea, x, z, 56, 3, Palette.sand, Palette.sand, Enum.Material.Sand)
	boat(folder, sea, x + 40, z - 36)
	vent(folder, sea, x + 24, z + 22, 760, "bolt")

	x, z = at(1040, -120)
	top = isle(folder, sea, x, z, 40, 9, Palette.stone, Palette.sand, Enum.Material.Sand)
	house(folder, Vector3.new(x, top, z))
	cypress(folder, Vector3.new(x + 10, top, z + 6))
	olive(folder, Vector3.new(x - 8, top, z - 4))

	x, z = at(1320, 0)
	flyArch(folder, sea, x, 36)
	isle(folder, sea, x, 150, 30, 7, Palette.stone, Palette.leaf, Enum.Material.Grass)
	vent(folder, sea, x, -70, 1320, "bolt")
	boat(folder, sea, x + 50, 80)

	-- Mid course: stacks, aqueduct, temple, harder vents.
	x, z = at(1900, -190)
	top = isle(folder, sea, x, z, 50, 16, Palette.stoneDark, Palette.stone, Enum.Material.Limestone)
	upright(
		folder,
		"Stack",
		Vector3.new(x, top + 16, z),
		28,
		8,
		Palette.stone,
		Enum.Material.Limestone,
		false
	)
	upright(
		folder,
		"Stack",
		Vector3.new(x + 18, top + 8, z - 10),
		18,
		6,
		Palette.stoneDark,
		Enum.Material.Limestone,
		false
	)
	vent(folder, sea, x + 30, z + 16, 1900, "fire")

	x, z = at(2500, 200)
	isle(folder, sea, x, z, 70, 14, Palette.stone, Palette.leaf, Enum.Material.Grass)
	aqueduct(folder, sea, x - 20, z)
	cloud(folder, Vector3.new(x, sea + 90, z - 40), 26, false)

	x, z = at(3100, -150)
	top = isle(folder, sea, x, z, 58, 20, Palette.stoneDark, Palette.marbleDark, Enum.Material.Limestone)
	temple(folder, x, z, top)
	vent(folder, sea, x + 22, z + 20, 3100, "fire")

	x, z = at(3700, 80)
	isle(folder, sea, x, z, 36, 4, Palette.stone, Palette.sand, Enum.Material.Sand)
	upright(
		folder,
		"Stack",
		Vector3.new(x - 16, sea + 24, z + 24),
		40,
		7,
		Palette.stoneDark,
		Enum.Material.Limestone,
		false
	)

	x, z = at(4300, -220)
	isle(folder, sea, x, z, 64, 18, Palette.stone, Palette.stoneDark, Enum.Material.Limestone)
	cloud(folder, Vector3.new(x, sea + 120, 0), 34, true)
	cloud(folder, Vector3.new(x + 80, sea + 150, 60), 28, true)
	vent(folder, sea, x, z + 28, 4300, "fire")

	-- Far course: spires, monoliths, basalt, a colossus. Vents come faster.
	x, z = at(5200, 170)
	isle(folder, sea, x, z, 44, 12, BASALT, Palette.stoneDeep, Enum.Material.Slate)
	upright(
		folder,
		"Spire",
		Vector3.new(x, sea + 40, z),
		70,
		9,
		Palette.stoneDark,
		Enum.Material.Limestone,
		false
	)
	upright(
		folder,
		"Spire",
		Vector3.new(x + 24, sea + 28, z - 16),
		48,
		7,
		Palette.stone,
		Enum.Material.Limestone,
		false
	)
	vent(folder, sea, x - 18, z + 10, 5200, "fire")

	x, z = at(6100, -200)
	isle(folder, sea, x, z, 40, 8, Palette.sand, Palette.sand, Enum.Material.Sand)
	monolith(folder, sea, x, z)
	vent(folder, sea, x + 16, z + 14, 6100, "ash")

	x, z = at(7100, 50)
	top = isle(folder, sea, x, z, 62, 10, BASALT, BASALT, Enum.Material.Slate)
	basaltCracks(folder, Vector3.new(x, top + 2, z))
	vent(folder, sea, x + 20, z - 16, 7100, "ash")
	cloud(folder, Vector3.new(x, sea + 170, -30), 30, true)

	x, z = at(8200, -230)
	isle(folder, sea, x, z, 50, 14, Palette.stoneDeep, Palette.marbleDark, Enum.Material.Limestone)
	colossus(folder, sea, x, z)
	monolith(folder, sea, x + 30, z + 20)

	x, z = at(9200, 160)
	top = isle(folder, sea, x, z, 70, 12, BASALT, Palette.stoneDeep, Enum.Material.Slate)
	basaltCracks(folder, Vector3.new(x + 4, top + 2, z))
	upright(folder, "Spire", Vector3.new(x - 20, sea + 36, z + 10), 60, 8, BASALT, Enum.Material.Slate, false)
	vent(folder, sea, x, z - 22, 9200, "ash")

	for index = 1, 8 do
		local distance = 600 + index * 1100
		local side = if index % 2 == 0 then 1 else -1
		local height = 120 + (index % 3) * 40
		local hx, hz = at(distance, side * (Config.World.OceanHalfWidth - 140))
		local color = if index > 5 then BASALT elseif index > 3 then Palette.stoneDeep else Palette.stone
		part({
			name = "Horizon",
			size = Vector3.new(170 + index * 12, height, 130),
			position = Vector3.new(hx, sea + height * 0.2, hz),
			color = color,
			material = Enum.Material.Limestone,
			canCollide = false,
			parent = folder,
		})
	end
end

return Archipelago
