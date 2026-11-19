# (stage 8b, 2026-10-29) GameplayScreen: the bottom row's V1 parts and the old key column, whose template frames the live
# HUD (FinalV2) does not have (no Screen.Loadout / HealthBar / Controls / WeaponPanel / Killstreak; Actions hidden behind
# the KeyBar). Out: the Loadout (weapon slots + their SwitchSlot click, the touch slot row, the pinned key caps), the
# SpecialBtn, the HealthBar (fill, ghost, hit line, HP number; its redesign pose, number flash, heal shine and pour), the
# Killstreak meter, the WeaponPanel (plate, name, pops, slide; the redesign switch / shine / key flash), the Controls key
# column (key caps per device, the Inspect / Lobby rows, the R1 pills, :SetLobby, options.Lobby / SwitchSlot, the Inspect
# key cap's bump) and the Actions row's Map key cap (no template since 2026-10-06); the Scoreboard / Quick Melee hints
# move from the bind's own hide into RETIRED_PARTS (the coordinator, 2026-10-29). The five retired frames are hidden at bind where a
# template still has them (RETIRED_PARTS). Kept: the low-health edges + scrims, KeyBar / Actions visibility, ReloadKey's
# key per device, the toast (the user, 2026-10-29: "Keep it"), :SetInspecting's state (the rig's squid tilt).
# Notes: strip/stage8b/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    """Before lines a..b (1-based, inclusive) become `new`; their first / last lines must start with `first` / `last`
    ("" = that line must be blank)."""
    for n, want in ((a, first), (b, last)):
        line = B[n - 1]
        ok = line == "\n" if want == "" else line.startswith(want)
        if not ok:
            raise SystemExit("GameplayScreen.py: line %d is %r, expected %r" % (n, line[:90], want or "(blank)"))
    HUNKS.append((a, b, D(new)))


def csum(data):
    h = 0
    for x in data:
        h = (h * 31 + x) % 4294967296
    return h


_raw = "".join(B).encode("utf-8")
if len(B) != 3638 or len(_raw) != 154232 or csum(_raw) != 822327928 or "⇥" in "".join(B):
    raise SystemExit("GameplayScreen.py: not the 154,232-byte before copy (%d lines, %d bytes)" % (len(B), len(_raw)))

# ---- header ---------------------------------------------------------------------------------------------------------
cut(20, 33, "\t  Loadout          Item1-3 = Primary", "\t                   leaves since 2026-10-11", """\
⇥  Loadout          (2026-10-29, old HUD cleanup stage 8b) no longer drawn: the weapon slots (Item1-3; a click / tap
⇥  HealthBar        switched guns), the SpecialBtn, the HealthBar (fill, damage ghost + hit line, HP number), the
⇥  Controls         Controls key column (the Settings / Inspect [V] / Lobby [L] rows: MatchHud's :SetLobby and the
⇥  WeaponPanel      row's click), the gun plate and the Killstreak meter went with the templates that had them (the
⇥  Killstreak       Final HUD draws its own HP bar, gun cards and key hints: Screens/GameplayHUDNew); a template that
⇥                   still has them gets them hidden at bind (RETIRED_PARTS)
⇥  Actions          the old key hint row: hidden whenever the screen has a KeyBar (every template since 2026-10-08);
⇥                   its Reload key cap still gets the device's key (InkWarning copies that cap for RELOAD)
""")
cut(35, 38, "\t(Group 356) Killstreak.Bar.Fill is the special's charge", "\tcapitals stays in capitals;", """\
⇥(Group 356) Fills may be centre-anchored (the ink tank's still grows from the bottom); an authored Crosshair.AmmoSlot
⇥places the ammo text; a goal written in capitals stays in capitals; text copies of the gradient "+Np" label are plain.
⇥(2026-10-29, old HUD cleanup stage 8b) Killstreak.Bar.Fill (the special's charge, "Ready (F)" when full), the root
⇥HealthBar and the slots' key caps went with their parts.
""")
cut(50, 55, "\t(2026-10-06, user request: Settings, 1, 2, 3 and Reload aligned on the right)", "ink bar beside the reticle is the only ammo gauge.", """\
⇥(2026-10-06, user request: Settings, 1, 2, 3 and Reload aligned on the right) The weapon slots' key caps kept their
⇥authored place while their slot grew or shrank: one straight K / 1 / 2 / 3 / R column. (2026-10-29, old HUD cleanup
⇥stage 8b) gone with the slots.
(2026-10-07, user request) The killstreak meter is gone from the screen (2026-10-29, stage 8b: its code too), and the
live screen's AmmoCount is false: the ink bar beside the reticle is the only ammo gauge.
""")
cut(59, 61, "where they replace the slot column and the Actions hint row;", "group, sliding on critically damped springs)", """\
where they replace the slot column and the Actions hint row; touch keeps the tappable slot row. (2026-10-29, old HUD
cleanup stage 8a) the KillFeed pills (Kill1 FeedStyle "Polishing2": killer, the gun's sketch and victim centred as one
group, sliding on critically damped springs) and the KeyBar's Grenade / Leaderboard shortcuts went; (stage 8b) the
WeaponPanel and the slot row too: the KeyBar's Visible (hidden on touch and under the open map) is what stays here.
""")
cut(98, 101, "Kept: the mode label and its goal line", "(RETIRED_PARTS); any KillFeed gets the strip feed.", """\
Kept: the mode label and its goal line (MobileController measures them) with the mode label's landing (HudMotion
"Mode"), the toast, the crosshair rig glue and the hidden V1 parts that feed it, the bottom row's V1 parts (stage 8b,
below). A template that still has Top.TopBar, Top.Roster or the two KeyBar shortcuts gets them hidden at bind
(RETIRED_PARTS); any KillFeed gets the strip feed.
(2026-10-29, old HUD cleanup stage 8b: reference/final_gameplay_hud/build/cleanup/strip/stage8b/NOTES.md) Gone, with the
parts only the deleted templates had: the Loadout (the weapon slots, their switch click and touch row, the pinned key
caps; the SpecialBtn's charge, glow, drips and shine), the HealthBar (fill, ghost, hit line, HP number; its redesign
pose, number flash, heal shine and pour), the Killstreak meter, the WeaponPanel (plate, name, pops, slide; the redesign
switch's shine, stamp and key flash), the Controls key column (its key caps per device, the Inspect / Lobby rows, the
R1 pills, :SetLobby, options.Lobby and options.SwitchSlot, the Inspect key cap's bump) and the Actions row's Map key
cap. Kept: the low-health edges (Overlays.LowHealthEdge) and the scrims, KeyBar / Actions visibility, the Reload key
cap's key per device, the toast (the user, 2026-10-29: "Keep it"), :SetInspecting (no squid tilt on the crosshair
during an inspect), the shared healthColor / HealthPulse. A template that still has Loadout, HealthBar, Controls,
WeaponPanel or Killstreak gets them hidden at bind (RETIRED_PARTS), and so do the Actions row's Scoreboard / Quick
Melee hints (the bind hid them before too).
""")

# ---- requires, constants, types -------------------------------------------------------------------------------------
cut(118, 118, "local WeaponIcon = require(", "local WeaponIcon = require(")
cut(133, 133, "local NEUTRAL = ", "local NEUTRAL = ")
cut(147, 158, "local ITEM_ICON_SIZE = ", "local HEALTH_FLASH_TIME = ")
cut(162, 164, "-- (2026-10-29, old HUD cleanup stage 8a) parts nothing draws any more", "local RETIRED_PARTS = ", """\
-- (2026-10-29, old HUD cleanup stage 8a) parts nothing draws any more (the top bar, the top-10 kill bar, the KeyBar's
-- Grenade / Leaderboard shortcuts; stage 8b: the loadout, the health bar, the key column, the gun plate, the killstreak
-- meter, and the Actions row's Scoreboard / Quick Melee hints, the only two the Final HUD has): hidden at bind where a
-- template still has them
local RETIRED_PARTS = {
⇥"Top.TopBar",
⇥"Top.Roster",
⇥"KeyBar.GrenadeShortcut",
⇥"KeyBar.LeaderboardShortcut",
⇥"Loadout",
⇥"HealthBar",
⇥"Controls",
⇥"WeaponPanel",
⇥"Killstreak",
⇥"Actions.ScoreboardKey",
⇥"Actions.QuickMeleeKey",
}
""")
cut(178, 178, "\tSwitchSlot: ((slot: number) -> ())?,", "\tSwitchSlot: ")
cut(183, 183, "\tLobby: (() -> ())?, -- (2026-10-11) a click on the \"Lobby [L]\" row", "\tLobby: ")
cut(187, 208, "-- (2026-10-08) a gun on the plate's list (WeaponPanel.Slot1-3)", "")  # PanelSlot, Item (+ the blank line after)

# ---- fields ---------------------------------------------------------------------------------------------------------
cut(270, 288, "\t\t_items: { Item },", "\t\t_controls: GuiObject?,")
cut(290, 301, "\t\t_loadout: GuiObject?,", "\t\t_panelPops: { UIScale },", """\
⇥⇥-- (2026-10-08) the key bar (PC / console; 2026-10-29: Trythis' hints; only its Visible is written here)
""")
cut(303, 315, "\t\t-- (2026-10-10, gun inspect) the \"Inspect [V]\" row under Settings", "\t\t_lobbyTone: string,", """\
⇥⇥-- (2026-10-10, gun inspect) whether the local player inspects (:SetInspecting; no squid tilt meanwhile)
⇥⇥_inspecting: boolean,
""")
cut(319, 324, "\t\t_killFill: GuiObject?,", "\t\t_loadoutColumn: { [string]: any }?,")
cut(343, 345, "-- (2026-10-10, gun inspect) the \"Inspect [V]\" key cap's pop", "GameplayScreen.InspectBumpTime = ")

# ---- helpers --------------------------------------------------------------------------------------------------------
cut(366, 380, "local function tween(", "")  # tween, paint, lighten (+ the blank line after)
cut(479, 483, "-- (2026-10-09) The HP number's box in the health bar", "GameplayScreen.HealthTextTransparency = ", """\
-- The player's health colours (2026-10-09): EnemyBars paints a hurt teammate's bar with them. (2026-10-29, old HUD
-- cleanup stage 8b) the HealthBar they drew here went, with its HP number's HealthTextSize / HealthTextTransparency
""")
cut(498, 510, "-- (user request 2026-10-04) The kill bar's faces and the slots' guns", "")  # clearPlate (+ the blank line after)

# ---- new() ----------------------------------------------------------------------------------------------------------
cut(565, 582, "\t\t_items = {},", "\t\t_controls = Ui.gui(root, \"Controls\"),")
cut(584, 593, "\t\t_loadout = Ui.gui(root, \"Loadout\"),", "\t\t_panelPops = {},")
cut(595, 604, "\t\t_inspectRow = Ui.gui(root, \"Controls.InspectKey\"),", "\t\t_lobbyTone = \"Idle\",", """\
⇥⇥_inspecting = false, -- (2026-10-10, gun inspect)
""")
cut(608, 613, "\t\t_killFill = Ui.gui(root, \"Killstreak.Bar.Fill\"),", "\t\t_loadoutColumn = nil,")
cut(803, 994, "\t-- Loadout: weapon slots, special, health.", "\t-- (2026-10-11, HUD redesign) the aim area and the bottom row on a Redesign screen", """\
⇥-- (2026-10-11, HUD redesign) the aim area on a Redesign screen (GameplayScreen._buildAim). (2026-10-29, old HUD cleanup
⇥-- stage 8b) the loadout (slots, switch clicks, special, health bar), the gun plate, the key column's rows, the Lobby
⇥-- row's click and the killstreak label went with their parts (RETIRED_PARTS hides them, and the Scoreboard / Quick
⇥-- Melee hints this used to hide here)
""")

# ---- crosshair section: map, toast, inspect, lobby ------------------------------------------------------------------
cut(1223, 1223, "-- Crosshair, loadout, health", "-- Crosshair, loadout, health", """\
-- Crosshair, the stage map, the toast, the minimap (2026-10-29, old HUD cleanup stage 8b: the loadout and health went)
""")
cut(1621, 1624, "-- While the stage map is open the map is the focus:", "-- row (where the map's key bar is) step aside too.", """\
-- While the stage map is open the map is the focus: the top cluster, crosshair, ink tank and hints step aside.
-- (2026-10-06, Figma "Teleporting") As on INKWAVE's map the kill feed stays; the minimap card (the whole stage is on
-- screen) steps aside too. (2026-10-29, old HUD cleanup stage 8b) the killstreak meter and the loadout row went.
""")
cut(1630, 1630, "\tfor _, path in { \"ModeLabel\", \"Top\", \"Crosshair\", \"InkTank\", \"Killstreak\", \"Minimap\" } do", "\tfor _, path in", """\
⇥for _, path in { "ModeLabel", "Top", "Crosshair", "InkTank", "Minimap" } do
""")
cut(1660, 1704, "--[[", "end", """\
--[[
⇥(2026-10-10, gun inspect) The local player's gun inspect started (true; a restart too) or ended (false): MatchHud
⇥calls this from WeaponController.InspectChanged. While one runs the crosshair rig gets no squid tilt (_stepCrosshair);
⇥nothing else on the HUD changes (the user's reference video). (2026-10-29, old HUD cleanup stage 8b) the "Inspect [V]"
⇥key cap's bump went with the Controls column (no such row on the Final HUD), and :SetLobby (the "Lobby [L]" row's
⇥state) with it: the Final HUD's L hint gets that state from MatchHud (GameplayHUDNew's LobbyText / LobbyTone).
]]
function GameplayScreen.SetInspecting(self: GameplayScreen, active: boolean)
⇥self._inspecting = active == true
end
""")

# ---- the bottom row's steps, the device step, the parts shown ------------------------------------------------------
cut(1733, 2087, "function GameplayScreen._stepItems(", "")  # _stepItems .. _stepHealth (+ the blank line after)
cut(2096, 2150, "\t-- the hints' key caps per device.", "\tend", """\
⇥-- the Reload hint's key cap per device (InkWarning copies that cap for RELOAD). (2026-10-29, old HUD cleanup stage 8a)
⇥-- the KeyBar's Grenade / Leaderboard shortcuts went (hidden at bind where a template still has them: RETIRED_PARTS);
⇥-- (stage 8b) so did the Controls column's caps (Lobby, Settings, Inspect) with its rows' Visible, the Actions row's
⇥-- Map cap (no template since 2026-10-06), the special's and the weapon slots' caps and the gun plate's slot keys
⇥local key = Ui.find(root, "Actions.ReloadKey.Keycap.Key")
⇥if key ~= nil and key:IsA("TextLabel") then
⇥⇥key.Text = KeyHints.text("Reload", device)
⇥end
""")
cut(2151, 2152, "\t-- (2026-10-06) parts with a touch place (the map card top left,", "\t-- above the loadout row) and the map card's key cap", """\
⇥-- (2026-10-06) parts with a touch place (on the Final HUD: the kill feed, the special prompt, the map card) and the
⇥-- map card's key cap
""")
cut(2171, 2183, "\t-- Touch: the loadout sits bottom-centre,", "\tself:_layoutLoadout(touch)")
cut(2186, 2212, "-- (2026-10-08) Which right-hand parts show.", "end", """\
-- (2026-10-08) Which right-hand parts show: on PC / console the key bar (the open map hides it), on touch none. A HUD
-- without a key bar (older templates) keeps its old hint row (Actions) instead. (2026-10-29, old HUD cleanup stage 8b)
-- the Settings hint column, the gun plate and the slot row went: hidden at bind where a template still has them
-- (RETIRED_PARTS)
function GameplayScreen._showParts(self: GameplayScreen)
⇥local touch = self._device == "Touch"
⇥local open = self._mapOpen
⇥if self._actions ~= nil then
⇥⇥(self._actions :: GuiObject).Visible = not touch and not open and self._keyBar == nil
⇥end
⇥if self._keyBar ~= nil then
⇥⇥(self._keyBar :: GuiObject).Visible = not touch and not open
⇥end
⇥if self._rdAim ~= nil and self._rdAim.On then
⇥⇥GameplayScreen._aimScrims(self) -- (2026-10-11, HUD redesign) the scrims step aside under the open map
⇥end
end
""")
cut(2214, 2238, "-- (Group 356) A column loadout", "")  # _layoutLoadout (+ the blank line after)

# ---- the aim section ------------------------------------------------------------------------------------------------
cut(2254, 2266, "\t  HealthBar       a hit: the HP number flashes red", "\t                  end stays. The shown rows land top to bottom", """\
⇥  LowHealthEdge   (R6, Overlays) at 30 % health or less it pulses at the screen's edges, deeper as health drops
⇥                  (hidden above 30 % and while splatted)
⇥  (gone)          (2026-10-29, old HUD cleanup stage 8b, with their parts) HealthBar: the HP number's red hit flash
⇥                  and low pulse, the heal shine, the bar's landing and the fill's pour (Pose / Pour "Health");
⇥                  WeaponPanel: R3c's idle guns, the switch's plate shine, name stamp and key flash (Pose / Slide
⇥                  "Weapons"); Controls: R1's pills (Pose "Key1" .. "Key3"). KeyBar: nothing here since stage 8a
""")
cut(2270, 2272, "\tReduced motion: no scale / slide motion and no shines", "\tends; the next frame corrects it); the low-health edges", """\
⇥Reduced motion: no scale / slide motion and no shines (the colours and the edges' still glow stay). The low-health
⇥edges are rewritten every frame they show (a UiScreens fade writes back what it recorded when it ends).
""")
cut(2283, 2283, "local AIM_STAMP_FROM = 1.3 --", "local AIM_STAMP_FROM", """\
local AIM_STAMP_FROM = 1.3 -- "RELOADING" stamps in from this (2026-10-29, stage 8b: the gun name's stamp went)
""")
cut(2286, 2289, "local HP_FLASH_TIME, HP_FLASH_POP = ", "local HEAL_SHINE_AT, HEAL_SHINE_TIME, HEAL_QUIET = ", """\
local HP_LOW, HP_LOW_RATE = 0.3, 7.5 -- (R6) health share, rad / s
""")
cut(2293, 2295, "local GUN_IDLE_TRANSPARENCY, GUN_IDLE_SHADOW = ", "local PILL_PAD = ")
cut(2300, 2313, "type AimRow = {", "type FrameShine = ")
cut(2332, 2349, "\t-- health", "\tRows: { AimRow },", """\
⇥-- the low-health edges ((2026-10-29, stage 8b) the health bar's, the gun plate's and the key column's state went)
⇥Edge: GuiObject?,
⇥EdgeBands: { GuiObject },
⇥EdgeAlpha: number,
""")
cut(2429, 2567, "-- Screen px per design px", "")  # designPixel .. fitPill (+ the blank line after)
cut(2604, 2623, "-- The HP number `hitAge` s after the last hit", "")  # hpNumberLook (+ the blank line after)
cut(2640, 2648, "-- (R1) A pill's left end", "")  # pillLeft (+ the blank line after)
cut(2672, 2678, "\t\tFillPour = 1,", "\t\tHealShine = nil,")
cut(2682, 2686, "\t\tPanelHome = nil,", "\t\tRows = {},")
cut(2722, 2728, "\t-- the health bar, its number, the heal's shine, the low-health edges", "\tend", """\
⇥-- the low-health edges (Overlays: next to Screen, not under it). (2026-10-29, old HUD cleanup stage 8b) the health bar's
⇥-- parts went (its pose, the HP number, the heal shine)
""")
cut(2746, 2785, "\t-- the weapon panel and its plate's shine", "\tend", """\
⇥-- (2026-10-29, old HUD cleanup stage 8a) no key bar parts: its landing went (the user: "Drop it"; GameplayHUDNew.Trythis
⇥-- moves the key hints) and so did the Grenade shortcut's; (stage 8b) nor the gun plate's or the key column's
""")
cut(2883, 2885, "local function stepAimHealth(self: GameplayScreen,", "\tsetPose(aim.Parts.Health, pose.Scale, pose.Rotation)", """\
-- (R6) The low-health edges. (2026-10-29, old HUD cleanup stage 8b) the health bar's pose, HP number and heal shine went
local function stepAimHealth(aim: Aim, now: number, entry: Combatant?, reduced: boolean)
""")
cut(2891, 2901, "\t-- the HP number: a hit's red flash and pop", "\tend")
cut(2918, 2921, "\tlocal shine = aim.HealShine", "\tend")
cut(2924, 2979, "local function stepAimPanel(", "")  # stepAimPanel, stepAimRows (+ the blank line after)
cut(3023, 3023, "-- (2026-10-11, HUD redesign) Every frame after _stepHealth:", "-- (2026-10-11", """\
-- (2026-10-11, HUD redesign) Every frame after the hit ink: the motion of the aim area (2026-10-29: its crosshair, the
-- low-health edges and a card map; the bottom row's went in old HUD cleanup stage 8b).
""")
cut(3034, 3036, "\tstepAimHealth(self, aim, now, entry, reduced, still, motion)", "\tstepAimRows(aim, now, motion)", """\
⇥stepAimHealth(aim, now, entry, reduced)
""")
cut(3095, 3160, "-- (2026-10-11, HUD redesign) _stepHealth's news,", "")  # _aimHealthChange .. _aimSwitch (+ the blank line after)
cut(3181, 3187, "\taim.HpHitAt, aim.WasAlive, aim.HealBase, aim.HealShone = ", "\taim.SwitchAt, aim.SwitchSlot = ")
cut(3197, 3199, "\tif aim.PlateShine ~= nil then", "\tend")
cut(3203, 3207, "\tlocal heal = aim.HealShine", "\tend")
cut(3216, 3218, "\tif aim.PlateShine ~= nil then", "\tend")
cut(3222, 3224, "\tif aim.HealShine ~= nil then", "\tend")
cut(3231, 3231, "\taim.PlateShine, aim.MapShine, aim.HealShine, aim.Flash, aim.MapShineHolder = ", "\taim.PlateShine", """\
⇥aim.MapShine, aim.Flash, aim.MapShineHolder = nil, nil, nil
""")
cut(3243, 3255, "\tlocal pills: { [string]: any } = {}", "\tlocal keyText = Ui.textLabel(")
cut(3265, 3269, "\t\tNameStamp = ", "\t\tPills = pills,")

# ---- Step, Reset, Inspect, Destroy -----------------------------------------------------------------------------------
cut(3414, 3420, "\tself:_stepItems(entry)", "\tself:_stepAim(frame, entry)", """\
⇥self:_stepAim(frame, entry) -- (2026-10-11, HUD redesign) the aim area (2026-10-29: the V1 bottom row's steps went)
""")
cut(3431, 3432, "\tself._lastHp = nil", "\tself._hpShown = -1")
cut(3451, 3451, "\tself._killShown = -1", "\tself._killShown = -1")
cut(3464, 3477, "\tHp: string,", "\tLoadoutShown: boolean,", """\
⇥-- (2026-10-29, old HUD cleanup stage 8b) Hp .. HpFlash, Items, ActiveSlot, SpecialReady, Killstreak(Text), Hints, Panel,
⇥-- LoadoutShown, InspectBumps and Lobby went with the bottom row's parts and the key column
""")
cut(3481, 3482, "\tInspectBumps: number,", "\tLobby: { Text: string, Tone: string },")
cut(3513, 3558, "\tlocal hints: { [string]: string } = {}", "\tend")
cut(3562, 3562, "\tlocal entry = self._store:Local()", "\tlocal entry = ")
cut(3576, 3587, "\t\tHp = Ui.getText(self._healthText),", "\t\tLoadoutShown = ")
cut(3594, 3595, "\t\tInspectBumps = self._inspectBumps,", "\t\tLobby = { Text = ")
cut(3613, 3617, "\tlocal shine = self._specialShine", "\tend")

# ---- checks, then the edits (each `old` is the exact before text of its range, unique in the file) --------------------
HUNKS.sort()
for (a1, b1, _), (a2, _b2, _n) in zip(HUNKS, HUNKS[1:]):
    if a2 <= b1:
        raise SystemExit("GameplayScreen.py: hunks %d-%d and %d overlap" % (a1, b1, a2))
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("GameplayScreen.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
