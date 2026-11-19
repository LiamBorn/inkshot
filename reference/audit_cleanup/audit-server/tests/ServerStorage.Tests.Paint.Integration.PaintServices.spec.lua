--!strict
--[[
	Integration (playtest, Server datamodel): the BOOTED TurfGridService and PaintService on a
	SpecArena copy in Workspace. Run with:
		require(game.ServerStorage.DevTools.TestRunner).Run({ Filter = "Integration" })
	Afterwards the services are back on Workspace.ActiveMap (MapService's map) when there is one,
	otherwise without surfaces; the map copy is removed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.Parent.PaintFixtures)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("paint services integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	t.it("runs the booted paint services end to end on a SpecArena copy", function()
		local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
		local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
		local template = (ServerStorage:WaitForChild("Maps") :: Instance):FindFirstChild("SpecArena")
		assert(template ~= nil, "ServerStorage.Maps.SpecArena is missing")
		local folder = Instance.new("Folder")
		folder.Name = "PaintIntegrationTemp"
		local copy = template:Clone()
		copy.Parent = folder
		folder.Parent = Workspace
		local ok, err = pcall(function()
			local sessionBefore = TurfGridService:GetSession()
			t.expect(TurfGridService:RegisterMap(copy)).toBe(66)
			t.expect(TurfGridService:GetSession()).toBe(sessionBefore + 1)
			t.expect(TurfGridService:GetCoverage().TotalScoreableCells).toBe(24192)
			PaintService:ResetStats()
			PaintService:ResetMatchStats()

			local painted = 0
			local connection = TurfGridService.CellsChanged:Connect(function()
				painted += 1
			end)
			local rng = Random.new(4701)
			local started = os.clock()
			local claimed = 0
			for n = 1, 300 do
				local spec = PaintFixtures.randomSpec(rng, TurfGridService:GetGrid())
				local result = PaintService:Paint({ OwnerId = 1 + n % 2, CombatantId = 1 + n % 2, Kind = "Weapon" }, spec)
				claimed += result.CellsClaimed
			end
			local elapsed = os.clock() - started
			connection:Disconnect()
			t.expect(painted).toBeGreaterThan(100)

			local stats = PaintService:GetStats()
			t.expect(stats.RecordsApplied + stats.RecordsMissed).toBe(300)
			t.expect(PaintService:GetTurfPoints(1) + PaintService:GetTurfPoints(2)).toBeCloseTo(claimed * PaintConfig.PointsPerCell, 1e-9)
			local grid = TurfGridService:GetGrid()
			t.expect(TurfGridService:GetGridHash()).toBe(grid:ComputeHash())
			local coverage = TurfGridService:GetCoverage()
			t.expect((coverage.ByOwner[0] or 0) + (coverage.ByOwner[1] or 0) + (coverage.ByOwner[2] or 0)).toBe(24192)

			-- the snapshot a joiner would receive reproduces the server grid exactly
			local replica = (require :: any)(ReplicatedStorage.Shared.Paint.TurfGrid).new()
			replica:RegisterMap(copy)
			t.expect((PaintCodec.ApplySnapshot(replica, TurfGridService:ExportSnapshot()))).toBe(true)
			t.expect(replica:GetHash()).toBe(TurfGridService:GetGridHash())

			PaintService:Flush()
			t.expect(PaintService:GetPendingCount()).toBe(0)
			print(
				string.format(
					"[PaintIntegration] 300 Paint calls in %.2f ms (%.1f us/call incl. quantise+validate+apply), %d records, hash %08x",
					elapsed * 1000,
					elapsed / 300 * 1e6,
					stats.RecordsApplied,
					TurfGridService:GetGridHash()
				)
			)
		end)
		local active = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		if active ~= nil then
			TurfGridService:RegisterMap(active) -- give the live game its map back
		else
			TurfGridService:ClearSurfaces()
		end
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)
end
