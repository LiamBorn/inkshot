--!strict
--[[
	GamemodesModel — the pure rules of the InkShot Gamemodes screen (LobbyHUDNew build, decision D1 ★, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §2, record reference/gamemodes/build/CHANGES.md). No instances and no
	clocks: GamemodesController and its binder (GamemodesScreen) pass everything in, so specs can check every case.
	(2026-10-20, matchmaking build, mm-gm: reference/matchmaking/build/CONTRACT.md, record build/gm/CHANGES.md) every
	card but Ranked queues a matchmaking playlist (QueueId); Gun Game became Capture the Flag; the searched card wears a
	SEARCHING m:ss chip.

	  GamemodesModel.Cards                          the 8 mode cards in reading order { Name, ModeId, Section, QueueId? }
	  GamemodesModel.DefaultCard                    the gamepad default (the 1v1 card)
	  GamemodesModel.clock(seconds) -> "m:ss"       a countdown (rounded up: 150.2 s shows 2:31)
	  GamemodesModel.elapsed(seconds) -> "m:ss"     a count-up (rounded down, the banner's clock: 5.9 s shows 0:05)
	  GamemodesModel.searching(state, serverNow) -> (queueId?, text?)
	      the searched card from MatchmakingController:GetState() ({ State, QueueId, StartedAt? }; StartedAt is
	      server time): "SEARCHING 0:05" while State is one of SearchStates, else nil
	  GamemodesModel.prettify(id) -> string         "TidewaterPlaza" -> "Tidewater Plaza"
	  GamemodesModel.mapName(mapId, vote?) -> string    ShortMaps, else the vote's DisplayName, else prettified
	  GamemodesModel.modeName(modeId, catalog?) -> string   ModeCatalog's DisplayName (catalog = its GetDisplayName)
	  GamemodesModel.strip(state, serverNow, catalog?) -> Strip
	      a Join card's live strip from Net RotationStateChanged (Types/Net RotationState): during a Round
	      "Capture the Flag on Tidewater • 2:31" + chip NOW PLAYING; Results / Voting / Loading (or no state yet)
	      "Next round soon" + chip NEXT ROUND. (Only a template whose Playable card still has the strip parts uses it:
	      the matchmaking template has none.)
	  GamemodesModel.version(placeVersion, country?, ping?) -> string   the version line's fallback shape (the live
	      one is LobbyController.LoadoutModel.version)
	  GamemodesModel.approach(current, target, dt, rate) -> number      exponential ease (frame-rate independent)
	  GamemodesModel.cardDelay(index) -> plan seconds before card `index` (reading order) lands; Entrance: the rest
	  GamemodesModel.Splash                          the queue-card press splash (G4: lime ring + drops)
	Owner: LobbyHUDNew build, Gamemodes session, 2026-10-19; matchmaking build, mm-gm, 2026-10-20.
]]

local GamemodesModel = {}

export type CardSpec = { Name: string, ModeId: string, Section: string, QueueId: string? }
export type Strip = { Phase: string, Chip: string, Text: string, Live: boolean, Seconds: number? }

local BULLET = "\u{2022}"

-- (2026-10-20) QueueIds = reference/matchmaking/build/CONTRACT.md "Playlists" (QueueConfig.Playlists); a template
-- attribute QueueId overrides them ("" = this card does not queue). Ranked stays locked.
GamemodesModel.Cards = table.freeze({
	table.freeze({ Name = "Duel1v1Card", ModeId = "Duel", Section = "Competitive", QueueId = "Duels1v1" }),
	table.freeze({ Name = "Duo2v2Card", ModeId = "Duo", Section = "Competitive", QueueId = "Duels2v2" }),
	table.freeze({ Name = "Trio3v3Card", ModeId = "Trio", Section = "Competitive", QueueId = "Duels3v3" }),
	table.freeze({ Name = "Squad4v4Card", ModeId = "Squad", Section = "Competitive", QueueId = "Duels4v4" }),
	table.freeze({ Name = "RankedCard", ModeId = "Ranked", Section = "Competitive" }),
	table.freeze({ Name = "CaptureTheFlagCard", ModeId = "CaptureTheFlag", Section = "Arcade", QueueId = "QuickCaptureTheFlag" }),
	table.freeze({ Name = "TeamDeathmatchCard", ModeId = "TeamDeathmatch", Section = "Arcade", QueueId = "QuickTeamDeathmatch" }),
	table.freeze({ Name = "FreeForAllCard", ModeId = "FreeForAll", Section = "Arcade", QueueId = "QuickFreeForAll" }),
}) :: { CardSpec }

-- the gamepad default selection
GamemodesModel.DefaultCard = "Duel1v1Card"

GamemodesModel.Texts = table.freeze({
	NowPlaying = "NOW PLAYING",
	NextRound = "NEXT ROUND",
	Soon = "Next round soon",
	Join = "JOIN",
	Searching = "SEARCHING",
})

-- MatchmakingController states in which the searched card wears its SEARCHING chip (its states: Idle, Requesting,
-- Searching, AddingBots, Starting = a Solo playlist, Found, Teleporting, Cancelled; Found / Teleporting = MATCH FOUND!)
GamemodesModel.SearchStates = table.freeze({
	Requesting = true,
	Searching = true,
	AddingBots = true,
	Starting = true,
} :: { [string]: boolean })

-- short names for the strip (the round line must fit the card); other maps: the vote's name, else prettified
GamemodesModel.ShortMaps = table.freeze({
	TidewaterPlaza = "Tidewater",
} :: { [string]: string })

-- hover / gamepad-select look (CONTRACT §2.3): lift + x1.04, the title turns the lobby's hover yellow
GamemodesModel.Hover = table.freeze({
	Lift = 6, -- design px
	Scale = 1.04,
	Press = 0.97, -- a press dips the card a little (UiFx's own press scale is off for the cards)
	PressHold = 0.12, -- s a queue press holds the dip (also for presses without a mouse: gamepad A, specs)
	Rate = 18, -- 1/s: how fast the look follows (exponential)
	Yellow = Color3.fromRGB(255, 226, 64),
})

-- (2026-10-20, G4) a queue card press: a lime ring r = 0.42 x min(w, h) (width 12, the burst at x1.2) and 9 lime
-- drops (gravity 900, x1.3) from the card's centre; the quick Back follows QueueBack s later (G5, no wipe)
GamemodesModel.Splash = table.freeze({
	Color = Color3.fromRGB(178, 240, 44), -- the lobby's lime (Common.LobbyInk)
	RingRadius = 0.42, -- x min(card w, h)
	RingWidth = 12, -- design px
	RingSpeed = 1.2, -- the InkSplat burst's plan time x this
	Drops = 9,
	DropRadius = 0.9, -- x the ring's radius
	DropSpeed = 1.3,
	Distance = { 0.25, 0.9 },
	Size = { 9, 20 },
	Gravity = 900,
})
GamemodesModel.QueueBack = 0.25

-- the entrance (plan seconds, x InkSplat.TimeScale real): headers stamp, the cards land as ink splats one after the
-- other in reading order, then the party row and BACK
GamemodesModel.Entrance = table.freeze({
	Headers = 0,
	CardStart = 0.02,
	CardStagger = 0.03,
	Party = 0.2,
	Back = 0.22,
})

local function num(value: any): number?
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

-- "2:31" (rounded up, never below 0:00)
function GamemodesModel.clock(seconds: number?): string
	local s = num(seconds) or 0
	local whole = math.max(0, math.ceil(s - 1e-6))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- "0:05" (rounded down, never below 0:00): time spent searching, the banner's clock
function GamemodesModel.elapsed(seconds: number?): string
	local s = num(seconds) or 0
	local whole = math.max(0, math.floor(s + 1e-6))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

function GamemodesModel.searching(state: any, serverNow: number?): (string?, string?)
	if type(state) ~= "table" or type(state.State) ~= "string" or not GamemodesModel.SearchStates[state.State] then
		return nil, nil
	end
	local queueId = state.QueueId
	if type(queueId) ~= "string" or queueId == "" then
		return nil, nil
	end
	local started, now = num(state.StartedAt), num(serverNow)
	local seconds = if started ~= nil and now ~= nil then now - started else 0
	return queueId, GamemodesModel.Texts.Searching .. " " .. GamemodesModel.elapsed(seconds)
end

-- "TidewaterPlaza" -> "Tidewater Plaza", "turf_war" -> "Turf War"
function GamemodesModel.prettify(id: string?): string
	if type(id) ~= "string" or id == "" then
		return ""
	end
	local spaced = string.gsub(id, "[_%-]+", " ")
	spaced = string.gsub(spaced, "(%l)(%u)", "%1 %2")
	spaced = string.gsub(spaced, "(%u)(%u%l)", "%1 %2")
	spaced = string.gsub(spaced, "(%a)(%d)", "%1 %2")
	local words = {}
	for word in string.gmatch(spaced, "%S+") do
		table.insert(words, string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2))
	end
	return table.concat(words, " ")
end

function GamemodesModel.mapName(mapId: string?, vote: any?): string
	if type(mapId) ~= "string" or mapId == "" then
		return ""
	end
	local short = GamemodesModel.ShortMaps[mapId]
	if short ~= nil then
		return short
	end
	if type(vote) == "table" and type(vote.Options) == "table" then
		for _, option in vote.Options do
			if type(option) == "table" and option.MapId == mapId and type(option.DisplayName) == "string" and option.DisplayName ~= "" then
				return option.DisplayName
			end
		end
	end
	return GamemodesModel.prettify(mapId)
end

function GamemodesModel.modeName(modeId: string?, catalog: ((string) -> string)?): string
	if type(modeId) ~= "string" or modeId == "" then
		return ""
	end
	if catalog ~= nil then
		local ok, name = pcall(catalog, modeId)
		if ok and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return GamemodesModel.prettify(modeId)
end

function GamemodesModel.strip(state: any, serverNow: number?, catalog: ((string) -> string)?): Strip
	local texts = GamemodesModel.Texts
	local phase = if type(state) == "table" and type(state.Phase) == "string" then state.Phase else "None"
	if phase ~= "Round" then
		return { Phase = phase, Chip = texts.NextRound, Text = texts.Soon, Live = false, Seconds = nil }
	end
	local mode = GamemodesModel.modeName(state.ModeId, catalog)
	local map = GamemodesModel.mapName(state.MapId, state.Vote)
	local text = if mode ~= "" and map ~= "" then mode .. " on " .. map else if mode ~= "" then mode else map
	if text == "" then
		text = texts.Soon
	end
	local seconds: number? = nil
	local endsAt, now = num(state.RoundEndsAt), num(serverNow)
	if endsAt ~= nil and now ~= nil then
		seconds = math.max(0, endsAt - now)
		text ..= " " .. BULLET .. " " .. GamemodesModel.clock(seconds)
	end
	return { Phase = phase, Chip = texts.NowPlaying, Text = text, Live = true, Seconds = seconds }
end

-- "v12544 (BETA) • US • 31ms" (the live line is LoadoutModel.version, which also names the country)
function GamemodesModel.version(placeVersion: number?, country: string?, pingMs: number?): string
	local parts = { "v" .. tostring(math.max(0, math.floor(num(placeVersion) or 0))) .. " (BETA)" }
	if type(country) == "string" and country ~= "" then
		table.insert(parts, country)
	end
	local ping = num(pingMs)
	if ping ~= nil and ping >= 0 then
		table.insert(parts, tostring(math.round(ping)) .. "ms")
	end
	return table.concat(parts, " " .. BULLET .. " ")
end

function GamemodesModel.approach(current: number, target: number, dt: number, rate: number): number
	local step = num(dt) or 0
	if step <= 0 then
		return current
	end
	local k = 1 - math.exp(-rate * step)
	local value = current + (target - current) * k
	if math.abs(target - value) < 1e-4 then
		return target
	end
	return value
end

-- plan seconds before card `index` (1 = Duel1v1Card, reading order) lands
function GamemodesModel.cardDelay(index: number): number
	local e = GamemodesModel.Entrance
	return e.CardStart + math.max(0, index - 1) * e.CardStagger
end

------------------------------------------------------------------------------------------------
-- (2026-10-29, Lobby Minimal: reference/lobby_minimal/screens/gamemodes/NOTES.md G1-G18, build record
-- reference/lobby_minimal/build/gamemodes/CHANGES.md) the minimal Gamemodes frame (binder GamemodesMinimal): one list
-- of the 8 modes grouped Arcade / Duels / Ranked (G1-G3), a detail panel that says the rules in words, one action
-- (Play, G8) and the search shown in place (G4). Pure: the binder renders what these return.
--   GamemodesModel.Minimal                         sections, modes (texts, facts, steps), holds, the default card
--   GamemodesModel.minimalMode(card) -> Mode?       one mode's texts by its card name (the 8 Cards' names)
--   GamemodesModel.minimalOrder() -> { string }     the rows top to bottom
--   GamemodesModel.minimalFacts(card, fill?) -> { { Key, Value, Short } }   fill = QueueConfig CompetitiveFill
--   GamemodesModel.cardForQueue(queueId?) -> string?
--   GamemodesModel.minimalDefault(state?, preferred?) -> string   the searched card, else the last queued, else TDM (G7)
--   GamemodesModel.sectionStep(card, dir) -> string  LB / RB: the first row of the previous / next section
--   GamemodesModel.rowStep(card, dir, phoneSection?) -> string   Up / Down (phone: inside one section)
--   GamemodesModel.levelLine(level?) -> (text, fraction)          the Ranked lock (G11)
--   GamemodesModel.actionState(card, state?, serverNow?, flags?) -> Action   what the panel's action area shows
------------------------------------------------------------------------------------------------

local DOT = "\u{00B7}"

export type MinimalMode = {
	Card: string,
	Section: number,
	Name: string,
	Short: string,
	Icon: string,
	Chip: string?,
	Row: string,
	Rule: string,
	Locked: boolean?,
	Map: string?,
	Size: number?,
}

export type Action = {
	Key: string, -- Play | Searching | Starting | AddingBots | Switch | Found | Busy | Failed | Refused | Locked | Off
	Card: string,
	SearchCard: string?, -- the card being searched (or found)
	Clock: string?, -- "0:12" (Searching / AddingBots / Switch / Failed)
	Note: string, -- the line above the action
	NoteTone: string, -- "Quiet" (t3) | "Plain" (t2) | "Danger"
	NoteDot: boolean, -- an accent dot before the note (Switch)
	Primary: string?, -- the primary button's label (Play / Switch to 2v2 / Locked · level 100); nil = the block shows
	PrimaryKind: string?, -- "Primary" | "Disabled"
	PrimaryIcon: string?,
	Block: string?, -- the in-queue block's text ("Searching Team Deathmatch · 0:12" / "Match found")
	Cancel: boolean, -- the block's Cancel button shows
	Found: boolean,
	Map: string?, -- Match found: the map
}

local ARCADE_STEPS = table.freeze({
	table.freeze({ "Find a match", "a few seconds" }),
	table.freeze({ "Teleport", "to the match server" }),
	table.freeze({ "Play, then vote", "the next map, or leave" }),
})
local DUEL_STEPS = table.freeze({
	table.freeze({ "Find a match", "a few seconds" }), -- (2026-11-06) was "starts at once": real players first now
	table.freeze({ "Teleport", "to the match server" }),
	table.freeze({ "First to 3 rounds", "then back to the lobby" }),
})

local function mode(m: MinimalMode): MinimalMode
	return table.freeze(m)
end

-- (2026-11-13, audit Modular client_ui_lobby#46) team sizes and the free-for-all lobby size: QueueConfig.Playlists
local Playlists = (require(game:GetService("ReplicatedStorage").Shared.Config.QueueConfig) :: any).Playlists
local function sizeOf(queueId: string): number
	return Playlists[queueId].TeamSize
end
local function chipOf(queueId: string): string
	local p = Playlists[queueId]
	return if p.TeamSize == 0 then p.MaxPlayers .. " players" else p.TeamSize .. "v" .. p.TeamSize
end
-- (2026-11-13, overnight decision via the lead) a row's map: its playlist's first map (QueueConfig MapPool), by name
local function mapOf(queueId: string): string
	local pool = Playlists[queueId].MapPool
	return GamemodesModel.mapName(if type(pool) == "table" then pool[1] else nil)
end
-- (2026-11-13, overnight decision via the lead) the Ranked lock from its owners: the level RankedConfig.AntiFarm.MinLevel,
-- and locked whenever ranked can't be queued here (storage off, or no queueable ranked playlist outside Studio)
local RankedConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RankedConfig) :: any
local RANKED_LEVEL: number = RankedConfig.AntiFarm.MinLevel
local function rankedOpen(): boolean
	if RankedConfig.Storage.UseDataStores ~= true then
		return false
	end
	for _, p in Playlists do
		if p.Ranked == true and p.Queueable == true and p.StudioOnly ~= true then
			return true
		end
	end
	return false
end

-- (2026-11-13, round 4, Remove Ranked: ROUND4.md "Added 13:5xZ", the user: "Remove Ranked") RankedConfig.Enabled =
-- false (audit-server's switch; nil = today's screen) takes the RANKED section and the Ranked card off the minimal
-- Gamemodes screen: gone, not locked or greyed (the hide-until-available rule). Ranked is the last section, so the
-- other sections keep their numbers. Read once, when this module loads (the config is static).
function GamemodesModel.rankedShown(): boolean
	return RankedConfig.Enabled ~= false
end
local function withoutRanked(list: { any }, field: string, value: string): { any }
	if GamemodesModel.rankedShown() then
		return list
	end
	local kept = {}
	for _, item in list do
		if item[field] ~= value then
			table.insert(kept, item)
		end
	end
	return table.freeze(kept)
end

GamemodesModel.Minimal = table.freeze({
	Sections = withoutRanked(table.freeze({
		table.freeze({ Name = "Arcade", Label = "ARCADE", Sub = "Drop in " .. DOT .. " bots fill the empty seats", Steps = ARCADE_STEPS }),
		-- (2026-11-06, real players first) the Sub was "... vs bots for now"
		table.freeze({ Name = "Duels", Label = "DUELS", Sub = "Rounds " .. DOT .. " one life each " .. DOT .. " bots fill empty seats", Steps = DUEL_STEPS }),
		table.freeze({ Name = "Ranked", Label = "RANKED", Sub = "Season 1", Steps = nil }),
	}), "Name", "Ranked"), -- (2026-11-13, round 4, Remove Ranked) without it while RankedConfig.Enabled = false
	Modes = withoutRanked(table.freeze({
		mode({ Card = "CaptureTheFlagCard", Section = 1, Name = "Capture the Flag", Short = "CTF", Icon = "flag", Chip = chipOf("QuickCaptureTheFlag"),
			Row = "Steal the enemy flag to score",
			Rule = "Steal the enemy flag and carry it home to score. The team with the most captures wins.", Map = "Tidewater", Size = sizeOf("QuickCaptureTheFlag") }),
		mode({ Card = "TeamDeathmatchCard", Section = 1, Name = "Team Deathmatch", Short = "TDM", Icon = "users", Chip = chipOf("QuickTeamDeathmatch"),
			Row = "The team with the most points wins",
			Rule = "Splat the other team. The team with the most points when time runs out wins.", Map = "Tidewater", Size = sizeOf("QuickTeamDeathmatch") }),
		mode({ Card = "FreeForAllCard", Section = 1, Name = "Free For All", Short = "FFA", Icon = "target", Chip = chipOf("QuickFreeForAll"),
			Row = "Every player for themselves",
			Rule = "No teams: every player for themselves. The player with the most points wins.", Map = mapOf("QuickFreeForAll"), Size = sizeOf("QuickFreeForAll") }),
		mode({ Card = "Duel1v1Card", Section = 2, Name = "1v1", Short = "1V1", Icon = "user", Row = "Face one rival",
			Rule = "One life per round. The first side to win 3 rounds wins the duel.", Map = "Starter Arena 1v1", Size = sizeOf("Duels1v1") }),
		mode({ Card = "Duo2v2Card", Section = 2, Name = "2v2", Short = "2V2", Icon = "swords", Row = "Two a side",
			Rule = "One life per round. The first side to win 3 rounds wins the duel.", Map = "Starter Arena 2v2", Size = sizeOf("Duels2v2") }),
		mode({ Card = "Trio3v3Card", Section = 2, Name = "3v3", Short = "3V3", Icon = "swords", Row = "Three a side",
			Rule = "One life per round. The first side to win 3 rounds wins the duel.", Map = "Starter Arena 3v3", Size = sizeOf("Duels3v3") }),
		mode({ Card = "Squad4v4Card", Section = 2, Name = "4v4", Short = "4V4", Icon = "swords", Row = "Four a side",
			Rule = "One life per round. The first side to win 3 rounds wins the duel.", Map = "Starter Arena 4v4", Size = sizeOf("Duels4v4") }),
		mode({ Card = "RankedCard", Section = 3, Name = "Ranked", Short = "RANKED", Icon = "lock", Row = "Reach level " .. RANKED_LEVEL .. " to unlock",
			Rule = "Season 1. Locked until you reach level " .. RANKED_LEVEL .. ".", Locked = not rankedOpen() }),
	}), "Card", "RankedCard"), -- (2026-11-13, round 4, Remove Ranked) without it while RankedConfig.Enabled = false
	DefaultCard = "TeamDeathmatchCard", -- G7: the first open (no search, nothing queued yet)
	RankedLevel = RANKED_LEVEL, -- (overnight decision) RankedConfig.AntiFarm.MinLevel (was a copied 100)
	FoundHold = 1.2, -- s "Match found" shows before the screen closes (G5)
	RefusedHold = 2.2, -- s a refusal's line stays (the banner's NoteHold)
	DoubleClick = 0.35, -- s: two clicks on one row = Play (G17)
	PlayNote = "Takes a few seconds. You can walk around the lobby while it searches.",
	SearchNote = "Keeps searching if you close this screen. The lobby banner shows it.",
	FailedNote = "Couldn't join the match server. Searching again with your time kept.",
	FoundNote = "Teleporting to the match server...",
	LockedNote = "Level up by playing any mode.",
	OffNote = "Matchmaking is off right now. Try again later.",
	Cancelled = "Search cancelled",
})

local MODE_BY_CARD: { [string]: MinimalMode } = {}
local ORDER: { string } = {}
for _, m in GamemodesModel.Minimal.Modes do
	MODE_BY_CARD[m.Card] = m
	table.insert(ORDER, m.Card)
end
local QUEUE_TO_CARD: { [string]: string } = {}
for _, c in GamemodesModel.Cards do
	if c.QueueId ~= nil then
		QUEUE_TO_CARD[c.QueueId] = c.Name
	end
end
local QUEUE_OF: { [string]: string } = {}
for _, c in GamemodesModel.Cards do
	if c.QueueId ~= nil then
		QUEUE_OF[c.Name] = c.QueueId
	end
end

function GamemodesModel.minimalMode(card: string?): MinimalMode?
	return if type(card) == "string" then MODE_BY_CARD[card] else nil
end

function GamemodesModel.minimalOrder(): { string }
	return table.clone(ORDER)
end

function GamemodesModel.queueOf(card: string?): string?
	return if type(card) == "string" then QUEUE_OF[card] else nil
end

function GamemodesModel.cardForQueue(queueId: string?): string?
	return if type(queueId) == "string" then QUEUE_TO_CARD[queueId] else nil
end

-- G13: the facts in words ({ Key, Value, Short = the phone wording }); fill = QueueConfig.Matchmaking.CompetitiveFill
-- ("RealFirst" today (2026-11-06): a real opponent first, then bots; "Bots": Duels vs bots; "HumansOnly": real players
-- only)
function GamemodesModel.minimalFacts(card: string, fill: string?): { { string } }
	local m = MODE_BY_CARD[card]
	if m == nil or m.Locked then
		return {}
	end
	if m.Section == 1 then
		-- (audit Modular client_ui_lobby#46) the free-for-all lobby size from its playlist
		local teams = if m.Size == 0 then "No teams " .. DOT .. " " .. chipOf("QuickFreeForAll") else ("%d v %d"):format(m.Size :: number, m.Size :: number)
		-- (overnight decision) "no parties" only where the playlist takes no parties (MaxPartySize 1; FFA takes them since 11-08)
		local queueId = GamemodesModel.queueOf(card)
		local playlist = if queueId ~= nil then Playlists[queueId] else nil
		local solo = playlist ~= nil and (playlist.MaxPartySize or 1) <= 1
		local players = "Up to 4 players " .. DOT .. " bots fill the rest" .. (if solo then " " .. DOT .. " no parties" else "")
		return {
			{ "Teams", teams, teams },
			{ "Players", players, "Up to 4 players + bots" },
			{ "Joining", "Drops you into a match in progress, or starts one", "Drops in, or starts one" },
			{ "Map", (m.Map :: string) .. " " .. DOT .. " vote the next map at the end", m.Map :: string },
		}
	end
	local n = m.Size :: number
	local humans = fill == "HumansOnly"
	local realFirst = fill == "RealFirst"
	local players = if humans
		then "Real players only"
		elseif realFirst and n == 1 then "A real player first, else a bot"
		elseif realFirst then "Real players first " .. DOT .. " bots fill the rest"
		elseif n == 1 then "You vs a bot, for now"
		else "Bots fill every other seat, for now"
	local short = if humans
		then "Real players only"
		elseif realFirst and n == 1 then "Real player first, else a bot"
		elseif realFirst then "Real players first + bots"
		elseif n == 1 then "You vs a bot (for now)"
		else "Bots fill the rest (for now)"
	return {
		{ "Teams", ("%d v %d"):format(n, n), ("%d v %d"):format(n, n) },
		{ "Players", players, short },
		{ "Rounds", "One life per round " .. DOT .. " first to 3 round wins", "One life " .. DOT .. " first to 3" },
		{ "Map", m.Map :: string, m.Map :: string },
	}
end

local SEARCHING: { [string]: boolean } = { Requesting = true, Searching = true, AddingBots = true, Starting = true }
local FOUND: { [string]: boolean } = { Found = true, Teleporting = true }

-- the search's card (nil = no search on a card this screen knows)
local function searchCard(state: any): (string?, string)
	if type(state) ~= "table" or type(state.State) ~= "string" then
		return nil, "Idle"
	end
	local s = state.State
	if not SEARCHING[s] and not FOUND[s] then
		return nil, s
	end
	return QUEUE_TO_CARD[state.QueueId or ""], s
end

-- G7: the searched card, else the last mode queued this session, else Team Deathmatch
function GamemodesModel.minimalDefault(state: any?, preferred: string?): string
	local card = searchCard(state)
	if card ~= nil then
		return card
	end
	if type(preferred) == "string" and MODE_BY_CARD[preferred] ~= nil and not MODE_BY_CARD[preferred].Locked then
		return preferred
	end
	return GamemodesModel.Minimal.DefaultCard
end

-- LB / RB: the first row of the previous / next section (clamped)
function GamemodesModel.sectionStep(card: string, dir: number): string
	local m = MODE_BY_CARD[card]
	local section = math.clamp((if m ~= nil then m.Section else 1) + (if dir < 0 then -1 else 1), 1, 3)
	for _, c in ORDER do
		if MODE_BY_CARD[c].Section == section then
			return c
		end
	end
	return card
end

-- Up / Down along the rows (phone: only inside phoneSection), clamped at the ends
function GamemodesModel.rowStep(card: string, dir: number, phoneSection: number?): string
	local list = {}
	for _, c in ORDER do
		if phoneSection == nil or MODE_BY_CARD[c].Section == phoneSection then
			table.insert(list, c)
		end
	end
	local i = table.find(list, card) or 1
	return list[math.clamp(i + (if dir < 0 then -1 else 1), 1, #list)]
end

-- G11: "You're level 23 · 77 levels to go" and the bar's fill (0..1)
function GamemodesModel.levelLine(level: number?): (string, number)
	local need = GamemodesModel.Minimal.RankedLevel
	local l = math.max(1, math.floor(num(level) or 1))
	if l >= need then
		return ("You're level %d " .. DOT .. " Ranked opens soon"):format(l), 1
	end
	local left = need - l
	return ("You're level %d " .. DOT .. " %d level%s to go"):format(l, left, if left == 1 then "" else "s"), l / need
end

-- What the panel's action area shows for the selected card (§5 of the plan). state = MatchmakingController:GetState()
-- ({ State, QueueId, StartedAt?, Reason? }); flags = { Off = matchmaking off / missing, Refused = a refusal's line }
function GamemodesModel.actionState(card: string, state: any?, serverNow: number?, flags: { [string]: any }?): Action
	local M = GamemodesModel.Minimal
	local f = flags or {}
	local m = MODE_BY_CARD[card] or MODE_BY_CARD[M.DefaultCard]
	local out: Action = {
		Key = "Play", Card = m.Card, SearchCard = nil, Clock = nil, Note = M.PlayNote, NoteTone = "Quiet", NoteDot = false,
		Primary = "Play", PrimaryKind = "Primary", PrimaryIcon = "play", Block = nil, Cancel = false, Found = false, Map = nil,
	}
	if m.Locked then
		out.Key, out.Note, out.Primary, out.PrimaryKind, out.PrimaryIcon = "Locked", M.LockedNote, "Locked " .. DOT .. " level " .. M.RankedLevel, "Disabled", "lock"
		return out
	end
	local searched, s = searchCard(state)
	out.SearchCard = searched
	local started = if type(state) == "table" then num(state.StartedAt) else nil
	local now = num(serverNow)
	local clock = GamemodesModel.elapsed(if started ~= nil and now ~= nil then now - started else 0)
	if searched ~= nil and FOUND[s] then
		if searched == m.Card then
			out.Key, out.Found, out.Primary, out.PrimaryKind, out.Block = "Found", true, nil, nil, "Match found"
			out.Note, out.Map = M.FoundNote, m.Map
		else
			local other = MODE_BY_CARD[searched]
			out.Key, out.PrimaryKind, out.NoteTone = "Busy", "Disabled", "Plain"
			out.Note = "Match found for " .. (if other ~= nil then other.Name else "another mode") .. ". Teleporting..."
		end
		return out
	end
	if f.Off == true then
		out.Key, out.Note, out.NoteTone, out.PrimaryKind = "Off", M.OffNote, "Plain", "Disabled"
		return out
	end
	if searched ~= nil then
		if searched ~= m.Card then
			local other = MODE_BY_CARD[searched]
			out.Key, out.Clock, out.NoteTone, out.NoteDot = "Switch", clock, "Plain", true
			out.Note = "Searching " .. (if other ~= nil then other.Name else "") .. " " .. DOT .. " " .. clock
			out.Primary, out.PrimaryIcon = "Switch to " .. m.Name, "refresh"
			return out
		end
		out.Primary, out.PrimaryKind, out.Cancel, out.Clock = nil, nil, true, clock
		if s == "Starting" then
			out.Key, out.Block, out.Clock, out.Note = "Starting", "Starting...", nil, M.SearchNote
		elseif s == "AddingBots" then
			out.Key, out.Block, out.Note = "AddingBots", "Adding bots " .. DOT .. " " .. clock, M.SearchNote
		elseif type(state) == "table" and state.Reason == "TeleportFailed" then
			out.Key, out.Block, out.Note, out.NoteTone = "Failed", "Searching " .. m.Name .. " " .. DOT .. " " .. clock, M.FailedNote, "Plain"
		else
			out.Key, out.Block, out.Note = "Searching", "Searching " .. m.Name .. " " .. DOT .. " " .. clock, M.SearchNote
		end
		return out
	end
	if type(f.Refused) == "string" and f.Refused ~= "" then
		out.Key, out.Note, out.NoteTone = "Refused", f.Refused, "Danger"
	end
	return out
end

return table.freeze(GamemodesModel)
