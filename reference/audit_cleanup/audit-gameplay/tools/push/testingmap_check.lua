-- audit-gameplay: does MapQuery's cache change what MapValidator sees on ServerStorage.Maps.TestingMap?
-- Runs Validate twice in one task (cache on, then every getTagged walking), writes both Format(report, 40) to an attribute.
local holder = game.ServerStorage.DevTools.AgSpecRun
holder:SetAttribute("TestingMap", "running")
task.spawn(function()
	local ok, problem = pcall(function()
		local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
		local loader = F.new()
		local MQ = loader:Require(game.ReplicatedStorage.Shared.Maps.MapQuery)
		local V = loader:Require(game.ReplicatedStorage.Shared.Maps.MapValidator)
		local template = game.ServerStorage.Maps.TestingMap
		MQ._clearCache()
		local cached = V.Validate(template)
		local stats = MQ._cacheStats()
		local real = MQ.getTagged
		MQ.getTagged = function(map, tag)
			MQ._clearCache()
			return real(map, tag)
		end
		local walked = V.Validate(template)
		MQ.getTagged = real
		holder:SetAttribute("TestingMap", string.format("CACHED (walks %d, hits %d)\n%s\n=====\nBYPASSED\n%s",
			stats.Walks, stats.Hits, V.Format(cached, 40), V.Format(walked, 40)))
	end)
	if not ok then
		holder:SetAttribute("TestingMap", "ERROR " .. tostring(problem))
	end
end)
return "started"
