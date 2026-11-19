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
	table.insert(connections, player:GetAttributeChangedSignal("IsAdmin"):Connect(function()
		task.spawn(give, player)
	end))
	task.spawn(give, player)
end

function AdminDashboardService:Init() end

function AdminDashboardService:Start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(watch))
end

function AdminDashboardService:Stop()
	for _, c in connections do
		c:Disconnect()
	end
	connections = {}
end

return AdminDashboardService
