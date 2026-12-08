--[[
	Central tunables. One file, one source of truth for balance.
	Shared with the client, so nothing sensitive belongs here.
]]

local Config = {}

Config.Race = {
	laps = 3,
	countdownSeconds = 5,
}

Config.Teams = {
	teamSize = 2, -- driver + gunner
	maxTeams = 4, -- 8 players on the grid
}

Config.Vehicle = {
	maxSpeed = 90,
	acceleration = 40,
}

return Config
