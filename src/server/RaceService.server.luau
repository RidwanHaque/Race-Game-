--!strict
-- Owns the race. Every authoritative decision lives here: the phase, who is on
-- which lap, and who finished. Clients only read attributes off ReplicatedStorage
-- and their own Player, never write them.
--
-- There are no RemoteEvents yet on purpose. Attributes replicate this state for
-- free and cannot be spoofed by a client; a remote earns its place when the gunner
-- starts sending inputs, and then it gets validated in one place at the top.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local RaceState = require(Shared:WaitForChild("RaceState") :: ModuleScript) :: any
-- Direct child access, not WaitForChild: it resolves through the Rojo sourcemap,
-- so the checker keeps Checkpoints' exported Progress type instead of `any`.
local Checkpoints = require(script.Parent.Checkpoints)

local TAG = "RaceCheckpoint"
local PHASE_ATTR = "RacePhase"
local COUNTDOWN_ATTR = "RaceCountdown"
local START_ATTR = "RaceStartTime"
local LAP_ATTR = "Lap"
local PROGRESS_ATTR = "LapProgress"
local PLACE_ATTR = "Place"
local INTEGRITY_ATTR = "Integrity"
local FINISHED_ATTR = "Finished"

local state = RaceState.new()
local progress: { [Player]: Checkpoints.Progress } = {}
local gates: { BasePart } = {}

-- State ---------------------------------------------------------------------

local function publishPhase()
	ReplicatedStorage:SetAttribute(PHASE_ATTR, state:get())
end

local function resetPlayer(player: Player)
	progress[player] = Checkpoints.newProgress()
	player:SetAttribute(LAP_ATTR, 1)
	player:SetAttribute(PROGRESS_ATTR, 0)
	player:SetAttribute(PLACE_ATTR, 0)
	player:SetAttribute(INTEGRITY_ATTR, 100)
	player:SetAttribute(FINISHED_ATTR, false)
end

local function activePlayers(): { Player }
	local list: { Player } = {}
	for player in progress do
		if player.Parent then
			table.insert(list, player)
		end
	end
	return list
end

local function allFinished(): boolean
	for _, player in activePlayers() do
		local entry = progress[player]
		if not entry.finished then
			return false
		end
	end
	return true
end

-- Ranks racers by lap, then by how far around the lap they are. Ties keep a
-- stable order by name so the HUD does not flicker between equal racers.
local function refreshPlaces()
	local racers = activePlayers()
	table.sort(racers, function(a: Player, b: Player): boolean
		local pa, pb = progress[a], progress[b]
		if pa.lap ~= pb.lap then
			return pa.lap > pb.lap
		end
		if pa.next ~= pb.next then
			return pa.next > pb.next
		end
		return a.Name < b.Name
	end)
	for index, player in racers do
		player:SetAttribute(PLACE_ATTR, index)
	end
end

-- Gates ---------------------------------------------------------------------

local function collectGates(): { BasePart }
	local parts: { BasePart } = {}
	for _, gate in CollectionService:GetTagged(TAG) do
		if gate:IsA("BasePart") then
			table.insert(parts, gate)
		end
	end
	table.sort(parts, function(a, b)
		local orderA = tonumber(a:GetAttribute("Order")) or 0
		local orderB = tonumber(b:GetAttribute("Order")) or 0
		return orderA < orderB
	end)
	return parts
end

-- Who made this crossing? The racer is a car, not a character, so a hit on the car
-- resolves through its driver seat: the driver is the one earning the checkpoint.
local function playerFromHit(hit: BasePart): Player?
	local model: Instance? = hit:FindFirstAncestorOfClass("Model")
	while model do
		local character = Players:GetPlayerFromCharacter(model)
		if character then
			return character
		end
		local seat = model:FindFirstChild("DriverSeat")
		if seat and seat:IsA("Seat") then
			local occupant = seat.Occupant
			local body = occupant and occupant.Parent
			local driver = body and Players:GetPlayerFromCharacter(body)
			if driver then
				return driver
			end
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

-- Tell the car service where the car last crossed, so a fall can be undone.
local function publishCheckpoint(cframe: CFrame)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local event = remotes and remotes:FindFirstChild("CheckpointHit")
	if event and event:IsA("BindableEvent") then
		event:Fire(cframe)
	end
end

local function onGateTouched(gate: BasePart, hit: BasePart)
	if state:get() ~= "Racing" then
		return
	end
	local order = tonumber(gate:GetAttribute("Order"))
	if not order then
		return
	end
	do
		local player = playerFromHit(hit)
		if player then
			local entry = progress[player]
			if entry then
				local accepted, finishedNow = Checkpoints.touch(
					entry,
					order,
					#gates,
					Config.Laps,
					os.clock(),
					Config.CheckpointCooldownSeconds
				)
				if accepted then
					publishCheckpoint(gate.CFrame)
					player:SetAttribute(LAP_ATTR, math.min(entry.lap, Config.Laps))
					player:SetAttribute(PROGRESS_ATTR, Checkpoints.lapFraction(entry, #gates))
					-- Integrity is deliberately untouched here: it only moves when a weapon
					-- lands (slice 2). Filling the bar from lap progress would make the HUD
					-- look damaged for a rule that does not exist yet.
					refreshPlaces()
					if finishedNow then
						player:SetAttribute(FINISHED_ATTR, true)
					end
				end
			end
			return
		end
	end
end

local function wireGate(gate: Instance)
	if not gate:IsA("BasePart") then
		return
	end
	gate.Touched:Connect(function(hit)
		onGateTouched(gate, hit)
	end)
end

local function carBody(): BasePart?
	local cars = Workspace:FindFirstChild("Cars")
	local model = cars and cars:FindFirstChild("HexTechCar")
	return if model then model:FindFirstChildWhichIsA("MeshPart", true) else nil
end

-- Touched does not fire reliably for an anchored, non-collidable hull, so the gates
-- are also polled. The order check and the per-checkpoint cooldown in
-- Checkpoints.touch mean this cannot double-count a crossing.
task.spawn(function()
	while true do
		task.wait(0.1)
		if state:get() == "Racing" then
			local body = carBody()
			if body then
				for _, gate in CollectionService:GetTagged(TAG) do
					if gate:IsA("BasePart") and gate.Parent then
						local offset = gate.CFrame:PointToObjectSpace(body.Position)
						if
							math.abs(offset.X) < gate.Size.X * 0.5
							and math.abs(offset.Y) < 12
							and math.abs(offset.Z) < 5
						then
							onGateTouched(gate, body)
						end
					end
				end
			end
		end
	end
end)

-- Race loop -----------------------------------------------------------------

local function runRaceLoop()
	while true do
		state:go("Lobby")
		publishPhase()
		for player in progress do
			resetPlayer(player)
		end
		refreshPlaces()

		while #activePlayers() < Config.MinPlayers do
			task.wait(0.5)
		end
		-- The lobby owns when a race may begin: without this the countdown would
		-- start while everybody is still in the lobby voting on a map.
		while ReplicatedStorage:GetAttribute("RaceArmed") ~= true do
			task.wait(0.25)
		end
		-- Consume the arm. The lobby sets this once per match, but both loops wait
		-- on their own restart timer, so a stale true would arm a race nobody
		-- asked for while the lobby is still handing people back their characters.
		ReplicatedStorage:SetAttribute("RaceArmed", false)

		-- Every race starts on the line, not wherever the last one stopped.
		local startFrame = ReplicatedStorage:GetAttribute("StartCFrame")
		if typeof(startFrame) == "CFrame" then
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local reset = remotes and remotes:FindFirstChild("CarReset")
			if reset and reset:IsA("BindableEvent") then
				reset:Fire(startFrame)
			end
		end
		task.wait(1)

		state:go("Countdown")
		publishPhase()
		for second = Config.CountdownSeconds, 1, -1 do
			if state:get() ~= "Countdown" then
				break
			end
			ReplicatedStorage:SetAttribute(COUNTDOWN_ATTR, second)
			task.wait(1)
		end
		if state:get() ~= "Countdown" then
			continue
		end

		ReplicatedStorage:SetAttribute(COUNTDOWN_ATTR, 0)
		ReplicatedStorage:SetAttribute(START_ATTR, Workspace:GetServerTimeNow())
		state:go("Racing")
		publishPhase()

		-- Testable: an attribute overrides the config, so a long race can be
		-- shortened to watch the finish and the return to the lobby.
		local override = ReplicatedStorage:GetAttribute("RaceSecondsOverride")
		local raceSeconds = if typeof(override) == "number" then override else Config.RaceSeconds
		local racingSince = os.clock()
		while state:get() == "Racing" do
			if allFinished() then
				state:go("Finished")
				publishPhase()
				break
			end
			-- The race also ends on the clock. Without it a racer who never
			-- crosses the line leaves the lobby waiting on "Finished" forever,
			-- and nobody can vote again or get back to the lobby at all.
			if os.clock() - racingSince >= raceSeconds then
				for _, player in activePlayers() do
					local entry = progress[player]
					if entry then
						entry.finished = true
					end
					player:SetAttribute(FINISHED_ATTR, true)
				end
				state:go("Finished")
				publishPhase()
				break
			end
			refreshPlaces()
			task.wait(Config.RankRefreshSeconds)
		end

		task.wait(Config.RestartDelaySeconds)
	end
end

-- Start up ------------------------------------------------------------------

Players.PlayerAdded:Connect(function(player)
	resetPlayer(player)
	refreshPlaces()
end)

Players.PlayerRemoving:Connect(function(player)
	progress[player] = nil :: any
	refreshPlaces()
end)

for _, player in Players:GetPlayers() do
	resetPlayer(player)
end

gates = collectGates()
for _, gate in gates do
	wireGate(gate)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(function(gate)
	wireGate(gate)
	gates = collectGates()
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function()
	gates = collectGates()
end)

publishPhase()
task.spawn(runRaceLoop)
