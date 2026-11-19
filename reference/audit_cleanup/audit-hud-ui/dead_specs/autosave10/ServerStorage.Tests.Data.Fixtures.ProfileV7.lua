--!strict
--[[
	Golden schema v7 profile (titles build, helper A, 2026-10-12; Data/Migrations v6 -> v7 specs): the golden v6 profile
	(Fixtures/ProfileV6, every v6 field in use) plus the v7 field in use: two titles owned (Frost Glint, Gold Volt; titles
	are OwnedCosmetics) and Frost Glint worn (EquippedTitle). Returns a fresh table.
	Owner: titles build, helper A, 2026-10-12.
]]

local ProfileV6 = require(script.Parent.ProfileV6)

return function(): { [string]: any }
	local data = ProfileV6()
	data.SchemaVersion = 7
	table.insert(data.OwnedCosmetics, "FrostGlint")
	table.insert(data.OwnedCosmetics, "GoldVolt")
	data.EquippedTitle = "FrostGlint"
	return data
end
