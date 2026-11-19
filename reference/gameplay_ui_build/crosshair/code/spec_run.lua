-- (2026-11-18, FinalV5 piece C; after reference/tps_polish/tools/studio_spec_run.lua) Runs TestRunner filters with the
-- draft loader (useDrafts) or the live sources, in a task (a long execute_luau call times out); the report lands in the
-- attribute `key` of ServerStorage.DevTools.C5Drafts_crosshair. `roots` = the TestRunner's Roots (nil: Tests).
-- usage: loadstring(<this>)()({ "Hud/FinalV5Crosshair" }, true, "run1", { folder })
return function(filters, useDrafts, key, roots)
	local DevTools = game.ServerStorage.DevTools
	local holder = DevTools.C5Drafts_crosshair
	holder:SetAttribute(key, "running")
	task.spawn(function()
		local lines = {}
		for _, filter in filters do
			local started = os.clock()
			local ok, result = pcall(function()
				local loader = loadstring(holder.Loader.Value)()(useDrafts)
				local run = loader:Require(DevTools.TestRunner).RunDetailed({ Filter = filter, Roots = roots })
				return { run, loader.Used }
			end)
			if not ok then
				table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(result), 1, 900))
			else
				local run, used = result[1], result[2]
				local report = tostring(run.Report)
				table.insert(lines, string.format("%s: %s (%.1f s, drafts %d)", filter, string.match(report, "^[^\n]*") or "", os.clock() - started, #used))
				local failures = run.Failures
				if type(failures) == "table" then
					for index, failure in failures do
						if index > 15 then
							table.insert(lines, "  ... " .. (#failures - 15) .. " more")
							break
						end
						local text = if type(failure) == "table"
							then (tostring(failure.Name or failure.Path or "") .. " :: " .. tostring(failure.Message or failure.Error or ""))
							else tostring(failure)
						table.insert(lines, "  FAIL " .. string.sub(string.gsub(text, "\n", " | "), 1, 600))
					end
				end
			end
			holder:SetAttribute(key, "running\n" .. table.concat(lines, "\n"))
			task.wait()
		end
		holder:SetAttribute(key, table.concat(lines, "\n"))
	end)
	return "started " .. key
end
