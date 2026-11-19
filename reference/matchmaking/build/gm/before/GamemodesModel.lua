--!strict
--[[
	GamemodesModel — the pure rules of the InkShot Gamemodes screen (LobbyHUDNew build, decision D1 ★, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §2, record reference/gamemodes/build/CHANGES.md). No instances and no
	clocks: GamemodesController and its binder (GamemodesScreen) pass everything in, so specs can check every case.

	  GamemodesModel.Cards                          the 8 mode cards in reading order { Name, ModeId, Section }
	  GamemodesModel.JoinCard                       the playable card when the template marks none (Playable attribute)
	  GamemodesModel.clock(seconds) -> "m:ss"       a countdown (rounded up: 150.2 s shows 2:31)
	  GamemodesModel.prettify(id) -> string         "TidewaterPlaza" -> "Tidewater Plaza"
	  GamemodesModel.mapName(mapId, vote?) -> string    ShortMaps, else the vote's DisplayName, else prettified
	  GamemodesModel.modeName(modeId, catalog?) -> string   ModeCatalog's DisplayName (catalog = its GetDisplayName)
	  GamemodesModel.strip(state, serverNow, catalog?) -> Strip
	      the Join card's live strip from Net RotationStateChanged (Types/Net RotationState): during a Round
	      "Capture the Flag on Tidewater • 2:31" + chip NOW PLAYING; Results / Voting / Loading (or no state yet)
	      "Next round soon" + chip NEXT ROUND (Join still works then: the lobby's SPAWN queues).
	  GamemodesModel.version(placeVersion, country?, ping?) -> string   the version line's fallback shape (the live
	      one is LobbyController.LoadoutModel.version)
	  GamemodesModel.approach(current, target, dt, rate) -> number      exponential ease (frame-rate independent)
	  GamemodesModel.cardDelay(index) -> plan seconds before card `index` (reading order) lands; Entrance: the rest
	Owner: LobbyHUDNew build, Gamemodes session, 2026-10-19.
]]

local GamemodesModel = {}

export type CardSpec = { Name: string, ModeId: string, Section: string }
export type Strip = { Phase: string, Chip: string, Text: string, Live: boolean, Seconds: number? }

local BULLET = "\u{2022}"

GamemodesModel.Cards = table.freeze({
	table.freeze({ Name = "Duel1v1Card", ModeId = "Duel", Section = "Competitive" }),
	table.freeze({ Name = "Duo2v2Card", ModeId = "Duo", Section = "Competitive" }),
	table.freeze({ Name = "Trio3v3Card", ModeId = "Trio", Section = "Competitive" }),
	table.freeze({ Name = "Squad4v4Card", ModeId = "Squad", Section = "Competitive" }),
	table.freeze({ Name = "RankedCard", ModeId = "Ranked", Section = "Competitive" }),
	table.freeze({ Name = "GunGameCard", ModeId = "GunGame", Section = "Arcade" }),
	table.freeze({ Name = "TeamDeathmatchCard", ModeId = "TeamDeathmatch", Section = "Arcade" }),
	table.freeze({ Name = "FreeForAllCard", ModeId = "FreeForAll", Section = "Arcade" }),
}) :: { CardSpec }

-- (D1 ★) the rotation plays TDM and CTF today and the design has no CTF card: Team Deathmatch is the Join card
GamemodesModel.JoinCard = "TeamDeathmatchCard"

GamemodesModel.Texts = table.freeze({
	NowPlaying = "NOW PLAYING",
	NextRound = "NEXT ROUND",
	Soon = "Next round soon",
	Join = "JOIN",
})

-- short names for the strip (the round line must fit the card); other maps: the vote's name, else prettified
GamemodesModel.ShortMaps = table.freeze({
	TidewaterPlaza = "Tidewater",
} :: { [string]: string })

-- hover / gamepad-select look (CONTRACT §2.3): lift + x1.04, the title turns the lobby's hover yellow
GamemodesModel.Hover = table.freeze({
	Lift = 6, -- design px
	Scale = 1.04,
	Press = 0.97, -- a press dips the card a little (UiFx's own press scale is off for the cards)
	Rate = 18, -- 1/s: how fast the look follows (exponential)
	Yellow = Color3.fromRGB(255, 226, 64),
})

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
