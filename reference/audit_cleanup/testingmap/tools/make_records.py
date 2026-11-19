#!/usr/bin/env python3
"""From build/records.json (the read-only dry run's live values + the computed after values) write:
  before.json   every touched part's path, child index, CFrame, Size, tags, attributes BEFORE the change
  after.json    the same parts after the change (moved-out copies: their new parent)
  rollback.lua  pasted into execute_luau (Edit): restores every part (and the spec) all-or-none, gated on after
  build/rollback_clone_test.lua  the same restore against a changed CLONE (never touches the place)
Usage: make_records.py [SPEC_BEFORE SPEC_AFTER]   (the spec checksums; the spec section is left out without them)
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PARK = "ServerStorage.AuditRollback.TestingMap"
records = json.loads((ROOT / "build" / "records.json").read_text())


def nums(values):
    return [float(v) for v in values]


def lua_num(x: float) -> str:
    text = repr(float(x))
    return text


def lua_list(values) -> str:
    return "{ " + ", ".join(lua_num(v) for v in values) + " }"


def lua_str(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


before_parts, after_parts = [], []
for r in records:
    b, a = r["Before"], r["After"]
    before_parts.append({
        "id": r["Id"], "kind": r["Kind"], "issue": r["Issue"], "path": r["Path"], "childIndex": r["ChildIndex"],
        "class": r["Class"], "cframe": nums(b["CFrame"]), "size": nums(b["Size"]), "tags": b["Tags"],
        "attributes": {k: {"type": v["T"], "value": v["V"]} for k, v in b["Attributes"].items()},
    })
    after_parts.append({
        "id": r["Id"], "kind": r["Kind"], "parent": PARK if r["Kind"] == "moveout" else "ServerStorage.Maps.TestingMap.Geometry",
        "class": r["Class"], "cframe": nums(a["CFrame"]), "size": nums(a["Size"]), "tags": a["Tags"],
    })

# keep what tools/merge_full_dump.py added (the 6 moved copies' full description) across a re-run
old_before = json.loads((ROOT / "before.json").read_text()) if (ROOT / "before.json").exists() else {}
old_full = {p["id"]: p["fullDescription"] for p in old_before.get("parts", []) if "fullDescription" in p}
for part in before_parts:
    if part["id"] in old_full:
        part["fullDescription"] = old_full[part["id"]]
before_doc = {
    "map": "ServerStorage.Maps.TestingMap",
    "captured": "2026-11-13 12:59Z, read only (testingmap dry run, studio a07c2427), before any change",
    "note": "Every part in TestingMap is named 'Part': a part is found by its parent, class, CFrame and Size. "
            "Numbers are the exact float values Studio holds (CFrame:GetComponents(), Size). "
            "childIndex = position in Geometry:GetChildren() at capture time (for the record only).",
    "parts": before_parts,
    "spec": {"path": 'ServerStorage.Tests.Maps["TidewaterPlaza.spec"]', "checksum": 4270595210,
             "copy": "before/ServerStorage.Tests.Maps.TidewaterPlaza.spec.lua"},
}
if "movedCopies" in old_before:
    before_doc["movedCopies"] = old_before["movedCopies"]
(ROOT / "before.json").write_text(json.dumps(before_doc, indent=1) + "\n")
(ROOT / "after.json").write_text(json.dumps({
    "map": "ServerStorage.Maps.TestingMap", "park": PARK, "parts": after_parts,
}, indent=1) + "\n")

entries = []
for b, a in zip(before_parts, after_parts):
    entries.append(
        "\t{ Id = %s, Kind = %s, Class = %s, Parked = %s, Index = %d,\n\t\tBefore = { CF = %s, Size = %s, Tags = { %s } },\n\t\tAfter = { CF = %s, Size = %s, Tags = { %s } } },"
        % (lua_str(b["id"]), lua_str(b["kind"]), lua_str(b["class"]), "true" if a["parent"] == PARK else "false", b["childIndex"],
           lua_list(b["cframe"]), lua_list(b["size"]), ", ".join(lua_str(t) for t in b["tags"]),
           lua_list(a["cframe"]), lua_list(a["size"]), ", ".join(lua_str(t) for t in a["tags"]))
    )
entries_text = "\n".join(entries)

spec_section = ""
if len(sys.argv) >= 3:
    spec_before, spec_after = int(sys.argv[1]), int(sys.argv[2])
    old = (ROOT / "build" / "spec_old_hunk.lua").read_text()
    new = (ROOT / "build" / "spec_new_hunk.lua").read_text()
    spec_section = f"""
-- The spec: put the TestingMap known-debt ratchet back (one exact-string swap, checksums both ways).
local SPEC_BEFORE, SPEC_AFTER = {spec_before}, {spec_after}
local SPEC_OLD = [==[{old}]==]
local SPEC_NEW = [==[{new}]==]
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
"""

spec_apply = ""
if spec_section:
    spec_apply = """
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return specNew
end)
assert(cks(spec.Source) == SPEC_BEFORE, "spec write did not land")
"""

head = """-- TestingMap round 4 ROLLBACK (session "testingmap", 2026-11-13). Paste into execute_luau, Edit mode, under .studio_lock.
-- All or none: every part this round changed must still hold the value the round left (the AFTER values below), and
-- the spec its after-checksum; otherwise nothing changes and the refusal lists why. Restores CFrame, Size and tags,
-- moves the 6 copies back from ServerStorage.AuditRollback.TestingMap into TestingMap.Geometry, and puts the spec's
-- known-debt ratchet back. (Attributes were never changed: PaintFaces is the same before and after.)
"""

body = """local EPS = 1e-4
local ENTRIES = {
%s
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
		h = (h * 31 + string.byte(s, i)) %% 4294967296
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
"""

restore = """if #problems > 0 then
	return "ROLLBACK REFUSED, nothing changed:\\n" .. table.concat(problems, "\\n")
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
"""

live = head + """local SS = game:GetService("ServerStorage")
local geo = SS.Maps.TestingMap.Geometry
local park = SS:FindFirstChild("AuditRollback") and SS.AuditRollback:FindFirstChild("TestingMap")
""" + (body % entries_text) + spec_section + restore + spec_apply + """return "ROLLED BACK: " .. #ENTRIES .. " parts restored, the 6 copies back at children 79 95 96 118 129 329" .. (if SPEC_BEFORE then ", spec at " .. SPEC_BEFORE else "")
"""
if not spec_section:
    live = live.replace('(if SPEC_BEFORE then ", spec at " .. SPEC_BEFORE else "")', '""')
(ROOT / "rollback.lua").write_text(live)

test = """-- testingmap: rollback.lua's restore (same ENTRIES and code) against a CHANGED CLONE; the driver defines `geo` (the
-- clone's Geometry) and `park` (its park folder) above this block. The place is never touched.
local function restoreClone(geo: Instance, park: Instance)
""" + (body % entries_text) + restore + """return #ENTRIES, found
end
"""
(ROOT / "build" / "rollback_clone_test.lua").write_text(test)
print("before.json, after.json, rollback.lua (spec section: %s), build/rollback_clone_test.lua" % ("yes" if spec_section else "no"))
