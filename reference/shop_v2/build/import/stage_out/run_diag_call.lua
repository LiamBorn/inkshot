-- run Shop/ShopPageLayout alone twice (flakiness), then Shop/ShopPage (both specs, as shop2-page ran); long failure texts
local dev = game.ServerStorage.DevTools
local key = "Run_shop2import_diag"
dev:SetAttribute(key, "running " .. os.clock())
task.spawn(function()
	local lines = {}
	for _, FILTER in { "Shop/ShopPageLayout", "Shop/ShopPageLayout", "Shop/ShopPage" } do
		local ok, res = pcall(function()
			local F = loadstring(dev.FreshRequire.Source)()
			return F.new():Require(dev.TestRunner).RunDetailed({ Filter = FILTER })
		end)
		if ok and type(res) == "table" then
			local first = string.match(tostring(res.Report or ""), "^[^\n]*") or ""
			local fails = {}
			for i, f in (type(res.Failures) == "table" and res.Failures or {}) do
				if i > 6 then break end
				table.insert(fails, string.sub(typeof(f) == "table" and ((f.Name or f.name or "") .. ": " .. tostring(f.Message or f.message or f.Error or "")) or tostring(f), 1, 2500))
			end
			table.insert(lines, first .. (#fails > 0 and (" || " .. table.concat(fails, " || ")) or ""))
		else
			table.insert(lines, FILTER .. " error: " .. tostring(res))
		end
		task.wait()
	end
	dev:SetAttribute(key, string.sub(table.concat(lines, "\n####\n"), 1, 12000))
end)
return "started " .. key
