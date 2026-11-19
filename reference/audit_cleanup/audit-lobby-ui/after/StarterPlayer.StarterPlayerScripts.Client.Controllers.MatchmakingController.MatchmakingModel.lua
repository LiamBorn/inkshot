--!strict
--[[
	MatchmakingController.MatchmakingModel (2026-10-20, matchmaking build, banner session; reference/matchmaking/PLAN.md
	§2 / §4, notes/mm-lobby.md B1-B12, build/CONTRACT.md; record build/banner/CHANGES.md) — the matchmaking banner's
	state, pure. MatchmakingController feeds it what the player asked (join / leave), what QueueService answered
	(QueueStatus) and what MatchmakingService announced (MatchFound), steps it with the clock and draws its view with the
	Banner binder. The pure logic of the old menus' QueueModel / PlaylistModel (UIController.Menus.Model) is copied here
	(not required across controllers), with the matchmaking build's new states and reasons.

	States (MatchmakingController:GetState().State, CONTRACT "Client APIs"):
	  Idle         nothing running: no banner
	  Requesting   RequestJoinQueue sent, no answer yet (the banner lands on the answer)
	  Searching    QueueStatus Searching: MATCHMAKING..., the clock counts from SearchStartedAt (server time)
	  AddingBots   still searching past the playlist's last search stage; only with QueueConfig.Matchmaking
	               CompetitiveFill = "BotsAfter" on a Duels playlist (CONTRACT: "Bots" starts at once, "HumansOnly" never);
	               (2026-11-06) or past a playlist's RealPlayerWait (the Duels under "RealFirst", the arcade cards)
	  Starting     a Solo playlist (Playlist.Solo = true, D5): SOLO · STARTING..., no search, no clock
	  Found        MATCH FOUND! (QueueStatus Found / Joining, or MatchFound): a formed match can't be cancelled
	  Teleporting  TELEPORTING..., FoundToTeleport (1.2) s after MATCH FOUND! (PLAN §2.4); a Solo match goes here
	               straight from STARTING... (at least SoloStart s after the banner landed)
	  Cancelled    the search ended: CANCELLED (the ✖) or a short reason line (refused / ended by the server), red;
	               Idle again once the banner has dried (CancelHold / NoteHold + DryTime)
	Teleport phases after MATCH FOUND! (Model.Teleport): "Joining" (QueueStatus Joining), "Retry" (Joining + Reason
	TeleportRetry), "Failed" (Searching + Reason TeleportFailed: back to searching with the original SearchStartedAt).
	Times: `now` = real seconds (os.clock), `serverNow` = server time (workspace:GetServerTimeNow()).
	Owner: matchmaking build, banner session (mm-banner), 2026-10-20.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Format = require(ReplicatedStorage.Shared.Utilities.Format) :: any -- (2026-11-13, audit Modular) the clock's owner

export type StateName = "Idle" | "Requesting" | "Searching" | "AddingBots" | "Starting" | "Found" | "Teleporting" | "Cancelled"
export type TeleportPhase = "Joining" | "Retry" | "Failed"

export type Found = {
	MatchId: string?,
	ModeId: string?,
	MapId: string?,
	Teleporting: boolean?,
	QueueId: string?,
	TeamSize: number?,
	JoinInProgress: boolean?,
}

export type Model = {
	State: StateName,
	QueueId: string?, -- the playlist on the banner
	Solo: boolean,
	StartedAt: number?, -- server time the search started (QueueStatus.SearchStartedAt)
	Frozen: number?, -- the clock stopped at this many seconds (MATCH FOUND!, CANCELLED)
	Since: number, -- real s of the last State change
	Requested: { QueueId: string, At: number }?, -- a join in flight
	LeaveAt: number?, -- a leave in flight (real s): a stale Searching for the left queue is ignored meanwhile
	Found: Found?, -- the MatchFound payload
	FoundAt: number?, -- real s of MATCH FOUND! (Solo: of the MatchFound)
	Teleport: TeleportPhase?,
	Reason: string?, -- the latest reason (a refusal or an ended search)
	Note: string?, -- the short red banner line for that reason (nil = CANCELLED or nothing)
}

export type OutcomeKind =
	"Requested"
	| "Started"
	| "Switched"
	| "Refused"
	| "Cancelled"
	| "Ended"
	| "AddingBots"
	| "Found"
	| "Teleporting"
	| "Joining"
	| "Retry"
	| "TeleportFailed"
	| "Done"
	| "Gone"
	| "TimedOut" -- (2026-11-12, audit client_ui_lobby#7) TELEPORTING... with no word from the server: back to Idle
	| "LeaveAgain" -- (2026-11-12, audit client_ui_lobby#10) the leave was not confirmed: the controller sends it again

export type Outcome = {
	Kind: OutcomeKind,
	QueueId: string?,
	Reason: string?,
	From: string?, -- Switched: the playlist searched before
	Land: boolean?, -- the banner was not up yet: it lands first
}

export type Color = "Grey" | "Lime" | "Red"

export type View = {
	State: StateName,
	Visible: boolean, -- the banner is up (or drying away)
	Mode: string, -- "1V1", "TDM", "SOLO" ...
	Status: string, -- "MATCHMAKING..." ...
	Color: Color,
	Seconds: number,
	Timer: string, -- m:ss
	Frozen: boolean,
	CanCancel: boolean,
}

export type Public = { State: StateName, QueueId: string?, StartedAt: number?, Reason: string? }

local Model = {}

Model.RequestTimeout = 6 -- s without an answer before a request is dropped (QueueModel)
Model.FoundToTeleport = 1.2 -- s from MATCH FOUND! to TELEPORTING... (PLAN §2.4, B8)
Model.SoloStart = 1.1 -- least s of SOLO · STARTING... (the land is at rest by 0.92 s; mm_solo: 1.13 s)
Model.CancelHold = 0.85 -- s CANCELLED shows before the banner dries (B4)
Model.NoteHold = 2.2 -- s a reason line shows before the banner dries
Model.AgainHold = 2.5 -- s "SEARCHING AGAIN..." shows after a failed teleport, then MATCHMAKING...
Model.DryTime = 0.32 -- s the banner takes to dry (InkSplat dry at x2)
-- (2026-11-12, audit client_ui_lobby#7) s in TELEPORTING... without a word from the server (a lost QueueStatus) before
-- the client gives up: the player sat behind the teleport screen and every Join was refused as "InMatch"
Model.TeleportWatchdog = 30

Model.Colors = table.freeze({
	Grey = Color3.fromRGB(140, 143, 156), -- the Figma Status grey #8C8F9C
	Lime = Color3.fromRGB(178, 240, 44), -- the lobby's lime #B2F02C (found / teleporting)
	Red = Color3.fromRGB(255, 80, 64), -- #FF5040 (cancelled / reasons)
} :: { [string]: Color3 })

Model.Status = table.freeze({
	Requesting = "MATCHMAKING...",
	Searching = "MATCHMAKING...",
	AddingBots = "ADDING BOTS...",
	Starting = "STARTING...",
	Found = "MATCH FOUND!",
	Teleporting = "TELEPORTING...",
	Cancelled = "CANCELLED",
	Again = "SEARCHING AGAIN...",
} :: { [string]: string })

-- the short mode names on the banner for queue playlists that aren't Duels (CONTRACT: Quick* -> the mode's short name)
Model.ModeShort = table.freeze({
	TeamDeathmatch = "TDM",
	CaptureTheFlag = "CTF",
	FreeForAll = "FFA",
	TurfWar = "TURF",
	GunGame = "GUN GAME",
	Dummy = "DEV",
} :: { [string]: string })

-- (Chat 27B) reasons that describe a transition, not an outcome: the old search of a player who queued again ends with
-- "Requeued" right before the new search's Searching status
local TRANSIENT: { [string]: boolean } = { Requeued = true }

-- Friendly text for every QueueStatus.Reason (PlaylistModel's, plus the matchmaking build's new ones)
local REASON_TEXT: { [string]: string } = {
	ModeUnavailable = "This mode isn't available yet",
	NoMapForMode = "No stage can host this mode yet",
	PlaylistUnavailable = "This playlist isn't available",
	NotQueueable = "This playlist can't be queued",
	UnknownQueue = "Unknown playlist",
	InvalidQueue = "Unknown playlist",
	MatchmakingUnavailable = "Matchmaking is offline right now",
	NotLeader = "Only your party leader can start a search",
	NotInParty = "You're not in that party",
	PartyTooLarge = "Your party is too big for this playlist",
	PartyNotReady = "Everyone in your party has to be ready",
	MemberUnavailable = "A party member can't queue right now",
	InCustomLobby = "Leave your private room first",
	InMatch = "Finish your match first",
	NotEligible = "You can't search for a match right now",
	AlreadyQueued = "You're already searching",
	NotQueued = "You're not searching",
	SearchTimeout = "No match found in time — try again",
	Left = "The search was cancelled",
	MemberLeft = "A party member left — search cancelled",
	PartyChanged = "Your party changed — search cancelled",
	JoinedParty = "You joined a party — search cancelled",
	QueueUnavailable = "Matchmaking is busy — try again",
	JoinCheckFailed = "Couldn't start the search — try again",
	RankedNotLoaded = "Ranked data is still loading",
	RankedPenalty = "Ranked is locked after leaving a ranked match",
	RankedLevel = "Your level is too low for ranked yet",
	RankedRestricted = "Ranked is unavailable for this account right now",
	RankSpread = "Party ranks are too far apart for ranked",
	RankedUnavailable = "Ranked is unavailable",
	-- (2026-10-20, matchmaking build; CONTRACT "Status sequence") the new reasons
	RotationRunning = "Matchmaking is off on this server",
	InRound = "Leave the round first",
	Deployed = "You joined the round — search cancelled",
	MatchServer = "Matchmaking is off during a match",
	Cooldown = "Wait a moment before searching again",
	TeleportRetry = "Teleport failed, retrying...",
	TeleportFailed = "Couldn't join, searching again",
	Full = "That match is full",
	-- (mm-srv, 2026-10-20) a Solo launch that failed passes the launcher's reason
	ReserveFailed = "Couldn't start a match server — try again",
	RecordFailed = "Couldn't start the match — try again",
	NoMatchPlace = "Matches aren't set up on this game yet",
	-- client-side / catch-all
	InvalidPayload = "Couldn't start the search",
	NoResponse = "The server didn't answer — try again",
	Refused = "Couldn't start the search",
}

-- The short line the banner's status shows (red) when a search is refused or ended; nil = "CANCELLED" (or nothing new)
local NOTE_TEXT: { [string]: string } = {
	ModeUnavailable = "MODE NOT READY",
	NoMapForMode = "NO MAP YET",
	PlaylistUnavailable = "NOT AVAILABLE",
	NotQueueable = "NOT AVAILABLE",
	UnknownQueue = "NOT AVAILABLE",
	InvalidQueue = "NOT AVAILABLE",
	MatchmakingUnavailable = "MATCHMAKING OFF",
	RotationRunning = "MATCHMAKING OFF",
	NotLeader = "LEADER ONLY",
	NotInParty = "NOT IN PARTY",
	PartyTooLarge = "PARTY TOO BIG",
	PartyNotReady = "PARTY NOT READY",
	MemberUnavailable = "PARTY BUSY",
	InCustomLobby = "LEAVE YOUR ROOM",
	InMatch = "IN A MATCH",
	InRound = "LEAVE THE ROUND",
	MatchServer = "MATCHMAKING OFF",
	NotEligible = "CAN'T SEARCH NOW",
	Cooldown = "WAIT A MOMENT",
	Full = "MATCH FULL",
	ReserveFailed = "COULDN'T START",
	RecordFailed = "COULDN'T START",
	NoMatchPlace = "MATCHMAKING OFF",
	SearchTimeout = "NO MATCH FOUND",
	MemberLeft = "PARTY LEFT",
	PartyChanged = "PARTY CHANGED",
	JoinedParty = "JOINED A PARTY",
	QueueUnavailable = "MATCHMAKING BUSY",
	JoinCheckFailed = "TRY AGAIN",
	RankedNotLoaded = "RANKED LOADING",
	RankedPenalty = "RANKED LOCKED",
	RankedLevel = "LEVEL TOO LOW",
	RankedRestricted = "RANKED LOCKED",
	RankSpread = "RANKS TOO FAR",
	RankedUnavailable = "RANKED OFF",
	InvalidPayload = "TRY AGAIN",
	NoResponse = "NO ANSWER",
	Refused = "TRY AGAIN",
}

-- Reasons the player needs no line for: the banner just says CANCELLED (or nothing changes)
local SILENT: { [string]: boolean } = {
	Requeued = true,
	Left = true,
	Deployed = true,
	AlreadyQueued = true,
	NotQueued = true,
}

------------------------------------------------------------------------------------------------
-- Text and playlists
------------------------------------------------------------------------------------------------

-- (2026-11-08, PartyUI round 2, D26; PLAN M17) the small line under the bar: "PARTY · N PLAYERS" while a party of 2+ has a
-- search (or its match) on the bar; nil = no line (no party; a Solo start; the bar is leaving)
Model.PartyLineText = "PARTY \u{B7} %d PLAYERS"
local PARTY_LINE: { [string]: boolean } = { Searching = true, AddingBots = true, Found = true, Teleporting = true }
function Model.partyLine(state: string?, partySize: number?): string?
	if type(state) ~= "string" or not PARTY_LINE[state] or type(partySize) ~= "number" or partySize < 2 then
		return nil
	end
	return string.format(Model.PartyLineText, partySize)
end

function Model.clock(seconds: number): string
	return Format.clock(seconds) -- (audit Modular) Shared.Utilities.Format, the same "m:ss"
end

function Model.reasonText(reason: string?): string
	if reason == nil then
		return REASON_TEXT.Refused
	end
	return REASON_TEXT[reason] or REASON_TEXT.Refused
end

-- The banner's short line for a reason, or nil when it shows none (silent reasons: CANCELLED)
function Model.noteText(reason: string?): string?
	if reason == nil then
		return NOTE_TEXT.Refused
	end
	if SILENT[reason] then
		return nil
	end
	return NOTE_TEXT[reason] or NOTE_TEXT.Refused
end

function Model.isSilent(reason: string?): boolean
	return reason ~= nil and SILENT[reason] == true
end

function Model.isTransient(reason: string?): boolean
	return reason ~= nil and TRANSIENT[reason] == true
end

-- Every reason with its own text (specs check the server's reasons against it).
function Model.knownReasons(): { [string]: string }
	return table.clone(REASON_TEXT)
end

local function configOf(config: any?): any
	return config or QueueConfig
end

function Model.playlist(queueId: string?, config: any?): any
	if type(queueId) ~= "string" then
		return nil
	end
	local playlists = configOf(config).Playlists
	return if playlists ~= nil then playlists[queueId] else nil
end

-- A queue the banner can search: a known, queueable playlist (Studio-only ones only in Studio, which the caller says).
function Model.canQueue(queueId: string?, studio: boolean, config: any?): boolean
	local playlist = Model.playlist(queueId, config)
	if playlist == nil or playlist.Queueable ~= true then
		return false
	end
	return playlist.StudioOnly ~= true or studio
end

function Model.isSolo(queueId: string?, config: any?): boolean
	local playlist = Model.playlist(queueId, config)
	return playlist ~= nil and playlist.Solo == true
end

-- The banner's mode text: Duels -> "1V1" ... "4V4", a Solo playlist -> "SOLO", other playlists -> the mode's short name
-- (TDM / CTF / FFA), else "NVN" from the team size, else the playlist's name.
function Model.modeLabel(queueId: string?, config: any?): string
	local playlist = Model.playlist(queueId, config)
	if playlist == nil then
		return "MATCH"
	end
	if playlist.Solo == true then
		return "SOLO"
	end
	local size = tonumber(playlist.TeamSize) or 0
	if (playlist.Kind == "Duels" or playlist.ModeId == "Duel") and size > 0 then
		return string.format("%dV%d", size, size)
	end
	local short = Model.ModeShort[playlist.ModeId or ""]
	if short ~= nil then
		return short
	end
	if (tonumber(playlist.TeamCount) or 0) == 2 and size > 0 then
		return string.format("%dV%d", size, size)
	end
	return string.upper(tostring(playlist.DisplayName or queueId))
end

-- Seconds of searching after which the banner reads ADDING BOTS... (B6), or nil. Only with CompetitiveFill "BotsAfter"
-- (CONTRACT: "Bots" starts at once, "HumansOnly" never fills), on a Duels playlist: its last SearchExpansion stage
-- that lets bots fill (MinHumansFraction 0). (real players first 2026-11-06) A playlist with RealPlayerWait (the Duels
-- under "RealFirst", the arcade cards) reads it once that wait for a real opponent has run out.
function Model.botsAfter(queueId: string?, config: any?): number?
	local cfg = configOf(config)
	local waiting = Model.playlist(queueId, cfg)
	if waiting ~= nil and waiting.Solo ~= true and waiting.BotFill ~= false then
		local wait = waiting.RealPlayerWait
		if type(wait) == "number" and wait > 0 and wait < math.huge then
			return wait
		end
	end
	local matchmaking = cfg.Matchmaking
	local fill = if type(matchmaking) == "table" then matchmaking.CompetitiveFill else nil
	if fill ~= "BotsAfter" then
		return nil
	end
	local playlist = Model.playlist(queueId, cfg)
	if playlist == nil or playlist.Kind ~= "Duels" or playlist.Solo == true then
		return nil
	end
	local after: number? = nil
	for _, stage in playlist.SearchExpansion or {} do
		if type(stage) == "table" and stage.MinHumansFraction == 0 and type(stage.After) == "number" then
			after = stage.After
		end
	end
	return if after ~= nil and after > 0 then after else nil
end

------------------------------------------------------------------------------------------------
-- The state
------------------------------------------------------------------------------------------------

function Model.new(): Model
	return {
		State = "Idle",
		QueueId = nil,
		Solo = false,
		StartedAt = nil,
		Frozen = nil,
		Since = 0,
		Requested = nil,
		LeaveAt = nil,
		Found = nil,
		FoundAt = nil,
		Teleport = nil,
		Reason = nil,
		Note = nil,
	}
end

-- Whole seconds on the banner's clock.
function Model.seconds(m: Model, serverNow: number): number
	if m.Frozen ~= nil then
		return m.Frozen
	end
	if m.Solo or m.StartedAt == nil then
		return 0
	end
	return math.max(0, math.floor(serverNow - (m.StartedAt :: number) + 1e-6))
end

local function set(m: Model, state: StateName, now: number)
	m.State = state
	m.Since = now
end

local function searching(m: Model): boolean
	return m.State == "Searching" or m.State == "AddingBots" or m.State == "Starting"
end

local function bannerUp(m: Model): boolean
	return m.State ~= "Idle" and m.State ~= "Requesting"
end

local function clearMatch(m: Model)
	m.Found = nil
	m.FoundAt = nil
	m.Teleport = nil
	m.Frozen = nil
end

-- The player asked to search `queueId` (the controller has checked it can be queued). nil = nothing to send (that
-- search is already running); Requested = send RequestJoinQueue. A match already found can't be swapped (Refused).
function Model.join(m: Model, queueId: string, now: number, config: any?): Outcome?
	if (m.State == "Found" or m.State == "Teleporting") or (m.State == "Starting" and m.FoundAt ~= nil) then
		return { Kind = "Refused", QueueId = queueId, Reason = "InMatch" }
	end
	if searching(m) and m.QueueId == queueId then
		return nil
	end
	m.Requested = { QueueId = queueId, At = now }
	if not searching(m) then
		-- from Idle / Requesting / Cancelled: the banner lands on the server's answer (a switch keeps the old search
		-- on the banner until the server confirms the new one)
		m.QueueId = queueId
		m.Solo = Model.isSolo(queueId, config)
		m.StartedAt = nil
		m.LeaveAt = nil
		m.Reason = nil
		m.Note = nil
		clearMatch(m)
		set(m, "Requesting", now)
	end
	return { Kind = "Requested", QueueId = queueId }
end

-- A join the client refuses itself (an unknown / non-queueable playlist, mm-gm's cards rely on the banner saying why):
-- with nothing else on the banner it lands with the reason line (red) and dries, like a server refusal. nil = a search or
-- a match is on the banner (left alone).
function Model.refuseLocal(m: Model, queueId: string, reason: string, now: number): Outcome?
	if m.State ~= "Idle" and m.State ~= "Cancelled" then
		return nil
	end
	m.QueueId = queueId
	m.Solo = false
	m.StartedAt = nil
	m.Requested = nil
	m.LeaveAt = nil
	clearMatch(m)
	m.Reason = reason
	m.Note = Model.noteText(reason)
	m.Frozen = 0
	set(m, "Cancelled", now)
	return { Kind = "Refused", QueueId = queueId, Reason = reason, Land = true }
end

-- The ✖ (or :Leave): the search is cancelled at once on the banner (B4); RequestLeaveQueue goes to the server. nil =
-- nothing to cancel (no search, or a match already formed).
function Model.leave(m: Model, now: number, serverNow: number): Outcome?
	if m.State == "Requesting" or m.State == "Searching" or m.State == "AddingBots" or (m.State == "Starting" and m.FoundAt == nil) then
		m.Frozen = Model.seconds(m, serverNow)
		m.Requested = nil
		m.LeaveAt = now
		m.Reason = "Left"
		m.Note = nil
		set(m, "Cancelled", now)
		return { Kind = "Cancelled", QueueId = m.QueueId, Reason = "Left" }
	end
	return nil
end

-- MATCH FOUND! (or, for Solo, the start of the teleport); `land` = the banner was not up yet.
local function found(m: Model, now: number, serverNow: number, land: boolean): Outcome
	m.Requested = nil
	m.LeaveAt = nil
	m.Reason = nil
	m.Note = nil
	m.FoundAt = now
	if m.Solo then
		if m.State ~= "Starting" then
			set(m, "Starting", now)
		end
		return { Kind = "Found", QueueId = m.QueueId, Land = land }
	end
	m.Frozen = Model.seconds(m, serverNow)
	set(m, "Found", now)
	return { Kind = "Found", QueueId = m.QueueId, Land = land }
end

-- A QueueStatus { State, QueueId?, SearchStartedAt?, Reason? } arrived. Returns what it meant for the banner.
function Model.status(m: Model, status: any, now: number, serverNow: number, config: any?): Outcome?
	if type(status) ~= "table" or type(status.State) ~= "string" then
		return nil
	end
	local state = status.State
	local reason = if type(status.Reason) == "string" then status.Reason else nil
	local queueId = if type(status.QueueId) == "string" then status.QueueId else nil
	local startedAt = if type(status.SearchStartedAt) == "number" then status.SearchStartedAt else nil
	local requested = m.Requested
	if state == "Searching" then
		-- a leave in flight: a Searching for the queue that was just left is stale
		if m.State == "Cancelled" and m.LeaveAt ~= nil and (queueId == nil or queueId == m.QueueId) then
			return nil
		end
		if reason == "TeleportFailed" then
			-- back to searching with the original start time (PLAN §2: "Couldn't join, searching again")
			local land = not bannerUp(m)
			m.QueueId = queueId or m.QueueId
			m.Solo = Model.isSolo(m.QueueId, config)
			m.StartedAt = startedAt or m.StartedAt
			m.Requested = nil
			m.LeaveAt = nil
			m.Found = nil
			m.FoundAt = nil
			m.Frozen = nil
			m.Teleport = "Failed"
			m.Reason = reason
			m.Note = nil
			set(m, if m.Solo then "Starting" else "Searching", now)
			return { Kind = "TeleportFailed", QueueId = m.QueueId, Reason = reason, Land = land }
		end
		-- (QueueModel) a request for another playlist refused while an older search keeps running
		if requested ~= nil and reason ~= nil and not TRANSIENT[reason] and queueId ~= nil and queueId ~= requested.QueueId and searching(m) then
			m.Requested = nil
			m.Reason = reason
			return { Kind = "Refused", QueueId = requested.QueueId, Reason = reason }
		end
		local was = m.State
		local before = m.QueueId
		m.Requested = nil
		m.LeaveAt = nil
		m.QueueId = queueId or (if requested ~= nil then requested.QueueId else nil) or m.QueueId
		if was == "Searching" or was == "AddingBots" then
			if before ~= m.QueueId then
				-- B10: one request switched the search (the server cancelled the old one, "Requeued")
				m.Solo = Model.isSolo(m.QueueId, config)
				m.StartedAt = startedAt
				clearMatch(m)
				m.Reason = nil
				m.Note = nil
				set(m, if m.Solo then "Starting" else "Searching", now)
				return { Kind = "Switched", QueueId = m.QueueId, From = before }
			end
			if startedAt ~= nil then
				m.StartedAt = startedAt
			end
			return nil -- a refresh
		end
		if was == "Starting" and before == m.QueueId then
			return nil -- a Solo start the server reports as a short search
		end
		-- from Idle / Requesting / Cancelled / Found: the banner lands (B1)
		m.Solo = Model.isSolo(m.QueueId, config)
		m.StartedAt = startedAt
		clearMatch(m)
		m.Reason = nil
		m.Note = nil
		set(m, if m.Solo then "Starting" else "Searching", now)
		return { Kind = "Started", QueueId = m.QueueId, Land = true }
	elseif state == "Found" or state == "Joining" then
		if queueId ~= nil then
			m.QueueId = queueId
		end
		if m.State == "Teleporting" then
			m.Since = now -- (audit client_ui_lobby#7) the server still has the match: the watchdog starts again
		end
		if m.QueueId ~= nil and m.State ~= "Found" and m.State ~= "Teleporting" and m.State ~= "Starting" then
			m.Solo = Model.isSolo(m.QueueId, config)
		end
		local out: Outcome? = nil
		if m.FoundAt == nil or not (m.State == "Found" or m.State == "Teleporting" or m.State == "Starting") then
			out = found(m, now, serverNow, not bannerUp(m) or m.State == "Cancelled")
		end
		if state == "Joining" then
			local phase: TeleportPhase = if reason == "TeleportRetry" then "Retry" else "Joining"
			if m.Teleport ~= phase then
				m.Teleport = phase
				if out == nil then
					return { Kind = phase, QueueId = m.QueueId, Reason = reason }
				end
			end
		end
		return out
	end
	-- Idle
	if reason ~= nil and TRANSIENT[reason] then
		return nil -- the next status (Searching) says where the player is
	end
	local was = m.State
	if was == "Requesting" and reason == "Left" then
		return nil -- the confirmation of a leave sent before this request (✖, then the card again): not a refusal
	end
	m.Requested = nil
	m.LeaveAt = nil
	if was == "Requesting" then
		m.Reason = reason or "Refused"
		m.Note = Model.noteText(m.Reason)
		m.Frozen = 0
		set(m, "Cancelled", now)
		return { Kind = "Refused", QueueId = if requested ~= nil then requested.QueueId else m.QueueId, Reason = m.Reason, Land = true }
	elseif was == "Searching" or was == "AddingBots" or was == "Starting" then
		-- the server ended the search on its own (timeout, a deploy, a party change...)
		m.Frozen = Model.seconds(m, serverNow)
		m.Reason = reason
		m.Note = if reason ~= nil then Model.noteText(reason) else nil
		set(m, "Cancelled", now)
		return { Kind = "Ended", QueueId = m.QueueId, Reason = reason }
	elseif was == "Found" or was == "Teleporting" then
		-- an in-server match started (phase 1 / the Studio trip), or the teleport finished: the banner leaves
		set(m, "Idle", now)
		return { Kind = "Done", QueueId = m.QueueId, Reason = reason }
	end
	return nil -- Idle / Cancelled: our leave confirmed, or nothing was running
end

-- A MatchFound { MatchId, ModeId, MapId, Teleporting, QueueId?, TeamSize?, JoinInProgress? } arrived.
function Model.matchFound(m: Model, payload: any, now: number, serverNow: number, config: any?): Outcome?
	if type(payload) ~= "table" then
		return nil
	end
	m.Found = payload :: Found
	if type(payload.QueueId) == "string" then
		if m.QueueId ~= payload.QueueId and m.State ~= "Found" and m.State ~= "Teleporting" then
			m.Solo = Model.isSolo(payload.QueueId, config)
		end
		m.QueueId = payload.QueueId
	end
	if (m.State == "Found" or m.State == "Teleporting" or m.State == "Starting") and m.FoundAt ~= nil then
		return nil -- QueueStatus Found came first
	end
	return found(m, now, serverNow, not bannerUp(m) or m.State == "Cancelled")
end

-- The clock moved: dropped requests, ADDING BOTS..., TELEPORTING..., the banner gone after CANCELLED.
function Model.step(m: Model, now: number, serverNow: number, config: any?): Outcome?
	local requested = m.Requested
	if requested ~= nil and now - requested.At >= Model.RequestTimeout then
		m.Requested = nil
		if m.State == "Requesting" then
			m.Reason = "NoResponse"
			m.Note = Model.noteText("NoResponse")
			m.Frozen = 0
			set(m, "Cancelled", now)
			return { Kind = "Refused", QueueId = requested.QueueId, Reason = "NoResponse", Land = true }
		end
	end
	if m.LeaveAt ~= nil and now - (m.LeaveAt :: number) >= Model.RequestTimeout then
		m.LeaveAt = nil
		-- (2026-11-12, audit client_ui_lobby#10) no Idle came back for the leave (dropped?): the controller sends it once
		-- more, so a match formed for a search the player cancelled can't take them (the cancel was only on screen)
		if m.State == "Idle" or m.State == "Cancelled" then
			return { Kind = "LeaveAgain", QueueId = m.QueueId }
		end
	end
	local state = m.State
	if state == "Searching" then
		local after = Model.botsAfter(m.QueueId, config)
		if after ~= nil and m.StartedAt ~= nil and serverNow - (m.StartedAt :: number) >= after then
			set(m, "AddingBots", now)
			return { Kind = "AddingBots", QueueId = m.QueueId }
		end
	elseif state == "Found" then
		local teleports = m.Found == nil or (m.Found :: Found).Teleporting ~= false
		if teleports and m.FoundAt ~= nil and now - (m.FoundAt :: number) >= Model.FoundToTeleport then
			set(m, "Teleporting", now)
			return { Kind = "Teleporting", QueueId = m.QueueId }
		end
	elseif state == "Starting" then
		local at = m.FoundAt
		local teleports = m.Found == nil or (m.Found :: Found).Teleporting ~= false
		if at ~= nil and teleports and now >= math.max(at, m.Since + Model.SoloStart) then
			set(m, "Teleporting", now)
			return { Kind = "Teleporting", QueueId = m.QueueId }
		end
	elseif state == "Teleporting" then
		-- (2026-11-12, audit client_ui_lobby#7) no word from the server for TeleportWatchdog s: back to Idle (the
		-- controller takes the teleport screen down)
		if now - m.Since >= Model.TeleportWatchdog then
			local queueId = m.QueueId
			Model.reset(m, now)
			return { Kind = "TimedOut", QueueId = queueId }
		end
	elseif state == "Cancelled" then
		local hold = if m.Note ~= nil then Model.NoteHold else Model.CancelHold
		if now - m.Since >= hold + Model.DryTime then
			m.Note = nil
			m.Frozen = nil
			set(m, "Idle", now)
			return { Kind = "Gone", QueueId = m.QueueId }
		end
	end
	return nil
end

-- What the banner shows now.
function Model.view(m: Model, now: number, serverNow: number, config: any?): View
	local state = m.State
	local status = Model.Status[state] or ""
	local color: Color = "Grey"
	if state == "Found" or state == "Teleporting" then
		color = "Lime"
	elseif state == "Cancelled" then
		color = "Red"
		if m.Note ~= nil then
			status = m.Note :: string
		end
	elseif state == "Searching" and m.Teleport == "Failed" and now - m.Since < Model.AgainHold then
		status = Model.Status.Again
	end
	local seconds = Model.seconds(m, serverNow)
	return {
		State = state,
		Visible = state ~= "Idle" and state ~= "Requesting",
		Mode = Model.modeLabel(m.QueueId, config),
		Status = status,
		Color = color,
		Seconds = seconds,
		Timer = Model.clock(seconds),
		Frozen = m.Frozen ~= nil or m.Solo,
		CanCancel = state == "Searching" or state == "AddingBots" or (state == "Starting" and m.FoundAt == nil),
	}
end

-- Back to Idle at once (the Studio trip arrived in the match: Notify MatchTrip Arrive), nothing pending.
function Model.reset(m: Model, now: number)
	m.State = "Idle"
	m.QueueId = nil
	m.Solo = false
	m.StartedAt = nil
	m.Frozen = nil
	m.Since = now
	m.Requested = nil
	m.LeaveAt = nil
	m.Found = nil
	m.FoundAt = nil
	m.Teleport = nil
	m.Reason = nil
	m.Note = nil
end

-- MatchmakingController:GetState()'s shape (CONTRACT): StartedAt = the search's server start time.
function Model.public(m: Model): Public
	return { State = m.State, QueueId = m.QueueId, StartedAt = m.StartedAt, Reason = m.Reason }
end

return table.freeze(Model)
