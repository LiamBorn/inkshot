--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge; long: start it in a task.spawn and
	poll, see DEV_WORKFLOW §2):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bots/Integration/BotMatch" })

	A full short Turf War on TestArena filled with 8 bots (4v4) through the REAL fill path
	(MatchSettings.BotFill -> BotService on MatchStarted -> MatchService roster -> TeamService
	balance), no human in it: the human count seen by the fill is overridden to 0 and MatchService's
	roster to the bots, so ProgressionService grants nothing to the Studio player's profile.
	Checks: every bot moves and most swim; the teams paint a meaningful share of the map; bots
	splat each other and respawn; the match ends with valid results; the bot tick's CPU time stays
	within its budget; the match bots are removed when the match resets.
	Starts from a clean state (Support/Live); waits scale with the server's load; failures name the
	unmet condition with the per-bot summary.
	Restores every override it sets. Skipped in Edit mode.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local DURATION = 60
local SHORT_PHASES = { Loading = 0.5, Intro = 1, Ended = 1.5, Results = 1, Resetting = 0.5 }
local PROGRESS_ATTRIBUTE = "BotMatchProgress"
local WEAPON_LINEUP = {
	"InkAK",
	"InkBurstRifle",
	"SwellRoller",
	"InkShotgun",
	"TidebucketSlosher",
	"InkSniper",
	"GyreSplatling",
	"InkAK",
}

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("bot match integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local BotService = require(Services.BotService) :: any
	local CharacterService = require(Services.CharacterService) :: any
	local DamageService = require(Services.DamageService) :: any
	local MatchService = require(Services.MatchService) :: any
	local MovementValidationService = require(Services.MovementValidationService) :: any
	local RespawnService = require(Services.RespawnService) :: any
	local WeaponService = require(Services.WeaponService) :: any

	local function idle(): boolean
		local phase = MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	t.it("plays a full short Turf War with 8 bots (4v4): move, swim, paint, splat, respawn, valid results", function()
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		t.expect(#BotService:GetBots()).toBe(0)

		local connections: { any } = {}
		local bots: { number } = {}
		local isBot: { [number]: boolean } = {}
		local eliminations: { any } = {}
		local respawns = 0
		local flags: { string } = {}
		local results: { any } = {}
		local infos: { [number]: any } = {}
		local playingSince: number? = nil

		local ok, problem = pcall(function()
			BotService:SetEnvironmentOverrides({
				CountHumans = function(): number
					return 0
				end,
				Weapons = WEAPON_LINEUP, -- every archetype in the match (in order, deterministic)
			})
			MatchService:SetEnvironmentOverrides({
				GetCombatants = function(): { any }
					local list = {}
					for _, id in BotService:GetBots() do
						local combatant = CharacterService:GetCombatant(id)
						if combatant ~= nil then
							table.insert(list, combatant)
						end
					end
					return list
				end,
			})
			MatchService:SetPhaseDurations(SHORT_PHASES)
			BotService:ResetStats()
			WeaponService:ResetStats()
			table.insert(connections, DamageService.Eliminated:Connect(function(event: any)
				if isBot[event.VictimId] then
					table.insert(eliminations, event)
				end
			end))
			table.insert(connections, RespawnService.Respawned:Connect(function(combatant: any)
				if isBot[combatant.Id] and playingSince ~= nil then
					respawns += 1
				end
			end))
			table.insert(connections, MovementValidationService.Flagged:Connect(function(id: number, category: string, _severity: string, detail: string)
				if isBot[id] then
					table.insert(flags, string.format("%d %s %s", id, category, detail))
				end
			end))
			table.insert(connections, MatchService.MatchEnded:Connect(function(matchResults: any)
				table.insert(results, matchResults)
			end))
			table.insert(connections, MatchService.PhaseChanged:Connect(function(phase: string)
				if phase == "Playing" and playingSince == nil then
					playingSince = os.clock()
				elseif phase == "Ended" then
					for _, id in bots do
						infos[id] = BotService:GetBotInfo(id) -- before the match bots leave at Resetting
					end
				end
			end))

			local matchId = MatchService:StartMatch({
				ModeId = "TurfWar",
				MapId = "TestArena",
				Duration = DURATION,
				BotFill = true,
				BotDifficulty = "Fresh",
				NoRewards = true, -- DEV_WORKFLOW: live specs never grant rewards (bots only anyway)
			})
			for _, id in BotService:GetBots() do
				table.insert(bots, id)
				isBot[id] = true
			end
			if #bots ~= 8 then
				t.fail(string.format("the fill registered %d bots, expected 8 (phase %s)", #bots, MatchService:GetPhase()))
			end
			if not waitFor(function()
				return MatchService:GetPhase() == "Playing"
			end, 30 * scale) then
				t.fail("the match never reached Playing (phase " .. tostring(MatchService:GetPhase()) .. ")")
			end
			local perTeam: { [number]: number } = {}
			for _, id in bots do
				t.expect(MatchService:IsInMatch(id)).toBe(true)
				t.expect(BotService:GetBotInfo(id).MatchBot).toBe(true)
				local teamId = CharacterService:GetCombatant(id).TeamId
				perTeam[teamId] = (perTeam[teamId] or 0) + 1
			end
			t.expect(perTeam[1]).toBe(4)
			t.expect(perTeam[2]).toBe(4)

			-- Progress for the poller (the DevBridge call runs longer than one MCP call).
			local deadline = os.clock() + DURATION + 30 * scale
			while #results == 0 and os.clock() < deadline do
				ServerScriptService.Server:SetAttribute(
					PROGRESS_ATTRIBUTE,
					string.format("%s %.0fs left, %d splats, %d respawns", MatchService:GetPhase(), MatchService:GetTimeRemaining(), #eliminations, respawns)
				)
				task.wait(1)
			end
			if #results ~= 1 then
				t.fail(string.format("%d match results after %.0f s (phase %s)", #results, DURATION + 30 * scale, MatchService:GetPhase()))
			end
			local final = results[1]

			-- Valid results.
			t.expect(final.MatchId).toBe(matchId)
			t.expect(final.ModeId).toBe("TurfWar")
			t.expect(final.MapId).toBe("TestArena")
			t.expect(final.Winner.Kind == "Team" or final.Winner.Kind == "Draw").toBe(true)
			t.expect(#final.Combatants).toBe(8)
			t.expect(#final.Teams).toBe(2)
			local painted = final.Teams[1].TurfFraction + final.Teams[2].TurfFraction
			if final.Winner.Kind == "Team" then
				local winner = final.Winner.TeamId
				local loser = 3 - winner
				t.expect(final.Teams[winner].Score >= final.Teams[loser].Score).toBe(true)
			end

			-- Behaviour.
			local swimmers, totalShots, wallSwimmers = 0, 0, 0
			local counters: { [string]: number } = {}
			local stuckSpots: { string } = {}
			local lines: { string } = {}
			local stayed: { string } = {}
			for _, id in bots do
				local info = infos[id]
				if info == nil then
					t.fail(string.format("no end-of-match info for bot %d", id))
				end
				if info.Distance <= 150 then
					table.insert(stayed, string.format("%d %s moved %.0f (mode %s, stuck %s)", id, tostring(info.WeaponId), info.Distance, info.Mode, table.concat(info.StuckSpots, " ")))
				end
				if info.SwimTime > 0.5 then
					swimmers += 1
				end
				if info.StatesVisited.SquidWallSwimming then
					wallSwimmers += 1
				end
				for key, value in info.Counters do
					counters[key] = (counters[key] or 0) + value
				end
				for _, spot in info.StuckSpots do
					table.insert(stuckSpots, spot)
				end
				totalShots += info.Shots
				table.insert(
					lines,
					string.format(
						"%d %s: moved %.0f swam %.1fs shots %d (presses %d flicks %d rolls %d charged %d, rejects %s) K/D %d/%d mode %s state rejects %s",
						id,
						tostring(info.WeaponId),
						info.Distance,
						info.SwimTime,
						info.Shots,
						info.Presses,
						info.Flicks,
						info.Rolls,
						info.Charged,
						HttpService:JSONEncode(info.ShotRejects),
						info.Kills,
						info.Deaths,
						info.Mode,
						HttpService:JSONEncode(info.StateRejects)
					)
				)
			end
			local stats = BotService:GetStats()
			print("[BotMatch] " .. table.concat(lines, " | "))
			print(
				string.format(
					"[BotMatch] painted %.1f %% (Alpha %.1f, Bravo %.1f), winner %s %s, splats %d, respawns %d, shots %d, flags %d",
					painted * 100,
					final.Teams[1].TurfFraction * 100,
					final.Teams[2].TurfFraction * 100,
					final.Winner.Kind,
					tostring(final.Winner.TeamId),
					#eliminations,
					respawns,
					totalShots,
					#flags
				)
			)
			print(
				string.format(
					"[BotMatch] bot tick avg %.3f ms, p95 %.3f ms, max %.3f ms over %d ticks at %d Hz (budget %.1f ms/tick, %d over), deferred %d, A* expansions %d",
					stats.Tick.AverageMs,
					stats.Tick.P95Ms,
					stats.Tick.MaxMs,
					stats.Tick.Ticks,
					BotConfig.Tick.Rate,
					stats.Tick.BudgetMs,
					stats.Tick.OverBudget,
					stats.Tick.Deferred,
					stats.Tick.PathExpansions
				)
			)
			print(
				string.format(
					"[BotMatch] worst ms: tick sections %s; wall swimmers %d; counters %s; actions %s",
					HttpService:JSONEncode(stats.WorstSectionMs),
					wallSwimmers,
					HttpService:JSONEncode(counters),
					HttpService:JSONEncode(stats.Actions)
				)
			)
			if #stuckSpots > 0 then
				print("[BotMatch] last stuck hops: " .. table.concat(stuckSpots, " "))
			end
			if #flags > 0 then
				print("[BotMatch] flags: " .. table.concat(flags, "; ", 1, math.min(#flags, 10)))
			end
			local unmet: { string } = {}
			if #stayed > 0 then
				table.insert(unmet, "bots that barely moved: " .. table.concat(stayed, "; "))
			end
			if swimmers < 4 then
				table.insert(unmet, string.format("%d bots swam (>= 4 expected)", swimmers))
			end
			if painted <= 0.25 then
				table.insert(unmet, string.format("painted %.1f %% (> 25 %% expected)", painted * 100))
			end
			if #eliminations < 1 then
				table.insert(unmet, "no bot was splatted")
			end
			if respawns < 1 then
				table.insert(unmet, "no bot respawned")
			end
			if totalShots <= 500 then
				table.insert(unmet, string.format("%d accepted shots (> 500 expected)", totalShots))
			end
			if stats.Tick.AverageMs >= BotConfig.Tick.BudgetMs then
				table.insert(unmet, string.format("bot tick average %.3f ms over the %.1f ms budget (load x%.2f)", stats.Tick.AverageMs, BotConfig.Tick.BudgetMs, scale))
			end
			if #flags > 4 then
				table.insert(unmet, string.format("%d movement flags: %s", #flags, table.concat(flags, "; ", 1, math.min(#flags, 10))))
			end
			if #unmet > 0 then
				t.fail(table.concat(unmet, "\n") .. "\n" .. table.concat(lines, "\n"))
			end

			-- The match bots leave when the match resets.
			if not waitFor(idle, 45 * scale) then
				t.fail("the match did not return to the lobby (phase " .. tostring(MatchService:GetPhase()) .. ")")
			end
			if not waitFor(function()
				return #BotService:GetBots() == 0
			end, 15 * scale) then
				t.fail(string.format("%d match bots left after Resetting", #BotService:GetBots()))
			end
			for _, id in bots do
				t.expect(CharacterService:GetCombatant(id)).toBeNil()
			end
		end)

		for _, connection in connections do
			connection:Disconnect()
		end
		if not idle() then
			MatchService:EndMatch("Integration cleanup")
			waitFor(idle, 45 * scale)
		end
		pcall(function()
			MatchService:SetEnvironmentOverrides(nil)
		end)
		pcall(function()
			MatchService:SetPhaseDurations(nil)
		end)
		BotService:SetEnvironmentOverrides(nil)
		BotService:RemoveAllBots()
		ServerScriptService.Server:SetAttribute(PROGRESS_ATTRIBUTE, nil)
		if not ok then
			error(problem, 0)
		end
	end)
end
