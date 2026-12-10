--!strict
-- Track geometry for the bedroom circuit.
--
-- The circuit is described as a path: a pen that keeps a position, a forward
-- direction and an up vector, with moves that append nodes (straight, ramp, hill,
-- banked turn, loop). The ribbon builder then turns consecutive nodes into road
-- panels, which is what makes a vertical loop possible: the road follows the path
-- and each node carries the surface normal the car should ride on.
--
-- Everything is generated at run time, so the circuit is source code, not a pile
-- of Studio parts that nobody can diff.

local CollectionService = game:GetService("CollectionService")

local Track = {}

local BARRIER_TAG = "RaceBarrier"

export type Node = {
	position: Vector3,
	up: Vector3,
	-- Distance walked along the path up to this node; used to space item rows and
	-- to place scenery where a feature starts and ends.
	distance: number,
}

export type Tracker = {
	position: Vector3,
	forward: Vector3,
	yaw: number,
	nodes: { Node },
	distance: number,
	push: (self: Tracker, position: Vector3, up: Vector3) -> (),
	straight: (self: Tracker, length: number, steps: number?) -> (),
	ramp: (self: Tracker, length: number, rise: number, steps: number?) -> (),
	hill: (self: Tracker, length: number, rise: number, steps: number?) -> (),
	turn: (self: Tracker, radius: number, degrees: number, steps: number?) -> (),
	bankedTurn: (
		self: Tracker,
		radius: number,
		degrees: number,
		bankDegrees: number,
		steps: number?
	) -> (),
	loopTrack: (self: Tracker, radius: number, steps: number?) -> (),
}

local TrackerMethods: any = {}
TrackerMethods.__index = TrackerMethods

local function forwardFor(yaw: number): Vector3
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

function Track.newTracker(position: Vector3, yaw: number): Tracker
	local tracker = setmetatable({
		position = position,
		forward = forwardFor(yaw),
		yaw = yaw,
		nodes = { { position = position, up = Vector3.yAxis, distance = 0 } },
		distance = 0,
	}, TrackerMethods) :: any
	return tracker
end

function TrackerMethods.push(self: any, position: Vector3, up: Vector3)
	local previous = self.position
	self.distance += (position - previous).Magnitude
	table.insert(self.nodes, {
		position = position,
		up = up.Unit,
		distance = self.distance,
	})
	self.position = position
end

-- A flat run. Long runs are split so the ribbon stays smooth.
function TrackerMethods.straight(self: any, length: number, steps: number?)
	local count = steps or math.max(2, math.ceil(length / 16))
	for _ = 1, count do
		self:push(self.position + self.forward * (length / count), Vector3.yAxis)
	end
end

-- Up or down a constant slope. The car's own surface ray handles the rest.
function TrackerMethods.ramp(self: any, length: number, rise: number, steps: number?)
	local count = steps or math.max(2, math.ceil(length / 12))
	for _ = 1, count do
		self:push(
			self.position + self.forward * (length / count) + Vector3.new(0, rise / count, 0),
			Vector3.yAxis
		)
	end
end

-- A rounded hill: rises by `rise` and comes back down, staying on the same line.
function TrackerMethods.hill(self: any, length: number, rise: number, steps: number?)
	local count = steps or 10
	local startY = self.position.Y
	for index = 1, count do
		local t = index / count
		local y = startY + math.sin(t * math.pi) * rise
		local point = self.position + self.forward * (length / count)
		self:push(Vector3.new(point.X, y, point.Z), Vector3.yAxis)
	end
end

-- Flat turn. Positive degrees turn left (towards +left of travel).
function TrackerMethods.turn(self: any, radius: number, degrees: number, steps: number?)
	local count = steps or math.max(3, math.ceil(math.abs(degrees) / 9))
	local sign = if degrees >= 0 then 1 else -1
	local left = Vector3.new(self.forward.Z, 0, -self.forward.X)
	local center = self.position + left * (radius * sign)
	local sweep = math.rad(math.abs(degrees))
	for index = 1, count do
		local angle = sweep * (index / count)
		local yaw = self.yaw + sign * angle
		local forward = forwardFor(yaw)
		local radial = Vector3.new(-forward.Z, 0, forward.X) * (sign * radius)
		self:push(center + radial, Vector3.yAxis)
	end
	self.yaw += sign * sweep
	self.forward = forwardFor(self.yaw)
end

-- Banked turn: the road rolls into the corner by `bankDegrees`. This is what the
-- car's up vector follows, so a fast corner can be taken without the surface
-- being flat.
function TrackerMethods.bankedTurn(
	self: any,
	radius: number,
	degrees: number,
	bankDegrees: number,
	steps: number?
)
	local count = steps or math.max(3, math.ceil(math.abs(degrees) / 9))
	local sign = if degrees >= 0 then 1 else -1
	local left = Vector3.new(self.forward.Z, 0, -self.forward.X)
	local center = self.position + left * (radius * sign)
	local sweep = math.rad(math.abs(degrees))
	for index = 1, count do
		local angle = sweep * (index / count)
		local yaw = self.yaw + sign * angle
		local forward = forwardFor(yaw)
		local radial = Vector3.new(-forward.Z, 0, forward.X) * (sign * radius)
		local inward = -Vector3.new(-forward.Z, 0, forward.X) * sign
		local up = (Vector3.yAxis + inward * math.tan(math.rad(bankDegrees))).Unit
		self:push(center + radial, up)
	end
	self.yaw += sign * sweep
	self.forward = forwardFor(self.yaw)
end

-- A full vertical loop, entered at the current point and leaving along the same
-- line. The car rides the inside, so the surface normal points at the loop's
-- centre: at the top of the loop the car's up is world-down.
function TrackerMethods.loopTrack(self: any, radius: number, steps: number?)
	local count = steps or 22
	local entry = self.position
	local forward = self.forward
	local up = Vector3.yAxis
	local center = entry + up * radius
	for index = 1, count do
		local angle = (index / count) * math.pi * 2
		local position = center
			- up * (radius * math.cos(angle))
			+ forward * (radius * math.sin(angle))
		local normal = (center - position).Unit
		self:push(position, normal)
	end
	self.position = entry + forward * 0.001
	self.nodes[#self.nodes].position = entry + forward * 0.5
end

-- Geometry -------------------------------------------------------------------

local function part(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local created = Instance.new("Part")
	created.Name = name
	created.Size = size
	created.CFrame = cframe
	created.Anchored = true
	created.CanCollide = false
	created.CanTouch = false
	created.CanQuery = false
	created.Material = material
	created.Color = color
	created.TopSurface = Enum.SurfaceType.Smooth
	created.BottomSurface = Enum.SurfaceType.Smooth
	return created
end

-- Frames between two nodes, orthonormal even where the path bends.
local function segmentFrame(a: Node, b: Node): (CFrame, number)
	local midpoint = (a.position + b.position) * 0.5
	local forward = (b.position - a.position)
	local length = forward.Magnitude
	if length < 0.001 then
		return CFrame.new(midpoint), 0
	end
	local unitForward = forward.Unit
	local up = (a.up + b.up) * 0.5
	up = (up - unitForward * up:Dot(unitForward))
	if up.Magnitude < 0.001 then
		up = Vector3.yAxis
	end
	return CFrame.fromMatrix(midpoint, unitForward:Cross(up.Unit), up.Unit), length
end

export type Options = {
	width: number,
	thickness: number,
	-- Walls down both sides. The car is kinematic, so the geometry alone cannot
	-- stop it: CarService reads the same numbers and probes for these walls.
	barrierHeight: number,
	barrierWidth: number,
}

export type BuiltTrack = {
	model: Model,
	nodes: { Node },
	-- Where the car is placed: just behind the start/finish gate, nose down it.
	startCFrame: CFrame,
	-- The paint on the road at the start/finish gate, which is where the lap is
	-- counted: the line the player crosses at the start is the one that ends
	-- the lap.
	lineCFrame: CFrame,
	segments: number,
	barriers: number,
	checkpoints: number,
}

-- Build the road, barriers, checkpoints and start line for a path.
function Track.build(parent: Instance, nodes: { Node }, options: Options): BuiltTrack
	local model = Instance.new("Model")
	model.Name = "Circuit"

	local roadColor = Color3.fromRGB(238, 132, 61)
	local altColor = Color3.fromRGB(58, 132, 196)
	-- Toy-track orange, with lighter caps, so the walls read as part of a plastic
	-- race set rather than as scaffolding.
	local barrierColor = Color3.fromRGB(244, 168, 92)
	local capColor = Color3.fromRGB(250, 236, 198)

	local checkpoints: { Part } = {}
	local checkpointEvery = math.max(1, math.floor(#nodes / 12))
	local segments = 0
	local barriers = 0

	for index = 1, #nodes - 1 do
		local a, b = nodes[index], nodes[index + 1]
		local frame, length = segmentFrame(a, b)
		if length > 0.001 then
			segments += 1
			local color = if index % 9 == 0 then altColor else roadColor
			local deck = part(
				`Deck_{index}`,
				Vector3.new(options.width, options.thickness, length),
				frame * CFrame.new(0, -options.thickness * 0.5, 0),
				color,
				Enum.Material.SmoothPlastic
			)
			deck.CanQuery = true
			-- The car's ground probe has to tell road from scenery: the room floor is
			-- 8 studs under the track, and without this tag a car that leaves the road
			-- happily drives around on it.
			deck:SetAttribute("RaceRoad", true)
			CollectionService:AddTag(deck, "RaceRoad")
			deck.Parent = model

			-- A wall down both sides of every segment, with a painted cap. The
			-- walls are tagged so the car can find them with a lateral probe: they
			-- are CanQuery=false, which keeps the surface ray from riding them.
			for _, side in { -1, 1 } do
				local wall = part(
					`Barrier_{index}_{side > 0 and "R" or "L"}`,
					Vector3.new(options.barrierWidth, options.barrierHeight, length + 0.4),
					frame
						* CFrame.new(
							side * (options.width * 0.5 + options.barrierWidth * 0.5),
							options.barrierHeight * 0.5,
							0
						),
					if side > 0 then barrierColor else altColor,
					Enum.Material.SmoothPlastic
				)
				wall.CanQuery = true
				wall:SetAttribute("RaceBarrier", true)
				CollectionService:AddTag(wall, BARRIER_TAG)
				wall.Parent = model
				barriers += 1

				local cap = part(
					`BarrierCap_{index}_{side > 0 and "R" or "L"}`,
					Vector3.new(options.barrierWidth + 0.6, 0.6, length + 0.4),
					frame
						* CFrame.new(
							side * (options.width * 0.5 + options.barrierWidth * 0.5),
							options.barrierHeight + 0.3,
							0
						),
					capColor,
					-- Smooth, not neon: neon caps at this size blew out to a white band
					-- that read as glare through the chase camera.
					Enum.Material.SmoothPlastic
				)
				cap.Parent = model
			end

			-- Gate 1 sits on the very first node: that is the start/finish line, on
			-- the flat, rather than wherever the periodic gates happen to land. The
			-- periodic gates give the ends a wide berth, or one of them lands on top
			-- of the start line and the player sees two arches in one place.
			local nearStart = index < 1 + checkpointEvery * 0.5
			local nearEnd = index > #nodes - checkpointEvery * 1.5
			if index == 1 or (index % checkpointEvery == 0 and not nearStart and not nearEnd) then
				local order = #checkpoints + 1
				-- Invisible sensor carrying the checkpoint, plus a visible arch so the
				-- player can see where the line is. A glowing sheet across the road
				-- just reads as fog through the chase camera.
				local gate = part(
					`Gate_{order}`,
					Vector3.new(options.width, 16, 1.5),
					frame * CFrame.new(0, 8, 0),
					Color3.fromRGB(255, 240, 200),
					Enum.Material.Neon
				)
				gate.Transparency = 1
				gate.CanTouch = true
				gate.CanQuery = false
				for _, side in { -1, 1 } do
					part(
						`GatePost_{order}_{side > 0 and "R" or "L"}`,
						Vector3.new(1.6, 22, 1.6),
						frame
							* CFrame.new(
								side * (options.width * 0.5 + options.barrierWidth + 1.6),
								11,
								0
							),
						Color3.fromRGB(255, 206, 112),
						Enum.Material.SmoothPlastic
					).Parent =
						model
				end
				local banner = part(
					`GateBanner_{order}`,
					Vector3.new(options.width + 10, 3, 2),
					frame * CFrame.new(0, 22.5, 0),
					Color3.fromRGB(232, 106, 96),
					Enum.Material.SmoothPlastic
				)
				banner.Parent = model
				gate:SetAttribute("Order", #checkpoints + 1)
				gate.Parent = model
				CollectionService:AddTag(gate, "RaceCheckpoint")
				table.insert(checkpoints, gate)
			end
		end
	end

	model.Parent = parent

	-- The car starts at gate 1, which is also where the lap is counted, so the
	-- painted line, the start and the finish are one place instead of three.
	local firstGate = checkpoints[1]
	local lineCFrame: CFrame
	local startCFrame: CFrame
	if firstGate then
		local gateFrame = firstGate.CFrame
		local up = gateFrame.YVector
		local forward = gateFrame.ZVector
		-- The gate's own CFrame is 8 studs above the road (its centre), so the road
		-- at the line is that minus 8; the car starts 4 above it, and CarService
		-- snaps it the rest of the way down.
		local roadPosition = gateFrame.Position - up * 8
		lineCFrame = CFrame.lookAt(roadPosition, roadPosition + forward * 4)
		startCFrame =
			CFrame.lookAt(roadPosition - forward * 6 + up * 4, roadPosition + forward * 4 + up * 4)
	else
		local first = nodes[1]
		local second = nodes[2]
		local forward = (second.position - first.position).Unit
		lineCFrame = CFrame.lookAt(first.position, first.position + forward * 4)
		startCFrame = CFrame.lookAt(
			first.position + Vector3.new(0, 4, 0),
			first.position + forward * 4 + Vector3.new(0, 4, 0)
		)
	end
	return {
		model = model,
		nodes = nodes,
		startCFrame = startCFrame,
		lineCFrame = lineCFrame,
		segments = segments,
		barriers = barriers,
		checkpoints = #checkpoints,
	}
end

return Track
