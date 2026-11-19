--!strict
--[[
	JudgeModel — the end-of-match judge reveal (INKWAVE_Systems.md §4.3), as a pure function of time.
	Every team mode is judged (MatchResults with two or more teams): Turf War by its inked turf
	(percentages), the other team modes by their final team scores (whole numbers). Free-for-all
	results carry no teams: no judge, the results screen opens at once.

	0–0.8 s "JUDGING" + dots; the bar slides in at 0.45 s showing zeros · 0.8–2.3 s both bars grow
	to 43 % of the track while the numbers shuffle (every 0.05 s) · 2.3–3.45 s "??.?%" ("??" for
	scores) with jitter · 3.45 s reveal: the bars overshoot (easeOutBack 2.2) to the relative split
	a/(a+b) over 0.55 s, meeting in a splash at 3.62 s, and the numbers count up over 0.45 s ·
	3.75 s winner stamp "<TEAM> WINS!" / "IT'S A TIE!", the loser dims and the title fades · 5.1 s the
	results screen opens at once and the judge overlay fades out over it (0.6 s).

	Display rules (GAMEPLAY.md Q2): the winner comes from MatchResults (only exactly equal counts are a
	draw: "IT'S A TIE!"); when different turf counts print the same with one decimal, both sides are
	shown with two decimals.

	(Chat 43, wave H) Score modes (Team Deathmatch splats, Capture the Flag captures) RACE instead of the
	turf shuffle: from TitleEnd (the drumroll's start) both numbers count up together at one rate
	(smoothstep) while the fills race in from the ends (each side's share of both scores), the smaller
	side stops at its score and the winner keeps going until Reveal (the drumroll's end): the fills meet
	at the final split (the winner's fill pushes a little), the splash bursts, the winner's stamp pops
	at once, the loser dims, the title fades; at Resolve the results board opens and the judge fades.
	The beats come from the round-end timeline (MatchHud/Models/ResultsTimeline.judgeTiming, so the
	visuals follow the drumroll sample); JudgeModel.ScoreTiming holds the same defaults.

	(match end build, 2026-10-09; the user's reference video) A timing with Suspense = true plays a score
	judge the INKWAVE way instead of the open race: from TitleEnd both fills grow evenly to GrowTarget while
	the numbers shuffle, from SuspenseStart (default: the turf timeline's share of TitleEnd..Reveal) they
	hide behind "??" while the fronts jostle, and on Reveal the fills overshoot to the final split and the
	numbers count up; the fills meet in the splash and the winner's stamp follows (TitleOut, Dim as above).
	The round-end show's bars (MatchHud/Screens/JudgingMeterScreen, ResultsTimeline.meterTiming) use it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Easing = require(script.Parent.Easing)
local Format = require(script.Parent.Format)
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)

type MatchResults = MatchTypes.MatchResults

export type WinnerSide = "A" | "B" | "Draw"

export type JudgeKind = "Turf" | "Score"

export type JudgeData = {
	Kind: JudgeKind?, -- nil = "Turf"
	FractionA: number, -- Turf: 0..1 of scoreable turf; Score: the side's share of both scores (left = viewer's team)
	FractionB: number,
	ScoreA: number?, -- Score: the final team scores
	ScoreB: number?,
	TeamA: number,
	TeamB: number,
	NameA: string,
	NameB: string,
	Winner: WinnerSide,
}

export type JudgePhase = "Title" | "Grow" | "Suspense" | "Reveal" | "Stamp" | "Done"

export type JudgeFrame = {
	Phase: JudgePhase,
	Dots: number, -- 0..3 animated title dots
	BarIn: number, -- 0..1 entrance of the bar, the team pills and the numbers
	BarA: number, -- fraction of the track filled from the left
	BarB: number, -- fraction filled from the right
	TextA: string, -- zeros until the shuffle starts
	TextB: string,
	ShowNumbers: boolean, -- the numbers are live (shuffling, hidden or counting)
	Jitter: number, -- 0..1 bar jitter strength
	SplashAge: number, -- seconds since the bars met (-1 before)
	ShowStamp: boolean,
	StampText: string,
	StampPop: number, -- 0..1 stamp entrance
	Dim: number, -- 0..1 the loser's number and pill dim (no loser on a draw)
	TitleAlpha: number, -- the title fades once the winner is stamped
	Alpha: number, -- overlay opacity (fades out after Resolve)
	Finished: boolean,
}

local JudgeModel = {}

JudgeModel.Timeline = table.freeze({
	BarIn = 0.45,
	BarInDuration = 0.2,
	TitleEnd = 0.8,
	GrowDuration = 1.5,
	GrowTarget = 0.43,
	ShuffleInterval = 0.05,
	SuspenseStart = 2.3,
	Reveal = 3.45,
	RevealBars = 0.55,
	RevealOvershoot = 2.2,
	CountUp = 0.45,
	Stamp = 3.75,
	StampPop = 0.35,
	DimDuration = 0.25,
	TitleOut = 0.25,
	Resolve = 5.1, -- the results screen opens here, under the fading judge overlay
	Fade = 0.6,
})

local T = JudgeModel.Timeline

-- The bars meet when the overshooting reveal first reaches the split (easeOutBack crosses 1 at
-- 1 / (overshoot + 1) of its run): 3.62 s, as in the INKWAVE reference.
JudgeModel.CollideAt = T.Reveal + T.RevealBars / (T.RevealOvershoot + 1)

-- (Chat 43) The beats of the score race (seconds from the judge's start).
export type Timing = {
	TitleEnd: number, -- the race starts (the drumroll)
	Reveal: number, -- the race ends on the hit (the drumroll's end)
	Stamp: number, -- the winner's stamp pops
	Resolve: number, -- the results board opens; the judge fades out
	Fade: number,
	-- (match end build) true = the score judge hides its numbers ("??") before the hit, like turf
	Suspense: boolean?,
	SuspenseStart: number?, -- the "??" from here (default: proportional to the turf timeline)
}

JudgeModel.ScoreTiming = table.freeze({
	TitleEnd = 0.8,
	Reveal = 3.45,
	Stamp = 3.45,
	Resolve = 4.75,
	Fade = 0.5,
} :: Timing)

JudgeModel.RacePush = 0.025 -- track fraction the winner's fill pushes past the split on the hit
JudgeModel.RacePushTime = 0.35

-- One decimal, or two when one decimal would print a tie between different counts (an exact
-- draw keeps one decimal: the stamp already says IT'S A TIE!).
function JudgeModel.decimalsFor(fractionA: number, fractionB: number): number
	if fractionA ~= fractionB and string.format("%.1f", fractionA * 100) == string.format("%.1f", fractionB * 100) then
		return 2
	end
	return 1
end

-- Final display strings for both sides (two decimals when one decimal would tie).
function JudgeModel.formatPair(fractionA: number, fractionB: number): (string, string, number)
	local decimals = JudgeModel.decimalsFor(fractionA, fractionB)
	return Format.percent(fractionA, decimals), Format.percent(fractionB, decimals), decimals
end

function JudgeModel.stampText(data: JudgeData): string
	if data.Winner == "Draw" then
		return "IT'S A TIE!"
	end
	local name = if data.Winner == "A" then data.NameA else data.NameB
	return string.upper(name) .. " WINS!"
end

-- Relative split a/(a+b) used by the revealed bars (0.5 each when nothing was painted / scored).
function JudgeModel.split(fractionA: number, fractionB: number): (number, number)
	local total = fractionA + fractionB
	if not (total > 0) then
		return 0.5, 0.5
	end
	return fractionA / total, fractionB / total
end

local function isScore(data: JudgeData): boolean
	return data.Kind == "Score"
end

-- The number shown for one side once `amount` (0..1) of it has counted up.
local function valueText(data: JudgeData, side: number, amount: number, decimals: number): string
	if isScore(data) then
		local score = if side == 0 then data.ScoreA or 0 else data.ScoreB or 0
		return tostring(math.floor(score * amount + 0.5))
	end
	return Format.percent((if side == 0 then data.FractionA else data.FractionB) * amount, decimals)
end

local function shuffleText(data: JudgeData, t: number, seed: number, side: number): string
	local tick = math.floor(t / T.ShuffleInterval)
	local rng = Random.new(seed * 7919 + tick * 2 + side)
	if isScore(data) then
		local top = math.max(10, math.ceil(math.max(data.ScoreA or 0, data.ScoreB or 0) * 1.5))
		return tostring(rng:NextInteger(0, top))
	end
	return Format.percent(rng:NextNumber(0.1, 0.7), 1)
end

-- "??.?%" for turf, "??" for scores.
function JudgeModel.hiddenText(data: JudgeData): string
	return if isScore(data) then "??" else "??.?%"
end

--[[
	(Chat 43) The score race at progress u (0..1 from TitleEnd to Reveal): both sides count up at one rate
	(the top score's, smoothstep: a soft start with the drumroll, a slow last stretch into the hit), the
	smaller side stops at its score. Returns the exact values and the two fills: each side's share of both
	scores, so the fills meet at the final split at u = 1 (they grow to half each when both are 0).
]]
function JudgeModel.race(u: number, a: number, b: number): (number, number, number, number)
	local x = Easing.clamp01(u)
	local eased = x * x * (3 - 2 * x)
	local scoreA, scoreB = math.max(0, a), math.max(0, b)
	local total = scoreA + scoreB
	if not (total > 0) then
		return 0, 0, 0.5 * eased, 0.5 * eased
	end
	local counted = math.max(scoreA, scoreB) * eased
	local va, vb = math.min(scoreA, counted), math.min(scoreB, counted)
	return va, vb, va / total, vb / total
end

-- A push that rises and falls back (the winner's fill past the split on the hit).
local function bump(u: number): number
	if u <= 0 or u >= 1 then
		return 0
	end
	return math.sin(math.pi * u) * (1 - u)
end

-- (match end build, 2026-10-09) When the "??" starts in a suspense judge: the turf timeline's share of
-- TitleEnd..Reveal unless the timing names it.
function JudgeModel.suspenseStart(timing: Timing): number
	if type(timing.SuspenseStart) == "number" then
		return timing.SuspenseStart :: number
	end
	local share = (T.SuspenseStart - T.TitleEnd) / (T.Reveal - T.TitleEnd)
	return timing.TitleEnd + share * math.max(0, timing.Reveal - timing.TitleEnd)
end

-- (match end build, 2026-10-09) When a suspense judge's fills meet (the overshooting reveal first reaches the
-- split, as JudgeModel.CollideAt for turf) and when its stamp pops (just after, like turf's 3.75 s).
function JudgeModel.suspenseBeats(timing: Timing): (number, number)
	local collide = timing.Reveal + T.RevealBars / (T.RevealOvershoot + 1)
	return collide, math.max(timing.Stamp, collide + (T.Stamp - JudgeModel.CollideAt))
end

-- (match end build, 2026-10-09) A score judge with suspense (see the header): shuffle, "??", then the reveal.
local function sampleSuspense(t: number, data: JudgeData, timing: Timing, seed: number): JudgeFrame
	local frame: JudgeFrame = {
		Phase = "Title",
		Dots = math.floor((math.max(t, 0) * 4) % 4),
		BarIn = Easing.outCubic(Easing.progress(t, T.BarIn, T.BarInDuration)),
		BarA = 0,
		BarB = 0,
		TextA = "0",
		TextB = "0",
		ShowNumbers = false,
		Jitter = 0,
		SplashAge = -1,
		ShowStamp = false,
		StampText = JudgeModel.stampText(data),
		StampPop = 0,
		Dim = 0,
		TitleAlpha = 1,
		Alpha = 1,
		Finished = false,
	}
	if t < timing.TitleEnd then
		return frame
	end
	local suspenseAt = JudgeModel.suspenseStart(timing)
	local grow = Easing.outCubic(Easing.progress(t, timing.TitleEnd, math.max(0.05, suspenseAt - timing.TitleEnd))) * T.GrowTarget
	frame.BarA, frame.BarB = grow, grow
	frame.ShowNumbers = true
	if t < suspenseAt then
		frame.Phase = "Grow"
		frame.TextA = shuffleText(data, t, seed, 0)
		frame.TextB = shuffleText(data, t, seed, 1)
		return frame
	end
	if t < timing.Reveal then
		frame.Phase = "Suspense"
		frame.TextA, frame.TextB = JudgeModel.hiddenText(data), JudgeModel.hiddenText(data)
		frame.Jitter = Easing.progress(t, suspenseAt, timing.Reveal - suspenseAt)
		return frame
	end
	local splitA, splitB = JudgeModel.split(data.FractionA, data.FractionB)
	local barProgress = Easing.outBack(Easing.progress(t, timing.Reveal, T.RevealBars), T.RevealOvershoot)
	frame.BarA = Easing.lerp(T.GrowTarget, splitA, barProgress)
	frame.BarB = Easing.lerp(T.GrowTarget, splitB, barProgress)
	local count = Easing.outCubic(Easing.progress(t, timing.Reveal, T.CountUp))
	frame.TextA = valueText(data, 0, count, 0)
	frame.TextB = valueText(data, 1, count, 0)
	frame.Phase = "Reveal"
	local collideAt, stampAt = JudgeModel.suspenseBeats(timing)
	if t >= collideAt then
		frame.SplashAge = t - collideAt
	end
	if t >= stampAt then
		frame.Phase = "Stamp"
		frame.ShowStamp = true
		frame.StampPop = Easing.progress(t, stampAt, T.StampPop)
		frame.Dim = if data.Winner == "Draw" then 0 else Easing.progress(t, stampAt, T.DimDuration)
		frame.TitleAlpha = 1 - Easing.progress(t, stampAt, T.TitleOut)
	end
	if t >= timing.Resolve then
		frame.Phase = "Done"
		frame.Alpha = 1 - Easing.progress(t, timing.Resolve, timing.Fade)
		frame.Finished = t >= timing.Resolve + timing.Fade
	end
	return frame
end

-- (Chat 43) The judge of a score mode: the race on `timing` (see the header).
local function sampleRace(t: number, data: JudgeData, timing: Timing): JudgeFrame
	local scoreA, scoreB = math.max(0, data.ScoreA or 0), math.max(0, data.ScoreB or 0)
	local frame: JudgeFrame = {
		Phase = "Title",
		Dots = math.floor((math.max(t, 0) * 4) % 4),
		BarIn = Easing.outCubic(Easing.progress(t, T.BarIn, T.BarInDuration)),
		BarA = 0,
		BarB = 0,
		TextA = "0",
		TextB = "0",
		ShowNumbers = false,
		Jitter = 0,
		SplashAge = -1,
		ShowStamp = false,
		StampText = JudgeModel.stampText(data),
		StampPop = 0,
		Dim = 0,
		TitleAlpha = 1,
		Alpha = 1,
		Finished = false,
	}
	if t < timing.TitleEnd then
		return frame
	end
	frame.ShowNumbers = true
	local u = Easing.progress(t, timing.TitleEnd, timing.Reveal - timing.TitleEnd)
	local va, vb, fa, fb = JudgeModel.race(u, scoreA, scoreB)
	if t < timing.Reveal then
		frame.Phase = "Grow"
		frame.TextA = tostring(math.floor(va + 1e-6))
		frame.TextB = tostring(math.floor(vb + 1e-6))
		frame.BarA, frame.BarB = fa, fb
		return frame
	end
	frame.Phase = "Reveal"
	frame.TextA, frame.TextB = tostring(math.floor(scoreA + 1e-6)), tostring(math.floor(scoreB + 1e-6))
	local push = JudgeModel.RacePush * bump(Easing.progress(t, timing.Reveal, JudgeModel.RacePushTime))
	if data.Winner == "A" then
		fa, fb = fa + push, fb - push
	elseif data.Winner == "B" then
		fa, fb = fa - push, fb + push
	end
	frame.BarA, frame.BarB = math.max(0, fa), math.max(0, fb)
	frame.SplashAge = t - timing.Reveal
	if t >= timing.Stamp then
		frame.Phase = "Stamp"
		frame.ShowStamp = true
		frame.StampPop = Easing.progress(t, timing.Stamp, T.StampPop)
		frame.Dim = if data.Winner == "Draw" then 0 else Easing.progress(t, timing.Stamp, T.DimDuration)
		frame.TitleAlpha = 1 - Easing.progress(t, timing.Stamp, T.TitleOut)
	end
	if t >= timing.Resolve then
		frame.Phase = "Done"
		frame.Alpha = 1 - Easing.progress(t, timing.Resolve, timing.Fade)
		frame.Finished = t >= timing.Resolve + timing.Fade
	end
	return frame
end

--[[
	The judge at time t. Turf: the INKWAVE timeline above (Timeline). Score modes: the race on `timing`
	(default ScoreTiming; the round end passes ResultsTimeline.judgeTiming()).
]]
function JudgeModel.sample(t: number, data: JudgeData, seed: number?, timing: Timing?): JudgeFrame
	if isScore(data) then
		local race = timing or JudgeModel.ScoreTiming
		if race.Suspense == true then
			return sampleSuspense(t, data, race, seed or 1) -- (match end build)
		end
		return sampleRace(t, data, race)
	end
	local rngSeed = seed or 1
	local decimals = if isScore(data) then 0 else JudgeModel.decimalsFor(data.FractionA, data.FractionB)
	local zeroA, zeroB = valueText(data, 0, 0, 1), valueText(data, 1, 0, 1)
	local frame: JudgeFrame = {
		Phase = "Title",
		Dots = math.floor((math.max(t, 0) * 4) % 4),
		BarIn = Easing.outCubic(Easing.progress(t, T.BarIn, T.BarInDuration)),
		BarA = 0,
		BarB = 0,
		TextA = zeroA,
		TextB = zeroB,
		ShowNumbers = false,
		Jitter = 0,
		SplashAge = -1,
		ShowStamp = false,
		StampText = JudgeModel.stampText(data),
		StampPop = 0,
		Dim = 0,
		TitleAlpha = 1,
		Alpha = 1,
		Finished = false,
	}
	if t < T.TitleEnd then
		return frame
	end

	local grow = Easing.outCubic(Easing.progress(t, T.TitleEnd, T.GrowDuration)) * T.GrowTarget
	frame.BarA, frame.BarB = grow, grow
	frame.ShowNumbers = true
	if t < T.SuspenseStart then
		frame.Phase = "Grow"
		frame.TextA = shuffleText(data, t, rngSeed, 0)
		frame.TextB = shuffleText(data, t, rngSeed, 1)
		return frame
	end
	if t < T.Reveal then
		frame.Phase = "Suspense"
		frame.TextA, frame.TextB = JudgeModel.hiddenText(data), JudgeModel.hiddenText(data)
		frame.Jitter = Easing.progress(t, T.SuspenseStart, T.Reveal - T.SuspenseStart)
		return frame
	end

	local splitA, splitB = JudgeModel.split(data.FractionA, data.FractionB)
	local barProgress = Easing.outBack(Easing.progress(t, T.Reveal, T.RevealBars), T.RevealOvershoot)
	frame.BarA = Easing.lerp(T.GrowTarget, splitA, barProgress)
	frame.BarB = Easing.lerp(T.GrowTarget, splitB, barProgress)
	local count = Easing.outCubic(Easing.progress(t, T.Reveal, T.CountUp))
	frame.TextA = valueText(data, 0, count, decimals)
	frame.TextB = valueText(data, 1, count, decimals)
	frame.Phase = "Reveal"
	if t >= JudgeModel.CollideAt then
		frame.SplashAge = t - JudgeModel.CollideAt
	end
	if t >= T.Stamp then
		frame.Phase = "Stamp"
		frame.ShowStamp = true
		frame.StampPop = Easing.progress(t, T.Stamp, T.StampPop)
		frame.Dim = if data.Winner == "Draw" then 0 else Easing.progress(t, T.Stamp, T.DimDuration)
		frame.TitleAlpha = 1 - Easing.progress(t, T.Stamp, T.TitleOut)
	end
	if t >= T.Resolve then
		frame.Phase = "Done"
		frame.Alpha = 1 - Easing.progress(t, T.Resolve, T.Fade)
		frame.Finished = t >= T.Resolve + T.Fade
	end
	return frame
end

-- Total time of the reveal including the fade-out (turf; `data` of a score mode: its race timing).
function JudgeModel.duration(data: JudgeData?, timing: Timing?): number
	if data ~= nil and isScore(data) then
		local race = timing or JudgeModel.ScoreTiming
		return race.Resolve + race.Fade
	end
	return T.Resolve + T.Fade
end

--[[
	Builds judge data from MatchResults, or nil for results without two teams (free-for-all: the
	results screen then shows directly). Turf modes are judged by TurfFraction, the other team modes
	by their team Score. Left side = the viewer's team (the lowest team id for spectators).
]]
function JudgeModel.fromResults(
	results: MatchResults,
	localTeam: number,
	teamName: (teamId: number) -> string
): JudgeData?
	local turf: { [number]: number } = {}
	local scores: { [number]: number } = {}
	local teamIds: { number } = {}
	for _, team in results.Teams do
		if type(team.TeamId) ~= "number" or scores[team.TeamId] ~= nil then
			continue
		end
		scores[team.TeamId] = if type(team.Score) == "number" and team.Score == team.Score then math.max(0, team.Score) else 0
		table.insert(teamIds, team.TeamId)
		if type(team.TurfFraction) == "number" then
			turf[team.TeamId] = team.TurfFraction
		end
	end
	if #teamIds < 2 then
		return nil
	end
	table.sort(teamIds)
	local teamA = if scores[localTeam] ~= nil then localTeam else teamIds[1]
	local teamB = teamIds[1]
	for _, teamId in teamIds do
		if teamId ~= teamA then
			teamB = teamId
			break
		end
	end
	local winner: WinnerSide = "Draw"
	if results.Winner.Kind == "Team" then
		if results.Winner.TeamId == teamA then
			winner = "A"
		elseif results.Winner.TeamId == teamB then
			winner = "B"
		end
	end
	local data: JudgeData = {
		Kind = "Turf",
		FractionA = 0,
		FractionB = 0,
		ScoreA = nil,
		ScoreB = nil,
		TeamA = teamA,
		TeamB = teamB,
		NameA = teamName(teamA),
		NameB = teamName(teamB),
		Winner = winner,
	}
	if turf[teamA] ~= nil and turf[teamB] ~= nil then
		data.FractionA, data.FractionB = turf[teamA], turf[teamB]
	else
		local a, b = scores[teamA], scores[teamB]
		local total = a + b
		data.Kind = "Score"
		data.ScoreA, data.ScoreB = a, b
		data.FractionA = if total > 0 then a / total else 0
		data.FractionB = if total > 0 then b / total else 0
	end
	return data
end

return JudgeModel
