SRC = "../before/QueueConfig.lua"
OUT = "../after/QueueConfig.lua"

EDITS = [
    # header: the matchmaking build
    (
        """	Owner: Chat 21. Reference: Documentation/Reference/INKWAVE_Systems.md §10.3-§10.4, §11.3, §11.7.
]]""",
        """	Owner: Chat 21. Reference: Documentation/Reference/INKWAVE_Systems.md §10.3-§10.4, §11.3, §11.7.
	(matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) Duels 1v1-4v4 on the starter maps under one
	competitive fill switch (COMPETITIVE_FILL), the arcade drop-in playlists (CTF / TDM / FFA: at most 4 humans per
	match server, bots fill the rest, late joiners take a bot's seat), the Solo flag (DevSolo) and the teleport timings.
]]""",
    ),
    # Playlist type: Solo, MaxHumans, JoinInProgress
    (
        """	Ranked: boolean?, -- (Chat 22) true for Kind "Ranked" playlists
}""",
        """	Ranked: boolean?, -- (Chat 22) true for Kind "Ranked" playlists
	-- (matchmaking 2026-10-20) one human vs bots: never searched or published to the shared queue; the player's own
	-- lobby server reserves a match server and teleports them at once (Matchmaking.SoloCooldown per player)
	Solo: boolean?,
	-- (matchmaking 2026-10-20) arcade drop-in: at most this many humans per match server (bots fill the rest of
	-- MaxPlayers); nil = MaxPlayers
	MaxHumans: number?,
	-- (matchmaking 2026-10-20) arcade drop-in: a search is first sent into an open match server of this playlist
	-- (MatchmakingService.OpenMatches; the late joiner takes a bot's seat), else a new match server starts
	JoinInProgress: boolean?,
}""",
    ),
    # the switches + the duel / arcade expansions
    (
        """local DUEL_EXPANSION: { SearchStage } = {
	{ After = 0, MinHumansFraction = 1 },
	{ After = 20, MinHumansFraction = 0 },
}
""",
        """local DUEL_EXPANSION: { SearchStage } = {
	{ After = 0, MinHumansFraction = 1 },
	{ After = 20, MinHumansFraction = 0 },
}

--[[
	(matchmaking 2026-10-20) How the competitive Duels (1v1-4v4) fill, one switch for all four (CONTRACT.md):
	  "Bots"        now (the user: "just bots for right now"): a search starts at once and bots take every empty
	                seat; two humans searching in the same second still meet.
	  "BotsAfter"   plan D4: humans only for 20 s (DUEL_EXPANSION), then ADDING BOTS... and bots fill.
	  "HumansOnly"  later: no bots, a full lobby of humans (the search waits up to Queue.MaxSearchTime).
	Matchmaking.CompetitiveFill repeats it for the client (the banner shows ADDING BOTS... only for "BotsAfter").
]]
local COMPETITIVE_FILL: "Bots" | "BotsAfter" | "HumansOnly" = "Bots"

local DUEL_FILL_EXPANSION: { SearchStage } = if COMPETITIVE_FILL == "Bots"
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

local ARCADE_EXPANSION: { SearchStage } = if ARCADE_JOIN_IN_PROGRESS
	then { { After = 0, MinHumansFraction = 0 } }
	else { { After = 0, MinHumansFraction = 1 }, { After = ARCADE_GATHER, MinHumansFraction = 0 } }
""",
    ),
    # duel + arcade helpers, after rankedPlaylist
    (
        """		SearchExpansion = { { After = 0, MinHumansFraction = 1 } },
		Order = order,
		Ranked = true,
	}
end
""",
        """		SearchExpansion = { { After = 0, MinHumansFraction = 1 } },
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
	return playlist
end

-- (matchmaking 2026-10-20) An arcade drop-in playlist: bot-filled, at most ARCADE_MAX_HUMANS humans per server.
local function arcadePlaylist(playlist: Playlist): Playlist
	playlist.MaxHumans = ARCADE_MAX_HUMANS
	playlist.JoinInProgress = ARCADE_JOIN_IN_PROGRESS
	playlist.SearchExpansion = ARCADE_EXPANSION
	return playlist
end
""",
    ),
    # arcade playlists
    (
        """	QuickTeamDeathmatch = teamPlaylist(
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
	QuickFreeForAll = freeForAllPlaylist("QuickFreeForAll", "Free-for-all", "FreeForAll", 4),""",
        """	-- (matchmaking 2026-10-20) TDM / CTF / FFA are the Gamemodes screen's arcade cards: drop-in, <= 4 humans a server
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
	QuickFreeForAll = arcadePlaylist(freeForAllPlaylist("QuickFreeForAll", "Free-for-all", "FreeForAll", 4)),""",
    ),
    # duels 1v1-4v4 + DevSolo
    (
        """	Duels1v1 = teamPlaylist("Duels1v1", "Duels 1v1", "Duels", "Duel", 1, 1, 6, DUEL_EXPANSION),
	Duels2v2 = teamPlaylist("Duels2v2", "Duels 2v2", "Duels", "Duel", 2, 2, 7, DUEL_EXPANSION),
""",
        """	-- (matchmaking 2026-10-20) the Gamemodes screen's 1v1 / 2v2 / 3v3 / 4v4 cards, each on its starter map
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
""",
    ),
    # Deployment: Places
    (
        """	Deployment = {
		Mode = "SinglePlace" :: "SinglePlace" | "LobbyAndMatch",
		MatchPlaceId = 0, -- phase 2: place that hosts reserved match servers
		LobbyPlaceId = 0, -- phase 2: place players return to after a match""",
        """	Deployment = {
		Mode = "SinglePlace" :: "SinglePlace" | "LobbyAndMatch",
		-- (matchmaking 2026-10-20) "Same": lobby and match servers are servers of THIS place (reserved servers host the
		-- matches; Deployment resolves the place id at runtime); "Split": the two place ids below (read only then)
		Places = "Same" :: "Same" | "Split",
		MatchPlaceId = 0, -- phase 2 "Split": place that hosts reserved match servers
		LobbyPlaceId = 0, -- phase 2 "Split": place players return to after a match""",
    ),
    # Matchmaking: record ttl + the new timings
    (
        """		MatchRecordTtl = 1800, -- phase 2: reserved-server match record lifetime""",
        """		-- phase 2: reserved-server match record lifetime ((matchmaking 2026-10-20) was 1800: the match server reads and
		-- deletes it within seconds of booting; a restarted instance must not find it and replay the match)
		MatchRecordTtl = 300,""",
    ),
    (
        """		FallbackMapId = "TidewaterPlaza", -- used when MapService cannot list maps yet ((2026-10-18) was TestArena, out of play)
	},""",
        """		FallbackMapId = "TidewaterPlaza", -- used when MapService cannot list maps yet ((2026-10-18) was TestArena, out of play)
		-- (matchmaking 2026-10-20; reference/matchmaking/build/CONTRACT.md)
		CompetitiveFill = COMPETITIVE_FILL, -- the Duels switch above ("Bots" | "BotsAfter" | "HumansOnly")
		TeleportDelay = 3.0, -- MATCH FOUND! -> TeleportAsync: covers the client's MATCH FOUND! / TELEPORTING... / wipe
		TeleportHold = 30, -- QueueStatus stays "Joining" this long (the teleport and its retries)
		TeleportRetries = 3, -- TeleportInitFailed retries (TeleportWatch) before the search starts again
		SoloCooldown = 10, -- one solo launch per player per this many seconds
		ReturnDelay = 1, -- match server: seconds into Resetting before everyone goes back to a lobby
		LeaseRetry = 5, -- phase 2: a lobby server without a playlist's lease asks for it again after this
		EntryRefresh = 20, -- phase 2: a lobby server re-writes its published searches this often (Queue.EntryTtl)
		OpenMatchTtl = 30, -- arcade: an open match server's registry entry lives this long unless refreshed
		OpenMatchRefresh = 5, -- arcade: the match server refreshes its registry entry this often
		OpenMatchMinTimeLeft = 60, -- arcade: no late joiners once less than this is left on the match clock
		OpenMatchAdmitTtl = 45, -- arcade: a late joiner's seat is held this long for their teleport
		ArcadeGather = ARCADE_GATHER, -- arcade without join-in-progress: seconds a search gathers humans first
	},""",
    ),
    # Custom.ModeLimits.Duel up to 4 a side
    (
        """			Duel = { TeamCount = 2, MaxPerTeam = 2, MaxPlayers = 4 },""",
        """			Duel = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 }, -- (matchmaking 2026-10-20) 1v1-4v4""",
    ),
]
