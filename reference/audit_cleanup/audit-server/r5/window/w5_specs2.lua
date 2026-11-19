local SS = game:GetService("ServerStorage")
local holder = SS.DevTools
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then found = child; i = j + 1; break end
		end
		if found == nil then return nil end
		cur = found
	end
	return cur
end
local out = {}
for _, path in {
} do
	local inst = resolve(path)
	if inst == nil then
		table.insert(out, "MISSING " .. path)
	else
		local f, err = loadstring(inst.Source)
		if not f then table.insert(out, "SYNTAX " .. path .. " " .. tostring(err)) end
	end
end
holder:SetAttribute("AuditServerR5BRun", "started")
task.spawn(function()
	task.wait()
	local filters = {
		"Menus/RankedPanel",
		"Menus/PlaylistQueue",
		"Menus/QueueReasons",
		"Lobby/Gamemodes",
		"Lobby/Matchmaking",
		"Audit/Lobby/LaunchCheck",
		"Shop/ShopController",
		"Shop/ShopPage",
		"Lobby/BundleCard",
		"Lobby/WeaponsModel",
		"Lobby/WeaponsFinalModel",
		"GunGame",
		"Audit/Server/ServerOnly",
		"Audit/Server/Modular",
	}
	local lines = {}
	local totalP, totalF, totalS = 0, 0, 0
	for i, filter in filters do
		holder:SetAttribute("AuditServerR5BRun", string.format("running %d/%d %s", i, #filters, filter))
		local ok, r = pcall(function()
			local F = loadstring(SS.DevTools.FreshRequire.Source)()
			return F.new():Require(SS.DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(r), 1, 400))
		elseif type(r) ~= "table" then
			table.insert(lines, filter .. ": result " .. typeof(r))
		else
			local p = r.Passed or r.passed
			local f = r.Failed or r.failed
			local s = r.Skipped or r.skipped
			if type(p) == "number" then totalP += p end
			if type(f) == "number" then totalF += f end
			if type(s) == "number" then totalS += s end
			local line = string.format("%s: %s/%s skip %s", filter, tostring(p), tostring(f), tostring(s))
			local fails = r.Failures or r.failures
			if type(fails) == "table" then
				for n, fail in fails do
					if n > 6 then line ..= " ..." break end
					local name = if type(fail) == "table" then (fail.Name or fail.FullName or fail.Test or "?") else tostring(fail)
					local msg = if type(fail) == "table" then (fail.Error or fail.Message or fail.Reason or "") else ""
					line ..= "\n    FAIL " .. tostring(name) .. ": " .. string.sub(tostring(msg), 1, 300)
				end
			end
			table.insert(lines, line)
		end
	end
	holder:SetAttribute("AuditServerR5BResult", string.format("TOTAL %d/%d skip %d\n", totalP, totalF, totalS) .. table.concat(lines, "\n"))
	holder:SetAttribute("AuditServerR5BRun", "done " .. totalP .. "/" .. totalF)
end)
return "compile: " .. (if #out == 0 then "all ok" else table.concat(out, "\n"))
