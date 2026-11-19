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

return table.freeze(GamemodesModel)
