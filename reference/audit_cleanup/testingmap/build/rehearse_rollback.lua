-- testingmap round 4: REHEARSE rollback.lua on CLONES (Edit, under .studio_lock). Never changes the place: it clones
-- TestingMap (after state) and the park folder, unparented, and runs rollback.lua's own gate + restore code on them
-- (build/rollback_clone_test.lua, the same text). Checks:
--   live:  Geometry 349 children, park 6, every changed part's live index = its recorded index minus the copies that
--          stood before it (the live order is the original order without the copies), live spec at 1608043993;
--   clone: same order as live; restore -> 355 children, all 21 parts at their before values (asserted inside), each at
--          its recorded child index, the other 334 parts untouched, the park clone empty;
--   gate:  a second run on the restored clone refuses; a run on a fresh clone with ONE part nudged refuses and changes
--          nothing (all or none);
--   spec:  the reverse hunk on a COPY of the live spec source rebuilds 4270595210 (nothing is written).
local ENTRIES = {
	{ Id = "D1", Kind = "moveout", Class = "Part", Parked = true, Index = 129,
		Before = { CF = { -592.7822265625, 132.89918518066406, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 26.92437171936035 }, Tags = { "PaintSurface" } },
		After = { CF = { -592.7822265625, 132.89918518066406, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 26.92437171936035 }, Tags = { "PaintSurface" } } },
	{ Id = "D2", Kind = "moveout", Class = "Part", Parked = true, Index = 118,
		Before = { CF = { -583.8074340820312, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -583.8074340820312, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } } },
	{ Id = "D3", Kind = "moveout", Class = "Part", Parked = true, Index = 79,
		Before = { CF = { -601.7570190429688, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -601.7570190429688, 126.91600036621094, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } } },
	{ Id = "D4", Kind = "moveout", Class = "Part", Parked = true, Index = 95,
		Before = { CF = { -568.8494262695312, 141.8739776611328, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 44.87395477294922, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -568.8494262695312, 141.8739776611328, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 44.87395477294922, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "D5", Kind = "moveout", Class = "Part", Parked = true, Index = 96,
		Before = { CF = { -586.7990112304688, 165.80674743652344, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 38.8907585144043 }, Tags = { "PaintSurface" } },
		After = { CF = { -586.7990112304688, 165.80674743652344, 30.176315307617188, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 38.8907585144043 }, Tags = { "PaintSurface" } } },
	{ Id = "D6", Kind = "moveout", Class = "Part", Parked = true, Index = 329,
		Before = { CF = { -473.11834716796875, 149.3529815673828, -179.23550415039062, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 59.831939697265625, 266.25213623046875 }, Tags = { "PaintSurface" } },
		After = { CF = { -473.11834716796875, 149.3529815673828, -179.23550415039062, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 59.831939697265625, 266.25213623046875 }, Tags = { "PaintSurface" } } },
	{ Id = "B1", Kind = "bury", Class = "Part", Parked = false, Index = 180,
		Before = { CF = { -434.22760009765625, 146.3613739013672, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 11.966387748718262, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -434.22760009765625, 146.3613739013672, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 11.166387557983398, 2.1915969848632812 }, Tags = { "NoPaint" } } },
	{ Id = "B2", Kind = "bury", Class = "Part", Parked = false, Index = 69,
		Before = { CF = { -512.0090942382812, 146.3613739013672, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 11.966387748718262, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -512.0090942382812, 146.3613739013672, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 11.166387557983398, 2.1915969848632812 }, Tags = { "NoPaint" } } },
	{ Id = "B3", Kind = "bury", Class = "Part", Parked = false, Index = 214,
		Before = { CF = { -559.8746337890625, 135.8907928466797, -108.93294525146484, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 59.831939697265625, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -559.8746337890625, 135.8907928466797, -108.93294525146484, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 59.03194046020508, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B4", Kind = "bury", Class = "Part", Parked = false, Index = 205,
		Before = { CF = { -559.8746337890625, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -559.8746337890625, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B5", Kind = "bury", Class = "Part", Parked = false, Index = 241,
		Before = { CF = { -386.3620300292969, 135.8907928466797, 226.12591552734375, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 59.831939697265625, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -386.3620300292969, 135.8907928466797, 226.12591552734375, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 59.03194046020508, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "B6", Kind = "bury", Class = "Part", Parked = false, Index = 229,
		Before = { CF = { -386.3620300292969, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 2.9915969371795654, 92.739501953125 }, Tags = { "PaintSurface" } },
		After = { CF = { -386.3620300292969, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.1915969848632812, 2.1915969848632812, 91.93949890136719 }, Tags = { "NoPaint" } } },
	{ Id = "P1", Kind = "narrowFace", Class = "Part", Parked = false, Index = 217,
		Before = { CF = { -580.8158569335938, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -580.8158569335938, 135.8907928466797, -77.5336685180664, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P2", Kind = "narrowFace", Class = "Part", Parked = false, Index = 332,
		Before = { CF = { -365.4208679199219, 135.8907928466797, -77.52117156982422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -365.4208679199219, 135.8907928466797, -77.5336685180664, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P3", Kind = "narrowFace", Class = "Part", Parked = false, Index = 285,
		Before = { CF = { -365.4208679199219, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -365.4208679199219, 135.8907928466797, 194.7266387939453, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "P4", Kind = "narrowFace", Class = "Part", Parked = false, Index = 24,
		Before = { CF = { -580.8158569335938, 135.8907928466797, 194.71414184570312, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.9915969371795654, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } },
		After = { CF = { -580.8158569335938, 135.8907928466797, 194.7266387939453, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 2.966596841812134, 32.90756607055664, 2.9915969371795654 }, Tags = { "PaintSurface" } } },
	{ Id = "S1", Kind = "trim", Class = "Part", Parked = false, Index = 90,
		Before = { CF = { -580.8165283203125, 138.88238525390625, 97.4838638305664, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -577.8245849609375, 138.88238525390625, 97.4838638305664, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 2.990854501724243 }, Tags = { "PaintSurface" } } },
	{ Id = "S2", Kind = "trim", Class = "Part", Parked = false, Index = 87,
		Before = { CF = { -595.7738037109375, 138.88238525390625, 19.705730438232422, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 20.941179275512695 }, Tags = { "PaintSurface" } },
		After = { CF = { -592.7822265625, 138.88238525390625, 19.705730438232422, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 14.957996368408203 }, Tags = { "PaintSurface" } } },
	{ Id = "S3", Kind = "trim", Class = "Part", Parked = false, Index = 312,
		Before = { CF = { -350.462890625, 138.88238525390625, 97.48725128173828, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 20.941179275512695 }, Tags = { "PaintSurface" } },
		After = { CF = { -353.4544677734375, 138.88238525390625, 97.48725128173828, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 14.957996368408203 }, Tags = { "PaintSurface" } } },
	{ Id = "S4", Kind = "trim", Class = "Part", Parked = false, Index = 306,
		Before = { CF = { -365.427734375, 138.88238525390625, 19.705703735351562, 0.0, 0.0, 1.0, 0.0, 1.0, -0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 8.974790573120117 }, Tags = { "PaintSurface" } },
		After = { CF = { -368.4197082519531, 138.88238525390625, 19.705703735351562, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0 }, Size = { 5.983193874359131, 8.974790573120117, 2.990854501724243 }, Tags = { "PaintSurface" } } },
	{ Id = "C1", Kind = "cylinder", Class = "Part", Parked = false, Index = 1,
		Before = { CF = { -473.11834716796875, 156.83197021484375, 58.59648895263672, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0 }, Size = { 74.78992462158203, 56.8403434753418, 56.8403434753418 }, Tags = { "PaintSurface" } },
		After = { CF = { -473.11834716796875, 156.83197021484375, 58.59648895263672, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0 }, Size = { 74.78992462158203, 56.8403434753418, 56.8403434753418 }, Tags = { "NoPaint" } } },
}
-- testingmap: rollback.lua's restore (same ENTRIES and code) against a CHANGED CLONE; the driver defines `geo` (the
-- clone's Geometry) and `park` (its park folder) above this block. The place is never touched.
local function restoreClone(geo: Instance, park: Instance)
local EPS = 1e-4
-- (ENTRIES: the identical top-level table above)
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
local problems = {}
local found = {}
-- the copies go back to their original child positions, which assumes Geometry still holds the 349 children
-- this round left (every non-copy part keeps its relative order)
if #geo:GetChildren() ~= 349 then
	table.insert(problems, "Geometry has " .. #geo:GetChildren() .. " children, not the 349 this round left")
end
for _, e in ENTRIES do
	local where = if e.Parked then park else geo
	local matches = {}
	if where then
		for _, child in where:GetChildren() do
			if child.ClassName == e.Class and sameCF(child.CFrame, e.After.CF) and sameV(child.Size, e.After.Size) and sameTags(child, e.After.Tags) then
				table.insert(matches, child)
			end
		end
	end
	-- a moved-out copy has an identical twin left in Geometry; it is looked for in the park folder only
	if #matches ~= 1 then
		table.insert(problems, e.Id .. ": " .. #matches .. " parts hold the after values")
	else
		found[e.Id] = matches[1]
	end
end
if #problems > 0 then
	return "ROLLBACK REFUSED, nothing changed:\n" .. table.concat(problems, "\n")
end
for _, e in ENTRIES do
	local p = found[e.Id] :: BasePart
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
	if e.Parked then
		p.Parent = geo
	end
	assert(sameCF(p.CFrame, e.Before.CF) and sameV(p.Size, e.Before.Size) and sameTags(p, e.Before.Tags), e.Id .. " did not restore")
end
-- the 6 copies back at their original child positions in Geometry (children 79, 95, 96, 118, 129, 329 of 355). A place
-- reload reorders children (the 15 other changed parts were found back at their ORIGINAL positions after the reloads,
-- 22:17Z), so each copy takes its position and the part that sits there now goes to the end: every part that is at its
-- original position now stays there. Re-append everything from the first of those positions on, in that order.
local slots, parked = {}, {}
for _, e in ENTRIES do
	if e.Parked then
		table.insert(slots, { e.Index, found[e.Id] })
		parked[found[e.Id]] = true
	end
end
table.sort(slots, function(x, y)
	return x[1] < y[1]
end)
local order = {}
for _, c in geo:GetChildren() do
	if not parked[c] then
		table.insert(order, c)
	end
end
local displaced = {}
for _, s in slots do
	table.insert(displaced, order[s[1]])
	order[s[1]] = s[2]
end
for _, d in displaced do
	table.insert(order, d)
end
local holdOrder = Instance.new("Folder")
for k = slots[1][1], #order do
	order[k].Parent = holdOrder
end
for k = slots[1][1], #order do
	order[k].Parent = geo
end
holdOrder:Destroy()
local now = geo:GetChildren()
assert(#now == 355, "Geometry has " .. #now .. " children after the rollback, not 355")
for _, s in slots do
	assert(now[s[1]] == s[2], "a copy is not back at child " .. s[1])
end
return #ENTRIES, found
end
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
local SS = game:GetService("ServerStorage")
local liveMap = SS.Maps.TestingMap
local livePark = SS.AuditRollback.TestingMap
local lines = {}
local bad = 0
local function note(okay: boolean, text: string)
	if not okay then
		bad += 1
	end
	table.insert(lines, (if okay then "ok   " else "FAIL ") .. text)
end
local function key(p: Instance): string
	if not p:IsA("BasePart") then
		return p.ClassName .. "|" .. p.Name
	end
	local c = { (p :: BasePart).CFrame:GetComponents() }
	for i, x in c do
		c[i] = string.format("%.5f", x)
	end
	local t = p:GetTags()
	table.sort(t)
	local s = (p :: BasePart).Size
	return table.concat(c, ",") .. "|" .. string.format("%.5f,%.5f,%.5f", s.X, s.Y, s.Z) .. "|" .. table.concat(t, ",")
end
local function cksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function sameCF2(cf: CFrame, t): boolean
	local c = { cf:GetComponents() }
	for i = 1, 12 do
		if math.abs(c[i] - t[i]) > 1e-4 then
			return false
		end
	end
	return true
end
local function sameV2(v: Vector3, t): boolean
	return math.abs(v.X - t[1]) <= 1e-4 and math.abs(v.Y - t[2]) <= 1e-4 and math.abs(v.Z - t[3]) <= 1e-4
end

-- live (read only)
local liveGeo = liveMap.Geometry
local liveKids = liveGeo:GetChildren()
note(#liveKids == 349, "live Geometry children " .. #liveKids .. " (349)")
note(#livePark:GetChildren() == 6, "live park children " .. #livePark:GetChildren() .. " (6)")
local parkedIdx = {}
for _, e in ENTRIES do
	if e.Parked then
		table.insert(parkedIdx, e.Index)
	end
end
local orderBad = {}
for _, e in ENTRIES do
	if not e.Parked then
		local hits = {}
		for i, c in liveKids do
			if c:IsA("BasePart") and sameCF2(c.CFrame, e.After.CF) and sameV2(c.Size, e.After.Size) then
				table.insert(hits, i)
			end
		end
		local shift = 0
		for _, k in parkedIdx do
			if k < e.Index then
				shift += 1
			end
		end
		if #hits ~= 1 or hits[1] ~= e.Index - shift then
			table.insert(orderBad, string.format("%s live %s want %d", e.Id, table.concat(hits, "/"), e.Index - shift))
		end
	end
end
note(#orderBad == 0, "live order = original minus the copies" .. (if #orderBad > 0 then ": " .. table.concat(orderBad, "; ") else ""))
local spec = SS.Tests.Maps:FindFirstChild("TidewaterPlaza.spec")
local specSrc = if spec then (spec :: any).Source else ""
note(cksum(specSrc) == 1608043993, "live spec checksum " .. cksum(specSrc) .. " (1608043993)")

-- clone + restore
local mapClone = liveMap:Clone()
local parkClone = livePark:Clone()
local cloneKids = mapClone.Geometry:GetChildren()
local sameOrder = #cloneKids == #liveKids
if sameOrder then
	for i, c in cloneKids do
		if key(c) ~= key(liveKids[i]) then
			sameOrder = false
			break
		end
	end
end
note(sameOrder, "clone keeps the live child order")
local okRun, r1, found = pcall(restoreClone, mapClone.Geometry, parkClone)
if not okRun then
	note(false, "restore errored: " .. tostring(r1))
elseif type(r1) == "string" then
	note(false, "restore refused: " .. r1)
else
	local now = mapClone.Geometry:GetChildren()
	note(#now == 355, "restored clone Geometry children " .. #now .. " (355)")
	note(#parkClone:GetChildren() == 0, "park clone empty (" .. #parkClone:GetChildren() .. ")")
	local idxBad = {}
	for _, e in ENTRIES do
		local at = table.find(now, found[e.Id])
		if at ~= e.Index then
			table.insert(idxBad, e.Id .. " at " .. tostring(at) .. " want " .. e.Index)
		end
	end
	note(#idxBad == 0, "all 21 parts at their recorded child index" .. (if #idxBad > 0 then ": " .. table.concat(idxBad, "; ") else ""))
	-- the other 334 parts: same keys as the live map's untouched parts
	local touched = {}
	for _, p in found do
		touched[p] = true
	end
	local liveTouched = {}
	for _, e in ENTRIES do
		if not e.Parked then
			for _, c in liveKids do
				if c:IsA("BasePart") and sameCF2(c.CFrame, e.After.CF) and sameV2(c.Size, e.After.Size) then
					liveTouched[c] = true
				end
			end
		end
	end
	local count = {}
	local nOthers = 0
	for _, c in now do
		if not touched[c] then
			nOthers += 1
			count[key(c)] = (count[key(c)] or 0) + 1
		end
	end
	for _, c in liveKids do
		if not liveTouched[c] then
			count[key(c)] = (count[key(c)] or 0) - 1
		end
	end
	local off = 0
	for _, n in count do
		if n ~= 0 then
			off += 1
		end
	end
	note(off == 0 and nOthers == 334, "other parts untouched: " .. nOthers .. " (334), keys off " .. off)
	-- gate 1: a second run on the restored clone must refuse and change nothing
	local before2 = {}
	for i, c in now do
		before2[i] = key(c)
	end
	local ok2, r2 = pcall(restoreClone, mapClone.Geometry, parkClone)
	local changed2 = 0
	for i, c in mapClone.Geometry:GetChildren() do
		if before2[i] ~= key(c) then
			changed2 += 1
		end
	end
	note(ok2 and type(r2) == "string" and string.find(r2, "REFUSED", 1, true) ~= nil and changed2 == 0, "second run refuses, changes " .. changed2 .. (if ok2 and type(r2) == "string" then " (" .. string.gsub(string.sub(r2, 1, 90), "\n", " / ") .. "...)" else " (" .. tostring(r2) .. ")"))
end
mapClone:Destroy()
parkClone:Destroy()

-- gate 2: a fresh clone with ONE changed part (P1 nudged 0.5 up) must refuse and change nothing
local map3 = liveMap:Clone()
local park3 = livePark:Clone()
local nudged
for _, e in ENTRIES do
	if e.Id == "P1" then
		for _, c in map3.Geometry:GetChildren() do
			if c:IsA("BasePart") and sameCF2(c.CFrame, e.After.CF) and sameV2(c.Size, e.After.Size) then
				nudged = c
			end
		end
	end
end
if nudged then
	nudged.CFrame += Vector3.new(0, 0.5, 0)
	local snap = {}
	for i, c in map3.Geometry:GetChildren() do
		snap[i] = key(c)
	end
	local parkSnap = #park3:GetChildren()
	local ok3, r3 = pcall(restoreClone, map3.Geometry, park3)
	local changed3 = 0
	local kids3 = map3.Geometry:GetChildren()
	for i, c in kids3 do
		if snap[i] ~= key(c) then
			changed3 += 1
		end
	end
	note(ok3 and type(r3) == "string" and string.find(r3, "REFUSED", 1, true) ~= nil and changed3 == 0 and #kids3 == 349 and #park3:GetChildren() == parkSnap,
		"one part off -> refuses, changes " .. changed3 .. " (" .. (if ok3 and type(r3) == "string" then string.gsub(string.sub(r3, 1, 90), "\n", " / ") else tostring(r3)) .. ")")
else
	note(false, "P1 not found in the third clone")
end
map3:Destroy()
park3:Destroy()

-- the spec's reverse hunk, on a copy of the live source (nothing written)
do
	local i, j = string.find(specSrc, SPEC_NEW, 1, true)
	local once = i ~= nil and string.find(specSrc, SPEC_NEW, j + 1, true) == nil
	local rebuilt = if once then string.sub(specSrc, 1, i - 1) .. SPEC_OLD .. string.sub(specSrc, j + 1) else ""
	note(once and cksum(rebuilt) == 4270595210, "spec reverse hunk -> " .. cksum(rebuilt) .. " (4270595210), " .. #rebuilt .. " bytes (8840)")
end
return string.format("REHEARSAL %s (%d fail)\n%s", if bad == 0 then "PASSED" else "FAILED", bad, table.concat(lines, "\n"))
