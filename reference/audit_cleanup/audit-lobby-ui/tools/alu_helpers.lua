-- Paste into execute_luau (Edit) once per Studio process: _G.ALU.push / spec / run / check (see CHANGES.md).
_G.ALU = _G.ALU or {}
local ALU = _G.ALU
ALU.sum = function(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
ALU.resolve = function(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
-- push(path, beforeSum, beforeLen, hunks, afterSum, afterLen): checksum-gated exact-string hunks, compile check, UpdateSourceAsync
ALU.push = function(path, b0, l0, H, b1, l1)
	local SES = game:GetService("ScriptEditorService")
	local inst = ALU.resolve(path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then return "MISSING " .. path end
	local src = inst.Source
	if ALU.sum(src) == b1 and #src == l1 then return "ALREADY " .. path .. " " .. b1 end
	if ALU.sum(src) ~= b0 or #src ~= l0 then return "LIVE CHANGED " .. path .. " " .. ALU.sum(src) .. " " .. #src end
	for i, h in H do
		local a, b = string.find(src, h[1], 1, true)
		if a == nil then return "hunk " .. i .. " not found " .. path end
		if string.find(src, h[1], b + 1, true) ~= nil then return "hunk " .. i .. " not unique " .. path end
		src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
	end
	if ALU.sum(src) ~= b1 or #src ~= l1 then return "AFTER MISMATCH " .. path .. " " .. ALU.sum(src) .. " " .. #src end
	local fn, err = loadstring(src)
	if fn == nil then return "COMPILE " .. path .. " " .. tostring(err) end
	if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT " .. path end
	SES:UpdateSourceAsync(inst, function() return src end)
	local now = inst.Source
	return string.format("%s %d -> %d live=%d bytes=%d", path, b0, b1, ALU.sum(now), #now)
end
-- spec(name, src, sum, len): install ServerStorage.Tests.Audit.Lobby.<name>
ALU.spec = function(NAME, SRC, S, L)
	local SES = game:GetService("ScriptEditorService")
	if ALU.sum(SRC) ~= S or #SRC ~= L then return "PAYLOAD MISMATCH " .. ALU.sum(SRC) end
	local fn, err = loadstring(SRC)
	if fn == nil then return "COMPILE " .. tostring(err) end
	local tests = game.ServerStorage:FindFirstChild("Tests")
	local audit = tests:FindFirstChild("Audit")
	if audit == nil then audit = Instance.new("Folder") audit.Name = "Audit" audit.Archivable = true audit.Parent = tests end
	local lobby = audit:FindFirstChild("Lobby")
	if lobby == nil then lobby = Instance.new("Folder") lobby.Name = "Lobby" lobby.Archivable = true lobby.Parent = audit end
	local m = lobby:FindFirstChild(NAME)
	local made = false
	if m == nil then m = Instance.new("ModuleScript") m.Name = NAME m.Archivable = true made = true end
	if m.Source ~= SRC then if made then m.Source = SRC else SES:UpdateSourceAsync(m, function() return SRC end) end end
	m.Parent = lobby
	return string.format("%s %s bytes=%d sum=%d", m:GetFullName(), if made then "created" else "updated", #m.Source, ALU.sum(m.Source))
end
-- run(filter): a filtered spec run in task.spawn; summary on ServerStorage.DevTools attribute ALU_<filter>
ALU.run = function(filter)
	local key = "ALU_" .. string.gsub(filter, "[^%w]", "_")
	game.ServerStorage.DevTools:SetAttribute(key, "running " .. os.clock())
	task.spawn(function()
		local ok, res = pcall(function()
			local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
			return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		local text
		if not ok then
			text = "ERROR " .. tostring(res)
		else
			local first = string.split(tostring(res.Report or ""), "\n")[1]
			local fails = {}
			for i, f in (res.Failures or {}) do
				if i > 12 then break end
				table.insert(fails, string.sub(typeof(f) == "table" and ((f.Name or f.Path or "") .. ": " .. tostring(f.Message or f.Error or "")) or tostring(f), 1, 400))
			end
			text = first .. "\n" .. table.concat(fails, "\n")
		end
		game.ServerStorage.DevTools:SetAttribute(key, text)
	end)
	return key
end
-- check({ [path] = sum }): live checksums
ALU.check = function(list)
	local out = {}
	for path, want in list do
		local inst = ALU.resolve(path)
		local got = if inst ~= nil then ALU.sum(inst.Source) else -1
		table.insert(out, string.format("%s %s %d", if got == want then "ok" else "DIFF", path, got))
	end
	table.sort(out)
	return table.concat(out, "\n")
end
-- runMany({ filter, ... }): one filtered run after another in ONE task.spawn (never two runs at once); each summary on
-- ServerStorage.DevTools attribute ALU_<filter>, progress on ALU_many ("running i/n", then "done n")
ALU.runMany = function(filters)
	local dev = game.ServerStorage.DevTools
	dev:SetAttribute("ALU_many", "running 0/" .. #filters)
	task.spawn(function()
		for i, filter in filters do
			local key = "ALU_" .. string.gsub(filter, "[^%w]", "_")
			dev:SetAttribute(key, "running " .. os.clock())
			local ok, res = pcall(function()
				local F = loadstring(dev.FreshRequire.Source)()
				return F.new():Require(dev.TestRunner).RunDetailed({ Filter = filter })
			end)
			local text
			if not ok then
				text = "ERROR " .. tostring(res)
			else
				local first = string.split(tostring(res.Report or ""), "\n")[1]
				local fails = {}
				for j, f in (res.Failures or {}) do
					if j > 12 then break end
					table.insert(fails, string.sub(typeof(f) == "table" and ((f.Name or f.Path or "") .. ": " .. tostring(f.Message or f.Error or "")) or tostring(f), 1, 400))
				end
				text = first .. "\n" .. table.concat(fails, "\n")
			end
			dev:SetAttribute(key, text)
			dev:SetAttribute("ALU_many", "running " .. i .. "/" .. #filters)
		end
		dev:SetAttribute("ALU_many", "done " .. #filters)
	end)
	return "ALU_many"
end
-- results({ filter, ... }): the summaries so far
ALU.results = function(filters)
	local dev = game.ServerStorage.DevTools
	local out = { "many: " .. tostring(dev:GetAttribute("ALU_many")) }
	for _, filter in filters do
		local key = "ALU_" .. string.gsub(filter, "[^%w]", "_")
		table.insert(out, filter .. " => " .. tostring(dev:GetAttribute(key)))
	end
	return table.concat(out, "\n")
end
return "ALU helpers ready"
