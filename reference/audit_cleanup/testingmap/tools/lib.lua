-- testingmap round 4: shared helpers pasted at the top of each execute_luau call (Edit mode).
-- Finds TestingMap's parts by geometry (every part there is named "Part"), and the five kinds of change:
--   moveout    an exact duplicate copy: moved to ServerStorage.AuditRollback.TestingMap (done by the caller)
--   bury       a part wholly inside a twin: every face 0.4 studs further in, tag PaintSurface -> NoPaint
--   narrowFace a corner pillar: the one world-Z face flush with the platform edge moves 0.025 studs in
--   trim       the lower step block: its hidden end (under the upper block) is cut off so the two abut
--   cylinder   the central cylinder: tag PaintSurface -> NoPaint (the runtime already skips it)
local SS = game:GetService("ServerStorage")
local L = {}

L.TAG_PAINT = "PaintSurface"
L.TAG_NOPAINT = "NoPaint"
L.BURY = 0.4 -- per face; >= MapConventions.Limits.TopSeparation (0.32) and < NavGrid HeightMerge (0.6)
L.NARROW = 0.025 -- per face; > the validator's coincident-plane epsilon (0.01), < SupportTolerance (0.06)

function L.near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.002)
end

function L.nearV(a: Vector3, b: Vector3, eps: number?): boolean
	return L.near(a.X, b.X, eps) and L.near(a.Y, b.Y, eps) and L.near(a.Z, b.Z, eps)
end

-- Direct children of `geo` at this position and size (3-decimal values from the analysis).
function L.find(geo: Instance, pos: Vector3, size: Vector3): { { Part: BasePart, Index: number } }
	local found = {}
	for index, child in geo:GetChildren() do
		if child:IsA("BasePart") and L.nearV(child.Position, pos) and L.nearV(child.Size, size) then
			table.insert(found, { Part = child, Index = index })
		end
	end
	return found
end

-- The one part there; for an exact duplicate pair the LATER child (the copy).
function L.pick(geo: Instance, pos: Vector3, size: Vector3, expect: number): (BasePart, number)
	local found = L.find(geo, pos, size)
	assert(#found == expect, string.format("expected %d part(s) at %s size %s, found %d", expect, tostring(pos), tostring(size), #found))
	local last = found[#found]
	return last.Part, last.Index
end

-- Index (1..3) of the local axis that points along world axis `w` ("X", "Y" or "Z").
function L.axisFor(cf: CFrame, w: string): number
	local axes = { cf.XVector, cf.YVector, cf.ZVector }
	for k, v in axes do
		local c = if w == "X" then v.X elseif w == "Y" then v.Y else v.Z
		if math.abs(c) > 0.9999 then
			return k
		end
	end
	error("no local axis along world " .. w)
end

function L.sizeOn(size: Vector3, k: number): number
	return if k == 1 then size.X elseif k == 2 then size.Y else size.Z
end

function L.withSize(size: Vector3, k: number, value: number): Vector3
	return Vector3.new(if k == 1 then value else size.X, if k == 2 then value else size.Y, if k == 3 then value else size.Z)
end

function L.range(part: BasePart, w: string): (number, number)
	local k = L.axisFor(part.CFrame, w)
	local half = L.sizeOn(part.Size, k) / 2
	local c = if w == "X" then part.Position.X elseif w == "Y" then part.Position.Y else part.Position.Z
	return c - half, c + half
end

function L.swapTag(part: BasePart)
	assert(part:HasTag(L.TAG_PAINT), part:GetFullName() .. " has no PaintSurface tag")
	part:RemoveTag(L.TAG_PAINT)
	part:AddTag(L.TAG_NOPAINT)
end

-- (a Size write never moves the part here, but the CFrame is written back anyway so the centre is exact)
function L.bury(part: BasePart)
	local cf = part.CFrame
	local m = 2 * L.BURY
	part.Size = part.Size - Vector3.new(m, m, m)
	part.CFrame = cf
	L.swapTag(part)
end

-- Moves ONE world-Z face (sign +1: the +Z face, -1: the -Z face) NARROW studs into the part; the other faces stay.
function L.narrowFace(part: BasePart, sign: number)
	local cf = part.CFrame
	local k = L.axisFor(cf, "Z")
	part.Size = L.withSize(part.Size, k, L.sizeOn(part.Size, k) - L.NARROW)
	part.CFrame = cf + Vector3.new(0, 0, -sign * L.NARROW / 2)
end

-- Cuts `lower`'s end that `upper` covers along world X, so the two abut (same Z range, upper taller).
function L.trim(lower: BasePart, upper: BasePart)
	local lz0, lz1 = L.range(lower, "Z")
	local uz0, uz1 = L.range(upper, "Z")
	assert(L.near(lz0, uz0, 0.01) and L.near(lz1, uz1, 0.01), "trim: Z ranges differ")
	local ly0, ly1 = L.range(lower, "Y")
	local uy0, uy1 = L.range(upper, "Y")
	assert(L.near(ly0, uy0, 0.01) and uy1 > ly1 + 0.32, "trim: not a lower block under a taller one")
	local l0, l1 = L.range(lower, "X")
	local u0, u1 = L.range(upper, "X")
	local a, b
	if L.near(u0, l0, 0.01) then
		a, b = u1, l1
	elseif L.near(u1, l1, 0.01) then
		a, b = l0, u0
	else
		error("trim: the upper block does not cover an end of the lower one")
	end
	assert(b - a > 1, "trim: nothing would be left")
	local k = L.axisFor(lower.CFrame, "X")
	local cf = lower.CFrame
	local rotation = cf - cf.Position
	lower.Size = L.withSize(lower.Size, k, b - a)
	lower.CFrame = CFrame.new((a + b) / 2, cf.Position.Y, cf.Position.Z) * rotation
end

-- The planned changes (positions / sizes from the read-only analysis, 3 decimals). Issue numbers = the 22 overlaps
-- of the 12:40Z read-only scan (testingmap/CHANGES.md lists them).
L.PLAN = {
	-- exact duplicates (two identical parts, the mirror side has one): the later child (the copy) leaves the map
	{ Id = "D1", Kind = "moveout", Pos = Vector3.new(-592.782, 132.899, 30.176), Size = Vector3.new(2.992, 2.992, 26.924), Count = 2, Issue = "#1 ZFighting (exact copy)" },
	{ Id = "D2", Kind = "moveout", Pos = Vector3.new(-583.807, 126.916, 30.176), Size = Vector3.new(2.992, 8.975, 8.975), Count = 2, Issue = "#2 ZFighting (exact copy)" },
	{ Id = "D3", Kind = "moveout", Pos = Vector3.new(-601.757, 126.916, 30.176), Size = Vector3.new(2.992, 8.975, 8.975), Count = 2, Issue = "#4 ZFighting (exact copy)" },
	{ Id = "D4", Kind = "moveout", Pos = Vector3.new(-568.849, 141.874, 30.176), Size = Vector3.new(2.992, 44.874, 2.992), Count = 2, Issue = "#5 ZFighting (exact copy)" },
	{ Id = "D5", Kind = "moveout", Pos = Vector3.new(-586.799, 165.807, 30.176), Size = Vector3.new(2.992, 2.992, 38.891), Count = 2, Issue = "#6 ZFighting (exact copy)" },
	{ Id = "D6", Kind = "moveout", Pos = Vector3.new(-473.118, 149.353, -179.236), Size = Vector3.new(2.992, 59.832, 266.252), Count = 2, Issue = "#12 ZFighting (exact copy)" },
	-- blocks inside the top of a pillar (same footprint and top; a mirrored pair): shrunk 0.4 inside it, NoPaint
	{ Id = "B1", Kind = "bury", Pos = Vector3.new(-434.228, 146.361, -77.521), Size = Vector3.new(2.992, 11.966, 2.992), Count = 1, Issue = "#3 ZFighting (inside pillar)" },
	{ Id = "B2", Kind = "bury", Pos = Vector3.new(-512.009, 146.361, 194.714), Size = Vector3.new(2.992, 11.966, 2.992), Count = 1, Issue = "#8 ZFighting (inside pillar)" },
	-- the NW / SE platforms: one 62.8-stud slab plus the two pieces it was made of (59.8 slab + 3.0 strip); the
	-- pieces are shrunk 0.4 inside the slab, NoPaint (mirrored pairs)
	{ Id = "B3", Kind = "bury", Pos = Vector3.new(-559.875, 135.891, -108.933), Size = Vector3.new(59.832, 2.992, 92.740), Count = 1, Issue = "#16 ZFighting (inside NW slab)" },
	{ Id = "B4", Kind = "bury", Pos = Vector3.new(-559.875, 135.891, -77.521), Size = Vector3.new(2.992, 2.992, 92.740), Count = 1, Issue = "#18 ZFighting + #19 SharedSidePlane (NW strip)" },
	{ Id = "B5", Kind = "bury", Pos = Vector3.new(-386.362, 135.891, 226.126), Size = Vector3.new(59.832, 2.992, 92.740), Count = 1, Issue = "#21 ZFighting (inside SE slab)" },
	{ Id = "B6", Kind = "bury", Pos = Vector3.new(-386.362, 135.891, 194.714), Size = Vector3.new(2.992, 2.992, 92.740), Count = 1, Issue = "#20 ZFighting + #10 SharedSidePlane (SE strip)" },
}
-- the four corner pillars: the one Z face flush with the platform's outer edge moves 0.025 into the pillar
for _, p in {
	{ "P1", Vector3.new(-580.816, 135.891, -77.521), 1, "#17 SharedSidePlane (NW pillar, +Z face)" },
	{ "P2", Vector3.new(-365.421, 135.891, -77.521), 1, "#13 SharedSidePlane (NE pillar, +Z face)" },
	{ "P3", Vector3.new(-365.421, 135.891, 194.714), -1, "#11 SharedSidePlane (SE pillar, -Z face)" },
	{ "P4", Vector3.new(-580.816, 135.891, 194.714), -1, "#22 SharedSidePlane (SW pillar, -Z face)" },
} do
	table.insert(L.PLAN, { Id = p[1], Kind = "narrowFace", Pos = p[2], Size = Vector3.new(2.992, 32.908, 2.992), Count = 1, Sign = p[3], Issue = p[4] })
end
-- the four flag-platform steps: the lower block's end hidden under the upper block is cut off
for _, s in {
	{ "S1", Vector3.new(-580.817, 138.882, 97.484), Vector3.new(5.983, 8.975, 8.975), Vector3.new(-582.312, 140.378, 97.484), "#7 SharedSidePlane" },
	{ "S2", Vector3.new(-595.774, 138.882, 19.706), Vector3.new(5.983, 8.975, 20.941), Vector3.new(-603.253, 140.378, 19.706), "#9 SharedSidePlane" },
	{ "S3", Vector3.new(-350.463, 138.882, 97.487), Vector3.new(5.983, 8.975, 20.941), Vector3.new(-342.984, 140.378, 97.487), "#14 SharedSidePlane" },
	{ "S4", Vector3.new(-365.428, 138.882, 19.706), Vector3.new(5.983, 8.975, 8.975), Vector3.new(-363.933, 140.378, 19.706), "#15 SharedSidePlane" },
} do
	table.insert(L.PLAN, { Id = s[1], Kind = "trim", Pos = s[2], Size = s[3], UpperPos = s[4], UpperSize = Vector3.new(5.983, 11.966, 5.983), Count = 1, Issue = s[5] })
end
table.insert(L.PLAN, { Id = "C1", Kind = "cylinder", Issue = "Paint.UnsupportedShape (central cylinder)" })

L.SS = SS
return L
