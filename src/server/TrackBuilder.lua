--[[
	Builds the ring circuit: road segments, inner and outer barriers, a start
	line, and one checkpoint gate per segment.

	The track is generated rather than modelled so the radius, width and corner
	count are all one config change away. Art replaces the road parts later; the
	checkpoint positions stay valid because they are derived from the same maths.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local T = Config.Track

local TrackBuilder = {}

local function makeRoadPart(name, cframe, size, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = name ~= "Checkpoint"
	part.CanTouch = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

--[[
	@return { folder, checkpoints, startCFrame, roadTopY }
]]
function TrackBuilder.build()
	local folder = Instance.new("Folder")
	folder.Name = "Track"

	local segmentAngle = (math.pi * 2) / T.segments
	local chord = 2 * T.radius * math.sin(segmentAngle / 2)
	local segmentLength = chord * 1.04 -- slight overlap so there are no seams
	local checkpoints = {}

	local roadTopY = 0

	for index = 1, T.segments do
		local angle = (index - 1) * segmentAngle
		local centre = Vector3.new(math.cos(angle) * T.radius, roadTopY - T.thickness / 2, math.sin(angle) * T.radius)
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		local cframe = CFrame.lookAt(centre, centre + tangent)

		local road = makeRoadPart(
			string.format("Road_%02d", index),
			cframe,
			Vector3.new(T.width, T.thickness, segmentLength),
			Color3.fromRGB(38, 40, 48),
			Enum.Material.Slate
		)
		road.Parent = folder

		-- Edge lines double as a readable racing line from the chase camera.
		for _, side in ipairs({ -1, 1 }) do
			local line = makeRoadPart(
				"EdgeLine",
				cframe * CFrame.new(side * (T.width / 2 - 1.2), T.thickness / 2 + 0.02, 0),
				Vector3.new(1, 0.1, segmentLength),
				Color3.fromRGB(120, 210, 255),
				Enum.Material.Neon
			)
			line.CanCollide = false
			line.Parent = folder
		end

		for _, side in ipairs({ -1, 1 }) do
			local offset = side * (T.width / 2 + T.wallThickness / 2)
			local wall = makeRoadPart(
				"Barrier",
				cframe * CFrame.new(offset, T.wallHeight / 2, 0),
				Vector3.new(T.wallThickness, T.wallHeight, segmentLength),
				Color3.fromRGB(70, 74, 88),
				Enum.Material.SmoothPlastic
			)
			wall.Parent = folder
		end

		local gate = makeRoadPart(
			"Checkpoint",
			CFrame.lookAt(
				Vector3.new(math.cos(angle) * T.radius, roadTopY + T.gateHeight / 2, math.sin(angle) * T.radius),
				Vector3.new(math.cos(angle) * T.radius, roadTopY + T.gateHeight / 2, math.sin(angle) * T.radius) + tangent
			),
			Vector3.new(T.width, T.gateHeight, 2),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic
		)
		gate.Transparency = 1
		gate.CanCollide = false
		gate:SetAttribute("Index", index)
		gate.Parent = folder
		checkpoints[index] = gate
	end

	-- Start line sits on checkpoint 1 so the finish is the thing you drive at.
	local startAngle = 0
	local startTangent = Vector3.new(-math.sin(startAngle), 0, math.cos(startAngle))
	local startCentre = Vector3.new(math.cos(startAngle) * T.radius, roadTopY, math.sin(startAngle) * T.radius)

	local startLine = makeRoadPart(
		"StartLine",
		CFrame.lookAt(startCentre + Vector3.new(0, 0.06, 0), startCentre + startTangent + Vector3.new(0, 0.06, 0)),
		Vector3.new(T.width, 0.12, 3),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.Neon
	)
	startLine.CanCollide = false
	startLine.Parent = folder

	folder.Parent = workspace

	-- A small advance past the line, so the first target is checkpoint 2.
	local advance = chord * 0.7
	local startPosition = startCentre + startTangent * advance
	local startCFrame = CFrame.lookAt(startPosition + Vector3.new(0, Config.Vehicle.hoverHeight, 0), startPosition + startTangent + Vector3.new(0, Config.Vehicle.hoverHeight, 0))

	return {
		folder = folder,
		checkpoints = checkpoints,
		startCFrame = startCFrame,
		roadTopY = roadTopY,
	}
end

return TrackBuilder
