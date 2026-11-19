--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge) — Chat 25 budget regression: a short
	stress window (DevTools/Perf/StressScenario: Chat 17's real bots, 4v4 Turf War on TestArena,
	NoRewards, the Studio player only watches) checked against the budgets in PERFORMANCE.md.
	Load-independent checks are strict (every shot batched, bytes per shot, unreliable sizes); the CPU
	checks use the budgets themselves (the shared Studio machine can be slow).
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Perf/Integration" })
]]

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local NetworkConfig = require(game:GetService("ReplicatedStorage").Shared.Config.NetworkConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SECONDS = 10
local WARMUP = 5
-- A 40-49 byte record + its share of a message (~16 bytes over ~1.2-2.3 shots per message); the legacy
-- one-table-per-shot ShotFired measured 125-136 bytes per shot.
local MAX_BYTES_PER_SHOT = 70
local REMOTES_BUDGET = 10 * 1024 -- NETWORK.md §5: <= 10 KB/s down per client
local BOT_TICK_BUDGET_MS = 4 -- BotConfig.Tick.BudgetMs / ARCHITECTURE §13
local SERVER_FRAME_BUDGET_MS = 4 -- p99 budget per frame (PERFORMANCE.md §2), used here for the average

return function(t: TestKit.Context)
	local live = RunService:IsRunning()
		and RunService:IsServer()
		and ServerScriptService:FindFirstChild("Server") ~= nil
		and ServerScriptService.Server:GetAttribute("BootState") == "Ready"
	if not live then
		t.skip("perf budget (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local services = ServerScriptService.Server.Services
	local BotService = (require :: any)(services.BotService)
	local MatchService = (require :: any)(services.MatchService)
	if BotService.FillTeams == nil then
		t.skip("perf budget (BotService not available)", function() end)
		return
	end
	local StressScenario = (require :: any)(ServerStorage.DevTools.Perf.StressScenario)

	t.it("an 8-bot Turf War window stays within the network and CPU budgets", function()
		local phase = MatchService:GetPhase()
		if phase ~= "Waiting" and phase ~= "Lobby" then
			t.fail("a match is running (" .. tostring(phase) .. "); the budget run needs an idle server")
			return
		end
		StressScenario.Start({ Seconds = SECONDS, Warmup = WARMUP, Loadout = "Mixed", Announce = false, Label = "BudgetLive" })
		local deadline = os.clock() + SECONDS + WARMUP + 45
		local status = StressScenario.Status()
		while status.State ~= "done" and status.State ~= "failed" and status.State ~= "stopped" and os.clock() < deadline do
			task.wait(0.5)
			status = StressScenario.Status()
		end
		if status.State ~= "done" then
			StressScenario.Stop()
			t.fail(string.format("stress run ended as %s: %s", status.State, tostring(status.Error)))
			return
		end
		local report = status.Report :: any
		local numbers = status.Numbers :: any
		t.expect(report).never.toBeNil()
		t.expect(numbers).never.toBeNil()

		-- Shots: every one batched (no legacy fallback), compact on the wire.
		t.expect(numbers.ShotsSent).toBeGreaterThan(0)
		t.expect(numbers.LegacyShots).toBe(0)
		t.expect(numbers.BatchedShots).toBe(numbers.ShotsSent)
		local batchRow: any = nil
		for _, row in report.Sent do
			if row.Name == "ShotsFired" then
				batchRow = row
			end
			if row.Name == "ShotFired" then
				t.fail("legacy ShotFired messages were sent during the window")
			end
		end
		t.expect(batchRow).never.toBeNil()
		local bytesPerShot = batchRow.BytesPerSecond * report.Seconds / math.max(numbers.BatchRecords, 1)
		t.expect(bytesPerShot).toBeLessThanOrEqual(MAX_BYTES_PER_SHOT)
		t.expect(batchRow.BytesPerMessage).toBeLessThanOrEqual(NetworkConfig.UnreliableMaxBytes)

		-- Remotes down per client within NETWORK.md's budget (estimated bytes, pre-compression).
		t.expect(report.SentBytesPerSecond).toBeLessThanOrEqual(REMOTES_BUDGET)

		-- CPU: the bots' own budget and the server's frame work.
		if numbers.BotTickAverageMs ~= nil then
			t.expect(numbers.BotTickAverageMs).toBeLessThanOrEqual(BOT_TICK_BUDGET_MS)
		end
		t.expect(report.Work.AvgMs).toBeLessThanOrEqual(SERVER_FRAME_BUDGET_MS)
		print(string.format(
			"[BudgetLive] shots %d sent (%.1f B/shot est), remotes %.2f KB/s est, wire %.2f KB/s, server work avg %.3f ms/f (%.1f ms/s), bot tick avg %s ms",
			numbers.ShotsSent,
			bytesPerShot,
			report.SentBytesPerSecond / 1024,
			report.Engine.DataSendKbps or -1,
			report.Work.AvgMs,
			report.Work.AvgMs * report.Work.Count / report.Seconds,
			tostring(numbers.BotTickAverageMs)
		))
	end)
end
