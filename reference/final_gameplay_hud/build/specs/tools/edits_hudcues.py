import json
T = "\t"
I3 = T * 3
I4 = T * 4
I5 = T * 5
edits = [
    {
        "old_string": "-- script-free copies of the authored screens (the redesign draft until it is live). The place is only read.\n",
        "new_string": "-- script-free copies of the authored screens (the redesign draft until it is live). The place is only read.\n"
        "-- (2026-10-21, reference/final_gameplay_hud/build/specs/CHANGES.md) the caps are also found on the Final template\n"
        "-- (Design = \"Final\": the draft before its swap, live after it) and the parked Drafts.GameplayHUDScreen_TrythisCards.\n",
    },
    {
        "old_string": I3 + "-- (2026-10-19) and the Trythis template (Design = \"Trythis\": the draft before its swap, live after it)\n"
        + I3 + "local extra = {\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_HUDNew\") else nil,\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_GameplayNew\") else nil,\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_Trythis\") else nil,\n"
        + I3 + "}\n",
        "new_string": I3 + "-- (2026-10-19) and the Trythis template (Design = \"Trythis\": the draft before its swap, live after it)\n"
        + I3 + "-- (2026-10-21, FinalGameplayHUD) and the Final template (Design = \"Final\": the draft before its swap, live after it;\n"
        + I3 + "-- the Trythis one is then parked as Drafts.GameplayHUDScreen_TrythisCards)\n"
        + I3 + "local extra = {\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_HUDNew\") else nil,\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_GameplayNew\") else nil,\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_Trythis\") else nil,\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_TrythisCards\") else nil,\n"
        + I4 + "if drafts ~= nil then drafts:FindFirstChild(\"GameplayHUDScreen_Final\") else nil,\n"
        + I3 + "}\n",
    },
    {
        "old_string": "for _, template in { folder:FindFirstChild(HUD), redesignTemplate(folder), extra[1], extra[2], extra[3] } :: { Instance? } do\n",
        "new_string": "for _, template in { folder:FindFirstChild(HUD), redesignTemplate(folder), extra[1], extra[2], extra[3], extra[4], extra[5] } :: { Instance? } do\n",
    },
    {
        "old_string": I4 + "local trythis = (template :: Instance):GetAttribute(\"Design\") == \"Trythis\"\n",
        "new_string": I4 + "-- (2026-10-21) the Final template keeps the Trythis key hints and the round map's M cap\n"
        + I4 + "local design = (template :: Instance):GetAttribute(\"Design\")\n"
        + I4 + "local trythis = design == \"Trythis\" or design == \"Final\"\n",
    },
]
json.dump(edits, open("tools/edits_hudcues.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
