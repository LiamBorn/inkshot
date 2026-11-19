-- shop-screen: the Shop/ShopFinal spec run, pasted into execute_luau (Edit). Returns at once; the run goes on in
-- task.spawn and writes its result to ServerStorage.DevTools attribute "ShopFinalSpec" (read it in the next call).
-- Roots = Tests.Shop: TestRunner requires EVERY spec module under its roots even with a Filter, so the default root
-- (all of ServerStorage.Tests) would load every spec's dependency graph on this 8 GB Mac; Tests.Shop loads 7.
-- Labels are then relative to Tests.Shop ("ShopFinal > ..."); Filter "ShopFinal" also matches one ShopMotion case
-- ("... Version = ShopFinal picks ShopFinal ..."), so the counts below keep only names starting with "ShopFinal".
local ServerStorage = game:GetService("ServerStorage")
local dt = ServerStorage.DevTools
local token = string.format("%.3f", os.clock())
dt:SetAttribute("ShopFinalSpec", "running " .. token)
task.spawn(function()
	local ok, res = pcall(function()
		local F = loadstring(dt.FreshRequire.Source)()
		return F.new():Require(dt.TestRunner).RunDetailed({
			Filter = "ShopFinal",
			Roots = { ServerStorage.Tests.Shop },
			Verbose = true,
		})
	end)
	local text
	if not ok then
		text = "ERROR " .. token .. "\n" .. tostring(res)
	else
		local mine, other = 0, 0
		for _, line in string.split(res.Report, "\n") do
			if string.sub(line, 1, 5) == "ok   " then
				if string.sub(line, 6, 14) == "ShopFinal" then
					mine += 1
				else
					other += 1
				end
			end
		end
		local lines = {}
		local failedMine = 0
		for _, f in res.Failures do
			if string.sub(f.Name, 1, 9) == "ShopFinal" then
				failedMine += 1
			end
			table.insert(lines, "FAIL " .. f.Name)
			table.insert(lines, (string.sub(f.Message, 1, 700)))
		end
		table.insert(lines, 1, string.format("DONE %s  ShopFinal: %d passed, %d failed, %d skipped (all: %s)  other matched: %d passed",
			token, mine, failedMine, res.Skipped, string.split(res.Report, "\n")[1], other))
		text = table.concat(lines, "\n")
	end
	dt:SetAttribute("ShopFinalSpec", string.sub(text, 1, 60000))
end)
return "started " .. token
