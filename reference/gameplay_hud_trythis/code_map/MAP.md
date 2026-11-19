# Code map: the four live HUD parts the "trythis" design replaces (read 2026-10-19)

Read-only pass for the motion plan (design: `../figma/trythis.png`). Nothing in the place or the repo was changed.

## Source of truth

- **Roblox Studio was closed.** `list_roblox_studios` returned no studios on 7 tries (2026-10-19, about 15:15 to 16:05);
  only the StudioMCP helper process runs, not RobloxStudio. **Every fact below comes from local mirrors**, so a push
  made after a mirror's date is not seen. Re-check the "Unverified" list in Studio before building.
- Newest copy of each script (paths under `reference/`):

| Alias | Local file | Studio script | Date |
|---|---|---|---|
| HN | `gameplay_hud_new/build/lead/code/GameplayHUDNew.lua` (82319 B, as pushed) | `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew` | 10-18 |
| GS / FL | `gameplay_hud_new/build/feedborder/after/GameplayScreen.lua` (220596 B) / `FeedLook.lua` | `…MatchHud.Screens.GameplayScreen` (+ children FeedLook, HitInk) | 10-16 |
| MH | `deathscreen_inkshot/build/code/MatchHud.lua` (124669 B, as pushed) | `…Controllers.UIController.MatchHud` | 10-17 |
| ST | `gameplay_hud_new/build/lead/code/Store.lua` (19664 B) | `…MatchHud.Store` | 10-16 |
| CR / CC | `gameplay_hud_new/build/crosshair/after/CrosshairRig.lua` (57443 B) / `CrosshairConfig.lua` (10938 B) | `…MatchHud.Screens.CrosshairRig` / `ReplicatedStorage.Shared.Config.CrosshairConfig` | 10-16 |
| HC | `gameplay_hud_new/build/callouts/after/HudCallouts.lua` (96860 B) | `…MatchHud.Screens.HudCallouts` | 10-16 |
| HM | `gameplay_hud_new/build/lead/before/HudMotion.lua` (14449 B) | `…MatchHud.HudMotion` | 10-16 |
| MC | `teleport_inkshot/build/motion_v2/polish2/after/MapController.lua` (71380 B) | `…Client.Controllers.MapController` | 10-17 |
| RC | `remove_test_arena/delete/after/ReplicatedStorage.Shared.Config.RotationConfig.lua` (5859 B) | `ReplicatedStorage.Shared.Config.RotationConfig` | 10-18 |
| M13 | `weapons_redesign/code/mirror/<dotted name>.lua` (near-full place mirror) | as named | **10-13** |

M13 is used only for modules no later record reports touching: FeedModel, Types.Combat, MapController.MinimapView (MV),
TurfRaster (TR), MapProjection, PaintController, TurfGrid, ModeCatalog, TurfWarMode, PlayerConfig, CombatantStore,
NetworkConfig, InkWarning / InkWarningModel, AmmoModel, KillFeats, CaptureTheFlagMode, MobileController.

## Facts that matter for a motion plan

1. **One ScreenGui, several binders.** `StarterGui.UI.GameplayHUDScreen` (attribute `Layout = "GameplayHUDNew"`, cloned at
   runtime): GameplayHUDNew draws the top (roster, clock, Points, Leading!); GameplayScreen draws the kill feed, the
   crosshair + ink gauge and hosts the minimap card; HudCallouts draws call-outs / the prompt pill; MatchHud wires events.
   Everything is frame-stepped (no TweenService); entrances come from HudMotion (InkSplat kit, 1/4 speed), feedback at full speed.
2. **Modes in rotation: TDM and CTF only.** TDM team score = team splats (first to 100, 600 s, sudden-death overtime up to
   60 s); CTF = captures (first to 10). Maps: TidewaterPlaza (5v5 bot fill, humans grow it) and TestingMap (10v10).
   **Max 20 combatants = 10 per team.** Turf War exists in code but is out of the rotation (tester plan D3).
3. **No turf % anywhere on the HUD**, but `PaintController:GetCoverage()` on the client gives `{ TotalScoreableCells,
   ByOwner }` cheaply (team modes paint with owner = TeamId). It is the replica, so approximate.
4. **Roster today = 6 cards per team**: ranks 1-5 + the team's last place (real rank), the viewer always on screen; a 5v5
   shows 5. A 10 + 10 row needs `CardsPerTeam = 10` and new HudMotion card keys (only Card1-Card10 exist for both teams).
5. **Cards:** enemy HP only for 4 s after a hit; splatted = grey + X stamp + 7° droop; a kill punches the card x1.12.
6. **Points / Leading!:** every score increase squashes the splat x1.14, throws 4 drops + 8 spray droplets, punches the
   number x1.38 with a ±4° wobble; Leading! stamps from x1.5 at the leader's roster end, hidden on a tie. No progress /
   tug bar exists; `Store.Match.ScoreLimit` is available but unused since D16.
7. **Clock:** white, yellow ≤ 60 s, red #ff4b4b ≤ 10 s, "+m:ss" in overtime; the label kicks at 60, 30 and 10…1.
   The big 10…1 ring is HudCallouts' Countdown, separate.
8. **Minimap = live paint** (TurfRaster from the replica grid; this place uses "Runs" mode = up to 3000 pooled Frames per
   view, EditableImage blocked) + spawn pads + Super Jump marks + ≤ 12 dots + a facing arrow. The **whole map is stretched
   over the card with your base at the bottom: not player-centred, not heading-up.** 20 Hz while on screen.
9. **M is a tap-latch:** tap = open and stay, hold ≥ 0.3 s = peek, tap / X / damage = close. The open map hides the
   minimap card, Top, crosshair and kill feed. MobileController uses the part named `Minimap` as the touch MAP button.
10. **The "ink" gauge shows the MAGAZINE** (`Ammo / MagSize`) for every gun; the ink TANK (`Ink / MaxInk`, 100) only when
    the held slot has no magazine (the grenade slot). Tank refill: 9/s kid (after 0.9 s), 42/s swimming, 4.5/s exposed
    squid. Guns top up a round every ReloadTime / Size s after 0.5 s without firing, paid from the tank. Grenade = 50 ink;
    specials cost no ink.
11. **Gauge look:** drop icon + 42×8 pill at the crosshair's lower right, team-ink fill, red pulse ≤ 25 %, ink bubbles while
    it rises, fades in on use and out 2 s after; the whole rig tilts ±20° toward movement in squid form. "NO INK" and
    "RELOAD [key]" texts remain; LOW INK and RELOADING texts are gone (2026-10-12).
12. **Kill feed:** 5 rows × 8 s on this layout, 380×48 pills 8 px apart, newest on top; critically damped slide in from the
    right (≈ 0.45 s), down a slot keeping speed, out to the right; gold = your splat, red = you splatted, both pop x1.08
    at 0.2 s; one shine per new row; gun = a white "Sketch" ViewportFrame of the model, pictograms for specials / the sea.
13. **Feed payload** = `CombatantEliminated` (killer?, victim, assists, source kind, weapon / sub / special id, names,
    `Headshot?`); team ids and inks come from the Store. Headshots are not shown (Chat 42 decision).
14. **No non-kill rows exist.** Sources for "OKKO … READY"-style rows: every combatant's `SpecialReady` record attribute,
    the CTF `Notify` Banner (`Id, TeamId, CombatantId, FlagTeamId`), KillFeats, the viewer's SpecialPrompt. The specials
    are Tidal Slam and Ink Tempest: **there is no "Tidal Surge"**.
15. **Transparency belongs to UiScreens fades**: HUD sections use no CanvasGroups (panels grow from x0.15 instead of
    fading; HM 53), binders snapshot authored transparencies at bind and write them only while no fade runs. A round,
    rotating minimap or fading rows need a CanvasGroup plan (and ViewportFrame icons have their own limits).

## 1. Top bar (roster, clock, Points, Leading!)

**Where**
- Template `StarterGui.UI.GameplayHUDScreen.Screen` (attributes `Layout`, `Version = "GameplayHUDNewV1"`, `Redesign = true`,
  `BigRows = 1.25`). Rects in 1080p design px from the import plan (`gameplay_hud_new_figma_export/plan_fixed.lua:1-282`):
  - `Top` ≈ 194–1698 × 10–160: `Top.Score` (static art `Bar` 1399×27 and `Pill` 176×60; `Clock.Icon`, `Clock.Time`),
    `Top.Ally.Ally1-6` and `Top.Enemy.Enemy1-6` (108×147 each, adjacent, #1 next to the clock).
  - Card: `Splat` (RimEdge / Rim / Body / Drop1-4 grey shading + white `Gloss` children), `Splat.Well.Avatar`,
    `Splat.Well.X`, `Rank`, `Kills`, `HP.Track / Trail / Fill`.
  - `AllyPoints` / `EnemyPoints` (≈ 215×148 under the roster, x ≈ 624–839 / 1052–1267): RimEdge / Rim / Body / Drop1-4,
    `Score`, `Label`. `Leading` (184×98: `Bg` with a UIGradient, `Label`), placed at runtime.
- Binder HN: `new` 928 (cards 1067-1075, Points 1077-1082); `Step` 2173 → `stepClock` 1231, `stepCards` 1268,
  `stepPoints` 1463 (Leading 1548-1581, `placeLead` 1422); pure `rosterSlots` 257, `leadSpot` 294, `healthColor` 318;
  constants 72-100; `CARD_KEYS` 802. MH binds it at 858-880 (into the `screens.GameplayNew` slot) and steps it after
  GameplayScreen (MH 2538-2548) with `{ Visible, MapOpen, BoardOpen }`.

**Data**

| Piece | Reads | Meaning |
|---|---|---|
| sides | `store:LocalTeam()` (ST 393) | your team always on the left (HN 1225) |
| clock | `GameplayScreen.remaining` (GS 1477): `Rotation.RoundEndsAt` while `Rotation.Phase == "Round"`, else `Match.MatchEndsAt` / `PhaseEndsAt` (Playing / FinalPhase), 0 after; `Match.Overtime` | `TimerModel.format`, "+" prefix in overtime |
| Points | `store.Match.TeamScores[teamId]` (MatchScoreUpdated → `OnScores`, ST 535) | TDM team splats, CTF captures |
| inks | `store:TeamColor(teamId)` (team folder colour, else PaintOwners; ST 452) | palette per match: Tangerine/Cobalt, Bubblegum/Mint, Lemon/Grape, Aqua/Cherry, Lime/Magenta (+ colour-blind remap) |
| cards | `store:Participants()` (Present, TeamId > 0) sorted by `KillBarModel.before`: kills ↓, deaths ↑, assists ↓, name, id; per entry `Alive`, `HP`, `MaxHP` (200), `Kills`, `AvatarUserId` / `UserId` | `#n` = place on the own team |
| unused | `Match.ScoreLimit` (MatchStateChanged `Data.ScoreLimit`, else `RotationConfig.Modes[mode].ScoreLimit`), `Match.ScoresHidden`, `InCombat` (a record attribute, 4 s after damage, not in the Store) | free for a tug bar / limit |

- **Cards per team:** `CardsPerTeam = 6` (HN 78). `rosterSlots`: 6+ players → ranks 1-5 + the team's last place in the
  outer card ("#10" in a 10v10); a viewer ranked 6..N-1 takes card 5 with their rank; fewer than 6 → everyone in order.
- **Rotation (RC 73-90):** TidewaterPlaza and TestingMap both host `TeamDeathmatch` (600 s, ScoreLimit 100, OvertimeMax
  60) and `CaptureTheFlag` (600 s, ScoreLimit 10, OvertimeMax 60). `MinTeamSize = 5` (TestingMap 10), `MaxPlayers = 20`.
- **In code, not in rotation** (ModeCatalog 30-129): TurfWar (`Server.Modes.TurfWarMode`: 180 s, scores hidden until
  judging, coverage frozen at time's up → `JudgeModel` fractions), FreeForAll, GunGame, Duel, Dummy.
- **Turf %:** none on screen. `PaintController:GetCoverage()` (M13 PaintController 378) = `TurfGrid.GetCoverage` (counts kept
  incrementally; `GetOwnerCells(owner)` is O(1)); `PaintController:GetVersion()` bumps on every change.

**Motion and look today**
- Entrance (HM 62-87; InkSplat presets at 1/4 speed): `Timer` 0 s (Splat), `ScoreL` / `ScoreR` 0.16 s, `Goal` (Leading!)
  0.34 s (Stamp), cards `Card1-10` from 0.4 s, 0.05 s apart, middle outward (Dot). Card index → key: 1 → Card5 / Card6 …
  5 and 6 → Card1 / Card10 (HN 802). A respawn (RELAND) does not replay the top.
- Clock (HN 1244-1260): white; yellow ≤ 60 s; #ff4b4b ≤ 10 s; white in overtime; the label kicks x1.22 over 0.28 s at
  60, 30 and every second 10…1. Pose `Timer` on the clock, `ScoreL` on `Top.Score` (HN 1233-1234).
- Cards (HN 1304-1395): kill → punch x1.12 / 0.3 s; splat → ink 90 % toward #767484 over 0.25 s, X stamps 1.8 → 0.95 → 1
  in 0.22 s, droop 7° (ally −, enemy +); respawn → colour back in 0.3 s with a punch. HP: teammates live; enemies full
  except 4 s after losing HP (`EnemyHpWindow`), 0 when splatted; pale trail holds 0.35 s, then 1.3 bar/s; fill gradient
  from `HealthStops` (red → lime). The viewer's Rank / Kills are yellow.
- Points (HN 1473-1545): on a score increase only: squash x1.14 / 0.32 s, Drop1-4 thrown from the centre (outBack 1.4,
  0.34 s, 0.035 s apart), 8 cloned droplets spray 0.55 s, number x1.38 / 0.36 s with a ±4° wobble.
- Leading! (HN 1548-1581): side = higher score (tie → hidden); on a change it stamps from x1.5, Bg / Label rotation
  mirrored, Bg gradient in the leader's ink; re-placed every frame past the leader's outermost visible card (12 px overlap).
- Map open: HN hides both Points (2188-2192); GS `SetMapOpen` hides the whole `Top` (3207-3217). The quest banner covers
  `Top`, `AllyPoints`, `EnemyPoints`, `Leading` (QuestCompletedScreen `CoverParts`, set by `…/lead/code/swap.lua`).

**Switches / rollback:** `gameplay_hud_new/build/lead/code/rollback.lua` (the GameplayNew HUD back; no code change). No
per-part switch. `Redesign = false` stops the HudMotion poses and crosshair feedback (MH 366, 386).

**Hook points and blockers**
- Cleanest: a new Layout branch in MH 858-880 with a binder of the same slot API (`new / Step(frame, info) / Reset /
  Inspect / Destroy / OnReward / Refused`); keep the ScreenGui name `GameplayHUDScreen` (UiScreens, ScreenPolicy, specs).
- `Tests.Hud.GameplayHUDNew.spec` pins `AllyPoints.Score`, `EnemyPoints.Score`, `Top.Score.Clock.Time`,
  `Top.Ally.Ally6.Splat.Well.Avatar`, `Top.Enemy.Enemy6.HP.Trail`, `Leading.Bg` (`…/lead/code/specs/GameplayHUDNew.spec.lua`
  170-177), 12 cards, the Leading! spot and "every anchor 0.5, 0.5" (161-262).
- 10 + 10 cards: grow `CardsPerTeam`, `rosterSlots` and the HudMotion card keys; `placeLead` assumes 147-px cards.
- `ServerStorage.DevTools.HudV1Template` redirects V1 specs only for Layout "GameplayNew" / "GameplayHUDNew" (a new value
  needs a branch); `CoverParts` must name the new parts; GS hides `Top` by name on map open.

## 2. Minimap (the MAP card, bottom left)

**Where**
- Card `Screen.Minimap` (≈ 250×332: the Figma MAP card's height at the old card's aspect, `…/lead/code/template_v3.lua`
  203-213; bottom edge on the HP bar's top, y ≈ 973): `MapScreen.MapClip` (the rounded clip, a CanvasGroup per GS 3299),
  `Pill.Label` ("MAP"), `Keycap.Key`; attributes `TouchPosition` / `TouchSize` (moves top-left on touch).
- Content: MapController builds `MinimapView` at start and calls `UIController:MountMinimap(root)` (MC 1697-1699) →
  `MatchHud.MountMinimap` (MH 2736) → `GameplayScreen:MountMinimap` (GS 3289): `InkMinimap` goes into `MapClip` (else
  `MapScreen`, else the card) at full size with attribute `Fill = true`.
- Key cap: `GameplayScreen.mapKeyText` (GS 601) = `KeyHints.text("Map")`: "M", the pad's View glyph, "" on touch (then
  "MAP" centres; GS 3758-3771). HudKeycaps sinks `Minimap.Keycap` while M is held.

**What it draws** (MV 1-11, 184-260; MC 1456-1488)
- `Turf`: TurfRaster view "MinimapTurf" = live paint from the client replica grid, owner colours from
  `ReplicatedStorage.PaintOwners`, over the geometry tops (height tint, rim outline, paper base, translucent "sea").
  Refreshes when `PaintController:GetVersion()` changes, at most every 0.15 s, spread over 3 frames; 1 px per stud;
  fresh ink flashes white 0.45 s (PlayerConfig 420-423). **This place runs "Runs" mode** (EditableImage not accessible):
  pooled Frames, one per horizontal colour run on a 2-3 stud grid, at most 3000 per view (TR 18-22, 51-53).
- `Pad1-4` spawn-pad discs (team colour, 40 % see-through); `Mark1-6` Super Jump landing rings (pulse sin 10 rad/s);
  `Dot1-12` (teammates 9 px, white stroke; enemies 8 px, dark stroke, hidden while swimming; the splatted and the viewer
  are not dots; no flags or objectives); `You` arrow turned to the character's flat facing (root part, not the camera; MC 1385).
- **Orientation fixed per team:** `MapProjection.chooseDown` puts the viewer's own base at the bottom (MC 439-440); `Fill`
  stretches the whole map over the card (MV 190-194).
- **Rate:** a full step at 20 Hz while the card is on screen (`MINIMAP_STEP_INTERVAL`, MC 135; `minimapOnScreen` MC 689
  checks every ancestor's `Visible` and the ScreenGui's `Enabled`), 6 Hz otherwise.

**Opening the big map**
- InputConfig Map is a TapLatch (MC 34-43): a tap of M / View opens and latches it, a hold ≥ 0.3 s peeks (closed on
  release), another tap closes; also StageMapScreen's `Close` (X), damage taken while alive, the local Super Jump launch,
  the Roblox menu. Touch: a tap on the card (MobileController finds `PlayerGui.GameplayHUDScreen.Screen.Minimap` by name and
  polls its rect every 0.2 s: M13 MobileController 80-89). No click handler on PC (none found).
- MH `wanted[StageMapScreen] = allowed and mapHeld` (MH 2033; `mapHeld` = `Input:IsDown("Map")`, 2082). The open factor
  eases in 0.42 s / out 0.34 s while the camera cranes up (MapCamera). While open, GS hides ModeLabel, Top, Crosshair,
  InkTank, Killstreak and **Minimap**; HN hides Player, GunSlots, Abilities, CoinFeed, Version, KillFeed and Points.

**Motion today:** GS `stepAimMinimap` (4724-4764, Redesign only): pose "Map" (Panel from 0.15 at 0.96 s) on the card,
"MapPill" (Stamp from 1.4 at 1.26 s) on the pill + key cap, one shine across the card 0.5 s into its landing; on touch the
card holds still. HudKeycaps sinks the cap while M is held. No reaction on the card itself (the old plan's "M = jelly
squash" is not in the code).

**Switches / hook points / blockers**
- No minimap switch; MapController's rollbacks are camera-only (`LookStyle`, `LookTuning`) and `MapLatch = false` (InputConfig).
- Keep a part named `Minimap` at the Screen root (MobileController, HudKeycaps, GS map-open hiding, `Tests.Hud.HudPolish`
  via the parked V1); `MountMinimap` looks for `MapScreen.MapClip`.
- A round, player-centred, heading-up map needs MinimapView work (pan / zoom around `SelfWorld`, a rotation from the camera
  yaw). `ClipsDescendants` does not clip rotated content, so the clip stays a CanvasGroup redrawing up to 3000 run Frames:
  measure the cost (Roblox rule, not tested here).
- MapController stops drawing while the card is hidden, so an entrance that hides the card pauses the raster.

## 3. Ink gauge (CrosshairRig, beside the crosshair)

**Where:** `Screen.Crosshair` (200×200 design px at the centre) builds `CrosshairRig.new(Crosshair)` unless its attribute
`CrosshairStyle = "Classic"` (GS 1128-1139). GS `_stepCrosshair` (3017-3201) works out the share and calls
`rig:SetGauge(share, low, inkColor)` (3157); `_stepTank` (2850) calls `rig:SetGaugeAlpha(show)`; `rig:Render(now, fading)`
every frame (5204-5206). Rig: `SetGauge` CR 869, `SetGaugeAlpha` 875, `drawGauge` 1163-1209, `spawnBubble` 1214; geometry
CC 109-126. The old `Reticle` / vertical `InkTank` stay hidden but computed (the fallback if the rig errors: `rigCall` GS 2822).

**Where ink comes from and what costs it**

| | Value | Source |
|---|---|---|
| Share drawn | **guns: `Ammo / MagSize`**; a slot without a magazine (grenade slot): `Ink / MaxInk`, smoothed by `PredictedInk` (WeaponController) over the 0.1 s attribute | GS 3076-3122; NetworkConfig 19 |
| Reload | rises from its start to `TankReadyLine` 0.82 by `ReloadEndsAt`, then tops off | GS 3093-3117 |
| Top-up | 0.5 s after the last shot the gun gains a round every ReloadTime / Size s, each paid `InkPerRound` from the tank; a shot stops it | `Shared.Weapons.Arsenal.TopUp` (`crosshair_redesign/build/CHANGES.md`, "Recharge, take 2") |
| Magazines | AK 30 / 1.6 s / 1 ink; Pistol 12 / 1.1 / 1.5; Sniper 5 / 2.4 / 6; Shotgun 6 / 2.2 / 5; Burst 24 / 1.8 / 1.25; RPG 1 / 2.0 / 25 | WeaponConfig 210-583 (`admin_dashboard/build/agents/weapons/pull`, 10-14) |
| Tank (Max 100) | kid 9/s after 0.9 s without ink use; swimming / wall swimming 42/s; exposed squid 4.5/s; 0 in dodge, Super Jump, SpecialLocked, splatted | PlayerConfig 29-37; CombatantStore `_refillRate` 590-611 |
| Costs | rounds reloaded or topped up; Ink Grenade 50 (+ 10 s `GrenadeLockedUntil`); specials no ink (charge + 10 s `SpecialLockedUntil`) | SubWeaponConfig 25, 71; SpecialConfig.Lock 32-35 (`gameplay_hud_new/build/server/after`) |

**Look and motion today**
- Drop icon (white, 30.7 px) at (+63.7, +63) and a 42×8 pill at (+63.7, +93.3) design px from the crosshair centre. Track
  translucent white (0.66), fill from the left in the team ink (`store:InkColor`), the drop's filled share solid ink, a
  faint soft edge.
- The fill eases toward the share at 12/s (GS 3142). Low (magazine ≤ 25 %, at least 1 round; or tank ≤ 25 %): the fill pulses
  toward red at 9 rad/s (CR 1170-1203).
- Shows on use: in over 0.18 s on a shot or reload, stays while not full, out over 0.45 s 2 s later (`TankIdle`, GS 2850-2875).
- Bubbles (CC 166-192): while the share rises ≥ 0.02/s (held 0.2 s): ~15/s from a pool of 18, team ink, 1.6-3.4 px, rising
  10-22 px off the fill (a quarter out of the drop), wobble, 0.5-0.8 s life, 0.12 s white ring pop; none when full, gauge
  shown < 0.3, 0.35 s after a gun switch, on a shot, with reduced motion or during a fade.
- Squid: the whole rig, gauge included, tilts 20° toward movement in 0.05 s and settles back with tau 0.075 s (CC 73-75).
  Hit tints (white / #ffd23f / #ff3b3b) colour the crosshair, never the gauge.
- Not enough ink: InkWarning beside the gauge (M13 `Screens.InkWarning`): "NO INK" red (a refused reload or trigger, an empty
  tank; error sound from MH `_noteRefused` 1110) and "RELOAD" + key cap (empty magazine, ink left). LOW INK text removed
  2026-10-12 (InkWarningModel 51-54), RELOADING text too. The GameplayHUDNew HUD shows no grenade-affordability cue.

**Switches:** `CrosshairStyle = "Classic"` on `Screen.Crosshair`; `CrosshairConfig.Switches.SoftEdge / Bubbles / HitTint`
or attributes of those names = false on the CrosshairRig module or `Screen.Crosshair`; `UseSettings = false`.

**Hook points / blockers**
- Replace inside `drawGauge` (or a new rig behind `CrosshairStyle`) keeping `SetGauge(fraction, low, color)` /
  `SetGaugeAlpha(show)`: GameplayScreen needs no change. The rig places and rotates parts itself (the root never rotates).
- Decide what the arc shows: the magazine (today) or the tank (Splatoon-style: `entry.Ink / MaxInk` + PredictedInk).
- Specs: `Tests.Hud.CrosshairRig.spec` (32 cases incl. gauge and bubbles), `Hud.HudPolish` (gauge rect), `Hud.HudOverlays`
  (warning texts), `Hud.CrosshairSettings`. InkWarning copies `Crosshair.Points.Label` (needs it).

## 4. Kill feed (top right)

**Where**
- `Screen.KillFeed` (from ≈ (1508, 176), under the pink roster): `Kill1` (row template, `FeedStyle = "Polishing2"`) and
  `Kill2` (only gives the step: 48-px rows, 8 px apart). GS clones `MaxItems + 1` = 6 rows `Line1-6` at bind (GS
  1082-1097, `buildFeedRow` 781-867). Row: `Killer`, `Victim` (Text + Shadow labels), `Weapon` (placeholder; WeaponIcon adds
  a `WeaponView` ViewportFrame + `WeaponShadow`; a `Pictogram` holder), `Outline` (UIStroke), the row's UIGradient,
  UIShadow, `Shine` art.
- Flow: MH `_onEvent` "CombatantEliminated" (1795-1798) → GS `OnElimination` 2544 → `FeedModel.describe` (M13 FeedModel
  140-179) → `_feed:Push` → `_layoutFeed` 2719 → `drawRow` 2632 (FeedLook, names, icon) → `_stepFeed` 2785 (springs) →
  `_stepFeedLooks` 5156 (pops); shines `stepFeedShines` 2271 (built in `_rdBind` 2417-2430).

**Payload and row data**
- `EliminationEvent` (M13 Types.Combat 142-158): `VictimId`, `KillerId?` (nil = self / uncredited), `AssistIds`,
  `SourceKind` (Weapon / Bomb / Special / Environment / EnemyInk / System), `WeaponId?`, `SubWeaponId?`, `SpecialId?`,
  `Position`, `ServerTime`, `Headshot?`, `KillerName?`, `VictimName?`.
- Row line: KillerName (or "The sea" / "Enemy ink" / "Splatted"), KillerTeam / VictimTeam (Store `TeamOf`), HasKiller,
  ModelId (a WeaponModels name) or Pictogram (specials, bombs without a model, skull, droplet), `Mine` (viewer killed,
  died or assisted). System removals give no row; assists only set `Mine`.
- Colours: names `lighten(TeamColor, 0.25)`, causes grey #c4c4ce. FeedLook (FL 115-129): `Died` (viewer splatted, self
  too) red #ff5d67 → #d41f35, white names; `Mine` (viewer's splat) gold #ffe36b → #ffb31a, dark #1d1230 names and gun,
  gold glow; else `Normal` dark pill, white 50 % edge.

**Motion and look today**
- 380×48 pills; killer · gun sketch · victim centred as one group, names shrunk to their text (`feedGroup` 2577,
  `fitRow` 2596).
- On this layout **5 rows, 8 s each** (GS 459-461, 904-906); a 6th pushes the oldest out; newest on top.
- Enter from 1.1 feed widths right on a critically damped spring (rate 14/s, ≈ 0.45 s, no overshoot); older rows glide
  down one slot (56 px) keeping their speed; exit toward 1.6 widths, hidden past 1.1 (GS 160-167, 2703-2814). No slide
  with reduced motion. No fades (rows slide out).
- Gold / red rows pop x1.08 0.2 s after arrival (up 0.06 s, down 0.16 s, real time; FL 98-102, 140-153).
- One white shine across a new row's `Shine` art 0.12 s after it arrives (0.55 s; GS 1845-1846).
- The KillFeed frame takes HudMotion's "Feed" pose at the intro (GS 2272), the same key HN uses for the coin feed.
- Hidden while the map is open (HN 2183-2186 writes `KillFeed.Visible`).

**Switches:** `Screen.KillFeed` attribute `FeedColors = false` = the 2026-10-08 look (yellow outline on your rows);
`gameplay_hud_new/build/feedborder/rollback.lua` restores the pre-2026-10-16 GameplayScreen.

**Non-kill rows: none today.** Event sources for rows like "OKKO TIDAL SURGE READY":
- every combatant's `SpecialReady` / `SpecialCharge` record attributes (SpecialService 286-302, seen by every client) →
  `Store` `Combatant.SpecialReady` edges for teammates and enemies; today only the viewer's own edge shows, as HudCallouts'
  SpecialPrompt pill "Special Ability! Press X" (HC 19-21, 1941; MH 2584-2598; holds 3.2 s);
- CTF `Notify` Kind "Banner" `{ Id = FlagTaken / FlagDropped / FlagReturned / FlagCaptured, Text, ObjectiveId, TeamId,
  CombatantId, FlagTeamId }` (CaptureTheFlagMode 175-189) → today HudCallouts `TeamCallout` "<Ink> Took Your Flag!" (MH
  1907-1917; HN `flagLine` 346);
- KillFeats for the viewer (Double / Triple / Quad / Multi Splat, Shutdown, Revenge, Splat Streak xN, First Splat) → the
  KillBanner; `Notify` "Callout" GO! / 1 MINUTE LEFT! / OVERTIME! → the pill.

**Hook points / blockers**
- MH only calls `screens.Gameplay:OnElimination` (1797). A feed drawn by a new binder needs a MatchHud hook like
  `OnReward`'s (MH 1821-1831), and GameplayScreen's feed must stand down (without `KillFeed.Kill1` it builds no rows;
  FeedModel still runs).
- Gun icons are ViewportFrames (one model clone per row, two with the sketch's shadow); tint goes through
  `WeaponIcon.SetTint`; ViewportFrames don't follow UI Rotation (Roblox limit, not tested here).
- Specs: `Tests.Hud.HudScreens` (pills, gold / red, 5 rows × 8 s) and `Hud.HudPolish` run on the parked V1 template via
  HudV1Template; `Hud.FeedModel.spec`, `Hud.Integration.KillFeedLive` are model-level; `Hud.GameplayHUDNew.spec` pins
  `KillFeed` and "feed under the pink roster" (201-218).

## Unverified (Studio closed; where I looked instead)
- The live template's tree, attributes and rects (read from `template_v3.lua`, the import plan and the specs only).
- Any push after the mirror dates: GS 10-16, MH 10-17, HN 10-18, RotationConfig 10-18, M13 modules 10-13.
- That rotation is still TDM + CTF (RC 10-18 and `tester_build/PLAN.md` D3); the Figma "Turf Gameplay HUD" (1053:513) is
  dated 2026-10-19, so a turf mode may be planned.
- TurfRaster's live mode (Runs vs EditableImage: TR's header says "e.g. this place") and whether the fresh-ink flash shows
  in Runs mode.
- `InkRefillLocked` ("after subs/specials", Types.CharacterState 233): no live caller found in M13.
- The Roblox engine limits named above (rotated `ClipsDescendants`, ViewportFrame rotation): platform behaviour, not tested here.
