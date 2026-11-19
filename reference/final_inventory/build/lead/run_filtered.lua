-- FinalInventory lead: filtered spec runs (Edit). Runs each filter in turn inside task.spawn and writes a compact
-- summary to ServerStorage.DevTools attribute InvLeadRun ("running …" until done). Read it in the next call.
-- Edit FILTERS before pasting into execute_luau.
local FILTERS = { "Inventory", "Crates", "UIKit", "Lobby" }
local host = game.ServerStorage.DevTools
host:SetAttribute("InvLeadRun", "running " .. table.concat(FILTERS, ",") .. " since " .. DateTime.now():ToIsoDate())
task.spawn(function()
	local lines = {}
	for _, filter in FILTERS do
		local t0 = os.clock()
		local ok, res = pcall(function()
			local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
			return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. tostring(res))
		else
			local first = tostring(res.Report or ""):match("^[^\n]*") or "?"
			local fails = {}
			for i, f in res.Failures or {} do
				if i > 6 then
					table.insert(fails, "…")
					break
				end
				table.insert(fails, (tostring(f.Name or f.name or f[1] or f)):sub(1, 160) .. " :: " .. tostring(f.Message or f.message or f[2] or ""):sub(1, 220))
			end
			table.insert(lines, string.format("%s (%.1f s): %s%s", filter, os.clock() - t0, first, #fails > 0 and (" | " .. table.concat(fails, " || ")) or ""))
		end
		host:SetAttribute("InvLeadRun", "running… " .. table.concat(lines, " ### "))
		task.wait()
	end
	host:SetAttribute("InvLeadRun", "DONE " .. table.concat(lines, " ### "))
end)
return "started " .. table.concat(FILTERS, ",")
