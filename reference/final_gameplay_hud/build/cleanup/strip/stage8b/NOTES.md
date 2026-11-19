# Stage 8b: GameplayScreen's V1 bottom row and key column out, MatchHud's SetLobby / BombEvent wiring out (2026-10-29)

Local files only (no Studio). Checksums are `(h*31+byte) % 2^32`, as in STRIP.md. Before copies: `dump/view2330/src` (live
Studio byte for byte at 23:30Z, `dump/check_2330.txt`), staged with `tools/stage_before.py stage8b view2330 ...` (4 edited,
27 read for proof; all 29 UIController / Tests copies match `check_2330.txt`; `MobileController` and
`AdminDashboardController.HudEntry` sit outside the 769 checked scripts: they are view2330's 10-29 morning copies, read
only). Edit scripts: `edits/GameplayScreen.py`, `edits/MatchHud.py`, `edits/HudCues_spec.py`, `edits/HudRedesignAim_spec.py`;
each asserts its before copy's bytes + checksum, and the GameplayScreen / MatchHud ones the first and last line of every
range they cut and that each range is unique in the file. Apply: `python3 -I tools/patch_stage.py stage8b` (reproduces
`after/` byte for byte). Studio snippets: `preview.lua` / `push.lua` / `run.lua` (`tools/gen_stage_lua.py stage8b`, the 8
filters) and `ab.lua` (stage 8a's with this stage's 4 files; filters Hud/, CrossPlatform/, SuperJump/, Quests/). Proofs
kept here: `MatchHud.diff`, `MatchHud_wiring.txt` (the CombatTextScreen wiring check), `greps.txt`. Playtest blocks:
`k22.lua` (also added to `strip/playtest/kit.lua`; its before copy is `kit_before.lua`).

## Scope: 8b as 8a's "The split" defines it, the toast kept, no 8c
- **8b (this stage):** the bottom row's V1 parts (Loadout slots + the SwitchSlot click, the SpecialBtn, the HealthBar with
  its redesign pose / HP number / heal shine / pour, Killstreak, WeaponPanel with its redesign switch / shine / slide), the
  Controls key column (its per-device key caps, the R1 pills, the Inspect / Lobby rows, `SetLobby` and MatchHud's call,
  `options.Lobby`, the Inspect cap bump), the Actions row's hide-only entries (Scoreboard / Quick Melee) and its Map key cap,
  MatchHud's BombEvent hook (with its pure test `MatchHud.grenadeThrown`), MatchHud's stale comments about these (stage
  8a's MatchHud "Optional hunks" included).
- **The toast stays, byte for byte (the user's call, 2026-10-29: "Keep it").** GameplayScreen's bind still makes the
  hidden Toast copy under Screen (placed by ToastSlot), `SetMapOpen` still hides it, `SetToast` is byte-identical, and so
  are MatchHud's `self._toast` and its `gameplay:SetToast(...)` line. The rollback templates keep their GO! / OVERTIME! /
  "1 MINUTE LEFT!" / toast line. **Stage 8c is not written** (no `strip/stage8c`, no `dump/view8b`).
- **No further split:** every removed path is proven idle on FinalV2 (below); the one MatchHud edit that matters (the
  options table, the SetLobby call, the hook) is 3 functions, the CombatTextScreen wiring untouched. Left for later
  sub-stages as briefed: the CrosshairStyle "Classic" crosshair / ink tank / bubbles / ammo group and the card minimap.

## Files written to `after/`
| Script | Before (bytes / checksum / lines) | After | Change |
|---|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 154232 / 822327928 / 3638 | 103964 / 2448174139 / 2286 | -50,268 B: the loadout, special, health bar, killstreak, weapon panel, key column, `SetLobby`, the hide-only hints, the Map cap; their redesign motion (pose, HP number, heal shine, pour, switch, R1 pills); 5 parts added to RETIRED_PARTS |
| `UIController.MatchHud` | 148374 / 2521374069 / 3381 | 148321 / 1640088117 / 3363 | `options.SwitchSlot` / `options.Lobby`, the per-frame `gameplay:SetLobby(...)`, the BombEvent hook + `grenadeThrown`, stale comments. CombatTextScreen wiring byte-identical (`MatchHud.diff`, below) |
| `Tests.Hud.HudCues.spec` | 33052 / 1785517116 / 755 | 32772 / 467642061 / 749 | 18 -> 17 cases: "knows the viewer's own grenade leaving the hand" out; the feedback case no longer stubs an OnGrenade; a dated header note |
| `Tests.Hud.HudRedesignAim.spec` | 16042 / 3665044788 / 342 | 21713 / 2740450077 / 464 | 6 -> 8 cases (+ the low-health edges; + a template with the V1 bottom row binds safely), a KeyHints require, a dated header note |

Also changed (not pushed: the coordinator's kit): `strip/playtest/kit.lua` 34971 / 2486339048 / 705 lines -> 49263 /
3400622413 / 978 lines (K22a-K22g + S7 before K9, K9 disconnects the K22 watcher, S9 also removes PT_Run7, the header's
order line).

**Read, not written** (before copies staged): HudScreens.spec (its one GameplayScreen case reads Feed / StripFeed; the
points-feed clearance case reads template rects only), TouchLayout.spec, FinalHud.spec, StripFeed.spec, MapHint.spec,
HudPolish.spec, GameplayHUDNew.spec, CrosshairRig.spec, CrosshairNew.spec, HudText.spec, LobbyLeave.spec,
DeathLeave.spec, Leaderboard.spec; HudKeycaps, HudMotion, Ui, KeyHints, Models.LobbyLeave, InkWarning, StageMapScreen,
EnemyBars, GameplayHUDNew (+ Trythis, Cards, Final), MobileController, AdminDashboardController.HudEntry.

## The audit's list, checked item by item
The audit's line numbers are the 228,640-byte file's; this stage works on 8a's 154,232-byte after (live since 22:25Z).

**§9 "V1 parts that no longer run"** (checked against the FinalV2 tree, `dump/live1029/tree.json`: Screen's 29 children;
the FinalV1 backup for subtrees, `scratchpad/stage6/all_GameplayHUDScreen_FinalV1.json`; and 8a's 22:22Z live recheck:
"no Screen.Top / Loadout / HealthBar / Controls / WeaponPanel / Killstreak / root InkTank"):
| Item | On FinalV2 | 8b |
|---|---|---|
| Loadout slots (+ SwitchSlot click, touch row, pinned key caps) | no `Screen.Loadout` | **out**; `Loadout` hidden at bind on a template that has it |
| SpecialBtn (charge, glow, drips, shine, key cap) | no `Loadout.SpecialBtn` | **out** |
| HealthBar (fill, ghost, hit line, HP number; redesign pose / flash / heal shine / pour) | no `Screen.HealthBar`, no `Loadout.HealthBar` (Final's HP bar is `Screen.Player`, GameplayHUDNew's) | **out**; `HealthBar` hidden at bind; the low-health edges kept |
| Killstreak | no `Screen.Killstreak` | **out** (also out of SetMapOpen's list, so a map close can't re-show it); hidden at bind |
| WeaponPanel (+ redesign switch, plate shine, slide) | no `Screen.WeaponPanel` | **out**; hidden at bind |
| old key column (Controls: per-device caps, R1 pills, Inspect / Lobby rows, `SetLobby`, `options.Lobby`, the Inspect cap bump) | no `Screen.Controls` (no "LobbyKey" anywhere in the template) | **out**; `Controls` hidden at bind; `SetInspecting` keeps its state (the rig's squid tilt) |
| Actions hint row | `Actions` = QuickMeleeKey, ReloadKey, ScoreboardKey (+ UIAspectRatioConstraint), authored hidden; `_showParts` keeps it hidden (the screen has a KeyBar) | the Scoreboard / Quick Melee hide at bind **out** (proof below); `Actions.MapKey`'s key text **out** (no template since 2026-10-06); ReloadKey's key text per device **kept** |
| toast | made at bind, hidden by SetMapOpen; SetToast gets nil every frame (HasPrompt) | **kept** (the user: "Keep it") |
| card minimap, Classic crosshair group | Round map, rig | **kept** (later sub-stages) |

**§9 "Still runs on FinalV2"**: all kept; see "Live behaviour verified untouched".
**§1 MatchHud** "Old-only": BombEvent -> GameplayScreen:OnGrenade (:1408-1411, :1520-1532 then; :1462-1474 now): **out**
(8a removed OnGrenade, so `hudFeedback` found no method and returned). "Toast line and Lobby row (:2982, :2984-2987)":
the Lobby row's `SetLobby` call **out**, the toast line **kept** (the user). GameplayNew / AbilityBar wiring: gone since
stage 1.
**Cross-cutting 1** (hidden V1 parts that feed live code): untouched (below). **Cross-cutting 8** (order): this is step
(8), second half.

## GameplayScreen: what changed (before line numbers)
| Lines | Bytes | What |
|---|---|---|
| 20-33, 35-38, 50-55, 59-61 | 2635 -> 2233 | header: the Loadout / Controls / Actions entries -> dated notes (+ an Actions entry: hidden behind any KeyBar, its Reload cap keyed per device); the Group 356 and 10-06 / 10-07 notes rewritten; WeaponPanel note |
| 98-101 | 390 -> 1622 | 8a's "Kept" paragraph ("the bottom row's V1 parts (stage 8b, below)") + the dated stage-8b paragraph (what went, what stays incl. the toast, what a template gets) |
| 118, 133, 147-158 | 1109 -> 0 | the WeaponIcon require, NEUTRAL, ITEM_* / PANEL_* / GHOST_DELAY / HEALTH_GHOST / HEALTH_FLASH_TIME |
| 162-164 | 336 -> 506 | RETIRED_PARTS + "Loadout", "HealthBar", "Controls", "WeaponPanel", "Killstreak" (Decision 1) |
| 178, 183 | 123 -> 0 | Options: SwitchSlot, Lobby |
| 187-208 | 651 -> 0 | the PanelSlot and Item types |
| 270-288, 290-301, 303-315, 319-324 | 1839 -> 238 | fields: `_items` .. `_lastHp`, `_controls`, `_loadout(Home)`, `_panel*`, `_inspectRow` / `_inspectCap` / `_inspectBumpAt` / `_inspectBumps`, `_lobby*`, `_kill*`, `_loadoutColumn`; `_keyBar` / `_inspecting` keep a comment each |
| 343-345 | 195 -> 0 | InspectBump / InspectBumpTime |
| 366-380, 498-510 | 962 -> 0 | tween, paint, lighten, clearPlate |
| 479-483 | 444 -> 233 | HealthTextSize / HealthTextTransparency -> a comment over the kept HealthPulse |
| 565-582, 584-593, 595-604, 608-613 | 1462 -> 52 | new()'s fields (`_inspecting = false` kept) |
| 803-994 | 7388 -> 472 | new(): the loadout slots + their Activated -> SwitchSlot, the special, the health bar (ghost, flash, HP value copy), the loadout home / column, the panel slots + PanelPop, the hide-only hints, the Inspect row, the Lobby row + its Hit -> options.Lobby, the killstreak label; `_buildAim` call kept |
| 1223 | section title | "Crosshair, the stage map, the toast, the minimap" |
| 1621-1624, 1630 | 494 -> 421 | SetMapOpen: its comment; "Killstreak" out of its list (ModeLabel, Top, Crosshair, InkTank, Minimap stay, in order) |
| 1660-1704 | 1902 -> 706 | SetInspecting = `self._inspecting = active == true` (the bump went); SetLobby out |
| 1733-2087 | 13478 -> 0 | `_stepItems`, `_stepPanel`, `_pinKeycaps`, `_stepSpecial`, `_stepKillstreak`, `_stepHealth` |
| 2096-2152, 2171-2183 | 2903 -> 768 | `_stepDevice`: the key-cap loop -> the ReloadKey write alone (same path, same text); the Inspect / Lobby rows' Visible, the special's and slots' caps, the plate's keys, the loadout's touch place and `_layoutLoadout` call out; the device layouts and the map key cap byte-identical |
| 2186-2212 | 1239 -> 876 | `_showParts`: Controls / panel / loadout writes out; Actions, KeyBar, scrims byte-identical lines |
| 2214-2238 | 1085 -> 0 | `_layoutLoadout` |
| 2254-2266, 2270-2272 | 1807 -> 848 | the aim doc: HealthBar / WeaponPanel / KeyBar / Controls entries -> a LowHealthEdge entry + a dated "gone" entry |
| 2283, 2286-2289, 2293-2295 | 626 -> 179 | AIM_STAMP_FROM's comment; HP_FLASH_*, HP_LOW_PULSE, HP_LOW_TINT, HEAL_*, GUN_IDLE_*, SWITCH_SHINE_DELAY, KEY_FLASH_TIME, PILL_PAD |
| 2300-2313, 2332-2349 | 828 -> 182 | AimRow, FrameShine; Aim's health / panel / key-column fields (Edge, EdgeBands, EdgeAlpha kept) |
| 2429-2567 | 5112 -> 0 | designPixel, designWidthOf, textLeftOf, frameShine, playFrameShine, stepFrameShine, fitPill |
| 2604-2623, 2640-2648 | 1452 -> 0 | hpNumberLook, pillLeft (no spec or module read them: greps) |
| 2672-2678, 2682-2686, 2722-2728, 2746-2785 | 2063 -> 414 | `_buildAim`: the Aim fields, the Health / HpNumber parts and the heal shine, the panel part + plate shine, the key-column rows |
| 2883-2885, 2891-2901, 2918-2921 | 837 -> 211 | stepAimHealth keeps only the low-health edges (its 21 kept lines byte-identical); new signature `(aim, now, entry, reduced)` |
| 2924-2979 | 1675 -> 0 | stepAimPanel, stepAimRows |
| 3023, 3034-3036 | 248 -> 249 | `_stepAim`: its comment; one stepAimHealth call (crosshair and minimap calls byte-identical) |
| 3095-3160 | 2564 -> 0 | `_aimHealthChange`, `_aimPour`, `_aimGunTint`, `_aimSwitch` |
| 3181-3187, 3197-3199, 3203-3207 | 492 -> 0 | `_aimReset`: the health / switch / plate / heal lines |
| 3216-3218, 3222-3224, 3231 | 269 -> 61 | `_aimDestroy`: the plate and heal shines |
| 3243-3255, 3265-3269 | 832 -> 0 | `_aimInspect`: the key rows' pills / keys, the switch slot; NameStamp, PlateShine, KeyFlash, Keys, Pills |
| 3414-3420 | 279 -> 117 | Step: the six bottom-row steps |
| 3431-3432, 3451 | 62 -> 0 | Reset: `_lastHp`, `_hpShown`, `_killShown` |
| 3464-3477, 3481-3482 | 812 -> 216 | Inspection: Hp .. HpFlash, Items, ActiveSlot, SpecialReady, Killstreak(Text), Hints, Panel, LoadoutShown, InspectBumps, Lobby (a dated comment) |
| 3513-3558, 3562, 3576-3587, 3594-3595 | 2263 -> 0 | Inspect: the hints (+ `shown`), the panel view, the items, `entry`, and their return fields |
| 3613-3617 | 106 -> 0 | Destroy: the special's shine |

Function by function (`scratchpad/stage4/funcs.py`): **52 byte-identical** (among them remaining, slotWeapon, inkPerRound,
goalText, healthColor, mapKeyText, onEnemyInk, reticleKick, enemyBorderPose, lowHealthAlpha, edgeTransparency,
OnElimination, OnFeedEvent, OnRefused, OnShot / OnHit / OnSplat, OnDamaged, SetToast, MountMinimap, GetMinimapFrame,
`_stepMode`, `_stepTank`, `_stepBubbles`, `_stepCrosshair`, `_stepEnemyBorder`, `_aimBorder`, `_stepHitInk`, `_aimScrims`,
`_layoutFeed`, `_stripCall`, `_rdNew` / `_rdBind` / `_stepRedesignTop`, poseOf x2, motionScale, poseFrame, presenceOf,
fading, aimPart, setPose, stampAt, stepAimCrosshair, stepAimMinimap, rigCall, hitCall, copyText, finite, enemyInk,
mapOnTab); **15 changed**, each traced below (new, Step, Reset, Destroy, Inspect, SetMapOpen, SetInspecting, `_stepDevice`,
`_showParts`, `_buildAim`, `_stepAim`, `_aimReset`, `_aimDestroy`, `_aimInspect`, stepAimHealth); **27 removed** (SetLobby,
`_stepItems`, `_stepPanel`, `_pinKeycaps`, `_stepSpecial`, `_stepKillstreak`, `_stepHealth`, `_layoutLoadout`,
`_aimHealthChange`, `_aimPour`, `_aimGunTint`, `_aimSwitch`, hpNumberLook, pillLeft, clearPlate, designPixel, designWidthOf,
fitPill, frameShine, playFrameShine, stepFrameShine, textLeftOf, stepAimPanel, stepAimRows, tween, paint, lighten); 0 new.

## MatchHud: what changed (before line numbers; `MatchHud.diff`)
| Lines | What |
|---|---|
| 70-77, 91, 100-101, 107, 139, 311, 362, 420-421, 1257-1258, 1283-1285, 1437-1444, 1478-1482, 2922 | comments: the Inspect [V] cap, the "Lobby [L]" row -> the Lobby key / the HUD's L hint, OnGrenade + BombEvent, `Hooks`, 8a's Optional hunks (:91, :100-101, :420-421, :1442) |
| 826-828 | `gameplayOptions.SwitchSlot` (only GameplayScreen's loadout buttons called it) |
| 849-852 | `gameplayOptions.Lobby` (only GameplayScreen's Controls.LobbyKey.Hit called it) -> a dated comment |
| 1350-1354 | `MatchHud.grenadeThrown` (pure; its callers: the hook below and HudCues.spec's case, both gone) |
| 1462-1474 | `_hookFeedback`'s BombEvent listener (`net.On("BombEvent", ...)` -> `hudFeedback(self, "OnGrenade", now)`, a no-op since 8a: `hudFeedback` skips a screen without the method); the LocalShot hook byte-identical |
| 2909 | `gameplay:SetLobby(LobbyLeave.label(leave))` in the "Gameplay" stepScreen (SetMapOpen, Step and the toast lines around it byte-identical) |

Functions: 95 byte-identical, 3 changed (`_bindScreens`, `_hookFeedback`, `Step`), 1 removed (`grenadeThrown`).
`MatchHud._switchSlot`, `:PressLobby`, `:RequestLeave`, `:PressDeathLobby`, `_hookLobbyKey`, `_hookInspect`, `hudNewActions`
/ `gameplayNewActions`, `LobbyLeave` handling (`_onEvent`'s Notify reply, `leave:Step` / `:Reset`, the GameplayNew and
Splatted label feeds) and `MatchHud.Inspect` are byte-identical.

**The CombatTextScreen wiring is byte-identical (stage 4's rule)** (`MatchHud_wiring.txt`, from
`scratchpad/s8b/wiring.py`: every before line naming CombatText, any case, must be an unchanged line of the diff): all 32
lines (28 code, 4 comment) are unchanged in place. They sit in 7 functions + 5 top-level lines: `SetSource`, `_swapToRound`, `_onEvent`, `wanted`, `Inspect` unchanged; `_bindScreens` changed 20+ lines away (the
options table at :826-852 vs the SetPointsFeedEnabled lines at :872-874 and the CombatTextScreen bind at :918-932);
`Step` changed 98+ lines away (:2909 / :2922 vs :3020-3024); the top-level lines (the require :158, the Screens type :282,
two header lines) 19+ lines from a comment edit.

## Decisions
1. **The five retired frames are hidden at bind** (RETIRED_PARTS += Loadout, HealthBar, Controls, WeaponPanel,
   Killstreak): stage 4's / 8a's rule (hide what nothing draws, once at bind, no errors, nothing half-drawn). None exists
   on FinalV2 (0 writes). `_showParts` no longer writes Controls / WeaponPanel / Loadout and SetMapOpen no longer writes
   Killstreak, so nothing re-shows them. Root `HealthBar` only (a `Loadout.HealthBar` hides with its Loadout).
2. **The Scoreboard / Quick Melee hints' hide at bind is removed** (the brief's "if removing their code changes nothing
   visible"). On FinalV2 it removes 2 bind writes with no visible effect: both sit in `Screen.Actions`, which is authored
   hidden (FinalV1 backup: Visible false) and which `_showParts` writes hidden on every device change and map toggle
   (`not touch and not open and self._keyBar == nil`: the screen has a KeyBar); the first such write runs in the same
   RenderStepped as the HUD's first Show (MatchHud: `applyScreens` then the "Gameplay" stepScreen), before any render.
   On every rollback template with a KeyBar (all the scripted ones) the same holds. On the six 10-04..10-08 templates
   without a KeyBar (no rollback script) the Actions row shows and now shows these two hints with their authored text
   (Risks). Alternative, if the lead prefers: put "Actions.ScoreboardKey", "Actions.QuickMeleeKey" in RETIRED_PARTS (keeps
   the 2 writes on FinalV2 and hides them on the old templates). Either way the template stage can delete both parts.
3. **`Actions.MapKey`'s per-device key text is removed too** (beyond the brief's list, same family: the old hint row's
   key caps). No template since 2026-10-06 has it (FinalV1, every scripted rollback: none; only Group307 / 353 / 356); 0
   writes on FinalV2. On those three old templates the Map hint keeps its authored key text.
4. **ReloadKey's key text per device stays** (the brief), now one direct write (same path, same text, same frame). Note
   for later: on FinalV2 it is invisible (Actions hidden) and InkWarning sets its own copy's glyph per device; nothing
   else reads it.
5. **`MatchHud.grenadeThrown` goes with the BombEvent hook** (pure; no game caller left) with HudCues.spec's case
   "knows the viewer's own grenade leaving the hand"; the feedback case's stub list drops "OnGrenade". Alternative: keep
   the helper and the case (the hook still goes); then HudCues.spec needs no edit and Hud/ is +2 instead of +1.
6. **`SetInspecting` stays as a state setter**: `_inspecting` gates the crosshair rig's squid tilt (`_stepCrosshair`:
   no tilt during an inspect), MatchHud's `_hookInspect` calls it unchanged; only the key cap bump went (`InspectBump`,
   `_inspectBumps`). `Inspect().Inspecting` stays, `InspectBumps` goes.
7. **Inspect loses** Hp, HpFill, HpGhost, HpFlash, Items, ActiveSlot, SpecialReady, Killstreak, KillstreakText, Hints,
   Panel, LoadoutShown, InspectBumps, Lobby (and RedesignAim's NameStamp, PlateShine, KeyFlash, Keys, Pills). Readers:
   none (greps over the tree, `strip/playtest/kit.lua`, `PT_PolishRunner.lua`, `build/polish/playtest/snippets.lua`: they
   read `Gameplay.Crosshair` / `StripFeed` / `Aim` only). On FinalV2 these were constant ("" / -1 / {} / "(hidden)").
8. **The low-health edges stay** in `stepAimHealth` (the HealthBar's pose / number / heal shine went): Overlays.
   LowHealthEdge is on FinalV2 and drawn at 30 % health or less. It had no spec since the 10-28 cleanup: HudRedesignAim
   gets one (+ the V1-bottom-row binding case, which fails on the before code).
9. **The toast: kept** (the user, 2026-10-29: "Keep it"); 8c not written.
10. **`GameplayScreen._connections` stays** (now always empty: its only inserts were the loadout buttons and the Lobby
    row's Hit); the Destroy loop over it is a later tidy.
11. **Playtest:** the in-combat lock exists only on rotation rounds (lobby server, `QuitCombatLock` 5). The Gamemodes
    card's TDM is a Studio trip (ServerRole Match, `QuitCombatLock` 0: every earlier strip playtest ran there), where one
    L press leaves the match at once, by design. K22c refuses to arm there; K22g (the leave) is the optional last step.

## Live behaviour verified untouched, and how
**FinalV2's parts** (as 8a): no `Screen.Top`, `Loadout`, `HealthBar`, `Controls`, `WeaponPanel`, `Killstreak`, root
`InkTank`, and no instance named `LobbyKey` anywhere in the template; Actions = QuickMeleeKey / ReloadKey / ScoreboardKey
(authored hidden); KeyBar = LobbyBtn / GrenadeBtn / BoardBtn / SettingsBtn; Crosshair = InkTank (Fill, ReadyLine), Points
(Label), AmmoSlot, Reticle; ModeLabel.Mode; ToastSlot; Overlays = TopScrim, BottomScrim, LowHealthEdge (Left / Right /
Top / Bottom); TouchPosition on KillFeed, SpecialPrompt, Minimap. ScreenGui: Design Final, Layout GameplayHUDNew,
Redesign true. `Ui.find` / `Ui.gui` walk child by child (no recursive search), so no removed path matches a deeper part.

**Bind writes on FinalV2, in order** (before -> after): InkFx layer, RUNTIME_PARTS' 6 hides, RETIRED_PARTS (0 writes: 9
paths, none there), the device layouts (reads), the goal copy and the Toast copy, `StripFeed.new`, `_rdBind`, the tank
and the rig (+ reticle hidden), EnemyInkBorder + HitInk, the Ammo copy, Points hidden: the same lines. The removed block
(:803-993) wrote, on FinalV2, only `Actions.ScoreboardKey.Visible = false` and `Actions.QuickMeleeKey.Visible = false`
(every other lookup found nothing: no Item1-3Btn, SpecialBtn, health bar, panel, Controls rows, Killstreak label;
`Ui.setText(nil, "")` wrote nothing). **Removed writes: these 2** (Decision 2). `_buildAim`: the reticle's HudBloom +
HudFlash, the Ammo part, the LowHealthEdge hide, the scrims list: same lines; the removed health / panel / row parts were
nil on FinalV2 (`aimPart(nil)` returns at once, no fill -> no shine, `Ui.image(nil, "Plate")` nil, no Controls) -> 0
writes, 0 instances before and after.

**Step writes on FinalV2**: `_stepDevice` (on a device change): `_showParts` (Actions.Visible, KeyBar.Visible, scrims:
same writes, same order: `_controls`, `_panel`, `_loadout` were nil), ReloadKey's `Key.Text` (the one key-cap write
before too: the Lobby / Settings / Inspect / Map paths found nothing), the device layouts and the map key cap
(byte-identical lines); the removed rows / special / slots / panel / loadout lines found nothing. The removed
`_stepItems` (no items: its only effect a pure `store:InkColor` read), `_stepPanel` / `_stepSpecial` / `_stepKillstreak` /
`_stepHealth` (each returned on its nil part) and `_pinKeycaps` (no items) wrote nothing. `_stepAim`: stepAimCrosshair and
stepAimMinimap byte-identical; stepAimHealth's kept 21 lines (fraction / alive, the edges) byte-identical; its removed
lines were `poseOf(motion, "Health")` (HudMotion:Pose reads `_introAt` / `_relandAt` and UiFx's reduced flag: pure),
`setPose(nil)`, the HP number (nil) and the heal shine (nil); stepAimPanel returned on a nil panel; stepAimRows looped
over no rows. Step's other calls, Render: same.
**Reset / Destroy / SetMapOpen / SetInspecting / Inspect**: Reset's instance writes (enemy border, aim flash and edge, the
rig, the tank) unchanged (the removed lines set Lua fields; `_aimReset`'s removed lines found no switch slot / plate /
heal shine); Destroy: the same (no special shine, no plate / heal shine); SetMapOpen: ModeLabel, Crosshair, Minimap,
`_showParts`, the toast: the same writes in the same order (Top, InkTank, Killstreak were absent); SetInspecting: the same
field write (the cap was nil: no bump); Inspect: reads only.
**MatchHud on FinalV2**: no instance write removed. Per frame: one `gameplay:SetLobby(LobbyLeave.label(leave))` less
(`LobbyLeave.label` is pure: it reads Stage / Reason; `SetLobby` returned at once: `_lobbyLabel` nil). At start: one
`net.On("BombEvent", ...)` listener less (its handler's only call, `hudFeedback(self, "OnGrenade")`, returned at the
method lookup since 8a; FXController and SubSpecialController keep their own BombEvent listeners). At bind: the options
table without two closures (neither was ever called on FinalV2: GameplayScreen connected them to buttons it never found).

**The "must stay" list, item by item:**
1. Hidden V1 parts that feed live code: `Crosshair.InkTank.Fill` (`_inkFill`, `_stepCrosshair`, `_stepTank`,
   `_stepBubbles` byte-identical: SetGauge / SetGaugeAlpha unchanged), `Crosshair.Points.Label` (the Ammo copy's lines
   unchanged; InkWarning untouched; the removed HP value copy read it only with a health bar), `Actions.ReloadKey.Keycap`
   (InkWarning copies it at bind, after GameplayScreen.new, untouched; `_stepDevice` writes the same key text), `ModeLabel`
   + its goal line (the copy lines, `_stepMode`, `_rdBind`, `_stepRedesignTop` byte-identical; MobileController measures
   them: untouched).
2. **The Lobby [L] key and its in-combat lock** (every path of MatchHud's `_lobbyLeave`): L -> `_hookLobbyKey`
   (UserInputService + KeyBinds "Lobby") -> `PressDeathLobby` / `PressLobby` -> `leave:Press` -> Net RequestLeaveMatch;
   the KeyBar's LobbyBtn -> Trythis `_press` -> `ctx.Act("Lobby")` -> GameplayHUDNew `act` -> `hudNewActions().Lobby` ->
   `PressLobby`; the death screen's LOBBY -> `RequestLeave`; pad Y -> its ContextActionService binding -> `PressDeathLobby`;
   the server's answer (the rotation's QUIT_COMBAT_LOCK 5 s -> "InCombat") -> `_onEvent` Notify -> `leave:Reply`; per frame
   `leave:Step` / `leave:Reset`, `LobbyLeave.label(leave)` -> GameplayHUDNew `Step` info LobbyText / LobbyTone -> Trythis'
   L hint (shake + red cap flash on Refused, label pop on Busy) and -> the death card's `SetLeave`; `Inspect().Lobby`. All
   byte-identical. The removed pieces were a third consumer of the same label (GameplayScreen's own Controls.LobbyKey row:
   absent, `SetLobby` returned at once) and a click route through a row that doesn't exist (options.Lobby, never
   connected on FinalV2).
3. **Gun switching**: the cards' click -> Cards `lib.Act("Slot", index)` -> GameplayHUDNew `act` ->
   `gameplayNewActions().Slot` -> `MatchHud._switchSlot` -> WeaponController:SwitchSlot (or the input layer); the 1 / 2 /
   3 keys -> InputController.SlotPressed -> WeaponController `selectSlot` (and Cards' own press motion). Neither touched
   `options.SwitchSlot` (GameplayScreen's loadout buttons only); `_switchSlot` and both actions are byte-identical.
4. Final's HP bar (GameplayHUDNew, untouched), LowHealthEdge + scrims (above; `_aimScrims` byte-identical), HealthPulse /
   healthColor (byte-identical; EnemyBars' readers), EnemyInkBorder + HitInk, the strip feed glue, the rig glue, the hidden
   reticle's bloom (`_stepCrosshair`, stepAimCrosshair byte-identical), KeyBar visibility and Actions hidden
   (`_showParts`), touch positions and the map key cap (`_stepDevice`'s kept lines byte-identical), the minimap mount,
   `remaining`, `slotWeapon`, `inkPerRound`, `mapKeyText`, HudText's pure helpers: all byte-identical.
5. Not touched: the Classic crosshair / tank / bubbles / ammo group (`_stepTank`, `_stepBubbles`, the tank lines of new()
   and `_stepCrosshair`), the card minimap (`_buildAim`'s map part, stepAimMinimap, MapShine in `_aimReset` /
   `_aimDestroy` / `_aimInspect`).
6. Writes: bind -2 (listed, invisible), Step / Reset / Destroy / SetMapOpen / SetInspecting 0; MatchHud 0.
7. The CombatTextScreen wiring: byte-identical (above).

**Structural checks** on the 4 after files: `scratchpad/luacheck.py` (blocks / brackets / indent), `scratchpad/unused.py`,
`scratchpad/coins_stage3/coinscheck.py` (+ free names): all OK. Negative controls on the GameplayScreen after copy
(`scratchpad/s8b/neg/`): a call to the removed `paint` and to the removed `stepAimPanel` (free names), a missing `end`, a
stray `ITEM_ICON_SIZE` local (unused): all caught. Type tables: Fields == new()'s keys (61), Inspection == Inspect's
return, Aim == `_buildAim`'s keys (+ the optional CapMoved, as before). Line lengths of the added lines: <= 125 (the
file has 211-char lines). The K22 blocks: each checked the same way (S7's Script source on its own).

## Grep results (`greps.txt`; code only: comments and strings blanked)
Tree: `dump/view2330/src` with the 4 after files laid over (`scratchpad/s8b/view8b_scratch`, 1,572 scripts).
- The removed members anywhere (SetLobby, InspectBump(Time), HealthTextSize / Transparency, hpNumberLook, pillLeft, the
  six `_step*`, `_layoutLoadout`, the four `_aim*`, grenadeThrown, OnGrenade, stepAimPanel / Rows, the frame shines,
  fitPill, textLeftOf, designWidthOf / designPixel, clearPlate): **0 hits** (the same grep on view2330 itself: 66, the
  control). Raw (comments included): only comments
  (the dated notes, and stale ones in HudKeycaps :8, EnemyBars :125 / :312, StripFeed.spec :997: Optional hunks).
- The removed fields as `.field` anywhere: 46 hits, all other modules' own `self._...` (InventoryScreenV1 / V2, QuestPanel,
  FeedModel, GameplayHUDNew, Trythis, SplattedScreenV2, UiFx); none on a GameplayScreen.
- The removed locals / constants / types in the GameplayScreen after copy: 0 (the before copy: 70 hits, the control).
- `GameplayScreen.new` call sites: MatchHud (Gui, Store, PredictedInk, Reticle, Move + Motion) and 35 spec calls with
  `{ Gui, Store }` (+ Motion): none passes SwitchSlot or Lobby.
- The removed Inspect fields: no reader of GameplayScreen's (the `.Hp` hits are GameplayHUDNew's own Inspect, `.Lobby`
  MatchHud's model / the splatted card / the HudCues cap tree, `actions.Lobby` hudNewActions).
- Template paths: "Controls.LobbyKey" / "SettingsKey" / "InspectKey" survive only in HudKeycaps' cap rows (its own
  lookups, skipped where absent); "Loadout" / "HealthBar" in StageMapScreen's `hudObstacles` (reads Visible: hidden parts
  are no obstacle); "LobbyKey" in AdminDashboardController.HudEntry (a recursive search: no LobbyKey on FinalV2, so no
  match row there before or after); "Actions.ReloadKey.Keycap" in InkWarning.

## Spec cases (per filter)
**HudCues.spec** (`edits/HudCues_spec.py`): + a 2-line dated header note; the case "knows the viewer's own grenade leaving
the hand" removed (drop_case); the feedback case "hits, splats and shots reach the gameplay screen's feedback; nothing
without Redesign": its stub list `{ "OnShot", "OnHit", "OnSplat", "OnGrenade" }` -> without "OnGrenade" (the expected
calls never had one).
**HudRedesignAim.spec** (`edits/HudRedesignAim_spec.py`): + a 3-line dated header note, + `KeyHints`, + 2 cases at the
describe's end:
- "(2026-10-29) the low-health edges show at 30 % health or less, deeper as it drops, and hide when healed or splatted":
  the live template's Overlays.LowHealthEdge hidden at 200 / 200; at 50 HP shown, Inspect's RedesignAim.LowHealthEdge
  Alpha == `lowHealthAlpha(0.25, 2, false)`, every band's BackgroundTransparency == `edgeTransparency(alpha)`; at 20 HP
  deeper (same instant); hidden at 200 HP and when splatted. Passes before and after (a guard for what 8b keeps).
- "(2026-10-29) a template with the V1 bottom row binds safely: its parts stay hidden; the Reload hint's key follows the
  device": the live template has none of Loadout / HealthBar / Controls / WeaponPanel / Killstreak (asserted); visible
  Frames by those names (+ an Item1Btn TextButton, a HealthBar.Fill, a Controls.LobbyKey) stay hidden through a keyboard
  step, a map open / close, a Touch and a Gamepad step; Actions stays hidden, KeyBar shown on PC / hidden under the map
  and on touch; `Actions.ReloadKey.Keycap.Key.Text` == `KeyHints.text("Reload", device)` on keyboard and pad; Inspect has
  no Hp / Items / Panel / Lobby / Hints. **Fails on the before code** (Controls and WeaponPanel shown on PC; HealthBar and
  Killstreak never hidden).

**Predicted per filter** (today, live and drawn -> after the push; the A/B "live" vs "seeded" shows the same move):
| Filter | Today | After 8b | Why |
|---|---|---|---|
| Hud/ | 600 / 0 / 3 | **601 / 0 / 3** | HudRedesignAim +2, HudCues -1; the rest reaches only kept code (HudScreens, StripFeed, FinalHud, HudPolish, GameplayHUDNew, CrosshairRig / New, Leaderboard, DeathFlow / DeathLeave / HudData / RespawnGrace via MatchHud) |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | TouchLayout binds GameplayScreen on FinalV2: the touch step writes the same (its TOUCH_HUD_PARTS "Loadout" / "HealthBar" were absent before too) |
| UIKit/ | 131 / 0 / 1 | 131 / 0 / 1 | nothing reaches 8b's code (RespawnFlow only) |
| Lobby/ | 497 / 0 / 0 | 497 / 0 / 0 | none |
| Quests/ | 88 / 0 / 1 | 88 / 0 / 1 | HudCallouts only (unchanged) |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 | MapHint binds GameplayScreen on FinalV2: unchanged writes |
| "Settings" | 149 / 0 / 0 | 149 / 0 / 0 | CrosshairRig / Preview only |
| Menus/ | 170 / 0 / 2 | 170 / 0 / 2 | none |
(Social/StudioTrip.spec reads `GameplayScreen.remaining` only: byte-identical. Undrawn runs: 8a saw UIKit/ and Lobby/
miss 3 + 3 motion cases while the screen was locked; not 8b's.)

## Risks
- **Not compiled or run here** (no Luau). The Studio compile (push.lua's loadstring) and the A/B run are the real check.
- **Push both scripts or neither.** The guard checks all 4 before sums before writing; the writes then run one by one. A
  new GameplayScreen with the old MatchHud would call the gone `SetLobby` every frame (the "Gameplay" stepScreen errors;
  MatchHud stops the screen after 5). The other mix (new MatchHud, old GameplayScreen) is harmless. If a write fails
  midway, put the before copies back.
- **The new cases' assumptions:** the live template has Redesign = true, Overlays.LowHealthEdge with GuiObject bands,
  Actions.ReloadKey.Keycap.Key a TextLabel, a KeyBar, and none of the five V1 frames; `KeyHints.text` is deterministic in
  Edit (a rebound key reads the same on both sides of the comparison).
- **MobileController / HudEntry copies** are view2330's 10-29 morning ones (outside the 23:30Z check); read only. If either
  changed, re-check its template lookups (HudEntry's recursive "LobbyKey").
- **Rollbacks that now give less** (revive the .rbxm into Drafts first: backup/README.md, CHANGES.md §7):
  | Rollback (template) | What it no longer gets from GameplayScreen (8b) |
  |---|---|
  | `final_gameplay_hud/build/polish/rollback.lua` (FinalV1) | nothing (none of the parts; Actions behind the KeyBar) |
  | `final_gameplay_hud/build/lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisCards / TrythisPlates) | nothing (same) |
  | `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew) | nothing (same) |
  | `gameplay_hud_new/build/lead/code/rollback.lua` (GameplayNew / HUDNew), `gameplay_new_live/code/rollback.lua` (PreGameplayNew / GameplayNew) | GameplayNew: its Controls column (the "Lobby [L]" row with its Leaving... / In combat label and click, its other rows' landing): hidden at bind; L still works; AdminDashboard's "Admin ]" match row (cloned into Controls) hidden with it. PreGameplayNew: also the weapon slots / touch slot row, the root HealthBar (that template shows **no HP bar at all** now), the gun plate (WeaponPanel), the Controls column (Lobby / Settings / Inspect rows, R1 pills): hidden at bind; the stage map's key bar no longer lifts over them |
  | `hud_redesign/code/template/rollback.lua` (PreRedesign) | as PreGameplayNew (slots, HP bar, gun plate, Controls column) |
  | `gameplay_hud_new/build/lead/code/fix7_rollback.lua` (PictureHpBar) | nothing (no such parts) |
  The 10-04..10-08 templates without a rollback script (Group307 / 353 / 356 BigTop / 356 PrePolish, PreIcons,
  PrePolishing2) lose the loadout (slots, special), the HP bar (Loadout.HealthBar / root HealthBar), the Controls column
  and (356, PreIcons) the killstreak meter: hidden at bind. Their Actions row (shown: no KeyBar) keeps Reload (+ Map on
  307 / 353 / 356, now with its authored key text) and now also shows its Scoreboard / Quick Melee hints (authored text:
  Decision 2's alternative avoids it). None errors.
- **Switches that stop doing anything:** none new (`InspectBump` / `HealthTextSize` / `HealthTextTransparency` were module
  constants, not attributes).

## Template parts read by nothing after 8b (for the lead's template stage; not edited here)
- **`Screen.Actions.ScoreboardKey` and `Screen.Actions.QuickMeleeKey`** (their Label / Keycap subtrees): no code reads
  them (8a listed them "read by kept code until 8b"). Removable. Keep `Screen.Actions` (`_showParts` writes it) and
  `Actions.ReloadKey` (InkWarning's key copy; `_stepDevice`'s key text).
- Still read: ToastSlot and ModeLabel.Mode (the toast, kept), the 4 hidden parts that feed live code, Crosshair.AmmoSlot /
  Reticle, Overlays.*, KeyBar, Minimap.Keycap, EnemyInkBorder; 8a's list (Kill1 / Kill2, SpecialPrompt) unchanged.

## The quick TDM playtest: what to look at (stage 8b)
What the player sees change: **nothing** on the Final HUD (it has none of the removed parts; the toast stays). What could
break, and the block that shows it: the bind (K22a: Gameplay bound, rig, strip feed, no V1 fields, Actions hidden, the
Reload cap per device, a touch / pad round trip through the DevBridge's device override), the gun cards and 1 / 2 / 3
(K22b), Final's HP bar on a hit and GameplayScreen's low-health edges (S7 + K22e), the RELOAD / NO INK copies (K22f), the
Lobby key: the in-combat refusal on a rotation round (S3 + K22c + L + K22d) and the leave (K22g, last). The touch layout
of the real touch controls (MobileController) is not exercised (no touch device in Studio); K22a covers GameplayScreen's
touch step and TouchLayout.spec the rest.

**Order** (after K1 / K2 / C4 / S0 as usual, the HUD up): K22a -> keyPress Two + K22b, keyPress Three + K22b, keyPress One +
K22b -> (full health) S7, then K22e at once -> K22f -> **only on a rotation round** (deployed with SPAWN on the lobby
plate: ServerRole Lobby, QuitCombatLock 5): S3, K22c at once, keyPress L ~4 s after S3, K22d ~2 s later -> optional,
**last**: keyPress L (> 5 s after any hit) + K22g -> K9 + S9 -> stop. The Gamemodes card's TDM is a Studio trip (ServerRole
Match, QuitCombatLock 0): there an L press leaves the match at once (no combat lock on a match server, by design), so
K22c refuses to arm and K22g is the only Lobby check; it ends the trip.

```lua
--==[ K22a | Client | (stage 8b) the bind after the bottom-row strip: no V1 parts or fields, Actions hidden, the Reload key cap per device, a touch / pad round trip (~3 s) ]==
-- GameplayScreen keeps the live parts (the rig, the strip feed, the map card's key, the low-health edges) and drops the
-- V1 bottom row: its Inspect has no Hp / Items / Panel / Hints / Lobby / InspectBumps, RedesignAim no NameStamp / Keys /
-- Pills; Screen has no Loadout / HealthBar / Controls / WeaponPanel / Killstreak; Actions stays hidden behind the KeyBar;
-- the Reload key cap gets the device's key ("" on touch); on touch the KeyBar and the map key cap hide and the kill feed,
-- the special prompt and the map card take their TouchPosition (DevBridge "Device": the HUD's override only)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
local S = gui and gui:FindFirstChild("Screen")
local function find(path)
	local node = S
	for name in string.gmatch(path, "[^%.]+") do node = node and node:FindFirstChild(name) end
	return node
end
local function vis(path)
	local node = find(path)
	return if node == nil then "absent" elseif node:IsA("GuiObject") then node.Visible else node.ClassName
end
local function snap(tag)
	local key = find("Actions.ReloadKey.Keycap.Key")
	local function pos(name) local node = find(name) return node and tostring(node.Position) end
	return { Tag = tag, KeyBar = vis("KeyBar"), Actions = vis("Actions"), ReloadKey = key and key.Text, MapKeyCap = vis("Minimap.Keycap"),
		KillFeed = pos("KillFeed"), SpecialPrompt = pos("SpecialPrompt"), Minimap = pos("Minimap") }
end
local i = K.I()
local g = i and i.Gameplay
local left = {}
for _, f in { "Hp", "HpFill", "HpGhost", "HpFlash", "Items", "ActiveSlot", "SpecialReady", "Killstreak", "KillstreakText",
	"Hints", "Panel", "LoadoutShown", "InspectBumps", "Lobby" } do
	if g ~= nil and g[f] ~= nil then table.insert(left, f) end
end
local aim = g and g.RedesignAim
local parts = {}
for _, name in { "Loadout", "HealthBar", "Controls", "WeaponPanel", "Killstreak", "Actions", "Actions.ScoreboardKey",
	"Actions.QuickMeleeKey", "Actions.ReloadKey" } do
	parts[name] = vis(name)
end
local snaps = { snap("keyboard") }
pcall(K.UI.Invoke, K.UI, "Device", "Touch")
task.wait(0.8) table.insert(snaps, snap("touch"))
pcall(K.UI.Invoke, K.UI, "Device", "Gamepad")
task.wait(0.8) table.insert(snaps, snap("gamepad"))
pcall(K.UI.Invoke, K.UI, "Device", nil)
task.wait(0.8) table.insert(snaps, snap("back"))
local n, e = K.errors()
return K.J({ Bound = g ~= nil, Rig = g ~= nil and g.Crosshair ~= nil, Strip = g ~= nil and g.StripFeed ~= nil, MapKey = g and g.MapKey,
	Inspecting = g and g.Inspecting, V1FieldsLeft = left, Aim = aim and { NameStamp = aim.NameStamp, Keys = aim.Keys, Pills = aim.Pills,
	Edge = aim.LowHealthEdge }, Parts = parts, Snaps = snaps, Errors = n, LastErrors = e })
```
Expect: Bound / Rig / Strip true, MapKey "M", Inspecting false, `V1FieldsLeft` `{}`, Aim NameStamp / Keys / Pills nil and
Edge `{ Shown = false, Alpha = 0 }` at full health; Parts: the five V1 frames "absent", Actions false,
Actions.ScoreboardKey / QuickMeleeKey **true** (their own template Visible inside the hidden row: 8a's code wrote them
false at bind; the one Inspect-level difference, invisible), Actions.ReloadKey true; Snaps: keyboard {KeyBar true, Actions
false, ReloadKey "R" (or the rebound key), MapKeyCap true, the authored positions}, touch {KeyBar false, Actions false,
ReloadKey "", MapKeyCap false, KillFeed / SpecialPrompt / Minimap at their TouchPosition}, gamepad {KeyBar true, Actions
false, ReloadKey the pad's glyph text, the authored positions}, back = keyboard; 0 errors. (If the HUD looks off after the
block, invoke "Device" nil once more.)

```lua
--==[ K22b | Client | (stage 8b) the gun cards and 1 / 2 / 3: run after keyPress Two, then Three, then One ]==
-- the cards' clicks and the slot keys never went through GameplayScreen (a card calls MatchHud's Slot action ->
-- :_switchSlot -> WeaponController:SwitchSlot; a key InputController.SlotPressed -> WeaponController): the held card and
-- the rig's gun follow each key; GameplayScreen has no Items / ActiveSlot any more (and needs none)
local K = _G.STRIP
task.wait(0.8)
local h = K.hud()
local i = K.I()
local g = i and i.Gameplay
local x = g and g.Crosshair
local n, e = K.errors()
return K.J({ SlotStyle = h and h.SlotStyle, SlotCount = h and h.SlotCount, Slots = h and h.Slots, Weapon = x and x.WeaponId,
	GameplayItems = g and g.Items, Errors = n, LastErrors = e })
```
Expect (as K16 on 10-28): SlotStyle Cards, SlotCount 3; after Two the pistol card held (Held 2), Weapon InkPistol; after
Three the slot-3 card (the RPG with the 8a loadout) held, Weapon its id; after One the sniper held, Weapon InkSniper;
GameplayItems nil; 0 errors. (A card click can't be scripted here; its path is code-proven above.)

```lua
--==[ S7 | Server | (stage 8b) Hurt hard: the nearest enemy bot hits the player 150 at +2 s (needs more than 160 HP; K22e right after) ]==
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
assert(SSS:FindFirstChild("PT_PolishRunner"), "run S0 first")
RS:SetAttribute("PT_Result", nil)
local s = Instance.new("Script")
s.Name, s.Archivable = "PT_Run7", false
s.Source = [[
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local R = require(script.Parent.PT_PolishRunner)
local BaseFields = require(RS.Shared.Maps.BaseFields)
local _, my = R.me()
local rec = if type(my) == "number" then RS.Combatants:FindFirstChild(tostring(my)) else nil
local out = { Scenario = "HurtHard", Me = my, HpBefore = rec and rec:GetAttribute("HP") }
local e = R.pick(true)
if e == nil then
	out.Error = "no enemy bot to hit the player"
elseif type(out.HpBefore) ~= "number" or out.HpBefore <= 160 then
	out.Error = "the player has " .. tostring(out.HpBefore) .. " HP: wait for full health (a 150 hit would splat)"
else
	task.wait(2)
	local live = BaseFields.Active()
	BaseFields.SetOverride({ Panels = live.Panels, Zones = {} })
	local ok, err = pcall(function()
		out.Hit = R.hit(my, e, 150, "Body")
	end)
	BaseFields.SetOverride(nil)
	out.ZonesBack = #BaseFields.Active().Zones
	if not ok then out.Error = tostring(err) end
end
out.Done = workspace:GetServerTimeNow()
RS:SetAttribute("PT_Result", Http:JSONEncode(out))
script:Destroy()
]]
s.Parent = SSS
return "S7 scheduled (HurtHard: 150 at +2 s)"

--==[ K22e | Client | (stage 8b) right after S7: the HP bar and the low-health edges, frame by frame (8 s) ]==
-- Final's HP bar drains to 25 % (GameplayHUDNew Inspect().Hp); GameplayScreen still draws Overlays.LowHealthEdge at 30 %
-- or less (its 4 bands, deeper as health drops) and hides it again once health is back above 30 % (the HealthBar's own
-- motion, number and shine went: only the edges were live)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local W = { Frames = 0, EdgeFrames = 0, BandMin = 1, FirstEdgeS = nil, LastEdgeS = nil, HpMin = math.huge }
local t0 = os.clock()
local conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local ov = gui and gui:FindFirstChild("Overlays")
	local edge = ov and ov:FindFirstChild("LowHealthEdge")
	if edge == nil or not edge:IsA("GuiObject") then return end
	W.Frames += 1
	local t = os.clock() - t0
	if edge.Visible then
		W.EdgeFrames += 1
		W.FirstEdgeS = W.FirstEdgeS or t
		W.LastEdgeS = t
		for _, b in edge:GetChildren() do
			if b:IsA("GuiObject") then W.BandMin = math.min(W.BandMin, b.BackgroundTransparency) end
		end
	end
	local r = RS.Combatants:FindFirstChild(tostring(P:GetAttribute("CombatantId")))
	local hp = r and r:GetAttribute("HP")
	if type(hp) == "number" then W.HpMin = math.min(W.HpMin, hp) end
end)
local bar = {}
while os.clock() - t0 < 8 do
	local h = K.hud()
	if h and type(h.Hp) == "table" then
		table.insert(bar, { AtS = math.round((os.clock() - t0) * 10) / 10, Fraction = h.Hp.Fraction, Width = h.Hp.Width })
	end
	task.wait(0.5)
end
conn:Disconnect()
local i = K.I()
local aim = i and i.Gameplay and i.Gameplay.RedesignAim
local n, e = K.errors()
return K.J({ Frames = W.Frames, EdgeFrames = W.EdgeFrames, FirstEdgeS = W.FirstEdgeS, LastEdgeS = W.LastEdgeS, BandMin = W.BandMin,
	HpMin = W.HpMin, HpBar = bar, EdgeNow = aim and aim.LowHealthEdge, PT_Result = RS:GetAttribute("PT_Result"), Errors = n,
	LastErrors = e })
```
Expect: PT_Result HurtHard with Hit.Applied true and Hp 50 (if S7 says "wait for full health", wait and run S7 + K22e
again); HpMin 50; HpBar Fraction down to 0.25 within ~2.5 s, then back up with the regen (1.3 s after the hit);
EdgeFrames > 0 from FirstEdgeS ~2 s (the hit) to LastEdgeS (health back above 30 %), BandMin about 0.35-0.45
(`edgeTransparency` at 25 %, the pulse's phase); EdgeNow Shown false at the end once healed; 0 errors.

```lua
--==[ K22f | Client | (stage 8b) the RELOAD warning: fire the gun in hand (press / release) until its magazine is empty (<= 12 s) ]==
-- InkWarning's copies of Crosshair.Points.Label and Actions.ReloadKey.Keycap (made at bind, untouched by 8b): "RELOAD"
-- with the device's key cap shows between the last round and the auto reload (0.2 s later), "NO INK" uses the same
-- label copy. Best effort (the RELOAD window is short): the copies and what they showed are reported either way
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local W = { Seen = {}, KeyText = nil }
local t0 = os.clock()
local conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local c = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("Crosshair")
	local label = c and c:FindFirstChild("InkWarning")
	local key = c and c:FindFirstChild("InkWarningKey")
	if label and label:IsA("GuiObject") and label.Visible then
		local text = label:FindFirstChild("Text")
		local word = if text and text:IsA("TextLabel") then text.Text else "?"
		if W.Seen[word] == nil then W.Seen[word] = math.round((os.clock() - t0) * 100) / 100 end
	end
	if key and key:IsA("GuiObject") and key.Visible then
		local k = key:FindFirstChild("Key")
		W.KeyText = if k and k:IsA("TextLabel") then k.Text else "?"
	end
end)
local presses = 0
while os.clock() - t0 < 12 and W.Seen["RELOAD"] == nil and W.Seen["NO INK"] == nil do
	pcall(K.W.Invoke, K.W, "Trigger", true)
	task.wait(0.25)
	pcall(K.W.Invoke, K.W, "Trigger", nil)
	task.wait(0.2)
	presses += 1
end
task.wait(0.6)
conn:Disconnect()
pcall(K.W.Invoke, K.W, "Trigger", nil)
local i = K.I()
local c = P.PlayerGui.GameplayHUDScreen.Screen:FindFirstChild("Crosshair")
local n, e = K.errors()
return K.J({ Presses = presses, Seen = W.Seen, KeyCapText = W.KeyText, Warning = i and i.InkWarning,
	Copies = { Label = c ~= nil and c:FindFirstChild("InkWarning") ~= nil, Key = c ~= nil and c:FindFirstChild("InkWarningKey") ~= nil },
	Errors = n, LastErrors = e })
```
Expect: Copies `{ Label = true, Key = true }`; with luck Seen `{ RELOAD = <s> }` and KeyCapText "R" on keyboard (the sniper
empties in 5 presses, the pistol in 12); Warning Kind "None" again after the auto reload; 0 errors. A miss of the 0.2 s
window is not a failure (the copies are made at bind by InkWarning, which 8b doesn't touch).

```lua
--==[ K22c | Client | (stage 8b, a rotation round only) right after S3: watch the Lobby key's answer (then keyPress L ~4 s after S3: inside the 5 s combat lock) ]==
-- the L key, the Lobby hint's click and the in-combat lock never went through GameplayScreen (its "Lobby [L]" row and
-- :SetLobby are gone): L -> MatchHud:PressLobby -> RequestLeaveMatch; MatchService answers "InCombat" within 5 s of a hit
-- -> the model reads "In combat" (Refused, 2 s) -> GameplayHUDNew's L hint shakes and its cap flashes red. The watcher
-- reads the drawn hint every frame and the model twice a second
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local role, lock = RS:GetAttribute("ServerRole"), RS:GetAttribute("QuitCombatLock")
if type(lock) ~= "number" or lock <= 0 then
	return "K22c NOT armed: ServerRole " .. tostring(role) .. ", QuitCombatLock " .. tostring(lock) .. " (no combat lock here: an L press "
		.. "leaves the match at once; run K22g as the last step instead)"
end
if K.K22 and K.K22.Conn then K.K22.Conn:Disconnect() end
local i0 = K.I()
local W = { Started = os.clock(), Frames = 0, FlashMin = 1, FirstFlashS = nil, XMin = math.huge, XMax = -math.huge,
	Sent0 = i0 and i0.Lobby and i0.Lobby.Sent, Models = {}, LastInspect = -1 }
W.Conn = RunService.RenderStepped:Connect(function()
	local gui = P.PlayerGui:FindFirstChild("GameplayHUDScreen")
	local bar = gui and gui:FindFirstChild("Screen") and gui.Screen:FindFirstChild("KeyBar")
	local btn = bar and bar:FindFirstChild("LobbyBtn")
	if btn == nil or not btn:IsA("GuiObject") then return end
	W.Frames += 1
	local t = os.clock() - W.Started
	local x = btn.Position.X.Scale
	W.XMin, W.XMax = math.min(W.XMin, x), math.max(W.XMax, x)
	local cap = btn:FindFirstChild("Keycap")
	local flash = cap and cap:FindFirstChild("Flash")
	if flash and flash:IsA("GuiObject") and flash.BackgroundTransparency < W.FlashMin then
		W.FlashMin = flash.BackgroundTransparency
		if W.FirstFlashS == nil and W.FlashMin < 0.9 then W.FirstFlashS = t end
	end
	if t - W.LastInspect >= 0.5 then
		W.LastInspect = t
		task.spawn(function()
			local i = K.I()
			local m = i and i.Lobby
			local last = W.Models[#W.Models]
			if m and (last == nil or last.Stage ~= m.Stage or last.Reason ~= m.Reason) then
				table.insert(W.Models, { Stage = m.Stage, Reason = m.Reason, Sent = m.Sent, AtS = os.clock() - W.Started })
			end
		end)
	end
end)
K.K22 = W
return "K22c watching the Lobby hint (ServerRole " .. tostring(role) .. ", QuitCombatLock " .. tostring(lock) .. "): keyPress L ~4 s after S3"

--==[ K22d | Client | (stage 8b) the Lobby key's report (~2 s after keyPress L; STOP = true ends the watcher) ]==
local STOP = true
local K = _G.STRIP
local W = assert(K.K22, "run K22c first")
local P = game:GetService("Players").LocalPlayer
local i = K.I()
local n, e = K.errors()
if STOP and W.Conn then W.Conn:Disconnect() W.Conn = nil end
return K.J({ Frames = W.Frames, Models = W.Models, Sent0 = W.Sent0, Lobby = i and i.Lobby, FlashMin = W.FlashMin,
	FirstFlashS = W.FirstFlashS, ShakeX = { W.XMin, W.XMax }, Deployed = P:GetAttribute("Deployed"), HudAllowed = i and i.HudAllowed,
	Errors = n, LastErrors = e })
```
Expect (rotation round): Models Idle -> Sending (Sent = Sent0 + 1) -> Refused / Reason "InCombat" -> Idle about 2 s later;
FlashMin about 0.2 (the L cap's red flash), FirstFlashS at the answer; ShakeX a small range (the 3 px shake); Deployed true,
HudAllowed true; 0 errors. On a match server K22c returns "NOT armed" (do not press L there before the end).

```lua
--==[ K22g | Client | (stage 8b, optional, LAST: it takes the player out of the round) keyPress L > 5 s after any hit, then run: the leave ]==
-- out of combat one press leaves at once: the model goes Sending -> Left ("Leaving...", the L hint's label pops) and the
-- rotation takes the player to the lobby (Deployed false; on a lobby server the leave's splat wipe covers the way out)
local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local t0 = os.clock()
local models, leftAt = {}, nil
while os.clock() - t0 < 12 do
	local i = K.I()
	local m = i and i.Lobby
	local last = models[#models]
	if m and (last == nil or last.Stage ~= m.Stage) then
		table.insert(models, { Stage = m.Stage, Reason = m.Reason, Sent = m.Sent, AtS = os.clock() - t0 })
	end
	if leftAt == nil and P:GetAttribute("Deployed") == false then leftAt = os.clock() - t0 end
	if leftAt ~= nil and os.clock() - t0 - leftAt > 1 then break end
	task.wait(0.4)
end
local n, e = K.errors()
return K.J({ Models = models, LeftAfterS = leftAt, Deployed = P:GetAttribute("Deployed"), Errors = n, LastErrors = e })
```
Expect: Models Sending (or already Left) -> Left; LeftAfterS a few s; Deployed false (the lobby comes back; on the Studio
trip the trip returns, Notify Return); 0 errors. K9 now also disconnects the K22 watcher; S9 also removes PT_Run7 (S7's
Script removes itself when it finishes).

## For the user / the polish lead / later stages
1. **For the user:** nothing changes on the live HUD (the Final HUD never had these parts). The toast stays, as you chose
   ("Keep it", 2026-10-29).
2. **For the lead:** Decisions 1-3 and 5 (RETIRED_PARTS; the Scoreboard / Quick Melee hide dropped, with its RETIRED_PARTS
   alternative; the Map cap's text; `grenadeThrown` with its HudCues case, or keep both); the rollback table (PreGameplayNew
   / PreRedesign / the 10-04..10-08 templates show no HP bar any more; GameplayNew loses its Controls column); the two
   HudRedesignAim cases (the low-health edges had no spec); the template stage can delete Actions.ScoreboardKey /
   QuickMeleeKey; kit.lua's K22 blocks and the Studio-trip note (no combat lock there).
3. **HudMotion stage:** `:Slide` has no caller now, and the keys "Weapons", "Key1" .. "Key3" are read by nothing
   (GameplayHUDNew reads Health / Ability1-3 / Mode and calls Pose / Pour). Check IntroLength before dropping Key3 (8a:
   the INTRO's last-ending step).
4. **Later tidy:** `Ui.bump` (no game caller: SetInspecting / SetLobby were its only ones), `GameplayScreen._connections`
   (always empty), ReloadKey's key text in `_stepDevice` (invisible on FinalV2: Actions hidden; InkWarning keys its own
   copy), HudKeycaps' Controls.* cap rows (no live template has them; the old ones keep Controls hidden now),
   `GameplayScreen.healthColor` / `HealthPulse` (EnemyBars is the only reader: could move there), MatchHud :854's comment
   ("today's GameplayScreen.Options has no Motion": it has had Motion since 10-11).
5. **Stage 8c:** not written (the toast stays).

## Optional hunks (not applied: comments only, in files this stage doesn't push)
```diff
--- MatchHud.HudKeycaps :8-9
-	TweenService. Only the cap's Position and its shadow's Offset move: GameplayScreen's bumps (SetInspecting / SetLobby:
-	the cap's HudPop UIScale), and HudMotion's poses (UIScales up the tree) keep working on top.
+	TweenService. Only the cap's Position and its shadow's Offset move: HudMotion's poses (UIScales up the tree) keep
+	working on top ((2026-10-29, old HUD cleanup stage 8b) GameplayScreen's cap bumps went with its Controls column).
--- MatchHud.Screens.EnemyBars :36
-	colours instead of the team's ink: the HUD HealthBar.Fill's grey shading over GameplayScreen.healthColor (green ->
+	colours instead of the team's ink: the old HUD HealthBar.Fill's grey shading over GameplayScreen.healthColor (green ->
--- MatchHud.Screens.EnemyBars :125
-local HEALTH_LOW = 0.3 -- (2026-10-11) the player's bar glows at this fraction and below (GameplayScreen._stepHealth)
+local HEALTH_LOW = 0.3 -- (2026-10-11) the player's bar glowed at this fraction and below (GameplayScreen._stepHealth, gone 2026-10-29)
--- MatchHud.Screens.EnemyBars :312
-	(2026-10-11) A teammate's bar in the player's health colours (GameplayScreen._stepHealth's look): the colour of the
+	(2026-10-11) A teammate's bar in the player's health colours (the old HUD bar's look, GameplayScreen.healthColor): the colour of the
--- MatchHud.Screens.StageMapScreen :22-23
-	                HUD's health bar / loadout where it would reach them (GameplayScreen:SetMapOpen hides the touch
-	                loadout row, which sits under it there)
+	                HUD's health bar / loadout where it would reach them (2026-10-29: no live HUD has either; an old
+	                template's are hidden at bind)
--- MatchHud.Screens.StageMapScreen :37-38
-	               (GameplayHUDScreen Loadout.SpecialBtn, same state and key cap), which stays on screen
-	               while the map is open (GameplayScreen:SetMapOpen keeps the loadout)
+	               (GameplayHUDScreen Loadout.SpecialBtn until 2026-10-29: gone with the old loadout)
--- Tests.Hud.StripFeed.spec :997
-			-- GameplayHUDNew gets the Lobby row's state (the pair GameplayScreen:SetLobby gets)
+			-- GameplayHUDNew gets the Lobby key's state (LobbyLeave.label; GameplayScreen:SetLobby went 2026-10-29)
--- UIController.MatchHud :854 (when MatchHud is next edited)
-		-- (2026-10-11, HUD redesign) options.Motion (typed loosely: today's GameplayScreen.Options has no Motion)
+		-- (2026-10-11, HUD redesign) options.Motion (MatchHud's HudMotion; nil without Redesign)
```
Stage 8a's other Optional hunks (StripFeed :6-7 / :393, FeedModel :21, HudScreens.spec :4-5, FinalHud.spec :336) still
apply as written there; its MatchHud ones (:91, :100-101, :420-421, :1442) are applied in this stage.

## The coordinator's change and the live run (2026-10-30 00:38-00:53Z)
- **Decision 2 taken as its alternative.** The Scoreboard / Quick Melee hints moved from the bind's own hide into
  RETIRED_PARTS (`"Actions.ScoreboardKey"`, `"Actions.QuickMeleeKey"`; the header, the RETIRED_PARTS comment and the bind's
  comment reworded; `edits/GameplayScreen.py`, the helper's copy kept in the session scratchpad). FinalV2's bind keeps its 2
  writes (now in RETIRED_PARTS' loop, before the first frame as before), and the 10-04..10-08 templates without a KeyBar
  show no stale Scoreboard / Quick Melee hints: the rollback table's last paragraph and K22a's expectation
  (ScoreboardKey / QuickMeleeKey **false** now, not true) change accordingly. GameplayScreen's after copy is
  **103992 / 2707631293** (the helper's 103964 / 2448174139); the other three after copies are the helper's, byte for
  byte. The template stage can still delete the two hints (RETIRED_PARTS skips a missing part).
- **Checked before the push:** `patch_stage.py stage8b` reproduces after/; every name the stage must keep is still there
  (InkTank / Fill / SetGauge(Alpha), Points, ReloadKey's Keycap, ModeLabel, the toast + SetToast, ToastSlot,
  LowHealthEdge, HealthPulse / healthColor, StripFeed / OnElimination / OnFeedEvent, Minimap, SetMapOpen, SetInspecting,
  EnemyInkBorder, HitInk; MatchHud's 25 CombatText lines, PressLobby's 8 mentions, SetToast); what is left of SetLobby /
  SwitchSlot / BombEvent / grenadeThrown is comments plus the live `_switchSlot` (weapon.SwitchSlot) and the death
  screen's SetLobbyKey. Live at 00:41Z: the 4 before copies and MobileController (44358 / 3178204466), InputController
  (35736 / 3588695793), HudEntry (11201 / 302342564), InkWarning (6273 / 2975862384), InkWarningModel (4329 / 3441667337)
  all equal view2330; FinalV2's own template has Actions.Visible = false (its three hints Visible = true inside).
- **Live run:** STRIP.md "Stage 8" (8b sections): the A/B, the push, the 8 drawn filters and the TDM playtest all as
  predicted; one finding outside 8b (the touch map key cap, below).
- **Finding (not 8b, unchanged code):** Trythis writes the round map's key cap Visible every frame
  (`setVisible(self._mapCap, ct > 0)`), while GameplayScreen's `_stepDevice` hides it once per device change on touch
  (`mapKeyText` "" : the card itself is the MAP button). Trythis wins, so a touch player most likely sees an "M" key cap
  on the map card. Seen under the HUD's device override (K22a: MapKeyCap true on touch); left alone.
