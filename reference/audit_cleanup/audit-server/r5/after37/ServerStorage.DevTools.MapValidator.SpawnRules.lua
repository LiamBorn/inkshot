--!strict
--[[
	MapValidator/SpawnRules — SpawnPoint pads: one per team with a valid TeamId, resting on a deck
	top (INKWAVE check-maps rule 6), level, clear above (respawn drop), outside kill volumes, inside
	bounds, facing the arena, and far enough apart that the spawn barriers (PlayerConfig
	.SpawnBarrierRadius) never overlap.
	Rule ids: Spawns.*.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Context = require(script.Parent.Context)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context
type PartInfo = Context.PartInfo

local TAGS = Keys.Tags
local MARKER = Keys.MarkerAttributes
local LIMITS = MapConventions.Limits
local report = Context.report

local SpawnRules = {}

-- Height of the walkable top of any other solid right under (x, z) near `y`, or nil.
local function supportAt(ctx: Context, pad: BasePart, x: number, y: number, z: number): number?
	local tolerance = LIMITS.SupportTolerance
	local best: number? = nil
	for _, entry in ctx.Solids do
		if entry.Part == pad then
			continue
		end
		local top, normal = MapGeometry.topAt(entry.Shape, x, z, y + tolerance)
		if top and normal and normal.Y >= PlayerConfig.Body.WalkableNormalY and math.abs(top - y) <= tolerance then
			best = top
		end
	end
	return best
end

local function checkPad(ctx: Context, entry: PartInfo)
	local pad = entry.Part
	local cf, size = pad.CFrame, pad.Size
	if pad:HasTag(TAGS.PaintSurface) then
		report(ctx, "Spawns.Paintable", "Warning", "spawn pads should not be PaintSurface (tag them NoPaint)", pad)
	end
	if not entry.Solid then
		report(ctx, "Spawns.NotSolid", "Warning", "spawn pad is CanCollide = false (players stand on the pad)", pad)
	end
	if cf.UpVector.Y < 0.9999 then
		report(ctx, "Spawns.Tilted", "Error", "spawn pad must be level (UpVector = world up)", pad)
		return
	end
	if size.Y < MapConventions.SpawnPad.MinThickness then
		report(
			ctx,
			"Spawns.ThinPad",
			"Warning",
			string.format("pad is %.2f studs thick; >= %.2f buries the deck cells under it", size.Y, MapConventions.SpawnPad.MinThickness),
			pad
		)
	end

	-- Rests on a deck top (INKWAVE rule 6), ideally over its whole footprint.
	local bottom = pad.Position - cf.UpVector * (size.Y / 2)
	if supportAt(ctx, pad, bottom.X, bottom.Y, bottom.Z) == nil then
		report(ctx, "Spawns.NotOnDeck", "Error", "spawn pad does not rest on the top of a walkable piece", pad)
	else
		local unsupported = 0
		for _, sx in { -0.45, 0.45 } do
			for _, sz in { -0.45, 0.45 } do
				local corner = cf:PointToWorldSpace(Vector3.new(sx * size.X, -size.Y / 2, sz * size.Z))
				if supportAt(ctx, pad, corner.X, corner.Y, corner.Z) == nil then
					unsupported += 1
				end
			end
		end
		if unsupported > 0 then
			report(
				ctx,
				"Spawns.PartiallySupported",
				"Warning",
				string.format("%d pad corner(s) overhang the deck", unsupported),
				pad
			)
		end
	end

	-- Clear above the pad: the ring of respawn slots up to kid height, then the drop column.
	local top = MapQuery.getPadTop(pad)
	local ringRadius = PlayerConfig.Respawn.RingRadius
	local kidHeight = PlayerConfig.Body.KidHeight
	local blocked, dropBlocked = false, false
	for _, offset in
		{ Vector3.zero, Vector3.new(ringRadius, 0, 0), Vector3.new(-ringRadius, 0, 0), Vector3.new(0, 0, ringRadius), Vector3.new(0, 0, -ringRadius) }
	do
		for height = 0.5, kidHeight, 0.5 do
			if Context.solidAt(ctx, top + offset + Vector3.new(0, height, 0), pad) then
				blocked = true
			end
		end
		for height = kidHeight, kidHeight + PlayerConfig.Respawn.DropHeight, 1 do
			if Context.solidAt(ctx, top + offset + Vector3.new(0, height, 0), pad) then
				dropBlocked = true
			end
		end
	end
	if blocked then
		report(ctx, "Spawns.Blocked", "Error", "geometry intrudes into the space where players spawn", pad)
	elseif dropBlocked then
		report(ctx, "Spawns.DropBlocked", "Warning", "geometry above the pad blocks the respawn drop", pad)
	end

	local volumes: { BasePart } = {}
	for _, volume in ctx.KillVolumes do
		table.insert(volumes, volume.Part)
	end
	if MapQuery.isInKillVolume(volumes, top + Vector3.new(0, kidHeight / 2, 0)) then
		report(ctx, "Spawns.InKillVolume", "Error", "the spawn pad is inside a KillVolume", pad)
	end

	local bounds = ctx.Bounds
	if bounds and (top.X < bounds.MinX or top.X > bounds.MaxX or top.Z < bounds.MinZ or top.Z > bounds.MaxZ or top.Y < bounds.MinY or top.Y > bounds.MaxY) then
		report(ctx, "Spawns.OutsideBounds", "Error", "the spawn pad is outside MapBounds", pad)
	end

	-- Fresh spawns face the arena (the pad's LookVector points toward the map centre).
	local toCenter = Vector3.new(ctx.Center.X - top.X, 0, ctx.Center.Z - top.Z)
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if toCenter.Magnitude > 1 and look.Magnitude > 1e-3 then
		local facing = look.Unit:Dot(toCenter.Unit)
		if facing < LIMITS.SpawnFacingMinDot then
			report(
				ctx,
				"Spawns.Facing",
				"Warning",
				string.format("pad LookVector points %.0f degrees away from the map centre (spawns should face the arena)", math.deg(math.acos(math.clamp(facing, -1, 1)))),
				pad
			)
		end
	end
end

function SpawnRules.run(ctx: Context)
	-- SpawnPoint tags on non-parts are unusable.
	for _, tagged in MapQuery.getTagged(ctx.Map, TAGS.SpawnPoint) do
		if not tagged:IsA("BasePart") then
			report(ctx, "Spawns.NotAPart", "Error", "SpawnPoint must be a BasePart (the pad players stand on)", tagged)
		end
	end

	local teamCount = ctx.Options.TeamCount
	local byTeam: { [number]: { PartInfo } } = {}
	for _, entry in ctx.SpawnPads do
		local value = entry.Part:GetAttribute(MARKER.TeamId)
		if type(value) ~= "number" or value ~= math.floor(value) or value < 0 or value > teamCount then
			report(
				ctx,
				"Spawns.InvalidTeamId",
				"Error",
				string.format("TeamId must be an integer 0..%d (got %s)", teamCount, tostring(value)),
				entry.Part
			)
			continue
		end
		local list = byTeam[value] or {}
		table.insert(list, entry)
		byTeam[value] = list
		checkPad(ctx, entry)
	end
	ctx.Stats.SpawnPads = #ctx.SpawnPads

	if teamCount == 0 then
		if #ctx.SpawnPads == 0 then
			report(ctx, "Spawns.MissingTeam", "Error", "no SpawnPoint pads")
		end
		return
	end
	for teamId = 1, teamCount do
		local list = byTeam[teamId]
		if list == nil then
			report(ctx, "Spawns.MissingTeam", "Error", string.format("no SpawnPoint pad with TeamId %d", teamId))
		elseif #list > 1 then
			report(
				ctx,
				"Spawns.MultiplePerTeam",
				"Warning",
				string.format("%d pads for team %d (SpawnService uses one pad per team)", #list, teamId),
				list[2].Part
			)
		end
	end

	-- Spawn barriers must not overlap (each team's pad sits outside the other's barrier).
	local radius = PlayerConfig.SpawnBarrierRadius
	for a = 1, teamCount do
		for b = a + 1, teamCount do
			local listA, listB = byTeam[a], byTeam[b]
			if listA and listB then
				local pa, pb = listA[1].Part.Position, listB[1].Part.Position
				local distance = Vector3.new(pa.X - pb.X, 0, pa.Z - pb.Z).Magnitude
				if distance < 2 * radius then
					report(
						ctx,
						"Spawns.BarrierOverlap",
						"Error",
						string.format("pads of teams %d and %d are %.1f studs apart (< 2 x barrier radius %.1f)", a, b, distance, radius),
						listA[1].Part
					)
				end
			end
		end
	end
end

return SpawnRules
