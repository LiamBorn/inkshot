# (stage 8a, 2026-10-29) GameplayScreen: the V1 parts whose template frames the live HUD (FinalV2) no longer has, plus the
# user's pick on the V1 KeyBar landing ("Drop it", 2026-10-29). Out: Top.TopBar (the score boxes with their Splat
# bursts / droplets / wiggle, the timer), Top.Roster (the top-10 kill bar), the 10-11 redesign top except the mode label's
# landing (clock heat / stamp / punches, card greys / X / rings / landings, lead shines, the Goal / Feed / Timer / Score /
# Card poses, feed shines, RedesignTop), the kill-feed pills (Kill1 copies, springs, Polishing2 layout, FeedLook looks:
# every KillFeed now gets the strip feed), ShowPoints, the always-hidden reload bar, the V1 KeyBar landing and the
# Design "Trythis"-only checks that skipped it, the KeyBar's Grenade / Leaderboard shortcuts (the grenade's grey-out,
# :OnGrenade). Top.TopBar / Top.Roster / the two shortcuts are hidden at bind where a template still has them
# (RETIRED_PARTS). Every FinalV2 bind / Step write stays write for write except the KeyBar landing's. The bottom row's
# V1 parts (Loadout, special, HealthBar, Killstreak, WeaponPanel, the Controls key column) and the toast are stage 8b.
# Notes: strip/stage8a/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    """Before lines a..b (1-based, inclusive) become `new`; their first / last lines must start with `first` / `last`."""
    if not B[a - 1].startswith(first):
        raise SystemExit("GameplayScreen.py: line %d is %r, expected %r" % (a, B[a - 1][:90], first))
    if not B[b - 1].startswith(last):
        raise SystemExit("GameplayScreen.py: line %d is %r, expected %r" % (b, B[b - 1][:90], last))
    HUNKS.append((a, b, D(new)))


if len(B) != 5610 or "⇥" in "".join(B):
    raise SystemExit("GameplayScreen.py: not the 228,640-byte before copy (%d lines)" % len(B))

# ---- header ---------------------------------------------------------------------------------------------------------
cut(10, 20, "\t  Top.TopBar", "\t  (TeamColors)", """\
⇥  Top.TopBar       (2026-10-29, old HUD cleanup stage 8a) no longer drawn: the score plates, the timer and the top-10
⇥  Top.Roster       kill bar went (the Final HUD draws its own clock, scores and top 10: Screens/GameplayHUDNew.Final);
⇥                   a template that still has them gets them hidden at bind (RETIRED_PARTS)
""")
cut(22, 27, "\t  KillFeed         rows cloned from Kill1", "\t                   Points text), \"+Np\" score pop", """\
⇥  KillFeed         (2026-10-29, old HUD cleanup stage 8a) the strip feed (child GameplayScreen.StripFeed, below) on
⇥                   every template; the pills cloned from Kill1 went (StripFeed keeps Kill1 / Kill2 hidden)
⇥  Crosshair        reticle (enemy-hover tint, bloom), ammo "28 | 90" (a runtime copy of the Points text);
⇥                   (2026-10-29, stage 8a) the hidden reload bar and the "+Np" pop (ShowPoints) went: Points stays hidden
""")
cut(66, 73, "(2026-10-08, user request: \"Make the kill feed pills slide in smoother\")",
    "replace the slot column and the Actions hint row; touch keeps the tappable slot row.", """\
(2026-10-08, user request, Figma GameplayPolishing2.0) WeaponPanel = every gun listed (Slot1-3: sketch + key; user
request with a reference image), the one in hand white with the dark plate behind it and its name underneath, the
others faded and smaller; KeyBar = "Grenade G" / "Leaderboard TAB" (KeyHints SubWeapon / Scoreboard): PC / console,
where they replace the slot column and the Actions hint row; touch keeps the tappable slot row. (2026-10-29, old HUD
cleanup stage 8a) the KillFeed pills (Kill1 FeedStyle "Polishing2": killer, the gun's sketch and victim centred as one
group, sliding on critically damped springs) and the KeyBar's Grenade / Leaderboard shortcuts went.
""")
cut(74, 78, "(2026-10-09, user request: gooey splats become ink splats",
    "ink. Nothing wiggles. Reduced motion: no punch, burst or droplets.", """\
(2026-10-09, user request: gooey splats become ink splats, everything at 1/4 speed; reference/ui_motion/PLAN.md §4.5)
The screen's motion is "Splat" (InkSplat; MotionStyle = "Goo" on a screen without Redesign brought back the bump and
the springy wiggle kick). (2026-10-29, old HUD cleanup stage 8a) its score-box punches, bursts and droplets and the
kill-bar cards' punches went with those parts; the droplet layer (InkFx) is still made here at bind on a "Splat"
screen (HudCallouts' countdown burst throws its droplets into it).
""")
cut(84, 90, "(2026-10-16, user requests: GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7, D25 / D26) Kill feed colours",
    "dropped (hitCall), the rest of the screen runs on.", """\
(2026-10-16, user requests: GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7, D25 / D26) The enemy-ink border gains
the hit goo, the drips' ooze, the breathing and the dropping ink (GameplayScreen.HitInk; MatchHud calls :OnDamaged with
the DamageTaken hit; EnemyInkBorder attributes HitGoo / InkDrops = false switch them off). A child that errors is
dropped (hitCall), the rest of the screen runs on. (2026-10-29, old HUD cleanup stage 8a) the pills' kill feed colours
(GameplayScreen.FeedLook's gold / red pills, KillFeed's FeedColors switch) went with the pills: the strip feed has its
own gold / red rows.
""")
cut(92, 96, "reference/gameplay_hud_trythis/build/feed/CHANGES.md) Only where the template asks for it",
    "    :OnFeedEvent (MatchHud: teammates' specials becoming ready, CTF flag banners; D15). A strip feed that errors is dropped.", """\
reference/gameplay_hud_trythis/build/feed/CHANGES.md) Then only where the template asked for it:
  * Screen.KillFeed FeedStyle = "Strip": the kill feed is the Figma strips (child GameplayScreen.StripFeed): rows built in
    code (no Kill1 template), 5 rows for 8 s; gold / red rows for the viewer's splat / splat (D12); event rows from
    :OnFeedEvent (MatchHud: teammates' specials becoming ready, CTF flag banners; D15). A strip feed that errors is dropped.
    (2026-10-29, old HUD cleanup) every strip feed is the bottom-left one (stage 6: the top-right rows and KillFeed's
    LeadInset went), and every template's KillFeed is a strip feed, FeedStyle or not (stage 8a: the pills went).
""")
cut(101, 103, "  * ScreenGui Design = \"Trythis\": no KeyBar pose", "]]", """\
  * ScreenGui Design = "Trythis": no KeyBar pose and no old "Grenade" key motion (GameplayHUDNew animates the new key
    hints); KeyBar's Visible (touch, the open map) is unchanged. (2026-10-29, the user: "Drop it") every template now:
    the V1 KeyBar landing (its pose at match start and on every respawn) went, and the Grenade key with its shortcut.
(2026-10-29, old HUD cleanup stage 8a: reference/final_gameplay_hud/build/cleanup/strip/stage8a/NOTES.md) Gone, with
everything only the deleted templates drew (build/cleanup/backup/templates): Top.TopBar (the score boxes, their bursts,
droplets, wiggle and lead shine; the timer, its heat, stamp and minute punches), Top.Roster (the top-10 kill bar), the
10-11 redesign top's other landings (Goal, Feed, Timer, ScoreL / ScoreR, Card1..10), the kill-feed pills (Kill1 copies,
their springs, their gold / red looks), ShowPoints ("+Np"), the always-hidden reload bar, the V1 KeyBar landing (the
user's pick, 2026-10-29) and the KeyBar's Grenade / Leaderboard shortcuts (the grenade's grey-out, :OnGrenade's punch).
Kept: the mode label and its goal line (MobileController measures them) with the mode label's landing (HudMotion
"Mode"), the toast, the crosshair rig glue and the hidden V1 parts that feed it, the bottom row's V1 parts (a later
stage). A template that still has Top.TopBar, Top.Roster or the two KeyBar shortcuts gets them hidden at bind
(RETIRED_PARTS); any KillFeed gets the strip feed.
]]
""")

# ---- requires, constants, types -------------------------------------------------------------------------------------
cut(108, 108, "local Icons = require(", "local Icons = require(")
cut(110, 110, "local TimerModel = require(", "local TimerModel = require(")
cut(115, 115, "local KillBarModel = require(", "local KillBarModel = require(")
cut(123, 123, "local FeedLook = require(script.FeedLook)", "local FeedLook = require(script.FeedLook)")
cut(125, 125, "local StripFeed = require(script.StripFeed) -- (2026-10-19, Trythis K1-K6) the strip kill feed (KillFeed FeedStyle", "local StripFeed", """\
local StripFeed = require(script.StripFeed) -- (2026-10-19, Trythis K1-K6) the strip kill feed (2026-10-29: on every KillFeed)
""")
cut(151, 151, "local OUTLINE = ", "local OUTLINE = ")
cut(153, 153, "local BAR_REFRESH = ", "local BAR_REFRESH = ")
cut(158, 166, "local FEED_ICON_SIZE = ", "local FEED_TEXT_PAD = ")
cut(172, 181, "local MOVE_TIME = ", "local POINTS_HOLD = ")
cut(187, 187, "local RUNTIME_PARTS = ", "local RUNTIME_PARTS = ", L(187, 187) + """\
-- (2026-10-29, old HUD cleanup stage 8a) parts nothing draws any more (the top bar, the top-10 kill bar, the KeyBar's
-- Grenade / Leaderboard shortcuts): hidden at bind where a template still has them (none on the Final HUD)
local RETIRED_PARTS = { "Top.TopBar", "Top.Roster", "KeyBar.GrenadeShortcut", "KeyBar.LeaderboardShortcut" }
""")
cut(210, 262, "type Card = {", "")  # Card and FeedRow (+ the blank line after FeedRow)
cut(294, 309, "type Side = {", "")  # Side (+ the blank line after it)

# ---- Fields ---------------------------------------------------------------------------------------------------------
cut(316, 319, "\t\t_teamColors: boolean,", "\t\t-- (nil without Redesign)", """\
⇥⇥-- (2026-10-11, HUD redesign) the screen's Redesign attribute (read once at bind), MatchHud's HudMotion (nil
⇥⇥-- without Redesign; _motion stays the MotionStyle string) and the mode label's landing state (nil without Redesign;
⇥⇥-- (2026-10-29, old HUD cleanup stage 8a) the top bar / kill bar / kill feed's went)
""")
cut(330, 340, "\t\t_left: Side,", "\t\t_barView: KillBarModel.View?,")
cut(342, 342, "\t\t_feedTemplate: GuiObject?,", "\t\t_feedTemplate: GuiObject?,")
cut(344, 346, "\t\t_rows: { FeedRow },", "\t\t_rowHome: UDim2,")
cut(376, 377, "\t\t_reloadBar: Frame?,", "\t\t_reloadFill: Frame?,")
cut(380, 380, "\t\t_pointsUntil: number,", "\t\t_pointsUntil: number,")
cut(404, 404, "\t\t-- name on the one in hand), and the Grenade / Leaderboard key bar (PC / console; touch keeps the slot row)", "\t\t-- name on", """\
⇥⇥-- name on the one in hand), and the key bar (PC / console; touch keeps the slot row; 2026-10-29: Trythis' hints only)
""")
cut(443, 443, "\t\t_spray: InkSplat.Spray?,", "\t\t_spray: InkSplat.Spray?,")
cut(445, 445, "\t\t-- (2026-10-19, Trythis) the strip feed (nil without KillFeed FeedStyle", "\t\t-- (2026-10-19, Trythis) the strip feed", """\
⇥⇥-- (2026-10-19, Trythis) the strip feed (nil without a KillFeed, when it can't be built or after 5 errors) and its errors,
""")

# ---- module numbers -------------------------------------------------------------------------------------------------
cut(455, 460, "-- (2026-10-05) the score box pop", "GameplayScreen.CardBumpTime = 0.22")
cut(461, 461, "-- (2026-10-10, gun inspect) the \"Inspect [V]\" key cap's pop", "-- (2026-10-10, gun inspect)", """\
-- (2026-10-10, gun inspect) the "Inspect [V]" key cap's pop when an inspect starts: x1.1 in 0.19 s (the 10-05 score box's)
""")
cut(464, 482, "-- (2026-10-08, user request: \"more tween wiggle\")", "GameplayScreen.CardDroplets = 4")

# ---- helpers / build ------------------------------------------------------------------------------------------------
cut(535, 604, "-- (2026-10-08) The wiggle in degrees", "")  # wiggleAngle, sideOf, addBurst
cut(705, 709, "local function initialsOf(", "")
cut(727, 887, "local function buildCard(", "")  # buildCard, rowInk, buildFeedRow

# ---- new() ----------------------------------------------------------------------------------------------------------
cut(892, 893, "\t-- (2026-10-19, Trythis K1-K6) Screen.KillFeed FeedStyle = \"Strip\": rows built in code", "\tlocal stripFeed = ")
cut(900, 900, "\t\t_teamColors = ", "\t\t_teamColors = ")
cut(911, 921, "\t\t_left = sideOf(", "\t\t_barView = nil,")
cut(923, 932, "\t\t_feedTemplate = ", "\t\t_rowHome = UDim2.new(),", """\
⇥⇥-- (2026-10-11) R5: 4 rows; (2026-10-16, GameplayHUDNew §7) that layout's feed: 5 rows for 8 s. (2026-10-29, old HUD
⇥⇥-- cleanup stage 8a) every kill feed is the strip feed: 5 rows, each for 8 s
⇥⇥_feed = FeedModel.new(StripFeed.Rows, StripFeed.Life),
""")
cut(957, 958, "\t\t_reloadBar = nil,", "\t\t_reloadFill = nil,")
cut(961, 961, "\t\t_pointsUntil = 0,", "\t\t_pointsUntil = 0,")
cut(1019, 1019, "\t\t_spray = nil,", "\t\t_spray = nil,")
cut(1027, 1032, "\t-- (2026-10-09) Splat motion: the bursts behind the score boxes and the droplet layer", "\tend", """\
⇥-- (2026-10-09) Splat motion: the droplet layer (InkFx). (2026-10-29, old HUD cleanup stage 8a) the bursts behind the score
⇥-- boxes and the score boxes' / cards' droplets went with the top bar; the layer is still made here first, as before
⇥-- (HudCallouts' countdown burst throws its droplets into it)
⇥if self._motion == "Splat" then
⇥⇥InkSplat.layer(root, "InkFx", 15)
⇥end
""")
cut(1037, 1043, "\t-- (2026-10-06, Gameplay Polishing) the parts other modules drive start hidden", "\tend", L(1037, 1043) + """\
⇥-- (2026-10-29, old HUD cleanup stage 8a) and the parts nothing draws any more stay hidden (none on the Final HUD)
⇥for _, path in RETIRED_PARTS do
⇥⇥local part = Ui.gui(root, path)
⇥⇥if part ~= nil then
⇥⇥⇥part.Visible = false
⇥⇥end
⇥end
""")
cut(1094, 1137, "\t-- Kill bar cards (slot order:", "\tend", """\
⇥-- (2026-10-19, Trythis K1-K6) the strip feed: its rows are built in code; one that can't be built leaves no rows.
⇥-- (2026-10-29, old HUD cleanup stage 8a) on every template's KillFeed: the kill bar cards and the pills cloned from
⇥-- Kill1 went (StripFeed keeps Kill1 / Kill2 hidden)
⇥local feedFrame = self._feedFrame
⇥if feedFrame ~= nil then
⇥⇥local ok, built = pcall(StripFeed.new, { Feed = feedFrame, Gui = gui, Store = self._store, Root = root })
⇥⇥if ok then
⇥⇥⇥self._strip = built
⇥⇥else
⇥⇥⇥warn("[GameplayScreen] the strip kill feed could not be built: " .. tostring(built))
⇥⇥end
⇥end
⇥-- (2026-10-11, HUD redesign) the mode label's landing (2026-10-29: the top's other runtime parts went)
⇥if self._rdTop ~= nil then
⇥⇥GameplayScreen._rdBind(self)
⇥end
""")
cut(1139, 1139, "\t-- Crosshair: ink fill height, ammo text + reload bar", "\t-- Crosshair:", """\
⇥-- Crosshair: ink fill height, ammo text (a copy of the Points text style), points.
""")
cut(1204, 1204, "\t\t-- (Group 356) an authored Crosshair.AmmoSlot (centre-anchored) places the ammo text, the reload bar under it",
    "\t\t-- (Group 356)", """\
⇥⇥-- (Group 356) an authored Crosshair.AmmoSlot (centre-anchored) places the ammo text. (2026-10-29, old HUD cleanup
⇥⇥-- stage 8a) the reload bar under it went: hidden since 2026-10-12 (the ink gauge shows a reload's progress)
""")
cut(1215, 1237, "\t\tlocal bar = Instance.new(\"Frame\")", "\t\tself._reloadFill = barFill")

# ---- the top: scores, timer, kill bar, Splat motion, wiggle ---------------------------------------------------------
cut(1458, 1511, "local function stepSide(", "")  # stepSide, _stepScores
cut(1536, 1837, "function GameplayScreen._stepTimer(", "")  # _stepTimer, barEntries, drawCard, _stepBar, _stepSplats, _stepWiggle

# ---- the 10-11 redesign top: only the mode label's landing stays (poseOf / motionScale / poseFrame byte-identical) ---
cut(1838, 1998, "--------", "", """\
------------------------------------------------------------------------------------------------
-- Redesign: the mode label's landing
------------------------------------------------------------------------------------------------

--[[
⇥(2026-10-11, HUD redesign: reference/hud_redesign/PLAN.md §1 and §2, D10) With the screen's Redesign attribute (read
⇥once at bind; without it self._rdTop is nil and none of this runs) MatchHud's HudMotion (options.Motion) lands the mode
⇥label at match start (HudMotion "Mode"): the pose's scale on its one "HudMotion" UIScale (made when it first moves, not
⇥archived), its turn added to its authored Rotation, written while it moves and once more at rest. Not on touch:
⇥MobileController lays the MAP button out under the label's live rect. Reduced motion: at rest (HudMotion's poses).
⇥(2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) the rest of the 10-11 top went with the
⇥parts it drew (only the deleted templates had them): R3a / R3b the kill-bar cards' greys, X stamps, droplets, rings and
⇥landings (Card1..10); the lead change's shine on the score splats and their landings (ScoreL / ScoreR); R7 the clock's
⇥heat, its number's stamp, the minute marks' punch and its landing (Timer); R5 the feed rows' shines and the feed's
⇥landing (Feed: the strips have their own entrance); the goal label's landing (Goal: the goal line made under the mode
⇥name lands with the mode label). Their numbers (RedesignFeedRows, CardGrey .. ClockMarks), their pure helpers
⇥(clockHeat, clockStamp, cardInk, cardGrey, leaderOf) and Inspect's RedesignTop went with them.
]]

local REST_POSE: HudMotion.Pose = { Scale = 1, Rotation = 0, Shown = true, Busy = false }

-- The mode label's landing state (self._rdTop).
type RdTop = {
⇥Mode: GuiObject?, -- ModeLabel
⇥ModeRotation: number,
⇥Posed: { [string]: boolean }, -- presence keys that moved last frame
}

""")
cut(2034, 2577, "-- (R7) The clock: its heat", "", """\
-- The state (new(), before the parts are built).
function GameplayScreen._rdNew(): any
⇥local rd: RdTop = {
⇥⇥Mode = nil,
⇥⇥ModeRotation = 0,
⇥⇥Posed = {},
⇥}
⇥return rd
end

-- The parts (new(), once the feed is built): the mode label and its authored tilt.
function GameplayScreen._rdBind(self: GameplayScreen)
⇥local rd: RdTop = self._rdTop
⇥local mode = Ui.gui(self._root, "ModeLabel")
⇥if mode ~= nil then
⇥⇥rd.Mode = mode
⇥⇥rd.ModeRotation = mode.Rotation
⇥end
end

-- One frame of the mode label's landing (Step, right after the feed).
function GameplayScreen._stepRedesignTop(self: GameplayScreen, frame: FrameInfo)
⇥local rd: RdTop? = self._rdTop
⇥if rd == nil then
⇥⇥return
⇥end
⇥poseFrame(self, rd, "Mode", rd.Mode, rd.ModeRotation, frame.Now, frame.Device == "Touch")
end

""")

# ---- kill feed --------------------------------------------------------------------------------------------------------
cut(2595, 2598, "\t-- (2026-10-11, HUD redesign) who splatted whom", "\tend")
cut(2630, 2630, "\tReturns whether a row was added: never on today's pills", "\tReturns whether a row was added", """\
⇥Returns whether a row was added: never without a strip feed.
""")
cut(2663, 2918, "local function rowFor(", "", """\
function GameplayScreen._layoutFeed(self: GameplayScreen, animate: boolean, now: number?)
⇥-- (2026-10-19, Trythis) a strip feed lays out its own rows (they leave at `now`). (2026-10-29, old HUD cleanup stage
⇥-- 8a) the pills' rows, their group layout and their slide springs went: without a strip feed there are no rows
⇥if self._strip ~= nil then
⇥⇥GameplayScreen._stripCall(self, "Layout", self._feed:GetItems(), now or self._now, animate)
⇥end
end

""")

# ---- crosshair: the reload bar, "+Np" ----------------------------------------------------------------------------------
cut(3290, 3290, "\t-- Ammo \"28 | 90\" and the reload bar.", "\t-- Ammo", """\
⇥-- Ammo "28 | 90" (and when a reload started: the gauge's rise).
""")
cut(3305, 3326, "\t\tlocal bar, barFill = self._reloadBar, self._reloadFill", "\tend", """\
⇥⇥-- (2026-10-29, old HUD cleanup stage 8a) the reload bar went (hidden since 2026-10-12); the reload's start still
⇥⇥-- feeds the gauge's rise (_reloadSeenAt) and the "RELOADING" stamp's clock
⇥⇥if reloading and self._reloadSeenAt == nil then
⇥⇥⇥self._reloadSeenAt = frame.ServerNow
⇥⇥⇥if self._rdAim ~= nil and self._rdAim.On then
⇥⇥⇥⇥self._rdAim.ReloadAt = frame.Now -- (2026-10-11, HUD redesign) "RELOADING" stamps in (_stepAim)
⇥⇥⇥end
⇥⇥elseif not reloading then
⇥⇥⇥self._reloadSeenAt = nil
⇥⇥end
⇥end
""")
cut(3441, 3452, "-- \"+Np\" by the crosshair when the viewer's score grows.", "")  # ShowPoints

# ---- device: the KeyBar's Grenade / Leaderboard shortcuts --------------------------------------------------------------
cut(3816, 3836, "\t-- (2026-10-08) the key bar: Grenade = the sub weapon's key (G)", "\tend", """\
⇥-- the hints' key caps per device. (2026-10-29, old HUD cleanup stage 8a) the KeyBar's Grenade / Leaderboard shortcuts
⇥-- (G / TAB, the Leaderboard one hidden on a pad) went: hidden at bind where a template still has them (RETIRED_PARTS)
⇥for _, pair in {
⇥⇥{ "Controls.LobbyKey", "Lobby" }, -- (2026-10-11) L; keyboard only
⇥⇥{ "Controls.SettingsKey", "Settings" },
⇥⇥{ "Controls.InspectKey", "Inspect" }, -- (2026-10-10, gun inspect) V; the d-pad's down on a pad
⇥⇥{ "Actions.ReloadKey", "Reload" },
⇥⇥{ "Actions.MapKey", "Map" },
⇥} do
⇥⇥local key = Ui.find(root, pair[1] .. ".Keycap.Key")
⇥⇥if key ~= nil and key:IsA("TextLabel") then
⇥⇥⇥key.Text = KeyHints.text(pair[2], device)
⇥⇥end
⇥end
""")
cut(3914, 3914, "-- Grenade / Leaderboard bar (the open map hides the hint and the bar", "-- Grenade", """\
-- key bar (the open map hides the hint and the bar; the plate stays, as the slot column did).
""")

# ---- the aim area: the KeyBar's landing, the Grenade shortcut ----------------------------------------------------------
cut(3989, 3991, "\t  KeyBar          (R3d) \"Grenade\" greys out", "\t                  :OnGrenade punches it (x1.12); Pose \"KeyBar\"", """\
⇥  KeyBar          (2026-10-29, old HUD cleanup stage 8a) nothing here any more: the Grenade shortcut's grey-out and
⇥                  punches went with the shortcut, and the bar's landing (Pose "KeyBar") with the user's "Drop it"
""")
cut(3998, 4001, "\tReduced motion: no scale / slide motion and no shines", "\tMatchHud (helper C) calls :OnShot / :OnHit / :OnSplat / :OnGrenade.", """\
⇥Reduced motion: no scale / slide motion and no shines (the colours and the edges' still glow stay). The HP number's
⇥transparency is written only while no UiScreens fade runs on the screen (a fade writes back what it recorded when it
⇥ends; the next frame corrects it); the low-health edges are rewritten every frame they show.
⇥MatchHud (helper C) calls :OnShot / :OnHit / :OnSplat ((2026-10-29) :OnGrenade went with the Grenade shortcut; MatchHud
⇥skips a method the screen lacks).
""")
cut(4022, 4023, "local GRENADE_GREY = ", "local GRENADE_DIM, GRENADE_FADE, GRENADE_BACK, GRENADE_THROW = ")
cut(4029, 4029, "type AimLook = { Object: Instance, Property: string, Base: number }", "type AimLook = ")
cut(4078, 4086, "\t-- key bar", "\tGrenadeVisibility: number,")
cut(4210, 4239, "-- Every visible transparency under `root`", "")  # looksOf
cut(4298, 4321, "local subCosts: ", "")  # subCosts, grenadeReady
cut(4433, 4457, "-- (R3d) Whether `ink` pays for a utility", "")  # grenadeAffordable, grenadeLook
cut(4504, 4511, "\t\tGrenadeKey = nil,", "\t\tGrenadeVisibility = 1,")
cut(4523, 4524, "\tlocal root = self._root", "\t-- the crosshair: HudBloom carries", L(4524, 4524))  # (4 copies of the line alone)
cut(4583, 4595, "\t-- the key bar and \"Grenade\" (its label and key cap fade together)", "\tend", """\
⇥-- (2026-10-29, old HUD cleanup stage 8a) no key bar parts: its landing went (the user: "Drop it"; GameplayHUDNew.Trythis
⇥-- moves the key hints) and so did the Grenade shortcut's
""")
cut(4802, 4841, "local function stepAimKeyBar(", "")
cut(4914, 4914, "\tstepAimKeyBar(self, aim, now, entry, reduced, still, motion)", "\tstepAimKeyBar(")
cut(5061, 5061, "\taim.GrenadeOk, aim.GrenadeAt, aim.GrenadeThrowAt = ", "\taim.GrenadeOk, ")
cut(5134, 5134, "\tlocal grenade = aim.Parts.Grenade", "\tlocal grenade = ")
cut(5146, 5151, "\t\tGrenade = {", "\t\t},")
cut(5195, 5202, "", "end")  # the blank line + OnGrenade
cut(5205, 5205, "-- (2026-10-16, GameplayHUDNew D25 / D26) The feed pills' looks; the hit goo and the dropping ink", "-- (2026-10-16", """\
-- (2026-10-16, GameplayHUDNew D26) The hit goo and the dropping ink
""")
cut(5288, 5305, "", "end")  # the blank line + _stepFeedLooks

# ---- Step, Reset, Inspect, Destroy -----------------------------------------------------------------------------------
cut(5317, 5321, "\tself:_stepScores(frame.Now)", "\tself:_stepWiggle(frame)")
cut(5325, 5326, "\tself:_fitFeed()", "\tself:_stepFeed(frame)")
cut(5330, 5331, "\tself:_stepFeedLooks(frame)", "\tself:_stepRedesignTop(frame)", """\
⇥self:_stepRedesignTop(frame) -- (2026-10-11, HUD redesign) (2026-10-29) the mode label's landing
""")
cut(5347, 5359, "-- A new round: the feed and the bar start over.", "\tend", """\
-- A new round: the feed starts over.
function GameplayScreen.Reset(self: GameplayScreen)
⇥self._feed:Clear()
⇥self:_layoutFeed(false)
⇥table.clear(self._feedEvents) -- (2026-10-19, Trythis) a new round's events are new
""")
cut(5386, 5390, "\tLeft: { Team: number, Score: string },", "\tLocalRank: number?,")
cut(5417, 5419, "\t-- (2026-10-11, HUD redesign) the top's redesign state (_rdInspect", "\tFeedLooks: { string },", """\
⇥FeedLooks: { string }, -- (2026-10-16, D25) each feed item's look, oldest first: its strip row's ("?" without one)
""")
cut(5425, 5447, "\tlocal bar = {}", "\t-- pictogram in brackets: \"[TidalSlam]\", \"[Skull]\").", """\
⇥-- (Chat 42) What each row SHOWS, oldest first. (2026-10-29, old HUD cleanup stage 8a) only strip rows now: an item
⇥-- without one reads "killer > ? > victim"
""")
cut(5467, 5469, "\t\tlocal row = rowFor(self, item.Id)", "\t\ttable.insert(feedLooks, if row ~= nil then row.Look else \"?\")", """\
⇥⇥table.insert(feed, string.format("%s > ? > %s", item.KillerName, item.VictimName))
⇥⇥table.insert(feedLooks, "?")
""")
cut(5490, 5491, "\t\t\"KeyBar.GrenadeShortcut.GrenadeKey\",", "\t\t\"KeyBar.LeaderboardShortcut.LeaderboardKey\",")
cut(5526, 5530, "\t\tLeft = { Team = self._left.TeamId", "\t\tLocalRank = ")
cut(5561, 5561, "\t\tRedesignTop = GameplayScreen._rdInspect(self),", "\t\tRedesignTop = ")
cut(5564, 5564, "\t\tStripFeed = stripView, -- (2026-10-19, Trythis) the strip rows (design px), the inset, the font", "\t\tStripFeed = ", """\
⇥⇥StripFeed = stripView, -- (2026-10-19, Trythis) the strip rows (design px and on the screen), the font (nil: no strip feed)
""")
cut(5592, 5598, "\tif self._spray ~= nil then", "\tend", """\
⇥self._rdTop = nil -- (2026-10-11, HUD redesign) the mode label's landing stops (its UIScale stays, as before)
""")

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
