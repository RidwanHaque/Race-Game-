--!strict
-- Item crates: rows of them along the circuit, collected by driving through, and
-- spent by the gunner.
--
-- Collection is server-authoritative: a crate only gives anything when a car part
-- touches it, and the item lands on the *driver's* player attribute so any client
-- can render it. Using it asks for permission with a remote, which is checked
-- here: the player must be in the car, and (when a gunner exists) the gunner is
-- the one who fires.
--
-- Item effects are deliberately shallow for this slice: Boost raises the car's
-- target speed for a couple of seconds, Bolt fires a visible projectile, Shield
-- wraps the car in a bubble. They exist so the loop is playable end to end; the
-- weapon slice will give Bolt a real payload.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any

local ITEM_TAG = "RaceItem"
local BOOST_SECONDS = 2.5
local BOOST_MULTIPLIER = 1.7
local SHIELD_SECONDS = 6

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local useRemote = remotes:FindFirstChild("UseItem")
if not (useRemote and useRemote:IsA("RemoteEvent")) then
	local created = Instance.new("RemoteEvent")
	created.Name = "UseItem"
	created.Parent = remotes
	useRemote = created
end

local function carModel(): Model?
	local cars = Workspace:FindFirstChild("Cars")
	local model = cars and cars:FindFirstChild("HexTechCar")
	return if model and model:IsA("Model") then model else nil
end

local function driverPlayer(): Player?
	local model = carModel()
	local seat = model and model:FindFirstChild("DriverSeat")
	local occupant = seat and (seat :: Seat).Occupant
	local character = occupant and occupant.Parent
	return if character then Players:GetPlayerFromCharacter(character) else nil
end

local function carPart(): BasePart?
	local model = carModel()
	return if model then model:FindFirstChildWhichIsA("MeshPart", true) else nil
end

-- Collection ----------------------------------------------------------------
--
-- Proximity, not Touched. The car's hull is CanCollide=false and anchored, and
-- Roblox does not reliably fire Touched for an overlapping non-collidable part,
-- so the server checks the crates against the hull's box instead. Cheap: there are
-- a few dozen crates and this runs at 10 Hz.

local cooldowns: { [BasePart]: number } = {}

local function respawnCrate(crate: BasePart)
	crate.Transparency = 0.15
	crate:SetAttribute("Active", true)
	cooldowns[crate] = nil
end

local function collect(crate: BasePart, player: Player)
	if crate:GetAttribute("Active") == false then
		return
	end
	-- One item at a time; a full socket leaves the crate for the next lap.
	if player:GetAttribute("Item") ~= nil then
		return
	end
	local kind = crate:GetAttribute("ItemKind")
	if typeof(kind) ~= "string" then
		return
	end
	player:SetAttribute("Item", kind)
	crate:SetAttribute("Active", false)
	crate.Transparency = 1
	cooldowns[crate] = os.clock() + Config.Track.ItemLifetime
end

task.spawn(function()
	while true do
		task.wait(0.1)
		local body = carPart()
		local player = driverPlayer()
		if body and player and player:GetAttribute("Item") == nil then
			local crates = CollectionService:GetTagged(ITEM_TAG)
			for _, crate in crates do
				if crate:IsA("BasePart") and crate.Parent then
					local offset = body.CFrame:PointToObjectSpace(crate.Position)
					if
						math.abs(offset.X) < 9
						and math.abs(offset.Y) < 5
						and math.abs(offset.Z) < 10
					then
						collect(crate, player)
					end
				end
			end
		end
	end
end)

-- Respawn ----------------------------------------------------------------

task.spawn(function()
	while true do
		task.wait(0.5)
		local now = os.clock()
		for crate, at in cooldowns do
			if now >= at and crate.Parent then
				respawnCrate(crate)
			end
		end
	end
end)

-- Using ---------------------------------------------------------------------

local function fireBolt(player: Player)
	local model = carModel()
	local body = carPart()
	if not (model and body) then
		return
	end
	local forward = -body.CFrame.ZVector
	local nose = body.Position + forward * (body.Size.Z * 0.5 + 2)

	local bolt = Instance.new("Part")
	bolt.Name = "Bolt"
	bolt.Shape = Enum.PartType.Ball
	bolt.Size = Vector3.new(1.6, 1.6, 1.6)
	bolt.CFrame = CFrame.new(nose)
	bolt.Anchored = false
	bolt.CanCollide = false
	bolt.CanQuery = false
	bolt.CanTouch = false
	bolt.Material = Enum.Material.Neon
	bolt.Color = Color3.fromRGB(255, 140, 70)
	bolt.Parent = Workspace

	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = (function()
		local attachment = Instance.new("Attachment")
		attachment.Parent = bolt
		return attachment
	end)()
	velocity.VectorVelocity = forward * 220
	velocity.MaxForce = math.huge
	velocity.Parent = bolt

	-- It only needs to look like it went somewhere; a real hit test belongs with
	-- the damage slice.
	task.delay(1.4, function()
		bolt:Destroy()
	end)
	player:SetAttribute("LastFire", Workspace:GetServerTimeNow())
end

local function shieldCar(player: Player)
	local model = carModel()
	local body = carPart()
	if not (model and body) then
		return
	end
	local existing = model:FindFirstChild("Shield")
	if existing then
		existing:Destroy()
	end
	local bubble = Instance.new("Part")
	bubble.Name = "Shield"
	bubble.Shape = Enum.PartType.Ball
	bubble.Size = Vector3.new(body.Size.Z * 0.85, body.Size.Y * 1.6, body.Size.Z * 0.85)
	bubble.CFrame = body.CFrame
	bubble.Anchored = true
	bubble.CanCollide = false
	bubble.CanQuery = false
	bubble.CanTouch = false
	bubble.Material = Enum.Material.ForceField
	bubble.Color = Color3.fromRGB(120, 210, 255)
	bubble.Transparency = 0.35
	bubble.Parent = model
	player:SetAttribute("ShieldUntil", Workspace:GetServerTimeNow() + SHIELD_SECONDS)
	task.delay(SHIELD_SECONDS, function()
		if bubble.Parent then
			bubble:Destroy()
		end
	end)
end

useRemote.OnServerEvent:Connect(function(player: Player)
	local kind = player:GetAttribute("Item")
	if typeof(kind) ~= "string" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local model = carModel()
	if not (seat and model and seat:IsDescendantOf(model)) then
		return
	end
	-- Only the gunner spends items when there is a gunner; the driver may spend in
	-- a solo run.
	local gunner = model:FindFirstChild("GunnerSeat")
	local gunnerOccupant = gunner and (gunner :: Seat).Occupant
	if gunnerOccupant and gunnerOccupant.Parent ~= character then
		return
	end

	player:SetAttribute("Item", nil)
	if kind == "Boost" then
		local body = carPart()
		player:SetAttribute("BoostUntil", Workspace:GetServerTimeNow() + BOOST_SECONDS)
		if body then
			ReplicatedStorage:SetAttribute("BoostUntil", os.clock() + BOOST_SECONDS)
			ReplicatedStorage:SetAttribute("BoostMultiplier", BOOST_MULTIPLIER)
		end
	elseif kind == "Bolt" then
		fireBolt(player)
	elseif kind == "Shield" then
		shieldCar(player)
	end
end)

-- The shield bubble follows the car, which moves by CFrame each step.
task.spawn(function()
	while true do
		task.wait(0.1)
		local model = carModel()
		local bubble = model and model:FindFirstChild("Shield")
		local body = carPart()
		if bubble and body and bubble:IsA("BasePart") then
			bubble.CFrame = body.CFrame
		end
	end
end)
