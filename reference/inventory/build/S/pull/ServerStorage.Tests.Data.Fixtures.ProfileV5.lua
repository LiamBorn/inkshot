--!strict
--[[
	Golden schema v5 profile (weapon showroom, 2026-10-08; Data/Migrations v4 -> v5 specs): the golden v3 profile
	(Fixtures/ProfileV3) as schema v4 made it (ten numbered copies, the Ink RPG loadout) plus every v5 field in use:
	the Test Bundle bought (both Koi skins, numbered #7, worn in loadout 1), two remembered store receipts (the
	purchase and a received gift), one gift token whose delivery is still being retried and one kept for its owner,
	a pending gift and per-weapon splats. Synthetic receipt ids. Returns a fresh table.
	Owner: weapon showroom stream B.
]]

local NOW = 1791460000 -- 2026-10-08

local function matchIds(): { string }
	local ids: { string } = {}
	for index = 1, 20 do
		table.insert(ids, string.format("golden-match-%02d", index))
	end
	return ids
end

local function starter(): { [string]: any }
	return {
		Primary = "InkAK",
		Secondary = "InkPistol",
		Utility = "InkGrenade",
		Special = "TidalSlam",
		Skins = { Primary = "Default", Secondary = "Default", Utility = "Default" },
	}
end

local function copy(itemId: string, serial: number, skinId: string?): { [string]: any }
	return { ItemId = itemId, SkinId = skinId, Serial = serial, AcquiredAt = if skinId ~= nil then NOW else 1791100000 }
end

return function(): { [string]: any }
	return {
		SchemaVersion = 5,
		Level = 31,
		Xp = 7256,
		TotalXp = 194006,
		Currency = 30297,
		OwnedCosmetics = { "TentacleHair", "RoundEyes", "InkTee", "TopknotHair", "SurfWetsuit" },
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
		Stats = { Matches = 171, Wins = 43, Kills = 129, Deaths = 51, TurfInked = 69110 },
		Medals = { MVP = 11, PurePainter = 11, TopInker = 1, TopSplatter = 1, TurfKing = 40, Untouchable = 4 },
		RecentMatchIds = matchIds(),
		CreatedAt = 1790710103,
		LastLoginAt = NOW,
		Logins = 214,
		RecentMatches = {},
		Loadouts = {
			{
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkRPG",
				Special = "InkTempest",
				Skins = { Primary = "InkAK_Koi", Secondary = "InkPistol_Koi", Utility = "Default" },
			},
			starter(),
			starter(),
			starter(),
		},
		SelectedLoadout = 1,
		Inventory = {
			Items = {
				i1 = copy("InkAK", 2353),
				i2 = copy("InkPistol", 2353),
				i3 = copy("SwellRoller", 4),
				i4 = copy("InkBurstRifle", 15),
				i5 = copy("InkShotgun", 12),
				i6 = copy("TidebucketSlosher", 2),
				i7 = copy("GyreSplatling", 2),
				i8 = copy("InkSniper", 9),
				i9 = copy("InkRPG", 8),
				i10 = copy("InkGrenade", 2353),
				i11 = copy("InkAK", 7, "InkAK_Koi"),
				i12 = copy("InkPistol", 7, "InkPistol_Koi"),
			},
			NextId = 13,
		},
		Favorites = { "i11" },
		Receipts = { "golden-receipt-buy-0001", "gift:golden-receipt-gift-0002" },
		GiftTokens = {
			{ BundleId = "TestBundle", PurchaseId = "golden-receipt-gift-0003", At = NOW, RecipientUserId = 4242 },
			{ BundleId = "TestBundle", PurchaseId = "golden-receipt-gift-0004", At = NOW },
		},
		PendingGift = { BundleId = "TestBundle", RecipientUserId = 4243, Expires = NOW + 600 },
		WeaponKills = { InkAK = 41, InkRPG = 12, InkGrenade = 3, InkPistol = 5 },
	}
end
