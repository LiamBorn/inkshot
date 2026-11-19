import json

T = "\t"
src = open("before/CrossPlatform.TouchLayout.spec.lua", encoding="utf-8", newline="").read()
lines = src.split("\n")


def block(first: int, last: int) -> str:
    """lines first..last (1-based, inclusive) with their newlines"""
    return "\n".join(lines[first - 1 : last]) + "\n"


edits = []

# E1 header
old = "-- (2026-10-20) the card row at the binder's sizes (115 / 144, x1.15 of the template's Edit view).\n"
assert src.count(old) == 1
edits.append({
    "old_string": old,
    "new_string": old
    + "-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/specs/CHANGES.md) the touch-HUD checks run on every\n"
    + "-- match HUD template: the live one, plus the Final draft before its swap (Drafts.GameplayHUDScreen_Final) or the parked\n"
    + "-- Trythis one after it (Drafts.GameplayHUDScreen_TrythisCards). On a Final template GameplayHUDNew (+ its Final binder)\n"
    + "-- is stepped on Touch over a round's data, and its own parts (clock, Points splats, top 10, tag counter, M MAP plate,\n"
    + "-- announcement plate, coin feed, currency pill) count as touch draws them (D29); the kill feed rides to its\n"
    + "-- TouchPosition (top right) as before.\n",
})

# E2 requires: Keys (the round store's attributes)
old = "local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)\n"
assert src.count(old) == 1
edits.append({
    "old_string": old,
    "new_string": "local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-10-21) the Final round store's attributes\n" + old,
})

# E3 helpers after GAMEPLAY_NEW_PARTS
old = lines[147] + "\n"
assert old.startswith("local GAMEPLAY_NEW_PARTS") and src.count(old) == 1
helpers = [
    "",
    "-- (2026-10-21, FinalGameplayHUD; build/CONTRACT.md) the Final template's own parts, counted where they show after the",
    "-- Touch step: the clock + mode, the Points splats, the top 10, the tag counter, the M MAP plate, the announcement plate /",
    "-- ability banner, the coin feed and the currency pill",
    "local FINAL_PARTS = { \"Timer\", \"PointsL\", \"PointsR\", \"Top10\", \"TagCounter\", \"MapPlate\", \"Announce\", \"CoinFeed\", \"Currency\" }",
    "",
    "-- (2026-10-21) the match HUD templates the touch-HUD checks run on: the live one, plus the Final draft before its swap",
    "-- (Drafts.GameplayHUDScreen_Final) or the parked Trythis one after it (Drafts.GameplayHUDScreen_TrythisCards), so the",
    "-- next HUD and the rollback are both checked",
    "local function hudTemplates(): { ScreenGui }",
    T + "local list: { ScreenGui } = {}",
    T + "local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)",
    T + "local live = if folder ~= nil then folder:FindFirstChild(\"GameplayHUDScreen\") else nil",
    T + "if live ~= nil and live:IsA(\"ScreenGui\") then",
    T + T + "table.insert(list, live)",
    T + "end",
    T + "local liveDesign = if live ~= nil then live:GetAttribute(\"Design\") else nil",
    T + "local ui = StarterGui:FindFirstChild(\"UI\")",
    T + "local drafts = if ui ~= nil then ui:FindFirstChild(\"Drafts\") else nil",
    T + "for _, pair in { { \"GameplayHUDScreen_Final\", \"Final\" }, { \"GameplayHUDScreen_TrythisCards\", \"Trythis\" } } do",
    T + T + "local draft = if drafts ~= nil then drafts:FindFirstChild(pair[1]) else nil",
    T + T + "if draft ~= nil and draft:IsA(\"ScreenGui\") and draft:GetAttribute(\"Design\") == pair[2] and liveDesign ~= pair[2] then",
    T + T + T + "table.insert(list, draft)",
    T + T + "end",
    T + "end",
    T + "return list",
    "end",
    "",
    "-- (2026-10-21) a round's data for a Final template's binder: 10 v 10 TDM, the viewer (id 1, team 1) deployed with a",
    "-- streak, the clock at 1:30, scores 12 : 9 (an empty store hides the Points splats and the top 10)",
    "local function roundStore(): any",
    T + "local ATTR = Keys.CombatantAttributes",
    T + "local store = HudStore.new()",
    T + "store:SetTeam(1, \"Lime\", Color3.fromHex(\"#a6f01a\"))",
    T + "store:SetTeam(2, \"Magenta\", Color3.fromHex(\"#e02cd8\"))",
    T + "for id = 1, 20 do",
    T + T + "store:ApplyAttribute(id, ATTR.DisplayName, \"P\" .. id)",
    T + T + "store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)",
    T + T + "store:ApplyAttribute(id, ATTR.Kills, (id * 7) % 13)",
    T + T + "store:ApplyAttribute(id, ATTR.HP, 200)",
    T + T + "store:ApplyAttribute(id, ATTR.MaxHP, 200)",
    T + T + "store:ApplyAttribute(id, ATTR.Alive, true)",
    T + "end",
    T + "store:ApplyAttribute(1, (ATTR :: any).Streak or \"Streak\", 3)",
    T + "store:ApplyAttribute(1, ATTR.WeaponPrimary, \"InkShotgun\")",
    T + "store:ApplyAttribute(1, ATTR.WeaponUtility, \"InkGrenade\")",
    T + "store:ApplyAttribute(1, ATTR.ActiveSlot, 1)",
    T + "store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)",
    T + "store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)",
    T + "local now = Workspace:GetServerTimeNow()",
    T + "store:OnMatchState({ MatchId = \"m1\", Phase = \"Playing\", ModeId = \"TeamDeathmatch\", MapId = \"TidewaterPlaza\", MatchEndsAt = now + 90, Overtime = false, Data = { ScoreLimit = 100 } })",
    T + "store:OnScores({ MatchId = \"m1\", Hidden = false, Teams = { { Id = 1, Score = 12 }, { Id = 2, Score = 9 } }, Combatants = {} })",
    T + "return store",
    "end",
    "",
    "-- (2026-10-21) a Final template's GameplayHUDNew (+ its Final binder) stepped 3 s on Touch beside GameplayScreen, as",
    "-- MatchHud steps them, so the Final parts stand where touch draws them; nil where the binder doesn't take the copy",
    "local function stepFinal(gui: ScreenGui, store: any, screen: any): any",
    T + "local HudNew = require(Controllers.UIController.MatchHud.Screens.GameplayHUDNew) :: any",
    T + "local hud = HudNew.new({ Gui = gui, Store = store })",
    T + "if hud == nil then",
    T + T + "return nil",
    T + "end",
    T + "local start = Workspace:GetServerTimeNow()",
    T + "for i = 1, 180 do",
    T + T + "local frame = { Dt = 1 / 60, Now = 1 + i / 60, ServerNow = start + i / 60, Device = \"Touch\", Camera = Workspace.CurrentCamera }",
    T + T + "screen:Step(frame)",
    T + T + "hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false })",
    T + "end",
    T + "return hud",
    "end",
    "",
    "-- (2026-10-21) the Final parts shown after the Touch step, as drawn: their hidden pieces (the top 10's card template,",
    "-- unused coin rows, idle ink drops, a lane that isn't up) are dropped from the copy, which is thrown away, since",
    "-- HudGeometry.bounds counts hidden children too",
    "local function addFinalParts(root: Instance, parts: { [string]: GuiObject })",
    T + "for _, name in FINAL_PARTS do",
    T + T + "local part = root:FindFirstChild(name)",
    T + T + "if part ~= nil and part:IsA(\"GuiObject\") and part.Visible then",
    T + T + T + "for _, d in part:GetDescendants() do",
    T + T + T + T + "if d:IsA(\"GuiObject\") and not d.Visible and d.Parent ~= nil then",
    T + T + T + T + T + "d:Destroy()",
    T + T + T + T + "end",
    T + T + T + "end",
    T + T + T + "parts[name] = part",
    T + T + "end",
    T + "end",
    "end",
]
edits.append({"old_string": old, "new_string": old + "\n".join(helpers) + "\n"})

# E4 withTouchHud (lines 182-233)
old = block(182, 233)
assert old.startswith("--[[\n\t(2026-10-10, gun inspect) Calls `body`") and old.endswith("\terror(problem, 0)\n\tend\nend\n"), old[-60:]
new = "\n".join([
    "--[[",
    T + "(2026-10-10, gun inspect) Calls `body` with the designer HUD as touch lays it out: a detached, script-free copy of",
    T + "GameplayHUDScreen stepped by GameplayScreen on the Touch device (the map card at its TouchPosition, the loadout row",
    T + "at the bottom centre). `card` is nil where the place has no designer UI. The copy is destroyed afterwards.",
    T + "(2026-10-21, FinalGameplayHUD) `template` is the copy's source (default: the live GameplayHUDScreen); a Final template",
    T + "is also stepped by GameplayHUDNew on a round's data (stepFinal), and its own parts count as drawn (addFinalParts).",
    "]]",
    "local function withTouchHud(body: (card: GuiObject?, parts: { [string]: GuiObject }) -> (), template: ScreenGui?)",
    T + "local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)",
    T + "local source = template or (if folder ~= nil then folder:FindFirstChild(\"GameplayHUDScreen\") else nil)",
    T + "if source == nil or not source:IsA(\"ScreenGui\") then",
    T + T + "body(nil, {})",
    T + T + "return",
    T + "end",
    T + "local host = Instance.new(\"Folder\")",
    T + "local gui = ScreenCloner.CloneScreen(source, host)",
    T + "local isFinal = gui:GetAttribute(\"Design\") == \"Final\"",
    T + "local store = if isFinal then roundStore() else HudStore.new()",
    T + "local screen = GameplayScreen.new({ Gui = gui, Store = store })",
    T + "screen:Step({",
    T + T + "Dt = 1 / 60,",
    T + T + "Now = 1,",
    T + T + "ServerNow = Workspace:GetServerTimeNow(),",
    T + T + "Device = \"Touch\",",
    T + T + "Camera = Workspace.CurrentCamera,",
    T + "})",
    T + "local final: any = if isFinal then stepFinal(gui, store, screen) else nil",
    T + "local root = gui:FindFirstChild(\"Screen\")",
    T + "local found = if root ~= nil then root:FindFirstChild(\"Minimap\") else nil",
    T + "local card: GuiObject? = if found ~= nil and found:IsA(\"GuiObject\") then found else nil",
    T + "local parts: { [string]: GuiObject } = {}",
    T + "if root ~= nil then",
    T + T + "for _, name in TOUCH_HUD_PARTS do",
    T + T + T + "local part = root:FindFirstChild(name)",
    T + T + T + "if part ~= nil and part:IsA(\"GuiObject\") then",
    T + T + T + T + "parts[name] = part",
    T + T + T + "end",
    T + T + "end",
    T + T + "local top = root:FindFirstChild(\"Top\")",
    T + T + "if top ~= nil then",
    T + T + T + "for _, child in top:GetChildren() do",
    T + T + T + T + "if child:IsA(\"GuiObject\") then",
    T + T + T + T + T + "parts[\"Top.\" .. child.Name] = child",
    T + T + T + T + "end",
    T + T + T + "end",
    T + T + "end",
    T + T + "if final ~= nil then",
    T + T + T + "addFinalParts(root, parts)",
    T + T + "end",
    T + "end",
    T + "local ok, problem = pcall(function(): string?",
    T + T + "body(card, parts)",
    T + T + "return nil",
    T + "end)",
    T + "if final ~= nil then",
    T + T + "pcall(final.Destroy, final)",
    T + "end",
    T + "screen:Destroy()",
    T + "host:Destroy()",
    T + "if not ok then",
    T + T + "error(problem, 0)",
    T + "end",
    "end",
]) + "\n"
# sanity: the old body is what we expect
assert "local screen = GameplayScreen.new({ Gui = gui, Store = HudStore.new() })" in old
edits.append({"old_string": old, "new_string": new})


def loop_case(first: int, last: int, helper: str, sig: str, comment: list) -> dict:
    old = block(first, last)
    body = lines[first - 1 : last]
    # body[0] = the t.it / newCase line, body[1] = "\t\t\t<helper>(function(...)", body[-2] = "\t\t\tend)", body[-1] = "\t\tend)"
    assert body[1].startswith(T * 3 + helper + "(function("), body[1]
    assert body[-2] == T * 3 + "end)" and body[-1] == T * 2 + "end)", (body[-2], body[-1])
    inner = body[2:-2]
    # inner: if card == nil ... end / local failures / for ... end / if #failures ... end
    assert inner[0] == T * 4 + "if card == nil then"
    fi = inner.index(T * 4 + "local failures: { string } = {}")
    tail = inner.index(T * 4 + "if #failures > 0 then")
    assert inner[tail + 1] == T * 5 + "t.fail(table.concat(failures, \"; \"))" and inner[tail + 2] == T * 4 + "end", inner[tail:]
    loop = inner[fi + 1 : tail]
    out = [body[0]]
    out += [T * 3 + c for c in comment]
    out.append(T * 3 + "local failures: { string } = {}")
    out.append(T * 3 + "for _, template in hudTemplates() do")
    out.append(T + body[1])
    out += [T + l for l in inner[:fi]]
    for l in loop:
        if l.strip() == "local where = sizeKey(size)":
            l = l.replace("local where = sizeKey(size)", "local where = template.Name .. \" \" .. sizeKey(size)")
        out.append(T + l if l != "" else l)
    out.append(T * 4 + "end, template)")
    out.append(T * 3 + "end")
    out.append(T * 3 + "if #failures > 0 then")
    out.append(T * 4 + "t.fail(table.concat(failures, \"; \"))")
    out.append(T * 3 + "end")
    out.append(body[-1])
    new = "\n".join(out) + "\n"
    assert new.count("template.Name") == 1, new.count("template.Name")
    return {"old_string": old, "new_string": new}


edits.append(loop_case(536, 576, "withTouchHud", None, [
    "-- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: the live one, and the Final draft before",
    "-- its swap or the parked Trythis one after it)",
]))

def ind(text: str) -> str:
    return "".join((T + l if l.strip() != "" else l) for l in text.splitlines(True))


# E6 withLiveTouchHud: the template parameter, the round store and stepFinal on a Final template, its parts
old = ind(
    "local function withLiveTouchHud(body: (card: GuiObject?, parts: { [string]: GuiObject }, place: ((Vector2) -> ())?) -> ())\n"
    + T + "local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)\n"
    + T + "local live = if templates ~= nil then templates:FindFirstChild(LIVE_HUD_NAME) else nil\n"
)
assert src.count(old) == 1
edits.append({
    "old_string": old,
    "new_string": ind(
        "-- (2026-10-21, FinalGameplayHUD) `template` is the copy's source (default: the live one); on a Final template the binder\n"
        "-- runs on a round's data (stepFinal) and the Final parts count as drawn (addFinalParts)\n"
        "local function withLiveTouchHud(body: (card: GuiObject?, parts: { [string]: GuiObject }, place: ((Vector2) -> ())?) -> (), template: ScreenGui?)\n"
        + T + "local templates = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)\n"
        + T + "local live = template or (if templates ~= nil then templates:FindFirstChild(LIVE_HUD_NAME) else nil)\n"
    ),
})
old = ind(
    T + "local gui = ScreenCloner.CloneScreen(live, host)\n"
    + T + "local store = HudStore.new()\n"
)
assert src.count(old) == 1
edits.append({
    "old_string": old,
    "new_string": ind(
        T + "local gui = ScreenCloner.CloneScreen(live, host)\n"
        + T + "local isFinal = gui:GetAttribute(\"Design\") == \"Final\"\n"
        + T + "local store = if isFinal then roundStore() else HudStore.new()\n"
    ),
})
old = ind(
    T * 2 + "touchSlots = HudNew.TouchSlots\n"
    + T * 2 + "hud = HudNew.new({ Gui = gui, Store = store })\n"
    + T * 2 + "if hud ~= nil then\n"
    + T * 3 + "hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false })\n"
    + T * 2 + "end\n"
)
assert src.count(old) == 1
edits.append({
    "old_string": old,
    "new_string": ind(
        T * 2 + "touchSlots = HudNew.TouchSlots\n"
        + T * 2 + "if isFinal then\n"
        + T * 3 + "hud = stepFinal(gui, store, screen) -- (2026-10-21) its Final parts' phone layout too\n"
        + T * 2 + "else\n"
        + T * 3 + "hud = HudNew.new({ Gui = gui, Store = store })\n"
        + T * 3 + "if hud ~= nil then\n"
        + T * 4 + "hud:Step(frame, { Visible = true, MapOpen = false, BoardOpen = false })\n"
        + T * 3 + "end\n"
        + T * 2 + "end\n"
    ),
})
old = ind(
    T * 4 + "end\n"
    + T * 3 + "end\n"
    + T * 2 + "end\n"
    + T + "end\n"
    + T + "local ok, problem = pcall(function(): string?\n"
    + T * 2 + "body(card, parts, place)\n"
)
assert src.count(old) == 1, src.count(old)
edits.append({
    "old_string": old,
    "new_string": ind(
        T * 4 + "end\n"
        + T * 3 + "end\n"
        + T * 2 + "end\n"
        + T * 2 + "if isFinal and hud ~= nil then\n"
        + T * 3 + "addFinalParts(root, parts) -- (2026-10-21)\n"
        + T * 2 + "end\n"
        + T + "end\n"
        + T + "local ok, problem = pcall(function(): string?\n"
        + T * 2 + "body(card, parts, place)\n"
    ),
})
old = ind(
    T + "if hud ~= nil then\n"
    + T * 2 + "hud:Destroy()\n"
    + T + "end\n"
    + T + "screen:Destroy()\n"
)
assert src.count(old) == 1
edits.append({
    "old_string": old,
    "new_string": ind(
        T + "if hud ~= nil then\n"
        + T * 2 + "pcall(hud.Destroy, hud) -- (2026-10-21) addFinalParts may have dropped pieces it holds\n"
        + T + "end\n"
        + T + "screen:Destroy()\n"
    ),
})

edits.append(loop_case(774, 825, "withLiveTouchHud", None, [
    "-- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates)",
]))

# the loop_case edits must be applied in file order after the earlier ones; apply_edits checks uniqueness
json.dump(edits, open("tools/edits_touchlayout.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
