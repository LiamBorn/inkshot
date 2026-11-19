--!strict
--[[
	QueueConfig — playlists, party rules, matchmaking cadence, search expansion, custom lobby rules
	and the deployment switch (single place now, lobby + match places later).

	Read by PartyService, QueueService and MatchmakingService (server) and by menus (client, display
	only: playlist names, party size, custom lobby limits). The server re-validates everything.
	Times are seconds; team ids follow Types/Core (1 Alpha, 2 Bravo, 0 none / free-for-all).
	Owner: Chat 21. Reference: Documentation/Reference/INKWAVE_Systems.md §10.3-§10.4, §11.3, §11.7.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local BotConfig = require(script.Parent.BotConfig)

export type TimeOfDay = "Day" | "Dusk"

-- One step of search expansion: after `After` seconds of searching, a match may start with
-- ceil(MinHumansFraction * MaxPlayers) humans (at least 1); bots fill the rest when BotFill is on.
export type SearchStage = {
	After: number,
	MinHumansFraction: number,
}

export type Playlist = {
	Id: string, -- QueueId used by RequestJoinQueue / QueueService:Join
	DisplayName: string,
	-- (Chat 22) "Ranked": joined like any playlist, but RankedService forms its matches (rating
	-- windows, party rank rules, no bot fill) and rates them; see RankedConfig.
	Kind: "QuickPlay" | "Duels" | "Custom" | "Ranked",
	Queueable: boolean, -- false for "Custom" (custom lobbies use codes, not the queue)
	ModeId: string?, -- ModeDefinition.Id; nil only for non-queueable entries
	TeamCount: number, -- 2 for team modes, 0 for free-for-all
	TeamSize: number, -- players per team (team modes); 0 for free-for-all
	MaxPlayers: number, -- TeamCount * TeamSize for team modes; the lobby size for free-for-all
	MaxPartySize: number, -- largest party allowed to queue together
	BotFill: boolean, -- bots fill empty slots once search expansion allows it
	BotDifficulty: string, -- one of BotDifficulties
	Duration: number?, -- seconds; nil = the ModeDefinition default
	TimeOfDay: TimeOfDay?, -- nil = the matchmaker picks Day
	MapPool: { string }?, -- nil = every loaded-able map that supports the mode (MapService)
	SearchExpansion: { SearchStage }, -- ordered by After
	Order: number, -- menu order
	StudioOnly: boolean?, -- development playlist: unavailable (and never listed) outside Studio
	Ranked: boolean?, -- (Chat 22) true for Kind "Ranked" playlists
}

export type ModeLimits = {
	TeamCount: number, -- 0 = free-for-all
	MaxPerTeam: number, -- team modes: players per team; free-for-all: 0
	MaxPlayers: number,
}

local QUICK_EXPANSION: { SearchStage } = {
	{ After = 0, MinHumansFraction = 1 },
	{ After = 15, MinHumansFraction = 0.5 },
	{ After = 30, MinHumansFraction = 0 },
}

local DUEL_EXPANSION: { SearchStage } = {
	{ After = 0, MinHumansFraction = 1 },
	{ After = 20, MinHumansFraction = 0 },
}

local function teamPlaylist(
	id: string,
	displayName: string,
	kind: "QuickPlay" | "Duels",
	modeId: string,
	teamSize: number,
	maxPartySize: number,
	order: number,
	expansion: { SearchStage }
): Playlist
	return {
		Id = id,
		DisplayName = displayName,
		Kind = kind,
		Queueable = true,
		ModeId = modeId,
		TeamCount = 2,
		TeamSize = teamSize,
		MaxPlayers = 2 * teamSize,
		MaxPartySize = maxPartySize,
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = nil,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = expansion,
		Order = order,
	}
end

local function freeForAllPlaylist(id: string, displayName: string, modeId: string, order: number): Playlist
	return {
		Id = id,
		DisplayName = displayName,
		Kind = "QuickPlay",
		Queueable = true,
		ModeId = modeId,
		TeamCount = 0,
		TeamSize = 0,
		MaxPlayers = 8,
		MaxPartySize = 1, -- no teams, so parties would only be an unfair advantage
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = nil,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = QUICK_EXPANSION,
		Order = order,
	}
end

--[[
	(Chat 22) Ranked 4v4. Humans only: BotFill is off, so MatchFormer never starts one (it would
	need a full lobby, and RankedService holds every ranked search the moment it is queued).
	RankedService forms these matches with rating windows (RankedConfig.Search) and party rank
	rules; SearchExpansion here only keeps Chat 21's formation from ever bot-filling them.
	In Studio ranked data lives in a sandbox store and ranked matches grant no XP/currency
	(RankedConfig.Studio); the Studio-only DevRanked playlist below also bot-fills.
]]
local function rankedPlaylist(id: string, displayName: string, modeId: string, order: number): Playlist
	return {
		Id = id,
		DisplayName = displayName,
		Kind = "Ranked",
		Queueable = true,
		ModeId = modeId,
		TeamCount = 2,
		TeamSize = 4,
		MaxPlayers = 8,
		MaxPartySize = 4,
		BotFill = false,
		BotDifficulty = "Fresh",
		Duration = nil,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = { { After = 0, MinHumansFraction = 1 } },
		Order = order,
		Ranked = true,
	}
end

local playlists: { [string]: Playlist } = {
	RankedTurfWar = rankedPlaylist("RankedTurfWar", "Ranked Turf War", "TurfWar", 10),
	RankedTeamDeathmatch = rankedPlaylist("RankedTeamDeathmatch", "Ranked Team Deathmatch", "TeamDeathmatch", 11),
	QuickTurfWar = teamPlaylist("QuickTurfWar", "Turf War", "QuickPlay", "TurfWar", 4, 4, 1, QUICK_EXPANSION),
	QuickTeamDeathmatch = teamPlaylist(
		"QuickTeamDeathmatch",
		"Team Deathmatch",
		"QuickPlay",
		"TeamDeathmatch",
		4,
		4,
		2,
		QUICK_EXPANSION
	),
	QuickCaptureTheFlag = teamPlaylist(
		"QuickCaptureTheFlag",
		"Capture the Flag",
		"QuickPlay",
		"CaptureTheFlag",
		4,
		4,
		3,
		QUICK_EXPANSION
	),
	QuickFreeForAll = freeForAllPlaylist("QuickFreeForAll", "Free-for-all", "FreeForAll", 4),
	QuickGunGame = freeForAllPlaylist("QuickGunGame", "Gun Game", "GunGame", 5),
	Duels1v1 = teamPlaylist("Duels1v1", "Duels 1v1", "Duels", "Duel", 1, 1, 6, DUEL_EXPANSION),
	Duels2v2 = teamPlaylist("Duels2v2", "Duels 2v2", "Duels", "Duel", 2, 2, 7, DUEL_EXPANSION),
	-- Studio only: Chat 09's framework test mode (Dummy), 1v1 that starts at once with a bot slot, so
	-- the live queue -> formation -> StartMatch path can be exercised without any real mode's rules.
	-- Used by the Social integration specs (Chat 21); never listed or queueable outside Studio.
	DevDummy = {
		Id = "DevDummy",
		DisplayName = "Dev: Dummy 1v1",
		Kind = "QuickPlay",
		Queueable = true,
		ModeId = "Dummy",
		TeamCount = 2,
		TeamSize = 1,
		MaxPlayers = 2,
		MaxPartySize = 1,
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = 60,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = { { After = 0, MinHumansFraction = 0 } },
		Order = 99,
		StudioOnly = true,
	},
	-- Studio only: a real Turf War (4v4, bots fill every empty slot at once) on a short clock, so the
	-- menu flow queue -> Turf War -> results -> menu can be played end to end in a Studio playtest
	-- (Chat 27). Never listed or queueable outside Studio.
	DevTurfWar = {
		Id = "DevTurfWar",
		DisplayName = "Dev: Turf War vs bots",
		Kind = "QuickPlay",
		Queueable = true,
		ModeId = "TurfWar",
		TeamCount = 2,
		TeamSize = 4,
		MaxPlayers = 8,
		MaxPartySize = 4,
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = 60,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = { { After = 0, MinHumansFraction = 0 } },
		Order = 98,
		StudioOnly = true,
	},
	-- (Chat 22) Studio only: ranked Turf War that RankedService starts at once with bots (BotService
	-- fills every empty slot; bots count as opponents at RankedConfig.Rating.BotRating), so the whole
	-- ranked pipeline (queue -> formation -> match -> rating -> RankedStatus) can be played in a
	-- Studio playtest. NoRewards, sandbox store. MatchFormer never forms it (it needs a full lobby of
	-- humans); never listed or queueable outside Studio.
	DevRanked = {
		Id = "DevRanked",
		DisplayName = "Dev: Ranked Turf War vs bots",
		Kind = "Ranked",
		Queueable = true,
		ModeId = "TurfWar",
		TeamCount = 2,
		TeamSize = 4,
		MaxPlayers = 8,
		MaxPartySize = 4,
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = 60,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = { { After = 0, MinHumansFraction = 1 } },
		Order = 97,
		StudioOnly = true,
		Ranked = true,
	},
	Custom = {
		Id = "Custom",
		DisplayName = "Custom Match",
		Kind = "Custom",
		Queueable = false,
		ModeId = nil,
		TeamCount = 2,
		TeamSize = 4,
		MaxPlayers = 8,
		MaxPartySize = 8,
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = nil,
		TimeOfDay = nil,
		MapPool = nil,
		SearchExpansion = {},
		Order = 8,
	},
}

return Immutable.deepFreeze({
	-- Phase 1 runs everything in one place; phase 2 splits lobby and match places, keeps queues in
	-- MemoryStoreService and sends matched players to reserved servers (ARCHITECTURE.md §14).
	Deployment = {
		Mode = "SinglePlace" :: "SinglePlace" | "LobbyAndMatch",
		MatchPlaceId = 0, -- phase 2: place that hosts reserved match servers
		LobbyPlaceId = 0, -- phase 2: place players return to after a match
		-- TeleportService and live MemoryStores are never used in Studio: the Studio mocks replace them.
		UseMocksInStudio = true,
	},

	Party = {
		MaxSize = 4, -- one full team
		InviteTtl = 60, -- an unanswered invite expires after this
		InviteCooldown = 5, -- the same inviter cannot re-invite the same player sooner
		MaxPendingInvites = 8, -- per party
		InviteBurst = 5, -- per inviter token bucket (anti-spam on top of the remote rate limit)
		InviteRefillPerSecond = 0.2,
		MembersCanInvite = false, -- leader-only invites
		RequireReadyToQueue = true, -- every member (leader counts as ready) must be ready to queue
		ReconnectGrace = 60, -- a disconnected member may rejoin their party within this window
		SweepInterval = 1, -- invite/reconnect expiry sweep
		IdPrefix = "P",
	},

	Queue = {
		MaxSearchTime = 900, -- a search is cancelled after this (seconds)
		StatusRefreshInterval = 5, -- EstimatedWait refresh for searching players
		EntryTtl = 1200, -- MemoryStore expiry for published entries (phase 2); > MaxSearchTime
	},

	Matchmaking = {
		TickInterval = 1, -- formation pass cadence
		MaxEntriesPerPass = 64, -- entries read per playlist per pass
		LaunchRetryDelay = 5, -- after a failed launch, wait before forming that playlist again
		LeaseDuration = 10, -- phase 2: matchmaker lease per playlist (seconds)
		TicketTtl = 120, -- phase 2: how long a match ticket waits for its players
		TicketPollInterval = 2, -- phase 2: lobby servers poll tickets for their searching players
		MatchRecordTtl = 1800, -- phase 2: reserved-server match record lifetime
		ReconnectTtl = 900, -- phase 2: a disconnected player may be sent back to their match
		RosterWait = 20, -- phase 2 match place: wait this long for the roster before starting
		FoundHold = 3, -- QueueStatus stays "Found" this long before returning to "Idle" (in-server)
		DefaultTimeOfDay = "Day" :: TimeOfDay,
		FallbackMapId = "TidewaterPlaza", -- used when MapService cannot list maps yet ((2026-10-18) was TestArena, out of play)
	},

	-- Search expansion and bot fill per playlist; see Playlist.SearchExpansion.
	Playlists = playlists,

	-- (Chat 28) BotConfig's canonical difficulty list and default (Chill, Fresh, Fierce).
	BotDifficulties = BotConfig.DifficultyOrder,
	DefaultBotDifficulty = BotConfig.DefaultDifficulty,

	Custom = {
		MaxPlayers = 8, -- INKWAVE room size
		CodeLength = 5,
		-- 28 characters, no O/0, I/1, W/A/S/D (INKWAVE session.js).
		CodeAlphabet = "BCEFGHJKLMNPQRTUVXYZ23456789",
		CodeAttempts = 64, -- random draws before giving up on a unique code
		JoinAttemptBurst = 5, -- failed code joins per player (anti brute force)
		JoinAttemptRefillPerSecond = 0.2,
		ReconnectGrace = 90, -- a disconnected member may rejoin the room within this window
		HumansOnlyMinPlayers = 2, -- bots off: at least this many humans (and one per team)
		Modes = { "TurfWar", "TeamDeathmatch", "CaptureTheFlag", "FreeForAll", "GunGame", "Duel" },
		-- Used when ModeService cannot describe a mode yet (parallel development).
		ModeLimits = {
			TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 },
			TeamDeathmatch = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 },
			CaptureTheFlag = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 },
			FreeForAll = { TeamCount = 0, MaxPerTeam = 0, MaxPlayers = 8 },
			GunGame = { TeamCount = 0, MaxPerTeam = 0, MaxPlayers = 8 },
			Duel = { TeamCount = 2, MaxPerTeam = 2, MaxPlayers = 4 },
			Dummy = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 },
		} :: { [string]: ModeLimits },
		Defaults = {
			ModeId = "TurfWar",
			MapId = "TidewaterPlaza", -- (2026-10-18) was TestArena, out of play (reference/remove_test_arena)
			Duration = 180,
			BotFill = true,
			BotDifficulty = "Fresh",
			FriendlyFire = false,
			TimeOfDay = "Day" :: TimeOfDay,
			SpecialsEnabled = true,
		},
		DurationMin = 60, -- INKWAVE clamps room durations to 60-600 s
		DurationMax = 600,
		ScoreLimitMin = 1,
		ScoreLimitMax = 100,
		MaxWeaponRestrictions = 16,
		MaxIdLength = 64, -- mode/map/weapon id strings
	},

	-- Used when WeaponConfig is not available yet: the launch arsenal (GAMEPLAY.md §3).
	FallbackWeaponIds = {
		"InkAK",
		"SwellRoller",
		"InkSniper",
		"InkShotgun",
		"InkBurstRifle",
		"TidebucketSlosher",
		"GyreSplatling",
		"InkRPG",
		"InkPistol",
	},
})
