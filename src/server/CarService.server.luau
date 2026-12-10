--!strict
-- The hover car. The server integrates its position and sets its CFrame each step.
--
-- The car is not welded to the floor: it rides whatever surface is under it. Up
-- is a state, not a constant, which is what lets the same code drive up a ramp,
-- over a hill and around a vertical loop — on the inside of the loop the car's up
-- points at the loop's centre, so "down" is world-up and the ray still finds road.
--
-- The hover height is measured from the hull's own half-height, not guessed, so
-- the belly sits `HoverClearance` above the road instead of floating.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local CAR = Config.Car

local CAR_NAME = "HexTechCar"
local PHASE_ATTR = "RacePhase"
local SPEED_ATTR = "CarSpeed"
-- Longest step the car integrates; anything longer is a hitch, not time to drive.
local MAX_STEP_SECONDS = 1 / 20

type Input = { throttle: number, steer: number, handbrake: boolean, at: number }

type Tune = { maxSpeed: number, acceleration: number, turn: number, grip: number }

type Chassis = {
	model: Model,
	body: BasePart,
	driverSeat: Seat,
	-- The nose, in 3D. A yaw angle cannot point up a vertical loop; this can, and it
	-- is carried around by the same rotation that carries `up` over the road.
	forward: Vector3,
	-- Horizontal-ish velocity in studs/s. Kept separate from the heading so the car
	-- can slide: the nose points where it is steered, the car goes where it is
	-- already going until grip pulls the two together. That difference is drift.
	velocity: Vector3,
	-- The surface normal the car is riding. Rotates with ramps, banks and loops.
	up: Vector3,
	-- Half the hull's thickness, measured once from the mesh.
	halfHeight: number,
	inputs: { [Player]: Input },
	lastPublished: number,
	-- Reused ray filter: the car and every character. Without the characters the
	-- ray hits the driver's own arm (they are welded to the seat) and the car rides
	-- its passenger instead of the road.
	filter: { Instance },
	-- Seconds of unbroken air time: a car that leaves the loop is inverted and
	-- its own `up` points at the sky, so it could never find the floor again.
	airborne: number,
	-- Seconds spent on a surface that is not road. The room floor is right under
	-- the track, so leaving it must be noticed, not waited out.
	offRoad: number,
	-- Where to put the car back after a fall: the last gate it crossed.
	lastCheckpoint: CFrame,
}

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

	-- Anchored: the server owns the CFrame outright. Physics must not also move it,
	-- or the seat weld fights the motion.
	body.Anchored = true
	body.CanCollide = false
	model.PrimaryPart = body

	local driverSeat = model:FindFirstChild("DriverSeat")
	if not (driverSeat and driverSeat:IsA("Seat")) then
		driverSeat = makeSeat(
			model,
			body,
			"DriverSeat",
			CFrame.new(CAR.DriverSeatX, CAR.DriverSeatY, CAR.DriverSeatZ)
		)
	end
	local gunnerSeat = model:FindFirstChild("GunnerSeat")
	if not (gunnerSeat and gunnerSeat:IsA("Seat")) then
		makeSeat(model, body, "GunnerSeat", CFrame.new(0, 2.3, 4.2) * CFrame.Angles(0, math.pi, 0))
	end

	return {
		model = model,
		body = body,
		driverSeat = driverSeat :: Seat,
		-- Travel is opposite the body's +Z: `lookAt` aims local -Z at its target, and
		-- that -Z is the travel direction (and the nose). The chase camera sits on
		-- +Z, which is therefore behind the car.
		forward = -body.CFrame.ZVector,
		velocity = Vector3.zero,
		up = body.CFrame.YVector,
		-- Measured, not assumed: this is the number that decides whether the car
		-- looks like it is hovering above the road.
		halfHeight = body.Size.Y * 0.5,
		inputs = {},
		lastPublished = 0,
		filter = { model },
		airborne = 0,
		offRoad = 0,
		lastCheckpoint = body.CFrame,
	}
end

-- Input ---------------------------------------------------------------------

local car: Chassis? = nil
local remote = ensureRemote()

-- "Put the car here" for the world script: the body's CFrame is only one half of
-- the car's state, and the heading is the other. A bare PivotTo would leave the
-- car pointing (and driving) wherever it was aimed before the track was rebuilt.
local resetEvent: BindableEvent? = nil
do
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local existing = remotes:FindFirstChild("CarReset")
	if existing and existing:IsA("BindableEvent") then
		resetEvent = existing
	else
		local created = Instance.new("BindableEvent")
		created.Name = "CarReset"
		created.Parent = remotes
		resetEvent = created
	end
end

-- Put the car here. `lift` is applied to the model only: a respawn is lifted a
-- little off the gate so it falls onto the road, and the checkpoint it keeps
-- for the next one stays where the gate is.
local function placeAt(cframe: CFrame, lift: number?)
	local chassis = car
	if not chassis then
		return
	end
	local target = if lift then cframe + Vector3.new(0, lift, 0) else cframe
	chassis.model:PivotTo(target)
	-- The start CFrame is built facing down the track, so its +Z is the travel
	-- direction. Taking -Z here aimed the car at the back wall: the first drive
	-- test after the new circuit left the line backwards and fell out of the room.
	chassis.forward = target.ZVector
	chassis.up = target.YVector
	chassis.velocity = Vector3.zero
	chassis.airborne = 0
	chassis.lastCheckpoint = cframe
	table.clear(chassis.inputs)
end

if resetEvent then
	(resetEvent :: BindableEvent).Event:Connect(function(cframe: unknown)
		if typeof(cframe) == "CFrame" then
			placeAt(cframe)
		end
	end)
end

-- Checkpoints, and "put me back": the race service owns which gate the car
-- reached, and a driver can ask for a reset with R.
do
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		-- Created here and fired by the race service. Nothing used to create it, so
		-- the car's checkpoint never moved and every reset went back to the start.
		if not remotes:FindFirstChild("CheckpointHit") then
			local created = Instance.new("BindableEvent")
			created.Name = "CheckpointHit"
			created.Parent = remotes
		end
		local checkpoint = remotes:FindFirstChild("CheckpointHit")
		if checkpoint and checkpoint:IsA("BindableEvent") then
			checkpoint.Event:Connect(function(cframe: unknown)
				local chassis = car
				if chassis and typeof(cframe) == "CFrame" then
					chassis.lastCheckpoint = cframe
				end
			end)
		end

		local existing = remotes:FindFirstChild("CarRespawn")
		local respawn = if existing and existing:IsA("RemoteEvent")
			then existing
			else Instance.new("RemoteEvent")
		if not existing then
			respawn.Name = "CarRespawn"
			respawn.Parent = remotes
		end
		(respawn :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
			local chassis = car
			if not chassis then
				return
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local seat = humanoid and humanoid.SeatPart
			if seat and seat:IsDescendantOf(chassis.model) then
				placeAt(chassis.lastCheckpoint, 2)
			end
		end)
	end
end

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

-- The driver's car-select choice retunes this one car.
local function tuneFor(chassis: Chassis): Tune
	local tune: Tune = { maxSpeed = 1, acceleration = 1, turn = 1, grip = 1 }
	local occupant = chassis.driverSeat.Occupant
	local character = if occupant then occupant.Parent else nil
	local player = character and Players:GetPlayerFromCharacter(character)
	local presetId = player and player:GetAttribute("CarPreset")
	if typeof(presetId) ~= "string" then
		return tune
	end
	for _, preset in Config.Cars do
		if preset.id == presetId then
			return {
				maxSpeed = preset.maxSpeed,
				acceleration = preset.acceleration,
				turn = preset.turn,
				grip = preset.grip,
			}
		end
	end
	return tune
end

-- Motion --------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local TRACK = Config.Track

-- Walls. The car is moved by script, so a barrier is not something physics stops:
-- it is a clamp. The clamp is done in the road's own frame, not the car's: the
-- segment the car is standing on knows where its centreline is, so the car's
-- lateral offset is read directly and pushed back to the widest legal line. A
-- sideways ray from the car was the first attempt and it was wrong: with the car
-- angled at the wall, its own "right" is diagonal, so the measured distance is
-- longer than the real offset and the car got 21 studs off a 22 stud half-width.
local function keepOnRoad(deck: BasePart, chassis: Chassis, ridePosition: Vector3): Vector3
	local allowed = TRACK.Width * 0.5 - TRACK.WallInset
	local localPosition = deck.CFrame:PointToObjectSpace(ridePosition)
	if math.abs(localPosition.X) <= allowed then
		return ridePosition
	end
	local side = if localPosition.X > 0 then 1 else -1
	local lateralAxis = deck.CFrame.XVector
	-- Kill the speed going into the wall; keep the speed along it, so a scrape
	-- slows the car instead of stopping it dead.
	local sideways = chassis.velocity:Dot(lateralAxis)
	if sideways * side > 0 then
		chassis.velocity -= lateralAxis * sideways
	end
	localPosition = Vector3.new(side * allowed, localPosition.Y, localPosition.Z)
	return deck.CFrame:PointToWorldSpace(localPosition)
end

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

	local throttle, steer, handbrake = readInputs(chassis)
	local tune = tuneFor(chassis)

	-- Debug override: drive the car without a keyboard, so motion can be measured
	-- and playtested from the server. Off unless the attribute is set.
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

	-- Where this step wants the car to be. The ground probe has to start there, not
	-- at the current position, or every step snaps the car back under where it
	-- already was and it never moves.
	local moved = body.Position + chassis.velocity * stepSeconds

	-- Surface. The ray follows the car's own up, so it finds the road under an
	-- inverted car inside the loop. It starts a little above the target point and
	-- reaches down past it, which keeps it outside the road when the road rises.
	-- The car and every character: the driver is welded into the seat, so without
	-- this the ray finds their arm and the car rides its passenger.
	local filter = chassis.filter
	table.clear(filter)
	filter[1] = chassis.model
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			filter[#filter + 1] = character
		end
	end
	rayParams.FilterDescendantsInstances = filter
	local reach = body.Size.Y + CAR.GroundReach
	local probe = moved + chassis.up * (chassis.halfHeight + 8)
	local ground = Workspace:Raycast(probe, -chassis.up * reach, rayParams)
	if ground then
		-- Inside the loop the ray can graze the side face of a ribbon segment. That
		-- face's normal points across the track, and following it snaps the car
		-- sideways and stalls it on the loop, so only a surface roughly under the
		-- car counts as road.
		local facing = ground.Normal:Dot(chassis.up)
		if facing < 0.35 then
			ground = nil
		end
	end

	if ground then
		chassis.airborne = 0
	else
		-- Airborne. Long enough in the air means the car has left the road: level
		-- it out and look for the floor along world down. An inverted car's own
		-- `up` points at the sky, so the probe above can never find the floor.
		chassis.airborne += stepSeconds
		if chassis.airborne > 0.35 then
			local level = 1 - math.exp(-3 * stepSeconds)
			local axis = chassis.up:Cross(Vector3.yAxis)
			if axis.Magnitude > 1e-5 then
				local angle = math.acos(math.clamp(chassis.up:Dot(Vector3.yAxis), -1, 1)) * level
				local bend = CFrame.fromAxisAngle(axis.Unit, angle)
				chassis.forward = (bend * chassis.forward).Unit
				chassis.up = (bend * chassis.up).Unit
			end
			local fallProbe = moved + Vector3.new(0, chassis.halfHeight + 8, 0)
			local floorHit = Workspace:Raycast(fallProbe, Vector3.new(0, -reach, 0), rayParams)
			if floorHit and floorHit.Normal.Y > 0.2 then
				ground = floorHit
				chassis.airborne = 0
			end
		end
	end

	-- Off the road. The room floor sits eight studs under the track, so a car that
	-- squeezes past a wall would otherwise keep driving on the floorboards. On a
	-- real road it is on the road; on anything else, it goes back to the last gate.
	if ground and ground.Instance:GetAttribute("RaceRoad") ~= true then
		chassis.offRoad += stepSeconds
		if chassis.offRoad > 1.2 then
			placeAt(chassis.lastCheckpoint, 2)
			return
		end
	else
		chassis.offRoad = 0
	end

	local targetUp = if ground then ground.Normal else chassis.up
	local upAlpha = 1 - math.exp(-CAR.SurfaceFollow * stepSeconds)

	-- Carry the car's frame around the road. The rotation that turns `up` toward
	-- the new surface normal is applied to the nose too, which is what takes the car
	-- up the inside of the loop instead of leaving it pointing at a wall.
	local bendAxis = chassis.up:Cross(targetUp)
	if bendAxis.Magnitude > 1e-5 then
		local bendAngle = math.acos(math.clamp(chassis.up:Dot(targetUp), -1, 1)) * upAlpha
		local bend = CFrame.fromAxisAngle(bendAxis.Unit, bendAngle)
		chassis.forward = bend * chassis.forward
		chassis.up = (bend * chassis.up).Unit
	else
		chassis.up = targetUp
	end

	-- Steering fades in with speed so a parked car does not pivot on the spot,
	-- and the handbrake sharpens the lock so a slide can be held.
	local pace = math.min(chassis.velocity.Magnitude / (CAR.MaxSpeed * tune.maxSpeed), 1)
	local turn = CAR.TurnSpeedFloor + (1 - CAR.TurnSpeedFloor) * pace
	if handbrake then
		turn *= CAR.HandbrakeSteerBoost
	end
	local steerAngle = steer * CAR.TurnRate * tune.turn * turn * stepSeconds
	if math.abs(steerAngle) > 1e-6 then
		chassis.forward = (CFrame.fromAxisAngle(chassis.up, steerAngle) * chassis.forward).Unit
	end

	-- Keep the nose in the surface's plane.
	local forward = chassis.forward - chassis.up * chassis.forward:Dot(chassis.up)
	if forward.Magnitude < 1e-3 then
		forward = chassis.up:Cross(Vector3.xAxis)
		if forward.Magnitude < 1e-3 then
			forward = chassis.up:Cross(Vector3.zAxis)
		end
	end
	forward = forward.Unit
	chassis.forward = forward

	local forwardSpeed = chassis.velocity:Dot(forward)
	local lateral = chassis.velocity - forward * forwardSpeed

	-- A collected Boost multiplies the target speed for a couple of seconds. It is
	-- published by the item service on a clock every server shares.
	local boostUntil = ReplicatedStorage:GetAttribute("BoostUntil")
	local boosting = typeof(boostUntil) == "number" and os.clock() < boostUntil

	-- Speed eases toward the throttle instead of snapping to it.
	-- Set by the item service when a Boost is spent, so the two cannot drift.
	local boostMultiplier = ReplicatedStorage:GetAttribute("BoostMultiplier")
	local topSpeed = CAR.MaxSpeed
		* tune.maxSpeed
		* (if boosting and typeof(boostMultiplier) == "number" then boostMultiplier else 1)
	local targetSpeed = throttle
		* (if throttle >= 0 then topSpeed else CAR.ReverseSpeed)
		* tune.maxSpeed
	if targetSpeed == 0 then
		forwardSpeed = approach(forwardSpeed, 0, CAR.CoastDeceleration * stepSeconds)
	elseif forwardSpeed * targetSpeed < 0 then
		-- Asked for the other direction while still rolling: brake, then pull away.
		forwardSpeed = approach(forwardSpeed, 0, CAR.BrakeDeceleration * stepSeconds)
	else
		local rate = if math.abs(targetSpeed) > math.abs(forwardSpeed)
			then CAR.Acceleration * tune.acceleration
			else CAR.CoastDeceleration
		forwardSpeed = approach(forwardSpeed, targetSpeed, rate * stepSeconds)
	end

	-- Grip pulls the sideways part of the travel back onto the nose. Weaker grip
	-- (handbrake) means the car keeps sliding where it was already pointed.
	-- Only on the ground: in the air, `lateral` also carries the fall, and damping
	-- it every step held the car to a steady 45 studs/s instead of letting gravity
	-- build it up.
	if ground then
		local grip = (if handbrake then CAR.HandbrakeGripRate else CAR.GripRate) * tune.grip
		lateral *= math.exp(-grip * stepSeconds)
	end

	chassis.velocity = forward * forwardSpeed + lateral
	moved = body.Position + chassis.velocity * stepSeconds

	if ground then
		-- Ride the surface: belly `HoverClearance` above the road, along its normal.
		local ridePosition = ground.Position + targetUp * (chassis.halfHeight + CAR.HoverClearance)
		ridePosition = keepOnRoad(ground.Instance, chassis, ridePosition)
		-- `lookAt` aims the CFrame's -Z at the target, so the look target is put ahead
		-- of the car: that makes -Z the travel direction, the nose lead and the chase
		-- camera (which sits on +Z) sit behind. Driving `- forward` here put the
		-- camera in front of the car, and W read as reverse.
		body.CFrame = CFrame.lookAt(ridePosition, ridePosition + forward, chassis.up)
	else
		-- Airborne: keep the line and fall, but not faster than the ground probe can
		-- see: at 20 steps a second a 400 studs/s fall moves 20 studs per step and
		-- the probe reaches 31.
		local falling = chassis.velocity.Y - 220 * stepSeconds
		chassis.velocity += Vector3.new(0, math.max(falling, -400) - chassis.velocity.Y, 0)
		body.CFrame = CFrame.lookAt(moved, moved + forward, chassis.up)
	end

	-- Out of the room: back to the last gate. Without this one bad exit from
	-- the loop is a free fall to nowhere for the rest of the match.
	if body.Position.Y < CAR.FallResetY then
		placeAt(chassis.lastCheckpoint, 2)
	end

	-- At 10 Hz, not every frame: a client reading this sees stale or dropped values
	-- when it is rewritten 60 times a second, which showed up as a gauge flickering
	-- between full speed and zero.
	local now = os.clock()
	if now - chassis.lastPublished >= 0.1 then
		chassis.lastPublished = now
		-- Speed along the surface, not through the air: velocity in a fall includes
		-- gravity, which showed 600+ km/h on the gauge the moment a car left a ramp.
		local ground_velocity = chassis.velocity - chassis.up * chassis.velocity:Dot(chassis.up)
		ReplicatedStorage:SetAttribute(SPEED_ATTR, ground_velocity.Magnitude * 3.6)
	end
end

-- Start up ------------------------------------------------------------------
-- Seating is the lobby's job: a player walks around the lobby until the race
-- starts, and only then is put in a seat. Seating here as well would pull them
-- into the car the moment the room loads, which is not a lobby.

car = build()

if car then
	RunService.Heartbeat:Connect(step)
	-- The world may have moved the car onto the start line before this script ran,
	-- so take the heading from wherever it actually is.
	local function syncToBody()
		local chassis = car
		if chassis and chassis.velocity.Magnitude < 0.5 then
			chassis.forward = -chassis.body.CFrame.ZVector
			chassis.up = chassis.body.CFrame.YVector
		end
	end
	if ReplicatedStorage:GetAttribute("TrackReady") == true then
		syncToBody()
	else
		local connection: RBXScriptConnection? = nil
		connection = ReplicatedStorage:GetAttributeChangedSignal("TrackReady"):Connect(function()
			syncToBody()
			if connection then
				connection:Disconnect()
			end
		end)
	end
end
