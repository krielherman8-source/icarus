--!strict
-- One slingshot. The server owns the pull and the launch impulse; the client
-- only reports whether the player is still holding.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CharacterUtil = require(script.Parent.CharacterUtil)
local DataService = require(script.Parent.DataService)
local RunManager = require(script.Parent.RunManager)
local Remotes = require(script.Parent.Remotes)
local WorldBuilder = require(script.Parent.WorldBuilder)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FlightModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FlightModel"))
local Palette = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Palette"))
local UpgradeMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UpgradeMath"))

local CatapultService = {}

type Seat = {
	player: Player,
	charge: number,
	holding: boolean,
	lastHold: number,
	holdStart: number,
}

local world: WorldBuilder.World? = nil
local restCFrame: CFrame = CFrame.identity
local occupant: Seat? = nil

local function seatOf(player: Player): Seat?
	local seat = occupant
	if seat and seat.player == player then
		return seat
	end
	return nil
end

local function pouchCFrame(charge: number): CFrame
	local pull = Config.Catapult.MaxPullStuds * math.clamp(charge, 0, 1)
	return restCFrame * CFrame.new(-pull, -0.18 * pull, 0)
end

local function movePouch(cf: CFrame, charge: number)
	local built = world
	if not built then
		return
	end
	built.pouch.CFrame = cf
	local cradleFolder = built.pouch.Parent
	if cradleFolder then
		for _, child in cradleFolder:GetChildren() do
			if child:IsA("BasePart") then
				local offset = child:GetAttribute("PouchOffset")
				if typeof(offset) == "CFrame" then
					child.CFrame = cf * offset
				end
			end
		end
	end
	local tension = Palette.leather:Lerp(Palette.gold, charge)
	for _, child in built.pouch:GetChildren() do
		if child:IsA("Beam") then
			local heavy = string.sub(child.Name, 1, 4) == "Band"
			local base = if heavy then 0.28 else 0.1
			child.Width0 = base + charge * 0.22
			child.Width1 = base * 0.65 + charge * 0.1
			child.CurveSize0 = 1.35 * (1 - charge)
			child.CurveSize1 = -0.45 * (1 - charge)
			child.Color = ColorSequence.new(tension)
		elseif child:IsA("PointLight") and child.Name == "ChargeLight" then
			child.Brightness = 0.15 + charge * 2.6
			child.Color = Palette.gold:Lerp(Palette.heat, charge * 0.65)
		end
	end
end

local function applyCharge(seat: Seat)
	local built = world
	if not built then
		return
	end
	local cf = pouchCFrame(seat.charge)
	movePouch(cf, seat.charge)
	seat.player:SetAttribute("CatapultCharge", seat.charge)

	local rig = CharacterUtil.get(seat.player)
	if not rig then
		return
	end
	-- Hip height, plus a little air so a pitched launch does not catch the deck.
	local stand = cf.Position + Vector3.new(0, 4.4, 0)
	rig.root.Anchored = true
	rig.root.AssemblyLinearVelocity = Vector3.zero
	rig.root.AssemblyAngularVelocity = Vector3.zero
	rig.root.CFrame = CFrame.lookAt(stand, stand + Vector3.xAxis)
end

local function setPromptEnabled(enabled: boolean)
	local built = world
	if not built then
		return
	end
	built.catapultPrompt.Enabled = enabled
	local cue = built.pouch:FindFirstChild("Cue")
	if cue and cue:IsA("Highlight") then
		cue.Enabled = enabled
	end
end

local function clearSeat(launching: boolean)
	local seat = occupant
	occupant = nil
	setPromptEnabled(true)
	local built = world
	if built then
		movePouch(restCFrame, 0)
	end
	if not seat then
		return
	end
	if seat.player.Parent ~= nil then
		seat.player:SetAttribute("InCatapult", false)
		seat.player:SetAttribute("CatapultCharge", 0)
		seat.player:SetAttribute("ChargeEpoch", nil)
	end
	if launching then
		return
	end
	local rig = CharacterUtil.get(seat.player)
	if rig then
		rig.root.Anchored = false
		CharacterUtil.release(rig.humanoid)
		rig.root.CFrame = rig.root.CFrame * CFrame.new(0, 0, 4)
	end
end

local function launchBurst(origin: Vector3)
	local ring = Instance.new("Part")
	ring.Name = "LaunchRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.35, 5, 5)
	ring.CFrame = CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Palette.gold
	ring.Transparency = 0.25
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, 32, 32),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.5)

	local dust = Instance.new("Part")
	dust.Name = "LaunchDust"
	dust.Anchored = true
	dust.CanCollide = false
	dust.CanQuery = false
	dust.CastShadow = false
	dust.Transparency = 1
	dust.Size = Vector3.new(1, 1, 1)
	dust.Position = origin
	dust.Parent = workspace
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Rate = 0
	puff.Lifetime = NumberRange.new(0.35, 0.7)
	puff.Speed = NumberRange.new(8, 18)
	puff.Acceleration = Vector3.new(18, 2, 0)
	puff.SpreadAngle = Vector2.new(25, 25)
	puff.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.6),
		NumberSequenceKeypoint.new(1, 3.2),
	})
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	puff.Color = ColorSequence.new(Palette.sand, Palette.cream)
	puff.Parent = dust
	puff:Emit(24)
	Debris:AddItem(dust, 1.4)
end

local function launch(seat: Seat)
	local player = seat.player
	local charge = math.clamp(seat.charge, 0, 1)
	local profile = DataService.get(player)
	local built = world
	if not profile or not profile.ready or not built then
		clearSeat(false)
		return
	end

	occupant = nil
	setPromptEnabled(true)
	movePouch(restCFrame, 0)
	player:SetAttribute("InCatapult", false)
	player:SetAttribute("CatapultCharge", 0)
	player:SetAttribute("ChargeEpoch", nil)
	launchBurst(built.pouch.Position + Vector3.new(0, 1.2, 0))

	local wing = profile.data.equippedWing
	local launched = FlightModel.launchState(profile.data.upgrades, charge, wing)
	local params = UpgradeMath.flightParams(profile.data.upgrades, wing)
	local heat = UpgradeMath.heatParams(profile.data.upgrades, wing)
	local flap = UpgradeMath.flapTuning(profile.data.upgrades, wing)
	local rig = CharacterUtil.get(player)
	if not rig then
		return
	end

	rig.root.Anchored = false
	CharacterUtil.prepareForFlight(rig.humanoid)
	pcall(function()
		rig.root:SetNetworkOwner(player)
	end)
	local position = rig.root.Position
	local bodyPitch = launched.pitch + Config.Flight.GlideBodyPitch
	rig.root.CFrame = FlightModel.orientation(position, bodyPitch, launched.yaw, 0)
	rig.root.AssemblyAngularVelocity = Vector3.zero
	rig.root.AssemblyLinearVelocity = launched.velocity

	RunManager.begin(player, built.launchOrigin.X)
	Remotes.event("LaunchBegan"):FireClient(player, {
		speed = launched.speed,
		pitch = launched.pitch,
		yaw = launched.yaw,
		originX = built.launchOrigin.X,
		drag = params.drag,
		sinkDivisor = params.sinkDivisor,
		climbMultiplier = params.climbMultiplier,
		maxSpeed = params.maxSpeed,
		heatStart = heat.startAltitude,
		heatMax = heat.maxHeat,
		heatRiseScale = heat.riseScale,
		flapLift = flap.lift,
		flapPitch = flap.pitch,
		flapCooldown = flap.cooldown,
		flapSpeedCost = flap.speedCost,
	})
end

local function enter(player: Player)
	if occupant ~= nil or RunManager.isFlying(player) then
		return
	end
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return
	end
	local rig = CharacterUtil.get(player)
	if not rig then
		return
	end

	local seat: Seat = {
		player = player,
		charge = 0,
		holding = false,
		lastHold = 0,
		holdStart = 0,
	}
	occupant = seat
	setPromptEnabled(false)
	CharacterUtil.prepareForFlight(rig.humanoid)
	player:SetAttribute("InCatapult", true)
	applyCharge(seat)
end

function CatapultService.start(built: WorldBuilder.World)
	world = built
	restCFrame = built.pouch.CFrame

	built.catapultPrompt.Triggered:Connect(function(player)
		enter(player)
	end)

	Remotes.event("ExitCatapult").OnServerEvent:Connect(function(player)
		local seat = seatOf(player)
		if not seat then
			return
		end
		clearSeat(false)
	end)

	Remotes.event("ChargeHeld").OnServerEvent:Connect(function(player, held: any, reported: any)
		local seat = seatOf(player)
		if not seat or typeof(held) ~= "boolean" then
			return
		end
		if held then
			if not seat.holding then
				seat.holdStart = workspace:GetServerTimeNow()
				player:SetAttribute("ChargeEpoch", seat.holdStart)
			end
			seat.holding = true
			seat.lastHold = os.clock()
			return
		end
		if not seat.holding then
			return
		end
		seat.holding = false
		player:SetAttribute("ChargeEpoch", nil)
		local elapsed = workspace:GetServerTimeNow() - seat.holdStart
		local serverPower = UpgradeMath.slingPower(elapsed)
		local power = serverPower
		if typeof(reported) == "number" and math.abs(reported - serverPower) <= 0.22 then
			power = math.clamp(reported, 0, 1)
		end
		seat.charge = power
		if power >= Config.Catapult.MinCharge then
			launch(seat)
		else
			seat.charge = 0
			applyCharge(seat)
		end
	end)

	RunService.Heartbeat:Connect(function(_dt)
		local seat = occupant
		if not seat or not seat.holding then
			return
		end
		if os.clock() - seat.lastHold > Config.Catapult.HoldTimeout then
			seat.holding = false
			seat.charge = 0
			seat.player:SetAttribute("ChargeEpoch", nil)
			applyCharge(seat)
			return
		end
		local elapsed = workspace:GetServerTimeNow() - seat.holdStart
		seat.charge = UpgradeMath.slingPower(elapsed)
		applyCharge(seat)
	end)

	game:GetService("Players").PlayerRemoving:Connect(function(player)
		if seatOf(player) then
			clearSeat(false)
		end
	end)
end

return CatapultService
