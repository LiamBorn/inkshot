--!strict
--[[
	MissionsConfig — the Missions screen's systems (Missions build, ms-systems, 2026-11-04; reference/missions/PLAN.md §4,
	decisions D2 D3 D4 D5 D7 D8 D17 D18; build/CONTRACT.md §3). Pure data, deep-frozen; the user may tune every number.
	The server (MissionsService) draws, counts, pays and resets; the client (MissionsController, the PassScreen binder)
	only shows ProfileView.Missions and sends RequestClaimMission / RequestMissionsReset.

	  Daily (D2)      SlotsPerDay challenges a UTC day, drawn from Shared/Config/QuestCatalog at the `Tier` targets
	                  (Easy), seeded per player + day (Shared/Missions/MissionsDraw); 00:00 UTC rollover (DayOffsetHours).
	                  Each pays DailyReward when CLAIMED (D3), never at completion.
	                  (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover (default false): true pays a
	                  finished, unclaimed one at the rollover instead of losing it.
	  RESET (D4)      once a UTC day: redraws the unfinished, unclaimed daily slots.
	  Special (D5)    Daily3: claim Daily3.Target daily challenges today (counts today's CLAIMS), claimable once a day;
	                  Weekly3: finish all of this week's weekly quests (QuestConfig.SlotsPerWeek), claimable once a week.
	  Track (D7)      a Tiers-tier season track: every daily claim adds Xp.Daily, every special claim Xp.Special; a tier is
	                  reached every TierXp; each reached tier is claimed on its own (Kind "Tier"). Season: a new number
	                  starts a fresh track (XP and claims reset; nothing else).
	                  (audit 2026-11-13, round 5: shared#43) PayTiersAtNewSeason (default false): true pays the old
	                  track's reached, unclaimed tiers first, from its season's list kept in PastTracks.
	  Gems (D8)       paid through DataService/Gems (Gems.add) inside the claim's one profile write.
	Rewards kinds: "Coins" | "Gems" | "Item" (a Shared/Config/ConsumableConfig id) | "Crate" (a Shared/Config/CrateConfig
	id) | "Title" (a Shared/Config/TitleConfig id, owned through OwnedCosmetics; an already-owned title pays
	DuplicateTitleCoins instead).
	Owner: Missions build, ms-systems (2026-11-04).
]]

export type Reward = { Kind: string, Amount: number, ItemId: string? }

local MissionsConfig = {
	-- false = MissionsService draws, counts, pays and resets nothing (the view stays as stored; requests answer Disabled).
	Enabled = true,

	-- The day: UTC day n = floor((unix - DayOffsetHours h) / 86400); DAILY and RESET reset at its end (00:00 UTC).
	DayOffsetHours = 0,

	-- Daily challenges (D2): 6 a day from the weekly quests' catalog at this tier's targets (no duplicate templates).
	SlotsPerDay = 6,
	Tier = "Easy",
	DailyReward = table.freeze({ Coins = 250, Gems = 10 }),
	-- (audit 2026-11-13, round 4: server_meta#40) the 00:00 UTC rollover redraws the daily slots. false (the
	-- default, the user's D3 pick: a daily pays when CLAIMED, never at completion) = a finished daily left unclaimed is
	-- lost then, as before; true = that rollover's one profile write first pays it exactly what its claim would (its
	-- coins and gems, Xp.Daily on the track). A product choice: the user's to make.
	AutoPayAtRollover = false,
	-- (audit 2026-11-13, round 5: shared#43) a new Track.Season starts a fresh track. false (the default, today) = the
	-- tiers the old track reached but never claimed are lost then; true = that new season's one profile write first
	-- pays each of them exactly what its claim would (its coins, gems, item, crate or title), from the old season's
	-- list kept in PastTracks (below). A product choice: the user's to make.
	PayTiersAtNewSeason = false,
	-- Mixed into every draw's seed; changing it reshuffles everyone's NEXT draw (stored slots stay).
	Salt = 1,
	-- Yesterday's templates are avoided when the pool allows it.
	AvoidYesterday = true,
	-- RESET (D4) redraws the unfinished, unclaimed daily slots once a UTC day (the profile's Missions.ResetDay).

	-- Special challenges (D5).
	Special = table.freeze({
		Daily3 = table.freeze({ Title = "COMPLETE %d DAILY CHALLENGES", Target = 3, Coins = 500, Gems = 0 }),
		Weekly3 = table.freeze({ Title = "COMPLETE ALL %d WEEKLY QUESTS", Coins = 1000, Gems = 25 }), -- Target = QuestConfig.SlotsPerWeek
	}),

	-- Season track XP per claim (D7).
	Xp = table.freeze({ Daily = 50, Special = 100 }),

	-- The season track (D7): Tiers tiers, TierXp XP each. Tiers 13-19 are the plan's stand-in (missions.js D.track);
	-- tiers 1-12 are ms-systems' call from the same kinds. Tier 16: the plan's "INK MASTER" title is not a live title
	-- (Shared/Config/TitleConfig), so it grants Tidal Wave until one exists.
	Track = table.freeze({
		Season = 1,
		Tiers = 19,
		TierXp = 200,
		Rewards = table.freeze({
			table.freeze({ Kind = "Coins", Amount = 100 }), -- 1
			table.freeze({ Kind = "Gems", Amount = 5 }), -- 2
			table.freeze({ Kind = "Item", ItemId = "XpBoost", Amount = 1 }), -- 3
			table.freeze({ Kind = "Coins", Amount = 150 }), -- 4
			table.freeze({ Kind = "Item", ItemId = "QuestReroll", Amount = 1 }), -- 5
			table.freeze({ Kind = "Gems", Amount = 10 }), -- 6
			table.freeze({ Kind = "Coins", Amount = 200 }), -- 7
			table.freeze({ Kind = "Item", ItemId = "CoinBoost", Amount = 1 }), -- 8
			table.freeze({ Kind = "Gems", Amount = 10 }), -- 9
			table.freeze({ Kind = "Title", ItemId = "FreshInk", Amount = 1 }), -- 10
			table.freeze({ Kind = "Coins", Amount = 250 }), -- 11
			table.freeze({ Kind = "Crate", ItemId = "StreetPaint", Amount = 1 }), -- 12
			table.freeze({ Kind = "Coins", Amount = 300 }), -- 13
			table.freeze({ Kind = "Item", ItemId = "CoinBoost", Amount = 1 }), -- 14 (2× coin boost)
			table.freeze({ Kind = "Gems", Amount = 15 }), -- 15
			table.freeze({ Kind = "Title", ItemId = "TidalWave", Amount = 1 }), -- 16 (the plan's INK MASTER)
			table.freeze({ Kind = "Coins", Amount = 500 }), -- 17
			table.freeze({ Kind = "Gems", Amount = 25 }), -- 18
			table.freeze({ Kind = "Crate", ItemId = "KoiCrate", Amount = 1 }), -- 19
		} :: { Reward }),
	}),
	-- (audit 2026-11-13, round 5: shared#43) earlier seasons' tracks by season number, for PayTiersAtNewSeason: when you
	-- raise Track.Season, first copy the old Track table here (PastTracks = { [1] = <season 1's Track> }) so its
	-- reached, unclaimed tiers are paid what that season promised. A season not kept here is paid nothing (logged).
	PastTracks = table.freeze({} :: { [number]: any }),

	-- A tier whose title the player already owns pays these coins instead.
	DuplicateTitleCoins = 500,

	-- Server timing (MissionsService).
	SafetyTickSeconds = 60, -- a safety check for the daily rollover of everyone online (the rollover itself is timed)
	-- Request answers the client shows (Notify Text); "" = no line.
	Messages = table.freeze({
		NotLoaded = "Your profile isn't loaded yet",
		Disabled = "Missions are switched off right now",
		BadSlot = "Pick one of the missions",
		NotDone = "Finish it first",
		AlreadyClaimed = "Already claimed",
		AlreadyUsed = "RESET is used for today",
		NothingToReset = "Nothing left to reset today",
		NoReplacement = "There's no new challenge to swap in right now",
		Stale = "A new day started: the missions changed",
		Error = "Couldn't do that (nothing changed)",
	}),
}

return table.freeze(MissionsConfig)
