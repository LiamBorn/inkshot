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

	(match end build, 2026-10-09; reference/match_end/PLAN.md, CONTRACT.md §6) With MatchEndConfig.Enabled and
	results that carry a Showcase, the Results phase plays the SHOW instead of the judge + board:
	  Mvp      the MVP shot (MatchEndShow: their display puppet, the camera, depth of field) under the
	           MVPWinnerScreen banner (Screens/MvpWinnerScreen)
	  Judge    the team bars on the JudgingMeterScreen (Screens/JudgingMeterScreen), the same race and hit as
	           the judge (JudgeModel.sample), over the overview camera
	  Lineup   the top 5 standing on their cards (Top5PlayersScreen, Screens/Top5PlayersScreen), with the jingle
	joined by ink wipes (MatchEndConfig.Wipe: GooWipe / SplatWipe, driven on this clock: Manual + StepAt) whose
	cover hides every swap; the end callout keeps showing until the first cover. Schedule, frames and cues
	come from ResultsTimeline.showSchedule / showAt / showCues. A part without its screen or data is skipped;
	nothing at all (or no Showcase) = the judge + board as before. Hidden mid-show = the show ends (camera,
	world and lighting back; it does not resume). Every call into the show's modules is guarded: a failing
	part warns once and the rest carries on.
	(2026-10-22, map voting D6; reference/map_voting/PLAN.md §11 X1, §16, build/CONTRACT.md) The vote over the show's
	last shot: while input.Hold (MatchHud: the vote screen is wanted) arrives with the show on its LAST part, that part's
	wipe done, the 3D stage holds (the camera, the world, the top 3 with their sway: MatchEndShow keeps stepping it on
	this clock) under the vote instead of ending; its screens are not drawn (the Top 3 plates dried at Top3.ExitAt, the
	vote's own screen is up) and no cue plays. Once Hold goes (the next round's Intro clears the vote, the vote is
	cleared, the panel is closed; on a lobby server also the lock taking the player out of the round), the show ends as
	a hide does (:_interrupt: the stage left, camera, world and lighting back). A vote that comes mid-show (admin skip), a show a hide already ended, or no show at all (a lobby player, a
	late joiner): nothing to hold, the old path. Switch: RoundEnd.HoldUnderVote (options.HoldUnderVote overrides it).

	API (MatchHud):
	  RoundEnd.new(options)   options { Store, Judge: () -> JudgeScreen?, Results: () -> ResultsScreen?,
	                          PlayCue: (cue) -> boolean?, StopCue: (cue, fade?) -> (),
	                          (match end) Mvp / Meter / Top5: () -> binder?, Show: () -> MatchEndShow?,
	                          WipeScreen: () -> ScreenGui?, InkColor: () -> Color3, Viewport: () -> Vector2?,
	                          Sound: () -> boolean }
	  :BeginEnding(kind, matchId?)   the TimesUp / Finish callout arrived
	  :NoteResults()                 MatchResults arrived (a reward already in the store is a previous round's)
	  :Step(input) -> Wants { Judge, Board, Mvp, Meter, Top5 }   input { Dt, Ending, Results, Device, Hold? }
	  :Reset()   :Inspect()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GooWipe = require(script.Parent.Parent.Parent.Parent.UI.GooWipe)
local JudgeModel = require(script.Parent.Parent.ViewModels.JudgeModel)
local JudgeScreen = require(script.Parent.Parent.Widgets.JudgeScreen)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local ResultsBoard = require(script.Parent.Models.ResultsBoard)
local ResultsScreen = require(script.Parent.Screens.ResultsScreen)
local ResultsTimeline = require(script.Parent.Models.ResultsTimeline)
local SplatWipe = require(script.Parent.Parent.Parent.Parent.UI.SplatWipe)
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
	-- (2026-10-22, map voting D6) the vote screen is up: the show's last shot holds under it (see the header)
	Hold: boolean?,
}

-- (match end) Mvp / Meter / Top5: the show's screens (MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen)
export type Wants = { Judge: boolean, Board: boolean, Mvp: boolean?, Meter: boolean?, Top5: boolean? }

export type Options = {
	Store: Store,
	Judge: () -> JudgeScreen.JudgeScreen?,
	Results: () -> ResultsScreen.ResultsScreen?,
	PlayCue: ((cue: string) -> boolean?)?,
	StopCue: ((cue: string, fade: number?) -> ())?,
	-- (match end build, 2026-10-09) the show's pieces (CONTRACT.md §7, §8); any of them nil = that part is skipped
	Mvp: (() -> any)?, -- Screens/MvpWinnerScreen
	Meter: (() -> any)?, -- Screens/JudgingMeterScreen
	Top5: (() -> any)?, -- Screens/Top5PlayersScreen
	Show: (() -> any)?, -- MatchEndShow (the 3D stage)
	WipeScreen: (() -> ScreenGui?)?, -- the InkSplatterScreen clone (the wipes); nil = cuts
	InkColor: (() -> Color3)?, -- the viewer's ink (the wipes)
	Viewport: (() -> Vector2?)?, -- the camera's viewport size (the line-up's card points)
	Sound: (() -> boolean)?, -- the wipes' own sounds (off in previews)
	-- (Top 3 build) overrides MatchEndConfig.LineupStyle (specs, previews); nil = the config
	LineupStyle: string?,
	-- (2026-10-22, map voting D6) overrides RoundEnd.HoldUnderVote (specs); nil = the module's switch
	HoldUnderVote: boolean?,
}

-- (match end) the show's state inside a Results sequence
type ShowState = {
	Schedule: { ResultsTimeline.ShowSlot },
	Timing: ResultsTimeline.WipeTiming,
	Kind: string, -- the wipe: "Goo" | "Splat" | "Cut"
	Parts: ResultsTimeline.ShowParts,
	Showcase: any,
	-- (Top 3 build, 2026-10-21) the line-up part's design: "Top3" (MatchEndConfig.LineupStyle + a Top3 template) or
	-- "Top5", and its entries (Top3: Showcase.Top[1..Top3.Count])
	Style: string,
	Entries: { any },
	Judge: JudgeModel.JudgeData?,
	Unit: string?,
	Handles: { [number]: any }, -- slot index -> its running wipe
	Started: { [number]: boolean },
	Released: { [number]: boolean },
	Entered: { [number]: boolean },
	Prepared: boolean,
	LineupPrepared: boolean,
	EndingT: number?, -- the end callout's clock when the results came (it shows until the first cover)
	Finished: boolean, -- interrupted: the show does not resume
	Errors: { [string]: boolean }, -- parts that failed once (warned once)
	Selected: boolean, -- (gamepad) LOBBY took the selection once it appeared
	Held: boolean?, -- (2026-10-22, map voting D6) its last shot holds under the vote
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
	Show: ShowState?, -- (match end) the show instead of the judge + board
	EndingT: number?, -- (match end) the Ending sequence's clock when the results came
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
-- (2026-10-22, map voting D6) true = the show's last shot holds under the vote until it leaves; false = the rollback: the
-- vote ends the show when it opens (camera, world and lighting back at once), as before
RoundEnd.HoldUnderVote = true

export type RoundEnd = typeof(setmetatable({} :: Fields, RoundEnd))

local NEUTRAL = Color3.fromRGB(170, 168, 184) -- a tie: the callout's splat
local LOG_SIZE = 48
local DRUMROLL_STOP_FADE = 0.15
local NONE: Wants = table.freeze({ Judge = false, Board = false, Mvp = false, Meter = false, Top5 = false })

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
		Show = nil,
		EndingT = nil,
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
		self:_interrupt() -- (2026-11-12, audit client_ui_hud#6) the sequence this one replaces is left first (no-op once hidden)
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
		local show = sequence.Show
		-- (match end) the show's cues: the MVP banner, the shifted judge, the line-up's jingle, pops and XP
		sequence.Cues = if show ~= nil
			then ResultsTimeline.showCues(show.Schedule, info, {
				MvpPresent = show.Parts.Mvp,
				Cards = if type(show.Entries) == "table" then #show.Entries else 0,
				Style = show.Style,
			})
			else ResultsTimeline.cues(info)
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

------------------------------------------------------------------------------------------------
-- (match end build, 2026-10-09) The show: MVP → bars → top 5 (CONTRACT.md §6)
------------------------------------------------------------------------------------------------

-- Calls `fn` guarded: a failing part warns once (per name) and the show carries on without it.
local function guard(state: ShowState, name: string, fn: () -> ()): boolean
	local ok, err = pcall(fn)
	if not ok and not state.Errors[name] then
		state.Errors[name] = true
		warn(string.format("[MatchEnd] %s failed: %s", name, tostring(err)))
	end
	return ok
end

-- The splat wipe's hole is past the screen's corners about 0.88 s after its release (at InkSplat.TimeScale).
local SPLAT_REVEAL = 0.95

-- The wipe between parts: MatchEndConfig.Wipe when the InkSplatterScreen carries it, else a cut; with its
-- cover time and its reveal's length.
function RoundEnd._wipeKind(self: RoundEnd): (string, number?, number?)
	local wanted = MatchEndConfig.Wipe
	local getter = self._options.WipeScreen
	local gui = if getter ~= nil then getter() else nil
	if gui == nil or wanted == "Cut" then
		return "Cut", nil, nil
	end
	if wanted == "Splat" and SplatWipe.Supports(gui) then
		return "Splat", SplatWipe.coverTime(), SPLAT_REVEAL
	end
	if GooWipe.Supports(gui) then
		return "Goo", GooWipe.Close, GooWipe.Reveal
	end
	if SplatWipe.Supports(gui) then
		return "Splat", SplatWipe.coverTime(), SPLAT_REVEAL
	end
	return "Cut", nil, nil
end

-- The show for these results, or nil (disabled, no Showcase, no part has its screen and data).
function RoundEnd._makeShow(self: RoundEnd, results: any, judge: JudgeModel.JudgeData?, endingT: number?): ShowState?
	if MatchEndConfig.Enabled ~= true then
		return nil
	end
	local showcase = results.Showcase
	if type(showcase) ~= "table" or type(showcase.Top) ~= "table" then
		return nil
	end
	local options = self._options
	local mvpScreen = if options.Mvp ~= nil then options.Mvp() else nil
	local meter = if options.Meter ~= nil then options.Meter() else nil
	local top5 = if options.Top5 ~= nil then options.Top5() else nil
	local parts: ResultsTimeline.ShowParts = {
		Mvp = mvpScreen ~= nil and type(showcase.Mvp) == "number" and showcase.Top[1] ~= nil,
		Judge = meter ~= nil and judge ~= nil,
		Lineup = top5 ~= nil and #showcase.Top > 0,
	}
	if not (parts.Mvp or parts.Judge or parts.Lineup) then
		return nil
	end
	-- (Top 3 build, 2026-10-21; reference/top3_show/build/CONTRACT.md) part 3 as the Figma Top3: the switch is on and
	-- the live template is the Top3 one (its binder reports Design "Top3"); else today's top-5 line-up
	local style = "Top5"
	if parts.Lineup and (options.LineupStyle or MatchEndConfig.LineupStyle) == "Top3" and top5 ~= nil then
		local ok, info = pcall(function()
			return top5:Inspect()
		end)
		if ok and type(info) == "table" and info.Design == "Top3" then
			style = "Top3"
		end
	end
	local entries: { any } = showcase.Top
	if style == "Top3" then
		entries = table.move(showcase.Top, 1, math.min(#showcase.Top, MatchEndConfig.Top3.Count), 1, {})
	end
	local kind, cover, reveal = self:_wipeKind()
	local timing = ResultsTimeline.wipeTiming(kind, cover, reveal)
	return {
		Schedule = ResultsTimeline.showSchedule(parts, timing),
		Timing = timing,
		Kind = kind,
		Parts = parts,
		Showcase = showcase,
		Style = style,
		Entries = entries,
		Judge = judge,
		Unit = MatchEndConfig.Judge.Units[results.ModeId],
		Handles = {},
		Started = {},
		Released = {},
		Entered = {},
		Prepared = false,
		LineupPrepared = false,
		EndingT = endingT,
		Finished = false,
		Errors = {},
		Selected = false,
	}
end

local function entryName(store: Store, entry: any): string
	if type(entry.DisplayName) == "string" and entry.DisplayName ~= "" then
		return entry.DisplayName
	end
	return store:Name(entry.CombatantId)
end

local function teamTotals(showcase: any, teamId: number): any
	if type(showcase.Teams) ~= "table" then
		return nil
	end
	for _, team in showcase.Teams do
		if type(team) == "table" and team.TeamId == teamId then
			return team
		end
	end
	return nil
end

-- Fills every part's screen once (texts, colours; hidden) and builds the MVP's puppet.
function RoundEnd._prepareShow(self: RoundEnd, state: ShowState)
	state.Prepared = true
	local options = self._options
	local store = options.Store
	local showcase = state.Showcase
	local show = if options.Show ~= nil then options.Show() else nil
	if show ~= nil then
		guard(state, "Show:SetMap", function()
			show:SetMap(nil)
		end)
	end
	if state.Parts.Mvp then
		local entry = showcase.Top[1]
		local color = store:TeamColor(entry.TeamId)
		local screen = (options.Mvp :: () -> any)()
		guard(state, "MvpWinnerScreen:Prepare", function()
			screen:Prepare({ Name = entryName(store, entry), Score = entry.Score, Color = color })
		end)
		if show ~= nil then
			guard(state, "Show:PrepareMvp", function()
				show:PrepareMvp(entry, color)
			end)
		end
	end
	if state.Parts.Judge and state.Judge ~= nil then
		local data = state.Judge :: JudgeModel.JudgeData
		local meter = (options.Meter :: () -> any)()
		guard(state, "JudgingMeterScreen:Prepare", function()
			meter:Prepare(data, {
				Unit = state.Unit,
				ColorA = store:TeamColor(data.TeamA),
				ColorB = store:TeamColor(data.TeamB),
				TotalsA = teamTotals(showcase, data.TeamA),
				TotalsB = teamTotals(showcase, data.TeamB),
			})
		end)
	end
	if state.Parts.Lineup then
		local top5 = (options.Top5 :: () -> any)()
		local colors: { [number]: Color3 } = {}
		local names: { [number]: string } = {}
		for _, entry in state.Entries do
			colors[entry.TeamId] = store:TeamColor(entry.TeamId)
			names[entry.CombatantId] = entryName(store, entry)
		end
		guard(state, "Top5PlayersScreen:Prepare", function()
			top5:Prepare({
				Entries = state.Entries,
				NameOf = function(id: number): string
					return names[id] or store:Name(id)
				end,
				LocalId = store.Player.CombatantId,
				Colors = colors,
			})
		end)
	end
end

-- The line-up's puppets build during the parts before it (MatchEndShow builds one per Step).
function RoundEnd._prepareLineup(self: RoundEnd, state: ShowState)
	if state.LineupPrepared or not state.Parts.Lineup then
		return
	end
	state.LineupPrepared = true
	local options = self._options
	local show = if options.Show ~= nil then options.Show() else nil
	if show == nil then
		return
	end
	local store = options.Store
	local colors: { [number]: Color3 } = {}
	for _, entry in state.Entries do
		colors[entry.TeamId] = store:TeamColor(entry.TeamId)
	end
	guard(state, "Show:PrepareLineup", function()
		if state.Style == "Top3" then
			show:PrepareLineup(state.Entries, colors, { Style = "Top3" })
		else
			show:PrepareLineup(state.Entries, colors)
		end
	end)
end

-- A part comes on under its wipe's full cover.
function RoundEnd._enterSlot(self: RoundEnd, sequence: Sequence, state: ShowState, slot: ResultsTimeline.ShowSlot)
	local options = self._options
	local show = if options.Show ~= nil then options.Show() else nil
	note(sequence, "Enter", slot.Part)
	if slot.Part == "Lineup" then
		self:_prepareLineup(state)
		local top5 = (options.Top5 :: () -> any)()
		local points: { Vector2 }? = nil
		guard(state, "Top5PlayersScreen:GetCardPoints", function()
			points = top5:GetCardPoints()
		end)
		local viewport = if options.Viewport ~= nil then options.Viewport() else nil
		if show ~= nil then
			guard(state, "Show:Enter(Lineup)", function()
				if state.Style == "Top3" then
					show:Enter("Lineup", { CardPoints = points, Viewport = viewport, Style = "Top3", Spot = state.Showcase.Spot })
				else
					show:Enter("Lineup", { CardPoints = points, Viewport = viewport })
				end
			end)
		end
	else
		if show ~= nil then
			guard(state, "Show:Enter(" .. slot.Part .. ")", function()
				show:Enter(slot.Part, nil)
			end)
		end
		-- the line-up's puppets start building once the first part is on (the MVP's puppet came first)
		self:_prepareLineup(state)
	end
end

-- The wipes on this clock: each starts at its slot's Start, opens at its Reveal and is dropped when done.
function RoundEnd._stepWipes(self: RoundEnd, state: ShowState, t: number)
	if state.Kind == "Cut" then
		return
	end
	local options = self._options
	local timing = state.Timing
	for index, slot in state.Schedule do
		local finished = t >= slot.Reveal + timing.Reveal
		if not state.Started[index] and t >= slot.Start and not finished then
			state.Started[index] = true
			local gui = if options.WipeScreen ~= nil then options.WipeScreen() else nil
			if gui ~= nil then
				local playOptions = {
					Color = if options.InkColor ~= nil then options.InkColor() else nil,
					Hold = timing.Hold,
					Screen = gui,
					Sound = if options.Sound ~= nil then options.Sound() else true,
					Manual = true,
				}
				guard(state, "Wipe:Play", function()
					state.Handles[index] = if state.Kind == "Splat"
						then SplatWipe.Play(playOptions :: any)
						else GooWipe.Play(playOptions :: any)
				end)
			end
		end
		local handle = state.Handles[index]
		if handle ~= nil then
			local wipeT = t - slot.Start
			if not state.Released[index] and t >= slot.Reveal then
				state.Released[index] = true
				guard(state, "Wipe:Release", function()
					handle:Release(wipeT)
				end)
			end
			guard(state, "Wipe:StepAt", function()
				handle:StepAt(wipeT)
			end)
			if handle:IsDone() or finished then
				if not handle:IsDone() then
					guard(state, "Wipe:Cancel", function()
						handle:Cancel()
					end)
				end
				state.Handles[index] = nil
			end
		end
	end
end

-- Ends the show at once: wipes cancelled, the stage left (camera, world, lighting back), screens reset.
function RoundEnd._endShow(self: RoundEnd, state: ShowState)
	if state.Finished then
		return
	end
	state.Finished = true
	for index, handle in state.Handles do
		guard(state, "Wipe:Cancel", function()
			handle:Cancel()
		end)
		state.Handles[index] = nil
	end
	local options = self._options
	local show = if options.Show ~= nil then options.Show() else nil
	if show ~= nil then
		guard(state, "Show:Leave", function()
			show:Leave()
		end)
	end
	for _, getter in { options.Mvp, options.Meter, options.Top5 } :: { any } do
		local screen = if getter ~= nil then getter() else nil
		if screen ~= nil then
			guard(state, "Screen:Reset", function()
				screen:Reset()
			end)
		end
	end
end

function RoundEnd._stepShow(self: RoundEnd, sequence: Sequence, state: ShowState, dt: number, reduced: boolean, device: string?): Wants
	local t = sequence.T
	local options = self._options
	if state.Finished then
		return NONE
	end
	if not state.Prepared then
		self:_prepareShow(state)
	end
	self:_stepWipes(state, t)
	for index, slot in state.Schedule do
		if t >= slot.Swap and not state.Entered[index] then
			state.Entered[index] = true
			self:_enterSlot(sequence, state, slot)
		end
	end
	local frame = ResultsTimeline.showAt(t, state.Schedule, state.Timing)
	local wants: Wants = { Judge = false, Board = false, Mvp = false, Meter = false, Top5 = state.Parts.Lineup }
	-- the end callout stays until the first cover (it is under the first wipe meanwhile)
	if frame.Part == nil and sequence.FromEnding then
		local judgeScreen = options.Judge()
		if judgeScreen ~= nil then
			wants.Judge = true
			local e = (state.EndingT or 0) + t
			judgeScreen:RenderEnding(e, ResultsTimeline.endText(sequence.EndKind), self:_leadColor(), ResultsTimeline.ending(e, reduced))
		end
	end
	local show = if options.Show ~= nil then options.Show() else nil
	if frame.Part ~= nil and show ~= nil then
		guard(state, "Show:Step", function()
			show:Step(frame.Part, frame.Local, dt, reduced)
		end)
	end
	if frame.Part == "Mvp" then
		wants.Mvp = true
		local screen = (options.Mvp :: () -> any)()
		guard(state, "MvpWinnerScreen:Render", function()
			screen:Render(frame.Local, reduced)
		end)
	elseif frame.Part == "Judge" and state.Judge ~= nil then
		wants.Meter = true
		local meter = (options.Meter :: () -> any)()
		local sample = JudgeModel.sample(math.max(0, frame.Local), state.Judge :: JudgeModel.JudgeData, 1, ResultsTimeline.meterTiming())
		guard(state, "JudgingMeterScreen:Render", function()
			meter:Render(frame.Local, sample, reduced)
		end)
	end
	if state.Parts.Lineup then
		-- shown (at alpha 0) for the whole show so its layout exists for the card points; it draws its own
		-- hidden state before its part (a negative local clock)
		local lineup = ResultsTimeline.slotOf(state.Schedule, "Lineup")
		local top5 = (options.Top5 :: () -> any)()
		local results = options.Results()
		local xp: any = nil
		if results ~= nil then
			local data = results:GetXp()
			if data.Fresh then
				xp = { Xp = data.Gained, Coins = data.Coins, LeveledUp = data.LeveledUp }
			end
		end
		local l = if lineup ~= nil then t - lineup.Reveal else -1
		-- (Top 3 build) the plates ride on the players: the stage's feet points for this frame (GUI px)
		local feet: { any }? = nil
		if state.Style == "Top3" and show ~= nil and frame.Part == "Lineup" then
			guard(state, "Show:FeetPoints", function()
				feet = show:FeetPoints()
			end)
		end
		guard(state, "Top5PlayersScreen:Render", function()
			if state.Style == "Top3" then
				top5:Render(l, reduced, xp, feet)
			else
				top5:Render(l, reduced, xp)
			end
		end)
		-- (gamepad) LOBBY takes the selection once it has appeared (the screen showed with it hidden, and
		-- UiScreens only selects what is shown)
		local buttonsAt = if state.Style == "Top3" then MatchEndConfig.Top3.ButtonsAt else MatchEndConfig.Top5.ButtonsAt
		if not state.Selected and device == "Gamepad" and l >= buttonsAt + 0.05 then
			state.Selected = true
			guard(state, "Top5PlayersScreen:Select", function()
				local first = top5:GetButtons()[1]
				if first ~= nil then
					UiFx.Select(first)
				end
			end)
		end
	end
	return wants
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
		current.EndingT = if fromEnding and existing ~= nil then existing.T else nil
		-- (2026-11-12, audit client_ui_hud#6) the sequence this one replaces is left first (its show: camera, world and
		-- lighting back; a drumroll still rolling stops), before this one makes its own show; FromEnding / EndingT were read
		-- from it above (the normal Ending -> Results step only notes it Hidden)
		self:_interrupt()
		current.Judge = JudgeModel.fromResults(results, board.Left.TeamId, function(teamId: number): string
			return store:TeamName(teamId)
		end)
		current.Judged = current.Judge ~= nil and judgeScreen ~= nil
		-- (match end) the show replaces the judge + board when it can play
		current.Show = self:_makeShow(results, current.Judge, current.EndingT)
		if current.Show ~= nil then
			current.Judged = (current.Show :: ShowState).Parts.Judge
		end
		self._sequence = current
		note(
			current,
			if current.Show ~= nil then "Show" elseif current.Judged then "Judge" else "Board",
			if fromEnding then "after the end callout" else "direct"
		)
	elseif existing.Interrupted then
		current = existing
		current.Interrupted = false
		if current.Show ~= nil then
			-- (match end) the show does not resume after a hide (it was left: camera, world, lighting back)
			-- (2026-11-12, audit client_ui_hud#5) the settled board below stands in for it (with its LOBBY); the show's cue list
			-- goes too, so none of its later cues can play over the board
			note(current, "Shown", "show over")
			current.Show = nil
			current.Cues = nil
		end
		-- shown again after a hide: the settled board, no cues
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
	local show = current.Show
	if show ~= nil then
		local wants = self:_stepShow(current, show, dt, reduced, input.Device)
		if not show.Finished then
			self:_fire(current, info)
		end
		return wants
	end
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
	return { Judge = judgeWanted, Board = boardWanted, Mvp = false, Meter = false, Top5 = false }
end

-- The screens went away: a sequence in flight stops (an unrevealed drumroll fades out; (match end) the show
-- ends: its wipes cancelled, the stage left, its screens reset).
function RoundEnd._interrupt(self: RoundEnd)
	local sequence = self._sequence
	if sequence == nil or sequence.Interrupted then
		return
	end
	sequence.Interrupted = true
	note(sequence, "Hidden", sequence.Kind)
	local show = sequence.Show
	if show ~= nil then
		self:_endShow(show)
	end
	local drumroll = sequence.Fired.Drumroll
	if sequence.Kind == "Results" and drumroll ~= nil and drumroll >= 0 and sequence.Fired.Reveal == nil then
		local stop = self._options.StopCue
		if stop ~= nil then
			pcall(stop, "JudgeDrumroll", DRUMROLL_STOP_FADE)
		end
		note(sequence, "Drumroll", "stopped")
	end
end

--[[
	(2026-10-22, map voting D6) One frame of the show's last shot held under the vote: the sequence's clock runs on and the
	3D stage steps its last part (the camera's drift, the players' sway); no screen, no cue, no wipe. Starts only with the
	last part on screen and its wipe done; nil = nothing to hold (the switch off, no show, a hide already ended it, the vote
	came mid-show): the caller ends it as before.
]]
function RoundEnd._stepHold(self: RoundEnd, dt: number): Wants?
	local options = self._options
	local switch = if options.HoldUnderVote ~= nil then options.HoldUnderVote else RoundEnd.HoldUnderVote
	local sequence = self._sequence
	if switch ~= true or sequence == nil or sequence.Kind ~= "Results" or sequence.Interrupted then
		return nil
	end
	local state = sequence.Show
	if state == nil or state.Finished then
		return nil
	end
	local last = state.Schedule[#state.Schedule]
	if last == nil then
		return nil
	end
	if not state.Held then
		if sequence.T < last.Reveal + state.Timing.Reveal or next(state.Handles) ~= nil then
			return nil -- its last part isn't fully on yet (the vote came early): ended as before
		end
		state.Held = true
		note(sequence, "Hold", "under the vote: " .. last.Part)
	end
	sequence.T += dt
	local show = if options.Show ~= nil then options.Show() else nil
	if show ~= nil then
		local t = sequence.T - last.Reveal
		guard(state, "Show:Step", function()
			show:Step(last.Part, t, dt, UiFx.IsReducedMotion())
		end)
	end
	return NONE
end

function RoundEnd.Step(self: RoundEnd, input: Input): Wants
	local dt = if input.Dt == input.Dt then math.max(0, input.Dt) else 0
	if input.Results then
		return self:_stepResults(dt, input)
	end
	-- (2026-10-22, map voting D6) the vote over the show's last shot: the stage holds until the vote leaves
	if input.Hold == true then
		local held = self:_stepHold(dt)
		if held ~= nil then
			return held
		end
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
		Show = RoundEnd.inspectShow(sequence.Show), -- (match end)
		-- (2026-10-22, map voting D6) the show's last shot holds under the vote right now
		Holding = sequence.Show ~= nil and (sequence.Show :: ShowState).Held == true and not (sequence.Show :: ShowState).Finished and not sequence.Interrupted,
	}
end

-- (match end) The show's state for Inspect / the DevBridge: the wipe, the parts and their slots, errors.
function RoundEnd.inspectShow(state: ShowState?): { [string]: any }?
	if state == nil then
		return nil
	end
	local slots: { string } = {}
	for _, slot in state.Schedule do
		table.insert(slots, string.format("%s start %.2f swap %.2f reveal %.2f", slot.Part, slot.Start, slot.Swap, slot.Reveal))
	end
	local errors: { string } = {}
	for name in state.Errors do
		table.insert(errors, name)
	end
	table.sort(errors)
	local entered: { number } = {}
	for index in state.Entered do
		table.insert(entered, index)
	end
	table.sort(entered)
	return {
		Wipe = state.Kind,
		Parts = table.clone(state.Parts),
		Slots = slots,
		Entered = entered,
		Mvp = state.Showcase.Mvp,
		Top = if type(state.Showcase.Top) == "table" then #state.Showcase.Top else 0,
		Style = state.Style,
		LineupCount = #state.Entries,
		Unit = state.Unit,
		Finished = state.Finished,
		Held = state.Held == true, -- (2026-10-22, map voting D6)
		Errors = errors,
	}
end

return RoundEnd
