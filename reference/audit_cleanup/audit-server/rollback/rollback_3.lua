-- audit-server rollback part 3 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part3") or Instance.new("StringValue")
part.Name = "Part3"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.AdminService.Commands.resetdata", 1300992856, 3195053156, {
	{ [==[⇥PurchaseLog = true, -- (audit 2026-11-13, decision 1) the record of the Robux purchases (support, refunds)
⇥Ranked = true, -- (audit 2026-11-13, decision 6) the ranked record: earned rank and rating, abandon lockouts
]==], [==[⇥PurchaseLog = true, -- (audit 2026-11-13, decision 1) the record of the Robux purchases (support, refunds)
]==] },
	{ [==[⇥CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)
⇥PurchaseLog = true, -- (audit 2026-11-13, decision 1) the record of the Robux purchases (support, refunds)
]==], [==[⇥CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)
]==] },
	{ [==[-- (audit 2026-11-12, server_meta#12) another admin's data can't be reset (an admin may reset their own: test profiles).
local function notAnotherAdmin(ctx: any): (string?, number?)
⇥for _, target in Guards.targetsOf(ctx.Args[1]) do
⇥⇥if target.Player ~= ctx.Caller and Guards.isAdminTarget(ctx.Admins, target) then
⇥⇥⇥return string.format("%s is an admin", tostring(target.Name)), 1
⇥⇥end
⇥end
⇥return nil
end

local function run(ctx: any, target: any): any]==], [==[local function run(ctx: any, target: any): any]==] },
	{ [==[⇥Confirm = true,
⇥Args = {
⇥⇥{ Name = "player", Type = "Player" },
⇥},
⇥Guards = { notAnotherAdmin }, -- (audit 2026-11-12, server_meta#12)
⇥Run = run,]==], [==[⇥Confirm = true,
⇥Args = {
⇥⇥{ Name = "player", Type = "Player" },
⇥},
⇥Run = run,]==] },
	{ [==[⇥local saveRan, saveResult = pcall(function() -- (audit 2026-11-12, server_meta#12)
⇥⇥return data:SaveAsync(player)
⇥end)
⇥local saved = saveRan and saveResult == true]==], [==[⇥local saved = data:SaveAsync(player) == true]==] },
	{ [==[⇥-- (audit 2026-11-12, server_meta#2 / #12) a copy of the old profile first: no backup, no reset
⇥local caller = ctx.Caller
⇥local by = if type(caller) == "table" or typeof(caller) == "Instance" then tostring((caller :: any).UserId) else "?"
⇥local called, backedUp, backupWhy = pcall(function()
⇥⇥return data:BackupProfile(player, string.format("resetdata by %s", by))
⇥end)
⇥if not called or backedUp ~= true then
⇥⇥return ctx.Fail(
⇥⇥⇥"Couldn't back up %s's data first, so nothing was reset: %s",
⇥⇥⇥target.Name,
⇥⇥⇥reasonText(if called then backupWhy else backedUp)
⇥⇥)
⇥end
⇥ctx.Log("backed up the data of %s (%d) before the reset", target.Name, target.UserId)
⇥local fresh = ProfileSchema.new(now)
⇥local premium = 0]==], [==[⇥local fresh = ProfileSchema.new(now)
⇥local premium = 0]==] },
	{ [==[⇥for _, key in keys do
⇥⇥if RESET[key] and not KEEP[key] then -- (audit 2026-11-12) only the listed progress
⇥⇥⇥profile[key] = fresh[key]
⇥⇥end
⇥end]==], [==[⇥for _, key in keys do
⇥⇥if not KEEP[key] then
⇥⇥⇥profile[key] = fresh[key]
⇥⇥end
⇥end]==] },
	{ [==[⇥local skin = ItemCatalog.Skins[copy.SkinId]
⇥-- (audit 2026-11-12, server_meta#2) crate skins too: they come from crates, which are bought with gems
⇥return skin ~= nil and (skin.Premium == true or skin.Crate ~= nil)
end]==], [==[⇥local skin = ItemCatalog.Skins[copy.SkinId]
⇥return skin ~= nil and skin.Premium == true
end]==] },
	{ [==[⇥Logins = true,
⇥Gems = true, -- (audit 2026-11-12) gem packs are Robux products
⇥Currency = true, -- (audit 2026-11-12) coin packs are Robux products too (Shop v2 D45)
⇥Crates = true, -- (audit 2026-11-12) bought with gems (or earned: kept either way)
⇥Consumables = true, -- (audit 2026-11-12) bought with gems
⇥Boosts = true, -- (audit 2026-11-12) running boosts, bought with gems
⇥CrateLog = true, -- (audit 2026-11-12) the record of the crate openings (support)
}

-- (audit 2026-11-12, server_meta#2) The progress a reset clears: each takes ProfileSchema.new's value (Inventory and
-- Favorites as the header says). Every other field is kept.
local RESET: { [string]: boolean } = {
⇥Level = true,
⇥Xp = true,
⇥TotalXp = true,
⇥OwnedCosmetics = true,
⇥Stats = true,
⇥Medals = true,
⇥RecentMatches = true,
⇥Loadouts = true,
⇥SelectedLoadout = true,
⇥Inventory = true,
⇥Favorites = true,
⇥WeaponKills = true,
⇥Quests = true,
⇥EquippedTitle = true,
⇥Passives = true,
⇥Seen = true,
⇥KeyBinds = true,
⇥SkinByGun = true,
⇥Missions = true,
}
]==], [==[⇥Logins = true,
}
]==] },
	{ [==[local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Guards = require(script.Parent.Parent.Guards)
local ProfileSchema = require(script.Parent.Parent.Parent.DataService.ProfileSchema)

-- Top-level fields the reset leaves alone. (audit 2026-11-12, server_meta#2) Every paid field is here; a field in neither
-- list is kept too (never wiped by accident).
local KEEP: { [string]: boolean } = {]==], [==[local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ProfileSchema = require(script.Parent.Parent.Parent.DataService.ProfileSchema)

-- Top-level fields the reset leaves alone (everything else takes ProfileSchema.new's value).
local KEEP: { [string]: boolean } = {]==] },
	{ [==[⇥(titles build 2026-10-12) Then TitleService:Refresh, so the TitleId attributes drop the old title at once
⇥(a developer gets the Developer title back the same way).
⇥(audit 2026-11-12, server_meta#2 / #12) Every paid field is kept too: Gems (gem packs are Robux products), Currency (coin
⇥packs are Robux products too, Shop v2 D45), Crates / Consumables / Boosts (bought with gems) and CrateLog (the record of
⇥those openings); crate skin copies stay like premium ones. Only the RESET fields are reset: a field added to the profile
⇥later is KEPT until someone lists it (Audit/Server/ResetData fails until every profile field is in KEEP or RESET). First
⇥the old profile is written to the player's backup key (DataService:BackupProfile; no backup, no reset); the save runs in
⇥pcall; another admin's data can't be reset (an admin may reset their own).
]]]==], [==[⇥(titles build 2026-10-12) Then TitleService:Refresh, so the TitleId attributes drop the old title at once
⇥(a developer gets the Developer title back the same way).
]]]==] },
} },
{ "ServerStorage.Tests.Admin.DataCommands.spec", 1543507257, 802662591, {
	{ [==[⇥⇥⇥t.expect(after.Currency).toBe(5000) -- (audit 2026-11-12, server_meta#2) kept: coin packs are Robux products
⇥⇥⇥t.expect(#data.Backups).toBe(1) -- (audit 2026-11-12) the old profile was backed up first
⇥⇥⇥t.expect(data.Backups[1].Profile.Level).toBe(30)]==], [==[⇥⇥⇥t.expect(after.Currency).toBe(0)]==] },
	{ [==[⇥function data.GetStoreKind(self: any): string
⇥⇥return self.StoreKind
⇥end
⇥-- (audit 2026-11-12, server_meta#2) resetdata backs the old profile up first (no backup, no reset)
⇥function data.BackupProfile(self: any, player: any, reason: string): (boolean, string?)
⇥⇥table.insert(self.Backups, { Player = player, Reason = reason, Profile = deepCopy(profiles[player]) })
⇥⇥if not self.BackupOk then
⇥⇥⇥return false, "Failed"
⇥⇥end
⇥⇥return true, nil
⇥end]==], [==[⇥function data.GetStoreKind(self: any): string
⇥⇥return self.StoreKind
⇥end]==] },
	{ [==[⇥local data: any = { Updates = 0, SaveRequests = {}, Saves = {}, SaveOk = true, StoreKind = "DataStore", Backups = {}, BackupOk = true }]==], [==[⇥local data: any = { Updates = 0, SaveRequests = {}, Saves = {}, SaveOk = true, StoreKind = "DataStore" }]==] },
} },
{ "ServerStorage.Tests.Data.ProfileSchema.spec", 592455296, 1698924782, {
	{ [==[⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged
⇥⇥⇥-- (audit 2026-11-13, decision 1); v15: no ranked record before the first ranked match (audit 2026-11-13, decision 6)
⇥⇥⇥t.expect(profile.SchemaVersion).toBe(15)
⇥⇥⇥t.expect(profile.Ranked).toBeNil()
]==], [==[⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged
⇥⇥⇥-- (audit 2026-11-13, decision 1)
⇥⇥⇥t.expect(profile.SchemaVersion).toBe(14)
]==] },
	{ [==[⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06); v14: no Robux purchase logged
⇥⇥⇥-- (audit 2026-11-13, decision 1)
⇥⇥⇥t.expect(profile.SchemaVersion).toBe(14)
⇥⇥⇥t.expect(profile.PurchaseLog).toEqual({})
]==], [==[⇥⇥⇥-- v12: key rebinding (nothing rebound); v13: version only (live audit 2026-11-06)
⇥⇥⇥t.expect(profile.SchemaVersion).toBe(13)
]==] },
	{ [==[⇥⇥⇥-- reconcile: counts floored / clamped, unreadable times and keys that are not ids dropped; (audit 2026-11-12,
⇥⇥⇥-- server_meta#1) ids and kinds this build does not know are KEPT in storage and left out of the view
⇥⇥⇥profile.Consumables = { XpBoost = 2.7, CoinBoost = -3, QuestReroll = 5000, Mystery = 1, [7] = 1 } :: any
⇥⇥⇥profile.Boosts = { Xp = NOW + 10.9, Coins = "soon", Speed = NOW } :: any
⇥⇥⇥local data, repairs = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999, Mystery = 1 })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = NOW + 10, Speed = NOW })
⇥⇥⇥t.expect(repairs).toEqual({ "Consumables", "Boosts" })
⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)
⇥⇥⇥local shown = ProfileSchema.toView(data)
⇥⇥⇥t.expect(shown.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999 })
⇥⇥⇥t.expect(shown.Boosts).toEqual({ Xp = NOW + 10 })]==], [==[⇥⇥⇥-- reconcile: unknown ids and kinds dropped, counts floored / clamped, unreadable times dropped
⇥⇥⇥profile.Consumables = { XpBoost = 2.7, CoinBoost = -3, QuestReroll = 5000, Mystery = 1, [7] = 1 } :: any
⇥⇥⇥profile.Boosts = { Xp = NOW + 10.9, Coins = "soon", Speed = NOW } :: any
⇥⇥⇥local data, repairs = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999 })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = NOW + 10 })
⇥⇥⇥t.expect(repairs).toEqual({ "Consumables", "Boosts" })
⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)]==] },
	{ [==[⇥⇥⇥⇥function(p) -- (v10) a key that is not a kind (audit 2026-11-12: an unknown boost kind is kept)
⇥⇥⇥⇥⇥p.Boosts = { [7] = NOW }
⇥⇥⇥⇥end,]==], [==[⇥⇥⇥⇥function(p) -- (v10) not a boost kind
⇥⇥⇥⇥⇥p.Boosts = { Speed = NOW }
⇥⇥⇥⇥end,]==] },
	{ [==[⇥⇥⇥⇥function(p) -- (v10, Inventory) a key that is not an id (audit 2026-11-12: an unknown consumable id is kept)
⇥⇥⇥⇥⇥p.Consumables = { [7] = 1 }
⇥⇥⇥⇥end,]==], [==[⇥⇥⇥⇥function(p) -- (v10, Inventory) not a consumable id
⇥⇥⇥⇥⇥p.Consumables = { MysteryPotion = 1 }
⇥⇥⇥⇥end,]==] },
	{ [==[⇥⇥⇥⇥function(p) -- (v8, skin crates) a key that is not an id (audit 2026-11-12: an unknown crate id is kept)
⇥⇥⇥⇥⇥p.Crates = { [7] = 1 }
⇥⇥⇥⇥end,]==], [==[⇥⇥⇥⇥function(p) -- (v8, skin crates) not a crate id
⇥⇥⇥⇥⇥p.Crates = { MysteryBox = 1 }
⇥⇥⇥⇥end,]==] },
} },
{ "ServerStorage.Tests.Data.Migrations.spec", 1213429307, 4289509922, {
	{ [==[⇥-- (audit 2026-11-13, decision 6, server_match#2) the profile-backed ranked record arrives at v15, a version-only bump like
⇥-- v13 -> v14: a profile holds no Ranked until its first ranked match (no repair), and servers before v15 refuse v15
⇥-- profiles as FutureVersion instead of dropping the record on their first save. Audit/Server/RankedProfile checks the
⇥-- record itself.
⇥t.describe("v14 -> v15 (audit 2026-11-13: the ranked record, version only)", function()
⇥⇥t.it("only moves the version: every field of a v14 profile is kept and no record is made up", function()
⇥⇥⇥local before = ProfileV12()
⇥⇥⇥before.SchemaVersion = 14
⇥⇥⇥before.Gems = 1200
⇥⇥⇥before.PurchaseLog = {}
⇥⇥⇥local data = step(14, before)
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
⇥⇥⇥local expected = ProfileV12()
⇥⇥⇥expected.Gems = 1200
⇥⇥⇥expected.PurchaseLog = {}
⇥⇥⇥expected.SchemaVersion = 15
⇥⇥⇥t.expect(data).toEqual(expected)
⇥⇥⇥t.expect(data.Ranked).toBeNil()
⇥⇥end)

⇥⇥t.it("loads a stored v14 profile without a ranked record and without repairs", function()
⇥⇥⇥local stored = ProfileV12()
⇥⇥⇥stored.SchemaVersion = 14
⇥⇥⇥local loaded = ProfileSchema.load(stored, NOW)
⇥⇥⇥t.expect(loaded.Error).toBeNil()
⇥⇥⇥t.expect(loaded.Migrated).toBe(true)
⇥⇥⇥t.expect(loaded.FromVersion).toBe(14)
⇥⇥⇥t.expect(loaded.Repairs).toEqual({})
⇥⇥⇥local data = loaded.Data :: any
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
⇥⇥⇥t.expect(data.Ranked).toBeNil()
⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)
⇥⇥end)
⇥end)

⇥t.describe("other versions", function()
]==], [==[⇥t.describe("other versions", function()
]==] },
	{ [==[t.expect(record.Profile.SchemaVersion).toBe(15)
]==], [==[t.expect(record.Profile.SchemaVersion).toBe(14)
]==] },
	{ [==[local data = loaded.Data :: any
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15) -- (audit 2026-11-13, decision 6) a load ends at v15
⇥⇥⇥t.expect(data.PurchaseLog).toEqual({})
]==], [==[local data = loaded.Data :: any
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
⇥⇥⇥t.expect(data.PurchaseLog).toEqual({})
]==] },
	{ [==[t.expect(result.ToVersion).toBe(15)
⇥⇥⇥local expected = ProfileV12()
⇥⇥⇥expected.SchemaVersion = 15 -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decisions 1 and 6) so do v13 -> v14 and v14 -> v15
]==], [==[t.expect(result.ToVersion).toBe(14)
⇥⇥⇥local expected = ProfileV12()
⇥⇥⇥expected.SchemaVersion = 14 -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decision 1) so does v13 -> v14
]==] },
	{ [==[toBe(15) -- (key rebinding) v11 -> v12 adds KeyBinds
⇥⇥⇥local expected = ProfileV11()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (key rebinding) v11 -> v12 adds KeyBinds
⇥⇥⇥local expected = ProfileV11()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[toBe(15) -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV10()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV10()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[toBe(15) -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV9()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV9()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[toBe(15) -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV8()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV8()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[toBe(15) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV7()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV7()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[toBe(15) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV6()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV6()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[toBe(15) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV5()
⇥⇥⇥expected.SchemaVersion = 15
]==], [==[toBe(14) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV5()
⇥⇥⇥expected.SchemaVersion = 14
]==] },
	{ [==[}).Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
]==], [==[}).Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
]==] },
	{ [==[t.expect(result.ToVersion).toBe(15)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
]==], [==[t.expect(result.ToVersion).toBe(14)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
]==] },
	{ [==[t.expect(data.SchemaVersion).toBe(15)
⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5
]==], [==[t.expect(data.SchemaVersion).toBe(14)
⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5
]==] },
	{ [==[t.expect(Migrations.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decisions 1 and 6) so do v13 -> v14 and v14 -> v15
]==], [==[t.expect(Migrations.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decision 1) so does v13 -> v14
]==] },
	{ [==[t.expect(record.Profile.SchemaVersion).toBe(14)
]==], [==[t.expect(record.Profile.SchemaVersion).toBe(13)
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 1, server_meta#5) the server-only PurchaseLog arrives at v14, a version-only bump like
⇥-- v12 -> v13: reconcile gives a profile without one {} (no repair), and servers before v14 refuse v14 profiles as
⇥-- FutureVersion instead of dropping the log on their first save. Audit/Server/PurchaseLog checks the log itself.
⇥t.describe("v13 -> v14 (audit 2026-11-13: the purchase log, version only)", function()
⇥⇥t.it("only moves the version: every field of a v13 profile is kept and no log is made up", function()
⇥⇥⇥local before = ProfileV12()
⇥⇥⇥before.SchemaVersion = 13
⇥⇥⇥before.Gems = 1200
⇥⇥⇥before.SkinByGun = { InkAK = "Koi" }
⇥⇥⇥local data = step(13, before)
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
⇥⇥⇥local expected = ProfileV12()
⇥⇥⇥expected.Gems = 1200
⇥⇥⇥expected.SkinByGun = { InkAK = "Koi" }
⇥⇥⇥expected.SchemaVersion = 14
⇥⇥⇥t.expect(data).toEqual(expected)
⇥⇥⇥t.expect(data.PurchaseLog).toBeNil()
⇥⇥end)

⇥⇥t.it("loads a stored v13 profile with an empty log and no repairs; a stored log is kept as it is", function()
⇥⇥⇥local stored = ProfileV12()
⇥⇥⇥stored.SchemaVersion = 13
⇥⇥⇥local loaded = ProfileSchema.load(stored, NOW)
⇥⇥⇥t.expect(loaded.Error).toBeNil()
⇥⇥⇥t.expect(loaded.Migrated).toBe(true)
⇥⇥⇥t.expect(loaded.FromVersion).toBe(13)
⇥⇥⇥t.expect(loaded.Repairs).toEqual({})
⇥⇥⇥local data = loaded.Data :: any
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
⇥⇥⇥t.expect(data.PurchaseLog).toEqual({})
⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)
⇥⇥⇥local row = { At = NOW - 60, PurchaseId = "p-1", ProductId = 7001, Robux = 99, Kind = "Pack", Id = "Gems500", Grant = "Gems:500" }
⇥⇥⇥local current = ProfileCurrent()
⇥⇥⇥current.PurchaseLog = { row }
⇥⇥⇥local again = ProfileSchema.load(current, NOW)
⇥⇥⇥t.expect(again.Error).toBeNil()
⇥⇥⇥t.expect(again.Migrated).toBe(false)
⇥⇥⇥t.expect(again.Repairs).toEqual({})
⇥⇥⇥t.expect((again.Data :: any).PurchaseLog).toEqual({ row })
⇥⇥end)
⇥end)

⇥t.describe("other versions", function()
]==], [==[⇥t.describe("other versions", function()
]==] },
	{ [==[t.expect(result.ToVersion).toBe(14)
⇥⇥⇥local expected = ProfileV12()
⇥⇥⇥expected.SchemaVersion = 14 -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decision 1) so does v13 -> v14
⇥⇥⇥t.expect(result.Data).toEqual(expected)
]==], [==[t.expect(result.ToVersion).toBe(13)
⇥⇥⇥local expectedV13 = ProfileV12()
⇥⇥⇥expectedV13.SchemaVersion = 13 -- (live audit 2026-11-06) v12 -> v13 only moves the version
⇥⇥⇥t.expect(result.Data).toEqual(expectedV13)
]==] },
	{ [==[toBe(14) -- (key rebinding) v11 -> v12 adds KeyBinds
⇥⇥⇥local expected = ProfileV11()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (key rebinding) v11 -> v12 adds KeyBinds
⇥⇥⇥local expected = ProfileV11()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[toBe(14) -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV10()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (Equip frame v2) v10 -> v11 only moves the version; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV10()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[toBe(14) -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV9()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (Inventory) v9 -> v10 only adds Consumables and Boosts; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV9()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[toBe(14) -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV8()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV8()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[toBe(14) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV7()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10; (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV7()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[toBe(14) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV6()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV6()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[toBe(14) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV5()
⇥⇥⇥expected.SchemaVersion = 14
]==], [==[toBe(13) -- (Equip frame v2) v10 -> v11; (key rebinding) v11 -> v12
⇥⇥⇥local expected = ProfileV5()
⇥⇥⇥expected.SchemaVersion = 13
]==] },
	{ [==[}).Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
]==], [==[}).Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(13)
]==] },
	{ [==[t.expect(result.ToVersion).toBe(14)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
]==], [==[t.expect(result.ToVersion).toBe(13)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(13)
]==] },
	{ [==[t.expect(data.SchemaVersion).toBe(14)
⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5
]==], [==[t.expect(data.SchemaVersion).toBe(13)
⇥⇥⇥t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5
]==] },
	{ [==[t.expect(Migrations.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v12 -> v13 only moves the version; (audit 2026-11-13, decision 1) so does v13 -> v14
]==], [==[t.expect(Migrations.CurrentVersion).toBe(13) -- (live audit 2026-11-06) v12 -> v13 only moves the version
]==] },
	{ [==[⇥⇥⇥⇥⇥p.Boosts = { [string.rep("x", 200)] = 1 } -- (audit 2026-11-12) not a kind; an unknown kind is kept]==], [==[⇥⇥⇥⇥⇥p.Boosts = { Speed = 1 }]==] },
	{ [==[⇥⇥⇥⇥⇥p.Consumables = { [string.rep("x", 200)] = 1 } -- (audit 2026-11-12) not an id; an unknown id is kept]==], [==[⇥⇥⇥⇥⇥p.Consumables = { Mystery = 1 }]==] },
	{ [==[⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 3, CoinBoost = 0, QuestReroll = ProfileSchema.MaxConsumablesOwned, Mystery = 4 })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = 1791700000, Speed = 1 })]==], [==[⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 3, CoinBoost = 0, QuestReroll = ProfileSchema.MaxConsumablesOwned })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = 1791700000 })]==] },
	{ [==[⇥⇥t.it("reconcile keeps items and boost kinds with readable numbers, clamped (audit 2026-11-12: unknown ids too)", function()]==], [==[⇥⇥t.it("reconcile keeps known items and boost kinds with readable numbers, clamped, and nothing else", function()]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-12, server_meta#1) ids this build does not know are kept in storage, left out of the view
⇥⇥⇥t.expect(data.Passives).toEqual({
⇥⇥⇥⇥InkAK = { "QuickMag", "Bogus" },
⇥⇥⇥⇥InkRPG = { "QuickMag" },
⇥⇥⇥⇥TidalSlam = { "QuickMag" },
⇥⇥⇥⇥Mystery = { "X" },
⇥⇥⇥})
⇥⇥⇥t.expect(ProfileSchema.toView(data).Passives).toEqual({ InkAK = { "QuickMag" } })
⇥⇥⇥t.expect(data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })]==], [==[⇥⇥⇥t.expect(data.Passives).toEqual({ InkAK = { "QuickMag", "DeepMag" } })
⇥⇥⇥t.expect(data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })]==] },
	{ [==[⇥⇥t.it("reconcile keeps passive lists (no duplicates, at most Slots; audit 2026-11-12: unknown ids too) and the newest Seen keys", function()]==], [==[⇥⇥t.it("reconcile keeps only known weapons' own passives (no duplicates, at most Slots) and the newest unique Seen keys", function()]==] },
	{ [==[⇥⇥⇥⇥⇥p.Crates = { [7] = 1 } -- not an id (audit 2026-11-12: an unknown crate id is kept)]==], [==[⇥⇥⇥⇥⇥p.Crates = { MysteryBox = 1 } -- not a crate]==] },
	{ [==[⇥⇥⇥t.expect(data.Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2, MysteryBox = 5 })
⇥⇥⇥t.expect(ProfileSchema.toView(data).Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2 })]==], [==[⇥⇥⇥t.expect(data.Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2 })]==] },
	{ [==[⇥⇥t.it("reconcile keeps unknown crates (audit 2026-11-12), zeroes bad counts, drops unreadable log entries", function()]==], [==[⇥⇥t.it("reconcile drops unknown crates, zeroes bad counts, drops unreadable log entries and keeps the rest", function()]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-12, server_meta#1) an owned id no config of this build knows (a newer build's title) is kept as
⇥⇥⇥-- it is, and the owner view shows no title
⇥⇥⇥local unknown, unknownRepairs = worn("RainbowUnicorn", { "RainbowUnicorn" })
⇥⇥⇥t.expect(unknown).toBe("RainbowUnicorn")
⇥⇥⇥t.expect(unknownRepairs).toEqual({})
⇥⇥⇥local future = ProfileCurrent()
⇥⇥⇥table.insert(future.OwnedCosmetics, "RainbowUnicorn")
⇥⇥⇥future.EquippedTitle = "RainbowUnicorn"
⇥⇥⇥t.expect(ProfileSchema.toView((ProfileSchema.reconcile(future, NOW))).EquippedTitle).toBe("")]==], [==[⇥⇥⇥local unknown, unknownRepairs = worn("RainbowUnicorn", { "RainbowUnicorn" })
⇥⇥⇥t.expect(unknown).toBe("")
⇥⇥⇥t.expect(unknownRepairs).toContain("EquippedTitle")]==] },
	{ [==[⇥⇥t.it("reconcile drops an unowned, non-title or malformed title, and Developer unless the profile owns it", function()]==], [==[⇥⇥t.it("reconcile drops an unknown, unowned or malformed title, and Developer unless the profile owns it", function()]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 3 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
