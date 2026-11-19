--!strict
--[[
	Golden schema v8 profile (skin crates build, helper A, 2026-10-12; Data/Migrations v7 -> v8 specs): the golden v7
	profile (Fixtures/ProfileV7, every v7 field in use) plus the v8 fields in use: unopened crates of every kind (3 Street
	Paint, Neon Arcade back at 0 after its last opening, 1 Cosmic Vault), three logged openings (oldest first: a Neon
	Arcade Hi-Score, the same skin again as a duplicate refunded 1500 coins, a Street Paint Chalk) and the two crate skin
	copies the first-time drops granted (Hi-Score numbered #3, Chalk not numbered yet). Returns a fresh table.
	Owner: skin crates build, helper A, 2026-10-12.
]]

local ProfileV7 = require(script.Parent.ProfileV7)

local OPENED_AT = 1791600000 -- 2026-10-10

return function(): { [string]: any }
	local data = ProfileV7()
	data.SchemaVersion = 8
	data.Crates = { StreetPaint = 3, NeonArcade = 0, CosmicVault = 1 }
	data.CrateLog = {
		{ At = OPENED_AT, CrateId = "NeonArcade", SkinId = "InkAK_HiScore", Rarity = "Legendary", Dupe = false, Refund = 0 },
		{ At = OPENED_AT + 60, CrateId = "NeonArcade", SkinId = "InkAK_HiScore", Rarity = "Legendary", Dupe = true, Refund = 1500 },
		{ At = OPENED_AT + 120, CrateId = "StreetPaint", SkinId = "InkAK_Chalk", Rarity = "Common", Dupe = false, Refund = 0 },
	}
	local nextId = data.Inventory.NextId
	data.Inventory.Items["i" .. nextId] = { ItemId = "InkAK", SkinId = "InkAK_HiScore", Serial = 3, AcquiredAt = OPENED_AT }
	data.Inventory.Items["i" .. (nextId + 1)] = { ItemId = "InkAK", SkinId = "InkAK_Chalk", Serial = 0, AcquiredAt = OPENED_AT + 120 }
	data.Inventory.NextId = nextId + 2
	return data
end
