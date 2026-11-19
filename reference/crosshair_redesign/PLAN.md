# Crosshair redesign: plan for review (2026-10-12)

**Status:** plan and preview only. Nothing in the WIP place has changed yet. It gets built after the review.

**The request:**
> Create me a detailed plan on how to redesign, animate, and tween the crosshair of the weapons. Make sure to include
> videos of how the plan will look within the game.
> 1. Make it so that the crosshair is able to move with the camera when you're in squid mode (see video reference).
> 2. Make the ink recharging/reloading the same size and same position as the video reference.
> 3. Make different crosshairs for different guns like SMG category, Assault Rifles, snipers, and explosives like RPGs.

**The reference:** `reference_video/reference.mov`, a copy of the Desktop recording. It shows RIVALS (23.2 s, two guns:
a grappler, then the "Distortion").

**Preview:**
- Videos: `media/crosshair_squid.mp4`, `media/crosshair_gauge.mp4`, `media/crosshair_classes.mp4`.
- Stills: `media/stills/`.
- Interactive page: `preview/index.html`, published as an artifact.

---

## 0. What the game has today

`StarterGui.UI.GameplayHUDScreen.Screen.Crosshair` is a 200 × 200 design-px box. Its aspect constraint fits it to the
width, so on a 1440 × 900 Mac it draws at ×0.75.

- **`Reticle`:** one image (`rbxassetid://139561836166974`): four diagonal arcs and a dot with a black outline,
  72 px.
  - The `HudBloom` UIScale grows it with the spread: `1 + clamp(Spread / 12, 0, 0.6)`.
  - HUD-redesign kicks: shot ×1.07 for 0.09 s; hit ×1.16 for 0.16 s (heavy ×1.22); splat red ×1.26 for 0.42 s,
    with the `HudFlash` copy.
- **`InkTank`:** a **vertical** 20.8 × 99.2 bar to the right of the reticle.
  - It shows the magazine (or the ink tank for slots without one).
  - It fades in on a shot and out 2 s after.
  - It pulses red when low, and a reload rises to the `ReadyLine`.
- **Every gun has the same crosshair.**
  - `WeaponConfig` already gives each gun a `Reticle` kind, and `ReticleState` carries `Kind`, `Spread`, `Charge`,
    `Zoom` and `TargetHostile`.
  - `GameplayScreen._stepCrosshair` ignores `Kind`.
- **Squid form:** the camera drops (pivot 7.4 → 5.2 / 4.6 studs, boom 18 → 16.4, plus a swim FOV kick). The crosshair
  doesn't react.

## 1. What the reference video shows (measured)

The video is 2830 × 1684 at 2× scale: a 1440 × 900-pt window, cropped about 50 px on the left and 116 px at the top.
The crosshair centre is the window centre.

- **How it was measured:** all 817 frames, by `analysis/track.py` and `analysis/motion.py`. The results are in
  `analysis/motion.json`.
- **Units:** in the table below, *phys* is the video's pixels. Design px = phys × 2/3, the HUD's 1920 × 1080 space.

| What | Reference (phys px) | Design px |
|---|---|---|
| Grappler cross: dash, dot | 4 × 12, dot 4 | 2.7 × 8, dot 2.7 |
| Arm centre: idle / walking / airborne | 38 / 54 / 102–130 | 25 / 36 / 68–87 |
| Bloom opens (38 → 54) | 2 frames ≈ 0.06 s | — |
| Bloom closes (54 → 38) | ≈ 0.11 s | — |
| Distortion brackets "( )" | 10 × 56 each, ±145 | 6.7 × 37, ±97 |
| Brackets while aiming / moving | ±105 / ±240–250 | ±70 / ±165 |
| Bracket shot kick | 145 → 241 → 189 → 147 in ≈ 0.3 s | — |
| **Slide = "moves with the camera"** (8.24 s, 16.90 s, 18.92 s) | the crosshair **and** the recharge widget turn **20.0° clockwise** about the centre in **one frame** | — |
| Arms during the slide | open +40 (54 → 94), then shrink with the slide (94 → 72 over 0.5 s) | +27 → +15 |
| Coming out of the slide | 20 → 14 → 10 → 4 → 1 → 0° over ≈ 0.2 s (exponential, τ ≈ 0.075 s) | — |
| The centre | never moves | — |
| Recharge icon | 46 × 46 at (+95.5, +94.5) | 30.7 at (+63.7, +63) |
| Recharge bar | 63 × 12, fully round, centre (+95.5, +140), left edge +64 | 42 × 8 at (+63.7, +93.3) |
| Bar look | translucent white track, solid white fill from the left (the right end recedes as it drains) | — |
| Icon look | fills left → right in step with the bar; the rest is translucent | — |

The frames: `frames/overview.jpg`, `frames/tight_*.jpg` (the crosshair every 0.25 s), `frames/spin_7.9-9.1.jpg` (the
slide, frame by frame), and `frames/tilt_*.jpg`.

## 2. The plan

### Item 1: the crosshair moves with the camera in squid mode

**When:** the local player is in squid form: `SquidDry`, `SquidSwimming`, `SquidWallSwimming` or `SquidEnemyInk`.
- Read it from `MovementController`'s predicted state, so there is no ~100 ms wait for the replicated attribute.
- Fall back to the record's `State`.
- Not during Super Jump flight, while splatted, with the map open, or during a gun inspect.

**Which way (user follow-up, 2026-10-12):** the tilt goes toward the way the player moves. Moving right tilts it
right (clockwise); moving left tilts it left (counter-clockwise). It keeps the reference's sharp snap both ways.
- The side comes from the sideways movement relative to the camera: `InputController:GetMoveVector().X` (keys,
  gamepad stick or touch thumbstick), with a 0.3 dead zone.
- Moving straight: the camera's turn decides (more than 45°/s), otherwise it keeps the last side. Right is the
  default, as in the reference. This is **D2**.
- The side is tracked in kid form too, so a dive while strafing left starts tilted left.

| Moment | What the crosshair does | Numbers |
|---|---|---|
| Dive | The whole rig (crosshair + ink gauge) **snaps 20° toward the way you're moving** about the screen centre | 0 → ±20° in 0.05 s, ease-out (the reference does it in one frame; 0.05 s keeps it from looking like a glitch) |
| Dive | The arms **burst open**, then settle to the swim spread | +27 px, then +12 px × swim speed, at 4/s |
| Change direction while swimming | **Snaps across** to the other side, just as sharply; the arms open a little again | +20° ↔ −20° in 0.05 s, +10 px |
| Swimming | Holds at 20° on its side | — |
| Pop out | **Eases back** upright; the arms close with the normal bloom | exponential, τ 0.075 s (95 % in 0.22 s) |
| Always | The centre never moves, so aim stays true. The gauge turns with it, as in the video. | — |
| Reduced motion (UiFx) | **D9:** no tilt, just the spread | — |

The ±5° lean on camera turns from the first draft is gone: the left / right tilt replaces it.

### Item 2: the ink gauge, same size and spot as the video

- **Size and spot** (design px from the crosshair centre):
  - drop icon: 30.7 px, centred at (+63.7, +63);
  - bar: 42 × 8, radius 4, centred at (+63.7, +93.3).
  - On the 1440 × 900 screen the reference was recorded on, the HUD draws this at ×0.75: a 23 pt icon and a
    31.5 × 6 pt bar at (+47.75, +70) pt. **That is the reference's exact size and spot.**
- **Look:**
  - The track is white at 34 %. The fill is white (D3).
  - Both have a 1.4 px navy outline, so they read on white floors.
  - The drop is a 38 % "ghost", with its filled share solid, wiping left to right in step with the bar.
- **Behaviour** (the 10-07 and 10-08 rules, kept):

  | When | What |
  |---|---|
  | Before the gun is used | Hidden |
  | A shot | Fades in over 0.18 s |
  | Each round | Drains from the right |
  | 25 % or less | Bar and drop pulse red |
  | Reload | Fills left to right with the reload's progress (`TankReadyLine`, then tops off) |
  | After a reload | A ×1.12 "ready" pop |
  | 2 s idle | Fades out over 0.45 s |
  | A slot with no magazine | Shows the ink tank |
- **Dropped:** the 10-08 refill bubbles. There is no room for them in an 8 px bar.
- **Found in the preview:** the team-ink fill **disappears when you stand on your own ink**. The first render used
  orange on orange ground. That is why white is recommended, as in the video.

### Item 3: one crosshair per weapon class

The weapon → class map lives in a new `CrosshairConfig.Weapons`. When a gun isn't listed, it falls back on its
`Reticle` kind: Shooter → Rifle, Charger → Sniper, Blaster → Explosive, Splatling → SMG.

| Class | Guns (now) | Shape | Rest size (design px) | Bloom | Per shot | Special |
|---|---|---|---|---|---|---|
| **Assault Rifle** | Ink AK, Ink Burst Rifle | cross: 4 dashes 2.7 × 8 + dot | arm centre 25 (the reference's) | 4 px per degree of spread above the first-shot cone, max +62 | +5 px | The burst rifle kicks once per round (3 per burst) |
| **SMG** | none yet. **D8:** ready for the first SMG (the weapon-ideas "Ink Akimbo") | four 48° arcs + dot | radius 17 | 3.4 px/°, max +48 | +3 px | Arcs shake ±1.4 px for 0.12 s per shot while spraying |
| **Sniper** | Ink Sniper | "( · )": two brackets 37 tall + dot 3.4 | ±97 (the reference's), ±70 zoomed (the reference's aim value) | — | brackets kick out +62, back in ≈ 0.3 s (the reference's) | **Charge:** the brackets close to ±24 and a ring around the dot fills clockwise. At full charge the ring flashes gold. |
| **Explosive** | Ink RPG | ring r 19 + 4 inward notches + dot; dashed splash ring r 34 | — | — | the ring punches ×1.6 | The splash ring shows only while a rocket is loaded, and re-arms with a 45° spin after the reload. Unloaded, the ring dims to 45 %. |
| **Shotgun** | Ink Shotgun | pellet ring r 30 + 4 outer ticks + dot | — | 3 px/° | the ring ×1.24 | — |
| **Pistol** | Ink Pistol | compact cross: dashes 2.7 × 6 + dot | arm centre 17 | 4 px/° | +13 px, snaps back | **D5:** a semi-auto click reads as one hard kick |

### Shared motion (every class)

| Event | Motion | Status |
|---|---|---|
| Bloom | Opens at rate 30/s (≈ 0.06 s to 85 %), closes at 14/s (≈ 0.13 s), matching the reference | new numbers |
| Shot | The class's kick, decaying at the close rate | new |
| Hit | The rig pops ×1.16 (×1.22 for a heavy hit) over 0.16 s, as now | kept |
| Hit marker (D7) | 4 diagonal ticks, 0.16 s: white, gold for a head hit; a splat is red, bigger, 0.36 s | new |
| Enemy under the crosshair | Parts tint to the HUD's hostile red (255, 76, 86) in about 0.04 s | kept |
| Weapon switch | The old crosshair collapses (×0.45, 0.08 s). The new one swings in from −30° and +34 px wide, with a back-out ease, over 0.22 s. | new |
| Reload | Arms at 50 %. When done, a ×1.12 "ready" pop over 0.16 s | new |
| Splatted / HUD presence | The HUD redesign's "Reticle" pose (Dot preset) and dry-out apply to the whole rig | kept |
| Zoom (RMB) | The spread already includes zoom (`ReticleState.Zoom`). The sniper's brackets go to ±70. | new for the sniper |

All parts are white with a 1.4 px navy outline (`#1B2A35`). The HUD's white text uses the same outline. Without it,
the crosshair vanishes on unpainted white floors.

## 3. Build plan (after the review)

**Files:**

| File | Change |
|---|---|
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | **NEW.** The styles, motion constants, gauge geometry and the weapon → class map |
| `UIController.MatchHud.Screens.CrosshairRig` | **NEW.** Builds each class's parts into `Crosshair.Rig`. Its pure curves (bloom, kick, tilt, switch, charge, gauge) are exported for the specs. It has a Step. |
| `MatchHud.Screens.GameplayScreen` | `_stepCrosshair` and the tank step hand their numbers to `CrosshairRig` when the template has a `Rig`. The magazine, reload, low and ready-line logic stays. The `Classic` path is unchanged. |
| `UIController.MatchHud` | Passes the local predicted move state (squid or not, swim speed), the sideways movement relative to the camera (`InputController:GetMoveVector().X`) and the camera's yaw rate into the Gameplay options |
| Template `GameplayHUDScreen.Screen.Crosshair` | New `Rig` (centred Frame, Rotation driven) → `Parts` (built at runtime) + `Gauge` (Icon, IconFill, Track, Fill). The old `Reticle` and `InkTank` are hidden, with `Prev*` attributes. Backup in `Drafts.GameplayHUDScreen_PreCrosshair`. |
| Images (upload) | Ring, arc, bracket, half-ring (for the charge ring), ink drop: white with the navy outline baked in, about 5 uploads. The cross dashes are Frames with UICorner + UIStroke. |
| Specs | **NEW** `Tests/Hud/CrosshairRig.spec`. **UPDATE** `HudPolish.spec` (the gauge tests move to the horizontal gauge) and `HudScreens.spec` (the InkTank expectations). |

The new spec checks:
- every live weapon resolves to a class;
- each class's rest geometry;
- bloom rates;
- tilt: snaps in ≤ 0.06 s to the side you move (and across on a direction change), and is 95 % back upright in ≤ 0.25 s;
- gauge geometry = the reference numbers;
- drain and refill;
- a switch ends at rest;
- reduced motion.

**Rollback:** set the attribute `CrosshairStyle = "Classic"` on `Crosshair`, which brings back the old image and the
vertical tank.

**Other HUD parts:**
- **Points feed** (top-left 1290, 472): clear. The gauge's right edge is at x 1045, and the sniper's bracket kick
  reaches x 1120.
- **EnemyBars:** still reads `TargetHostile`.
- **Touch and first person:** they use the same centre crosshair. `CrossPlatform.TouchLayout` is re-run.

**Order:**

| Stream | Work |
|---|---|
| A | Config + rig module + spec |
| B | Gauge widget + template |
| C | Squid hook (MatchHud → GameplayScreen) |
| D | Image uploads |
| E | Hud / UIKit / CrossPlatform filters, then the full suite (run in `task.spawn`) |
| F | Playtest each class (Slot / Equip), fire, reload, zoom, Shift-dive on your own ink. A RenderStepped log times the tilt; then captures. |

## 4. Decisions (the recommended choice is marked ★)

| # | Question | Options |
|---|---|---|
| D1 | Tilt amount (right or left) | ★ 20°, as in the video · 12° · none |
| D2 | What decides right or left | ★ sideways movement, then the camera turn when moving straight · movement only · camera turn only |
| D3 | Gauge fill colour | ★ white, as in the video (team ink vanished on your own ink) · team ink |
| D4 | Gauge icon | ★ ink drop · the current gun's sketch icon |
| D5 | Pistol crosshair | ★ compact cross · SMG arcs · rifle cross |
| D6 | Shotgun crosshair | ★ pellet ring · rifle cross |
| D7 | Hit-marker ticks | ★ yes · keep only the existing pop |
| D8 | SMG crosshair, with no SMG in the game yet | ★ ready for the first SMG · use it on the Ink Pistol now |
| D9 | Reduced motion | ★ no tilt, spread only · a smaller tilt |

## 5. About the preview

- **Backgrounds:** real in-game captures from earlier playtests.
  - Squid scene and gauge scene: the 2026-10-08 squid-VFX capture, kid and submerged frames from one spot, with that
    day's HUD.
  - Class scene: the 2026-10-11 clean captures.
  - The old reticle was painted out, and the HUD was split from the 3-D view so the view can move under a still HUD
    (`analysis/prep_bg.py`, `analysis/prep_layers.py`).
- **The camera drop at the dive is approximated.** The two captures share one camera, so the video adds a short dip
  and cross-fades kid → submerged. The camera in the game drops from 7.4 to 4.6 studs.
- **New in-game captures weren't taken.** A capture playtest was started, but the auto-mode check blocked Studio
  scripts. Play was stopped and nothing changed in the place. Real captures can be done during the build's playtest
  (stream F).
- **The crosshair, gauge and motion are drawn by `preview/xhair.js`**, using the numbers in this plan. The build ports
  the same numbers into `CrosshairConfig`.
