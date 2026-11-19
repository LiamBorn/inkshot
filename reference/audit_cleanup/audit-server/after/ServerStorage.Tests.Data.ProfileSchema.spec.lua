--!strict
-- DataService/ProfileSchema: defaults, repair, validation and the owner view (Chat 20; schema v4 and the
-- wave H inventory view: Chat 35; schema v6 and the quests view: weekly quests build, server helper, 2026-10-10;
-- schema v7 and the view's EquippedTitle: titles build, helper A, 2026-10-12; schema v8 (Crates, CrateLog) and the view's
-- Crates: skin crates build, helper A, 2026-10-12; schema v9 (Passives, Seen) and the view's Passives / Seen: weapons
-- screen build, helper S, 2026-10-13; schema v10 (Consumables, Boosts) and the view's Consumables / Boosts: InkShot
-- Inventory build, helper S, 2026-10-13).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local DataFolder = ServerScriptService.Server.Services.DataService
local ProfileSchema = require(DataFolder.ProfileSchema)
local SettingsSchema = require(DataFolder.SettingsSchema)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1700000000

-- Every slot shows the free default skin (no skin items exist; user decision 2026-10-04).
local STARTER_SKINS = { Primary = "Default", Secondary = "Default", Utility = "Default" }

local function keys(data: any): { string }
	local list: { string } = {}
	for _, copy in data.Inventory.Items do
		table.insert(list, copy.SkinId or copy.ItemId)
	end
	table.sort(list)
	return list
end

return function(t: TestKit.Context)
	t.describe("defaults", function()
		t.it("creates a level 1 v10 profile with the starter copies, four starter loadouts and start items", function()
			local profile = ProfileSchema.new(NOW)
			t.expect(profile.SchemaVersion).toBe(ProfileSchema.CurrentVersion)
			-- v2: RecentMatches; v3: Ivory arsenal ids; v4: wave H inventory; v5: weapon showroom store + splats;
			-- v6: weekly quests (none drawn yet: QuestService draws on load); v7: titles (none worn, none owned);
			-- v8: skin crates (none owned, none opened); v9: weapons screen (no passive equipped, nothing seen);
			-- v10: the Inventory (no consumables, no boost used); v11: Equip frame v2 (no Random loadout slot);
			-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged
			-- (audit 2026-11-13, decision 1); v15: no ranked record before the first ranked match (audit 2026-11-13, decision 6)
			t.expect(profile.SchemaVersion).toBe(15)
			t.expect(profile.Ranked).toBeNil()
			t.expect(profile.PurchaseLog).toEqual({})
			t.expect(profile.KeyBinds).toEqual({})
			t.expect(profile.Passives).toEqual({})
			t.expect(profile.Seen).toEqual({})
			t.expect(profile.Consumables).toEqual({})
			t.expect(profile.Boosts).toEqual({})
			t.expect(profile.Quests).toEqual({ Week = 0, Slots = {}, LastWeek = {} })
			t.expect(profile.EquippedTitle).toBe("")
			t.expect(profile.Crates).toEqual({})
			t.expect(profile.CrateLog).toEqual({})
			t.expect(profile.Receipts).toEqual({})
			t.expect(profile.GiftTokens).toEqual({})
			t.expect(profile.PendingGift).toBeNil()
			t.expect(profile.WeaponKills).toEqual({})
			t.expect(profile.RecentMatches).toEqual({})
			t.expect(profile.Level).toBe(1)
			t.expect(profile.Xp).toBe(0)
			t.expect(profile.TotalXp).toBe(0)
			t.expect(profile.Currency).toBe(0)
			t.expect(profile.OwnedCosmetics).toEqual({ "TentacleHair", "RoundEyes", "InkTee" })
			t.expect(profile.Settings).toEqual(SettingsSchema.defaults())
			t.expect(profile.Stats).toEqual({ Matches = 0, Wins = 0, Kills = 0, Deaths = 0, TurfInked = 0 })
			t.expect(profile.Medals).toEqual({})
			t.expect(profile.RecentMatchIds).toEqual({})
			t.expect(profile.CreatedAt).toBe(NOW)
			t.expect(profile.Logins).toBe(0)
			t.expect(#profile.Loadouts).toBe(4)
			for index = 1, 4 do
				t.expect(profile.Loadouts[index]).toEqual({
					Primary = "InkAK",
					Secondary = "InkPistol",
					Utility = "InkGrenade",
					Special = "TidalSlam",
					Skins = STARTER_SKINS,
				})
			end
			t.expect(profile.SelectedLoadout).toBe(1)
			t.expect(profile.Favorites).toEqual({})
			t.expect(profile.Inventory.NextId).toBe(4)
			t.expect(profile.Inventory.Items.i1).toEqual({ ItemId = "InkAK", Serial = 0, AcquiredAt = NOW })
			t.expect(profile.Inventory.Items.i2).toEqual({ ItemId = "InkPistol", Serial = 0, AcquiredAt = NOW })
			t.expect(profile.Inventory.Items.i3).toEqual({ ItemId = "InkGrenade", Serial = 0, AcquiredAt = NOW })
			t.expect(keys(profile)).toEqual({ "InkAK", "InkGrenade", "InkPistol" })
		end)

		t.it("passes its own validation and reconciles to itself", function()
			local profile = ProfileSchema.new(NOW)
			local ok, why = ProfileSchema.validate(profile)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			local reconciled, repairs = ProfileSchema.reconcile(profile, NOW)
			t.expect(repairs).toEqual({})
			t.expect(reconciled).toEqual(profile)
		end)

		t.it("returns independent tables on every call", function()
			local a = ProfileSchema.new(NOW)
			local b = ProfileSchema.new(NOW)
			a.Loadouts[1].Primary = "InkSniper"
			a.Loadouts[2].Skins.Primary = "InkAK_Gold"
			a.Inventory.Items.i1.Serial = 9
			t.expect(b.Loadouts[1].Primary).toBe("InkAK")
			t.expect(b.Loadouts[2].Skins.Primary).toBe("Default")
			t.expect(b.Inventory.Items.i1.Serial).toBe(0)
		end)
	end)

	t.describe("reconcile", function()
		t.it("repairs invalid and missing fields and drops unknown ones", function()
			local broken: any = ProfileSchema.new(NOW)
			broken.Level = 0 / 0
			broken.Xp = -5
			broken.Currency = 12.7
			broken.Stats = nil
			broken.Settings.FieldOfView = 500
			broken.OwnedWeapons = { "InkAK" } -- a v3 field: dropped
			broken.Hacked = true
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Level).toBe(1)
			t.expect(data.Xp).toBe(0)
			t.expect(data.Currency).toBe(12)
			t.expect(data.Stats).toEqual({ Matches = 0, Wins = 0, Kills = 0, Deaths = 0, TurfInked = 0 })
			t.expect(data.Settings.FieldOfView).toBe(100)
			t.expect((data :: any).Hacked).toBeNil()
			t.expect((data :: any).OwnedWeapons).toBeNil()
			for _, field in { "Level", "Xp", "Currency", "Stats", "Settings.FieldOfView", "dropped Hacked", "dropped OwnedWeapons" } do
				t.expect(repairs).toContain(field)
			end
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("repairs loadouts: bad ids get the starter's, bad skin entries are dropped, exactly four", function()
			local broken: any = ProfileSchema.new(NOW)
			local first: any = {
				Primary = "InkSniper",
				Secondary = 5,
				Utility = "InkRPG",
				Special = "",
				Skins = { Primary = "InkSniper_Gold", Melee = "X", Utility = 7 },
			}
			local garbage: any = "garbage"
			broken.Loadouts = { first, garbage }
			broken.SelectedLoadout = 9
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(#data.Loadouts).toBe(4)
			t.expect(data.Loadouts[1]).toEqual({
				Primary = "InkSniper",
				Secondary = "InkPistol",
				Utility = "InkRPG",
				Special = "TidalSlam",
				Skins = { Primary = "InkSniper_Gold" },
			})
			t.expect(data.Loadouts[2].Primary).toBe("InkAK")
			t.expect(data.Loadouts[4].Skins).toEqual(STARTER_SKINS)
			t.expect(data.SelectedLoadout).toBe(4)
			t.expect(repairs).toContain("Loadouts")
			t.expect(repairs).toContain("SelectedLoadout")
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("repairs the inventory: keeps readable copies, renumbers bad serials, fixes NextId, prunes favourites", function()
			local broken: any = ProfileSchema.new(NOW)
			broken.Inventory.Items.i3 = { ItemId = "InkPistol", Serial = -2, AcquiredAt = 0 / 0, Extra = 1 }
			broken.Inventory.Items.i4 = { SkinId = "InkPistol_Ivory", Serial = 4, AcquiredAt = 1 } -- no ItemId: unreadable
			broken.Inventory.Items.i40 = { ItemId = "InkSniper", Serial = 12, AcquiredAt = 5 }
			broken.Inventory.Items[string.rep("k", 40)] = { ItemId = "InkRPG", Serial = 1, AcquiredAt = 5 }
			broken.Inventory.NextId = 2
			broken.Favorites = { "i40", "i40", "i99", 7 :: any }
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Inventory.Items.i3).toEqual({ ItemId = "InkPistol", Serial = 0, AcquiredAt = NOW })
			t.expect(data.Inventory.Items.i4).toBeNil()
			t.expect(data.Inventory.Items.i40.Serial).toBe(12)
			t.expect(data.Inventory.NextId).toBe(41)
			t.expect(data.Favorites).toEqual({ "i40" })
			t.expect(repairs).toContain("Inventory")
			t.expect(repairs).toContain("Favorites")
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("clamps levels above the cap and caps XP at the max level", function()
			local data = ProfileSchema.reconcile({ Level = 5000, Xp = 10 ^ 9 }, NOW)
			t.expect(data.Level).toBe(100)
			t.expect(data.Xp).toBe(800 + 350 * 100)
		end)

		t.it("turns a non-table into a default-shaped profile", function()
			local data, repairs = ProfileSchema.reconcile("garbage", NOW)
			t.expect(data.Level).toBe(1)
			t.expect(#data.Loadouts).toBe(4)
			t.expect(#repairs > 0).toBe(true)
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)
	end)

	t.describe("validate", function()
		local function withChange(change: (any) -> ()): (boolean, string?)
			local profile: any = ProfileSchema.new(NOW)
			change(profile)
			return ProfileSchema.validate(profile)
		end

		t.it("rejects out-of-range, malformed and unknown values", function()
			local cases: { (any) -> () } = {
				function(p)
					p.Level = 0
				end,
				function(p)
					p.Level = 101
				end,
				function(p)
					p.Xp = 1.5
				end,
				function(p)
					p.Currency = -1
				end,
				function(p)
					p.Currency = 0 / 0
				end,
				function(p)
					p.OwnedCosmetics = { a = "b" }
				end,
				function(p)
					p.Settings.MouseSensitivity = 99
				end,
				function(p)
					p.Stats.Kills = -1
				end,
				function(p)
					p.SchemaVersion = ProfileSchema.CurrentVersion + 1
				end,
				function(p) -- (Chat 27B) a malformed match summary
					p.RecentMatches = { { MatchId = "m", ModeId = "TurfWar", MapId = "X", Result = "Victory", EndedAt = 1 } }
				end,
				function(p)
					p.Medals = { MVP = 1.5 }
				end,
				function(p)
					p.RecentMatchIds = { 1 }
				end,
				function(p) -- (v4) an unknown top-level field
					p.OwnedWeapons = { "InkAK" }
				end,
				function(p)
					p.Loadouts[5] = p.Loadouts[1]
				end,
				function(p)
					p.Loadouts[2].Special = nil
				end,
				function(p)
					p.Loadouts[3].Skins = { Melee = "InkAK_Dark" }
				end,
				function(p)
					p.Loadouts[1].Extra = true
				end,
				function(p)
					p.SelectedLoadout = 0
				end,
				function(p)
					p.SelectedLoadout = 2.5
				end,
				function(p)
					p.Inventory.Items.i1.Serial = -1
				end,
				function(p)
					p.Inventory.Items.i1.ItemId = ""
				end,
				function(p)
					p.Inventory.Items.i2.Price = 5
				end,
				function(p)
					p.Inventory.NextId = 3 -- i3 exists
				end,
				function(p)
					p.Inventory.Extra = {}
				end,
				function(p)
					p.Favorites = { "i99" }
				end,
				function(p)
					p.Favorites = { "i1", "i1" }
				end,
				function(p) -- (v7, titles) a title the profile doesn't own
					p.EquippedTitle = "GoldVolt"
				end,
				function(p) -- (v7) not a string
					p.EquippedTitle = false
				end,
				function(p) -- (v8, skin crates) a key that is not an id (audit 2026-11-12: an unknown crate id is kept)
					p.Crates = { [7] = 1 }
				end,
				function(p) -- (v8) a negative count
					p.Crates = { StreetPaint = -1 }
				end,
				function(p) -- (v8) a log entry with an unknown field
					p.CrateLog = { { At = NOW, CrateId = "StreetPaint", SkinId = "InkAK_Chalk", Rarity = "Common", Dupe = false, Refund = 0, X = 1 } }
				end,
				function(p) -- (v9, weapons screen) more passives than slots
					p.Passives = { InkAK = { "QuickMag", "SteadyGrip", "DeepMag" } }
				end,
				function(p) -- (v9) a passive list that isn't a list
					p.Passives = { InkAK = "QuickMag" }
				end,
				function(p) -- (v9) a key seen twice
					p.Seen = { "Skin:InkAK_Koi", "Skin:InkAK_Koi" }
				end,
				function(p) -- (v9) Seen missing
					p.Seen = nil
				end,
				function(p) -- (v10, Inventory) a key that is not an id (audit 2026-11-12: an unknown consumable id is kept)
					p.Consumables = { [7] = 1 }
				end,
				function(p) -- (v10) over MaxOwned
					p.Consumables = { XpBoost = 1000 }
				end,
				function(p) -- (v10) a fractional count
					p.Consumables = { XpBoost = 1.5 }
				end,
				function(p) -- (v10) Consumables missing
					p.Consumables = nil
				end,
				function(p) -- (v10) a key that is not a kind (audit 2026-11-12: an unknown boost kind is kept)
					p.Boosts = { [7] = NOW }
				end,
				function(p) -- (v10) a fractional time
					p.Boosts = { Xp = NOW + 0.5 }
				end,
				function(p) -- (v10) Boosts missing
					p.Boosts = nil
				end,
			}
			for index, change in cases do
				local ok = withChange(change)
				if ok then
					t.fail("case " .. index .. " was accepted")
				end
			end
		end)

		t.it("accepts normal progress, purchases and loadout changes", function()
			local ok, why = withChange(function(p)
				p.Level = 12
				p.Xp = 40
				p.TotalXp = 50000
				p.Currency = 1234
				p.Medals = { TurfKing = 3 }
				p.RecentMatchIds = { "match-1" }
				p.Stats.Wins = 5
				p.Inventory.Items.i7 = { ItemId = "InkSniper", Serial = 3, AcquiredAt = NOW }
				p.Inventory.Items.i8 = { ItemId = "InkSniper", SkinId = "InkSniper_Gold", Serial = 1, AcquiredAt = NOW }
				p.Inventory.NextId = 9
				p.Loadouts[2].Primary = "InkSniper"
				p.Loadouts[2].Skins.Primary = "InkSniper_Gold"
				p.SelectedLoadout = 2
				p.Favorites = { "i7" }
			end)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
		end)
	end)

	t.describe("view", function()
		t.it("exposes the owner fields with the level threshold and the legacy loadout view", function()
			local profile = ProfileSchema.new(NOW)
			profile.Level = 3
			profile.Xp = 77
			profile.Loadouts[2].Utility = "InkRPG"
			profile.Loadouts[2].Skins.Utility = "Default"
			profile.SelectedLoadout = 2
			local view = ProfileSchema.toView(profile)
			t.expect(view.SchemaVersion).toBe(ProfileSchema.CurrentVersion)
			t.expect(view.RecentMatches).toEqual({}) -- (Chat 27B)
			t.expect(view.Level).toBe(3)
			t.expect(view.Xp).toBe(77)
			t.expect(view.XpToNextLevel).toBe(800 + 350 * 3)
			-- legacy fields for code that predates slots: the selected loadout, a non-sub utility -> the default sub
			t.expect(view.Loadout).toEqual({ WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })
			t.expect(view.OwnedWeapons).toEqual({ "InkAK", "InkPistol" })
			t.expect(view.Settings).toEqual(profile.Settings)
			t.expect(view.Stats).toEqual(profile.Stats)
			t.expect((view :: any).Medals).toBeNil()
			t.expect((view :: any).RecentMatchIds).toBeNil()
			-- (v5, weapon showroom S18) the splats per weapon are the owner's; receipts and gifts stay server-only
			t.expect((view :: any).WeaponKills).toEqual({})
			t.expect((view :: any).Receipts).toBeNil()
			t.expect((view :: any).GiftTokens).toBeNil()
			t.expect((view :: any).PendingGift).toBeNil()
			-- (v6, weekly quests) none drawn yet
			t.expect(view.Quests).toEqual({ Enabled = QuestConfig.Enabled, Week = 0, ResetsAt = 0, Slots = {} })
			-- (v7, titles) no title worn
			t.expect(view.EquippedTitle).toBe("")
			-- (v8, skin crates) no crates; the opening log stays server-only
			t.expect(view.Crates).toEqual({})
			t.expect((view :: any).CrateLog).toBeNil()
			-- (v9, weapons screen) no passive equipped, nothing seen
			t.expect(view.Passives).toEqual({})
			t.expect(view.Seen).toEqual({})
			-- (v10, Inventory) no consumables, no boost
			t.expect(view.Consumables).toEqual({})
			t.expect(view.Boosts).toEqual({})
		end)

		t.it("(v10) shows the consumables held and the boosts' end times as copies; reconcile cleans them", function()
			local profile = ProfileSchema.new(NOW)
			profile.Consumables = { XpBoost = 2, QuestReroll = 0 }
			profile.Boosts = { Xp = NOW + 1800, Coins = NOW - 60 }
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile)
			t.expect(view.Consumables).toEqual({ XpBoost = 2, QuestReroll = 0 })
			t.expect(view.Boosts).toEqual({ Xp = NOW + 1800, Coins = NOW - 60 })
			local held = view.Consumables :: any
			held.XpBoost = 99
			local boosts = view.Boosts :: any
			boosts.Xp = 0
			t.expect(profile.Consumables.XpBoost).toBe(2)
			t.expect(profile.Boosts.Xp).toBe(NOW + 1800)
			-- reconcile: counts floored / clamped, unreadable times and keys that are not ids dropped; (audit 2026-11-12,
			-- server_meta#1) ids and kinds this build does not know are KEPT in storage and left out of the view
			profile.Consumables = { XpBoost = 2.7, CoinBoost = -3, QuestReroll = 5000, Mystery = 1, [7] = 1 } :: any
			profile.Boosts = { Xp = NOW + 10.9, Coins = "soon", Speed = NOW } :: any
			local data, repairs = ProfileSchema.reconcile(profile, NOW)
			t.expect(data.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999, Mystery = 1 })
			t.expect(data.Boosts).toEqual({ Xp = NOW + 10, Speed = NOW })
			t.expect(repairs).toEqual({ "Consumables", "Boosts" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local shown = ProfileSchema.toView(data)
			t.expect(shown.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999 })
			t.expect(shown.Boosts).toEqual({ Xp = NOW + 10 })
		end)

		t.it("(v9) shows the equipped passives per weapon and the seen keys as copies", function()
			local profile = ProfileSchema.new(NOW)
			profile.WeaponKills = { InkAK = 60, InkGrenade = 12 }
			profile.Passives = { InkAK = { "SteadyGrip", "QuickMag" }, InkGrenade = { "LongThrow" } }
			profile.Seen = { "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" }
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile)
			t.expect(view.Passives).toEqual({ InkAK = { "SteadyGrip", "QuickMag" }, InkGrenade = { "LongThrow" } })
			t.expect(view.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })
			local passives = view.Passives :: any
			passives.InkAK[1] = "DeepMag"
			passives.InkPistol = { "QuickDraw" }
			table.insert(view.Seen :: any, "Skin:InkPistol_Koi")
			t.expect(profile.Passives.InkAK[1]).toBe("SteadyGrip")
			t.expect(profile.Passives.InkPistol).toBeNil()
			t.expect(#profile.Seen).toBe(2)
		end)

		t.it("(v8) shows the unopened crates as a copy", function()
			local profile = ProfileSchema.new(NOW)
			profile.Crates = { StreetPaint = 2, CosmicVault = 0 }
			profile.CrateLog = {
				{ At = NOW, CrateId = "StreetPaint", SkinId = "InkAK_Chalk", Rarity = "Common", Dupe = false, Refund = 0 },
			}
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile)
			t.expect(view.Crates).toEqual({ StreetPaint = 2, CosmicVault = 0 })
			local crates = view.Crates :: any
			crates.StreetPaint = 99
			t.expect(profile.Crates.StreetPaint).toBe(2)
		end)

		t.it("(v7) shows the worn title; the owned titles are in OwnedCosmetics", function()
			local profile = ProfileSchema.new(NOW)
			table.insert(profile.OwnedCosmetics, "GoldVolt")
			profile.EquippedTitle = "GoldVolt"
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile)
			t.expect(view.EquippedTitle).toBe("GoldVolt")
			t.expect(table.find(view.OwnedCosmetics, "GoldVolt")).never.toBeNil()
		end)

		t.it("(v6) shows the week's quests without template, variant or last week, with the reset time and done", function()
			local profile = ProfileSchema.new(NOW)
			profile.Quests = {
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
						DoneAt = NOW,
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
				},
				LastWeek = { "Assists" },
			}
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile)
			t.expect(view.Quests).toEqual({
				Enabled = QuestConfig.Enabled,
				Week = 2961,
				ResetsAt = QuestWeek.resetsAt(2961),
				Slots = {
					{ Tier = "Easy", Text = "Splat 15 enemies", Target = 15, Progress = 15, Reward = { Kind = "Coins", Amount = 250 }, Done = true },
					{
						Tier = "Medium",
						Text = "Splat 25 enemies with the Ink Pistol",
						Target = 25,
						Progress = 7,
						Reward = { Kind = "Coins", Amount = 500 },
						Done = false,
					},
				},
			})
			t.expect(QuestWeek.resetsAt(2961)).toBe(1791763200) -- Mon 2026-10-12 00:00 UTC
			local quests = view.Quests :: any
			quests.Slots[2].Reward.Amount = 1
			t.expect(profile.Quests.Slots[2].Reward.Amount).toBe(500) -- a copy
		end)

		t.it("(v5) exposes the per-weapon splats as a copy", function()
			local profile = ProfileSchema.new(NOW)
			profile.WeaponKills = { InkAK = 12, InkGrenade = 2 }
			local view = ProfileSchema.toView(profile) :: any
			t.expect(view.WeaponKills).toEqual({ InkAK = 12, InkGrenade = 2 })
			view.WeaponKills.InkAK = 99
			t.expect(profile.WeaponKills.InkAK).toBe(12)
		end)

		t.it("carries the versioned inventory view: coins, net worth, loadouts with skins, items, favourites, exists", function()
			local profile = ProfileSchema.new(NOW)
			profile.Currency = 4321
			profile.Inventory.Items.i4 = { ItemId = "InkSniper", Serial = 12, AcquiredAt = NOW }
			profile.Inventory.Items.i5 = { ItemId = "SwellRoller", Serial = 4, AcquiredAt = NOW } -- hidden: after the shop items
			profile.Inventory.NextId = 6
			profile.Loadouts[3].Skins = {} -- skins are filled in the view
			profile.Favorites = { "i4" }
			local view = ProfileSchema.toView(profile, { Exists = { InkSniper = 40, Bogus = 1 } })
			local inventory = view.Inventory :: any
			t.expect(inventory.Version).toBe(1)
			t.expect(inventory.Coins).toBe(4321)
			t.expect(inventory.NetWorth).toBe((ItemCatalog.Items.InkSniper.Arsenal :: any).Price) -- starters and hidden items: 0
			t.expect(inventory.SelectedLoadout).toBe(1)
			t.expect(#inventory.Loadouts).toBe(4)
			t.expect(inventory.Loadouts[3].Skins).toEqual(STARTER_SKINS)
			local order: { string } = {}
			for _, item in inventory.Items do
				table.insert(order, string.format("%s:%s#%d", item.Id, item.SkinId or item.ItemId, item.Serial))
			end
			t.expect(order).toEqual({
				"i1:InkAK#0",
				"i4:InkSniper#12",
				"i2:InkPistol#0",
				"i3:InkGrenade#0",
				"i5:SwellRoller#4",
			})
			t.expect(inventory.Favorites).toEqual({ "i4" })
			t.expect(inventory.Exists.InkSniper).toBe(40)
			t.expect(inventory.Exists.InkAK).toBe(0) -- every shop key is present
			t.expect(inventory.Exists.Bogus).toBeNil()
			local count = 0
			for _ in inventory.Exists do
				count += 1
			end
			t.expect(count).toBe(#ItemCatalog.CatalogKeys()) -- (weapon showroom) every catalog key, premium skins too
			t.expect(view.OwnedWeapons).toEqual({ "InkAK", "InkPistol", "SwellRoller", "InkSniper" })
		end)

		t.it("(weapon showroom) sorts premium bundle skins right after their item and gives them an Exists count", function()
			local profile = ProfileSchema.new(NOW)
			profile.Inventory.Items.i4 = { ItemId = "InkAK", SkinId = "InkAK_Koi", Serial = 42, AcquiredAt = NOW }
			profile.Inventory.NextId = 5
			local inventory = ProfileSchema.toView(profile, { Exists = { InkAK_Koi = 100 } }).Inventory :: any
			local order: { string } = {}
			for _, item in inventory.Items do
				table.insert(order, string.format("%s:%s#%d", item.Id, item.SkinId or item.ItemId, item.Serial))
			end
			t.expect(order).toEqual({ "i1:InkAK#0", "i4:InkAK_Koi#42", "i2:InkPistol#0", "i3:InkGrenade#0" })
			t.expect(inventory.Exists.InkAK_Koi).toBe(100)
			t.expect(inventory.Exists.InkPistol_Koi).toBe(0)
		end)

		t.it("keeps the view small", function()
			local profile = ProfileSchema.new(NOW)
			local view = ProfileSchema.toView(profile, { Exists = {} })
			local json = game:GetService("HttpService"):JSONEncode(view)
			t.expect(#json < 6000).toBe(true)
		end)

		t.it("never shares tables with the stored profile", function()
			local profile = ProfileSchema.new(NOW)
			local view = ProfileSchema.toView(profile)
			local inventory = view.Inventory :: any
			inventory.Loadouts[1].Primary = "InkSniper"
			inventory.Loadouts[1].Skins.Primary = "InkAK_Gold"
			inventory.Items[1].Serial = 99
			table.insert(inventory.Favorites, "i1")
			view.Settings.InvertY = true
			view.Stats.Wins = 99
			t.expect(profile.Loadouts[1].Primary).toBe("InkAK")
			t.expect(profile.Loadouts[1].Skins.Primary).toBe("Default")
			t.expect(profile.Inventory.Items.i1.Serial).toBe(0)
			t.expect(profile.Favorites).toEqual({})
			t.expect(profile.Settings.InvertY).toBe(false)
			t.expect(profile.Stats.Wins).toBe(0)
		end)
	end)
end
