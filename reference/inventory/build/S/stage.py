# stage.py — the HOLD-file hunks of the Inventory build (helper S), applied to a base copy of each script.
#   python3 stage.py [BASEDIR]   (default pull/)  -> staged/<Full.Name>.after.lua + staged/<Full.Name>.hunks.json
#                                                    + new/staged__<Full.Name>.lua (for the Studio compile check)
# Every edit is (old, new): `old` must occur exactly once in the base (else the script stops and names it), so the
# same script re-applies cleanly on the peer's final versions at GO time (re-pull into a new BASEDIR first).
import json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, sys.argv[1] if len(sys.argv) > 1 else 'pull')
E = {}  # full name -> [(old, new)]

def edit(name, old, new):
    E.setdefault(name, []).append((old, new))

# ---------------------------------------------------------------- Remotes
N = 'ReplicatedStorage.Shared.Networking.Remotes'
edit(N, '''	RequestMarkSeen        = c2s("MarkSeenRequest", "InventoryService", 4, 1, "Mark NEW badges (skins, passives) as seen; unknown keys are ignored."),
''', '''	RequestMarkSeen        = c2s("MarkSeenRequest", "InventoryService", 4, 1, "Mark NEW badges (skins, passives) as seen; unknown keys are ignored."),
	-- (2026-10-13, InkShot Inventory build, helper S) the Inventory: OPEN ×N (CrateService; answered on Notify
	-- CrateResult) and USE (ConsumableService; answered on Notify UseItemResult).
	RequestOpenCrate       = c2s("OpenCrateRequest", "CrateService", 2, 0.67, "Inventory OPEN ×N: open Count (1-10) crates of CrateId on the lobby plate; validated by CrateService, answered on Notify CrateResult."),
	RequestUseItem         = c2s("UseItemRequest", "ConsumableService", 3, 1, "Inventory USE: use one consumable (boost / quest reroll); answered on Notify UseItemResult."),
''')

# ---------------------------------------------------------------- Types.Net
N = 'ReplicatedStorage.Shared.Types.Net'
edit(N, '''export type MarkSeenRequest = { Keys: { string } }
''', '''export type MarkSeenRequest = { Keys: { string } }

-- (2026-10-13, InkShot Inventory build, helper S) CrateService: open Count (1..CrateConfig.MaxOpen) crates of CrateId from
-- the Inventory (lobby only), answered on Notify CrateResult. ConsumableService: use one ItemId
-- (Shared/Config/ConsumableConfig; Slot = the weekly quest slot 1..3 for a Quest Reroll), answered on Notify UseItemResult.
export type OpenCrateRequest = { CrateId: string, Count: number }
export type UseItemRequest = { ItemId: string, Slot: number? }
''')
edit(N, '''export type PlayerDataSync = Player.ProfileView
''', '''-- (2026-10-13, InkShot Inventory build) Notify Data of the Inventory, by Notify Kind (to the requesting player only):
-- "CrateResult": the answer to a RequestOpenCrate. Ok = true: SessionId of the show (its Notify CrateShow went out just
-- before), StartAt and End in server time (workspace:GetServerTimeNow()); End = StartAt + CrateMath.duration(Count, best,
-- CrateId), the show's end (the results strip leaves 2 s later). Ok = false: Reason Unknown | NotInLobby | BadCount |
-- NotEnough | Busy | Error, and the Notify's Text is the line to show.
export type CrateResult = {
	Ok: boolean,
	Reason: string?,
	CrateId: string?,
	Count: number?,
	SessionId: string?,
	StartAt: ServerTime?,
	End: ServerTime?,
}
-- "UseItemResult": the answer to a RequestUseItem. Until = the boost's new end (unix seconds, like ProfileView.Boosts);
-- Slot = the rerolled quest slot. Reason Unknown | NotLoaded | NotEnough | Capped | NoSlot | QuestDone | NoQuests | Error
-- (the Notify's Text is the line to show).
export type UseItemResult = { Ok: boolean, Reason: string?, ItemId: string?, Until: number?, Slot: number? }

export type PlayerDataSync = Player.ProfileView
''')

# ---------------------------------------------------------------- RequestSchemas
N = 'ReplicatedStorage.Shared.Networking.RequestSchemas'
edit(N, '''	RequestMarkSeen: weapons screen build, helper S, 2026-10-13).
]]''', '''	RequestMarkSeen: weapons screen build, helper S, 2026-10-13; RequestOpenCrate / RequestUseItem: InkShot Inventory build,
	helper S, 2026-10-13).
]]''')
edit(N, '''local PassiveConfig = require(script.Parent.Parent.Config.PassiveConfig)
''', '''local CrateConfig = require(script.Parent.Parent.Config.CrateConfig) -- (Inventory build) MaxOpen
local PassiveConfig = require(script.Parent.Parent.Config.PassiveConfig)
local QuestConfig = require(script.Parent.Parent.Config.QuestConfig) -- (Inventory build) SlotsPerWeek
''')
edit(N, '''			{ maxLength = PassiveConfig.MaxSeenPerRequest }
		),
	}),
} :: { [string]: Validator })''', '''			{ maxLength = PassiveConfig.MaxSeenPerRequest }
		),
	}),
	-- (InkShot Inventory build, 2026-10-13, helper S) Inventory OPEN ×N (CrateService checks the crate, the lobby, the
	-- crates owned and the busy lock) and USE (ConsumableService checks the item, the count and the quest slot)
	RequestOpenCrate = Schema.table({
		CrateId = id(),
		Count = Schema.number({ min = 1, max = CrateConfig.MaxOpen, integer = true }),
	}),
	RequestUseItem = Schema.table({
		ItemId = id(),
		Slot = Schema.optional(Schema.number({ min = 1, max = QuestConfig.SlotsPerWeek, integer = true })),
	}),
} :: { [string]: Validator })''')

# ---------------------------------------------------------------- Types.Player
N = 'ReplicatedStorage.Shared.Types.Player'
edit(N, '''	reference/weapons_redesign/build/CONTRACT.md §2.1).
]]''', '''	reference/weapons_redesign/build/CONTRACT.md §2.1).
	(2026-10-13, InkShot Inventory build, helper S) ProfileView.Consumables and ProfileView.Boosts (schema v10,
	reference/inventory/build/CONTRACT.md "Consumables").
]]''')
edit(N, '''	Passives: { [string]: { string } }?,
	Seen: { string }?,
}''', '''	Passives: { [string]: { string } }?,
	Seen: { string }?,
	-- (InkShot Inventory build, 2026-10-13, schema v10) the consumables held per Shared/Config/ConsumableConfig item id
	-- (0..MaxOwned; a used-up item can stay at 0) and the 2× boosts as unix seconds they run until (Xp / Coins; a boost is
	-- active while workspace:GetServerTimeNow() < until; absent = never used).
	Consumables: { [string]: number }?,
	Boosts: { Xp: number?, Coins: number? }?,
}''')

# ---------------------------------------------------------------- ProfileSchema
N = 'ServerScriptService.Server.Services.DataService.ProfileSchema'
edit(N, '''	DataService/ProfileSchema — the stored profile (schema v9): defaults for new players, repair of''',
'''	DataService/ProfileSchema — the stored profile (schema v10): defaults for new players, repair of''')
edit(N, '''	Stored profile v9 (server-only; the view is a subset):''', '''	Stored profile v10 (server-only; the view is a subset):''')
edit(N, '''	    ProfileView.Passives and ProfileView.Seen (copies).
''', '''	    ProfileView.Passives and ProfileView.Seen (copies).
	  (v10, InkShot Inventory build 2026-10-13, reference/inventory/build/CONTRACT.md "Consumables"; ConsumableService and
	  QuestService (quest rewards) write it, ProgressionService reads the boosts)
	  Consumables = { [ItemId]: count } (Shared/Config/ConsumableConfig ids only, whole counts in 0..MaxConsumablesOwned =
	    ConsumableConfig.MaxOwned; a used-up item may stay at 0), Boosts = { Xp: unixUntil?, Coins: unixUntil? } (the 2×
	    boosts' end times, whole unix seconds in 0..MaxBoostUntil; a past time is an ended boost and is kept). reconcile
	    drops unknown ids / kinds and floors and clamps the numbers (a bad count becomes 0, a bad time is dropped); validate
	    refuses anything else. The owner view carries both as ProfileView.Consumables and ProfileView.Boosts (copies).
''')
edit(N, '''	v7: titles build, helper A, 2026-10-12; v8: skin crates build, helper A, 2026-10-12; v9: weapons screen build,
	helper S, 2026-10-13).
]]''', '''	v7: titles build, helper A, 2026-10-12; v8: skin crates build, helper A, 2026-10-12; v9: weapons screen build,
	helper S, 2026-10-13; v10: InkShot Inventory build, helper S, 2026-10-13).
]]''')
edit(N, '''local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
''', '''local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
''')
edit(N, '''	Seen: { string }, -- (v9) the NEW-badge keys already seen, oldest first (InventoryService)
}''', '''	Seen: { string }, -- (v9) the NEW-badge keys already seen, oldest first (InventoryService)
	Consumables: { [string]: number }, -- (v10) consumables held per ConsumableConfig id (ConsumableService, QuestService)
	Boosts: { [string]: number }, -- (v10) "Xp" / "Coins" -> unix seconds the 2× boost runs until (ConsumableService)
}''')
edit(N, '''ProfileSchema.SeenKeyLength = 64
''', '''ProfileSchema.SeenKeyLength = 64
-- (v10, Inventory build) Consumable bounds (ConsumableService reads them): the most of one item, the latest boost end.
ProfileSchema.MaxConsumablesOwned = ConsumableConfig.MaxOwned
ProfileSchema.MaxBoostUntil = 2 ^ 32 -- unix seconds (year 2106)
''')
edit(N, '''	Seen = true, -- (v9, weapons screen build)
}''', '''	Seen = true, -- (v9, weapons screen build)
	Consumables = true, -- (v10, Inventory build)
	Boosts = true, -- (v10, Inventory build)
}''')
edit(N, '''		Seen = {}, -- (v9) nothing seen yet
	}
end''', '''		Seen = {}, -- (v9) nothing seen yet
		Consumables = {}, -- (v10) no consumables
		Boosts = {}, -- (v10) no boost used
	}
end''')
edit(N, '''	local newest: { string } = {}
	for index = extra + 1, #list do
		table.insert(newest, list[index])
	end
	return newest
end
''', '''	local newest: { string } = {}
	for index = extra + 1, #list do
		table.insert(newest, list[index])
	end
	return newest
end

-- (v10, Inventory build) Consumables: known ConsumableConfig ids only (others dropped), counts floored and clamped into
-- 0..MaxConsumablesOwned (a negative, NaN or non-number count becomes 0).
local function reconcileConsumables(raw: any): { [string]: number }
	local owned: { [string]: number } = {}
	if type(raw) ~= "table" then
		return owned
	end
	for id, count in raw do
		if ConsumableConfig.IsItem(id) then
			owned[id] = wholeInRange(count, 0, ProfileSchema.MaxConsumablesOwned) or 0
		end
	end
	return owned
end

-- (v10) Boosts: only ConsumableConfig.BoostKinds keys with a readable time (floored, clamped into 0..MaxBoostUntil);
-- anything else is dropped (the boost reads as never used).
local function reconcileBoosts(raw: any): { [string]: number }
	local boosts: { [string]: number } = {}
	if type(raw) ~= "table" then
		return boosts
	end
	for _, kind in ConsumableConfig.BoostKinds do
		local value = wholeInRange(raw[kind], 0, ProfileSchema.MaxBoostUntil)
		if value ~= nil then
			boosts[kind] = value
		end
	end
	return boosts
end
''')
edit(N, '''	note("Seen", not Util.deepEqual(seen, data.Seen))
''', '''	note("Seen", not Util.deepEqual(seen, data.Seen))
	-- (v10) consumables held and the boosts' end times
	local consumables = reconcileConsumables(data.Consumables)
	note("Consumables", not Util.deepEqual(consumables, data.Consumables))
	local boosts = reconcileBoosts(data.Boosts)
	note("Boosts", not Util.deepEqual(boosts, data.Boosts))
''')
edit(N, '''		Seen = seen,
	}
	return result, repairs''', '''		Seen = seen,
		Consumables = consumables,
		Boosts = boosts,
	}
	return result, repairs''')
edit(N, '''--[[
	Strict check of a profile after a server mutation (no repair). Returns (true) or (false, reason).''', '''-- (v10, Inventory build) Consumables: known item ids -> whole counts in 0..MaxConsumablesOwned; Boosts: BoostKinds ->
-- whole unix seconds in 0..MaxBoostUntil.
local function validateConsumables(data: any): (boolean, string?)
	local owned = data.Consumables
	if type(owned) ~= "table" then
		return false, "Consumables must be a table"
	end
	for id, count in owned do
		if not ConsumableConfig.IsItem(id) then
			return false, "Consumables keys must be item ids"
		end
		if not (Util.isInteger(count) and count >= 0 and count <= ProfileSchema.MaxConsumablesOwned) then
			return false, string.format("Consumables.%s must be a whole number in 0..%d", id, ProfileSchema.MaxConsumablesOwned)
		end
	end
	local boosts = data.Boosts
	if type(boosts) ~= "table" then
		return false, "Boosts must be a table"
	end
	for kind, untilValue in boosts do
		if type(kind) ~= "string" or table.find(ConsumableConfig.BoostKinds, kind) == nil then
			return false, "Boosts keys must be boost kinds"
		end
		if not (Util.isInteger(untilValue) and untilValue >= 0 and untilValue <= ProfileSchema.MaxBoostUntil) then
			return false, string.format("Boosts.%s must be a whole unix time", kind)
		end
	end
	return true, nil
end

--[[
	Strict check of a profile after a server mutation (no repair). Returns (true) or (false, reason).''')
edit(N, '''	local passivesOk, passivesReason = validatePassives(data)
	if not passivesOk then
		return false, passivesReason
	end
''', '''	local passivesOk, passivesReason = validatePassives(data)
	if not passivesOk then
		return false, passivesReason
	end
	local consumablesOk, consumablesReason = validateConsumables(data)
	if not consumablesOk then
		return false, consumablesReason
	end
''')
edit(N, '''		Seen = if type(data.Seen) == "table" then table.clone(data.Seen) else {}, -- (v9) the NEW-badge keys seen
	}''', '''		Seen = if type(data.Seen) == "table" then table.clone(data.Seen) else {}, -- (v9) the NEW-badge keys seen
		-- (v10, Inventory build) the consumables held and the boosts' end times (unix seconds)
		Consumables = if type(data.Consumables) == "table" then table.clone(data.Consumables) else {},
		Boosts = if type(data.Boosts) == "table" then table.clone(data.Boosts) :: any else {},
	}''')

# ---------------------------------------------------------------- Migrations
N = 'ServerScriptService.Server.Services.DataService.Migrations'
edit(N, '''	     show NEW. Everything else is carried over.
	Owner: Chat 20''', '''	     show NEW. Everything else is carried over.
	  10 (InkShot Inventory build, 2026-10-13) + Consumables = {} (the consumables held per item id) and Boosts = {} (the
	     2× boosts' end times); nothing to back-fill: consumables start at v10. Everything else is carried over.
	Owner: Chat 20''')
edit(N, '''	2026-10-12; step 8 -> 9: weapons screen build, helper S, 2026-10-13).
]]''', '''	2026-10-12; step 8 -> 9: weapons screen build, helper S, 2026-10-13; step 9 -> 10: InkShot Inventory build, helper S,
	2026-10-13).
]]''')
edit(N, '''Migrations.CurrentVersion = 9
''', '''Migrations.CurrentVersion = 10
''')
edit(N, '''Migrations.Steps = table.freeze({''', '''--[[
	v9 -> v10 (InkShot Inventory build, 2026-10-13, helper S; reference/inventory/build/CONTRACT.md "Consumables"). Adds
	Consumables = {} (no consumables held) and Boosts = {} (no boost used): nothing to back-fill, consumables start at v10.
	Only adds what is missing (additive like v7ToV8: a stored table is kept, anything else becomes empty); it never reads
	ConsumableConfig (a step must not read tunable config). `data` is run()'s private copy.
]]
local function v9ToV10(data: { [string]: any }, _context: MigrationContext): { [string]: any }
	data.SchemaVersion = 10
	if type(data.Consumables) ~= "table" then
		data.Consumables = {}
	end
	if type(data.Boosts) ~= "table" then
		data.Boosts = {}
	end
	return data
end

Migrations.Steps = table.freeze({''')
edit(N, '''	[8] = v8ToV9, -- (weapons screen build, 2026-10-13)
''', '''	[8] = v8ToV9, -- (weapons screen build, 2026-10-13)
	[9] = v9ToV10, -- (InkShot Inventory build, 2026-10-13)
''')

# ---------------------------------------------------------------- UIKit/Contracts.spec
N = 'ServerStorage.Tests.UIKit.Contracts.spec'
edit(N, '''	RequestMarkSeen = { Owner = "InventoryService", Payload = "MarkSeenRequest" },
}''', '''	RequestMarkSeen = { Owner = "InventoryService", Payload = "MarkSeenRequest" },
	-- (2026-10-13, InkShot Inventory build, helper S) the Inventory: OPEN ×N and USE
	RequestOpenCrate = { Owner = "CrateService", Payload = "OpenCrateRequest" },
	RequestUseItem = { Owner = "ConsumableService", Payload = "UseItemRequest" },
}''')
edit(N, '''			t.expect(#names).toBe(10) -- (weapons screen build) + RequestSetPassives, RequestMarkSeen''',
'''			t.expect(#names).toBe(12) -- (weapons screen build) + RequestSetPassives, RequestMarkSeen; (Inventory build) + RequestOpenCrate, RequestUseItem''')
edit(N, '''			accepts("RequestMarkSeen", { Keys = most })
''', '''			accepts("RequestMarkSeen", { Keys = most })
			-- (Inventory build) an unknown crate / item id reaches the server (answered Unknown there)
			accepts("RequestOpenCrate", { CrateId = "StreetPaint", Count = 1 })
			accepts("RequestOpenCrate", { CrateId = "QaNoSuchCrate", Count = 10 })
			accepts("RequestUseItem", { ItemId = "XpBoost" })
			accepts("RequestUseItem", { ItemId = "QuestReroll", Slot = 3 })
''')
edit(N, '''			rejects("RequestMarkSeen", { Keys = tooMany })
''', '''			rejects("RequestMarkSeen", { Keys = tooMany })
			-- (Inventory build)
			rejects("RequestOpenCrate", { CrateId = "StreetPaint" })
			rejects("RequestOpenCrate", { Count = 1 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 0 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 11 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 2.5 })
			rejects("RequestOpenCrate", { CrateId = "", Count = 1 })
			rejects("RequestOpenCrate", { CrateId = "StreetPaint", Count = 1, Lead = 0 })
			rejects("RequestUseItem", {})
			rejects("RequestUseItem", { ItemId = string.rep("A", 65) })
			rejects("RequestUseItem", { ItemId = "QuestReroll", Slot = 0 })
			rejects("RequestUseItem", { ItemId = "QuestReroll", Slot = 4 })
			rejects("RequestUseItem", { ItemId = "QuestReroll", Slot = 1.5 })
			rejects("RequestUseItem", { ItemId = "XpBoost", Count = 2 })
''')

# ---------------------------------------------------------------- QA RemoteFuzz
N = 'ServerStorage.Tests.QA.Integration.RemoteFuzz.spec'
edit(N, '''	RequestMarkSeen = { Fields = { field("Keys", "table", { "QaNoSuch:Key" }) } },
}''', '''	RequestMarkSeen = { Fields = { field("Keys", "table", { "QaNoSuch:Key" }) } },
	-- (2026-10-13, InkShot Inventory build, helper S) CrateService. Persisted (it spends crates): two independent invalid
	-- fields, an unknown crate (refused Unknown by the handler, reported) and Count 99 (refused by the validator), so no
	-- single mutation can open anything.
	RequestOpenCrate = { Fields = { field("CrateId", "string", "QaNoSuchCrate"), field("Count", "int", 99) } },
	-- (Inventory build) ConsumableService. Persisted (it spends an item): an unknown item (refused Unknown, reported) and
	-- Slot 99 (refused by the validator); no field mutation can name a real item.
	RequestUseItem = { Fields = { field("ItemId", "string", "QaNoSuchItem"), field("Slot", "int", 99, true) } },
}''')

# ---------------------------------------------------------------- Data/ProfileSchema.spec
N = 'ServerStorage.Tests.Data.ProfileSchema.spec'
edit(N, '''-- Crates: skin crates build, helper A, 2026-10-12; schema v9 (Passives, Seen) and the view's Passives / Seen: weapons
-- screen build, helper S, 2026-10-13).''', '''-- Crates: skin crates build, helper A, 2026-10-12; schema v9 (Passives, Seen) and the view's Passives / Seen: weapons
-- screen build, helper S, 2026-10-13; schema v10 (Consumables, Boosts) and the view's Consumables / Boosts: InkShot
-- Inventory build, helper S, 2026-10-13).''')
edit(N, '''		t.it("creates a level 1 v9 profile with the starter copies, four starter loadouts and start items", function()''',
'''		t.it("creates a level 1 v10 profile with the starter copies, four starter loadouts and start items", function()''')
edit(N, '''			-- v8: skin crates (none owned, none opened); v9: weapons screen (no passive equipped, nothing seen)
			t.expect(profile.SchemaVersion).toBe(9)
			t.expect(profile.Passives).toEqual({})
			t.expect(profile.Seen).toEqual({})''', '''			-- v8: skin crates (none owned, none opened); v9: weapons screen (no passive equipped, nothing seen);
			-- v10: the Inventory (no consumables, no boost used)
			t.expect(profile.SchemaVersion).toBe(10)
			t.expect(profile.Passives).toEqual({})
			t.expect(profile.Seen).toEqual({})
			t.expect(profile.Consumables).toEqual({})
			t.expect(profile.Boosts).toEqual({})''')
edit(N, '''				function(p) -- (v9) Seen missing
					p.Seen = nil
				end,
			}''', '''				function(p) -- (v9) Seen missing
					p.Seen = nil
				end,
				function(p) -- (v10, Inventory) not a consumable id
					p.Consumables = { MysteryPotion = 1 }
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
				function(p) -- (v10) not a boost kind
					p.Boosts = { Speed = NOW }
				end,
				function(p) -- (v10) a fractional time
					p.Boosts = { Xp = NOW + 0.5 }
				end,
				function(p) -- (v10) Boosts missing
					p.Boosts = nil
				end,
			}''')
edit(N, '''			-- (v9, weapons screen) no passive equipped, nothing seen
			t.expect(view.Passives).toEqual({})
			t.expect(view.Seen).toEqual({})
		end)''', '''			-- (v9, weapons screen) no passive equipped, nothing seen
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
			-- reconcile: unknown ids and kinds dropped, counts floored / clamped, unreadable times dropped
			profile.Consumables = { XpBoost = 2.7, CoinBoost = -3, QuestReroll = 5000, Mystery = 1, [7] = 1 } :: any
			profile.Boosts = { Xp = NOW + 10.9, Coins = "soon", Speed = NOW } :: any
			local data, repairs = ProfileSchema.reconcile(profile, NOW)
			t.expect(data.Consumables).toEqual({ XpBoost = 2, CoinBoost = 0, QuestReroll = 999 })
			t.expect(data.Boosts).toEqual({ Xp = NOW + 10 })
			t.expect(repairs).toEqual({ "Consumables", "Boosts" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)''')

# ---------------------------------------------------------------- Data/RecentMatches.spec
N = 'ServerStorage.Tests.Data.RecentMatches.spec'
edit(N, '''			-- -> v9 (weapons screen, 2026-10-13)
			t.expect(result.ToVersion).toBe(9)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(9)''', '''			-- -> v9 (weapons screen, 2026-10-13) -> v10 (the Inventory, 2026-10-13)
			t.expect(result.ToVersion).toBe(10)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(10)''')
edit(N, '''			t.expect(record.Profile.SchemaVersion).toBe(9) -- (weapons screen) the chain ends at v9''',
'''			t.expect(record.Profile.SchemaVersion).toBe(10) -- (Inventory build) the chain ends at v10''')

# ---------------------------------------------------------------- Data/Migrations.spec
N = 'ServerStorage.Tests.Data.Migrations.spec'
edit(N, '''-- server helper; v6 -> v7: titles build, helper A; v7 -> v8: skin crates build, helper A; v8 -> v9: weapons screen build,
-- helper S). v1 -> v2 (Chat 27B): Data/RecentMatches.spec.''', '''-- server helper; v6 -> v7: titles build, helper A; v7 -> v8: skin crates build, helper A; v8 -> v9: weapons screen build,
-- helper S; v9 -> v10: InkShot Inventory build, helper S, 2026-10-13: Consumables and Boosts, golden v10 profile, their
-- repair and validation). v1 -> v2 (Chat 27B): Data/RecentMatches.spec.''')
edit(N, '''local ProfileV9 = require(script.Parent.Fixtures.ProfileV9)
''', '''local ProfileV9 = require(script.Parent.Fixtures.ProfileV9)
local ProfileV10 = require(script.Parent.Fixtures.ProfileV10)
''')
edit(N, '''			t.expect(Migrations.getVersion({ SchemaVersion = 9 })).toBe(9)
''', '''			t.expect(Migrations.getVersion({ SchemaVersion = 9 })).toBe(9)
			t.expect(Migrations.getVersion({ SchemaVersion = 10 })).toBe(10)
''')
edit(N, '''v8: crates; v9: weapons screen)", function()
			t.expect(Migrations.CurrentVersion).toBe(9)''', '''v8: crates; v9: weapons screen; v10: the Inventory)", function()
			t.expect(Migrations.CurrentVersion).toBe(10)''')
edit(N, '''			t.expect(data.SchemaVersion).toBe(9)
			t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5''', '''			t.expect(data.SchemaVersion).toBe(10)
			t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5''')
edit(N, '''			t.expect(data.Seen).toEqual({}) -- (v9) no skin copies to mark seen
''', '''			t.expect(data.Seen).toEqual({}) -- (v9) no skin copies to mark seen
			t.expect(data.Consumables).toEqual({}) -- (v10) no consumables, no boost
			t.expect(data.Boosts).toEqual({})
''')
edit(N, '''			-- v3 -> v4 -> v5 (weapon showroom) -> v6 (weekly quests) -> v7 (titles) -> v8 (crates) -> v9 (weapons screen)
			t.expect(result.ToVersion).toBe(9)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(9)''', '''			-- v3 -> v4 -> v5 (weapon showroom) -> v6 (weekly quests) -> v7 (titles) -> v8 (crates) -> v9 (weapons screen)
			-- -> v10 (the Inventory)
			t.expect(result.ToVersion).toBe(10)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(10)''')
edit(N, '''			}).Data
			t.expect(data.SchemaVersion).toBe(9)
			t.expect(data.Currency).toBe(50)''', '''			}).Data
			t.expect(data.SchemaVersion).toBe(10)
			t.expect(data.Currency).toBe(50)''')
edit(N, '''			-- v8 -> v9 Passives and Seen (the Koi skins marked seen)
			t.expect(result.ToVersion).toBe(9)
			local expected = ProfileV5()
			expected.SchemaVersion = 9''', '''			-- v8 -> v9 Passives and Seen (the Koi skins marked seen); (Inventory) v9 -> v10 Consumables, Boosts
			t.expect(result.ToVersion).toBe(10)
			local expected = ProfileV5()
			expected.SchemaVersion = 10
			expected.Consumables = {}
			expected.Boosts = {}''')
edit(N, '''			-- (titles) v6 -> v7 only adds EquippedTitle; (crates) v7 -> v8 Crates, CrateLog; (weapons screen) v8 -> v9 Passives, Seen
			t.expect(result.ToVersion).toBe(9)
			local expected = ProfileV6()
			expected.SchemaVersion = 9''', '''			-- (titles) v6 -> v7 only adds EquippedTitle; (crates) v7 -> v8 Crates, CrateLog; (weapons screen) v8 -> v9 Passives, Seen;
			-- (Inventory) v9 -> v10 Consumables, Boosts
			t.expect(result.ToVersion).toBe(10)
			local expected = ProfileV6()
			expected.SchemaVersion = 10
			expected.Consumables = {}
			expected.Boosts = {}''')
edit(N, '''			t.expect(result.ToVersion).toBe(9) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9
			local expected = ProfileV7()
			expected.SchemaVersion = 9''', '''			t.expect(result.ToVersion).toBe(10) -- (crates) v7 -> v8 only adds Crates and CrateLog; (weapons screen) v8 -> v9; (Inventory) v9 -> v10
			local expected = ProfileV7()
			expected.SchemaVersion = 10
			expected.Consumables = {}
			expected.Boosts = {}''')
edit(N, '''			t.expect(result.ToVersion).toBe(9) -- (weapons screen) v8 -> v9 only adds Passives and Seen
			local expected = ProfileV8()
			expected.SchemaVersion = 9''', '''			t.expect(result.ToVersion).toBe(10) -- (weapons screen) v8 -> v9 only adds Passives and Seen; (Inventory) v9 -> v10
			local expected = ProfileV8()
			expected.SchemaVersion = 10
			expected.Consumables = {}
			expected.Boosts = {}''')
edit(N, '''		t.it("loads the golden v9 profile untouched: two passives equipped, special splats, six keys seen", function()
			local golden = ProfileV9()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(9)
			t.expect(result.ToVersion).toBe(9)
			t.expect(result.Data).toEqual(ProfileV9())
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)''', '''		t.it("loads the golden v9 profile untouched: two passives equipped, special splats, six keys seen", function()
			local golden = ProfileV9()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(9)
			t.expect(result.ToVersion).toBe(10) -- (Inventory) v9 -> v10 only adds Consumables and Boosts
			local expected = ProfileV9()
			expected.SchemaVersion = 10
			expected.Consumables = {}
			expected.Boosts = {}
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)''')
# the v8 -> v9 describe's "current golden profile" uses, and the other "current golden" uses, become v10
for old in [
    '''			local broken = ProfileV9() -- (weapons screen) the current golden profile, so only Quests needs repairs''',
]:
    edit(N, old, old.replace('ProfileV9()', 'ProfileV10()').replace('(weapons screen) the current golden profile', '(Inventory) the current golden profile'))
edit(N, '''			t.expect(data.Currency).toBe(ProfileV9().Currency)
			t.expect(data.Inventory).toEqual(ProfileV9().Inventory)
			t.expect(data.EquippedTitle).toBe(ProfileV9().EquippedTitle)
			t.expect(data.Crates).toEqual(ProfileV9().Crates)
			t.expect(data.Passives).toEqual(ProfileV9().Passives)
			t.expect(table.find(repairs, "Currency")).toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- not a table at all: an empty Quests (QuestService draws again), nothing else lost
			local garbage = ProfileV9()
			garbage.Quests = "garbage" :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Quests).toEqual(emptyQuests())
			t.expect(garbageRepairs).toEqual({ "Quests" })
			t.expect(fixed.Currency).toBe(ProfileV9().Currency)''', '''			t.expect(data.Currency).toBe(ProfileV10().Currency)
			t.expect(data.Inventory).toEqual(ProfileV10().Inventory)
			t.expect(data.EquippedTitle).toBe(ProfileV10().EquippedTitle)
			t.expect(data.Crates).toEqual(ProfileV10().Crates)
			t.expect(data.Passives).toEqual(ProfileV10().Passives)
			t.expect(data.Consumables).toEqual(ProfileV10().Consumables)
			t.expect(table.find(repairs, "Currency")).toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- not a table at all: an empty Quests (QuestService draws again), nothing else lost
			local garbage = ProfileV10()
			garbage.Quests = "garbage" :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Quests).toEqual(emptyQuests())
			t.expect(garbageRepairs).toEqual({ "Quests" })
			t.expect(fixed.Currency).toBe(ProfileV10().Currency)''')
edit(N, '''				local profile = ProfileV9() -- (weapons screen) the current golden profile''',
'''				local profile = ProfileV10() -- (Inventory) the current golden profile''')
edit(N, '''			local profile = ProfileV9()
			profile.EquippedTitle''', '''			local profile = ProfileV10()
			profile.EquippedTitle''')
edit(N, '''			t.expect(data.OwnedCosmetics).toEqual(ProfileV9().OwnedCosmetics)
			t.expect(data.Currency).toBe(ProfileV9().Currency)''', '''			t.expect(data.OwnedCosmetics).toEqual(ProfileV10().OwnedCosmetics)
			t.expect(data.Currency).toBe(ProfileV10().Currency)''')
edit(N, '''			local broken = ProfileV9() -- (weapons screen) the current golden profile
''', '''			local broken = ProfileV10() -- (Inventory) the current golden profile
''')
edit(N, '''		t.it("reconcile keeps only known weapons' own passives (no duplicates, at most Slots) and the newest unique Seen keys", function()
			local broken = ProfileV9()''', '''		t.it("reconcile keeps only known weapons' own passives (no duplicates, at most Slots) and the newest unique Seen keys", function()
			local broken = ProfileV10() -- (Inventory) the current golden profile''')
edit(N, '''			t.expect(repairs).toEqual({ "Passives", "Seen" })
			t.expect(data.Inventory).toEqual(ProfileV9().Inventory)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- a locked passive is kept (unlocks are InventoryService's check; kills only grow)
			local locked = ProfileV9()''', '''			t.expect(repairs).toEqual({ "Passives", "Seen" })
			t.expect(data.Inventory).toEqual(ProfileV10().Inventory)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			-- a locked passive is kept (unlocks are InventoryService's check; kills only grow)
			local locked = ProfileV10()''')
edit(N, '''			-- Seen over the cap keeps the newest keys, oldest first
			local full = ProfileV9()''', '''			-- Seen over the cap keeps the newest keys, oldest first
			local full = ProfileV10()''')
edit(N, '''			-- not tables at all: empty, nothing else lost
			local garbage = ProfileV9()
			garbage.Passives = "lots" :: any
			garbage.Seen = 5 :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Passives).toEqual({})
			t.expect(fixed.Seen).toEqual({})
			t.expect(garbageRepairs).toEqual({ "Passives", "Seen" })
			t.expect(fixed.Currency).toBe(ProfileV9().Currency)
			t.expect(fixed.WeaponKills).toEqual(ProfileV9().WeaponKills)''', '''			-- not tables at all: empty, nothing else lost
			local garbage = ProfileV10()
			garbage.Passives = "lots" :: any
			garbage.Seen = 5 :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Passives).toEqual({})
			t.expect(fixed.Seen).toEqual({})
			t.expect(garbageRepairs).toEqual({ "Passives", "Seen" })
			t.expect(fixed.Currency).toBe(ProfileV10().Currency)
			t.expect(fixed.WeaponKills).toEqual(ProfileV10().WeaponKills)''')
edit(N, '''				if accepts(change) then
					t.fail("bad v9 case " .. index .. " was accepted")
				end
			end
		end)
	end)
''', '''				if accepts(change) then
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

		t.it("loads the golden v10 profile untouched: three consumables held, a used-up reroll, a running and an ended boost", function()
			local golden = ProfileV10()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(10)
			t.expect(result.ToVersion).toBe(10)
			t.expect(result.Data).toEqual(ProfileV10())
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)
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

		t.it("reconcile keeps known items and boost kinds with readable numbers, clamped, and nothing else", function()
			local broken = ProfileV10()
			broken.Consumables = { XpBoost = 3.9, CoinBoost = -2, QuestReroll = 1e9, Mystery = 4, [1] = 2 } :: any
			broken.Boosts = { Xp = 1791700000.7, Coins = 0 / 0, Speed = 1 } :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Consumables).toEqual({ XpBoost = 3, CoinBoost = 0, QuestReroll = ProfileSchema.MaxConsumablesOwned })
			t.expect(data.Boosts).toEqual({ Xp = 1791700000 })
			t.expect(repairs).toEqual({ "Consumables", "Boosts" })
			t.expect(data.Passives).toEqual(ProfileV10().Passives)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local garbage = ProfileV10()
			garbage.Consumables = "lots" :: any
			garbage.Boosts = 5 :: any
			local fixed, garbageRepairs = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.Consumables).toEqual({})
			t.expect(fixed.Boosts).toEqual({})
			t.expect(garbageRepairs).toEqual({ "Consumables", "Boosts" })
			t.expect(fixed.Currency).toBe(ProfileV10().Currency)
		end)

		t.it("validates Consumables and Boosts strictly", function()
			local function accepts(change: (any) -> ()): boolean
				local profile: any = ProfileSchema.new(NOW)
				change(profile)
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(function(_p) end)).toBe(true)
			t.expect(accepts(function(p)
				p.Consumables = ProfileV10().Consumables
				p.Boosts = ProfileV10().Boosts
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
					p.Consumables = { Mystery = 1 }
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
					p.Boosts = { Speed = 1 }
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
''')
edit(N, '''			local full = ProfileV9()
			full.Crates = { StreetPaint = CrateConfig.MaxOwned + 50 }''', '''			local full = ProfileV10()
			full.Crates = { StreetPaint = CrateConfig.MaxOwned + 50 }''')
edit(N, '''			local garbage = ProfileV9()
			garbage.Crates = "lots" :: any''', '''			local garbage = ProfileV10()
			garbage.Crates = "lots" :: any''')
edit(N, '''			t.expect(record.Profile.SchemaVersion).toBe(9)
''', '''			t.expect(record.Profile.SchemaVersion).toBe(10)
''')
edit(N, '''			t.expect(record.Profile.Seen).toEqual({})
''', '''			t.expect(record.Profile.Seen).toEqual({})
			t.expect(record.Profile.Consumables).toEqual({}) -- (v10) no consumables, no boost
			t.expect(record.Profile.Boosts).toEqual({})
''')

# ---------------------------------------------------------------------------------------------------------------
def main():
    os.makedirs(os.path.join(HERE, 'staged'), exist_ok=True)
    problems = []
    for name, edits in E.items():
        path = os.path.join(BASE, name + '.lua')
        src = open(path, encoding='utf-8').read()
        out = src
        for i, (old, new) in enumerate(edits):
            n = out.count(old)
            if n != 1:
                problems.append('%s edit %d: anchor found %d times: %r' % (name, i + 1, n, old[:90]))
                continue
            out = out.replace(old, new)
        after = os.path.join(HERE, 'staged', name + '.after.lua')
        open(after, 'w', encoding='utf-8').write(out)
        open(os.path.join(HERE, 'new', 'staged__' + name + '.lua'), 'w', encoding='utf-8').write(out)
        hunks = subprocess.run(['python3', os.path.join(HERE, 'mkhunks.py'), path, after], capture_output=True, text=True)
        if hunks.returncode != 0:
            problems.append('%s: mkhunks failed: %s' % (name, hunks.stderr.strip()[-300:]))
        else:
            open(os.path.join(HERE, 'staged', name + '.hunks.json'), 'w', encoding='utf-8').write(hunks.stdout)
        print('%-70s %2d edits -> %d hunks' % (name, len(edits), len(json.loads(hunks.stdout)) if hunks.returncode == 0 else -1))
    for p in problems:
        print('PROBLEM', p)
    sys.exit(1 if problems else 0)

main()
