--!strict
-- Builds the world: the bedroom, then whichever circuit variant the lobby
-- selected, then the item rows along it.
--
-- All geometry is generated here from TrackBuilder/RoomBuilder, so changing the
-- track means changing numbers in source, not dragging parts around Studio. The
-- room is built once; a map vote rebuilds only the circuit and the lighting,
-- which takes a fraction of a second.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local TrackBuilder = require(script.Parent.TrackBuilder)
local RoomBuilder = require(script.Parent.RoomBuilder)

local WORLD_FOLDER = "World"
local ITEM_TAG = "RaceItem"

-- Circuit -------------------------------------------------------------------

-- The shape, in metres of toy track. Simulated first (see the repo history):
-- it closes exactly at the start point, spans x -230..230 and z -120..130, and
-- the loop peaks at y 56, so it sits inside a 520 stud room with room to spare.
local function designCircuit(): TrackBuilder.Tracker
	local pen = TrackBuilder.newTracker(Vector3.new(-170, 8, 130), math.pi / 2)

	-- Start straight, with a ramp up onto the "books" and back down.
	pen:straight(40)
	pen:ramp(80, 24)
	pen:straight(60)
	pen:ramp(80, -24)
	pen:straight(80)

	-- Two of the four corners are banked hard: 27 degrees of lean is enough to
	-- feel steep through the chase camera and to make a missed line slide you up
	-- the wall, while a 90 degree corner of this radius is the sharpest the
	-- rectangle can take without the circuit closing short.
	pen:bankedTurn(60, 90, 27)

	-- Right straight: the loop.
	pen:straight(40)
	pen:loopTrack(24)
	pen:straight(40)
	pen:straight(50)

	pen:bankedTurn(60, 90, 10)

	-- Back straight: a long hill over the rug.
	pen:straight(60)
	pen:hill(140, 34)
	pen:straight(60)
	pen:straight(80)

	pen:bankedTurn(60, 90, 24)

	pen:straight(130)
	pen:bankedTurn(60, 90, 10)

	return pen
end

-- Map variants. Each one transforms the same design, so a vote changes the
-- racing line rather than just the wallpaper.
-- The circuit is designed at full size; the room only leaves a 352 x 208 ring
-- once the bed, desk and shelves have their space, so the whole thing is scaled
-- uniformly (circles stay circles, so the loop still works).
local FOOTPRINT_SCALE = 0.8

local function transformNodes(nodes: { TrackBuilder.Node }, variant: number): { TrackBuilder.Node }
	local transformed = {}
	local mirrorX = variant == 2 or variant == 3
	local swapAxes = variant == 3
	for _, node in nodes do
		local position = node.position * FOOTPRINT_SCALE
		if swapAxes then
			position = Vector3.new(position.Z, position.Y, -position.X)
		elseif mirrorX then
			position = Vector3.new(-position.X, position.Y, position.Z)
		end
		local up = node.up
		if swapAxes then
			up = Vector3.new(up.Z, up.Y, -up.X)
		elseif mirrorX then
			up = Vector3.new(-up.X, up.Y, up.Z)
		end
		table.insert(transformed, { position = position, up = up, distance = node.distance })
	end
	return transformed
end

-- Items ---------------------------------------------------------------------

local function layItems(parent: Instance, nodes: { TrackBuilder.Node }, width: number): number
	local folder = Instance.new("Folder")
	folder.Name = "Items"
	folder.Parent = parent

	local count = 0
	local nextRow = Config.Track.ItemRowSpacing * 0.5
	for index = 1, #nodes - 1 do
		local a = nodes[index]
		while a.distance >= nextRow do
			nextRow += Config.Track.ItemRowSpacing
			local b = nodes[index + 1]
			local forward = (b.position - a.position)
			if forward.Magnitude > 0.01 then
				forward = forward.Unit
				local up = (a.up + b.up).Unit
				up = (up - forward * up:Dot(forward)).Unit
				local right = forward:Cross(up).Unit
				for slot = 1, Config.Track.ItemsPerRow do
					local offset = (slot - (Config.Track.ItemsPerRow + 1) / 2)
						* (width / (Config.Track.ItemsPerRow + 1))
					local crate = Instance.new("Part")
					crate.Name = `Item_{count + 1}`
					crate.Size = Vector3.new(6, 6, 6)
					crate.CFrame =
						CFrame.fromMatrix(a.position + right * offset + up * 5, right, up)
					crate.Anchored = true
					crate.CanCollide = false
					crate.CanQuery = false
					crate.CanTouch = true
					crate.Material = Enum.Material.Neon
					crate.Color = Color3.fromRGB(255, 214, 92)
					crate.Transparency = 0.15
					crate:SetAttribute(
						"ItemKind",
						slot % 3 == 0 and "Shield" or (slot % 2 == 0 and "Boost" or "Bolt")
					)
					crate.Parent = folder
					game:GetService("CollectionService"):AddTag(crate, ITEM_TAG)
					count += 1
				end
			end
		end
	end
	return count
end

-- Startup -------------------------------------------------------------------

local world = Instance.new("Folder")
world.Name = WORLD_FOLDER

local previous = Workspace:FindFirstChild(WORLD_FOLDER)
if previous then
	previous:Destroy()
end
world.Parent = Workspace

local room = RoomBuilder.build(world, Config)
RoomBuilder.applyLighting(Config.Maps[1])

local function clearCircuit()
	local existing = world:FindFirstChild("Circuit")
	if existing then
		existing:Destroy()
	end
end

local currentMap = 1

local function buildCircuit(mapIndex: number)
	currentMap = math.clamp(mapIndex, 1, #Config.Maps)
	local map = Config.Maps[currentMap]
	clearCircuit()

	local pen = designCircuit()
	local nodes = transformNodes(pen.nodes, currentMap)
	local built = TrackBuilder.build(world, nodes, {
		width = Config.Track.Width,
		thickness = Config.Track.Thickness,
		railHeight = Config.Track.RailHeight,
		railWidth = Config.Track.RailWidth,
	})

	local items = layItems(built.model, nodes, Config.Track.Width)
	RoomBuilder.applyLighting(map)

	-- The car rides the surface, so the start line is the road height plus a little
	-- clearance; CarService snaps it down to the surface on the first step anyway.
	-- Placement belongs to CarService: it owns the heading as well as the CFrame.
	local start = built.startCFrame + Vector3.new(0, 3, 0)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local reset = remotes and remotes:FindFirstChild("CarReset")
	if reset and reset:IsA("BindableEvent") then
		reset:Fire(start)
	else
		local car = Workspace:FindFirstChild("Cars")
		local model = car and car:FindFirstChild("HexTechCar")
		if model and model:IsA("Model") then
			model:PivotTo(start)
		end
	end

	local startLine = Instance.new("Part")
	startLine.Name = "StartLine"
	startLine.Size = Vector3.new(Config.Track.Width, 0.4, 4)
	-- lineCFrame is on the road at gate 1, where the lap is counted.
	startLine.CFrame = built.lineCFrame * CFrame.new(0, 0.25, 0)
	startLine.Anchored = true
	startLine.CanCollide = false
	startLine.CanQuery = false
	startLine.CanTouch = false
	-- Painted, not a light: neon at this size clipped to a white bar that read as
	-- a floating sheet from the chase camera.
	startLine.Material = Enum.Material.SmoothPlastic
	startLine.Color = Color3.fromRGB(252, 248, 226)
	startLine.Parent = built.model

	-- The race service puts the car here at the start of every race.
	ReplicatedStorage:SetAttribute("StartCFrame", start)
	ReplicatedStorage:SetAttribute("MapIndex", currentMap)
	ReplicatedStorage:SetAttribute("MapId", map.id)
	ReplicatedStorage:SetAttribute("MapName", map.name)
	ReplicatedStorage:SetAttribute("ItemCount", items)
	ReplicatedStorage:SetAttribute("TrackReady", true)
end

buildCircuit(1)

-- A vote changes MapIndex; rebuild the circuit against the new variant.
ReplicatedStorage:GetAttributeChangedSignal("MapIndex"):Connect(function()
	local value = ReplicatedStorage:GetAttribute("MapIndex")
	if typeof(value) == "number" and value ~= currentMap then
		buildCircuit(value)
	end
end)

-- Keep the room's lobby spawn reachable even if a character spawns before the
-- lobby UI runs.
local spawnLocation = Workspace:FindFirstChildOfClass("SpawnLocation")
if spawnLocation then
	spawnLocation.CFrame = CFrame.lookAt(
		room.lobbySpawn.Position + Vector3.new(0, 1.5, 0),
		room.lobbySpawn.Position + Vector3.new(0, 1.5, -1)
	)
	spawnLocation.Anchored = true
	spawnLocation.Transparency = 1
	spawnLocation.Size = Vector3.new(24, 1, 24)
	spawnLocation.CanCollide = false
end
