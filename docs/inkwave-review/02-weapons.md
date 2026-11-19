> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.
> **Editor's note:** the plan keeps the simulation in metres and converts at render time with `STUDS_PER_M = 3.5` (PLAN §3.3), instead of scaling every constant by k.

# INKWAVE: Weapons, Sub and Specials (port spec)

**What was read:** all of `src/game/weapons.js` and `src/game/actor.js`, plus `src/game/character-weapons.js` for the visuals. I also read the helpers they call: the physics capsule/LOS code, `paint.splat`, the `player.js` aim code, the HUD/main.js crosshair and hit-marker code, the netmatch hooks and the bot weapon logic.

**Conventions:** units are metres and seconds, HP is 100. Constants that are already in `config.js` are only repeated when a formula needs them. The effective ranges quoted below come from my own 60 Hz simulation of the game's integrator.

## 1. Architecture and shared rules
- **Two classes:**
  - `WeaponRunner` (one per actor, weapons.js:29–384) is the firing state machine.
  - `Projectiles` (a single global instance, :529+) owns rounds, bombs, clouds, beams, laser sights and the arc preview, and routes damage through `applyHit`.
- **Call site:** `Actor.update` calls the runner after movement (actor.js:320–328) with `{fire, firePressed, sub, subReleased}`.
  - Fire is forced to false in squid form, and for 0.07 s (`emergeDelay`) after surfacing.
  - A press made up to 0.16 s early is buffered, not lost.
  - `sub` only counts in kid form, so going squid cancels a bomb aim.
- **Timestep:** dt is variable, capped at 1/24 s.
  - Actors sub-step twice when dt > 1/45.
  - Projectiles step once per frame with the full dt (main.js:906–910), using semi-implicit Euler.
  - The ballistic solver and the arc preview assume `SIM_DT = 1/60`.
- **`busy()`** covers charging, flick windup, slosh windup, streaming, dodge and the post-dodge lock (weapons.js:50).
  - While busy, the player cannot go squid and kid-form ink does not regenerate (actor.js:255, 316).
  - Every ink spend sets `lastFire = 0`, so regen waits 0.9 s.
- **Out of ink:** `_empty()` plays a click and emits `lowink`, throttled to once per 0.45 s.
- **Auto-fire cadence (:123–140):**
  - Accumulator loop: `while (cooldown <= 0 && n++ < 3) { fire; cooldown += interval }`.
  - On release, cooldown is clamped to ≥ 0, so shots cannot be banked.
  - The first shot fires on the press frame.
- **Facing:** firing or aiming sets `fireFacing` (0.3–0.5 s). The body then turns to `aimYaw` on the fast aim spring (ω 36, max 24 rad/s) (actor.js:864).
- **Stream-shot pipeline:**
  1. **Muzzle (:669–677):** the rig's muzzle. While the gun is still rising (`aimReady < 0.98`) it is lerped toward the aim-pose muzzle. If the muzzle is more than √2.5 ≈ 1.58 m from the chest (pos.y +1.05 kid / +0.4 squid), or has no LOS to it, the shot uses `chest + aimDir·0.3` instead. This stops shots from walls the gun pokes through.
  2. **Direction (:680–686):** from the muzzle to `aimPoint`. If `aimPoint` is under 2 m away or behind, use `aimDir`.
  3. **`_ballistic` (:701–730):** a secant solve for the launch pitch so the straight → gravity/drag path passes through `aimPoint`.
     - Simulates up to 90 steps of 1/60 s, with g 28 and drag 0.8.
     - Only applies for horizontal distances from 1.5 m up to the weapon's `range`.
     - Pitch is clamped to ±1.2 rad. The correction is dropped if the residual is over 0.25 m or the pitch change is over 0.35 rad.
  4. **`_spread` (:688–697):**
     - r = deg·√U and θ = 2πU.
     - `dir += tan(r)·(cosθ·H + 0.55·sinθ·V)`, where H is the horizontal perpendicular and V = dir×H.
     - The cone is elliptical: vertical spread is 55 % of horizontal.
  5. **Cone size (:68–86):** `base(ground|air) × lerp(spreadFirst, 1, bloom)`.
     - Bloom rises by `bloomPerShot` per shot, capped at 1.
     - Bloom only recovers while the trigger is released, at 1/0.28 per second. The code comment says it also recovers between shots; the code does not.
     - Defaults when not configured: `spreadFirst` 0.45, `bloomPerShot` 0.3. The blaster uses the hard-coded defaults 1.2° ground / 4° air.

## 2. Projectile model (`_step`, :1131–1188)
- **Step:** each frame, `age += dt`. If `age > straight`, apply `vy -= g·dt` and `vel *= (1 − drag·dt)`. Then `pos += vel·dt`.
- **Test order each step:**
  1. Enemy actors (broadphase |dx|, |dz| ≤ 3, then a swept capsule test, §8).
  2. The boss.
  3. The world, as a thin segment prev→pos (`physics.segment`, **grates ignored**).
- **No piercing:** the first contact kills the round.
  - Quirk: actors are tested before walls within the same step, so a round can hit someone just behind a thin wall within one frame's travel (about 0.6 m).
- **Body hit:** damage, FX and a `weapon:impact` event. **No paint on body hits.**
- **World hit:** paint (§4).
- **Other deaths:** at `life` (the blaster bursts), or when y < −3.4.
- **Trail drips:** `trail += |v|·dt`. When it exceeds `trailEvery`, raycast 4 m down (grates ignored) and splat r = `trailRadius`·U(0.8, 1.2) at the hit point + normal·0.1, then reset `trail` to 0.

| Round | speed | straight s | g | drag | life s | hit `size` | impact paint r | trail (first drip / every / r) |
|---|---|---|---|---|---|---|---|---|
| shooter | 34 | 0.13 | 28 | 0.8 | 1.2 | 0.15 | 0.85·U(.85,1.15) | 2.5 m / 1.05 / 0.44 |
| dualies | 32 | 0.11 | 28 | 0.8 | 1.2 | 0.15 | 0.75·U | 2.5 / 1.15 / 0.38 |
| splatling | 40 | 0.16 | 28 | 0.8 | 1.2 | 0.15 | 0.8·U | 2.5 / 1.2 / 0.42 |
| blaster | 23 | ∞ | 0 | 0 | 10.5/23 | 0.26 | 1.5·U | 3.7 / 2.2 / 0.45 |
| flick drop ×9 | 13.9–20.1 | 0 | 26 | 0.4 | 1.4 | 0.15 | U(0.85,1.15) | 1.8 / 1.8 / 0.45 |
| slosh glob ×8 | ≤15 | 0 | 22 | 0 | 2.4 | 0.2 head / 0.14 | see slosher | 2.2 / 1.4 / 0.5 (first 3 globs only) |

- **Effective range, level fire from 1.1 m:**
  - Shooter lands at 13.0 m after 0.42 s (straight part 4.4 m). Dualies 11.7 m. Splatling 16.6 m.
  - Shooter reach is about 25 m when pitched up.
  - Blaster bursts at 10.5–10.7 m. Flick drops land at 6.3–10.6 m.
  - The config `range` is only used for the ballistic correction, the HUD in-range state and the bots.

## 3. Weapons

### Spritzer (shooter)
- Uses `_auto` at 10 shots/s.
- Cone goes from 2.5° to 5.5° over about 4 shots (air 4.95° → 11°).
- 36 damage, so 3 hits to splat.
- `firingT` is 0.35 s, which holds the 4.6 m/s firing move speed.

### Twinfin (dualies) (:252–315)
- **Hand alternation:** `hand ^= 1` before each shot, so the first shot is the left hand.
  - Left muzzle is the rig's left pistol, or the right muzzle mirrored across the body midline (:755–770).
- 12 shots/s, 30 damage (4 hits). Cone 3.25° → 6.5° (air 6° → 12°).
- **Dodge conditions** (`tryDodge`, reached from actor.js:278): a jump press (0.13 s buffer) while:
  - grounded and in kid form;
  - firing (trigger held, or ≤ 0.35 s since the last shot);
  - move input ≥ 0.3, `rollsLeft > 0`, not aiming the sub;
  - ink ≥ 7.
- **Dodge effect:**
  - Spends 7 ink and consumes the jump.
  - Direction is the world-space move input.
  - Lasts 0.3 s with horizontal velocity 14·(1 − u²), where u = t/0.3. That integrates to exactly 2.8 m.
  - No shots during the roll.
  - Paints a 0.62 r trail splat at feet +0.3 every 0.045 s while grounded.
  - No invulnerability.
- **Lock after a dodge:** 0.5 s.
  - Move speed is 0 (move input is zeroed while grounded).
  - Spread is fixed at 2.2° and the fire interval drops to 0.07 s (14.3/s).
  - A second roll may start during the lock; it resets the lock.
- **Roll refill:** the 2 rolls refill only when the trigger is up and the lock has ended.

### Gyre (splatling) (:337–383)
- **Spin-up:** needs ≥ 3 ink to start. Charge = t/0.85, linear.
- **Move speed while charging:** lerp(4.5, 2.4, min(1, 2.5c)).
- **Release (even a tap)** starts a stream of lerp(0.3, 1.7, c) s:
  - bloom resets, 15.15 shots/s;
  - about 5–26 rounds, up to 15.5 ink.
- **During the stream:** the trigger is ignored. The stream ends early if ink drops below 0.6. Afterwards the cooldown is at least 0.22 s.
- 28 damage (4 hits). Cone 1.9° → 3.2° over about 20 shots.
- `charge` holds spin-up while charging and the remaining stream fraction while streaming (drives the HUD and the gun's meter).

### Swell (roller) (:176–248, :895–916)
- **Every press is a flick** (when cooldown ≤ 0):
  - 9 ink is spent up front.
  - 0.22 s windup; speed lerps 4.4 → 1.98.
  - Then 9 drops; cooldown 0.40 s (0.62 s cycle).
  - 0.18 s recovery; speed goes 2.64 → 6.
- **Holding after a flick rolls**, once cooldown ≤ 0.25 (about 0.15 s after the release):
  - needs grounded and ink > 0.5;
  - speed rises 2.2 → 4.4 over 0.45 s (smoothstep).
- **Roll damage (:216–225):**
  - Box in the body-yaw frame (not the aim): forward −0.2 to 1.35 m, |lateral| < 1.3 m, |dy| < 1.2.
  - Requires the roller's own speed > 1 m/s.
  - Deals 140 (one-hit kill). Each victim can be re-hit every 0.5 s.
- **Roll paint:** every ≥ 0.28 m moved:
  - ink −1.1 × distance moved;
  - three 'roll' band splats, r 0.62, at pos + fwd·0.75 + lateral·{−0.627, 0, +0.627}, y +0.35, stretch = forward;
  - each band is about 0.56 × 0.63 m on the floor, giving a stripe about 1.9 m wide.
- **Flick drops:**
  - Spawn at pos + fwd·0.6 + 1.3 up.
  - For i = 0…8, t = −1…1. Yaw = bodyYaw + t·17° ± 0.025 rad.
  - Speed = 17·(0.82 + 0.28(1−|t|) + 0.08U).
  - Pitch = clamp(aimPitch, −0.2, 0.5) + 0.32, with ±0.06 jitter on the horizontal component only.
  - Damage per drop = lerp(125, 30, clamp(travel/7, 0, 1)), where travel is the distance from the drop's spawn point.
  - **Drops are not de-duplicated per victim in PvP**, so they stack. Against the boss, extra drops within 0.3 s deal 12 % (:1199).

### Tidebucket (slosher) (:318–332, :808–872)
- **Throw cycle:** press or hold (cooldown ≤ 0) → 7.5 ink, 0.13 s windup (speed 2.94), volley, then cooldown 0.49 s. With too little ink it retries after 0.2 s.
- **Aim solve:**
  - Horizontal distance to the crosshair point is clamped to 1.2–9.5; dy clamped to −4…+5; g 22; T0 = 0.32 rad.
  - Speed needed at T0: vT = √(g·hd² / (2cos²T0·(hd·tanT0 − dy))).
  - If vT ≤ 15: pitch = T0 and speed = max(5.5, vT).
  - Otherwise: speed 15 and the low ballistic solution atan((v² − √(v⁴ − g(g·hd² + 2dy·v²))) / (g·hd)), clamped to [T0, 1.2]. If there is no solution, 45°.
  - The head glob gets +g·(1/60)/2 on vy to cancel the Euler drop, so it lands exactly on the crosshair.
- **Globs:** 8 globs, k = i/7:
  - delay i·0.012 s;
  - speed ×(1 − 0.18k), pitch −0.04k;
  - yaw ±0.028·min(1, i/3), alternating sides;
  - paint r 1.05 for the head, 1.05·(0.78 − 0.22k) for the others;
  - damage 70 head, 34 tail.
- **Volley record:** each victim takes only the first glob that reaches them per throw.
- **Head-glob splash:** when the head glob lands (on a body or the world), others take 26 damage if within 1.4 m of the landing point (measured to victim pos +0.6), with LOS from the landing point +0.25.
  - Splashed victims count as hit for the volley.
  - Maximum per throw is 70, so 2 throws to splat.
- **Glob paint:** r ×1.12, stretched along the horizontal heading (amount 1.25, 'line').

### Glint (charger) (:142–174, :918–981)
- **Charging:**
  - Needs ≥ 3.6 ink to start.
  - The charge value follows an S-curve on t = elapsed time (seconds): 1.25t while t < 0.2, then 0.25 + 0.9375(t − 0.2), full at 1.0 s.
  - Charge is capped by ink/18, so below 18 ink a full charge is impossible.
  - Move speed lerp(4.2, 1.8, min(1, 3c)).
- **On release:**
  - c = max(0.12, charge); ink −18c; cooldown 0.28 s.
  - Range = lerp(11, 27, c).
  - Damage = 160 if c ≥ 0.999, otherwise lerp(40, 99.2, c). Only a full charge splats a full-HP target.
- **Hitscan:**
  - Raycast the world (grates ignored).
  - The nearest enemy whose capsule axis is within 0.52 m of the beam takes the hit, and the beam is truncated there.
  - **Single victim, no piercing** (despite the in-game blurb saying "piercing").
- **Paint:**
  - From 1.2 m to len − 0.3, every 1.2 m: raycast 3.5 m down → r 0.55·(0.8 + 0.4c), stretched along the beam (amount 1.2).
  - If the beam ended on geometry: end splat r 1.2·(0.6 + 0.4c), stretch 0.6.
- **Laser sight:** shown for every charging charger to both teams. It runs from the muzzle to the first world hit within lerp(11, 27, charge). This raycast does **not** skip grates, unlike the shot.

### Popper (blaster) (:874–893, :1228–1246)
- `_auto`, one shot every 0.78 s. No ballistic correction; flies straight with no gravity.
- **Direct hit** (hit radius 0.621): 125 (one-hit kill), followed by a burst that excludes that victim.
- **Burst:** triggered at end of life (mid-air), on world impact, or after a direct hit.
  - Splash = lerp(70, 30, d/2.6) for d ≤ 2.6 (centre to victim pos +0.7), LOS required.
  - Ground splat r 1.5, found by raycasting 3.5 m down from centre +0.2.
  - A world impact also paints the impact splat (r 1.28–1.73, stretch 0.7), so two splats.
  - `burstRadius` (1.9) is FX only.

## 4. Paint contract
- **Call:** `paint.splat(center, R, team, {seed, kind, stretch, stretchAmt})` returns the m² newly claimed (paint.js:393–471). Callers pass that to `owner.addTurf(area)`, which feeds the turf stat and the special gauge.
- **Shape:** the splat is a sphere intersecting faces.
  - The footprint radius on a face is √(R² − d²), where d is the centre-to-plane distance.
  - Faces are skipped if d > R or if they are more than 0.12 behind the centre.
  - So the centre offsets matter: shots +0.14 along the normal, drips +0.1, roll +0.35, bomb +0.2.
- **Outline:** a seeded wobble blob.
  - With stretch, the forward half is ×(1+sa) and the rear ×(1 + 0.25sa).
  - 'roll' is a rounded rectangle 1.1R long × 1.24R wide.
  - Turf is tracked on a CPU grid of 0.25 m cells.
- **When `kind` is omitted:** stretch ≥ 1 → line; stretch > 0 → shot; R ≥ 1.9 → bomb; R ≥ 1.05 → blast; R < 0.3 → drop; otherwise trail.

## 5. Damage, kills, friendly fire
- **`applyHit` (:1096–1111):**
  - Skips dead victims and teammates.
  - Picks a network route (§9), calls `victim.damage()`, and emits `hit {attacker, victim, damage, killed}`. The event fires even when the victim was invulnerable.
- **`Actor.damage` (actor.js:159–184):**
  - Ignored while invulnerable: spawn 1.6 s, super-jump flight, 0.3 s after a slam.
  - Damage ×0.25 while Tidal Slam is active.
  - HP ≤ 0 → splat.
- **On splat:** the victim's special gauge is halved and its runner resets. The attacker paints r 1.7 at the victim, which counts toward the attacker's gauge.
- **No** friendly fire, self-damage, headshots or crits. Every area-of-effect check uses a LOS raycast (grates ignored).

## 6. Sub: Splat Bomb
- **Input:**
  - Sub press starts aiming: the body turns to the aim, the bomb prop appears in the left hand, and the local player sees the arc.
  - If ink < 70 at the press, a low-ink cue plays.
  - On release: if ink ≥ 70, spend 70 and throw; otherwise nothing happens.
  - The main weapon can still fire while aiming.
- **Throw (:995–1017):**
  - Spawns at pos +1.35.
  - Pitch = clamp(aimPitch + 0.28, −0.3, 1.1).
  - v = 13.5·(sin yaw·cos P, sin P, cos yaw·cos P) + (0.4·vel.x, 1.5, 0.4·vel.z).
  - Gravity 24, no drag.
  - Lands about 8.0 m away at level aim, up to about 9.8 m at aimPitch ≈ 0.3.
- **Flight (:1248–1295):** grates are **solid** for bombs.
  - On contact: pos = hit + n·0.21, then v += n·(−1.35·v·n) (restitution 0.35), then v ×0.45 on a floor (n.y > 0.6) or ×0.6 on a wall.
  - Bombs never stick.
  - The first floor contact arms a 0.95 s fuse; wall hits do not arm it. A bomb falling below y −3.4 is removed.
- **Fuse FX:** with k = 1 − fuse/0.95:
  - beep every 0.3 − 0.2k s, volume 0.35 + 0.4k, pitch 1 + 0.25k;
  - emissive = (sin(age·(10+30k))·0.5 + 0.5)·(0.4 + 1.8k);
  - scale 1 + 0.35k.
- **Explosion (:1033–1058):**
  - Paint r 2.7 at centre +0.2, plus 5 splats of r U(0.7, 1.2) at a random angle, distance 2.7·U(0.6, 1), y +0.5.
  - Damage to enemies with d = |centre − (pos + 0.7)| ≤ 3.1 and LOS from centre +0.3.
  - k = 1 − clamp((d − 0.8)/2.3, 0, 1); damage = lerp(35, 180, k²). Lethal within about 1.56 m.
- **Arc preview (:1376–1405):**
  - Local player only, while aiming.
  - Same integrator at 60 Hz, 64 vertices (one every 2 steps, about 2.1 s). It stops at the first contact, so bounces are not shown.
  - Drawn as a dashed line (0.25 dash / 0.18 gap, no depth test) plus a landing ring (r 0.55–0.75, aligned to the surface normal, ±6 % pulse).
  - Team colour ×1.4, or grey when ink < 70.

## 7. Specials and gauge
- **Gauge (actor.js:115–124):**
  - `special` grows by the claimed m² from every `addTurf` while no special is active, capped at `specialCost`.
  - An edge press of the special button while full starts it. It can be used from squid or climbing; the form is forced to kid.
  - Using it resets the gauge to 0. Death halves it.
  - The weapon runner is **not updated during a special**, so its state freezes.
- **Tidal Slam (:764–847):** armour (×0.25 damage) for the whole move.
  - **Rise:** v = (0.3vx, 11.5, 0.3vz), gravity 22.5, horizontal steering toward move·2.5 (damp 6), for 0.55 s. Gains about 2.9 m.
  - **Hang:** 0.25 s at vy 0.4 with no horizontal movement.
  - **Fall:** vy −34 straight down until grounded or 1.2 s, then impact and 0.3 s invulnerability.
  - **Impact paint:** r 3.744 at +0.3, plus 9 splats of r U(1.1, 1.7) at 40° steps + U·0.3 rad, distance 5.2·U(0.55, 0.85), y +0.6. This turf counts for the score but **not** for the gauge.
  - **Impact damage:** feet-to-feet distance, LOS at +0.8. Under 3.2 m: 180. Up to 5.2 m: 55 + 37.5·(1 − (d − 3.2)/2), i.e. 92.5 falling to 55.
- **Ink Tempest (:778–799, :1019–1093, :1297–1332):**
  - **Throw phase:** 0.35 s with no control; horizontal velocity decays by e^(−6t).
  - **Ball:** bomb mesh ×1.25, same throw formula at 16 m/s.
  - **Cloud spawn:** on the ball's first contact with anything, or at age 1.1 s. Ground is found by raycasting 12 m down; the cloud sits at ground +4.6.
  - **Drift:** along the throw heading at 1.1 m/s for 6.5 s. Visuals grow over 0.5 s and fade over the last 0.6 s.
  - **Rain paint:** every 0.045 s, a uniform random point in an r 3.4 disc → raycast 12 m down → r U(0.45, 0.8). This turf does count for the gauge once the 0.35 s throw phase has ended.
  - **Rain damage:** 34·dt per frame through `damage()` directly, so no `hit` events except on a kill. Applies to enemies within 3.4 m horizontally, below the cloud, with a clear vertical LOS from head +1.2 to the cloud bottom −0.6 (overhead cover blocks it). Stops at 6.2 s. It blocks regen, so it takes about 2.9 s to splat.

## 8. Hit detection, crosshair, markers
- **Hitbox:** a vertical capsule at the victim's visual root (pos + smoothY).
  - Kid: axis from base +0.38 to base +1.07.
  - Squid: a point at base +0.38 (effectively a sphere).
  - The test is distance to the axis segment (physics.js:305–334: 7 samples + 8 ternary-search steps along prev→pos).
- **Hit thresholds:**
  - Rounds hit if axis distance < 0.361 + size: shots 0.511, blaster 0.621, slosh 0.561 (head) / 0.501 (tail).
  - Charger: axis from base +0.5 to +0.95, hit if < 0.52.
  - Submerged squids **are** hittable; they are only excluded from the crosshair, magnetism and aim assist.
- **Crosshair (player.js:148–191):**
  - The camera-centre ray starts at the player's depth, runs 70 m and ignores grates; its end is `aimPoint`.
  - `onTarget` = the nearest non-swimming enemy whose axis is within 0.58 m of that ray, up to 34 m away.
  - Bullet magnetism: `aimPoint` then snaps to that enemy's axis at the crossing height, clamped to [base +0.2, base + h − 0.12].
  - `inRange` = |aimPoint − pos| ≤ range + 0.5 (charger uses 27, roller 6).
  - The cone in pixels is tan(cone)/tan(vFOV/2)·H/2, capped at 90 (roller fixed at 28) (main.js:1060–1063).
- **Aim assist (gamepad):**
  - Target cone clamp(atan(1/d), 2.5°, 10°).
  - Friction: look speed ×lerp(1, 0.58, closeness).
  - Tracking adds 42 %·closeness of the target's angular motion.
- **Hit marker:** the local attacker's `hit` event drives the marker (main.js:406–412, hud.js:311–325).
  - Tick scale clamp(0.8 + dmg/90, 0.8, 1.6), +6 % per chained hit within 0.55 s (up to 6).
  - "Heavy" style at ≥ 60 damage; a separate kill style.
  - Sound throttled to once per 60 ms.

## 9. Bots and netcode hooks
- **Bots** write the same intents and use the same runner.
  - Their `aimPoint` lies along their own smoothed, error-injected aim ray at the target's distance (bots.js:261–266).
  - Lead = dist/projSpeed. Slosher: windup + dist/(0.88·speed). Charger: none.
  - A bomb is a one-frame sub hold, then release (bots.js:244).
- **Online is shooter-authoritative** (netmatch.js). Owners simulate their own actors; the host owns the bots.
  - `_push` records each round ('p' event: type, wid, pos, vel, delay, life, straight, radius, size, grav, drag, trail, head, look).
  - Bombs and storm balls are recorded as 'b' (kind, pos, vel). `weapon:fire` is forwarded; `ghostFire` plays the sound, flash and charger beam.
  - Receivers replay them about 100 ms behind as **ghosts**: damage 0, and paint muted while they step. The owner's paint splats are replayed everywhere instead.
- **Hit routing** (`shouldApplyHit` :667):
  - Remote attacker → drop the hit.
  - Remote victim → send `{v, a, d, w}` directly to the victim's owner (not on the playback timeline) and emit a predicted `hit`.
  - The kill confirmation comes back through the victim owner's `splatted` event.
  - Exception: Ink Tempest rain damage is computed by each victim's own client from its local copy of the cloud.

## 10. Visual design (real scale in metres; +Z = barrel; the kid is 1.45 m tall)
- **Palette:** cream #f2ede1, white #eef0f3, dark #2a2e37, darker #1b1e25, gunmetal #5b616c, metal #c3c9d2, rubber #26282e, hazard #ffcf33. LEDs: green #3dff7a, amber #ffb000, red #ff3b30. "Ink" parts are glossy team colour. Most guns share a dark pistol grip with rubber side panels, beavertail and metal trigger, plus white squid-glyph decals.
- **Spritzer (0.29 m):**
  - Cream receiver (53×68×200 mm) tapering to the nose; dark lower frame; team-ink spine.
  - Gunmetal nozzle out to z 0.212 with 3 vent rings and a team ring.
  - Team ink canister (Ø37×104 mm) on top in a 4-bar cage.
  - Green LED that blinks red on low ink; cocking knob kicks back 9.5 mm per shot; vertical foregrip.
- **Twinfin:** a pistol in each hand.
  - Dark frame and rail.
  - Cream slide that snaps back 13 mm on its own shot, carrying a team dorsal fin.
  - Team ink capsule under the muzzle (z 0.147); hazard chevrons.
- **Gyre:**
  - White housing (62×80×230 mm).
  - Team ink drum on top (Ø81×104 mm) with an 8-segment charge ring on its back face.
  - Six gunmetal barrels on a Ø38 mm circle (z 0.17–0.46). They spin at 14 + 46c rad/s while charging and 64 rad/s while streaming.
- **Swell:**
  - 0.84 m metal shaft with two rubber grips and a hazard band.
  - Gunmetal yoke arms reaching ±0.33 m; team ink reservoir with an amber LED.
  - Drum Ø0.2 × 0.6 m of lumpy team ink. It spins at ground speed/0.1, with a +34 rad/s kick on a flick.
  - Note: the drum is visually 0.6 m wide, but the paint stripe is 1.9 m.
- **Tidebucket:**
  - Cream pail (r 0.083 → 0.1, height ~0.18 m) sitting 0.15 m ahead of a pitcher handle.
  - Dark hoops, team band, pour lip and ink drips.
  - Levelled ink surface that drains on each throw; rubber carry bar underneath.
- **Glint (~0.95 m):**
  - White receiver and skeletal stock; gunmetal barrel to z 0.684 with a glowing 2-port brake.
  - Four coil rings (R 23 mm) that light up at charge 0.22 / 0.47 / 0.72 / 0.96.
  - Scope lens glow ∝ c²; T-knob that draws back 30 mm with charge.
- **Popper:**
  - Team ink bulb (132×126×168 mm) in a cream cage.
  - Pressure gauge with a needle that dips per shot.
  - Cream bell muzzle flaring to r 0.082, with a team lip and 6 fins.
  - Rubber pump that strokes 36 mm between 0.14 and 0.46 s after each shot.
- **Thrown bomb:** team clearcoat sphere r 0.2 with a dark metal cap (r 0.07–0.09, h 0.12).
  - Hand prop: rubber cap, team teardrop bulb (r 0.052), cream ring and fins, red LED.
  - Storm ball: sphere r 0.25 with no cap.
- **Storm cloud:**
  - Centre puff r 1.9, plus a ring of 8 puffs (r 1.05–1.5) and 6 paler puffs on top.
  - Squashed to y ×0.68; team colour tinted toward white.
- **Rounds:** glossy teardrops (head r 0.086–0.2), with tails that stretch with speed and 1–4 satellite droplets.
- **Charger beam:** a camera-facing ribbon, width (0.035 + 0.05c)·2.3, lasting 0.3 + 0.1c s.

## 11. Roblox port notes

### Maps directly
- **Input:** use custom input through ContextActionService / UserInputService rather than a Tool.
  - The kit needs hold/release semantics, the sub usable alongside the main weapon, and trigger axes via `InputChanged` `Position.Z`.
  - `Tool.Activated` is press-only.
- **Aiming:** a camera LookVector ray advanced to the player's depth, via `workspace:Raycast` with `RaycastParams`.
  - Exclude characters, and give grates their own CollisionGroup so ink rays ignore them but bombs and players do not.
  - Port `onTarget`, magnetism and aim assist to the client as they are.
- **Projectiles:** pure data (no Instances), stepped at a fixed 60 Hz with an accumulator on `RunService.Heartbeat`.
  - World test per step: `workspace:Raycast(prev, pos − prev)`. This matches the original's thin segment; `Spherecast` is optional.
  - Player test: analytic capsule maths. Use a closed-form segment–segment distance instead of the sampled version.
- **Area effects and roller contact:** distance maths over at most 8 characters, plus LOS `Raycast`s. `GetPartBoundsInRadius` / `GetPartBoundsInBox` are unnecessary.
- **Bomb and storm ball:** the custom integrator plus Raycast/Spherecast bounces using the reflection formula in §6.
  - Do **not** use unanchored parts: network ownership and non-determinism would break the preview and the fuse timing.
- **Arc preview:** gravity-only flight is an exact cubic Bézier, with P1 = P0 + v0·T/3 and P2 = P3 − v3·T/3.
  - Draw it as one `Beam` (CurveSize0/1) with a dashed Texture.
  - The landing ring is a thin part aligned to the ray result's Normal.
- **Charger beam and laser sight:** `Beam` with FaceCamera, animated Width, and TextureSpeed = 1.5 + 7c.
- **Timing, audio and feel:**
  - Timestamps via `workspace:GetServerTimeNow()`, for lag compensation and to sync fuses and clouds.
  - Pitch sweeps via `Sound.PlaybackSpeed`.
  - Gamepad rumble via `HapticService`.
  - AnimationTracks for the rig triggers (shoot, flick, slosh, dodge, throw, charge_release, special_leap, special_slam).
- **Units:** pick one studs-per-metre factor k (e.g. about 3.4 if a ~5-stud avatar stands in for the 1.45 m kid).
  - Scale lengths, speeds and accelerations by k.
  - Keep times, damage and ink unchanged.

### Hard or impossible as-is, and the best substitute
- **Custom shaders** (teardrop deformation, Fresnel rim, near-camera dither, tracer/dash ribbon, per-vertex coil and meter thresholds). Substitutes:
  - sphere MeshParts scaled along velocity, plus a `Trail`;
  - Neon plus a small PointLight for glow;
  - `LocalTransparencyModifier` for the near-camera fade;
  - `Beam` textures with an animated Transparency NumberSequence;
  - the coil as 4 separate Neon rings, and the Gyre's charge ring as 8 separate Neon segments.
- **Up to 700 instanced blobs:** pool anchored parts with CanCollide / CanQuery / CanTouch off, move them with `workspace:BulkMoveTo`, and skip satellite droplets on remote shots.
- **Procedural meshes:** author MeshParts offline from the §10 dimensions. Put moving parts on Motor6Ds.
- **Paint:** texture-space painting belongs to another subsystem. Weapons only need `splat()` to return claimed m², computed on a server-side CPU grid.
- **Client-decided hits:** exploitable on Roblox, so move hit decisions to the server.

### Server versus client
- **Server:**
  - An authoritative `WeaponRunner` per player and bot: cadence, ink, server-timed charge curve, splatling burst length, windups, dodge count/ink/lock, sub ink, special gauge.
  - Projectile simulation and hits against lag-compensated capsules: rewind victims by the shooter's latency (cap about 250 ms) from a position ring buffer.
  - All damage (armour, invulnerability, kills), area effects and LOS, roller contact, bomb/storm/slam, paint and turf, and the bots.
- **Client:**
  - Input and aiming.
  - Instant predicted cosmetic rounds, FX, sound and animation. Use a deterministic spread PRNG (`Random.new(seed)` keyed by player and shot index) so the server reproduces the same cone.
  - Arc preview and HUD.
  - Predicted hit markers, reconciled by a server HitConfirm or kill.
- **Networking:**
  - Reliable `RemoteEvent` for intents (FireDown/Up, ChargeRelease, SubDown/Up, Special, Dodge{dir}) and for results (hits, splats, batched paint).
  - `UnreliableRemoteEvent` for aim streams at 20–30 Hz, charging/laser state, and cosmetic projectile broadcasts to other clients.
- **Server-side validation:**
  - Fire interval: allow a catch-up of up to 3 shots, and reject sustained rates above the weapon's cadence.
  - Never trust client ink or damage.
  - Clamp charge to the elapsed time.
  - Shot origin must be within √2.5 ≈ 1.58 m of the chest and have LOS (mirrors `_muzzle`). Direction must fall within the spread cone plus a tolerance.
  - Bomb velocity is recomputed on the server from aim + 0.4·server velocity.
  - Dodge: at most 2.8 m in 0.3 s.
  - Special only when the gauge is full.
  - Move speed per `moveSpeed()`: the server sets WalkSpeed and the client predicts it.

### Quirks to keep or fix (decide explicitly)
- Actors are tested before walls within the same step.
- The hit marker fires on invulnerable victims.
- The runner is frozen during specials.
- Flick drops stack on one victim.
- The laser sight is blocked by grates, but the shot is not.
- The main weapon can fire while the bomb is aimed.
- Storm rain damage is victim-authoritative.
- Bloom never recovers while the trigger is held.
