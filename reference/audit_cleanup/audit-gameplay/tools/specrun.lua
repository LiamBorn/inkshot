-- audit-gameplay: filtered spec runs in task.spawn; stored in Studio as ServerStorage.DevTools.AgSpecRun (not Archivable).
-- usage: loadstring(game.ServerStorage.DevTools.AgSpecRun.Value)()({ "Audit/Gameplay", ... }, key)
-- then read ServerStorage.DevTools.AgSpecRun:GetAttribute(key) in a later short call.
return function(filters, key)
	local DevTools = game.ServerStorage.DevTools
	local holder = DevTools.AgSpecRun
	holder:SetAttribute(key, "running")
	task.spawn(function()
		local lines = {}
		for _, filter in filters do
			local started = os.clock()
			local ok, result = pcall(function()
				local F = loadstring(DevTools.FreshRequire.Source)()
				return F.new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
			end)
			if not ok then
				table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(result), 1, 600))
			else
				local report = tostring(result.Report)
				local firstLine = string.match(report, "^[^\n]*") or ""
				table.insert(lines, string.format("%s: %s (%.0f s)", filter, firstLine, os.clock() - started))
				local failures = result.Failures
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
