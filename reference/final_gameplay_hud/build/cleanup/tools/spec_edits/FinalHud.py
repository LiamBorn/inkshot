PATH = "ServerStorage.Tests.Hud.FinalHud.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(18, 18), L(18, 18) + T("""    (2026-10-28, reference/final_gameplay_hud/build/cleanup) the Final draft and the parked Trythis template are gone:
    the template cases read the live StarterGui.UI.GameplayHUDScreen; the "Trythis template binds no Final parts" case
    went with the parked template.
""")),
    ("replace", L(64, 65), ""),
    ("replace", L(76, 101), T("""-- the Final template: the live one while it says Design = "Final" (nil and why otherwise; no Final draft or parked
-- Trythis template since the 2026-10-28 cleanup)
local function finalTemplate(): (ScreenGui?, string)
    local live = liveHud()
    if live ~= nil and live:GetAttribute("Design") == "Final" then
        return live, "GameplayHUDScreen"
    end
    return nil, "no Final template (the live GameplayHUDScreen does not say Design = \\"Final\\")"
end
""")),
    ("drop_call", "itFinal", "the Trythis template (live before the swap, parked after it) binds no Final parts and keeps its whole top bar"),
]
