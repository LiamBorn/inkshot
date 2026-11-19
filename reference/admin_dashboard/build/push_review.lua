-- review-fix push (2026-10-14): every target must still have the checksum this session last pushed (else nothing changes)
local H = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for j = 1, #s do h = (h * 31 + string.byte(s, j)) % 4294967296 end return h end
local ITEMS = {
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashModel end, "code/client/DashModel.lua", 1000788615, 10077, 494723129 },
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView end, "code/client/DashView.lua", 1027493571, 54762, 1817515672 },
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.HudEntry end, "code/client/HudEntry.lua", 1148008515, 10096, 716943569 },
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController end, "code/client/AdminDashboardController.lua", 781483551, 16711, 2835916832 },
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController end, "code/client/AdminController.lua", 1894347458, 36301, 575708884 },
	{ function() return game.ReplicatedStorage.Shared.Config.AdminDashboardConfig end, "code/client/AdminDashboardConfig.lua", 841770759, 16279, 3846204843 },
	{ function() return game.ServerScriptService.Server.Services.AdminService.Powers end, "code/server/Powers.lua", 1050429017, 10427, 1589911653 },
	{ function() return game.ServerStorage.Tests.Admin['DashboardModel.spec'] end, "code/specs/DashboardModel.spec.lua", 856668584, 10600, 1356673548 },
	{ function() return game.ServerStorage.Tests.Admin['DashboardView.spec'] end, "code/specs/DashboardView.spec.lua", 795256087, 6452, 805557323 },
	{ function() return game.ServerStorage.Tests.Data['AdminRewards.spec'] end, "code/specs/Data.AdminRewards.spec.lua", 1812873709, 9093, 46929711 },
}
local srcs = {}
for i, it in ITEMS do
	local m = it[1]()
	if sum(m.Source) ~= it[3] then return "REFUSED: " .. m:GetFullName() .. " changed (" .. sum(m.Source) .. ")" end
	local s = H:GetAsync("http://127.0.0.1:8851/" .. it[2] .. "?t=" .. os.clock(), true)
	if #s ~= it[4] or sum(s) ~= it[5] then return "fetch mismatch " .. it[2] end
	local f, err = loadstring(s)
	if not f then return "compile error " .. it[2] .. ": " .. tostring(err) end
	srcs[i] = s
	task.wait()
end
local out = {}
for i, it in ITEMS do
	local m = it[1]()
	local s = srcs[i]
	SES:UpdateSourceAsync(m, function() return s end)
	table.insert(out, string.format("%s %d %s", m.Name, sum(m.Source), if sum(m.Source) == it[5] then "match" else "MISMATCH"))
end
return table.concat(out, "\n")
