--!strict
-- Tunable numbers for ICARUS. Distances are in studs and shown to the player as meters
-- (1 stud = 1 displayed meter). Flight uses its own gravity so a catapult throw can
-- actually climb; walking still uses Workspace.Gravity.

local Config = {}

Config.Names = {
	WorldFolder = "ICARUS",
	ShopBoard = "ShopBoard",
	ShopPrompt = "ShopPrompt",
	WingPrompt = "WingPrompt",
	CatapultPrompt = "CatapultPrompt",
	Pouch = "Pouch",
	Spawn = "LaunchSpawn",
	Debris = "Debris",
	BestBoard = "BestBoard",
	ControlsBoard = "ControlsBoard",
	Hazards = "Hazards",
	Launcher = "SkyLauncher",
}

Config.Economy = {
	CoinsPerMeter = 1,
	-- Shorter than this pays nothing, but still ends the run so the summary can show.
	MinDistance = 8,
}

Config.World = {
	SeaLevel = 4,
	MarkerSpacing = 100,
	MarkerMaxDistance = 10000,
	OceanMinX = -500,
	OceanMaxX = 12000,
	OceanHalfWidth = 1600,
	LaunchDeckY = 40,
	-- Marble gates along the course. The 100 m buoys stay; these are the fly-through marks.
	ArchSpacing = 500,
}

Config.Flight = {
	-- Studs/s^2 inside the glide integrator. Workspace gravity stays at the Roblox default
	-- for walking and for the post-melt fall.
	Gravity = 58,
	BaseDrag = 0.0022,
	-- Each Glide Efficiency level multiplies drag by this. Lower drag = longer flights.
	DragKeptPerGlideLevel = 0.93,
	MinDrag = 0.00035,
	-- While descending, vertical speed is divided by (1 + this * liftLevel).
	SinkDivisorPerLift = 0.055,
	-- While climbing, vertical speed is multiplied by (1 + this * liftLevel).
	ClimbMultiplierPerLift = 0.035,
	MaxPitch = math.rad(38),
	MinPitch = math.rad(-78),
	-- Fast enough that a dive or a pull-up is a decision, not a slow drift.
	PitchRate = math.rad(128),
	YawRate = math.rad(158),
	MaxSpeed = 520,
	-- As airspeed falls, the nose eases toward a shallow glide and a little sink
	-- appears. This is a fade, not a stall: no speed lock, no extra gravity hit,
	-- and the stick still pitches through it. Zero effect at SettleSpeed and above.
	SettleSpeed = 48,
	SettlePitch = math.rad(-8),
	SettleRate = 1.4,
	SettleMush = 12,
	TerminalFallSpeed = 90,
	MousePitch = 0.0034,
	MouseYaw = 0.0028,
	TouchPitch = 0.0058,
	TouchYaw = 0.005,
	MaxPointerStep = math.rad(48),
	-- Added to the flight-path pitch when posing the rig. About -84° lays the
	-- spine along the trajectory instead of standing upright on it.
	GlideBodyPitch = math.rad(-84),
	BankMax = math.rad(54),
	BankResponse = 8,
	-- Extra yaw while banked, so a carve tightens instead of only sliding.
	BankTurnBonus = 0.24,
	-- Immediate sideways slide while A/D is held, on top of the turn and bank.
	StrafeSpeed = 48,
	-- Q/E (or the touch dodge buttons) shove you sideways. Decays quickly.
	DodgeSpeed = 96,
	DodgeCooldown = 0.62,
	DodgeDecay = 3.6,
	-- Wingbeat. Vertical only, so it cannot inflate forward distance.
	-- Cooldown and strength scale with Lift / Glide in UpgradeMath.flapTuning.
	FlapCooldown = 1.05,
	FlapCooldownPerLevel = 0.012,
	FlapLift = 24,
	FlapLiftPerLevel = 0.65,
	FlapPitchDegrees = 7,
	FlapPitchPerLevel = 0.12,
	FlapSpeedCost = 11,
	FlapSpeedCostRelief = 0.018,
}

-- Sky-bolts from the islands. They shove the glide; they do not end the run.
-- Early distances are slower and easier to read. Farther vents hit harder.
Config.Hazards = {
	HitRadius = 8.5,
	InvulnSeconds = 1.45,
	KnockUp = 16,
	KnockSide = 28,
	KnockBack = 14,
	Shake = 1.7,
	MaxAlive = 12,
	-- Arm while the vent is still in front (ArmAhead) and for a short stretch after you pass it.
	ArmAhead = 520,
	ArmBehind = 180,
	BoltLifetime = 4.2,
	BoltCeiling = 230,
	Zones = {
		{
			maxDistance = 1500,
			interval = 5.6,
			telegraph = 1.2,
			speed = 60,
			speedLoss = 18,
			heat = 4,
		},
		{
			maxDistance = 4500,
			interval = 3.6,
			telegraph = 0.92,
			speed = 82,
			speedLoss = 28,
			heat = 7,
		},
		{
			maxDistance = 10000,
			interval = 2.55,
			telegraph = 0.7,
			speed = 102,
			speedLoss = 36,
			heat = 11,
		},
	},
}

Config.Heat = {
	-- Altitudes are studs above sea level. Heat starts once you climb into this band.
	StartAltitude = 68,
	BandHeight = 110,
	RisePerSecond = 34,
	MinRiseFraction = 0.28,
	CoolPerSecond = 40,
	CoolDepth = 40,
	MinCoolFraction = 0.6,
	MaxHeat = 100,
}

Config.Catapult = {
	BaseSpeed = 100,
	SpeedPerLevel = 6.2,
	-- A partial charge still has some punch; holding the full time reaches 1.0.
	MinSpeedFraction = 0.42,
	MinCharge = 0.18,
	ChargeSeconds = 1.15,
	-- While the bands are drawn, launch power rises and falls. Release on the peak.
	OscillateSeconds = 1.4,
	MaxPullStuds = 9,
	BasePitchDegrees = 26,
	ExtraPitchDegrees = 8,
	-- Drop a stuck pull if the client stops reporting that the button is held.
	HoldTimeout = 0.75,
}

Config.Upgrades = {
	LaunchPower = {
		Id = "LaunchPower",
		DisplayName = "Launch Power",
		Blurb = "A harder throw. More speed, and a higher arc if you hold the pull.",
		MaxLevel = 30,
		BaseCost = 25,
		CostGrowth = 1.45,
	},
	Lift = {
		Id = "Lift",
		DisplayName = "Lift",
		Blurb = "Climb harder, sink slower, and a stronger wingbeat. Easier to reach the sun — and the heat.",
		MaxLevel = 30,
		BaseCost = 30,
		CostGrowth = 1.47,
	},
	GlideEfficiency = {
		Id = "GlideEfficiency",
		DisplayName = "Glide Efficiency",
		Blurb = "Smoother feathers. You keep your speed instead of bleeding it to the air.",
		MaxLevel = 30,
		BaseCost = 40,
		CostGrowth = 1.48,
	},
	HeatResistance = {
		Id = "HeatResistance",
		DisplayName = "Heat Resistance",
		Blurb = "Thicker wax. The dangerous air starts higher, and the melt takes longer.",
		MaxLevel = 30,
		BaseCost = 35,
		CostGrowth = 1.46,
		AltitudePerLevel = 8,
		MaxHeatPerLevel = 6,
		RiseReduction = 0.045,
	},
}

Config.UpgradeOrder = { "LaunchPower", "Lift", "GlideEfficiency", "HeatResistance" }

-- Bought with flight coins, then worn. Each pair is a jump in speed, glide, lift, and heat.
-- Starter is free. The next pair is meant to fall out of one good glide or two short ones.
Config.MaxWingTier = 5

-- Blender wing meshes. False forces the old block wings. A failed bake does the same.
Config.Wings = {
	UseBlenderMeshes = true,
}

-- Dyes mix into the tier's feathers. Saved with the profile.
Config.WingColors = {
	{ Id = 0, Name = "Cream", Color = Color3.fromRGB(246, 236, 214) },
	{ Id = 1, Name = "Aegean", Color = Color3.fromRGB(92, 196, 206) },
	{ Id = 2, Name = "Ember", Color = Color3.fromRGB(255, 138, 62) },
	{ Id = 3, Name = "Gold", Color = Color3.fromRGB(232, 186, 78) },
	{ Id = 4, Name = "Olive", Color = Color3.fromRGB(122, 158, 78) },
	{ Id = 5, Name = "Wine", Color = Color3.fromRGB(176, 72, 86) },
}
Config.WingTiers = {
	{
		Id = 0,
		Name = "Wax & Reed",
		Blurb = "The first pair. Enough to leave the cliff.",
		Cost = 0,
		SpeedMultiplier = 1,
		MaxSpeedBonus = 0,
		DragMultiplier = 1,
		LiftBonus = 0,
		HeatBonus = 0,
	},
	{
		Id = 1,
		Name = "Bronze-Frame",
		Blurb = "A harder spar. You keep speed and climb farther down the coast.",
		Cost = 180,
		SpeedMultiplier = 1.16,
		MaxSpeedBonus = 60,
		DragMultiplier = 0.84,
		LiftBonus = 3,
		HeatBonus = 3,
	},
	{
		Id = 2,
		Name = "Aegean Gull",
		Blurb = "Longer feathers. The glide stretches and the heat waits.",
		Cost = 720,
		SpeedMultiplier = 1.34,
		MaxSpeedBonus = 130,
		DragMultiplier = 0.7,
		LiftBonus = 6,
		HeatBonus = 6,
	},
	{
		Id = 3,
		Name = "Phoenix Feather",
		Blurb = "Ember-tipped. Faster cruise, and the wax survives a higher sun.",
		Cost = 2600,
		SpeedMultiplier = 1.55,
		MaxSpeedBonus = 210,
		DragMultiplier = 0.58,
		LiftBonus = 10,
		HeatBonus = 10,
	},
	{
		Id = 4,
		Name = "Sunforged Gold",
		Blurb = "A wide gold span. The far basalt is a glide, not a gamble.",
		Cost = 9000,
		SpeedMultiplier = 1.8,
		MaxSpeedBonus = 300,
		DragMultiplier = 0.46,
		LiftBonus = 14,
		HeatBonus = 15,
	},
	{
		Id = 5,
		Name = "Solar Sovereign",
		Blurb = "The last wings. Fastest cruise, longest glide, highest heat.",
		Cost = 28000,
		SpeedMultiplier = 2.1,
		MaxSpeedBonus = 400,
		DragMultiplier = 0.36,
		LiftBonus = 18,
		HeatBonus = 20,
	},
}

Config.Run = {
	MaxSeconds = 90,
	MinAirTime = 1.05,
	-- Forward progress below this, once you've stopped, is a failed launch (no coins).
	FailDistance = 14,
	-- Results stay up, then the pilot is sent back to the lobby.
	SummarySeconds = 7,
}

Config.AntiCheat = {
	-- Max forward studs/s the server will credit. Above the fastest wing tier's top speed.
	MaxStepSpeed = 1200,
	Slack = 40,
}

Config.Data = {
	StoreName = "ICARUS_PlayerData_v1",
	Retries = 4,
	AutosaveSeconds = 90,
}

return Config
