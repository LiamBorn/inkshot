--!nocheck
-- run_suite.lua (FinalGameplayHUD lead): the full suite in a task.spawn, the summary + failures on
-- ServerStorage.DevTools attribute "FinalSuite" (the starting call can time out while the run carries on)
local Http = game:GetService("HttpService")
local DT = game.ServerStorage.DevTools
DT:SetAttribute("FinalSuite", "running since " .. os.date("%H:%M:%S"))
task.spawn(function()
	local started = os.clock()
	local ok, res = pcall(function()
		local F = loadstring(DT.FreshRequire.Source)()
		return F.new():Require(DT.TestRunner).RunDetailed({})
	end)
	if not ok then
		DT:SetAttribute("FinalSuite", "ERROR " .. tostring(res))
		return
	end
	local first = string.match(tostring(res.Report or ""), "^[^\n]*") or "?"
	local lines = { string.format("%s (%.0f s)", first, os.clock() - started) }
	for i, f in ipairs(res.Failures or {}) do
		if i > 40 then
			table.insert(lines, "...")
			break
		end
		local text
		if type(f) == "table" then
			local okJ, j = pcall(Http.JSONEncode, Http, f)
			text = if okJ then j else tostring(f)
		else
			text = tostring(f)
		end
		table.insert(lines, string.sub(text, 1, 300))
	end
	DT:SetAttribute("FinalSuite", table.concat(lines, "\n"))
end)
return "suite started"
