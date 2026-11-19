--!strict
--[[
	Audit/Gameplay/MapQueryCache (audit 2026-11-12, shared#1 + shared#13, audit fix 7; reference/audit_cleanup/
	audit-gameplay/CHANGES.md) MapQuery.getTagged (and every getter built on it) walked the whole map and sorted on every
	call, and the tactical map asked for its own spawn pad every frame. Pins:
	  * a map in the DataModel is walked once per tag, then served from the cache: same order, a new array each time
	  * a tagged part added, a tag removed or a part destroyed shows at the very next query (no wait); a tagged part moved
	  in from elsewhere in the place shows once the deferred DescendantAdded ran
	  * a map outside the DataModel (unparented fixtures) is walked every time and its entry goes; a copy has its own
	  * MapController keeps its own pad per map and team: one lookup, again when the team changes, when the pad left the
	  map, and (while there is none) at most every Retry s
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) :: any

local TAGS = Keys.Tags
local MARKER = Keys.MarkerAttributes

local function part(parent: Instance, name: string, tag: string?, teamId: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(4, 1, 4)
	if tag ~= nil then
		p:AddTag(tag)
	end
	if teamId ~= nil then
		p:SetAttribute(MARKER.TeamId, teamId)
	end
	p.Parent = parent
	return p
end

-- A small map: pads for teams 1 and 2 under Spawns, bounds, a kill volume and an untagged wall.
local function fixture(): Model
	local map = Instance.new("Model")
	map.Name = "AuditMapQueryFixture"
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = map
	part(spawns, "PadB", TAGS.SpawnPoint, 2)
	part(spawns, "PadA", TAGS.SpawnPoint, 1)
	part(map, "Bounds", TAGS.MapBounds)
	part(map, "Sea", TAGS.KillVolume)
	part(map, "Wall", nil)
	return map
end

-- body(map, holder) with the fixture parked in the DataModel (a non-Archivable Workspace folder), always cleaned up.
local function inPlace(body: (map: Model, holder: Folder) -> ())
	local holder = Instance.new("Folder")
	holder.Name = "AuditMapQueryCacheSpec"
	holder.Archivable = false
	local map = fixture()
	map.Parent = holder
	holder.Parent = Workspace
	MapQuery._clearCache()
	local ok, problem = pcall(body, map, holder)
	holder:Destroy()
	map:Destroy()
	MapQuery._clearCache()
	if not ok then
		error(problem, 0)
	end
end

local function names(list: { Instance }): string
	local out = {}
	for _, instance in list do
		table.insert(out, instance.Name)
	end
	return table.concat(out, ",")
end

return function(t: TestKit.Context)
	t.describe("Audit: MapQuery caches per map and tag (shared#13)", function()
		t.it("walks a map in the place once per tag, then serves the same order in new arrays", function()
			inPlace(function(map)
				local before = MapQuery._cacheStats()
				local first = MapQuery.getTagged(map, TAGS.SpawnPoint)
				local second = MapQuery.getTagged(map, TAGS.SpawnPoint)
				local after = MapQuery._cacheStats()
				t.expect(names(first)).toBe("PadA,PadB")
				t.expect(names(second)).toBe("PadA,PadB")
				t.expect(after.Walks - before.Walks).toBe(1)
				t.expect(after.Hits - before.Hits).toBe(1)
				t.expect(first ~= second).toBe(true)
				table.remove(second, 1) -- a caller changing its array leaves the cache alone
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB")
				-- the getters built on it
				t.expect(MapQuery.getSpawnPad(map, 1).Name).toBe("PadA")
				t.expect(MapQuery.getSpawnPad(map, 2).Name).toBe("PadB")
				t.expect(MapQuery.getSpawnPad(map, 3)).toBe(nil)
				t.expect(MapQuery.getBoundsPart(map).Name).toBe("Bounds")
				t.expect(names(MapQuery.getKillVolumes(map))).toBe("Sea")
				t.expect(#MapQuery.getObjectiveMarkers(map)).toBe(0)
				local walks = MapQuery._cacheStats().Walks
				MapQuery.getSpawnPad(map, 1)
				MapQuery.getBoundsPart(map)
				t.expect(MapQuery._cacheStats().Walks).toBe(walks)
			end)
		end)

		t.it("an added, untagged or destroyed tagged part shows at the very next query", function()
			inPlace(function(map)
				local spawns = map:FindFirstChild("Spawns") :: Folder
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB")
				local padC = part(spawns, "PadC", TAGS.SpawnPoint, 1)
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB,PadC")
				padC:RemoveTag(TAGS.SpawnPoint)
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB")
				padC:AddTag(TAGS.SpawnPoint)
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB,PadC")
				local padA = spawns:FindFirstChild("PadA") :: Part
				padA:Destroy()
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadB,PadC")
				t.expect(MapQuery.getSpawnPad(map, 1).Name).toBe("PadC")
			end)
		end)

		t.it("a tagged part moved in from elsewhere in the place shows once the deferred signal ran", function()
			inPlace(function(map, holder)
				local outside = part(holder, "PadZ", TAGS.SpawnPoint, 2)
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB")
				outside.Parent = map:FindFirstChild("Spawns")
				task.wait()
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB,PadZ")
			end)
		end)

		t.it("a map outside the place is walked every time and its entry goes; a copy has its own", function()
			inPlace(function(map, holder)
				local copy = map:Clone()
				copy.Name = "AuditMapQueryFixture2"
				copy.Parent = holder
				local fromCopy = MapQuery.getTagged(copy, TAGS.SpawnPoint)
				t.expect(names(fromCopy)).toBe("PadA,PadB")
				t.expect(fromCopy[1]:IsDescendantOf(copy)).toBe(true)
				MapQuery.getTagged(map, TAGS.SpawnPoint)
				t.expect(MapQuery._cacheStats().Maps).toBe(2)

				map.Parent = nil
				local before = MapQuery._cacheStats()
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB")
				t.expect(names(MapQuery.getTagged(map, TAGS.SpawnPoint))).toBe("PadA,PadB")
				local after = MapQuery._cacheStats()
				t.expect(after.Walks - before.Walks).toBe(2)
				t.expect(after.Hits - before.Hits).toBe(0)
				t.expect(after.Maps).toBe(1)
			end)
		end)
	end)

	t.describe("Audit: MapController keeps its own spawn pad (shared#1)", function()
		t.it("one lookup per map and team; again on a team change, a pad that left, and every Retry s while none", function()
			local MapController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController) :: any
			inPlace(function(map)
				local real = MapQuery.getSpawnPad
				local lookups = 0
				MapQuery.getSpawnPad = function(m: Instance, teamId: number): any
					lookups += 1
					return real(m, teamId)
				end
				local ok, problem = pcall(function()
					local pad = MapController._ownSpawnPad
					local now = 1000
					t.expect(pad(map, 1, now).Name).toBe("PadA")
					t.expect(pad(map, 1, now + 0.1).Name).toBe("PadA")
					t.expect(lookups).toBe(1)
					t.expect(pad(map, 2, now + 0.2).Name).toBe("PadB")
					t.expect(lookups).toBe(2)
					t.expect(pad(nil, 2, now + 0.2)).toBe(nil)
					t.expect(pad(map, 0, now + 0.2)).toBe(nil)
					t.expect(lookups).toBe(2)
					local spawns = map:FindFirstChild("Spawns") :: Folder
					;(spawns:FindFirstChild("PadB") :: Part).Parent = nil -- streamed out
					t.expect(pad(map, 2, now + 0.3)).toBe(nil)
					t.expect(lookups).toBe(3)
					pad(map, 2, now + 0.4)
					t.expect(lookups).toBe(3)
					pad(map, 2, now + 1.4)
					t.expect(lookups).toBe(4)
				end)
				MapQuery.getSpawnPad = real
				if not ok then
					error(problem, 0)
				end
			end)
		end)
	end)
end
