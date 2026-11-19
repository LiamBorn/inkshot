--!strict
--[[
	Live visual paint scenario (playtest, INSIDE the game VM through the Studio DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "PaintVisualLive" })

	Uses the map the live TurfGridService has registered, or registers a TestArena copy as Workspace.ActiveMap,
	then paints a gameplay-like mix (PaintVisualHarness.MakeRecords: shots, trails, charger lines, roller bands,
	blasts, bombs; owners 1 and 2) through the real PaintService:Paint in 20 Hz bursts of 6 (120 splats/s). The
	clients' PaintController replicas apply the batches and each client's PaintRenderer draws the confirmed
	records. A tool then reads the LIVE renderer on the Client datamodel:
		PlayerScripts.Client.Rendering.PaintRenderer.DevBridge:Invoke("Stats" | "Compare" | "Measure", ...)
	The map stays registered on purpose (screenshots, fallback checks). The seed advances on every run in the same
	playtest (the spec module is cached by the game VM), so repeated runs paint new splats over the old ones.
]]

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Harness = require(script.Parent.Parent.Parent.Parent.DevTools.PaintVisualHarness)

type SplatRecord = PaintTypes.SplatRecord

local COUNT = 480
local PER_BURST = 6

local runs = 0 -- runs in this game VM

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

-- The paint source kind a gameplay system would use for this record (cosmetic: PaintService only validates it).
local function sourceKind(record: SplatRecord): PaintTypes.PaintSourceKind
	if record.Shape == "Stripe" then
		return "Roller"
	elseif record.Radius >= 10 then
		return "Bomb"
	elseif record.Radius >= 6 then
		return "Special"
	elseif record.Stretch == 0 then
		return "Trail"
	end
	return "Weapon"
end

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("PaintVisualLive (needs a playtest: Server datamodel through the DevBridge)", function() end)
		return
	end
	local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
	local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
	if not PaintService:IsRunning() then
		t.skip("PaintVisualLive (fresh module copies: run it inside the game VM through the DevBridge)", function() end)
		return
	end

	t.it("paints hundreds of gameplay-like splats through the live PaintService", function()
		t.expect(PaintService:IsReplicating()).toBe(true)
		local grid = TurfGridService:GetGrid()
		local root = grid:GetRoot()
		if root == nil or not root:IsDescendantOf(Workspace) or #TurfGridService:GetSurfaces() == 0 then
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
			t.expect(TurfGridService:RegisterMap(map :: Model)).toBeGreaterThan(0)
			task.wait(2) -- clients register the replicated map and apply the post-reset snapshot
			root = grid:GetRoot()
		end

		runs += 1
		local records = Harness.MakeRecords(TurfGridService:GetSurfaces(), COUNT, 6 + runs)
		local painted, cells = 0, 0
		local started = os.clock()
		for index, record in records do
			local result = PaintService:Paint({ OwnerId = record.OwnerId, Kind = sourceKind(record) }, Harness.ToSpec(record))
			if result.Record ~= nil then
				painted += 1
			end
			cells += result.CellsChanged
			if index % PER_BURST == 0 then
				task.wait(0.05)
			end
		end
		local seconds = os.clock() - started
		task.wait(1.5) -- heartbeat flush + delivery
		t.expect(PaintService:GetPendingCount()).toBe(0)
		t.expect(painted).toBeGreaterThan(COUNT * 0.95)
		print(
			string.format(
				"[PaintVisualLive] run %d on %s: %d/%d splats painted in %.1f s (%d cells changed); session=%d lastSequence=%d serverHash=%08x",
				runs,
				if root then root:GetFullName() else "?",
				painted,
				COUNT,
				seconds,
				cells,
				TurfGridService:GetSession(),
				PaintService:GetLastSequence(),
				TurfGridService:GetGridHash()
			)
		)
	end)
end
