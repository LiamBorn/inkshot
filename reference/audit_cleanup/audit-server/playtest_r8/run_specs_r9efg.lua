local SS = game:GetService("ServerStorage")
local holder = SS.DevTools
holder:SetAttribute("AuditServerR9Run", "started")
holder:SetAttribute("AuditServerR9Result", nil)
task.spawn(function()
	task.wait()
	local filters = { "Audit/Server/BotTickSplit", "Audit/Server/BotValidationFastPath", "Audit/Server/NoclipCheck", "Audit/Server/BotQuirks", "Audit/Server/ShutdownNotice", "Audit/Server/ShutdownChain", "Audit/Server/MovementPullBacks", "Bots/", "Bombs/", "Movement/", "Security/", "Squid/", "Admin/Movement" }
	local lines = {}
	local totalP, totalF, totalS = 0, 0, 0
	for i, filter in filters do
		holder:SetAttribute("AuditServerR9Run", string.format("running %d/%d %s", i, #filters, filter))
		local ok, r = pcall(function()
			local F = loadstring(SS.DevTools.FreshRequire.Source)()
			return F.new():Require(SS.DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(r), 1, 400))
		else
			local p, f, s = r.Passed, r.Failed, r.Skipped
			if type(p) == "number" then totalP += p end
			if type(f) == "number" then totalF += f end
			if type(s) == "number" then totalS += s end
			local line = string.format("%s: %s/%s skip %s", filter, tostring(p), tostring(f), tostring(s))
			for n, fail in r.Failures or {} do
				if n > 6 then line ..= " ..." break end
				line ..= "\n    FAIL " .. tostring(fail.Name or fail) .. ": " .. string.sub(tostring(fail.Error or fail.Message or ""), 1, 300)
			end
			table.insert(lines, line)
		end
	end
	local lcOk, lc = pcall(function()
		local F = loadstring(SS.DevTools.FreshRequire.Source)()
		return F.new():Require(SS.DevTools.LaunchCheck).Report({ SkipAssetScan = true })
	end)
	local lcLine = if lcOk then string.match(tostring(lc), "^[^\n]*") else "LaunchCheck ERROR " .. string.sub(tostring(lc), 1, 200)
	holder:SetAttribute("AuditServerR9Result", string.format("TOTAL %d/%d skip %d\n", totalP, totalF, totalS) .. table.concat(lines, "\n") .. "\n" .. tostring(lcLine))
	holder:SetAttribute("AuditServerR9Run", "done " .. totalP .. "/" .. totalF)
end)
return "launched " .. os.date("!%H:%M:%S")
