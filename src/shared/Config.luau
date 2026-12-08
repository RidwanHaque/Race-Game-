--!strict
-- Race tunables. Nothing else in src/ hard-codes these numbers.
-- Balance changes happen here, not in service code.

local Config = {
	-- Race shape
	Laps = 3,
	MinPlayers = 1,
	CountdownSeconds = 3,
	RestartDelaySeconds = 8,

	-- Validation
	CheckpointCooldownSeconds = 1.5,
	RankRefreshSeconds = 0.5,

	-- Placeholder world: spawns a ring of gates so lap logic is testable before
	-- the real track exists. Turn off once a tagged track is in Workspace.
	DebugTrack = true,
	DebugGateCount = 4,
	DebugGateRadius = 40,

	-- Hover car. Studs, seconds, studs/second and studs/second^2.
	Car = {
		MaxSpeed = 75,
		ReverseSpeed = 28,
		Acceleration = 55,
		CoastDeceleration = 45,
		BrakeDeceleration = 130,
		TurnRate = 1.7,
		-- Steering fades out at a crawl so the car does not pivot on the spot.
		TurnSpeedFloor = 0.35,
		HoverHeight = 3.2,
		-- Driver sits front-left, where a driver sits in a left-hand-drive car. Local
		-- -Z is the nose and local -X is the driver's left. Sunk low because
		-- Model:ScaleTo is a no-op on this rig, so the avatar cannot be shrunk.
		DriverSeatX = -2,
		DriverSeatY = 0.2,
		DriverSeatZ = -2.4,
		-- How long a control input stays live after the packet that carried it.
		-- Stops a lost release packet from leaving the throttle stuck on.
		InputDecaySeconds = 0.3,
	},
}

export type Config = typeof(Config)

return Config
