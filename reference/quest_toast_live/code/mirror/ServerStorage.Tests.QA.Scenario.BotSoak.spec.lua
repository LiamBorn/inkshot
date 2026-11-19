--!strict
--[[
	QA/Scenario/BotSoak — back-to-back matches played by REAL BotService bots (brains, navigation,
	every weapon, bombs, specials, super jumps) through the real fill path (MatchSettings.BotFill),
	every mode, both maps, all three difficulties (playtest, Server datamodel, through the DevBridge;
	about 3.5 minutes, start it in a thread and poll):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Scenario/BotSoak" })

	Per match: the fill creates the bots, the match reaches Playing, the bots fight (splats happen),
	every living bot's record stays sane, the match reaches its results and the lobby, the match
	bots are removed at the reset, and no error is logged. At the end: combatant records / bot
	characters / paint owners back to the baseline, one map, instance count stable. Warnings are
	printed ("[QA botsoak]") and every non-security warning fails the spec; security (movement)
	reports about bots are listed for review. No human takes part: the fill sees 0 humans and the
	roster is the bots (Chat 17's BotMatch pattern), nothing is granted (NoRewards).
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SHORT_PHASES = { Loading = 0.5, Intro = 1, Ended = 1.5, Results = 1, Resetting = 0.5 }
local DURATION = 25

type Plan = { ModeId: string, MapId: string, Difficulty: string, TeamSize: number? }

local PLAN: { Plan } = {
	{ ModeId = "TurfWar", MapId = "TestArena", Difficulty = "Chill" },
	{ ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", Difficulty = "Fresh" },
	{ ModeId = "CaptureTheFlag", MapId = "TestArena", Difficulty = "Fierce" },
	{ ModeId = "FreeForAll", MapId = "TestArena", Difficulty = "Fresh" },
	{ ModeId = "GunGame", MapId = "TidewaterPlaza", Difficulty = "Fierce" },
	{ ModeId = "Duel", MapId = "TestArena", Difficulty = "Chill", TeamSize = 2 },
	{ ModeId = "TurfWar", MapId = "TidewaterPlaza", Difficulty = "Fierce" },
}

return function(t: TestKit.Context)
	if not QaKit.live() then
		t.skip("bot soak (needs a playtest: Server datamodel)", function() end)
		return
	end

	local S = QaKit.services({
		"BotService",
		"CharacterService",
		"DamageService",
		"MatchService",
		"PaintService",
	})

	local function idle(): boolean
		local phase = S.MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	local function restore()
		if not idle() then
			S.MatchService:EndMatch("QA bot soak cleanup")
			QaKit.waitFor(idle, 15)
		end
		pcall(function()
			S.MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			S.MatchService:SetPhaseDurations(nil)
		end)
		pcall(function()
			S.BotService:SetEnvironmentOverrides(nil)
		end)
		S.BotService:RemoveAllBots()
	end

	t.afterEach(restore)

	t.it("plays every mode on both maps with real bots back to back, cleanly", function()
		t.expect(idle()).toBe(true)
		local capture = QaKit.captureLog()
		local baseline = QaKit.census()
		local problems: { string } = {}
		local security: { string } = {}
		local eliminations = 0
		local connection = S.DamageService.Eliminated:Connect(function(_event: any)
			eliminations += 1
		end)

		S.BotService:SetEnvironmentOverrides({
			CountHumans = function(): number
				return 0
			end,
		})
		S.MatchService:SetEnvironmentOverrides({
			GetCombatants = function(): { any }
				local list = {}
				for _, id in S.BotService:GetBots() do
					local combatant = S.CharacterService:GetCombatant(id)
					if combatant ~= nil then
						table.insert(list, combatant)
					end
				end
				return list
			end,
		})
		S.MatchService:SetPhaseDurations(SHORT_PHASES)

		for index, plan in PLAN do
			local started = os.clock()
			local before = eliminations
			local settings: { [string]: any } = {
				ModeId = plan.ModeId,
				MapId = plan.MapId,
				Duration = DURATION,
				BotFill = true,
				BotDifficulty = plan.Difficulty,
				NoRewards = true,
				ScoreLimit = 99,
			}
			if plan.TeamSize ~= nil then
				settings.TeamSize = plan.TeamSize
			end
			S.BotService:ResetStats()
			local ok, err = pcall(function()
				S.MatchService:StartMatch(settings)
			end)
			if not ok then
				table.insert(problems, string.format("%d %s: StartMatch raised %s", index, plan.ModeId, tostring(err)))
				continue
			end
			local bots: { number } = table.clone(S.BotService:GetBots())
			if #bots == 0 then
				table.insert(problems, string.format("%d %s: the fill created no bots", index, plan.ModeId))
			end
			if not QaKit.waitFor(function(): boolean
				return S.MatchService:GetPhase() == "Playing" or S.MatchService:GetPhase() == "FinalPhase"
			end, 20) then
				table.insert(problems, string.format("%d %s: never reached Playing (%s)", index, plan.ModeId, S.MatchService:GetPhase()))
			end
			local cut = false
			local infos: { [number]: any } = {}
			-- Snapshots sent while the map stays put = a client asked to resync (gap or hash mismatch, QA-03).
			local snapshotsAtStart = S.PaintService:GetStats().SnapshotsSent
			while S.MatchService:GetPhase() == "Playing" or S.MatchService:GetPhase() == "FinalPhase" do
				task.wait(1)
				for _, id in bots do
					if S.CharacterService:GetCombatant(id) ~= nil then
						for _, problem in QaKit.recordProblems(id) do
							table.insert(problems, string.format("%d %s bot %d: %s", index, plan.ModeId, id, problem))
						end
						infos[id] = S.BotService:GetBotInfo(id) or infos[id]
					end
				end
				if S.MatchService:IsOvertime() and not cut and os.clock() - started > DURATION + 20 then
					cut = true -- sudden death that bots cannot settle within 20 s: the host ends it
					S.MatchService:EndMatch("QA bot soak: overtime cut")
				end
			end
			local resyncs = S.PaintService:GetStats().SnapshotsSent - snapshotsAtStart
			if not QaKit.waitFor(idle, 20) then
				table.insert(problems, string.format("%d %s: stuck in %s", index, plan.ModeId, S.MatchService:GetPhase()))
			end
			-- The match bots leave at the reset.
			if not QaKit.waitFor(function(): boolean
				return #S.BotService:GetBots() == 0
			end, 5) then
				table.insert(problems, string.format("%d %s: %d bots left after the reset", index, plan.ModeId, #S.BotService:GetBots()))
			end
			local stats = S.BotService:GetStats()
			print(string.format(
				"[QA botsoak] %d %s on %s (%s): %d bots, %d splats, %.1f s, bot tick avg %.2f / p95 %.2f / max %.2f ms, %d ticks over budget",
				index,
				plan.ModeId,
				plan.MapId,
				plan.Difficulty,
				#bots,
				eliminations - before,
				os.clock() - started,
				stats.Tick.AverageMs,
				stats.Tick.P95Ms,
				stats.Tick.MaxMs,
				stats.Tick.OverBudget
			))
			-- What the server refused of the bots' own requests (a bot and the server should agree).
			local shots, rejects, stateRejects, stuck = 0, {}, {}, 0
			for _, info in infos do
				shots += info.Shots or 0
				for reason, count in info.ShotRejects or {} do
					rejects[reason] = (rejects[reason] or 0) + count
				end
				for reason, count in info.StateRejects or {} do
					stateRejects[reason] = (stateRejects[reason] or 0) + count
				end
				stuck += #(info.StuckSpots or {})
			end
			local function list(map: { [string]: number }): string
				local parts = {}
				for reason, count in map do
					table.insert(parts, reason .. "=" .. count)
				end
				table.sort(parts)
				return table.concat(parts, " ")
			end
			print(string.format(
				"[QA botsoak]    shots %d, shot rejects {%s}, state rejects {%s}, stuck spots %d, client paint resyncs during play %d",
				shots,
				list(rejects),
				list(stateRejects),
				stuck,
				resyncs
			))
			-- (A 25 s match may end without a splat on a calm difficulty; the whole soak must have many.)
		end
		connection:Disconnect()
		capture:Stop()
		task.wait(1)
		local final = QaKit.census()
		print(string.format(
			"[QA botsoak] census baseline -> final: workspace %d -> %d, replicated %d -> %d, combatants %d -> %d, bots %d -> %d, owners %d -> %d, maps %d, instances %d -> %d, heap %.1f -> %.1f MB",
			baseline.WorkspaceDescendants,
			final.WorkspaceDescendants,
			baseline.ReplicatedDescendants,
			final.ReplicatedDescendants,
			baseline.Combatants,
			final.Combatants,
			baseline.BotCharacters,
			final.BotCharacters,
			baseline.PaintOwners,
			final.PaintOwners,
			final.ActiveMaps,
			baseline.InstanceCount,
			final.InstanceCount,
			baseline.LuaHeapKb / 1024,
			final.LuaHeapKb / 1024
		))
		for _, message in capture:Warnings() do
			if string.find(message, "[Security]", 1, true) ~= nil then
				table.insert(security, message)
			end
		end
		print(string.format("[QA botsoak] security warnings about bots: %d", #security))
		for index = 1, math.min(#security, 12) do
			print("[QA botsoak]   " .. string.sub(security[index], 1, 200))
		end
		t.expect(problems).toEqual({})
		t.expect(eliminations >= #PLAN).toBe(true) -- the bots fight: at least one splat per match on average
		t.expect(capture:Errors()).toEqual({})
		t.expect(capture:Warnings({ "[Security]" })).toEqual({})
		t.expect(final.Combatants).toBe(baseline.Combatants)
		t.expect(final.BotCharacters).toBe(baseline.BotCharacters)
		t.expect(final.ActiveMaps).toBe(1)
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase) ~= "Playing").toBe(true)
	end)
end
