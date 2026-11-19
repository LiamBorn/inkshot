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

function JudgeModel.sample(t: number, data: JudgeData, seed: number?): JudgeFrame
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

-- Total time of the reveal including the fade-out.
function JudgeModel.duration(): number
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
