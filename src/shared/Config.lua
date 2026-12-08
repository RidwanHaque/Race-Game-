--[[
	Central tunables. One file, one source of truth for balance.
	Shared with the client, so nothing sensitive belongs here.
]]

local Config = {}

Config.Race = {
	laps = 3,
}

-- Slice A seats one player per car; the second seat exists but stays empty
-- until role assignment lands in Slice C.
Config.Teams = {
	teamSize = 2, -- driver + gunner
	maxTeams = 4, -- 8 players on the grid
}

Config.Vehicle = {
	maxSpeed = 105, -- studs/second forward
	reverseSpeed = 30,
	acceleration = 70, -- how fast speed climbs toward target
	coastDeceleration = 30, -- when the throttle is released
	brakeDeceleration = 110, -- throttle held backwards while moving forward

	turnRate = 1.7, -- radians/second at full lock
	minSpeedFactor = 0.4, -- fraction of turn rate available near standstill
	speedFactorCeiling = 1,

	hoverHeight = 4, -- chassis centre above the road
	hoverStiffness = 9, -- proportional gain, studs/s per stud of error
	hoverMaxCorrection = 60, -- clamp so a bad raycast never launches the car
	hoverRayLength = 30,
}

Config.Track = {
	radius = 150,
	segments = 24,
	width = 28,
	thickness = 2,
	wallHeight = 3,
	wallThickness = 1,
	gateHeight = 14,
}

return Config
