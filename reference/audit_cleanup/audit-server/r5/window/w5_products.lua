-- audit-server window 5 (read-only): every Developer Product id in products.tsv against Roblox's own record
-- (MarketplaceService:GetProductInfo, Enum.InfoType.Product): the Name and the base price. PriceInRobux may be the viewer's
-- own (regional) price, so the base price field is preferred when present. Results go to DevTools attribute AuditServerProducts.
local MarketplaceService = game:GetService("MarketplaceService")
local holder = game:GetService("ServerStorage").DevTools
local list = {
	{ 3730873486, "Button Blue (Ink AK skin)", 149 },
	{ 3730873518, "Chalk (Ink AK skin)", 149 },
	{ 3730873578, "Comet Grey (Ink AK skin)", 149 },
	{ 3730873637, "Rice Paper (Ink AK skin)", 149 },
	{ 3730873720, "Brick Red (Ink Burst Rifle skin)", 149 },
	{ 3730873775, "Cabinet Black (Ink Pistol skin)", 149 },
	{ 3730873864, "Moon Dust (Ink Pistol skin)", 149 },
	{ 3730873956, "Primer Grey (Ink Pistol skin)", 149 },
	{ 3730874033, "River Stone (Ink Pistol skin)", 149 },
	{ 3730874102, "Ink Wash (Ink RPG skin)", 149 },
	{ 3730874155, "Satellite (Ink RPG skin)", 149 },
	{ 3730874189, "Bamboo (Ink Shotgun skin)", 149 },
	{ 3730874228, "Joystick Red (Ink Shotgun skin)", 149 },
	{ 3730874270, "Night Sky (Ink Shotgun skin)", 149 },
	{ 3730874345, "Traffic Cone (Ink Shotgun skin)", 149 },
	{ 3730874535, "Token Gold (Ink Sniper skin)", 149 },
	{ 3730874613, "Drip Stripes (Ink AK skin)", 199 },
	{ 3730874686, "Pixel Camo (Ink AK skin)", 199 },
	{ 3730874813, "Cherry Blossom (Ink Burst Rifle skin)", 199 },
	{ 3730874939, "Scanline (Ink Burst Rifle skin)", 199 },
	{ 3730874987, "Starfield (Ink Burst Rifle skin)", 199 },
	{ 3730875046, "Aurora (Ink Pistol skin)", 199 },
	{ 3730875099, "Paper Lantern (Ink Pistol skin)", 199 },
	{ 3730875150, "Stencil (Ink Pistol skin)", 199 },
	{ 3730875209, "Grid Runner (Ink RPG skin)", 199 },
	{ 3730875264, "Checker Tag (Ink Sniper skin)", 199 },
	{ 3730875321, "Orbit Rings (Ink Sniper skin)", 199 },
	{ 3730875359, "Tide (Ink Sniper skin)", 199 },
	{ 3730875421, "Meteorite (Ink AK skin)", 279 },
	{ 3730876045, "Tide Pool - Ink AK skin", 279 },
	{ 3730875869, "Holo Chip (Ink Pistol skin)", 279 },
	{ 3730876190, "Hazard Tape (Ink RPG skin)", 279 },
	{ 3730876236, "Bubble Letters (Ink Shotgun skin)", 279 },
	{ 3730876301, "Gilded Comet (Ink Shotgun skin)", 279 },
	{ 3730876353, "Lotus (Ink Shotgun skin)", 279 },
	{ 3730876409, "Neon Tube (Ink Shotgun skin)", 279 },
	{ 3730876466, "Throw-Up (Ink Burst Rifle skin)", 349 },
	{ 3730876567, "Supernova (Ink Pistol skin)", 349 },
	{ 3730876653, "Golden Carp (Ink Sniper skin)", 349 },
	{ 3730876721, "Synthwave (Ink Sniper skin)", 349 },
	{ 3730876795, "Event Horizon (Ink AK skin)", 449 },
	{ 3730876857, "Hi-Score (Ink AK skin)", 449 },
	{ 3730876969, "Koi Pond (Ink AK skin)", 449 },
	{ 3730877044, "Wildstyle (Ink AK skin)", 449 },
	{ 3730877150, "Dragon Gate (Ink Burst Rifle skin)", 449 },
	{ 3730877304, "Overclock (Ink Burst Rifle skin)", 449 },
	{ 3730877402, "Masterpiece (Ink Sniper skin)", 449 },
	{ 3730877500, "Nebula (Ink Sniper skin)", 449 },
	{ 3730873164, "Gift: Common skin deal", 149 },
	{ 3730873223, "Gift: Uncommon skin deal", 199 },
	{ 3730873275, "Gift: Rare skin deal", 279 },
	{ 3730873315, "Gift: Epic skin deal", 349 },
	{ 3730873375, "Gift: Legendary skin deal", 449 },
	{ 3730871956, "500 Gems", 99 },
	{ 3730872071, "1,200 Gems", 219 },
	{ 3730872128, "3,000 Gems", 479 },
	{ 3730872159, "6,500 Gems", 899 },
	{ 3730872374, "15,000 Gems", 1799 },
	{ 3730872437, "5,000 Coins", 99 },
	{ 3730872478, "12,000 Coins", 219 },
	{ 3730872521, "30,000 Coins", 479 },
	{ 3730872568, "65,000 Coins", 899 },
	{ 3730872630, "150,000 Coins", 1799 },
	{ 3730872689, "Gift: 500 Gems", 99 },
	{ 3730872752, "Gift: 1,200 Gems", 219 },
	{ 3730872847, "Gift: 3,000 Gems", 479 },
	{ 3730872877, "Gift: 6,500 Gems", 899 },
	{ 3730872924, "Gift: 15,000 Gems", 1799 },
	{ 3730872960, "Gift: 5,000 Coins", 99 },
	{ 3730872996, "Gift: 12,000 Coins", 219 },
	{ 3730873027, "Gift: 30,000 Coins", 479 },
	{ 3730873080, "Gift: 65,000 Coins", 899 },
	{ 3730873124, "Gift: 150,000 Coins", 1799 },
	{ 3730873410, "Koi Skin Bundle", 799 },
	{ 3730873447, "Gift: Koi Skin Bundle", 799 },
}
holder:SetAttribute("AuditServerProducts", "running " .. #list)
task.spawn(function()
	local ok, bad, lines, fields = 0, 0, {}, nil
	for i, e in list do
		local got, info = pcall(function()
			return MarketplaceService:GetProductInfo(e[1], Enum.InfoType.Product)
		end)
		if not got or type(info) ~= "table" then
			bad += 1
			table.insert(lines, string.format("ERR %d %s: %s", e[1], e[2], tostring(info)))
		else
			if fields == nil then
				local keys = {}
				for k, v in info do
					if type(v) ~= "table" then
						table.insert(keys, tostring(k) .. "=" .. tostring(v))
					end
				end
				table.sort(keys)
				fields = table.concat(keys, "; ")
			end
			local base = info.UserBasePriceInRobux or info.BasePriceInRobux or info.PriceInRobux
			local nameOk = info.Name == e[2]
			local priceOk = base == e[3]
			if nameOk and priceOk then
				ok += 1
			else
				bad += 1
				table.insert(lines, string.format("MISMATCH %d: name %q (want %q) base %s (want %d) PriceInRobux %s", e[1], tostring(info.Name), e[2], tostring(base), e[3], tostring(info.PriceInRobux)))
			end
		end
		if i % 5 == 0 then
			holder:SetAttribute("AuditServerProducts", string.format("running %d/%d", i, #list))
		end
		task.wait(0.15)
	end
	holder:SetAttribute("AuditServerProducts", string.format("done %d ok, %d bad\nfields of the first: %s\n%s", ok, bad, tostring(fields), table.concat(lines, "\n")))
end)
return "started " .. #list
