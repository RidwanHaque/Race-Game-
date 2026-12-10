--!strict
-- Race tunables. Nothing else in src/ hard-codes these numbers.
-- Balance changes happen here, not in service code.

local Config = {
	-- Race shape
	Laps = 3,
	MinPlayers = 1,
	CountdownSeconds = 3,
	RestartDelaySeconds = 8,
	-- A race ends on the clock even if nobody finishes, so the lobby always
	-- gets the racers back instead of waiting on a stuck car forever.
	RaceSeconds = 240,

	-- Validation
	CheckpointCooldownSeconds = 1.5,
	RankRefreshSeconds = 0.5,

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
		-- Gap between the underside of the hull and whatever it is riding over.
		-- The hull's own half-height is measured at run time, so this is the only
		-- number that decides whether the car looks like it is floating.
		HoverClearance = 0.12,
		-- How fast the car's up vector follows the surface it is riding. Fast enough
		-- for a loop, slow enough not to snap on a seam.
		SurfaceFollow = 10,
		-- Shorter than this and the car is airborne; it keeps its line and drops.
		GroundReach = 26,
		-- Below this the car has left the room entirely; it goes back on the last
		-- checkpoint instead of falling forever.
		FallResetY = -80,
		-- Driver sits front-left, on the model's own cushion.
		-- Below the cushion's surface: in first person the eye line has to clear the
		-- bodywork and the windscreen frame.
		DriverSeatX = -1.05,
		DriverSeatY = -0.75,
		DriverSeatZ = -0.15,
		-- Full-size avatar in a toy-scale car: the seat is sunk rather than the car
		-- inflated.
		InputDecaySeconds = 0.3,
	},

	-- The bedroom is modelled at 1 stud = 1 cm, so a 4 m room is 400 studs across
	-- and the toy car reads as a 15 cm toy.
	Bedroom = {
		FloorWidth = 520,
		FloorDepth = 520,
		WallHeight = 260,
		WallThickness = 8,
		-- Where the room's contents sit, as fractions of the floor.
		DoorwaySide = -1,
	},

	Track = {
		-- Wide enough for four cars abreast: the car is 8.8 studs across, and a
		-- 30 stud road left no room to overtake without touching a wall.
		Width = 44,
		Thickness = 2.4,
		-- A wall down both sides of every segment. The car is moved by script, so
		-- these numbers are read twice: once to build the wall, and once by
		-- CarService to clamp the car inside it.
		BarrierHeight = 9,
		BarrierWidth = 2.6,
		-- How far the car's centre may sit from the track centreline. Less than
		-- Width/2 so the hull never clips through the wall it is pressed against.
		WallInset = 6,
		-- Item rows: one row every ItemRowSpacing studs of track, items across it.
		ItemRowSpacing = 120,
		ItemsPerRow = 5,
		ItemLifetime = 12,
	},

	Lobby = {
		-- The lounge sits on the desk, above the track, looking down at it.
		SpawnOffset = Vector3.new(0, 3, 190),
	},

	-- Map vote options. Each one re-lights the same room, so a vote is visible
	-- immediately without a second place.
	Maps = {
		{
			id = "Morning",
			name = "SATURDAY MORNING",
			blurb = "Sun through the window, toys everywhere.",
			ambient = Color3.fromRGB(120, 110, 120),
			clock = 10.5,
			sky = Color3.fromRGB(140, 190, 235),
			fog = 1200,
		},
		{
			id = "Rainy",
			name = "RAINY AFTERNOON",
			blurb = "Grey light, lamps on, track lit up.",
			ambient = Color3.fromRGB(84, 88, 104),
			clock = 16.5,
			sky = Color3.fromRGB(96, 106, 122),
			fog = 700,
		},
		{
			id = "Bedtime",
			name = "AFTER BEDTIME",
			blurb = "Fairy lights and a night light glow.",
			ambient = Color3.fromRGB(52, 48, 74),
			clock = 22.0,
			sky = Color3.fromRGB(28, 30, 52),
			fog = 520,
		},
	},

	-- Car select. The three presets retune the one car the place has.
	Cars = {
		{
			id = "HexTech",
			name = "HEXTECH",
			blurb = "Balanced. The benchmark.",
			maxSpeed = 1.0,
			acceleration = 1.0,
			grip = 1.0,
			turn = 1.0,
		},
		{
			id = "Bruiser",
			name = "BRUISER",
			blurb = "Heavy and quick off the line.",
			maxSpeed = 0.92,
			acceleration = 1.3,
			grip = 1.2,
			turn = 0.95,
		},
		{
			id = "Wisp",
			name = "WISP",
			blurb = "Fast and loose. Easy to slide.",
			maxSpeed = 1.12,
			acceleration = 0.9,
			grip = 0.78,
			turn = 1.15,
		},
	},
}

export type Config = typeof(Config)

return Config
