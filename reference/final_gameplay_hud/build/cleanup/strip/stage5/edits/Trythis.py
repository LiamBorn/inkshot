# (stage 5, 2026-10-29) GameplayHUDNew.Trythis: the full Trythis top bar out (the Top.TimerPill clock, the score pills,
# the meter + tick, the player card rows, the Leading / LeadingR badges, KillFeed's LeadInset), with the pure helpers,
# records, fields, binding, steps, Reset bits and numbers only it used. Kept, byte-identical: the round map (stepMap),
# the key hints (their binding, held, stepKeys, _press, Refused), strokeText (Final's clock outline) and the shared
# motion helpers. Every template now gets what the MapAndKeys mode bound on Final. Notes: strip/stage5/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Trythis"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """A doc block: "»" = a tab (T() can't keep a tab followed by 4+ spaces)."""
    return text.replace("»", "\t")


HEADER = D("""--[[
»GameplayHUDNew.Trythis (2026-10-19; plan reference/gameplay_hud_trythis/PLAN.md, build record
»reference/gameplay_hud_trythis/build/lead/CHANGES.md) — the round map card and the key hints of the Figma Trythis HUD.
»GameplayHUDNew makes one and steps it on a GameplayHUDScreen template with Design = "Final" (the live HUD, where
»GameplayHUDNew.Final draws the clock, the Points splats and the top 10) or Design = "Trythis". Every pose is a function
»of time stamps (frame-stepped, no TweenService), as the rest of the HUD.
»(2026-10-29, old HUD cleanup stage 5: reference/final_gameplay_hud/build/cleanup/strip/stage5/NOTES.md) The Trythis
»top bar is gone: the Top.TimerPill clock (T1 / T2), the Top.AllyScore / EnemyScore pills and the Top.Meter tug-of-war
»with its Tick (T1 / T3, D1 A), the Top.Ally / Enemy player cards (D3-D6, T5-T9, RosterScale) and the Leading /
»LeadingR badges (T4, D7: KillFeed's LeadInset). Only the deleted Design = "Trythis" templates had them
»(build/cleanup/backup/templates). On one, GameplayHUDNew hides them at bind and this binds the round map and the key
»hints exactly as on Final: what its MapAndKeys mode bound since 2026-10-21 is now all it binds (ctx.MapAndKeys is no
»longer read).

»Parts (under the clone's Screen; build/lead/template_trythis.lua):
""") + L(30, 39) + D("""»  Trythis.new(ctx) -> Trythis   (2026-10-29) never nil: a part the template lacks is left out
""") + L(41, 42) + D("""»  :Reset() / :Inspect() / :Destroy()   (2026-10-29) Inspect's CardCount / BadgeCount stay, always 0
»Pure (specs): Trythis.strokeText (Final's clock outline too), pop, bump, shake, sweep, spring
]]
""")

# the numbers: the top bar's colours, design px, timings and roster scale go; the map's and the keys' stay
NUMBERS = L(53, 55) + L(57, 57) + L(59, 59) + T("""-- (2026-10-29, old HUD cleanup stage 5) the top bar's colours and numbers went with it: YELLOW, CARD_GREY, the design
-- px its motion was written in (TOP_W / TOP_H, ROW_W / ROW_H, PILL_H, TIME_H, LEAD_H), EnemyHpWindow, TrailHold /
-- TrailRate, LeadInset, TopAt, LeadAt and the card rows' RosterScale / RosterRoom / RosterRate. CLOCK_RED stays: the G
-- cap's refused flash

""") + L(72, 73) + L(75, 76) + L(85, 86)

# new(): the top bar is no longer bound; the round map and the key hints (L(879, 953), unchanged) on every template
NEW_HEAD = T("""-- (2026-10-29, old HUD cleanup stage 5) bindCard, bindBadge and placeBadge went with the top bar's cards and badges.
-- Every template now gets the round map and the key hints only (Final's MapAndKeys mode since 2026-10-21;
-- ctx.MapAndKeys is no longer read); GameplayHUDNew hides the top bar and the Leading! badges on a Design = "Trythis"
-- template. Never nil: a part the template lacks is left out
function Trythis.new(ctx: Context): Trythis
""") + L(726, 726) + L(732, 734) + L(736, 737) + L(780, 809)

# Step: the map and the keys (on Final the other four stages were skipped: no Top)
STEP = L(1819, 1823) + T("""    -- (2026-10-29, old HUD cleanup stage 5) the round map and the key hints; the clock / scores / cards / leading
    -- stages went with the top bar (on Final they never ran: its MapAndKeys mode)
""") + L(1826, 1826) + L(1834, 1836) + L(1841, 1846)

RESET = T("""function Trythis.Reset(self: Trythis)
    -- (2026-10-29, old HUD cleanup stage 5) the top bar's resets (its cards, pills, badges, leader, meter share, clock
    -- and fill paints) went with it
""") + L(1866, 1868) + L(1870, 1870)

INSPECT = L(1872, 1873) + T("""    -- (2026-10-29, old HUD cleanup stage 5) no top bar: no player cards and no Leading! badges (the counts stay, 0:
    -- readers such as Hud/FinalHud check them)
    out.CardCount = 0
    out.BadgeCount = 0
""") + L(1876, 1879)

EDITS = [
    # the header: what the module is now + the dated paragraph
    ("replace", L(2, 46), HEADER),
    # YELLOW / CARD_GREY, the design px, EnemyHpWindow / TrailHold / TrailRate / LeadInset / TopAt / LeadAt, the roster's
    # RosterScale / RosterRoom / RosterRate
    ("replace", L(53, 86), NUMBERS),
    # Context: what is no longer read (the type body stays as GameplayHUDNew fills it)
    ("replace", L(90, 90), T("""-- (2026-10-29, old HUD cleanup stage 5) Store, Lib's Ui / TimerModel / KillBarModel / Remaining and MapAndKeys are no
-- longer read (the top bar's, and the switch away from it); GameplayHUDNew still passes them
""") + L(90, 90)),
    # land / dry (Leading!), share / leadSide / fillSpan (the meter, the badges), clockSplit (the clock)
    ("replace", L(166, 217), T("""-- (2026-10-29, old HUD cleanup stage 5) land / dry (the Leading! badges' InkSplat), share / leadSide / fillSpan (the
-- meter and the badges), clockSplit (the clock's digit roll) and rosterScale (the card rows) went with the top bar

""")),
    # rosterScale (its comment sat between the spring's comment and the spring)
    ("replace", L(242, 251), ""),
    # setRot (the clock icon, the cards, the badges)
    ("replace", L(302, 306), ""),
    # setColor, inkParts, paint, lighten (the cards, the badges, the meter's fills)
    ("replace", L(357, 384), T("""-- (2026-10-29, old HUD cleanup stage 5) setRot, setColor, inkParts, paint and lighten went with the top bar (its clock
-- icon, player cards, badges and meter fills)
""")),
    # the Card and Badge records
    ("replace", L(448, 510), T("""-- (2026-10-29, old HUD cleanup stage 5) the Card (a top-bar player card) and Badge (Leading!) records went with the
-- top bar

""")),
    # Fields: _store and the top bar's (_top ... _feed)
    ("replace", L(541, 617), L(541, 543) + L(545, 546) + L(589, 617)),
    # bindCard, bindBadge, placeBadge; new() without the top bar
    ("replace", L(625, 878), NEW_HEAD),
    # sides, clockLabels, stepClock, teamScore, fillGradient, stepScores, cardInk, stepCards, stepLead
    ("replace", L(970, 1525), T("""-- (2026-10-29, old HUD cleanup stage 5) the top bar's steps went with it: sides, clockLabels / stepClock (T1 / T2),
-- teamScore / fillGradient / stepScores (the score pills, the meter and its tick: T1 / T3), cardInk / stepCards (the
-- player cards: T5-T9) and stepLead (Leading!: T4, KillFeed's LeadInset)

""")),
    ("replace", L(1819, 1846), STEP),
    ("replace", L(1848, 1870), RESET),
    ("replace", L(1872, 1879), INSPECT),
]
