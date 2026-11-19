-- (2026-11-11, third-person polish) Runs TestRunner filters against the drafts (TpsDraftLoader) or the live sources.
-- usage: loadstring(TpsSpecRun.Value)()({ "Characters/", ... }, useDrafts, key) -> results in TpsSpecRun attribute `key`
return function(filters, useDrafts, key)
	local DevTools = game.ServerStorage.DevTools
	local holder = DevTools.TpsSpecRun
	holder:SetAttribute(key, "running")
	task.spawn(function()
		local lines = {}
		for _, filter in filters do
			local started = os.clock()
			local ok, result = pcall(function()
				local loader = loadstring(DevTools.TpsDraftLoader.Value)()(useDrafts)
				local run = loader:Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
				return { run, loader.Used }
			end)
			if not ok then
				table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(result), 1, 600))
			else
				local run, used = result[1], result[2]
				local report = tostring(run.Report)
				local firstLine = string.match(report, "^[^\n]*") or ""
				table.insert(lines, string.format("%s: %s (%.0f s, %d drafts used)", filter, firstLine, os.clock() - started, #used))
				local failures = run.Failures
				if type(failures) == "table" then
					for index, failure in failures do
						if index > 12 then
							table.insert(lines, "  ... " .. (#failures - 12) .. " more")
							break
						end
						local text = if type(failure) == "table" then (tostring(failure.Name or failure.Path or "") .. " :: " .. tostring(failure.Message or failure.Error or "")) else tostring(failure)
						table.insert(lines, "  FAIL " .. string.sub(string.gsub(text, "\n", " | "), 1, 420))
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
