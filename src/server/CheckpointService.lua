--[[
	Ordered checkpoints and lap counting for one car.

	Checkpoint 1 is the finish line. The car starts past it, so the first
	target is 2, then 3... and touching 1 again only counts once every gate
	has been passed in order. Out-of-order touches do nothing, which is what
	stops a car from reversing over the line to farm laps.
]]

local CheckpointService = {}
CheckpointService.__index = CheckpointService

--[[
	@param checkpoints { BasePart } in race order, 1 is the finish line
	@param carModel Model
	@param callbacks { onLap: (lap:number, total:number) -> (), onProgress: (index:number) -> () }
]]
function CheckpointService.new(checkpoints, carModel, callbacks)
	local self = setmetatable({
		checkpoints = checkpoints,
		carModel = carModel,
		callbacks = callbacks or {},
		nextIndex = 2,
		laps = 0,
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
	if not hit or not hit:IsDescendantOf(self.carModel) then
		return
	end
	if index ~= self.nextIndex then
		return
	end

	if index == 1 then
		self.laps += 1
		self.nextIndex = 2
		if self.callbacks.onLap then
			self.callbacks.onLap(self.laps)
		end
	else
		self.nextIndex = index % #self.checkpoints + 1
	end

	if self.callbacks.onProgress then
		self.callbacks.onProgress(index, self.nextIndex)
	end
end

function CheckpointService:destroy()
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	self.connections = {}
end

return CheckpointService
