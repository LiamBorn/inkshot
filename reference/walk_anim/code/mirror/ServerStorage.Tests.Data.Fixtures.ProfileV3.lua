--!strict
--[[
	Golden schema v3 profile (wave H migration specs): the exact shape of the shared Studio profile on
	2026-10-04 (level 31, ~30k coins, every weapon owned, Ink RPG loadout, 17 settings, 6 medal kinds,
	20 remembered match ids, 2 match summaries), with synthetic match ids. Returns a fresh table.
	Owner: Chat 35.
]]

local function matchIds(): { string }
	local ids: { string } = {}
	for index = 1, 20 do
		table.insert(ids, string.format("golden-match-%02d", index))
	end
	return ids
end

return function(): { [string]: any }
	return {
		SchemaVersion = 3,
		Level = 31,
		Xp = 7256,
		TotalXp = 194006,
		Currency = 30297,
		OwnedWeapons = {
			"InkAK",
			"SwellRoller",
			"InkBurstRifle",
			"InkShotgun",
			"TidebucketSlosher",
			"GyreSplatling",
			"InkSniper",
			"InkRPG",
			"InkPistol",
		},
		OwnedCosmetics = { "TentacleHair", "RoundEyes", "InkTee", "TopknotHair", "SurfWetsuit" },
		Loadout = { WeaponId = "InkRPG", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" },
		Settings = {
			Version = 1,
			MouseSensitivity = 1,
			GamepadSensitivity = 1,
			TouchSensitivity = 1,
			InvertY = false,
			FieldOfView = 82,
			ToggleSquid = false,
			AimAssist = true,
			CameraShake = 1,
			MasterVolume = 0.15,
			MusicVolume = 0.6,
			SfxVolume = 0.85,
			GraphicsQuality = "Auto",
			ShowFps = true,
			UiVolume = 0.85,
			ColorblindInks = false,
			OnboardingDone = true,
		},
		Stats = { Matches = 167, Wins = 41, Kills = 68, Deaths = 39, TurfInked = 66686 },
		Medals = { MVP = 11, PurePainter = 11, TopInker = 1, TopSplatter = 1, TurfKing = 40, Untouchable = 4 },
		RecentMatchIds = matchIds(),
		CreatedAt = 1790710103,
		LastLoginAt = 1791067838,
		Logins = 208,
		RecentMatches = {
			{
				MatchId = "golden-match-20",
				ModeId = "FreeForAll",
				MapId = "TidewaterPlaza",
				Result = "Loss",
				Xp = 1968,
				Currency = 171,
				Turf = 1228,
				Kills = 6,
				Deaths = 7,
				EndedAt = 1790780370,
			},
			{
				MatchId = "golden-match-19",
				ModeId = "Duel",
				MapId = "TidewaterPlaza",
				Result = "Win",
				Xp = 2207,
				Currency = 259,
				Turf = 887,
				Kills = 3,
				Deaths = 3,
				EndedAt = 1790780201,
			},
		},
	}
end
