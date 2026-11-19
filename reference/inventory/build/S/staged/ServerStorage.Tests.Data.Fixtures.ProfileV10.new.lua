--!strict
--[[
	Golden schema v10 profile (2026-10-13, InkShot Inventory build, helper S; Data/Migrations v9 -> v10): the golden v9
	profile (Fixtures/ProfileV9, every v9 field in use) plus the v10 fields in use: two XP boosts and one coin boost held,
	a used-up Quest Reroll kept at 0, a 2× XP boost running until 1791700000 and a coin boost that ended at 1791600000.
	Returns a fresh table.
	Owner: InkShot Inventory build, helper S, 2026-10-13.
]]

local ProfileV9 = require(script.Parent.ProfileV9)

return function(): { [string]: any }
	local data = ProfileV9()
	data.SchemaVersion = 10
	data.Consumables = { XpBoost = 2, CoinBoost = 1, QuestReroll = 0 }
	data.Boosts = { Xp = 1791700000, Coins = 1791600000 }
	return data
end
