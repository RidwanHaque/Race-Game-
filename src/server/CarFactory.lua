--[[
	Builds the hover car: chassis, two seats, decorative wheels, and the two
	constraints that make it drive.

	Hover rather than wheels on purpose (see docs/GAME-DESIGN.md): the chassis
	is held to a target velocity by LinearVelocity and to a target heading by
	AlignOrientation, so the car never tips and never catches on geometry.

	The car is server-owned in Slice A. Network ownership moves to the driver
	in Slice C, once there is someone to hand it to.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local CarFactory = {}

local CHASSIS_SIZE = Vector3.new(8, 1.6, 16)
local WHEEL_SIZE = Vector3.new(1.2, 3, 3)
local SEAT_OFFSET = 3.4

local function makePart(props)
	local part = Instance.new("Part")
	part.Anchored = false
	part.CanCollide = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		part[key] = value
	end
	return part
end

local function weld(part, root)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = root
	constraint.Part1 = part
	constraint.Parent = part
end

--[[
	@param name string
	@param cframe CFrame where the chassis starts, facing its direction of travel
	@param bodyColor Color3
	@param accentColor Color3
]]
function CarFactory.create(name, cframe, bodyColor, accentColor)
	local model = Instance.new("Model")
	model.Name = name

	local chassis = makePart({
		Name = "Chassis",
		Size = CHASSIS_SIZE,
		Color = bodyColor,
		CanCollide = true,
		Massless = false,
		CFrame = cframe,
		CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0.2),
	})
	chassis.Parent = model

	-- Decorative wheels. They carry no physics; the hover constraints do the
	-- work. A Part's Cylinder shape already runs along its local X axis, which
	-- is the axle direction, so they need no rotation.
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			local wheel = makePart({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = WHEEL_SIZE,
				Color = Color3.fromRGB(24, 24, 28),
				Massless = true,
				CFrame = cframe
					* CFrame.new(x * (CHASSIS_SIZE.X / 2 - 0.4), -0.4, z * (CHASSIS_SIZE.Z / 2 - 3.2)),
			})
			wheel.Parent = model
			weld(wheel, chassis)
		end
	end

	-- Team-coloured strip so cars are readable at a distance.
	local strip = makePart({
		Name = "Strip",
		Size = Vector3.new(CHASSIS_SIZE.X + 0.2, 0.3, CHASSIS_SIZE.Z - 1),
		Color = accentColor,
		Material = Enum.Material.Neon,
		Massless = true,
		CFrame = cframe * CFrame.new(0, CHASSIS_SIZE.Y / 2 + 0.15, 0),
	})
	strip.Parent = model
	weld(strip, chassis)

	local function makeSeat(seatName, offsetZ)
		local seat = Instance.new("VehicleSeat")
		seat.Name = seatName
		seat.Size = Vector3.new(3, 0.7, 3)
		seat.Color = Color3.fromRGB(40, 42, 50)
		seat.Material = Enum.Material.SmoothPlastic
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.BottomSurface = Enum.SurfaceType.Smooth
		seat.CanCollide = false
		seat.Massless = true
		seat.Anchored = false
		seat.CFrame = cframe * CFrame.new(0, CHASSIS_SIZE.Y / 2 + 0.35, offsetZ)
		seat.Parent = model
		weld(seat, chassis)
		return seat
	end

	local driverSeat = makeSeat("DriverSeat", SEAT_OFFSET)
	local gunnerSeat = makeSeat("GunnerSeat", -SEAT_OFFSET)

	local attachment = Instance.new("Attachment")
	attachment.Name = "Hover"
	attachment.Parent = chassis

	local align = Instance.new("AlignOrientation")
	align.Name = "AlignOrientation"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.AlignType = Enum.AlignType.AllAxes
	align.RigidityEnabled = false
	align.Responsiveness = 45
	align.MaxTorque = 200000
	align.MaxAngularVelocity = 12
	align.CFrame = cframe
	align.Parent = chassis

	local linear = Instance.new("LinearVelocity")
	linear.Name = "LinearVelocity"
	linear.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linear.RelativeTo = Enum.ActuatorRelativeTo.World
	linear.Attachment0 = attachment
	linear.ForceLimitsEnabled = true
	linear.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	linear.MaxAxesForce = Vector3.new(150000, 150000, 150000)
	linear.VectorVelocity = Vector3.zero
	linear.Parent = chassis

	model.PrimaryPart = chassis
	model.Parent = workspace

	return {
		model = model,
		chassis = chassis,
		driverSeat = driverSeat,
		gunnerSeat = gunnerSeat,
		align = align,
		linear = linear,
	}
end

return CarFactory
