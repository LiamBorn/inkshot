-- TestingMap round 4 APPLY (session "testingmap", 2026-11-13). Edit mode, under .studio_lock. All or none:
--   1. every planned part must hold exactly its before.json values (CFrame, Size, tags) and the spec its before
--      checksum, with the ratchet hunk found once and the new source compiling to the expected checksum;
--   2. the 21 part changes are made, each checked against after.json; any mismatch puts every part back;
--   3. the spec's ratchet hunk is swapped (ScriptEditorService), checked by checksum.
local L = (function()
-- testingmap round 4: shared helpers pasted at the top of each execute_luau call (Edit mode).
-- Finds TestingMap's parts by geometry (every part there is named "Part"), and the four kinds of change:
--   bury     an exact / contained duplicate: every face 0.4 studs inside its twin, tag PaintSurface -> NoPaint
--   narrowZ  a corner pillar: 0.025 studs off each world-Z face (centre kept), so it no longer shares the
--            platform's Z planes
--   trim     the lower step block: its hidden end (under the upper block) is cut off so the two abut
--   cylinder the cylinder pillar: tag PaintSurface -> NoPaint (the runtime already skips it)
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

end)()
local ENTRIES = {
	{ Id = "D1", Kind = "moveout", Class = "Part", Parked = true,
		Before = { CF = { -592.7822265625, 132.89918518066406, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 26.92437171936035 }, Tags = { "PaintSurface" } },
		After = { CF = { -592.7822265625, 132.89918518066406, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 26.92437171936035 }, Tags = { "PaintSurface" } } },
	{ Id = "D2", Kind = "moveout", Class = "Part", Parked = true,
		Before = { CF = { -583.8074340820312, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -583.8074340820312, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } } },
	{ Id = "D3", Kind = "moveout", Class = "Part", Parked = true,
		Before = { CF = { -601.7570190429688, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -601.7570190429688, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } } },
	{ Id = "D4", Kind = "moveout", Class = "Part", Parked = true,
		Before = { CF = { -568.8494262695312, 141.8739776611328, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 44.87395477294922, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -568.8494262695312, 141.8739776611328, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 44.87395477294922, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "D5", Kind = "moveout", Class = "Part", Parked = true,
		Before = { CF = { -586.7990112304688, 165.80674743652344, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 38.8907585144043 }, Tags = { "PaintSurface" } },
		After = { CF = { -586.7990112304688, 165.80674743652344, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 38.8907585144043 }, Tags = { "PaintSurface" } } },
	{ Id = "D6", Kind = "moveout", Class = "Part", Parked = true,
		Before = { CF = { -473.11834716796875, 149.3529815673828, -179.23550415039062, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 59.831939697265625, 266.25213623046875 }, Tags = { "PaintSurface" } },
		After = { CF = { -473.11834716796875, 149.3529815673828, -179.23550415039062, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 59.831939697265625, 266.25213623046875 }, Tags = { "PaintSurface" } } },
	{ Id = "B1", Kind = "bury", Class = "Part", Parked = false,
		Before = { CF = { -434.22760009765625, 146.3613739013672, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 11.966387748718262, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -434.22760009765625, 146.3613739013672, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 11.166387557983398, 2.1915969848632812 }, Tags = { "NoPaint" } } },
	{ Id = "B2", Kind = "bury", Class = "Part", Parked = false,
		Before = { CF = { -512.0090942382812, 146.3613739013672, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 11.966387748718262, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -512.0090942382812, 146.3613739013672, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 11.166387557983398, 2.1915969848632812 }, Tags = { "NoPaint" } } },
	{ Id = "B3", Kind = "bury", Class = "Part", Parked = false,
		Before = { CF = { -559.8746337890625, 135.8907928466797, -108.93294525146484, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 59.831939697265625, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -559.8746337890625, 135.8907928466797, -108.93294525146484, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 59.03194046020508, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B4", Kind = "bury", Class = "Part", Parked = false,
		Before = { CF = { -559.8746337890625, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -559.8746337890625, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B5", Kind = "bury", Class = "Part", Parked = false,
		Before = { CF = { -386.3620300292969, 135.8907928466797, 226.12591552734375, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 59.831939697265625, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -386.3620300292969, 135.8907928466797, 226.12591552734375, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 59.03194046020508, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B6", Kind = "bury", Class = "Part", Parked = false,
		Before = { CF = { -386.3620300292969, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -386.3620300292969, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "P1", Kind = "narrowFace", Class = "Part", Parked = false,
		Before = { CF = { -580.8158569335938, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -580.8158569335938, 135.8907928466797, -77.5336685180664, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P2", Kind = "narrowFace", Class = "Part", Parked = false,
		Before = { CF = { -365.4208679199219, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -365.4208679199219, 135.8907928466797, -77.5336685180664, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P3", Kind = "narrowFace", Class = "Part", Parked = false,
		Before = { CF = { -365.4208679199219, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -365.4208679199219, 135.8907928466797, 194.7266387939453, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P4", Kind = "narrowFace", Class = "Part", Parked = false,
		Before = { CF = { -580.8158569335938, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -580.8158569335938, 135.8907928466797, 194.7266387939453, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "S1", Kind = "trim", Class = "Part", Parked = false,
		Before = { CF = { -580.8165283203125, 138.88238525390625, 97.4838638305664, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -577.8245849609375, 138.88238525390625, 97.4838638305664, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 2.990854501724243 }, Tags = { "PaintSurface" } } },
	{ Id = "S2", Kind = "trim", Class = "Part", Parked = false,
		Before = { CF = { -595.7738037109375, 138.88238525390625, 19.705730438232422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 20.941179275512695 }, Tags = { "PaintSurface" } },
		After = { CF = { -592.7822265625, 138.88238525390625, 19.705730438232422, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 14.957996368408203 }, Tags = { "PaintSurface" } } },
	{ Id = "S3", Kind = "trim", Class = "Part", Parked = false,
		Before = { CF = { -350.462890625, 138.88238525390625, 97.48725128173828, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 20.941179275512695 }, Tags = { "PaintSurface" } },
		After = { CF = { -353.4544677734375, 138.88238525390625, 97.48725128173828, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 14.957996368408203 }, Tags = { "PaintSurface" } } },
	{ Id = "S4", Kind = "trim", Class = "Part", Parked = false,
		Before = { CF = { -365.427734375, 138.88238525390625, 19.705703735351562, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -368.4197082519531, 138.88238525390625, 19.705703735351562, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 2.990854501724243 }, Tags = { "PaintSurface" } } },
	{ Id = "C1", Kind = "cylinder", Class = "Part", Parked = false,
		Before = { CF = { -473.11834716796875, 156.83197021484375, 58.59648895263672, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0 }, Size = { 74.78992462158203, 56.8403434753418, 56.8403434753418 }, Tags = { "PaintSurface" } },
		After = { CF = { -473.11834716796875, 156.83197021484375, 58.59648895263672, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0 }, Size = { 74.78992462158203, 56.8403434753418, 56.8403434753418 }, Tags = { "NoPaint" } } },
}
local SS = game:GetService("ServerStorage")
local map = SS.Maps.TestingMap
local geo = map.Geometry
local EPS = 1e-4
local SPEC_BEFORE, SPEC_AFTER = 4270595210, 1608043993
local SPEC_OLD = [==[					if not report.Ok then
						-- (2026-11-13, audit clean-up) TestingMap's known content debt, listed for the map's owner: its cylinder
						-- pillar carries PaintSurface (the runtime already skips it) and 22 overlapping / coincident part faces.
						-- Those three rules up to that count pass; any other error, or more of them, still fails.
						local known = ({ TestingMap = { Max = 23, Rules = { ["Paint.UnsupportedShape"] = true, ["Geometry.ZFighting"] = true, ["Geometry.SharedSidePlane"] = true } } } :: any)[mapId]
						local onlyKnown = known ~= nil and #report.Errors <= known.Max
						if onlyKnown then
							for _, problem in report.Errors do
								if not known.Rules[problem.Rule] then
									onlyKnown = false
								end
							end
						end
						if not onlyKnown then
							t.fail(MapValidator.Format(report, 30))
						end
					end
]==]
local SPEC_NEW = [==[					if not report.Ok then
						t.fail(MapValidator.Format(report, 30))
					end
]==]

local function sameCF(cf: CFrame, t): boolean
	local c = { cf:GetComponents() }
	for i = 1, 12 do
		if math.abs(c[i] - t[i]) > EPS then
			return false
		end
	end
	return true
end
local function sameV(v: Vector3, t): boolean
	return math.abs(v.X - t[1]) <= EPS and math.abs(v.Y - t[2]) <= EPS and math.abs(v.Z - t[3]) <= EPS
end
local function sameTags(p: Instance, list): boolean
	local have = p:GetTags()
	if #have ~= #list then
		return false
	end
	for _, tag in list do
		if not p:HasTag(tag) then
			return false
		end
	end
	return true
end
local function cks(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

-- 1. preconditions
local problems = {}
assert(#ENTRIES == #L.PLAN, "plan / entries length")
local targets = {}
for i, step in L.PLAN do
	local e = ENTRIES[i]
	assert(e.Id == step.Id, "plan order " .. step.Id .. " vs " .. e.Id)
	local ok, err = pcall(function()
		local part, upper
		if step.Kind == "cylinder" then
			local found = {}
			for _, child in geo:GetChildren() do
				if child:IsA("Part") and child.Shape == Enum.PartType.Cylinder and child:HasTag(L.TAG_PAINT) then
					table.insert(found, child)
				end
			end
			assert(#found == 1, "cylinder count " .. #found)
			part = found[1]
		elseif step.Kind == "trim" then
			part = L.pick(geo, step.Pos, step.Size, 1)
			upper = L.pick(geo, step.UpperPos, step.UpperSize, 1)
		else
			part = L.pick(geo, step.Pos, step.Size, step.Count or 1)
		end
		assert(part.ClassName == e.Class, "class")
		assert(sameCF(part.CFrame, e.Before.CF) and sameV(part.Size, e.Before.Size) and sameTags(part, e.Before.Tags), "not at its before values")
		targets[i] = { Part = part, Upper = upper }
	end)
	if not ok then
		table.insert(problems, step.Id .. ": " .. tostring(err))
	end
end
local spec = SS.Tests.Maps:FindFirstChild("TidewaterPlaza.spec")
local specNew
if spec == nil then
	table.insert(problems, "spec missing")
else
	local src = spec.Source
	if cks(src) ~= SPEC_BEFORE then
		table.insert(problems, "spec checksum " .. cks(src) .. " is not " .. SPEC_BEFORE)
	else
		local i, j = string.find(src, SPEC_OLD, 1, true)
		if i == nil or string.find(src, SPEC_OLD, j + 1, true) ~= nil then
			table.insert(problems, "spec ratchet hunk not found exactly once")
		else
			specNew = string.sub(src, 1, i - 1) .. SPEC_NEW .. string.sub(src, j + 1)
			if cks(specNew) ~= SPEC_AFTER then
				table.insert(problems, "new spec checksum " .. cks(specNew))
			elseif loadstring(specNew) == nil then
				table.insert(problems, "new spec does not compile")
			end
		end
	end
end
if #problems > 0 then
	return "APPLY REFUSED, nothing changed:\n" .. table.concat(problems, "\n")
end

-- 2. the part changes
local root = SS:FindFirstChild("AuditRollback")
if root == nil then
	root = Instance.new("Folder")
	root.Name = "AuditRollback"
	root.Parent = SS
end
local park = root:FindFirstChild("TestingMap")
if park == nil then
	park = Instance.new("Folder")
	park.Name = "TestingMap"
	park.Archivable = true
	park:SetAttribute("Note", "testingmap round 4 (2026-11-13): the 6 exact duplicate parts taken out of ServerStorage.Maps.TestingMap.Geometry; testingmap/rollback.lua puts them back")
	park.Parent = root
end
local done = {}
local function putBack()
	for i in done do
		local e, p = ENTRIES[i], targets[i].Part
		p.Size = Vector3.new(table.unpack(e.Before.Size))
		p.CFrame = CFrame.new(table.unpack(e.Before.CF))
		for _, tag in p:GetTags() do
			if not table.find(e.Before.Tags, tag) then
				p:RemoveTag(tag)
			end
		end
		for _, tag in e.Before.Tags do
			p:AddTag(tag)
		end
		p.Parent = geo
	end
end
local okApply, errApply = pcall(function()
	for i, step in L.PLAN do
		local t, e = targets[i], ENTRIES[i]
		local p = t.Part
		done[i] = true
		if step.Kind == "bury" then
			L.bury(p)
		elseif step.Kind == "narrowFace" then
			L.narrowFace(p, step.Sign)
		elseif step.Kind == "trim" then
			L.trim(p, t.Upper)
		elseif step.Kind == "cylinder" then
			L.swapTag(p)
		elseif step.Kind == "moveout" then
			p.Parent = park
		end
		assert(sameCF(p.CFrame, e.After.CF) and sameV(p.Size, e.After.Size) and sameTags(p, e.After.Tags), step.Id .. " is not at its after values")
		assert(p.Parent == (if e.Parked then park else geo), step.Id .. " parent")
	end
end)
if not okApply then
	putBack()
	return "APPLY FAILED and was put back: " .. tostring(errApply)
end

-- 3. the spec
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return specNew
end)
local specNow = cks(spec.Source)
return string.format("APPLIED %d parts (%d moved to %s); spec %d -> %d%s", #ENTRIES, #park:GetChildren(), park:GetFullName(), SPEC_BEFORE, specNow, if specNow == SPEC_AFTER then " OK" else " MISMATCH")
