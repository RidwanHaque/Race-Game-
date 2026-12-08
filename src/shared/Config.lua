--[[
	Central tunables. One file, one source of truth for balance.
	Shared with the client, so nothing sensitive belongs here.
]]

local Config = {}

Config.Race = {
	laps = 3,
	restartDelay = 6, -- seconds on the FINISH screen before the next race
}

Config.Vehicle = {
	maxSpeed = 105, -- studs/second forward
	reverseSpeed = 30,
	acceleration = 70, -- how fast speed climbs toward target
	coastDeceleration = 30, -- when the throttle is released
	brakeDeceleration = 110, -- throttle held backwards while moving forward

	turnRate = 1.7, -- radians/second at full lock
	minSpeedFactor = 0.4, -- fraction of turn rate available near standstill

	hoverHeight = 4, -- chassis centre above the road
	-- Proportional only, deliberately. The vertical velocity is *commanded*
	-- through LinearVelocity, so the body already moves exactly as asked and a
	-- derivative term only feeds the previous command back in, which oscillates.
	hoverStiffness = 9, -- studs/s per stud of error
	hoverMaxCorrection = 60, -- clamp so a bad raycast never launches the car
	hoverRayLength = 30,

	fallAcceleration = 140, -- with nothing underneath, the car drops
	outOfBoundsY = -40, -- below this the car is put back on the circuit
}

Config.Track = {
	radius = 150,
	segments = 24,
	width = 28,
	thickness = 2,

	-- Measured from the road surface, not the segment centre: the chassis
	-- hovers with its underside at hoverHeight - 1/2 chassis height, so the
	-- barrier has to clear that or the car drives straight over it.
	wallHeight = 6,
	wallThickness = 1,

	gateHeight = 14,
	-- Gates are 6 deep because at max speed the car covers 1.75 studs a frame;
	-- a thin gate can be missed entirely between two physics steps.
	gateThickness = 6,
}

return Config
