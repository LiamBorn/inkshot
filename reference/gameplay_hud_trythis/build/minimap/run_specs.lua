-- Edit-mode spec run in its own thread (the MCP call returns at once; long runs can drop the link): runs each filter
-- through TestRunner.RunDetailed (FreshRequire) and POSTs bench/specs_<LABEL>.txt to the build server.
local LABEL = "__LABEL__"
local FILTERS = { __FILTERS__ }
local Http = game:GetService("HttpService")
task.spawn(function()
	local out = {}
	local ok, err = pcall(function()
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
		for _, filter in FILTERS do
			local t0 = os.clock()
			local summary = FreshRequire.new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
			local lines = string.split(summary.Report, "\n")
			local tail = {}
			for i = math.max(1, #lines - 2), #lines do
				if lines[i] ~= "" then
					table.insert(tail, lines[i])
				end
			end
			table.insert(out, string.format("%s (%.1f s): %s", filter, os.clock() - t0, table.concat(tail, " | ")))
			for i, failure in summary.Failures or {} do
				if i > 12 then
					table.insert(out, "  ... more failures")
					break
				end
				table.insert(out, "  FAIL " .. tostring(failure.Name) .. "\n    " .. string.sub(tostring(failure.Message), 1, 400))
			end
		end
	end)
	if not ok then
		table.insert(out, "ERROR " .. tostring(err))
	end
	pcall(function()
		Http:PostAsync("http://127.0.0.1:8868/save?dir=bench&name=specs_" .. LABEL .. ".txt", table.concat(out, "\n"), Enum.HttpContentType.TextPlain)
	end)
end)
return "spawned specs " .. LABEL
