--!strict
--[[
	RankedConfig — competitive play: hidden rating (Glicko-2 per player, adapted to team results),
	visible tiers and divisions, placements, seasons (soft reset + reward hook), the ranked queue's
	search windows, party rank-spread rules, abandon penalties, anti-farming rules, leaderboards and
	ranked storage.

	Model summary (maths in Shared/Ranked/*, rules in Documentation/handoffs/22-ranked.md):
	  * Hidden rating = Glicko-2 (rating ~1500, deviation RD, volatility). In a team match every
	    player is rated against a composite opponent placed so that (player - opponent) equals
	    (own team mean - opposing team mean); the opponent deviation is the opposing team's RMS RD.
	    The team result is the score (1 / 0.5 / 0); the score margin scales the change inside
	    [Margin.MinFactor, Margin.MaxFactor]; every change is capped (MaxDelta, PlacementMaxDelta).
	  * Visible rank = tier + division + rank points (0..99). Wins/losses move points by a base
	    amount scaled toward the hidden rating (a player whose rating is above their visible rank
	    gains more and loses less), so the visible rank converges on the rating.
	  * Placements: the first Placement.Matches rated matches of a season show no rank; the rank is
	    then assigned from the rating (capped at Placement.MaxTier).
	Shared so menus/HUD show the same names, colours and rules the server uses; the server
	re-validates everything. Times are seconds; timestamps are unix seconds (os.time()).
	Owner: Chat 22 (Storage.UseDataStores, the one-DataStore switch: Chat 35).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type TierDef = {
	Id: string,
	Name: string,
	Divisions: number, -- 3 (III, II, I) or 1 for the open-ended top tier
	Color: Color3,
}

export type SeasonDef = {
	Id: number,
	Name: string,
	StartsAt: number, -- unix seconds (inclusive)
	EndsAt: number, -- unix seconds (exclusive)
}

-- Every tier below the top one has three divisions: III (lowest) -> II -> I.
local TIERS: { TierDef } = {
	{ Id = "Splash", Name = "Splash", Divisions = 3, Color = Color3.fromRGB(214, 140, 84) },
	{ Id = "Ripple", Name = "Ripple", Divisions = 3, Color = Color3.fromRGB(150, 196, 214) },
	{ Id = "Current", Name = "Current", Divisions = 3, Color = Color3.fromRGB(240, 196, 64) },
	{ Id = "Surge", Name = "Surge", Divisions = 3, Color = Color3.fromRGB(64, 214, 176) },
	{ Id = "Tsunami", Name = "Tsunami", Divisions = 3, Color = Color3.fromRGB(64, 120, 255) },
	{ Id = "Leviathan", Name = "Leviathan", Divisions = 1, Color = Color3.fromRGB(214, 64, 214) },
}

-- 2026-09-01, 2026-12-01, 2027-03-01, 2027-06-01 (00:00 UTC).
local SEASONS: { SeasonDef } = {
	{ Id = 1, Name = "Season 1: First Wave", StartsAt = 1788220800, EndsAt = 1796083200 },
	{ Id = 2, Name = "Season 2: Deep Current", StartsAt = 1796083200, EndsAt = 1803859200 },
	{ Id = 3, Name = "Season 3: Riptide", StartsAt = 1803859200, EndsAt = 1811808000 },
}

return Immutable.deepFreeze({
	-- (audit 2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked") false = ranked is removed for players, reversibly:
	-- QueueConfig's ranked playlists are not queueable (read at require time), MatchmakingService/QueueRules offers none
	-- (Studio included), RankedService opens no store and no session and sends no ranked message, and the menus hide every
	-- ranked section (the client gates read this). Players' saved ranked records stay untouched (no migration, nothing
	-- deleted). true = ranked as before (still closed on live servers while Storage.UseDataStores is off).
	Enabled = false,
	-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).
	Rating = {
		Initial = { Rating = 1500, Rd = 350, Volatility = 0.06 },
		Tau = 0.5, -- Glicko-2 system constant: how fast volatility may change (0.3..1.2)
		Scale = 173.7178, -- Glicko-2 scale factor (400 / ln 10)
		Tolerance = 1e-6, -- volatility iteration convergence
		MinRd = 45, -- established ratings keep moving a little
		MaxRd = 350,
		MinRating = 100,
		MaxRating = 3900,
		MaxDelta = 60, -- per-match cap on |rating change| once placed
		PlacementMaxDelta = 175, -- per-match cap during placements
		InactivityPeriodDays = 7, -- every idle period grows RD like an empty Glicko-2 rating period
		-- Studio DevRanked only: bots on either team count at this rating.
		BotRating = { Rating = 1500, Rd = 200 },
	},

	-- Score margin (normalised 0..1, see Shared/Ranked/TeamRating.marginOf) scales rating and points
	-- changes linearly from MinFactor (a photo finish) to MaxFactor (a margin >= Full[mode]).
	Margin = {
		MinFactor = 0.8,
		MaxFactor = 1.2,
		DefaultFull = 0.5,
		Full = {
			TurfWar = 0.25, -- 25 percentage points of turf (INKWAVE's landslide is 20)
			TeamDeathmatch = 0.5, -- half of the winner's kills
		} :: { [string]: number },
	},

	Tiers = TIERS,

	-- Visible rank <-> rating: division k (0 = Splash III ... 14 = Tsunami I, 15 = Leviathan) starts
	-- at BaseRating + k * RatingPerDivision; Leviathan points add TopPointsRating each.
	Ladder = {
		BaseRating = 900,
		RatingPerDivision = 80,
		TopPointsRating = 0.8,
	},

	Points = {
		PerDivision = 100, -- 0..99 inside a division; reaching 100 promotes
		Win = 20,
		Loss = 20,
		DrawDrift = 5, -- a draw moves points at most this far toward the rating
		ConvergenceScale = 200, -- rating - visible rating that doubles gains / zeroes losses (before clamps)
		MinFactor = 0.5,
		MaxFactor = 1.75,
		PromotionCarryCap = 30, -- points above 100 carried into the new division
		DemotionPoints = 70, -- points after a demotion
		PromotionProtection = 3, -- rated matches after a promotion that cannot demote
		AbandonExtra = 5, -- extra points lost on an abandon
	},

	Placement = {
		Matches = 5, -- a player's first season
		ReturningMatches = 3, -- after a soft reset
		MaxTier = 5, -- placements never land above Tsunami
		MaxPoints = 75, -- points granted inside the placed division, at most
	},

	Seasons = SEASONS,

	-- Between seasons the rating is pulled toward Mean, uncertainty grows, placements restart.
	SoftReset = {
		Mean = 1500,
		Carry = 0.6, -- new rating = Mean + (old - Mean) * Carry
		RdBoost = 90, -- RD' = min(MaxRd, sqrt(RD^2 + RdBoost^2))
		HistorySeasons = 8, -- archived season summaries kept per player
	},

	-- Ranked queue search: an entry accepts opponents within window(waited) rating points; two
	-- entries match only when each is inside the other's window (mutual acceptance).
	Search = {
		InitialWindow = 75,
		GrowthPerSecond = 4,
		MaxWindow = 600,
		UnboundedAfter = 300, -- after this long anyone may be matched (small populations still play)
		-- Largest allowed difference between the two teams' mean ratings, widening the same way.
		InitialTeamGap = 60,
		TeamGapGrowthPerSecond = 2,
		MaxTeamGap = 250,
		TickInterval = 0.5, -- ranked formation cadence
	},

	-- Parties in ranked: everyone within MaxDivisionSpread divisions (placed players) or
	-- MaxRatingSpread rating (anyone in placements); a party with a TopTierIndex player is small.
	Party = {
		MaxSize = 4,
		MaxDivisionSpread = 6, -- two tiers
		MaxRatingSpread = 480,
		TopTierIndex = 6, -- Leviathan
		TopTierMaxSize = 2,
		MaxWeight = 0.5, -- party rating = mean + (max - mean) * MaxWeight + PremadeBonus * (size - 1)
		PremadeBonus = 15,
	},

	Abandon = {
		ReconnectGrace = 60, -- a disconnected player may rejoin the running match within this window
		RemakeWindow = 60, -- an abandon before Playing or within this many seconds of it voids the match for the others
		TeammateLossForgiveness = 0.5, -- teammates of an abandoner lose this fraction when they lose
		Cooldowns = { 300, 900, 3600, 14400, 86400 }, -- queue lockout per recent abandon (1st, 2nd, ...)
		HalfLifeHours = 72, -- recent abandons decay with this half-life
	},

	AntiFarm = {
		MinLevel = 5, -- progression level needed to queue ranked
		MinDurationPlayed = 60, -- shorter matches are not rated (unless a mode ended them)
		ExcludedLevels = { "Ignore", "Kick" }, -- SecurityService levels that exclude a player
		RecentMatchMemory = 20, -- match ids remembered per player (a result is never applied twice)
	},

	Storage = {
		-- (wave H, Chat 35) ONE DataStore rule: while false, RankedService never opens a DataStore or an
		-- OrderedDataStore (the ranked records and ladders live in the in-memory sandbox on every
		-- server; ranked is idle in rotation mode). true restores the stores below.
		UseDataStores = false,
		-- (audit 2026-11-13, decision 6, server_match#2) with UseDataStores on: true keeps every ranked record in the player's
		-- profile (DataService:Update, profile schema v15 `Ranked`; a result for a player not loaded on that server waits in their
		-- ranked inbox, a key of the profile store) and opens no ranked DataStore or OrderedDataStore (the ladder stays in server
		-- memory); false = RankedService's own stores (RankedStoreNames). Ranked stays closed while UseDataStores is off.
		UseProfile = true,
		-- (audit 2026-11-12, shared#47) the store names and key prefixes are server-only: RankedService.RankedStoreNames
		-- "Mock" = in-memory sandbox (nothing persists; the default), "DataStore" = StudioStoreName.
		StudioMode = "Mock" :: "Mock" | "DataStore",
		Attempts = 4, -- DataStore attempts per request
		RetryBaseDelay = 1, -- seconds, doubled per attempt
		BudgetReserve = 2, -- requests of each type left for other systems
		BudgetWait = 1, -- seconds between budget checks while waiting
		RefreshAfter = 60, -- a cached record older than this is re-read before queueing
		PendingRetryInterval = 15, -- failed result writes are retried while the server lives
		LoadRetryAfter = 30, -- a failed record load is retried after this long
	},

	Leaderboard = {
		-- (audit 2026-11-12, shared#47) the OrderedDataStore names (one per season): RankedService.RankedStoreNames
		Size = 50, -- entries broadcast
		RefreshInterval = 120, -- seconds between GetSortedAsync reads (only with players online)
		FlushInterval = 6, -- seconds between write batches
		WritesPerFlush = 4,
		BudgetReserve = 2,
	},

	-- Studio: ranked data lives in the sandbox store (Storage.StudioMode), every ranked match is
	-- NoRewards (the real Studio profile never changes) and the level requirement is waived. The
	-- Studio-only DevRanked playlist (QueueConfig; StudioOnly + BotFill) also starts with bots, counts
	-- them as opponents (Rating.BotRating) and waives the minimum duration.
	Studio = {
		BotFillAfter = 0, -- seconds of searching before a DevRanked match starts with bots
		IgnoreMinLevel = true,
		IgnoreMinDuration = true, -- DevRanked matches only
	},

	-- Reasons a player cannot queue ranked (RankedStatus.BlockReason) or a match is not rated.
	Reasons = {
		NotLoaded = "RankedNotLoaded",
		Penalty = "RankedPenalty",
		Level = "RankedLevel",
		Restricted = "RankedRestricted",
		InMatch = "InMatch",
		PartyTooLarge = "PartyTooLarge",
		RankSpread = "RankSpread",
		Unavailable = "RankedUnavailable",
	},
})
