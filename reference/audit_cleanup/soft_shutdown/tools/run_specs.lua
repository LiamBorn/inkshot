-- soft-shutdown round 8 C: the filtered spec runs (Edit, task.spawn; summary in ServerStorage attribute SoftShutdownSpecs).
local SS = game:GetService("ServerStorage")
local FILTERS = {
	"Audit/Server/SoftShutdown",
	"Audit/Server/ShutdownChain",
	"Audit/Server/SettleAtShutdown",
	"Audit/Server/ShutdownNotice",
	"Audit/Server/TeleportWatchAll",
	"Social/TeleportWatch",
	"Audit/Server/ReserveFlow",
}
SS:SetAttribute("SoftShutdownSpecs", "running " .. os.date("!%H:%M:%S"))
task.spawn(function()
	local lines = {}
	for _, filter in FILTERS do
		local ok, err = pcall(function()
			local F = loadstring(SS.DevTools.FreshRequire.Source)()
			local r = F.new():Require(SS.DevTools.TestRunner).RunDetailed({ Filter = filter })
			table.insert(lines, filter .. " | " .. (string.match(r.Report or "", "^[^\n]*") or "?"))
			for i, f in (r.Failures or {}) do
				if i > 10 then
					break
				end
				local text = tostring(f.Name or f.name or f.Test or "?") .. " :: " .. tostring(f.Message or f.message or f.Error or "")
				table.insert(lines, "  FAIL " .. string.sub(text, 1, 400))
			end
		end)
		if not ok then
			table.insert(lines, filter .. " | runner error: " .. tostring(err))
		end
		SS:SetAttribute("SoftShutdownSpecs", "running " .. os.date("!%H:%M:%S") .. "\n" .. table.concat(lines, "\n"))
		task.wait()
	end
	SS:SetAttribute("SoftShutdownSpecs", "done " .. os.date("!%H:%M:%S") .. "\n" .. table.concat(lines, "\n"))
end)
return "started"
