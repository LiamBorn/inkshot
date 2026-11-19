-- testingmap round 4: MapValidator + the paint grid's totals on the LIVE ServerStorage.Maps.TestingMap (read only),
-- in task.spawn; the summary goes into the non-Archivable StringValue ServerStorage.DevTools.TestingMapProbe.
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local holder = SS.DevTools:FindFirstChild("TestingMapProbe")
if not holder then
	holder = Instance.new("StringValue")
	holder.Name = "TestingMapProbe"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
holder.Value = "RUNNING validate live"
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local F = loadstring(SS.DevTools.FreshRequire.Source)()
		local loader = F.new()
		local MapValidator = loader:Require(SS.DevTools:FindFirstChild("MapValidator") or RS.Shared.Maps.MapValidator) -- shared #37 moved it (23:3xZ)
		local report = MapValidator.Validate(SS.Maps.TestingMap)
		table.insert(lines, MapValidator.Summary(report))
		for _, e in report.Errors do
			table.insert(lines, "  E " .. e.Rule .. " [" .. tostring(e.Path) .. "] " .. e.Message)
		end
		local counts = {}
		for _, w in report.Warnings do
			counts[w.Rule] = (counts[w.Rule] or 0) + 1
		end
		local list = {}
		for rule, n in counts do
			table.insert(list, rule .. "=" .. n)
		end
		table.sort(list)
		table.insert(lines, "  W " .. table.concat(list, ", "))
		task.wait()
		local TurfGrid = loader:Require(RS.Shared.Paint.TurfGrid)
		local g = TurfGrid.new()
		local n = g:RegisterMap(SS.Maps.TestingMap)
		table.insert(lines, string.format("  TURF surfaces %d, cells %d, scoreable %d, warnings %d", n, g._totalCells, g._totalScoreable, #g._warnings))
		local park = SS:FindFirstChild("AuditRollback") and SS.AuditRollback:FindFirstChild("TestingMap")
		table.insert(lines, "  PARK " .. (if park then #park:GetChildren() .. " parts" else "missing"))
	end)
	if not ok then
		table.insert(lines, "ERROR " .. tostring(err))
	end
	holder.Value = "DONE\n" .. table.concat(lines, "\n")
end)
return "started"
