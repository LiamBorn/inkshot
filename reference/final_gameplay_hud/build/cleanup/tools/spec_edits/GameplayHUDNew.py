PATH = "ServerStorage.Tests.Hud.GameplayHUDNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

# Cases of the "GameplayHUDNew" describe that only drew the HUDNew design's own parts: they fail on the live (Final)
# template, which is what template() returns now (filled in after the read-only preview run).
GONE_BASE = [
    "has the Figma parts and the live parts the other binders read; every anchor at 0.5, 0.5",
    "at 1920 x 1080 the live parts clear the new ones (kill feed under the pink roster, map above the HP bar)",
    "draws the round: clock red in the last 10 s, 5 + 5 cards by team rank in the team inks, Points, Leading!",
    "the coin feed (live amounts), the HP bar's trail, the key hints per device and every button",
]

EDITS = [
    ("replace", L(16, 16), L(16, 16) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked HUDNew / Trythis / GameplayNew templates are
-- gone: the "GameplayHUDNew" cases run on the live template (Layout = "GameplayHUDNew", Design = "Final"), the ones that
-- only drew the HUDNew design's own parts and every Trythis-template case went with them (the Trythis pure helpers
-- stay: Final runs Trythis in its MapAndKeys mode).
""")),
    ("replace", L(50, 80), T("""-- (2026-10-19) the GameplayHUDNew template. (2026-10-28, old HUD cleanup) the live one (Layout = "GameplayHUDNew"; it
-- says Design = "Final"): the parked HUDNew and Trythis templates are gone.
local function template(): ScreenGui?
    local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
    local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
    if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" then
        return live
    end
    return nil
end
""")),
    # Leading!'s spot and the overlap test: only the dropped HUDNew-design cases used them
    ("replace", L(98, 123), ""),
    # the Trythis template's rig (only its cases used it, with world10 / worldTeams / stepT)
    ("replace", L(197, 276), ""),
    ("replace", 't.fail("no GameplayHUDNew template (live or Drafts.GameplayHUDScreen_HUDNew)")',
        't.fail("no GameplayHUDNew template (the live GameplayHUDScreen is not a GameplayHUDNew layout)")'),
    # retargeted: what's left behind on Destroy is checked on the live template; the parked GameplayNew half went
    ("replace", 't.it("leaves nothing behind and binds nothing on the parked GameplayNew template", function()',
        't.it("leaves nothing behind", function()'),
    ("replace", T("""            r.Host:Destroy()
            -- the GameplayNew binder doesn't take the new template, and this one doesn't take the old
            local ui = StarterGui:FindFirstChild("UI")
            local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
            local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") else nil
            local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
            local old = if parked ~= nil then parked elseif live ~= nil and live:GetAttribute("Layout") == "GameplayNew" then live else nil
            if old ~= nil then
                local host = Instance.new("Folder")
                local gui = ScreenCloner.CloneScreen(old :: ScreenGui, host)
                t.expect(HudNew.new({ Gui = gui, Store = world() })).toBeNil()
                host:Destroy()
            end
        end)
"""), T("""            r.Host:Destroy()
        end)
""")),
    # the Trythis describe keeps only the module's pure helpers
    ("replace", T("""    -- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) the Figma Trythis top bar, Leading! badges,
    -- round map and key hints (GameplayHUDNew.Trythis) on the Design = "Trythis" template
    t.describe("GameplayHUDNew on the Trythis template", function()
"""), T("""    -- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) GameplayHUDNew.Trythis. (2026-10-28) only its pure
    -- helpers: the Trythis template is gone (Final runs Trythis in its MapAndKeys mode: Hud/FinalHud)
    t.describe("GameplayHUDNew.Trythis (pure)", function()
""")),
    ("drop_case", "has the Trythis parts, the kept live parts and the part switches; Layout stays GameplayHUDNew"),
    ("drop_case", "at 1920 x 1080 the round map sits on the HP bar, the hints fill the corner, the badges mirror around the meter"),
    ("drop_case", "draws a 10 v 10 round: cards by rank (#1 by the middle), yours yellow, the clock, the tug-of-war, Leading!"),
    ("drop_case", "splatted grey + X, enemy HP real for 4 s, the respawn; the G cap refills; gamepad folds; the map flies; L refused"),
    ("drop_case", "leaves nothing behind; the parked GameplayHUDNew template binds no Trythis parts"),
    ("drop_case", "(user 2026-10-19) the roster rows grow from their inner top corners: rosterScale x1.4 for 5 v 5, x1.122 for 10 v 10, easing when the teams grow"),
] + [("drop_case", title) for title in GONE_BASE]
