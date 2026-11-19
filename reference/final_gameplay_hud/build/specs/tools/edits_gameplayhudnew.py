import json
T = "\t"
edits = [
    {
        "old_string": "-- own spec is Hud/GameplayHUDCards). (2026-10-19, the user's fixes) the Trythis roster rows' RosterScale (rosterScale).\n",
        "new_string": "-- own spec is Hud/GameplayHUDCards). (2026-10-19, the user's fixes) the Trythis roster rows' RosterScale (rosterScale).\n"
        "-- (2026-10-21, reference/final_gameplay_hud/build/specs/CHANGES.md) once the Final template (Design = \"Final\") is live,\n"
        "-- the Trythis cases test the parked Drafts.GameplayHUDScreen_TrythisCards (the rollback); the Final template's own spec\n"
        "-- is Hud/FinalHud.\n",
    },
    {
        "old_string": "-- (2026-10-19) the Trythis template: the live one once it says Design = \"Trythis\", else the draft\n"
        "local function trythisTemplate(): ScreenGui?\n"
        + T + "local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)\n"
        + T + "local live = if folder ~= nil then folder:FindFirstChild(\"GameplayHUDScreen\") else nil\n"
        + T + "if live ~= nil and live:IsA(\"ScreenGui\") and live:GetAttribute(\"Design\") == \"Trythis\" then\n"
        + T + T + "return live\n"
        + T + "end\n"
        + T + "local ui = StarterGui:FindFirstChild(\"UI\")\n"
        + T + "local drafts = if ui ~= nil then ui:FindFirstChild(\"Drafts\") else nil\n"
        + T + "local draft = if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_Trythis\") else nil\n"
        + T + "return if draft ~= nil and draft:IsA(\"ScreenGui\") then draft else nil\n"
        "end\n",
        "new_string": "-- (2026-10-19) the Trythis template: the live one once it says Design = \"Trythis\", else the draft\n"
        "-- (2026-10-21, FinalGameplayHUD) after the Final swap: the parked Drafts.GameplayHUDScreen_TrythisCards (the rollback)\n"
        "local function trythisTemplate(): ScreenGui?\n"
        + T + "local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)\n"
        + T + "local live = if folder ~= nil then folder:FindFirstChild(\"GameplayHUDScreen\") else nil\n"
        + T + "if live ~= nil and live:IsA(\"ScreenGui\") and live:GetAttribute(\"Design\") == \"Trythis\" then\n"
        + T + T + "return live\n"
        + T + "end\n"
        + T + "local ui = StarterGui:FindFirstChild(\"UI\")\n"
        + T + "local drafts = if ui ~= nil then ui:FindFirstChild(\"Drafts\") else nil\n"
        + T + "for _, name in { \"GameplayHUDScreen_TrythisCards\", \"GameplayHUDScreen_Trythis\" } do\n"
        + T + T + "local draft = if drafts ~= nil then drafts:FindFirstChild(name) else nil\n"
        + T + T + "if draft ~= nil and draft:IsA(\"ScreenGui\") and draft:GetAttribute(\"Design\") == \"Trythis\" then\n"
        + T + T + T + "return draft\n"
        + T + T + "end\n"
        + T + "end\n"
        + T + "return nil\n"
        "end\n",
    },
    {
        "old_string": "t.fail(\"no Trythis template (StarterGui.UI.Drafts.GameplayHUDScreen_Trythis)\")",
        "new_string": "t.fail(\"no Trythis template (live, else StarterGui.UI.Drafts.GameplayHUDScreen_TrythisCards after the Final swap)\")",
    },
]
json.dump(edits, open("tools/edits_gameplayhudnew.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
