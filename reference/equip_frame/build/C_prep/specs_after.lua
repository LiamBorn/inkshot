--!nocheck
--[[
	C_prep/specs_after.lua — EDIT datamodel, after apply_registry.lua / apply_lobby_hook.lua: runs the specs these patches
	touch, in a task.spawn (a blocking RunDetailed can time out the MCP call), and writes the summary to the attribute
	EquipSpecs on ServerStorage.DevTools. Run it, then read it with:
	  return game.ServerStorage.DevTools:GetAttribute("EquipSpecs")
	(poll every few seconds; "running" until done). Filters: the UIKit count / policy specs, OpenWipe (no change needed:
	EquipScreen has no OpenWipe and the spec only lists named screens), the Lobby specs (deploy()), the Equip specs.
	Studio must be in front (the UiFx / Lobby tween specs fail when it doesn't draw).
]]

local FILTERS = { "UIKit/UiScreens", "UIKit/Contracts", "UIKit/OpenWipe", "Lobby/", "Equip/" }

local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("EquipSpecs", "running")
task.spawn(function()
	local lines = {}
	for _, filter in FILTERS do
		local ok, result = pcall(function()
			local F = loadstring(DevTools.FreshRequire.Source)()
			return F.new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. tostring(result))
		else
			local first = string.match(tostring(result.Report or ""), "^[^\n]*") or "?"
			table.insert(lines, filter .. ": " .. first)
			for i, failure in result.Failures or {} do
				if i > 8 then
					table.insert(lines, "  ...")
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(tostring(if type(failure) == "table" then (failure.Name or failure.Title or "") .. " " .. tostring(failure.Message or failure.Error or "") else failure), 1, 300))
			end
		end
		DevTools:SetAttribute("EquipSpecs", "running\n" .. table.concat(lines, "\n"))
	end
	DevTools:SetAttribute("EquipSpecs", "done\n" .. table.concat(lines, "\n"))
end)
return "started; read ServerStorage.DevTools:GetAttribute(\"EquipSpecs\")"
