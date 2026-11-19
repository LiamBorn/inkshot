-- push: creates (or, with expect "new", refuses to overwrite) each module, checksum-verified both ways
local H = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local ITEMS = {
	{ "game.ReplicatedStorage.Shared.Config", "AdminDashboardConfig", "code/client/AdminDashboardConfig.lua", 15748, 3058631132 },
	{ "game.StarterPlayer.StarterPlayerScripts.Client.Controllers", "AdminDashboardController", "code/client/AdminDashboardController.lua", 14384, 1873342998 },
	{ "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController", "DashModel", "code/client/DashModel.lua", 7731, 2068667902 },
	{ "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController", "DashView", "code/client/DashView.lua", 49421, 172759454 },
	{ "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController", "HudEntry", "code/client/HudEntry.lua", 9755, 1148008515 },
	{ "game.ServerScriptService.Server.Services", "AdminDashboardService", "code/server/AdminDashboardService.lua", 2373, 1519994362 },
}
local srcs, out = {}, {}
for i, it in ITEMS do
	local s = H:GetAsync("http://127.0.0.1:8851/" .. it[3] .. "?t=" .. os.clock(), true)
	local h = 0 for j = 1, #s do h = (h * 31 + string.byte(s, j)) % 4294967296 end
	if #s ~= it[4] or h ~= it[5] then return "fetch mismatch " .. it[2] end
	local fn, err = loadstring(s)
	if not fn then return "compile error " .. it[2] .. ": " .. tostring(err) end
	srcs[i] = s
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("AdminDashboard: client modules")
local ok, e = pcall(function()
	for i, it in ITEMS do
		local parent: Instance = game
		for part in string.gmatch(string.gsub(it[1], "^game%.", ""), "[^%.]+") do
			parent = (parent :: any):WaitForChild(part, 2)
		end
		local m = parent:FindFirstChild(it[2])
		if m == nil then
			m = Instance.new("ModuleScript")
			m.Name = it[2]
			m.Parent = parent
		end
		local s = srcs[i]
		SES:UpdateSourceAsync(m, function() return s end)
		local back = m.Source
		local h = 0 for j = 1, #back do h = (h * 31 + string.byte(back, j)) % 4294967296 end
		table.insert(out, string.format("%s %d %d %s", it[2], #back, h, if h == it[5] then "match" else "MISMATCH"))
	end
end)
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
if not ok then return "error: " .. tostring(e) .. "\n" .. table.concat(out, "\n") end
return table.concat(out, "\n")
