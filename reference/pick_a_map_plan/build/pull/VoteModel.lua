--!strict
--[[
	VoteModel — the map vote after a round (Documentation/WAVE_H.md §3.4, RotationState.Vote, Types/Net).

	Builds what MapVotingScreen shows from the replicated vote: the options in server order with live
	counts, the viewer's vote (the server's MyVote, or the vote just sent while the server has not
	answered yet), the leading option(s), the seconds left and the lock / winner reveal (the vote is
	locked once WinnerMapId is set or the time is up). Pure: no Instances.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)

type RotationVote = NetTypes.RotationVote

export type OptionView = {
	MapId: string,
	Name: string,
	Votes: number,
	Mine: boolean,
	Leading: boolean, -- has the most votes (> 0); ties lead together
	Winner: boolean,
	-- (Chat 38) the UserIds voting for this map (RotationVoteOption.Voters, Chat 31; vote order, no
	-- duplicates); nil when the server sent none (older servers / previews)
	Voters: { number }?,
}

export type Phase = "Open" | "Locked" | "Revealed"

export type View = {
	Options: { OptionView },
	Total: number,
	SecondsLeft: number,
	MyVote: string?,
	WinnerMapId: string?,
	Phase: Phase, -- Open: votes count; Locked: time is up, no winner yet; Revealed: WinnerMapId known
}

local VoteModel = {}

VoteModel.MAX_OPTIONS = 6 -- MapVotingScreen has six slots

local function prettify(id: string): string
	local spaced = string.gsub(id, "(%l)(%u)", "%1 %2")
	return spaced
end

-- (Chat 38) A sanitised Voters list (whole positive-or-test UserIds, no duplicates, order kept), or nil.
function VoteModel.voters(raw: any): { number }?
	if type(raw) ~= "table" then
		return nil
	end
	local list: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, value in raw do
		if type(value) == "number" and value == value and value % 1 == 0 and not seen[value] then
			seen[value] = true
			table.insert(list, value)
		end
	end
	return list
end

--[[
	(Chat 38) Who to show on a card: the server's Voters, with the viewer's own vote moved at once to the
	card they just clicked (`mine` = the viewer's current or pending vote); without Voters only the viewer
	(on their voted card).
]]
function VoteModel.shownVoters(option: OptionView, localUserId: number?, mine: string?): { number }
	local list: { number } = {}
	local known: { number } = option.Voters or {}
	for _, userId in known do
		if userId ~= localUserId then
			table.insert(list, userId)
		end
	end
	if localUserId ~= nil and mine == option.MapId then
		table.insert(list, localUserId)
	end
	return list
end

-- `pending` = a MapId the viewer voted for that the server has not confirmed yet (shown as theirs).
function VoteModel.build(vote: RotationVote?, now: number, pending: string?): View?
	if type(vote) ~= "table" or type(vote.Options) ~= "table" then
		return nil
	end
	local options: { OptionView } = {}
	local total = 0
	local best = 0
	local valid: { [string]: boolean } = {}
	for _, option in vote.Options do
		if #options >= VoteModel.MAX_OPTIONS then
			break
		end
		if type(option) ~= "table" or type(option.MapId) ~= "string" or option.MapId == "" then
			continue
		end
		local votes = if type(option.Votes) == "number" and option.Votes == option.Votes then math.max(0, math.floor(option.Votes)) else 0
		local name = if type(option.DisplayName) == "string" and option.DisplayName ~= "" then option.DisplayName else prettify(option.MapId)
		table.insert(options, {
			MapId = option.MapId,
			Name = name,
			Votes = votes,
			Mine = false,
			Leading = false,
			Winner = false,
			Voters = VoteModel.voters((option :: any).Voters),
		})
		valid[option.MapId] = true
		total += votes
		best = math.max(best, votes)
	end
	local winner = if type(vote.WinnerMapId) == "string" and vote.WinnerMapId ~= "" then vote.WinnerMapId else nil
	local mine: string? = if type(vote.MyVote) == "string" and valid[vote.MyVote] then vote.MyVote else nil
	if winner == nil and pending ~= nil and valid[pending] then
		mine = pending
	end
	for _, option in options do
		option.Mine = option.MapId == mine
		option.Leading = best > 0 and option.Votes == best
		option.Winner = option.MapId == winner
	end
	local endsAt = if type(vote.EndsAt) == "number" and vote.EndsAt == vote.EndsAt then vote.EndsAt else now
	local left = math.max(0, math.ceil(endsAt - now - 1e-6))
	local phase: Phase = if winner ~= nil then "Revealed" elseif left <= 0 then "Locked" else "Open"
	return {
		Options = options,
		Total = total,
		SecondsLeft = left,
		MyVote = mine,
		WinnerMapId = winner,
		Phase = phase,
	}
end

-- true when a click on `mapId` should send a vote (open, a real option, not already the vote).
function VoteModel.canVote(view: View?, mapId: string): boolean
	if view == nil or view.Phase ~= "Open" or view.MyVote == mapId then
		return false
	end
	for _, option in view.Options do
		if option.MapId == mapId then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- (2026-10-22, Map Voting build, mv-screen: reference/map_voting/PLAN.md §6 O1-O7, §9 B3 / B6 / B11, §11 R2, §16 D2 /
-- D5 / D7 / D14 / D18; build/CONTRACT.md "Data contract"; record build/mv-screen/CHANGES.md) Mode options for the InkShot
-- vote screen (MapVotingScreenV2). An option is a map + a mode with an Id ("<MapId>:<ModeId>"); MyVote, WinnerOptionId
-- and the vote just sent name option Ids (MyVote by id; a MapId from an older server still resolves to the first option
-- on that map). Also the card's short mode name (CTF / TDM / FFA), REPLAY!, the default card, the roulette's hop schedule
-- (R2), the timer bar's clock and fraction (E5 / I4 / I5 / R1) and the card's map picture (MapPictures.For). Pure.
-- Everything above this section is unchanged (MapVotingScreenV1, the rollback, uses it).
------------------------------------------------------------------------------------------------

export type ModeOption = {
	Id: string, -- the option Id the server takes back (RequestMapVote { OptionId = Id })
	MapId: string,
	ModeId: string?,
	Mode: string, -- the card's mode tag ("CTF" / "TDM" / "FFA"; "" without a mode)
	Name: string, -- the map's display name (the card title)
	Replay: boolean, -- the map + mode just played (REPLAY!, D5)
	Votes: number,
	Mine: boolean,
	Leading: boolean, -- has the most votes (> 0); ties lead together
	Winner: boolean,
	Voters: { number }?,
}

export type ModeView = {
	Options: { ModeOption },
	Total: number,
	SecondsLeft: number, -- whole seconds (ceil), 0 once the time is up
	Remaining: number, -- exact seconds to EndsAt (>= 0)
	EndsAt: number?,
	MyVote: string?, -- an option Id: the server's MyVote, or the vote just sent while it has not answered
	WinnerOptionId: string?,
	Phase: Phase,
}

VoteModel.MAX_MODE_OPTIONS = 4 -- MapVotingScreenV2: three cards as drawn, a fourth cloned from the third (PLAN §14 C2)
VoteModel.VOTE_SECONDS = 10 -- the vote's length when RotationConfig.VoteDuration can't be read
VoteModel.MODE_SHORT = table.freeze({ CaptureTheFlag = "CTF", TeamDeathmatch = "TDM", FreeForAll = "FFA" })
VoteModel.ROULETTE = table.freeze({ First = 0.07, Last = 0.26, Grow = 1.22, Length = 1.15 }) -- R2 / D14 (s)

-- An option's Id: its Id, else "<MapId>:<ModeId>", else its MapId (an older server's map-only option); nil = not one.
function VoteModel.optionId(option: any): string?
	if type(option) ~= "table" then
		return nil
	end
	local id = option.Id
	if type(id) == "string" and id ~= "" then
		return id
	end
	local mapId = option.MapId
	if type(mapId) ~= "string" or mapId == "" then
		return nil
	end
	local modeId = option.ModeId
	if type(modeId) == "string" and modeId ~= "" then
		return mapId .. ":" .. modeId
	end
	return mapId
end

local modeCatalog: any = nil -- ReplicatedStorage.Shared.Modes.ModeCatalog (false = not there)

local function catalogShort(modeId: string): string?
	if modeCatalog == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local modes = if shared ~= nil then shared:FindFirstChild("Modes") else nil
		local module = if modes ~= nil then modes:FindFirstChild("ModeCatalog") else nil
		local ok, result = false, nil
		if module ~= nil and module:IsA("ModuleScript") then
			ok, result = pcall(require, module)
		end
		modeCatalog = if ok and type(result) == "table" then result else false
	end
	if modeCatalog == false or type(modeCatalog.Get) ~= "function" then
		return nil
	end
	local ok, entry = pcall(modeCatalog.Get, modeId)
	if ok and type(entry) == "table" and type(entry.ShortName) == "string" and entry.ShortName ~= "" then
		return entry.ShortName
	end
	return nil
end

-- The card's mode tag (D7): CTF / TDM / FFA for the classic modes, else ModeCatalog's ShortName in capitals, else the
-- id's capitals ("KingOfTheHill" -> "KOTH"); "" without a mode.
function VoteModel.modeShort(modeId: string?): string
	if type(modeId) ~= "string" or modeId == "" then
		return ""
	end
	local known = VoteModel.MODE_SHORT[modeId]
	if known ~= nil then
		return known
	end
	local short = catalogShort(modeId)
	if short ~= nil then
		return string.upper(short)
	end
	local capitals = string.gsub(modeId, "[^%u]", "")
	if #capitals >= 2 then
		return capitals
	end
	return string.upper(string.sub(modeId, 1, 3))
end

-- The option Id a vote field names: an option Id, else a MapId (the first option on that map), else nil.
local function resolveOption(value: any, ids: { [string]: boolean }, byMap: { [string]: string }): string?
	if type(value) ~= "string" or value == "" then
		return nil
	end
	if ids[value] then
		return value
	end
	return byMap[value]
end

--[[
	The InkShot vote's view: the options in server order (CTF, TDM, FFA, D18; at most MAX_MODE_OPTIONS, no repeated Id)
	with their Id, map, mode tag, REPLAY!, live counts, the viewer's vote (the server's MyVote, or `pending` = an option
	Id just sent while the server has not answered), the leaders, the seconds left and the lock / reveal (Revealed once
	WinnerOptionId (or WinnerMapId) names an option; pending votes no longer count then).
]]
function VoteModel.buildModes(vote: any, now: number, pending: string?): ModeView?
	if type(vote) ~= "table" or type(vote.Options) ~= "table" then
		return nil
	end
	local options: { ModeOption } = {}
	local ids: { [string]: boolean } = {}
	local byMap: { [string]: string } = {}
	local total = 0
	local best = 0
	for _, option in vote.Options do
		if #options >= VoteModel.MAX_MODE_OPTIONS then
			break
		end
		local id = VoteModel.optionId(option)
		if id == nil or ids[id] then
			continue
		end
		local mapId: string = if type(option.MapId) == "string" and option.MapId ~= "" then option.MapId else (string.match(id, "^([^:]+)") or id)
		local modeId: string? = if type(option.ModeId) == "string" and option.ModeId ~= "" then option.ModeId else string.match(id, ":(.+)$")
		local votes = if type(option.Votes) == "number" and option.Votes == option.Votes then math.max(0, math.floor(option.Votes)) else 0
		local name = if type(option.DisplayName) == "string" and option.DisplayName ~= "" then option.DisplayName else prettify(mapId)
		table.insert(options, {
			Id = id,
			MapId = mapId,
			ModeId = modeId,
			Mode = VoteModel.modeShort(modeId),
			Name = name,
			Replay = option.Replay == true,
			Votes = votes,
			Mine = false,
			Leading = false,
			Winner = false,
			Voters = VoteModel.voters(option.Voters),
		})
		ids[id] = true
		if byMap[mapId] == nil then
			byMap[mapId] = id
		end
		total += votes
		best = math.max(best, votes)
	end
	local winner = resolveOption(vote.WinnerOptionId, ids, byMap) or resolveOption(vote.WinnerMapId, ids, byMap)
	local mine = resolveOption(vote.MyVote, ids, byMap)
	if winner == nil and pending ~= nil then
		local sent = resolveOption(pending, ids, byMap)
		if sent ~= nil then
			mine = sent
		end
	end
	for _, option in options do
		option.Mine = option.Id == mine
		option.Leading = best > 0 and option.Votes == best
		option.Winner = option.Id == winner
	end
	local endsAt = if type(vote.EndsAt) == "number" and vote.EndsAt == vote.EndsAt then vote.EndsAt else nil
	local remaining = if endsAt ~= nil then math.max(0, endsAt - now) else 0
	local left = if endsAt ~= nil then math.max(0, math.ceil(endsAt - now - 1e-6)) else 0
	local phase: Phase = if winner ~= nil then "Revealed" elseif left <= 0 then "Locked" else "Open"
	return {
		Options = options,
		Total = total,
		SecondsLeft = left,
		Remaining = remaining,
		EndsAt = endsAt,
		MyVote = mine,
		WinnerOptionId = winner,
		Phase = phase,
	}
end

-- true when a press on the card of option `id` should send a vote (open, a real option, not already the vote).
function VoteModel.canVoteOption(view: ModeView?, id: string): boolean
	if view == nil or view.Phase ~= "Open" or view.MyVote == id then
		return false
	end
	for _, option in view.Options do
		if option.Id == id then
			return true
		end
	end
	return false
end

-- Who to show on a card: the server's Voters, with the viewer moved at once to the card they just pressed (`mine` =
-- the viewer's current or pending option Id); without Voters only the viewer (on their card).
function VoteModel.shownVotersOf(option: ModeOption, localUserId: number?, mine: string?): { number }
	local list: { number } = {}
	for _, userId in option.Voters or {} do
		if userId ~= localUserId then
			table.insert(list, userId)
		end
	end
	if localUserId ~= nil and mine == option.Id then
		table.insert(list, localUserId)
	end
	return list
end

-- The card a gamepad selection starts on (B6): the viewer's vote, else the middle card (the first of two).
function VoteModel.defaultCard(view: ModeView?): number?
	if view == nil or #view.Options == 0 then
		return nil
	end
	for index, option in view.Options do
		if option.Mine then
			return index
		end
	end
	return math.ceil(#view.Options / 2)
end

-- The roulette's hop times (R2, s from its start): 0.07 s apart at first, x1.22 each up to 0.26 s, while they start
-- before `length` (default 1.15 s: 8 hops, the last at 0.96 s).
function VoteModel.rouletteHops(length: number?): { number }
	local r = VoteModel.ROULETTE
	local stop = if type(length) == "number" and length == length then length else r.Length
	local hops: { number } = {}
	local t, interval = 0, r.First
	while t < stop and #hops < 64 do
		table.insert(hops, t)
		t += interval
		interval = math.min(r.Last, interval * r.Grow)
	end
	return hops
end

-- The card (one of `candidates`, card indices) the roulette's frame is on `t` s after its start: it hops through the
-- candidates in order and its last hop lands on `winner`; from Length on (or when `winner` isn't a candidate): `winner`.
function VoteModel.rouletteAt(t: number, candidates: { number }, winner: number, hops: { number }?): number
	local list = hops or VoteModel.rouletteHops()
	local count = #candidates
	local winnerAt = table.find(candidates, winner)
	if count == 0 or #list == 0 or winnerAt == nil or t ~= t or t >= VoteModel.ROULETTE.Length then
		return winner
	end
	local index = 1
	for k, at in list do
		if at <= t then
			index = k
		end
	end
	local offset = (winnerAt - 1 - (#list - 1)) % count
	return candidates[(index - 1 + offset) % count + 1]
end

-- The cards the roulette hops between (R2 / D14): the tied leaders, or every card when nobody voted; nil when there is
-- a clear winner, one card, or the server's pick is not among them (an admin pin wins without a tie).
function VoteModel.rouletteCandidates(view: ModeView): { number }?
	local options = view.Options
	if #options < 2 then
		return nil
	end
	local best = 0
	for _, option in options do
		best = math.max(best, option.Votes)
	end
	local list: { number } = {}
	local hasWinner = view.WinnerOptionId == nil
	for index, option in options do
		if option.Votes == best then
			table.insert(list, index)
			if option.Id == view.WinnerOptionId then
				hasWinner = true
			end
		end
	end
	if #list < 2 or not hasWinner then
		return nil
	end
	return list
end

local voteSeconds: number? = nil

-- The vote's length: RotationConfig.VoteDuration (10 s), else VOTE_SECONDS.
function VoteModel.voteSeconds(): number
	if voteSeconds == nil then
		local found = VoteModel.VOTE_SECONDS
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		local module = if config ~= nil then config:FindFirstChild("RotationConfig") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			local value = if ok and type(result) == "table" then result.VoteDuration else nil
			if type(value) == "number" and value == value and value > 0 then
				found = value
			end
		end
		voteSeconds = found
	end
	return voteSeconds :: number
end

-- The vote clock (E5 / I4 / I5 / R1): seconds since the vote opened (EndsAt - duration; negative before it) and the
-- timer bar's fraction (0 at the start .. 1 at EndsAt). Without EndsAt the vote is over: (duration, 1).
function VoteModel.voteClock(endsAt: number?, now: number, duration: number?): (number, number)
	local length = if type(duration) == "number" and duration == duration and duration > 0 then duration else VoteModel.voteSeconds()
	if type(endsAt) ~= "number" or endsAt ~= endsAt or type(now) ~= "number" or now ~= now then
		return length, 1
	end
	local elapsed = now - (endsAt - length)
	return elapsed, math.clamp(elapsed / length, 0, 1)
end

-- The timer bar's fraction (0 .. 1) from EndsAt (it fills from the middle outward, E5).
function VoteModel.barFraction(endsAt: number?, now: number, duration: number?): number
	local _, fraction = VoteModel.voteClock(endsAt, now, duration)
	return fraction
end

local mapPictures: any = nil -- ReplicatedStorage.Shared.Config.MapPictures (looked for again until it is there)

local function picturesModule(): any
	if mapPictures == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
		local module = if config ~= nil then config:FindFirstChild("MapPictures") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" then
				mapPictures = result
			end
		end
	end
	return mapPictures
end

-- The card picture of a map + mode (the user, 2026-10-22: the real pictures of the map): MapPictures.For(mapId, modeId)
-- (the mode's picture, else the map's default), else For(mapId); nil = the card keeps its template picture. `source` =
-- a MapPictures-like table (specs); without it the place's ReplicatedStorage.Shared.Config.MapPictures, if any.
function VoteModel.mapPicture(mapId: string?, modeId: string?, source: any?): string?
	if type(mapId) ~= "string" or mapId == "" then
		return nil
	end
	local pictures = if source ~= nil then source else picturesModule()
	if type(pictures) ~= "table" or type(pictures.For) ~= "function" then
		return nil
	end
	local function valid(value: any): string?
		return if type(value) == "string" and value ~= "" then value else nil
	end
	local ok, picture = pcall(pictures.For, mapId, modeId)
	local found = if ok then valid(picture) else nil
	if found == nil and modeId ~= nil then
		local again, fallback = pcall(pictures.For, mapId, nil)
		found = if again then valid(fallback) else nil
	end
	return found
end

return VoteModel
