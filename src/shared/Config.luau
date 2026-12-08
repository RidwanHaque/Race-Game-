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

	-- Hover chassis. Studs and seconds.
	Car = {
		MaxSpeed = 75,
		ReverseSpeed = 28,
		TurnRate = 1.7,
		HoverHeight = 3.2,
		-- How long a control input stays live after the packet that carried it.
		-- Stops a lost release packet from leaving the throttle stuck on.
		InputDecaySeconds = 0.3,
	},
}

export type Config = typeof(Config)

return Config
