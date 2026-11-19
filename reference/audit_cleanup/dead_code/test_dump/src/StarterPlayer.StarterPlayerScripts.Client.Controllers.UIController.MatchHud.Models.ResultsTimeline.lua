--!strict
--[[
	ResultsTimeline — the round end as ONE timeline (Chat 43): the end callout, the judge and the results
	board, as pure functions of time. MatchHud/RoundEnd plays it: it samples it every frame for the
	designer's JudgingScreen (Widgets/JudgeScreen) and ResultsScreen AND plays the results cues at its beats
	from the same frame (AudioController:Play), so the visuals and the drums cannot drift apart.

	Ending (MatchPhase Ended; e = seconds since the TimesUp / Finish callout, which also plays the TimesUp
	sting; JudgingScreen): the world dims, the stamp pops in big at the centre: "TIME'S UP!" (time) /
	"FINISH!" (a score / capture limit, sudden death) on a splat in the leading team's ink (grey for a tie).
	Judge (the Results phase; T = seconds since it began on this client; JudgingScreen):
	  0.00  the callout stamp shrinks away; "JUDGING" pops in, its dots bobbing
	  0.45  the bar rises in with the team pills, their zeros and the blobs
	  0.80  Drumroll  the race: both BigText numbers count up together at one rate (smoothstep) while the
	                  fills race in from the ends; the smaller side stops at its score, the winner keeps
	                  going                                                          cue JudgeDrumroll
	  3.45  Reveal    the hit, at the drumroll's end: the race lands on the final split (the winner's fill
	                  pushes), the splash bursts the blobs, the winner's stamp "<TEAM> WINS!" pops under
	                  the winner ("IT'S A TIE!" in the middle), the loser dims, JUDGING fades   cue JudgeReveal
	  4.75  Board     the results board opens over the judge (the judge fades out in 0.5 s)
	Board (b = T - Board; ResultsScreen):
	  b 0     the board fades / slides in: the team bar at the final split, the banner stamps in with
	          VICTORY! / DEFEAT / DRAW! ("<TEAM> WINS!" for players who were not in the round) on a splat in
	          the winner's ink                                cue Victory / Defeat / DrawJingle (players)
	  b 0.15  the WIN crown pops on the winner, the loser's name and number dim
	  b 0.35  the rows slide in from the outside, best first, both teams together (score, K / A / D, YOU /
	          MVP / LEFT tags)
	  b ~1.4  the XP panel (players) and LOBBY fade in; "+N XP" counts up while the bar fills (cues
	          XpTick; LevelUp after a level up); ~2.7 settled, until the vote (ResultsDuration 12 s)
	Reveal = Drumroll + the drumroll sample's playback length (AudioConfig) - RevealOverlap: the reveal IS the
	end of the drums, also with another sample. Reduced motion (UiFx.IsReducedMotion): the same beats and
	cues; no slides, no scale pops (fades and the counting stay).
	A cue plays when its beat is reached and is skipped when the sequence is more than its Late window past
	it (a hitch, a late screen): no pile of stale stingers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local JudgeModel = require(script.Parent.Parent.Parent.ViewModels.JudgeModel)

export type EndKind = "TimesUp" | "Finish"
export type Winner = "A" | "B" | "Draw" | "None" -- A = the left team (the viewer's)
export type Outcome = "Win" | "Loss" | "Draw" | "None" -- the viewer's (None = not in the round)
export type Stage = "Judge" | "Board"

export type Info = {
	ScoreA: number, -- the left team's final score
	ScoreB: number,
	Winner: Winner,
	Outcome: Outcome,
	Rows: number, -- rows of the longer team
	Xp: number?, -- XP gained this round (nil = no reward known: no count)
	LeveledUp: boolean?,
	XpKnownAt: number?, -- sequence time (T) the reward became known (later than the count: the count waits)
	Participant: boolean, -- the viewer has a row: the XP panel and the jingle
	Reduced: boolean?, -- reduced motion
	Judged: boolean?, -- false: no judge (no JudgingScreen / no two teams): the board opens at T = 0, no drums
}

export type BoardFrame = {
	B: number, -- seconds since the board opened
	Alpha: number, -- the board's frame (team bar, headers) fades in
	Offset: number, -- vertical slide of the team bar (board scale)
	BannerAlpha: number,
	BannerScale: number, -- the banner's stamp (UIScale)
	DropsScale: number,
	CrownAlpha: number,
	CrownScale: number,
	DimA: number, -- 0..1 the side dims (the loser)
	DimB: number,
	HeaderAlpha: number,
	XpAlpha: number,
	XpCount: number, -- 0..1 of the XP count (and the bar fill from its start to its end)
	LobbyAlpha: number,
	Settled: boolean,
}

export type EndingFrame = {
	Alpha: number, -- the callout stamp
	Scale: number,
	Backdrop: number, -- 0..1 of the authored dim
}

export type Cue = { Name: string, At: number, Cue: string, Late: number }

local ResultsTimeline = {}

local function drumrollLength(): number
	local spec = (AudioConfig.Cues :: any).JudgeDrumroll
	local sample = if spec ~= nil then (AudioConfig.Samples :: any)[spec.Sample] else nil
	local length = if sample ~= nil and type(sample.Length) == "number" then sample.Length else 2.7
	local pitch = if spec ~= nil and type(spec.Pitch) == "number" and spec.Pitch > 0 then spec.Pitch else 1
	return length / pitch
end

local DRUMROLL = 0.8
local REVEAL_OVERLAP = 0.05
local REVEAL = DRUMROLL + drumrollLength() - REVEAL_OVERLAP
local BOARD = REVEAL + 1.3

ResultsTimeline.Beats = table.freeze({
	-- the judge (T from the Results phase)
	CalloutOut = 0.2, -- the end callout's stamp shrinks away as JUDGING comes in
	Drumroll = DRUMROLL, -- the race starts with the drums
	Reveal = REVEAL, -- the hit (the end of the drumroll sample)
	RevealOverlap = REVEAL_OVERLAP,
	Board = BOARD, -- the results board opens over the judge
	JudgeFade = 0.5,
	-- the board (b = T - Board)
	BoardIn = 0.3,
	BoardSlide = 0.03,
	BannerPop = 0.38,
	Crown = 0.15,
	CrownPop = 0.35,
	DimIn = 0.25,
	Rows = 0.35,
	RowSlide = 0.32,
	RowStagger = 0.08, -- seconds between two ranks (shrinks so the rows take at most RowsSpan)
	RowsSpan = 0.6,
	XpAfterRows = 0.15,
	XpFade = 0.3,
	XpCountDelay = 0.25,
	XpCount = 0.9,
	XpTicks = 8, -- XpTick cues over the count (at most)
	Settle = 0.1,
})

ResultsTimeline.Ending = table.freeze({
	FirstAlpha = 0.45, -- visible in its first frame (with the sting), then fully in after FadeIn
	FadeIn = 0.12,
	BackdropIn = 0.25,
	Pop = 0.4, -- 0.55 -> 1.1 -> 1
	PopFrom = 0.55,
	Scale = 1.35, -- the callout stamp against the authored winner stamp
})

local B = ResultsTimeline.Beats
local E = ResultsTimeline.Ending

ResultsTimeline.Text = table.freeze({
	TimesUp = "TIME'S UP!",
	Finish = "FINISH!",
})

local function clamp01(x: number): number
	if x ~= x then
		return 0
	end
	return math.clamp(x, 0, 1)
end

local function progress(t: number, start: number, duration: number): number
	if duration <= 0 then
		return if t >= start then 1 else 0
	end
	return clamp01((t - start) / duration)
end

local function outCubic(u: number): number
	local v = 1 - u
	return 1 - v * v * v
end

local function smoothstep(u: number): number
	return u * u * (3 - 2 * u)
end

-- An overshoot that settles: from `from` to `peak` (60 % of the way), then to 1.
local function popCurve(u: number, from: number, peak: number): number
	if u <= 0 then
		return from
	end
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return from + (peak - from) * outCubic(u / 0.55)
	end
	return peak + (1 - peak) * smoothstep((u - 0.55) / 0.45)
end

ResultsTimeline.popCurve = popCurve

-- The end callout's words for the callout id (Notify Callout TimesUp / Finish).
function ResultsTimeline.endText(kind: EndKind?): string
	return if kind == "Finish" then ResultsTimeline.Text.Finish else ResultsTimeline.Text.TimesUp
end

-- Without the callout (a late screen): the end kind from the results' Winner.Reason.
function ResultsTimeline.endKindFor(reason: string?): EndKind
	if reason == "Score limit" or reason == "Capture limit" or reason == "Sudden death" then
		return "Finish"
	end
	return "TimesUp"
end

-- The end callout at e seconds: on screen from its first frame (the sting plays with the same message).
function ResultsTimeline.ending(e: number, reduced: boolean?): EndingFrame
	return {
		Alpha = E.FirstAlpha + (1 - E.FirstAlpha) * progress(e, 0, E.FadeIn),
		Scale = if reduced then 1 else popCurve(progress(e, 0, E.Pop), E.PopFrom, 1.1),
		Backdrop = progress(e, 0, E.BackdropIn),
	}
end

-- The callout stamp leaving as the judge starts (T from the Results phase): alpha and scale.
function ResultsTimeline.calloutOut(t: number, reduced: boolean?): (number, number)
	local u = progress(t, 0, B.CalloutOut)
	return 1 - u, if reduced then 1 else 1 - 0.4 * outCubic(u)
end

-- The judge's beats for JudgeModel.sample (score modes race on them).
function ResultsTimeline.judgeTiming(): JudgeModel.Timing
	return { TitleEnd = B.Drumroll, Reveal = B.Reveal, Stamp = B.Reveal, Resolve = B.Board, Fade = B.JudgeFade }
end

function ResultsTimeline.stage(t: number): Stage
	return if t >= B.Board then "Board" else "Judge"
end

-- The judge stays on screen until it faded out under the board.
function ResultsTimeline.judgeVisible(t: number): boolean
	return t < B.Board + B.JudgeFade
end

-- Seconds between two ranks for `rows` rows (the rows take at most RowsSpan).
function ResultsTimeline.stagger(rows: number): number
	if rows <= 1 then
		return 0
	end
	return math.min(B.RowStagger, B.RowsSpan / (rows - 1))
end

-- The rows' end (b: the last rank landed).
function ResultsTimeline.rowsEnd(rows: number): number
	return B.Rows + ResultsTimeline.stagger(rows) * math.max(0, rows - 1) + B.RowSlide
end

function ResultsTimeline.xpAt(rows: number): number
	return ResultsTimeline.rowsEnd(rows) + B.XpAfterRows
end

-- When the board opens (T): after the judge, or at once without one.
function ResultsTimeline.boardAt(info: Info): number
	return if info.Judged == false then 0 else B.Board
end

-- When the XP count starts (b): after the Xp beat, or once the reward is known when it came later.
function ResultsTimeline.xpCountAt(info: Info): number
	local planned = ResultsTimeline.xpAt(info.Rows) + B.XpCountDelay
	local known = info.XpKnownAt
	local boardAt = ResultsTimeline.boardAt(info)
	if known ~= nil and known - boardAt + 0.1 > planned then
		return known - boardAt + 0.1
	end
	return planned
end

function ResultsTimeline.settledAt(info: Info): number
	return ResultsTimeline.xpCountAt(info) + B.XpCount + B.Settle
end

-- One row (rank 1 = the best) at board time b: its alpha and its sideways offset (team width scale,
-- away from the centre: the caller signs it per team).
function ResultsTimeline.row(b: number, rank: number, rows: number, reduced: boolean?): (number, number)
	local start = B.Rows + ResultsTimeline.stagger(rows) * (rank - 1)
	local u = progress(b, start, B.RowSlide)
	local alpha = clamp01(u * 1.6)
	if reduced then
		return alpha, 0
	end
	return alpha, (1 - outCubic(u)) * 0.12
end

function ResultsTimeline.jingleFor(outcome: Outcome): string?
	if outcome == "Win" then
		return "Victory"
	elseif outcome == "Loss" then
		return "Defeat"
	elseif outcome == "Draw" then
		return "DrawJingle"
	end
	return nil
end

-- The results cues of a round end in time order (At = T, from the Results phase).
function ResultsTimeline.cues(info: Info): { Cue }
	local list: { Cue } = {}
	local boardAt = ResultsTimeline.boardAt(info)
	if info.Judged ~= false then
		table.insert(list, { Name = "Drumroll", At = B.Drumroll, Cue = "JudgeDrumroll", Late = 0.25 })
		table.insert(list, { Name = "Reveal", At = B.Reveal, Cue = "JudgeReveal", Late = 0.35 })
	end
	local jingle = if info.Participant then ResultsTimeline.jingleFor(info.Outcome) else nil
	if jingle ~= nil then
		table.insert(list, { Name = "Jingle", At = boardAt, Cue = jingle, Late = 1 })
	end
	local xp = info.Xp
	if info.Participant and xp ~= nil and xp > 0 then
		local start = boardAt + ResultsTimeline.xpCountAt(info)
		local ticks = math.clamp(math.ceil(xp / 25), 1, B.XpTicks)
		for index = 1, ticks do
			table.insert(list, { Name = "XpTick" .. index, At = start + B.XpCount * (index - 1) / ticks, Cue = "XpTick", Late = 0.15 })
		end
		if info.LeveledUp == true then
			table.insert(list, { Name = "LevelUp", At = start + B.XpCount, Cue = "LevelUp", Late = 1 })
		end
	end
	table.sort(list, function(x: Cue, y: Cue): boolean
		if x.At ~= y.At then
			return x.At < y.At
		end
		return x.Name < y.Name
	end)
	return list
end

-- The board at board time b (b = T - Beats.Board).
function ResultsTimeline.board(b: number, info: Info): BoardFrame
	local reduced = info.Reduced == true
	local winner = info.Winner
	local inU = progress(b, 0, B.BoardIn)
	local bannerU = progress(b, 0, B.BannerPop)
	local crownU = progress(b, B.Crown, B.CrownPop)
	local crown = winner == "A" or winner == "B"
	local dim = progress(b, B.Crown, B.DimIn)
	local rows = math.max(0, info.Rows)
	local xpAt = ResultsTimeline.xpAt(rows)
	return {
		B = b,
		Alpha = inU,
		Offset = if reduced then 0 else (1 - outCubic(inU)) * -B.BoardSlide,
		BannerAlpha = progress(b, 0, 0.12),
		BannerScale = if reduced then 1 else popCurve(bannerU, 1.3, 0.92),
		DropsScale = if reduced then 1 else popCurve(bannerU, 0.3, 1.2),
		CrownAlpha = if crown then progress(b, B.Crown, 0.1) else 0,
		CrownScale = if crown and not reduced then popCurve(crownU, 0.3, 1.18) else 1,
		DimA = if winner == "B" then dim else 0,
		DimB = if winner == "A" then dim else 0,
		HeaderAlpha = progress(b, B.Rows - 0.1, 0.25),
		XpAlpha = if info.Participant then progress(b, xpAt, B.XpFade) else 0,
		XpCount = progress(b, ResultsTimeline.xpCountAt(info), B.XpCount),
		LobbyAlpha = progress(b, xpAt, B.XpFade),
		Settled = b >= ResultsTimeline.settledAt(info),
	}
end

-- The board's final look (a late screen, specs).
function ResultsTimeline.final(info: Info): BoardFrame
	return ResultsTimeline.board(ResultsTimeline.settledAt(info) + 1, info)
end

------------------------------------------------------------------------------------------------
-- (match end build, 2026-10-09; reference/match_end/CONTRACT.md §6) The round-end SHOW: MVP shot →
-- the team bars (JudgingMeterScreen) → the top-5 line-up, joined by ink wipes, on the same clock T (the
-- Results phase) and with the same cue rules as the judge + board above, which stay for
-- MatchEndConfig.Enabled = false and for results without a Showcase.
--
-- Each present part gets a slot: its wipe starts at Start, the screen is fully covered at Swap (the stage
-- and the screens swap under the cover), the wipe opens at Reveal (the part's local clock is 0 there) and
-- the next part's wipe starts at Finish (math.huge for the last part: it holds until the vote). A skipped
-- part closes the gap (no MVP: the judge starts at 0; no teams: no judge).
------------------------------------------------------------------------------------------------

export type ShowPart = "Mvp" | "Judge" | "Lineup"
export type ShowParts = { Mvp: boolean, Judge: boolean, Lineup: boolean }
export type WipeTiming = { Cover: number, Hold: number, Reveal: number }
export type ShowSlot = { Part: ShowPart, Start: number, Swap: number, Reveal: number, Finish: number }
export type ShowFrame = {
	Part: ShowPart?, -- the part on screen (nil before the first swap: the end callout still shows)
	Slot: number, -- its index in the schedule (0 before the first swap)
	Local: number, -- the part's local clock (T - its Reveal); negative while its wipe covers and holds
	Wipe: number?, -- the slot whose wipe runs now, nil when none does
	WipeT: number, -- that wipe's clock (T - its Start)
	Released: boolean, -- that wipe opens (T >= its Reveal)
}
export type ShowInfo = {
	MvpPresent: boolean?, -- the MVP banner's cue
	Cards: number?, -- line-up cards (one pop cue each)
	-- (Top 3 build, 2026-10-21) "Top3": per rank a Super Jump landing and its plate's pop (MatchEndConfig.Top3.Land,
	-- 3rd first, 1st last), the XP count from Top3.ButtonsAt; else today's card pops
	Style: string?,
}

local SHOW_ORDER: { ShowPart } = { "Mvp", "Judge", "Lineup" }

-- The wipe timing of a kind ("Goo", "Splat", "Cut"); `cover` / `reveal` = the wipe module's own cover time and
-- reveal length when known (else MatchEndConfig.Timeline's).
function ResultsTimeline.wipeTiming(kind: string?, cover: number?, reveal: number?): WipeTiming
	local tl = MatchEndConfig.Timeline
	if kind == "Cut" then
		return { Cover = 0, Hold = 0, Reveal = 0 }
	end
	local coverAt = if type(cover) == "number" and cover == cover and cover >= 0 then cover + 0.05 else tl.WipeCover
	local revealFor = if type(reveal) == "number" and reveal == reveal and reveal >= 0 then reveal else tl.WipeReveal
	return { Cover = coverAt, Hold = tl.WipeHold, Reveal = revealFor }
end

-- The part lengths (wipe start to the next wipe start), from MatchEndConfig.Timeline.
function ResultsTimeline.partLengths(): { [string]: number }
	local tl = MatchEndConfig.Timeline
	return { Mvp = tl.MvpLength, Judge = tl.JudgeLength, Lineup = tl.LineupLength }
end

function ResultsTimeline.showSchedule(parts: ShowParts, wipe: WipeTiming?, lengths: { [string]: number }?): { ShowSlot }
	local timing = wipe or ResultsTimeline.wipeTiming("Goo")
	local length = lengths or ResultsTimeline.partLengths()
	local slots: { ShowSlot } = {}
	local start = 0
	for _, part in SHOW_ORDER do
		if (parts :: any)[part] == true then
			local swap = start + timing.Cover
			table.insert(slots, {
				Part = part,
				Start = start,
				Swap = swap,
				Reveal = swap + timing.Hold,
				Finish = math.huge,
			})
			start += math.max(length[part] or 0, timing.Cover + timing.Hold + timing.Reveal)
		end
	end
	for index = 1, #slots - 1 do
		slots[index].Finish = slots[index + 1].Start
	end
	return slots
end

-- The planned length of a schedule: every part's length (the line-up's nominal one included).
function ResultsTimeline.showLength(schedule: { ShowSlot }, lengths: { [string]: number }?): number
	local length = lengths or ResultsTimeline.partLengths()
	local last = schedule[#schedule]
	if last == nil then
		return 0
	end
	return last.Start + (length[last.Part] or 0)
end

-- The slot of a part, or nil when the show has no such part.
function ResultsTimeline.slotOf(schedule: { ShowSlot }, part: ShowPart): (ShowSlot?, number)
	for index, slot in schedule do
		if slot.Part == part then
			return slot, index
		end
	end
	return nil, 0
end

function ResultsTimeline.showAt(t: number, schedule: { ShowSlot }, wipe: WipeTiming?): ShowFrame
	local timing = wipe or ResultsTimeline.wipeTiming("Goo")
	local frame: ShowFrame = { Part = nil, Slot = 0, Local = 0, Wipe = nil, WipeT = 0, Released = false }
	for index, slot in schedule do
		if t >= slot.Swap then
			frame.Part = slot.Part
			frame.Slot = index
			frame.Local = t - slot.Reveal
		end
		if t >= slot.Start and t < slot.Reveal + timing.Reveal and frame.Wipe == nil then
			frame.Wipe = index
			frame.WipeT = t - slot.Start
			frame.Released = t >= slot.Reveal
		end
	end
	return frame
end

-- The judge's timing in the show: the drums' beats as in the judge above, with the user's reference video's
-- suspense (score numbers shuffle, then "??", then the reveal on the hit), and it never fades on its own (the
-- next wipe covers it).
function ResultsTimeline.meterTiming(): JudgeModel.Timing
	return {
		TitleEnd = B.Drumroll,
		Reveal = B.Reveal,
		Stamp = B.Reveal,
		Resolve = math.huge,
		Fade = B.JudgeFade,
		Suspense = true,
	}
end

-- The show's cues in time order (At = T): the MVP banner's hit, the judge's drumroll and hit (shifted to its
-- slot), the jingle when the line-up opens (players in the round), a pop per line-up card, and the XP count
-- of the line-up's XP strip.
function ResultsTimeline.showCues(schedule: { ShowSlot }, info: Info, show: ShowInfo?): { Cue }
	local list: { Cue } = {}
	local extra: ShowInfo = show or {}
	local mvp = ResultsTimeline.slotOf(schedule, "Mvp")
	if mvp ~= nil and extra.MvpPresent ~= false then
		table.insert(list, { Name = "MvpReveal", At = mvp.Reveal + MatchEndConfig.Mvp.BannerAt, Cue = "MvpReveal", Late = 0.35 })
	end
	local judge = ResultsTimeline.slotOf(schedule, "Judge")
	if judge ~= nil then
		table.insert(list, { Name = "Drumroll", At = judge.Reveal + B.Drumroll, Cue = "JudgeDrumroll", Late = 0.25 })
		table.insert(list, { Name = "Reveal", At = judge.Reveal + B.Reveal, Cue = "JudgeReveal", Late = 0.35 })
	end
	local lineup = ResultsTimeline.slotOf(schedule, "Lineup")
	if lineup ~= nil then
		local jingle = if info.Participant then ResultsTimeline.jingleFor(info.Outcome) else nil
		if jingle ~= nil then
			table.insert(list, { Name = "Jingle", At = lineup.Reveal, Cue = jingle, Late = 1 })
		end
		local top5 = MatchEndConfig.Top5
		local buttonsAt = top5.ButtonsAt
		if extra.Style == "Top3" then
			-- (Top 3 build) each rank's Super Jump landing, then its plate's pop (3rd first, 1st last)
			local top3 = MatchEndConfig.Top3
			buttonsAt = top3.ButtonsAt
			local count = math.clamp(math.floor(extra.Cards or 0), 0, top3.Count)
			for rank = 1, count do
				local land = lineup.Reveal + (top3.Land[rank] or 0)
				table.insert(list, { Name = "Top3Land" .. rank, At = land, Cue = "SuperJumpLand", Late = 0.15 })
				table.insert(list, { Name = "LineupPop" .. rank, At = land + top3.PlateDelay, Cue = "LineupPop", Late = 0.15 })
			end
		else
			local cards = math.clamp(math.floor(extra.Cards or 0), 0, MatchEndConfig.TopCount)
			for index = 1, cards do
				-- rank `cards` pops first, rank 1 last (the reference's order: the best comes in last)
				table.insert(list, {
					Name = "LineupPop" .. index,
					At = lineup.Reveal + top5.CardsAt + top5.CardStagger * (cards - index),
					Cue = "LineupPop",
					Late = 0.15,
				})
			end
		end
		local xp = info.Xp
		if info.Participant and xp ~= nil and xp > 0 then
			local start = lineup.Reveal + buttonsAt
			local ticks = math.clamp(math.ceil(xp / 25), 1, B.XpTicks)
			for index = 1, ticks do
				table.insert(list, { Name = "XpTick" .. index, At = start + B.XpCount * (index - 1) / ticks, Cue = "XpTick", Late = 0.15 })
			end
			if info.LeveledUp == true then
				table.insert(list, { Name = "LevelUp", At = start + B.XpCount, Cue = "LevelUp", Late = 1 })
			end
		end
	end
	table.sort(list, function(x: Cue, y: Cue): boolean
		if x.At ~= y.At then
			return x.At < y.At
		end
		return x.Name < y.Name
	end)
	return list
end

return table.freeze(ResultsTimeline)
