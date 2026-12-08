--!strict
-- The child's bedroom, built from parts at toy scale.
--
-- One stud is one centimetre, the car is a 15 stud (15 cm) toy, and the player's
-- avatar is a 6 stud figurine. Everything else is real furniture: a 2 metre bed,
-- a 1.3 metre teddy, a 3 metre room. That mismatch is the whole point of the map —
-- the track is a toy racetrack snaking between giant toys.
--
-- Generated at run time so the room is source code. Parts are anchored, massless
-- and CanCollide=false: the car is kinematic and the world is scenery, so nothing
-- in here may shove the car around.

local Lighting = game:GetService("Lighting")

local RoomBuilder = {}

local PALETTE = {
	floor = Color3.fromRGB(196, 158, 110),
	floorDark = Color3.fromRGB(170, 133, 90),
	wall = Color3.fromRGB(214, 232, 226),
	wallTrim = Color3.fromRGB(248, 246, 240),
	rug = Color3.fromRGB(232, 106, 96),
	rugInner = Color3.fromRGB(248, 196, 88),
	wood = Color3.fromRGB(150, 106, 68),
	woodDark = Color3.fromRGB(112, 78, 50),
	sheet = Color3.fromRGB(250, 250, 250),
	blanket = Color3.fromRGB(64, 176, 168),
	pillow = Color3.fromRGB(252, 240, 210),
	felt = Color3.fromRGB(176, 120, 76),
	feltDark = Color3.fromRGB(120, 80, 50),
	plastic = Color3.fromRGB(70, 150, 210),
	plasticWarm = Color3.fromRGB(240, 130, 70),
	leaf = Color3.fromRGB(92, 170, 96),
	metal = Color3.fromRGB(180, 186, 190),
}

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = material or Enum.Material.SmoothPlastic
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Same as block, but solid: the floor, the walls and the lobby stage are the only
-- things that physically stop a walking character, so a stray collision can never
-- fight the kinematic car.
local function solid(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = block(parent, name, size, position, color, material)
	part.CanCollide = true
	return part
end

local function sphere(
	parent: Instance,
	name: string,
	diameter: number,
	position: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(diameter, diameter, diameter)
	part.Position = position
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function cylinder(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Color = color
	part.Parent = parent
	return part
end

-- Room ----------------------------------------------------------------------

local function buildShell(parent: Instance, config: any): Part
	local floorWidth = config.FloorWidth
	local floorDepth = config.FloorDepth
	local wallHeight = config.WallHeight
	local wallThickness = config.WallThickness

	local floor = solid(
		parent,
		"Floor",
		Vector3.new(floorWidth, 4, floorDepth),
		Vector3.new(0, -2, 0),
		PALETTE.floor,
		Enum.Material.WoodPlanks
	)
	floor.CanQuery = true

	local halfWidth = floorWidth * 0.5
	local halfDepth = floorDepth * 0.5

	-- Skirting, then the wallpaper above it.
	for _, side in { -1, 1 } do
		block(
			parent,
			`SkirtingZ{side}`,
			Vector3.new(floorWidth, 10, wallThickness),
			Vector3.new(0, 5, side * (halfDepth + wallThickness * 0.5)),
			PALETTE.wallTrim
		)
		block(
			parent,
			`SkirtingX{side}`,
			Vector3.new(wallThickness, 10, floorDepth),
			Vector3.new(side * (halfWidth + wallThickness * 0.5), 5, 0),
			PALETTE.wallTrim
		)
		solid(
			parent,
			`WallZ{side}`,
			Vector3.new(floorWidth + wallThickness * 2, wallHeight, wallThickness),
			Vector3.new(0, wallHeight * 0.5, side * (halfDepth + wallThickness * 0.5)),
			PALETTE.wall
		)
		solid(
			parent,
			`WallX{side}`,
			Vector3.new(wallThickness, wallHeight, floorDepth),
			Vector3.new(side * (halfWidth + wallThickness * 0.5), wallHeight * 0.5, 0),
			PALETTE.wall
		)
	end

	-- A window on the back wall, with a cartoon sky behind it.
	local window = block(
		parent,
		"Window",
		Vector3.new(150, 110, 2),
		Vector3.new(70, 150, -halfDepth),
		Color3.fromRGB(150, 214, 250),
		Enum.Material.Glass
	)
	window.Transparency = 0.25
	block(
		parent,
		"WindowFrameH",
		Vector3.new(158, 6, 6),
		Vector3.new(70, 150, -halfDepth + 2),
		PALETTE.wallTrim
	)
	block(
		parent,
		"WindowFrameV",
		Vector3.new(6, 116, 6),
		Vector3.new(70, 150, -halfDepth + 2),
		PALETTE.wallTrim
	)
	block(
		parent,
		"Windowsill",
		Vector3.new(162, 5, 16),
		Vector3.new(70, 93, -halfDepth + 8),
		PALETTE.wallTrim
	)

	-- Ceiling. Without a lid the room reads as a diorama; with one the light
	-- falls the way it does in a bedroom and the walls have a top edge.
	block(
		parent,
		"Ceiling",
		Vector3.new(floorWidth + wallThickness * 2, 4, floorDepth + wallThickness * 2),
		Vector3.new(0, wallHeight + 2, 0),
		PALETTE.wallTrim
	)

	-- The door is the one human-sized thing in the room: at toy scale it is a
	-- five-storey slab, which sells the size of everything else better than any
	-- number of extra toys.
	local doorX = config.DoorwaySide * 150
	local doorZ = halfDepth - 2
	block(
		parent,
		"Door",
		Vector3.new(94, 142, 4),
		Vector3.new(doorX, 71, doorZ),
		Color3.fromRGB(205, 158, 108),
		Enum.Material.Wood
	)
	block(
		parent,
		"DoorPanel",
		Vector3.new(64, 88, 1),
		Vector3.new(doorX, 84, doorZ - 2.5),
		Color3.fromRGB(184, 136, 90),
		Enum.Material.Wood
	)
	for _, side in { -1, 1 } do
		block(
			parent,
			`DoorJamb{side}`,
			Vector3.new(8, 150, 8),
			Vector3.new(doorX + side * 51, 75, doorZ - 2),
			PALETTE.wallTrim
		)
	end
	block(
		parent,
		"DoorHead",
		Vector3.new(110, 8, 8),
		Vector3.new(doorX, 150, doorZ - 2),
		PALETTE.wallTrim
	)
	sphere(parent, "DoorHandle", 7, Vector3.new(doorX + 32, 74, doorZ - 5), PALETTE.metal)

	-- Curtains either side of the window, and the rail they hang from.
	for _, side in { -1, 1 } do
		block(
			parent,
			`Curtain{side}`,
			Vector3.new(30, 132, 10),
			Vector3.new(70 + side * 84, 150, -halfDepth + 10),
			Color3.fromRGB(240, 168, 150)
		)
	end
	block(
		parent,
		"CurtainRail",
		Vector3.new(210, 4, 4),
		Vector3.new(70, 218, -halfDepth + 10),
		PALETTE.wallTrim
	)

	-- Two posters on the right wall, high enough to clear the desk.
	for index, poster in
		{
			{ z = -70, color = Color3.fromRGB(250, 196, 92) },
			{ z = 40, color = Color3.fromRGB(126, 196, 226) },
		}
	do
		block(
			parent,
			`Poster{index}`,
			Vector3.new(2, 96, 72),
			Vector3.new(halfWidth - 1, 180, poster.z),
			poster.color
		)
		block(
			parent,
			`PosterFrame{index}`,
			Vector3.new(1, 104, 80),
			Vector3.new(halfWidth - 0.4, 180, poster.z),
			PALETTE.wallTrim
		)
	end

	-- Stripes of wallpaper, cheap and very readable from a toy's eye line.
	for index = -6, 6 do
		block(
			parent,
			`Stripe_{index}`,
			Vector3.new(10, wallHeight - 20, 1),
			Vector3.new(index * 36, wallHeight * 0.5, -halfDepth + 0.6),
			Color3.fromRGB(202, 222, 216)
		)
	end

	return floor
end

-- Furniture -----------------------------------------------------------------

local function buildBed(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Bed"

	local center = Vector3.new(-140, 0, -190)
	local frameHeight = 26
	block(
		model,
		"BedFrame",
		Vector3.new(206, frameHeight, 130),
		center + Vector3.new(0, frameHeight * 0.5, 0),
		PALETTE.wood,
		Enum.Material.Wood
	)
	block(model, "Legs", Vector3.new(196, 18, 120), center + Vector3.new(0, 9, 0), PALETTE.woodDark)
	block(
		model,
		"Mattress",
		Vector3.new(200, 26, 124),
		center + Vector3.new(0, frameHeight + 13, 0),
		PALETTE.sheet
	)
	-- Blanket covers the foot half of the bed.
	block(
		model,
		"Blanket",
		Vector3.new(206, 8, 80),
		center + Vector3.new(0, frameHeight + 30, 22),
		PALETTE.blanket,
		Enum.Material.Fabric
	)
	block(
		model,
		"BlanketTrim",
		Vector3.new(206, 4, 8),
		center + Vector3.new(0, frameHeight + 35, 60),
		Color3.fromRGB(248, 216, 120)
	)
	for _, x in { -52, 52 } do
		local pillow = block(
			model,
			"Pillow",
			Vector3.new(86, 20, 52),
			center + Vector3.new(x, frameHeight + 36, -42),
			PALETTE.pillow,
			Enum.Material.Fabric
		)
		pillow.Orientation = Vector3.new(-8, x > 0 and -6 or 6, 0)
	end
	block(
		model,
		"Headboard",
		Vector3.new(210, 94, 12),
		center + Vector3.new(0, 47, -58),
		PALETTE.wood,
		Enum.Material.Wood
	)
	model.Parent = parent
end

local function buildDesk(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Desk"
	local center = Vector3.new(170, 0, 180)

	block(
		model,
		"DeskTop",
		Vector3.new(180, 8, 86),
		center + Vector3.new(0, 92, 0),
		PALETTE.wood,
		Enum.Material.Wood
	)
	for _, x in { -76, 76 } do
		for _, z in { -34, 34 } do
			block(
				model,
				"DeskLeg",
				Vector3.new(10, 92, 10),
				center + Vector3.new(x, 46, z),
				PALETTE.woodDark
			)
		end
	end
	-- A lamp that reads as a lamp from above.
	block(
		model,
		"LampBase",
		Vector3.new(34, 6, 34),
		center + Vector3.new(-52, 99, -18),
		PALETTE.metal
	)
	cylinder(
		model,
		"LampStem",
		Vector3.new(30, 5, 5),
		CFrame.new(center + Vector3.new(-52, 118, -18)) * CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.metal
	)
	local shade = Instance.new("Part")
	shade.Name = "LampShade"
	shade.Shape = Enum.PartType.Ball
	shade.Size = Vector3.new(44, 30, 44)
	shade.Position = center + Vector3.new(-52, 138, -18)
	shade.Color = Color3.fromRGB(252, 232, 176)
	shade.Material = Enum.Material.SmoothPlastic
	shade.Anchored = true
	shade.CanCollide = false
	shade.CanTouch = false
	shade.CanQuery = false
	shade.Parent = model

	-- A monitor standing on the desk, its screen facing the room.
	block(
		model,
		"MonitorStand",
		Vector3.new(12, 30, 12),
		center + Vector3.new(0, 111, 20),
		PALETTE.metal
	)
	local monitor = block(
		model,
		"Monitor",
		Vector3.new(66, 54, 6),
		center + Vector3.new(0, 130, 20),
		Color3.fromRGB(28, 30, 38)
	)
	local screen = Instance.new("SurfaceGui")
	screen.Name = "Screen"
	screen.Face = Enum.NormalId.Front
	screen.CanvasSize = Vector2.new(320, 260)
	screen.Parent = monitor
	local glow = Instance.new("Frame")
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundColor3 = Color3.fromRGB(70, 190, 210)
	glow.BorderSizePixel = 0
	glow.Parent = screen
	for row = 1, 4 do
		local line = Instance.new("Frame")
		line.Size = UDim2.fromScale(0.7, 0.1)
		line.Position = UDim2.fromScale(0.15, 0.14 * row)
		line.BackgroundColor3 = Color3.fromRGB(240, 252, 255)
		line.BorderSizePixel = 0
		line.Parent = glow
	end
	model.Parent = parent
end

local function buildBookshelf(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Bookshelf"
	local center = Vector3.new(190, 0, -200)

	block(model, "SideL", Vector3.new(10, 190, 84), center + Vector3.new(-62, 95, 0), PALETTE.wood)
	block(model, "SideR", Vector3.new(10, 190, 84), center + Vector3.new(62, 95, 0), PALETTE.wood)
	block(
		model,
		"Back",
		Vector3.new(134, 190, 6),
		center + Vector3.new(0, 95, 40),
		PALETTE.woodDark
	)
	for index, height in { 6, 70, 134 } do
		block(
			model,
			`Shelf{index}`,
			Vector3.new(134, 8, 84),
			center + Vector3.new(0, height, 0),
			PALETTE.wood
		)
	end
	local bookColors =
		{ PALETTE.plasticWarm, PALETTE.blanket, PALETTE.rug, PALETTE.plastic, PALETTE.leaf }
	for shelf = 1, 2 do
		for index = 1, 6 do
			local height = 30 + (index % 3) * 8
			block(
				model,
				`Book{shelf}_{index}`,
				Vector3.new(14, height, 50),
				center
					+ Vector3.new(
						-46 + (index - 1) * 18,
						(shelf == 1 and 10 or 74) + height * 0.5,
						0
					),
				bookColors[(index + shelf) % #bookColors + 1]
			)
		end
	end
	model.Parent = parent
end

local function buildRug(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Rug"
	local outer = cylinder(
		model,
		"RugOuter",
		Vector3.new(3, 150, 150),
		CFrame.new(0, 1.2, 10) * CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.rug
	)
	outer.Material = Enum.Material.Fabric
	local inner = cylinder(
		model,
		"RugInner",
		Vector3.new(2, 108, 108),
		CFrame.new(0, 2.2, 10) * CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.rugInner
	)
	inner.Material = Enum.Material.Fabric
	model.Parent = parent
end

local function buildTeddy(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Teddy"
	local base = Vector3.new(-140, 60, -195)

	sphere(model, "Body", 96, base + Vector3.new(0, 52, 0), PALETTE.felt)
	sphere(model, "Head", 74, base + Vector3.new(0, 118, 0), PALETTE.felt)
	sphere(model, "Muzzle", 34, base + Vector3.new(0, 108, 30), Color3.fromRGB(214, 178, 140))
	sphere(model, "Nose", 12, base + Vector3.new(0, 110, 46), PALETTE.feltDark)
	for _, x in { -26, 26 } do
		sphere(model, "Ear", 28, base + Vector3.new(x, 142, 0), PALETTE.felt)
		sphere(model, "Eye", 9, base + Vector3.new(x * 0.7, 126, 30), Color3.fromRGB(40, 32, 28))
		sphere(model, "Arm", 40, base + Vector3.new(x * 1.9, 60, 6), PALETTE.felt)
		sphere(model, "Foot", 42, base + Vector3.new(x * 1.1, 16, 22), PALETTE.feltDark)
	end
	model.Parent = parent
end

local function buildToyChest(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "ToyChest"
	local center = Vector3.new(-170, 0, 200)
	block(
		model,
		"Chest",
		Vector3.new(120, 74, 86),
		center + Vector3.new(0, 37, 0),
		PALETTE.plasticWarm,
		Enum.Material.Wood
	)
	block(model, "Lid", Vector3.new(126, 12, 92), center + Vector3.new(0, 80, 0), PALETTE.plastic)
	block(model, "Latch", Vector3.new(16, 18, 6), center + Vector3.new(0, 66, 46), PALETTE.metal)
	model.Parent = parent
end

-- Loose toys: blocks, marbles, a toy car the player's car could park inside.
local function buildScatteredToys(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Toys"
	local colors = {
		PALETTE.plastic,
		PALETTE.plasticWarm,
		PALETTE.blanket,
		PALETTE.leaf,
		PALETTE.rugInner,
	}
	type Seed = { position: Vector3, size: number }
	local seeds: { Seed } = {
		{ position = Vector3.new(-60, 0, 40), size = 34 },
		{ position = Vector3.new(-20, 0, 62), size = 26 },
		{ position = Vector3.new(64, 0, 30), size = 30 },
		{ position = Vector3.new(96, 0, -30), size = 22 },
		{ position = Vector3.new(-96, 0, -40), size = 28 },
		{ position = Vector3.new(40, 0, -60), size = 34 },
		{ position = Vector3.new(-150, 0, 10), size = 24 },
		{ position = Vector3.new(150, 0, 20), size = 30 },
	}
	for index, seed in seeds do
		local position = seed.position
		local size = seed.size
		local cube = block(
			model,
			`Block{index}`,
			Vector3.new(size, size, size),
			position + Vector3.new(0, size * 0.5, 0),
			colors[index % #colors + 1]
		)
		cube.Orientation = Vector3.new(0, index * 23, 0)
	end

	-- A giant toy car, four times the size of the racers.
	local car = Instance.new("Model")
	car.Name = "GiantToyCar"
	local origin = Vector3.new(0, 0, 10)
	block(
		car,
		"Body",
		Vector3.new(96, 26, 170),
		origin + Vector3.new(0, 26, 0),
		Color3.fromRGB(226, 74, 74)
	)
	block(
		car,
		"Cabin",
		Vector3.new(78, 30, 74),
		origin + Vector3.new(0, 54, -10),
		Color3.fromRGB(250, 240, 220)
	)
	for _, x in { -54, 54 } do
		for _, z in { 52, -52 } do
			local wheel = Instance.new("Part")
			wheel.Shape = Enum.PartType.Cylinder
			wheel.Size = Vector3.new(10, 34, 34)
			wheel.CFrame = CFrame.new(origin + Vector3.new(x, 18, z))
				* CFrame.Angles(0, 0, math.rad(90))
			wheel.Color = Color3.fromRGB(40, 40, 44)
			wheel.Anchored = true
			wheel.CanCollide = false
			wheel.CanTouch = false
			wheel.CanQuery = false
			wheel.Parent = car
		end
	end
	car:PivotTo(CFrame.new(origin) * CFrame.Angles(0, math.rad(90), 0))
	car.Parent = model

	sphere(model, "Marble", 26, Vector3.new(30, 13, 70), Color3.fromRGB(120, 200, 250))
	sphere(model, "Marble2", 20, Vector3.new(-40, 10, 55), Color3.fromRGB(250, 160, 90))

	-- A stack of books the ramp climbs onto.
	local stack = { Vector3.new(96, 0, -62), Vector3.new(150, 0, -40), Vector3.new(-154, 0, 62) }
	for index, position in stack do
		local height = 12 + index * 4
		block(
			model,
			`BookStack{index}`,
			Vector3.new(120, height, 88),
			position + Vector3.new(0, height * 0.5, 0),
			colors[(index + 2) % #colors + 1]
		)
	end

	model.Parent = parent
end

-- Lobby ---------------------------------------------------------------------

local function buildLobby(parent: Instance, config: any): Vector3
	local model = Instance.new("Model")
	model.Name = "Lobby"
	local spawnPosition = config.SpawnOffset

	solid(
		model,
		"LobbyDeck",
		Vector3.new(104, 6, 72),
		spawnPosition + Vector3.new(0, -3, 0),
		PALETTE.wood,
		Enum.Material.WoodPlanks
	)
	solid(
		model,
		"DeckTrim",
		Vector3.new(112, 4, 80),
		spawnPosition + Vector3.new(0, -7, 0),
		PALETTE.rugInner
	)
	block(
		model,
		"BackWall",
		Vector3.new(104, 62, 6),
		spawnPosition + Vector3.new(0, 30, 34),
		PALETTE.blanket
	)

	local board = block(
		model,
		"PlayBoard",
		Vector3.new(88, 40, 4),
		spawnPosition + Vector3.new(0, 37, 30),
		Color3.fromRGB(20, 26, 34)
	)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "BoardGui"
	surface.Face = Enum.NormalId.Back
	surface.CanvasSize = Vector2.new(600, 260)
	surface.AlwaysOnTop = false
	surface.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(250, 226, 120)
	label.Text = "BEDROOM\nGRAND PRIX"
	label.Parent = surface

	for _, x in { -44, 44 } do
		block(
			model,
			"Post",
			Vector3.new(6, 58, 6),
			spawnPosition + Vector3.new(x, 0, 30),
			PALETTE.metal
		)
	end

	model.Parent = parent
	return spawnPosition + Vector3.new(0, 4, 10)
end

-- Lighting ------------------------------------------------------------------

function RoomBuilder.applyLighting(map: any)
	Lighting.Ambient = map.ambient:Lerp(Color3.new(1, 1, 1), 0.18)
	Lighting.OutdoorAmbient = map.ambient:Lerp(Color3.new(1, 1, 1), 0.35)
	Lighting.ClockTime = map.clock
	Lighting.Brightness = if map.id == "Bedtime" then 0.5 else 1.1
	Lighting.FogEnd = map.fog
	Lighting.FogStart = map.fog * 0.4
	Lighting.FogColor = map.sky
	Lighting.EnvironmentDiffuseScale = 0.4
	-- Long hard shadows from one strong sun read as black holes at this scale.
	Lighting.ShadowSoftness = 0.7
	Lighting.EnvironmentSpecularScale = 0.3

	local existing = Lighting:FindFirstChild("RoomLight")
	if existing then
		existing:Destroy()
	end
	-- A soft fill so the room reads at night without a ceiling.
	local light = Instance.new("PointLight")
	light.Name = "RoomLight"
	light.Brightness = if map.id == "Bedtime" then 1.2 else 0.45
	light.Range = 340
	light.Shadows = false
	light.Color = if map.id == "Bedtime"
		then Color3.fromRGB(150, 170, 255)
		else Color3.fromRGB(255, 240, 214)
	light.Parent = Lighting
end

-- Entry point ---------------------------------------------------------------

export type Room = { model: Model, lobbySpawn: CFrame }

function RoomBuilder.build(parent: Instance, config: any): Room
	local model = Instance.new("Model")
	model.Name = "Bedroom"

	buildShell(model, config.Bedroom)
	buildBed(model)
	buildDesk(model)
	buildBookshelf(model)
	buildRug(model)
	buildTeddy(model)
	buildToyChest(model)
	buildScatteredToys(model)
	local spawn = buildLobby(model, config.Lobby)

	model.Parent = parent
	return {
		model = model,
		lobbySpawn = CFrame.lookAt(spawn, spawn + Vector3.new(0, 0, -1)),
	}
end

return RoomBuilder
