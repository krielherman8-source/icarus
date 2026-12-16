--!strict
-- Procedural poses for R15 and R6. The default Animate script (idle / freefall /
-- run) is stopped while a character is braced or airborne, then Motor6D.Transform
-- is written on RenderStepped so those tracks cannot pull the body upright.
-- Transforms are deltas in animation-editor joint space, on top of a glide
-- orientation that already lays the spine along the flight path.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PoseController = {}

export type PoseState = {
	mode: string,
	charge: number,
	pitch: number,
	roll: number,
	pitchInput: number,
	yawInput: number,
	flap: number,
	heat: number,
}

type MotorMap = { [string]: Motor6D }

local localPlayer = Players.LocalPlayer
local localState: PoseState? = nil
local releasedLocal = false
local shown: { [Motor6D]: CFrame } = {}
local wasPosing: { [Model]: boolean } = {}
local animateDisabled: { [Model]: boolean } = {}

type WingMotors = {
	side: number,
	hinge: Motor6D?,
	feathers: { Motor6D },
}

local bodyCache: { [Model]: MotorMap } = {}
local wingCache: { [Model]: { WingMotors } } = {}
local cacheDirty: { [Model]: boolean } = {}
local hooked: { [Model]: boolean } = {}

local function clamp01(value: number): number
	return math.clamp(value, 0, 1)
end

local function bodyMotors(character: Model): MotorMap
	local map: MotorMap = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("Motor6D") then
			local owner = desc:FindFirstAncestorOfClass("Model")
			if owner == character then
				map[desc.Name] = desc
			end
		end
	end
	return map
end

local function stopTracks(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		track:Stop(0)
	end
end

local function suppressAnimate(character: Model)
	if character ~= localPlayer.Character then
		return
	end
	local animate = character:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") and not animate.Disabled then
		animate.Disabled = true
		animateDisabled[character] = true
	end
	stopTracks(character)
end

local function restoreAnimate(character: Model)
	if character ~= localPlayer.Character then
		return
	end
	if not animateDisabled[character] then
		return
	end
	animateDisabled[character] = nil
	local animate = character:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		-- Re-enable does not restart a LocalScript that already ran, so swap in a fresh copy.
		local fresh = animate:Clone()
		fresh.Disabled = true
		animate:Destroy()
		fresh.Parent = character
		fresh.Disabled = false
	end
end

local function writeMotor(motor: Motor6D, target: CFrame, rate: number, dt: number)
	local current = shown[motor] or CFrame.identity
	local alpha = 1 - math.exp(-rate * dt)
	local nextCf = current:Lerp(target, alpha)
	shown[motor] = nextCf
	motor.Transform = nextCf
end

local function applyPose(motors: MotorMap, targets: { [string]: CFrame }, rate: number, dt: number)
	for name, target in targets do
		local motor = motors[name]
		if motor then
			writeMotor(motor, target, rate, dt)
		end
	end
end

local function clearPose(motors: MotorMap)
	for _, motor in motors do
		shown[motor] = nil
		motor.Transform = CFrame.identity
	end
end

local function r15Flight(bank: number, sway: number, flap: number, pitchInput: number): { [string]: CFrame }
	local sweep = math.rad(-16) - flap * math.rad(28) + pitchInput * math.rad(-10)
	return {
		Root = CFrame.Angles(sway * 0.6, 0, bank * 0.18),
		Waist = CFrame.Angles(math.rad(10) + pitchInput * math.rad(6), 0, -bank * 0.28),
		Neck = CFrame.Angles(math.rad(36) - pitchInput * math.rad(8), bank * 0.12, 0),
		LeftShoulder = CFrame.Angles(sweep, math.rad(-8), math.rad(-36) - bank * 0.2),
		RightShoulder = CFrame.Angles(sweep, math.rad(8), math.rad(36) - bank * 0.2),
		LeftElbow = CFrame.Angles(math.rad(-22) - flap * math.rad(10), 0, math.rad(-8)),
		RightElbow = CFrame.Angles(math.rad(-22) - flap * math.rad(10), 0, math.rad(8)),
		LeftWrist = CFrame.Angles(0, 0, math.rad(-6)),
		RightWrist = CFrame.Angles(0, 0, math.rad(6)),
		LeftHip = CFrame.Angles(math.rad(14), math.rad(4), math.rad(-6)),
		RightHip = CFrame.Angles(math.rad(14), math.rad(-4), math.rad(6)),
		LeftKnee = CFrame.Angles(math.rad(-16), 0, 0),
		RightKnee = CFrame.Angles(math.rad(-16), 0, 0),
		LeftAnkle = CFrame.Angles(math.rad(8), 0, 0),
		RightAnkle = CFrame.Angles(math.rad(8), 0, 0),
	}
end

local function r6Flight(bank: number, sway: number, flap: number, pitchInput: number): { [string]: CFrame }
	local sweep = math.rad(-12) - flap * math.rad(18)
	return {
		RootJoint = CFrame.Angles(sway * 0.5 + pitchInput * math.rad(4), 0, bank * 0.2),
		Neck = CFrame.Angles(math.rad(42) - pitchInput * math.rad(8), bank * 0.1, 0),
		["Left Shoulder"] = CFrame.Angles(sweep, 0, math.rad(-28) - bank * 0.15),
		["Right Shoulder"] = CFrame.Angles(sweep, 0, math.rad(28) - bank * 0.15),
		["Left Hip"] = CFrame.Angles(math.rad(10), 0, math.rad(-8)),
		["Right Hip"] = CFrame.Angles(math.rad(10), 0, math.rad(8)),
	}
end

local function r15Crouch(charge: number): { [string]: CFrame }
	local c = clamp01(charge)
	return {
		Root = CFrame.Angles(math.rad(-28 - 16 * c), 0, 0),
		Waist = CFrame.Angles(math.rad(-10), 0, 0),
		Neck = CFrame.Angles(math.rad(22 + 12 * c), 0, 0),
		LeftShoulder = CFrame.Angles(math.rad(48 + 18 * c), math.rad(16), math.rad(-32)),
		RightShoulder = CFrame.Angles(math.rad(48 + 18 * c), math.rad(-16), math.rad(32)),
		LeftElbow = CFrame.Angles(math.rad(-74 - 16 * c), 0, 0),
		RightElbow = CFrame.Angles(math.rad(-74 - 16 * c), 0, 0),
		LeftHip = CFrame.Angles(math.rad(-52 - 14 * c), math.rad(6), math.rad(-8)),
		RightHip = CFrame.Angles(math.rad(-52 - 14 * c), math.rad(-6), math.rad(8)),
		LeftKnee = CFrame.Angles(math.rad(62 + 18 * c), 0, 0),
		RightKnee = CFrame.Angles(math.rad(62 + 18 * c), 0, 0),
		LeftAnkle = CFrame.Angles(math.rad(-12), 0, 0),
		RightAnkle = CFrame.Angles(math.rad(-12), 0, 0),
	}
end

local function r6Crouch(charge: number): { [string]: CFrame }
	local c = clamp01(charge)
	return {
		RootJoint = CFrame.Angles(math.rad(-34 - 18 * c), 0, 0),
		Neck = CFrame.Angles(math.rad(24 + 10 * c), 0, 0),
		["Left Shoulder"] = CFrame.Angles(math.rad(50 + 16 * c), 0, math.rad(-24)),
		["Right Shoulder"] = CFrame.Angles(math.rad(50 + 16 * c), 0, math.rad(24)),
		["Left Hip"] = CFrame.Angles(math.rad(-48 - 12 * c), 0, math.rad(-8)),
		["Right Hip"] = CFrame.Angles(math.rad(-48 - 12 * c), 0, math.rad(8)),
	}
end

local function r15Tumble(t: number): { [string]: CFrame }
	local s = math.sin(t * 7.2)
	local c = math.cos(t * 5.4)
	return {
		Root = CFrame.Angles(math.rad(-18) + s * 0.55, c * 0.35, s * 0.7),
		Waist = CFrame.Angles(c * 0.25, 0, s * 0.2),
		Neck = CFrame.Angles(math.rad(16) + s * 0.35, 0, 0),
		LeftShoulder = CFrame.Angles(s * 0.9, 0, math.rad(-46) + c * 0.45),
		RightShoulder = CFrame.Angles(-s * 0.9, 0, math.rad(46) - c * 0.45),
		LeftElbow = CFrame.Angles(math.rad(-30) + c * 0.4, 0, 0),
		RightElbow = CFrame.Angles(math.rad(-20) - c * 0.4, 0, 0),
		LeftHip = CFrame.Angles(math.rad(28) + c * 0.35, 0, math.rad(-14)),
		RightHip = CFrame.Angles(math.rad(8) - c * 0.35, 0, math.rad(14)),
		LeftKnee = CFrame.Angles(math.rad(-42) + s * 0.3, 0, 0),
		RightKnee = CFrame.Angles(math.rad(-22) - s * 0.3, 0, 0),
	}
end

local function r6Tumble(t: number): { [string]: CFrame }
	local s = math.sin(t * 7.2)
	local c = math.cos(t * 5.4)
	return {
		RootJoint = CFrame.Angles(math.rad(-16) + s * 0.6, c * 0.3, s * 0.75),
		Neck = CFrame.Angles(math.rad(18) + s * 0.3, 0, 0),
		["Left Shoulder"] = CFrame.Angles(s * 0.8, 0, math.rad(-36) + c * 0.4),
		["Right Shoulder"] = CFrame.Angles(-s * 0.8, 0, math.rad(36) - c * 0.4),
		["Left Hip"] = CFrame.Angles(math.rad(24) + c * 0.4, 0, math.rad(-10)),
		["Right Hip"] = CFrame.Angles(math.rad(6) - c * 0.4, 0, math.rad(10)),
	}
end

local function poseFor(motors: MotorMap, state: PoseState, now: number): ({ [string]: CFrame }, number)
	local r15 = motors.Root ~= nil or motors.Waist ~= nil
	if state.mode == "catapult" then
		local pose = if r15 then r15Crouch(state.charge) else r6Crouch(state.charge)
		return pose, 10
	elseif state.mode == "melt" then
		local pose = if r15 then r15Tumble(now) else r6Tumble(now)
		return pose, 18
	end
	local sway = math.sin(now * 1.7) * 0.045
	local pose = if r15
		then r15Flight(state.roll, sway, state.flap, state.pitchInput)
		else r6Flight(state.roll, sway, state.flap, state.pitchInput)
	return pose, 14
end

local function wingTransform(
	side: number,
	mode: string,
	flap: number,
	pitchInput: number,
	roll: number,
	pitch: number,
	now: number
): CFrame
	if mode == "catapult" then
		return CFrame.Angles(0.2, side * 0.25, side * 0.7)
	elseif mode == "melt" then
		return CFrame.Angles(math.sin(now * 11) * 0.45, side * 0.2, side * 1.15)
	elseif mode == "fly" then
		local flex = math.clamp(pitch, -1.1, 0.7) * 0.42
		local flapRate = 2.6 + flap * 8
		local beat = math.sin(now * flapRate) * (0.1 + flap * 0.95)
		local lift = pitchInput * 0.14 + flap * 0.55
		return CFrame.Angles(
			-0.04 + beat + lift * 0.4 + flex * 0.25,
			side * (0.12 + beat * 0.35),
			side * (0.28 + beat * 0.45 - roll * 0.22)
		)
	end
	-- Folded on the ground: swept back and tucked, with a slow breath.
	local breathe = math.sin(now * 1.15 + side) * 0.03
	return CFrame.Angles(0.62 + breathe, side * 0.95, side * 1.12)
end

local function featherTransform(
	index: number,
	side: number,
	mode: string,
	flap: number,
	pitch: number,
	now: number
): CFrame
	if mode == "melt" then
		return CFrame.Angles(math.sin(now * 9 + index) * 0.35, 0, side * 0.15)
	elseif mode == "fly" then
		local amp = 0.07 + flap * 0.5
		local wave = math.sin(now * (2.6 + flap * 6) - index * 0.45) * amp
		local flex = math.clamp(pitch, -0.8, 0.6) * 0.08
		return CFrame.Angles(wave + flex, 0, side * wave * 0.4)
	end
	return CFrame.Angles(0.12, side * 0.18, side * 0.22)
end

local function collectWings(character: Model): { WingMotors }
	local list: { WingMotors } = {}
	for _, child in character:GetChildren() do
		if not (child:IsA("Model") and string.sub(child.Name, -4) == "Wing") then
			continue
		end
		local sideAttr = child:GetAttribute("Side")
		local entry: WingMotors = {
			side = if typeof(sideAttr) == "number" then sideAttr else 1,
			hinge = nil,
			feathers = {},
		}
		for _, desc in child:GetDescendants() do
			if desc:IsA("Motor6D") and desc.Name == "WingHinge" then
				entry.hinge = desc
			elseif desc:IsA("Motor6D") and string.sub(desc.Name, 1, 7) == "Feather" then
				table.insert(entry.feathers, desc)
			end
		end
		table.insert(list, entry)
	end
	return list
end

local function watchCharacter(character: Model)
	if hooked[character] then
		return
	end
	hooked[character] = true
	local function dirty()
		cacheDirty[character] = true
	end
	character.ChildAdded:Connect(dirty)
	character.ChildRemoved:Connect(dirty)
	-- Wing joints can replicate after their wing Model; rescan when one arrives so the fold/flap pose applies.
	character.DescendantAdded:Connect(function(desc)
		if desc:IsA("Motor6D") then
			dirty()
		end
	end)
end

local function motorsFor(character: Model): MotorMap
	watchCharacter(character)
	if not cacheDirty[character] then
		local cached = bodyCache[character]
		if cached then
			return cached
		end
	end
	cacheDirty[character] = nil
	local map = bodyMotors(character)
	bodyCache[character] = map
	wingCache[character] = collectWings(character)
	return map
end

local function forgetCharacter(character: Model)
	bodyCache[character] = nil
	wingCache[character] = nil
	cacheDirty[character] = nil
	hooked[character] = nil
	wasPosing[character] = nil
	animateDisabled[character] = nil
end

local function animateWings(
	character: Model,
	mode: string,
	flap: number,
	pitchInput: number,
	roll: number,
	pitch: number,
	now: number,
	dt: number
)
	local cached = wingCache[character]
	if not cached then
		return
	end
	for _, wing in cached do
		local side = wing.side
		local hinge = wing.hinge
		if hinge then
			writeMotor(hinge, wingTransform(side, mode, flap, pitchInput, roll, pitch, now), 12, dt)
		end
		for index, motor in wing.feathers do
			writeMotor(motor, featherTransform(index, side, mode, flap, pitch, now), 12, dt)
		end
	end
end

local function readRoot(character: Model): (number, number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return 0, 0
	end
	local pitch = math.asin(math.clamp(root.CFrame.LookVector.Y, -1, 1))
	local roll = math.asin(math.clamp(root.CFrame.RightVector.Y, -1, 1))
	return pitch, roll
end

local function resolve(player: Player, character: Model): PoseState
	if player == localPlayer and localState then
		return localState
	end
	if player == localPlayer and releasedLocal then
		if player:GetAttribute("InRun") ~= true and player:GetAttribute("InCatapult") ~= true then
			releasedLocal = false
		else
			return {
				mode = "idle",
				charge = 0,
				pitch = 0,
				roll = 0,
				pitchInput = 0,
				yawInput = 0,
				flap = 0,
				heat = 0,
			}
		end
	end
	if player:GetAttribute("InCatapult") == true then
		local charge = player:GetAttribute("CatapultCharge")
		return {
			mode = "catapult",
			charge = if typeof(charge) == "number" then charge else 0,
			pitch = 0,
			roll = 0,
			pitchInput = 0,
			yawInput = 0,
			flap = 0,
			heat = 0,
		}
	end
	if player:GetAttribute("InRun") == true then
		local pitch, roll = readRoot(character)
		local melted = character:GetAttribute("WingsMelted") == true
		return {
			mode = if melted then "melt" else "fly",
			charge = 0,
			pitch = pitch,
			roll = roll,
			pitchInput = 0,
			yawInput = 0,
			flap = 0,
			heat = 0,
		}
	end
	return {
		mode = "idle",
		charge = 0,
		pitch = 0,
		roll = 0,
		pitchInput = 0,
		yawInput = 0,
		flap = 0,
		heat = 0,
	}
end

local function stepCharacter(player: Player, dt: number, now: number)
	local character = player.Character
	if not character then
		return
	end
	local state = resolve(player, character)
	local motors = motorsFor(character)
	animateWings(character, state.mode, state.flap, state.pitchInput, state.roll, state.pitch, now, dt)
	if state.mode == "idle" then
		if wasPosing[character] then
			clearPose(motors)
			restoreAnimate(character)
			wasPosing[character] = nil
		end
		return
	end
	suppressAnimate(character)
	if character == localPlayer.Character then
		stopTracks(character)
	end
	local targets, rate = poseFor(motors, state, now)
	applyPose(motors, targets, rate, dt)
	wasPosing[character] = true
end

function PoseController.setLocal(state: PoseState)
	releasedLocal = false
	localState = state
end

function PoseController.clearLocal(onlyMode: string?)
	if onlyMode ~= nil and (localState == nil or localState.mode ~= onlyMode) then
		return
	end
	localState = nil
	releasedLocal = true
end

function PoseController.start()
	local function watchPlayer(player: Player)
		player.CharacterRemoving:Connect(function(character)
			forgetCharacter(character)
			if player == localPlayer then
				localState = nil
				releasedLocal = false
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	RunService:BindToRenderStep("ICARUSPose", Enum.RenderPriority.Last.Value, function(dt)
		local now = os.clock()
		local stale: { Motor6D } = {}
		for motor in shown do
			if motor.Parent == nil then
				table.insert(stale, motor)
			end
		end
		for _, motor in stale do
			shown[motor] = nil
		end
		for _, player in Players:GetPlayers() do
			stepCharacter(player, dt, now)
		end
	end)
end

return PoseController
