PATH = "ServerStorage.Tests.CrossPlatform.TouchLayout.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(22, 24), L(22, 24) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked HUD templates and the drafts are gone: the
-- touch-HUD checks run on the live template only.
""")),
    ("replace", L(165, 191), T("""-- (2026-10-21) the match HUD templates the touch-HUD checks run on. (2026-10-28, old HUD cleanup) the live one only: the
-- parked Trythis / FinalV1 templates and the Final draft are gone (reference/final_gameplay_hud/build/cleanup).
local function hudTemplates(): { ScreenGui }
    local list: { ScreenGui } = {}
    local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
    local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
    if live ~= nil and live:IsA("ScreenGui") then
        table.insert(list, live)
    end
    return list
end
""")),
    ("replace", T("""            -- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: the live one, and the Final draft before
            -- its swap or the parked Trythis one after it)
"""), T("""            -- (2026-10-21, FinalGameplayHUD) on every match HUD template (hudTemplates: since 2026-10-28 the live one only)
""")),
]
