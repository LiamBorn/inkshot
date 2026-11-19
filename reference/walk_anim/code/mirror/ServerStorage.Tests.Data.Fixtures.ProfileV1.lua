--!strict
-- A stored schema v1 profile (as the first Roblox schema saved it) for the v1 -> v2 migration spec
-- (Chat 27B). Returns a fresh table on every call. `matches` = Stats.Matches (default 9).

return function(matches: number?): any
	local played = matches or 9
	return {
		SchemaVersion = 1,
		Level = 3,
		Xp = 410,
		TotalXp = 410 + 1150 + 1500,
		Currency = 760,
		OwnedWeapons = { "Spritzer", "SwellRoller", "TwinfinDualies" },
		OwnedCosmetics = {},
		Loadout = { WeaponId = "SwellRoller", SubWeaponId = "SplatBomb", SpecialId = "InkTempest" },
		Settings = {
			Version = 1,
			MouseSensitivity = 1.25,
			GamepadSensitivity = 1,
			TouchSensitivity = 1,
			InvertY = false,
			FieldOfView = 90,
			ToggleSquid = true,
			AimAssist = true,
			CameraShake = 0.5,
			MasterVolume = 0.7,
			MusicVolume = 0.4,
			SfxVolume = 0.9,
			GraphicsQuality = "High",
			ShowFps = false,
		},
		Stats = { Matches = played, Wins = math.min(played, 5), Kills = 31, Deaths = 20, TurfInked = 8765 },
		Medals = { TurfKing = 2 },
		RecentMatchIds = { "match-a", "match-b" },
		CreatedAt = 1690000000,
		LastLoginAt = 1699990000,
		Logins = 14,
	}
end
