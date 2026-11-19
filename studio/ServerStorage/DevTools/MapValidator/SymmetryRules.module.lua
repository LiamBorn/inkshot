--!strict
--[[
	MapValidator/SymmetryRules — the 180-degree rule: rotating the map about the vertical axis
	through its centre ((x, z) -> (2cx - x, 2cz - z)) maps every piece onto an identical piece, so
	both teams get the same field (INKWAVE maps.js convention). Checked per group:
	  geometry  same shape class and vertex set, same collision, same registered paint faces
	            (rotated normals) with the same Scoreable / WallSwimmable flags   -> errors
	  spawns    pad of team 1 <-> pad of team 2 (TeamId 0 maps to 0)              -> errors
	  objectives same, with swapped TeamId                                        -> errors
	  bot nodes, decor                                                              -> warnings
	Rule ids: Symmetry.*.
	Owner: Chat 16.
]]

local Context = require(script.Parent.Context)
local MapConventions = require(game:GetService("ReplicatedStorage").Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(game:GetService("ReplicatedStorage").Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
local MapPaint = require(game:GetService("ReplicatedStorage").Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
local MapQuery = require(game:GetService("ReplicatedStorage").Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context
type PartInfo = Context.PartInfo
type Severity = Context.Severity

local LIMITS = MapConventions.Limits
local report = Context.report

local SymmetryRules = {}

type Item = {
	Instance: Instance,
	Kind: string, -- shape kind, or "Point" for attachments
	Vertices: { Vector3 },
	Center: Vector3,
	TeamId: number,
	Part: PartInfo?,
}

local BUCKET = 2 -- studs; centres are hashed on a coarse grid (neighbouring buckets searched)

local function bucketKey(x: number, y: number, z: number): string
	return string.format("%d,%d,%d", x, y, z)
end

local function swapTeam(teamId: number, teamCount: number): number
	if teamCount == 2 and (teamId == 1 or teamId == 2) then
		return 3 - teamId
	end
	return teamId
end

-- World paint signature of a part: rotated-normal-comparable list of registered faces.
type FaceSig = { Normal: Vector3, Scoreable: boolean, WallSwimmable: boolean }

local function paintSignature(entry: PartInfo): { FaceSig }
	local list: { FaceSig } = {}
	local faces = MapPaint.getPaintFaces(entry.Part, entry.Shape)
	for _, paintFace in faces do
		table.insert(list, { Normal = paintFace.Face.Normal, Scoreable = paintFace.Scoreable, WallSwimmable = paintFace.WallSwimmable })
	end
	return list
end

local function sameSignature(a: { FaceSig }, b: { FaceSig }): boolean
	if #a ~= #b then
		return false
	end
	local used: { [number]: boolean } = {}
	for _, fa in a do
		local rotated = MapGeometry.rotateDirection180(fa.Normal)
		local found = false
		for index, fb in b do
			if
				not used[index]
				and rotated:Dot(fb.Normal) > 0.999
				and fa.Scoreable == fb.Scoreable
				and fa.WallSwimmable == fb.WallSwimmable
			then
				used[index] = true
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

local function checkGroup(ctx: Context, items: { Item }, label: string, severity: Severity, compareTeams: boolean, comparePaint: boolean)
	local tolerance = LIMITS.SymmetryTolerance
	local buckets: { [string]: { number } } = {}
	for index, item in items do
		local c = item.Center
		local key = bucketKey(math.floor(c.X / BUCKET), math.floor(c.Y / BUCKET), math.floor(c.Z / BUCKET))
		local list = buckets[key] or {}
		table.insert(list, index)
		buckets[key] = list
	end
	local reportedPairs: { [Instance]: boolean } = {}
	for _, item in items do
		local rotatedCenter = MapGeometry.rotate180(item.Center, ctx.Center)
		local rotated: { Vector3 } = table.create(#item.Vertices)
		for _, v in item.Vertices do
			table.insert(rotated, MapGeometry.rotate180(v, ctx.Center))
		end
		local match: Item? = nil
		local bx = math.floor(rotatedCenter.X / BUCKET)
		local by = math.floor(rotatedCenter.Y / BUCKET)
		local bz = math.floor(rotatedCenter.Z / BUCKET)
		for dx = -1, 1 do
			for dy = -1, 1 do
				for dz = -1, 1 do
					local list = buckets[bucketKey(bx + dx, by + dy, bz + dz)]
					if list == nil or match ~= nil then
						continue
					end
					for _, candidateIndex in list do
						local candidate = items[candidateIndex]
						if
							candidate.Kind == item.Kind
							and (candidate.Center - rotatedCenter).Magnitude <= tolerance * 4
							and MapGeometry.sameVertices(rotated, candidate.Vertices, tolerance)
						then
							match = candidate
							break
						end
					end
				end
			end
		end
		if match == nil then
			report(
				ctx,
				"Symmetry.MissingCounterpart",
				severity,
				string.format(
					"%s has no 180-degree counterpart (expected an identical piece at %.1f, %.1f, %.1f)",
					label,
					rotatedCenter.X,
					rotatedCenter.Y,
					rotatedCenter.Z
				),
				item.Instance
			)
			continue
		end
		local counterpart = match :: Item
		if reportedPairs[item.Instance] then
			continue
		end
		if compareTeams and counterpart.TeamId ~= swapTeam(item.TeamId, ctx.Options.TeamCount) then
			reportedPairs[counterpart.Instance] = true
			report(
				ctx,
				"Symmetry.TeamMismatch",
				severity,
				string.format(
					"%s (TeamId %d) and its counterpart %s (TeamId %d) must belong to opposite teams",
					label,
					item.TeamId,
					counterpart.Instance.Name,
					counterpart.TeamId
				),
				item.Instance
			)
		end
		local a, b = item.Part, counterpart.Part
		if comparePaint and a and b then
			if a.Solid ~= b.Solid then
				reportedPairs[counterpart.Instance] = true
				report(ctx, "Symmetry.CollisionMismatch", severity, "CanCollide differs from its counterpart " .. b.Path, a.Part)
			elseif not sameSignature(paintSignature(a), paintSignature(b)) then
				reportedPairs[counterpart.Instance] = true
				report(
					ctx,
					"Symmetry.PaintMismatch",
					severity,
					"registered paint faces differ from its counterpart " .. b.Path .. " (check PaintFaces / tags / attributes)",
					a.Part
				)
			end
		end
	end
end

local function partItem(entry: PartInfo): Item
	return {
		Instance = entry.Part,
		Kind = entry.Shape.Kind,
		Vertices = entry.Shape.Vertices,
		Center = entry.Shape.Center,
		TeamId = MapQuery.getTeamId(entry.Part),
		Part = entry,
	}
end

local function markerItems(ctx: Context, markers: { Instance }): { Item }
	local items: { Item } = {}
	for _, marker in markers do
		if marker:IsA("BasePart") then
			local entry = ctx.ByPart[marker]
			if entry then
				table.insert(items, partItem(entry))
			end
		else
			local position = MapQuery.getMarkerPosition(marker)
			if position then
				table.insert(items, {
					Instance = marker,
					Kind = "Point",
					Vertices = { position },
					Center = position,
					TeamId = MapQuery.getTeamId(marker),
					Part = nil,
				})
			end
		end
	end
	return items
end

function SymmetryRules.run(ctx: Context)
	local geometry: { Item } = {}
	for _, entry in ctx.Geometry do
		table.insert(geometry, partItem(entry))
	end
	checkGroup(ctx, geometry, "geometry piece", "Error", false, true)

	local spawns: { Item } = {}
	for _, entry in ctx.SpawnPads do
		table.insert(spawns, partItem(entry))
	end
	checkGroup(ctx, spawns, "spawn pad", "Error", true, false)

	checkGroup(ctx, markerItems(ctx, MapQuery.getObjectiveMarkers(ctx.Map)), "objective marker", "Error", true, false)
	checkGroup(ctx, markerItems(ctx, MapQuery.getBotNodes(ctx.Map)), "bot node", "Warning", true, false)

	local decor: { Item } = {}
	for _, entry in ctx.Parts do
		if entry.Role == "Decor" then
			table.insert(decor, partItem(entry))
		end
	end
	checkGroup(ctx, decor, "decor part", "Warning", false, false)
end

return SymmetryRules
