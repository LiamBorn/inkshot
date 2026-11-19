> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.

# Match Flow, Bots and Boss Battle: rebuild spec

## 1. Match flow (match.js, main.js, hud.js)

### Constants not in config.js
- Intro lasts 4.2 s (match.js:163). The gap from finish to judge is 2.6 s (match.js:179).
- `BOSS_MODE` (bossMode.js:7-13): duration 240 s, intro 7.2 s, finishWin 5.2 s, finishLose 3.2 s, squad 8.
- Judge reveal is 5.1 s (hud.js:443-477). Boss results come 0.4 s after judge (main.js:783). Online, the host returns everyone to the lobby 12 s after results (main.js:850).

### Setup (match.js:34-89)
- **Weapons:** each team draws without replacement from `WEAPON_ORDER`, refilling when empty. Team 0 slot 0 is the player, who keeps their loadout. In boss mode the single squad of 8 is two such draws.
- **Names:** bots get a shuffled `BOT_NAMES`.
- **Start pose:** on the own pad at angle `slot/N·2π+0.6` (N = 4; 8 in boss), radius 1.2 (1.7 in boss). Yaw is 0 for team 0 and π for team 1. `invuln = 0`.
- **Respawn** (actor.js:143): only while the state is `playing`. The kid drops from pad.y+4.5 at angle `slot/4·2π+0.6`, r 1.1, vy −4. In boss mode, slots 4–7 reuse the angles of slots 0–3.

### State machine (`match:state` is emitted on every change)

| state | exits after | what happens |
|---|---|---|
| init | `start()` | The boss clock is frozen. |
| intro | 4.2 s (boss 7.2 s) | **Turf:** camera sweep lasting 3.6 s, from high over the enemy base to 5.2 m behind the own pad. `ready` sfx at 0 s, "READY?" at 1.7 s, HUD shown at 3.0 s. **Boss:** three cinematic legs of 1.9 + 3.0 + 2.1 s. READY at 5.3 s, HUD at 5.6 s (main.js:688-773). |
| playing | time ≤ 0, or boss dead (bossMode.js:34) | "GO!" plus horn on entry. `match:oneminute` fires once when time ≤ 60 and duration > 60 (banner, sfx, turf music switches to battle_final). `match:count n` fires for each new `ceil(time)` ≤ 10, counting 10 down to 1. |
| finish | 2.6 s turf; boss 5.2 s (won) or 3.2 s (timeout) | "TIME'S UP!" (boss mode shows a SUNK!/TIME'S UP card instead), pointer unlock, boss orbit camera (r 15, h 5.5). Then `_judge()` runs. |
| judge | turf: reveal done (5.1 s); boss: 0.4 s | Turf result is `{coverage, winner}`, shown from an overview camera. |
| results | player action, or 12 s online | XP, podium, fanfare; results music starts 2.6 s later. |

- **Bots outside `playing`:** their intents are zeroed, but physics keeps running (match.js:183-191).
- **Pause:** offline only. It freezes the whole update and is allowed only during intro or playing.
- **Soft push:** every frame, alive pairs closer than `1.7·PLAYER.radius` horizontally with |dy| < 1.2 are pushed apart 50/50 (match.js:194-207).
- **Judge animation** (hud.js:443-477):
  - 0.8 s: both bars race to 43 % while showing random numbers.
  - 2.3 s: "??.?%" drumroll with jitter.
  - 3.45 s: reveal. Bars ease (easeOutBack, 0.55 s) to the true share; numbers count up over 0.45 s.
  - 3.75 s: winner splash. 5.1 s: resolve.

### How turf % is judged
- `coverage[t]` = team t's cells ÷ all live turf cells. Live turf cells are paint cells on faces with n.y > 0.7 that are not buried in geometry (paint.js:282-291, 676).
- The larger coverage wins; exact equality is decided by a coin flip (match.js:224).
- **Bug to decide on:** the HUD shows "IT'S A TIE!" when |a−b| < 0.05 percentage points (hud.js:404), but VICTORY/DEFEAT and XP use the coin-flip winner. Pick one rule for the port.

### Per-player stats
- `actor.stats = {turf, splats, deaths, specials}`, plus `bossDmg`, `weakHits` and `bossKill` in boss mode.
- `turf` is the m² of cells newly set to your colour on **any** paintable face, walls included (paint.js:569). It is not the same thing as coverage.
- On a splat: the victim gets deaths++ and special×0.5. The attacker gets splats++ plus an r 1.7 splat of their ink, credited as turf (actor.js:186-203).
- Crablet kills count as splats.
- `match.events` records splats but nothing ever reads it.

### XP (main.js:812-852; boss 780-810)
- Only the local human earns XP.
- `gained = round((win ? xpWin : xpLose) + turf·xpPerTurfPoint + splats·xpPerSplat [+ 0.04·bossDmg in boss])`.
- Level-up loops while `xp ≥ xpForLevel(level)`. Also matches++, wins++ and totalTurf += turf.
- **Results payload:** win, percents, colors, team names, `players[{name, team, weapon, turf, splats, deaths, isSelf, bot, damage, weakHits}]`, xp before/after, mapName, `boss{name, defeated, time, hpLeft, phase, maxHp}`.
- **Podium:** your team in turf; the top 4 by damage in boss mode.
- **Medals** are computed on the client (menu-art.js:81-167). A margin under 3 pp tags "PHOTO FINISH"; 20 pp or more tags "LANDSLIDE".
- **REMATCH** calls `startMatch(lastMatchOpts)` with the same map, time, difficulty, mode and duration (offline only). The first confirm press only skips the count-ups (menus.js:3892).
- **HOME** is `quitToMenu`: fade, attract backdrop, main menu.

## 2. Bots (bots.js, nav.js)

### Architecture
- Each bot's `BotBrain` writes the same `intent {move, fire, squid, jump, sub, special}` plus `aimYaw/aimPitch/aimPoint` that the human controller writes. actor.js runs bots and humans identically.
- **Turf modes:** paint, fight, refill, retreat. **Boss modes:** boss, refill.
- Goals come from scoring random samples.
- **Per-frame order:** respawn handling → perception tick → mode → goal/path → steer → actions → `_tail` (aim spring, move smoothing, edge guard, stuck recovery).

### Perception (every U(0.15, 0.25) s; bots.js:317-350)
- Eye height is pos+1.3. Only enemies within `awareness` are considered.
- Swimming enemies are invisible beyond 3 m, unless their horizontal speed > 7 and d < 9.
- LOS is tested against level geometry only, to the chest (+1.0; +0.3 for a squid).
- Score = distance, minus 4 for the current target (stickiness).
- **On a new target:**
  - `react = reaction·U(0.7, 1.3)`.
  - The acquisition error is reset: `acqT = 0`, `acqSignY = ±U(0.5, 1)`, `acqSignP = U(−0.6, 0.6)`.
  - An immediate repath is forced.
- While seen, `seeTimer = 1.2`. While unseen, `seeTimer −0.2` and `lostTimer +0.2` per tick. The target is dropped when `lostTimer > 2.5` or d > awareness + 6. `react` drops by 0.2 per tick.

### Mode selection (bots.js:79-92)
- **Retreat — enters when** all hold:
  - the target is visible;
  - hp < 34 %, the bot isn't a roller and was hit within 0.8 s — or hp < 20 %;
  - `rand < 0.6·dt·60·fireDiscipline`.

  It lasts U(2.2, 3.6) s and exits early at hp > 85 %, or with no target and hp > 60 %.
- **Refill:** enters at ink < 12 %, unless there is a visible target, the weapon isn't a roller, and ink > 5 %. It ends at U(85, 95) % ink.
- **Otherwise:** fight if there is a target, else paint.

### Goal selection (bots.js:294-403)
- **Paint:** re-picked every U(4, 7) s or when the path ends.
  - Samples 16 random valid nav nodes, skipping any spawn-zone node and anything more than 34 m away.
  - Score = `(empty + 1.25·enemy)·12 − 0.18·d + 4·clamp(progress, 0, 0.8) + U(0, 2.5)`, using regionStats with r 3.5.
  - Minus 4 per bot teammate whose goal is within 7 m.
  - progress = 1 − dist(node, enemyPad) / dist(ownPad, enemyPad).
- **Fight:** path to the target every U(0.8, 1.2) s, with maxUp 0.6.
- **Refill:** samples 14 points at r U(1, 8); goes to the nearest with own ink > 0.6 in r 1.2; replans after 1.2 s.
- **Retreat:** samples 16 points at r U(3, 11).
  - Score = `6·own + 0.8·(distance gained from the target) − 0.15·r`.
  - Plus 4 if LOS to the target is broken there.

### Pathing (nav.js)
- **Grid:** 1 m nodes on walkable tops. Clearance probes at 0.32, 0.8 and 1.4 m, radius PLAYER.radius + 0.08.
- **Edges:**
  - walk: |dy| ≤ 0.5, cost = distance; diagonals need both orthogonal neighbours.
  - jump: 0.5 < dy ≤ 1.25, cost +2.5.
  - drop: −3.4 ≤ dy < −0.5, cost +0.8.
- Only the largest connected component is kept.
- **Spawn zones:** nodes within spawnBarrier + 0.6 of a pad are tagged with that team. A* never enters the enemy's zone.
- Paths are **not ink-aware**; swimming is decided during steering.
- `nearest()` searches rings up to 3 cells, ignores nodes more than maxUp above, and weights dy by 2.5.

### Steering (bots.js:448-508)
- **Waypoints:** reached within 0.6 m horizontally with dy in (−1.8, 0.9). If the next waypoint is more than 0.9 m above, within 1.2 m, and not joined by a jump edge, the bot replans.
- **Look-ahead** (re-picked every 0.1 s): aims at the furthest of the next 6 nodes that meets all of:
  - |dy| ≤ 0.4 and a walk edge;
  - three-ray knee-height LOS (0.45 m up, ±0.34 m to the sides);
  - solid ground every 0.45 m, so it never cuts across water.
- **Jumps:** on a jump edge whose node is > 0.4 m up within 1.6 m.
- **Separation:** from any actor closer than 1.4 m, by rotating the heading sideways by `(1.4 − d)·0.7`.

### Smoothing and recovery (`_tail`, bots.js:242-291)
- **Heading:** slews at 11 rad/s. A reversal over 2.1 rad snaps the heading and cuts magnitude ×0.35. Magnitude eases with `1 − e^(−14dt)`.
- **Edge guard** (grounded only):
  - Probes ground at 0.45 m and at 0.6 + 0.17·speed ahead.
  - If either is water or void, it tries turning ±0.8, then ±1.45 rad; otherwise it stops.
- **Stuck recovery**, based on "no 0.2 m progress toward the waypoint":
  - 0.7 s: hop (cooldown 1.0; not within 1.2 m of water).
  - 1.5 s: skip one waypoint.
  - 2.4 s: full replan.

### Aim model (bots.js:117-136, 247-266)
- **Lead:**
  - charger: none;
  - slosher: `windup(0.13) + d/(0.88·projSpeed)`;
  - others: `d/projSpeed` (default 30).
- **Aim point:** target + vel·lead, raised 0.85 (squid 0.3) + smoothY, measured from pos.y + 1.1.
- **Aim error:**
  - `wander(x) = 0.6·sin x + 0.4·sin(2.27x + 1.3)`.
  - `acq = exp(−acqT / max(0.12, 0.9·reaction))`.
  - `yaw = ideal + aimError·(0.75·wander(1.7t + φ1) + 2.4·acq·sY)`.
  - `pitch = ideal + 0.6·aimError·(0.75·wander(2.1t + φ2) + 1.6·acq·sP)`.
- **Spring:**
  - `v += (ω²·Δ − 2ω·v)·dt`, clamped to ±aimTurn (pitch ±0.7·aimTurn).
  - In fight, ω = aimOmega; otherwise ω = 8 with a cap of 6.
  - Pitch is clamped to [−1.1, 1.0].
  - Shots follow the **actual** aim ray: aimPoint sits at the target distance in fight, 6 m otherwise, 1.6 m in refill, and never below the feet.
- **Fire gate:** the target is visible, react ≤ 0, ink > 2 %, and the angular error is below `max(0.05, atan(0.55/d))` × 1.5 (× 2.4 once already firing — hysteresis).

### Combat (bots.js:137-194)
- **Range:** charger rangeMax·0.9, roller 6, others `w.range`.
- **Preferred distance:** charger 0.8·range, roller 0.5, others 0.7·range.
  - Approach along the path if d > pref + 1.2.
  - Back off if d < pref − 1.5 (not rollers).
- **Strafe:** re-rolled every U(0.6, 1.8) s with amplitude U(0.5, 1); eased by `1 − e^(−5dt)` and scaled ×0.9. Chargers don't strafe while charging. Rollers within 7 m ram straight in.
- **Per-weapon firing:**
  - Charger: holds until charge ≥ `chargeRelease` (U(0.95, 1.0) per bot); moves ×0.3 while charging; keeps holding through a brief loss of sight (splatlings too).
  - Splatling: full release if d > 0.55·range, else releases at `0.55 + 0.25·release`; only fires when not streaming and d < 1.1·range; moves ×0.45.
  - Roller: fires when d < 5.5, or while rolling and d < 8.
  - Slosher: d < 1.05·range. Others: d < 1.08·range.
- **Bomb:**
  - Needs cooldown ≤ 0, ink > cost + 8 and 5 < d < 14.
  - Chance per frame `0.02·(1 + fireDiscipline)`; new cooldown U(5, 11).
  - The button is pressed for 1 frame and released the next, throwing along the current aim.
- **Swim in:** when not firing or charging, d > 1.15·range, and standing on own ink.
- **Dodge:**
  - **Dualies roll** when all hold:
    - currently firing, cooldown ≤ 0, rolls left;
    - hit within 0.3 s, or d < 5.5;
    - `p = 0.08·dt·60`;
    - no water within 3.2 m.

    Cooldown U(1.4, 3).
  - **Other weapons except chargers hop:** hit within 0.25 s, `p = 0.3` per frame, no water within 1.6 m. Cooldown U(2, 4.5).
- **Specials:** Tidal Slam when d < 4.5; Ink Tempest when d < 16. In paint mode, any special with 1 % chance per frame when own ink covers < 50 % within 5 m.
- **Retreat:** swims (squid) while the aim still tracks the threat; no firing.

### Painting (bots.js:199-237)
- **Sweep:** phase advances at dt·(charger 0.8, others 2.1); yaw offset `0.55·sin(phase)` (0 for rollers).
- **Pitch:** charger −0.12, blaster −0.28, slosher −0.16, splatling −0.3, others −0.42 rad.
- **needPaint:** from region stats 4 m ahead (r 3): no cells, or own ink < 75 %.
- **Per weapon:**
  - Roller: fires when ink > 8 % and moving, and needPaint (or 2 % per frame anyway).
  - Charger: charges to 70 %, releases, then pauses U(0.3, 0.65) s.
  - Splatling: charges to 60 %, then pauses U(0.25, 0.55) s.
  - Others: fire when ink > 18 %.
- Travels as a squid when not firing, more than 5 m to go, and on own ink.
- **Refill:** swims when on own ink or more than 2 m to go. If off own ink with under 1.5 m to go and ink > 3 %, it shoots its own feet (pitch −1.0) to make a puddle to swim in.

### Spawn behaviour (bots.js:49-63)
- After respawning, the bot resets its aim.
- With 50 % chance, it super-jumps to the alive, non-jumping teammate nearest the enemy pad, if that teammate is more than 18 m away.
- Super jump: 0.75 s charge, then `1.15 + min(0.6, d/80)` s of flight, invulnerable while flying (actor.js:694-760).

### How difficulty params are used

| param | effect |
|---|---|
| reaction | Reaction delay ×U(0.7, 1.3) (boss ×U(0.6, 1.1)); acquisition error decays with τ = max(0.12, 0.9·reaction); boss telegraphs are noticed after reaction·U(0.5, 1.4). |
| aimError | Amplitude of the wander and overshoot (×0.8 in boss mode). |
| fireDiscipline | Retreat chance; bomb chance; boss eye-targeting chance 0.25 + 0.3·fd; ring-hop miss chance 0.45 − 0.4·fd (easy 23 %, normal 13 %, hard 7 %). |
| awareness | Spotting radius; targets are forgotten at +6 m. |
| aimOmega / aimTurn | Combat spring stiffness and turn cap (defaults 13 / 10). |

- **Port fix:** the bomb chance, the non-dualie hop, the paint-mode special and the roller's random paint are per-frame probabilities that don't scale with dt. Normalise them to rates in the port.

### Boss-mode bots (bots.js:515-721)
- **Tick:** perception every U(0.12, 0.22) s; `react -= dt`.
- **Threat input:** reads `hz.threat(pos, horizon 1.4)`.
  - A new threat is ignored until reaction·U(0.5, 1.4) has passed.
  - `hopMiss` is rolled once per threat.
- **Refill:** at ink < 10 %, unless fighting a crablet within 4 m with ink > 3 %. It ends at U(80, 95) %.
- **Evade:** when threat level > 0.2, except when the threat is the beam and the bot is on own ink (then it dives instead).
  - The escape point is re-picked every 0.45 s: 12 samples at bearing (escape dir ± 1.2 rad), r U(3, 8).
  - Score = `−8·threat − 0.25·dist + 1.5·(dir·escape) + U(0, 0.5)`.
- **Targets** (`_bossPerceive`):
  - The nearest visible crablet within 9 m comes first (radius 0.5).
  - Otherwise, a boss hit sphere, held for U(1.2, 2.7) (decremented 0.2 per perception tick).
  - Shapes are sorted by `(belly −100 | weak and wantsEyes −50 | weak and not wantsEyes +10) + distance`, and the first one in LOS is taken.
  - wantsEyes = weapon is a charger, or `rand < 0.25 + 0.3·fireDiscipline`.
- **Goal** (every U(2.4, 4.4) s, or immediately when the boss becomes stunned):
  - Reach: charger 15, roller 3.2, others clamp(0.7·range, 4.5, 11). Ring radius R = 3.4 + reach (when stunned: 3.4 + min(reach, 6)).
  - Bearing: a flank or the rear, ±U(0.95, 2.85) rad from the boss's facing. When stunned (or 30 % of the time in phase 3) it's the front arc, ±0.65 rad.
  - Each of the 12 candidate points sits at R·U(0.85, 1.15) and is snapped to a nav node within 2.5 m. Score:
    - `−0.08·dist + U(0, 1)`;
    - −6 if threatened;
    - +3 if it has LOS to the boss;
    - −2.5 per bot-mate goal within 4 m.
  - **Rollers**, while the boss isn't stunned: 70 % of the time they instead clean boss ink. They sample 12 points at r U(3, 15) and take the best `enemy − 0.02r` above 0.25.
- **Fire:**
  - The aim error is ×0.8.
  - In range when d < (range + 0.6·targetRadius) × 1.05 (charger × 1.0).
  - Tolerance is `atan2(targetRadius, d)`, with the same hysteresis as turf.
  - Splatlings release at 0.9·chargeRelease.
  - Bomb chance is 0.025 per frame (ink > cost + 10, 5 < d < 13, cooldown U(6, 12)).
  - Specials only when there is no threat: slam at d < 5.5, storm at d < 13 with LOS.
- **Stand-off:** when holding position (not chargers), circle-strafe with a period of U(0.8, 2.2) s and amplitude U(0.35, 0.75); back off 0.6 when closer than 4 m.
- **Ink cleaning:** when not shooting and ink > 15 %, paint ahead if standing in boss ink or if boss ink covers > 20 % of the area 3 m ahead.
- **Ring hop:** jumps when `ringIn < 0.2` (cooldown 0.5), unless this threat rolled a miss.
- **Beam:** when the beam threatens and the bot is on own ink, it dives (squid) and stops firing.

## 3. Boss

### HP and multipliers (boss.js:15-25, bossMode.js:15-22)
- `maxHp = round(18000 · units · hpDiff)`. units = Σ over the squad (human 1.0, bot 0.6); hpDiff is easy 0.75, normal 1, hard 1.3.
  - Offline (1 human + 7 bots, 5.2 units): **93,600** HP on normal, 70,200 easy, 121,680 hard.
- **Damage taken:** ×2.5 on a weak point, ×1.25 while stunned. Per-weapon factors: roller 0.3, slam 0.6, bomb 0.75, everything else 1.
- **Damage dealt:** hazard damage ×dmgDiff (easy 0.7, normal 1, hard 1.2).
- **Pacing:** `paceDiff` (easy 1.25, normal 1, hard 0.85) scales only the cooldowns, never the move durations.
- **Damage rules** (`applyDamage`):
  - Only lands during `playing`; not during `invuln`; not before the boss is visible. Blocked hits show "IMMUNE".
  - `d = min(d, hp)`.
  - Hits of 60+ damage trigger a hurt flinch of strength `clamp(d/160, 0.3, 1)`.
  - Remote hits are clamped to 2000.

### Clock, intro and phases
- The boss clock `bt` starts at intro.
- At bt 1.8 the boss becomes visible and plays the 3.4 s intro set piece. It stays inactive until `playing`; the first move comes after a 2.4 s cooldown.
- **Phases:** HP ≤ 66 % gives phase 2, ≤ 33 % phase 3. A drop straight past both goes directly to 3.
- **Phase change:** queued, then played when the boss is idle (never mid-move): a 1.9 s roar with `invuln` on. Afterwards the cooldown becomes `min(cool, 0.9·pace)`, the crablet cooldown ≤ 2 s (phase 2), and the frenzy cooldown ≤ 3 s (phase 3) (bossBrain.js:74-81).

### Locomotion (bossBrain.js)
- **By phase (1/2/3):**
  - speed 2.9 / 3.3 / 3.8 m/s;
  - turn 1.25 / 1.45 / 1.75 rad/s;
  - preferred distance to its target 10 / 9 / 8 m.
- **Acceleration:** +3 m/s², braking −4 m/s². Speed is scaled by `clamp(1 − |Δyaw|/0.9, 0, 1)`, so it turns before it walks. Waypoints count as reached within 1.1 m.
- **Height:** eased toward the nav floor at rate 5.
- **Stuck:** an invalid pose for more than 0.8 s triggers a new goal.
- **Blocked turn:** it sidles toward the most open of 8 neighbouring points (step 0.55·speed·dt).
- **Walk goal:** re-picked every U(3, 5.5) s from 16 random plan cells. Score:
  - `min(Dw, 6)·0.7 + min(Dv, 4)·0.4 − 0.07·dist + U(0, 1.5) − |dist to target − pref|`;
  - −12 if within 18 m of the squad's pad.
- **Target:** re-picked every U(3, 5.5) s. Candidates are alive squad kids who aren't super-jumping and aren't within barrier + 3 m of a pad.
  - Score = `−0.1·d + 0.004·dmgBy − 1.4·attn + U(0, 1.3)`.
  - `dmgBy` decays as `e^(−dt/8)`. `attn` is ×0.8 per pick, and the chosen kid gets +1.

### Move selection (bossBrain.js:186-213)
- Runs when the cooldown is ≤ 0 and there is a target.
- `d` = distance from the point 2 m in front of the boss to the target. `near` = kids within 10.5 m; `far` = kids beyond 13 m.

| move | weight |
|---|---|
| slam | 3 + 0.6·near if d < 11, else 0.25 |
| barrage | 1.3 + 0.45·far, +1 if d > 12 |
| sweep | 2.1 if 5 < d < 17, else 0.4 |
| charge | 2.2 if a lane exists and d > 5.5; 1.2 if a lane exists; else 0 |
| crablets | 2.4 (phase ≥ 2, cooldown ready, fewer than 3 alive) |
| frenzy | 1.1 + 0.9·near (phase 3, cooldown ready) |

- The previous move's weight is ×0.3. Weighted random; barrage is the fallback.
- **Charge lane:** tries offsets 0, ±0.25, ±0.5, ±0.8, ±1.1, ±1.45, ±1.8 rad from the aim, each needing `turnOk`. It casts ≤ 34 m and needs ≥ 6 m. Score = `0.2·min(L, 22) − 1.6·|off| + (1 if it ends at a wall)`.
- **Facing:**
  - Slam and sweep track the target; charge faces its lane.
  - It starts once |Δ| < 0.16 rad, or (except charge) after 1.2 s with |Δ| < 0.6.
  - It gives up after 2.4 s, or if it can't turn: cooldown 0.3, and the move counts as the last one.
- **Cooldown after a move:** `(COOL + U(0, COOL_RND))·paceDiff`, i.e. 1.05–1.85 / 0.8–1.4 / 0.6–1.05 s by phase.
- **Move-specific cooldowns:** crablets 14·paceDiff s, frenzy 11·paceDiff s.

### Move timings and params
- A move record is `{id, t0, s, d:[tele, act, rec], p}`.
- tele = `max(0.7, base·PACE)`, act and rec = `base·PACE`, with PACE 1 / 0.88 / 0.78 by phase. Values below are phase 1 / 2 / 3.

| move | tele | act | rec |
|---|---|---|---|
| slam | 1.15 / 1.012 / 0.897 | **1.2, fixed** (overrides the 1.9 in MOVES) | 1.0 / 0.88 / 0.78 |
| barrage | 0.85 / 0.748 / 0.70 | last throw + 1.3 + 0.1 (2.18 / 2.44 / 2.96) | 0.8 / 0.704 / 0.624 |
| sweep | 1.15 / 1.012 / 0.897 | 2.1 / 1.848 / 1.638 | 0.9 / 0.792 / 0.702 |
| charge | 1.15 / 1.012 / 0.897 | run time (0.64–2.8 s) | **stun** 4.2 / 3.7 / 3.3 |
| crablets | — / 0.792 / 0.702 | — / 0.704 / 0.624 | — / 0.528 / 0.468 |
| frenzy | 0.936 (phase 3 only) | 2.34 | 1.326, dizzy |

- **Slam:**
  - Impact point 4.3 m ahead.
  - Shockwave rings start at tele-end +[0] (phase 1), +[0, 0.9] (phase 2) or +[0, 0.6] (phase 3) s.
- **Barrage:**
  - 4 / 5 / 7 barrels. The docs say 3–6; code wins.
  - Targets are sorted farthest-first with ±3 m of random jitter, and every kid gets one barrel before anyone gets two.
  - Each aims at `pos + vel·0.3`; extra barrels land 3–5.5 m off.
  - Water or pad landings retarget to the kid's exact position; if that is also invalid, the barrel is skipped.
  - Throws happen at tele + i·0.26 s from a point 0.6 m behind centre, +5.4 m up. The arc peaks at `5 + 0.35·dist` above the launch point.
- **Sweep:**
  - The nozzle origin is 3.3 m ahead, at y + 2.3.
  - The fan spans 1.9 / 2.2 / 2.5 rad, centred on the target, in a random direction; the beam angle eases with smoothstep over the act.
  - The body leans halfway toward the beam.
- **Charge:**
  - Speed 13 / 14.5 / 16 m/s, reached over a 0.35 s linear ramp.
  - `p.stun = 1` is always set, so **every** charge ends stunned. The animation shows a bonk only when the lane ended at a wall; otherwise a daze.
- **Crablets:** 3 (5 in phase 3), spawned when the act begins, 3.6 m behind the boss and spaced 1.1 m apart.
- **Frenzy:** spins at 4.2 rad/s with 0.4 s ease in/out, but only if wallClear ≥ 5 and floorClear ≥ 3.9.

### Hazards: geometry and damage (bossHazards.js:119-195)
- Each hazard is a pure function of the move record and `bt`. Every damage value below is ×dmgDiff.
- **Slam impact:** 48 damage, radius 3.3 + 0.35, only for kids with y < p.y + 2.
- **Slam rings:**
  - Radius = 2.4 + 9.5·(t − ringStart), up to 19 m.
  - The hit test uses the swept band between last frame's and this frame's radius, ± (0.55 + 0.25).
  - Only hits when the feet are within p.y − 0.8 … p.y + 0.5, so a hop clears it.
  - 32 damage per ring. Rings are clipped by a floor-reach table: 96 headings, 0.35 m steps, stopping at walls, drops and pads.
- **Barrel:** 52 damage, radius 2.4 + 0.35, |dy| < 2.2, landing 1.3 s after the throw.
- **Sweep beam:**
  - 170 DPS, only during the act, and never to kids submerged in own ink.
  - Hits when along ∈ (1.5, len + 0.4), lateral < 0.95 + PLAYER.radius, y < p.y + 2.4, with LOS from the nozzle.
  - len is a raycast of up to 17 m from y + 1.0, cached per 1/90 rad.
- **Charge body:**
  - The body is two circles (z +2.3 r 2.5, z −1.8 r 2.6), each + 0.35, for kids with y < p.y + 3.5.
  - 55 damage, once per charge.
  - Knockback: 9 m/s sideways away from the lane, 5 m/s forward, and vy 7.
- **Frenzy:** 52 DPS within 8.8 m, for kids with y < p.y + 3, with LOS from the centre + 1.6.
- **Crablet burst:** 40 damage within 2.1 m, |dy| < 1.6.
- **Hit bookkeeping:** one-shot hits are keyed `t0|kind|index|actor`.
- **Spawn-pad safety:** kids within barrier + 0.6 of a pad are immune to every hazard.
- **Server-side boss ink** (paint, :233-289):
  - Slam: an r 2.8 splat plus 7 × r 1.3 at 2.6 m.
  - Rings: every 2.2 m of growth, `round(r·1.4)` splats of r 0.75.
  - Barrel: r 2.2 plus 4 × r 1.0 at 1.8 m.
  - Sweep: every 0.06 s, r 1.05 at the beam end.
  - Charge: every 0.09 s, r 1.0 alternating ±1.3 m.
  - Frenzy: every 0.07 s, 2 × r 0.9.
  - Nothing is painted within 0.3 m of a pad.
- **`threat()` for bots** (:294-349):
  - slam: before tele-end + 0.1, within 4.5 m. Also reports `ringIn = (d − 0.55 − r)/9.5` whenever that falls within the look-ahead horizon.
  - barrels: from 0.6 s before the throw to landing, within 3.4 m.
  - sweep: the rest of the fan (±0.2 rad) within 18.5 m. Escape = the boss's backward vector.
  - charge lane: along ∈ (s − 3, L + 5), |lat| < 3.6. Escape is sideways.
  - frenzy: within 10.8 m.

### Crablets (bossBrain.js:330-375)
- 30 hp; each hit is applied raw (no multipliers). Lifetime 12 s. Speed 4.4 / 4.4 / 5.2 m/s by phase.
- Hit sphere r 0.55, centred at +0.35.
- **Targeting:** retargets every 0.4 s to the nearest kid within 30 m who isn't within 0.5 m of a pad.
- **Bursting:**
  - Within 1.05 m of the target (|dy| < 1.3): a hurting burst in boss ink (r 1.7 splat).
  - Lifetime expires: the same hurting burst.
  - Killed: harmless, and paints an r 1.3 splat in squad ink.
- **Movement:** tries heading offsets 0, ±0.5, ±1.0, ±1.6. Rejects steps within 0.8 m of a pad, over water (floor ≤ waterY + 0.3), off drops of more than 1.4 m, or into geometry.
- When the boss dies, every crablet pops harmlessly.

### Stun and weak points (bossModel.js:14-18, 103-109)
- `stunned` = the current move has `p.stun` and is in its rec phase. That means the charge's rec (4.2 / 3.7 / 3.3 s) and the frenzy's rec.
- **Hit spheres** (radius):

| sphere | radius | weak point |
|---|---|---|
| shellF, shellR | 1.8 | no |
| body | 1.05 | no |
| clawL | 0.85 | no |
| clawR | 0.55 | no |
| eyeL, eyeR | 0.4 | yes, always active |
| belly | 0.8 | yes, when stunned, in phase 3, or while the belly animation channel > 0.5 |
| crackL, crackR | 0.7 | yes, when the phase-3 tear flaps are open > 0.5 |

- Every sphere is inactive while the boss is dead or still underground.
- Weak spheres win overlaps when they are within 0.02 of the segment in front.
- Splash damage only tests body spheres (so it never crits) and is blocked by cover.
- The boss pushes kids out of three floor circles (radius + 0.75) while they're below boss.y + 4.2.

### Arena restrictions (bossNav.js)
- **Grid:** 0.5 m. The main floor is the most common ground height (0.25 m bins); anything ≤ 1.35 m tall is stepped over.
- **Cell kinds:**
  - wall: solid at +1.45, 2.6, 3.8 or 5.2 m above the floor;
  - drop: ground < floor − 0.55;
  - pad: within barrier + 3.5 m (squad pad) or + 1.0 m (other pad).
- **Clearance fields:** distance to walls (Dw) and distance to drops/pads/the grid edge (Dv), brute-forced within 7 m.
- **Plannable cells:** Dw ≥ 2.9 and Dv ≥ 1.8. Only one component is kept, scored `size·(0.4 + dist from squad pad / stage diagonal)`.
- **Pose checks:**
  - `poseOk`: the claw/leg circles (z +2.3 r 2.5, z −1.8 r 2.6) need Dw ≥ r, and the body circles (z 2.2 r 1.45, z 0 r 1.5, z −2.3 r 1.45) need Dv ≥ r.
  - `turnOk`: the wall circles, plus Dv ≥ 1.5 at the centre.
- **A\*:**
  - 8-neighbour, cost × `(1 + 0.1·max(0, 5 − Dw) + 0.15·max(0, 3 − Dv))`.
  - Capped at 40k iterations, then string-pulled.
- **Spawn point:** maximises `1.5·min(Dw, 6) + min(Dv, 5) − 0.25·dist(to the centroid)`. It faces the squad pad.

### Defeat, timeout and results
- **Defeat:** hazards fizzle (barrels in the air burst harmlessly), `killT` = elapsed time, and the killer gets `stats.bossKill = 1`. The match moves to finish, then results 5.2 s later.
- **Timeout:** the current move is cleared, hazards fizzle, and results come 3.2 s later.
- **Result:** `{mode:'boss', winner: win ? 0 : 1, coverage, boss:{name, win, time (to 0.1 s), hp, maxHp, phase}}`.

### Where the docs and code differ
- Every charge stuns, not only wall hits.
- Barrage throws 4 / 5 / 7 barrels, not 3–6.
- Slam's act is fixed at 1.2 s.
- bossAnim's fallback durations (charge act 1.5, barrage act 2.0) apply only when no durations are passed in.

## 4. Boss visual and animation summary (for Blender)

### Overall build
- A hermit crab wearing a 20 ft ISO container: half-extents 3.03 × 1.22 × 1.3 m, centred at (0, 3.0, −1.3), pitched 0.12 rad nose-down.
- Feet at y 0, facing +Z. +X is the boss's left, which is the crusher side.
- About 6 m tall to the mast, about 10 m long, about 8 m across the feet.
- One skeleton of about 100 bones and 5 skinned meshes:
  - steel (double-sided);
  - carapace;
  - flesh;
  - eyes;
  - junk (double-sided).
- Triangle budgets: 31k (low) up to 86k (ultra).

### Key positions (model space)
- Body pivot (0, 2.1, 0.7); head (0, 2.25, 1.55).
- Carapace ellipsoid 1.06 × 0.56 × 1.0 at (0, 2.3, 2.3), with rostrum, 5 lateral spines per side and brow teeth.
- **Eye stalks:** (±0.38, 2.82, 2.9) → (±0.52, 3.24, 3.02) → eye at (±0.64, 3.64, 3.1). Eye radius 0.28, scaled (1, 1.18, 1.05).
- Antennae run from (±0.17, 2.61, 3.17) to (±2.0, 3.0, 6.0) as 4-bone whips.
- **Nozzle:** a brass ink-cannon on a fleshy siphon, from (0, 2.0, 3.36) to the tip at (0, 2.0, 4.2). Mouth (0, 1.66, 3.14), with mandible plates.
- **Belly:** 4 soft segments from z 2.4 to 1.22, about 0.7 m wide.
- **Crusher (left):** shoulder (0.84, 1.81, 2.62) → elbow (1.9, 1.25, 3.3) → wrist (2.02, 1.05, 4.3). Palm 0.46 × 0.58 × 0.74, with molars, a saw ridge and barnacles.
- **Pincer (right):** shoulder (−0.84, 1.85, 2.62) → elbow (−1.75, 1.7, 3.35) → wrist (−1.8, 1.6, 4.3). Palm 0.28 × 0.36 × 0.56.
- **Legs:** 3 per side, each with 4 bones (coxa, merus, tibia, dactyl).
  - Feet at (±3.05, 0, 3.55), (±4.0, 0, 0.3) and (±3.8, 0, −3.45).
  - Segment lengths 1.8/1.85, 2.1/2.1 and 2.15/2.2; dactyl 0.74.
  - The rear two legs per side pass through torn holes in the container walls.

### Container dressing
- Corrugated walls (0.28 m period, 5 cm deep).
- 3 roof hatches: two barrel hatches hinged on their outer edges, plus a rear brood hatch. Four ink barrels sit under them.
- Doors: the left leaf is folded flat against the side; the right one hangs open about 115°.
- Ratchet straps, a mast with a red nav lamp (blinks at 0.8 Hz), and a torn red pennant with a white claw roundel.
- A roof crate, a rope coil, a draped chain, a tyre fender, a buoy, an anchor on a chain, a life ring, 6 kelp strands and barnacles.
- Phase-3 tear flaps on both side walls.
- **Stencils:**
  - "DEEPTIDE / CARGO LINES" with a whale-fluke roundel;
  - "DPTU 470331 6 / 22G1";
  - an ochre "LIVE CARGO" diamond;
  - a red sprayed "DO NOT FEED".

### Colours (approximate sRGB, converted from the linear shader values)

| surface | colour |
|---|---|
| container paint | #388B84, fading to #7CB5AC |
| frame | #295957 |
| rust | #864927 |
| carapace top → mid → underside | #591929 → #BC4238 → #EFCBA6 |
| lacquered tips | #241922 |
| leg bands | #E5AD95 |
| flesh | #DFAAA6 to #8B4B73 |
| brass | #BC9345 |

- The boss's ink colour (team 1) is used for wall drips, dipped feet, crusher veins, the cannon bore and barrels.
- The weak colour (team 0) is used for the eyes, belly and cracks.

### Visual states
- Hit: white rim flash.
- Slam telegraph: crusher veins glow.
- Sweep: the cannon glows.
- Phase ≥ 2: glowing fracture lines.
- Phase 3: red enrage tint, steam vents, tear flaps blown open, glowing abdomen and belly, and faster breathing (1.55 → 1.95 rad/s).
- Eyes: vertical slit normally; spiral when stunned; an X after death.

### Animation clips (bossAnim.js)
- **Locomotion:** a tripod gait ({L0, L2, R1} alternating with {L1, R0, R2}).
  - Duty 0.42 walking, 0.52 galloping.
  - Stride `lerp(1.5, 2.8, v/5)`, or 2.6–4.6 when galloping.
  - Cadence 0.9–2.4 Hz (3.4 galloping).
  - Step arc 0.32 + 0.08·v (0.7 galloping).
  - Feet are world-planted with 3-segment IK. Body bob, sway and turn-lean; idle claw clacks.
- **Moves** (each has tele, act and rec):
  - slam: raise, tremble, then a downswing that lands exactly at the act start; the claw re-raises between rings.
  - barrage: squat and lid rattle, then lids pop alternately per barrel.
  - sweep: brace, then the nozzle tracks the beam, then a head-shake "cough".
  - charge: crouch while the front-left leg paws the ground, then gallop, then skid or bonk.
  - crablets: rear squat, then the brood hatch flips open and shakes them out.
  - frenzy: coil, then spin, then unwind.
- **stun:** optional 0.34 s bonk, then collapse nose-up with the belly out, spiral eyes and a sway. **recover:** 1.0 s.
- **roar** (1.9 s): claws up between 0.35 and 0.72, roar event at 0.38 s.
- **intro** (3.4 s): starts at −6.5 m, bursts up at 0.5 s, lands at 1.08 s, dog-shakes from 1.2 to 2.05 s, and roars from 2.05 to 2.95 s.
- **dead** (6 s): stagger, collapse at 1.4 s, ink geyser at 1.9 s, hatches blow open, twitching.
- **Additive layers:**
  - hurt flinch;
  - shell rattle and lag;
  - eye jiggle;
  - door swing;
  - verlet junk: tyre, buoy, anchor, chains, kelp, flag, antennae.
- **Cross-fades:** 0.2 s default; 0.07 into an act; 0.08 into a stun; 0.12 into death; intro is instant.
- **Crablet** (about 0.6 m across):
  - Build: a teal lid shell, a bigger left claw, 6 legs and glowing eyes.
  - Motion: tumbles in over 0.55 s, lands with a squash between 0.5 and 0.8 s, then walks on alternating tripods.
  - Pop: swells to 1.45× over 0.14 s with a flash, bursts, and is removed after 1.2 s.

### HUD and audio
- **Boss bar:**
  - Notches at 2/3 and 1/3.
  - White damage-chip trail: holds 0.6 s, then drains at `max(0.2, 2.2·gap)` per second.
  - A shield icon for 1.8 s after a phase change.
  - An "OPEN!" stun meter.
- **Move callouts:** pinned above the shell, hidden after 3.2 s, and kept clear of the crosshair.
- **Damage numbers:** combos merge within 0.45 s. CRIT! and IMMUNE pops.
- **Banners:** "PHASE 2! Crablets incoming" and "SHELL CRACKED! … hit the glowing belly!".
- **Endings:** SUNK! or "TIME'S UP!" with "HULLBREAKER GOT AWAY…".
- **Music:** one track per phase (boss → boss_2 → boss_3).
- **Sound cues:**
  - per move phase: tele, slam, whistle and barrel, cannon charge and a sweep loop, a gallop loop, chitter, a frenzy loop;
  - crash plus a dizzy loop on stun;
  - defeat, then "sunk" 1.35 s later;
  - footsteps rate-limited to 60 ms.

## 5. Roblox port notes

### What maps directly
- **Match:** a server `MatchService` stepped on Heartbeat.
  - Replicate the state, `StateEndsAt` and `MatchEndsAt` (from `workspace:GetServerTimeNow()`) as attributes.
  - Clients derive the clock, the one-minute banner and the 10…1 countdown locally. Drop pause.
- **Judge:** the server's authoritative paint grid keeps coverage counts incrementally, exactly like paint.js. Send `{coverage, winner, tie}`; clients play the 5.1 s reveal while the server waits about 5.2 s.
- **XP:** compute it for **every** human on the server, from server-side stats, into a DataStore with session locking.
- **Rematch and quit:** results for 12 s → vote to rematch with the same options, or go back to the lobby. "Home" becomes a TeleportService trip to the hub.
- **Bots:** server-owned NPC models (`SetNetworkOwner(nil)`) driven through the same intent interface as players. With Humanoids, that's `Humanoid:Move(intent.move)`, Jump, WalkSpeed per form, and facing from aimYaw through AlignOrientation. Server weapons fire along the bot's aim ray.
  - The brains port 1:1: plain timers, `Random.new()`, the spring and the scoring.
  - Run them at a fixed 60 Hz step, or convert the per-frame probabilities to rates.
- **Boss moves:** keep the deterministic move-record timeline. Send each `{id, t0, d, p}` over a reliable RemoteEvent.
  - Clients rebuild telegraphs, rings, beams, the charge path and animation timing from it.
  - The server applies damage and paint using the same pure functions.
  - The boss's 20 Hz snapshot format (boss.js:421-431) is a ready template for an UnreliableRemoteEvent.
  - Seed the boss RNG (`Random.new(seed)`).
- **Remove entirely:** host migration and follower paths (`adopt`, `handoff`, `_follow`, `remoteHit` relays, the netmatch state relays).

### Navigation: port the custom grids, not PathfindingService
- Bots need synchronous `nearest()`, edge types, per-team zone blocking, random node sampling for goal scoring, and a look-ahead string-pull. `ComputeAsync` yields and offers none of those.
- The boss's 9 m footprint with turning constraints can't be expressed in AgentParameters.
- **Plan:** bake both `NavGraph` (1 m) and `BossNav` (0.5 m) in Studio with raycasts and `GetPartBoundsInBox`, then save them to a ModuleScript or buffer. Run A* in `--!native` Luau.
- PathfindingService is at best a fallback: a PathfindingModifier label per spawn zone costed `math.huge` for the other team, and jump waypoints mapped to `intent.jump`.

### Animating the boss
- Run AnimationController + Animator on a **client-local** visual model.
- Author the clips at phase-1 durations. Play them with `AdjustSpeed(authored/actual)` and `TimePosition` taken from server time, because PACE shrinks the durations in phases 2 and 3.
- Plant feet with IKControl per leg, porting `_gait` (verify IKControl's Bone support; otherwise use a Motor6D rig).
- Run the verlet junk and eye jiggle as client-side Bone updates in RenderStepped.
- Keep each MeshPart under 20k triangles, splitting a material mesh if needed.
- Clients interpolate the root between snapshots about 100 ms behind; charge and frenzy motion can be computed exactly from the move record.

### Hard parts and Roblox-native substitutes
- **Custom shaders:**
  - Bake the rust, stencils and wear into SurfaceAppearance.
  - Dynamic glows (veins, bore, belly, cracks) become Neon overlay MeshParts with tweened transparency.
  - Hit flash is a Highlight.
  - Eye modes are three eye meshes (slit, spiral, X) toggled by transparency.
- **Floor-clipped rings and fans:** pooled wedge parts or an EditableMesh, clipped by the 96-heading reach table (the server can send it inside the move record).
- **Charge lane:** a flat part with a scrolling Texture.
- **Sweep beam:** a Beam instance.
- **Ink blobs and steam:** ParticleEmitters.
- **Victim-side hazard fairness:** player characters are client-owned, so the server sees their positions late.
  - Keep a position, grounded and submerged history of about 0.25 s per player.
  - Resolve ring hops, beam dives and edge cases in the victim's favour: if any sample in the window is clear, it's not a hit.
  - Bots are evaluated exactly.
- **Boss hit spheres:** don't rely on the server evaluating skinned-bone poses.
  - The server estimates sockets from the root CFrame, rest offsets and simple per-clip offset tracks.
  - Client shots report `{target, socket, damage, weak}`.
  - The server validates: the socket is active, the point is within r + tolerance of its estimate, the per-weapon DPS cap, and the original 2000 per-hit clamp.
- **LOS checks:** `workspace:Raycast` with an Include list of static map geometry only.
- **Bot paint queries:** `regionStats` needs a fast server paint grid: per-face buffers, sampling every second cell, ±2.5 m height filter.

### Bot cost and Parallel Luau
- **Main costs:** perception LOS rays and boss-shape LOS every 0.12–0.25 s; look-ahead (up to 6 nodes × 3 rays + ground probes) every 0.1 s; per-frame edge-guard and `_nearWater` probes; `threat()` per frame.
- Eight bots come to a few hundred raycasts per second, which is fine serially if think timers stay staggered.
- If you host many rooms per server, put bot brains in Actors: `task.desynchronize` for raycasts and scoring (reading a SharedTable or buffer paint grid), then `task.synchronize` to write intents and spawn projectiles.

### Server/client split
- **Server:**
  - match state and clock;
  - team setup and respawns;
  - PaintService (grid, coverage, regionStats);
  - BotService;
  - BossService (brain, BossNav, moves, crablets, hazard damage and paint, HP/phases, damage validation);
  - judge;
  - XP.
- **Client:**
  - HUD, banners and countdowns;
  - intro cinematics (turf 3.6 s; boss 1.9 + 3.0 + 2.1 s);
  - judge reveal and results screen;
  - the boss visual model, animation and telegraphs (from move records);
  - boss HUD and audio;
  - hit numbers.
