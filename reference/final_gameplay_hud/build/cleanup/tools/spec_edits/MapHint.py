PATH = "ServerStorage.Tests.SuperJump.Map.MapHint.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(16, 16), L(16, 16) + T("""    (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked HUD templates and the drafts are gone: the
    loadout check runs on the live template only (the Group 311 stage map backup stays in Drafts).
""")),
    ("replace", L(109, 127), T("""-- (2026-10-21, FinalGameplayHUD) the match HUD templates the loadout check runs on. (2026-10-28, old HUD cleanup) the live
-- one only: the parked Trythis template and the Final draft are gone.
local function hudTemplates(): { ScreenGui }
    local list: { ScreenGui } = {}
    local live = template("GameplayHUDScreen")
    if live ~= nil then
        table.insert(list, live)
    end
    return list
end
""")),
    ("replace", T("""            -- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: the live one, and the Final draft
            -- before its swap or the parked Trythis one after it)
"""), T("""            -- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: since 2026-10-28 the live one only)
""")),
]
