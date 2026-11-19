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
--@@ENTRIES@@
--@@CLONETEST@@
--@@SPEC@@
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
