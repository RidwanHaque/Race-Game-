--[[
	Slice A boot.

	One car, one ring, ordered checkpoints, lap counting. No weapons yet — the
	point of this slice is that the driving feels good enough to build on.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CarFactory = require(script.Parent:WaitForChild("CarFactory"))
local CarController = require(script.Parent:WaitForChild("CarController"))
local TrackBuilder = require(script.Parent:WaitForChild("TrackBuilder"))
local CheckpointService = require(script.Parent:WaitForChild("CheckpointService"))

-- The template baseplate would sit under the circuit and catch the hover raycast.
local baseplate = workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate:Destroy()
end
local oldTrack = workspace:FindFirstChild("Track")
if oldTrack then
	oldTrack:Destroy()
end
local oldCar = workspace:FindFirstChild("Car_01")
if oldCar then
	oldCar:Destroy()
end

local track = TrackBuilder.build()

local car = CarFactory.create(
	"Car_01",
	track.startCFrame,
	Color3.fromRGB(36, 92, 200),
	Color3.fromRGB(90, 220, 255)
)

local controller = CarController.new(car)
controller:start()

local raceEvent = Instance.new("RemoteEvent")
raceEvent.Name = "RaceState"
raceEvent.Parent = ReplicatedStorage

local state = {
	laps = 0,
	totalLaps = Config.Race.laps,
	checkpoint = 2,
	speed = 0,
	finished = false,
}

local resetRace

local checkpoints = CheckpointService.new(track.checkpoints, car.model, {
	totalLaps = Config.Race.laps,
	startCFrame = track.startCFrame,
	roadY = track.roadTopY,
	onLap = function(laps)
		state.laps = laps
		car.model:SetAttribute("Laps", laps)
	end,
	onProgress = function(_, nextIndex)
		state.checkpoint = nextIndex
		car.model:SetAttribute("NextCheckpoint", nextIndex)
	end,
	onFinish = function(laps)
		state.finished = true
		state.laps = laps
		car.model:SetAttribute("Finished", true)
		car.model:SetAttribute("Laps", laps)
		-- 0 means "no next gate": a finished race has no next checkpoint.
		car.model:SetAttribute("NextCheckpoint", 0)
		task.delay(Config.Race.restartDelay, function()
			if state.finished then
				resetRace()
			end
		end)
	end,
})

-- Published so the HUD, tests and any future spectator view read one source.
car.model:SetAttribute("Laps", 0)
car.model:SetAttribute("NextCheckpoint", 2)
car.model:SetAttribute("TotalLaps", Config.Race.laps)
car.model:SetAttribute("Finished", false)

resetRace = function()
	state.laps = 0
	state.checkpoint = 2
	state.finished = false
	car.model:SetAttribute("Laps", 0)
	car.model:SetAttribute("NextCheckpoint", 2)
	car.model:SetAttribute("Finished", false)
	checkpoints:reset(track.startCFrame)
	controller:teleport(track.startCFrame)
end

--[[
	Puts a player in the driver seat. The gunner seat stays empty in Slice A;
	role assignment arrives with teams in Slice C.
]]
local function seatPlayer(player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if car.driverSeat.Occupant then
		return
	end
	car.driverSeat:Sit(humanoid)
end

local function onCharacterAdded(player)
	task.wait(0.25)
	seatPlayer(player)
end

local function onPlayerAdded(player)
	if player.Character then
		onCharacterAdded(player)
	end
	player.CharacterAdded:Connect(function()
		onCharacterAdded(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

-- Broadcast at 10 Hz: enough for a smooth HUD, cheap enough not to matter.
-- The same tick puts a car that has left the circuit back on it.
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 0.1 then
		return
	end
	accumulator = 0

	if car.chassis.Position.Y < Config.Vehicle.outOfBoundsY then
		controller:teleport(checkpoints:getRespawnCFrame())
	end

	local look = car.chassis.CFrame.LookVector
	state.speed = car.chassis.AssemblyLinearVelocity:Dot(look)
	car.model:SetAttribute("Speed", math.floor(math.abs(state.speed)))
	raceEvent:FireAllClients(state)
end)
