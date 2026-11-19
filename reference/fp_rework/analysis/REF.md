# Reference videos — measured (fp-ref-analysis, 2026-10-20)

> **Status: DONE (pass 2).** Numbers are **measured** from per-frame colour masks, template / feature tracking, phase
> correlation and vanishing-point geometry unless marked *est.* Units: **% of frame width (W) / height (H)**, seconds,
> degrees. Screen coords: x from the left, y from the top, 0..1. Per-frame curves: `analysis/data/` (§9).
> Stills for the plan page: `analysis/stills/` + `index.json` (14 files). Recommendations: `notes/fp-ref-analysis.md`.

## ★ The 10 numbers that matter most

| # | What | Value | Source |
|---|---|---|---|
| 1 | FOV | **v1 ≈ 73° vertical (≈ 105° h)** — Roblox default 70° class · **RIVALS ≈ 80° v / 109° h** | §2 |
| 2 | Gun at rest | big guns fill the **bottom-right ~40 % W × 50 % H**, barrel tip **~10–12 % W right / 4–6 % H below** the crosshair, turned in toward it | §1 |
| 3 | Idle / walk bob | **tiny**: v1 ±0.35 % H at **2 Hz**, no camera bob; RIVALS idle ±0.6 % H; neither game bobs the camera | §3 |
| 4 | Turn sway lag | gun trails camera turns by **≈ 0.13–0.20 s** (v1), settles with no visible overshoot | §3 |
| 5 | Recoil (heavy shot) | **snap in 1 frame**, peak at 33 ms: muzzle up **7.7 % H** + toward centre 2.8 % W + pulled back (gun looks ~10–15 % bigger), hold 50 ms, home by **0.22 s** (≈ critically damped ω 32–37 rad/s) | §5.1 |
| 6 | Run pose (RIVALS) | moving fast drops the gun to the **bottom-left, turned sideways**; enter **0.10–0.27 s**, back to ready **0.03–0.15 s** (snaps back on fire) | §4.6 |
| 7 | Slide (RIVALS) | camera to **≈ half eye height**; **crosshair + gun tilt 20° clockwise on screen, but the world only ≈ 4°** (camera leans right a little) — held for the slide (0.88 s), eased back in **≈ 0.12–0.22 s** | §4.2 |
| 8 | Speed lines | white radial wedges in the **outer 60 %** of the screen, **on 0.70 s** only at grapple top speed, switch on/off within a frame, pattern re-randomised every **0.05–0.12 s** | §4.3 |
| 9 | Crosshair spread (RIVALS brackets) | **±3.7 % W** still → 4.6–5.1 walking → 7.7 slide start → **9.6–9.8 % W in the air (cap)**; grows in 1 frame, shrinks in **≈ 0.3 s** | §6 |
| 10 | Sniper ADS | gun swings to the eye in **0.12 s** (0.17 s with its lead-in), 1 frame hidden, **black scope overlay snaps on** (no fade): clear circle **≈ 93 % H** wide (52.6 % W), thin cross + thick outer posts; follow-up shots **0.55–0.70 s** apart | §5.3 |

---

## 0. The recordings

| | ref1_fp.mov (water-gun game) | ref2_movement.mov (RIVALS) |
|---|---|---|
| Size | 2940×1670 (1.76:1) | 2830×1684 (1.68:1) |
| Frames | 835 decoded, clean **60 fps** (dt 16.7 ms), every frame unique while moving | 822 decoded on a 60 fps clock but **stuttery**: 15–30 *unique* frames/s, stalls up to 0.57 s (t = 0.13), 0.35 s (11.65) |
| Crosshair centre | (0.500, 0.492) — 0.8 % H above frame centre | (0.491, 0.469) — the capture is off-centre; all v2 offsets below are from this point |
| Edits | **two hard cuts**: 6.90 s (pistol → sniper, money $696 → $0) and 10.25 s (scope → NPC dialogue); no ADS-exit or swap animation in v1 | continuous |
| Timing precision | ±17 ms | ±35–60 ms (use v2 for shapes/poses, v1 for timing curves) |

**Timeline v1:** 0–3.5 Water Blaster (two shots 1.00 / 2.57 s) · 3.6–6.9 Water Pistol, launched into the air at ~4.1 s, lands ~5.7 s · cut · 6.92–7.17 Water Sniper at hip · 7.17–7.35 ADS raise · 7.367–10.23 scoped, shots at ~8.20 / 8.75 / 9.42 / 10.00 · cut · 10.25–14 NPC dialogue with the pistol (viewmodel frozen from 11.1 s).
**Timeline v2:** 0–4.0 Grappler idle, looking up · 4.02 claw fired · 4.6 attached, pulled · 4.80–5.48 speed lines · ~5.9 released, claw re-seated · 6–9.3 land + walk · 9.32 swap → Distortion (ready 10.72) · 12.13 first Distortion field · 12.4–16.5 strafe / run / fire · 16.88–17.77 **slide** · 17.78 jump out · 18.82–19.05 2nd slide (short) · 19.5–19.8 jump up onto a ledge · 20–23 run, jump, stop.

## 1. Viewmodel at rest (placement, size, angle, arms)
**v1 — one blocky Roblox arm (dark charcoal sleeve block, no hand/fingers modelled, no second arm).** No glove.

| Gun (hotbar name) | Gun occupies | Front tip / scope | Angle | Arm |
|---|---|---|---|---|
| Water Blaster (slot 4, tank on top) | x 0.58–1.0, y 0.50–1.0 (≈ 42 % W × 50 % H, runs off the bottom-right corner) | barrel tip (green ring) ≈ (0.62, 0.53) → **12 % W right, 4 % H below** the crosshair | barrel axis runs from the bottom-right corner up toward the crosshair, ≈ 40° above horizontal on screen; yaw-in *est.* 10–15° (side face visible) | block under the grip, x 0.57–0.65, y 0.75–1.0 |
| Water Pistol (slot 1) | x 0.80–0.93, y 0.42–0.80 (≈ 13 % W × 38 % H) | top of gun ≈ (0.84, 0.44); lime ammo window centre (0.81, 0.69) | upright, seen almost straight from behind (back plate + window toward the camera), yaw-in a few ° | block below, x 0.83–0.92, y 0.75–1.0 |
| Water Sniper (slot 3) | x 0.55–1.0, y 0.40–1.0 | scope ring ≈ (0.68, 0.47) | like the Blaster, slightly higher | block x 0.52–0.62, y 0.75–1.0 |

**v2 — RIVALS: the avatar's own skin forearm(s), black glove only on the Grappler hand.**

| Gun | Placement | Notes |
|---|---|---|
| Grappler (claw launcher) | one hand from the bottom centre-right, x 0.50–0.70, y 0.50–1.0; claw head ≈ (0.53, 0.55) when aiming up | while pulled on the rope the hand drops to the bottom-right corner (x 0.55–0.72, y 0.78–1.0) and points at the anchor |
| Distortion — **ready pose** | gun centroid (0.62–0.65, 0.70–0.74); barrel tip ≈ (0.53, 0.55) → **4 % W right, 8 % H below** the crosshair; forearm skin x 0.42–0.60, y 0.75–1.0 | one forearm visible, reaching up to the gun from the bottom centre (the other hand is off-screen); the gun is big and chunky, ~35 % W × 45 % H |
| Distortion — **run pose** | centroid (0.33–0.44, 0.84–0.91); gun lies across the bottom-left, barrel pointing right, ~+4…+13° on screen; no arm visible | see §4.6 |

## 2. FOV (vanishing points of orthogonal floor lines)
- **v1** (t 0.75, floor plot grid): VPs (1225, 433) and (≈7300, 460) px in the 2940×1670 frame → f ≈ 1130 px →
  **vertical ≈ 73°, horizontal ≈ 105°**. Range 70–80° v (the far VP is uncertain) → treat as Roblox's default 70° v.
  Camera pitch at that moment ≈ 19° down.
- **v2** (t 22.5, floor tiles + wall base): VPs (1106, 642) and (4859, 647) in 2830×1684 → f ≈ 1012 px →
  **vertical ≈ 80°, horizontal ≈ 109°**; a second method (tile diagonals) gives f ≈ 994 → 80.5° v. **RIVALS ≈ 80° ± 5° v.**
- Neither video zooms the FOV for sprint/slide/grapple that I could detect (speed lines do the "speed" job instead).
  The sniper scope magnifies inside the circle only (§5.3).

## 3. Idle, walk bob, sway
- **v1 idle/walk** (pistol, 10.3–11.05 s, approaching the NPC): vertical oscillation **±0.35 % H at 2.0 Hz** (period 0.5 s),
  with a pitch wobble (the ammo window's visible area swings ±15 %) — the gun tips forward/back, it does not slide sideways
  (x range 0.09 % W). **No camera bob** (background flow is flat). From 11.1 s the viewmodel is frozen (dialogue).
- **v1 Blaster** (0–3.5 s, small strafes/turns): centroid moves within 1.4–1.7 % H, front edge within 2–3 % W.
- **v1 Pistol while airborne / turning** (3.6–6.9 s): whole range **±1 % W, ±1.2 % H** (green-window track, 60 fps).
  Correlating gun x with the camera's yaw rate: the gun **drifts opposite to the turn and lags ≈ 0.13–0.20 s**
  (corr peaks +0.38/+0.40 at 133–200 ms). No overshoot visible.
- **RIVALS idle** (Distortion, 14.85–16.0 s, crosshair at rest): drift ±0.3 % W, ±0.6 % H, slow (≈ 0.3–0.5 Hz).
  Grappler 0–4 s: similar slow sway, no measurable bob. **RIVALS shows no rhythmic walk bob** in this capture (frame rate
  too uneven to see a ≤ 0.5 % bob); its motion comes from *pose changes* (ready ↔ run, slide cant) and sway, not bob.
- **Camera roll from strafing / turning: none measurable in either ref.** Per-frame world roll from near-vertical edges
  in the centre band (`data/v1_world_roll.csv`, `v2_world_roll.csv`; method noise ≈ ±2°, validated by the slide's
  constant −4°): outside slides roll stays within **±2°** (v1 IQR −0.3…+1.5°, v2 −1.0…+2.4°) with **no plateaus during
  sideways movement**, and it does **not follow the turn rate**: fitted slope **+0.8° (v1) / −0.3° (v2) per 100°/s of
  yaw**, correlation +0.15 / −0.05, even at 60–100°/s turns. → a strafe lean, if any, is ≤ 1–2°; a turn roll is ≈ 0°.

## 4. Movement moments
### 4.1 Jump / launch / landing (v1, Water Pistol)
- Take-off (~4.05 s): gun moves **up-left 1.4 % W / 2.2 % H in 0.15 s**, then returns over ~0.25 s (it *rises* with the
  launch rather than lagging down). Airborne 4.3–5.7 s: slow ±1 % H swings (follow camera pitch, period ≈ 0.6 s).
- Landing (~5.7 s): no visible dip/squash of the gun beyond the normal ±1 % H swing. Camera: no landing dip visible.
  → v1 jump feel is **calm**; nothing to copy beyond "gun follows the body with ~0.15 s lag".
### 4.2 RIVALS slide (16.88–17.77 s; a short second one 18.82–19.05 s)
- **Start: ≤ 1 captured frame (≤ 0.05 s)** — the camera drops, and two tilts start at once, both held constant for the
  whole slide (0.88 s):
  - **crosshair group + gun: +20.0° clockwise on screen** (exact: the bracket pair's angle);
  - **world: ≈ −4° (−3.9…−4.6°)** — i.e. the *camera* only rolls ≈ 4° to the right; the world stays almost level.
  (Checked 2026-10-20 with plumb lines + a per-frame vertical-edge fit, `data/v2_world_roll.csv`. My first pass said
  "the whole picture tilts 20°" — **wrong**: only the HUD crosshair and the viewmodel tilt 20°.)
- Camera height: trash-can parallax puts the eye at **≈ 50–55 % of standing eye height** during the slide
  (*est.* −2 to −2.5 studs for a 5-stud avatar).
- Gun: goes to a **canted ready pose** — on screen its axis is +37…+45° vs +16…+26° normal (≈ +20° clockwise, the same
  as the crosshair), more upright and centred under the crosshair, forearm visible, barrel near the crosshair. So RIVALS
  sells a strong lean on the **viewmodel + crosshair** and keeps the **world nearly level**.
- End (17.77): the crosshair/gun tilt eases back **18 → 0° in ≈ 0.22 s** (≈ ×0.78 per 16.7 ms → first-order τ ≈ 0.07 s);
  the world roll returns −4 → 0° in ≈ 0.12 s (17.78–17.90); camera rises;
  here the player jumps out of the slide (crosshair spread jumps to the air cap).
- Crosshair spread during the slide: **7.7 % W at the start, decays to 5.2 % by the end** (slide speed bleeding off).
### 4.3 RIVALS Grapple (4.02–5.9 s)
- **Launch (4.02):** claw flies along the crosshair with a **coiled corkscrew black rope**; launcher kicks a little.
- **Attached → pulled (4.6):** hand points at the anchor; rope = thin straight black line from the launcher to the anchor.
- **Speed lines 4.80–5.48 s (0.70 s)**: ≈ 10–14 white wedges radiating from the screen centre; they start at
  **~40–45 % of the half-diagonal** and run off the screen edge (visible length ≈ 25–35 % W); **≈ 0.5 % W thick at the
  outer end, tapering to a point inward, opaque white fading toward the inner tip**. Full on within one frame,
  **pattern re-drawn every 0.05–0.12 s**, all gone within one frame at 5.50 (while still on the rope → speed threshold).
- **Camera roll** while swinging (5.0–5.3): strong, *est.* **15–30°** from the slope of level beams (no horizon in view).
- Hand/gun during the pull: dropped to the bottom-right corner, partly off screen (5.0–5.5); claw back on at ~5.9 and the
  launcher returns to the centre-right ready pose.
- Speed: very fast — the whole rope trip is ≈ 1.3 s (4.6 → 5.9) over what looks like 30–60 studs (*est.*).
### 4.4 Ledge jump "vault" (19.5–19.8 s)
- 19.53: facing a wall close, gun in ready pose pointing up (tilt 13° from the slide ending).
- 19.65: gun drops to the run pose; 19.73: the wall top passes below the view; 19.82: over/on top. Camera climbs a wall's
  height in **≈ 0.25–0.3 s**. Crosshair at the air cap (9.8 % W). Looks like a jump onto a ledge, not a scripted vault.
### 4.5 Weapon swap (v2, Grappler → Distortion)

| Phase | Time | Path |
|---|---|---|
| Lower old | 9.25–9.42 (≈ 0.15 s) | Grappler drops straight down-right off screen |
| Empty | 9.42–9.50 (≈ 0.08 s) | no gun; crosshair already switched to the new brackets at 9.42 |
| Raise new | 9.52–9.58 (**≈ 0.07 s**) | Distortion rises fast from the bottom centre-right, barrel first |
| Show pose | 9.6–10.55 (≈ 0.95 s) | held side-on (barrel pointing left, ~70° yaw), forearm visible — an equip "show-off" pose |
| Turn to ready | 10.55–10.72 (≈ 0.17 s) | rotates to point at the crosshair |
→ the usable part is **lower 0.15 + raise 0.07–0.1 s**; the 1 s show pose is RIVALS flavour.
### 4.6 RIVALS run pose ↔ ready pose (measured transitions)

| Switch | Times (s) | Duration |
|---|---|---|
| ready → run | 12.38→12.63, 16.47→16.73, 17.77→17.87, 21.43→21.55, 13.82→13.90 | **0.10–0.27 s**, ease-in-out (half-way at the middle) |
| run → ready | 13.55→13.63 (fire), 14.58→14.62, 16.85→16.88 (slide), 18.82→18.85 (slide), 21.33→21.43, 22.30→22.45 | **0.03–0.15 s** (fast; snaps on fire / slide / stop) |

## 5. Firing per weapon
### 5.1 v1 Water Blaster (60 fps; shots at 1.000 and 2.567 s) — data `v1_blaster_recoil_curve.json`
- **Rate:** single heavy shots, 1.57 s apart (not automatic).
- **Recoil:** onset 1 frame (17 ms), peak 33 ms: front edge **+7.7 % H up, 2.8 % W toward centre**; back of the gun only
  ~2 % H → mostly a **muzzle-up pitch (*est.* 4–6°)** plus a pull back toward the camera (silhouette area +30 %, part of it
  newly visible above the frame bottom). **Hold 50 ms**, then a near-linear return (≈ 1.1 % H per frame) with a soft landing,
  **home at 0.22 s, no overshoot**. Equivalent critically-damped spring: **ω ≈ 32–37 rad/s**.
- **Muzzle:** a glowing cyan bubble/disc at the barrel tip (≈ 8 % W) + a white mist puff that streams back along the
  shot; mist lingers ~0.3 s.
- **Projectile:** a **glowing cyan orb** with a white mist trail, **lobbed**: it climbs ~6 % H above the aim line, apex at
  ~0.15 s, drops onto the target; shrinks 7.5 % W → 3.5 % W; **flight 0.28–0.33 s** to the NPC.
- **Impact:** white-cyan splash ring + droplets + green "+4" pickups, ≈ 2–5 % W wide, **life ≈ 0.15–0.35 s**.
- **Screen:** no camera kick, no screen shake visible.
### 5.2 v1 Water Pistol — not seen firing in the clip (only carried / launched / idle).
### 5.3 v1 Water Sniper — ADS + scope (7.25–10.23 s) — data `v1_sniper_scope_overlay.csv`
- **ADS raise 7.17 → 7.33:** a small lead-in drift (7.17–7.22), then the main swing to the screen centre and toward the eye
  in **0.12 s** (7.22–7.33; scope ring grows to ~15 % W at (0.6, 0.45)); **7.35: one frame with no gun**; **7.367: overlay snaps on** —
  no fade, no zoom-in animation of the circle.
- **Overlay:** black everywhere except a **circle 52.6 % W = 92.6 % H** wide (1547 px of 2940), centred on the crosshair;
  black covers 61 % of the screen; thin black cross lines across the circle with **thick black posts (≈ 0.5 % W thick)
  from the ring in to 0.63 R** on each arm; thin grey rim. (Corrected 2026-10-20 after fp-crosshairs' re-measure: my
  first pass stopped at the posts and read 33 % W.)
  HUD (ammo/hotbar) hidden while scoped. The circle never moves or sways.
- **Magnification inside the circle:** *est.* 3–4× (wall blocks ~3.5× larger than at the hip).
- **Shots:** ~8.20, 8.75, 9.42, 10.00 → **0.55–0.70 s apart**. Each = a **white tapered beam from the bottom of the circle
  to the centre in one frame**, then a white **mist cloud** filling the lower half of the circle, fading out over
  **≈ 0.4 s**; impact splash at the centre. **No visible kick** while scoped.
- ADS exit: not in the clip (cut at 10.25).
### 5.4 RIVALS Distortion
- **Muzzle:** small white-teal glowing cube flash at the barrel tip (≈ 2–3 % W, 1–2 frames).
- **Projectile/impact:** a lingering **teal flame arc around a black core** at the hit point (12.13 → ~15.5 s ≈ 3 s), grows
  from ~5 % W to ~35 % W on screen as the player closes in. (A RIVALS-specific weapon effect.)
- **Recoil:** too few unique frames around the shots to measure; the fire interrupts the run pose (run → ready in ≤ 0.08 s).
### 5.5 RIVALS Grappler — claw + corkscrew rope (see §4.3).

## 6. Crosshairs and hit feedback — data `v2_distortion_crosshair_gap_tilt.csv`
- **v1 (all three guns): one tiny white dot with a dark outline**, ≈ 12 px at 2940 W (**0.4 % W**), never spreads;
  hidden in dialogue; replaced by the scope overlay when scoped.
- **v2 Grappler:** 4 white ticks (≈ 0.5 % W long, 0.13 % W thick) + centre dot; gap **±1.8–2.0 % W still → ±4.6 % W flying**.
- **v2 Distortion:** two white curved brackets **( )** (≈ 2.9 % H tall, stroke ≈ 0.2 % W), no centre dot. Measured gap (half-distance), growing within 1 frame and shrinking smoothly (e.g. 8.2 → 3.7 % in
  **0.3 s** after landing, 22.68 → 22.98):

| Distortion state | Bracket gap (% W) |
|---|---|
| standing still | **3.7** |
| walking / strafing | 4.6–5.1 |
| slide start → end | 7.7 → 5.2 (decays with slide speed) |
| airborne / jump (cap) | **9.6–9.8** |

- **The whole crosshair group (brackets + ability icon + bar) rotates 20.0° clockwise during the slide** — a HUD tilt,
  much bigger than the camera's own ≈ 4° roll (§4.2). No crosshair tilt anywhere else.
- Ability icon + cooldown bar sit below-right of the crosshair: icon centre **+3.3 % W, +5.9 % H**, bar under it at +8.4 % H, 2.1 % W long.
- **Hit feedback:** v1 = green "+4" pickups popping at the impact + the money counter ticking; no hit-marker on the
  crosshair. v2 = none observed in this clip (training targets, no hits confirmed on screen).

## 7. Copy / adapt / don't copy (for an ink game)

| | Item | Why |
|---|---|---|
| **Copy** | Calm viewmodel: tiny 2 Hz bob, no camera bob, ~0.15 s sway lag | both refs feel "clean" because the camera stays still and only the gun breathes |
| **Copy** | Heavy-shot recoil shape: 1-frame snap up + back, 50 ms hold, 0.2 s critically-damped return | the clearest "punch" in v1 |
| **Copy** | Ready ↔ run pose with asymmetric timing (enter 0.2 s, exit 0.1 s, fire cancels run) | gives sprinting its own look without hurting aim |
| **Copy** | Slide: low camera + **20° tilt on the gun and crosshair, only ~4° on the camera**, quick ease back | the RIVALS move the user pointed at; a level world is easier on the eyes |
| **Copy** | Crosshair spread tiers (still / walk / slide / air) with instant grow, 0.3 s shrink | readable movement-accuracy feedback |
| **Copy** | Speed lines only above a speed threshold, short-lived, re-randomised every ~0.08 s | sells speed without an FOV change |
| **Copy** | Sniper: 0.12–0.17 s raise → hide gun → full-screen scope overlay snap | fast, readable, cheap |
| **Adapt** | Water stream / orb / mist → **gooey team-coloured ink**: thicker blob, glossy, drips instead of mist, splats that stay on the floor | user's ink look; mist reads as water |
| **Adapt** | Grapple speed + roll → apply the same camera roll / speed-line rules to **jump pads, Super Jump, Ink Surge** | the grapple is a RIVALS weapon; INKWAVE needs its own fast moves |
| **Adapt** | v1's one blocky arm vs RIVALS skin forearms → show the avatar's own arm(s) (shirt colour sleeve), two-handed for rifles | matches INKWAVE's third-person two-handed hold |
| **Adapt** | v1 dot crosshair → keep the per-class `CrosshairRig`, add RIVALS-style spread; the scope reticle can follow v1 | game already has per-class crosshairs |
| **Don't copy** | RIVALS 1-second "show" pose on every swap | slows weapon switching in a shooter with 3 guns + quick swap |
| **Don't copy** | The Grappler, the Distortion field (RIVALS weapons/IP) | not ink, not INKWAVE |
| **Don't copy** | v1's frozen viewmodel in dialogue, v1's no-landing-feedback | dead spots, not a style |
| **Don't copy** | Splatoon-patented moves (swim-in-ink speed, squid button) as new FP movement | see `reference/ip_safe_redesign/PLAN.md` |

## 8. What I could not measure (and why)
- RIVALS walk-bob frequency/amplitude and per-shot recoil: the capture has only 15–30 unique frames/s with stalls.
- Absolute speeds in studs/s (no known-size reference that moves with the camera); grapple speed is an estimate.
- Exact camera roll during the grapple (no horizon); slide roll is exact because the crosshair rotates with it.
- v1 ADS exit, v1 swap, v1 reload, v1 pistol firing: not in the clip (hard cuts at 6.90 and 10.25 s).
- RIVALS reload / inspect / melee: not in the clip.
- Sound: not analysed (no audio work in this job).

## 9. Data files (`analysis/data/`)

| File | Content |
|---|---|
| `v1_blaster_mask_track.csv` | blue-mask area, centroid, front/top edges per 60 fps frame (0–14 s; sky contaminates 4.1–5.7) |
| `v1_blaster_recoil_curve.json` | both Blaster shots: front-edge rise (% H) and left shift (% W) per frame from the trigger |
| `v1_blaster_orb_track.csv` | orb centroid / size per frame after each shot (flight + impact) |
| `v1_pistol_window_track_3.5-7s.csv`, `…_10-14s.csv` | pistol lime-window centroid / box / area (jump, idle, dialogue) |
| `v1_sniper_scope_overlay.csv` | scope circle extents, black fraction, mean luma (shot flashes) per frame |
| `v1_camera_flow.csv`, `v2_camera_flow.csv` | global image shift per frame (phase correlation, px at 960 W) + confidence |
| `v2_distortion_viewmodel_track.csv` | per unique frame: dark-gun mask (area, centroid, top, axis angle), teal glow, skin pixels |
| `v2_distortion_crosshair_gap_tilt.csv` | bracket half-gap (fraction of W) and tilt (° clockwise) per unique frame |
| `v2_speedlines_white_px.csv` | pure-white pixel count in the outer ring (speed-line on/off curve, 3.5–7 s) |
| `v1_world_roll.csv`, `v2_world_roll.csv` | per-frame world roll (° clockwise) from near-vertical edges + perspective slope; noise ≈ ±2° |
