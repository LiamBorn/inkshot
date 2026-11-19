import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Hud.HudCues.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(9, 10), L(9, 9) + T("""-- (Design = "Final": the draft before its swap, live after it) and the parked Drafts.GameplayHUDScreen_TrythisCards.
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked and draft HUD templates are gone: every check
-- reads the live template.
""")),
    ("replace", C["V1_REQ"], ""),
    ("replace", L(174, 183), T("""-- The redesigned gameplay screen: the live one when it has Redesign (nil otherwise; no redesign draft or parked V1 HUD
-- since the 2026-10-28 cleanup).
local function redesignTemplate(folder: Instance): ScreenGui?
    local live = folder:FindFirstChild(HUD)
    if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
        return live
    end
    return nil
end
""")),
    ("replace", L(466, 521), T("""        t.it("finds every cap on the live gameplay screen", function()
            local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
            t.expect(folder).never.toBeNil()
            if folder == nil then
                return
            end
            -- (2026-10-28, old HUD cleanup) the live template only: the parked HUDNew / GameplayNew / Trythis templates and
            -- the drafts are gone. The Final template keeps the Trythis key hints (Settings / Leaderboard / Grenade / Lobby)
            -- and the round map's M cap.
            local TRYTHIS = { ["KeyBar.SettingsBtn.Keycap"] = true, ["KeyBar.BoardBtn.Keycap"] = true, ["KeyBar.GrenadeBtn.Keycap"] = true, ["KeyBar.LobbyBtn.Keycap"] = true }
            local template = folder:FindFirstChild(HUD)
            local root = if template ~= nil then template:FindFirstChild("Screen") else nil
            t.expect(root).never.toBeNil()
            if root == nil then
                return
            end
            t.expect((template :: Instance):GetAttribute("Design")).toBe("Final")
            for _, spec in HudKeycaps.Caps do
                if not (spec.Action == "Map" or TRYTHIS[spec.Path] == true) then
                    continue
                end
                local node: Instance? = root
                for name in string.gmatch(spec.Path, "[^%.]+") do
                    node = if node ~= nil then node:FindFirstChild(name) else nil
                end
                t.expect(node ~= nil and node:IsA("GuiObject")).toBe(true)
            end
""")),
]
