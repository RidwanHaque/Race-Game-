--!strict
-- Bedroom scenery that the circuit runs over, through and around.
--
-- The track is not laid on a blank floor: the room's own toys are the ramps, the
-- tunnels and the walls. Each prop is built from the path nodes it sits on, so a
-- ramp is a book whose top face is exactly the ramp surface, and a tunnel is a
-- shoe box that the road passes through. That is why the props take the node list
-- instead of hand-placed positions: move the track and the toys move with it.
--
-- All of it is scenery. Nothing here may join the surface ray the car rides, so
-- every part is CanQuery=false; the only parts the car probes for are the tagged
-- barriers in TrackBuilder.

local TrackProps = {}

export type Feature = { from: number, to: number, outward: number? }
export type Features = {
	-- A giant open book under the ramp: its cover is the ramp itself.
	book: Feature?,
	-- A shoe box over a straight, open at both ends.
	tunnel: Feature?,
	-- Dominoes stood on the outside of a corner.
	dominoes: Feature?,
	-- A stack of books under the crest of a hill.
	support: Feature?,
}

local PALETTE = {
	coverRed = Color3.fromRGB(214, 88, 74),
	coverTeal = Color3.fromRGB(64, 156, 150),
	coverYellow = Color3.fromRGB(238, 190, 84),
	pages = Color3.fromRGB(248, 242, 224),
	cardboard = Color3.fromRGB(206, 160, 108),
	cardboardDark = Color3.fromRGB(170, 126, 84),
	label = Color3.fromRGB(250, 248, 242),
	wood = Color3.fromRGB(150, 106, 68),
}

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
	-- Scenery must never enter the car's ground probe: the ray would ride the top
	-- of a shoe box instead of the road inside it.
	created.CanQuery = false
	created.Material = material
	created.Color = color
	created.TopSurface = Enum.SurfaceType.Smooth
	created.BottomSurface = Enum.SurfaceType.Smooth
	return created
end

-- The nodes whose distance falls inside a feature's span.
local function span(nodes: { any }, feature: Feature): { any }
	local found = {}
	for _, node in nodes do
		if node.distance >= feature.from and node.distance <= feature.to then
			table.insert(found, node)
		end
	end
	return found
end

-- Frame for a run of nodes: position in the middle, Z along the run, Y along the
-- run's own up. Flat props use this, so a book on a ramp lies on the ramp.
local function runFrame(run: { any }): (CFrame, number)
	local first = run[1]
	local last = run[#run]
	local middle = (first.position + last.position) * 0.5
	local forward = (last.position - first.position)
	local length = forward.Magnitude
	if length < 0.01 then
		return CFrame.new(middle), 0
	end
	local unitForward = forward.Unit
	local up = (first.up + last.up) * 0.5
	up = (up - unitForward * up:Dot(unitForward))
	if up.Magnitude < 0.01 then
		up = Vector3.yAxis
	end
	return CFrame.fromMatrix(middle, unitForward:Cross(up.Unit), up.Unit), length
end

-- A giant book whose cover is the ramp surface.
local function buildBook(parent: Instance, run: { any }, width: number, thickness: number)
	local frame, length = runFrame(run)
	if length < 1 then
		return
	end
	local bookWidth = width + 46

	-- Cover: a thick slab just under the deck, so the road reads as the book's
	-- spine and the pages show on both sides of the track.
	part(
		"BookCover",
		Vector3.new(bookWidth, 3, length + 16),
		frame * CFrame.new(0, -(thickness * 0.5 + 1.5), 0),
		PALETTE.coverRed,
		Enum.Material.SmoothPlastic
	).Parent =
		parent

	-- Pages: a slightly smaller block under the cover, with a striped edge made of
	-- three thin slabs on each side.
	part(
		"BookPages",
		Vector3.new(bookWidth - 10, 7, length + 8),
		frame * CFrame.new(0, -(thickness * 0.5 + 6.5), 0),
		PALETTE.pages,
		Enum.Material.SmoothPlastic
	).Parent =
		parent
	for index = 1, 3 do
		part(
			`BookPageLine{index}`,
			Vector3.new(bookWidth - 6, 1, 1.2),
			frame * CFrame.new(0, -(thickness * 0.5 + 3 + index * 2), 0),
			Color3.fromRGB(226, 218, 198),
			Enum.Material.SmoothPlastic
		).Parent =
			parent
	end

	-- The spine: a rounded bar at the bottom of the ramp, so the two covers meet
	-- like an open book instead of a floating slab.
	local low = run[1].position
	local high = run[#run].position
	local spine = Instance.new("Part")
	spine.Name = "BookSpine"
	spine.Shape = Enum.PartType.Cylinder
	spine.Size = Vector3.new(bookWidth * 0.9, 14, 14)
	spine.CFrame = CFrame.new(low.X, math.max(7, low.Y - thickness - 5), low.Z)
		* CFrame.Angles(0, 0, math.rad(90))
	spine.Anchored = true
	spine.CanCollide = false
	spine.CanTouch = false
	spine.CanQuery = false
	spine.Color = PALETTE.coverRed
	spine.Material = Enum.Material.SmoothPlastic
	spine.Parent = parent

	-- A pile of books under the high end, so the ramp is visibly resting on
	-- something. Each book is a coloured cover with a cream page slab on top.
	for index = 1, 3 do
		local t = index / 3
		local point = low:Lerp(high, t)
		local stack = math.max(1, math.floor((point.Y - thickness - 6) / 14))
		local yaw = math.atan2(frame.LookVector.X, frame.LookVector.Z)
		for tier = 1, math.min(stack, 6) do
			local height = tier * 14
			local cover = if (index + tier) % 2 == 0 then PALETTE.coverTeal else PALETTE.coverYellow
			part(
				`BookStack{index}_{tier}`,
				Vector3.new(bookWidth * 0.42, 5, 26),
				CFrame.new(point.X, height - 7.5, point.Z) * CFrame.Angles(0, yaw + tier * 0.05, 0),
				cover,
				Enum.Material.SmoothPlastic
			).Parent =
				parent
			part(
				`BookStackPages{index}_{tier}`,
				Vector3.new(bookWidth * 0.4, 9, 24),
				CFrame.new(point.X, height - 0.5, point.Z) * CFrame.Angles(0, yaw + tier * 0.05, 0),
				PALETTE.pages,
				Enum.Material.SmoothPlastic
			).Parent =
				parent
		end
	end
end

-- A shoe box over the road, open at both ends.
local function buildTunnel(parent: Instance, run: { any }, width: number, barrierWidth: number)
	local frame, length = runFrame(run)
	if length < 1 then
		return
	end
	local half = width * 0.5 + barrierWidth + 4
	local height = 46

	for _, side in { -1, 1 } do
		part(
			`ShoeBoxWall{side > 0 and "R" or "L"}`,
			Vector3.new(3, height, length + 10),
			frame * CFrame.new(side * half, height * 0.5, 0),
			PALETTE.cardboard,
			Enum.Material.Cardboard
		).Parent =
			parent
	end
	part(
		"ShoeBoxRoof",
		Vector3.new(half * 2 + 3, 3, length + 10),
		frame * CFrame.new(0, height, 0),
		PALETTE.cardboardDark,
		Enum.Material.Cardboard
	).Parent =
		parent
	-- The lid flap, folded back over the entrance.
	part(
		"ShoeBoxLid",
		Vector3.new(half * 2, 1.5, 18),
		frame * CFrame.new(0, height + 9, -(length * 0.5 + 8)) * CFrame.Angles(math.rad(-32), 0, 0),
		PALETTE.cardboard,
		Enum.Material.Cardboard
	).Parent =
		parent
	-- A white label, so the box reads as a shoe box and not as a cardboard slab.
	local label = part(
		"ShoeBoxLabel",
		Vector3.new(half * 1.2, 10, 0.6),
		frame * CFrame.new(0, height * 0.62, -(length * 0.5 + 5)),
		PALETTE.label,
		Enum.Material.SmoothPlastic
	)
	label.Parent = parent
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.CanvasSize = Vector2.new(320, 90)
	surface.Parent = label
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(60, 52, 44)
	text.Text = "TOY RACERS"
	text.Parent = surface
end

-- Dominoes on the outside of a corner: a wall of them, alternating colours, so a
-- corner reads as a corner from the cockpit.
local function buildDominoes(parent: Instance, run: { any }, width: number, outward: number)
	local step = math.max(1, math.floor(#run / 10))
	local colours = { PALETTE.coverRed, PALETTE.pages, PALETTE.coverTeal, PALETTE.coverYellow }
	local placed = 0
	for index = 1, #run, step do
		local node = run[index]
		local neighbour = run[math.min(index + 1, #run)]
		local forward = (neighbour.position - node.position)
		if forward.Magnitude > 0.01 then
			forward = forward.Unit
			local right = forward:Cross(node.up).Unit
			placed += 1
			local height = 42 + (placed % 2) * 12
			part(
				`Domino{placed}`,
				Vector3.new(24, height, 8),
				CFrame.fromMatrix(
					node.position
						+ right * (width * 0.5 + 15) * outward
						+ node.up * (height * 0.5 - 2),
					right,
					node.up
				),
				colours[placed % #colours + 1],
				Enum.Material.SmoothPlastic
			).Parent =
				parent
			-- Two pips, so it reads as a domino rather than a plank.
			for pip = 1, 2 do
				part(
					`DominoPip{placed}_{pip}`,
					Vector3.new(2, 2, 1),
					CFrame.fromMatrix(
						node.position
							+ right * (width * 0.5 + 15) * outward
							+ node.up * (height * (0.3 + pip * 0.35) - 2)
							- forward * 4.2,
						right,
						node.up
					),
					Color3.fromRGB(50, 42, 38),
					Enum.Material.SmoothPlastic
				).Parent =
					parent
			end
		end
	end
end

-- A stack of books under the crest of a hill, so the ramp has a reason to be up.
local function buildSupport(parent: Instance, run: { any }, width: number)
	if #run < 2 then
		return
	end
	local lowest = run[1]
	for _, node in run do
		if node.position.Y < lowest.position.Y then
			lowest = node
		end
	end
	local peak = run[1]
	for _, node in run do
		if node.position.Y > peak.position.Y then
			peak = node
		end
	end
	local height = math.max(6, peak.position.Y - lowest.position.Y)
	local colours = { PALETTE.coverTeal, PALETTE.coverYellow, PALETTE.coverRed, PALETTE.wood }
	for index = 1, 4 do
		local tier = height * (index / 4)
		part(
			`SupportBook{index}`,
			Vector3.new(width * 0.8 - index * 4, tier / 4, 22),
			CFrame.new(peak.position.X, tier - tier / 8, peak.position.Z)
				* CFrame.Angles(0, math.rad(index * 7), 0),
			colours[index],
			Enum.Material.SmoothPlastic
		).Parent =
			parent
	end
end

export type Built = { props: number }

function TrackProps.build(
	parent: Instance,
	nodes: { any },
	features: Features,
	options: { width: number, barrierWidth: number, thickness: number }
): Built
	local model = Instance.new("Model")
	model.Name = "TrackProps"
	local props = 0

	if features.book then
		local run = span(nodes, features.book)
		if #run > 1 then
			buildBook(model, run, options.width, options.thickness)
		end
	end
	if features.tunnel then
		local run = span(nodes, features.tunnel)
		if #run > 1 then
			buildTunnel(model, run, options.width, options.barrierWidth)
		end
	end
	if features.dominoes then
		local run = span(nodes, features.dominoes)
		if #run > 1 then
			buildDominoes(model, run, options.width, features.dominoes.outward or 1)
		end
	end
	if features.support then
		local run = span(nodes, features.support)
		if #run > 1 then
			buildSupport(model, run, options.width)
		end
	end

	model.Parent = parent
	return { props = props }
end

return TrackProps
