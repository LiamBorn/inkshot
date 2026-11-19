-- run the filtered spec in Edit mode (CONTRACT 2.3): task.spawn, the summary + failures on ServerStorage.DevTools
local dev = game.ServerStorage.DevTools
local FILTER = __FILTER__
local key = "Run_" .. string.gsub(FILTER, "[^%w]", "_")
dev:SetAttribute(key, "running " .. os.clock())
task.spawn(function()
	local ok, res = pcall(function()
		local F = loadstring(dev.FreshRequire.Source)()
		return F.new():Require(dev.TestRunner).RunDetailed({ Filter = FILTER })
	end)
	local out
	if ok and type(res) == "table" then
		local first = string.match(tostring(res.Report or ""), "^[^\n]*") or ""
		local fails = {}
		for i, f in (type(res.Failures) == "table" and res.Failures or {}) do
			if i > 12 then break end
			table.insert(fails, string.sub(typeof(f) == "table" and ((f.Name or f.name or "") .. ": " .. tostring(f.Message or f.message or f.Error or "")) or tostring(f), 1, 400))
		end
		out = first .. (#fails > 0 and (" || " .. table.concat(fails, " || ")) or "")
	else
		out = "error: " .. tostring(res)
	end
	dev:SetAttribute(key, string.sub(out, 1, 6000))
end)
return "started " .. key
