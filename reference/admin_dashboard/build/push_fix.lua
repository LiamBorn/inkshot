-- fix push: every target must still have the checksum this session last pushed (else nothing changes)
local H = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for j = 1, #s do h = (h * 31 + string.byte(s, j)) % 4294967296 end return h end
local ITEMS = {
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashModel end, "code/client/DashModel.lua", 2068667902, 8629, 1000788615 },
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView end, "code/client/DashView.lua", 959282683, 50328, 1027493571 },
	{ function() return game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController end, "code/client/AdminDashboardController.lua", 336539542, 15225, 781483551 },
	{ function() return game.ReplicatedStorage.Shared.Config.AdminDashboardConfig end, "code/client/AdminDashboardConfig.lua", 3058631132, 15769, 319966609 },
	{ function() return game.ServerStorage.Tests.Admin['DashboardModel.spec'] end, "code/specs/DashboardModel.spec.lua", 3715011965, 8393, 856668584 },
}
local srcs = {}
for i, it in ITEMS do
	local m = it[1]()
	if sum(m.Source) ~= it[3] then return "REFUSED: " .. m:GetFullName() .. " changed (" .. sum(m.Source) .. ")" end
	local s = H:GetAsync("http://127.0.0.1:8851/" .. it[2] .. "?t=" .. os.clock(), true)
	if #s ~= it[4] or sum(s) ~= it[5] then return "fetch mismatch " .. it[2] end
	if not loadstring(s) then return "compile error " .. it[2] end
	srcs[i] = s
end
local out = {}
for i, it in ITEMS do
	local m = it[1]()
	local s = srcs[i]
	SES:UpdateSourceAsync(m, function() return s end)
	table.insert(out, string.format("%s %d %s", m.Name, sum(m.Source), if sum(m.Source) == it[5] then "match" else "MISMATCH"))
end
return table.concat(out, "\n")
