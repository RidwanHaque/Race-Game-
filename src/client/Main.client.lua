--[[
	Client bootstrap.

	Systems (HUD, camera, gunner aiming) each get their own ModuleScript here.
]]

local Players = game:GetService("Players")
local player = Players.LocalPlayer

print("[Racing] client ready for " .. player.Name)
