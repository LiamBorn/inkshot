-- Runs the filters in a background thread; the summary lands on ServerStorage.Tests.Hud.StripFeed.spec's attribute "LastRun".
local FILTERS = { {{FILTERS}} }
local holder = game.ServerStorage.Tests.Hud:FindFirstChild("StripFeed.spec")
holder:SetAttribute("LastRun", "running")
task.spawn(function()
	local DevTools = game:GetService("ServerStorage").DevTools
	local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
	local out = {}
	for _, filter in FILTERS do
		local ok, summary = pcall(function()
			return FreshRequire.new():Require(DevTools.TestRunner).RunDetailed(if filter then { Filter = filter } else {})
		end)
		if not ok then
			table.insert(out, "ERROR " .. tostring(filter) .. ": " .. tostring(summary))
			continue
		end
		table.insert(out, string.match(summary.Report, "^[^\n]*") or summary.Report)
		for i, failure in summary.Failures or {} do
			if i > 12 then break end
			table.insert(out, "  FAIL " .. tostring(failure.Name) .. "\n    " .. string.sub(tostring(failure.Message), 1, 300))
		end
	end
	holder:SetAttribute("LastRun", table.concat(out, "\n"))
end)
return "started"
