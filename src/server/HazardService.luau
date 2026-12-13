--!strict
-- Arms island vents while a pilot is in range, shows a bright column, then
-- throws an anchored bolt through the flight lane. Bolts do not collide; the
-- client reports a graze and we only destroy a bolt the pilot is actually near.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterUtil = require(script.Parent.CharacterUtil)
local Remotes = require(script.Parent.Remotes)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))

local HazardService = {}

type Zone = {
	maxDistance: number,
	interval: number,
	telegraph: number,
	speed: number,
	speedLoss: number,
	heat: number,
}

type Launcher = {
	pad: BasePart,
	distance: number,
	kind: string,
	nextArm: number,
	beam: BasePart,
	launchAt: number,
	zone: Zone?,
}

type Bolt = {
	part: BasePart,
	velocity: Vector3,
	born: number,
}

local launchers: { Launcher } = {}
local bolts: { Bolt } = {}
local freeBolts: { BasePart } = {}
local folder: Folder? = nil
local nextId = 0

local function zoneFor(distance: number): Zone
	local chosen = Config.Hazards.Zones[1]
	for _, zone in Config.Hazards.Zones do
		if distance <= zone.maxDistance then
			return zone
		end
		chosen = zone
	end
	return chosen
end

local function boltColor(kind: string): Color3
	if kind == "fire" then
		return Palette.ember
	elseif kind == "ash" then
		return Color3.fromRGB(210, 196, 176)
	end
	return Palette.gold
end

local function pilotInRange(pad: BasePart): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InRun") ~= true then
			continue
		end
		local rig = CharacterUtil.get(player)
		if not rig then
			continue
		end
		local ahead = rig.root.Position.X - pad.Position.X
		if ahead >= -Config.Hazards.ArmAhead and ahead <= Config.Hazards.ArmBehind then
			return true
		end
	end
	return false
end

local function clearTelegraph(launcher: Launcher)
	launcher.beam.Transparency = 1
	launcher.launchAt = 0
	launcher.zone = nil
	local light = launcher.pad:FindFirstChild("VentLight")
	if light and light:IsA("PointLight") then
		light.Brightness = 0.35
	end
end

local function releaseBolt(part: BasePart)
	part:SetAttribute("Live", false)
	part.Transparency = 1
	local ribbon = part:FindFirstChildOfClass("Trail")
	if ribbon then
		ribbon.Enabled = false
	end
	part.CFrame = CFrame.new(0, -800, 0)
	table.insert(freeBolts, part)
end

local function retire(part: BasePart)
	for index, bolt in bolts do
		if bolt.part == part then
			table.remove(bolts, index)
			break
		end
	end
	releaseBolt(part)
end

local function spawnBolt(launcher: Launcher, zone: Zone)
	local holder = folder
	if not holder then
		return
	end
	local bolt = table.remove(freeBolts)
	if not bolt then
		return
	end
	local pad = launcher.pad
	local origin = pad.Position + Vector3.new(0, 2, 0)
	local sea = Config.World.SeaLevel
	local aim = Vector3.new(origin.X + 36, sea + 96, origin.Z * 0.32)
	local delta = aim - origin
	if delta.Magnitude < 1 then
		table.insert(freeBolts, bolt)
		return
	end
	nextId += 1
	local kind = launcher.kind
	bolt.Color = boltColor(kind)
	bolt.Transparency = 0
	bolt.CFrame = CFrame.new(origin)
	bolt:SetAttribute("Live", true)
	bolt:SetAttribute("ShotId", nextId)
	bolt:SetAttribute("SpeedLoss", zone.speedLoss)
	bolt:SetAttribute("Heat", zone.heat)
	bolt:SetAttribute("Kind", kind)
	local ribbon = bolt:FindFirstChildOfClass("Trail")
	if ribbon then
		ribbon.Color = ColorSequence.new(bolt.Color, Palette.cream)
		ribbon.Enabled = true
	end

	local flash = pad:FindFirstChild("LaunchFlash")
	if flash and flash:IsA("ParticleEmitter") then
		flash:Emit(8)
	end

	table.insert(bolts, {
		part = bolt,
		velocity = delta.Unit * zone.speed,
		born = os.clock(),
	})
end

local function beginTelegraph(launcher: Launcher, zone: Zone)
	local pad = launcher.pad
	local height = 78
	local beam = launcher.beam
	beam.Color = boltColor(launcher.kind)
	beam.Transparency = 0.62
	beam.Size = Vector3.new(1.6, height, 1.6)
	beam.CFrame = CFrame.new(pad.Position + Vector3.new(0, height * 0.5 + 1, 0))
	local light = pad:FindFirstChild("VentLight")
	if light and light:IsA("PointLight") then
		light.Brightness = 3.2
	end
	launcher.launchAt = os.clock() + zone.telegraph
	launcher.zone = zone
end

local function stepBolts(dt: number)
	local sea = Config.World.SeaLevel
	local ceiling = sea + Config.Hazards.BoltCeiling
	for index = #bolts, 1, -1 do
		local bolt = bolts[index]
		local part = bolt.part
		if
			os.clock() - bolt.born > Config.Hazards.BoltLifetime
			or part.Position.Y > ceiling
			or part:GetAttribute("Live") ~= true
		then
			table.remove(bolts, index)
			if part:GetAttribute("Live") == true then
				releaseBolt(part)
			end
		else
			part.CFrame = part.CFrame + bolt.velocity * dt
		end
	end
end

local function stepLaunchers()
	local now = os.clock()
	for _, launcher in launchers do
		if launcher.launchAt > 0 then
			if now >= launcher.launchAt and launcher.zone then
				local zone = launcher.zone
				clearTelegraph(launcher)
				spawnBolt(launcher, zone)
				launcher.nextArm = now + zone.interval
			end
		elseif
			now >= launcher.nextArm
			and pilotInRange(launcher.pad)
			and #bolts < Config.Hazards.MaxAlive
		then
			beginTelegraph(launcher, zoneFor(launcher.distance))
		end
	end
end

function HazardService.start()
	local world = workspace:WaitForChild(Config.Names.WorldFolder)
	local existing = world:FindFirstChild(Config.Names.Hazards)
	local holder: Folder
	if existing and existing:IsA("Folder") then
		holder = existing
	else
		holder = Instance.new("Folder")
		holder.Name = Config.Names.Hazards
		holder.Parent = world
	end
	folder = holder

	local function makeBolt(index: number): BasePart
		local bolt = Instance.new("Part")
		bolt.Name = "Bolt_" .. tostring(index)
		bolt.Shape = Enum.PartType.Ball
		bolt.Size = Vector3.new(3.6, 3.6, 3.6)
		bolt.Material = Enum.Material.Neon
		bolt.Color = Palette.gold
		bolt.Anchored = true
		bolt.CanCollide = false
		bolt.CanQuery = false
		bolt.CanTouch = false
		bolt.CastShadow = false
		bolt.Transparency = 1
		bolt.CFrame = CFrame.new(0, -800, 0)
		bolt:SetAttribute("Live", false)
		bolt.Parent = holder
		local lead = Instance.new("Attachment")
		lead.Position = Vector3.new(0, 0.9, 0)
		lead.Parent = bolt
		local tail = Instance.new("Attachment")
		tail.Position = Vector3.new(0, -0.9, 0)
		tail.Parent = bolt
		local trail = Instance.new("Trail")
		trail.Attachment0 = lead
		trail.Attachment1 = tail
		trail.Lifetime = 0.32
		trail.LightEmission = 0.55
		trail.MinLength = 0.05
		trail.FaceCamera = true
		trail.Enabled = false
		trail.Color = ColorSequence.new(Palette.gold, Palette.cream)
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		})
		trail.Parent = bolt
		return bolt
	end

	for index = 1, Config.Hazards.MaxAlive do
		table.insert(freeBolts, makeBolt(index))
	end

	for _, desc in world:GetDescendants() do
		if desc:IsA("BasePart") and desc.Name == Config.Names.Launcher then
			local distance = desc:GetAttribute("Distance")
			local kind = desc:GetAttribute("Kind")
			if typeof(distance) == "number" and typeof(kind) == "string" then
				local beam = Instance.new("Part")
				beam.Name = "Telegraph"
				beam.Anchored = true
				beam.CanCollide = false
				beam.CanQuery = false
				beam.CanTouch = false
				beam.CastShadow = false
				beam.Material = Enum.Material.Neon
				beam.Transparency = 1
				beam.Size = Vector3.new(1.4, 70, 1.4)
				beam.CFrame = CFrame.new(desc.Position)
				beam.Parent = holder
				table.insert(launchers, {
					pad = desc,
					distance = distance,
					kind = kind,
					nextArm = os.clock() + 1.5,
					beam = beam,
					launchAt = 0,
					zone = nil,
				})
			end
		end
	end

	Remotes.event("HazardClear").OnServerEvent:Connect(function(player, boltName: any, shotId: any)
		if typeof(boltName) ~= "string" or typeof(shotId) ~= "number" then
			return
		end
		local bolt = holder:FindFirstChild(boltName)
		if not bolt or not bolt:IsA("BasePart") or bolt:GetAttribute("Live") ~= true then
			return
		end
		if bolt:GetAttribute("ShotId") ~= shotId then
			return
		end
		local rig = CharacterUtil.get(player)
		if not rig then
			return
		end
		if (rig.root.Position - bolt.Position).Magnitude > Config.Hazards.HitRadius + 36 then
			return
		end
		retire(bolt)
	end)

	RunService.Heartbeat:Connect(function(dt)
		stepLaunchers()
		stepBolts(dt)
	end)
end

return HazardService
