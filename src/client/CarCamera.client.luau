--!strict
-- Chase camera for the hover car, plus a first-person toggle.
--
-- Roblox's default camera locks onto the seat and snaps around; this replaces it
-- while the player is in the car and hands control back the moment they leave.
-- The feel is a smoothed chase rig: the camera eases toward a point behind the car
-- rather than being welded to it, so the car pulls away under acceleration and
-- settles back, and FOV widens with speed for a sense of pace.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CAR_NAME = "HexTechCar"

-- Studs and response rates (1/seconds). Higher response = less lag.
-- Fixed distance: the camera does not pull back with speed. A camera that
-- retreats as the car accelerates reads as "too far away" at top speed. The
-- offsets are a fraction of the car's own length, so the framing does not depend
-- on how large the imported mesh happens to be.
-- At toy scale the car is 15 studs long, so a chase camera one car-length back is
-- practically inside the boot. These are multiples of the car's length: far enough
-- to read the road ahead, high enough to see over the ramps.
local CHASE_DISTANCE = 1.7
local CHASE_HEIGHT = 0.85
local LOOK_AHEAD = 13
local LOOK_HEIGHT = 2.6
-- The smoothing alone would trail a 75 stud/s car by roughly speed/response
-- studs (16 or so), which read as "the camera is miles away at full speed". The
-- frame is fed forward by its own velocity, so only the wobble is smoothed and
-- the distance stays put.
local POSITION_RESPONSE = 5.5
local AIM_RESPONSE = 7
local FIRST_PERSON_RESPONSE = 22
-- Above the seat by the avatar's seated eye height (root to head centre, plus a
-- little). Lower than this and the eye sits inside the bodywork.
local FIRST_PERSON_EYE = 2.55

local BASE_FOV = 66
local SPEED_FOV_GAIN = 9
local FIRST_PERSON_FOV = 78
local FOV_RESPONSE = 3

local CHASE = "chase"
local FIRST_PERSON = "first person"

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local mode = CHASE
-- Debug hatch, same shape as CarDebugThrottle: set the attribute to force a mode
-- so a playtest can be scripted without pressing keys.
local MODE_ATTR = "CarCameraMode"
local initialized = false
local smoothedPosition = Vector3.zero
local smoothedLook = Vector3.zero
local currentFov = BASE_FOV
local ownsCamera = false
local lastBodyPosition: Vector3? = nil
local lastStepDelta = 0
local carVelocity = Vector3.zero

local function carModel(): Model?
	local cars = Workspace:FindFirstChild("Cars")
	local model = cars and cars:FindFirstChild(CAR_NAME)
	if model and model:IsA("Model") then
		return model
	end
	return nil
end

local function bodyOf(model: Model): BasePart?
	return model:FindFirstChildWhichIsA("MeshPart", true)
end

local function seatedInCar(model: Model): (boolean, Seat?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat and seat:IsA("Seat") and seat:IsDescendantOf(model) then
		return true, seat
	end
	return false, nil
end

-- Roblox hides the avatar for its own first-person view; a scripted camera has to
-- do it by hand or the player's own head fills the screen.
local function setCharacterHidden(hidden: boolean)
	local character = player.Character
	if not character then
		return
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function speedKmh(): number
	local speed = ReplicatedStorage:GetAttribute("CarSpeed")
	return if type(speed) == "number" then speed else 0
end

local function release()
	lastBodyPosition = nil
	carVelocity = Vector3.zero
	if ownsCamera then
		setCharacterHidden(false)
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = BASE_FOV
		ownsCamera = false
	end
	initialized = false
end

local function update(delta: number)
	local model = carModel()
	if not model then
		release()
		return
	end
	local seated, seat = seatedInCar(model)
	local body = bodyOf(model)
	if not (seated and seat and body) then
		release()
		return
	end

	if not ownsCamera then
		camera.CameraType = Enum.CameraType.Scriptable
		ownsCamera = true
	end

	local forced = ReplicatedStorage:GetAttribute(MODE_ATTR)
	if forced == "first" then
		mode = FIRST_PERSON
	elseif forced == "chase" then
		mode = CHASE
	end

	local bodyCFrame = body.CFrame
	-- The nose is the body's -Z, so "behind" is +Z in car space.
	local forward = -bodyCFrame.ZVector
	local speed = speedKmh()
	local pace = math.min(speed / 270, 1)

	local targetPosition: Vector3
	local targetLook: Vector3
	local response: number
	local targetFov: number

	if mode == FIRST_PERSON then
		local eye = seat.CFrame * CFrame.new(0, FIRST_PERSON_EYE, -1.2)
		targetPosition = eye.Position
		targetLook = targetPosition + forward * 30 + Vector3.new(0, 0.4, 0)
		response = FIRST_PERSON_RESPONSE
		targetFov = FIRST_PERSON_FOV
	else
		local length = body.Size.Z
		targetPosition = bodyCFrame:PointToWorldSpace(
			Vector3.new(0, length * CHASE_HEIGHT, length * CHASE_DISTANCE)
		)
		targetLook = bodyCFrame:PointToWorldSpace(
			Vector3.new(0, LOOK_HEIGHT, -LOOK_AHEAD * (0.6 + pace * 0.6))
		)
		response = POSITION_RESPONSE
		targetFov = BASE_FOV + pace * SPEED_FOV_GAIN
	end

	-- Velocity of the car as the client sees it, for feed-forward. The body is moved
	-- by the server, so measure it rather than trusting a physics velocity.
	-- Short gaps (two steps inside one frame) report a velocity of near zero and
	-- would drag the feed-forward around, so only whole frames are measured.
	if lastBodyPosition and lastStepDelta > 1 / 240 then
		local measured = (bodyCFrame.Position - lastBodyPosition) / lastStepDelta
		if measured.Magnitude < 400 then
			carVelocity = carVelocity:Lerp(measured, 0.35)
		end
	end
	lastBodyPosition = bodyCFrame.Position

	if not initialized then
		smoothedPosition = targetPosition
		smoothedLook = targetLook
		currentFov = targetFov
		initialized = true
	else
		local alpha = 1 - math.exp(-response * delta)
		local lead = carVelocity / response
		smoothedPosition = smoothedPosition:Lerp(targetPosition + lead, alpha)
		local aimAlpha = 1 - math.exp(-AIM_RESPONSE * delta)
		smoothedLook = smoothedLook:Lerp(targetLook, aimAlpha)
		local fovAlpha = 1 - math.exp(-FOV_RESPONSE * delta)
		currentFov = currentFov + (targetFov - currentFov) * fovAlpha
	end

	if (smoothedLook - smoothedPosition).Magnitude > 0.1 then
		camera.CFrame = CFrame.lookAt(smoothedPosition, smoothedLook)
	end
	camera.FieldOfView = currentFov
	setCharacterHidden(mode == FIRST_PERSON)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		mode = if mode == CHASE then FIRST_PERSON else CHASE
		initialized = false
	end
end)

RunService:BindToRenderStep("CarCamera", Enum.RenderPriority.Camera.Value + 1, function(delta)
	lastStepDelta = delta
	update(delta)
end)
