--!strict
-- Reads replicated state and writes the HUD. It never decides anything: phase,
-- lap, place and integrity all come from the server as attributes, so a client
-- that edits its own copy of these values changes nothing that matters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local HudBinder = require(script.Parent:WaitForChild("HudBinder") :: ModuleScript) :: any

local PHASE_ATTR = "RacePhase"
local START_ATTR = "RaceStartTime"

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("RaceUI", 30) :: ScreenGui?
if not gui then
	warn("RaceClient: RaceUI never reached PlayerGui; HUD binding skipped")
	return
end

local hud = HudBinder.new(gui)

local function numberAttr(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function stringAttr(instance: Instance, name: string, fallback: string): string
	local value = instance:GetAttribute(name)
	return if typeof(value) == "string" then value else fallback
end

local function applyRaceState()
	local phase = stringAttr(ReplicatedStorage, PHASE_ATTR, "Lobby")
	hud:setVisible(phase == "Countdown" or phase == "Racing" or phase == "Finished")
	if phase == "Racing" then
		-- Slice 1 has no boost meter yet: show the ready state it will start from.
		hud:setBoost(1, "READY")
	elseif phase == "Finished" then
		hud:setBoost(0, "DONE")
	else
		hud:setBoost(0, "READY")
	end
end

local function applyPlayerState()
	local item = player:GetAttribute("Item")
	hud:setItem(if typeof(item) == "string" then item else nil)
	hud:setLap(numberAttr(player, "Lap", 1), Config.Laps)
	hud:setLapProgress(numberAttr(player, "LapProgress", 0))
	hud:setPlace(numberAttr(player, "Place", 0), #Players:GetPlayers())
	hud:setIntegrity(numberAttr(player, "Integrity", 100))
	if player:GetAttribute("Finished") == true then
		hud:setBoost(1, "DONE")
	end
end

-- A moving part's replicated velocity reads 0 on most frames, because the client
-- only sees a new CFrame when the server sends one. Measuring over a short window
-- of positions gives a steady number instead of a 0/full-speed flicker.
local SPEED_WINDOW_SECONDS = 0.3
type SpeedSample = { at: number, position: Vector3 }
local speedHistory: { SpeedSample } = {}

local function movingPart(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- In a seat the car is what is moving, and the seated Humanoid's own velocity
	-- stays near zero, so read the seat's assembly instead of the character's.
	local seat = humanoid and humanoid.SeatPart
	if seat then
		return seat
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function currentSpeedKmh(): number
	local part = movingPart()
	if not part then
		speedHistory = {}
		return 0
	end

	-- While seated, the server's own reading of the car wins: it is exact, where a
	-- client can only infer speed from replicated positions.
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		local published = ReplicatedStorage:GetAttribute("CarSpeed")
		if typeof(published) == "number" then
			return published
		end
	end

	local now = os.clock()
	table.insert(speedHistory, { at = now, position = part.Position })
	while #speedHistory > 1 and now - speedHistory[1].at > SPEED_WINDOW_SECONDS do
		table.remove(speedHistory, 1)
	end

	local oldest = speedHistory[1]
	local span = now - oldest.at
	if span < 0.05 then
		return 0
	end
	return ((part.Position - oldest.position).Magnitude / span) * 3.6
end

local function raceTimeSeconds(): number?
	local startedAt = ReplicatedStorage:GetAttribute(START_ATTR)
	if typeof(startedAt) ~= "number" or startedAt <= 0 then
		return nil
	end
	return Workspace:GetServerTimeNow() - startedAt
end

applyRaceState()
applyPlayerState()

player.AttributeChanged:Connect(function()
	applyPlayerState()
end)
ReplicatedStorage:GetAttributeChangedSignal(PHASE_ATTR):Connect(applyRaceState)

-- E spends the collected item. The server decides whether that is allowed, so
-- this only sends the request.
local UserInputService = game:GetService("UserInputService")
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode ~= Enum.KeyCode.E then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (humanoid and humanoid.SeatPart) then
		return
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local useItem = remotes and remotes:FindFirstChild("UseItem")
	if useItem and useItem:IsA("RemoteEvent") then
		useItem:FireServer()
	end
end)

-- One shared tick for the fast-moving readouts; state changes come from signals.
local accumulated = 0
RunService.Heartbeat:Connect(function(delta)
	accumulated += delta
	if accumulated < 0.1 then
		return
	end
	accumulated = 0

	hud:setSpeed(currentSpeedKmh())
	local seconds = raceTimeSeconds()
	if seconds then
		hud:setTime(seconds)
	end
end)
