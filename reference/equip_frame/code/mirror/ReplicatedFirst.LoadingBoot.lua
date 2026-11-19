--!strict
--[[
	LoadingBoot — starts the join's loading screen (ReplicatedFirst.LoadingScreen, template ReplicatedFirst.LoadingGui;
	reference/loading_screen/PLAN.md §7) in the first frames after Roblox's own join screen, then takes that screen
	down. Errors never hide the game: a screen that fails to start is not shown (LoadingScreen.Abort), and Roblox's
	default screen is only removed once ours is up.
	(2026-10-11) Loading screen v2: unless the module's Style is "V1", it also waits for v2's parts (LoadingGuiV2 and the
	module's V2 child), so a slow replication never falls back to v1 by accident.
	Owner: loading screen build, 2026-10-10.
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")

-- the siblings may still be replicating when this script starts
local module = ReplicatedFirst:WaitForChild("LoadingScreen", 10)
if module == nil or not module:IsA("ModuleScript") then
	warn("[LoadingBoot] ReplicatedFirst.LoadingScreen missing: no loading screen")
	return
end
local v2 = module:GetAttribute("Style") ~= "V1"
if v2 then
	v2 = ReplicatedFirst:WaitForChild("LoadingGuiV2", 10) ~= nil and module:WaitForChild("V2", 10) ~= nil
end
local template = if v2 then ReplicatedFirst:FindFirstChild("LoadingGui") else ReplicatedFirst:WaitForChild("LoadingGui", 10)
if not v2 and (template == nil or not template:IsA("ScreenGui")) then
	warn("[LoadingBoot] ReplicatedFirst.LoadingGui missing: no loading screen")
	return
end

local started = false
local ok, err = pcall(function()
	local LoadingScreen = require(module) :: any
	if LoadingScreen.ShouldShow() then
		started = LoadingScreen.Start({ Template = template :: any }) ~= nil
	end
end)
if not ok then
	warn("[LoadingBoot] the loading screen failed to start: " .. tostring(err))
	pcall(function()
		(require(module) :: any).Abort("boot error")
	end)
end
if started then
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end
