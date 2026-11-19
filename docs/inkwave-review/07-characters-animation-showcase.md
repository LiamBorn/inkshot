> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.
> **Editor's note:** the plan uses client-side puppets (AnimationController) for every actor rather than a Humanoid `StarterCharacter`, because movement and replication are custom (PLAN §3.4). The rig advice below still applies to the puppet model.

# INKWAVE squidkids: characters, animation, customization, showcase

Conventions: units are metres. Kid space puts the feet at y 0, facing +Z, with the character's right at −X (character-geo.js:2). For Roblox, 1 stud ≈ 0.28 m (×3.57). Everything is procedural code in character.js; there are no animation clips.

## 1. Customization catalogue and style encoding
- **Style** is `{hair, skin, outfit, eyes, hat, brows}`, all integer indices (character-style.js:8).
  - The tables are **append-only**, because saved profiles and bots store indices (:5).
  - `resolveStyle` (:86–94) wraps out-of-range values. Missing fields are derived from seed = FNV-1a(name) (character.js:54): hair = seed%8, skin = (seed>>3)%9, outfit = (hair+skin+(seed>>6))%10, eyes = (seed>>9)%8. Hat and brows default to 0.
  - `randomStyle` (:97–103) picks each field uniformly and adds a hat on 34 % of rolls.
- **Skin (9)**: Rosy #ffd9c2, Peach #eab48e, Tan #b37a52, Cocoa #6e4429, Porcelain #f9e1d3, Honey #d9a577, Olive #c29a72, Chestnut #8f5a3a, Ebony #4a2c20. Peach is the only tone that gets freckles (character-mats.js:178).
- **Eyes (8 iris gradients, top→bottom)**: Amber ffcf3a→ff7a00, Lagoon 4ff0dc→0b7fb0, Violet c9a2ff→5b2ad6, Lime a8f56a→1d9a4a, Rose ffa3cf→d0246e, Hazel e6b36a→6b3a14, Frost e4f4ff→4f7fc4, Ember ff8f6b→b3121c.
- **Hair (8 tentacle styles in team ink; character-geo.js:657–820)**. Strands are flattened and tapered, with curled club tips and two staggered sucker rows underneath. Each strand has its own stiffness K and gravity G. Each style also bakes a gear accessory into the hair mesh:
  - 0 Tide: 2 long swept-back strands, 2 outer, 2 face-framing locks, a swept bang · wristbands.
  - 1 Spike: centre spike, 2 side, 2 back, nape, front quiff · headphones round the neck + right kneepad.
  - 2 Twin: two long tied tails, nape, split bangs · bobble ties + star clip.
  - 3 Bob: six jaw-length in-curling strands + side bang · barrette + carabiner squid charm.
  - 4 Pony: high fountain ponytail (3-tentacle bundle), 2 locks, fringe · scrunchie + team bead.
  - 5 Crest: five overlapping mohawk "flames" · two ear hoops.
  - 6 Knot: coiled top-knot bun, 2 sprouts, 2 side strands, nape · band + hairpin.
  - 7 Swoop: asymmetric side part over the brow and down the right · crossed bobby pins.
- **Headgear (4; geo.js:1100–1121)**:
  - The options are None, Snapback (six-panel crown, bill with team underside, back strap), Beanie (knit, team-stripe cuff, team pom-pom) and Bucket Hat (team band, sloping brim).
  - Hats are built into the hair mesh. Strands are re-rooted at the rim, and strands that would exit through the crown are dropped.
  - Spike, Twin, Pony, Crest and Knot switch to `underHat` variants: nape flicks, lower ties, low pony, nape tail, low bun.
  - Bang curls are scaled ×0.35, and the ears tuck under the snapback and bucket brims (character.js:3293–3300).
- **Brows (4; geo.js:1507–1515)**: Classic, Bold (thick, low, level), Arched (high, thin), Straight (short blunt bars). All are black strokes on browL/R.
- **Outfits (10; style.js:29–41)**:
  - All outfits share one cut: tee with collar, sleeves and hem, plus shorts, socks, sneakers and the tank harness.
  - The shader recolours it with a colourway (shirt, shorts, shoe, sole, sock, strap) and a pattern index.
  - The ten outfits are Basic Ringer (team trim, big emblem), Night Pinstripe, Raglan Runner, Chevron Tee, Breton Stripe, Splatter Tee, Splat Camo, Dip-Dye, Pro Jersey (team panels, number) and Track Top.
  - The emblem is a squid glyph inside an ink splat, placed per pattern (mats.js:382–410, 645–660).
- **Presets (10; style.js:71–82)**: Rookie, Dash, Pip, Coral, Marlo, Riptide, Nori, Suki, Kelp, Skipper.
- **Team colour** is applied by `setColor` (character.js:942–957) to the tentacles, the painted hairline (×0.55), outfit accents, tank ink, the squid, weapon ink parts, the bomb and the charger coil.

## 2. Character build
- **Heights**: head top ≈ 1.39 m. `KID_H` is 1.32 (used for LOD); `CHAR_H` is 1.62 including the tallest hair.
- **Skeleton: 87 bones** (geo.js:32–125). All rest orientations are identity, with 4 influences per vertex. I counted the 87 from the bone lists in the code.
  - 25 core bones: hips 0.64, spine 0.745, chest 0.86, neck 0.992, head 1.05; clavicles ±0.035/0.952; shoulders ±0.146/0.946; elbows ±0.17/0.736; wrists ±0.184/0.542; hip joints ±0.078/0.622; knees ±0.081/0.347; ankles ±0.084/0.085; plus eye, brow and mouth helpers.
  - 24 hair bones (8 strands × 3).
  - 38 extras: thumb and 4 fingers × 2 joints × 2 hands, toes, jaw, cheeks, ears, hemF/B, tank, and 8 hairTips.
  - Hair bone rest positions differ **per style**.
- **Limbs**: upper arm 0.212, forearm 0.195, thigh 0.275, shin 0.263. Hands rest in a power grip around a Ø2.8 cm handle (`HAND.hole`), and every weapon grip is built to fit it.
- **Head** (character-face.js:33–38): a "mochi" shape, 0.356 wide × 0.352 tall × 0.33 deep, about 26 % of body height.
  - It is widest at the cheek line, with a small tucked chin, a flat jaw plane, a button nose and a seamless neck.
  - The eyeballs sit in sockets and measure 10.4 × 12.1 × 7 cm, with sliding lids and two outer lash tabs.
  - Lips, teeth and tongue are modelled and hang off a jaw bone. The ears are pointed and translucent.
- **Eye mask ("visor")**: painted in the skin shader (face.js:43–52, mats.js:268–275).
  - It is near-black satin (roughness 0.48): lobes round the eyes, a nose bridge, and wings back to the ears, with a ~1.5 mm feathered edge.
  - The squid form has a real raised, glossy visor band instead (geo.js:1654–1672).
- **Materials**:
  - Skin: roughness 0.6, sheen, wrap SSS, plus blush, a lip line, freckles and a team-colour hairline.
  - Cloth: roughness 0.82, with per-fabric classes.
  - Tentacles and squid ("gummy ink"): roughness 0.3, clearcoat 1, faked back-light translucency, lighter tips.
  - Eyes: clearcoat, with pupil dilation.
  - Skin, cloth and hair all get a sky-tinted fresnel rim (character.js:144–164).
- **Ink tank**: a glass capsule, radius 6.9 cm × 19.6 cm, at (0, 0.848, −0.176), tilted −0.1, on the `tank` bone.
  - It has anodised caps, collars with team O-rings, a team valve knob, a gauge and a harness.
  - Fill height is ink × 0.18 m, with a meniscus.
  - The emissive blinks at 3.2 Hz on low ink and pulses at 1.6 Hz when the special is ready (:3647–3661).
- **Hurt splotches** (mats.js:46–59): bind-space fbm noise, thresholded at lerp(1.0, 0.47, hurt), turns into glossy enemy colour with a dark rim.
  - hurt = max(hit flash, 1 − hp/max) (actor.js:929).
  - Invulnerability shows as a white 6 Hz flash.
- **Held props** (character-weapons.js; parts driven by `animateWeapon` :676–788):
  - shooter 3.7k tris (trigger, bolt, ink can, LED)
  - blaster 4.6k (pump, gauge, bulb)
  - charger 4.3k (bolt, scope glow, coil)
  - roller 2.6k + drum 1.7k
  - dualies 2.4k ×2 (slides)
  - slosher 2.8k (ink surface stays level)
  - splatling 4.2k (barrels spin at 14–64 rad/s)
  - bomb 1.6k

## 3. Squid form
- **Mesh** (geo.js:1578–1680):
  - Mantle 0.41 m long (max radius 0.131, depth ×0.86) with arrowhead fins, and a dark visor band carrying two painted eyes.
  - 10 flattened arms (8 × 0.11–0.15 m, plus 2 back feelers ×1.3) with suckers and curled tips.
  - The arms wiggle through a travelling wave in the vertex shader.
- **Motion** (`_updateSquid` :3519–3621):
  - Dry ground: the squid stands on its arms (pivot 0.165) and hops once per 0.72 m travelled. Each hop is 14 % anticipation squash (−20 %), 72 % air (up to 0.14 m, +16 % stretch) and 14 % landing squash. Idle bob is ±3.5 %.
  - Swim, as others see it: the squid lies flat with its centre 8.5 cm under the surface, so only 2–3 cm of back breaks the ink. That is the dorsal ripple remote viewers see, and its eyes and visor are hidden from them.
  - Swim motion: undulation speed is lerp(5, 14, v/11) rad/s, it rolls into turns, and stretch is 1 + 0.2·v/11.
  - Swim, as the local player sees it: a ghost copy is drawn with depth test GREATER at 42 % opacity plus team glow, so the silhouette shows through the ink (mats.js:1497–1500).
  - Climbing: belly to the wall, side-roll of sin(11t)·0.16, and a 14 Hz bob.
  - Fast and airborne: a dolphin arc following the flight path, stretched up to ×1.22.
- **Kid ⇄ squid gesture** (`_updateFormScales` :1338–1358, keys :383–386; interpolated Catmull-Rom through the keys):
  - Dive, kid side: Y scale 1→0.82→0.34→0.16 at 0/0.03/0.07/0.095 s, XZ 1→1.1→1.4→1.2. The kid is hidden from 0.07 to 0.1 s. It throws its free arm up, dips and squints.
  - Dive, squid side: it appears from 0.045 s (35 ms grow). Y goes 0.3→0.72→1.3→0.9→1.045→1 at 0.045/0.08/0.13/0.2/0.28/0.38 s.
  - Emerge, squid side: Y 1→0.72→1.42→1.6 (XZ →0.62), gone by 0.095 s.
  - Emerge, kid side: it appears from 0.045 s (55 ms). Y goes 1.36→1.13→0.88→1.05→0.985→1 at 0.045/0.1/0.16/0.24/0.32/0.42 s, XZ 0.68→0.9→1.09→0.975→1. Out of a swim it rises 0.3 m. The tentacles fling up, an arm swings out, the ears perk and it grins.
  - If the form toggles mid-gesture, the new gesture re-enters its timeline at the matching point (:1361–1368).
  - Gameplay allows the first shot 0.07 s after emerging.

## 4. Animation
**Architecture** (character.js:1–16, 1580–1736, 2918–3158):
- A pose buffer of roughly 110 channels is built from additive layers: idle → locomotion → lean springs → air → weapon hold/aim/recoil → one-shots → look/face.
- Dances are blended on top, followed by a post-pass "life" layer.
- The pose is then applied in this order: kid scale → pelvis-reach solve → torso FK → stabilised head (82 %) → analytic two-bone IK with poles (:3362–3399) → face → hair → tank → jiggle → fingers.
- Springs are parameterised by frequency (Hz) and damping ratio ζ (:82–105).
- Input is AnimState (CONTRACTS §1). Velocity and acceleration are measured from the root.

**Locomotion**
- **Gait** (:1281–1296):
  - runW = smoothstep(1.7, 4.3, v). Duty (share of each step with the foot planted) goes from 0.62 to 0.30.
  - Cadence is 1.1–4.4 strides/s: 1.6/s with a 0.62 m stride at 1 m/s, and 3.4/s with a 1.77 m stride at 6 m/s.
  - Foot lift is 5→20 cm. Walking starts above 0.62 m/s and stops below 0.3.
  - In enemy ink, steps are shorter, higher and hunched.
- **Feet** (:1454–1575):
  - Planted feet are locked to the world, so they never slide. Swings use min-jerk curves toward predicted landings (from velocity, acceleration and yaw rate).
  - The rear foot takes a 0.15 s first step. Catch-up steps take 0.13 s.
  - Settle steps (0.15–0.3 s) fire after stops or turns when a foot is more than 6.8 cm off. Idle shuffles happen every 5–13 s.
  - Each foot raycasts the ground and aligns to its normal, with heel and ball roll.
  - The pelvis drops up to 0.26 m so both ankles can reach. Toes stay flat as the heels peel.
- **Body** (:1612–1694):
  - The pelvis sits 2.4 cm lower when walking and 6.4 cm lower when running, and bobs at twice the stride rate.
  - Hip yaw of 0.11→0.2 rad is countered by the spine and chest.
  - Forward lean is 0.05→0.3 rad. It is 55 % less when aiming, and the lean reverses when backpedalling.
  - Strafing twists the hips up to 0.8 rad and banks into the direction of travel.
  - Each footfall adds a 2.4 % squash.
  - Arm-swing springs run 0.3→0.95 rad at 3.2→4.8 Hz, with elbows near 90° when running.
- **Lean springs** (:1643–1657): pitch from acceleration at 2.2 Hz (−0.36…0.3), bank into turns at 2.0 Hz (±0.34), and pelvis lag. A hard brake (below −26 m/s² at more than 3 m/s) triggers a skid crouch.
- **Idle**:
  - A soft-knee stance, with a weight shift every 3.2–7.2 s (0.7 Hz spring).
  - Breathing runs at 0.26→0.72 Hz as exertion rises, with occasional sighs.
  - After 3–6 s idle, a fidget plays every 4–9 s (:2262–2343): mask adjust 1.35 s, weapon twirl 1.2 s (per weapon), shoulder looks 2.3 s, stretch-yawn 1.9 s, tank tap 1.3 s, toe bounce 1.25 s, ink shake 0.95 s.

**Air and landing**
- A jump starts with a squash and a "hup!" face. Running jumps become leaps: the lead knee drives up and the legs pass while falling.
- `_poseAir` (:1741–1789): push-off over 0–0.2 s, a tuck at the apex, and the legs reach down once the ground is within 0.95 m. After 0.4 s of falling the arms windmill.
- `land(speed)`: amp = clamp((v−2.5)/13, 0.12, 1).
  - Above 0.3 it adds an absorb squat lasting 0.3–0.68 s.
  - Above 0.7 a hand goes to the deck.

**Weapon poses** (HOLD table :233–315, `_poseWeapon` :1793–1940)
- Each weapon defines grip anchors for carry, run, aim, raise and lobby. The aim anchor rotates about (−0.03, 0.93, 0.05) by the aim pitch, clamped to −0.8…1.0.
- The right arm IKs to the grip and the left hand to the foregrip; the shoulder protracts when the hand falls short.
- Each weapon has its own aim stance. Sway springs are scaled ×0.3 while aiming, and the aim pose holds for 0.5 s after the last shot.
- **Recoil springs** (kick rad / back m / Hz / ζ):
  - shooter 0.09 / 0.04 / 6.5 / 0.78
  - blaster 0.42 / 0.075 / 3.4 / 0.7
  - charger 0.22 / 0.06 / 4.2 / 0.62
  - roller 0.04 / 0.012 / 9 / 0.45
  - dualies 0.07 / 0.03 / 7 / 0.8, per hand
  - splatling 0.035 / 0.02 / 8 / 0.8
- **Per-weapon details**:
  - Blaster: the pump goes back over 0.14–0.29 s and returns over 0.33–0.46 s, with the support hand riding it.
  - Charger: sway shrinks as the charge builds, trembles at full charge, and the cheek goes to the scope.
  - Splatling: spin-up leans back while the muzzle rises from 0.42 rad low; while streaming it leans in.
  - Roller: a push pose leaning 0.17. The flick coils over 0–0.15 s, whips until 0.23 s (release ≈ 0.22), and recovers by 0.68 s.
  - Slosher: heave keys at 0/0.13/0.25/0.4/0.62 s (the ink leaves at 0.13), up on tiptoe, with the support hand off between 0.06 and 0.56 s.
  - Dualies dodge roll (0.15–0.8 s, default 0.3): a tuck and one tumble about up×direction, eased as 1−(1−u)^2.4, dropping 26 cm with the pistols hugged in. It lands wide into the turret "lock" stance.
  - Bomb: held cocked behind the head; it pops into the hand over 0.14 s, and the throw takes 0.62 s.

**Specials, spawn, hits, death**
- **Tidal Slam**:
  - The leap is a launch over 0–0.24 s, then a tuck with a forward somersault over 0.14–0.5 s, then an overhead hang. The engine rises for 0.55 s and hangs for 0.25 s.
  - The slam is a 0.07 s dive whipping the weapon down, then a crouched smash held for 0.8 s after contact.
- **Spawn** (:2164–2195): a superhero drop → a three-point landing over 0–0.55 s → a pop up over 0.3–0.8 s, blended out about 1.05 s after touchdown.
- **Hit** {x, z, amp}:
  - The torso pitches, rolls and twists away from the attacker (3.4 Hz, ζ ≈ 0.4), with a head snap, an ear flick, a hard blink, a wince and a glance at the attacker for about 1.1 s.
  - A stagger step of −16 cm fires once accumulated amp exceeds 2.6.
  - Below 45 % HP the kid slumps tiredly.
- **Splatted**: there is no death animation. The kid is hidden inside an ink-burst effect (actor.js:185–207). The attacker smirks, and allies within 14 m wince (:362–373).
- **Super jump** (actor.js:704–760):
  - A 0.75 s charge as a squid, then a flight of 1.15 + min(0.6, d/80) s with an apex of 11 + 0.08·d m.
  - The kid form returns at 82 % of the flight and lands through the normal `land`.

**Dances and emotes** (:2648–2913)
- Each kid's dance variant is (seed>>>5)%3, with a per-kid phase offset and 0.45 s cross-fades.
- **Victory**:
  - A "Pump" (8 beats at 126 bpm, 3.8 s): fist pumps, a 360° hop, then a hero pose with a wink.
  - B "Flourish" (4.6 s): a dip, a double overhead twirl on tiptoe, the weapon pointed at the camera, hand on hip, wink.
  - C "Hops" (8 beats at 150 bpm): six waving side hops, then a V-jump.
- **Defeat**:
  - A: slump, sigh, head drop (6 s).
  - B: stomps, turns away with arms crossed, peeks back (6.5 s).
  - C: scuffs, sighs, sniffs (5.2 s).
- **Idle poses**:
  - menu_idle: 8 s, with a look-around and a twirl.
  - locker_idle: hand on hip, with a head tilt.
  - lobby_pose: 7 s, wide stance with the weapon presented and a flourish.
- **Lobby emotes** (showcase.js:73–78):
  - booyah: Victory A for 2.9 s plus a 0.32 m hop.
  - wave: Victory C for 2.35 s.
  - dance: Victory B for 3.4 s.
  - flex: Victory A from its hero beat (t0 2.86) for 1.55 s, plus a hairflip.
- **Locker one-shots** (:2021–2050):
  - admire (1.6 s): looks down, tugs the hem, nods.
  - hairflip: 1.0 s.
  - wink: 0.8 s.

**Secondary motion**
- **Hair** (:3405–3514):
  - Each strand is 3 spring segments plus a floppier club tip.
  - They are driven by head acceleration (capped at 34 m/s²), head rotation, gravity and drag. ζ is 0.3 (0.24 at the tip).
  - Motion into the head is removed, twist is limited to ±0.12 rad, and there is an idle wave at 0.42 Hz.
  - The solver takes up to 4 sub-steps at 60 Hz. Jump, land, hit, dodge and hairflip each kick the strands.
- **Tank**: the bone bounces at 4.5 Hz (±1.2 cm) and sways at 3 Hz (±0.12 rad). The fill sloshes at 1.6 Hz, ζ 0.14.
- **Other jiggle**: the hem flaps at 3 Hz (±0.25 rad), and the ears spring at 3.6 Hz toward the current mood, with occasional twitches.
- **Fingers**: fist, grip, relaxed and open shapes, with a grip squeeze on each shot.

## 5. Face (:2570–2643, 3160–3255)
- **Channels**: brow angle, height and asymmetry; eye open, wink, squint; mouth curve, width, open and tilt; sneer, pucker, blush, pupil, gaze.
- **Expressions**:
  - focus (aim), grin (fire), effort, wince (hit), worry (low ink), determined (special), surprise→joy (spawn), tired, pout.
  - Micro-expression impulses (brow flash, gloat, smirk, "hmm", soft smile, sigh) layer on top. The idle ones play every 2.6–8 s.
- **Blinks**:
  - Close 60–85 ms, hold 8–38 ms, open 140–200 ms. The right lid lags by up to 12 ms.
  - 18 % are partial and 14 % are doubles.
  - The mean interval is 6 s (7.5 when aiming, 11 when charging, 2.8 when exhausted). Turns, hits and landings also trigger blinks.
- **Gaze**: saccades take 22 ms + 100 ms/rad on a min-jerk curve, with micro-saccades every 0.3–1.4 s. The eyes stay locked on the target while the head moves.
- **Attention**:
  - In a match: the aim target, then enemies within 18 m ahead, the travel direction, or the attacker.
  - In menus: the viewer 60 % of the time (85 % during victory, 15 % during defeat), a neighbouring kid within 4 m, or idle glances. Eye contact triggers a brow flash or a soft smile.

## 6. LOD (character-lod.js; character.js:729–887)
- The tier is picked from the kid's projected height on screen. At "high" quality: hero at ≥430 px (≥150 px for the local player), far below 78 px, with ±12 % hysteresis.
- Tiers cross-fade with a 0.3 s dither. Menus always use the hero tier.
- **Triangle counts** at "high" (hero · game · far). I measured these by running the geometry builders in node; the rest of this report comes from reading the code.
  - skin 29.5k · 9.8k · 2.5k
  - cloth 41.6k · 13.2k · 3.2k
  - hair 29–31k · 7–8k · 1.8–2.7k
  - eyes 3.9k · 1.4k · 0.25k
  - tank 2.5k · 0.8k · 0.6k
  - **Kid total ≈ 108k / 32k / 8.4k.** The "≤40k" budget in RIG.md is out of date.
  - Squid: 24.8k · 10.7k · 3.4k.
- **Far tier**: decimated meshes, a merged weapon (~1k), no face, fingers, jiggle or breathing, and hair updated every other frame.

## 7. Showcase (showcase.js)
**Pedestal (loadout / locker / hub)**
- **Stage**: the pedestal is a studio scene drawn over the live world.
  - The drum is R 0.64 m with a 9 cm bevel, a team-glow groove ring, and a 1.4 cm team ink coat with 14 drips. It rises in over 0.6 s.
  - Lights (:916–1007): warm key 2.75 from front-left (casts shadows), team-coloured rim 3.4 from back-right, cool rim 1.9 from back-left, fill 0.5, hemisphere 0.8.
- **Turntable**: dragging spins it at 0.011 rad/px with momentum; after 2.4 s it eases back to a full turn. It sways ±0.17 rad, and the kid stands at yaw −0.45 (a ¾ view).
- **Entrance**: the kid bursts up out of the pedestal from −1.45 m to a 0.3 m peak in 0.4 s, splashes, and lands into lobby_pose.
- **Weapon change**: a 75 ms squash, then a 0.46 s hop (0.3 m) with a full twirl. The new weapon pops in mid-air (0.34 s), there is a splash on landing, and the camera punches in (dolly −7.5 %).
- **Look change** (:1159–1178, 1390–1421):
  - Hair, eyes, skin or outfit: an 85 ms squash, the swap happens under an ink crown with sparkles, then a 0.34 s twirl hop (outfit +360°, hair −360°), then admire, hairflip or wink.
  - Preset or shuffle: the kid hops, turns squid, dives into the ink and bursts out in the new look, followed by 1.7 s of victory.
  - Changes queue behind each other.
- **Camera** (:2771–2803): FOV 25 (23 in the locker). The kid fills 60 % (56 %) of screen height, to the right of the UI panel. There is a 1.45 s intro orbit and dolly, and 0.75 s glides between modes.

**Results podium**
- Drums at (0, 0) R 0.7 top 0.72; (±1.34, −0.14) R 0.63 top 0.46; (2.55, −0.36) R 0.56 top 0.22.
- Win: kids drop 3.1 m at 0.46 + 0.13i s and land into victory. Confetti cannons fire at 0.98 and 1.3 s, then a tapering rain, and 7 ink bombs splat onto the drums.
- Lose: kids rise already slumped, under cool light and an ink drizzle.
- FOV 22.

**Portraits**: head, bust, face and body tiles at FOV 18 from a ¾ view, cached.

## 8. Lobby set (lobbySet*.js) and choreography
- **Setting**: a back alley behind an INK & SKATE shop, at blue hour just after rain.
  - The alley spans x −4…4 and runs from z +14 to the street mouth at −34.
  - A brick walk-up (13.2 m) is on the left and the shop (15.6 m) on the right. The cross street has shopfronts, a green pharmacy cross and sodium lamps.
- **Loading dock** (the rivals' riser): x −1.35…4, z −10.5…−1.9, 1 m high, with hazard nosing and 3 stairs.
- **Props**: dumpster, trash bags, vending machine, crates, speaker stack, cones, bike, steam vent, fire escapes, dripping AC units, graffiti shutter, posters, team-colour splats, 12 puddles.
- **Ambient life**:
  - Team-colour neon signs: INK & SKATE (which buzzes) and a squid blade sign.
  - Swaying string lights, a moth, drips into the puddles, and headlight sweeps every 7–14 s.
- **Lighting** (:606–637):
  - A warm key spot, the only shadow caster, and door spill through a cookie.
  - A cool rim from the street mouth, one neon point light per team, top light from the bulbs, and a blue hemisphere.
  - A half-resolution planar reflection on the wet ground, and haze shifting from blue to sodium.
- **Cameras**:
  - Room camera: (−2.45, 2.25, 10.4) → (−0.95, 1.2, −1.7), FOV 32. The camera body is fixed; zoom and lens shift fit the marks and nameplates, with a handheld drift.
  - Hub camera: (−1.2, 1.1, 5.6) → (0.39, 1.0, 0.86), FOV 30. The hub spot is (1.7, 0, 0.9). Glides between them take 1.7 s.
- **Marks** (all face the camera; arrival lanes never cross):
  - Your team, on the asphalt: you at (0.51, 0.35), then (−0.51, 0.05), (1.77, 0.05), (−1.55, −0.35).
  - Rivals, on the dock at y 1: (0.62, −2.6), (−0.70, −2.75), (2.00, −2.6), (3.30, −2.4).
- **Choreography** (showcase.js:2144–2508):
  - **Arrival**: every 0.62 s a player swims in as a squid at 10 m/s leaving an ink trail. They leap 2.3 m (0.5 s, 0.62 m high), turn into the kid at 42 % of the leap, and splash down facing the camera. Neighbours glance over.
  - **Leaving**: the kid turns, hops, dives and swims out. A team swap recolours the kid in the splash.
  - **Idle**: kids alternate between menu_idle and locker_idle.
  - **Ready**: a hop and a Victory A burst, then lobby_pose.
  - **Countdown**: everyone squares up and the lens leans in 5 %.
  - **Launch**: front-centre first, with 70 ms between kids. Each does a 0.13 s crouch, turns squid, and rockets up (y = 7x + 26x²) for 0.55 s. The alley is empty after 0.75 + 0.07(n−1) s.

## 9. Roblox port notes
**Rig**
- Use a custom **StarterCharacter**: player avatars would break the proportions, the tentacles and the team colour. Remove the default Animate script.
- Build it on an **R15-style Motor6D topology**:
  - HumanoidRootPart → LowerTorso (hips), UpperTorso (spine + chest), Head (neck + head), then arms and legs.
  - Skin it the R15 way so joints deform smoothly.
  - Put about 36 **Bones inside the parts**: fingers, toes, jaw, cheeks, ears, hem, tank, eyes and brows.
  - Fold clavicle motion into the shoulder Motor6D translation.
- Having a real Head part and hand parts gives standard hat welds, weapon Motor6Ds (for twirls), and `IKControl` on Motor6D chains, which is the well-trodden path.
- Don't hang props on Bones. Attachment constraints appear to read a Bone's un-animated WorldCFrame, so check this before relying on it.
- Make the hair **one accessory MeshPart per style variant**, each carrying its own chain bones (up to 8×3 plus tips), because rest positions differ per style.
- **Limits**:
  - 4 influences per vertex (the same as the source) and roughly 20k triangles per imported MeshPart.
  - **Bones and Motor6Ds cannot scale.** Every squash or stretch (the transform gesture, landing squash, squid hops, blink-by-scale) has to be rebuilt as stretch-by-translation bones, FACS lid poses, MeshPart.Size changes on rigid props, or a swap hidden under an ink burst.
  - There are no vertex shaders, so the squid's arm wiggle needs bones (10 × 2).

**Blender assets**
- Body and head, with dynamic-head FACS poses and the mask baked into the texture.
- One outfit mesh.
- The tank, with glass and fill as separate parts.
- Eyeballs.
- 16 hair meshes: 8 bare and 8 under-hat, one per style fitted to the lowest rim (the source fits each hat separately).
- 3 rigid hats.
- The squid, with a mantle stretch chain.
- 7 weapons and the bomb, with named moving parts.

**Triangle budgets** for 8 kids on mobile:
- In a match: about 8–10k triangles per kid including the weapon (close to the source's far tier), at most 6–8 MeshParts, with RenderFidelity Automatic.
- In the showcase or lobby: 15–20k per kid.

**Authored clips vs procedural Luau**
- **Authored clips** (Blender → FBX → Animation Editor, or Moon Animator):
  - All dances and emotes, the menu and locker idles, and lobby_pose per weapon.
  - Fidgets, plus admire, hairflip and wink.
  - Spawn landing, Slam, and bomb throw.
  - Roller flick, slosher heave, blaster pump, and the dodge roll.
  - Heavy landing, and air poses as single frames blended by vertical speed.
  - Fallback walk and run cycles for distant kids.
- **Procedural Luau**, run on each client for every visible kid:
  - Foot planting and leg IK: port `_updateFeet` and `_solveLimb`, or use IKControl with a pole.
  - The weapon anchor from the HOLD table plus aim pitch plus recoil and sway springs, feeding the hand IK targets.
  - Lean, brake and hit springs.
  - Head look (IKControl LookAt).
  - Hair, tank, hem and ear springs.
  - Squid orientation.
  - Write `Transform` after the Animator has run (RunService.PreSimulation), and reduce detail with distance the way `lifeLv` does.
- **Face → FaceControls**:
  - blink/wink → Left/RightEyeClosed
  - squint → CheekRaiser
  - brows → Inner/OuterBrowRaiser, BrowLowerer
  - smile/frown → LipCornerPuller/LipCornerDown
  - mouth open → JawDrop
  - sneer → UpperLipRaiser
  - pucker → Pucker
  - gaze → EyesLook*

**Materials**
- SurfaceAppearance has no clearcoat, SSS or translucency.
- Skin tone: MeshPart.Color with AlphaMode Overlay.
- Outfits: 10 prebuilt SurfaceAppearances with the team regions left transparent, so MeshPart.Color supplies the team colour.
- Tentacles: Color = team colour, low roughness.
- Hurt: an enemy-colour Highlight whose opacity follows the hurt amount (at most 31 Highlights per client), or a splotch shell mesh.
- Swim ghost: a local-only AlwaysOnTop Highlight.

**Replication**
- `Transform` writes don't replicate. Every client animates all kids from replicated state (position, velocity, form, aimPitch, firing/charge, ink, hp, special) plus one-shot events (shoot, land, hit with direction, dodge, throw, special, spawn, emote).
- Pack the style into one integer attribute (3+4+4+3+2+2 bits; leave headroom, since the tables grow) plus the weapon, and persist both in a DataStore profile.
- Keep the tables append-only and clamp on the server like `resolveStyle`. Port FNV-1a and mulberry32 so bot looks match.
- MeshId and SurfaceAppearance maps can't be set from scripts at runtime, so clone prebuilt parts instead.

**Showcase and lobby**
- **Locker, loadout and results**:
  - Build them on a **hidden physical stage** and cut the camera to it. Use spot and point lights with Future shadows, ParticleEmitters for confetti and sparkles, and a Neon groove.
  - Roblox cameras have no lens shift, so pan the camera to put the kid right of the UI.
- **ViewportFrames**: use them only for the static portraits, since they have no shadows, particles or local lights.
- **Online lobby**:
  - Make it its own place, with the alley built in Studio: Neon plus PointLights, and a glossy MaterialVariant with puddle decals in place of planar reflections, plus Atmosphere and Bloom.
  - Leave the real characters unloaded. Each client spawns anchored puppet kids (AnimationController plus the same animator) on the 8 marks from replicated lobby state and runs the choreography locally.
  - On launch, play the 0.75 s jump-out, then teleport to the match's reserved server.
