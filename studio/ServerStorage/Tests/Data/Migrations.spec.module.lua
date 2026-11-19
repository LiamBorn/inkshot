--!strict
-- DataService/Migrations: v0 (INKWAVE prototype layout) -> v1, v2 -> v3, v3 -> v4 (wave H: item copies
-- and four loadouts, golden profiles), v4 -> v5 (weapon showroom 2026-10-08: store receipts, gift tokens,
-- the pending gift, per-weapon splats; golden v5 profile), v5 -> v6 (weekly quests 2026-10-10: the week's quests;
-- golden v6 profile, Quests repair and validation), v6 -> v7 (titles build 2026-10-12: EquippedTitle; golden v7 profile,
-- title repair and validation), v7 -> v8 (skin crates build 2026-10-12: Crates and CrateLog; golden v8 profile, crate
-- repair and validation), v8 -> v9 (weapons screen build 2026-10-13: Passives and Seen, the owned skins marked seen;
-- golden v9 profile, passive / Seen repair and validation), the full chain and the load path through the ProfileManager
-- with a MockDataStore (Chat 20; v3 -> v4: Chat 35; v4 -> v5: weapon showroom stream B; v5 -> v6: weekly quests build,
-- server helper; v6 -> v7: titles build, helper A; v7 -> v8: skin crates build, helper A; v8 -> v9: weapons screen build,
-- helper S; v9 -> v10: InkShot Inventory build, helper S, 2026-10-13: Consumables and Boosts, golden v10 profile, their
-- repair and validation); v11 -> v12: InkShot Settings build (key rebinding), session settings-rebind, 2026-10-15: KeyBinds,
-- golden v12 profile, KeyBinds repair and validation. v1 -> v2 (Chat 27B): Data/RecentMatches.spec.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local DataFolder = ServerScriptService.Server.Services.DataService
local Migrations = require(DataFolder.Migrations)
local ProfileSchema = require(DataFolder.ProfileSchema)
local ProfileV0 = require(script.Parent.Fixtures.ProfileV0)
local ProfileV3 = require(script.Parent.Fixtures.ProfileV3)
local ProfileV5 = require(script.Parent.Fixtures.ProfileV5)
local ProfileV6 = require(script.Parent.Fixtures.ProfileV6)
local ProfileV7 = require(script.Parent.Fixtures.ProfileV7)
local ProfileV8 = require(script.Parent.Fixtures.ProfileV8)
local ProfileV9 = require(script.Parent.Fixtures.ProfileV9)
local ProfileV10 = require(script.Parent.Fixtures.ProfileV10)
local ProfileV11 = require(script.Parent.Fixtures.ProfileV11) -- (2026-10-14, Equip frame v2) the golden v11 profile
local ProfileV12 = require(script.Parent.Fixtures.ProfileV12) -- (2026-10-15, key rebinding) the current golden profile
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- The v5 fields (weapon showroom).
local V5_FIELDS = { "Receipts", "GiftTokens", "PendingGift", "WeaponKills" }

-- The golden v5 profile as the v4 server stored it: no v5 fields, SchemaVersion 4.
local function goldenV4(): { [string]: any }
	local data = ProfileV5()
	data.SchemaVersion = 4
	for _, key in V5_FIELDS do
		data[key] = nil
	end
	return data
end

local NOW = 1700000000

-- (v6) What the v5 -> v6 step adds: no quests drawn yet.
local function emptyQuests(): { [string]: any }
	return { Week = 0, Slots = {}, LastWeek = {} }
end

-- (v9) The Seen keys the v8 -> v9 step gives the golden profiles: their skin copies in instance order (the two Koi skins
-- of Fixtures/ProfileV5; Fixtures/ProfileV8 adds the Hi-Score and Chalk crate skins).
local KOI_SEEN = { "Skin:InkAK_Koi", "Skin:InkPistol_Koi" }
local V8_SEEN = { "Skin:InkAK_Koi", "Skin:InkPistol_Koi", "Skin:InkAK_HiScore", "Skin:InkAK_Chalk" }

-- Runs one step on a copy (steps get run()'s private copy).
local function step(from: number, data: any): any
	return Migrations.Steps[from](table.clone(data), { Now = NOW })
end

-- ItemId of every copy, by instance number.
local function copyIds(data: any): { string }
	local ids: { string } = {}
	for index = 1, data.Inventory.NextId - 1 do
		local copy = data.Inventory.Items["i" .. index]
		table.insert(ids, if copy ~= nil then copy.ItemId else "?")
	end
	return ids
end

local function starterLoadout(): { [string]: any }
	return {
		Primary = "InkAK",
		Secondary = "InkPistol",
		Utility = "InkGrenade",
		Special = "TidalSlam",
		Skins = { Primary = "Default", Secondary = "Default", Utility = "Default" },
	}
end

-- (live audit 2026-11-06) the golden profile at the CURRENT version, for reconcile inputs (v13 only moved the version;
-- tests keep using ProfileV12 itself for the golden v12 checks)
local function ProfileCurrent(): any
	local profile = ProfileV12()
	profile.SchemaVersion = Migrations.CurrentVersion
	return profile
end

return function(t: TestKit.Context)
	t.describe("versions", function()
		t.it("reads the schema version of stored tables", function()
			t.expect(Migrations.getVersion({})).toBe(0)
			t.expect(Migrations.getVersion({ SchemaVersion = 1 })).toBe(1)
			t.expect(Migrations.getVersion({ SchemaVersion = 7 })).toBe(7)
			t.expect(Migrations.getVersion({ SchemaVersion = 8 })).toBe(8)
			t.expect(Migrations.getVersion({ SchemaVersion = 9 })).toBe(9)
			t.expect(Migrations.getVersion({ SchemaVersion = 10 })).toBe(10)
			t.expect(Migrations.getVersion("x")).toBeNil()
			t.expect(Migrations.getVersion({ SchemaVersion = -1 })).toBeNil()
			t.expect(Migrations.getVersion({ SchemaVersion = 1.5 })).toBeNil()
			t.expect(Migrations.getVersion({ SchemaVersion = "1" })).toBeNil()
		end)

		t.it("has a step for every version below the current one (v4: wave H; v5: weapon showroom store; v6: quests; v7: titles; v8: crates; v9: weapons screen; v10: the Inventory; v11: Equip frame v2; v12: key rebinding)", function()
			t.expect(Migrations.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decisions 1 and 6) so do v13 -> v14 and v14 -> v15
			for version = 0, Migrations.CurrentVersion - 1 do
				t.expect(type(Migrations.Steps[version])).toBe("function")
			end
			t.expect(ProfileSchema.CurrentVersion).toBe(Migrations.CurrentVersion)
		end)
	end)

	t.describe("v0 -> v1", function()
		t.it("carries progress, stats, weapon and settings over", function()
			local data = step(0, ProfileV0())
			t.expect(data.SchemaVersion).toBe(1)
			t.expect(data.Level).toBe(4)
			t.expect(data.Xp).toBe(321)
			t.expect(data.TotalXp).toBe(321 + 1150 + 1500 + 1850)
			t.expect(data.Currency).toBe(0)
			t.expect(data.Stats).toEqual({ Matches = 12, Wins = 7, Kills = 0, Deaths = 0, TurfInked = 9876 })
			t.expect(data.OwnedWeapons).toEqual({ "SwellRoller" })
			t.expect(data.Loadout).toEqual({ WeaponId = "SwellRoller", SubWeaponId = "SplatBomb", SpecialId = "TidalSlam" })
			t.expect(data.Settings).toEqual({
				MouseSensitivity = 1.4,
				GamepadSensitivity = 0.9,
				InvertY = true,
				FieldOfView = 90,
				GraphicsQuality = "Medium",
				CameraShake = 0.5,
				ShowFps = true,
				MasterVolume = 0.7,
				MusicVolume = 0.3,
				SfxVolume = 1,
				AimAssist = false,
			})
			t.expect(data.CreatedAt).toBe(NOW)
			t.expect(data.name).toBeNil()
		end)

		t.it("maps every INKWAVE weapon key (renamed by v3) and falls back for unknown ones", function()
			local expected = {
				shooter = "InkAK",
				roller = "SwellRoller",
				charger = "InkSniper",
				blaster = "InkShotgun",
				dualies = "InkBurstRifle",
				slosher = "TidebucketSlosher",
				splatling = "GyreSplatling",
			}
			for key, weaponId in expected do
				local v3 = Migrations.Steps[2](Migrations.Steps[1](step(0, { weapon = key }), { Now = NOW }), { Now = NOW })
				t.expect(v3.Loadout.WeaponId).toBe(weaponId)
			end
			local unknown = step(0, { weapon = "bucket" })
			t.expect(unknown.Loadout.WeaponId).toBe("Spritzer")
			t.expect(unknown.OwnedWeapons).toEqual({})
		end)

		t.it("sanitises garbage v0 values", function()
			local data = step(0, { level = -3, xp = 0 / 0, wins = "many", matches = 2.9 })
			t.expect(data.Level).toBe(1)
			t.expect(data.Xp).toBe(0)
			t.expect(data.Stats.Wins).toBe(0)
			t.expect(data.Stats.Matches).toBe(2)
		end)

		t.it("never modifies its input and the whole chain gives a valid current profile", function()
			local input = ProfileV0()
			local loaded = ProfileSchema.load(input, NOW)
			t.expect(input).toEqual(ProfileV0())
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(0)
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.SchemaVersion).toBe(15)
			t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5
			t.expect(data.Quests).toEqual(emptyQuests()) -- (v6) QuestService draws on load
			t.expect(data.EquippedTitle).toBe("") -- (v7) no title worn
			t.expect(data.Crates).toEqual({}) -- (v8) no crates
			t.expect(data.CrateLog).toEqual({})
			t.expect(data.Passives).toEqual({}) -- (v9) no passive equipped
			t.expect(data.Seen).toEqual({}) -- (v9) no skin copies to mark seen
			t.expect(data.Consumables).toEqual({}) -- (v10) no consumables, no boost
			t.expect(data.Boosts).toEqual({})
			t.expect(data.KeyBinds).toEqual({}) -- (v12) nothing rebound
			t.expect(data.Settings.TouchSensitivity).toBe(1)
			t.expect(data.Settings.OnboardingDone).toBe(true) -- (v1 -> v2) 12 matches played
			-- level 4 owned the level 1-4 weapons by the v3 rules, plus the stored Swell Roller
			t.expect(copyIds(data)).toEqual({ "InkAK", "InkPistol", "SwellRoller", "InkBurstRifle", "InkShotgun", "InkGrenade" })
			t.expect(data.Loadouts[1]).toEqual(starterLoadout()) -- the Swell Roller has no wave H slot
		end)
	end)

	t.describe("v2 -> v3", function()
		t.it("renames the replaced weapons and the sub (Ivory arsenal)", function()
			local v2 = {
				SchemaVersion = 2,
				OwnedWeapons = { "Spritzer", "SwellRoller", "GlintCharger", "InkAK" },
				Loadout = { WeaponId = "TwinfinDualies", SubWeaponId = "SplatBomb", SpecialId = "TidalSlam" },
				RecentMatches = { { WeaponId = "PopperBlaster" } },
			}
			local data = step(2, v2)
			t.expect(data.SchemaVersion).toBe(3)
			t.expect(data.OwnedWeapons).toEqual({ "InkAK", "SwellRoller", "InkSniper" })
			t.expect(data.Loadout).toEqual({ WeaponId = "InkBurstRifle", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })
			t.expect(data.RecentMatches[1].WeaponId).toBe("InkShotgun")
		end)
	end)

	t.describe("v3 -> v4 (wave H)", function()
		t.it("keeps every progress field of the golden profile unchanged", function()
			local v3 = ProfileV3()
			local result = Migrations.run(v3, { Now = NOW })
			t.expect(result.Error).toBeNil()
			t.expect(result.FromVersion).toBe(3)
			-- v3 -> v4 -> v5 (weapon showroom) -> v6 (weekly quests) -> v7 (titles) -> v8 (crates) -> v9 (weapons screen)
			-- -> v10 (the Inventory) -> v11 (Equip frame v2) -> v12 (key rebinding)
			t.expect(result.ToVersion).toBe(15)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(15)
			for _, key in {
				"Level",
				"Xp",
				"TotalXp",
				"Currency",
				"OwnedCosmetics",
				"Settings",
				"Stats",
				"Medals",
				"RecentMatchIds",
				"CreatedAt",
				"LastLoginAt",
				"Logins",
				"RecentMatches",
			} do
				t.expect(data[key]).toEqual(v3[key])
			end
			t.expect(data.Currency).toBe(30297)
			t.expect(data.Level).toBe(31)
			t.expect(data.OwnedWeapons).toBeNil()
			t.expect(data.Loadout).toBeNil()
			t.expect(v3).toEqual(ProfileV3()) -- the stored table is untouched
		end)

		t.it("turns every owned weapon and the Ink Grenade into unnumbered copies, in catalog order", function()
			local data = Migrations.run(ProfileV3(), { Now = NOW }).Data
			t.expect(copyIds(data)).toEqual({
				"InkAK",
				"InkPistol",
				"SwellRoller",
				"InkBurstRifle",
				"InkShotgun",
				"TidebucketSlosher",
				"GyreSplatling",
				"InkSniper",
				"InkRPG",
				"InkGrenade",
			})
			t.expect(data.Inventory.NextId).toBe(11)
			for _, copy in data.Inventory.Items do
				t.expect(copy.Serial).toBe(0)
				t.expect(copy.AcquiredAt).toBe(NOW)
				t.expect(copy.SkinId).toBeNil()
			end
		end)

		t.it("maps the v3 loadout into loadout 1 by slot and starts loadouts 2-4 from the starter", function()
			local data = Migrations.run(ProfileV3(), { Now = NOW }).Data
			-- Ink RPG + Ink Grenade + Ink Tempest: the RPG takes Utility (the grenade does not replace it)
			t.expect(data.Loadouts[1]).toEqual({
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkRPG",
				Special = "InkTempest",
				Skins = { Primary = "Default", Secondary = "Default", Utility = "Default" },
			})
			for index = 2, 4 do
				t.expect(data.Loadouts[index]).toEqual(starterLoadout())
			end
			t.expect(#data.Loadouts).toBe(4)
			t.expect(data.SelectedLoadout).toBe(1)
			t.expect(data.Favorites).toEqual({})
		end)

		t.it("maps primary, secondary, hidden and unknown weapons and bad specials", function()
			local function first(weapon: any, special: any, owned: { string }?, level: number?): any
				local v3 = ProfileV3()
				v3.Level = level or 31
				v3.OwnedWeapons = owned or v3.OwnedWeapons
				v3.Loadout = { WeaponId = weapon, SubWeaponId = "InkGrenade", SpecialId = special }
				return Migrations.run(v3, { Now = NOW }).Data.Loadouts[1]
			end
			local sniper = first("InkSniper", "TidalSlam")
			t.expect(sniper.Primary).toBe("InkSniper")
			t.expect(sniper.Utility).toBe("InkGrenade")
			t.expect(sniper.Skins.Primary).toBe("Default") -- the free default skin (no skin items exist)
			local pistol = first("InkPistol", "InkTempest")
			t.expect(pistol.Primary).toBe("InkAK")
			t.expect(pistol.Secondary).toBe("InkPistol")
			t.expect(first("SwellRoller", "TidalSlam")).toEqual(starterLoadout())
			t.expect(first("Bazooka", 42).Special).toBe("TidalSlam")
			-- a weapon the v3 rules did not own stays out of the loadout
			local unowned = first("InkSniper", "TidalSlam", { "InkAK" }, 3)
			t.expect(unowned.Primary).toBe("InkAK")
		end)

		t.it("owns what the v3 rules owned: stored ids, level unlocks, the grenade, unknown stored ids kept", function()
			local v3 = ProfileV3()
			v3.Level = 4
			v3.OwnedWeapons = { "InkSniper", "MysteryBlaster", "InkSniper", 42 :: any }
			v3.Loadout = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
			local data = Migrations.run(v3, { Now = NOW }).Data
			t.expect(copyIds(data)).toEqual({
				"InkAK",
				"InkPistol",
				"SwellRoller",
				"InkBurstRifle",
				"InkShotgun",
				"InkSniper",
				"InkGrenade",
				"MysteryBlaster",
			})
		end)

		t.it("survives a malformed v3 profile without losing what it can read", function()
			local data = Migrations.run({ SchemaVersion = 3, Level = "x", OwnedWeapons = "InkSniper", Loadout = 7, Currency = 50 }, {
				Now = NOW,
			}).Data
			t.expect(data.SchemaVersion).toBe(15)
			t.expect(data.Currency).toBe(50)
			t.expect(copyIds(data)).toEqual({ "InkAK", "InkPistol", "InkGrenade" })
			t.expect(data.Loadouts[1]).toEqual(starterLoadout())
		end)

		t.it("gives a valid current profile that reconcile leaves alone", function()
			local loaded = ProfileSchema.load(ProfileV3(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(3)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			local again, repairs = ProfileSchema.reconcile(data, NOW)
			t.expect(repairs).toEqual({})
			t.expect(again).toEqual(data)
		end)
	end)

	t.describe("v4 -> v5 (weapon showroom store)", function()
		t.it("adds empty receipts, gift tokens and weapon splats, no pending gift, and keeps everything else", function()
			local v4 = goldenV4()
			local data = step(4, v4)
			t.expect(data.SchemaVersion).toBe(5)
			t.expect(data.Receipts).toEqual({})
			t.expect(data.GiftTokens).toEqual({})
			t.expect(data.WeaponKills).toEqual({})
			t.expect(data.PendingGift).toBeNil()
			for key, value in goldenV4() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v1 -> v2)", function()
			local v4 = goldenV4()
			v4.WeaponKills = { InkAK = 3 }
			local data = step(4, v4)
			t.expect(data.WeaponKills).toEqual({ InkAK = 3 })
			t.expect(data.Receipts).toEqual({})
		end)

		t.it("migrates a stored v4 profile on load into a valid current profile, without repairs", function()
			local loaded = ProfileSchema.load(goldenV4(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(4)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.Inventory).toEqual(goldenV4().Inventory)
			t.expect(data.Loadouts).toEqual(goldenV4().Loadouts)
		end)

		t.it("loads the golden v5 profile with its v5 fields untouched: receipts, tokens, the pending gift, splats, the Koi copies", function()
			local golden = ProfileV5()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(5)
			-- (weekly quests) v5 -> v6 only adds Quests; (titles) v6 -> v7 EquippedTitle; (crates) v7 -> v8; (weapons screen)
			-- v8 -> v9 Passives and Seen (the Koi skins marked seen); (Inventory) v9 -> v10 Consumables, Boosts
			t.expect(result.ToVersion).toBe(15) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
			local expected = ProfileV5()
			expected.SchemaVersion = 15
			expected.KeyBinds = {} -- (key rebinding) v11 -> v12
			expected.Consumables = {}
			expected.Boosts = {}
			expected.Quests = emptyQuests()
			expected.EquippedTitle = ""
			expected.Crates = {}
			expected.CrateLog = {}
			expected.Passives = {}
			expected.Seen = table.clone(KOI_SEEN)
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			for _, field in { "Receipts", "GiftTokens", "PendingGift", "WeaponKills", "Inventory", "Loadouts", "Favorites" } do
				t.expect(table.find(loaded.Repairs, field)).toBeNil()
			end
			local data = loaded.Data :: any
			for _, key in V5_FIELDS do
				t.expect(data[key]).toEqual(golden[key])
			end
			t.expect(data.Inventory.Items.i11).toEqual({ ItemId = "InkAK", SkinId = "InkAK_Koi", Serial = 7, AcquiredAt = 1791460000 })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			t.expect(golden).toEqual(ProfileV5()) -- never modified
		end)

		t.it("repairs malformed v5 fields and keeps every readable gift token (they are paid for)", function()
			local broken = ProfileV5()
			broken.Receipts = { "r1", "r1", 7, "", string.rep("x", 200), "r2" }
			broken.GiftTokens = {
				{ BundleId = "TestBundle", PurchaseId = "p1", At = 0 / 0, RecipientUserId = 1.5, Extra = true },
				{ BundleId = "TestBundle", PurchaseId = "p1", At = 5 }, -- duplicate receipt
				{ PurchaseId = "p2", At = 5 }, -- no bundle: unreadable
				"garbage",
			}
			broken.PendingGift = { BundleId = "TestBundle", RecipientUserId = 0, Expires = 5 }
			broken.WeaponKills = { InkAK = -4, InkRPG = 2.7, [""] = 3, Bad = "x" }
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Receipts).toEqual({ "r1", "r2" })
			t.expect(data.GiftTokens).toEqual({ { BundleId = "TestBundle", PurchaseId = "p1", At = NOW } })
			t.expect(data.PendingGift).toBeNil()
			t.expect(data.WeaponKills).toEqual({ InkAK = 0, InkRPG = 2 })
			for _, field in V5_FIELDS do
				t.expect(repairs).toContain(field)
			end
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("keeps only the newest receipts", function()
			local many: { string } = {}
			for index = 1, ProfileSchema.MaxReceipts + 5 do
				table.insert(many, "receipt-" .. index)
			end
			local data = ProfileSchema.reconcile({ Receipts = many }, NOW)
			t.expect(#data.Receipts).toBe(ProfileSchema.MaxReceipts)
			t.expect(data.Receipts[1]).toBe("receipt-6")
			t.expect(data.Receipts[#data.Receipts]).toBe("receipt-" .. (ProfileSchema.MaxReceipts + 5))
		end)

		t.it("validates the v5 fields strictly", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(p)
				p.Receipts = { "a", "gift:b" }
				p.GiftTokens = { { BundleId = "TestBundle", PurchaseId = "a", At = NOW, RecipientUserId = -2 } } -- Studio test player
				p.PendingGift = { BundleId = "TestBundle", RecipientUserId = 99, Expires = NOW + 600 }
				p.WeaponKills = { InkAK = 4, InkGrenade = 0 }
			end)).toBe(true)
			local bad: { (any) -> () } = {
				function(p)
					p.Receipts = { "a", "a" }
				end,
				function(p)
					p.Receipts = { a = "b" }
				end,
				function(p)
					p.Receipts = nil
				end,
				function(p)
					p.GiftTokens = { { BundleId = "TestBundle", PurchaseId = "a", At = NOW, Extra = 1 } }
				end,
				function(p)
					p.GiftTokens = {
						{ BundleId = "TestBundle", PurchaseId = "a", At = NOW },
						{ BundleId = "TestBundle", PurchaseId = "a", At = NOW },
					}
				end,
				function(p)
					p.PendingGift = { BundleId = "TestBundle", RecipientUserId = 0, Expires = NOW }
				end,
				function(p)
					p.PendingGift = "TestBundle"
				end,
				function(p)
					p.WeaponKills = { InkAK = 1.5 }
				end,
				function(p)
					p.WeaponKills = nil
				end,
			}
			for index, change in bad do
				if accepts(change) then
					t.fail("bad v5 case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v5 -> v6 (weekly quests)", function()
		t.it("adds an empty Quests (week 0, no slots, no last week) and keeps everything else", function()
			local data = step(5, ProfileV5())
			t.expect(data.SchemaVersion).toBe(6)
			t.expect(data.Quests).toEqual(emptyQuests())
			for key, value in ProfileV5() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v4 -> v5)", function()
			local v5 = ProfileV5()
			v5.Quests = ProfileV6().Quests
			local data = step(5, v5)
			t.expect(data.Quests).toEqual(ProfileV6().Quests)
		end)

		t.it("migrates a stored v5 profile on load into a valid current profile, without repairs", function()
			local loaded = ProfileSchema.load(ProfileV5(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(5)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.Quests).toEqual(emptyQuests())
			t.expect(data.Currency).toBe(ProfileV5().Currency)
		end)

		t.it("loads the golden v6 profile with its quests untouched: the paid, the started and the fresh quest, last week", function()
			local golden = ProfileV6()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(6)
			-- (titles) v6 -> v7 only adds EquippedTitle; (crates) v7 -> v8 Crates, CrateLog; (weapons screen) v8 -> v9 Passives, Seen;
			-- (Inventory) v9 -> v10 Consumables, Boosts
			t.expect(result.ToVersion).toBe(15) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
			local expected = ProfileV6()
			expected.SchemaVersion = 15
			expected.KeyBinds = {} -- (key rebinding) v11 -> v12
			expected.Consumables = {}
			expected.Boosts = {}
			expected.EquippedTitle = ""
			expected.Crates = {}
			expected.CrateLog = {}
			expected.Passives = {}
			expected.Seen = table.clone(KOI_SEEN)
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.Quests).toEqual(golden.Quests)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			t.expect(golden).toEqual(ProfileV6()) -- never modified
		end)

		t.it("repairs a broken Quests slot by slot (bad slots dropped) and never wipes the profile", function()
			local broken = ProfileCurrent() -- (Inventory) the current golden profile, so only Quests needs repairs
			local slots = broken.Quests.Slots
			slots[1].Paid = "yes" -- unreadable paid flag: dropped (never paid twice, never guessed)
			slots[2].Progress = 99.6 -- clamped to the target
			slots[2].Extra = true -- unknown field dropped
			slots[2].Variant.Colour = "Red"
			slots[3].DoneAt = 0 / 0 -- bad time: 0
			table.insert(slots, { Template = "Wins", Tier = "Hard" }) -- a fourth slot: over the limit
			broken.Quests.LastWeek = { "Assists", "Assists", 7, "Rounds", "Specials", "Wins" }
			broken.Quests.Hacked = 1
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(repairs).toContain("Quests")
			t.expect(data.Quests.Week).toBe(2961)
			t.expect(#data.Quests.Slots).toBe(2)
			t.expect(data.Quests.Slots[1].Template).toBe("SplatsWith")
			t.expect(data.Quests.Slots[1].Progress).toBe(25)
			t.expect(data.Quests.Slots[1].Variant).toEqual({ Weapon = "InkPistol" })
			t.expect((data.Quests.Slots[1] :: any).Extra).toBeNil()
			t.expect(data.Quests.Slots[2].Template).toBe("Turf")
			t.expect(data.Quests.Slots[2].DoneAt).toBe(0)
			t.expect(data.Quests.LastWeek).toEqual({ "Assists", "Rounds", "Specials" })
			t.expect((data.Quests :: any).Hacked).toBeNil()
			-- the rest of the profile is untouched
			t.expect(data.Currency).toBe(ProfileV12().Currency)
			t.expect(data.Inventory).toEqual(ProfileV12().Inventory)
			t.expect(data.EquippedTitle).toBe(ProfileV12().EquippedTitle)
			t.expect(data.Crates).toEqual(ProfileV12().Crates)
			t.expect(data.Passives).toEqual(ProfileV12().Passives)
			t.expect(data.Consumables).toEqual(ProfileV12().Consumables)
			t.expect(table.find(repairs, "Currency")).toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- not a table at all: an empty Quests (QuestService draws again), nothing else lost
			local garbage = ProfileCurrent()
			garbage.Quests = "garbage" :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Quests).toEqual(emptyQuests())
			t.expect(garbageRepairs).toEqual({ "Quests" })
			t.expect(fixed.Currency).toBe(ProfileV12().Currency)
		end)

		t.it("validates the v6 Quests strictly", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				profile.Quests = ProfileV6().Quests
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(_p) end)).toBe(true)
			t.expect(accepts(function(p)
				p.Quests = emptyQuests()
			end)).toBe(true)
			local bad: { (any) -> () } = {
				function(p)
					p.Quests = nil
				end,
				function(p)
					p.Quests.Week = -1
				end,
				function(p)
					p.Quests.Week = 1.5
				end,
				function(p)
					p.Quests.Extra = true
				end,
				function(p)
					table.insert(p.Quests.Slots, p.Quests.Slots[1]) -- 4 slots
				end,
				function(p)
					p.Quests.Slots[2].Progress = 26 -- above the target
				end,
				function(p)
					p.Quests.Slots[2].Progress = 1.5
				end,
				function(p)
					p.Quests.Slots[2].Target = 0
				end,
				function(p)
					p.Quests.Slots[2].Text = string.rep("x", 81)
				end,
				function(p)
					p.Quests.Slots[2].Reward = { Kind = "Coins", Amount = -1 }
				end,
				function(p)
					p.Quests.Slots[2].Reward = { Kind = "Coins", Amount = 1e10 }
				end,
				function(p)
					p.Quests.Slots[2].Reward = { Kind = "", Amount = 5 }
				end,
				function(p)
					p.Quests.Slots[2].Variant = { Weapon = 5 }
				end,
				function(p)
					p.Quests.Slots[2].Paid = nil
				end,
				function(p)
					p.Quests.Slots[2].DoneAt = -1
				end,
				function(p)
					p.Quests.Slots[2].Template = nil
				end,
				function(p)
					p.Quests.Slots[2].Secret = 1
				end,
				function(p)
					p.Quests.LastWeek = { "Assists", "Assists" }
				end,
				function(p)
					p.Quests.LastWeek = { "A", "B", "C", "D" }
				end,
			}
			for index, change in bad do
				if accepts(change) then
					t.fail("bad v6 case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v6 -> v7 (titles)", function()
		t.it("adds an empty EquippedTitle (no title worn) and keeps everything else", function()
			local data = step(6, ProfileV6())
			t.expect(data.SchemaVersion).toBe(7)
			t.expect(data.EquippedTitle).toBe("")
			for key, value in ProfileV6() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v5 -> v6): a stored string is kept, anything else becomes \"\"", function()
			local v6 = ProfileV6()
			v6.EquippedTitle = "FrostGlint"
			t.expect(step(6, v6).EquippedTitle).toBe("FrostGlint")
			local odd = ProfileV6()
			odd.EquippedTitle = 7
			t.expect(step(6, odd).EquippedTitle).toBe("")
		end)

		t.it("migrates a stored v6 profile on load into a valid v7 profile, without repairs, owning no title", function()
			local loaded = ProfileSchema.load(ProfileV6(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(6)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.EquippedTitle).toBe("")
			t.expect(data.OwnedCosmetics).toEqual(ProfileV6().OwnedCosmetics)
			t.expect(data.Quests).toEqual(ProfileV6().Quests)
		end)

		t.it("loads the golden v7 profile with its titles untouched: two titles owned, Frost Glint worn", function()
			local golden = ProfileV7()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(7)
			t.expect(result.ToVersion).toBe(15) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
			local expected = ProfileV7()
			expected.SchemaVersion = 15
			expected.KeyBinds = {} -- (key rebinding) v11 -> v12
			expected.Consumables = {}
			expected.Boosts = {}
			expected.Crates = {}
			expected.CrateLog = {}
			expected.Passives = {}
			expected.Seen = table.clone(KOI_SEEN)
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.EquippedTitle).toBe("FrostGlint")
			t.expect(table.find(data.OwnedCosmetics, "GoldVolt")).never.toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
			t.expect(ProfileSchema.toView(data).EquippedTitle).toBe("FrostGlint")
			t.expect(golden).toEqual(ProfileV7()) -- never modified
		end)

		t.it("reconcile drops an unowned, non-title or malformed title, and Developer unless the profile owns it", function()
			local function worn(value: any, extraOwned: { string }?): (string, { string })
				local profile = ProfileCurrent() -- (Inventory) the current golden profile
				for _, id in extraOwned or {} do
					table.insert(profile.OwnedCosmetics, id)
				end
				profile.EquippedTitle = value
				local data, repairs = ProfileSchema.reconcile(profile, NOW)
				t.expect((ProfileSchema.validate(data))).toBe(true)
				return data.EquippedTitle, repairs
			end
			local kept, keptRepairs = worn("GoldVolt")
			t.expect(kept).toBe("GoldVolt")
			t.expect(keptRepairs).toEqual({})
			-- (audit 2026-11-12, server_meta#1) an owned id no config of this build knows (a newer build's title) is kept as
			-- it is, and the owner view shows no title
			local unknown, unknownRepairs = worn("RainbowUnicorn", { "RainbowUnicorn" })
			t.expect(unknown).toBe("RainbowUnicorn")
			t.expect(unknownRepairs).toEqual({})
			local future = ProfileCurrent()
			table.insert(future.OwnedCosmetics, "RainbowUnicorn")
			future.EquippedTitle = "RainbowUnicorn"
			t.expect(ProfileSchema.toView((ProfileSchema.reconcile(future, NOW))).EquippedTitle).toBe("")
			t.expect((worn("Inferno"))).toBe("") -- a real title the profile doesn't own
			t.expect((worn("Developer"))).toBe("") -- not granted
			t.expect((worn("Developer", { "Developer" }))).toBe("Developer") -- granted (a developer's profile)
			t.expect((worn("TentacleHair"))).toBe("") -- an owned cosmetic that isn't a title
			t.expect((worn(42))).toBe("")
			t.expect((worn(nil))).toBe("")
			local _, missing = worn(nil)
			t.expect(missing).toEqual({ "EquippedTitle" })
			-- an unowned worn title never takes anything else with it
			local profile = ProfileCurrent()
			profile.EquippedTitle = "ShadowAura"
			local data = ProfileSchema.reconcile(profile, NOW)
			t.expect(data.OwnedCosmetics).toEqual(ProfileV12().OwnedCosmetics)
			t.expect(data.Currency).toBe(ProfileV12().Currency)
		end)

		t.it("validates EquippedTitle strictly: \"\" or a title the profile owns", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				table.insert(profile.OwnedCosmetics, "FrostGlint")
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(_p) end)).toBe(true)
			t.expect(accepts(function(p)
				p.EquippedTitle = "FrostGlint"
			end)).toBe(true)
			local bad: { (any) -> () } = {
				function(p)
					p.EquippedTitle = nil
				end,
				function(p)
					p.EquippedTitle = 5
				end,
				function(p)
					p.EquippedTitle = "GoldVolt" -- not owned
				end,
				function(p)
					p.EquippedTitle = "Developer" -- not owned
				end,
				function(p)
					p.EquippedTitle = "TentacleHair" -- owned, not a title
				end,
				function(p)
					p.EquippedTitle = string.rep("x", 70)
				end,
				function(p)
					p.EquippedTitle = "FrostGlint"
					table.remove(p.OwnedCosmetics, table.find(p.OwnedCosmetics, "FrostGlint"))
				end,
			}
			for index, change in bad do
				if accepts(change) then
					t.fail("bad v7 case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v7 -> v8 (skin crates)", function()
		-- One valid CrateLog entry, with `change` applied.
		local function entry(change: ((any) -> ())?): any
			local value: any = { At = NOW, CrateId = "StreetPaint", SkinId = "InkAK_Chalk", Rarity = "Common", Dupe = false, Refund = 0 }
			if change ~= nil then
				change(value)
			end
			return value
		end

		t.it("adds no crates and an empty crate log and keeps everything else", function()
			local data = step(7, ProfileV7())
			t.expect(data.SchemaVersion).toBe(8)
			t.expect(data.Crates).toEqual({})
			t.expect(data.CrateLog).toEqual({})
			for key, value in ProfileV7() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v6 -> v7): stored tables are kept, anything else becomes empty", function()
			local v7 = ProfileV7()
			v7.Crates = { StreetPaint = 2 }
			v7.CrateLog = ProfileV8().CrateLog
			local data = step(7, v7)
			t.expect(data.Crates).toEqual({ StreetPaint = 2 })
			t.expect(data.CrateLog).toEqual(ProfileV8().CrateLog)
			local odd = ProfileV7()
			odd.Crates = "lots"
			odd.CrateLog = 5
			local fixed = step(7, odd)
			t.expect(fixed.Crates).toEqual({})
			t.expect(fixed.CrateLog).toEqual({})
		end)

		t.it("migrates a stored v7 profile on load into a valid v8 profile, without repairs", function()
			local loaded = ProfileSchema.load(ProfileV7(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(7)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.Crates).toEqual({})
			t.expect(data.CrateLog).toEqual({})
			t.expect(data.EquippedTitle).toBe(ProfileV7().EquippedTitle)
			t.expect(data.Inventory).toEqual(ProfileV7().Inventory)
		end)

		t.it("loads the golden v8 profile with its v8 fields untouched: crates of every kind, three openings, the crate skin copies", function()
			local golden = ProfileV8()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(8)
			t.expect(result.ToVersion).toBe(15) -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
			local expected = ProfileV8()
			expected.SchemaVersion = 15
			expected.KeyBinds = {} -- (key rebinding) v11 -> v12
			expected.Consumables = {}
			expected.Boosts = {}
			expected.Passives = {}
			expected.Seen = table.clone(V8_SEEN)
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.Crates).toEqual({ StreetPaint = 3, NeonArcade = 0, CosmicVault = 1 })
			t.expect(#data.CrateLog).toBe(3)
			t.expect(data.CrateLog[2]).toEqual({
				At = 1791600060,
				CrateId = "NeonArcade",
				SkinId = "InkAK_HiScore",
				Rarity = "Legendary",
				Dupe = true,
				Refund = 1500,
			})
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.Crates).toEqual({ StreetPaint = 3, NeonArcade = 0, CosmicVault = 1 })
			t.expect(view.CrateLog).toBeNil() -- the log stays server-only
			t.expect(golden).toEqual(ProfileV8()) -- never modified
		end)

		t.it("reconcile keeps unknown crates (audit 2026-11-12), zeroes bad counts, drops unreadable log entries", function()
			local broken = ProfileCurrent() -- (Inventory) the current golden profile
			broken.Crates = { StreetPaint = -4, NeonArcade = 0 / 0, CosmicVault = 2.9, MysteryBox = 5, [7] = 1 } :: any
			broken.CrateLog = {
				entry(function(e)
					e.At = 0 / 0 -- bad time: now
					e.Extra = true -- unknown field dropped
				end),
				entry(function(e)
					e.Dupe = "yes" -- unreadable: dropped (never guessed)
				end),
				entry(function(e)
					e.At = 6
					e.Dupe = true
					e.Refund = 750.7 -- floored
				end),
				"garbage",
				entry(function(e)
					e.CrateId = nil -- no crate: dropped
				end),
				entry(function(e)
					e.At = 8
					e.CrateId = "RetiredCrate" -- history survives a crate leaving CrateConfig
					e.Rarity = "Mythic"
					e.Refund = -3 -- bad refund: 0
				end),
			}
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2, MysteryBox = 5 })
			t.expect(ProfileSchema.toView(data).Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2 })
			t.expect(data.CrateLog).toEqual({
				entry(),
				entry(function(e)
					e.At = 6
					e.Dupe = true
					e.Refund = 750
				end),
				entry(function(e)
					e.At = 8
					e.CrateId = "RetiredCrate"
					e.Rarity = "Mythic"
				end),
			})
			t.expect(repairs).toEqual({ "Crates", "CrateLog" })
			t.expect(data.Inventory).toEqual(ProfileV8().Inventory)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- counts over the cap are clamped; a log over the cap keeps the newest entries (oldest first)
			local full = ProfileCurrent()
			full.Crates = { StreetPaint = CrateConfig.MaxOwned + 50 }
			full.CrateLog = {}
			for index = 1, CrateConfig.LogSize + 5 do
				table.insert(full.CrateLog, entry(function(e)
					e.At = index
				end))
			end
			local trimmed, trimmedRepairs = ProfileSchema.reconcile(full, NOW)
			t.expect(trimmed.Crates).toEqual({ StreetPaint = CrateConfig.MaxOwned })
			t.expect(#trimmed.CrateLog).toBe(CrateConfig.LogSize)
			t.expect(trimmed.CrateLog[1].At).toBe(6)
			t.expect(trimmed.CrateLog[#trimmed.CrateLog].At).toBe(CrateConfig.LogSize + 5)
			t.expect(trimmedRepairs).toEqual({ "Crates", "CrateLog" })
			-- not tables at all: empty, nothing else lost
			local garbage = ProfileCurrent()
			garbage.Crates = "lots" :: any
			garbage.CrateLog = 5 :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Crates).toEqual({})
			t.expect(fixed.CrateLog).toEqual({})
			t.expect(garbageRepairs).toEqual({ "Crates", "CrateLog" })
			t.expect(fixed.Currency).toBe(ProfileV8().Currency)
			t.expect(fixed.Inventory).toEqual(ProfileV8().Inventory)
		end)

		t.it("validates Crates and CrateLog strictly", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(_p) end)).toBe(true)
			t.expect(accepts(function(p)
				p.Crates = ProfileV8().Crates
				p.CrateLog = ProfileV8().CrateLog
			end)).toBe(true)
			t.expect(accepts(function(p)
				p.Crates = { StreetPaint = CrateConfig.MaxOwned, NeonArcade = 0 }
				for _ = 1, CrateConfig.LogSize do
					table.insert(p.CrateLog, entry())
				end
			end)).toBe(true)
			local bad: { (any) -> () } = {
				function(p)
					p.Crates = nil
				end,
				function(p)
					p.Crates = { [7] = 1 } -- not an id (audit 2026-11-12: an unknown crate id is kept)
				end,
				function(p)
					p.Crates = { StreetPaint = -1 }
				end,
				function(p)
					p.Crates = { StreetPaint = 1.5 }
				end,
				function(p)
					p.Crates = { StreetPaint = CrateConfig.MaxOwned + 1 }
				end,
				function(p)
					p.Crates = { StreetPaint = "3" }
				end,
				function(p)
					p.CrateLog = nil
				end,
				function(p)
					p.CrateLog = { a = entry() }
				end,
				function(p)
					for _ = 1, CrateConfig.LogSize + 1 do
						table.insert(p.CrateLog, entry())
					end
				end,
				function(p)
					p.CrateLog = { "junk" }
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.Extra = 1
						end),
					}
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.Dupe = nil
						end),
					}
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.Refund = 1.5
						end),
					}
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.Refund = -1
						end),
					}
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.At = -1
						end),
					}
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.SkinId = ""
						end),
					}
				end,
				function(p)
					p.CrateLog = {
						entry(function(e)
							e.Rarity = nil
						end),
					}
				end,
			}
			for index, change in bad do
				if accepts(change) then
					t.fail("bad v8 case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v8 -> v9 (weapons screen)", function()
		t.it("adds no passives and marks every skin copy already owned as seen, in instance order, and keeps everything else", function()
			local data = step(8, ProfileV8())
			t.expect(data.SchemaVersion).toBe(9)
			t.expect(data.Passives).toEqual({})
			t.expect(data.Seen).toEqual(V8_SEEN)
			for key, value in ProfileV8() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
			-- no skin copies: nothing seen; the free "Default" skin is never a key
			local plain = ProfileV8()
			plain.Inventory = {
				Items = {
					i1 = { ItemId = "InkAK", Serial = 1, AcquiredAt = NOW },
					i2 = { ItemId = "InkAK", SkinId = "Default", Serial = 0, AcquiredAt = NOW },
				},
				NextId = 3,
			}
			t.expect(step(8, plain).Seen).toEqual({})
		end)

		t.it("orders by instance number (i2 before i10), lists each skin once and survives a broken inventory", function()
			local v8 = ProfileV8()
			v8.Inventory = {
				Items = {
					i10 = { ItemId = "InkAK", SkinId = "InkAK_Chalk", Serial = 0, AcquiredAt = NOW },
					i2 = { ItemId = "InkPistol", SkinId = "InkPistol_Koi", Serial = 1, AcquiredAt = NOW },
					i7 = { ItemId = "InkAK", SkinId = "InkAK_Chalk", Serial = 2, AcquiredAt = NOW }, -- a second copy
					i3 = { ItemId = "InkAK", Serial = 1, AcquiredAt = NOW },
				},
				NextId = 11,
			}
			t.expect(step(8, v8).Seen).toEqual({ "Skin:InkPistol_Koi", "Skin:InkAK_Chalk" })
			local broken = ProfileV8()
			broken.Inventory = "garbage" :: any
			t.expect(step(8, broken).Seen).toEqual({})
			local odd = ProfileV8()
			odd.Inventory.Items.i99 = "junk" :: any
			odd.Inventory.Items.i98 = { ItemId = "InkAK", SkinId = 42 } :: any
			t.expect(step(8, odd).Seen).toEqual(V8_SEEN)
		end)

		t.it("only adds what is missing (additive like v7 -> v8): stored tables are kept, a stored Seen gains the missing skins", function()
			local v8 = ProfileV8()
			v8.Passives = { InkAK = { "QuickMag" } }
			v8.Seen = { "Passive:InkAK.QuickMag", "Skin:InkAK_Chalk" }
			local data = step(8, v8)
			t.expect(data.Passives).toEqual({ InkAK = { "QuickMag" } })
			t.expect(data.Seen).toEqual({
				"Passive:InkAK.QuickMag",
				"Skin:InkAK_Chalk",
				"Skin:InkAK_Koi",
				"Skin:InkPistol_Koi",
				"Skin:InkAK_HiScore",
			})
			local odd = ProfileV8()
			odd.Passives = "lots" :: any
			t.expect(step(8, odd).Passives).toEqual({})
		end)

		t.it("migrates a stored v8 profile on load into a valid v9 profile, without repairs", function()
			local loaded = ProfileSchema.load(ProfileV8(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(8)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: ProfileSchema.ProfileData
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.Passives).toEqual({})
			t.expect(data.Seen).toEqual(V8_SEEN)
			t.expect(data.Crates).toEqual(ProfileV8().Crates)
			t.expect(data.Inventory).toEqual(ProfileV8().Inventory)
		end)

		t.it("loads the golden v9 profile untouched: two passives equipped, special splats, six keys seen", function()
			local golden = ProfileV9()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(9)
			t.expect(result.ToVersion).toBe(15) -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
			local expected = ProfileV9()
			expected.SchemaVersion = 15
			expected.KeyBinds = {} -- (key rebinding) v11 -> v12
			expected.Consumables = {}
			expected.Boosts = {}
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.Passives).toEqual({ InkAK = { "QuickMag" }, InkRPG = { "BigBang" } })
			t.expect(data.WeaponKills.TidalSlam).toBe(2) -- (D11) special ids are kept like weapon ids
			t.expect(#data.Seen).toBe(6)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.Passives).toEqual({ InkAK = { "QuickMag" }, InkRPG = { "BigBang" } })
			t.expect(view.Seen).toEqual(ProfileV9().Seen)
			t.expect(view.WeaponKills.TidalSlam).toBe(2)
			view.Passives.InkAK[1] = "DeepMag"
			table.insert(view.Seen, "Skin:Copy")
			t.expect(data.Passives.InkAK[1]).toBe("QuickMag") -- copies
			t.expect(#data.Seen).toBe(6)
			t.expect(golden).toEqual(ProfileV9()) -- never modified
		end)

		t.it("reconcile keeps passive lists (no duplicates, at most Slots; audit 2026-11-12: unknown ids too) and the newest Seen keys", function()
			local broken = ProfileCurrent() -- (Inventory) the current golden profile
			broken.Passives = {
				InkAK = { "QuickMag", "QuickMag", "Bogus", 7, "DeepMag", "SteadyGrip" }, -- a duplicate, unknown ids, over the slots
				InkRPG = { "QuickMag" }, -- another weapon's passive
				InkSniper = {}, -- empty: dropped
				TidalSlam = { "QuickMag" }, -- an ability: no passives
				Mystery = { "X" },
				InkPistol = "QuickDraw", -- not a list
			} :: any
			broken.Seen = { "Skin:InkAK_Koi", "Skin:InkAK_Koi", "", 7, string.rep("x", 65), "Passive:InkAK.QuickMag" } :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			-- (audit 2026-11-12, server_meta#1) ids this build does not know are kept in storage, left out of the view
			t.expect(data.Passives).toEqual({
				InkAK = { "QuickMag", "Bogus" },
				InkRPG = { "QuickMag" },
				TidalSlam = { "QuickMag" },
				Mystery = { "X" },
			})
			t.expect(ProfileSchema.toView(data).Passives).toEqual({ InkAK = { "QuickMag" } })
			t.expect(data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })
			t.expect(repairs).toEqual({ "Passives", "Seen" })
			t.expect(data.Inventory).toEqual(ProfileV12().Inventory)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- a locked passive is kept (unlocks are InventoryService's check; kills only grow)
			local locked = ProfileCurrent()
			locked.Passives = { InkSniper = { "BoltOil" } }
			local kept, keptRepairs = ProfileSchema.reconcile(locked, NOW)
			t.expect(kept.Passives).toEqual({ InkSniper = { "BoltOil" } })
			t.expect(keptRepairs).toEqual({})
			-- Seen over the cap keeps the newest keys, oldest first
			local full = ProfileCurrent()
			full.Seen = {}
			for index = 1, ProfileSchema.MaxSeen + 5 do
				table.insert(full.Seen, "Skin:K" .. index)
			end
			local trimmed, trimmedRepairs = ProfileSchema.reconcile(full, NOW)
			t.expect(#trimmed.Seen).toBe(ProfileSchema.MaxSeen)
			t.expect(trimmed.Seen[1]).toBe("Skin:K6")
			t.expect(trimmed.Seen[#trimmed.Seen]).toBe("Skin:K" .. (ProfileSchema.MaxSeen + 5))
			t.expect(trimmedRepairs).toEqual({ "Seen" })
			-- not tables at all: empty, nothing else lost
			local garbage = ProfileCurrent()
			garbage.Passives = "lots" :: any
			garbage.Seen = 5 :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Passives).toEqual({})
			t.expect(fixed.Seen).toEqual({})
			t.expect(garbageRepairs).toEqual({ "Passives", "Seen" })
			t.expect(fixed.Currency).toBe(ProfileV12().Currency)
			t.expect(fixed.WeaponKills).toEqual(ProfileV12().WeaponKills)
		end)

		t.it("validates Passives and Seen strictly", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(_p) end)).toBe(true)
			t.expect(accepts(function(p)
				p.Passives = ProfileV9().Passives
				p.Seen = ProfileV9().Seen
			end)).toBe(true)
			t.expect(accepts(function(p)
				p.Passives = { InkAK = { "QuickMag", "DeepMag" }, InkGrenade = { "BigSplash" } }
				for index = 1, ProfileSchema.MaxSeen do
					table.insert(p.Seen, "Skin:K" .. index)
				end
			end)).toBe(true)
			local bad: { (any) -> () } = {
				function(p)
					p.Passives = nil
				end,
				function(p)
					p.Passives = { "QuickMag" } -- an array, not item ids
				end,
				function(p)
					p.Passives = { InkAK = "QuickMag" }
				end,
				function(p)
					p.Passives = { InkAK = { "QuickMag", "SteadyGrip", "DeepMag" } } -- over the slots
				end,
				function(p)
					p.Passives = { InkAK = { "QuickMag", "QuickMag" } }
				end,
				function(p)
					p.Passives = { InkAK = { "" } }
				end,
				function(p)
					p.Passives = { InkAK = { 5 } }
				end,
				function(p)
					p.Passives = { InkAK = { a = "QuickMag" } }
				end,
				function(p)
					for index = 1, ProfileSchema.MaxPassiveWeapons + 1 do
						p.Passives["Weapon" .. index] = { "QuickMag" }
					end
				end,
				function(p)
					p.Seen = nil
				end,
				function(p)
					p.Seen = { a = "Skin:InkAK_Koi" }
				end,
				function(p)
					p.Seen = { "Skin:InkAK_Koi", "Skin:InkAK_Koi" }
				end,
				function(p)
					p.Seen = { "" }
				end,
				function(p)
					p.Seen = { string.rep("x", ProfileSchema.SeenKeyLength + 1) }
				end,
				function(p)
					p.Seen = { 7 }
				end,
				function(p)
					for index = 1, ProfileSchema.MaxSeen + 1 do
						table.insert(p.Seen, "Skin:K" .. index)
					end
				end,
			}
			for index, change in bad do
				if accepts(change) then
					t.fail("bad v9 case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v9 -> v10 (the Inventory)", function()
		t.it("adds no consumables and no boosts and keeps everything else", function()
			local data = step(9, ProfileV9())
			t.expect(data.SchemaVersion).toBe(10)
			t.expect(data.Consumables).toEqual({})
			t.expect(data.Boosts).toEqual({})
			for key, value in ProfileV9() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v7 -> v8): stored tables are kept, anything else becomes empty", function()
			local v9 = ProfileV9()
			v9.Consumables = { XpBoost = 1 }
			v9.Boosts = { Xp = 5 }
			local data = step(9, v9)
			t.expect(data.Consumables).toEqual({ XpBoost = 1 })
			t.expect(data.Boosts).toEqual({ Xp = 5 })
			local odd = ProfileV9()
			odd.Consumables = "lots" :: any
			odd.Boosts = 7 :: any
			local fixed = step(9, odd)
			t.expect(fixed.Consumables).toEqual({})
			t.expect(fixed.Boosts).toEqual({})
		end)

		t.it("migrates a stored v9 profile on load into a valid v10 profile, without repairs", function()
			local loaded = ProfileSchema.load(ProfileV9(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(9)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.Consumables).toEqual({})
			t.expect(data.Boosts).toEqual({})
			t.expect(data.Passives).toEqual(ProfileV9().Passives)
			t.expect(data.Seen).toEqual(ProfileV9().Seen)
		end)

		t.it("loads the golden v10 profile with its v10 fields untouched: three consumables held, a used-up reroll, a running and an ended boost", function()
			local golden = ProfileV10()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(10)
			t.expect(result.ToVersion).toBe(15) -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12
			local expected = ProfileV10()
			expected.SchemaVersion = 15
			expected.KeyBinds = {} -- (key rebinding) v11 -> v12
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.Consumables).toEqual({ XpBoost = 2, CoinBoost = 1, QuestReroll = 0 })
			t.expect(data.Boosts).toEqual({ Xp = 1791700000, Coins = 1791600000 })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.Consumables).toEqual({ XpBoost = 2, CoinBoost = 1, QuestReroll = 0 })
			t.expect(view.Boosts).toEqual({ Xp = 1791700000, Coins = 1791600000 })
			view.Consumables.XpBoost = 50
			view.Boosts.Xp = 0
			t.expect(data.Consumables.XpBoost).toBe(2) -- copies
			t.expect(data.Boosts.Xp).toBe(1791700000)
			t.expect(golden).toEqual(ProfileV10()) -- never modified
		end)

		t.it("reconcile keeps items and boost kinds with readable numbers, clamped (audit 2026-11-12: unknown ids too)", function()
			local broken = ProfileCurrent()
			broken.Consumables = { XpBoost = 3.9, CoinBoost = -2, QuestReroll = 1e9, Mystery = 4, [1] = 2 } :: any
			broken.Boosts = { Xp = 1791700000.7, Coins = 0 / 0, Speed = 1 } :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Consumables).toEqual({ XpBoost = 3, CoinBoost = 0, QuestReroll = ProfileSchema.MaxConsumablesOwned, Mystery = 4 })
			t.expect(data.Boosts).toEqual({ Xp = 1791700000, Speed = 1 })
			t.expect(repairs).toEqual({ "Consumables", "Boosts" })
			t.expect(data.Passives).toEqual(ProfileV12().Passives)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local garbage = ProfileCurrent()
			garbage.Consumables = "lots" :: any
			garbage.Boosts = 5 :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Consumables).toEqual({})
			t.expect(fixed.Boosts).toEqual({})
			t.expect(garbageRepairs).toEqual({ "Consumables", "Boosts" })
			t.expect(fixed.Currency).toBe(ProfileV12().Currency)
		end)

		t.it("validates Consumables and Boosts strictly", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(_p) end)).toBe(true)
			t.expect(accepts(function(p)
				p.Consumables = ProfileV12().Consumables
				p.Boosts = ProfileV12().Boosts
			end)).toBe(true)
			t.expect(accepts(function(p)
				p.Consumables = { XpBoost = ProfileSchema.MaxConsumablesOwned, CoinBoost = 0 }
				p.Boosts = { Xp = 0, Coins = ProfileSchema.MaxBoostUntil }
			end)).toBe(true)
			local bad: { (any) -> () } = {
				function(p)
					p.Consumables = nil
				end,
				function(p)
					p.Consumables = { [string.rep("x", 200)] = 1 } -- (audit 2026-11-12) not an id; an unknown id is kept
				end,
				function(p)
					p.Consumables = { 3 }
				end,
				function(p)
					p.Consumables = { XpBoost = -1 }
				end,
				function(p)
					p.Consumables = { XpBoost = ProfileSchema.MaxConsumablesOwned + 1 }
				end,
				function(p)
					p.Consumables = { XpBoost = 0.5 }
				end,
				function(p)
					p.Consumables = { XpBoost = "2" }
				end,
				function(p)
					p.Boosts = nil
				end,
				function(p)
					p.Boosts = { [string.rep("x", 200)] = 1 } -- (audit 2026-11-12) not a kind; an unknown kind is kept
				end,
				function(p)
					p.Boosts = { 1791700000 }
				end,
				function(p)
					p.Boosts = { Xp = -1 }
				end,
				function(p)
					p.Boosts = { Xp = 1.5 }
				end,
				function(p)
					p.Boosts = { Xp = ProfileSchema.MaxBoostUntil + 1 }
				end,
				function(p)
					p.Boosts = { Coins = "soon" }
				end,
			}
			for index, change in bad do
				if accepts(change) then
					t.fail("bad v10 case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v10 -> v11 (Equip frame v2: Random loadout slots)", function()
		t.it("only moves the version: every v10 field is kept", function()
			local data = step(10, ProfileV10())
			t.expect(data.SchemaVersion).toBe(11)
			for key, value in ProfileV10() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("loads the golden v11 profile with its v11 fields untouched: loadout 2 rolls its Primary", function()
			local golden = ProfileV11()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(11)
			t.expect(result.ToVersion).toBe(15) -- (key rebinding) v11 -> v12 adds KeyBinds
			local expected = ProfileV11()
			expected.SchemaVersion = 15
			expected.KeyBinds = {}
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.Loadouts[2].Random).toEqual({ Primary = true })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.Inventory.Loadouts[2].Random).toEqual({ Primary = true })
			t.expect(view.Inventory.Loadouts[1].Random).toBeNil()
			view.Inventory.Loadouts[2].Random.Utility = true
			t.expect(data.Loadouts[2].Random.Utility).toBeNil() -- a copy
		end)

		t.it("reconcile keeps valid Random slots and drops the rest", function()
			local broken = ProfileCurrent()
			broken.Loadouts[1].Random = { Primary = true, Utility = "yes", Mystery = true } :: any
			broken.Loadouts[3].Random = {} :: any
			broken.Loadouts[4].Random = 7 :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Loadouts[1].Random).toEqual({ Primary = true })
			t.expect(data.Loadouts[2].Random).toEqual({ Primary = true })
			t.expect(data.Loadouts[3].Random).toBeNil()
			t.expect(data.Loadouts[4].Random).toBeNil()
			t.expect(repairs).toEqual({ "Loadouts" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("validates Random strictly", function()
			local function accepts(random: any): boolean
				local profile: any = ProfileSchema.new(NOW)
				profile.Loadouts[1].Random = random
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(nil)).toBe(true)
			t.expect(accepts({ Primary = true, Special = true })).toBe(true)
			for index, bad in { {}, { Primary = false }, { Mystery = true }, { true }, "Primary" } :: { any } do
				if accepts(bad) then
					t.fail("bad Random case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("v11 -> v12 (InkShot Settings: key rebinding)", function()
		t.it("adds an empty KeyBinds (nothing rebound) and keeps everything else", function()
			local data = step(11, ProfileV11())
			t.expect(data.SchemaVersion).toBe(12)
			t.expect(data.KeyBinds).toEqual({})
			for key, value in ProfileV11() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v9 -> v10): a stored table is kept, anything else becomes empty", function()
			local v11 = ProfileV11()
			v11.KeyBinds = { Reload = { "T" } }
			t.expect(step(11, v11).KeyBinds).toEqual({ Reload = { "T" } })
			local odd = ProfileV11()
			odd.KeyBinds = "R" :: any
			t.expect(step(11, odd).KeyBinds).toEqual({})
		end)

		t.it("migrates a stored v11 profile on load into a valid v12 profile, without repairs", function()
			local loaded = ProfileSchema.load(ProfileV11(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(11)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.KeyBinds).toEqual({})
			t.expect(data.Loadouts[2].Random).toEqual({ Primary = true })
		end)

		t.it("loads the golden v12 profile untouched: Reload on T, Squid without its spare, Score-Board on Caps Lock, no Lobby key", function()
			local golden = ProfileV12()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(12)
			t.expect(result.ToVersion).toBe(15)
			local expected = ProfileV12()
			expected.SchemaVersion = 15 -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decisions 1 and 6) so do v13 -> v14 and v14 -> v15
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true) -- (live audit 2026-11-06) v12 -> v13 moves the version; nothing else changes
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			local binds = { Reload = { "T" }, Squid = { "LeftShift" }, Leaderboard = { "CapsLock" }, Lobby = {} }
			t.expect(data.KeyBinds).toEqual(binds)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.KeyBinds).toEqual(binds)
			view.KeyBinds.Reload[1] = "Y"
			t.expect(data.KeyBinds.Reload[1]).toBe("T") -- a copy
			t.expect(golden).toEqual(ProfileV12()) -- never modified
		end)

		t.it("reconcile keeps the usable rows: repeats, reserved and unknown keys and rows dropped, rows equal to the defaults left out", function()
			local broken = ProfileCurrent()
			broken.KeyBinds = {
				Reload = { "T", "T", "Escape" },
				Mystery = { "Q" },
				Jump = "Space",
				Melee = { "F" },
				Map = { "T" },
				Lobby = {},
				[1] = { "X" },
			} :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			-- Map's only key is Reload's: nothing usable, so Map keeps its default (M); Melee's F is its default
			t.expect(data.KeyBinds).toEqual({ Reload = { "T" }, Lobby = {} })
			t.expect(repairs).toEqual({ "KeyBinds" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local garbage = ProfileCurrent()
			garbage.KeyBinds = 42 :: any
			local fixed = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.KeyBinds).toEqual({})
			t.expect(fixed.Currency).toBe(ProfileV12().Currency)
		end)

		t.it("validates KeyBinds strictly", function()
			local function accepts(binds: any): boolean
				local profile: any = ProfileSchema.new(NOW)
				profile.KeyBinds = binds
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts({})).toBe(true)
			t.expect(accepts({ Reload = { "T" }, Lobby = {}, Fire = { "MouseButton3", "F" }, Melee = { "MouseButton1" } })).toBe(true)
			for index, bad in {
				"R",
				{ Reload = "T" },
				{ Mystery = { "T" } },
				{ Reload = { "Escape" } },
				{ Reload = { "K" } },
				{ Reload = { "W" } },
				{ Reload = { "T" }, Melee = { "T" } },
				{ Reload = { "T", "Y", "U" } },
				{ Reload = { "NoSuchKey" } },
				{ Reload = { "ButtonA" } },
				{ Reload = { 5 } },
				{ [1] = { "T" } },
				{ Reload = { [2] = "T" } },
			} :: { any } do
				if accepts(bad) then
					t.fail("bad KeyBinds case " .. index .. " was accepted")
				end
			end
			t.expect(accepts(nil)).toBe(false)
		end)
	end)
	-- (live audit 2026-11-06, reference/live_audit_2026-11-06/fixes/data_v13) a version-only bump: servers before v13
	-- refuse v13 profiles as FutureVersion instead of dropping SkinByGun / Gems / Missions on their first save
	t.describe("v12 -> v13 (live audit: version only)", function()
		t.it("only moves the version: every field of a v12 profile, Gems / Missions / SkinByGun included, is kept", function()
			local before = ProfileV12()
			before.Gems = 1200
			before.SkinByGun = { InkAK = "Koi" }
			before.Missions = { Day = 20000, Daily = {}, LastDay = 19999 }
			local data = step(12, before)
			t.expect(data.SchemaVersion).toBe(13)
			local expected = ProfileV12()
			expected.Gems = 1200
			expected.SkinByGun = { InkAK = "Koi" }
			expected.Missions = { Day = 20000, Daily = {}, LastDay = 19999 }
			expected.SchemaVersion = 13
			t.expect(data).toEqual(expected)
		end)

		t.it("a profile newer than the server is Future and returned untouched (what a v12 build now does with v13)", function()
			local stored = ProfileV12()
			stored.SchemaVersion = Migrations.CurrentVersion + 1
			stored.Gems = 500
			local result = Migrations.run(stored, { Now = NOW })
			t.expect(result.Future).toBe(true)
			t.expect(result.Error).toBeNil()
			t.expect(result.Data).toEqual(stored)
			t.expect((result.Data :: any).Gems).toBe(500)
		end)
	end)

	-- (audit 2026-11-13, decision 1, server_meta#5) the server-only PurchaseLog arrives at v14, a version-only bump like
	-- v12 -> v13: reconcile gives a profile without one {} (no repair), and servers before v14 refuse v14 profiles as
	-- FutureVersion instead of dropping the log on their first save. Audit/Server/PurchaseLog checks the log itself.
	t.describe("v13 -> v14 (audit 2026-11-13: the purchase log, version only)", function()
		t.it("only moves the version: every field of a v13 profile is kept and no log is made up", function()
			local before = ProfileV12()
			before.SchemaVersion = 13
			before.Gems = 1200
			before.SkinByGun = { InkAK = "Koi" }
			local data = step(13, before)
			t.expect(data.SchemaVersion).toBe(14)
			local expected = ProfileV12()
			expected.Gems = 1200
			expected.SkinByGun = { InkAK = "Koi" }
			expected.SchemaVersion = 14
			t.expect(data).toEqual(expected)
			t.expect(data.PurchaseLog).toBeNil()
		end)

		t.it("loads a stored v13 profile with an empty log and no repairs; a stored log is kept as it is", function()
			local stored = ProfileV12()
			stored.SchemaVersion = 13
			local loaded = ProfileSchema.load(stored, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(13)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.SchemaVersion).toBe(15) -- (audit 2026-11-13, decision 6) a load ends at v15
			t.expect(data.PurchaseLog).toEqual({})
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local row = { At = NOW - 60, PurchaseId = "p-1", ProductId = 7001, Robux = 99, Kind = "Pack", Id = "Gems500", Grant = "Gems:500" }
			local current = ProfileCurrent()
			current.PurchaseLog = { row }
			local again = ProfileSchema.load(current, NOW)
			t.expect(again.Error).toBeNil()
			t.expect(again.Migrated).toBe(false)
			t.expect(again.Repairs).toEqual({})
			t.expect((again.Data :: any).PurchaseLog).toEqual({ row })
		end)
	end)

	-- (audit 2026-11-13, decision 6, server_match#2) the profile-backed ranked record arrives at v15, a version-only bump like
	-- v13 -> v14: a profile holds no Ranked until its first ranked match (no repair), and servers before v15 refuse v15
	-- profiles as FutureVersion instead of dropping the record on their first save. Audit/Server/RankedProfile checks the
	-- record itself.
	t.describe("v14 -> v15 (audit 2026-11-13: the ranked record, version only)", function()
		t.it("only moves the version: every field of a v14 profile is kept and no record is made up", function()
			local before = ProfileV12()
			before.SchemaVersion = 14
			before.Gems = 1200
			before.PurchaseLog = {}
			local data = step(14, before)
			t.expect(data.SchemaVersion).toBe(15)
			local expected = ProfileV12()
			expected.Gems = 1200
			expected.PurchaseLog = {}
			expected.SchemaVersion = 15
			t.expect(data).toEqual(expected)
			t.expect(data.Ranked).toBeNil()
		end)

		t.it("loads a stored v14 profile without a ranked record and without repairs", function()
			local stored = ProfileV12()
			stored.SchemaVersion = 14
			local loaded = ProfileSchema.load(stored, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(14)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.SchemaVersion).toBe(15)
			t.expect(data.Ranked).toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)
	end)

	t.describe("other versions", function()
		t.it("leaves current profiles untouched", function()
			local current = ProfileSchema.new(NOW)
			local result = Migrations.run(current, { Now = NOW })
			t.expect(result.FromVersion).toBe(Migrations.CurrentVersion)
			t.expect(result.ToVersion).toBe(Migrations.CurrentVersion)
			t.expect(result.Data).toEqual(current)
			t.expect(result.Data == current).toBe(false)
		end)

		t.it("flags profiles written by a newer server", function()
			local result = Migrations.run({ SchemaVersion = 99, Level = 3 }, { Now = NOW })
			t.expect(result.Future).toBe(true)
			t.expect(result.Error).toBeNil()
			t.expect(result.Data.Level).toBe(3)
		end)

		t.it("reports malformed versions as errors", function()
			t.expect(Migrations.run({ SchemaVersion = "one" }, { Now = NOW }).Error).never.toBeNil()
			t.expect(Migrations.run(42, { Now = NOW }).Error).never.toBeNil()
		end)
	end)

	t.describe("loading stored profiles", function()
		t.it("migrates a stored v0 profile on load, then saves the current version with a backup of the original", function()
			local harness = Support.harness()
			harness.Store:Seed("Player_77", ProfileV0())
			local player, profile = Support.load(harness, 77)
			t.expect(profile.LoadOutcome).toBe("Migrated")
			t.expect(profile.FromVersion).toBe(0)
			t.expect(profile.Data.Level).toBe(4)
			t.expect(profile.Data.Logins).toBe(1)

			-- Nothing is written over the original until the first save.
			local beforeSave = harness.Store:Peek("Player_77")
			t.expect(beforeSave.Profile).toEqual(ProfileV0())

			local ok = harness.Manager:SaveAsync(profile, "Manual", false)
			t.expect(ok).toBe(true)
			local record = harness.Store:Peek("Player_77")
			t.expect(record.Format).toBe(1)
			t.expect(record.Profile.SchemaVersion).toBe(Migrations.CurrentVersion)
			t.expect(record.Profile.Level).toBe(4)
			t.expect(record.MigrationBackup.FromVersion).toBe(0)
			t.expect(record.MigrationBackup.Profile).toEqual(ProfileV0())
			t.expect(harness.Manager:IsLoaded(player)).toBe(true)
		end)

		t.it("migrates the golden v3 record in its envelope and keeps the v3 profile as MigrationBackup", function()
			local harness = Support.harness()
			harness.Store:Seed("Player_2353", {
				Format = 1,
				Profile = ProfileV3(),
				CreatedAt = 1790710103,
				SavedAt = 1791067910,
				SaveCount = 914,
				LoadCount = 208,
				MigrationBackup = { FromVersion = 2, At = 1791055774, Profile = { SchemaVersion = 2 } },
			})
			local _, profile = Support.load(harness, 2353)
			t.expect(profile.LoadOutcome).toBe("Migrated")
			t.expect(profile.FromVersion).toBe(3)
			t.expect(profile.ReadOnly).toBe(false)
			t.expect(profile.Data.Currency).toBe(30297)
			t.expect(profile.Data.Logins).toBe(209)
			t.expect((harness.Manager:SaveAsync(profile, "Manual", false))).toBe(true)
			local record = harness.Store:Peek("Player_2353")
			t.expect(record.Profile.SchemaVersion).toBe(15)
			t.expect(record.Profile.WeaponKills).toEqual({})
			t.expect(record.Profile.Quests).toEqual(emptyQuests()) -- (v6) drawn by QuestService, not by the load
			t.expect(record.Profile.EquippedTitle).toBe("") -- (v7) TitleService equips Developer for developers, not the load
			t.expect(record.Profile.Crates).toEqual({}) -- (v8) no crates
			t.expect(record.Profile.CrateLog).toEqual({})
			t.expect(record.Profile.Passives).toEqual({}) -- (v9) no passive equipped, no skin copy to mark seen
			t.expect(record.Profile.Seen).toEqual({})
			t.expect(record.Profile.Consumables).toEqual({}) -- (v10) no consumables, no boost
			t.expect(record.Profile.Boosts).toEqual({})
			t.expect(record.Profile.OwnedWeapons).toBeNil()
			t.expect(record.SaveCount).toBe(915)
			t.expect(record.MigrationBackup.FromVersion).toBe(3)
			t.expect(record.MigrationBackup.Profile).toEqual(ProfileV3())
		end)
	end)
end
