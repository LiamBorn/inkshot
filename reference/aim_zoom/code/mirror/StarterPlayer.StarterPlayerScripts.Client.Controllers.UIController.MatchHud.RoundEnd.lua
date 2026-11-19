--!strict
--[[
	RoundEnd — the round's end as ONE sequence on ONE clock (Chat 43): the end callout and the judge on the
	designer's JudgingScreen (Widgets/JudgeScreen, attached to the UiScreens clone), then the results board
	(Screens/ResultsScreen), all sampled every frame from Models/ResultsTimeline, and the results cues played
	from the SAME frames (options.PlayCue = AudioController:Play), so the drums and the pictures cannot drift:

	  Ending   MatchPhase Ended (from the TimesUp / Finish callout; AudioController plays the TimesUp sting on
	           that same message): "TIME'S UP!" / "FINISH!" stamped big at the centre, the world dimmed
	  Judge    the Results phase, T = 0: JUDGING..., the bar comes in, the BigText numbers and the fills race
	           with the drumroll (cue at 0.8 s), the hit (cue at 3.45 s) lands the split with the winner's
	           stamp; the board opens at 4.75 s while the judge fades out
	  Board    the results board (banner, crown, rows, XP, LOBBY) with the jingle
	Keys: one sequence per MatchId ("ending:<id>", "results:<id>"): two rounds in a row never share state.
	The clock is the real frame time MatchHud passes (a frozen HUD does not step: the sequence pauses).
	Hidden (LOBBY, the vote, the HUD's source changing) = interrupted: no more cues, a drumroll still rolling
	stops (StopCue); shown again for the same results = the settled board, no cues. A cue more than its Late
	window behind (a hitch) is skipped, not stacked. Without a JudgingScreen or two teams there is no judge:
	the board opens at once (no drums).

	API (MatchHud):
	  RoundEnd.new(options)   options { Store, Judge: () -> JudgeScreen?, Results: () -> ResultsScreen?,
	                          PlayCue: (cue) -> boolean?, StopCue: (cue, fade?) -> () }
	  :BeginEnding(kind, matchId?)   the TimesUp / Finish callout arrived
	  :NoteResults()                 MatchResults arrived (a reward already in the store is a previous round's)
	  :Step(input) -> { Judge: boolean, Board: boolean }   input { Dt, Ending, Results, Device }
	  :Reset()   :Inspect()
]]

local JudgeModel = require(script.Parent.Parent.ViewModels.JudgeModel)
local JudgeScreen = require(script.Parent.Parent.Widgets.JudgeScreen)
local ResultsBoard = require(script.Parent.Models.ResultsBoard)
local ResultsScreen = require(script.Parent.Screens.ResultsScreen)
local ResultsTimeline = require(script.Parent.Models.ResultsTimeline)
local Store = require(script.Parent.Store)
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)

type Store = Store.Store
type Board = ResultsBoard.Board

export type Input = {
	Dt: number, -- real seconds since the last step
	Ending: boolean, -- the end callout may show (MatchPhase Ended; the results are not there yet)
	EndingAge: number?, -- seconds since the callout arrived (the end callout's clock starts there, with the sting)
	Results: boolean, -- the results show (Results phase, this round's results, not LOBBY-dismissed, no vote)
	Device: string?,
}

export type Wants = { Judge: boolean, Board: boolean }

export type Options = {
	Store: Store,
	Judge: () -> JudgeScreen.JudgeScreen?,
	Results: () -> ResultsScreen.ResultsScreen?,
	PlayCue: ((cue: string) -> boolean?)?,
	StopCue: ((cue: string, fade: number?) -> ())?,
}

type LogEntry = { Name: string, T: number, Clock: number, Note: string }

type Sequence = {
	Key: string,
	Kind: "Ending" | "Results",
	MatchId: string?,
	T: number, -- Ending: seconds since the callout; Results: seconds since the Results phase began here
	EndKind: ResultsTimeline.EndKind,
	FromEnding: boolean,
	Interrupted: boolean,
	Judge: JudgeModel.JudgeData?, -- nil = no judge
	JudgePrepared: boolean,
	BoardBegun: boolean,
	XpKnownAt: number?,
	Fired: { [string]: number }, -- cue name -> T it played (-1 = skipped)
	Cues: { ResultsTimeline.Cue }?,
	CuesKey: string,
	Beats: { [string]: boolean },
	Log: { LogEntry },
	Settled: boolean,
	Judged: boolean,
}

type Fields = {
	_options: Options,
	_sequence: Sequence?,
	_ending: { Kind: ResultsTimeline.EndKind, MatchId: string? }?,
	_board: Board?,
	_boardKey: string,
}

local RoundEnd = {}
RoundEnd.__index = RoundEnd

export type RoundEnd = typeof(setmetatable({} :: Fields, RoundEnd))

local NEUTRAL = Color3.fromRGB(170, 168, 184) -- a tie: the callout's splat
local LOG_SIZE = 48
local DRUMROLL_STOP_FADE = 0.15
local NONE: Wants = table.freeze({ Judge = false, Board = false })

local BEATS: { { Name: string, At: number } } = {
	{ Name = "Drumroll", At = ResultsTimeline.Beats.Drumroll },
	{ Name = "Reveal", At = ResultsTimeline.Beats.Reveal },
}

function RoundEnd.new(options: Options): RoundEnd
	local fields: Fields = {
		_options = options,
		_sequence = nil,
		_ending = nil,
		_board = nil,
		_boardKey = "",
	}
	return setmetatable(fields, RoundEnd)
end

local function note(sequence: Sequence, name: string, detail: string)
	local log = sequence.Log
	table.insert(log, { Name = name, T = sequence.T, Clock = os.clock(), Note = detail })
	if #log > LOG_SIZE then
		table.remove(log, 1)
	end
end

local function newSequence(key: string, kind: "Ending" | "Results", matchId: string?, endKind: ResultsTimeline.EndKind): Sequence
	return {
		Key = key,
		Kind = kind,
		MatchId = matchId,
		T = 0,
		EndKind = endKind,
		FromEnding = false,
		Interrupted = false,
		Judge = nil,
		JudgePrepared = false,
		BoardBegun = false,
		XpKnownAt = nil,
		Fired = {},
		Cues = nil,
		CuesKey = "",
		Beats = {},
		Log = {},
		Settled = false,
		Judged = false,
	}
end

-- The TimesUp / Finish callout arrived (its kind names the end; the Ending stage may already run).
function RoundEnd.BeginEnding(self: RoundEnd, kind: ResultsTimeline.EndKind, matchId: string?)
	self._ending = { Kind = kind, MatchId = matchId }
end

function RoundEnd.NoteResults(self: RoundEnd)
	local results = self._options.Results()
	if results ~= nil then
		results:NoteResults()
	end
end

function RoundEnd.Reset(self: RoundEnd)
	self:_interrupt()
	self._sequence = nil
	self._ending = nil
	self._board = nil
	self._boardKey = ""
end

-- The ink of the team leading the round (grey for a tie): the end callout's splat.
function RoundEnd._leadColor(self: RoundEnd): Color3
	local store = self._options.Store
	local scores = store.Match.TeamScores
	local a, b = scores[1] or 0, scores[2] or 0
	if a == b then
		return NEUTRAL
	end
	return store:TeamColor(if a > b then 1 else 2)
end

function RoundEnd._stepEnding(self: RoundEnd, dt: number, age: number?): Wants
	local store = self._options.Store
	local matchId = store.Match.MatchId
	local key = "ending:" .. tostring(matchId)
	local ending = self._ending
	local kind: ResultsTimeline.EndKind = if ending ~= nil and (ending.MatchId == nil or ending.MatchId == matchId)
		then ending.Kind
		else "TimesUp"
	local existing = self._sequence
	local sequence: Sequence
	if existing == nil or existing.Key ~= key or existing.Interrupted then
		sequence = newSequence(key, "Ending", matchId, kind)
		-- the callout's clock started with its message (and the sting), a frame or two before this step
		sequence.T = if age ~= nil and age == age then math.clamp(age, 0, 1) else 0
		self._sequence = sequence
		note(sequence, "Ending", ResultsTimeline.endText(kind))
	else
		sequence = existing
		sequence.T += dt
		if sequence.EndKind ~= kind then
			sequence.EndKind = kind -- the callout arrived a frame after the phase
			note(sequence, "EndKind", ResultsTimeline.endText(kind))
		end
	end
	local judge = self._options.Judge()
	if judge == nil then
		return NONE
	end
	local frame = ResultsTimeline.ending(sequence.T, UiFx.IsReducedMotion())
	judge:RenderEnding(sequence.T, ResultsTimeline.endText(sequence.EndKind), self:_leadColor(), frame)
	return { Judge = true, Board = false }
end

-- The board of the store's results (the results screen's own when it exists: the one on screen).
function RoundEnd._currentBoard(self: RoundEnd): Board?
	local screen = self._options.Results()
	if screen ~= nil then
		local board = screen:Refresh()
		if board ~= nil then
			return board
		end
	end
	local store = self._options.Store
	local results = store.Results
	if results == nil then
		return nil
	end
	local key = results.MatchId .. "|" .. tostring(store.RosterVersion)
	if key ~= self._boardKey then
		self._boardKey = key
		self._board = ResultsBoard.build(results, store.Player.CombatantId, store:LocalTeam(), function(id: number): string
			return store:Name(id)
		end, function(teamId: number): string
			return store:TeamName(teamId)
		end)
	end
	return self._board
end

function RoundEnd._info(self: RoundEnd, sequence: Sequence, board: Board, reduced: boolean): ResultsTimeline.Info
	local screen = self._options.Results()
	local info: ResultsTimeline.Info
	if screen ~= nil then
		local xp = screen:GetXp()
		if xp.Fresh and sequence.XpKnownAt == nil then
			sequence.XpKnownAt = sequence.T
		end
		info = screen:InfoFor(board, sequence.XpKnownAt, reduced)
	else
		local results = self._options.Store.Results
		local winner: ResultsTimeline.Winner = if board.Left.Won then "A" elseif board.Right.Won then "B" else "None"
		if winner == "None" and results ~= nil and results.Winner.Kind == "Draw" then
			winner = "Draw"
		end
		info = {
			ScoreA = board.Left.Score,
			ScoreB = board.Right.Score,
			Winner = winner,
			Outcome = board.Outcome,
			Rows = math.max(#board.Left.Rows, #board.Right.Rows),
			Xp = nil,
			LeveledUp = false,
			XpKnownAt = nil,
			Participant = board.LocalRow ~= nil,
			Reduced = reduced,
		}
	end
	info.Judged = sequence.Judged
	return info
end

-- Plays the cues whose beat the sequence reached (skips the ones further behind than their window).
function RoundEnd._fire(self: RoundEnd, sequence: Sequence, info: ResultsTimeline.Info)
	local key = string.format("%s|%s|%s|%s|%s|%s", tostring(info.Xp), tostring(info.LeveledUp), tostring(info.XpKnownAt), info.Outcome, tostring(info.Participant), tostring(info.Judged))
	if sequence.Cues == nil or sequence.CuesKey ~= key then
		sequence.Cues = ResultsTimeline.cues(info)
		sequence.CuesKey = key
	end
	local play = self._options.PlayCue
	for _, cue in sequence.Cues :: { ResultsTimeline.Cue } do
		if sequence.Fired[cue.Name] == nil and sequence.T >= cue.At then
			if sequence.T - cue.At > cue.Late then
				sequence.Fired[cue.Name] = -1
				note(sequence, cue.Name, cue.Cue .. " skipped (late)")
			else
				local played = false
				if play ~= nil then
					local ok, result = pcall(play, cue.Cue)
					played = ok and result ~= false
				end
				sequence.Fired[cue.Name] = sequence.T
				note(sequence, cue.Name, cue.Cue .. (if played then " played" else " not played"))
			end
		end
	end
end

function RoundEnd._stepResults(self: RoundEnd, dt: number, input: Input): Wants
	local store = self._options.Store
	local results = store.Results
	local board = self:_currentBoard()
	if results == nil or board == nil then
		return NONE
	end
	local reduced = UiFx.IsReducedMotion()
	local key = "results:" .. results.MatchId
	local existing = self._sequence
	local judgeScreen = self._options.Judge()
	local current: Sequence
	if existing == nil or existing.Key ~= key then
		local fromEnding = existing ~= nil
			and existing.Kind == "Ending"
			and not existing.Interrupted
			and (existing.MatchId == nil or existing.MatchId == results.MatchId)
		local kind: ResultsTimeline.EndKind = if fromEnding and existing ~= nil
			then existing.EndKind
			else ResultsTimeline.endKindFor(results.Winner.Reason)
		current = newSequence(key, "Results", results.MatchId, kind)
		current.FromEnding = fromEnding
		current.Judge = JudgeModel.fromResults(results, board.Left.TeamId, function(teamId: number): string
			return store:TeamName(teamId)
		end)
		current.Judged = current.Judge ~= nil and judgeScreen ~= nil
		self._sequence = current
		note(current, if current.Judged then "Judge" else "Board", if fromEnding then "after the end callout" else "direct")
	elseif existing.Interrupted then
		-- shown again after a hide: the settled board, no cues
		current = existing
		current.Interrupted = false
		local settledInfo = self:_info(current, board, reduced)
		current.T = math.max(current.T, ResultsTimeline.boardAt(settledInfo) + ResultsTimeline.settledAt(settledInfo))
		for _, cue in ResultsTimeline.cues(settledInfo) do
			if current.Fired[cue.Name] == nil then
				current.Fired[cue.Name] = -1
			end
		end
		note(current, "Shown", "settled board")
	else
		current = existing
		current.T += dt
	end
	local info = self:_info(current, board, reduced)
	local t = current.T
	for _, beat in BEATS do
		if current.Judged and not current.Beats[beat.Name] and t >= beat.At then
			current.Beats[beat.Name] = true
			note(current, beat.Name, "beat")
		end
	end
	-- the judge (JudgingScreen)
	local judgeWanted = false
	if current.Judged and judgeScreen ~= nil and current.Judge ~= nil then
		judgeWanted = ResultsTimeline.judgeVisible(t)
		if judgeWanted then
			if not current.JudgePrepared then
				current.JudgePrepared = true
				judgeScreen:Prepare(current.Judge :: JudgeModel.JudgeData)
			end
			local sample = JudgeModel.sample(t, current.Judge :: JudgeModel.JudgeData, 1, ResultsTimeline.judgeTiming())
			local calloutAlpha, calloutScale = 0, 1
			if current.FromEnding then
				calloutAlpha, calloutScale = ResultsTimeline.calloutOut(t, reduced)
			end
			judgeScreen:RenderJudge(t, sample, { FromEnding = current.FromEnding, CalloutAlpha = calloutAlpha, CalloutScale = calloutScale })
		end
	end
	-- the board (ResultsScreen)
	local boardWanted = false
	local screen = self._options.Results()
	local boardAt = ResultsTimeline.boardAt(info)
	if screen ~= nil and t >= boardAt then
		boardWanted = true
		if not current.BoardBegun then
			current.BoardBegun = true
			screen:Begin()
			if current.Judged then
				note(current, "Board", "beat")
			end
		end
		local frame = ResultsTimeline.board(t - boardAt, info)
		screen:Render(frame, info, input.Device)
		if frame.Settled and not current.Settled then
			current.Settled = true
			note(current, "Settled", "beat")
		end
	end
	self:_fire(current, info)
	return { Judge = judgeWanted, Board = boardWanted }
end

-- The screens went away: a sequence in flight stops (an unrevealed drumroll fades out).
function RoundEnd._interrupt(self: RoundEnd)
	local sequence = self._sequence
	if sequence == nil or sequence.Interrupted then
		return
	end
	sequence.Interrupted = true
	note(sequence, "Hidden", sequence.Kind)
	local drumroll = sequence.Fired.Drumroll
	if sequence.Kind == "Results" and drumroll ~= nil and drumroll >= 0 and sequence.Fired.Reveal == nil then
		local stop = self._options.StopCue
		if stop ~= nil then
			pcall(stop, "JudgeDrumroll", DRUMROLL_STOP_FADE)
		end
		note(sequence, "Drumroll", "stopped")
	end
end

function RoundEnd.Step(self: RoundEnd, input: Input): Wants
	local dt = if input.Dt == input.Dt then math.max(0, input.Dt) else 0
	if input.Results then
		return self:_stepResults(dt, input)
	end
	if input.Ending then
		return self:_stepEnding(dt, input.EndingAge)
	end
	self:_interrupt()
	return NONE
end

function RoundEnd.Inspect(self: RoundEnd): { [string]: any }
	local sequence = self._sequence
	if sequence == nil then
		return { Active = false }
	end
	local log: { string } = {}
	for _, entry in sequence.Log do
		table.insert(log, string.format("%s@%.3f %s (clock %.3f)", entry.Name, entry.T, entry.Note, entry.Clock))
	end
	return {
		Active = not sequence.Interrupted,
		Key = sequence.Key,
		Kind = sequence.Kind,
		T = sequence.T,
		EndKind = sequence.EndKind,
		FromEnding = sequence.FromEnding,
		Judged = sequence.Judged,
		Settled = sequence.Settled,
		Interrupted = sequence.Interrupted,
		Fired = table.clone(sequence.Fired),
		Log = log,
		Clock = os.clock(),
	}
end

return RoundEnd
