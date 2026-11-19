--!strict
--[[
	AdminDashboardService: gives the admin dashboard ScreenGui to admins only (admin dashboard, 2026-10-14; PLAN D1 A).
	The template lives in ServerStorage.AdminUi.AdminDashboardScreen, which clients never see. When a player's IsAdmin
	attribute is true (AdminService writes it from the AdminConfig UserIds), a copy goes into their PlayerGui
	(ResetOnSpawn = false, so it survives respawns). A non-admin never receives it. The client side is
	StarterPlayerScripts.Client.Controllers.AdminDashboardController. Every command it sends is still checked by
	AdminService (admin list, argument parsing, guards, audit). Record: reference/admin_dashboard/build/CHANGES.md.
	Rollback: the attribute Enabled = false on this module stops new copies (the client also has its own switch).
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local AdminDashboardService = {
	Name = "AdminDashboardService",
	Dependencies = { "AdminService" } :: { string },
}

local SCREEN = "AdminDashboardScreen"
local connections: { RBXScriptConnection } = {}
-- (audit 2026-11-13, Lows: server_meta#43) each player's IsAdmin watch, kept per player and disconnected when they leave
-- (it was kept in `connections` until Stop: one more per joining player, for the life of the server)
local watched: { [Player]: RBXScriptConnection } = {}

local function template(): ScreenGui?
	local folder = ServerStorage:FindFirstChild("AdminUi")
	local t = folder and folder:FindFirstChild(SCREEN)
	return if t and t:IsA("ScreenGui") then t else nil
end

local function give(player: Player)
	if player:GetAttribute("IsAdmin") ~= true or script:GetAttribute("Enabled") == false then
		return
	end
	local t = template()
	if t == nil then
		warn("[AdminDashboard] ServerStorage.AdminUi." .. SCREEN .. " is missing")
		return
	end
	local gui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 15)
	if gui == nil or gui:FindFirstChild(SCREEN) then
		return
	end
	local copy = t:Clone()
	copy.ResetOnSpawn = false
	copy.Enabled = false
	copy.Parent = gui
end

local function watch(player: Player)
	-- (audit 2026-11-13, Lows: server_meta#43) one watch per player: a second call for the same player replaces it
	local old = watched[player]
	if old ~= nil then
		old:Disconnect()
	end
	watched[player] = player:GetAttributeChangedSignal("IsAdmin"):Connect(function()
		task.spawn(give, player)
	end)
	task.spawn(give, player)
end

-- (audit 2026-11-13, Lows: server_meta#43) a leaving player's watch goes with them
local function unwatch(player: Player)
	local connection = watched[player]
	watched[player] = nil
	if connection ~= nil then
		connection:Disconnect()
	end
end

function AdminDashboardService:Init() end

function AdminDashboardService:Start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(watch))
	table.insert(connections, Players.PlayerRemoving:Connect(unwatch)) -- (audit 2026-11-13, Lows: server_meta#43)
end

function AdminDashboardService:Stop()
	for _, c in connections do
		c:Disconnect()
	end
	connections = {}
	for _, connection in watched do -- (audit 2026-11-13, Lows: server_meta#43) and every player's watch
		connection:Disconnect()
	end
	table.clear(watched)
end

return AdminDashboardService
