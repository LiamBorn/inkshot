-- Runs the TestRunner for FILTERS inside task.spawn (long runs time execute_luau out) and writes a summary to the
-- ServerStorage.DevTools attribute LS2Tests: "running" while it runs, then each filter's report line + failures.
local FILTERS = { false }
local DevTools = game:GetService("ServerStorage").DevTools
DevTools:SetAttribute("LS2Tests", "running")
task.spawn(function()
	local out = {}
	local ok, err = pcall(function()
		for _, filter in FILTERS do
			local F = loadstring(DevTools.FreshRequire.Source)()
			local summary = F.new():Require(DevTools.TestRunner).RunDetailed(if filter then { Filter = filter } else {})
			table.insert(out, summary.Report:match("^[^\n]*"))
			for i, failure in summary.Failures or {} do
				if i > 20 then
					table.insert(out, "  ... " .. (#summary.Failures - 20) .. " more")
					break
				end
				table.insert(out, "  FAIL " .. tostring(failure.Name) .. " :: " .. string.sub(tostring(failure.Message), 1, 300))
			end
			DevTools:SetAttribute("LS2Tests", "running\n" .. table.concat(out, "\n"))
		end
	end)
	if not ok then
		table.insert(out, "ERROR " .. tostring(err))
	end
	DevTools:SetAttribute("LS2Tests", "done\n" .. table.concat(out, "\n"))
end)
return "started"
