--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FlightVFX = require(script.Parent.FlightVFX)
local HUD = require(script.Parent.HUD)
local PoseController = require(script.Parent.PoseController)
local WingsVisual = require(script.Parent.WingsVisual)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FlightModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FlightModel"))
local UpgradeMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UpgradeMath"))

local FlightController = {}

type Session = {
	speed: number,
	pitch: number,
	yaw: number,
	roll: number,
	originX: number,
	params: UpgradeMath.FlightParams,
	heatParams: UpgradeMath.HeatParams,
	heat: number,
	melted: boolean,
	meltTold: boolean,
	startedAt: number,
	notified: boolean,
	sawRun: boolean,
	flapLift: number,
	flapPitch: number,
	flapCooldown: number,
	flapSpeedCost: number,
	flapVy: number,
	flapVisual: number,
	nextFlap: number,
	displayAlign: number,
	lastGate: number,
	pitchInput: number,
	yawInput: number,
	launchKick: number,
	dodgeVel: number,
	dodgeRoll: number,
	nextDodge: number,
	knock: Vector3,
	shake: number,
	invulnUntil: number,
	hitFlashUntil: number,
	strafeVisual: number,
}

local session: Session? = nil
local cameraBound = false
local savedFov = 70
local camPos: Vector3? = nil
local camFocus: Vector3? = nil
local camRoll = 0
local flapClick = false
local dodgeQueued = 0
local struck: { [number]: boolean } = {}

local keysDown: { [Enum.KeyCode]: boolean } = {}
local pointerPitch = 0
local pointerYaw = 0
local gamepadPitch = 0
local gamepadYaw = 0
local touchPos: { [InputObject]: Vector2 } = {}

local function finite(value: any, fallback: number): number
	if typeof(value) == "number" and value == value then
		return value
	end
	return fallback
end

local function axes(): (number, number)
	local pitchAxis = gamepadPitch + HUD.stickPitch()
	local yawAxis = gamepadYaw + HUD.stickYaw()
	if keysDown[Enum.KeyCode.W] or keysDown[Enum.KeyCode.Up] then
		pitchAxis += 1
	end
	if keysDown[Enum.KeyCode.S] or keysDown[Enum.KeyCode.Down] then
		pitchAxis -= 1
	end
	if keysDown[Enum.KeyCode.A] or keysDown[Enum.KeyCode.Left] then
		yawAxis -= 1
	end
	if keysDown[Enum.KeyCode.D] or keysDown[Enum.KeyCode.Right] then
		yawAxis += 1
	end
	return math.clamp(pitchAxis, -1, 1), math.clamp(yawAxis, -1, 1)
end

local function consumePointer(): (number, number)
	local maxStep = Config.Flight.MaxPointerStep
	local pitchStep = math.clamp(pointerPitch, -maxStep, maxStep)
	local yawStep = math.clamp(pointerYaw, -maxStep, maxStep)
	pointerPitch = 0
	pointerYaw = 0
	return pitchStep, yawStep
end

local function flatRight(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, math.cos(yaw))
end

local function flapHeld(): boolean
	return flapClick
		or keysDown[Enum.KeyCode.Space] == true
		or keysDown[Enum.KeyCode.ButtonA] == true
		or keysDown[Enum.KeyCode.ButtonL2] == true
end

local function pushPose(active: Session)
	local heatAlpha = if active.heatParams.maxHeat <= 0 then 0 else active.heat / active.heatParams.maxHeat
	PoseController.setLocal({
		mode = if active.melted then "melt" else "fly",
		charge = 0,
		pitch = active.pitch,
		roll = active.roll,
		pitchInput = active.pitchInput,
		yawInput = active.yawInput,
		flap = active.flapVisual,
		heat = heatAlpha,
	})
end

local function bindCamera()
	if cameraBound then
		return
	end
	cameraBound = true
	camPos = nil
	camFocus = nil
	camRoll = 0
	local camera = workspace.CurrentCamera
	if camera then
		savedFov = camera.FieldOfView
	end
	RunService:BindToRenderStep("ICARUSFlightCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local active = session
		local current = workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not active or not current or not root or not root:IsA("BasePart") then
			return
		end
		local speedAlpha = math.clamp(active.speed / 280, 0, 1)
		local dive = math.clamp(-active.pitch / math.rad(55), 0, 1)
		local climb = math.clamp(active.pitch / math.rad(40), 0, 1)
		local look = FlightModel.lookVector(active.pitch, active.yaw)
		local height = 5.4 + climb * 1.6 - dive * 0.8 + active.flapVy * 0.04
		local backDist = 17 + speedAlpha * 9 + active.launchKick * 4
		local ahead = 12 + speedAlpha * 12
		local right = flatRight(active.yaw)
		local desiredFocus = root.Position + look * ahead + Vector3.new(0, 1.1 + climb, 0)
		local desiredPos = root.Position
			- look * backDist
			+ Vector3.yAxis * height
			+ right * active.strafeVisual * 5
		if active.shake > 0.05 then
			local t = os.clock()
			desiredPos += Vector3.new(math.noise(t * 23), math.noise(t * 23 + 4), math.noise(t * 23 + 9)) * active.shake
		end
		local blend = 1 - math.exp(-dt * 7.5)
		camPos = if camPos then camPos:Lerp(desiredPos, blend) else desiredPos
		camFocus = if camFocus then camFocus:Lerp(desiredFocus, blend) else desiredFocus
		local targetRoll = if active.melted then 0 else active.roll * 0.62
		camRoll += (targetRoll - camRoll) * math.min(1, dt * 6)
		current.CameraType = Enum.CameraType.Scriptable
		current.FieldOfView = 66 + speedAlpha * 16 + dive * 7 + active.launchKick * 8
		current.CFrame = CFrame.lookAt(camPos, camFocus) * CFrame.Angles(0, 0, camRoll)
	end)
end

local function unbindCamera()
	if not cameraBound then
		return
	end
	cameraBound = false
	camPos = nil
	camFocus = nil
	RunService:UnbindFromRenderStep("ICARUSFlightCamera")
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = savedFov
	end
end

local footProbe = RaycastParams.new()
footProbe.FilterType = Enum.RaycastFilterType.Exclude

local function feetOnSurface(root: BasePart, humanoid: Humanoid): boolean
	local character = root.Parent
	if character then
		footProbe.FilterDescendantsInstances = { character }
	end
	local length = humanoid.HipHeight + root.Size.Y * 0.5 + 1.6
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -length, 0), footProbe)
	if not hit then
		return false
	end
	local limit = humanoid.HipHeight + root.Size.Y * 0.5 + 0.85
	return hit.Distance <= limit
end

local function upright(root: BasePart, yaw: number)
	local flat = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	if flat.Magnitude < 0.05 then
		flat = Vector3.xAxis
	end
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
end

local function stop(reason: string?)
	local active = session
	if not active then
		unbindCamera()
		PoseController.clearLocal()
		return
	end
	local tell = reason
	if active.notified then
		tell = nil
	end
	active.notified = true
	local altitude = 0
	local splashAt: Vector3? = nil
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") then
		altitude = root.Position.Y - Config.World.SeaLevel
		if altitude < 16 then
			splashAt = root.Position
		end
		upright(root, active.yaw)
	end
	session = nil
	unbindCamera()
	PoseController.clearLocal()
	table.clear(struck)
	WingsVisual.setTrails(false)
	FlightVFX.clearHeat()
	HUD.setFlightVisible(false)
	if humanoid then
		humanoid.PlatformStand = false
		humanoid.AutoRotate = true
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	if splashAt then
		FlightVFX.splash(splashAt)
	end
	if tell then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("RunEndNotice")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(tell)
		end
	end
end

local function begin(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	session = {
		speed = finite(payload.speed, Config.Catapult.BaseSpeed),
		pitch = finite(payload.pitch, math.rad(Config.Catapult.BasePitchDegrees)),
		yaw = finite(payload.yaw, 0),
		roll = 0,
		originX = finite(payload.originX, 0),
		params = {
			drag = finite(payload.drag, Config.Flight.BaseDrag),
			sinkDivisor = math.max(0.2, finite(payload.sinkDivisor, 1)),
			climbMultiplier = math.max(0.2, finite(payload.climbMultiplier, 1)),
			maxSpeed = math.max(1, finite(payload.maxSpeed, Config.Flight.MaxSpeed)),
		},
		heatParams = {
			startAltitude = finite(payload.heatStart, Config.Heat.StartAltitude),
			maxHeat = math.max(1, finite(payload.heatMax, Config.Heat.MaxHeat)),
			riseScale = math.max(0.05, finite(payload.heatRiseScale, 1)),
		},
		heat = 0,
		melted = false,
		meltTold = false,
		startedAt = os.clock(),
		notified = false,
		sawRun = Players.LocalPlayer:GetAttribute("InRun") == true,
		flapLift = finite(payload.flapLift, Config.Flight.FlapLift),
		flapPitch = finite(payload.flapPitch, math.rad(Config.Flight.FlapPitchDegrees)),
		flapCooldown = math.max(0.4, finite(payload.flapCooldown, Config.Flight.FlapCooldown)),
		flapSpeedCost = math.max(0, finite(payload.flapSpeedCost, Config.Flight.FlapSpeedCost)),
		flapVy = 0,
		flapVisual = 0,
		nextFlap = 0,
		displayAlign = Config.Flight.GlideBodyPitch,
		lastGate = 0,
		pitchInput = 0,
		yawInput = 0,
		launchKick = 1,
		dodgeVel = 0,
		dodgeRoll = 0,
		nextDodge = 0,
		knock = Vector3.zero,
		shake = 0,
		invulnUntil = 0,
		hitFlashUntil = 0,
		strafeVisual = 0,
	}
	table.clear(struck)
	pointerPitch = 0
	pointerYaw = 0
	flapClick = false
	HUD.setFlightVisible(true)
	HUD.setFlap(true, 1)
	if UserInputService.TouchEnabled then
		HUD.setHint("Weave and dodge  ·  Flap lifts  ·  Drag the right side")
	end
	bindCamera()
	WingsVisual.setTrails(true)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	local active = session
	if active then
		pushPose(active)
	end
end

local function tryFlap(active: Session)
	if not flapHeld() then
		return
	end
	if os.clock() < active.nextFlap then
		return
	end
	flapClick = false
	active.nextFlap = os.clock() + active.flapCooldown
	active.pitch += active.flapPitch
	active.speed = math.max(0, active.speed - active.flapSpeedCost)
	active.flapVy = math.min(active.flapLift * 1.35, active.flapVy + active.flapLift)
	active.flapVisual = 1
end

local function tryDodge(active: Session)
	local dir = dodgeQueued
	if keysDown[Enum.KeyCode.Q] or keysDown[Enum.KeyCode.ButtonL1] then
		dir -= 1
	end
	if keysDown[Enum.KeyCode.E] or keysDown[Enum.KeyCode.ButtonR1] then
		dir += 1
	end
	dodgeQueued = 0
	dir = math.clamp(dir, -1, 1)
	if dir == 0 or active.melted or os.clock() < active.nextDodge then
		return
	end
	active.nextDodge = os.clock() + Config.Flight.DodgeCooldown
	active.dodgeVel = dir * Config.Flight.DodgeSpeed
	active.dodgeRoll = -dir * 0.95
end

local function considerHazards(active: Session, root: BasePart)
	if active.melted or os.clock() < active.invulnUntil then
		return
	end
	local world = workspace:FindFirstChild(Config.Names.WorldFolder)
	local hazards = world and world:FindFirstChild(Config.Names.Hazards)
	if not hazards then
		return
	end
	for _, bolt in hazards:GetChildren() do
		local shotId = bolt:GetAttribute("ShotId")
		if
			not bolt:IsA("BasePart")
			or bolt:GetAttribute("Live") ~= true
			or typeof(shotId) ~= "number"
			or struck[shotId]
		then
			continue
		end
		if (bolt.Position - root.Position).Magnitude > Config.Hazards.HitRadius then
			continue
		end
		struck[shotId] = true
		local loss = bolt:GetAttribute("SpeedLoss")
		local heat = bolt:GetAttribute("Heat")
		active.speed = math.max(12, active.speed - (if typeof(loss) == "number" then loss else 18))
		if typeof(heat) == "number" then
			active.heat = math.min(active.heatParams.maxHeat, active.heat + heat)
		end
		local side = if root.Position.Z >= bolt.Position.Z then 1 else -1
		local look = FlightModel.lookVector(active.pitch, active.yaw)
		active.knock = -look * Config.Hazards.KnockBack
			+ flatRight(active.yaw) * side * Config.Hazards.KnockSide
			+ Vector3.yAxis * Config.Hazards.KnockUp
		active.shake = Config.Hazards.Shake
		active.dodgeRoll = side * 0.75
		active.invulnUntil = os.clock() + Config.Hazards.InvulnSeconds
		active.hitFlashUntil = os.clock() + 0.8
		bolt.Transparency = 1
		local ribbon = bolt:FindFirstChildOfClass("Trail")
		if ribbon then
			ribbon.Enabled = false
		end
		FlightVFX.hazardBurst(bolt.Position, bolt.Color)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("HazardClear")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(bolt.Name, shotId)
		end
		break
	end
end

local function step(dt: number)
	local active = session
	if not active then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not root:IsA("BasePart") or not humanoid then
		stop("died")
		return
	end
	if Players.LocalPlayer:GetAttribute("InRun") == true then
		active.sawRun = true
	elseif active.sawRun then
		stop(nil)
		return
	end

	humanoid.PlatformStand = true
	local lifting = not active.melted
	local pitchAxis = 0
	local yawAxis = 0
	if lifting then
		pitchAxis, yawAxis = axes()
		local pointerP, pointerY = consumePointer()
		active.pitch += pitchAxis * Config.Flight.PitchRate * dt + pointerP
		active.yaw += yawAxis * Config.Flight.YawRate * dt + pointerY
		local pointerBank = math.clamp(pointerY / math.rad(10), -1, 1)
		local targetRoll = math.clamp(
			-(yawAxis * 0.82 + pointerBank * 0.4) * Config.Flight.BankMax + active.dodgeRoll,
			-1.15,
			1.15
		)
		active.roll += (targetRoll - active.roll) * math.min(1, dt * Config.Flight.BankResponse)
		local bankUnit = math.clamp(active.roll / Config.Flight.BankMax, -1, 1)
		active.yaw += -bankUnit * Config.Flight.YawRate * Config.Flight.BankTurnBonus * dt
		tryFlap(active)
		tryDodge(active)
	else
		consumePointer()
		flapClick = false
		active.pitch += (math.rad(-68) - active.pitch) * math.min(1, dt * 2.2)
		active.roll += dt * 3.1
		local tumbleAlign = math.rad(-36)
		active.displayAlign += (tumbleAlign - active.displayAlign) * math.min(1, dt * 2.4)
	end
	active.pitchInput = pitchAxis
	active.yawInput = yawAxis
	active.pitch = math.clamp(active.pitch, Config.Flight.MinPitch, Config.Flight.MaxPitch)

	if lifting then
		considerHazards(active, root)
	end
	local newSpeed, newPitch = FlightModel.step(active.speed, active.pitch, dt, active.params, lifting)
	active.speed = newSpeed
	active.pitch = math.clamp(newPitch, Config.Flight.MinPitch, Config.Flight.MaxPitch)
	local velocity = FlightModel.velocity(active.speed, active.pitch, active.yaw, active.params, lifting)
	local strafe = if lifting then yawAxis * Config.Flight.StrafeSpeed + active.dodgeVel else 0
	velocity += flatRight(active.yaw) * strafe + active.knock
	active.strafeVisual += ((if lifting then yawAxis else 0) - active.strafeVisual) * math.min(1, dt * 8)
	active.dodgeVel *= math.exp(-dt * Config.Flight.DodgeDecay)
	active.dodgeRoll *= math.exp(-dt * 3.2)
	active.knock *= math.exp(-dt * 2.6)
	if active.knock.Magnitude < 0.4 then
		active.knock = Vector3.zero
	end
	active.shake *= math.exp(-dt * 5.5)
	if lifting then
		velocity += Vector3.new(0, active.flapVy, 0)
		active.flapVy *= math.exp(-dt * 5.5)
		if active.flapVy < 0.35 then
			active.flapVy = 0
		end
	else
		active.flapVy = 0
	end
	active.flapVisual += (0 - active.flapVisual) * math.min(1, dt * 2.8)
	active.launchKick += (0 - active.launchKick) * math.min(1, dt * 2.2)

	if lifting then
		active.displayAlign += (Config.Flight.GlideBodyPitch - active.displayAlign) * math.min(1, dt * 4)
	end
	local bodyPitch = active.pitch + active.displayAlign

	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = FlightModel.orientation(root.Position, bodyPitch, active.yaw, active.roll)
	root.AssemblyLinearVelocity = velocity

	local altitude = root.Position.Y - Config.World.SeaLevel
	local heatAlpha = 0
	if lifting then
		active.heat = math.clamp(
			active.heat + UpgradeMath.heatRate(active.heatParams, altitude) * dt,
			0,
			active.heatParams.maxHeat
		)
		heatAlpha = active.heat / active.heatParams.maxHeat
		WingsVisual.apply(heatAlpha)
		if active.heat >= active.heatParams.maxHeat then
			active.melted = true
			lifting = false
			WingsVisual.melt()
			WingsVisual.setTrails(false)
			if not active.meltTold then
				active.meltTold = true
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local remote = remotes and remotes:FindFirstChild("Melted")
				if remote and remote:IsA("RemoteEvent") then
					remote:FireServer()
				end
			end
		end
	end
	FlightVFX.setHeat(if active.melted then 1 else heatAlpha, altitude)

	local distance = math.max(0, root.Position.X - active.originX)
	local gateSpacing = Config.World.ArchSpacing
	local gate = math.floor(distance / gateSpacing) * gateSpacing
	if gate >= gateSpacing and gate > active.lastGate and math.abs(root.Position.Z) < 80 then
		active.lastGate = gate
		FlightVFX.celebrate(gate)
	elseif gate > active.lastGate then
		active.lastGate = gate
	end

	local status = ""
	if active.melted then
		status = "WINGS MELTING"
	elseif os.clock() < active.hitFlashUntil then
		status = "SKY-BOLT — SPEED CUT"
	elseif altitude > active.heatParams.startAltitude then
		status = "THE WAX IS WARMING"
	end
	HUD.setFlightReadout(
		distance,
		math.max(0, altitude),
		active.speed,
		active.heat,
		active.heatParams.maxHeat,
		status
	)
	local flapRatio = if active.melted
		then 0
		else math.clamp(
			(os.clock() - (active.nextFlap - active.flapCooldown)) / active.flapCooldown,
			0,
			1
		)
	HUD.setFlap(not active.melted, flapRatio)

	pushPose(active)

	local age = os.clock() - active.startedAt
	local grounded = feetOnSurface(root, humanoid) and velocity.Y < 25
	if age >= Config.Run.MinAirTime and grounded and distance >= Config.Run.FailDistance then
		stop(if active.melted then "melt" else "land")
	elseif age >= 2 and grounded and distance < Config.Run.FailDistance and active.speed < 18 then
		stop("land")
	end
end

function FlightController.start()
	HUD.onFlap(function()
		flapClick = true
	end)
	HUD.onDodge(function(dir: number)
		dodgeQueued = dir
	end)

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local launch = remotes:WaitForChild("LaunchBegan")
	assert(launch:IsA("RemoteEvent"))
	launch.OnClientEvent:Connect(begin)

	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("InRun"):Connect(function()
		if player:GetAttribute("InRun") ~= true then
			stop(nil)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, _processed)
		if input.KeyCode then
			keysDown[input.KeyCode] = true
		end
		if input.UserInputType == Enum.UserInputType.Touch then
			touchPos[input] = input.Position
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode then
			keysDown[input.KeyCode] = nil
		end
		touchPos[input] = nil
	end)
	UserInputService.InputChanged:Connect(function(input, _processed)
		local active = session
		if not active or active.melted then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			pointerPitch += -input.Delta.Y * Config.Flight.MousePitch
			pointerYaw += input.Delta.X * Config.Flight.MouseYaw
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local previous = touchPos[input]
			local camera = workspace.CurrentCamera
			if previous and camera and input.Position.X > camera.ViewportSize.X * 0.38 then
				local delta = input.Position - previous
				pointerYaw += delta.X * Config.Flight.TouchYaw
				pointerPitch += -delta.Y * Config.Flight.TouchPitch
			end
			touchPos[input] = input.Position
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local x = input.Position.X
			local y = input.Position.Y
			gamepadYaw = if math.abs(x) < 0.15 then 0 else x
			gamepadPitch = if math.abs(y) < 0.15 then 0 else y
		end
	end)

	RunService.Heartbeat:Connect(step)
end

return FlightController
