--!strict
-- MatchEnd/RoundEndShow (match end build, lead, 2026-10-09; reference/match_end/CONTRACT.md §6) — RoundEnd plays
-- the round-end SHOW on one clock over fake screens and a fake 3D stage: MVP → bars → top 5 in order, each
-- part's screen wanted only while it is on (the top-5 screen for the whole show, for its layout), the stage
-- entered under each cover, the line-up placed from the cards' points, the cues on their frames; skipped parts
-- (no MVP, no teams); no show screens = the judge + board as before; hidden mid-show = the stage left and every
-- screen reset, and no resume; a failing part does not stop the rest; and the real goo wipe on a detached copy
-- of the InkSplatterScreen. (Top 3 build, 2026-10-21) The Top3 style: three entries, the spot, the plates on the
-- stage's feet, a landing + a pop per rank; an old template keeps today's top 5.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GooWipe = require(Controllers.Parent.UI.GooWipe)
local SplatWipe = require(Controllers.Parent.UI.SplatWipe)
local ResultsTimeline = require(MatchHudFolder.Models.ResultsTimeline)
local RoundEnd = require(MatchHudFolder.RoundEnd)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local Store = require(MatchHudFolder.Store)

local ATTR = Keys.CombatantAttributes
local LEMON = Color3.fromHex("#f2e312")
local GRAPE = Color3.fromHex("#8a3cff")
local DT = 1 / 60
local TOLERANCE = DT * 1.5 -- a swap lands on the first frame at or past its time (float steps)
local B = ResultsTimeline.Beats
local TL = MatchEndConfig.Timeline

type Fake = { [string]: any }

type Rig = {
	Store: Store.Store,
	RoundEnd: RoundEnd.RoundEnd,
	Mvp: Fake,
	Meter: Fake,
	Top5: Fake,
	Show: Fake,
	Log: { string },
	Played: { { Cue: string, T: number } },
	Host: Folder,
	Wipe: ScreenGui?,
}

local function now(self: Rig): number
	return self.RoundEnd:Inspect().T or 0
end

local function fakeScreen(self: Rig, name: string, fail: boolean?): Fake
	local screen: Fake = { Renders = 0, Resets = 0, Prepared = nil, LastT = nil }
	function screen.Prepare(_s: Fake, info: any, extra: any)
		screen.Prepared = info
		screen.Extra = extra
		table.insert(self.Log, name .. ":Prepare")
	end
	function screen.Render(_s: Fake, t: number, _a: any, _b: any)
		if fail then
			error("boom")
		end
		screen.Renders += 1
		screen.LastT = t
	end
	function screen.Reset(_s: Fake)
		screen.Resets += 1
		table.insert(self.Log, name .. ":Reset")
	end
	function screen.GetCardPoints(_s: Fake): { Vector2 }
		return { Vector2.new(960, 820), Vector2.new(680, 770), Vector2.new(1240, 770), Vector2.new(400, 720), Vector2.new(1520, 720) }
	end
	function screen.GetButtons(_s: Fake): { GuiButton }
		return {}
	end
	function screen.Inspect(_s: Fake): { [string]: any }
		return {}
	end
	function screen.Destroy(_s: Fake) end
	return screen
end

local function fakeShow(self: Rig): Fake
	local show: Fake = { Steps = {}, Args = nil }
	function show.SetMap(_s: Fake, _map: any)
		table.insert(self.Log, "SetMap")
	end
	function show.PrepareMvp(_s: Fake, entry: any, _color: Color3)
		table.insert(self.Log, "PrepareMvp:" .. entry.CombatantId)
	end
	function show.PrepareLineup(_s: Fake, entries: { any }, _colors: any, opts: any)
		table.insert(self.Log, "PrepareLineup:" .. #entries .. (if type(opts) == "table" and opts.Style ~= nil then ":" .. opts.Style else ""))
	end
	-- (Top 3 build) the feet the plates ride on
	function show.FeetPoints(_s: Fake): { Vector2 }
		show.FeetCalls = (show.FeetCalls or 0) + 1
		return { Vector2.new(970, 830), Vector2.new(1460, 709), Vector2.new(486, 709) }
	end
	function show.Enter(_s: Fake, kind: string, args: any)
		table.insert(self.Log, string.format("Enter:%s@%.4f", kind, now(self)))
		if kind == "Lineup" then
			show.Args = args
		end
	end
	function show.Step(_s: Fake, kind: string, _t: number, _dt: number, _reduced: boolean)
		show.Steps[kind] = (show.Steps[kind] or 0) + 1
	end
	function show.Leave(_s: Fake)
		table.insert(self.Log, "Leave")
	end
	function show.Inspect(_s: Fake): { [string]: any }
		return {}
	end
	return show
end

local function copy(name: string, host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then ScreenCloner.CloneScreen(found, host) else nil
end

local function rig(options: { Screens: boolean?, FailMvp: boolean?, Wipe: boolean?, Top3: boolean? }?): Rig
	local opts = options or {}
	local host = Instance.new("Folder")
	host.Name = "RoundEndShowSpec"
	local store = Store.new()
	store:SetTeam(1, "Lemon", LEMON)
	store:SetTeam(2, "Grape", GRAPE)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	local self: Rig = {
		Store = store,
		RoundEnd = nil :: any,
		Mvp = nil :: any,
		Meter = nil :: any,
		Top5 = nil :: any,
		Show = nil :: any,
		Log = {},
		Played = {},
		Host = host,
		Wipe = if opts.Wipe then copy("InkSplatterScreen", host) else nil,
	}
	self.Mvp = fakeScreen(self, "Mvp", opts.FailMvp)
	self.Meter = fakeScreen(self, "Meter")
	self.Top5 = fakeScreen(self, "Top5")
	if opts.Top3 then
		-- (Top 3 build) a Top3 template's binder: Design "Top3", Render gets the feet
		local top3 = self.Top5
		function top3.Inspect(_s: Fake): { [string]: any }
			return { Design = "Top3" }
		end
		function top3.Render(_s: Fake, t: number, _reduced: any, _xp: any, feet: any)
			top3.Renders += 1
			top3.LastT = t
			if feet ~= nil then
				top3.Feet = feet
			end
		end
	end
	self.Show = fakeShow(self)
	local screens = opts.Screens ~= false
	self.RoundEnd = RoundEnd.new({
		Store = store,
		Judge = function(): any
			return nil
		end,
		Results = function(): any
			return nil
		end,
		PlayCue = function(cue: string): boolean?
			table.insert(self.Played, { Cue = cue, T = now(self) })
			return true
		end,
		StopCue = function(_cue: string, _fade: number?) end,
		Mvp = function(): any
			return if screens then self.Mvp else nil
		end,
		Meter = function(): any
			return if screens then self.Meter else nil
		end,
		Top5 = function(): any
			return if screens then self.Top5 else nil
		end,
		Show = function(): any
			return self.Show
		end,
		WipeScreen = function(): ScreenGui?
			return self.Wipe
		end,
		InkColor = function(): Color3
			return LEMON
		end,
		Viewport = function(): Vector2?
			return Vector2.new(1920, 1080)
		end,
		Sound = function(): boolean
			return false
		end,
		LineupStyle = if opts.Top3 then "Top3" else nil,
	})
	return self
end

local function entry(id: number, team: number, rank: number, score: number): { [string]: any }
	return {
		CombatantId = id,
		TeamId = team,
		Rank = rank,
		Score = score,
		Kills = rank + 5,
		Deaths = 2,
		Assists = 1,
		Captures = 0,
		Returns = 0,
		Headshots = 0,
		Dominations = 0,
		BestStreak = 3,
		Awards = { "Top5" },
		AwardValues = { 0 },
		DisplayName = "Shown" .. id,
	}
end

-- The round ended and its results came with a Showcase (`mvp` false: nobody scored; `ffa`: no teams).
local function results(self: Rig, options: { Mvp: boolean?, Ffa: boolean? }?)
	local opts = options or {}
	local matchId = "M-show"
	local rows = {}
	for id = 1, 10 do
		table.insert(rows, {
			CombatantId = id,
			TeamId = if opts.Ffa then 0 else if id % 2 == 1 then 1 else 2,
			Score = id,
			Kills = id,
			Deaths = 1,
			Assists = 0,
			TurfPoints = 0,
			Medals = {},
			Left = false,
		})
	end
	self.Store:OnMatchState({ MatchId = matchId, Phase = "Results", ModeId = "TeamDeathmatch", MapId = "SpecArena", Overtime = false, Data = {} })
	self.Store.Results = {
		MatchId = matchId,
		ModeId = "TeamDeathmatch",
		MapId = "SpecArena",
		DurationPlayed = 600,
		Winner = if opts.Ffa then { Kind = "Combatant", CombatantId = 3, Reason = "Time" } else { Kind = "Team", TeamId = 1, Reason = "Score limit" },
		Teams = if opts.Ffa then {} else { { TeamId = 1, Score = 40 }, { TeamId = 2, Score = 31 } },
		Combatants = rows,
		Showcase = {
			Version = 1,
			Mvp = if opts.Mvp == false then nil else 3,
			Spot = "AlphaStage",
			Top = { entry(3, 1, 1, 900), entry(2, 2, 2, 700), entry(5, 1, 3, 650), entry(4, 2, 4, 500), entry(1, 1, 5, 400) },
			Teams = if opts.Ffa then {} else {
				{ TeamId = 1, Kills = 40, Assists = 9, Deaths = 31, Captures = 0 },
				{ TeamId = 2, Kills = 31, Assists = 7, Deaths = 40, Captures = 0 },
			},
		},
	} :: any
	self.RoundEnd:NoteResults()
end

-- Steps the sequence at 60 Hz until T reaches `until` (or the Results input turns off at `hideAt`); returns the
-- wants of every frame with their T.
local function run(self: Rig, untilT: number, hideAt: number?): { { T: number, Wants: RoundEnd.Wants } }
	local frames = {}
	local guard = 0
	while now(self) < untilT and guard < 5000 do
		guard += 1
		local hidden = hideAt ~= nil and now(self) >= hideAt
		local wants = self.RoundEnd:Step({ Dt = DT, Ending = false, Results = not hidden, Device = "KeyboardMouse" })
		table.insert(frames, { T = now(self), Wants = wants })
		if hidden then
			break
		end
	end
	return frames
end

local function find(list: { string }, prefix: string): number?
	for index, item in list do
		if string.sub(item, 1, #prefix) == prefix then
			return index
		end
	end
	return nil
end

local function enteredAt(self: Rig, kind: string): number?
	for _, item in self.Log do
		local name, at = string.match(item, "^Enter:(%a+)@([%d%.]+)$")
		if name == kind then
			return tonumber(at)
		end
	end
	return nil
end

local function cleanup(self: Rig)
	self.RoundEnd:Reset()
	self.Host:Destroy()
end

return function(t: TestKit.Context)
	t.describe("RoundEnd show (match end)", function()
		t.it("plays MVP, bars, top 5 on one clock (cuts without a wipe screen)", function()
			local self = rig()
			results(self)
			local frames = run(self, 18)
			local cut = ResultsTimeline.wipeTiming("Cut")
			local slots = ResultsTimeline.showSchedule({ Mvp = true, Judge = true, Lineup = true }, cut)
			t.expect(math.abs((enteredAt(self, "Mvp") :: number) - slots[1].Swap) <= TOLERANCE).toBe(true)
			t.expect(math.abs((enteredAt(self, "Judge") :: number) - slots[2].Swap) <= TOLERANCE).toBe(true)
			t.expect(math.abs((enteredAt(self, "Lineup") :: number) - slots[3].Swap) <= TOLERANCE).toBe(true)
			-- prepared once, the MVP's puppet first, the line-up's after the first part came on
			t.expect(find(self.Log, "SetMap") ~= nil).toBe(true)
			t.expect((find(self.Log, "PrepareMvp:3") :: number) < (find(self.Log, "Enter:Mvp") :: number)).toBe(true)
			t.expect((find(self.Log, "PrepareLineup:5") :: number) > (find(self.Log, "Enter:Mvp") :: number)).toBe(true)
			-- each screen wanted only while its part is on; the top 5 for the whole show; no board, no old judge
			for _, frame in frames do
				local w = frame.Wants
				local inMvp = frame.T >= slots[1].Swap and frame.T < slots[2].Swap
				local inJudge = frame.T >= slots[2].Swap and frame.T < slots[3].Swap
				t.expect(w.Mvp == true).toBe(inMvp)
				t.expect(w.Meter == true).toBe(inJudge)
				t.expect(w.Top5).toBe(true)
				t.expect(w.Board).toBe(false)
				t.expect(w.Judge).toBe(false)
			end
			-- the screens' data
			t.expect(self.Mvp.Prepared.Name).toBe("Shown3")
			t.expect(self.Mvp.Prepared.Score).toBe(900)
			t.expect(self.Meter.Extra.Unit).toBe(MatchEndConfig.Judge.Units.TeamDeathmatch)
			t.expect(self.Meter.Extra.ColorA).toBe(LEMON) -- the viewer's team on the left
			t.expect(self.Meter.Extra.TotalsA.Kills).toBe(40)
			t.expect(#self.Top5.Prepared.Entries).toBe(5)
			t.expect(self.Top5.Prepared.LocalId).toBe(1)
			t.expect(self.Top5.Prepared.NameOf(2)).toBe("Shown2")
			-- the line-up placed from the cards' points and the viewport
			t.expect(#self.Show.Args.CardPoints).toBe(5)
			t.expect(self.Show.Args.Viewport).toBe(Vector2.new(1920, 1080))
			t.expect((self.Show.Steps.Mvp or 0) > 0 and (self.Show.Steps.Judge or 0) > 0 and (self.Show.Steps.Lineup or 0) > 0).toBe(true)
			cleanup(self)
		end)

		t.it("plays every cue on its frame: the MVP hit, the drums, the jingle, a pop per card", function()
			local self = rig()
			results(self)
			run(self, 18)
			local slots = ResultsTimeline.showSchedule({ Mvp = true, Judge = true, Lineup = true }, ResultsTimeline.wipeTiming("Cut"))
			local expected = {
				{ Cue = "MvpReveal", At = slots[1].Reveal + MatchEndConfig.Mvp.BannerAt },
				{ Cue = "JudgeDrumroll", At = slots[2].Reveal + B.Drumroll },
				{ Cue = "JudgeReveal", At = slots[2].Reveal + B.Reveal },
				{ Cue = "Victory", At = slots[3].Reveal },
			}
			for index, want in expected do
				local got = self.Played[index]
				t.expect(got ~= nil and got.Cue).toBe(want.Cue)
				t.expect(math.abs(got.T - want.At) <= TOLERANCE).toBe(true)
			end
			local pops = 0
			for _, played in self.Played do
				if played.Cue == "LineupPop" then
					pops += 1
				end
			end
			t.expect(pops).toBe(5)
			cleanup(self)
		end)

		t.it("no MVP (nobody scored): the bars come first; no teams: MVP then the line-up", function()
			local self = rig()
			results(self, { Mvp = false })
			run(self, 12)
			t.expect(enteredAt(self, "Mvp")).toBeNil()
			t.expect((enteredAt(self, "Judge") :: number) <= TOLERANCE).toBe(true)
			t.expect(math.abs((enteredAt(self, "Lineup") :: number) - TL.JudgeLength) <= TOLERANCE).toBe(true)
			cleanup(self)
			local ffa = rig()
			results(ffa, { Ffa = true })
			run(ffa, 12)
			t.expect(enteredAt(ffa, "Judge")).toBeNil()
			t.expect(math.abs((enteredAt(ffa, "Lineup") :: number) - TL.MvpLength) <= TOLERANCE).toBe(true)
			cleanup(ffa)
		end)

		t.it("without the show's screens the judge + board play as before", function()
			local self = rig({ Screens = false })
			results(self)
			local frames = run(self, 2)
			t.expect(self.RoundEnd:Inspect().Show).toBeNil()
			t.expect(#self.Log).toBe(0)
			t.expect(frames[#frames].Wants.Mvp).toBe(false)
			cleanup(self)
		end)

		t.it("hidden mid-show: the stage is left, every screen reset, and it does not resume", function()
			local self = rig()
			results(self)
			run(self, 4, 3)
			t.expect(find(self.Log, "Leave") ~= nil).toBe(true)
			t.expect(self.Mvp.Resets >= 1 and self.Meter.Resets >= 1 and self.Top5.Resets >= 1).toBe(true)
			local again = self.RoundEnd:Step({ Dt = DT, Ending = false, Results = true, Device = "KeyboardMouse" })
			t.expect(again.Mvp).toBe(false)
			t.expect(again.Top5).toBe(false)
			t.expect(self.RoundEnd:Inspect().Show).toBeNil() -- (2026-11-12, audit client_ui_hud#5) the settled board stands in
			cleanup(self)
		end)

		t.it("a failing part does not stop the rest of the show", function()
			local self = rig({ FailMvp = true })
			results(self)
			run(self, TL.MvpLength + TL.JudgeLength + 1)
			t.expect(self.Meter.Renders > 0).toBe(true)
			t.expect(enteredAt(self, "Lineup") ~= nil).toBe(true)
			local errors = self.RoundEnd:Inspect().Show.Errors
			t.expect(table.find(errors, "MvpWinnerScreen:Render") ~= nil).toBe(true)
			cleanup(self)
		end)

		t.it("the configured wipe (splat; goo as the fallback) covers each swap on the show's clock and leaves the screen as it found it", function()
			local self = rig({ Wipe = true })
			local gui = self.Wipe
			if gui == nil or not (SplatWipe.Supports(gui) or GooWipe.Supports(gui)) then
				cleanup(self)
				return -- no InkSplatterScreen with a wipe in this place
			end
			local splat = MatchEndConfig.Wipe == "Splat" and SplatWipe.Supports(gui)
			local cover = if splat then SplatWipe.coverTime() else GooWipe.Close
			local reveal = if splat then 0.95 else GooWipe.Reveal
			results(self)
			run(self, cover * 0.5)
			t.expect(self.RoundEnd:Inspect().Show.Wipe).toBe(if splat then "Splat" else "Goo")
			t.expect(enteredAt(self, "Mvp")).toBeNil() -- still covering
			t.expect(gui.Enabled).toBe(true)
			run(self, cover + 0.1)
			local enter = enteredAt(self, "Mvp") :: number
			t.expect(enter >= cover).toBe(true)
			run(self, cover + 0.05 + TL.WipeHold + reveal + 0.2)
			t.expect(gui.Enabled).toBe(false) -- the wipe finished and put the screen back
			cleanup(self)
		end)

		-- (Top 3 build, 2026-10-21; reference/top3_show/build/CONTRACT.md)
		t.it("(Top 3) the Top3 style: three entries, the spot, the plates on the stage's feet, a landing + a pop per rank", function()
			local self = rig({ Top3 = true })
			results(self)
			local slots = ResultsTimeline.showSchedule({ Mvp = true, Judge = true, Lineup = true }, ResultsTimeline.wipeTiming("Cut"))
			run(self, slots[3].Reveal + MatchEndConfig.Top3.Land[1] + 0.5)
			t.expect(find(self.Log, "PrepareLineup:3:Top3") ~= nil).toBe(true)
			t.expect(#self.Top5.Prepared.Entries).toBe(3)
			t.expect(self.Top5.Prepared.Entries[1].CombatantId).toBe(3)
			t.expect(self.Show.Args ~= nil and self.Show.Args.Style == "Top3").toBe(true)
			t.expect(self.Show.Args.Spot).toBe("AlphaStage")
			t.expect((self.Show.FeetCalls or 0) > 0).toBe(true)
			t.expect(self.Top5.Feet ~= nil and #self.Top5.Feet == 3).toBe(true)
			local lands, pops = 0, 0
			for _, played in self.Played do
				if played.Cue == "SuperJumpLand" then
					lands += 1
				elseif played.Cue == "LineupPop" then
					pops += 1
				end
			end
			t.expect(lands).toBe(3)
			t.expect(pops).toBe(3)
			cleanup(self)
		end)

		t.it("(Top 3) the switch alone is not enough: an old template (no Design \"Top3\") keeps today's top 5", function()
			local self = rig({ Top3 = true })
			function self.Top5.Inspect(_s: Fake): { [string]: any }
				return {}
			end
			results(self)
			local slots = ResultsTimeline.showSchedule({ Mvp = true, Judge = true, Lineup = true }, ResultsTimeline.wipeTiming("Cut"))
			run(self, slots[3].Reveal + 1.0)
			t.expect(find(self.Log, "PrepareLineup:5") ~= nil).toBe(true)
			t.expect(#self.Top5.Prepared.Entries).toBe(5)
			t.expect(self.Show.Args ~= nil and self.Show.Args.Style == nil).toBe(true)
			cleanup(self)
		end)
	end)
end
