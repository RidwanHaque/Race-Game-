--!strict
-- Lobby, map vote, car select, then the race.
--
-- The whole match is a small state machine published as attributes so any client
-- can render it without a chatty protocol:
--   GamePhase = Lobby | Vote | CarSelect | Race
--   PhaseEndsAt = server time the current phase closes
--   MapIndex, VoteCount1..N, and per-player Vote / CarPreset
--
-- The server owns the clock. A client press is a request, never a decision: votes
-- are counted here, the map is chosen here, and only here is anyone teleported.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any

local PHASE_ATTR = "GamePhase"
local ENDS_ATTR = "PhaseEndsAt"
local VOTE_SECONDS = 20
local CAR_SECONDS = 16

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local action = remotes:FindFirstChild("LobbyAction")
if not (action and action:IsA("RemoteEvent")) then
	local created = Instance.new("RemoteEvent")
	created.Name = "LobbyAction"
	created.Parent = remotes
	action = created
end
local lobbyAction = action :: RemoteEvent

local playRequested = false
local votes: { [number]: number } = {}
local phase = "Lobby"

local function setPhase(nextPhase: string, seconds: number?)
	phase = nextPhase
	ReplicatedStorage:SetAttribute(PHASE_ATTR, nextPhase)
	ReplicatedStorage:SetAttribute(
		ENDS_ATTR,
		if seconds then Workspace:GetServerTimeNow() + seconds else 0
	)
end

local function resetVotes()
	votes = {}
	for index = 1, #Config.Maps do
		votes[index] = 0
		ReplicatedStorage:SetAttribute(`VoteCount{index}`, 0)
	end
end

local function clearPlayerChoice(player: Player)
	player:SetAttribute("Vote", 0)
end

local function carModel(): Model?
	local cars = Workspace:FindFirstChild("Cars")
	local model = cars and cars:FindFirstChild("HexTechCar")
	return if model and model:IsA("Model") then model else nil
end

local function seatFor(role: string): Seat?
	local model = carModel()
	local seat = model and model:FindFirstChild(role)
	return if seat and seat:IsA("Seat") then seat else nil
end

-- Put a player in the car. Everybody else keeps walking around the lobby while a
-- solo test runs; a second player takes the gunner seat.
local function sendToCar(player: Player, role: string?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and humanoid) then
		return
	end
	local wanted = if role then seatFor(role) else nil
	if not wanted then
		local driver = seatFor("DriverSeat")
		if driver and driver.Occupant == nil then
			wanted = driver
		else
			wanted = seatFor("GunnerSeat")
		end
	end
	if not wanted then
		return
	end
	character:SetAttribute("InLobby", false)
	wanted:Sit(humanoid)
	-- A respawned character can still be settling when the seat is offered, and the
	-- sit then fails silently. Retry briefly rather than leaving a racer standing.
	for _ = 1, 3 do
		if humanoid.SeatPart == wanted then
			break
		end
		task.wait(0.2)
		wanted:Sit(humanoid)
	end
end

local function sendToLobby(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
		-- One frame between unseating and the teleport: the seat weld is still
		-- attached for that frame, and pivoting the character drags the car out of
		-- the circuit and onto the spawn pad with them.
		task.wait(0.1)
	end
	character:SetAttribute("InLobby", true)
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
	end
end

local function winner(): number
	local best, bestCount = 1, -1
	for index = 1, #Config.Maps do
		local count = votes[index] or 0
		if count > bestCount then
			best, bestCount = index, count
		end
	end
	return best
end

-- Requests ------------------------------------------------------------------

lobbyAction.OnServerEvent:Connect(function(player: Player, kind: unknown, value: unknown)
	if typeof(kind) ~= "string" then
		return
	end

	if kind == "play" and phase == "Lobby" then
		playRequested = true
		return
	end

	if kind == "vote" and phase == "Vote" then
		local index = tonumber(value)
		if not index or index < 1 or index > #Config.Maps then
			return
		end
		local previous = player:GetAttribute("Vote")
		if typeof(previous) == "number" and previous >= 1 and previous <= #Config.Maps then
			votes[previous] = math.max(0, (votes[previous] or 0) - 1)
		end
		votes[index] = (votes[index] or 0) + 1
		player:SetAttribute("Vote", index)
		for i = 1, #Config.Maps do
			ReplicatedStorage:SetAttribute(`VoteCount{i}`, votes[i] or 0)
		end
		return
	end

	if kind == "car" and phase == "CarSelect" then
		local id = tostring(value)
		for _, preset in Config.Cars do
			if preset.id == id then
				player:SetAttribute("CarPreset", preset.id)
				return
			end
		end
	end
end)

-- Match loop ----------------------------------------------------------------

local function waitForPlay()
	while not playRequested do
		task.wait(0.25)
	end
	playRequested = false
end

local function sendToLobbyAll()
	for _, player in Players:GetPlayers() do
		sendToLobby(player)
	end
	-- Park the car back on the line. The lobby is a place to walk around, not a
	-- parking space for a race car, and the next race starts from a known point.
	local startFrame = ReplicatedStorage:GetAttribute("StartCFrame")
	local remoteFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local resetEvent = remoteFolder and remoteFolder:FindFirstChild("CarReset")
	if typeof(startFrame) == "CFrame" and resetEvent and resetEvent:IsA("BindableEvent") then
		resetEvent:Fire(startFrame)
	end
end

task.spawn(function()
	while true do
		setPhase("Lobby")
		ReplicatedStorage:SetAttribute("RaceArmed", false)
		resetVotes()
		for _, player in Players:GetPlayers() do
			clearPlayerChoice(player)
			player:SetAttribute("CarPreset", Config.Cars[1].id)
			player:SetAttribute("InLobby", true)
			sendToLobby(player)
		end

		waitForPlay()

		setPhase("Vote", VOTE_SECONDS)
		task.wait(VOTE_SECONDS)

		local chosen = winner()
		ReplicatedStorage:SetAttribute("MapIndex", chosen)
		task.wait(0.4)

		setPhase("CarSelect", CAR_SECONDS)
		task.wait(CAR_SECONDS)

		setPhase("Race")
		for _, player in Players:GetPlayers() do
			sendToCar(player)
		end
		ReplicatedStorage:SetAttribute("RaceArmed", true)

		-- RaceService owns the countdown and the finish.
		repeat
			task.wait(0.4)
		until ReplicatedStorage:GetAttribute("RacePhase") == "Finished"

		task.wait(Config.RestartDelaySeconds)
		sendToLobbyAll()
		ReplicatedStorage:SetAttribute("RaceArmed", false)
	end
end)

Players.PlayerAdded:Connect(function(player: Player)
	player:SetAttribute("InLobby", true)
	player:SetAttribute("Vote", 0)
	player:SetAttribute("CarPreset", Config.Cars[1].id)
	-- A respawn during a race goes back into the car; in the lobby, they walk.
	player.CharacterAdded:Connect(function(_character: Model)
		if phase == "Race" then
			task.wait(0.4)
			sendToCar(player)
		end
	end)
end)

for _, player in Players:GetPlayers() do
	player:SetAttribute("InLobby", true)
	player:SetAttribute("Vote", 0)
	player:SetAttribute("CarPreset", Config.Cars[1].id)
end

setPhase("Lobby")
