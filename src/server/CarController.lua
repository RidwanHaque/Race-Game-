--[[
	Drives one car. Called every frame by Main.

	Input comes from the driver's VehicleSeat. For automated testing the seat
	can carry two attributes, DebugThrottle and DebugSteer, which override the
	occupant's input — that is what lets the car be driven from a script with
	no player in it.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local V = Config.Vehicle

local CarController = {}
CarController.__index = CarController

local function approach(current, target, maxDelta)
	if current < target then
		return math.min(current + maxDelta, target)
	end
	return math.max(current - maxDelta, target)
end

function CarController.new(car)
	local chassis = car.chassis
	local look = chassis.CFrame.LookVector

	local self = setmetatable({
		car = car,
		chassis = chassis,
		seat = car.driverSeat,
		align = car.align,
		linear = car.linear,
		heading = math.atan2(look.X, look.Z),
		speed = 0,
		fallSpeed = 0,
		rayParams = RaycastParams.new(),
	}, CarController)

	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.rayParams.FilterDescendantsInstances = { car.model }
	self.rayParams.RespectCanCollide = true

	return self
end

function CarController:readInput()
	local seat = self.seat
	if not seat then
		return 0, 0
	end

	-- A real driver always wins. Debug input only drives an empty seat, so a
	-- stray attribute in the place cannot silently hijack the car.
	if not seat.Occupant then
		local debugThrottle = seat:GetAttribute("DebugThrottle")
		local debugSteer = seat:GetAttribute("DebugSteer")
		if type(debugThrottle) == "number" or type(debugSteer) == "number" then
			return debugThrottle or 0, debugSteer or 0
		end
		return 0, 0
	end

	return seat.ThrottleFloat, seat.SteerFloat
end

function CarController:update(dt)
	local throttle, steer = self:readInput()

	-- One target speed and one rate of change, so braking and reversing cannot
	-- disagree with each other.
	local targetSpeed
	local accel
	if throttle > 0 then
		targetSpeed = throttle * V.maxSpeed
		accel = V.acceleration
	elseif throttle < 0 then
		if self.speed > 0 then
			targetSpeed = 0
			accel = V.brakeDeceleration
		else
			targetSpeed = throttle * V.reverseSpeed
			accel = V.acceleration
		end
	else
		targetSpeed = 0
		accel = V.coastDeceleration
	end

	self.speed = approach(self.speed, targetSpeed, accel * dt)

	local speedRatio = math.clamp(math.abs(self.speed) / V.maxSpeed, V.minSpeedFactor, 1)
	self.heading -= steer * V.turnRate * speedRatio * dt

	local forward = Vector3.new(math.sin(self.heading), 0, math.cos(self.heading))
	local position = self.chassis.Position

	local hit = workspace:Raycast(position, Vector3.new(0, -V.hoverRayLength, 0), self.rayParams)
	if hit and hit.Instance:GetAttribute("HoverSurface") ~= true then
		hit = nil
	end

	local verticalSpeed
	if hit then
		-- Proportional only, deliberately: the velocity is commanded through
		-- LinearVelocity, so the body already moves exactly as asked, and a
		-- derivative term feeds the previous command back in and oscillates.
		self.fallSpeed = 0
		local errorY = (hit.Position.Y + V.hoverHeight) - position.Y
		verticalSpeed =
			math.clamp(errorY * V.hoverStiffness, -V.hoverMaxCorrection, V.hoverMaxCorrection)
	else
		-- Nothing underneath. Fall, rather than hover in place over the void.
		self.fallSpeed = math.max(self.fallSpeed - V.fallAcceleration * dt, -250)
		verticalSpeed = self.fallSpeed
	end

	self.linear.VectorVelocity = forward * self.speed + Vector3.new(0, verticalSpeed, 0)
	self.align.CFrame = CFrame.lookAt(position, position + forward)
end

-- Used by the out-of-bounds reset and, later, by respawn after a spin-out.
function CarController:teleport(cframe)
	self.speed = 0
	self.fallSpeed = 0
	self.chassis.AssemblyLinearVelocity = Vector3.zero
	self.chassis.AssemblyAngularVelocity = Vector3.zero
	self.chassis.CFrame = cframe
	self.heading = math.atan2(cframe.LookVector.X, cframe.LookVector.Z)
	self.align.CFrame = cframe
	self.linear.VectorVelocity = Vector3.zero
end

function CarController:start()
	if self.running then
		return
	end
	self.running = true
	self.connection = RunService.Heartbeat:Connect(function(dt)
		self:update(math.min(dt, 0.1))
	end)
end

function CarController:stop()
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	self.running = false
end

return CarController
