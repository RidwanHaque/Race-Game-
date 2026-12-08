--!strict
-- Sends throttle and steer while the local player is in a seat. It sends nothing
-- else and decides nothing: the server clamps the values and owns the motion.
-- Driving keys are read through UserInputService so keyboard and gamepad both work.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local SEND_INTERVAL = 1 / 20

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("CarInput") :: RemoteEvent

local function pressed(keys: { Enum.KeyCode }): boolean
	for _, key in keys do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

local THROTTLE_UP = { Enum.KeyCode.W, Enum.KeyCode.Up }
local THROTTLE_DOWN = { Enum.KeyCode.S, Enum.KeyCode.Down }
local STEER_LEFT = { Enum.KeyCode.A, Enum.KeyCode.Left }
local STEER_RIGHT = { Enum.KeyCode.D, Enum.KeyCode.Right }

local function readAxes(): (number, number)
	local throttle = 0
	if pressed(THROTTLE_UP) then
		throttle += 1
	end
	if pressed(THROTTLE_DOWN) then
		throttle -= 1
	end

	local steer = 0
	if pressed(STEER_LEFT) then
		steer += 1
	end
	if pressed(STEER_RIGHT) then
		steer -= 1
	end
	return throttle, steer
end

local function seated(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsA("Seat")
end

local accumulated = 0
RunService.Heartbeat:Connect(function(delta)
	accumulated += delta
	if accumulated < SEND_INTERVAL then
		return
	end
	accumulated = 0

	if not seated() then
		return
	end
	local throttle, steer = readAxes()
	remote:FireServer(throttle, steer)
end)
