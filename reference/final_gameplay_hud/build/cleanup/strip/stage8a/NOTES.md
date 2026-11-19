# Stage 8a: GameplayScreen's top, its pill feed and the V1 KeyBar landing out (2026-10-29)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. Before copies: `dump/view1222/src` (live
Studio byte for byte at 12:22Z), staged with `tools/stage_before.py stage8a view1222 ...` (7 edited, 20 read for proof).
GameplayScreen is the 228,640-byte file the audit read (`report/OLD_BRANCHES.md` §9; FeedLook §10, same bytes).
MatchHud (stage 4's after, 148374 / 2521374069) is verified, **not written**. Edit scripts: `edits/GameplayScreen.py`,
`edits/FeedLook.py`, `edits/HudCallouts.py`, `edits/HudScreens_spec.py`, `edits/StripFeed_spec.py`,
`edits/HudRedesignCallouts_spec.py`, `edits/HudRedesignAim_spec.py`. Each asserts the first and last line of every range it
cuts (and that the range is unique in the file); the HudScreens one also asserts the whole file is 71847 / 143902306.
Apply: `python3 -I tools/patch_stage.py stage8a` (or name them). Studio snippets: `preview.lua` / `push.lua` / `run.lua`
(`tools/gen_stage_lua.py stage8a`) and `ab.lua` (stage 7's with this stage's files; filters Hud/, CrossPlatform/,
SuperJump/, Quests/).

## The split: 8a here, 8b next
Everything the brief listed is unreachable on FinalV2 (proof below), but one stage would cut ~3,300 of GameplayScreen's
5,610 lines and also change MatchHud. 8a takes the part that needs **no MatchHud edit**:
- **8a (this stage):** the top bar, timer and scores (Top.TopBar) with their Splat bursts / droplets / wiggle; the top-10
  kill bar (Top.Roster); the 10-11 redesign top except the mode label's landing (live); the pill kill feed and FeedLook's
  pill-only helpers; ShowPoints and the always-hidden reload bar; the V1 KeyBar landing (the user's pick) with the
  Design "Trythis"-only checks; the KeyBar's Grenade / Leaderboard shortcuts (they live in the same aim function as the
  landing); HudCallouts.inkName (the lead's addition).
- **8b (next, not done):** the bottom row's V1 parts: Loadout slots (+ the SwitchSlot click), the SpecialBtn, the
  HealthBar (+ its aim parts: the "Health" pose, the HP number, the heal shine, the pour), Killstreak, WeaponPanel (+ the
  aim panel and switch), the Controls key column (R1 pills, the Inspect / Lobby rows, `SetLobby` and MatchHud's call to
  it, `options.Lobby`, the Inspect cap bump), the Actions hint entries that are only hidden, MatchHud's BombEvent hook
  (it now feeds nothing), and **the toast** (MatchHud's `SetToast`: a Decision with the rollback impact, see Decision 5).
  8b edits MatchHud, so the CombatTextScreen wiring check (stage 4's rule) comes with it.

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 228640 / 2929813250 / 5610 | 154232 / 822327928 / 3638 | -74,408 B: the top bar / timer / scores, the kill bar, the redesign top but the mode label's landing, the pills, ShowPoints, the reload bar, the V1 KeyBar landing, the KeyBar shortcuts; + RETIRED_PARTS (hidden at bind) |
| `MatchHud.Screens.GameplayScreen.FeedLook` | 12272 / 1280727841 / 326 | 4498 / 3910915711 / 123 | the pill-only helpers out (capture, apply, hold, nameColor, edgeOf, enabled, GlowBlur / GlowSpread) |
| `MatchHud.Screens.HudCallouts` | 60864 / 3305414927 / 1385 | 59396 / 1704153579 / 1348 | `inkName` out (+ its TeamConfig require and the ReplicatedStorage service only it used); 56 functions byte-identical |
| `Tests.Hud.HudScreens.spec` | 71847 / 143902306 / 1489 | 71707 / 1002468619 / 1482 | GameplayScreen describe 2 -> 1 case: feedGroup's case out; the feed case renamed (a KillFeed without FeedStyle gets the strip feed) |
| `Tests.Hud.StripFeed.spec` | 49204 / 1115574945 / 1032 | 49516 / 3225868264 / 1034 | 18 cases: the MapStyle / Design case renamed, its KeyBar line now expects no pose part |
| `Tests.Hud.HudRedesignCallouts.spec` | 27256 / 3762360260 / 532 | 26584 / 1069940852 / 520 | 9 -> 8 cases: the inkName case (and its describe, and the TeamConfig require) out |
| `Tests.Hud.HudRedesignAim.spec` | 13801 / 2348184429 / 299 | 16042 / 3665044788 / 342 | 5 -> 6 cases: the reload-bar case expects no ReloadBar; + the mode label lands / the key bar doesn't |

**Not written** (checked, no change needed; before copies staged):
- `UIController.MatchHud` (148374 / 2521374069). Every call into GameplayScreen reaches kept code with the same signature:
  `new` (its options table: Motion / SwitchSlot / Lobby fields unchanged), `Reset`, `Step`, `SetMapOpen`, `SetLobby`
  (8b), `SetToast`, `SetInspecting`, `OnElimination`, `OnDamaged`, `MountMinimap`, `GetMinimapFrame`, `Inspect`,
  `Destroy`, the static `slotWeapon` / `inkPerRound` / `remaining` / `mapKeyText`, and `_gameplayCall` for `OnRefused` /
  `OnFeedEvent`. `hudFeedback(self, "OnGrenade", ...)` (the BombEvent hook) looks the method up first and skips a screen
  without it (MatchHud :423-431), so dropping `GameplayScreen.OnGrenade` needs no MatchHud line. Stale comments only
  (Optional hunks).
- `GameplayScreen.StripFeed` (62109 / 3442996267): `StripFeed.new` never read FeedStyle (only `StripFeed.enabled`, whose
  one caller was GameplayScreen); it hides Kill1 / Kill2 itself (:959-966). Its header :5-7 and :393 are stale (Optional).
- `HudMotion` (14449 / 3916907438): not edited (the brief). Its "KeyBar" key: see "The user's pick".
- `GameplayHUDNew.Trythis` (32267 / 3206988191): its hint motion uses its own UIScales on the buttons ("TrythisPose" /
  "TrythisPop"), never on Screen.KeyBar; untouched.
- `InkWarning` (6273 / 2975862384): copies `Crosshair.Points.Label` and `Actions.ReloadKey.Keycap` at bind; both lookups
  and the parts are unchanged.
- **`GameplayHUDNew.Final.Announce` (95662 / 959604348), `Tests.Hud.FinalAnnounce.spec` (76104 / 2615235951): read only.**
  Neither names inkName, FeedLook, ReloadBar, ShowPoints, KeyBar, TeamConfig or any removed GameplayScreen member
  (grep), so **"Waiting on the lead": nothing** (no FinalAnnounce.spec hunk is needed for 8a). Their sums in view1222 will
  change with the lead's edit; 8a doesn't depend on them.
- Specs that reach GameplayScreen and pass unchanged: binds on the live template (HudPolish, CrosshairRig, CrosshairNew,
  HudCues via MatchHud, FinalHud, GameplayHUDNew, TouchLayout, MapHint), its static helpers (HudText, Leaderboard,
  StudioTrip), InkWarning's copies of the hidden V1 parts (HudOverlays).

## The audit's list, checked item by item
The audit's §9 line numbers match the 228,640-byte file exactly (it did not change since 10-27).

**Cross-cutting findings**
1. *Hidden V1 parts feed live code*: **kept, paths untouched.** `Crosshair.InkTank.Fill` (`_inkFill`, the tank, `_stepTank`,
   `_stepBubbles` byte-identical, `_stepCrosshair`'s fill block unchanged), `Crosshair.Points.Label` (the Ammo copy;
   InkWarning's copy), `Actions.ReloadKey.Keycap` (its `{ "Actions.ReloadKey", "Reload" }` key-text entry kept), `ModeLabel`
   (+ its goal line: the goal / toast copies, `_stepMode` byte-identical, its landing below).
2. *"Trythis" checks don't cover "Final"*: **resolved by the user** ("Drop it"): both checks went with the landing.
3. *Settings preview*: done in stages 1 / 3. 4. *Per-frame Visible flip*: done in stage 4.
5. *Dead in every design*: **ShowPoints out** (no caller since 10-10: grep), **the reload bar out**. (HudCallouts.inkName
   out too: the lead's addition. The quest call-out stays: the Quest Completed banner's backup.)
6. *Rollbacks the old code still serves*: see Risks.
7. *Specs*: the V1 spec cases went on 10-28; the 4 that still reached 8a's code are edited (below).
8. *Order*: this is step (8), first half.

**§9 "Still runs on FinalV2"**: every item kept: the strip-feed glue (FeedModel queue, `OnElimination`, `OnFeedEvent`
byte-identical, the strip branch of `_layoutFeed`), the rig glue (`rigCall`, Step / Render / SetPose / Shot / Hit /
Refused), the hidden InkTank, the hidden reticle's bloom, EnemyInkBorder + HitInk (byte-identical), LowHealthEdge and the
scrims (`stepAimHealth`, `_aimScrims` byte-identical), KeyBar visibility and Actions hidden (`_showParts` byte-identical),
the touch positions, the minimap mount and Minimap.Keycap text, ModeLabel + goal line. **The V1 KeyBar landing**: out
(the user's pick).

**§9 "V1 parts that no longer run"**, each checked against the FinalV2 tree (`dump/live1029/tree.json`: Screen's 29 children;
`backup/templates/GameplayHUDScreen_FinalV1.rbxm` read with `tools/rbxl_dump.js` for the subtrees: every Screen child has the
same descendant count as on FinalV1 except the added XPFeed):
| Item | On FinalV2 | 8a |
|---|---|---|
| top bar, timer, scores (Top.TopBar) | no `Screen.Top` | **out**: sideOf / addBurst / stepSide / `_stepScores` / `_stepTimer` / wiggle / Splat punches |
| top-10 kill bar (Top.Roster) | no `Screen.Top` | **out**: buildCard / drawCard / barEntries / `_stepBar` / the card punches |
| the 10-11 redesign top (:1838-2576) | only `ModeLabel` exists | **out but the mode label's landing** (it poses ModeLabel at match start on PC: live) |
| pill feed (Kill1 without "Strip") | FeedStyle "Strip": the pill path never ran | **out**; every KillFeed gets the strip feed (Decision 1) |
| Loadout slots, special, HealthBar | absent | 8b |
| Killstreak, WeaponPanel | absent | 8b |
| old key column (Controls) | absent | 8b |
| KeyBar Grenade / Leaderboard shortcuts | KeyBar has LobbyBtn / GrenadeBtn / BoardBtn / SettingsBtn only | **out** (with the landing's function) |
| card minimap (MapStyle not "Round") | Round | kept (later sub-stage) |
| toast | **made at bind** (a copy of ModeLabel.Mode under Screen, placed by ToastSlot), hidden by SetMapOpen | **kept** (Decision 5: 8b) |
| ShowPoints | no caller | **out** |
| the reload bar | made at bind, hidden every frame | **out** (Decision 3) |

**§9 "Keep (shared)"**: `remaining`, `slotWeapon`, `inkPerRound`, `healthColor` + `HealthPulse`, `mapKeyText`, `goalText`:
byte-identical. **§10 FeedLook**: confirmed (kindOf / pop are StripFeed's; nameColor / edgeOf / capture / apply / hold only the
pills'). Beyond the audit: `FeedLook.enabled` (the FeedColors switch) was the pills' only too: out. `iconColor` and `Looks`
are kept as the brief says, but **StripFeed does not call them** (stage 6 removed their last StripFeed use): after 8a they
have no game caller (later tidy). **§1 MatchHud**: its GameplayScreen-only pieces (`OnGrenade`'s BombEvent hook, the toast
line, the Lobby row) are 8b's.

## The user's pick: the V1 KeyBar landing (2026-10-29)
Asked "Drop the old V1 landing animation from the key hints?", the user answered, word for word: **"Drop it"**.
- **What the player stops seeing:** at match start, the whole key-hint bar (Screen.KeyBar: the K / TAB / G / L hints)
  shrunk to nothing (x0.001) until 0.86 s, then landing x0.15 -> x1.04 -> x1 with a 4 degree turn (HudMotion "KeyBar",
  Panel preset, done at 1.82 s); and again at every respawn (hidden for the first 0.22 s of the reland, landed by 1.18 s).
  It played **on top of** Trythis' own hint motion (H1: each hint rises 24 px and fades in, Lobby first, from 1.0 s after
  the intro cue). Now only Trythis' motion plays at match start, on a bar at full size; at a respawn the hints simply stay
  (Trythis has no reland step).
- **Code:** `_buildAim` no longer makes `aim.Parts.KeyBar` (a "HudMotion" UIScale, Archivable false, on Screen.KeyBar) and
  `stepAimKeyBar` is gone (its pose half and its Grenade half), with the two Design = "Trythis" checks that existed only to
  skip it (:4584-4586, :4803-4804). `_showParts`' `KeyBar.Visible` (touch, the open map) is byte-identical; nothing else in
  GameplayScreen writes the KeyBar.
- **HudMotion's "KeyBar" key** (INTRO 0.86 s, RELAND 0.22 s; HudMotion.lua :76, :93) is now **read by nothing**:
  GameplayScreen's `stepAimKeyBar` was its only reader (grep: GameplayHUDNew reads Health / Ability1-3 / Mode, Trythis
  `Since("Timer")`). It stays as dead data in IntroSteps / RelandSteps / Keys until the HudMotion stage; it is not the
  last step of either table (INTRO ends with Key3 at 2.04 s, RELAND with Ability3 at 1.31 s), so dropping it later will
  not change IntroLength (2.99 s) or RelandLength. Also read by nothing after 8a: Goal, Feed, ScoreL, ScoreR, Card1..10.

## GameplayScreen: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 10-20, 22-27 | 1760 -> 785 | header: Top.TopBar / Top.Roster / TeamColors and the pill KillFeed / reload bar / "+Np" entries -> dated notes |
| 66-78, 84-96 | 2770 -> 2520 | header: the pills' slide and Polishing2 layout, the Splat score / card motion, the FeedLook pills, the Trythis strip bullet: rewritten with dated notes (WeaponPanel / KeyBar / HitInk text kept) |
| 101-103 | 186 -> 1461 | the Trythis KeyBar bullet + "Drop it"; + the dated stage-8a paragraph (what went, what stays, what a template gets) |
| 108, 110, 115, 123 | 313 -> 0 | requires: Icons, TimerModel, KillBarModel, FeedLook |
| 125 | comment | the StripFeed require: "on every KillFeed" |
| 151, 153, 158-166, 172-181 | 1554 -> 0 | OUTLINE (the reload bar's), BAR_REFRESH, FEED_* (pill), MOVE_TIME, FEED_SPRING / ENTER / EXIT, POINTS_HOLD |
| 187 | +3 lines | RETIRED_PARTS = { "Top.TopBar", "Top.Roster", "KeyBar.GrenadeShortcut", "KeyBar.LeaderboardShortcut" } |
| 210-262, 294-309 | 2564 -> 0 | the Card, FeedRow and Side types |
| 316-346, 376-380, 404, 443-445 | fields | `_teamColors`, `_left` / `_right` / `_timer*`, `_cards` .. `_barView`, `_feedTemplate`, `_rows` / `_rowStep` / `_rowHome`, `_reloadBar` / `_reloadFill`, `_pointsUntil`, `_spray` out; `_rdTop` / `_keyBar` / `_strip` comments |
| 455-482 | 1549 -> 124 | ScoreBump / CardBump, Wiggle*, ScorePunch / CardPunch, HudNewLayout / HudNewFeedRows / HudNewFeedLifetime, Score / CardDroplets out; InspectBump kept (8b) with its comment |
| 535-604, 705-709, 727-887 | 8204 -> 0 | wiggleAngle, sideOf, addBurst, initialsOf, buildCard, rowInk, buildFeedRow |
| 892-1019 (new's fields) | | `stripFeed` local, `_teamColors`, the top / bar / pill / reload / spray fields out; `_feed = FeedModel.new(StripFeed.Rows, StripFeed.Life)` |
| 1027-1032 | 290 -> 380 | the Splat block: `InkSplat.layer(root, "InkFx", 15)` only (the same call at the same place; the bursts and the Spray object went) |
| 1037-1043 | +7 lines | after RUNTIME_PARTS' hide, the RETIRED_PARTS hide (Decision 2) |
| 1094-1137 | 1640 -> 768 | the kill bar cards and the pill rows out; the strip feed built on any KillFeed; `_rdBind` call kept |
| 1139, 1204, 1215-1237 | 1025 -> 313 | the ReloadBar (+ UICorner, Fill, UICorner) no longer made |
| 1458-1511, 1536-1837 | 12733 -> 0 | stepSide, `_stepScores`, `_stepTimer`, barEntries, drawCard, `_stepBar`, `_stepSplats`, `_stepWiggle` (`remaining` 1512-1534 byte-identical between them) |
| 1838-1998 | 8819 -> 1917 | the redesign section: header, doc (what stays: the mode label's landing; what went), REST_POSE, a 3-field RdTop |
| 1999-2033 | identical | poseOf, motionScale, poseFrame: byte-identical |
| 2034-2577 | 18461 -> 786 | stepClock .. `_rdDestroy` out; `_rdNew` / `_rdBind` / `_stepRedesignTop` keep the mode label only |
| 2595-2598, 2630 | | OnElimination's splatter record; OnFeedEvent's doc |
| 2663-2918 | 10570 -> 454 | rowFor, feedGroup, fitRow, drawRow, `_fitFeed`, feedSpring, placeRow, the pill half of `_layoutFeed`, `_stepFeed` |
| 3290, 3305-3326 | 950 -> 573 | `_stepCrosshair`: the reload bar's writes and the "+Np" hide out; the reload's start (`_reloadSeenAt`, the RELOADING stamp's clock) kept |
| 3441-3452 | 389 -> 0 | ShowPoints |
| 3816-3836, 3914 | 1140 -> 792 | `_stepDevice`: the two KeyBar shortcut entries and the Leaderboard shortcut's per-device Visible out (Controls.* / Actions.* entries kept, in order) |
| 3989-4001 | 708 -> 717 | the aim doc: the KeyBar bullet and :OnGrenade |
| 4022-4029, 4078-4086 | 413 -> 0 | GRENADE_* constants, the AimLook type, the Aim type's key-bar fields |
| 4210-4239, 4298-4321, 4433-4457 | 3037 -> 0 | looksOf, subCosts + grenadeReady, grenadeAffordable + grenadeLook |
| 4504-4511, 4523, 4583-4595 | 994 -> 182 | `_buildAim`: the grenade fields, the now-unused `root` local, the KeyBar / Grenade parts (+ a dated comment) |
| 4802-4841, 4914 | 1626 -> 0 | stepAimKeyBar and its call |
| 5061, 5134, 5146-5151 | 352 -> 0 | `_aimReset` / `_aimInspect`: the grenade lines |
| 5195-5205 | 387 -> 69 | OnGrenade; the section title |
| 5288-5305 | 679 -> 0 | `_stepFeedLooks` |
| 5317-5331 | 386 -> 98 | Step: the 8 removed steps' calls |
| 5347-5359 | 465 -> 220 | Reset: the spray clear, the bar's keys, `_rdReset` |
| 5386-5419 | | Inspection type: Left / Right / Timer / Bar / LocalRank / RedesignTop out; FeedLooks' comment |
| 5425-5447, 5467-5469, 5490-5491, 5526-5530, 5561, 5564 | | Inspect: the bar, the pill fallback (`rowFor`), the KeyBar shortcut hints, the 5 top fields, RedesignTop; StripFeed's comment |
| 5592-5598 | 210 -> 111 | Destroy: the spray destroy and `_rdDestroy` -> `self._rdTop = nil` (what `_rdDestroy` did on FinalV2) |

## FeedLook / HudCallouts: what changed
- **FeedLook** (before lines): 3-28 header rewritten (kindOf / pop for StripFeed; the dated stage-8a paragraph); 31-32 the
  UiScale require; 47-67 StrokeHome / LabelHome / Base; 71 YELLOW; 98-99 GlowBlur / GlowSpread; 108-112 `enabled`;
  113-114 kindOf's comment (its `enabled` parameter stays: StripFeed passes true); 154-159 nameColor; 169-325 edgeOf /
  capture / apply / hold. kindOf, pop, iconColor, lookOf, Looks, Pop* byte-identical.
- **HudCallouts**: 45-47 the inkName lines of the header -> a dated note; 76 `ReplicatedStorage`, 79 `TeamConfig` (inkName's
  only users); 305 the section title; 308-341 `inkName`. The quest call-out and every other function are byte-identical
  (56 of 56).

## Decisions
1. **Every KillFeed gets the strip feed, FeedStyle or not** (the pills went). GameplayScreen builds StripFeed on
   `Screen.KillFeed` whenever there is one and makes its queue 5 rows / 8 s; `StripFeed.new` never read FeedStyle and hides
   the template's Kill1 / Kill2 itself. On FinalV2 nothing changes (it had FeedStyle "Strip"). On a pill template (every
   rollback but FinalV1 / TrythisCards / TrythisPlates) the rows draw where the live ones do (x 41, y 802-961: stage 6's
   rule), over whatever that template has bottom left; no template's KillFeed clips (ClipsDescendants false in all 13 backed-up
   HUD templates that have one: `scratchpad/stage6/all_*.json`). Rejected: (B) no rows at all (hide Kill1 / Kill2): stage 6 kept the kill feed for the same reason ("a
   shared part the live HUD still draws"); (C) keep the pills: the brief removes them. HudScreens' renamed case proves it.
2. **Parts nothing draws any more are hidden at bind (RETIRED_PARTS)**: `Top.TopBar`, `Top.Roster`,
   `KeyBar.GrenadeShortcut`, `KeyBar.LeaderboardShortcut`, so a revived rollback shows no sample scores, timer, empty
   cards or key texts that no longer change per device (stage 4's rule: hide once at bind, no errors, nothing
   half-drawn). `Top.GoalLabel` stays drawn (the goal text), and so does `Top` itself (SetMapOpen still hides it under the
   map). None of the four paths exists on FinalV2: 0 writes there.
3. **Never-shown runtime parts are no longer made** (stage 7's Decision 5 precedent): the ReloadBar (Frame + UICorner +
   Fill + UICorner, made hidden at bind, written Visible = false every frame and resized / tinted, hidden, during a
   reload). Nothing reads it (grep: only HudRedesignAim's reload case, now asserting it is gone). With the user's pick,
   the KeyBar's "HudMotion" UIScale is not made either: 5 fewer runtime instances on FinalV2 in all.
4. **The 10-11 redesign top keeps only the mode label's landing.** On FinalV2 `_stepRedesignTop` wrote only that (ModeLabel's
   "HudMotion" UIScale + Rotation during the intro's "Mode" step, never on touch); poseOf / motionScale / poseFrame stay
   byte-identical and get the same arguments. The KillFeed's "Feed" landing went: it only ran without a strip feed, which
   on FinalV2 means the strip feed failed (5 errors) and the frame is empty. Inspect's `RedesignTop` went (no reader).
5. **The toast stays for 8b.** A FinalV2 path reaches it: the bind makes it (a copy of ModeLabel.Mode under Screen, placed
   by ToastSlot, hidden) and `SetMapOpen(true)` writes its Visible. On FinalV2 `SetToast` gets nil every frame (HudCallouts'
   `HasPrompt()` is true on Final). On every rollback template it is the notifications' only line (GO!, OVERTIME!, "1
   MINUTE LEFT!", toasts; stage 7). So: decide it in 8b together with MatchHud's `SetToast`: either keep both (rollbacks
   keep their notifications) or drop both (rollbacks show none, and the bind stops making the hidden Toast).
6. **`GameplayScreen.OnGrenade` is removed**; MatchHud's BombEvent hook still runs and `hudFeedback` skips a screen without
   the method (before: it only set `GrenadeThrowAt`, read by the removed grenade punch). The hook itself goes in 8b.
7. **Inspect** loses Left, Right, Timer, Bar, LocalRank, RedesignTop, RedesignAim.Grenade and the two KeyBar-shortcut
   Hints. Readers: none (grep over the tree, the kits and `build/polish/playtest/snippets.lua`). Feed / FeedLooks read the
   same on FinalV2 (an item without a strip row was "killer > ? > victim" / "?" before too).
8. **FeedLook**: `enabled` went with the pills (the audit's list missed it); `iconColor` / `Looks` stay per the brief.
9. **The InkFx layer**: GameplayScreen still makes it first, with the same call (`InkSplat.layer(root, "InkFx", 15)`);
   its own Spray object (never launched on FinalV2) went, with its per-frame `Step` (no droplets: no writes), `Clear` and
   `Destroy` (empty pool: no writes).
10. **HudCallouts.inkName** went with its spec case; the quest call-out stays (the lead).
11. **HudScreens.spec** (the lead's file, handed to 8a): 5 minimal hunks (listed under Spec cases); the CombatTextScreen
    cases (the Ink look's shoulder spot, inset, running total, splat pin) are byte-identical. Pre-existing and left
    alone: its unused `TweenService` and `FeedLook` requires.

## Live behaviour verified untouched, and how
**FinalV2's parts** (live1029 tree + the FinalV1 backup, same subtrees but XPFeed): no `Screen.Top`, `Loadout`,
`HealthBar`, `Controls`, `WeaponPanel`, `Killstreak`, root `InkTank`; KillFeed = Kill1 + Kill2 (FeedStyle "Strip");
KeyBar = LobbyBtn / GrenadeBtn / BoardBtn / SettingsBtn; Crosshair = InkTank (Fill, ReadyLine), Points (Label), AmmoSlot,
Reticle; Actions = ScoreboardKey / QuickMeleeKey / ReloadKey; ModeLabel.Mode; ToastSlot; Minimap MapStyle "Round". The
ScreenGui: Design "Final", Layout "GameplayHUDNew", Redesign true, no MotionStyle (so "Splat"), AmmoCount false.

**Bind writes on FinalV2, in order** (before -> after):
1. `InkSplat.layer(root, "InkFx", 15)` -> the same call (the Spray object made no instance).
2. RUNTIME_PARTS' 6 `Visible = false` -> same. (new) RETIRED_PARTS: 0 writes (none of the 4 paths exists).
3. Device layouts (reads), the goal copy under ModeLabel and the Toast copy under Screen -> same lines, unchanged.
4. Kill bar cards (Top.Roster absent) and pill rows (`not stripFeed` false): 0 writes before -> code gone.
5. `pcall(StripFeed.new, { Feed, Gui, Store, Root })` -> the same call with the same table.
6. `_rdBind`: 0 instance writes before (no cards, no Top.TopBar.Timer / Top.GoalLabel, the sides have no Blob, no rows) and
   after (ModeLabel and its Rotation into Lua fields).
7. The tank, the rig (+ reticle hidden), EnemyInkBorder + HitInk, the Ammo copy, `Points.Visible = false`, the hint hides
   (Actions.ScoreboardKey / QuickMeleeKey), `_buildAim`'s HudBloom / HudFlash / Ammo UIScale / LowHealthEdge hide / scrims:
   same lines. **Not made any more:** the ReloadBar's 4 instances (Decision 3) and KeyBar's "HudMotion" UIScale (the user).

**Step writes on FinalV2**: `_stepDevice` (on a device change: `_showParts`, ReloadKey's key text, the device layouts, the map
key): same writes in the same order (the two shortcut entries and the Leaderboard shortcut found nothing). `_stepMode`:
byte-identical. The removed `_stepScores` / `_stepTimer` / `_stepBar` / `_stepSplats` / `_stepWiggle` wrote nothing (sides
without a Box return at once; no `Top.TopBar.Timer.Time`; no cards: `_stepBar` returned on `#_slotHomes == 0`; the spray
never had a droplet). The feed's Step / `_layoutFeed` (strip branch, same call) and the strip Step: same. The removed
`_fitFeed` / `_stepFeed` / `_stepFeedLooks` looped over no rows. `_stepRedesignTop`: only the Mode pose wrote, and it still
does (Decision 4). `_stepCrosshair`: the same writes except the ReloadBar's and the "+Np" hide (Points stays hidden from
bind: it never wrote). `_stepEnemyBorder`, `_stepHitInk`, the 8b steps, `_stepAim` (minus `stepAimKeyBar`: on Design
"Final" its only writes were the KeyBar pose, the user's pick; no GrenadeKey), Render: same.
**Reset / Destroy / OnElimination**: the same instance writes (the removed lines wrote Lua fields, cleared an empty spray, or
destroyed nothing); Destroy still sets `_rdTop = nil`.

**Function by function** (`scratchpad/stage4/funcs.py`, top-level functions by exact text; both `poseOf` copies checked):
- **78 byte-identical**, among them every function the brief keeps: remaining, slotWeapon, inkPerRound, goalText,
  healthColor, mapKeyText, OnFeedEvent, OnRefused, OnShot / OnHit / OnSplat, OnDamaged, `_stepTank`, `_stepBubbles`,
  `_stepEnemyBorder`, `_aimBorder`, `_stepHitInk`, `_showParts`, `_stepMode`, MountMinimap, SetMapOpen, SetToast,
  SetInspecting, SetLobby, `_stripCall`, stepAimCrosshair / Health / Panel / Rows / Minimap, poseOf x2, motionScale,
  poseFrame, every 8b step.
- **16 changed**, each traced above: new, Step, Reset, Destroy, Inspect, OnElimination, `_layoutFeed`, `_stepCrosshair`,
  `_stepDevice`, `_stepAim`, `_buildAim`, `_aimReset`, `_aimInspect`, `_rdNew`, `_rdBind`, `_stepRedesignTop`.
- **49 removed**: OnGrenade, ShowPoints, `_fitFeed`, `_rdCardTurn`, `_rdDestroy`, `_rdInspect`, `_rdReset`, `_rdTurn`,
  `_stepBar`, `_stepFeed`, `_stepFeedLooks`, `_stepScores`, `_stepSplats`, `_stepTimer`, `_stepWiggle`, barEntries,
  cardGrey, cardInk, clockHeat, clockStamp, feedGroup, feedSpring, grenadeAffordable, grenadeLook, leaderOf, wiggleAngle,
  addBurst, buildCard, buildFeedRow, drawCard, drawRow, fitRow, grenadeReady, initialsOf, looksOf, paintCard, placeRow,
  poseBox, rowFor, rowInk, sideOf, splatDroplets, stepAimKeyBar, stepCards, stepClock, stepFeedShines, stepScores,
  stepSide, stepX.

**Structural checks** on all 7 after files: `scratchpad/luacheck.py` (blocks / brackets / indent), `scratchpad/unused.py`
(unused locals), `scratchpad/coins_stage3/coinscheck.py` (+ free names): all OK. (HudScreens.spec's unused `TweenService`
is in the before copy too.) Negative controls on the GameplayScreen after copy (`scratchpad/s8a/neg/`): a call to the
removed `rowFor` and a read of the removed `FeedLook` local (free names), a missing `end`, a stray `FEED_CAUSE` local: all
caught.

## Grep results (code only: comments and string contents blanked; `scratchpad/s8a/greps8a.py`, `s8a/cgrep.py`)
- **The edited files after**: 0 hits for every removed local, type and field of GameplayScreen (Icons, TimerModel,
  KillBarModel, FeedLook, OUTLINE, BAR_REFRESH, FEED_*, MOVE_TIME, POINTS_HOLD, sideOf, addBurst, initialsOf, buildCard,
  rowInk, buildFeedRow, stepSide, drawCard, HEAT_OPACITY, DEAD_PHOTO, GLOSS_DIM, DEAD_DROPLET_DELAY, SPLATTER_MEMORY,
  RESYNC_GAP, CARD_KEYS, stepClock, poseBox, stepScores, splatDroplets, paintCard, stepX, stepCards, stepFeedShines, rowFor,
  fitRow, drawRow, placeRow, GRENADE_*, looksOf, subCosts, grenadeReady, stepAimKeyBar, stripFeed, Card, FeedRow, Side,
  RdCard, AimLook, `_teamColors`, `_left`, `_right`, `_timer*`, `_cards`, `_slotHomes`, `_bar*`, `_feedTemplate`, `_rows`,
  `_rowStep`, `_rowHome`, `_reloadBar`, `_reloadFill`, `_pointsUntil`, `_spray`, the Grenade* aim fields and the RdTop
  fields), FeedLook's (UiScale, YELLOW, Base, StrokeHome, LabelHome) and HudCallouts' (TeamConfig, ReplicatedStorage).
  The before copy has 607 hits for the GameplayScreen list (the control).
- **The whole view1222 tree with the 7 after files laid over** (`scratchpad/s8a/view8a`, 1,572 scripts):
  - the 61 removed GameplayScreen exports read as `.X` / `:X` / `["X"]`: only other modules' own members
    (`EquipViewV1`'s `T.CardPunch`, `MarkerMotion`'s `T.YouScale`, `Final.Announce.leaderOf`). Before the spec edits:
    HudScreens.spec :113-124 (feedGroup) and :152 (HudNewLayout), now gone.
  - FeedLook's removed exports as `FeedLook.X`: 0. StripFeed reads only `kindOf` and `pop`.
  - `inkName`: 0 (only StripFeed's own local `inkName` function, unrelated).
  - GameplayScreen fields from outside (`._rows`, `._cards`, `._spray`, ... in every file that names GameplayScreen or
    `_screens.Gameplay`): only StripFeed's and StageMapScreen's own `_rows`.
  - Inspect fields LocalRank, RedesignTop, Hints, Grenade, Bar / Left / Right / Timer of GameplayScreen's view: no reader
    (KillBarModel.spec's LocalRank is KillBarModel's; StageMapScreen / ResultsScreen have their own Bar / Left / Right).
  - Kits: `strip/playtest/kit.lua`, `PT_PolishRunner.lua`, `build/polish/playtest/snippets.lua` read only
    `Gameplay.Crosshair`, `Gameplay.StripFeed` and (K8) `Gameplay.Aim` (never a field: nil before and after).
- **Now without a game caller** (left for later stages, not removed here): `StripFeed.enabled`, `FeedLook.iconColor` /
  `Looks`, `KillBarModel.rankText` / `signature` (KillBarModel.spec only), `HudMotion.punch` / `punchEnd` (HudMotion.spec
  only), `FeedModel.new`'s default 5 rows / 6 s (GameplayScreen always passes StripFeed.Rows / Life).

## Spec cases (per filter)
**HudScreens.spec hunks** (before lines; each asserted by `edits/HudScreens_spec.py`):
1. :10: + a 2-line dated header note.
2. :111-129: the case "(2026-10-08) centres a pill's killer, gun and victim as one group; long names share the room"
   (and its trailing blank line) removed: GameplayScreen.feedGroup is gone.
3. :130-131: the feed case's comment + name -> "(2026-10-29) a KillFeed without FeedStyle gets the strip feed: 5 rows for
   8 s, no pills".
4. :152: `gui:SetAttribute("Layout", GameplayScreen.HudNewLayout)` -> the copy's KillFeed loses its FeedStyle (the live
   template's Layout is GameplayHUDNew already).
5. :155-156: + after the first count: `Inspect().StripFeed ~= nil`, no `Line1` pill clone in KillFeed, Kill1 / Kill2 hidden.
   (Fails on the before code: it built Line1..Line6 pills and no strip feed.)

**Removed (2):** HudScreens "(2026-10-08) centres a pill's killer, gun and victim ..."; HudRedesignCallouts "inkName: the
palette's ink name for a team (by palette, its Id or the team's ink)" (with its describe "(2026-10-16) GameplayHUDNew
call-out", which held only it).
**Renamed (2):** HudScreens "(2026-10-16) on a GameplayHUDNew layout the feed keeps 5 pills for 8 s" -> "(2026-10-29) a
KillFeed without FeedStyle gets the strip feed: 5 rows for 8 s, no pills"; StripFeed "MapStyle = Round: no pose parts or
shine on the map card (GameplayHUDNew moves it); Design = Trythis: no KeyBar pose" -> "...; (2026-10-29) no KeyBar pose on
any template" (its plain copy now expects no KeyBar "HudMotion" either; fails on the before code).
**Changed, same name (1):** HudRedesignAim "shows no RELOADING text or reload bar while reloading; the ink gauge shows it"
now asserts there is no ReloadBar (fails on the before code: it was made hidden).
**Added (1):** HudRedesignAim "(2026-10-29) a match start lands the mode label; the key bar gets no V1 landing, at match start
or on a respawn" (needs HudMotion; a real HudMotion with Intro(10) / Reland(20): ModeLabel's "HudMotion" scale follows
`Pose("Mode")` and rests at 1 with its tilt; Screen.KeyBar has no "HudMotion" and keeps its Rotation at every step; the
KeyBar half fails on the before code).

**Predicted per filter** (today -> after the push; A/B "live" vs "seeded" shows the same move):
| Filter | Today | After 8a | Why |
|---|---|---|---|
| Hud/ | 599 / 0 / 3 | **598 / 0 / 3** | HudScreens -1, HudRedesignCallouts -1, HudRedesignAim +1; 2 renamed, 1 changed |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | TouchLayout binds GameplayScreen on FinalV2: same parts, the toast and goal line kept |
| UIKit/ | 131 / 0 / 1 | 131 / 0 / 1 | no spec there reaches 8a's code (InkSplat.spec tests InkSplat itself) |
| Lobby/ | 497 / 0 / 0 | 497 / 0 / 0 | none |
| Quests/ | 88 / 0 / 1 | 88 / 0 / 1 | QuestBurst / QuestToast bind HudCallouts: only inkName went |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 | MapHint binds GameplayScreen on FinalV2: unchanged |
| "Settings" | 149 / 0 / 0 | 149 / 0 / 0 | CrosshairSettings: CrosshairRig / Preview only |
| Menus/ | 170 / 0 / 2 | 170 / 0 / 2 | none |

## Risks
- **Not compiled or run here** (no Luau). The Studio compile (push.lua's loadstring) and the A/B run are the real check.
- **The new spec cases' assumptions:** HudRedesignAim's: the live template has Redesign = true (else the describe skips)
  and its KeyBar has no authored UIScale named "HudMotion"; Trythis is not bound there (its UIScales sit on the buttons
  anyway). HudScreens': `StripFeed.new` builds on a KillFeed without FeedStyle (it never reads it) and names no row
  "Line1" (its rows are its own).
- **The stage changes no FinalV2 write but the two listed:** the KeyBar landing (the user's pick, visible at match start /
  respawn) and the never-shown ReloadBar (not made). If the K21 check shows a UIScale on Screen.KeyBar, something else made
  it (not this code).
- **The lead edits Final.Announce / FinalAnnounce.spec meanwhile:** 8a touches neither and needs no hunk there.
- **Rollbacks that now give less** (revive the .rbxm into Drafts first: backup/README.md, CHANGES.md §7):
  | Rollback (template) | What it no longer gets from GameplayScreen |
  |---|---|
  | `final_gameplay_hud/build/polish/rollback.lua` (FinalV1) | the V1 KeyBar landing (as FinalV2) |
  | `final_gameplay_hud/build/lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisCards / TrythisPlates) | nothing (their KeyBar landing was already skipped by the Trythis check) |
  | `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew) | the pill feed (it gets the strip feed bottom left) and the KeyBar landing |
  | `gameplay_hud_new/build/lead/code/rollback.lua` (GameplayNew / HUDNew), `gameplay_new_live/code/rollback.lua` (PreGameplayNew / GameplayNew) | GameplayNew: the pill feed (-> strip), the KeyBar landing. PreGameplayNew: also the score boxes + timer (the clock's heat / stamp / punches, the lead shine, bursts, droplets) and the top-10 cards (greys, X, rings, landings): Top.TopBar / Top.Roster hidden; the KeyBar's Grenade / Leaderboard shortcuts (hidden) |
  | `hud_redesign/code/template/rollback.lua` (PreRedesign) | the score boxes, timer and kill bar (Splat punches, bursts, droplets: hidden), the pills (-> strip), the KeyBar shortcuts (hidden) |
  | `gameplay_hud_new/build/lead/code/fix7_rollback.lua` (PictureHpBar) | nothing (no such parts) |
  The 10-04 .. 10-08 templates without a rollback script (Group307 / 353 / 356, PreIcons, PrePolishing2) lose the same
  top / pills. None errors; nothing is half-drawn (Decision 2); the goal line and the toast stay.
- **Switches that stop doing anything:** the ScreenGui's `TeamColors` (it tinted the score plates / cards), KillFeed's
  `FeedStyle` (every KillFeed is a strip feed; FinalHud.spec still asserts it on the template) and `FeedColors` (the pills'
  gold / red), Kill1's `FeedStyle = "Polishing2"`, the ScreenGui's `MotionStyle = "Goo"` in GameplayScreen (only the InkFx
  layer still depends on "Splat").

## Template parts read by nothing after 8a (for the lead's template stage; not edited here)
- **`Screen.KillFeed.Kill1` and `Kill2`** (50 instances: Killer / Victim text frames, Outline, Shine, Weapon, gradient,
  shadow, stroke): GameplayScreen no longer clones Kill1; only StripFeed hides them at bind (it skips a missing one).
  Their only other reader is HudScreens.spec's CombatText case "(2026-10-08) keeps the points feed clear of the HUD's
  parts" (:713-714 before, the Kill1 / Kill2 rects): it needs an edit if they go. Also unread: KillFeed's `FeedStyle`,
  `FeedAnchor`, `LeadInset` (stage 6) and Kill1 / Kill2's `FeedStyle = "Polishing2"`.
- **`Screen.SpecialPrompt`** (Pill, Outline, Label; since stage 7): shown by nothing; hidden at bind by GameplayScreen's
  RUNTIME_PARTS and by HudCallouts, moved on touch by GameplayScreen's device layouts (its TouchPosition). Removable; both
  lookups skip a missing part, so its RUNTIME_PARTS entry can stay or go in the same template stage.
- **Only hidden, read by kept code until 8b:** `Actions.ScoreboardKey`, `Actions.QuickMeleeKey` (hidden at bind, inside the
  hidden Actions).
- **Keep:** `Screen.KillBanner` (Final.Announce reads its look) and the 4 hidden parts that feed live code:
  `Crosshair.InkTank.Fill`, `Crosshair.Points.Label`, `Actions.ReloadKey.Keycap`, `ModeLabel` (+ `ToastSlot` while the toast
  stays, `Crosshair.AmmoSlot` / `Reticle` for the hidden ammo copy and bloom).
- KeyBar: nothing removable (GameplayScreen still writes its Visible; Trythis drives its buttons).

## The quick TDM playtest: what to look at (stage 8a)
What the player sees change: only the key hints at match start (no whole-bar landing: each hint just rises in, Lobby
first, at full size) and at a respawn (the hints stay put). Everything else on the Final HUD is unchanged: the strip kill
feed bottom left, the crosshair (bloom, ink arc), the HP bar, the call-outs, the round map, the hidden mode label.

Run K21a right after K1 (before the HUD comes up after the TDM join: it records the match start), then the usual blocks;
K21b once the intro is over (>= 3 s after the HUD shows), and again after S6 + K17 (the respawn). K8 now reads
`KeyBarScales = {}`.
```lua
--==[ K21a | Client | (stage 8a) start the KeyBar watcher (run right after K1, before the HUD comes up; it records the match start and every respawn) ]==
-- the user dropped the V1 KeyBar landing ("Drop it", 2026-10-29): no "HudMotion" pose UIScale on Screen.KeyBar any more
-- (it was x0.001 until 0.86 s into the intro, then x0.15 -> x1.04 -> x1 with a turn; 0.22 s into each reland). Trythis'
-- own hint motion stays: each hint rises 24 px and fades in from 1.0 s after the intro cue (Lobby first), none at a respawn.
-- The watcher reads the drawn parts every frame (the HUD's Inspect only twice a second: it is slow in a background Studio).
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
if K.K21 and K.K21.Conn then K.K21.Conn:Disconnect() end
local W = { Frames = 0, Shown = 0, Started = os.clock(), Scales = {}, RotMin = math.huge, RotMax = -math.huge, Hints = {}, Cues = {}, LastInspect = -1 }
local NAMES = { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" }
W.Conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local screen = gui and gui:FindFirstChild("Screen")
	local bar = screen and screen:FindFirstChild("KeyBar")
	if bar == nil or not bar:IsA("GuiObject") then return end
	W.Frames += 1
	local t = os.clock() - W.Started
	local up = gui.Enabled and bar.Visible
	if up then W.Shown += 1 end
	for _, c in bar:GetChildren() do
		if c:IsA("UIScale") then
			local s = W.Scales[c.Name] or { Min = math.huge, Max = -math.huge, FirstS = t }
			s.Min, s.Max = math.min(s.Min, c.Scale), math.max(s.Max, c.Scale)
			W.Scales[c.Name] = s
		end
	end
	W.RotMin, W.RotMax = math.min(W.RotMin, bar.Rotation), math.max(W.RotMax, bar.Rotation)
	for _, name in NAMES do
		local b = bar:FindFirstChild(name)
		if b and b:IsA("GuiObject") then
			local h = W.Hints[name] or { MinY = math.huge, MaxY = -math.huge }
			local y = b.Position.Y.Scale
			h.MinY, h.MaxY, h.Y, h.Visible = math.min(h.MinY, y), math.max(h.MaxY, y), y, b.Visible
			if up and b.Visible and h.FirstShownS == nil then h.FirstShownS = t end
			W.Hints[name] = h
		end
	end
	if t - W.LastInspect >= 0.5 then
		W.LastInspect = t
		task.spawn(function()
			local i = K.I()
			local m = i and i.Motion
			if m and m.Cue and (#W.Cues == 0 or W.Cues[#W.Cues].CueAt ~= m.CueAt) then
				table.insert(W.Cues, { Cue = m.Cue, CueAt = m.CueAt, SeenS = os.clock() - W.Started })
			end
		end)
	end
end)
K.K21 = W
return "K21a watching Screen.KeyBar"

--==[ K21b | Client | (stage 8a) the KeyBar watcher's report (after the intro; again after S6 + K17). STOP = true on the last run ]==
local STOP = false
local K = _G.STRIP
local W = assert(K.K21, "run K21a first")
local P = game:GetService("Players").LocalPlayer
local bar = P.PlayerGui.GameplayHUDScreen.Screen:FindFirstChild("KeyBar")
local now = {}
for _, c in (bar and bar:GetChildren() or {}) do
	if c:IsA("UIScale") then table.insert(now, { Name = c.Name, Scale = c.Scale }) end
end
local hints = {}
for name, h in W.Hints do
	hints[name] = { Visible = h.Visible, FirstShownS = h.FirstShownS, RiseY = h.MaxY - h.Y, Y = h.Y }
end
local hud = K.hud()
local tr = hud and hud.Trythis
local n, e = K.errors()
if STOP and W.Conn then W.Conn:Disconnect() W.Conn = nil end
return K.J({ Frames = W.Frames, ShownFrames = W.Shown, Cues = W.Cues, SeenScales = W.Scales, ScalesNow = now,
	Rotation = { W.RotMin, W.RotMax }, BarVisible = bar and bar.Visible, Hints = hints, HintCount = tr and tr.HintCount,
	Keys = tr and tr.Keys, Errors = n, LastErrors = e })
```
Expect: `SeenScales` `{}` and `ScalesNow` `{}` (no UIScale on Screen.KeyBar in any frame; before this stage a "HudMotion"
one went 0.001 -> 1.04 -> 1 at each cue), `Rotation` `{0, 0}` (the template's), `Cues` an "Intro" (or "Intro:Uncovered")
at the match start and a "Reland" after the respawn, `BarVisible` true, each of the 4 hints `Visible` true with
`FirstShownS` about 1 s after the intro's cue (Trythis' H1, Lobby first, ~0.06 s apart; earlier if the HUD showed
before the cue) and `RiseY` > 0 (Trythis' H1 rise at the match
start; after the respawn the hints don't move), `HintCount` 4, `Keys` K / TAB / G / L on keyboard, 0 errors. Also worth a
glance: the strip kill feed bottom left after a splat (K19b: unchanged), the crosshair bloom (K3), the mode label stays
hidden (GameplayHUDNew hides it), the call-outs (K20). A capture during the first 2 s of a round shows the hints
rising in on a full-size bar.

## For the user / the polish lead / later stages
1. **For the user:** the V1 KeyBar landing is gone (their pick, 2026-10-29: "Drop it"). Nothing else players see changes.
2. **For the lead:** Decision 1 (any KillFeed is a strip feed: the pill rollbacks draw the Final feed bottom left),
   Decision 3 (5 fewer never-shown runtime instances on FinalV2: the ReloadBar's 4 and KeyBar's UIScale), Decision 5 (the
   toast: 8b), the rollback table, the template parts above (Kill1 / Kill2, SpecialPrompt), and that FinalAnnounce.spec
   needs nothing from 8a.
3. **Stage 8b** (see "The split"): GameplayScreen's bottom row + the toast, MatchHud's `SetLobby` / `SetToast` calls, the
   `options.Lobby` / `SwitchSlot` fields, the BombEvent hook (it feeds nothing now), MatchHud's stale comments below.
4. **HudMotion stage:** "KeyBar", "Goal", "Feed", "ScoreL", "ScoreR", "Card1".."Card10" are read by nothing; `punch` /
   `punchEnd` have no game caller (the last one was the Grenade shortcut's punch); `Shine` is still used (the card
   minimap, the weapon plate: 8b).
5. **Later tidy:** `StripFeed.enabled`, `FeedLook.iconColor` / `Looks`, `KillBarModel.rankText` / `signature`,
   FeedModel's default rows / life, HudScreens.spec's unused `TweenService` / `FeedLook` requires.

## Optional hunks (not applied: comments only, in files this stage doesn't push)
```diff
--- MatchHud.Screens.GameplayScreen.StripFeed :6-7
-	bottom left, just above the HP bar. A child of Screens/GameplayScreen, used only where Screen.KillFeed has FeedStyle =
-	"Strip" (StripFeed.enabled); without the attribute GameplayScreen keeps its pills and never builds this.
+	bottom left, just above the HP bar. A child of Screens/GameplayScreen, built on every Screen.KillFeed since 2026-10-29
+	(old HUD cleanup stage 8a: the pills went; FeedStyle and StripFeed.enabled are no longer read).
--- MatchHud.Screens.GameplayScreen.StripFeed :393
--- One critically damped spring step toward `target` (exact for any dt; no overshoot). Same as GameplayScreen.feedSpring.
+-- One critically damped spring step toward `target` (exact for any dt; no overshoot). (GameplayScreen.feedSpring, its twin
+-- for the pills, went in the old HUD cleanup's stage 8a.)
--- UIController.MatchHud :91 (8b edits MatchHud)
-	    (CombatantEliminated), OnGrenade when BombEvent "Thrown" is the viewer's
+	    (CombatantEliminated); (2026-10-29) OnGrenade went with the V1 Grenade shortcut (the BombEvent hook finds no method)
--- UIController.MatchHud :100-101
-	    store changes) and a CTF flag banner (Notify "Banner", Data.Id Flag*) go to GameplayScreen:OnFeedEvent, which adds a
-	    row only on a strip feed (Screen.KillFeed FeedStyle = "Strip"); the flag call-out stays as it is ((2026-10-28, old
+	    store changes) and a CTF flag banner (Notify "Banner", Data.Id Flag*) go to GameplayScreen:OnFeedEvent, which adds a
+	    row on the strip feed (every KillFeed since 2026-10-29); the flag call-out stays as it is ((2026-10-28, old
--- UIController.MatchHud :420-421
-	when the bound screen has Redesign and its GameplayScreen has the method (OnShot / OnHit / OnSplat / OnGrenade:
-	today's GameplayScreen has none, so nothing happens). Errors are counted like a screen's (5, then that hook stops).
+	when the bound screen has Redesign and its GameplayScreen has the method (OnShot / OnHit / OnSplat; OnGrenade went
+	2026-10-29, so that hook finds nothing). Errors are counted like a screen's (5, then that hook stops).
--- UIController.MatchHud :1442
-	  grenade slot's throw; live sources only: a preview's ids are made up)       -> GameplayScreen:OnGrenade(now)
+	  grenade slot's throw; live sources only: a preview's ids are made up)       -> GameplayScreen:OnGrenade (gone 2026-10-29)
--- MatchHud.Models.FeedModel :21
-	strip feed (GameplayScreen:OnFeedEvent, only on a KillFeed with FeedStyle = "Strip"): `eventLine` makes a line whose
+	strip feed (GameplayScreen:OnFeedEvent; every KillFeed is one since 2026-10-29): `eventLine` makes a line whose
--- Tests.Hud.HudScreens.spec :4-5 (the header still lists the V1 parts the 10-28 cleanup took out)
--- driven by a Store with fake data: the top-10 kill bar (slot-10 rule, the viewer's yellow number),
--- scores / timer / mode + goal, the kill feed, ammo text, health, loadout slots and hidden hints; combat
+-- driven by a Store with fake data: GameplayScreen's kill feed (the strip feed); combat
--- Tests.Hud.FinalHud.spec :336: KillFeed's FeedStyle = "Strip" is the template's mark only since 2026-10-29
```
