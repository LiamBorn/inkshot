# (2026-10-28, old HUD cleanup stage 3) CrosshairRig: the per-class "Rig" crosshairs go; NewCrossHair is the only one.
# Line numbers below are the before file's (strip/stage3/before, 106957 B / 2431458379).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairRig"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def doc(*lines):
    """Header lines as written (tabs / spaces kept), each ending in a newline."""
    return "".join(line + "\n" for line in lines)


EDITS = [
    # :3-48 the header up to the 10-16 switches: what the module draws now
    ("replace", L(3, 48), doc(
        "\tCrosshairRig (2026-10-12, crosshair redesign: reference/crosshair_redesign/PLAN.md) — the crosshair and the ink gauge",
        "\tdrawn inside GameplayHUDScreen.Screen.Crosshair. They replace the Reticle image and the vertical InkTank",
        "\t(GameplayScreen hides those; the template's Crosshair attribute CrosshairStyle = \"Classic\" keeps the old ones and",
        "\tgets no rig).",
        "",
        "\t  * The crosshair is the Figma NewCrossHair for every gun (2026-10-27, below; 2026-10-28: the only one). The gun in",
        "\t    hand picks a class (CrosshairConfig.Styles via styleFor: Rifle, SMG, Sniper, Explosive, Shotgun, Pistol), which",
        "\t    sets its bloom and kick, its rest spread (CrosshairConfig.New.Classes), the sniper's charge ticks and the",
        "\t    rocket's re-arm.",
        "\t  * Bloom from ReticleState.Spread above the gun's first-shot cone; kicks per shot; the enemy-hover red; the lines at",
        "\t    50 % while reloading and a \"ready\" pop of the ring after.",
        "\t  * Squid form (the user's request, measured from their reference video): the whole rig, gauge included, snaps 20",
        "\t    degrees toward the way the player moves (right = clockwise, left = counter-clockwise) in 0.05 s, snaps across on",
        "\t    a direction change, and eases back upright when they pop out (tau 0.075 s). The centre never moves.",
        "\t  * The ink gauge: the ink arc beside it (2026-10-28: the drop over a pill bar is gone); the share (fill) and the",
        "\t    fade come from GameplayScreen's existing gauge logic (SetGauge / SetGaugeAlpha).",
        "",
        "\tDrawing: pictures and Frames placed with Scale of the rig's 200 design-px root (sub-pixel) about the Crosshair box's",
        "\tcentre, the bubbles in px offsets; the tilt is applied to each part's position and Rotation (the root itself never",
        "\trotates). The charge ticks are a pair of Frames, a dark one behind a white one; the native rings are round Frames",
        "\twith UIStrokes. The root's UIScale carries the box's size (AbsoluteSize / 200). Transparencies are only written",
        "\twhile no UiScreens fade owns the screen (Render's `still`).",
        "",
        "\tCrosshairRig.Sim is the pure state (specs step it directly).",
        "\tOwner: crosshair redesign session (2026-10-12).",
        "",
        "\t(2026-10-15, InkShot Settings: reference/settings_inkshot/build/crosshair/CHANGES.md) The player's crosshair settings",
        "\t(SettingsConfig Crosshair*) restyle the crosshair (2026-10-28: NewCrossHair's, its Settings bullet below). A 0 hides",
        "\tthat part; the defaults draw the design exactly. A rig in a running client follows SettingsController by itself",
        "\t(GetValue + Changed); options.Settings gives it another source, or false for none (ApplySettings only: the Settings",
        "\tpanel's CrosshairPreview). The ink gauge keeps its own look.",
        "\tSwitch: attribute UseSettings = false on this module (or on the Crosshair box) = the fixed look.",
        "",
        "\t(2026-10-16, GameplayHUDNew: reference/gameplay_hud_new/build/crosshair/CHANGES.md) The reference video's look and",
        "\tfeedback:",
        "\t  * D23: pure white with only a faint soft edge (CrosshairConfig.Look: a 0.7 px back layer at about 26 %, in place",
        "\t    of the navy outline; 2026-10-28: the charge ticks' back layer, the pictures have their edge baked). The Stroke",
        "\t    Transparency setting maps onto it (edgeTransparency: its default draws the soft edge, 0 stays solid, 1 none).",
        "\t  * D22: on Hit the whole crosshair takes the hit's colour (white / #ffd23f / #ff3b3b, HitTint), holds and eases back;",
        "\t    a stronger colour is never cut short by a weaker hit. The gauge keeps its ink. (2026-10-28: NewCrossHair has no",
        "\t    hit ticks, so the gold is what marks a headshot.)",
        "\t  * D24: while the gauge's fill rises, pooled ink bubbles in the gauge's colour rise off it (the ink arc's outer side",
        "\t    since 2026-10-28) and pop in a tiny white ring (Bubbles). They turn with the rig; none while full, after a shot,",
        "\t    with reduced motion, or while a fade owns the screen (`still`).",
        "\tSwitches: CrosshairConfig.Switches SoftEdge / Bubbles / HitTint, or an attribute of the same name = false on this",
        "\tmodule or on the Crosshair box.",
    )),
    # :64-66 the polish paragraph's first sentence: no attribute or kill switch any more
    ("replace", L(64, 66), doc(
        "\tNewCrossHair: EVERY gun draws the Figma NewCrossHair (CrosshairConfig.New) in place of its class's shape (D38;",
        "\t2026-10-28: on every box, below): a ring, a dot and four spread lines, pictures tinted with the rig's colour, placed",
        "\twith Scale of the box.",
    )),
    # :83 "Without the attribute ..." -> the stage 3 paragraph
    ("replace", L(83, 83), doc(
        "\t(2026-10-28, old HUD cleanup stage 3: reference/final_gameplay_hud/build/cleanup) NewCrossHair is the only crosshair:",
        "\tthe six per-class drawings (the rifle's and the pistol's crosses, the SMG's arcs, the sniper's brackets and ring of",
        "\tticks, the rocket's ring, notches and dashes, the shotgun's ring and ticks), their hit-marker ticks and switch",
        "\tswing-in, the root's pose / kick / ready-pop scale and the NewStyle kill switch are gone. Every box draws",
        "\tNewCrossHair whatever its CrosshairStyle says (\"New\", \"Rig\" or none) and gets its parts at the bind;",
        "\tGameplayScreen still builds no rig for \"Classic\".",
    )),
    # :99 the arc's drawn spot is a constant now (it was the _arcShift field: ArcOffset on a New frame, else zero)
    ("replace", L(99, 99), L(99, 99) + T("""-- (2026-10-27, polish H11) the ink arc's drawn spot: Arc.Path moved by New.ArcOffset (2026-10-28: always)
local ARC_SHIFT: Vector2 = NEW.ArcOffset
""")),
    # :103 STYLE_ORDER (unused since before stage 1)
    ("replace", L(103, 103), ""),
    # :138-142 backOut (the Blast dashes' and the switch swing-in's ease), :146-149 hash (the SMG's jitter)
    ("replace", L(138, 142), ""),
    ("replace", L(146, 149), ""),
    # SimState: PrevGap / PrevLoaded (the old style's collapse) and HitAt (the hit-marker ticks) had no other reader
    ("replace", L(249, 252), L(249, 249) + L(252, 252)),
    ("replace", L(267, 269), L(267, 267) + L(269, 269)),
    ("replace", L(284, 287), L(284, 284) + L(287, 287)),
    ("replace", L(302, 304), L(302, 302) + L(304, 304)),
    ("replace", L(346, 346), T("""    -- the weapon and its class (a gun switch: NewCrossHair shrinks its lines and grows them back at the new rest, H3)
""")),
    ("replace", L(353, 355), L(353, 353)),
    ("replace", L(434, 434), T("""-- The local player fired: the class's kick (a sniper's shot sets it, every other class's adds to it).
""")),
    ("replace", L(447, 447), ""),
    ("replace", L(476, 476), T("""-- (Inspect().Arms) px beyond the class's rest: the bloom + the kick (a ring class's ratio x its Radius) + the squid pop.
""")),
    ("replace", L(484, 484), T("""-- (2026-10-15, InkShot Settings) The player's crosshair settings -> the look NewCrossHair draws with
""")),
    ("replace", L(504, 505), T("""-- Dot / Width / Length: x NewCrossHair's dot, its charge ticks' width and its lines (1 = the design); Color: replaces
-- LOOK.White; Outline / OutlineT: the ticks' dark back layer shown and its transparency at full alpha; Custom: some value
-- differs from its default.
""")),
    ("replace", L(529, 530), T("""-- A size x a setting's factor (the charge ticks' width): a changed size keeps at least 1 design px unless its setting is
-- 0 (hidden); at the default (factor 1) it is the design's number.
""")),
    # :589-597 newStyleOn: the box's CrosshairStyle and the module's NewStyle kill switch are no longer read
    ("replace", L(589, 597), ""),
    ("replace", L(827, 827), ""),
    ("replace", L(874, 874), T("""-- (2026-10-27, polish) NewCrossHair's parts (made at the bind; 2026-10-28: on every box) and its clock-stepped state.
""")),
    # RigData: the per-class segments and rings, the pose kick, the New switch and the arc's per-frame shift
    ("replace", L(939, 940), ""),
    ("replace", L(943, 943), ""),
    ("replace", L(981, 983), T("""    _new: NewParts?, -- made at the bind (2026-10-28: every box, NewCrossHair is the only crosshair)
""")),
    # :1001-1021 newRing (the Explosive / Shotgun rings)
    ("replace", L(1001, 1021), ""),
    ("replace", L(1312, 1312), T("""    root:SetAttribute("Note", "Runtime crosshair (CrosshairRig, 2026-10-12; 2026-10-28: NewCrossHair) + the ink arc")
""")),
    ("replace", L(1320, 1321), ""),
    ("replace", L(1324, 1324), ""),
    ("replace", L(1360, 1361), ""),
    # :1364-1382 every style's segments, the hit ticks and the two rings
    ("replace", L(1364, 1382), ""),
    ("replace", L(1389, 1392), T("""    -- (2026-10-27, polish) and NewCrossHair's; (2026-10-28, stage 3) every box: the only crosshair
    buildNew(data)
""")),
    # :1456-1461 SetPose: the kick only scaled the per-class rig's root
    ("replace", L(1456, 1461), T("""-- `kick` (2026-10-28) is no longer drawn: NewCrossHair's shot / hit / splat motion is its own (H2-H5); `scale` only
-- starts its land (H1) and `red` still tints it.
function CrosshairRig.SetPose(self: Rig, scale: number, shown: boolean, kick: number, red: number)
    self._poseScale = scale
    self._poseShown = shown
    self._red = clamp(red, 0, 1)
end
""")),
    # Draw: K (the old style's collapse) goes
    ("replace", L(1506, 1511), T("""    Tilt: number, -- degrees: the whole rig's turn
    Alpha: number, -- (2026-10-28: always 1; the per-class switch faded it)
    ArmAlpha: number,
    Color: Color3,
    Back: boolean, -- (2026-10-15, InkShot Settings) the charge ticks' back layers are drawn (the Stroke setting)
""")),
    # :1526-1739 stroke, dot, ring, arc, drawStyle (the six classes) and drawTicks (the hit-marker ticks)
    ("replace", L(1526, 1739), ""),
    ("replace", L(1745, 1746), T("""    -- (2026-10-27, polish) the whole arc sits at its drawn spot (New.ArcOffset; 2026-10-28: always, NewCrossHair is the
    -- only crosshair)
    local shift = ARC_SHIFT
""")),
    ("replace", L(2185, 2187), T("""-- (PLAN.md §16 H1-H11) NewCrossHair for every class (2026-10-28: the only crosshair): its own state steps on the frame
-- clock (like the arc's); design px from the box's centre placed with Scale; the rig's colour (d.Color: hostile red, the
-- hit tints) and turn (d.Tilt); transparencies only while no fade owns the screen (d.Still).
""")),
    # Render: no style switch, the root scale is the box's only
    ("replace", L(2482, 2498), T("""    -- the box's size (2026-10-28: only that; NewCrossHair's H1-H5 are its entrance and kicks, the reload's ready pop is
    -- its ring's)
    local box = self._boxSize or self._crosshair.AbsoluteSize.X -- (2026-10-15) the Settings preview sets its own
    local scale = if box > 0 then box / DESIGN else 1
""")),
    ("replace", L(2526, 2528), L(2526, 2526) + L(2528, 2528)),
    ("replace", L(2536, 2565), T("""    drawNew(self, d, now) -- (2026-10-27, polish) every class draws NewCrossHair (D38; 2026-10-28: the only crosshair)
""")),
    ("replace", L(2588, 2588), ""),
    # Inspect: New is always there; the arc's offset is the constant
    ("replace", L(2632, 2636), T("""    -- (2026-10-27, polish) NewCrossHair at the last Render: the spread factor, the diamond (0..1), the ring's scale and
    -- opacity, the lines (upright centres in design px, their own factor, length, alpha). (2026-10-28) Always there (its
    -- parts are made at the bind): before the first frame, its starting values
    local newView: { [string]: any }? = nil
    local new = self._new
    if new ~= nil then
""")),
    ("replace", L(2709, 2709), T("""            Offset = ARC_SHIFT, -- (2026-10-27, polish) New.ArcOffset (2026-10-28: always)
""")),
]
