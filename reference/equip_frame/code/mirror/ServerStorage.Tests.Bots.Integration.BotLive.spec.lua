--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bots/Integration/BotLive" })

	Two free-roam bots (one per team) on the live lobby TestArena, driven by the LIVE services: the nav
	graph exists, both bots walk their paths, paint real TurfGrid ink through WeaponService:SubmitFire,
	dive and swim in their ink (every state requested through MovementValidationService and confirmed),
	and the bot tick stays within its CPU budget. Outside matches bots never target players.
	Restores free roam, removes its bots and resets the paint. Skipped in Edit mode.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local RUN_SECONDS = 20 -- at least this long (the CPU sample); longer under load until the checks hold

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("bot integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local BotService = require(Services.BotService) :: any
	local CharacterService = require(Services.CharacterService) :: any
	local MovementValidationService = require(Services.MovementValidationService) :: any
	local TurfGridService = require(Services.TurfGridService) :: any
	local WeaponService = require(Services.WeaponService) :: any

	t.it("drives free-roam bots on TestArena: paths, paint, swimming, validated states, CPU budget", function()
		local scale = Live.LoadScale()
		local unclean = Live.Clean(Live.Services(), scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		local nav = BotService:GetNavGraph()
		t.expect(nav.Stats.Valid > 500).toBe(true)

		local flags: { string } = {}
		local bots: { number } = {}
		local connection = MovementValidationService.Flagged:Connect(function(id: number, category: string, _severity: string, detail: string)
			if table.find(bots, id) ~= nil then
				table.insert(flags, string.format("%d %s %s", id, category, detail))
			end
		end)
		local ok, problem = pcall(function()
			TurfGridService:ResetPaint()
			BotService:ResetStats()
			WeaponService:ResetStats()
			BotService:SetFreeRoam(true)
			table.insert(bots, BotService:SpawnBot(1, "Fresh", "InkAK"))
			table.insert(bots, BotService:SpawnBot(2, "Fresh", "InkAK"))
			local S = Live.Services()
			local missing = Live.WaitAlive(S, bots, 15 * scale)
			if #missing > 0 then
				t.fail("bots did not spawn:\n" .. Live.DescribeAll(S, missing))
			end
			local owners: { number } = {}
			for _, id in bots do
				table.insert(owners, CharacterService:GetCombatant(id).PaintOwnerId)
				t.expect(BotService:IsBot(id)).toBe(true)
			end
			t.expect(owners[1] ~= owners[2]).toBe(true)

			-- At least RUN_SECONDS of play (the CPU sample), longer under load until every bot moved, shot
			-- and painted and one swam.
			local window = math.max(RUN_SECONDS, math.min(RUN_SECONDS * scale, 60))
			local started = os.clock()
			local function met(): boolean
				local coverage = TurfGridService:GetCoverage()
				local swam = false
				for index, id in bots do
					local info = BotService:GetBotInfo(id)
					if info.Distance <= 80 or info.Shots <= 20 or (coverage.ByOwner[owners[index]] or 0) <= 300 then
						return false
					end
					swam = swam or info.StatesVisited.SquidSwimming == true
				end
				return swam
			end
			Live.WaitFor(function()
				return os.clock() - started >= RUN_SECONDS and met()
			end, window, 0.5)

			local coverage = TurfGridService:GetCoverage()
			local stats = BotService:GetStats()
			local summary: { string } = {}
			for index, id in bots do
				local info = BotService:GetBotInfo(id)
				local painted = coverage.ByOwner[owners[index]] or 0
				local states: { string } = {}
				for name in info.StatesVisited do
					table.insert(states, name)
				end
				table.sort(states)
				table.insert(
					summary,
					string.format(
						"bot %d: moved %.0f, swam %.1f s, shots %d, painted %d cells, states %s, rejects %s",
						id,
						info.Distance,
						info.SwimTime,
						info.Shots,
						painted,
						table.concat(states, ","),
						HttpService:JSONEncode(info.StateRejects)
					)
				)
				local unmet: { string } = {}
				if info.Distance <= 80 then
					table.insert(unmet, string.format("moved %.0f studs (> 80 expected)", info.Distance))
				end
				if info.Shots <= 20 then
					table.insert(unmet, string.format("%d accepted shots (> 20 expected)", info.Shots))
				end
				if painted <= 300 then
					table.insert(unmet, string.format("painted %d cells (> 300 expected)", painted))
				end
				if #unmet > 0 then
					t.fail(string.format("bot %d: %s within %.0f s (load x%.2f): %s", id, table.concat(unmet, ", "), os.clock() - started, scale, Live.Describe(S, id)))
				end
			end
			print("[BotLive] " .. table.concat(summary, " | "))
			print(
				string.format(
					"[BotLive] tick avg %.3f ms, p95 %.3f ms, max %.3f ms over %d ticks (budget %.1f ms), deferred %d, path expansions %d",
					stats.Tick.AverageMs,
					stats.Tick.P95Ms,
					stats.Tick.MaxMs,
					stats.Tick.Ticks,
					stats.Tick.BudgetMs,
					stats.Tick.Deferred,
					stats.Tick.PathExpansions
				)
			)
			-- Both bots swam in their own ink at some point (states confirmed by the server).
			local swimmers = 0
			for _, id in bots do
				if BotService:GetBotInfo(id).StatesVisited.SquidSwimming then
					swimmers += 1
				end
			end
			if swimmers < 1 then
				t.fail("no bot swam in its ink:\n" .. Live.DescribeAll(S, bots))
			end
			if stats.Tick.AverageMs >= BotConfig.Tick.BudgetMs then
				t.fail(string.format("bot tick average %.3f ms over the %.1f ms budget (load x%.2f)", stats.Tick.AverageMs, BotConfig.Tick.BudgetMs, scale))
			end
			t.expect(table.concat(flags, "; ")).toBe("")
		end)
		connection:Disconnect()
		BotService:SetFreeRoam(false)
		for _, id in bots do
			BotService:RemoveBot(id)
		end
		for _, id in bots do
			t.expect(CharacterService:GetCombatant(id)).toBeNil()
			t.expect(BotService:IsBot(id)).toBe(false)
		end
		TurfGridService:ResetPaint()
		if not ok then
			error(problem, 0)
		end
	end)
end
