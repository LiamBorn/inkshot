-- testingmap round 4 (read only): which specs name TestingMap (so a pinned count would show up), in task.spawn with a
-- yield every 40 scripts; result in ServerStorage.DevTools.TestingMapScan (non-Archivable StringValue).
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("TestingMapScan")
if not holder then
	holder = Instance.new("StringValue")
	holder.Name = "TestingMapScan"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
holder.Value = "RUNNING"
task.spawn(function()
	local hits = {}
	local n = 0
	for _, d in SS.Tests:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			n += 1
			local src = d.Source
			local count = 0
			for _ in string.gmatch(src, "TestingMap") do
				count += 1
			end
			if count > 0 then
				table.insert(hits, string.format("%s x%d", d:GetFullName(), count))
			end
			if n % 40 == 0 then
				task.wait()
			end
		end
	end
	holder.Value = string.format("DONE %d specs scanned\n%s", n, table.concat(hits, "\n"))
end)
return "started"
