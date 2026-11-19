-- audit-gameplay: which existing specs mention the scripts of the Medium batch (task.spawn, yields every 40 specs)
local holder = game.ServerStorage.DevTools.AgSpecRun
holder:SetAttribute("Scan", "running")
task.spawn(function()
	local needles = {
		"MovementController", "SettingsController", "KeyBindsController", "LoadingScreen", "SpecialVisuals",
		"SubSpecialController", "JumpMarkers", "Core.Loader", "PaintTransport", "BaseFields", "MapPaint", "MinimapView",
		"MapView", "PaintController", "FXController", "FXConfig", "InputController", "LoadingController",
		"Networking.Net", "ArchetypeRegistry", "MapAck", "Client.Bootstrap", "Binder", "InkColors", "TeamOutline",
	}
	local hits = {}
	local count = 0
	for _, d in game.ServerStorage.Tests:GetDescendants() do
		if d:IsA("ModuleScript") and string.sub(d.Name, -5) == ".spec" then
			local s = d.Source
			local found = {}
			for _, n in needles do
				if string.find(s, n, 1, true) then
					table.insert(found, n)
				end
			end
			if #found > 0 then
				local rel = string.gsub(string.sub(d:GetFullName(), #"ServerStorage.Tests." + 1), "%.spec$", "")
				table.insert(hits, (string.gsub(rel, "%.", "/")) .. " : " .. table.concat(found, ","))
			end
			count += 1
			if count % 40 == 0 then
				task.wait()
			end
		end
	end
	table.sort(hits)
	holder:SetAttribute("Scan", table.concat(hits, "\n"))
end)
return "started"
