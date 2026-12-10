--!strict
-- Builds the world: the bedroom, then whichever circuit variant the lobby
-- selected, then the item rows along it.
--
-- The room and the track are designed together. The circuit's numbers are chosen
-- against the furniture it passes: it starts under the desk, climbs an open book,
-- goes through a shoe box, corners past a wall of dominoes and hills over the rug.
-- TrackProps builds those toys from the path itself, so a change here moves them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local TrackBuilder = require(script.Parent.TrackBuilder)
local TrackProps = require(script.Parent.TrackProps)
local RoomBuilder = require(script.Parent.RoomBuilder)

local WORLD_FOLDER = "World"
local ITEM_TAG = "RaceItem"

-- Circuit -------------------------------------------------------------------

-- The shape, as a path. Tuned against the room with a headless simulation before
-- it was written here: four 90 degree corners, so it closes exactly; straights
-- sized so it spans x -126..140 and z -116..200 inside a 520 stud room.
local function designCircuit(): (TrackBuilder.Tracker, TrackProps.Features)
	local pen = TrackBuilder.newTracker(Vector3.new(140, 8, 150), math.pi)
	local features: TrackProps.Features = {}

	-- Front straight, under the desk, then up the open book and down its far side.
	pen:straight(34)
	local bookFrom = pen.distance
	pen:ramp(70, 42)
	pen:straight(24)
	pen:ramp(70, -42)
	features.book = { from = bookFrom, to = pen.distance }
	pen:straight(200 - 34 - 70 - 24 - 70)

	-- Sharp banked corner past a wall of dominoes.
	local dominoFrom = pen.distance
	pen:bankedTurn(66, 90, 24)
	features.dominoes = { from = dominoFrom, to = pen.distance, outward = 1 }
	pen:straight(26)

	-- The shoe box, then the loop out of it.
	local tunnelFrom = pen.distance
	pen:straight(34)
	features.tunnel = { from = tunnelFrom, to = pen.distance }
	pen:straight(10)
	pen:loopTrack(44)
	pen:straight(150 - 26 - 34 - 10)

	-- Back straight: a long hill over the rug, propped up on books.
	pen:bankedTurn(50, 90, 10)
	pen:straight(30)
	local hillFrom = pen.distance
	pen:hill(130, 48)
	features.support = { from = hillFrom, to = pen.distance }
	pen:straight(200 - 30 - 130)

	pen:bankedTurn(66, 90, 22)
	pen:straight(150)
	pen:bankedTurn(50, 90, 22)

	return pen, features
end

-- Map variants. Each one transforms the same design, so a vote changes the
-- racing line rather than just the wallpaper. The design is already room-sized,
-- so nothing is scaled here: a uniform scale would move the track off the props
-- it was fitted to.
local function transformNodes(nodes: { TrackBuilder.Node }, variant: number): { TrackBuilder.Node }
	local transformed = {}
	local mirrorX = variant == 2 or variant == 3
	local swapAxes = variant == 3
	for _, node in nodes do
		local position = node.position
		local up = node.up
		if swapAxes then
			position = Vector3.new(position.Z, position.Y, -position.X)
			up = Vector3.new(up.Z, up.Y, -up.X)
		elseif mirrorX then
			position = Vector3.new(-position.X, position.Y, position.Z)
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
					-- Small enough to drive past, and cut in at an angle so a row reads as
					-- pickups rather than as a glowing wall across the track.
					crate.Size = Vector3.new(4.2, 4.2, 4.2)
					crate.CFrame = CFrame.fromMatrix(
						a.position + right * offset + up * 4.5,
						right,
						up
					) * CFrame.Angles(0, 0, math.rad(45))
					crate.Anchored = true
					crate.CanCollide = false
					crate.CanQuery = false
					crate.CanTouch = true
					crate.Material = Enum.Material.Neon
					crate.Color = Color3.fromRGB(255, 214, 92)
					crate.Transparency = 0.3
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

	local pen, features = designCircuit()
	local nodes = transformNodes(pen.nodes, currentMap)
	local built = TrackBuilder.build(world, nodes, {
		width = Config.Track.Width,
		thickness = Config.Track.Thickness,
		barrierHeight = Config.Track.BarrierHeight,
		barrierWidth = Config.Track.BarrierWidth,
	})

	TrackProps.build(built.model, nodes, features, {
		width = Config.Track.Width,
		barrierWidth = Config.Track.BarrierWidth,
		thickness = Config.Track.Thickness,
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
	-- Painted, not a light: neon at this size clipped to a white bar that read as a
	-- floating sheet from the chase camera.
	startLine.Material = Enum.Material.SmoothPlastic
	startLine.Color = Color3.fromRGB(252, 248, 226)
	startLine.Parent = built.model

	-- Numbers a playtest can assert against, so "the track is wider and walled" is
	-- a measurement and not a claim.
	ReplicatedStorage:SetAttribute("TrackSegments", built.segments)
	ReplicatedStorage:SetAttribute("TrackBarriers", built.barriers)
	ReplicatedStorage:SetAttribute("TrackCheckpoints", built.checkpoints)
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
