import json

T = "\t"
src = open("before/SuperJump.Map.MapHint.spec.lua", encoding="utf-8", newline="").read()
lines = src.split("\n")


def block(first: int, last: int) -> str:
    return "\n".join(lines[first - 1 : last]) + "\n"


edits = []
# header
old = "checked as before. (2026-10-20) The cards and the name at the binder's sizes (115 / 144, x1.15 of the template's).\n"
assert src.count(old) == 1, src.count(old)
edits.append({
    "old_string": old,
    "new_string": old
    + T + "(2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/specs/CHANGES.md) checked on every match HUD\n"
    + T + "template: the live one, plus the Final draft before its swap (Drafts.GameplayHUDScreen_Final) or the parked Trythis\n"
    + T + "one after it (Drafts.GameplayHUDScreen_TrythisCards); the Final template keeps the card row and the mode label.\n",
})

# hudTemplates after group311()
grp_end = None
for i in range(94, 110):
    if lines[i] == "end":
        grp_end = i + 1  # 1-based line of group311's end
        break
assert lines[94].startswith("local function group311")
old = block(95, grp_end)
helper = "\n".join([
    "",
    "-- (2026-10-21, FinalGameplayHUD) the match HUD templates the loadout check runs on: the live one, plus the Final draft",
    "-- before its swap (Drafts.GameplayHUDScreen_Final) or the parked Trythis one after it (Drafts.GameplayHUDScreen_TrythisCards)",
    "local function hudTemplates(): { ScreenGui }",
    T + "local list: { ScreenGui } = {}",
    T + "local live = template(\"GameplayHUDScreen\")",
    T + "if live ~= nil then",
    T + T + "table.insert(list, live)",
    T + "end",
    T + "local liveDesign = if live ~= nil then live:GetAttribute(\"Design\") else nil",
    T + "local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)",
    T + "local drafts = if folder ~= nil then folder:FindFirstChild(\"Drafts\") else nil",
    T + "for _, pair in { { \"GameplayHUDScreen_Final\", \"Final\" }, { \"GameplayHUDScreen_TrythisCards\", \"Trythis\" } } do",
    T + T + "local draft = if drafts ~= nil then drafts:FindFirstChild(pair[1]) else nil",
    T + T + "if draft ~= nil and draft:IsA(\"ScreenGui\") and draft:GetAttribute(\"Design\") == pair[2] and liveDesign ~= pair[2] then",
    T + T + T + "table.insert(list, draft)",
    T + T + "end",
    T + "end",
    T + "return list",
    "end",
]) + "\n"
edits.append({"old_string": old, "new_string": old + helper})

# the case (167..304)
first, last = 167, 304
body = lines[first - 1 : last]
assert body[0].startswith(T * 2 + "t.it(\"clears the designer chrome"), body[0]
assert body[1] == T * 3 + "local stage = group311()"
assert body[2] == T * 3 + "local hud = template(\"GameplayHUDScreen\")"
assert body[3] == T * 3 + "if stage == nil or hud == nil then"
assert body[4] == T * 4 + "return -- no designer UI in this place"
assert body[5] == T * 3 + "end"
assert body[-1] == T * 2 + "end)"
tail = body[-6:-1]
assert tail == [T * 3 + "screen:Destroy()", T * 3 + "host:Destroy()", T * 3 + "if #failures > 0 then", T * 4 + "t.fail(table.concat(failures, \"; \"))", T * 3 + "end"], tail
inner = body[6:-6]
fail_line = T * 3 + "local failures: { string } = {}"
assert inner.count(fail_line) == 1
out = [body[0], body[1]]
out += [
    T * 3 + "-- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: the live one, and the Final draft",
    T * 3 + "-- before its swap or the parked Trythis one after it)",
    T * 3 + "local huds = hudTemplates()",
    T * 3 + "if stage == nil or #huds == 0 then",
    T * 4 + "return -- no designer UI in this place",
    T * 3 + "end",
    T * 3 + "local failures: { string } = {}",
    T * 3 + "for _, hud in huds do",
]
where_old = "local where = string.format(\"%dx%d %s aspect %.2f\", viewport.X, viewport.Y, case.Device, aspect)"
where_new = "local where = string.format(\"%s %dx%d %s aspect %.2f\", hud.Name, viewport.X, viewport.Y, case.Device, aspect)"
for l in inner:
    if l == fail_line:
        continue
    if where_old in l:
        l = l.replace(where_old, where_new)
    out.append(T + l if l != "" else l)
out += [
    T * 4 + "screen:Destroy()",
    T * 4 + "host:Destroy()",
    T * 3 + "end",
    T * 3 + "if #failures > 0 then",
    T * 4 + "t.fail(table.concat(failures, \"; \"))",
    T * 3 + "end",
    body[-1],
]
new = "\n".join(out) + "\n"
assert new.count("hud.Name") == 1
edits.append({"old_string": block(first, last), "new_string": new})
json.dump(edits, open("tools/edits_maphint.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
