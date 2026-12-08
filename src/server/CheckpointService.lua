--[[
	Ordered checkpoints and lap counting for one car.

	Checkpoint 1 is the finish line. The car starts past it, so the first
	target is 2, then 3... and touching 1 again only counts once every gate
	has been passed in order. Out-of-order touches do nothing, which stops a
	car reversing over the line to farm laps.

	Each passed gate also becomes that car's respawn point.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local CheckpointService = {}
CheckpointService.__index = CheckpointService

--[[
	@param checkpoints { BasePart } in race order, 1 is the finish line
	@param carModel Model
	@param options {
		totalLaps: number,
		startCFrame: CFrame,
		onLap: (lap:number) -> (),
		onProgress: (index:number, nextIndex:number) -> (),
		onFinish: (laps:number) -> (),
	}
]]
function CheckpointService.new(checkpoints, carModel, options)
	options = options or {}

	local self = setmetatable({
		checkpoints = checkpoints,
		carModel = carModel,
		totalLaps = options.totalLaps or math.huge,
		callbacks = options,
		nextIndex = 2,
		laps = 0,
		finished = false,
		startCFrame = options.startCFrame,
		roadY = options.roadY,
		respawnCFrame = options.startCFrame,
		connections = {},
	}, CheckpointService)

	for index, gate in ipairs(checkpoints) do
		local connection = gate.Touched:Connect(function(hit)
			self:onTouched(index, hit)
		end)
		table.insert(self.connections, connection)
	end

	return self
end

function CheckpointService:onTouched(index, hit)
	if self.finished then
		return
	end
	if not hit or not hit:IsDescendantOf(self.carModel) then
		return
	end
	if index ~= self.nextIndex then
		return
	end

	local gate = self.checkpoints[index]
	if gate then
		-- The gate's own Position is its centre, half a gate above the road. Respawn
		-- from the road surface or the car is dropped in from above the barrier.
		local groundY = self.roadY or (gate.Position.Y - gate.Size.Y / 2)
		local base =
			Vector3.new(gate.Position.X, groundY + Config.Vehicle.hoverHeight, gate.Position.Z)
		self.respawnCFrame = CFrame.lookAt(base, base + gate.CFrame.LookVector)
	end

	if index == 1 then
		self.laps += 1
		if self.laps >= self.totalLaps then
			self.finished = true
			if self.callbacks.onFinish then
				self.callbacks.onFinish(self.laps)
			end
		else
			self.nextIndex = 2
		end
	else
		self.nextIndex = index % #self.checkpoints + 1
	end

	if index == 1 and self.callbacks.onLap then
		self.callbacks.onLap(self.laps)
	end
	if not self.finished and self.callbacks.onProgress then
		self.callbacks.onProgress(index, self.nextIndex)
	end
end

-- Where this car goes after a fall or a spin-out.
function CheckpointService:reset(cframe)
	self.laps = 0
	self.nextIndex = 2
	self.finished = false
	self.respawnCFrame = cframe or self.startCFrame
end

function CheckpointService:getRespawnCFrame()
	return self.respawnCFrame
end

function CheckpointService:destroy()
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	self.connections = {}
end

return CheckpointService
