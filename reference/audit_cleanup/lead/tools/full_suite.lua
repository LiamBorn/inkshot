-- Lead: full suite in Edit mode (task.spawn; result + first 60 failures in ServerStorage attribute AuditFullSuite).
local SS = game:GetService("ServerStorage")
SS:SetAttribute("AuditFullSuite", "running " .. os.date("!%H:%M:%S"))
task.spawn(function()
	local ok, err = pcall(function()
		local F = loadstring(SS.DevTools.FreshRequire.Source)()
		local r = F.new():Require(SS.DevTools.TestRunner).RunDetailed({})
		local first = string.match(r.Report or "", "^[^\n]*") or "?"
		local fails = {}
		for i, f in (r.Failures or {}) do
			if i > 60 then break end
			table.insert(fails, string.sub(tostring(f.Name or f.name or f.Test or "?") .. " :: " .. tostring(f.Message or f.message or f.Error or ""), 1, 300))
		end
		SS:SetAttribute("AuditFullSuite", first .. "\n" .. table.concat(fails, "\n"))
		print("[AUDFULL] " .. first)
		for _, line in fails do print("[AUDFULLF] " .. line) end
	end)
	if not ok then SS:SetAttribute("AuditFullSuite", "runner error: " .. tostring(err)) end
end)
return "started"
