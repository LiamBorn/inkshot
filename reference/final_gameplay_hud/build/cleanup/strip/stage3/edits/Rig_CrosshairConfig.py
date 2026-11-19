# (2026-10-28, old HUD cleanup stage 3) CrosshairConfig: the per-class drawings' numbers go; what the Sim and
# NewCrossHair read stays. Line numbers below are the before file's (strip/stage3/before, 21424 B / 1652560242).
PATH = "ReplicatedStorage.Shared.Config.CrosshairConfig"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def doc(*lines):
    """Header lines as written (tabs / spaces kept), each ending in a newline."""
    return "".join(line + "\n" for line in lines)


EDITS = [
    # :3-5 what the config holds now
    ("replace", L(3, 5), doc(
        "\tCrosshairConfig — the crosshair (New: the Figma NewCrossHair), the weapon classes behind its motion (Styles), the",
        "\tsquid-mode tilt and the ink gauge beside it (2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md).",
        "\tDrawn by UIController.MatchHud.Screens.CrosshairRig inside GameplayHUDScreen.Screen.Crosshair.",
    )),
    # :12-15 D23: the soft edge is the charge ticks' now
    ("replace", L(12, 15), doc(
        "\t(2026-10-16, GameplayHUDNew D23: reference/gameplay_hud_new/build/crosshair/CHANGES.md) Every part is pure white with",
        "\tonly a faint soft edge, the reference video's look (Look.Outline at about 26 %, 0.7 px; 2026-10-28: NewCrossHair's",
        "\tcharge ticks, its pictures have the edge baked); the 10-12 navy outline is Look.Navy. On a hit the whole crosshair",
        "\ttakes the hit's colour (HitTint, D22), and ink bubbles rise off the gauge while it refills (Bubbles, D24).",
    )),
    # :27-29 New: no attribute or kill switch; + the stage 3 paragraph
    ("replace", L(27, 29), doc(
        "\tNew: the Figma \"NewCrossHair\" (1308:2), drawn for every gun (D38).",
        "\t(2026-10-28, old HUD cleanup stage 3: reference/final_gameplay_hud/build/cleanup) It is the only crosshair: the six",
        "\tper-class drawings' numbers (Styles' sizes and labels, Motion's switch swing-in and hit-marker ticks,",
        "\tLook.Navy.SniperWidth) and the NewStyle kill switch are gone, and every Crosshair box draws NewCrossHair whatever",
        "\tits CrosshairStyle says (\"New\", \"Rig\" or none; GameplayScreen still builds no rig for \"Classic\"). Styles keeps",
        "\teach class's bloom and kick (the Sim) and the rocket's ring numbers.",
    )),
    # :37-55 Styles: only what the Sim (bloom, kick, Inspect().Arms) and NewCrossHair (rest, kick, sniper, rocket) read
    ("replace", L(37, 55), T("""    -- The six weapon classes (CrosshairRig.styleFor picks one per gun). (2026-10-28, old HUD cleanup stage 3) Their
    -- drawings are gone, every class draws NewCrossHair (New below): only what the Sim and NewCrossHair read is left.
    -- PerDeg: px of bloom per degree of the gun's live spread above its first-shot cone (ReticleState.Spread -
    -- CrosshairRig.minSpread), up to Max (NewCrossHair: + New.Classes Grow at Max); Kick: per shot, decaying at
    -- Motion.KickClose (NewCrossHair: + New.Classes Kick per Kick's worth); Kind: "Brackets" (the sniper) sets its kick
    -- on a shot, closing at Motion.SniperKickClose, and its charge fills NewCrossHair's ring with ticks; "Blast" (the
    -- rocket) re-arms that ring; "Ring" / "Blast" kick a ratio of Radius (Inspect().Arms reads it in px).
    Styles = {
        Rifle = { Kind = "Cross", Kick = 5, PerDeg = 4, Max = 62 },
        SMG = { Kind = "Arcs", Kick = 3, PerDeg = 3.4, Max = 48 },
        Sniper = { Kind = "Brackets", Kick = 62, PerDeg = 0, Max = 0 },
        -- UnloadedAlpha: NewCrossHair's ring while no rocket is loaded; ArmTime: s its ticks take to refill it after one
        Explosive = { Kind = "Blast", Radius = 19, UnloadedAlpha = 0.45, Kick = 0.6, PerDeg = 3, Max = 30, ArmTime = 0.3 },
        Shotgun = { Kind = "Ring", Radius = 30, Kick = 0.24, PerDeg = 3, Max = 40 },
        -- a semi-auto click kicks hard and snaps back
        Pistol = { Kind = "Cross", Kick = 13, PerDeg = 4, Max = 44 },
    },
""")),
    # :94-108 the per-class switch swing-in and the hit-marker ticks
    ("replace", L(94, 109), T("""        -- (2026-10-28, old HUD cleanup stage 3) the per-class switch swing-in (SwitchOut / SwitchOutScale / SwitchIn /
        -- SwitchSpread / SwitchTurn) and hit-marker ticks (HitTicks ... KillTickWidth) went with their drawings:
        -- NewCrossHair's switch is New.Switch and it draws no hit ticks
        -- reload: NewCrossHair's lines at 50 %; done: a "ready" pop of its ring
""")),
    ("replace", L(114, 114), T("""        FullFlash = 0.22, -- s: the sniper's charge ticks' gold flash at full charge
""")),
    # Look: the soft edge is the charge ticks'; the sniper's brackets are gone
    ("replace", L(120, 121), T("""        -- (2026-10-16, D23) the reference video has no outline: a faint soft edge only, so white still reads on white
        -- floors. A dark back layer 0.7 px wider each side, drawn at Soft.Transparency (about 26 %). (2026-10-28)
        -- NewCrossHair's charge ticks; its pictures have their edge baked.
""")),
    ("replace", L(130, 134), T("""        -- SoftEdge off: the 10-12 navy outline (2026-10-28: the charge ticks'; the sniper's 2.8 brackets are gone)
        Navy = {
            Outline = Color3.fromRGB(14, 22, 32), -- the HUD's navy, a little darker
            OutlineWidth = 1.4,
""")),
    ("replace", L(141, 143), T("""    -- (2026-10-16, GameplayHUDNew D22) On the viewer's hits the whole crosshair takes the hit's colour for Hold s, then
    -- eases back over Fade s. A stronger colour (Priority) is never cut short by a weaker hit while it holds. "head" = a
    -- headshot or 60+ damage (MatchHud.heavyHit). (2026-10-28) NewCrossHair draws no hit ticks: the Head gold is what
    -- marks a headshot on the crosshair.
""")),
    ("replace", L(183, 185), T("""        SoftEdge = true, -- false: the 10-12 navy outline (Look.Navy) on the charge ticks
        Bubbles = true, -- false: no recharge bubbles
        HitTint = true, -- false: no hit colour (2026-10-28: NewCrossHair has no tick marks to colour instead)
""")),
    # New: every box; the ticks' pattern no longer refers to the brackets
    ("replace", L(240, 241), T("""    -- NewCrossHair 1308:2), drawn by the rig for EVERY gun (D38; 2026-10-28: on every Crosshair box, the only
    -- crosshair). Design px from the crosshair's centre; the motion numbers are the plan preview's (preview/src/final.js
    -- "NEWCROSSHAIR").
""")),
    ("replace", L(330, 331), T("""        -- H9: the sniper's charge and the rocket's re-arm fill the ring with Count ticks clockwise from the top
        -- (Motion.FullFlash: a gold flash at full charge); a re-armed rocket pops the ring x ArmPop
""")),
]
