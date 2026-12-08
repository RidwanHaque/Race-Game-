--[[
	Slice A HUD: lap counter, speed, and which gate is next.

	Built in code so it survives a Rojo sync without any art dependency. The
	UI-Style-Guide pass in Slice D replaces the placeholder type and colours.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local raceEvent = ReplicatedStorage:WaitForChild("RaceState")

local gui = Instance.new("ScreenGui")
gui.Name = "RaceHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local function makeLabel(name, position, size, textSize, color, alignment)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color
	label.TextSize = textSize
	label.Position = position
	label.Size = size
	label.TextXAlignment = alignment or Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = gui
	return label
end

local lapLabel = makeLabel(
	"Lap",
	UDim2.new(0, 28, 1, -96),
	UDim2.fromOffset(340, 40),
	32,
	Color3.fromRGB(255, 255, 255)
)

local speedLabel = makeLabel(
	"Speed",
	UDim2.new(0, 28, 1, -56),
	UDim2.fromOffset(340, 28),
	22,
	Color3.fromRGB(140, 220, 255)
)

local gateLabel = makeLabel(
	"Gate",
	UDim2.new(1, -368, 1, -56),
	UDim2.fromOffset(340, 28),
	18,
	Color3.fromRGB(150, 156, 176),
	Enum.TextXAlignment.Right
)

local banner = makeLabel(
	"Banner",
	UDim2.new(0.5, -300, 0, 96),
	UDim2.fromOffset(600, 64),
	44,
	Color3.fromRGB(255, 255, 255),
	Enum.TextXAlignment.Center
)
banner.Text = ""
banner.TextTransparency = 1

local lastLaps = 0
local finishShown = false

raceEvent.OnClientEvent:Connect(function(state)
	if not state.finished and finishShown then
		finishShown = false
		lastLaps = 0
		banner.Text = ""
		banner.TextTransparency = 1
	end

	if state.finished then
		lapLabel.Text = string.format("LAP %d / %d", state.totalLaps, state.totalLaps)
		speedLabel.Text = string.format("%d KM/H", math.floor(math.abs(state.speed) * 1.9))
		gateLabel.Text = "FINISHED"
		if not finishShown then
			finishShown = true
			banner.Text = "FINISH"
			banner.TextTransparency = 0
		end
		return
	end

	local displayLap = math.min(state.laps + 1, state.totalLaps)
	lapLabel.Text = string.format("LAP %d / %d", displayLap, state.totalLaps)
	speedLabel.Text = string.format("%d KM/H", math.floor(math.abs(state.speed) * 1.9))
	gateLabel.Text = string.format("GATE %d", state.checkpoint)

	if state.laps > lastLaps then
		lastLaps = state.laps
		banner.Text = string.format("LAP %d", math.min(state.laps, state.totalLaps))
		banner.TextTransparency = 0
		task.delay(1.2, function()
			if not finishShown then
				banner.TextTransparency = 1
			end
		end)
	end
end)
