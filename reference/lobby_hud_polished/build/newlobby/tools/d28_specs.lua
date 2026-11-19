-- d28_specs.lua (Edit, 2026-11-19, new lobby x TASKS D28): filtered spec runs inside task.spawn (CONTRACT §4); the summary
-- goes to ServerStorage.DevTools' attribute "D28Specs" ("DONE" on its last line). Returns at once.
local DevTools = game:GetService("ServerStorage").DevTools
local FILTERS = { "Lobby/LobbyHudQuests", "Lobby", "Audit/Lobby" }
DevTools:SetAttribute("D28Specs", "running since " .. os.date("!%H:%M:%S"))
task.spawn(function()
	local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
	local out = {}
	for _, filter in FILTERS do
		local t0 = os.clock()
		local ok, summary = pcall(function()
			return FreshRequire.new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(out, filter .. ": ERROR " .. tostring(summary))
		else
			table.insert(out, string.format("[%s, %.0f s] %s", filter, os.clock() - t0, tostring(summary.Report)))
			for i, f in summary.Failures or {} do
				if i > 8 then
					table.insert(out, "  ... " .. (#summary.Failures - 8) .. " more")
					break
				end
				table.insert(out, "  FAIL " .. tostring(f.Name) .. " :: " .. string.sub(tostring(f.Message), 1, 300))
			end
		end
		DevTools:SetAttribute("D28Specs", table.concat(out, "\n") .. "\n(running)")
		task.wait()
	end
	DevTools:SetAttribute("D28Specs", table.concat(out, "\n") .. "\nDONE " .. os.date("!%H:%M:%S"))
end)
return "started"
