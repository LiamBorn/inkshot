-- path: ServerStorage.Tests.Data.Migrations.spec
-- High #1 (server_meta#1): unknown crate / consumable / passive ids, boost kinds and an owned unknown title are kept.
return {
	{ [==[⇥⇥t.it("reconcile drops an unknown, unowned or malformed title, and Developer unless the profile owns it", function()]==], [==[⇥⇥t.it("reconcile drops an unowned, non-title or malformed title, and Developer unless the profile owns it", function()]==] },
	{ [==[⇥⇥⇥local unknown, unknownRepairs = worn("RainbowUnicorn", { "RainbowUnicorn" })
⇥⇥⇥t.expect(unknown).toBe("")
⇥⇥⇥t.expect(unknownRepairs).toContain("EquippedTitle")]==], [==[⇥⇥⇥-- (audit 2026-11-12, server_meta#1) an owned id no config of this build knows (a newer build's title) is kept as
⇥⇥⇥-- it is, and the owner view shows no title
⇥⇥⇥local unknown, unknownRepairs = worn("RainbowUnicorn", { "RainbowUnicorn" })
⇥⇥⇥t.expect(unknown).toBe("RainbowUnicorn")
⇥⇥⇥t.expect(unknownRepairs).toEqual({})
⇥⇥⇥local future = ProfileCurrent()
⇥⇥⇥table.insert(future.OwnedCosmetics, "RainbowUnicorn")
⇥⇥⇥future.EquippedTitle = "RainbowUnicorn"
⇥⇥⇥t.expect(ProfileSchema.toView((ProfileSchema.reconcile(future, NOW))).EquippedTitle).toBe("")]==] },
	{ [==[⇥⇥t.it("reconcile drops unknown crates, zeroes bad counts, drops unreadable log entries and keeps the rest", function()]==], [==[⇥⇥t.it("reconcile keeps unknown crates (audit 2026-11-12), zeroes bad counts, drops unreadable log entries", function()]==] },
	{ [==[⇥⇥⇥t.expect(data.Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2 })]==], [==[⇥⇥⇥t.expect(data.Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2, MysteryBox = 5 })
⇥⇥⇥t.expect(ProfileSchema.toView(data).Crates).toEqual({ StreetPaint = 0, NeonArcade = 0, CosmicVault = 2 })]==] },
	{ [==[⇥⇥⇥⇥⇥p.Crates = { MysteryBox = 1 } -- not a crate]==], [==[⇥⇥⇥⇥⇥p.Crates = { [7] = 1 } -- not an id (audit 2026-11-12: an unknown crate id is kept)]==] },
	{ [==[⇥⇥t.it("reconcile keeps only known weapons' own passives (no duplicates, at most Slots) and the newest unique Seen keys", function()]==], [==[⇥⇥t.it("reconcile keeps passive lists (no duplicates, at most Slots; audit 2026-11-12: unknown ids too) and the newest Seen keys", function()]==] },
	{ [==[⇥⇥⇥t.expect(data.Passives).toEqual({ InkAK = { "QuickMag", "DeepMag" } })
⇥⇥⇥t.expect(data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })]==], [==[⇥⇥⇥-- (audit 2026-11-12, server_meta#1) ids this build does not know are kept in storage, left out of the view
⇥⇥⇥t.expect(data.Passives).toEqual({
⇥⇥⇥⇥InkAK = { "QuickMag", "Bogus" },
⇥⇥⇥⇥InkRPG = { "QuickMag" },
⇥⇥⇥⇥TidalSlam = { "QuickMag" },
⇥⇥⇥⇥Mystery = { "X" },
⇥⇥⇥})
⇥⇥⇥t.expect(ProfileSchema.toView(data).Passives).toEqual({ InkAK = { "QuickMag" } })
⇥⇥⇥t.expect(data.Seen).toEqual({ "Skin:InkAK_Koi", "Passive:InkAK.QuickMag" })]==] },
	{ [==[⇥⇥t.it("reconcile keeps known items and boost kinds with readable numbers, clamped, and nothing else", function()]==], [==[⇥⇥t.it("reconcile keeps items and boost kinds with readable numbers, clamped (audit 2026-11-12: unknown ids too)", function()]==] },
	{ [==[⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 3, CoinBoost = 0, QuestReroll = ProfileSchema.MaxConsumablesOwned })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = 1791700000 })]==], [==[⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 3, CoinBoost = 0, QuestReroll = ProfileSchema.MaxConsumablesOwned, Mystery = 4 })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = 1791700000, Speed = 1 })]==] },
	{ [==[⇥⇥⇥⇥⇥p.Consumables = { Mystery = 1 }]==], [==[⇥⇥⇥⇥⇥p.Consumables = { [string.rep("x", 200)] = 1 } -- (audit 2026-11-12) not an id; an unknown id is kept]==] },
	{ [==[⇥⇥⇥⇥⇥p.Boosts = { Speed = 1 }]==], [==[⇥⇥⇥⇥⇥p.Boosts = { [string.rep("x", 200)] = 1 } -- (audit 2026-11-12) not a kind; an unknown kind is kept]==] },
}
