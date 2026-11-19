-- testingmap round 4: filtered spec runs (Edit, under .studio_lock). Each filter runs inside task.spawn and writes its
-- summary (the report's first line + every failure) into the non-Archivable StringValue
-- ServerStorage.DevTools.TestingMapProbe; read it in a later short call.
local SS = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local holder = SS.DevTools:FindFirstChild("TestingMapProbe")
if not holder then
	holder = Instance.new("StringValue")
	holder.Name = "TestingMapProbe"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local FILTERS = { "Paint/", "Turf" }
holder.Value = "RUNNING specs " .. table.concat(FILTERS, ", ")
task.spawn(function()
	local lines = {}
	for _, filter in FILTERS do
		local began = os.clock()
		local ok, result = pcall(function()
			local F = loadstring(SS.DevTools.FreshRequire.Source)()
			return F.new():Require(SS.DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if ok and type(result) == "table" then
			local report = tostring(result.Report or "")
			table.insert(lines, string.format("[%s] %s (%.1f s)", filter, string.match(report, "^[^\n]*") or "?", os.clock() - began))
			for _, failure in (result.Failures or {}) :: { any } do
				local text = if type(failure) == "table" then HttpService:JSONEncode(failure) else tostring(failure)
				table.insert(lines, "  FAIL " .. string.sub(text, 1, 600))
			end
		else
			table.insert(lines, string.format("[%s] ERROR %s", filter, tostring(result)))
		end
		holder.Value = "RUNNING\n" .. table.concat(lines, "\n")
		task.wait()
	end
	holder.Value = "DONE\n" .. table.concat(lines, "\n")
end)
return "started"
