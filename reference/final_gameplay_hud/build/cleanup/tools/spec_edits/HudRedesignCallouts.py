import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Hud.HudRedesignCallouts.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(17, 17), L(17, 17) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 / HUDNew / Trythis templates, the redesign
-- draft and the GameplayHUDNew import are gone: the V1 kit cases (call-outs, countdown and pill on the V1 parts, the
-- V1 AbilityBar, the Redesign gate) and the team call-out cases (they only ran on the parked Trythis template; Final
-- shows team call-outs on its announcement plate) went with them. The GameplayHUDNew cases run on the live template.
""")),
    ("replace", C["V1_REQ"], ""),
    ("replace", "local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)\n", ""),
    # used only by the dropped V1 kit cases
    ("replace", "local HudMotion = require(MatchHudFolder.HudMotion)\n", ""),
    ("replace", "local PANEL = InkSplat.Presets.Panel\n", ""),
    ("replace", "local WHITE = Color3.new(1, 1, 1)\n", ""),
    ("replace", 'local INK = Color3.fromHex("#ff8a14") -- the player\'s ink (Tangerine)\n', ""),
    # template lookups: the live one only
    ("replace", L(45, 98), T("""-- (2026-10-16) The new HUD and where it came from, or nil and why there is none. (2026-10-28, old HUD cleanup) the live
-- template only: the parked HUDNew template and the GameplayHUDNew import are gone.
local function hudNewTemplate(): (ScreenGui?, string)
    local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
    if folder == nil then
        return nil, "no UI templates folder"
    end
    local live = folder:FindFirstChild("GameplayHUDScreen")
    if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" then
        return live, "GameplayHUDScreen"
    end
    return nil, "the live GameplayHUDScreen is not a GameplayHUDNew layout"
end

""")),
    # helpers only the V1 kit cases used
    ("replace", L(124, 154), ""),
    ("replace", L(156, 169), ""),
    ("drop_describe", "HudCallouts on the kit"),
    ("drop_describe", "AbilityBar on the kit"),
    ("drop_describe", "the Redesign gate"),
    ("replace", L(659, 665), ""),
    ("drop_call", "itCallout", "TeamCallout: 'Magenta' stamps in its ink over a slime blob, 'Took Your Flag!' slides in 70 px; one centred line; 2.6 s, then it drips away"),
    ("drop_call", "bare:it", "TeamCallout on a call-out with a Label (the parked templates): the whole line in the Label, today's motion"),
    # it ran after a team call-out on the parked Trythis template; Final shows no team call-out here (preview 10-28)
    ("drop_call", "itCallout", "the other call-outs show in Rest alone, centred, without the blob: '1 Minute Left!', QUEST COMPLETE!"),
]
