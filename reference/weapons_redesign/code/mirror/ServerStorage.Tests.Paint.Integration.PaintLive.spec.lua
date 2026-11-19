--!strict
--[[
	Live replication scenario (playtest, INSIDE the game VM through the Studio DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "PaintLive" })

	Registers Workspace.ActiveMap (a TestArena copy, created when absent) with the LIVE services, lets
	connected clients sync, paints 480 seeded random splats through PaintService (the 20 Hz heartbeat
	flushes them as reliable PaintSplatBatch messages through Net), waits for delivery and prints the
	server state. The map stays registered on purpose: a tool then reads the client replica with
		PlayerScripts.Client.Controllers.PaintController.DevBridge:Invoke("PaintState")
	and compares GridHash / LastSequence with the printed "[PaintLive]" line (every batch also carried
	the server hash, so the replica's HashChecks/HashMismatches prove it matched all along).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.Parent.PaintFixtures)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("PaintLive (needs a playtest: Server datamodel through the DevBridge)", function() end)
		return
	end
	local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
	local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
	if not PaintService:IsRunning() then
		t.skip("PaintLive (fresh module copies: run it inside the game VM through the DevBridge)", function() end)
		return
	end

	t.it("replicates live paint to clients through Net", function()
		t.expect(PaintService:IsReplicating()).toBe(true)

		local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap) :: Model?
		if map == nil then
			local template = (ServerStorage:WaitForChild("Maps") :: Instance):FindFirstChild("TestArena") :: Model?
			assert(template ~= nil, "ServerStorage.Maps.TestArena is missing")
			local copy = template:Clone()
			copy.Name = Keys.Instances.ActiveMap
			copy.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			copy.Parent = Workspace
			map = copy
		end
		t.expect(TurfGridService:RegisterMap(map :: Model)).toBe(66)
		task.wait(2) -- clients register the replicated map and apply the post-reset snapshot

		PaintService:ResetStats()
		local rng = Random.new(4801)
		for _ = 1, 24 do
			for _ = 1, 20 do
				local spec = PaintFixtures.randomSpec(rng, TurfGridService:GetGrid())
				PaintService:Paint({ OwnerId = rng:NextInteger(1, 4), Kind = "Weapon" }, spec)
			end
			task.wait(0.06)
		end
		task.wait(1.5) -- heartbeat flush + delivery
		t.expect(PaintService:GetPendingCount()).toBe(0)
		local stats = PaintService:GetStats()
		t.expect(stats.RecordsSent).toBe(stats.RecordsApplied)
		t.expect(stats.BatchesSent).toBeGreaterThan(10)
		print(
			string.format(
				"[PaintLive] session=%d lastSequence=%d serverHash=%08x layout=%08x records=%d batches=%d bytes=%d (%.1f B/record, %.1f B/batch) apply=%.1f us/record",
				TurfGridService:GetSession(),
				PaintService:GetLastSequence(),
				TurfGridService:GetGridHash(),
				TurfGridService:GetLayoutHash(),
				stats.RecordsApplied,
				stats.BatchesSent,
				stats.BytesSent,
				stats.BytesSent / math.max(1, stats.RecordsSent),
				stats.BytesSent / math.max(1, stats.BatchesSent),
				stats.ApplyMicros / math.max(1, stats.RecordsApplied + stats.RecordsMissed)
			)
		)
	end)
end
