> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.

# INKWAVE: movement, camera, input and game loop (Roblox port reference)

**Legend:** config keys are named, not restated. **Bold** marks a constant hard-coded outside config.js. References are `file:line`.

## 0. Conventions
- **Units and axes.** Metres and seconds, right-handed Y-up. That is the same as Roblox, so coordinates port 1:1.
  - Yaw ψ: forward = (sin ψ, 0, cos ψ), right = (−cos ψ, 0, sin ψ). Positive pitch looks up.
  - The equivalent Roblox camera rotation is `CFrame.Angles(0, ψ+π, 0)`.
  - Team 0 spawns at −Z facing ψ=0; team 1 spawns at +Z facing π. Layouts are 180° mirrors (level.js:407).
- **Helpers.**
  - `damp(a,b,λ,dt) = lerp(a,b,1−e^(−λdt))`.
  - `Spring` is an exact critically-damped integrator: `d=x−T, e=e^(−ωdt), k=(v+ωd)dt, x=T+(d+k)e, v=(v−ωk)e` (cameraRig.js:24).
  - `stepDamped` is an under-damped spring, sub-stepped so that ω·h ≤ 0.12.
- **Architecture.**
  - The Actor owns every rule. PlayerController and BotBrain only write `intent{move (world xz, |m|≤1), jump, squid, fire, sub, special}` plus aimYaw, aimPitch and aimPoint.
  - Keep this split in the port: one Luau Actor module runs the local player on the client and the bots on the server.
- **Dead code, don't port:** PLAYER.accelGround, accelAir and accelSwim are never read; physics.collideCapsule and physics.bodyFits are never called.

## 1. Update order and states (actor.js:211-340)
Each step runs in this order:
1. **Recovery and death.** A non-finite position or velocity triggers a respawn. While dead, `respawnTimer −= dt`; the actor respawns at ≤0, but only while the match is 'playing'.
2. **Input edges and timers.** Press edges are found against `_prevIntent`. jumpBuffer and fireBuffer refill on a press and otherwise decay. `hardLand −= dt/hardLandTime`.
3. **Overrides.** An active super jump runs `_updateSuperJump` and returns. An active special runs `_updateSpecial` and returns. A special press while the gauge is ready calls `_startSpecial` and returns.
4. **Form** (252).
   - `fireWins = (fire || fireBuffer>0) && firePressT ≥ squidPressT`.
   - `wantSquid = squid && !fireWins && !weaponRunner.busy()`, where busy = charging, flick, slosh, stream, dodge or lock. The most recent press wins.
   - Squid→kid sets kidT=0. The first shot waits for emergeDelay; a tap during that wait is kept by fireBuffer.
5. **Everything else, in order:** surface → climb → horizontal → dodge → jump → integrate/resolve → spawn barrier → ink/HP → WeaponRunner → sea death → `_finishFrame` (facing, animation, smoothY, events).

States are derived from flags; there is no enum:
- Kid, grounded or airborne.
- **Squid on dry ground** (groundTeam 0): only slower movement at squidDrySpeed. The "hop" is animation.
- **Squid on enemy ink:** counts as onEnemy, so it is slowed and damaged.
- **Swim:** `submerged` = squid && grounded && own ink.
- Squid airborne, **climb**, dualies **dodge→lock**, and roller **rolling** (which only changes moveSpeed).
- Super jump charge or flight, special, and splatted.
- `anim.form` is kid | squid | swim | climb, and is forced to kid during specials.

## 2. Surface query
- `_surface()` (348) reuses the previous resolve's ground probe. If grounded and the probe's face is ≥0, `paint.sample(face,u,v)` returns 0 (none) or team+1.
- groundTeam: 0 = dry, 1 = own ink, 2 = enemy ink. Airborne actors, grates, rails and prop colliders (face −1) all read as dry.
- **The paint grid** is a CPU array of **0.25 m** cells per paintable box face (paint.js:269, 658). (u,v) is the hit point relative to the face origin, projected on the face's u/v axes (physics.js:64).
- The probe's winning ray supplies the cell: the centre ray if walkable, otherwise the winning ring sample. So swim state flips when the cell under the centre changes.

## 3. Horizontal movement (actor.js:364-434)
- **Dualies roll.** The roll owns horizontal velocity: `1.5·rollDist/rollTime·(1−u²)` (weapons.js:308). During the following lockT, grounded move input is zeroed and moveSpeed is 0.
- **Air.** Velocity steers as a vector toward dir·target·mag, at accel with input and decel without.
  - Squid: target = max(squidDrySpeed, current speed), so dolphin-jump momentum is kept. Uses the squidAir* rates.
  - Kid: target = max(moveSpeed(), airMinSpeed). Uses the air* rates.
- **Ground parameters:**

| Mode | Config keys | Hard-coded |
|---|---|---|
| Swim | swim* | inKnee **3**, dMin **0.5**, dKnee **4** |
| Squid, dry | squid* | aIn **0.6**, inKnee **1**, outKnee **0.3**, dMin **0.5**, dKnee **2** |
| Kid | run*, turnRate | vt = WeaponRunner.moveSpeed() × (1−(1−hardLandSlow)·hardLand) |
| On enemy ink | enemyInk* | vt ≤ enemyInkSpeed, A ≤ enemyInkAccel, D = enemyInkDecel |

- **No input (braking):** `sp −= D·(dMin + (1−dMin)·ss(0,dKnee,sp))·dt`.
- **Plant-and-reverse:** if sp>0.5 and the angle to the input exceeds reverseAngle, the velocity vector moves toward the target at max(reverseDecel, D). This rate is halved on enemy ink.
- **Otherwise:**
  - The heading slews toward the input at `W·(1 + turnRateSlow·(1−ss(0,vt,sp)))` rad/s.
  - Below target speed: `a = A·(aIn + (1−aIn)·ss(0,inKnee,sp))·clamp((vts−sp)/(outKnee·vt), runOutMin, 1)`.
  - Above target speed: excess is shed on the braking curve, applied to (sp−vts).

## 4. Vertical motion and collision
- **Jump** (281).
  - Coyote timer: `coyote = grounded ? coyoteTime : coyote−dt`.
  - A jump fires when jumpBuffer>0, (grounded or coyote>0), and not climbing.
  - vy = submerged ? swimJumpVel : jumpVel, multiplied by **0.72** on enemy ink.
  - A buffered jump while firing dualies with |move| ≥ 0.3 becomes a dodge instead.
- **Integrate.**
  - Grounded: `vy = −(vx·nx + vz·nz)/max(0.35, ny)`. Velocity tracks the ground plane, so there are no hops up ramps and no sliding down them.
  - Airborne: gravity ×fallGravityMul when vy<0 and ×apexGravityMul when |vy|<apexBand; clamped to maxFall. Integration is semi-implicit Euler.
- **Level data.**
  - Every collider is an oriented box `{center, half, axes[3], aabb, faces[6], flags}`: a plain box, an obox (rotated by rotY), or a ramp (a tilted slab). There are no meshes. A 4 m XZ hash is the broadphase.
  - Flags: grate (kids stand on it; squids, ink and shots pass through), rail, roof (you slide off), perch, and hidden.
- **Queries** (physics.js).
  - `raycast`: an OBB slab test that returns the face plus (u,v).
  - `groundProbe` (164):
    - Casts 9 down-rays: a centre ray plus a ring at footRadius. A hit counts as ground if normal.y ≥ **0.68**.
    - A walkable centre wins, unless a ring sample is more than **0.12** higher (a curb).
    - If the centre misses, the highest ring sample wins, so feet hold a ledge until the whole footprint is off.
  - `collideBody` (197): a vertical capsule lifted by stepUp (kid) or squidBodyLift (squid), resolved by closest point over 3 iterations. When grounded, push-outs are horizontal only (≤**0.45** m), so walls never shove the feet up or down.
- **Resolve** (532). The body is resolved first: a ceiling kills upward vy, and a wall removes the inward velocity so you slide. Then the feet:
  - **Stick** (grounded and didn't jump): probe up by stepUp (squidStepUp for squids) and down by stepDown, then snap y. Steps larger than **0.06** m go into smoothY.
  - **Landing** (vy ≤ **0.5**): probe from max(prevY, y) + ledgeAssist (squidStepUp for squids) down to **0.02** below the feet.
    - This sweeps the whole frame's travel, so nothing tunnels.
    - Pop-ups larger than **0.035** m go into smoothY.
    - Quirk: `airTime += 1/60` assumes a fixed step.
- **`_onLand`:** hardLand = clamp((speed − hardLandSpeed)/6 + 0.5). The land animation/event fires above **3** m/s; rumble fires above **7**.
- **Cargo Terminal only:** feet snap onto rails and centre along them at ≤**1.1** m/s. Roofs slide you off at min(9, 3+14t) m/s, turning 90° after a **0.25** s stall.
- **Spawn barrier:** around the enemy pad, R = 4.2 m, active when y > pad.y−1. It pushes you back out and reflects inward velocity ×**1.6**.
- **Actor push:** r = 1.7·radius, only when |dy| < 1.2; each actor moves half the overlap.
- **Sea death:** y < fallDeathY with no deck below splats you with cause 'water'. The kill goes to lastAttacker if you were hit less than **4** s ago.

## 5. Wall climb and ledge pop (611-688)
- **Preconditions.** Squid form and climbExit = 0.
- **Wall ray.** Cast from feet +**0.3** m, length radius+**0.35**. Direction is −wallN while climbing, otherwise the move direction (requires |move| ≥ **0.2**).
- **Attach.**
  - Needs a wall (|n.y| < 0.5) whose cell is your own ink, and `into = −(move·n)/|move|` > climbAttachDot.
  - Works from the ground or the air; climbV starts at max(0, vy).
- **Exits:**
  - The ray misses: ledge pop.
  - The lower cell is not your ink: let go with vy ≤ 1.5, pushed 1.2 m/s off the wall, climbExit **0.2**.
  - into < climbDetachDot: hop off at n·3.2 + up·3.2, climbExit **0.3**.
  - Releasing squid: you fall as a kid.
- **Climb speed.**
  - An upper ray at +**0.85** m that hits a non-own-ink wall sets want = 0, so you cling at the ink line.
  - Otherwise want = climbSpeed·into·mag, capped at **5.43** m/s when the top is within reach.
  - Acceleration is climbAccel (×**1.6** when slowing). A neutral stick clings; you never slide down.
- **Velocity while climbing.** Lateral = move projected onto the wall × climbSideSpeed, minus n·**1.2** to hug the wall. No gravity.
- **Ledge pop.**
  - A down-ray at pos + dir·(radius+0.32), starting +1.4 m up, finds the top.
  - vy = max(√(2g·apexMul·rise), min(climbV, **6.5**)); forward speed = ledgePopCarry.

## 6. Facing and visual smoothing
- **Body yaw is cosmetic.** Movement uses the velocity heading.
- **Spring.** `acc = ω²Δ + 2ω(targetRate − yawVel)`, then acceleration and rate are clamped.
- **Target priority:**
  1. Special or super jump: the velocity heading.
  2. Firing pose, fireFacing active, or sub held: aimYaw, with the aimFace* constants. fireFacing lasts 0.5 s after a shot, 0.4 s while charging, and 0.3 s while aiming a bomb.
  3. Climbing: face into the wall (ω **26**, rate **18**).
  4. Otherwise: the move direction or velocity, with face*, squidFace* or swimFaceMaxRate.
- **Feed-forward.** If the target moved less than **0.12** rad since last frame, its rate is fed forward so the body tracks without lag.
- **smoothY.** Critically damped at ω **24**, clamped to ±**0.7** m. Visuals, the camera and hitboxes use `visualPos` (pos + smoothY).

## 7. Ink tank
- **Costs** are in config.
- **Insufficient ink** calls `_empty()`: a click sound and a 'lowink' event, with a **0.45** s cooldown.
- **Weapon rules:**
  - Charger: needs 20% of inkFull to start charging. Maximum charge = ink/inkFull. Pays inkFull·max(0.12, charge) on release.
  - Roller: pays per metre rolled.
  - Bomb: pays only on release, and only if ink ≥ cost.
  - Splatling: needs 5 shots' worth of ink to start.
- **Refill:**
  - Every spend sets lastFire = 0.
  - Submerged or climbing: inkRefillSwim.
  - Kid, lastFire > inkRefillDelay, and not busy: inkRefillKid.
  - Any other squid state: inkRefillKid ×**0.5**.
- **Low-ink flag** below **18**.

## 8. HP, death, respawn
- **`damage()`.**
  - Ignored while dead or invulnerable; slam armour multiplies damage by **0.25**.
  - Sets lastDamage = 0. Non-ink hits trigger a flinch and rumble. HP ≤ 0 splats you.
- **Enemy ink.**
  - DPS accumulates in damageFromInk up to enemyInkDamageCap; it decays at **30**/s once you leave the ink.
  - HP floor is **1**, so ink alone never kills, and no 'damage' event fires.
  - lastDamage is clamped to 0.4, so regen resumes 0.9 s after leaving the ink.
- **Regen.** Starts after regenDelay. regenRateSwim applies only while submerged; climbing uses the normal rate.
- **Splat.**
  - The respawn timer starts, the special gauge is halved, and the weapon resets.
  - The killer gets a **1.7** m splat of their ink at the victim. That area counts toward the killer's special.
  - **Bug:** respawn → spawnAt → reset() sets special to 0. The halving is overwritten, so death actually empties the gauge. Decide deliberately whether to replicate or fix this.
- **Respawn** (only while 'playing').
  - Position: pad + **1.1**·(cos a, sin a), with a = slot/4·2π + **0.6**, at y + **4.5**.
  - HP and ink are full, spawnInvuln applies, and vy starts at −4.
  - The drop takes **26** frames and lands at 17 m/s, which triggers the full hard-landing slowdown.
  - `netTp++` marks a genuine teleport so remote copies snap instead of gliding.
- **Match start.** Actors stand on a **1.2** m ring with invuln 0.

## 9. Special gauge and specials
- **Filling.**
  - `addTurf(area)` adds the m² of cells flipped to your team, capped at specialCost. Walls and overwritten enemy ink count.
  - Nothing fills while a special is active, and the slam's own splats are excluded.
  - Kill splats and super-jump landing splats do count.
- **Activation.** Press while ready: special = 0, kid form, climb off.
- **Slam** (armour throughout):

| Phase | Behaviour |
|---|---|
| Launch | vel = (0.3vx, **11.5**, 0.3vz) |
| Rise | gravity ×**0.9**; horizontal steers toward move·**2.5** m/s |
| Hang | vy = **0.4** |
| Fall | vy = **−34** until grounded or **1.2** s |

- **Slam impact:**
  - Paint: a centre splat of r·0.72 plus 9 ring splats.
  - Damage: damageMax inside killRadius, otherwise damageMin + (max−min)·0.3·(1 − (d−kill)/(r−kill)).
  - Line of sight is checked from +0.8 m. Camera shake 1.0; invuln **0.3** s afterwards.
- **Storm.** Throw, then **0.35** s of braking (velocity × e^(−6dt)).

## 10. Super jump (691-761)
- **When allowed.** Alive, no super jump or special already running, and the match is playing. It is not gated on being grounded: the charge freezes you in place, even in mid-air.
- **Targets:**
  - Allies, in slot order: map + 1/2/3, or D-pad ←/↑/→.
  - Spawn pad: 4 or D-pad ↓; you land on the pad centre.
  - Diorama pins: click or A once mapK > 0.7.
  - Bots: after respawning, a 50% chance to jump to the ally nearest the enemy pad that is more than **18** m away.
- **Charge (0.75 s).** Frozen and **vulnerable**. Cancels if the target ally dies.
- **Ally landing point.** 1.1 m short of the ally, found by a down-ray and validated (n.y > 0.6, not inside geometry). Falls back to the ally's exact position.
- **Flight.**
  - Duration **1.15 + min(0.6, d/80)** s; invulnerable for the duration + **0.2** s.
  - Kinematic, with no collision:
    - xz follows an ease-in-out quad lerp.
    - y adds sin(π·k^0.86)·(**11 + 0.08d**).
  - Switches to kid form once k > **0.82**.
  - A marker ring appears at the target every **0.12** s.
- **Landing.** vy = −12, a 1.4 m splat, and camera shake 0.35.

## 11. Camera (cameraRig.js)
- **Mode blends.** On a mode change the camera blends from a snapshot of the old pose to the new pose with a cubic ease:
  - Into spectate: 0.55 s.
  - Spectate → follow: 0.7 s.
  - Cinematic path → follow: 0.6 s.
  - Into overview: 1.2 s.
  - Anything else: 0.45 s.
  - Attract mode cuts instead of blending.
- **Follow: pivot.**
  - Height spring (ω11): 1.85 kid, 1.3 squid, 1.15 swimming or climbing.
  - XZ springs at ω30 (ω20 during super-jump flight), with velocity lead 0.72·2/ω.
  - Strafe look-ahead: lateral velocity × 0.045, clamped to ±0.32 m, spring ω3.2.
  - Snaps instantly if the target is more than 6 m away.
- **Follow: vertical.** Uses a low-passed vy. (ω, lead) by situation:
  - Grounded or climbing: (13, 0.5).
  - Super-jump flight or special: (16, 0.85).
  - Falling below takeoff height − 0.25: (15, 0.8).
  - An ordinary hop: (7.5, 0.25).
- **Follow: landing dip.** v −= clamp((s−4)·0.045, 0, 0.45), on a spring with ω13 and ζ0.82, clamped to [−0.3, 0.12].
- **Boom.**
  - Wanted length = 4.5 (4.1 as squid) − 0.6·charge. Add +0.35 when swimming at speed and +1.2 during flight.
  - Soft probe: 15 rays parallel to the boom within radius **0.62**:
    - The centre ray has weight 1; 6 rays at 0.5R have 0.75; 8 at R have 0.4.
    - soft = min over rays of lim + (want−lim)(1−w).
  - The boom springs toward the soft limit: inward at ω 22+26·deep (deep = clamp(boom−hard, 0, 1)), outward at ω 3.6.
  - Clamps: ≤ hard+1.6; = hard when over a floor; ≥ 0.45.
- **Lens.**
  - Position: pivot − fwd·boom + 0.15 up.
  - Floor lift: stays 0.24 m above floors (spring ω34 up, ω7 down).
  - Shoulder: when the boom is short, shift 0.55·smoothstep((2.8−boom)/1.8) to the right. A ray limits the shift, and the lens and look target move in parallel, so the aim direction is unchanged.
  - Aim pitch is clamped to −1.05…+1.15 rad.
- **Recoil.** v += amount·55 on a spring with ω22, clamped to [−0.01, 0.035] rad of pitch. Amounts: blaster 0.012, roller flick 0.007, charger 0.005 + 0.013·charge.
- **Shake.**
  - Input: amount falls off with distance by clamp(1 − (d−4)/22). New shake feeds in at 14/s; accumulated shake ("trauma") decays at 2.1/s.
  - Strength: sh = trauma² × the camera-shake setting.
  - Noise: 0.62 sin(t+p) + 0.38 sin(1.87t + 1.7p), with t = 13·time.
  - Rotation amplitudes 0.014 / 0.010 / 0.008 × sh; translation 0.025 × sh.
  - Sources: damage ≥40 adds (a−30)/220 (capped at 0.4); super-jump landing 0.35; slam 1.0; bomb 0.6.
- **FOV.**
  - The setting is horizontal at 16:9. Vertical = 2·atan(tan(h/2)/1.778); 82° becomes **52.1°**.
  - Add (kick − zoom)·0.8.
  - Kicks: swimming (hs−6)·1.1, capped at 7; super-jump flight 6; rising with vy > 2: 1.2.
  - Zoom: 14 at full charge, otherwise 6·charge. The splatling's spin-up counts as charging too.
- **Super-jump camera.**
  - Yaw eases toward the flight heading, and pitch moves from −0.3 to −0.75.
  - After landing, pitch eases back to −0.16.
  - This overwrites the player's aim.
- **Death cam.**
  - Watches the splat spot for 0.8 s, then turns to the killer.
  - Orbit radius goes from 4.2 to 5.5 at height 2.4, drifting 0.07 rad/s. Collision-clamped, FOV −6.
- **Other modes.** The intro is a 3.6 s cinematic path. The judge overview springs (ω1.9) to (0, 62, −18).
- **`gameCam`.** The follow pose, including shake and recoil, captured before the map diorama is applied. Aim, audio and hit tests all use it.
- **Map diorama.**
  - mapK ramps up over 0.42 s and down over 0.34 s.
  - Target pose: pitch **1.1** rad, vertical FOV **30°**.
  - Distance comes from a binary search that fits the stage bounds inside NDC x ±0.92, y −0.72…0.74, plus a centring zShift. Team Bravo views from its own end.
  - Crane move:
    - y leads the move (e + 0.35e(1−e)).
    - The look point slides from 12 m ahead of the player to the stage centre.
    - The first and last 15% are slerped.
  - Other details:
    - The cursor tilts the view (0.09 yaw / 0.05 pitch).
    - Fog is pushed out by +190 / +600.
    - While the map is held, look, fire and sub are disabled.
  - Quirk: the controller is disabled while dead, so `mapHeld` freezes at its value from the moment of death.

## 12. Input
- **Keyboard and mouse.**
  - Move: WASD/arrows. Jump: Space. Squid: Shift.
  - Fire: LMB. Sub: RMB/E. Special: F/Q.
  - Map: hold Tab or M; while it is held, 1–4 pick the super-jump target.
  - Mouse buttons register only while the pointer is locked.
- **Gamepad.**
  - Left stick moves, with a radial dead zone of 0.14 and an outer limit of 0.95.
  - Buttons: A jump, LT>0.3 squid, RT>0.3 fire, RB sub, Y or R3 special, View map, D-pad super-jump targets.
- **`lastDevice`.** Switches to the pad on a button press or an axis >0.3, and back on a key press or mouse move. Aim-assist strength and rumble follow it.
- **Pause.** Esc, P, Start, or losing pointer lock, except that losing lock while the map is held doesn't pause.
- **Mouse look.** 0.0021 × sensitivity rad per pixel, raw: no smoothing, no acceleration.
- **Pad look.**
  - Right-stick dead zone 0.11, outer limit 0.96.
  - Response curve: below 0.75, 0.62·(m/0.75)^1.6; above, linear to 1.
  - Low-pass filter 1−e^(−60dt).
  - Rates: yaw 3.6 rad/s, pitch 2.4 rad/s.
  - Edge boost: yaw up to ×1.55 after 0.46 s beyond 0.93 deflection.
- **Rumble.** A new pulse only interrupts a running one if it is at least 95% as strong.

## 13. Aim assist and aim point (player.js:117-191)
- **Strength.** Pad uses the aim-assist setting; mouse gets 0.5 only if opted in.
- **Candidates.**
  - Visible (not swimming), non-invulnerable enemies within min(32, range·1.15 + 2). The roller counts as range 7.
  - Must be inside a cone of clamp(atan(1/d), 2.5°, 10°) with line of sight.
- **Scoring.** score = ang/cone + 0.01d; closeness = clamp(1.3·(1 − ang/cone)).
- **Friction.** Look speed × lerp(1, 0.58, closeness·strength).
- **Tracking.** Same target as last frame, and the player is looking, moving >0.2 or firing: yaw += Δtarget·0.42·strength·closeness; pitch at ×0.7. It never snaps.
- **Aim point.** The camera-forward ray, started level with the player (+1.3 m), 70 m long, skipping grates.
- **Magnetism.** If an enemy capsule is within 0.58 m of the first 34 m of that ray, the aim point moves to the enemy's axis at crosshair height, clamped to [base+0.2, top−0.12].
- **Shots** fly from the muzzle to the aim point. That aim point comes from the frame the player actually saw.

## 14. main.js
- **G** is a service registry plus a synchronous on/emit event bus. A module that fails to load falls back to dev/stubs.js.
- **App mode** (boot → menu → match).
  - Boot: loading screen → renderer/input → world (props → Level → Physics → Paint → Nav) → env/fx/rig/net → attract → shader warm-up → title.
  - Attract: a bots-only match plays behind the menus. The camera alternates orbit and follow shots (10 s / 7 s). It resets after 110 s or at 72% coverage.
- **Match state** (match.js).
  - init → intro (4.2 s) → playing → finish (2.6 s) → judge (~4 s) → results.
  - Screen fades are 350 ms out and 500 ms in.
  - Pausing offline freezes the match; online it only shows an overlay.
- **Frame loop:**
  1. dt capped at 1/24; poll the pad; update the network.
  2. `updateController`: look, intent, and the aim point from last frame's camera.
  3. `match.update`, split into 2 substeps if dt > 1/45: timers, bots, actors, actor pushing. Then projectiles and FX.
  4. `rig.update`, the diorama overlay, then `computeAim` again for the HUD.
  5. paint.flush, swim wakes, and the audio listener placed at gameCam.
  6. Low-HP colour grade 0.8·(1 − hp/55), render, HUD, `input.endFrame`.
- **URL flags.** ?map, ?time=dusk, ?devstage, ?skipTitle, ?autostart, ?autopilot, ?shadercheck. `__inkwave.debug.freeze()`/`step()` give fixed 60 Hz stepping.

## 15. Handling targets (60 Hz)
I got these by stepping the formulas above in a quick script, not by running tools/measure-handling.mjs. They agree with the comments in config.js.
- **Run:** 90% speed at frame 6, top speed at frame 8. Stopping takes 8 frames and 0.27 m. Reversing passes through zero at frame 5.
- **Turn:** a 90° turn at full speed is within 10° after 6 frames, with no speed dip.
- **Swim:** 90% speed at 0.18 s; a 1.59 m glide to a stop.
- **Jumps:** normal jump apex 1.35 m with 0.65 s airtime. Swim jump 1.70 m and 0.73 s. Jump from enemy ink 0.69 m.
- **Hard landing:** from a drop of 2.35 m or more.
- **Input windows:** jump buffer up to 6 frames before touchdown; coyote time up to 7 frames after leaving an edge.
- **Tests:** port measure-handling's scenario list: turns, slopes, ledges, lips, grates, camera against a wall, projectile vs crosshair.

## 16. Roblox port notes
**Direct mappings**
- **Level blocks → Parts.**
  - `CFrame.fromMatrix(center, ax0, ax1, ax2)`, Size = 2·half. Ramps are rotated blocks, not wedges.
  - Flags become Attributes or CollectionService tags.
  - A paint face = (Part, NormalId); (u,v) via `PointToObjectSpace`. Store paint cells in `buffer`s.
- **Physics queries.**
  - `workspace:Raycast` covers the ground probe and camera probe; `Spherecast` or `GetPartBoundsInRadius` covers the body.
  - Better: port physics.js to run against a Luau copy of the box list. It is deterministic and runs identically on the server.
- **Camera.**
  - Scriptable camera, set in `BindToRenderStep` at `RenderPriority.Camera.Value+1`.
  - Roblox FieldOfView is vertical and Hor+, which matches INKWAVE.
  - `ViewportPointToRay` for aim, `WorldToViewportPoint` for map pins.
- **Input.**
  - UserInputService: `MouseBehavior.LockCenter`, `GetMouseDelta`, `GetGamepadState`, the `ButtonR2` InputObject's `Position.Z` for trigger value, `GetLastInputType`.
  - ContextActionService for bindings.
  - `HapticService:SetMotor` for rumble.
- **Glue.** The event bus becomes a Signal module. Run a fixed 60 Hz accumulator; the tuning assumes 60 Hz steps. Post effects: ColorCorrectionEffect, fog/Atmosphere, DepthOfFieldEffect.

**Controller choice**
- **Humanoid.** Instant WalkSpeed, climbing only on trusses, swimming only in Terrain water, and its own state machine. It can't express this movement model. Use it (or an AnimationController) for animation only.
- **ControllerManager** (GroundController / AirController / ClimbController, plus ControllerPartSensor). This is the Roblox-native option.
  - Set `ActiveController` per state and feed `MovingDirection`, `BaseMoveSpeed` and `FacingDirection` from the §3 model.
  - Swim is GroundController at swim speed; SwimController is for Terrain buoyancy.
  - For climbing, use a ClimbSensor on Manual update, fed by your own ink-aware wall ray.
  - Use AirController `MaintainLinearMomentum` for dolphin jumps.
  - Downside: you lose exact parity on step-up, ledge hold and landing sweeps.
- **Recommended: a kinematic Luau port of actor.js + physics.js.**
  - Character parts CanCollide = false; Humanoid removed or in its Physics state.
  - Keep the root unanchored and client-owned; the client's changes to anchored parts don't replicate.
  - Each step, set the root CFrame and `AssemblyLinearVelocity`, and cancel gravity with a VectorForce.
  - Apply smoothY through the RootJoint C0, locally only.

**Hard to port, and the substitute**
- **Raw pointer lock.** `GetMouseDelta` already includes Roblox's own sensitivity. Recalibrate the 0.0021 rad/px constant and add a slider.
- **Reserved keys:**
  - Esc is Roblox's menu: pause on P, or on `GuiService.MenuOpened`.
  - Tab opens the player list: disable the PlayerList, or use M.
  - Shift is Shift Lock: set `EnableMouseLockOption = false`.
  - 1–4 are the Backpack hotbar: disable the Backpack.
  - Also replace the PlayerModule's controls and camera.
- **Pause.** A multiplayer server can't pause; show an overlay while play continues.
- **Mobile.** The original has no touch controls. Use a dynamic move stick, right-half drag to look, hold buttons, and aim assist on.
- **See-through dither** (the level shader fades geometry between camera and player): use LocalTransparencyModifier on occluding parts.
- **Squids passing through grates.** Skip tagged parts in the custom controller, or use CollisionGroups.

**Server vs client**
- **Client (owner-predicted):**
  - Input, look, aim assist, camera and diorama.
  - Its own movement, including the super-jump flight path.
  - A mirrored paint grid for surface queries; its own splats apply instantly.
  - Cosmetic effects.
  - Form/state flags sent at about 20 Hz via UnreliableRemoteEvent or attributes.
- **Server (authoritative):**
  - Match timers, respawn and invulnerability windows.
  - HP and armour; enemy-ink damage and regen from its own paint grid; water death.
  - Ink spending; the paint grid, turf, and special gauge; special activation and slam damage.
  - Super-jump validation.
  - Hit validation: range, line of sight, fire rate.
  - Spawn barrier.
  - Per-state speed and teleport checks.
  - Bots, with `SetNetworkOwner(nil)`.
