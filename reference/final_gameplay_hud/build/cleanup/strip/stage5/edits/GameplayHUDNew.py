# (stage 5, 2026-10-29) GameplayHUDNew: the Design = "Trythis" path after Trythis lost its top bar. Trythis still binds
# on Design "Trythis" / "Final" (now always the round map + the key hints: the Trythis.new call is byte-identical); a
# Design = "Trythis" template's top-bar parts and Leading! badges join the bind-time hide list (stage 4's pattern);
# Inspect stops copying the top bar's Time / Cards / Leading (nil on Final before and after). The Final path makes the
# same lookups and writes. Notes: strip/stage5/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """A doc block: "»" = a tab (T() can't keep a tab followed by 4+ spaces)."""
    return text.replace("»", "\t")


HEADER_NOTE = D("""»(2026-10-29, old HUD cleanup stage 5: reference/final_gameplay_hud/build/cleanup/strip/stage5/NOTES.md) Trythis
»keeps only the round map and the key hints (what it bound on Final): the Trythis top bar (Top.TimerPill,
»Top.AllyScore / EnemyScore, Top.Meter / Tick, the Top.Ally / Enemy player cards) and its Leading / LeadingR badges
»are gone. A Design = "Trythis" template binds Trythis for its map and hints as Final does; those parts are hidden at
»bind.
""")

# the bind-time hide list: a Design = "Trythis" template's top bar and badges (Final takes neither branch, as before)
RETIRE_TOP = T("""    if not trythis then
        -- the HUDNew top (its clock, roster and Leading!) and key rows; on Trythis / Final, Trythis binds the KeyBar
        for _, path in { "Top.Score", "Top.Ally", "Top.Enemy", "Leading" } do
            table.insert(retired, path)
        end
        for _, row in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
            table.insert(retired, "KeyBar." .. row)
        end
    elseif not designFinal then
        -- (2026-10-29, old HUD cleanup stage 5) a Design = "Trythis" template: the Trythis top bar (its clock pill,
        -- score pills, meter + tick and player cards) and its Leading! badges; Trythis binds only the map and the hints
        for _, name in { "TimerPill", "AllyScore", "EnemyScore", "Meter", "Tick", "Ally", "Enemy" } do
            table.insert(retired, "Top." .. name)
        end
        table.insert(retired, "Leading")
        table.insert(retired, "LeadingR")
    end
""")

EDITS = [
    # the header: the dated stage-5 paragraph after stage 4's
    ("replace", L(42, 44), L(42, 43) + HEADER_NOTE + L(44, 44)),
    # the missing-module warning: Trythis has no top bar any more
    ("replace", L(612, 612), T("""        warn("[GameplayHUDNew] a Trythis template but no GameplayHUDNew.Trythis module: the round map and the key hints stay still")
""")),
    # the Trythis.new call (byte-identical below it): what it binds now
    ("replace", L(752, 754), L(752, 753) + T("""    -- (2026-10-29, stage 5) and so are the Trythis top bar and badges: Trythis binds the map and the hints on either
    -- design (MapAndKeys is no longer read)
""") + L(754, 754)),
    # the hide list: + a Design = "Trythis" template's top bar and badges
    ("replace", L(822, 830), RETIRE_TOP),
    # Step: what the Trythis binder steps now
    ("replace", L(1325, 1325), T("""    local try = self._try -- (2026-10-19) Trythis: the round map and the key hints (2026-10-29: its top bar went)
""")),
    # Inspect: the top bar's Time / Cards / Leading are gone from Trythis' Inspect (they were nil on Final)
    ("replace", L(1388, 1393), L(1390, 1390) + L(1392, 1392) + T("""        out.KeyCount = t.HintCount -- (2026-10-29, old HUD cleanup stage 5) no Time / Cards / Leading: the top bar went
""")),
]
