-- Filtered spec runs for the systems helper (paste into execute_luau, Edit). One FreshRequire loader for every run;
-- results land in ServerStorage.DevTools attribute "SysSpecs" (one block per filter), "SysSpecsDone" = os.time() at the
-- end. (The Edit camera is left alone: other sessions capture with it. Hud "Pop look" specs read it: a camera looking
-- straight down fails them, a known pre-existing case.)
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("SysSpecs", "running")
DevTools:SetAttribute("SysSpecsDone", nil)
task.spawn(function()
	local F = loadstring(DevTools.FreshRequire.Source)()
	local loader = F.new()
	local runner = loader:Require(DevTools.TestRunner)
	local filters = {
		"SettingsSystems", "InputCamera/", "Menus/Settings", "Menus/MenusSmoke", "Menus/FinalRows", "Menus/UiVolume",
		"Menus/ColorblindInks", "Menus/OnboardingFlag", "Data/KeyBindsStorage", "Data/Settings", "Data/NetValidators",
		"Titles/", "AudioFX/", "CrossPlatform/", "Lobby/LobbyPlate", "Lobby/LobbyCamera", "Weapons/InspectGate", "Audit/",
		"Hud/",
	}
	local blocks = {}
	for _, filter in filters do
		local ok, result = pcall(runner.RunDetailed, { Filter = filter })
		local line
		if ok then
			local fails = {}
			for i, f in result.Failures do
				if i <= 12 then
					table.insert(fails, "  - " .. f.Name .. " :: " .. string.sub(string.gsub(f.Message, "\n", " | "), 1, 260))
				end
			end
			line = string.format("[%s] %d passed, %d failed, %d skipped (%.1f s)%s", filter, result.Passed, result.Failed,
				result.Skipped, result.DurationMs / 1000, if #fails > 0 then "\n" .. table.concat(fails, "\n") else "")
		else
			line = "[" .. filter .. "] RUN ERROR " .. string.sub(tostring(result), 1, 400)
		end
		table.insert(blocks, line)
		DevTools:SetAttribute("SysSpecs", table.concat(blocks, "\n"))
		task.wait()
	end
	DevTools:SetAttribute("SysSpecsDone", os.time())
end)
return "started"
