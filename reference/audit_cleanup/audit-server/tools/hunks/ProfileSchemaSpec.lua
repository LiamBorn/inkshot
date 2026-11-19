-- path: ServerStorage.Tests.Data.ProfileSchema.spec
-- High #1 (server_meta#1): unknown crate / consumable ids and boost kinds are kept (shape only); the view lists known ids.
return {
	{ [==[⇥⇥⇥⇥function(p) -- (v8, skin crates) not a crate id
⇥⇥⇥⇥⇥p.Crates = { MysteryBox = 1 }
⇥⇥⇥⇥end,]==], [==[⇥⇥⇥⇥function(p) -- (v8, skin crates) a key that is not an id (audit 2026-11-12: an unknown crate id is kept)
⇥⇥⇥⇥⇥p.Crates = { [7] = 1 }
⇥⇥⇥⇥end,]==] },
	{ [==[⇥⇥⇥⇥function(p) -- (v10, Inventory) not a consumable id
⇥⇥⇥⇥⇥p.Consumables = { MysteryPotion = 1 }
⇥⇥⇥⇥end,]==], [==[⇥⇥⇥⇥function(p) -- (v10, Inventory) a key that is not an id (audit 2026-11-12: an unknown consumable id is kept)
⇥⇥⇥⇥⇥p.Consumables = { [7] = 1 }
⇥⇥⇥⇥end,]==] },
	{ [==[⇥⇥⇥⇥function(p) -- (v10) not a boost kind
⇥⇥⇥⇥⇥p.Boosts = { Speed = NOW }
⇥⇥⇥⇥end,]==], [==[⇥⇥⇥⇥function(p) -- (v10) a key that is not a kind (audit 2026-11-12: an unknown boost kind is kept)
⇥⇥⇥⇥⇥p.Boosts = { [7] = NOW }
⇥⇥⇥⇥end,]==] },
	{ [==[⇥⇥⇥-- reconcile: unknown ids and kinds dropped, counts floored / clamped, unreadable times dropped
⇥⇥⇥profile.Consumables = { XpBoost = 2.7, CoinBoost = -3, QuestReroll = 5000, Mystery = 1, [7] = 1 } :: any
⇥⇥⇥profile.Boosts = { Xp = NOW + 10.9, Coins = "soon", Speed = NOW } :: any
⇥⇥⇥local data, repairs = ProfileSchema.reconcile(profile, NOW)
⇥⇥⇥t.expect(data.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999 })
⇥⇥⇥t.expect(data.Boosts).toEqual({ Xp = NOW + 10 })
⇥⇥⇥t.expect(repairs).toEqual({ "Consumables", "Boosts" })
⇥⇥⇥t.expect((ProfileSchema.validate(data))).toBe(true)]==], [==[⇥⇥⇥-- reconcile: counts floored / clamped, unreadable times and keys that are not ids dropped; (audit 2026-11-12,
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
⇥⇥⇥t.expect(shown.Boosts).toEqual({ Xp = NOW + 10 })]==] },
}
