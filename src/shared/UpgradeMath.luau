--!strict
-- Pure upgrade curves. Server and client both require this so prices and flight
-- numbers cannot drift.

local Config = require(script.Parent.Config)

local UpgradeMath = {}

export type UpgradeId = "LaunchPower" | "Lift" | "GlideEfficiency" | "HeatResistance"

export type UpgradeLevels = {
	LaunchPower: number,
	Lift: number,
	GlideEfficiency: number,
	HeatResistance: number,
}

export type FlightParams = {
	drag: number,
	sinkDivisor: number,
	climbMultiplier: number,
	maxSpeed: number,
}

export type WingTierDef = {
	Id: number,
	Name: string,
	Blurb: string,
	Cost: number,
	SpeedMultiplier: number,
	MaxSpeedBonus: number,
	DragMultiplier: number,
	LiftBonus: number,
	HeatBonus: number,
}

export type HeatParams = {
	startAltitude: number,
	maxHeat: number,
	riseScale: number,
}

export type FlapTuning = {
	cooldown: number,
	lift: number,
	pitch: number,
	speedCost: number,
}

local function levelOf(levels: UpgradeLevels, id: UpgradeId): number
	local value = levels[id]
	if type(value) ~= "number" then
		return 0
	end
	return math.max(0, value)
end

function UpgradeMath.cost(id: UpgradeId, currentLevel: number): number?
	local def = Config.Upgrades[id]
	if currentLevel >= def.MaxLevel then
		return nil
	end
	return math.floor(def.BaseCost * (def.CostGrowth ^ currentLevel) + 0.5)
end

function UpgradeMath.slingPower(elapsed: number): number
	local period = Config.Catapult.OscillateSeconds
	if type(period) ~= "number" or period <= 0 then
		return 1
	end
	local phase = (elapsed % period) / period
	return 0.5 - 0.5 * math.cos(phase * math.pi * 2)
end

function UpgradeMath.clampWing(tier: number): number
	if type(tier) ~= "number" or tier ~= tier then
		return 0
	end
	return math.clamp(math.floor(tier), 0, Config.MaxWingTier)
end

function UpgradeMath.wingDef(tier: number): WingTierDef
	local id = UpgradeMath.clampWing(tier)
	for _, def in Config.WingTiers do
		if def.Id == id then
			return def
		end
	end
	return Config.WingTiers[1]
end

function UpgradeMath.clampColor(index: number): number
	local last = #Config.WingColors - 1
	if type(index) ~= "number" or index ~= index then
		return 0
	end
	return math.clamp(math.floor(index), 0, math.max(0, last))
end

function UpgradeMath.wingColor(index: number): Color3
	local id = UpgradeMath.clampColor(index)
	for _, entry in Config.WingColors do
		if entry.Id == id then
			return entry.Color
		end
	end
	return Config.WingColors[1].Color
end

function UpgradeMath.wingSummary(tier: number): string
	local def = UpgradeMath.wingDef(tier)
	local top = math.floor(Config.Flight.MaxSpeed + def.MaxSpeedBonus + 0.5)
	return string.format(
		"Speed ×%.2f · top %d · drag ×%.2f · +%d lift · +%d heat",
		def.SpeedMultiplier,
		top,
		def.DragMultiplier,
		def.LiftBonus,
		def.HeatBonus
	)
end

function UpgradeMath.flightParams(levels: UpgradeLevels, wingTier: number?): FlightParams
	local bonus = UpgradeMath.wingDef(if typeof(wingTier) == "number" then wingTier else 0)
	local lift = levelOf(levels, "Lift") + bonus.LiftBonus
	local glide = levelOf(levels, "GlideEfficiency")
	local drag = math.max(
		Config.Flight.MinDrag,
		Config.Flight.BaseDrag * (Config.Flight.DragKeptPerGlideLevel ^ glide) * bonus.DragMultiplier
	)
	return {
		drag = drag,
		sinkDivisor = 1 + Config.Flight.SinkDivisorPerLift * lift,
		climbMultiplier = 1 + Config.Flight.ClimbMultiplierPerLift * lift,
		maxSpeed = Config.Flight.MaxSpeed + bonus.MaxSpeedBonus,
	}
end

function UpgradeMath.heatParams(levels: UpgradeLevels, wingTier: number?): HeatParams
	local bonus = UpgradeMath.wingDef(if typeof(wingTier) == "number" then wingTier else 0)
	local level = levelOf(levels, "HeatResistance") + bonus.HeatBonus
	local def = Config.Upgrades.HeatResistance
	return {
		startAltitude = Config.Heat.StartAltitude + def.AltitudePerLevel * level,
		maxHeat = Config.Heat.MaxHeat + def.MaxHeatPerLevel * level,
		riseScale = 1 / (1 + def.RiseReduction * level),
	}
end

-- A wingbeat adds climb and spends a little speed. It never adds forward speed,
-- so coin distance stays the flight path the server already validates.
function UpgradeMath.flapTuning(levels: UpgradeLevels, wingTier: number?): FlapTuning
	local bonus = UpgradeMath.wingDef(if typeof(wingTier) == "number" then wingTier else 0)
	local lift = levelOf(levels, "Lift") + bonus.LiftBonus
	local glide = levelOf(levels, "GlideEfficiency")
	local skill = (lift + glide) * 0.5
	return {
		cooldown = math.max(0.58, Config.Flight.FlapCooldown - Config.Flight.FlapCooldownPerLevel * skill),
		lift = Config.Flight.FlapLift + Config.Flight.FlapLiftPerLevel * lift,
		pitch = math.rad(Config.Flight.FlapPitchDegrees + Config.Flight.FlapPitchPerLevel * lift),
		speedCost = math.max(
			3,
			Config.Flight.FlapSpeedCost * (1 - glide * Config.Flight.FlapSpeedCostRelief)
		),
	}
end

-- Heat change per second. Positive heats, negative cools.
function UpgradeMath.heatRate(heat: HeatParams, altitude: number): number
	if altitude > heat.startAltitude then
		local alpha = math.clamp((altitude - heat.startAltitude) / Config.Heat.BandHeight, 0, 1)
		local fraction = Config.Heat.MinRiseFraction + (1 - Config.Heat.MinRiseFraction) * alpha
		return Config.Heat.RisePerSecond * heat.riseScale * fraction
	end
	local depth = math.clamp((heat.startAltitude - altitude) / Config.Heat.CoolDepth, 0, 1)
	local fraction = Config.Heat.MinCoolFraction + (1 - Config.Heat.MinCoolFraction) * depth
	return -Config.Heat.CoolPerSecond * fraction
end

function UpgradeMath.launchSpeed(levels: UpgradeLevels, charge: number, wingTier: number?): number
	local bonus = UpgradeMath.wingDef(if typeof(wingTier) == "number" then wingTier else 0)
	local level = levelOf(levels, "LaunchPower")
	local full = Config.Catapult.BaseSpeed + Config.Catapult.SpeedPerLevel * level
	local shaped = Config.Catapult.MinSpeedFraction
		+ (1 - Config.Catapult.MinSpeedFraction) * math.clamp(charge, 0, 1)
	return full * shaped * bonus.SpeedMultiplier
end

function UpgradeMath.launchPitch(charge: number): number
	local degrees = Config.Catapult.BasePitchDegrees
		+ Config.Catapult.ExtraPitchDegrees * math.clamp(charge, 0, 1)
	return math.rad(degrees)
end

function UpgradeMath.blankLevels(): UpgradeLevels
	return {
		LaunchPower = 0,
		Lift = 0,
		GlideEfficiency = 0,
		HeatResistance = 0,
	}
end

function UpgradeMath.describe(id: UpgradeId, currentLevel: number): string
	local levels = UpgradeMath.blankLevels()
	levels[id] = currentLevel
	local nextLevels = UpgradeMath.blankLevels()
	nextLevels[id] = math.min(currentLevel + 1, Config.Upgrades[id].MaxLevel)

	if id == "LaunchPower" then
		local now = Config.Catapult.BaseSpeed + Config.Catapult.SpeedPerLevel * currentLevel
		local nxt = Config.Catapult.BaseSpeed + Config.Catapult.SpeedPerLevel * nextLevels.LaunchPower
		return string.format("Full-charge speed %d → %d", math.floor(now + 0.5), math.floor(nxt + 0.5))
	elseif id == "Lift" then
		local now = UpgradeMath.flightParams(levels).sinkDivisor
		local nxt = UpgradeMath.flightParams(nextLevels).sinkDivisor
		return string.format("Descent sink ×%.2f → ×%.2f", 1 / now, 1 / nxt)
	elseif id == "GlideEfficiency" then
		local now = UpgradeMath.flightParams(levels).drag
		local nxt = UpgradeMath.flightParams(nextLevels).drag
		return string.format("Drag %.5f → %.5f", now, nxt)
	else
		local now = UpgradeMath.heatParams(levels).startAltitude
		local nxt = UpgradeMath.heatParams(nextLevels).startAltitude
		return string.format("Heat begins at %d m → %d m", math.floor(now + 0.5), math.floor(nxt + 0.5))
	end
end

return UpgradeMath
