-- TestingMap round 4 ROLLBACK (session "testingmap", 2026-11-13). Paste into execute_luau, Edit mode, under .studio_lock.
-- All or none: every part this round changed must still hold the value the round left (the AFTER values below), and
-- the spec its after-checksum; otherwise nothing changes and the refusal lists why. Restores CFrame, Size and tags,
-- moves the 6 copies back from ServerStorage.AuditRollback.TestingMap into TestingMap.Geometry, and puts the spec's
-- known-debt ratchet back. (Attributes were never changed: PaintFaces is the same before and after.)
local SS = game:GetService("ServerStorage")
local geo = SS.Maps.TestingMap.Geometry
local park = SS:FindFirstChild("AuditRollback") and SS.AuditRollback:FindFirstChild("TestingMap")
local EPS = 1e-4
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

-- The spec: put the TestingMap known-debt ratchet back (one exact-string swap, checksums both ways).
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
local spec = SS.Tests.Maps:FindFirstChild("TidewaterPlaza.spec")
local specSrc = spec and spec.Source or ""
if spec == nil then
	table.insert(problems, "spec missing")
elseif cks(specSrc) ~= SPEC_AFTER then
	table.insert(problems, "spec checksum " .. cks(specSrc) .. " is not this round's " .. SPEC_AFTER)
end
local specNew
if #problems == 0 then
	local i, j = string.find(specSrc, SPEC_NEW, 1, true)
	if i == nil or string.find(specSrc, SPEC_NEW, j + 1, true) ~= nil then
		table.insert(problems, "spec hunk not found exactly once")
	else
		specNew = string.sub(specSrc, 1, i - 1) .. SPEC_OLD .. string.sub(specSrc, j + 1)
		if cks(specNew) ~= SPEC_BEFORE then
			table.insert(problems, "rebuilt spec checksum " .. cks(specNew) .. " is not " .. SPEC_BEFORE)
		end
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

game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return specNew
end)
assert(cks(spec.Source) == SPEC_BEFORE, "spec write did not land")
return "ROLLED BACK: " .. #ENTRIES .. " parts restored, the 6 copies back at children 79 95 96 118 129 329" .. (if SPEC_BEFORE then ", spec at " .. SPEC_BEFORE else "")
