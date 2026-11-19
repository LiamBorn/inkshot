--!strict
--[[
	Data/Integration/RewardShareLive (Chat 49, owner request 2026-10-05: "rewards scaled by time played") — three
	short wave H rotation rounds on the LIVE services (playtest, Server datamodel, through the DevBridge, which pauses
	the rotation; this spec switches it on WITHOUT NoRewards so the real reward path runs (MatchEnded ->
	ProgressionService), and keeps ProgressionService TEST MODE on for the whole run: every grant is a dry run, the
	Studio profile never changes):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Data/Integration/RewardShareLive" })
	  1. SPAWN pressed shortly before the round's end (2 s): a small share and no base at all (the floor), only what
	     was earned;
	  2. a late deploy that plays 32 s: the base scaled by the share of the round played;
	  3. a deploy during the Intro: the whole round, the full base (the old numbers);
	  4. off again: the Studio profile unchanged (level, XP, coins, matches), no script error.
	Every round is ended by the spec only while test mode is on; the clean-up switches the rotation off (the running
	round is abandoned: no results, nothing granted) BEFORE test mode goes off. Leave the Studio player's input alone
	while it runs (about 70 s). Owner: Chat 49.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local Rewards = require(ServerScriptService.Server.Services.ProgressionService.Rewards)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- No NoRewards: the rounds take the real reward path, as dry runs (test mode). Short phases; a 2 s Intro to deploy in.
local OVERRIDES = {
	ResultsDuration = 1.5,
	VoteDuration = 2.5,
	Phases = { Loading = 0.3, Intro = 2, Ended = 0.4, Resetting = 0.3 },
	Seed = 49,
}

local LATE_PLAY = 32 -- seconds the late deployer of round 2 plays (above ProgressionConfig.Participation.MinSeconds)

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("reward share live (needs a running playtest with the Studio player)", function() end)
		return
	end
	local S = QaKit.services({ "RotationService", "MatchService", "CharacterService", "ProgressionService", "DataService" })
	local capture: QaKit.LogCapture? = nil

	local function progress(): { [string]: any }?
		local view = S.DataService:GetView(player)
		if view == nil then
			return nil
		end
		return {
			Level = view.Level,
			Xp = view.Xp,
			TotalXp = view.TotalXp,
			Currency = view.Currency,
			Matches = view.Stats.Matches,
			Wins = view.Stats.Wins,
		}
	end

	local function combatantId(): number
		local combatant = S.CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the Studio player has no combatant")
		return combatant.Id
	end

	-- Waits for a rotation round other than `previous` to reach `phase` ("Intro" or "Playing"); its match id.
	local function roundIn(phase: string, previous: string?): string
		t.expect(QaKit.waitFor(function(): boolean
			local id = S.MatchService:GetMatchId()
			return id ~= nil
				and id ~= previous
				and S.MatchService:GetPhase() == phase
				and S.RotationService:GetState(player).Phase == "Round"
		end, 25)).toBe(true)
		return S.MatchService:GetMatchId()
	end

	local function deploy()
		local ok, reason = S.RotationService:Deploy(player)
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
		t.expect(S.MatchService:IsInMatch(combatantId())).toBe(true)
	end

	-- Ends the running round (test mode must be on: the grant is a dry run) and returns its results once the
	-- automatic grant ran (MatchEnded fires as Results begins).
	local function endRound(matchId: string): any
		t.expect(S.ProgressionService:IsTestMode()).toBe(true)
		t.expect(S.MatchService:GetMatchSettings().NoRewards).toBe(false) -- the real reward path
		t.expect(S.MatchService:GetMatchSource()).toBe("Queue")
		t.expect(S.MatchService:EndMatch("RewardShareLive")).toBe(true)
		t.expect(QaKit.waitFor(function(): boolean
			local last = S.MatchService:GetLastResults()
			return S.MatchService:GetPhase() == "Results" and last ~= nil and last.MatchId == matchId
		end, 10)).toBe(true)
		return S.MatchService:GetLastResults()
	end

	-- The player's row and the automatic grant's report for it (a dry run).
	local function rowAndReport(results: any): (any, any)
		local id = combatantId()
		local row: any = nil
		for _, entry in results.Combatants do
			if entry.CombatantId == id then
				row = entry
			end
		end
		t.expect(row).never.toBeNil()
		t.expect(row.Left).toBe(false)
		t.expect(type(row.PlayedSeconds)).toBe("number")
		t.expect(type(row.Participation)).toBe("number")
		local grant = S.ProgressionService:GetLastGrant()
		t.expect(grant).never.toBeNil()
		t.expect(grant.MatchId).toBe(results.MatchId)
		t.expect(grant.Skipped).toBeNil()
		t.expect(grant.DryRun).toBe(true)
		local report: any = nil
		for _, entry in grant.Reports do
			if entry.Player == player then
				report = entry
			end
		end
		t.expect(report).never.toBeNil()
		t.expect(report.DryRun).toBe(true)
		t.expect(report.Duplicate).toBe(false)
		return row, report
	end

	-- The base XP of the row's outcome for a whole round (Win 1200 / Draw 600 / Loss or no contest 500).
	local function wholeBase(row: any, results: any): number
		local whole = table.clone(row)
		whole.Participation = 1
		whole.PlayedSeconds = results.DurationPlayed
		return Rewards.compute(whole, results.Winner, results.ModeId).Lines[1].Amount
	end

	-- What the grant must have computed from the row (Rewards is pure); the dry run adds level-up coins only.
	local function expectGrantOf(row: any, report: any, results: any): any
		local expected = Rewards.compute(row, results.Winner, results.ModeId)
		t.expect(report.Outcome).toBe(expected.Outcome)
		t.expect(report.Share).toBe(expected.Share)
		t.expect(report.Xp).toBe(expected.Xp)
		t.expect(report.Currency).toBe(expected.Currency + report.LevelsGained * ProgressionConfig.Currency.PerLevelUp)
		return expected
	end

	local function cleanUp()
		-- The rotation first: switching it off abandons the running round (no results, nothing granted); only then
		-- test mode off.
		if S.RotationService:IsEnabled() then
			S.RotationService:SetEnabled(false)
		end
		S.RotationService:SetTestOverrides(nil)
		S.ProgressionService:SetTestMode(false)
		local active = capture
		if active ~= nil then
			active:Stop()
			capture = nil
		end
	end

	t.afterEach(cleanUp)

	t.it("late SPAWN: no base in the last seconds, a scaled base after 32 s, the full base from the Intro", function()
		-- The DevBridge just respawned the player (rotation paused): let the character settle first (AvatarMood).
		task.wait(3)
		S.ProgressionService:SetTestMode(true)
		t.expect(S.ProgressionService:IsTestMode()).toBe(true)
		capture = QaKit.captureLog()
		local before = progress()
		t.expect(before).never.toBeNil()
		local rules = ProgressionConfig.Participation
		S.RotationService:SetTestOverrides(OVERRIDES)
		S.RotationService:SetEnabled(true)

		-- 1. SPAWN pressed 2 s before the end: share > 0 but under the floor (2 s < MinSeconds): no base
		local first = roundIn("Playing", nil)
		task.wait(4)
		deploy()
		task.wait(2)
		local results1 = endRound(first)
		local row1, report1 = rowAndReport(results1)
		t.expect(row1.PlayedSeconds > 0.5 and row1.PlayedSeconds < 5).toBe(true)
		t.expect(row1.Participation > 0 and row1.Participation < 1).toBe(true)
		local expected1 = expectGrantOf(row1, report1, results1)
		t.expect(report1.Share).toBe(0)
		t.expect(expected1.Lines[1].Amount).toBe(0) -- the whole round would have paid wholeBase (500 to 1200)
		t.expect(wholeBase(row1, results1) >= ProgressionConfig.Xp.Loss).toBe(true)

		-- 2. a late deploy that plays LATE_PLAY s: the base scaled by the share (above the floor, under the whole)
		local second = roundIn("Playing", first)
		task.wait(2)
		deploy()
		task.wait(LATE_PLAY)
		local results2 = endRound(second)
		local row2, report2 = rowAndReport(results2)
		t.expect(row2.PlayedSeconds >= rules.MinSeconds).toBe(true)
		t.expect(row2.Participation >= rules.MinShare and row2.Participation < 1).toBe(true)
		local expected2 = expectGrantOf(row2, report2, results2)
		t.expect(report2.Share).toBe(row2.Participation)
		local base2 = wholeBase(row2, results2)
		t.expect(expected2.Lines[1].Amount).toBe(math.floor(base2 * row2.Participation + 0.5))
		t.expect(expected2.Lines[1].Amount < base2).toBe(true)

		-- 3. deployed during the Intro: the whole round, the full base
		local third = roundIn("Intro", second)
		t.expect(S.MatchService:GetPhase()).toBe("Intro")
		deploy()
		t.expect(QaKit.waitFor(function(): boolean
			return S.MatchService:GetPhase() == "Playing"
		end, 10)).toBe(true)
		task.wait(2)
		local results3 = endRound(third)
		local row3, report3 = rowAndReport(results3)
		t.expect(row3.Participation).toBe(1)
		t.expect(row3.PlayedSeconds).toBe(results3.DurationPlayed)
		local expected3 = expectGrantOf(row3, report3, results3)
		t.expect(report3.Share).toBe(1)
		t.expect(expected3.Lines[1].Amount).toBe(wholeBase(row3, results3))

		print(
			string.format(
				"[RewardShareLive] %s: (1) played %.1f s of %.1f (%.1f %%) -> %s base %d, +%d XP; (2) played %.1f s of %.1f (%.1f %%) -> %s base %d of %d, +%d XP; (3) whole round %.1f s -> %s base %d, +%d XP (dry runs)",
				player.Name,
				row1.PlayedSeconds,
				results1.DurationPlayed,
				row1.Participation * 100,
				report1.Outcome,
				expected1.Lines[1].Amount,
				report1.Xp,
				row2.PlayedSeconds,
				results2.DurationPlayed,
				row2.Participation * 100,
				report2.Outcome,
				expected2.Lines[1].Amount,
				base2,
				report2.Xp,
				results3.DurationPlayed,
				report3.Outcome,
				expected3.Lines[1].Amount,
				report3.Xp
			)
		)

		-- 4. off again (the next round, if one started, is abandoned without results): the profile is unchanged and the
		-- grant log names the partial rounds' play time
		S.RotationService:SetEnabled(false)
		t.expect(progress()).toEqual(before)
		local active = capture :: QaKit.LogCapture
		local dryRuns: { string } = {}
		for _, entry in active.Entries do
			if string.find(entry.Message, "DRY RUN (test mode)", 1, true) ~= nil and string.find(entry.Message, player.Name, 1, true) ~= nil then
				table.insert(dryRuns, entry.Message)
			end
		end
		t.expect(#dryRuns).toBe(3)
		t.expect(string.find(dryRuns[1], "-- played", 1, true) ~= nil).toBe(true)
		t.expect(string.find(dryRuns[2], "-- played", 1, true) ~= nil).toBe(true)
		t.expect((string.find(dryRuns[3], "-- played", 1, true))).toBeNil()
		-- no script error from the reward path (other systems' engine noise is the gate's error counters' business)
		local ours: { string } = {}
		for _, message in active:Errors() do
			for _, needle in { "Progression", "Rewards", "MatchService", "MatchMachine" } do
				if string.find(message, needle, 1, true) ~= nil then
					table.insert(ours, message)
					break
				end
			end
		end
		t.expect(ours).toEqual({})
	end)
end
