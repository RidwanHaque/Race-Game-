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

-- The seat's float inputs are the accurate ones; the integer versions are the
-- fallback for anything that has not set them.
local function readSeatAxis(seat, floatName, intName)
	local ok, value = pcall(function()
		return seat[floatName]
	end)
	if ok and type(value) == "number" then
		return value
	end
	local okInt, intValue = pcall(function()
		return seat[intName]
	end)
	if okInt and type(intValue) == "number" then
		return intValue
	end
	return 0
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
		rayParams = RaycastParams.new(),
	}, CarController)

	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.rayParams.FilterDescendantsInstances = { car.model }

	return self
end

function CarController:readInput()
	local seat = self.seat
	if not seat then
		return 0, 0
	end

	local debugThrottle = seat:GetAttribute("DebugThrottle")
	local debugSteer = seat:GetAttribute("DebugSteer")
	if type(debugThrottle) == "number" or type(debugSteer) == "number" then
		return debugThrottle or 0, debugSteer or 0
	end

	if not seat.Occupant then
		return 0, 0
	end

	return readSeatAxis(seat, "ThrottleFloat", "Throttle"), readSeatAxis(seat, "SteerFloat", "Steer")
end

function CarController:update(dt)
	local throttle, steer = self:readInput()

	-- Target speed. Braking is stronger than coasting so the car feels responsive.
	local targetSpeed
	if throttle > 0 then
		targetSpeed = throttle * V.maxSpeed
	elseif throttle < 0 then
		targetSpeed = self.speed > 0 and throttle * V.brakeDeceleration or throttle * V.reverseSpeed
	else
		targetSpeed = 0
	end

	local accel
	if throttle == 0 then
		accel = V.coastDeceleration
	elseif throttle < 0 and self.speed > 0 then
		accel = V.brakeDeceleration
	else
		accel = V.acceleration
	end

	if throttle < 0 and self.speed > 0 then
		-- Holding backwards while rolling forward brakes rather than reverses.
		self.speed = approach(self.speed, 0, V.brakeDeceleration * dt)
	else
		self.speed = approach(self.speed, targetSpeed, accel * dt)
	end

	local speedRatio = math.clamp(math.abs(self.speed) / V.maxSpeed, V.minSpeedFactor, V.speedFactorCeiling)
	self.heading -= steer * V.turnRate * speedRatio * dt

	local forward = Vector3.new(math.sin(self.heading), 0, math.cos(self.heading))
	local position = self.chassis.Position

	-- Hover: keep the chassis a fixed height above whatever is under it.
	local hit = workspace:Raycast(position, Vector3.new(0, -V.hoverRayLength, 0), self.rayParams)
	local groundY = hit and hit.Position.Y or (position.Y - V.hoverHeight)
	local targetY = groundY + V.hoverHeight
	local verticalSpeed = math.clamp((targetY - position.Y) * V.hoverStiffness, -V.hoverMaxCorrection, V.hoverMaxCorrection)

	self.linear.VectorVelocity = forward * self.speed + Vector3.new(0, verticalSpeed, 0)
	self.align.CFrame = CFrame.lookAt(position, position + forward)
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
