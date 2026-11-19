# 4. Crosshair + hit feedback (code map, 2026-10-20)

Read-only map of today's code. Paths are relative to `reference/`. "Design px" = the HUD's 1920 x 1080 design space;
the crosshair box is 200 x 200 of it and scales with the screen width (×0.75 on a 1440 x 900 window).

## 0. Which copy is LIVE (and why)

| Script (place path) | Copy used | Bytes / date | Why |
|---|---|---|---|
| `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig` | `gameplay_hud_trythis/build/arc/code/CrosshairRig.lua` | 80150 B, 10-19 18:49 | arc CHANGES: final push 80150 / 2054044846 "verified in Studio at the end". The 57443 B copies (`arc/before`, `arc/pull`, `feed/before`, `feed/pull`, `gameplay_hud_new/build/crosshair/after`) are all md5 `5ea59017…`, the 10-16 version pulled at 18:09-18:10, before the arc push. No later push touched the rig: lead, weapons and fixes2 (10-20) list only Trythis / Cards / StripFeed / GameplayHUDNew. |
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | `gameplay_hud_trythis/build/arc/code/CrosshairConfig.lua` | 15610 B, 10-19 18:36 | final push 15610 / 3619421187 (arc CHANGES). `arc/before` (10938 B) = the 10-16 version. |
| `…MatchHud.Screens.GameplayScreen` | `gameplay_hud_trythis/build/feed/code/GameplayScreen.lua` | 228640 B, 10-19 18:44 | feed and lead CHANGES: pushed 228640 / 2929813250 |
| `…UIController.MatchHud` | `gameplay_hud_trythis/build/feed/code/MatchHud.lua` | 130801 B, 10-19 18:53 | pushed 130801 / 2282628231 (lead CHANGES table) |
| `…MatchHud.Screens.CrosshairPreview` | `gameplay_hud_trythis/build/arc/before/CrosshairPreview.readonly.lua` | 9413 B, 10-19 | same size as the 10-15 `settings_inkshot/build/crosshair/after/CrosshairPreview.lua` |
| `…MatchHud.Screens.CombatTextScreen` / `DamageArcs` | `gameplay_hud_new/build/callouts/after/` | 60606 / 25507 B, 10-16 | newest after-copies |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/…SettingsConfig.lua` | 4321 B, 10-18 | newest |
| `…CameraController` | `lobby_camera/code/new/…CameraController.lua` | 10-18 (pushed) | newest |
| WeaponConfig, Spread, WeaponClient, Types.Combat/Net, FXController(+FeedbackMap, ScreenFx), AudioCues, DamageModel, TeamOutline, EnemyBars | `weapons_redesign/code/mirror/` | 10-13 | newest full mirror; WeaponClient: `settings_inkshot/build/zoom/after` (10-15) |
| AudioConfig | `settings_inkshot/build/audio/after/…AudioConfig.lua` | 10-15 | newest |
| ScreenPolicy | `lobby_hud_new/build/code/ScreenPolicy.lua` | 10711 B, 10-19 21:22 | newest |

**What is live on screen (10-19 swap, `gameplay_hud_trythis/build/lead/CHANGES.md`):** `StarterGui.UI.GameplayHUDScreen` =
the Trythis template (ScreenGui `Layout = "GameplayHUDNew"`, `Design = "Trythis"`, `Version` later `TrythisCardsV1`),
`Screen.Crosshair` attribute **`GaugeStyle = "Arc"`** (set by `lead/template_trythis.lua` 467-470). So **the ink ARC is
live; the RIVALS drop + pill gauge is the fallback** (attribute absent, or module attribute `GaugeStyle = "Pill"` on
CrosshairRig). `CrosshairStyle = "Classic"` on `Screen.Crosshair` still brings back the 10-07 Reticle image + vertical
InkTank (no rig at all).

---

## 1. `StarterPlayer…UIController.MatchHud.Screens.CrosshairRig`
(src: `gameplay_hud_trythis/build/arc/code/CrosshairRig.lua`, 10-19, 2054 lines)

Runtime crosshair inside `GameplayHUDScreen.Screen.Crosshair`: a non-archived `Frame "CrosshairRig"` (200 x 200,
AnchorPoint 0.5, Position (0.5, 0.5), UIScale `RigScale`), all parts built in code. Pure state = `CrosshairRig.Sim`.

### Key functions (line numbers in this copy)

| Line | Function | What |
|---|---|---|
| 78-80 | `DESIGN = 200`, `STYLE_ORDER` | six style names |
| 82-96 | `StepInput` type | WeaponId, Style (forced), Spread, Charge, Zoom, Hostile, Squid, Swim, Lateral, YawRate, Reloading, Ammo, Reduced |
| 148-192 | arc length table, `arcAt(share)` | polyline of the Figma arc (2 cubics × 64 steps), point + outward normal |
| 234 | `Sim.new` | state (Gap, Kick, Tilt, Side, Pop, Charge, Zoom, Hostile, HitAt/Kind, TintKind, Reloading, Loaded…) |
| 271 | `styleFor(weaponId)` | `CrosshairConfig.Weapons[id]` → `ByReticle[WeaponConfig.Weapons[id].Reticle]` → `Default` |
| 289 | `minSpread(weaponId)` | `Spread.Ground × FirstShotScale` (no bloom at rest) |
| 299-387 | `Sim.step` | bloom, kick decay, squid tilt, charge, zoom, hostile, reload / armed |
| 390 | `Sim.shot` | class kick (Brackets: set; others: add) |
| 401 / 415 | `Sim.hit` / `Sim.tint` | tick kind + whole-rig hit colour with priority |
| 432 | `Sim.arms` | Gap + Pop + kick px |
| 443-594 | settings: `SETTING_KEYS`, `lookFrom`, `settingsOn`, `switchOn`, `gaugeStyle`, `edgeTransparency`, `liveSettings`, `readSettings` | |
| 639 / 677 | `put` / `putFine` | write a part (offset px) / an arc picture (Scale, sub-pixel) |
| 979 / 1039 | `buildArc` / `applyGaugeStyle` | arc parts made at bind when `GaugeStyle = "Arc"` |
| 1061 | `CrosshairRig.new(crosshair, options?)` | builds every style's parts up front (counts table 1128-1136), rings, pill gauge, 18 bubbles, arc |
| 1175 | `:Step(now, dt, input)` | → Sim.step |
| 1180 / 1190 / 1197 | `:Shot(now)` / `:Hit(now, kind)` / `:Refused(now)` | |
| 1205 / 1211 | `:SetGauge(fraction, low, color?)` / `:SetGaugeAlpha(show)` | |
| 1215 | `:SetPose(scale, shown, kick, red)` | HUD entrance pose + feedback kick + splat red |
| 1224 / 1229 / 1254 | `:ApplySettings` / `:BindSettings` / `:SetBoxSize` | |
| 1287 / 1308 / 1370 | `stroke` / `ring` / `arc` primitives | every part = dark back Frame + white front Frame (UICorner, no UIStroke); rings = 2 Frames with UIStroke |
| 1383-1475 | `drawStyle(self, name, d, spread, kick)` | the six shapes (branch per `Kind`) |
| 1477 | `drawTicks` | hit-marker ticks |
| 1501 / 1509 | `arcPlace` / `drawArc` | the ink arc |
| 1655 | `drawGauge` | arc, else drop + pill |
| 1710 / 1770 | `spawnBubble` / `drawBubbles` | recharge bubbles |
| 1858-1949 | `:Render(now, still)` | scale, colour, hit tint, switch anim, draw, hide unused parts |
| 1951 | `:SetVisible(visible)` | **exists but nothing calls it** (grep of GameplayScreen / MatchHud) |
| 1956 / 1984 / 2040 | `:Reset` / `:Inspect` / `:Destroy` | |

### Per-class shapes (CrosshairConfig.Styles, config lines 34-49; drawn by `drawStyle` 1383)

Distances in design px from the centre; widths are full widths. Frame offsets are whole px, so 2.7 draws as 2
(`settings_inkshot/build/crosshair/CHANGES.md`).

| Class (Kind) | Guns mapped | Geometry | Kick per shot | Bloom (PerDeg / Max) |
|---|---|---|---|---|
| **Rifle** (Cross) | InkAK, InkBurstRifle; Default for unknown ids (so **InkGrenade slot = Rifle**, inferred: InkGrenade is in SubWeaponConfig, not WeaponConfig.Weapons) | 4 radial dashes Len 8 × Width 2.7 at 0/90/180/270°, centre at Rest 25; dot 2.7 | +5 px (adds, decays KickClose 14/s) | 4 px/° / 62 |
| **Pistol** (Cross) | InkPistol | dashes 6 × 2.7, Rest 17, dot 2.7 | +13 px | 4 / 44 |
| **SMG** (Arcs) | none today (ByReticle Splatling, Dualies) | four 48° arcs (4 strokes each) centred on 45/135/225/315°, radius 17, width 2.7; dot 2.7; per-shot radius jitter ±1.4 px for 0.12 s | +3 px | 3.4 / 48 |
| **Sniper** (Brackets) | InkSniper (Charger) | "( · )": two bracket arcs Height 37, Sag 4 (circle R ≈ 44.8, ±24.4°), width 3.8 (2.8 with SoftEdge off), at ±Rest 97, ±Zoomed 70 (lerp by Zoom), closing to ±Charged 24 with easeOut(charge); charge ring r 11 of 16 ticks (RingWidth 2.4) filling clockwise from the top; dot 3.4; full charge: gold flash 0.22 s, ring ×1.35 | sets +62 px, decays SniperKickClose 9/s | 0 / 0 (Charger has no GetSpread) |
| **Explosive** (Blast) | InkRPG | ring r 19 w 2.6 + 4 inward notches 6 px at the diagonals + dot 2.7; dashed splash ring r 34 (8 dashes × 18°, w 2, alpha 0.55) only while loaded, re-arms in 0.3 s (radius 0.6 → 1 backOut, 45° spin); unloaded ring alpha 0.45 | ring ×(1 + 0.6) | 3 / 30 (r += spread × 0.5) |
| **Shotgun** (Ring) | InkShotgun (Reticle "Blaster" but mapped by id) | ring r 30 w 2.3 + 4 outer ticks 7 px at 0/90/180/270°, gap 3; dot 2.7 | ring ×1.24 | 3 / 40 |
| melee (F) | — | no crosshair change (no melee code in the rig) | | |

`ByReticle` (config 60-68): Shooter→Rifle, Charger→Sniper, Blaster→Explosive, Splatling→SMG, Dualies→SMG, Roller→Rifle,
Slosher→Rifle. `Weapons` (52-59) wins over it.

### How spread / bloom feeds the crosshair

- Input = `ReticleState.Spread` (degrees) from `WeaponClient:GetReticleState` (src `settings_inkshot/build/zoom/after/…WeaponClient.lua` 346).
  Shooter's `getSpread` (`…Archetypes.Shooter.lua` 151) = `Spread.ConeDegrees(params, IsGrounded(), bloom) × GetZoomSpreadScale(now)`:
  **airborne (Air cone) and firing bloom only — walking/running adds nothing; ADS multiplies by `Zoom.SpreadScale`.**
  Bloom (`Shared.Weapons.Spread`): `+BloomPerShot` per shot, recovers over `BloomRecoveryTime` once shots stop.
- Rig (`Sim.step` 321-323): `over = max(0, Spread − minSpread)`; target = `min(Max, over × PerDeg)`; approach at
  `BloomOpen` 30/s up, `BloomClose` 14/s down. Parts sit at Rest + Gap + Pop + Kick (`Sim.arms` 432).
- Real ranges (WeaponConfig 10-13): AK cone 5.5° ground / 11° air, FSS 0.45 → min 2.475° → full ground bloom +12.1 px,
  full air +34 px; Burst 3.2 / 8, FSS 0.5 → +6.4 / +25.6 px; Pistol 2 / 6, FSS 0.5 → +4 / +20 px; Shotgun 1 / 3, no
  bloom → +6 px airborne; RPG 0.6 / 2.5 → +2.9 px (×0.5) airborne. **ADS:** AK SpreadScale 0.4 → full bloom 2.2° <
  2.475° → 0 px (the crosshair cannot shrink below rest; minSpread ignores zoom).
- Charge: `ReticleState.Charge` (sniper, ChargeTime 0.55 s). Zoom: `ReticleState.Zoom` 0..1 (only the sniper's brackets use it).

### Motion (CrosshairConfig.Motion, config 71-110)

| Item | Numbers |
|---|---|
| Squid tilt | whole rig (parts' position + Rotation, gauge/arc included) turns **20°** toward camera-relative sideways move (`Lateral` = `GetMoveVector().X`, dead zone 0.3; right = clockwise), in `TiltIn` 0.05 s ease-out; side switch snaps across the same way; out: exp τ `TiltOutTau` 0.075 s (95 % in ~0.22 s). Centre never moves. Arms pop +27 px on the dive (`SquidPop`), settle to 12 × swim (0.4..1) at 4/s, +10 px on a side switch. Camera turn does NOT pick the side (removed 10-12). |
| Weapon switch | old style collapses ×0.45 in 0.08 s; new swings in over 0.22 s from −30° and +34 px wide (backOut) |
| Hit ticks (`drawTicks` 1477) | 4 diagonal ticks (45° + q·90), centre at r0 + len/2, r0 = 12 + 6·easeOut(p) (+4 kill); hit: len 8, w 2.6, 0.16 s, white; head: gold (255,208,70); kill: red (255,58,70), len 11, w 3.2, 0.36 s; alpha 1 − smooth(p) |
| Hit tint (whole rig, `HitTint` 161-165) | hit white hold 0.1 / fade 0.15 (prio 1); head #ffd23f 0.25 / 0.2 (2); kill #ff3b3b 0.45 / 0.25 (3); weaker never cuts a stronger one |
| Pose / kick / red from GameplayScreen (`SetPose`) | shot ×1.07 / 0.09 s; hit ×1.16 (heavy ×1.22) / 0.16 s; splat ×1.26 / 0.3 s + red (Red→White 0.2) fading 0.42 s (`GameplayScreen` 4004-4009, `reticleKick` 4367) |
| Hostile (enemy under crosshair) | colour → (255,76,86) at 25/s |
| Reloading | arms alpha 0.5 (dot stays 1); end of reload: "ready" pop ×(1 + 0.12·sin) over 0.16 s |
| Reduced motion | tilt 0, no switch swing, no arc shake / pop; **but Reduce Motion is ignored game-wide** (UiFx `HonorReducedMotion = false`, memory `live-reduce-motion.md`), so `Reduced` is false live |

### Look (config `Look` 133-156)
Pure white parts (`Look.White`); soft edge = back layer rgb(10,14,24), 0.7 px wider each side, transparency 0.74 at the
default stroke setting (`Switches.SoftEdge`); SoftEdge off = navy rgb(14,22,32), 1.4 px. Root scale =
`box.AbsoluteSize.X / 200 × poseScale × kick × readyPop` (Render 1873-1880). Transparencies are only written when no
UiScreens fade owns the screen (`still`).

### The two gauges (who is live, sizes, ink source)

| | **Ink ARC (LIVE, Trythis)** `drawArc` 1509 | Drop + pill (fallback) `drawGauge` 1655 |
|---|---|---|
| Switch | `Screen.Crosshair.GaugeStyle = "Arc"` | attribute absent / module `GaugeStyle = "Pill"` |
| Where | right of centre: Figma path top (981.2, 497.2) → (992.97, 536.93) → bottom (981.2, 576.67) in 1920×1080, i.e. (21.2, −42.8) → (33.0, −3.1) → (21.2, 36.7) px from centre; length 84.04 px; picture box x 12..42, y −52..46 | drop 30.7 px tall at (+63.7, +63); bar 42 × 8 at (+63.7, +93.3) |
| Look | track #2A2440 6.72 px over outline #0A0712 11.52 px (baked picture); fill = team ink, 6.72 px, round end; light line ink→white 0.42; fills bottom-up | track white at 0.66; fill from the left in team ink; drop ghost 0.62, filled share solid |
| Assets | track 127902056739413, stroke 135340527120985, shine 91332740625779, highlight 107459641280816, dot 84401350923897 | drop 109531835893317, outline 92395542418214 |
| Motion | ghost holds 0.18 s, drains 1.6/s, ≤ 0.14 over fill; meniscus r 2.6 pulsing (period 0.25 s) + bubbles off the outer side while refilling; full: 14 px shine in 0.3 s + pop ×1.1 (0.3 s); refused: shake ±3.2 px 26 Hz over 0.3 s + empty part flashes red twice (0.125 s), calls within 0.5 s ignored | bubbles up off the bar (25 % out of the drop) |
| Low | fill pulses toward #ff4b4b, up to 60 %, 9 rad/s | toward Look.Red, 9 rad/s |

Both: share/low/colour from `SetGauge`, fade from `SetGaugeAlpha`, turn with the squid tilt. Bubbles (config 171-197):
15/s, pool 18, r 1.6-3.4, rise 10-22 px, life 0.5-0.8 s, pop 0.12 s; none when full (≥ 0.995), gauge < 0.3 shown,
0.35 s after a switch, after a shot, during a fade.

**Where the share comes from** (`GameplayScreen._stepCrosshair` 3143, `SetGauge` 3283): magazine guns =
`entry.Ammo / entry.MagSize` (rounds; reload rises from the start value to `TankReadyLine` 0.82 by `ReloadEndsAt`,
then tops off); a slot without a magazine (grenade) = `entry.Ink / MaxInk` (PredictedInk when available); eased at
12/s (`_inkShown`). Low = `AmmoModel.isLow` (ammo ≤ max(1, floor(Size × LOW_FRACTION))), not while reloading; tank:
`≤ InkWarningModel.LowFraction` 0.25. Colour = `store:InkColor(entry.Id)` (team ink). Fade (`_stepTank` 2976): in
0.18 s on a shot or reload, stays while not full, out 0.45 s `TankIdle` 2 s later. Recharge = server `Arsenal.TopUp`
(0.5 s after the last shot, one round per ReloadTime / Size, paid InkPerRound via `AddInk`; `crosshair_redesign/build/CHANGES.md` "Recharge, take 2").

**Plugs in here:**
- `CrosshairConfig.Styles` + `CrosshairRig.drawStyle` → add an FP class, e.g. `Kind = "Brackets2"` for a RIVALS "( · )"
  tick crosshair, plus its entry in the `counts` table in `CrosshairRig.new` (1128-1136) and `STYLE_ORDER` (80). **medium**:
  a style without a `counts` entry indexes a nil seg → error → `rigCall` drops the rig to the Classic reticle for the match.
- `CrosshairConfig.Weapons` → per-view mapping, e.g. a new `FirstPerson = { InkAK = "…" }` table read by `styleFor`
  when a new `StepInput.View` (or `FirstPerson` 0..1) says FP. **low** (pure, spec-able through `Sim`).
- `Sim.step` 321-323 → add a movement term: `target += min(st.MoveMax, speed × st.PerStud)` from a new
  `StepInput.Speed` (studs/s) so brackets spread while moving (today only Air + firing bloom do). **low**.
- `CrosshairRig.Render` 1865 → hide for FP-only / 3P-only states with the existing unused `:SetVisible(false)` (it
  hides the root; Step keeps running). **low**.
- `drawTicks` 1477 → FP hit markers: ticks already exist at r 12-22 px; for FP maybe a bigger `MOTION.HitTickRadius` /
  `HitTickLen` per view. **low**.
- Sniper ADS in FP: `drawStyle` "Brackets" branch 1412 already reads `s.Zoom`; a scope overlay should be a separate
  layer (see §8), and the rig can be hidden or switched to a dot while `Zoom > 0.5` and FP. **medium** (the arc is
  drawn by the same rig: hiding the root hides the ink arc too; hide only the style parts if the arc must stay).

---

## 2. `ReplicatedStorage.Shared.Config.CrosshairConfig`
(src: `gameplay_hud_trythis/build/arc/code/CrosshairConfig.lua`, 10-19, 260 lines; `Immutable.deepFreeze`)

Sections: `Styles` 34-49, `Weapons` 52-59, `ByReticle` 60-68, `Default = "Rifle"` 69, `Motion` 71-110, `Gauge` 114-131,
`Look` 133-156, `HitTint` 161-165, `Bubbles` 171-197, `Switches` 201-205 (SoftEdge / Bubbles / HitTint = true),
`Arc` 212-254, `Reduced` 257-259. 10-19 vs `arc/before` (10-16): only `Arc` (+ header) added; the styles, motion and
look are the 10-16 values. Numbers are in §1. Measured from the RIVALS clip: design px = phys × 2/3.

**Plugs in here:** new FP styles / per-view weapon map / move-bloom numbers go here (a frozen table: specs read it).
**low**. Keep `Arc` untouched (the user's Figma "Ink Arc" 1059:1993).

---

## 3. `…MatchHud.Screens.GameplayScreen` (the rig's owner)
(src: `gameplay_hud_trythis/build/feed/code/GameplayScreen.lua`, 10-19)

| Line | What |
|---|---|
| 121 | `require(script.Parent.CrosshairRig)` |
| 492-495 | `TANK_FADE_IN 0.18`, `TANK_FADE_OUT 0.45`, `TankReadyLine 0.82`, `TankIdle 2` |
| 627 | `slotWeapon(entry, slot)` (slot 3 → SubWeaponId) |
| 1160-1175 | build: `CrosshairRig.new(Screen.Crosshair)` unless `CrosshairStyle = "Classic"`; hides `Crosshair.Reticle` |
| 2925 | `rigCall(self, method, …)`: pcall; on error warns, destroys the rig, shows the Reticle again |
| 2952 | `:OnRefused(now)` → `rig:Refused` (repeat guard `RefusedRepeat` 0.1 s) |
| 2976 | `_stepTank` → `SetGaugeAlpha(show)` |
| 3143-3197 | `_stepCrosshair`: one `ReticleState` read; `rig:Step` with WeaponId, Spread, Charge, Zoom, Hostile (`TargetHostile`), Squid (gated: not map open, not `_inspecting`, alive, not SuperJumpCharge/Travel), Swim, Lateral, YawRate, Reloading, Ammo, Reduced |
| 3198-3290 | share / reload rise / low / ink colour → `SetGauge` 3283 |
| 3333 | `SetMapOpen(open)`: `Visible = not open` on ModeLabel, Top, **Crosshair**, InkTank, Killstreak, Minimap |
| 3374 | `SetInspecting`: only bumps the "Inspect [V]" cap; the crosshair stays (gun_inspect PLAN: "the crosshair stays") |
| 4676-4692 | `stepAimCrosshair` → `rig:SetPose(pose.Scale, pose.Shown, kick, red)` (only when `self._reticle ~= nil` and the Redesign aim is on) |
| 4902 | `_stepAim` (returns unless `Redesign`) |
| 5162 / 5174 / 5186 | `OnShot` → `Shot`; `OnHit(now, heavy)` → `Hit("head"/"hit")`; `OnSplat` → `Hit("kill")` |
| 5311-5344 | `Step`: … `_stepCrosshair` … `_stepAim` … `rig:Render(now, fading(gui))` last |
| 5348 / 5568 | `Reset` → `rig:Reset`; `Destroy` |

**Positioning:** the crosshair box is the template's `Screen.Crosshair` (200 × 200 at the centre, fit to width); the rig
root is at (0.5, 0.5) of it and **never moves** (no aim-point projection; GameplayScreen has no code that repositions
`Crosshair`). The aim ray is the camera's centre: `CameraController:GetAimRay()` = `renderedCFrame.LookVector` from
`AimSolver.aimStart` (`lobby_camera/code/new/…CameraController.lua` 796-799). Bullet magnetism / aim assist move the
aim point / camera, not the crosshair. ViewGun turns the FP gun toward this centre crosshair.

**Plugs in here:**
- `_stepCrosshair` 3182 → add `Speed` (horizontal studs/s), `FirstPerson` (0..1) and `View` to the Step input,
  read from new `options.Move` fields (§4). **low**.
- `_stepCrosshair` → hide the rig in 3rd-person-only or FP-only states with `rigCall(self, "SetVisible", v)` (unused
  API). **low**; note `SetMapOpen` toggles the whole `Crosshair` box (rig + arc) by `Visible`, so don't fight it.
- `OnHit` 5174 → accept a `predicted` flag for an instant FP tick (§5). **medium** (dedupe vs the server hit).

---

## 4. `StarterPlayer…UIController.MatchHud` (inputs + hit routing)
(src: `gameplay_hud_trythis/build/feed/code/MatchHud.lua`, 10-19)

| Line | What |
|---|---|
| 219 / 223 | `REDESIGN.Attribute = "Redesign"`; `HeavyHit = 60` |
| 377 / 397 | `redesignOn` (GameplayHUDScreen attribute `Redesign == true`); `hudFeedback(method, …)` (5-error cut-off). **OnShot / OnHit / OnSplat only reach the rig when `Redesign = true`** (the Trythis template is a clone of the live HUD that had it, inferred) |
| 845-864 | GameplayScreen options: `PredictedInk`, `Reticle` (= `WeaponController.GetReticleState`, live source only), `Move = MatchHud.moveOption(self)` |
| 1129 / 1160 | `_noteRefused`, `_hookInkRefusals` (EmptyClicked) → `GameplayScreen:OnRefused` (arc shake) |
| 1198 | `_gameplayCall` (no Redesign gate) |
| 1264 | `_hookInspect` → `SetInspecting` |
| 1318 | `heavyHit(zone, damage)` = `Zone == "Head" or damage >= 60` |
| 1347-1406 | `moveOption`: `{ Squid = GetForm()=="Squid" and not IsFlying(), Swim = clamp(speed/30, 0.4, 1) (squid only), Lateral = GetMoveVector().X, YawRate (deg/s, smoothed 12/s) }` |
| 1418 | `_hookFeedback`: `WeaponController.LocalShot` → `OnShot(now)` (every predicted shot) |
| 1870-1886 | `CombatFeedback` → EnemyBars:OnHit, CombatText:OnHit, and `OnHit(now, heavyHit)` unless Blocked or self |
| ~1890-1899 | `CombatantEliminated` with KillerId = me → `OnSplat(now)` |
| 2122 | `MatchHud.wanted`: GameplayHUDScreen + CombatTextScreen shown only while `allowed and not splatted` |
| 2159 | `viewerZoomed` (weapon `IsZoomed`) → CombatText dims (E2); nothing for the crosshair |
| 2638 | `gameplay:SetMapOpen(wanted[StageMapScreen])` |
| 2767-2769 | NO INK / RELOAD raised → `OnRefused` |

No FP input reaches the HUD today: MatchHud never calls `CameraController:GetFirstPersonBlend()` (exists, newest
CameraController 1044: `Follow` mode → `firstPerson.Blend`, else 0).

**Plugs in here:** `moveOption` 1358-1404 → add `Speed` (the velocity is already read, only in squid) and
`FirstPerson = options.Camera:GetFirstPersonBlend()`; `_hookFeedback` 1418 → connect `WeaponController.LocalImpact`
(ImpactInfo with `HitCombatantId`, `Predicted = true`) for an instant FP tick. **low** / **medium**.

---

## 5. Hit feedback: sources and everything drawn

**Server confirm:** remote **`CombatFeedback`** (s2c, `Shared.Networking.Remotes` 108: "Hit marker / kill confirm to
the attacker"), fired by `DamageService.DamageModel._sendFeedback` (mirror 621-650) to the attacker's player:
`{ VictimId, Amount, Killed, Blocked, Position (victim feet), Zone, Damage }` (`Types.Net` 244). The victim gets
`DamageTaken { AttackerId, Amount, SourcePosition, SourceKind }`. Kill = `CombatantEliminated`.
**Predicted (client):** `WeaponController.LocalImpact` (`ImpactInfo { Position, Normal, HitCombatantId?, Predicted }`)
fires the frame a local shot hits; used by FX splats and TeamOutline, **not by the crosshair**. The tester audit
(`tester_build/audit/DIGEST.md` 782) notes ticks/ding/numbers trail the hit by 150-250 ms for this reason.

| Feedback | Trigger | What / numbers | Code |
|---|---|---|---|
| Crosshair ticks + whole-rig tint + pose kick | CombatFeedback (not Blocked) / own splat | §1 (white / gold head-or-≥60 / red kill) | CrosshairRig `Hit`, GameplayScreen 5174-5192 |
| Sounds | CombatFeedback | `HitMarker` = sample "HitTick" 9117373573, UI bus, gain 0.48, max 4, min gap 0.06; `Headshot` (Zone Head) same sample ×1.55 pitch, 0.66; `HitImmune` (Blocked) "Immune" 9119072899, 0.4; kill: `SplatEnemy` = "KillConfirm" 9113263454, 0.45 | `AudioController.AudioCues` 83-99, `AudioConfig` (10-15) 124, 225-226 |
| Damage numbers | CombatFeedback | `CombatTextScreen` (HudText layer 9): one number per enemy beside it in the world (projected, HeadLift 2.6 studs), White / Gold (Zone Head) / Red (kill); hits add up with a pop; NumberHold 1.0 s, fade 0.3; kill hold 0.8, out 0.25; pool 8 | `gameplay_hud_new/build/callouts/after/CombatTextScreen.lua` 201-242, `OnHit` 655 |
| "+5p" points feed | own splat / assist | off while the GameplayHUDNew-layout HUD is bound (`SetPointsFeedEnabled`, 10-16 D12); the HUD's coin feed shows coins | same file header |
| "+Np" by the crosshair | — | removed 10-10 (`MatchScoreUpdated` no longer calls `ShowPoints`; `Crosshair.Points` stays hidden, InkWarning copies its label) | `crosshair_points_off/CHANGES.md` |
| World sparks | CombatFeedback | `HitSpark` (local ink sparks + drops) at Position + `InkHitBody` (volume 0.4 + min(0.45, dmg/260), pitch 0.8 at ≥ 60 else 1.05); Blocked → grey `ImmuneSpark` | `FXController` 1283, `FXConfig` 447-463, `FeedbackMap.bodyHit` |
| Kill flash | own splat | ScreenFx edge flash in local ink (Peak 0.5, Attack 0.04, Decay 0.45, Thickness 0.16 of the screen; own ScreenGui DisplayOrder 3, IgnoreGuiInset true) + FOV `KillPunch` 1.4 | `FXController` 752-771, `ScreenFx` 100-146, `FXConfig` 687-703 |
| Enemy outline flash | LocalImpact or CombatFeedback | brief solid red Highlight fill on the enemy | `CharacterVisualController.TeamOutline` header |
| Enemy HP bar | TargetHostile or CombatFeedback | `EnemyBars:OnHit` shows the bar at once | `EnemyBars` 182 |
| Incoming damage indicator | DamageTaken | `DamageArcs` on `Screen.IncomingShot.Indicator`: ring around the screen centre (RingRadius 67.5 design px on the HUDNew-era template, else 216), turned toward the source from the camera every frame, shooter's team ink (10-16 D21), JellyPop; holds 0.75 + 0.55 × intensity s, settles to 80 % over 0.5 s, lingers to 6 s, fades 0.55 s; follows the live attacker for 2 s; max 6 | `damage_indicator_linger/CHANGES.md`, `DamageArcs.lua` header |
| Hurt | DamageTaken | sound `Hurt` 0.7; ScreenFx HurtPulse; camera shake only at ≥ 40 dmg: clamp((d − 30)/220, 0, 0.4), HitPunch −0.6 | `FeedbackMap.hurtShake`, FXConfig Shake |
| Enemy-ink border | standing in enemy ink | goo rim in the enemy ink + hit goo | `crosshair_ink/CHANGES.md`, GameplayScreen HitInk |

**FXController.FeedbackMap** (mirror, 290 lines) is a pure world-event → feedback mapper (paint impact recipes, body-hit
volume/pitch, hurt shake, footsteps, shot cues by archetype); it has **no crosshair logic**.

**Not installed / history:** `hitpops/` (10-03) "+Np / Crit! / Kill!" pops for the old code-built `UIController.Hud`
widget path: never installed, and that widget layer (`Widgets.Crosshair`, `HitMarkerModel`) is gone from the 10-13 mirror,
so its `hud_edits.lua` anchors can't apply (inferred). `combattext/` (10-02, Group 317): built and reverted the same day;
replaced by the 10-07 CombatTextScreen. `crosshair_ink/` (10-07): the Classic reticle (72 px image 139561836166974) and the
vertical InkTank, now only the `Classic` rollback. `tester_build/sfx/bank/hitmarker.wav` (10-18) is a plan asset, not built.

**Plugs in here (FP hit markers):** `MatchHud._hookFeedback` → `WeaponController.LocalImpact` with a hostile
`HitCombatantId` → `GameplayScreen:OnHit(now, false, true)` → `rig:Hit(now, "hit")` at once; keep the server
`CombatFeedback` for head / kill / sounds / numbers, and skip the server tick if a predicted one fired < ~0.3 s before for
that victim. **medium** (blocked/invulnerable targets would tick falsely; spawn-protected = `Blocked` only server-side).

---

## 6. Crosshair settings (InkShot Settings, live since 10-15)
(src: `lobby_camera/code/mirror/…SettingsConfig.lua` 10-18; `settings_inkshot/build/crosshair/CHANGES.md`;
`settings_inkshot/build/code/new/SettingsInkShot.lua` 10-15)

| Key | Default / range | Effect (every class, shapes kept) |
|---|---|---|
| `CrosshairDot` | 3 / 0-10 | every dot × v/3 (0 hides) |
| `CrosshairWidth` | 3 / 0-10 | every line + ring width × v/3 (also sniper charge ticks, rocket notches/dashes, shotgun ring/ticks) |
| `CrosshairLength` | 8 / 0-30 | Rifle / Pistol bars × v/8, growing outward (gap kept); other classes ignore it |
| `CrosshairR/G/B` | 255 / 0-255 | base colour (hostile red, splat red, sniper gold still mix from it) |
| `CrosshairOutline` | true | back layer on/off (hit ticks too) |
| `CrosshairOutlineT` | 0.2 / 0-1 | back-layer transparency; with SoftEdge 0.2 draws as 0.74 (`edgeTransparency`) |

There is **no style / shape picker and no overall size or opacity setting**; the shape is always per gun. Hit ticks keep
their sizes and colours; the gauge / arc keep their own look. The rig follows `SettingsController` live (GetValue +
Changed). Switch: `UseSettings = false` on the CrosshairRig module or the Crosshair box. The Settings panel's preview =
`CrosshairPreview` (draws the real rig idle at match size: 200 / 269.76 of the Figma Preview box height; Pop ×1.25 /
0.18 s; `SetStyle` over the six names, its own `STYLES` list at line 34). `CameraView` ("Third" / "First") lives in the
same SettingsConfig.

**Plugs in here:** an FP-only crosshair option (e.g. `CrosshairFirstPerson` enum) = a new SettingsConfig field +
`SETTING_KEYS` (rig 443) + `lookFrom` + a row in SettingsInkShot. **medium** (profile schema / DataService validation,
the CrosshairSettings spec pins the 8 fields).

---

## 7. Hiding rules (what hides the crosshair today)

| State | Crosshair | By |
|---|---|---|
| Lobby / not deployed / results / vote | whole GameplayHUDScreen hidden | `MatchHud.wanted` (`allowed`) |
| Splatted (death screen) | whole HUD hidden | `wanted` (`splatted`) |
| Stage map / Super Jump map open (M) | `Screen.Crosshair.Visible = false` (rig + arc) | `GameplayScreen.SetMapOpen` 3333 |
| HUD entrance (intro / reland) | hidden until the "Reticle" pose shows | `SetPose(…, pose.Shown)` → Render 1865 |
| Squid form | **shown**, tilted 20° | rig |
| Gun inspect (V) | **shown** (tilt gated off) | `_inspecting` |
| Super Jump charge / travel | shown, tilt gated off (map open hides it while the map is up) | `_stepCrosshair` 3180 |
| ADS / zoom | **shown**; sniper brackets 97 → 70; no scope overlay exists anywhere (grep "scope" finds only WeaponConfig comments: sniper FOV 52° → 20° vertical) | |
| Reloading | arms at 50 % | rig |
| First person | **shown, identical** (no FP code in the HUD) | — |
| Quest banner | not covered (`CoverParts` = Top / Points / Leading) | QuestCompletedScreen |

ScreenPolicy has no crosshair rule: `GameplayHUDScreen = { Layer = "Hud" (DisplayOrder 8), Transition = "Fade" }`,
`CombatTextScreen` HudText 9, overlays 22, Toast 55 (`lobby_hud_new/build/code/ScreenPolicy.lua` 7-9, 88).

**Plugs in here (3P-only hiding):** a per-state rule in `GameplayScreen._stepCrosshair` → `rig:SetVisible`, not a
ScreenPolicy layer (the whole HUD shares one ScreenGui). **low**.

---

## 8. Sniper scope overlay (FP ADS): where it could live

Nothing exists. Candidates:
- `FXController.ScreenFx` (own ScreenGui `DisplayOrder 3`, `IgnoreGuiInset = true`, under the HUD at 8): a vignette /
  scope ring sized to the viewport, driven by `ReticleState.Zoom`, `Kind == "Charger"` and
  `CameraController:GetFirstPersonBlend()`. The HUD's rig brackets would still draw over it. **medium** (ScreenFx is
  FXController-owned; needs the weapon state there).
- A new runtime layer in the GameplayHUDScreen clone (like DamageArcs). **medium** (UiScreens fades own HUD
  transparencies; a full-screen layer must respect `still`).
- Hide `ViewGun` while scoped (CharacterVisualController.ViewGun). **medium**, not this area.

---

### Unverified
- `Redesign = true` on the live Trythis ScreenGui (cloned from the HUDNew live HUD, which had it per
  `gameplay_hud_trythis/code_map/MAP.md` 75); without it OnShot / OnHit / OnSplat never reach the rig (no ticks / tint / kick).
- GameplayHUDScreen's `IgnoreGuiInset` / `ScreenInsets`: not in any local copy. If the inset is not ignored, the HUD
  centre sits half the top-bar inset below the viewport centre that the aim ray uses (matters most up close in FP).
- `Screen.Crosshair` Position exactly (0.5, 0.5) on the Trythis template: inferred from the docs ("200×200 at the
  centre", `Arc.Centre = (960, 540)`); the template script does not touch it.
- The Trythis template's `Reticle` image still exists (needed for `stepAimCrosshair` to call `SetPose`; inferred from the clone).
- DamageArcs `RingRadius` 67.5 on the Trythis clone (inferred from the HUDNew template).
- The arc has not been seen in an on-screen match (lead CHANGES: Studio stopped drawing; on-screen playtest owed).
  Older owed checks: sniper charge, RPG re-arm, shotgun / pistol in hand, hit / kill ticks live, touch layout.
- WeaponConfig / Spread / WeaponClient numbers are from the 10-13 mirror (+ 10-15 WeaponClient); a later gun or spread
  change would not be in this map.
- `AmmoModel.LOW_FRACTION` value (assumed 0.25 from the docs).
- Whether FP squid form exists (if the camera stays FP in squid, the 20° tilt applies there too).

### Risks (FP + fast-movement rework)
- **Rig error = Classic fallback for the whole match** (`rigCall`): every new style needs its `counts` entry, and new
  inputs must be finite (`finite()` in GameplayScreen). Specs pin "six crosshairs" (`CrosshairRig.spec` 408) and
  `CrosshairPreview` / `STYLE_ORDER` lists: update them together.
- **Move bloom is new**: today walking never opens the crosshair (only air + firing). A fast-movement mode (slides,
  jump pads at 40 studs) will spend lots of time airborne → AK +34 px air bloom already; adding speed bloom can stack
  to `Max` (62) often. Tune per class.
- **Arc overlap:** the live arc occupies x 15.4..38.7, y −48.6..42.4 px right of centre; a RIVALS bracket at ±25-40 px
  or a bloomed Rifle arm (25 + up to 62) crosses it. Keep FP shapes left/right symmetric outside or inside that band.
- **Squid tilt in FP**: rotating the crosshair 20° about the centre is a 3rd-person read; in FP it may feel wrong —
  gate `Squid` with `FirstPerson` in `_stepCrosshair`.
- **Hit-marker latency** (server only, 150-250 ms) is more visible in FP; predicted ticks risk false positives.
- **Redesign gate**: feedback silently stops if a future template drops `Redesign = true`.
- **Fade ownership**: transparencies are written only when `still` is false; a scope overlay inside the HUD must follow it.
- **Keep the Figma looks**: the arc (`CrosshairConfig.Arc`, `GaugeStyle = "Arc"`), the soft-edge white parts (D23),
  team-ink gauge (D24) and hit colours (D22) are user picks; FP work should add per-view variants behind switches,
  not edit those blocks (owner-picks rule).
