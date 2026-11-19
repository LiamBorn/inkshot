import json
T = "\t"
src = open("before/Hud.HudRedesignCallouts.spec.lua", encoding="utf-8", newline="").read()
edits = []


def edit(old: str, new: str):
    assert src.count(old) == 1, (src.count(old), old[:80])
    edits.append({"old_string": old, "new_string": new})


# header
edit(
    "-- template); the parked templates keep today's behaviour.\n",
    "-- template); the parked templates keep today's behaviour.\n"
    "-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/specs/CHANGES.md) on a Design = \"Final\" template\n"
    "-- HudCallouts:TeamCallout shows nothing (the announcement plate shows the CTF flag lines; Hud/FinalAnnounce covers\n"
    "-- that), so the two team call-out cases run on the parked Drafts.GameplayHUDScreen_TrythisCards once Final is live.\n",
)
# the team call-out template, after hudNewTemplate()
edit(
    T + "return nil, \"no GameplayHUDNew template yet (GameplayHUDScreen, Drafts.GameplayHUDScreen_HUDNew, Drafts.GameplayHUDNewScreen_Import)\"\n"
    "end\n",
    T + "return nil, \"no GameplayHUDNew template yet (GameplayHUDScreen, Drafts.GameplayHUDScreen_HUDNew, Drafts.GameplayHUDNewScreen_Import)\"\n"
    "end\n"
    "\n"
    "-- (2026-10-21, FinalGameplayHUD) The new HUD with team call-outs: hudNewTemplate's, unless that is the Final template\n"
    "-- (TeamCallout shows nothing there), then the parked Drafts.GameplayHUDScreen_TrythisCards.\n"
    "local function teamCalloutTemplate(): (ScreenGui?, string)\n"
    + T + "local template, why = hudNewTemplate()\n"
    + T + "if template == nil or template:GetAttribute(\"Design\") ~= \"Final\" then\n"
    + T + T + "return template, why\n"
    + T + "end\n"
    + T + "local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)\n"
    + T + "local drafts = if folder ~= nil then folder:FindFirstChild(\"Drafts\") else nil\n"
    + T + "local parked = if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_TrythisCards\") else nil\n"
    + T + "if parked ~= nil and parked:IsA(\"ScreenGui\") and parked:GetAttribute(\"Design\") == \"Trythis\" then\n"
    + T + T + "return parked, \"Drafts.GameplayHUDScreen_TrythisCards\"\n"
    + T + "end\n"
    + T + "return nil, \"the live HUD is the Final template (no team call-outs) and Drafts.GameplayHUDScreen_TrythisCards is missing\"\n"
    "end\n",
)
# itCallout beside itNew
edit(
    T + "local newTemplate, newWhy = hudNewTemplate()\n"
    + T + "local itNew: (string, () -> ()) -> () = if newTemplate ~= nil\n"
    + T + T + "then t.it\n"
    + T + T + "else function(name: string, _body: () -> ())\n"
    + T + T + T + "t.skip(name .. \" [skipped: \" .. newWhy .. \"]\", function() end)\n"
    + T + T + "end\n",
    T + "local newTemplate, newWhy = hudNewTemplate()\n"
    + T + "local itNew: (string, () -> ()) -> () = if newTemplate ~= nil\n"
    + T + T + "then t.it\n"
    + T + T + "else function(name: string, _body: () -> ())\n"
    + T + T + T + "t.skip(name .. \" [skipped: \" .. newWhy .. \"]\", function() end)\n"
    + T + T + "end\n"
    + T + "-- (2026-10-21) the team call-out cases: a template whose call-out takes team words (teamCalloutTemplate)\n"
    + T + "local calloutTemplate, calloutWhy = teamCalloutTemplate()\n"
    + T + "local itCallout: (string, () -> ()) -> () = if calloutTemplate ~= nil\n"
    + T + T + "then t.it\n"
    + T + T + "else function(name: string, _body: () -> ())\n"
    + T + T + T + "t.skip(name .. \" [skipped: \" .. calloutWhy .. \"]\", function() end)\n"
    + T + T + "end\n",
)
# newCopy takes the source
edit(
    T + "local function newCopy(host: Instance): (ScreenGui, Instance)\n"
    + T + T + "local gui = ScreenCloner.CloneScreen(newTemplate :: ScreenGui, host)\n",
    T + "local function newCopy(host: Instance, source: ScreenGui?): (ScreenGui, Instance)\n"
    + T + T + "local gui = ScreenCloner.CloneScreen((source or newTemplate) :: ScreenGui, host) -- (2026-10-21) source: another template\n",
)
# the two team call-out cases
edit(
    T * 2 + "itNew(\"TeamCallout: 'Magenta' stamps in its ink over a slime blob, 'Took Your Flag!' slides in 70 px; one centred line; 2.6 s, then it drips away\", function()\n"
    + T * 3 + "local host = Instance.new(\"Folder\")\n"
    + T * 3 + "local _, root = newCopy(host)\n",
    T * 2 + "itCallout(\"TeamCallout: 'Magenta' stamps in its ink over a slime blob, 'Took Your Flag!' slides in 70 px; one centred line; 2.6 s, then it drips away\", function()\n"
    + T * 3 + "local host = Instance.new(\"Folder\")\n"
    + T * 3 + "local _, root = newCopy(host, calloutTemplate)\n",
)
edit(
    T * 2 + "itNew(\"the other call-outs show in Rest alone, centred, without the blob: '1 Minute Left!', QUEST COMPLETE!\", function()\n"
    + T * 3 + "local host = Instance.new(\"Folder\")\n"
    + T * 3 + "local _, root = newCopy(host)\n",
    T * 2 + "itCallout(\"the other call-outs show in Rest alone, centred, without the blob: '1 Minute Left!', QUEST COMPLETE!\", function()\n"
    + T * 3 + "local host = Instance.new(\"Folder\")\n"
    + T * 3 + "local _, root = newCopy(host, calloutTemplate)\n",
)
json.dump(edits, open("tools/edits_hudredesigncallouts.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(edits), "edits")
