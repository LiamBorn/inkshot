--!strict
-- Chat 09B: FlagBase ObjectiveMarkers on SpecArena (SpecArena.AddFlagBases) and Tidewater Plaza
-- (TidewaterPlaza.Create), read by ObjectiveService's FlagSetup as marker bases (not the spawn-pad
-- fallback), one per team, mirrored with swapped TeamId. The validator side of Tidewater (0 errors,
-- 0 warnings with the markers) is Tests/Maps/TidewaterPlaza.spec.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local FlagSetup = require(ServerScriptService.Server.Services.ObjectiveService.FlagSetup)
local SpecArena = require(ServerStorage.DevTools.MapBuilders.SpecArena)
local TidewaterPlaza = require(ServerStorage.DevTools.MapBuilders.TidewaterPlaza)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MARKER = Keys.MarkerAttributes

local function flagMarkers(model: Instance): { Instance }
	local list: { Instance } = {}
	for _, marker in MapQuery.getObjectiveMarkers(model) do
		if marker:GetAttribute(MARKER.ObjectiveKind) == FlagConfig.MarkerKind then
			table.insert(list, marker)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("SpecArena FlagBase markers", function()
		t.it("adds one marker per team in Objectives, replacing earlier ones, read as Marker bases", function()
			local model = Instance.new("Model")
			model.Name = "SpecArenaFixture"
			t.expect(SpecArena.AddFlagBases(model)).toBe(2)
			t.expect(SpecArena.AddFlagBases(model)).toBe(2) -- idempotent
			local markers = flagMarkers(model)
			t.expect(#markers).toBe(2)
			for _, marker in markers do
				t.expect(marker.Parent and marker.Parent.Name).toBe(Keys.MapFolders.Objectives)
				local part = marker :: BasePart
				t.expect(part.CanCollide).toBe(false)
				t.expect(part.CanQuery).toBe(false)
				t.expect(part.Transparency).toBe(1)
				t.expect(part.Anchored).toBe(true)
			end
			local bases = FlagSetup.find(model, { 1, 2 }, nil)
			t.expect(#bases).toBe(2)
			t.expect(bases[1].ObjectiveId).toBe("Flag1")
			t.expect(bases[1].Source).toBe("Marker")
			t.expect(bases[2].ObjectiveId).toBe("Flag2")
			t.expect(bases[2].Source).toBe("Marker")
			-- On the floor 22 studs in front of each pad: the fallback's points, so CTF numbers hold.
			t.expect(bases[1].Position).toBeCloseTo(Vector3.new(0, 0.5, -84 + FlagConfig.FallbackForward), 1e-3)
			t.expect(bases[2].Position).toBeCloseTo(Vector3.new(0, 0.5, 84 - FlagConfig.FallbackForward), 1e-3)
			model:Destroy()
		end)
	end)

	t.describe("Tidewater Plaza FlagBase markers", function()
		t.it("stands a mirrored marker on each raised base platform", function()
			local model = TidewaterPlaza.Create()
			local markers = flagMarkers(model)
			t.expect(#markers).toBe(2)
			local bases = FlagSetup.find(model, { 1, 2 }, nil)
			t.expect(#bases).toBe(2)
			local scale = WorldConfig.StudsPerMeter
			for index, base in bases do
				t.expect(base.Source).toBe("Marker")
				t.expect(base.TeamId).toBe(index)
				t.expect(base.ObjectiveId).toBe("Flag" .. tostring(index))
				local metres = TidewaterPlaza.Layout.FlagBases[index]
				t.expect(Vector3.new(base.Position.X, 0, base.Position.Z)).toBeCloseTo(Vector3.new(metres.X * scale, 0, metres.Z * scale), 1e-3)
			end
			-- 180-degree image with swapped TeamId.
			t.expect(bases[2].Position).toBeCloseTo(Vector3.new(-bases[1].Position.X, bases[1].Position.Y, -bases[1].Position.Z), 1e-3)
			-- Outside the enemy spawn barrier.
			for teamId = 1, 2 do
				local enemyPad = MapQuery.getSpawnPad(model, 3 - teamId) :: BasePart
				local base = bases[teamId].Position
				local flat = Vector3.new(base.X - enemyPad.Position.X, 0, base.Z - enemyPad.Position.Z)
				t.expect(flat.Magnitude > PlayerConfig.SpawnBarrierRadius).toBe(true)
			end
			model:Destroy()
		end)
	end)
end
