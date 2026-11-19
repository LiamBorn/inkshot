--!strict
--[[
	Golden schema v9 profile (2026-10-13, weapons screen build, helper S; Data/Migrations v8 -> v9 and Data/Passives specs):
	the golden v8 profile (Fixtures/ProfileV8, every v8 field in use) plus the v9 fields in use and the special splats
	counted since this build (decision D11): two Tidal Slam splats in WeaponKills; the Ink AK's and the Ink RPG's tier I
	passives equipped (41 and 12 splats: tier I only); Seen = the four skin copies the v8 -> v9 step marks seen (both Koi
	skins, Hi-Score, Chalk, in instance order) plus two passives the player looked at. Returns a fresh table.
	Owner: weapons screen build, helper S, 2026-10-13.
]]

local ProfileV8 = require(script.Parent.ProfileV8)

return function(): { [string]: any }
	local data = ProfileV8()
	data.SchemaVersion = 9
	data.WeaponKills.TidalSlam = 2
	data.Passives = { InkAK = { "QuickMag" }, InkRPG = { "BigBang" } }
	data.Seen = {
		"Skin:InkAK_Koi",
		"Skin:InkPistol_Koi",
		"Skin:InkAK_HiScore",
		"Skin:InkAK_Chalk",
		"Passive:InkAK.QuickMag",
		"Passive:InkAK.SteadyGrip",
	}
	return data
end
