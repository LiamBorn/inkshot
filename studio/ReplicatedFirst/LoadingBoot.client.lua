--!strict
--[[
	LoadingBoot — starts the join's loading screen (ReplicatedFirst.LoadingScreen, template ReplicatedFirst.LoadingGui;
	reference/loading_screen/PLAN.md §7) in the first frames after Roblox's own join screen, then takes that screen
	down. Errors never hide the game: a screen that fails to start is not shown (LoadingScreen.Abort), and Roblox's
	default screen is only removed once ours is up.
	(2026-10-11) Loading screen v2: unless the module's Style is "V1", it also waits for v2's parts (LoadingGuiV2 and the
	module's V2 child), so a slow replication never falls back to v1 by accident.
	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, build/tp/CHANGES.md) a client arriving by
	teleport: TeleportService:GetArrivingTeleportGui() is the teleport screen's copy (Client.UI.TeleportScreen set it
	with SetTeleportGui on the way out). It goes into PlayerGui at once as the first cover (then Roblox's own screen goes)
	and the loading screen takes over from it. GetLocalPlayerTeleportData() picks the look: Kind "Match" -> Variant
	"Match" (a match server), Kind "Return" -> Variant "Return" (back in a lobby); anything else = today's join. The copy
	never stays up on its own: when no screen takes it over, it goes.
	Owner: loading screen build, 2026-10-10.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TeleportService = game:GetService("TeleportService")

-- (2026-10-20, matchmaking) the trip: the teleport screen's copy covers from the very first frame
local data: any = nil
local arriving: ScreenGui? = nil
pcall(function()
	data = TeleportService:GetLocalPlayerTeleportData()
end)
pcall(function()
	local gui = TeleportService:GetArrivingTeleportGui()
	if gui ~= nil and gui:IsA("ScreenGui") then
		arriving = gui
	end
end)
if arriving ~= nil then
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
	if playerGui ~= nil then
		(arriving :: ScreenGui).Parent = playerGui
		ReplicatedFirst:RemoveDefaultLoadingScreen()
	else
		arriving = nil
	end
end
local variant: string? = if type(data) == "table" and (data.Kind == "Match" or data.Kind == "Return") then data.Kind else nil
local function dropArriving()
	if arriving ~= nil then
		pcall(function()
			(arriving :: ScreenGui):Destroy()
		end)
		arriving = nil
	end
end

-- the siblings may still be replicating when this script starts
local module = ReplicatedFirst:WaitForChild("LoadingScreen", 10)
if module == nil or not module:IsA("ModuleScript") then
	warn("[LoadingBoot] ReplicatedFirst.LoadingScreen missing: no loading screen")
	dropArriving()
	return
end
local v2 = module:GetAttribute("Style") ~= "V1"
if v2 then
	v2 = ReplicatedFirst:WaitForChild("LoadingGuiV2", 10) ~= nil and module:WaitForChild("V2", 10) ~= nil
end
local template = if v2 then ReplicatedFirst:FindFirstChild("LoadingGui") else ReplicatedFirst:WaitForChild("LoadingGui", 10)
if not v2 and (template == nil or not template:IsA("ScreenGui")) then
	warn("[LoadingBoot] ReplicatedFirst.LoadingGui missing: no loading screen")
	dropArriving()
	return
end

local started = false
local ok, err = pcall(function()
	local LoadingScreen = require(module) :: any
	if LoadingScreen.ShouldShow() then
		local screen = LoadingScreen.Start({
			Template = template :: any,
			-- (2026-10-20, matchmaking) the trip's look; the screen takes the copy over (and destroys it)
			Variant = variant,
			Hint = if variant ~= nil then data else nil,
			Arriving = if variant ~= nil then arriving else nil,
		})
		-- (audit 2026-11-13, Round 5, shared#45) up = its ScreenGui has a parent: a PlayerGui that never came keeps
		-- Roblox's own screen instead of removing it with nothing in its place
		started = screen ~= nil and typeof(screen.Gui) == "Instance" and screen.Gui.Parent ~= nil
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
	if variant == nil then
		dropArriving() -- (2026-10-20) a copy from some other teleport: the join's own screen covers
	end
else
	dropArriving()
end
