-- audit-hud-ui dead specs: run ONLY the two edited specs (Verbose: the passed names show which cases ran); result in
-- ServerStorage.DevTools attribute HudDeadSpecs.
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudDeadSpecs", "running " .. os.date("!%H:%M:%S"))
task.spawn(function()
	local lines = {}
	for _, filter in { "Hud/FinalRoster > ", "Hud/FinalAnnounce > " } do
		local started = os.clock()
		local ok, run = pcall(function()
			local loader = loadstring(DevTools.FreshRequire.Source)().new()
			return loader:Require(DevTools.TestRunner).RunDetailed({ Filter = filter, Verbose = true })
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(run), 1, 700))
		else
			table.insert(lines, string.format("%s: %s (%.1f s)", filter, string.match(tostring(run.Report), "^[^\n]*") or "?", os.clock() - started))
			for i, f in run.Failures do
				if i > 15 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 400))
			end
			local finalTemplateCases = {}
			for _, line in string.split(tostring(run.Report), "\n") do
				if string.find(line, "Final template", 1, true) or string.find(line, "HudCallouts", 1, true) then
					table.insert(finalTemplateCases, line)
				end
			end
			table.insert(lines, "  ran (Final template / HudCallouts cases): " .. #finalTemplateCases)
			for i, l in finalTemplateCases do
				if i > 12 then
					break
				end
				table.insert(lines, "    " .. string.sub(l, 1, 160))
			end
		end
		DevTools:SetAttribute("HudDeadSpecs", "running\n" .. table.concat(lines, "\n"))
		task.wait()
	end
	DevTools:SetAttribute("HudDeadSpecs", table.concat(lines, "\n"))
end)
return "started HudDeadSpecs"
