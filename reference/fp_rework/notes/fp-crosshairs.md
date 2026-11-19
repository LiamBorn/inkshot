# fp-crosshairs — crosshairs, scope and hit markers for first person (2026-10-20)

User's ask #3 (2026-10-20): "If needed change the crosshair for the different weapons", with first person as a real
option and third person still working. **Plan + mock-ups only; nothing in WIP changed.**

Files: `preview/hud/index.js` (the overlay module; API in `preview/hud/API.md`), `preview/hud/test.html` + `test.js`
(2-D test page: `hud_sheet` = every gun × every state, `hud_demo` = one moving screen), `preview/scenes/crosshairs.js`
and `videos/crosshairs.mp4` / `.jpg` (on the engine; see §10).

**Short answer to the user:** the per-gun crosshairs they approved stay. They don't need new shapes for first person.
What changes is *how they behave* in first person:
- the bloom shows the gun's real spread;
- the Ink Sniper gets a full-screen scope on RMB, like video 1;
- a slide tilts the crosshair, like video 2.

The other first-person additions are small: the splat marker's ink burst, the grenade arc from the hand, an ADS
vignette, the melee swipe and the run-pose cue.

---

## 0. What is live, and what this plan keeps (owner picks, dated)

| Date | User pick (live in WIP) | In this plan |
|---|---|---|
| 2026-10-07 | RMB zoom on every gun: spread × `SpreadScale` over `InTime`, walk slows; pad L3 / touch ZOOM toggle | **Kept.** Third person is unchanged. In first person RMB is the same zoom, plus X5 (sniper scope) and X6 (vignette). |
| 2026-10-12 | One crosshair per class: Rifle cross (AK, Burst Rifle), compact cross (Pistol), "( · )" brackets + charge ring (Sniper), blast ring + dashed splash ring that re-arms with a spin (RPG), pellet ring (Shotgun), SMG arcs (spare); swing-in on a switch; hit ticks (D7) | **Kept, same shapes and motion in both views.** First person only changes the bloom size (X1). |
| 2026-10-12 | Squid form: the crosshair + gauge snap **20° toward the way you move**, and ease back on pop-out. The camera turn no longer picks the side (user, 10-12). | **Kept** (squid stays third person). The same tilt also plays on a slide (X2, new). |
| 2026-10-12 | **No RELOADING text, no LOW INK text.** A reload shows as the gauge rising. | **Kept.** Nothing new prints text near the crosshair. |
| 2026-10-12 | Guns recharge a round at a time 0.5 s after you stop firing (`Arsenal.TopUp`). The gauge fill is in team ink (D3 reversed by the user). | **Kept.** The arc shows it with bubbles. |
| 2026-10-15 | Crosshair settings (Dot, Bar thickness, Bar length, RGB, outline + transparency) restyle **every** gun's crosshair but keep the shapes (Settings D5 A) | **Kept for both views.** The scope's reticle has a fixed look; the colour setting tints only its centre dot (DX18). |
| 2026-10-16 | The RIVALS look (D23): pure white with a faint soft edge, sniper brackets 3.8; whole-crosshair hit colours (D22): white hit / gold `#ffd23f` head / red `#ff3b3b` splat; recharge bubbles (D24) | **Kept.** Drawn this way in every mock-up. |
| 2026-10-19 | Trythis **ink arc** (Figma 1059:1993) beside the crosshair replaces the pill gauge: the magazine share, ghost, top-up meniscus + bubbles, full shine, low pulse, refused shake. It turns with the squid tilt. | **Kept**, and over the scope (DX16). In first person it sits 8 px further out (X13, DX19), so the honest rest cross doesn't hide under it. |
| 2026-10-12 | Reduced motion (reversed by the user 10-12: Reduce Motion is ignored game-wide) | The tilts always play. |

Nothing here reverses an earlier pick; the one nudge is X13 (the arc 8 px out in first person only). Every new behaviour sits behind its own switch (§9).

## 1. What the references show (crosshair and scope only)

- **ref2 (RIVALS)**, measured frame by frame on 2026-10-12 (`reference/crosshair_redesign/PLAN.md` §1). Design px:
  - **Grappler cross:** arms centred at 25 standing, 36 walking, 68–87 in the air. Bloom opens in 0.06 s and closes
    in 0.11 s.
  - **Distortion "( )":** ±97 at rest, ±70 aimed. The shot kicks it 145 → 241 → 147 phys px over 0.3 s.
  - **Slide:** the crosshair and the recharge widget turn **20° clockwise in one frame** and ease back over 0.2 s
    (τ 0.075). The arms open +27, then shrink as the slide slows. The live squid tilt copies this, and X2 puts it
    back on the slide.
- **ref1 (water-gun game), scope** (my measurements on `ref1_fp.mov` at 8.0 s, 2940 × 1670; sheets at 30 fps from
  6.9 to 7.6 s and 9.9 to 10.6 s):
  - **The lens:** a circle **0.926 × H** across, centred on the crosshair, with a ~2 % H soft dark rim and a thin
    ring line just inside it. Everything outside the lens is black.
  - **The posts:** 4 thick black posts, 0.9 % H thick. Each runs from the ring line in to **0.63 × R** from the centre.
  - **The rest of the reticle:** thin dark hairlines (~0.1 % H) through the centre and a tiny centre dot.
  - **Scope in:**
    - 6.9–7.2 s: the gun is at the hip.
    - 7.20–7.37 s: it rises and the green scope ring swells to fill the centre (≈ 0.17 s).
    - 7.37 s: one frame without the gun.
    - 7.40 s: a **hard cut** to the full scope (the HUD is hidden).
  - **Scope out:** a hard cut at 10.27 s.
  - **The shot** (10.03 s): a white beam from the lens's bottom edge up to the centre, then mist, for about 0.2 s.
  - **Elsewhere:** the hip crosshair is a tiny white dot that never spreads (ref-analysis REF.md §6).
- **fp-ref-analysis cross-check** (REF.md §5.3 / §6, `data/v2_distortion_crosshair_gap_tilt.csv`):
  - **ref1 scope:** the gun swings to the eye over 7.22–7.33 s (0.12 s, or 0.17 s with the lead-in from 7.17), is
    hidden at 7.35 and the overlay appears at 7.367. No kick while scoped; shots 0.55–0.70 s apart.
  - **ref2 slide:** exactly 20.0° held for the whole 0.88 s slide, then ×0.78 per 16.7 ms back to 0 in ≈ 0.22 s.
    The ability icon and bar turn with it.
  - **ref2 brackets:** the half-gap is 3.7 % W still, 4.6–5.1 walking, 7.7 at the slide's start falling to 5.2,
    and 9.6–9.8 in the air. It grows within a frame and shrinks in ≈ 0.3 s.
  - X2 and X5 use these numbers.

## 2. First-person rules (X1–X13)

| # | What | First person | Third person |
|---|---|---|---|
| **X1** | **True-cone bloom** | The crosshair is drawn **on the gun's real spread cone** at the current FOV: `px = tan(cone) × (H/2) / tan(vFOV/2)`. Cross arms: the inner end sits on the cone edge. Rings: the radius is the cone. The live rest size stays the minimum, so a fresh AK shot (28 px at the plan's 80° first-person FOV; 24 px at today's 88.5°, the rollback) looks like today's cross (inner end 21). Capped at 150 px. It follows any FOV: the setting, the camera plan's pick, zoom. Same open / close rates as live (30/s, 14/s), with the live kicks on top. | **Unchanged** (live px per degree above the first-shot cone). |
| **X2** | **Slide tilt** | As in RIVALS (fp-ref-analysis re-measure): on a C-slide the **gun and the crosshair + ink arc turn 20° clockwise on screen** (within a frame or two), are held for the slide, and come back with τ ≈ 0.07 s. The camera itself only leans 4° right (fp-engine-movement). The engine sends it as `state.slideTilt` (degrees clockwise); the HUD turns by exactly that, about the centre, so the gun and the crosshair stay together. The arms open +27 and hold +12 while sliding. Without an engine value (third person), the slide uses the live squid rule: 20° toward the way you move. | Same rule (live squid rule) |
| X3 | Squid form | As live (the camera goes to third person in squid form). | As live |
| X4 | Centre | Never moves. The camera's strafe lean, landing dip and wall-run roll move the world, not the crosshair, so aim is always the screen centre. Only the slide's 20° tilt turns the crosshair (X2), and it turns about the centre. | As live |
| **X5** | **Ink Sniper scope** | RMB: the gun rises for 0.17 s, then a full-screen scope **irises in over 0.07 s**. Release irises out over 0.08 s. More in §5. | Unchanged: the zoom with the "( )" closing to ±70. |
| X6 | ADS, other guns | RMB keeps the crosshair. It tightens to the zoomed cone (X1 at the zoomed FOV), with a 20 % corner vignette. The gun rises to just under the centre (fp-weapon-anims). | Unchanged |
| X7 | Zoomed FOV | Each gun keeps its third-person magnification. The sniper scope is an absolute 20.1° vertical (today's scoped picture). The numbers are in §4. | Unchanged |
| **X8** | **Splat marker** | The live red ticks plus an 8-drop **red ink burst** (13 → 40 px, the drops droop) and a quick red ring (9 → 30 px, 0.26 s). Hit and head stay the live white / gold ticks and tint. | Same |
| X9 | Grenade arc (hold G) | The live bead arc (`SubWeaponConfig.Visual.ArcBead*`) starts at the hand. The bead at the hand is hidden and the next two fade in, so they don't block the view. Beads pulse along the path, and the landing ring (blast radius 12) pulses with dashes. The crosshair dims to 50 %. | Same arc, from the chest (live) |
| X10 | Melee (F) | A white swipe crosses the crosshair (0.18 s) and the crosshair dips ×0.86. | Same |
| X11 | Run-pose cue (user 2026-10-20: no sprint, squid form is for speed) | After 0.35 s at full run speed on the ground without firing, ADS or a slide, the gun swings into the RIVALS run pose (fp-weapon-anims). The crosshair "lowers" with it: the arms dim to 45 % and open 10 px (in 0.12 s). It comes back in 0.1 s when you fire, aim or slide. The engine can send the pose itself (`runPose`); otherwise the HUD times it from speed. | Same |
| X12 | 1st ↔ 3rd switch | The crosshair refocuses from ×0.86 with outBack over 0.18 s, so the change reads. The bloom eases between the two sizes at the live rates. | Same |
| X13 | Ink arc offset | In first person the arc sits **8 px further out** (x +29 to +41). At 80° v the true-cone rest cross of the AK / Burst Rifle (right arm 28–36 px) would otherwise sit under the arc's bulge. It eases over with the 1st ↔ 3rd switch. | The Figma spot (live) |

**Why X1:** in first person the camera is the eye, so a crosshair that matches the cone is honest: rounds land inside
it. It also lands on the reference's own numbers by itself. At the plan's first-person FOV (112° h ≈ 80° v, lead
call 2026-10-20) the AK is 28 px standing, 62 px at full bloom and 56–126 px in the air; at today's 88.5° (the
rollback) it is 24 / 53 / 48–108. RIVALS is 25 / 36 / 68–87. Today's px-per-degree mapping draws a fully bloomed AK at 37 px, so it would hide where rounds go.

## 3. Per gun

| Gun | Shape (live, kept) | First-person behaviour | ADS (RMB) in first person | Verdict |
|---|---|---|---|---|
| Ink AK | Rifle cross: 4 dashes 2.7 × 8, dot 2.7, arm centre 25 | X1 (at 80° v): arm centres 32 → 66 px as it blooms (full in 4 shots), 60 → 130 in the air; +5 px kick per shot; closes in ~0.13 s | Arms close to 16–36 px at 60.4°; vignette | **Tweak** (bloom size only) |
| Ink Burst Rifle | Rifle cross | X1: 18 → 36 px (air 45–91); kicks per round (3 per burst) | 11–22 px at 51.1° | **Tweak** |
| Ink Pistol | Compact cross: dashes 2.7 × 6, centre 17 | X1: rest 17 holds until spam (23 px max on the ground), 34–68 in the air; hard +13 kick per click, snaps back | 7–15 px at 64.9° | **Tweak** |
| Ink Shotgun | Pellet ring + 4 ticks | X1: the ring **is the pellet pattern**: 7° pellets + 1° aim = **91 px** radius at 80° v (114 in the air; 78 / 98 at today's 88.5°). Today's 30 px ring hides that. Each pump punches it ×1.24. | 74 px at 69.3° (pellets ×0.7) | **Tweak** (bigger ring, honest) |
| Ink Sniper | "( · )" brackets ±97, close to ±24 with the charge; ring of the charge, gold at full; kick +62 out | Hip: as live | **New: full-screen scope (X5)** | **Keep + new scope** |
| Ink RPG | Blast ring r 19 + notches + dashed splash ring (loaded only, re-arms with a 45° spin) | X1 never exceeds the ring on the ground (0.6° = 7 px); in the air the ring opens to 28 px | Ring stays (0.18° cone); vignette | **Keep** |
| Ink Grenade (G, held) | Default cross (live) | X9: hold G = arc + landing ring; the cross dims to 50 % | — | **Keep + arc from the hand** |
| Melee (F) | The gun's crosshair | X10 swipe; hit ticks as live | — | **Keep + swipe** |
| SMG arcs (no SMG yet, live D8) | Four 48° arcs | X1 ready (the arc radius = the cone) | — | Keep |

No gun needs a new crosshair shape. The user's 10-12 classes already read in first person: the 2-D test sheet shows
every gun in every state (`preview/hud/test.html`, `hud_sheet`).

## 4. Spread numbers (real, from WeaponConfig, the 10-14 pull)

Cone = radius in degrees: `(grounded ? Ground : Air) × lerp(FirstShotScale, 1, bloom)`, vertical × 0.55
(`Shared.Weapons.Spread`). Bloom: +BloomPerShot per shot, back to 0 over BloomRecoveryTime once you stop firing for
more than one fire interval.

Focal length at the centre, 1080 tall:
- **the plan's first person** (lead call 2026-10-20: the 82 setting + 30 = 112° h ≈ **79.65° v**, RIVALS measured 80°):
  **11.3 px per degree**;
- today's first person (the 82 setting + 38 = 120° h = 88.5° v, kept as the rollback): 9.7 px per degree;
- third person (52.1° vertical): 19.3 px per degree.

The table is at 80° v, with today's 88.5° values in brackets. Every first-person px is ×1.17 the 88.5° one.

| Gun | Fire | Cone: fresh / full ground / fresh air / full air (°) | First person at 80° v (true cone, px) [88.5° v] | Third person today: arm offset px (×4/° above fresh) | Zoom FOV, first person at 80° base (X7) / third person; cone × | First-person zoomed px (fresh / full) |
|---|---|---|---|---|---|---|
| Ink AK | auto 0.1 s, mag 30, reload 1.6 | 2.48 / 5.5 / 4.95 / 11 (bloom +0.3, 0.28 s) | 28 / 62 / 56 / 126 [24 / 53 / 48 / 108] | 0 / 12 / 10 / 34 (cap 62) | 60.4° / 37.7°, ×0.4 | 16 / 36 |
| Ink Burst Rifle | 3 × 0.07 s, then 0.3, mag 24, 1.8 | 1.6 / 3.2 / 4 / 8 (+0.2) | 18 / 36 / 45 / 91 [15.5 / 31 / 39 / 78] | 0 / 6 / 10 / 26 | 51.1° / 31.3°, ×0.35 | 11 / 22 |
| Ink Pistol | semi ≥ 0.15 s, mag 12, 1.1 | 1 / 2 / 3 / 6 (+0.35, 0.3 s) | 11 / 23 / 34 / 68 [10 / 19 / 29 / 58] | 0 / 4 / 8 / 20 | 64.9° / 40.9°, ×0.5 | 7 / 15 |
| Ink Shotgun | pump 0.6 s, 8 pellets in 7°, mag 6, 2.2 | aim 1 / 1 / 3 / 3 + pellets 7 | **91** / 91 / 114 / 114 ring radius [78 / 78 / 98 / 98] | 0 / 0 / 6 / 6 (ring r 30) | 69.3° / 44.1°, aim ×0.5, pellets ×0.7 | 74 |
| Ink RPG | 1.4 s, 1 round, 2.0 | 0.6 / 0.6 / 2.5 / 2.5 | 7 / 7 / 28 / 28 (ring r 19 is the minimum) [6 / 6 / 24 / 24] | 0 / 0 / 6 / 6 | 62.7° / 39.3°, ×0.3 | 3 |
| Ink Sniper | charge 0.55 s (S-curve: 25 % at 0.11 s), MinCharge 0.12, bolt 0.35 s, mag 5, 2.4 | no spread (hitscan) | brackets ±97 → ±24 by charge | same | **scope 20.1° / 20.1°** | — |

Movement in today's spread model: there is no walking or sliding penalty, only ground vs air. So the crosshair opens
in the air and when you keep firing, not when you walk. That is honest to the game (DX14 asks whether to add one).

## 5. The Ink Sniper scope (X5)

Geometry (design px, 1920 × 1080; measured from ref1, recoloured to INKWAVE):

| Part | Value |
|---|---|
| Lens | radius 0.463 × H = 500 px, centred on the crosshair; black `#05060a` outside |
| Rim | a 24 px soft dark ring inside the lens edge; a 2 px dark ring line 22 px in; a faint glass glint up-left; a 7 % cool tint |
| Posts | 4 posts, 10 px thick, charcoal (the gun's "Dark" tone); each runs from the ring line in to 0.63 R (≈ 315 px from the centre) |
| Hairlines | 1.6 px dark, through the whole lens |
| Centre | the live sniper dot (3.4 px, soft edge) |
| **Charge** | **ink fills each post from the rim inward** as the charge builds (team ink, gloss, a bright bead on the ink's front), so you can read the charge out of the corner of your eye. The live charge ring sits around the dot, 16 px, filling clockwise. At full both flash **gold** for 0.22–0.3 s (the live full-charge rule). |
| Shot | the overlay thumps ×1.014 for 0.14 s; the posts empty; the beam is fp-weapon-anims' (team ink, from the lens's lower edge to the centre, as in ref1) |
| Hits | the live ticks and colours, drawn over the scope |
| Ink arc | stays at its live spot right of the centre, inside the lens (DX16) |

Timing:
- **RMB down:** the gun raise takes 0.17 s (ref1: 0.17–0.2 s). The lens then **irises in over 0.07 s**, closing from
  the screen corners to the lens edge, while the FOV finishes its ramp (live InTime 0.25 s).
- **RMB up:** it irises out over 0.08 s and the gun lowers. The reference hard-cuts both ways; the iris keeps the
  plan's "smooth and clean" rule (DX5).
- **When the scope drops:**
  - squid form, a gun switch, the map or a splat ends it (the live zoom rules);
  - **a slide also ends it** (new; it ends any zoom in first person).
  - Charging without RMB keeps the live hip brackets.
- **The viewmodel** is hidden while the scope is over half shown (fp-weapon-anims).
- **Recoil:** the sniper's live camera recoil (0.005 + 0.013 × charge) moves the world, never the reticle.

## 6. Hit and splat markers

| Event | Look (live unless marked) |
|---|---|
| Hit | 4 diagonal white ticks (r 12 → 18, 8 long, 2.6 wide, 0.16 s), a whole-crosshair white flash (0.1 + 0.15 s), pop ×1.16 |
| Headshot / 60+ damage | gold ticks, a gold tint (0.25 + 0.2 s), pop ×1.22 |
| Splat | red ticks (0.36 s, longer), a red tint (0.45 + 0.25 s), pop ×1.26, **plus X8: a red ink burst** (8 teardrops flying out 13 → 40 px and drooping, plus a red ring 9 → 30 px, 0.38 s) |
| Enemy under the crosshair | parts tint to the hostile red (255, 76, 86) in ~0.04 s |

## 7. The ink arc in first person

It is the same widget: right of the centre, x +21 to +33 px, y −43 to +37 px in third person (the Figma spot), and 8 px
further out in first person (X13, DX19). Everything it does is the live I1–I7: the fill follows the magazine, the ghost holds 0.18 s, then the meniscus and bubbles rise on the
top-up, it shines at full, pulses at low, shakes on a refusal, turns with the tilt and fades out 2 s after full.
- **First-person checks:**
  - **The viewmodel** (fp-weapon-anims' final RIVALS look, checked in renders): the hip gun's top edge sits at the
    crosshair's lower right, with the AK muzzle at about (+59, +49) px. It never covers the crosshair.
  - **The arc's lower end** (+29, +37 in first person) stays clear of the barrel. The muzzle's ink goo can pass behind
    it; its dark outline keeps it readable, as RIVALS' own widget sits over its gun.
  - **The shotgun's honest ring** (91 px) crosses the gun's sight; the HUD draws on top.
  - **The run pose** takes the gun low across the bottom, and the crosshair dims with it (X11, the engine's
    `runPose01`).
  - It reads over the scope's lens.
  - It now also turns with the slide tilt (X2).
- **Idea for fp-weapon-anims (their call):** the gun's own ink tank could mirror the arc's fill (`hud.share`).

## 8. Movement-kit interplay (fp-engine-movement's M1–M8)

| Move | Crosshair |
|---|---|
| Run (no sprint: removed by the user 2026-10-20) | X11 run-pose cue at full speed; the true cone doesn't change with walking (DX14) |
| Squid swim (the speed move) | Third person, as live: the squid tilt toward your movement |
| Slide (M2) / slide-jump (M3) | X2 tilt on the slide. A slide-jump ends the tilt (τ 0.075) and the air cone opens the arms. |
| Jump / air strafe | Air cone (X1); closes on landing at 14/s |
| Mantle / vault (M6) | Firing is blocked while mantling, so the arms dim to the reload alpha (50 %) |
| Wall-run (M7) | No extra tilt: the camera's 9° roll is enough, and the centre never moves. Air cone. |
| FOV | The plan has no FOV kicks. The true cone follows the FOV setting and the zoom. |

## 9. How it would be built (for the build session; nothing done)

- **`CrosshairConfig` (ReplicatedStorage.Shared.Config):** a new `FirstPerson` block.
  - `TrueCone = true` and `ConeMax = 150`.
  - `SlideTilt = true`.
  - `Scope = {...}` with the §5 numbers, and `Splat = {...}` (X8).
  - `AdsVignette = 0.2`; `RunPose = { Alpha = 0.45, Gap = 10, After = 0.35 }`; `ViewPop = 0.18`.
  - `ArcOutFirstPerson = 8` (X13).
  - Switches: `Switches.FirstPersonCone`, `SlideTilt`, `Scope`, `SplatBurst`, `ArcOut`. An attribute of the same name = false
    on `MatchHud.Screens.CrosshairRig` turns each one off live, as the 10-16 switches do.
- **`CrosshairRig.Sim.step` gets new inputs:**
  - `View` ("First" | "Third");
  - `VerticalFov` (the camera's FieldOfView after zoom and kicks);
  - `Slide` and `RunPose` (MovementController's predicted slide, from the 10-14 module; the viewmodel's run pose);
  - `SlideTilt` (degrees clockwise, the camera plan's slide tilt that the viewmodel uses too): the rig turns by it
    (X2). Without it, the slide uses the squid rule.
  - In first person, `target` = the cone-px rule in X1 in place of `PerDeg`. The tilt takes `Squid or Slide`.
    Everything else is unchanged.
- **`GameplayScreen._stepCrosshair` and `MatchHud`** pass `View` (SettingsConfig CameraView plus the forced third
  person in squid, swim and flight), `workspace.CurrentCamera.FieldOfView`, `Slide` and `RunPose`. The pellet cone
  (WeaponConfig `Pellets.Cone × zoom PelletScale`) joins `ReticleState` for the shotgun ring.
- **New `Client.UI.ScopeOverlay`:** a ScreenGui under the HUD (DisplayOrder just below GameplayHUDScreen).
  - **The lens:** one uploaded lens mask (black, with a soft-rimmed transparent circle and the ring line), sized to
    the screen height, plus black side Frames for wide screens. The posts and hairlines are Frames; the ink fill is
    a Frame per post in team ink.
  - **Driven by** `WeaponClient:GetZoom()` + the CameraView setting + the sniper id.
  - **Iris:** a UIScale on the mask, from ×2.4 to ×1.
  - **Rollback:** `Enabled = false` keeps RMB the live zoom-only.
- **`CharacterVisualController.ViewGun`** hides the gun while `ScopeOverlay.Shown > 0.5`.
- **Specs:**
  - CrosshairRig.spec: the first-person cone px for each gun at 79.65°, 88.5° and 52.1°, the slide tilt, the switch-offs.
  - ScopeOverlay.spec: the timing, the charge fill, the exits (squid, switch, slide).
  - HudPolish: the arc stays clear of the viewmodel's screen rectangle.
- **Server:** nothing changes for X1–X12. They are display only. DX14 B would be a WeaponConfig + Spread change.

## 10. The video (`videos/crosshairs.mp4`, poster `videos/crosshairs.jpg`)

It is 33 s at 1920 × 1080 and 30 fps, made on the fp-engine-movement engine (`preview/scenes/crosshairs.js`, real
Tidewater, two enemy bots), with first person at the plan's 112° h ≈ 80° v. The captions carry the item ids.

| Time (s) | Item | What it shows |
|---|---|---|
| 0–2.3 | — | Title card |
| 2.5–4.55 | X1 | The Ink AK strafes and sprays: the cross opens on the true cone (28 → 62 px at the plan's 80° v) |
| 4.6–5.85 | X1 | It jumps and fires: the air cone; it closes on landing |
| 5.9–6.7 | X11 | A full-speed run: the gun swings into the run pose and the crosshair dims |
| 6.75–7.65 | X2 | A C-slide: the gun, crosshair and ink arc turn 20° clockwise (the engine's slideTilt), then ease back |
| 7.7–9.25 | X8 | Taps on bot A: hit (white), headshot (gold), splat (red ticks, tint and ink burst) |
| 9.3–10.8 | X6 | RMB zoom: the cross tightens, light vignette |
| 10.9–14.45 | G2–G4 | Ink Burst Rifle (kick per round), Ink Pistol (clicks), Ink Shotgun (the 91 px pellet ring) |
| 14.5–16.15 | G5 | Ink Sniper at the hip: the brackets close as the charge ring fills, then a shot |
| 16.2–18.7 | X5 | RMB: the raise, the iris in, ink filling the posts, gold at full, the shot splats bot B inside the scope, the iris out |
| 18.75–20.55 | I1 | The ink arc tops up: meniscus, bubbles, a shine when full |
| 20.6–23.45 | G6 | Ink RPG: a direct hit splats; the blast ring dims, then the splash ring spins back on the re-arm |
| 23.5–25.95 | X9 | Hold G: the bead arc from the left hand (holding the grenade) over bot A to the pulsing landing ring; the throw lands in an ink splat |
| 26.0–26.65 | X10 | F melee swipe |
| 26.7–33 | X12 | Third person: the same AK spray and jump with today's bloom sizes; the sniper's RMB closes the brackets to ±70 (no scope) |

The 2-D test page (`preview/hud/test.html`) has `hud_sheet`, a still of every gun × every state with the cone in
degrees and px, and `hud_demo`, the same story over a real in-game still.

## 11. Decision candidates (★ = recommended)

| # | Question | Options |
|---|---|---|
| DX1 | First-person bloom size | **★ A** the true cone at your FOV (honest; AK 28 → 62 px, air 126 at the plan's 80° v; 24 → 53, 108 at today's 88.5°; the RIVALS ranges) · B today's px per degree (AK 25 → 37 px; under-shows the spread at the wide first-person FOV) |
| DX2 | Third-person bloom | **★ A** keep today's (your 10-12 / 10-16 look) · B the true cone there too (AK 48 px fresh, shotgun ring 154 px) |
| DX3 | Slide tilt | **★ A** the gun + crosshair + ink arc turn 20° clockwise for the slide, as RIVALS (the camera leans 4°) · B 20° toward your movement, like squid form · C no tilt on a slide |
| DX4 | Ink Sniper RMB in first person | **★ A** full-screen scope (video 1) · B zoom only with the brackets at ±70 (as third person) |
| DX5 | Scope in / out | **★ A** 0.17 s raise + 0.07 s iris in, 0.08 s iris out · B hard cut like the reference |
| DX6 | Charge in the scope | **★ A** ink fills the posts + the live ring around the dot, gold at full · B the ring only |
| DX7 | The HUD while scoped | **★ A** HP bar, roster, ink arc and hit ticks stay above the black · B hide all but the arc and ticks, like the reference |
| DX8 | ADS on the other guns | **★ A** the crosshair stays, tightens, light vignette · B a sight picture with the crosshair hidden (needs each gun's sight lined up to the centre) |
| DX9 | Zoomed FOV in first person | **★ A** the same magnification as third person (from the plan's 80° v: AK 60.4°, Burst 51.1°, Pistol 64.9°, Shotgun 69.3°, RPG 62.7°; from today's 88.5°: 68.5 / 58.3 / 73.2 / 77.8 / 70.9); sniper scope 20.1° · B what today's code does in first person: it subtracts 0.8 × the kick from the wide view (AK 74.1°, sniper only 56.5°: a weak scope) · C today's third-person zoomed FOVs exactly (AK 37.7° = ×2.7 from the first-person hip view). fp-weapon-anims' META now uses A (sniper 20.1° v). |
| DX10 | Splat marker | **★ A** the live red ticks + a red ink burst · B the live ticks only |
| DX11 | Run-pose cue | **★ A** dim 45 % + 10 px wider while the gun is in the run pose · B no change (drop it) |
| DX12 | Grenade arc in first person | **★ A** the live bead arc from the hand (the first bead hidden), pulsing landing ring · B no arc in first person |
| DX13 | Melee swipe | **★ A** a short swipe across the crosshair · B nothing (the viewmodel shows the swing) |
| DX14 | Movement spread (gameplay) | **★ A** none new: Ground / Air as today (a slide counts as ground, so slide-shooting stays a skill move) · B a RIVALS-style walking / sliding cone (a WeaponConfig + server Spread change) |
| DX15 | Shotgun ring shape | **★ A** a circle at the horizontal pellet cone · B a flattened ellipse (pellets are × 0.7 vertical) |
| DX16 | Ink arc when scoped | **★ A** its live spot beside the centre · B it rides the lens's right rim |
| ~~DX17~~ | (removed 2026-10-20: the user dropped the grapple) | — |
| DX18 | Crosshair colour setting and the scope | **★ A** it tints the scope's centre dot only · B the whole scope reticle |
| DX19 | Ink arc spot in first person | **★ A** 8 px further out than the Figma spot (clear of the true-cone rest cross) · B the Figma spot (the AK's right arm sits under the arc at rest) · C X1 keeps today's rest size instead (arms 7 px inside the true cone) |

## 12. Unverified / for the lead

- **The FOV is confirmed in code** (fp-code-map `parts/1_camera.md`): `v = horizontalToVertical(h, 16/9) + (fovKick − zoom) × 0.8`,
  and first person widens h by +38 (capped at 125): the 82 setting gives 120° h = 88.5° v. Today's first-person zoom only
  subtracts the kick from that wide view (sniper 56.5°), hence DX9. The lead's call (2026-10-20) makes the plan's first
  person setting + 30 = 112° h ≈ 79.65° v; +38 (88.5° v) stays as the rollback. **X1's px scale with the FOV:** at the
  setting's 100 the plan's view is 125° h (capped) = 94.4° v and the cones draw ~23 % smaller than at 80° v; at 65 it is
  95° h = 67° v, ~27 % bigger. Either way the crosshair stays true to the world.
- **Gun numbers in the engine:** the engine's own `sim.js` GUN_META differed from WeaponConfig. The real numbers went
  to the engine session (`H.GUNS`), and fp-weapon-anims' META now carries the real cadence: sniper charge 0.55,
  magazines, reload times. The rays still use the engine's own spread model.
- **Headshots:** the engine has no head zone, so the video scripts one head hit by hand (`xhit` through `H.setSceneHooks`).
- **The scope mask** in Roblox needs one upload (lens mask). A 1:1 lens on ultrawide screens needs black side Frames.
- **fp-weapon-anims (done, 2026-10-20):**
  - The sniper's ADS reaches the eye in ~0.17 s, and the viewmodel hides once RMB has been held 0.205 s (the scope
    crossing half shown).
  - The other guns' ADS keep the sight just under the centre, never over the crosshair.
  - Each gun's tank window shows the same magazine share as the ink arc.
  - The run pose (low-left, in 0.2 s / out 0.1 s; was the sprint pose) is cancelled by firing, ADS and slide, so it
    matches X11.
  - This video also hides the gun itself (`hideGun` 16.4–18.66 s).
- **In the video:**
  - **FOV:** the plan's 112° h ≈ 80° v, now the engine's default. The scene also pins it (`tuning.cam.fovH = 112`) as a
    safeguard.
  - **Engine wiring:** the last render (11:48) uses the engine's direct wiring (createSim / stepSim(fromEngine) /
    drawHud) and its `slideTilt`.
  - **Scope zoom:** the sniper's scope is 20.1° vertical (35° h), ★ DX9 A. fp-weapon-anims' META now uses the same
    formula. The scene still pins `zoomH: 35` on its own page, which now changes nothing.
  - **What the engine supplies:** the shots, hits and splats are its real rays on two bots, and the HUD follows its
    shot counter. The spread the engine fires with is its own model, not WeaponConfig's, so a few tracers can land
    outside the crosshair while moving.
  - **What the scene scripts:** the headshot (gold) at 8.05 s and the enemy-under-crosshair red are scripted through
    `H.setSceneHooks`. The grenade throw is simulated by the scene with the live throw formula (Speed 72, +16°,
    UpBoost 6, gravity 96), from the hand, ending in a 10.8-stud splat.
