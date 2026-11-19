"""d28_rows (2026-11-19, new lobby x TASKS D28): a lobby quest row opens TASKS with that quest selected.

The user, 11-19 (the lobby session's box "Should a lobby quest row open TASKS on the quest you clicked?"): "Yes, do it here".
TASKS' plan D28 (reference/tasks_plan/PLAN.md, approved there with "Go with all the recommendations and make it live"):
"open TASKS with that quest selected and scrolled into view". The TASKS build added PassController:OpenTask(kind, slot)
(kind "Weekly" | "Daily" | "Special"; Focus before the open, applied on Shown) and left the lobby side to this build.

HudQuests:
  * each Quest carries TaskKind / TaskSlot by TasksLayout.rows' own rule (Daily / Special: the view row's Slot when a whole
    number > 0, else its place; Weekly: its place in Slots);
  * a row click: actions.OpenTask(kind, slot) when the lobby gives one (specs), else Controllers.PassController:OpenTask in a
    running game (LobbyController:OpenScreen("Pass") = the same route + SPAWN wipe as actions.Open("Pass")); not taken
    (Edit, no hook, an error) = actions.Open("Pass") as before;
  * Inspect: Rows[i].Task ("Daily.3"), LastTask, Stats.Tasks.
LobbyHudQuests.spec: bind() keeps box.Actions; 2 new cases (the task mapping, checked against TasksLayout.rows when TASKS
is in the place; a row click -> OpenTask with no second open, and Open("Pass") in Edit without the hook).

Writes before/*_r2 copies, edits the local mirrors (every edit must match exactly once) and writes tools/d28_rows.lua,
the Studio splice (before/after checksums, single-match edits, compile check). Tabs are written as "»" below.
"""
import json, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
T = lambda s: s.replace("»", "\t")


def checksum(b: bytes):
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return len(b), h


HQ_EDITS = [
    # 1. the header: the click's page + the D28 bullet
    (T('»  * A row is a button (no VIEW ALL in this design): a click opens the Missions page (actions.Open("Pass") = PassScreen,\n'
       '»    Version Missions, on CHALLENGES) after the press pop and a pink splat at the row\'s LEFT end (the user\'s 11-04 rule:\n'),
     T('»  * A row is a button (no VIEW ALL in this design): a click opens the quests page (D28 below) after the press pop and\n'
       '»    a pink splat at the row\'s LEFT end (the user\'s 11-04 rule:\n')),
    (T('»    one white shine pass through the row\'s shape; the colours stay Figma\'s.\n'),
     T('»    one white shine pass through the row\'s shape; the colours stay Figma\'s.\n'
       '»  * (2026-11-19, TASKS D28 ★, "Yes, do it here") the quests page is TASKS (PassScreen Version Tasks) and it opens with\n'
       '»    the clicked quest selected and scrolled into view. Each quest carries its TASKS task by TasksLayout.rows\' own rule\n'
       '»    (TaskKind "Daily" / "Special": the view row\'s Slot, else its place; "Weekly": its place in Slots). A click calls\n'
       '»    actions.OpenTask(kind, slot) when the lobby gives one (specs), else Controllers.PassController:OpenTask(kind, slot)\n'
       '»    in a running game: LobbyController:OpenScreen("Pass"), the same route and SPAWN wipe as actions.Open("Pass"). Not\n'
       '»    taken (Edit, no hook, an error): actions.Open("Pass") as before. The Missions page (TASKS\' rollback) just opens.\n')),
    # 2. RunService (the live PassController only in a running game)
    ('local TextService = game:GetService("TextService")\n',
     'local TextService = game:GetService("TextService")\n'
     'local RunService = game:GetService("RunService") -- (2026-11-19, D28) the live PassController only in a running game\n'),
    # 3. the Quest type
    ('export type Quest = { Id: string, Kind: string, Text: string, Done: number, Goal: number, Claimed: boolean, Finished: boolean, Order: number }\n',
     'export type Quest = { Id: string, Kind: string, Text: string, Done: number, Goal: number, Claimed: boolean, Finished: boolean, Order: number, TaskKind: string?, TaskSlot: number? }\n'),
    # 4. the task helpers
    ('-- every candidate from ProfileView.Missions (MissionsView) and the weekly Quests (QuestController:GetQuests())\n',
     T('-- (2026-11-19, TASKS D28) the quest\'s row on the TASKS page, by TasksLayout.rows\' own rule: "Daily" / "Special" = the\n'
       '-- view row\'s Slot (a whole number > 0, else its place), "Weekly" = its place in Slots\n'
       'local function slotOr(x: any, fallback: number): number\n'
       '»local n = math.floor(num(x))\n'
       '»return if n > 0 then n else fallback\n'
       'end\n'
       'local function withTask(q: Quest, kind: string, slot: number): Quest\n'
       '»q.TaskKind = kind\n'
       '»q.TaskSlot = slot\n'
       '»return q\n'
       'end\n'
       '\n'
       '-- every candidate from ProfileView.Missions (MissionsView) and the weekly Quests (QuestController:GetQuests())\n')),
    # 5. the four candidates
    ('table.insert(daily, quest("Daily", "D" .. tostring(r.Slot or i) .. ":" .. tostring(r.Id), r.Title, r.Progress, r.Target, r.Claimed == true, r.Done == true, i))',
     'table.insert(daily, withTask(quest("Daily", "D" .. tostring(r.Slot or i) .. ":" .. tostring(r.Id), r.Title, r.Progress, r.Target, r.Claimed == true, r.Done == true, i), "Daily", slotOr(r.Slot, i)))'),
    ('table.insert(daily, quest("Daily", "S:" .. tostring(d3.Id or "Daily3"), d3.Title, d3.Progress, d3.Target, d3.Claimed == true, d3.Done == true, 100))',
     'table.insert(daily, withTask(quest("Daily", "S:" .. tostring(d3.Id or "Daily3"), d3.Title, d3.Progress, d3.Target, d3.Claimed == true, d3.Done == true, 100), "Special", slotOr(d3.Slot, 1)))'),
    ('table.insert(weekly, quest("Weekly", "W" .. tostring(i) .. ":" .. tostring(s.Template or s.Text), s.Text, s.Progress, s.Target, finished, finished, i))',
     'table.insert(weekly, withTask(quest("Weekly", "W" .. tostring(i) .. ":" .. tostring(s.Template or s.Text), s.Text, s.Progress, s.Target, finished, finished, i), "Weekly", i))'),
    ('table.insert(weekly, quest("Weekly", "S:" .. tostring(w3.Id or "Weekly3"), w3.Title, w3.Progress, w3.Target, w3.Claimed == true, w3.Done == true, 100))',
     'table.insert(weekly, withTask(quest("Weekly", "S:" .. tostring(w3.Id or "Weekly3"), w3.Title, w3.Progress, w3.Target, w3.Claimed == true, w3.Done == true, 100), "Special", slotOr(w3.Slot, 2)))'),
    # 6. the state: Stats.Tasks, LastTask
    (T('»»Stats = { Opens = 0, Quick = 0, Exits = 0, Clicks = 0, Progress = 0, Completes = 0, Reorders = 0, Resets = 0 },\n'),
     T('»»Stats = { Opens = 0, Quick = 0, Exits = 0, Clicks = 0, Progress = 0, Completes = 0, Reorders = 0, Resets = 0, Tasks = 0 },\n'
       '»»LastTask = nil, -- (2026-11-19, D28) "Daily.3": the task the last row click opened TASKS on\n'
       '»»TaskWarned = false,\n')),
    # 7. the open: OpenTask first
    (T('»-- ---------------- input\n'
       '»local function openPage()\n'
       '»»local has = actions.Has\n'
       '»»if has ~= nil then\n'
       '»»»local ok, exists = pcall(has, "Pass")\n'
       '»»»if ok and exists == false then\n'
       '»»»»return\n'
       '»»»end\n'
       '»»end\n'
       '»»if actions.Open ~= nil then\n'
       '»»»actions.Open("Pass")\n'
       '»»end\n'
       '»end\n'),
     T('»-- ---------------- input\n'
       '»-- (2026-11-19, TASKS D28) TASKS opens with the clicked quest selected: actions.OpenTask(kind, slot) when the lobby\n'
       '»-- gives one (specs), else Controllers.PassController:OpenTask in a running game (its LobbyController:OpenScreen("Pass")\n'
       '»-- is the route actions.Open("Pass") takes, the SPAWN wipe included). false = not taken (Edit, no hook, an error)\n'
       '»local function openTask(q: Quest?): boolean\n'
       '»»if q == nil or q.TaskKind == nil or q.TaskSlot == nil then\n'
       '»»»return false\n'
       '»»end\n'
       '»»local kind, slot = q.TaskKind :: string, q.TaskSlot :: number\n'
       '»»local hook = actions.OpenTask\n'
       '»»local ok, taken = pcall(function(): boolean\n'
       '»»»if hook ~= nil then\n'
       '»»»»hook(kind, slot)\n'
       '»»»»return true\n'
       '»»»end\n'
       '»»»if not RunService:IsRunning() then\n'
       '»»»»return false -- Edit (specs, previews): never the live PassController\n'
       '»»»end\n'
       '»»»local controllers = script:FindFirstAncestor("Controllers")\n'
       '»»»local module = if controllers ~= nil then controllers:FindFirstChild("PassController") else nil\n'
       '»»»if module == nil or not module:IsA("ModuleScript") then\n'
       '»»»»return false\n'
       '»»»end\n'
       '»»»local pass = require(module) :: any\n'
       '»»»if type(pass.OpenTask) ~= "function" then\n'
       '»»»»return false\n'
       '»»»end\n'
       '»»»pass:OpenTask(kind, slot)\n'
       '»»»return true\n'
       '»»end)\n'
       '»»if ok and taken == true then\n'
       '»»»S.Stats.Tasks += 1\n'
       '»»»S.LastTask = kind .. "." .. tostring(slot)\n'
       '»»»return true\n'
       '»»end\n'
       '»»if not ok and not S.TaskWarned then\n'
       '»»»S.TaskWarned = true\n'
       '»»»warn("[LobbyScreen.HudQuests] OpenTask failed, opening the page at the top: " .. tostring(taken))\n'
       '»»end\n'
       '»»return false\n'
       '»end\n'
       '»local function openPage(q: Quest?)\n'
       '»»local has = actions.Has\n'
       '»»if has ~= nil then\n'
       '»»»local ok, exists = pcall(has, "Pass")\n'
       '»»»if ok and exists == false then\n'
       '»»»»return\n'
       '»»»end\n'
       '»»end\n'
       '»»if openTask(q) then\n'
       '»»»return\n'
       '»»end\n'
       '»»if actions.Open ~= nil then\n'
       '»»»actions.Open("Pass")\n'
       '»»end\n'
       '»end\n')),
    # 8. the click passes the row's quest
    (T('»»»openPage()\n»»end))\n'),
     T('»»»openPage(if r ~= nil then r.Q else nil)\n»»end))\n')),
    # 9. Inspect
    (T('»»»»Kind = r.Q.Kind,\n»»»»Text = r.Q.Text,\n'),
     T('»»»»Kind = r.Q.Kind,\n'
       '»»»»Task = if r.Q.TaskKind ~= nil then r.Q.TaskKind .. "." .. tostring(r.Q.TaskSlot) else nil, -- (D28)\n'
       '»»»»Text = r.Q.Text,\n')),
    (T('»»»Stats = table.clone(S.Stats),\n'),
     T('»»»Stats = table.clone(S.Stats),\n»»»LastTask = S.LastTask, -- (D28)\n')),
]

SPEC_EDITS = [
    (T('»»Focus = function(): boolean\n»»»return false\n»»end,\n»}\n»local binder = HudPolished.new(gui, actions, nil, {\n'),
     T('»»Focus = function(): boolean\n»»»return false\n»»end,\n»}\n'
       '»box.Actions = actions -- (2026-11-19, D28) a case adds actions.OpenTask\n'
       '»local binder = HudPolished.new(gui, actions, nil, {\n')),
    (T('»»end)\n»end)\n\n»t.describe("counts, bar and text fit", function()\n'),
     T('»»end)\n'
       '»»t.it("D28: each quest knows its TASKS task, by TASKS\' own rule (Daily / Special: the row\'s Slot, else its place; Weekly: its place)", function()\n'
       '»»»local function tasksOf(data: any): { [string]: string }\n'
       '»»»»local out: { [string]: string } = {}\n'
       '»»»»for _, side in { data.Daily, data.Weekly } do\n'
       '»»»»»for _, m in side do\n'
       '»»»»»»out[m.Id] = tostring(m.TaskKind) .. "." .. tostring(m.TaskSlot)\n'
       '»»»»»end\n'
       '»»»»end\n'
       '»»»»return out\n'
       '»»»end\n'
       '»»»local got = tasksOf(HudQuests.candidates(sampleView(), sampleQuests()))\n'
       '»»»t.expect(got["D1:Splat"]).toBe("Daily.1")\n'
       '»»»t.expect(got["D6:Pad"]).toBe("Daily.6")\n'
       '»»»t.expect(got["S:Daily3"]).toBe("Special.1")\n'
       '»»»t.expect(got["W1:WinTDM"]).toBe("Weekly.1")\n'
       '»»»t.expect(got["W3:Assist"]).toBe("Weekly.3")\n'
       '»»»t.expect(got["S:Weekly3"]).toBe("Special.2")\n'
       '»»»-- no usable Slot: the row\'s place\n'
       '»»»local loose = copyView(sampleView())\n'
       '»»»loose.Daily[2].Slot = nil\n'
       '»»»loose.Special[2].Slot = 0\n'
       '»»»local seen = tasksOf(HudQuests.candidates(loose, nil))\n'
       '»»»t.expect(seen["D2:Turf"]).toBe("Daily.2")\n'
       '»»»t.expect(seen["S:Weekly3"]).toBe("Special.2")\n'
       '»»»-- every task is a row of the TASKS page on the same data (TasksLayout.rows), when TASKS is in the place\n'
       '»»»local pass = Controllers:FindFirstChild("PassController")\n'
       '»»»local tasks = if pass ~= nil then pass:FindFirstChild("Tasks") else nil\n'
       '»»»local layout = if tasks ~= nil then tasks:FindFirstChild("TasksLayout") else nil\n'
       '»»»if layout ~= nil and layout:IsA("ModuleScript") then\n'
       '»»»»local TasksLayout = require(layout) :: any\n'
       '»»»»for _, pair in { { sampleView(), sampleQuests() }, { loose, nil } } do\n'
       '»»»»»local keys: { [string]: boolean } = {}\n'
       '»»»»»for _, row in TasksLayout.rows(pair[1], pair[2]) do\n'
       '»»»»»»keys[tostring(row.Kind) .. "." .. tostring(row.Slot)] = true\n'
       '»»»»»end\n'
       '»»»»»for id, key in tasksOf(HudQuests.candidates(pair[1], pair[2])) do\n'
       '»»»»»»t.expect(id .. " " .. key .. " " .. tostring(keys[key] == true)).toBe(id .. " " .. key .. " true")\n'
       '»»»»»end\n'
       '»»»»end\n'
       '»»»end\n'
       '»»end)\n'
       '»end)\n\n»t.describe("counts, bar and text fit", function()\n')),
    (T('»»t.it("pad: ◀ from PLAY reaches the bottom row, which goes ▼ to the coins\' +", function()\n'),
     T('»»t.it("D28: a row click opens TASKS on that row\'s quest (actions.OpenTask kind + slot, no second open); without OpenTask, Edit opens the Pass page as before", function()\n'
       '»»»local gui, binder, clock, box = opened()\n'
       '»»»local panel = binder:GetMissions()\n'
       '»»»local asked: { string } = {}\n'
       '»»»box.Actions.OpenTask = function(kind: string, slot: number)\n'
       '»»»»table.insert(asked, kind .. "." .. tostring(slot))\n'
       '»»»end\n'
       '»»»box.Opens = {}\n'
       '»»»local rows = binder:Inspect().Missions.Rows\n'
       '»»»t.expect(tostring(rows[1].Task) .. " " .. tostring(rows[2].Task) .. " " .. tostring(rows[3].Task)).toBe("Daily.1 Daily.3 Weekly.1")\n'
       '»»»for i = 1, 3 do\n'
       '»»»»panel:Press(i)\n'
       '»»»»run(binder, clock, 0.1)\n'
       '»»»end\n'
       '»»»-- the sample player\'s rows: Splat 15 enemies (Daily 1), Get 5 head-hit splats (Daily 3), Win 2 Team Deathmatch rounds (Weekly 1)\n'
       '»»»t.expect(table.concat(asked, " ")).toBe("Daily.1 Daily.3 Weekly.1")\n'
       '»»»t.expect(#box.Opens).toBe(0) -- OpenTask opens the page itself\n'
       '»»»local m = binder:Inspect().Missions\n'
       '»»»t.expect(m.Stats.Tasks).toBe(3)\n'
       '»»»t.expect(m.LastTask).toBe("Weekly.1")\n'
       '»»»t.expect(m.Rows[3].Splat).toBe(true) -- the press still splats the row\'s left end\n'
       '»»»box.Actions.OpenTask = nil\n'
       '»»»panel:Press(2)\n'
       '»»»run(binder, clock, 0.1)\n'
       '»»»t.expect(table.concat(box.Opens, " ")).toBe("Pass") -- Edit without the hook: never the live PassController\n'
       '»»»done(gui, binder)\n'
       '»»end)\n'
       '»»t.it("pad: ◀ from PLAY reaches the bottom row, which goes ▼ to the coins\' +", function()\n')),
]

TARGETS = [
    ("HudQuests", "code/HudQuests.lua", "before/HudQuests_r2.lua", HQ_EDITS,
     'game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen.HudQuests'),
    ("LobbyHudQuests.spec", "code/specs/LobbyHudQuests.spec.lua", "before/LobbyHudQuests.spec_r2.lua", SPEC_EDITS,
     'game:GetService("ServerStorage").Tests.Lobby["LobbyHudQuests.spec"]'),
]


def lua_str(s: str) -> str:
    n = 0
    while ("]" + "=" * n + "]") in s or s.endswith("]" + "=" * n):
        n += 1
    eq = "=" * n
    assert not s.startswith("\n")
    return "[" + eq + "[" + s + "]" + eq + "]"


def main():
    staged = []
    for name, local, before, edits, inst in TARGETS:
        path = os.path.join(ROOT, local)
        raw = open(path, "rb").read()
        src = raw.decode("utf-8")
        if "»" in src:
            sys.exit(f"{name}: the source has the tab marker")
        b = checksum(raw)
        for i, (old, new) in enumerate(edits, 1):
            n = src.count(old)
            if n != 1:
                sys.exit(f"{name}: edit {i} matches {n} times, nothing changed")
            src = src.replace(old, new)
        if "»" in src:
            sys.exit(f"{name}: a marker survived")
        staged.append((name, path, os.path.join(ROOT, before), raw, src, b, checksum(src.encode("utf-8")), edits, inst))
    for name, path, before, raw, src, b, a, edits, inst in staged:
        if not os.path.exists(before):
            open(before, "wb").write(raw)
        open(path, "wb").write(src.encode("utf-8"))
        print(name, "before", *b, "after", *a)
    out = ["-- d28_rows.lua (generated by tools/d28_rows.py): splice TASKS D28 into Studio, checksum-checked both ways",
           "local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end",
           "local plan = {}"]
    for name, path, before, raw, src, b, a, edits, inst in staged:
        es = ", ".join("{ " + lua_str(o) + ", " + lua_str(n) + " }" for o, n in edits)
        out.append(f"table.insert(plan, {{ Name = {json.dumps(name)}, Inst = {inst}, Before = {{ {b[0]}, {b[1]} }}, "
                   f"After = {{ {a[0]}, {a[1]} }}, Edits = {{ {es} }} }})")
    out.append("""local staged, report = {}, {}
for _, p in plan do
	local src = p.Inst.Source
	if #src ~= p.Before[1] or sum(src) ~= p.Before[2] then
		return p.Name .. ": not the expected before (" .. #src .. " " .. sum(src) .. "), nothing changed"
	end
	for i, e in p.Edits do
		local at = string.find(src, e[1], 1, true)
		if at == nil or string.find(src, e[1], at + 1, true) ~= nil then
			return p.Name .. ": edit " .. i .. " does not match exactly once, nothing changed"
		end
		src = string.sub(src, 1, at - 1) .. e[2] .. string.sub(src, at + #e[1])
	end
	if #src ~= p.After[1] or sum(src) ~= p.After[2] then
		return p.Name .. ": result " .. #src .. " " .. sum(src) .. " is not the local mirror's, nothing changed"
	end
	local fn, err = loadstring(src)
	if fn == nil then
		return p.Name .. ": the result does not compile (" .. tostring(err) .. "), nothing changed"
	end
	table.insert(staged, { Inst = p.Inst, Src = src, Name = p.Name })
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local rec = ChangeHistoryService:TryBeginRecording("TASKS D28 lobby rows")
for _, s in staged do
	s.Inst.Source = s.Src
end
if rec ~= nil then
	ChangeHistoryService:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
for _, s in staged do
	local now = s.Inst.Source
	table.insert(report, s.Name .. " " .. #now .. " " .. sum(now) .. (if loadstring(now) ~= nil then " compiles" else " COMPILE ERROR"))
end
return table.concat(report, "\\n")""")
    lua = "\n".join(out) + "\n"
    open(os.path.join(HERE, "d28_rows.lua"), "wb").write(lua.encode("utf-8"))
    print("d28_rows.lua", *checksum(lua.encode("utf-8")))


if __name__ == "__main__":
    main()
