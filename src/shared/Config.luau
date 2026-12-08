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
		Acceleration = 60,
		CoastDeceleration = 45,
		BrakeDeceleration = 130,
		TurnRate = 2.7,
		-- Steering fades out at a crawl so the car does not pivot on the spot.
		TurnSpeedFloor = 0.45,
		-- Drift. The car keeps a velocity vector that is not forced onto its nose:
		-- sideways speed bleeds off at GripRate (1/s). Low grip = the tail steps out.
		-- Handbrake (Shift) drops it further and sharpens the lock.
		GripRate = 4.8,
		HandbrakeGripRate = 2.2,
		HandbrakeSteerBoost = 1.15,
		HoverHeight = 3.2,
		-- Driver sits front-left, where a driver sits in a left-hand-drive car. Local
		-- -Z is the nose and local -X is the driver's left. Sunk low because
		-- Model:ScaleTo is a no-op on this rig, so the avatar cannot be shrunk.
		DriverSeatX = -1.05,
		-- Below the cushion's surface: in first person the eye line has to clear the
		-- bodywork and the windscreen frame, which the avatar's shoulder height sat
		-- above.
		DriverSeatY = -0.75,
		DriverSeatZ = -0.15,
		-- How long a control input stays live after the packet that carried it.
		-- Stops a lost release packet from leaving the throttle stuck on.
		InputDecaySeconds = 0.3,
	},
}

export type Config = typeof(Config)

return Config
