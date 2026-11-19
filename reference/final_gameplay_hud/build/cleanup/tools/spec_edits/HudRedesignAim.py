import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Hud.HudRedesignAim.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(9, 9), L(9, 9) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD and the redesign draft are gone: the
-- checks run on the live template; the cases that only drew V1 parts (HealthBar's HP number and low-health edges,
-- the weapon plate's idle guns and switch, the Grenade shortcut, the key pills, the V1 match-start poses) went with it.
""")),
    ("replace", C["V1_REQ"], ""),
    # only the dropped V1 cases used these
    ("replace", L(38, 41), ""),
    ("replace", L(43, 69), T("""-- The redesign template (and where it was found), or nil and why there is none. (2026-10-28, old HUD cleanup) the live
-- one only: the parked V1 HUD and the redesign draft are gone.
local function redesignTemplate(): (ScreenGui?, string)
    local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
    local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
    if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
        return live, "the live GameplayHUDScreen"
    end
    return nil, "no redesign template: the live GameplayHUDScreen has no Redesign = true"
end
""")),
    ("drop_call", "test", "flashes the HP number red and pops it x1.12 on a hit, then gives it back its look"),
    ("drop_call", "test", "shows the low-health edges at 25 % (pulsing, deeper as it drops) and hides them at 60 % and when splatted"),
    ("drop_call", "test", "draws the guns not in hand white at 62 % over a darker shadow (grey at 35 % without Redesign)"),
    ("drop_call", "test", "on a gun switch: one shine across the plate, the name stamps from x1.3, the slot's key flashes yellow"),
    ("drop_call", "test", "greys Grenade out while the ink can't pay for a grenade and pops it back when it can"),
    ("drop_call", "test", "keeps each key pill over its label: a longer Lobby label widens it to the left, its right end stays"),
    ("drop_call", "test", "lands its parts at match start: the health bar pours in counting up, the gun list slides in, the reticle last"),
]
