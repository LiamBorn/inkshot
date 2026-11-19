--!strict
-- Hud/RoundEnd (Chat 43) — the round end played on ONE clock over DETACHED, script-free copies of the
-- designer's JudgingScreen and ResultsScreen (the place is only read): the end callout, JUDGING and the
-- race, the hit with the winner's stamp, the board with the jingle; every cue is played in the frame its
-- beat is drawn (within one 60 Hz frame); hidden mid-drumroll stops the drums; a hitch skips stale cues;
-- two rounds in a row; players who were not in the round; no JudgingScreen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local JudgeScreen = require(Controllers.UIController.Widgets.JudgeScreen)
local ResultsScreen = require(MatchHudFolder.Screens.ResultsScreen)
local ResultsTimeline = require(MatchHudFolder.Models.ResultsTimeline)
local RoundEnd = require(MatchHudFolder.RoundEnd)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(Controllers.Parent.UI.UiFx)

local ATTR = Keys.CombatantAttributes
local LEMON = Color3.fromHex("#f2e312")
local GRAPE = Color3.fromHex("#8a3cff")
local DT = 1 / 60
local B = ResultsTimeline.Beats

local function copy(name: string, host: Instance): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then ScreenCloner.CloneScreen(found, host) else nil
end

type Rig = {
	Store: Store.Store,
	RoundEnd: RoundEnd.RoundEnd,
	Judge: JudgeScreen.JudgeScreen?,
	Results: ResultsScreen.ResultsScreen?,
	Played: { { Cue: string, T: number } },
	Stopped: { string },
	Host: Folder,
}

local function rig(viewer: number, withJudge: boolean): Rig
	local host = Instance.new("Folder")
	host.Name = "RoundEndSpec"
	local store = Store.new()
	store:SetTeam(1, "Lemon", LEMON)
	store:SetTeam(2, "Grape", GRAPE)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, viewer)
	local resultsGui = copy("ResultsScreen", host)
	local judgeGui = if withJudge then copy("JudgingScreen", host) else nil
	local results = if resultsGui ~= nil then ResultsScreen.new(resultsGui, store, nil) else nil
	local judge = if judgeGui ~= nil
		then JudgeScreen.attach(judgeGui, {
			TeamColor = function(teamId: number): Color3
				return store:TeamColor(teamId)
			end,
		})
		else nil
	local self: Rig = {
		Store = store,
		RoundEnd = nil :: any,
		Judge = judge,
		Results = results,
		Played = {},
		Stopped = {},
		Host = host,
	}
	self.RoundEnd = RoundEnd.new({
		Store = store,
		Judge = function(): JudgeScreen.JudgeScreen?
			return judge
		end,
		Results = function(): ResultsScreen.ResultsScreen?
			return results
		end,
		PlayCue = function(cue: string): boolean?
			table.insert(self.Played, { Cue = cue, T = (self.RoundEnd:Inspect().T :: number) })
			return true
		end,
		StopCue = function(cue: string, _fade: number?)
			table.insert(self.Stopped, cue)
		end,
	})
	return self
end

local function cleanup(self: Rig)
	if self.Judge ~= nil then
		(self.Judge :: JudgeScreen.JudgeScreen):Destroy()
	end
	if self.Results ~= nil then
		(self.Results :: ResultsScreen.ResultsScreen):Destroy()
	end
	self.Host:Destroy()
end

-- The round `matchId` ended: MatchPhase Ended with the final team scores.
local function ended(self: Rig, matchId: string, a: number, b: number)
	self.Store:OnMatchState({ MatchId = matchId, Phase = "Ended", ModeId = "TeamDeathmatch", MapId = "TestArena", Overtime = false, Data = {} })
	self.Store:OnScores({ MatchId = matchId, Hidden = false, Teams = { { Id = 1, Score = a }, { Id = 2, Score = b } }, Combatants = {} })
end

-- Its results (players 1..10 unless `rows` names fewer).
local function results(self: Rig, matchId: string, a: number, b: number, winner: number?, rows: number?)
	local list = {}
	for id = 1, rows or 10 do
		table.insert(list, {
			CombatantId = id,
			TeamId = if id % 2 == 1 then 1 else 2,
			Score = id,
			Kills = id,
			Deaths = 1,
			Assists = 0,
			TurfPoints = 0,
			Medals = {},
			Left = false,
		})
	end
	self.Store:OnMatchState({ MatchId = matchId, Phase = "Results", ModeId = "TeamDeathmatch", MapId = "TestArena", Overtime = false, Data = {} })
	self.Store.Results = {
		MatchId = matchId,
		ModeId = "TeamDeathmatch",
		MapId = "TestArena",
		DurationPlayed = 600,
		Winner = if winner ~= nil then { Kind = "Team", TeamId = winner, Reason = "Score limit" } else { Kind = "Draw", Reason = "Tie" },
		Teams = { { TeamId = 1, Score = a }, { TeamId = 2, Score = b } },
		Combatants = list,
	} :: any
	self.RoundEnd:NoteResults()
end

local function step(self: Rig, ending: boolean, shown: boolean, dt: number?): RoundEnd.Wants
	return self.RoundEnd:Step({ Dt = dt or DT, Ending = ending, Results = shown, Device = "KeyboardMouse" })
end

-- the sequence time (-1 before the first step)
local function clock(self: Rig): number
	local value = self.RoundEnd:Inspect().T
	return if type(value) == "number" then value else -1
end

local function playedAt(self: Rig, cue: string): number?
	for _, entry in self.Played do
		if entry.Cue == cue then
			return entry.T
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.Configure({ ReducedMotion = false })
	end)
	t.afterEach(function()
		UiFx.ResetConfiguration()
	end)

	t.describe("RoundEnd", function()
		t.it("plays the end callout, JUDGING with the race, the hit with the stamp, then the board, in sync", function()
			local self = rig(1, true)
			if self.Judge == nil or self.Results == nil then
				cleanup(self)
				t.fail("the designer JudgingScreen / ResultsScreen templates are missing")
				return
			end
			local judge = self.Judge :: JudgeScreen.JudgeScreen
			ended(self, "m1", 50, 119)
			self.RoundEnd:BeginEnding("Finish", "m1")
			local wants = step(self, true, false)
			t.expect(wants.Judge).toBe(true)
			t.expect(wants.Board).toBe(false)
			t.expect(judge:Inspect().StampVisible).toBe(true) -- on screen in the first frame, with the sting
			for _ = 1, 30 do
				step(self, true, false)
			end
			local ending = judge:Inspect()
			t.expect(ending.Mode).toBe("Ending")
			t.expect(ending.StampText).toBe("FINISH!")
			t.expect(ending.StampVisible).toBe(true)
			t.expect(#self.Played).toBe(0) -- the sting is AudioController's (the same Notify), not the timeline's

			results(self, "m1", 50, 119, 2)
			local seen: { [string]: number } = {}
			local judgeUntil, boardFrom = -1, math.huge
			local midRace: { [string]: any }? = nil
			local atHit: { [string]: any }? = nil
			for frame = 0, math.floor(9 / DT) do
				local before = #self.Played
				wants = step(self, false, true)
				local now = self.RoundEnd:Inspect().T :: number
				if wants.Judge then
					judgeUntil = now
				end
				if wants.Board and boardFrom == math.huge then
					boardFrom = now
				end
				if midRace == nil and now >= B.Drumroll + 1.5 then
					midRace = judge:Inspect() :: any
				end
				for index = before + 1, #self.Played do
					local entry = self.Played[index]
					seen[entry.Cue] = entry.T
					if entry.Cue == "JudgeReveal" then
						atHit = judge:Inspect() :: any -- drawn in the same frame as the hit
					end
				end
				if frame == 0 then
					t.expect(now).toBe(0)
				end
			end
			-- every cue in the frame of its beat (60 Hz)
			t.expect(seen.JudgeDrumroll).never.toBeNil()
			t.expect((seen.JudgeDrumroll :: number) - B.Drumroll).toBeGreaterThanOrEqual(-1e-9)
			t.expect((seen.JudgeDrumroll :: number) - B.Drumroll).toBeLessThan(DT + 1e-6)
			t.expect((seen.JudgeReveal :: number) - B.Reveal).toBeGreaterThanOrEqual(-1e-9)
			t.expect((seen.JudgeReveal :: number) - B.Reveal).toBeLessThan(DT + 1e-6)
			t.expect((seen.Defeat :: number) - B.Board).toBeGreaterThanOrEqual(-1e-9)
			t.expect((seen.Defeat :: number) - B.Board).toBeLessThan(DT + 1e-6)
			t.expect(seen.Victory).toBeNil()
			-- the pictures of those frames
			local race = midRace :: { [string]: any }
			t.expect(race.Mode).toBe("Judge")
			t.expect(race.StampVisible).toBe(false)
			t.expect(tonumber(race.RightText) :: number).toBeGreaterThan(0)
			t.expect(tonumber(race.RightText) :: number).toBeLessThan(119)
			local hit = atHit :: { [string]: any }
			t.expect(hit.LeftText).toBe("50")
			t.expect(hit.RightText).toBe("119")
			t.expect(hit.StampVisible).toBe(true)
			t.expect(hit.StampText).toBe("GRAPE WINS!")
			t.expect(hit.StampSide).toBe("Right")
			-- the judge until it faded under the board, the board from its beat
			t.expect(judgeUntil).toBeLessThan(B.Board + B.JudgeFade)
			t.expect(judgeUntil).toBeGreaterThan(B.Board)
			t.expect(boardFrom - B.Board).toBeLessThan(DT + 1e-6)
			local board = (self.Results :: ResultsScreen.ResultsScreen):Inspect()
			t.expect(board.Title).toBe("DEFEAT")
			t.expect(board.Left.Score).toBe("50")
			t.expect(board.Right.Score).toBe("119")
			t.expect(board.Settled).toBe(true)
			t.expect(board.Crown).toBe(1)
			t.expect(board.RowsAlpha).toBe(1)
			t.expect(board.Lobby).toBe(true)
			local inspect = self.RoundEnd:Inspect()
			t.expect(inspect.FromEnding).toBe(true)
			t.expect(inspect.EndKind).toBe("Finish")
			t.expect(inspect.Judged).toBe(true)
			cleanup(self)
		end)

		t.it("hidden mid-drumroll (LOBBY): the drums stop, no later cue; shown again = the settled board", function()
			local self = rig(1, true)
			ended(self, "m2", 100, 87)
			results(self, "m2", 100, 87, 1)
			while clock(self) < B.Drumroll + 0.5 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "JudgeDrumroll")).never.toBeNil()
			local wants = step(self, false, false)
			t.expect(wants.Judge).toBe(false)
			t.expect(wants.Board).toBe(false)
			t.expect(self.Stopped).toEqual({ "JudgeDrumroll" })
			for _ = 1, 400 do
				step(self, false, false)
			end
			t.expect(playedAt(self, "JudgeReveal")).toBeNil()
			-- the results show again for the same round: the settled board, no stale cues
			wants = step(self, false, true)
			t.expect(wants.Board).toBe(true)
			t.expect(wants.Judge).toBe(false)
			step(self, false, true)
			t.expect(playedAt(self, "JudgeReveal")).toBeNil()
			t.expect(playedAt(self, "Victory")).toBeNil()
			if self.Results ~= nil then
				t.expect((self.Results :: ResultsScreen.ResultsScreen):Inspect().Title).toBe("VICTORY!")
			end
			cleanup(self)
		end)

		t.it("a hitch skips the cues it jumped over instead of stacking them", function()
			local self = rig(1, true)
			results(self, "m3", 3, 7, 2)
			step(self, false, true)
			step(self, false, true, 2.2) -- T 0 -> 2.2: past the drumroll's window
			t.expect(playedAt(self, "JudgeDrumroll")).toBeNil()
			t.expect((self.RoundEnd:Inspect().Fired :: any).Drumroll).toBe(-1)
			while clock(self) < B.Reveal + 0.1 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "JudgeReveal")).never.toBeNil() -- the next beat plays on time
			cleanup(self)
		end)

		t.it("two rounds in a row never share a sequence", function()
			local self = rig(1, true)
			results(self, "r1", 5, 2, 1)
			while clock(self) < B.Board + 3 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "Victory")).never.toBeNil()
			step(self, false, false) -- the vote
			table.clear(self.Played)
			ended(self, "r2", 1, 4)
			step(self, true, false)
			local wants = step(self, true, false)
			t.expect(wants.Judge).toBe(true)
			t.expect(self.RoundEnd:Inspect().Key).toBe("ending:r2")
			t.expect(self.RoundEnd:Inspect().EndKind).toBe("TimesUp") -- no Finish callout for this one
			results(self, "r2", 1, 4, 2)
			step(self, false, true)
			local inspect = self.RoundEnd:Inspect()
			t.expect(inspect.Key).toBe("results:r2")
			t.expect(inspect.T).toBe(0)
			t.expect(inspect.FromEnding).toBe(true)
			while clock(self) < B.Board + 0.1 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "Defeat")).never.toBeNil()
			t.expect(playedAt(self, "Victory")).toBeNil()
			cleanup(self)
		end)

		t.it("a player who was not in the round: drums and the hit, no jingle, '<TEAM> WINS!', no XP panel", function()
			local self = rig(42, true) -- id 42 waited in the lobby (no row)
			self.Store:ApplyAttribute(42, ATTR.TeamId, 2) -- an old team on their record
			results(self, "m4", 9, 4, 1)
			while clock(self) < B.Board + 4 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "JudgeDrumroll")).never.toBeNil()
			t.expect(playedAt(self, "JudgeReveal")).never.toBeNil()
			t.expect(playedAt(self, "Victory")).toBeNil()
			t.expect(playedAt(self, "Defeat")).toBeNil()
			if self.Results ~= nil then
				local board = (self.Results :: ResultsScreen.ResultsScreen):Inspect()
				t.expect(board.Title).toBe("LEMON WINS!")
				t.expect(board.Xp).toBeNil()
			end
			cleanup(self)
		end)

		t.it("without a JudgingScreen the board opens at once with the jingle and no drums", function()
			local self = rig(2, false)
			results(self, "m5", 3, 3, nil)
			local wants = step(self, false, true)
			t.expect(wants.Board).toBe(true)
			t.expect(wants.Judge).toBe(false)
			t.expect(playedAt(self, "DrawJingle")).toBe(0)
			for _ = 1, 200 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "JudgeDrumroll")).toBeNil()
			if self.Results ~= nil then
				t.expect((self.Results :: ResultsScreen.ResultsScreen):Inspect().Title).toBe("DRAW!")
			end
			cleanup(self)
		end)

		t.it("a previous round's reward never shows; this round's counts up", function()
			local self = rig(1, true)
			self.Store.Reward = { Xp = 999, Currency = 9, Lines = {}, LeveledUp = false }
			self.Store.Profile = { Level = 7, Xp = 400, XpToNextLevel = 1000 }
			results(self, "m6", 5, 2, 1) -- NoteResults: the 999 belongs to an earlier round
			while clock(self) < B.Board + 4 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "XpTick")).toBeNil()
			if self.Results ~= nil then
				t.expect((self.Results :: ResultsScreen.ResultsScreen):Inspect().Xp).toBe("+0 XP")
			end
			self.Store.Reward = { Xp = 120, Currency = 40, Lines = {}, LeveledUp = false } -- this round's
			for _ = 1, 120 do
				step(self, false, true)
			end
			t.expect(playedAt(self, "XpTick")).never.toBeNil()
			if self.Results ~= nil then
				t.expect((self.Results :: ResultsScreen.ResultsScreen):Inspect().Xp).toBe("+120 XP   +40 COINS")
			end
			cleanup(self)
		end)
	end)
end
