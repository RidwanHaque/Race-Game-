--!strict
-- The only place that decides what phase the race is in. Transitions are declared
-- up front so an illegal jump (Lobby straight to Finished, say) is a loud error
-- instead of a silent weird state.

export type Phase = "Lobby" | "Countdown" | "Racing" | "Finished"

export type Listener = (phase: Phase, previous: Phase) -> ()

local ALLOWED: { [Phase]: { Phase } } = {
	Lobby = { "Countdown" },
	Countdown = { "Racing", "Lobby" },
	Racing = { "Finished", "Lobby" },
	Finished = { "Lobby" },
}

local RaceState = {}
RaceState.__index = RaceState

export type RaceState = typeof(setmetatable(
	{} :: {
		_phase: Phase,
		_listeners: { Listener },
	},
	RaceState
))

function RaceState.new(): RaceState
	return setmetatable({ _phase = "Lobby" :: Phase, _listeners = {} }, RaceState)
end

function RaceState:get(): Phase
	return self._phase
end

function RaceState:canGo(to: Phase): boolean
	for _, allowed in ALLOWED[self._phase] do
		if allowed == to then
			return true
		end
	end
	return false
end

-- Returns false when the race is already in that phase; raises on an illegal move.
function RaceState:go(to: Phase): boolean
	if to == self._phase then
		return false
	end
	assert(self:canGo(to), `illegal race transition: {self._phase} -> {to}`)
	local previous = self._phase
	self._phase = to
	for _, listener in self._listeners do
		listener(to, previous)
	end
	return true
end

function RaceState:subscribe(listener: Listener): () -> ()
	table.insert(self._listeners, listener)
	return function()
		local index = table.find(self._listeners, listener)
		if index then
			table.remove(self._listeners, index)
		end
	end
end

return RaceState
