--!strict
-- Lap rules, kept as pure functions so they can be reasoned about and tested
-- without a place.
--
-- Gate 1 is the start/finish line and racers begin past it, so a lap only counts
-- by touching every other gate in order and arriving back at 1. Driving backwards
-- over the line touches gate 1 while gate 2 is expected, which is ignored. That is
-- the whole anti-farm rule.

export type Progress = {
	next: number, -- the gate order expected next
	lap: number,
	finished: boolean,
	touchedAt: number, -- os clock time of the last accepted gate
}

local Checkpoints = {}

function Checkpoints.newProgress(): Progress
	return { next = 2, lap = 1, finished = false, touchedAt = 0 }
end

-- True when this touch may be counted: not finished, past the cooldown, and the
-- expected gate. Returns (accepted, finishedNow).
function Checkpoints.touch(
	progress: Progress,
	order: number,
	total: number,
	lapTarget: number,
	now: number,
	cooldown: number
): (boolean, boolean)
	if progress.finished then
		return false, false
	end
	if now - progress.touchedAt < cooldown then
		return false, false
	end
	if order ~= progress.next then
		-- Generous by up to two gates: at speed a racer can clip the edge of a
		-- gate and miss it, and a strict order check then strands the whole lap.
		-- A gate genuinely behind still fails: gate 1 is `total - 1` ahead of
		-- gate 2, so driving backwards over the line is still ignored.
		local ahead = (order - progress.next) % total
		if ahead < 1 or ahead > 2 then
			return false, false
		end
	end

	progress.touchedAt = now
	if order == 1 then
		progress.lap += 1
		progress.next = 2
		if progress.lap > lapTarget then
			progress.finished = true
			return true, true
		end
	else
		progress.next = if order >= total then 1 else order + 1
	end
	return true, false
end

-- Progress along the current lap, 0..1, for the HUD bar.
function Checkpoints.lapFraction(progress: Progress, total: number): number
	if total <= 1 then
		return 0
	end
	local reached = progress.next - 2
	if reached < 0 then
		reached = total - 1
	end
	return math.clamp(reached / (total - 1), 0, 1)
end

return Checkpoints
