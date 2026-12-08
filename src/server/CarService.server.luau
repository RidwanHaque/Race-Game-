--!strict
-- The hover car. The server integrates its position and sets its CFrame each step.
--
-- This started on a LinearVelocity + AlignOrientation chassis, which is the right
-- pattern for an empty part and measured exactly 75 studs/s on one. With a player
-- welded into the assembly it fell apart: the seated Humanoid's replicated CFrame
-- won the tug of war, so the car crept at a fraction of its target speed, jittered,
-- and read near-zero velocity. Setting the CFrame directly has no such fight and
-- is exactly reproducible.
--
-- The trade is that world geometry does not stop the car yet, and the gates are
-- pass-through anyway. Collision response belongs in a raycast when the circuit
-- exists; until then this is the honest shape of the thing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local CAR = Config.Car

local CAR_NAME = "HexTechCar"
local PHASE_ATTR = "RacePhase"
-- Longest step the car integrates; anything longer is a hitch, not time to drive.
local MAX_STEP_SECONDS = 1 / 20
local SPEED_ATTR = "CarSpeed"

type Input = { throttle: number, steer: number, handbrake: boolean, at: number }

type Chassis = {
	model: Model,
	body: BasePart,
	driverSeat: Seat,
	heading: number,
	-- Horizontal velocity, in studs/s. Kept separate from the heading so the car
	-- can slide: the nose points where it is steered, the car goes where it is
	-- already going until grip pulls the two together. That difference is drift.
	velocity: Vector3,
	inputs: { [Player]: Input },
	lastPublished: number,
}

-- The nose turned out to be the mesh's local -Z (the first build drove the car
-- tail-first, which the playtest caught). Forward for a heading of 0 is world +Z.
local function forwardFrom(heading: number): Vector3
	return Vector3.new(math.sin(heading), 0, math.cos(heading))
end

local function headingFrom(direction: Vector3): number
	return math.atan2(direction.X, direction.Z)
end

-- Moves a number toward a target by at most `step`, without overshooting.
local function approach(current: number, target: number, step: number): number
	if current < target then
		return math.min(current + step, target)
	end
	return math.max(current - step, target)
end

-- Setup ---------------------------------------------------------------------

local function ensureRemote(): RemoteEvent
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	local existing = folder:FindFirstChild("CarInput")
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "CarInput"
	remote.Parent = folder
	return remote
end

-- A seat is only a marker the Humanoid sits in; the car does the moving. Plain
-- Seat, not VehicleSeat: a VehicleSeat runs its own vehicle controller.
local function makeSeat(parent: Instance, body: BasePart, name: string, offset: CFrame): Seat
	local seat = Instance.new("Seat")
	seat.Name = name
	seat.Size = Vector3.new(2.4, 0.4, 2.4)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.Massless = true
	seat.Anchored = false
	seat.CFrame = body.CFrame * offset
	seat.Parent = parent

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = seat
	weld.Parent = seat

	return seat
end

local function build(): Chassis?
	local folder = Workspace:FindFirstChild("Cars")
	local model = folder and folder:FindFirstChild(CAR_NAME)
	if not (model and model:IsA("Model")) then
		warn("CarService: no Workspace.Cars." .. CAR_NAME .. ", car not built")
		return nil
	end

	local body = model:FindFirstChildWhichIsA("MeshPart", true)
	if not body then
		warn("CarService: " .. CAR_NAME .. " has no MeshPart")
		return nil
	end

	-- Leftovers from the actuator chassis: they would keep fighting the CFrame.
	for _, child in body:GetChildren() do
		if child:IsA("LinearVelocity") or child:IsA("AlignOrientation") then
			child:Destroy()
		end
	end

	body.Anchored = true
	body.CanCollide = true
	model.PrimaryPart = body

	local driverSeat = body.Parent and body.Parent:FindFirstChild("DriverSeat")
	if not (driverSeat and driverSeat:IsA("Seat")) then
		driverSeat = makeSeat(
			body.Parent :: Instance,
			body,
			"DriverSeat",
			CFrame.new(CAR.DriverSeatX, CAR.DriverSeatY, CAR.DriverSeatZ)
		)
	end
	local gunnerSeat = body.Parent and body.Parent:FindFirstChild("GunnerSeat")
	if not (gunnerSeat and gunnerSeat:IsA("Seat")) then
		makeSeat(
			body.Parent :: Instance,
			body,
			"GunnerSeat",
			CFrame.new(0, 2.3, 4.2) * CFrame.Angles(0, math.pi, 0)
		)
	end

	return {
		model = model,
		body = body,
		driverSeat = driverSeat :: Seat,
		-- The nose is -Z_local, so the heading comes from the negated Z axis.
		heading = headingFrom(-body.CFrame.ZVector),
		velocity = Vector3.zero,
		inputs = {},
		lastPublished = 0,
	}
end

-- Input ---------------------------------------------------------------------

local car: Chassis? = nil
local remote = ensureRemote()

remote.OnServerEvent:Connect(
	function(player: Player, throttle: unknown, steer: unknown, handbrake: unknown)
		local chassis = car
		if not chassis then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (humanoid and humanoid.SeatPart == chassis.driverSeat) then
			return
		end
		chassis.inputs[player] = {
			throttle = math.clamp(tonumber(throttle) or 0, -1, 1),
			steer = math.clamp(tonumber(steer) or 0, -1, 1),
			handbrake = handbrake == true,
			at = os.clock(),
		}
	end
)

Players.PlayerRemoving:Connect(function(player: Player)
	local chassis = car
	if chassis then
		chassis.inputs[player] = nil :: any
	end
end)

-- R publishes diagnostic attributes so a playtest can be measured without a
-- script in the player: FrameDt is the largest physics step seen recently (a big
-- spike means the server is hitching, which the car shows as judder), and
-- NetRTTSeconds is the player's round trip to this server (which the camera
-- shows as trailing).
local lastStepSeen = 0
local function publishDiagnostics()
	local now = os.clock()
	local dt = if lastStepSeen > 0 then now - lastStepSeen else 0
	lastStepSeen = now
	local previous = ReplicatedStorage:GetAttribute("FrameDt")
	local worst = if typeof(previous) == "number" then math.max(previous * 0.85, dt) else dt
	ReplicatedStorage:SetAttribute("FrameDt", worst)
end

RunService.Heartbeat:Connect(function()
	local previous = ReplicatedStorage:GetAttribute("FrameDt")
	if typeof(previous) == "number" and previous > 0.05 then
		warn(string.format("CarService: physics step spiked to %.0f ms", previous * 1000))
	end
end)

local function readInputs(chassis: Chassis): (number, number, boolean)
	local now = os.clock()
	local throttle, steer, handbrake = 0, 0, false
	for _, input in chassis.inputs do
		if now - input.at <= CAR.InputDecaySeconds then
			throttle = math.clamp(throttle + input.throttle, -1, 1)
			steer = math.clamp(steer + input.steer, -1, 1)
			handbrake = handbrake or input.handbrake
		end
	end
	-- Nobody drives off the line before the light goes green.
	if ReplicatedStorage:GetAttribute(PHASE_ATTR) == "Countdown" then
		return 0, 0, false
	end
	return throttle, steer, handbrake
end

-- Motion --------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function step(delta: number)
	local chassis = car
	if not chassis then
		return
	end
	local body = chassis.body

	-- A hitch (asset load, a fresh script, a big network burst) hands this step a
	-- delta of hundreds of milliseconds. Integrating that moves the car dozens of
	-- studs in one frame and reads as a violent judder, so a long step is clamped
	-- and the car simply takes the next steps to catch up.
	local stepSeconds = math.min(delta, MAX_STEP_SECONDS)

	rayParams.FilterDescendantsInstances = { chassis.model }
	local ground = Workspace:Raycast(body.Position, Vector3.new(0, -40, 0), rayParams)
	local rideHeight = if ground then ground.Position.Y + CAR.HoverHeight else body.Position.Y

	local throttle, steer, handbrake = readInputs(chassis)

	-- Debug override: drive the car without a keyboard, so motion can be measured
	-- and playtested from the server. Off unless the attribute is set to a number.
	local forcedThrottle = ReplicatedStorage:GetAttribute("CarDebugThrottle")
	local forcedSteer = ReplicatedStorage:GetAttribute("CarDebugSteer")
	local forcedHandbrake = ReplicatedStorage:GetAttribute("CarDebugHandbrake")
	if typeof(forcedThrottle) == "number" then
		throttle = forcedThrottle
	end
	if typeof(forcedSteer) == "number" then
		steer = forcedSteer
	end
	if typeof(forcedHandbrake) == "boolean" then
		handbrake = forcedHandbrake
	end

	-- Steering fades in with speed so a parked car does not pivot on the spot,
	-- and the handbrake sharpens the lock so a slide can be held.
	local pace = math.min(chassis.velocity.Magnitude / CAR.MaxSpeed, 1)
	local turn = CAR.TurnSpeedFloor + (1 - CAR.TurnSpeedFloor) * pace
	if handbrake then
		turn *= CAR.HandbrakeSteerBoost
	end
	chassis.heading += steer * CAR.TurnRate * turn * stepSeconds

	local forward = forwardFrom(chassis.heading)
	local forwardSpeed = chassis.velocity:Dot(forward)
	local lateral = chassis.velocity - forward * forwardSpeed

	-- Speed eases toward the throttle instead of snapping to it, which is what
	-- "no acceleration" meant: the car used to jump straight to top speed.
	local targetSpeed = throttle * (if throttle >= 0 then CAR.MaxSpeed else CAR.ReverseSpeed)
	if targetSpeed == 0 then
		forwardSpeed = approach(forwardSpeed, 0, CAR.CoastDeceleration * stepSeconds)
	elseif forwardSpeed * targetSpeed < 0 then
		-- Asked for the other direction while still rolling: brake, then pull away.
		forwardSpeed = approach(forwardSpeed, 0, CAR.BrakeDeceleration * stepSeconds)
	else
		local rate = if math.abs(targetSpeed) > math.abs(forwardSpeed)
			then CAR.Acceleration
			else CAR.CoastDeceleration
		forwardSpeed = approach(forwardSpeed, targetSpeed, rate * stepSeconds)
	end

	-- Grip pulls the sideways part of the travel back onto the nose. Weaker grip
	-- (handbrake) means the car keeps sliding where it was already pointed.
	local grip = if handbrake then CAR.HandbrakeGripRate else CAR.GripRate
	lateral *= math.exp(-grip * stepSeconds)

	chassis.velocity = forward * forwardSpeed + lateral
	local moved = body.Position + chassis.velocity * stepSeconds

	-- lookAt aims the part's -Z at the target, which is where the nose is.
	body.CFrame = CFrame.lookAt(
		Vector3.new(moved.X, rideHeight, moved.Z),
		Vector3.new(moved.X, rideHeight, moved.Z) + forward
	)

	-- At 10 Hz, not every frame: a client reading this sees stale or dropped values
	-- when it is rewritten 60 times a second, which showed up as a gauge flickering
	-- between full speed and zero.
	local now = os.clock()
	if now - chassis.lastPublished >= 0.1 then
		chassis.lastPublished = now
		ReplicatedStorage:SetAttribute(SPEED_ATTR, chassis.velocity.Magnitude * 3.6)
	end
	publishDiagnostics()
end

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("NetRTTSeconds", 0)
	for _ = 1, 20 do
		task.wait(1)
		if not player.Parent then
			return
		end
		local ok, seconds = pcall(function()
			return player:GetNetworkPing()
		end)
		if ok and typeof(seconds) == "number" then
			player:SetAttribute("NetRTTSeconds", seconds)
		end
	end
end)

-- Seating -------------------------------------------------------------------

local function seatPlayer(character: Model)
	local chassis = car
	if not chassis then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	-- Let the character come out of the spawn before pulling them into the seat,
	-- otherwise the spawn placement fights the sit.
	task.wait(0.2)
	if humanoid.SeatPart == nil and character.Parent then
		chassis.driverSeat:Sit(humanoid)
	end
end

-- Start up ------------------------------------------------------------------

car = build()

if car then
	RunService.Heartbeat:Connect(step)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			seatPlayer(character)
		end)
	end)
	for _, player in Players:GetPlayers() do
		if player.Character then
			task.spawn(seatPlayer, player.Character)
		end
		player.CharacterAdded:Connect(function(character)
			seatPlayer(character)
		end)
	end
end
