--!strict
--[[
	QA/Scenario/MatchSoak — back-to-back matches of every mode on the LIVE services with real bots and
	a chaos monkey (playtest, Server datamodel, through the DevBridge; about 3-4 minutes):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Scenario/MatchSoak" })
	(Start it in a task.spawn and poll: see Documentation/handoffs/26-qa.md "How to run".)

	Two cycles of Turf War, Team Deathmatch, Capture the Flag, Free-for-all, Gun Game and Duels 2v2,
	each with four fresh bots (registered before, removed after, like players joining and leaving), a
	seeded chaos monkey during Playing (shots, bombs, specials, super jumps, splats, paint, ink) and
	churn (every ~2 s, half the time, one bot leaves mid-match and a new one joins late).
	Asserts, per match: it reaches the results and returns to the lobby in time (no stuck phase),
	and nothing raised; at the end: no server errors logged, the bots' records, characters and paint
	owners are gone, one map is loaded, and instance counts / Lua heap after the second cycle stay
	within bounds of the first (no per-match leak). The measured numbers are printed ("[QA soak]").
	The roster is limited to the bots (the Studio player watches; nothing is granted to their profile).
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local Chaos = require(script.Parent.Parent.Support.Chaos)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ALLOWED_LOG: { string } = {} -- every warning in the window is reviewed (Log:Error prints warnings)
local PLAYING_SECONDS = 8
local CYCLES = 2

type MatchPlan = { ModeId: string, Settings: { [string]: any } }

local PLAN: { MatchPlan } = {
	{ ModeId = "TurfWar", Settings = {} },
	{ ModeId = "TeamDeathmatch", Settings = { ScoreLimit = 99 } },
	{ ModeId = "CaptureTheFlag", Settings = { ScoreLimit = 99 } },
	{ ModeId = "FreeForAll", Settings = { ScoreLimit = 99 } },
	{ ModeId = "GunGame", Settings = {} },
	{ ModeId = "Duel", Settings = { TeamSize = 2, ScoreLimit = 99 } },
}

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("match soak (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local S = session.Services
	for name, service in QaKit.services({ "BombService", "SpecialService", "SuperJumpService" }) do
		S[name] = service
	end

	t.afterEach(function()
		pcall(function()
			S.ObjectiveService:SetEnvironmentOverrides(nil)
		end)
		session:Cleanup()
	end)

	t.it("plays two cycles of every mode back to back without leaks, stuck phases or errors", function()
		t.expect(session:Idle()).toBe(true)
		local capture = QaKit.captureLog()
		local monkey = Chaos.new(S, 26)
		local baseline = QaKit.census()
		local afterCycle: { QaKit.Census } = {}
		local problems: { string } = {}
		local serial = 0
		local forcedEnds = 0
		local churns = 0
		local churnRng = Random.new(2026)

		for cycle = 1, CYCLES do
			for _, plan in PLAN do
				serial += 1
				local names = {}
				for index = 1, 4 do
					table.insert(names, string.format("QaSoak%d_%d", serial, index))
				end
				local ids = session:AddBots(names)
				local roster = table.clone(ids)
				S.ObjectiveService:SetEnvironmentOverrides({
					IncludeCombatant = function(id: number): boolean
						return table.find(roster, id) ~= nil
					end,
				})
				local settings = table.clone(plan.Settings)
				settings.ModeId = plan.ModeId
				settings.MapId = "SpecArena"
				settings.Duration = PLAYING_SECONDS
				local resultsBefore = #session.Results
				local started = os.clock()
				local ok, err = pcall(function()
					session:Start(settings)
				end)
				if not ok then
					table.insert(problems, string.format("%s: StartMatch raised %s", plan.ModeId, tostring(err)))
				else
					session:WaitPhase("Playing", 6)
					local overtimeSince: number? = nil
					local cut = false
					local nextChurn = os.clock() + 2
					while S.MatchService:GetPhase() == "Playing" or S.MatchService:GetPhase() == "FinalPhase" do
						monkey:Step(ids)
						task.wait(0.05)
						-- Churn every ~2 s: sometimes a bot leaves mid-match and a new one joins late.
						if os.clock() >= nextChurn then
							nextChurn = os.clock() + 2
							if churnRng:NextNumber() < 0.5 and #ids > 2 then
								local leaver = table.remove(ids, churnRng:NextInteger(1, #ids)) :: number
								local index = table.find(session.Bots, leaver)
								if index ~= nil then
									table.remove(session.Bots, index)
								end
								S.CharacterService:UnregisterBot(leaver)
								churns += 1
								local joiner = S.CharacterService:RegisterBot(string.format("QaSoak%d_late%d", serial, churns)).Id
								table.insert(ids, joiner)
								table.insert(session.Bots, joiner)
								table.insert(roster, joiner)
							end
						end
						-- Sudden death can last minutes when nobody scores (the monkey never captures
						-- flags): after 4 s of overtime the host ends the match.
						if S.MatchService:IsOvertime() and not cut then
							overtimeSince = overtimeSince or os.clock()
							if os.clock() - (overtimeSince :: number) > 4 then
								cut = true
								S.MatchService:EndMatch("QA soak: overtime cut")
								forcedEnds += 1
							end
						end
					end
					if not session:WaitFor(function(): boolean
						return #session.Results > resultsBefore
					end, 10) then
						table.insert(problems, plan.ModeId .. ": no results")
					end
					if not session:WaitFor(function(): boolean
						return session:Idle()
					end, 12) then
						table.insert(problems, plan.ModeId .. ": stuck in " .. tostring(S.MatchService:GetPhase()))
					end
					-- Nobody stays stuck: back in the lobby every bot lives again with a sane record.
					local stuck: { string } = {}
					session:WaitFor(function(): boolean
						table.clear(stuck)
						for _, id in ids do
							local state = S.CharacterService:GetState(id)
							if not S.DamageService:IsAlive(id) or not CharacterState.GetInfo(state).Alive then
								table.insert(stuck, string.format("%d %s", id, CharacterState.GetName(state)))
							elseif #QaKit.recordProblems(id) > 0 then
								table.insert(stuck, string.format("%d record %s", id, QaKit.recordProblems(id)[1]))
							end
						end
						return #stuck == 0
					end, 10)
					for _, entry in stuck do
						table.insert(problems, string.format("%s: bot %s after the match", plan.ModeId, entry))
					end
				end
				-- The bots leave; the next match gets fresh ones.
				for _, id in ids do
					S.CharacterService:UnregisterBot(id)
				end
				table.clear(session.Bots)
				S.ObjectiveService:SetEnvironmentOverrides(nil)
				session:Cleanup() -- restores the environment and phase durations for the next Start
				print(string.format("[QA soak] %d %s in %.1f s", serial, plan.ModeId, os.clock() - started))
			end
			task.wait(1)
			local census = QaKit.census()
			afterCycle[cycle] = census
			print(string.format(
				"[QA soak] cycle %d: workspace %d, replicated %d, combatants %d, bots %d, owners %d, maps %d, heap %.1f MB, total %.0f MB, instances %d",
				cycle,
				census.WorkspaceDescendants,
				census.ReplicatedDescendants,
				census.Combatants,
				census.BotCharacters,
				census.PaintOwners,
				census.ActiveMaps,
				census.LuaHeapKb / 1024,
				census.TotalMemoryMb,
				census.InstanceCount
			))
		end
		capture:Stop()

		local counts = {}
		for action, count in monkey.Counts do
			table.insert(counts, action .. "=" .. count)
		end
		table.sort(counts)
		print(string.format("[QA soak] chaos actions: %s; overtime cuts %d; leave/join churns %d", table.concat(counts, " "), forcedEnds, churns))
		print(string.format(
			"[QA soak] baseline: workspace %d, replicated %d, combatants %d, heap %.1f MB",
			baseline.WorkspaceDescendants,
			baseline.ReplicatedDescendants,
			baseline.Combatants,
			baseline.LuaHeapKb / 1024
		))

		t.expect(problems).toEqual({})
		t.expect(monkey.Raised).toEqual({})
		t.expect(capture:Problems(ALLOWED_LOG)).toEqual({})
		local final = afterCycle[CYCLES]
		local first = afterCycle[1]
		t.expect(final.Combatants).toBe(baseline.Combatants)
		t.expect(final.BotCharacters).toBe(0)
		t.expect(final.ActiveMaps).toBe(1)
		t.expect(final.PaintOwners <= baseline.PaintOwners).toBe(true)
		-- No per-match growth: the second cycle ends where the first did (small slack for pools).
		t.expect(final.WorkspaceDescendants - first.WorkspaceDescendants < 100).toBe(true)
		t.expect(final.ReplicatedDescendants - first.ReplicatedDescendants < 50).toBe(true)
		t.expect((final.LuaHeapKb - first.LuaHeapKb) / 1024 < 24).toBe(true)
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase) ~= "Playing").toBe(true)
	end)
end
