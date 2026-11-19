--!strict
--[[
	QueueConfig — playlists, party rules, matchmaking cadence, search expansion, custom lobby rules
	and the deployment switch (single place now, lobby + match places later).

	Read by PartyService, QueueService and MatchmakingService (server) and by menus (client, display
	only: playlist names, party size, custom lobby limits). The server re-validates everything.
	Times are seconds; team ids follow Types/Core (1 Alpha, 2 Bravo, 0 none / free-for-all).
	Owner: Chat 21. Reference: Documentation/Reference/INKWAVE_Systems.md §10.3-§10.4, §11.3, §11.7.
	(matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) Duels 1v1-4v4 on the starter maps under one
	competitive fill switch (COMPETITIVE_FILL), the arcade drop-in playlists (CTF / TDM / FFA: at most 4 humans per
	match server, bots fill the rest, late joiners take a bot's seat), the Solo flag (DevSolo) and the teleport timings.
	(map voting 2026-10-22, mv-match) Arcade: the arcade match servers' vote after each match and the next match on the
	same server (NextMatchVote, VoteModes, VoteReplay, LeaveLead; MatchmakingService.MatchVote).
	(real players first 2026-11-06, reference/matchmaking/real_player_first/CHANGES.md) Duels 1v1-4v4 and the arcade
	cards wait up to REAL_PLAYER_WAIT s for another real player: a match starts the moment one queues (an arcade search
	first drops into the lowest-scoring open match that has one), else bots fill in after the wait (RealPlayerWait).
	(2026-11-07) The arcade cards no longer wait (ARCADE_REAL_PLAYER_FIRST = false): an ongoing match first, else a new
	match at once that the next searcher joins.
	(2026-11-08, PartyUI round 2: the plan's recommended picks; reference/party_ui/build/r2/CONTRACT.md) FFA takes parties
	(FFA_PARTY_SIZE, D8); Party.InvitePrivacy / FriendsCacheTtl (D18), GameInviteTtl / MaxGameInvites (D19), KeepAfterMatch /
	TripTtl / RejoinWait (D9); Matchmaking.PartyDropInTogether (D10).
	(audit 2026-11-13, round 4: Remove Ranked) the ranked playlists (RankedTurfWar, RankedTeamDeathmatch, Studio's DevRanked) are
	queueable only while RankedConfig.Enabled is on (false today: ranked is removed for players).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
local BotConfig = require(script.Parent.BotConfig)
local RankedConfig = require(script.Parent.RankedConfig) -- (audit 2026-11-13, round 4: Remove Ranked) RankedConfig.Enabled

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
	-- (matchmaking 2026-10-20) one human vs bots: never searched or published to the shared queue; the player's own
	-- lobby server reserves a match server and teleports them at once (Matchmaking.SoloCooldown per player)
	Solo: boolean?,
	-- (matchmaking 2026-10-20) arcade drop-in: at most this many humans per match server (bots fill the rest of
	-- MaxPlayers); nil = MaxPlayers
	MaxHumans: number?,
	-- (matchmaking 2026-10-20) arcade drop-in: a search is first sent into an open match server of this playlist
	-- (MatchmakingService.OpenMatches; the late joiner takes a bot's seat), else a new match server starts
	JoinInProgress: boolean?,
	-- (real players first 2026-11-06) the search waits up to this many seconds for another real player: a match starts
	-- the moment real players stand on two sides (two teams with a human; free-for-all: two humans) or it is full of
	-- humans, else after this wait with bots in the empty seats (MatchFormer.Form); nil = SearchExpansion alone decides
	RealPlayerWait: number?,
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

--[[
	(matchmaking 2026-10-20) How the competitive Duels (1v1-4v4) fill, one switch for all four (CONTRACT.md):
	  "RealFirst"   now (2026-11-06, the user: "prioritize playing an actual player first"): a search waits up to
	                REAL_PLAYER_WAIT s for a real opponent and starts the moment one queues; after the wait bots take
	                every empty seat (Playlist.RealPlayerWait).
	  "Bots"        2026-10-20..11-06 (the user: "just bots for right now"): a search starts at once and bots take every
	                empty seat; two humans searching in the same second still meet. The rollback.
	  "BotsAfter"   plan D4: humans only for 20 s (DUEL_EXPANSION), then ADDING BOTS... and bots fill.
	  "HumansOnly"  later: no bots, a full lobby of humans (the search waits up to Queue.MaxSearchTime).
	Matchmaking.CompetitiveFill repeats it for the client (the banner shows ADDING BOTS... for "BotsAfter" and, once
	RealPlayerWait has run out, for "RealFirst").
]]
local COMPETITIVE_FILL: "RealFirst" | "Bots" | "BotsAfter" | "HumansOnly" = "RealFirst"

-- (real players first 2026-11-06) Seconds a search waits for another real player before bots fill in: the Duels under
-- "RealFirst" and the arcade cards under ARCADE_REAL_PLAYER_FIRST (the user: "about 10-15 seconds").
local REAL_PLAYER_WAIT = 12

local DUEL_FILL_EXPANSION: { SearchStage } = if COMPETITIVE_FILL == "Bots" or COMPETITIVE_FILL == "RealFirst"
	then { { After = 0, MinHumansFraction = 0 } }
	elseif COMPETITIVE_FILL == "BotsAfter" then DUEL_EXPANSION
	else { { After = 0, MinHumansFraction = 1 } }

--[[
	(matchmaking 2026-10-20) Arcade drop-in (the Gamemodes CTF / TDM / FFA cards; CONTRACT.md "Arcade"): a match
	server holds at most ARCADE_MAX_HUMANS humans and bots fill the rest. With ARCADE_JOIN_IN_PROGRESS a search goes
	into an open match server of its playlist at once, else a new one starts at once; without it (the fallback) a
	search gathers humans for ARCADE_GATHER seconds (or until ARCADE_MAX_HUMANS are in) and a new server starts.
]]
local ARCADE_JOIN_IN_PROGRESS = true
local ARCADE_MAX_HUMANS = 4
local ARCADE_GATHER = 5
-- (real players first 2026-11-06) true: a search that finds no open match with a real player in it waits up to
-- REAL_PLAYER_WAIT s for another searcher before a new bot-filled match starts.
-- (2026-11-07, the user: "it should prioritize them joining a current ongoing match for right now") false: a search
-- joins the lowest-scoring ongoing match with room at once (as every pass does first), else a new bot-filled match
-- starts at once and the next searcher drops into it (a just-formed match is open too). Two searchers in the same
-- pass still form one match together. The Duels keep their wait (COMPETITIVE_FILL). true = the 11-06 wait again.
local ARCADE_REAL_PLAYER_FIRST = false
-- (2026-11-08, PartyUI round 2, plan D8) a party may play Free-for-all together: the same match, everyone for themselves
-- (MatchFormer never splits a group; FFA has no teams). 1 = solo only (the rollback).
local FFA_PARTY_SIZE = 4

local ARCADE_EXPANSION: { SearchStage } = if ARCADE_JOIN_IN_PROGRESS
	then { { After = 0, MinHumansFraction = 0 } }
	else { { After = 0, MinHumansFraction = 1 }, { After = ARCADE_GATHER, MinHumansFraction = 0 } }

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
		Queueable = RankedConfig.Enabled ~= false, -- (audit 2026-11-13, round 4: Remove Ranked)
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

-- (matchmaking 2026-10-20) A Duels playlist: a party up to a full team, filled per COMPETITIVE_FILL, on its starter
-- map (MapPool; MatchmakingService falls back to the quick-play maps while the map is not in the place).
local function duelPlaylist(id: string, displayName: string, teamSize: number, order: number, mapId: string): Playlist
	local playlist = teamPlaylist(id, displayName, "Duels", "Duel", teamSize, teamSize, order, DUEL_FILL_EXPANSION)
	playlist.BotFill = COMPETITIVE_FILL ~= "HumansOnly"
	playlist.MapPool = { mapId }
	playlist.RealPlayerWait = if COMPETITIVE_FILL == "RealFirst" then REAL_PLAYER_WAIT else nil -- (2026-11-06)
	return playlist
end

-- (matchmaking 2026-10-20) An arcade drop-in playlist: bot-filled, at most ARCADE_MAX_HUMANS humans per server.
local function arcadePlaylist(playlist: Playlist): Playlist
	playlist.MaxHumans = ARCADE_MAX_HUMANS
	playlist.JoinInProgress = ARCADE_JOIN_IN_PROGRESS
	playlist.SearchExpansion = ARCADE_EXPANSION
	playlist.RealPlayerWait = if ARCADE_REAL_PLAYER_FIRST then REAL_PLAYER_WAIT else nil -- (2026-11-06)
	return playlist
end

local playlists: { [string]: Playlist } = {
	RankedTurfWar = rankedPlaylist("RankedTurfWar", "Ranked Turf War", "TurfWar", 10),
	RankedTeamDeathmatch = rankedPlaylist("RankedTeamDeathmatch", "Ranked Team Deathmatch", "TeamDeathmatch", 11),
	QuickTurfWar = teamPlaylist("QuickTurfWar", "Turf War", "QuickPlay", "TurfWar", 4, 4, 1, QUICK_EXPANSION),
	-- (matchmaking 2026-10-20) TDM / CTF / FFA are the Gamemodes screen's arcade cards: drop-in, <= 4 humans a server
	QuickTeamDeathmatch = arcadePlaylist(teamPlaylist(
		"QuickTeamDeathmatch",
		"Team Deathmatch",
		"QuickPlay",
		"TeamDeathmatch",
		4,
		4,
		2,
		QUICK_EXPANSION
	)),
	QuickCaptureTheFlag = arcadePlaylist(teamPlaylist(
		"QuickCaptureTheFlag",
		"Capture the Flag",
		"QuickPlay",
		"CaptureTheFlag",
		4,
		4,
		3,
		QUICK_EXPANSION
	)),
	-- (2026-11-07, user request: "when a player wants to play FFA the only map that'll pop up will be Testing Map";
	-- TidewaterPlaza's SupportedModes leave FreeForAll out too, reference/ffa_testing_map)
	QuickFreeForAll = (function(): Playlist
		local playlist = arcadePlaylist(freeForAllPlaylist("QuickFreeForAll", "Free-for-all", "FreeForAll", 4))
		playlist.MapPool = { "TestingMap" }
		playlist.MaxPartySize = FFA_PARTY_SIZE -- (2026-11-08, PartyUI D8) parties may play FFA together
		return playlist
	end)(),
	QuickGunGame = freeForAllPlaylist("QuickGunGame", "Gun Game", "GunGame", 5),
	-- (matchmaking 2026-10-20) the Gamemodes screen's 1v1 / 2v2 / 3v3 / 4v4 cards, each on its starter map
	Duels1v1 = duelPlaylist("Duels1v1", "Duels 1v1", 1, 6, "Starter1v1"),
	Duels2v2 = duelPlaylist("Duels2v2", "Duels 2v2", 2, 7, "Starter2v2"),
	Duels3v3 = duelPlaylist("Duels3v3", "Duels 3v3", 3, 8, "Starter3v3"),
	Duels4v4 = duelPlaylist("Duels4v4", "Duels 4v4", 4, 9, "Starter4v4"),
	-- (matchmaking 2026-10-20, plan D5) Studio only: the Solo flag's example, one human vs a bot with no search: the
	-- player's own server launches it at once (QueueCore keeps the search local; MatchmakingService's solo pass).
	-- Never listed or queueable outside Studio.
	DevSolo = {
		Id = "DevSolo",
		DisplayName = "Dev: Solo duel vs a bot",
		Kind = "Duels",
		Queueable = true,
		ModeId = "Duel",
		TeamCount = 2,
		TeamSize = 1,
		MaxPlayers = 2,
		MaxPartySize = 1,
		BotFill = true,
		BotDifficulty = "Fresh",
		Duration = nil,
		TimeOfDay = nil,
		MapPool = { "Starter1v1" },
		SearchExpansion = { { After = 0, MinHumansFraction = 0 } },
		Order = 96,
		StudioOnly = true,
		Solo = true,
	},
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
		Queueable = RankedConfig.Enabled ~= false, -- (audit 2026-11-13, round 4: Remove Ranked)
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
		-- (matchmaking 2026-10-20) phase 2 on (reserved servers of this place; rollback: "SinglePlace")
		Mode = "LobbyAndMatch" :: "SinglePlace" | "LobbyAndMatch",
		-- (matchmaking 2026-10-20) "Same": lobby and match servers are servers of THIS place (reserved servers host the
		-- matches; Deployment resolves the place id at runtime); "Split": the two place ids below (read only then)
		Places = "Same" :: "Same" | "Split",
		MatchPlaceId = 0, -- phase 2 "Split": place that hosts reserved match servers
		LobbyPlaceId = 0, -- phase 2 "Split": place players return to after a match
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
		-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the inviter's bucket (a rejoin used to reset it): it
		-- refills by time; full buckets of players who left are dropped. false = the old reset on leave
		KeepInviteBudgetOnLeave = true,
		-- (2026-11-08, PartyUI build D4; reference/party_ui/build/CHANGES.md) any member can invite (the party screen's
		-- INVITE PLAYERS column is for everyone); false = leader-only invites (the rollback)
		MembersCanInvite = true,
		-- (2026-11-08, PartyUI build D5) the leader's PLAY takes the whole party along (the party screen has no ready
		-- button); true = every member must ready up first (the rollback; RequestSetReady still works)
		RequireReadyToQueue = false,
		-- (2026-11-08, PartyUI round 2; reference/party_ui/build/r2/CONTRACT.md)
		-- D18: the server honours each player's Settings.PartyInvites (Everyone / Friends / Nobody); false = anyone may
		-- invite anyone, as before (the rollback)
		InvitePrivacy = true,
		FriendsCacheTtl = 300, -- s a Player:IsFriendsWith answer is reused (the Friends-only check)
		-- D19: a Roblox invite sent from the party screen brings the friend into the inviter's party when they arrive in
		-- the inviter's server within this many seconds (LaunchData PartyFrom); 0 = off (the rollback)
		GameInviteTtl = 600,
		MaxGameInvites = 20, -- live Roblox-invite records per inviter
		-- D9: a party comes back together after a match (the match record carries it; the leader's trip back takes the
		-- party along; the lobby re-forms it); false = parties dissolve at the teleport, as before (the rollback)
		KeepAfterMatch = true,
		TripTtl = 600, -- s the MemoryStore record of a party's trip back lives (SocialKit.PartyTrips)
		RejoinWait = 4, -- s a member back from a match waits for the leader before the party re-forms without them
		ReconnectGrace = 60, -- a disconnected member may rejoin their party within this window
		SweepInterval = 1, -- invite/reconnect expiry sweep
		IdPrefix = "P",
	},

	Queue = {
		MaxSearchTime = 900, -- a search is cancelled after this (seconds)
		StatusRefreshInterval = 5, -- EstimatedWait refresh for searching players
		-- MemoryStore expiry for published entries (phase 2). (matchmaking 2026-10-20, C7) was 1200: the lobby server
		-- re-arms its entries every Matchmaking.EntryRefresh (20 s), so a dead server's searches vanish within a minute
		EntryTtl = 60,
	},

	Matchmaking = {
		TickInterval = 1, -- formation pass cadence
		MaxEntriesPerPass = 64, -- entries read per playlist per pass
		LaunchRetryDelay = 5, -- after a failed launch, wait before forming that playlist again
		LeaseDuration = 10, -- phase 2: matchmaker lease per playlist (seconds)
		TicketTtl = 120, -- phase 2: how long a match ticket waits for its players
		TicketPollInterval = 2, -- phase 2: lobby servers poll tickets for their searching players
		-- phase 2: reserved-server match record lifetime ((matchmaking 2026-10-20) was 1800: the match server reads and
		-- deletes it within seconds of booting; a restarted instance must not find it and replay the match)
		MatchRecordTtl = 300,
		ReconnectTtl = 900, -- phase 2: a disconnected player may be sent back to their match
		RosterWait = 20, -- phase 2 match place: wait this long for the roster before starting
		FoundHold = 3, -- QueueStatus stays "Found" this long before returning to "Idle" (in-server)
		DefaultTimeOfDay = "Day" :: TimeOfDay,
		FallbackMapId = "TidewaterPlaza", -- used when MapService cannot list maps yet ((2026-10-18) was TestArena, out of play)
		-- (matchmaking 2026-10-20; reference/matchmaking/build/CONTRACT.md)
		CompetitiveFill = COMPETITIVE_FILL, -- the Duels switch above ("Bots" | "BotsAfter" | "HumansOnly")
		TeleportDelay = 3.0, -- MATCH FOUND! -> TeleportAsync: covers the client's MATCH FOUND! / TELEPORTING... / wipe
		TeleportHold = 30, -- QueueStatus stays "Joining" this long (the teleport and its retries)
		TeleportRetries = 3, -- TeleportInitFailed retries (TeleportWatch) before the search starts again
		-- (audit 2026-11-13, round 4: server_match#7) how a match's reserved server is reserved and reached (TeleportAdapter;
		-- the Creator Hub marks ReserveServer, ReserveServerAsync and TeleportToPrivateServer deprecated):
		--   "AccessCode" (today's flow, the default and the rollback): ReserveServerAsync (ReserveServer its fallback) gives an
		--   access code and the server's PrivateServerId, which keys the match record; teleports set ReservedServerAccessCode.
		--   "ReservedServerId" (the recommended path): no reservation call; the lobby makes a GUID that keys the record and
		--   stands where the access code stood (tickets, reconnect records, open-match entries); every teleport there sets
		--   TeleportOptions.ReservedServerId to it and TeleportData carries it, for a match server whose PrivateServerId is
		--   not the GUID (MatchPlaceReceiver). Switch only after the live two-server test, restarting every server either way
		--   (a lobby on the other flow would read a ticket's handle wrongly).
		ReserveFlow = "AccessCode" :: "AccessCode" | "ReservedServerId",
		-- (audit 2026-11-14, round 6: server_match#37) true: the custom-lobby teleport and the reconnect teleport also go
		-- through TeleportWatch (a late TeleportInitFailed is retried; a reconnect while the match can still take a late
		-- arrival), and a match server's "ToLobby" send gives up (the rejoin kick) LobbyGiveUp (60 s) after it even when no
		-- failure was reported. false = today: those two teleports are sent directly, and the lobby kick starts only after a
		-- reported failure. Switch on only after the live two-player test.
		WatchAllTeleports = false,
		-- (audit 2026-11-14, round 8: Regions) true: a search meets searches of its own region first, and any region
		-- once the oldest search of its playlist has waited RegionWidenAfter s (MatchFormer.Form; the plan's "Regions"
		-- row: far-apart players get high ping in a shooter). A search's region is its leader's country (LocalizationService,
		-- looked up once per player in the background by QueueService) in RegionCountries; an unknown country matches any
		-- region. Arcade drop-ins into running matches ignore regions. false = today: no country is looked up and every
		-- search matches any other. Switch on only after the live two-region test.
		RegionFirst = false,
		RegionWidenAfter = 6, -- below RealPlayerWait (12 s): a real opponent from another region still comes before bots
		-- (audit 2026-11-14, round 8: Regions) region buckets by ISO 3166 country code (GetCountryRegionForPlayerAsync;
		-- not listed = unknown). The Middle East and Africa share EU: few players, usually closest to European servers.
		RegionCountries = {
			NA = "US CA MX GT BZ SV HN NI CR PA CU JM HT DO PR BS BB TT AG DM GD KN LC VC AI AW BM BQ CW KY MS SX TC VG VI "
				.. "BL MF GP MQ PM GL UM",
			SA = "BR AR CL CO PE VE EC BO PY UY GY SR GF FK GS",
			EU = "GB IE FR DE NL BE LU CH AT IT ES PT AD MC SM VA MT LI DK NO SE FI IS EE LV LT PL CZ SK HU SI HR BA RS ME "
				.. "MK AL XK GR BG RO MD UA BY RU CY TR GE AM AZ GI GG JE IM FO AX SJ "
				.. "AE SA QA KW BH OM YE IQ IR SY JO LB IL PS "
				.. "EG LY TN DZ MA EH SD SS ER ET DJ SO KE UG RW BI TZ CD CG CF CM GA GQ ST NG NE TD ML BF SN GM GW GN SL "
				.. "LR CI GH TG BJ MR CV AO ZM ZW MW MZ MG MU SC KM YT RE NA BW ZA LS SZ SH IO TF BV",
			AS = "CN JP KR KP TW HK MO MN SG MY ID TH VN PH KH LA MM BN TL IN PK BD LK NP BT MV AF KZ KG TJ TM UZ",
			OC = "AU NZ PG FJ SB VU NC PF WS TO KI FM MH PW NR TV CK NU GU MP AS WF TK NF PN CX CC HM",
		},
		SoloCooldown = 10, -- one solo launch per player per this many seconds
		ReturnDelay = 1, -- match server: seconds into Resetting before everyone goes back to a lobby
		LeaseRetry = 5, -- phase 2: a lobby server without a playlist's lease asks for it again after this
		EntryRefresh = 20, -- phase 2: a lobby server re-writes its published searches this often (Queue.EntryTtl)
		OpenMatchTtl = 30, -- arcade: an open match server's registry entry lives this long unless refreshed
		OpenMatchRefresh = 5, -- arcade: the match server refreshes its registry entry this often
		OpenMatchMinTimeLeft = 60, -- arcade: no late joiners once less than this is left on the match clock
		OpenMatchAdmitTtl = 45, -- arcade: a late joiner's seat is held this long for their teleport
		-- (2026-11-08, PartyUI round 2, plan D10) a party dropping into a running arcade match lands on one team (the
		-- registry remembers the party; the match server picks one team for all of it); false = each member is balanced
		-- alone, as before (the rollback)
		PartyDropInTogether = true,
		ArcadeGather = ARCADE_GATHER, -- arcade without join-in-progress: seconds a search gathers humans first
		-- (real players first 2026-11-06) seconds a search waits for another real player before bots fill in (the Duels
		-- under CompetitiveFill "RealFirst", the arcade cards under ArcadeRealPlayerFirst; Playlist.RealPlayerWait)
		RealPlayerWait = REAL_PLAYER_WAIT,
		ArcadeRealPlayerFirst = ARCADE_REAL_PLAYER_FIRST,
		-- match server: Intro starts no sooner than this many seconds after the match was formed (record.CreatedAt):
		-- MatchService's Loading is stretched (the map loads, spawns wait), so the arrival screen (SentAt + 9.7 s at the
		-- earliest; SentAt = formation + ticket poll <= 2 s + TeleportDelay 3 s) can open the opening loadout frame,
		-- which locks 0.5 s before Loading ends (MatchPhase "Loading" + PhaseEndsAt)
		PrematchHold = 21,
		PrematchHoldMax = 20, -- the stretched Loading never lasts longer than this
		-- (2026-11-08, user: "when a player first loads into the round they have 10 seconds till the round starts") once every
		-- player here has loaded in (their arrival screen revealed: MatchLoadedIn) the match counts RoundCountdown s on the
		-- loadout screen, then the round starts. RoundCountdownWait: a player not in after this many seconds no longer holds
		-- the others up. RoundCountdownLead: Intro comes this long after the count reaches 0 (EquipController.PrematchLead:
		-- the loadout locks at 0). RoundCountdown = 0: no countdown, PrematchHold as before (the rollback)
		RoundCountdown = 10,
		RoundCountdownWait = 20,
		RoundCountdownLead = 0.5,
	},

	--[[
		(map voting 2026-10-22, mv-match; reference/map_voting/PLAN.md §2 / §5, D1 / D5 / D18 / D22, build/CONTRACT.md
		"Match servers") The arcade match servers (the QuickCaptureTheFlag / QuickTeamDeathmatch / QuickFreeForAll
		playlists: QuickPlay with MaxHumans) vote after each match and play the next match ON THE SAME SERVER: after the
		round-end show (20.35 s) the vote opens for RotationConfig.VoteDuration (10 s; MatchService's Results lasts 30.35 s
		there), one card per VoteModes mode on an arcade map that hosts it; the winner's mode + map start here, the same
		players stay (bots refill for the new mode) and the server's open-match entry follows the winning mode. Players
		leave with the show's LOBBY (RETURNING TO LOBBY, then the trip back LeaveLead s later) or QUIT MATCH as before.
		Duels never vote. Code: MatchmakingService.MatchVote + MatchPlaceReceiver; client MatchTripController (the
		ReplicatedStorage attribute MatchNextVote = true on such a server).
	]]
	Arcade = {
		-- the switch; false = every arcade server sends everyone back to a lobby after the show (as before 2026-10-22)
		NextMatchVote = true,
		-- the cards, in this order (D18): CTF · TDM · FFA; a mode with no arcade playlist or no map is left out
		VoteModes = { "CaptureTheFlag", "TeamDeathmatch", "FreeForAll" },
		-- D5: the mode just played keeps its map, tagged REPLAY!; false = that mode's map is drawn like the others'
		VoteReplay = true,
		-- the show's LOBBY on a vote server: the client shows RETURNING TO LOBBY (MatchTripController.ReturnLead, 1.6 s)
		-- and the server sends that player back this many seconds later
		LeaveLead = 1.6,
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
		-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the failed-join bucket (a rejoin used to reset it): it
		-- refills by time; full buckets of players who left are dropped. false = the old reset on leave
		KeepJoinAttemptsOnLeave = true,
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
			Duel = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 }, -- (matchmaking 2026-10-20) 1v1-4v4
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
