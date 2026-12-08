--[[
	Server bootstrap.

	Kept deliberately thin: it boots, reads config, and hands off to systems
	that live in their own ModuleScripts under this folder.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

print(string.format(
	"[Racing] server booted — %d laps, %d teams of %d",
	Config.Race.laps,
	Config.Teams.maxTeams,
	Config.Teams.teamSize
))
