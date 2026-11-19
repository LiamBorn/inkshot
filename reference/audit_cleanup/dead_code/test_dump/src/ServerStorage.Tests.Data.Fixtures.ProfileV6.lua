--!strict
--[[
	Golden schema v6 profile (weekly quests build, server helper, 2026-10-10; Data/Migrations v5 -> v6 specs): the
	golden v5 profile (Fixtures/ProfileV5, every v5 field in use) plus the v6 Quests field in use: week 2961
	(Mon 2026-10-05 .. Mon 2026-10-12), the Easy quest done and paid, the Medium weapon quest part way, the Hard
	turf quest started, and last week's three templates. Returns a fresh table.
	Owner: weekly quests build, server helper, 2026-10-10.
]]

local ProfileV5 = require(script.Parent.ProfileV5)

local DONE_AT = 1791500000 -- 2026-10-09

return function(): { [string]: any }
	local data = ProfileV5()
	data.SchemaVersion = 6
	data.Quests = {
		Week = 2961,
		Slots = {
			{
				Template = "Splats",
				Tier = "Easy",
				Variant = {},
				Text = "Splat 15 enemies",
				Target = 15,
				Progress = 15,
				Reward = { Kind = "Coins", Amount = 250 },
				DoneAt = DONE_AT,
				Paid = true,
			},
			{
				Template = "SplatsWith",
				Tier = "Medium",
				Variant = { Weapon = "InkPistol" },
				Text = "Splat 25 enemies with the Ink Pistol",
				Target = 25,
				Progress = 7,
				Reward = { Kind = "Coins", Amount = 500 },
				DoneAt = 0,
				Paid = false,
			},
			{
				Template = "Turf",
				Tier = "Hard",
				Variant = {},
				Text = "Ink 6,000p of turf",
				Target = 6000,
				Progress = 1200,
				Reward = { Kind = "Coins", Amount = 1000 },
				DoneAt = 0,
				Paid = false,
			},
		},
		LastWeek = { "Assists", "Rounds", "Specials" },
	}
	return data
end
