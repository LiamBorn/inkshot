--!strict
-- ObjectiveService/FlagSetup: where the flags stand — FlagBase markers, the spawn-pad fallback,
-- ids, ground snapping and problems — on unparented map fixtures with a fake raycast.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local FlagSetup = require(ServerScriptService.Server.Services.ObjectiveService.FlagSetup)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MARKER = Keys.MarkerAttributes
local TAGS = Keys.Tags

local function folder(parent: Instance, name: string): Folder
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

-- A SpecArena-like fixture: pads at z = -84 (team 1, facing +Z) and z = 84 (team 2, facing -Z).
local function fixture(withPads: boolean?): Model
	local map = Instance.new("Model")
	map.Name = "FlagFixture"
	folder(map, "Objectives")
	local spawns = folder(map, "Spawns")
	if withPads ~= false then
		for teamId, z in { [1] = -84, [2] = 84 } do
			local pad = Instance.new("Part")
			pad.Name = "SpawnPad_Team" .. teamId
			pad.Size = Vector3.new(16, 1, 16)
			pad.CFrame = CFrame.new(0, 0.5, z) * CFrame.Angles(0, if teamId == 1 then math.pi else 0, 0)
			pad:SetAttribute(MARKER.TeamId, teamId)
			pad:AddTag(TAGS.SpawnPoint)
			pad.Parent = spawns
		end
	end
	return map
end

local function addMarker(map: Model, name: string, kind: string, teamId: number, position: Vector3, objectiveId: string?)
	local part = Instance.new("Part")
	part.Name = name
	part.Position = position
	part:SetAttribute(MARKER.ObjectiveKind, kind)
	part:SetAttribute(MARKER.TeamId, teamId)
	if objectiveId ~= nil then
		part:SetAttribute(MARKER.ObjectiveId, objectiveId)
	end
	part:AddTag(TAGS.ObjectiveMarker)
	part.Parent = map:FindFirstChild("Objectives")
end

-- The ground is the plane y = 0 everywhere.
local function flatGround(origin: Vector3, direction: Vector3): Vector3?
	if origin.Y >= 0 and origin.Y + direction.Y <= 0 then
		return Vector3.new(origin.X, 0, origin.Z)
	end
	return nil
end

return function(t: TestKit.Context)
	t.it("uses FlagBase markers with their ObjectiveIds", function()
		local map = fixture()
		addMarker(map, "BaseA", "FlagBase", 1, Vector3.new(10, 2, -70), "AlphaFlag")
		addMarker(map, "BaseB", "FlagBase", 2, Vector3.new(-10, 2, 70), "BravoFlag")
		addMarker(map, "Zone", "Zone", 1, Vector3.new(0, 0, 0), "SomeZone") -- another kind: ignored
		local bases, problems = FlagSetup.find(map, { 1, 2 }, nil)
		t.expect(problems).toEqual({})
		t.expect(bases).toEqual({
			{ ObjectiveId = "AlphaFlag", TeamId = 1, Position = Vector3.new(10, 2, -70), Source = "Marker" },
			{ ObjectiveId = "BravoFlag", TeamId = 2, Position = Vector3.new(-10, 2, 70), Source = "Marker" },
		})
		map:Destroy()
	end)

	t.it("falls back to a point in front of each spawn pad, outside the spawn barrier, snapped to the ground", function()
		local map = fixture()
		local bases, problems = FlagSetup.find(map, { 1, 2 }, flatGround)
		t.expect(problems).toEqual({})
		local forward = FlagConfig.FallbackForward
		t.expect(forward > 16.8).toBe(true)
		t.expect(#bases).toBe(2)
		t.expect(bases[1].ObjectiveId).toBe("Flag1")
		t.expect(bases[1].Source).toBe("SpawnPad")
		t.expect(bases[1].Position).toBeCloseTo(Vector3.new(0, 0, -84 + forward), 1e-3)
		t.expect(bases[2].ObjectiveId).toBe("Flag2")
		t.expect(bases[2].Position).toBeCloseTo(Vector3.new(0, 0, 84 - forward), 1e-3)
		map:Destroy()
	end)

	t.it("mixes a marker for one team with the pad fallback for the other, and renames duplicate ids", function()
		local map = fixture()
		addMarker(map, "BaseB", "FlagBase", 2, Vector3.new(0, 4, 50), "Flag1")
		local bases = FlagSetup.find(map, { 2, 1 }, nil)
		t.expect(bases[1].TeamId).toBe(2)
		t.expect(bases[1].Source).toBe("Marker")
		t.expect(bases[1].ObjectiveId).toBe("Flag1")
		t.expect(bases[2].TeamId).toBe(1)
		t.expect(bases[2].Source).toBe("SpawnPad")
		t.expect(bases[2].ObjectiveId).never.toBe("Flag1")
		map:Destroy()
	end)

	t.it("reports a team without marker or pad, and a base with no ground below", function()
		local map = fixture(false)
		addMarker(map, "BaseA", "FlagBase", 1, Vector3.new(0, 2, -60))
		local bases, problems = FlagSetup.find(map, { 1, 2 }, function(): Vector3?
			return nil
		end)
		t.expect(#bases).toBe(1)
		t.expect(bases[1].ObjectiveId).toBe("Flag1")
		t.expect(bases[1].Position).toBe(Vector3.new(0, 2, -60)) -- kept unsnapped
		t.expect(#problems).toBe(2)
		t.expect(string.find(problems[1], "no ground below") ~= nil).toBe(true)
		t.expect(string.find(problems[2], "team 2 has no FlagBase marker and no spawn pad") ~= nil).toBe(true)
		map:Destroy()
	end)

	t.it("probes the ground from above the point down past it", function()
		local seen: { any } = {}
		local point = Vector3.new(3, 5, 7)
		local hit = FlagSetup.snap(point, function(origin: Vector3, direction: Vector3): Vector3?
			table.insert(seen, { origin, direction })
			return Vector3.new(3, 1, 7)
		end)
		t.expect(hit).toBe(Vector3.new(3, 1, 7))
		t.expect(seen[1][1]).toBe(point + Vector3.new(0, FlagConfig.GroundProbeUp, 0))
		t.expect(seen[1][2]).toBe(Vector3.new(0, -(FlagConfig.GroundProbeUp + FlagConfig.GroundProbeDown), 0))
		t.expect(FlagSetup.snap(point, nil)).toBe(point)
		t.expect(function()
			FlagSetup.find(nil :: any, { 1 }, nil)
		end).toThrow("map must be an Instance")
	end)
end
