# (stage 8a, 2026-10-29) Tests.Hud.HudRedesignAim.spec: the proofs of stage 8a's two changes on the live template.
#  * the reload-bar case (same name) now expects no ReloadBar at all (it was made hidden at bind and kept hidden; it is
#    no longer made). Fails on the before code.
#  * + "(2026-10-29) a match start lands the mode label; the key bar gets no V1 landing, at match start or on a respawn":
#    with MatchHud's presence timeline (HudMotion) the mode label still lands (its "HudMotion" UIScale follows
#    HudMotion:Pose("Mode") and rests at 1 with its authored tilt), and Screen.KeyBar gets no pose UIScale and keeps its
#    rotation through an intro and a reland (the user's "Drop it"). The KeyBar half fails on the before code.
# 5 -> 6 cases. Notes: strip/stage8a/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudRedesignAim.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    if not B[a - 1].startswith(first):
        raise SystemExit("HudRedesignAim_spec.py: line %d is %r, expected %r" % (a, B[a - 1][:90], first))
    if not B[b - 1].startswith(last):
        raise SystemExit("HudRedesignAim_spec.py: line %d is %r, expected %r" % (b, B[b - 1][:90], last))
    HUNKS.append((a, b, D(new)))


if len(B) != 299 or "⇥" in "".join(B):
    raise SystemExit("HudRedesignAim_spec.py: not the 13,801-byte copy (%d lines)" % len(B))

cut(12, 12, "-- the weapon plate's idle guns and switch, the Grenade shortcut", "-- the weapon plate's", L(12, 12) + """\
-- (2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) the hidden reload bar is no longer made,
-- and the key bar gets no V1 landing (the user: "Drop it"): + 1 case (the mode label still lands; the key bar doesn't).
""")
cut(195, 198, "\t\t\tlocal bar = crosshair:FindFirstChild(\"ReloadBar\") :: GuiObject?", "\t\t\tend", """\
⇥⇥⇥-- (2026-10-29, old HUD cleanup stage 8a) the bar (hidden since 2026-10-12) is no longer made
⇥⇥⇥t.expect(crosshair:FindFirstChild("ReloadBar")).toBeNil()
""")
cut(297, 298, "\t\tend)", "\tend)", """\
⇥⇥end)

⇥⇥-- (2026-10-29, old HUD cleanup stage 8a; the user's pick: "Drop it") MatchHud's presence timeline (HudMotion) still lands
⇥⇥-- the mode label at match start ("Mode", on its own "HudMotion" UIScale; never on touch: MobileController measures the
⇥⇥-- label), but Screen.KeyBar gets no V1 landing any more (a "HudMotion" pose UIScale on the bar: x0.001 until 0.86 s, then
⇥⇥-- x0.15 -> x1.04 -> x1 with a turn; again 0.22 s into a respawn). GameplayHUDNew.Trythis moves the key hints.
⇥⇥test("(2026-10-29) a match start lands the mode label; the key bar gets no V1 landing, at match start or on a respawn", function()
⇥⇥⇥local host = Instance.new("Folder")
⇥⇥⇥local gui = hud(host)
⇥⇥⇥local root = gui:FindFirstChild("Screen") :: Instance
⇥⇥⇥local keyBar = root:FindFirstChild("KeyBar") :: GuiObject?
⇥⇥⇥local mode = root:FindFirstChild("ModeLabel") :: GuiObject?
⇥⇥⇥if keyBar == nil or mode == nil then
⇥⇥⇥⇥t.fail("the template has no Screen.KeyBar / Screen.ModeLabel")
⇥⇥⇥⇥host:Destroy()
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥⇥local barRotation, modeRotation = keyBar.Rotation, mode.Rotation
⇥⇥⇥local motion = HudMotion.new({
⇥⇥⇥⇥Reduced = function(): boolean
⇥⇥⇥⇥⇥return false
⇥⇥⇥⇥end,
⇥⇥⇥})
⇥⇥⇥local screen = GameplayScreen.new({ Gui = gui, Store = world(), Motion = motion })
⇥⇥⇥motion:Intro(10)
⇥⇥⇥for _, now in { 10.2, 10.5, 10.9, 11.3, 11.9, 13 } do
⇥⇥⇥⇥screen:Step(frame(now))
⇥⇥⇥⇥t.expect(keyBar:FindFirstChild("HudMotion")).toBeNil()
⇥⇥⇥⇥t.expect(keyBar.Rotation).toBe(barRotation)
⇥⇥⇥⇥if now < 11 then
⇥⇥⇥⇥⇥t.expect(scaleOf(mode, "HudMotion")).toBeCloseTo(motion:Pose("Mode", now).Scale, 1e-5)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(scaleOf(mode, "HudMotion")).toBe(1) -- back at rest
⇥⇥⇥t.expect(mode.Rotation).toBe(modeRotation)
⇥⇥⇥motion:Reland(20)
⇥⇥⇥for _, now in { 20.1, 20.3, 20.6, 21.5 } do
⇥⇥⇥⇥screen:Step(frame(now))
⇥⇥⇥⇥t.expect(keyBar:FindFirstChild("HudMotion")).toBeNil()
⇥⇥⇥⇥t.expect(keyBar.Rotation).toBe(barRotation)
⇥⇥⇥end
⇥⇥⇥screen:Destroy()
⇥⇥⇥host:Destroy()
⇥⇥end, true)
⇥end)
""")

HUNKS.sort()
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("HudRedesignAim_spec.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
