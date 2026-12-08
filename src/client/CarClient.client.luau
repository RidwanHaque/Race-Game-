--!strict
-- Sends throttle, steer and handbrake while the local player is in a seat. It
-- sends nothing else and decides nothing: the server clamps the values and owns
-- the motion. Keys are read through UserInputService so keyboard and gamepad both
-- work. Shift is the handbrake, which is what makes the car slide.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local SEND_INTERVAL = 1 / 20

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("CarInput") :: RemoteEvent
-- Put the car back on the last gate. Only fires while seated; the server
-- checks the sender is in the car before moving anything.
local respawn = remotes:WaitForChild("CarRespawn", 10) :: RemoteEvent?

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
-- Not Space: Roblox jumps with Space, and a jump while seated throws you out of
-- the car, so holding it to drift also ejected the driver.
local HANDBRAKE = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }

local function readAxes(): (number, number, boolean)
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
	return throttle, steer, pressed(HANDBRAKE)
end

local function seated(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsA("Seat")
end

-- Space means jump to the engine. While driving it does nothing but eject the
-- driver, so swallow it and keep the humanoid's jump off for the whole session.
local function blockJump()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.R and respawn and seated() then
		respawn:FireServer()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space then
		for _, h in player.Character:GetChildren() do
			if h:IsA("Humanoid") then
				h:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
			end
		end
	end
end)

player.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
end)
if player.Character then
	blockJump()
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
	local throttle, steer, handbrake = readAxes()
	remote:FireServer(throttle, steer, handbrake)
end)
