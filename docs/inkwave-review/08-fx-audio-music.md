> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.
> **Editor's note (verified in the Roblox creator docs, `audio/assets.md`, 2026-09-29):** the upload caps are **100 free audio imports per 30 days unverified, 2,000 if ID-verified**. The formats are .mp3/.ogg/.wav/.flac, each under 20 MB and 7 min. The "sound sheet" packing idea at the end is still useful for an unverified account, but it isn't needed once you're verified.

# INKWAVE → Roblox: VFX · Screen FX · SFX · Music

Sources: `src/fx/{fx,fxHooks,screenfx,swimWake}.js`, `src/audio/{audio,music,bossAudio}.js`. Also `src/core/renderer.js` (bloom/grade), `src/game/cameraRig.js` (shake) and `src/main.js` (audio routing).

Conventions used below:
- Units are m, m/s and s.
- **q** = `QUALITY.particles` (low .4 · medium .7 · high/ultra 1; floor .25). It scales nearly every count.
- **w.35** = colour lerped 35% toward white.
- **×4** = HDR colour multiplier. Glows are pushed past the 2.4 bloom threshold this way.

Everything here is client-side cosmetic. Every recipe distance-culls against the camera, typically at 24–45 m.

## 1. FX engine (fx.js)
- **Caps** (699-706):
  - droplets 2600q · puffs 520q · glows 300q · rings 300q (+48 immediate) · shells 32 · beams 10 (+8 immediate) · motes 300q
  - 96 delayed stages; at most 1100q collision tests per frame
  - Full pools recycle: droplets reuse slot `(i+=7)%cap`, the other pools overwrite a random slot.
  - 7 draw calls total. Gravity is 17 × a per-particle factor; droplet drag is .35/s.
- **Droplet** (71-148, 812-863): a glossy, translucent ink-sphere impostor.
  - Stretched along velocity: 1+min(.062·speed·k, 2.3k), with ±14% wobble. It becomes a teardrop once stretch passes 1.15.
  - Pops in over ~30 ms and shrinks out over its last .12 s.
  - Shading: dark rim, back-lit glow, sky Fresnel, sun glint. A matte variant is used for dust grains.
- **Landing** (778-810):
  - Paint-flagged drops call `paint.splat(r = clamp(2.4·size, .12, .45))` (main.js:125-130). This is switched off online.
  - Other drops ≥.014 m within 26 m call `paint.speck(min(.11, 1.7·size))` (fxHooks.js:50).
  - Drops with size >.03 ripple the ink surface (amp .0016+.05·size, .42 s). Without a paint system, a RIPPLE decal is drawn instead (772).
  - Drops >.075 bounce off 1-2 beads. Hits on the sea leave a pale ripple ring.
- **Puffs** (alpha billboards, 170-241):
  - Kinds: MIST, CLOUD (bright top, dark belly), FEATHER, GHOST (finned squid mantle, 2 shiny eyes, 4 wavy tentacles), DUST.
  - Motion: drag ~2.2/s, buoyancy, optional sway, spin ±.6 rad/s.
  - Size eases out from s0 to s1. Fade-in .08 s; fade-out follows 1−t².
- **Glows** (additive): SOFT (radial + hot core), STAR (4-point cross + diagonals), BUBBLE (rim + specular dot), HALO.
- **Rings** (decals aligned to the surface normal; 300-388). Radius eases in from .22–.55 of its final size.
  - WAVE: thick wobbly ink band that thins as it spreads, with 18 beads on the rim.
  - RIPPLE: thin line. DISC: blot. DUST. BLOT: spiky glossy splat. THIN: shock line.
  - DANGER: rim at .955R; 16 dashes spinning at .5+1.8k rad/s; outward pulse at 1+4k Hz; fill .1+.24k; dark outline.
  - TARGET: rim at .94R; inner ring at .56R; 4 inward chevrons spinning 1.2 rad/s; contracting pulse at 1.1 Hz; blinking core.
- **Shells** (391-480): an opaque glossy ink sheet that balloons from r0 to r1. It tears into holes and ribbons as a noise threshold rises, and is darker inside. A *crown* is an open bowl flaring along the surface normal.
- **Beams** (483-529):
  - Geyser: bulging, taper 1→.55, streaked. It rises over the first 31% of its life, with alpha (1−t)^1.6.
  - Pillar: immediate-mode, with scrolling streaks.
- **Motes** (532-572): 300q sunlit specks in a 16 m box that wraps around the camera. Wind (.28, .05, .12) m/s, size .011–.03 m, brighter when looking toward the sun.
- **Colours** (585-589): DUST #b8a98f, GRAIN #b9ae9c, FOAM #eef9ff, WATER #bfe9ff, FEATHER #f3f0e8. Ink uses the team colour (defaults #ff8a14 / #2f5bff).
- **Shared building blocks:**
  - crown (1203): n·q drops around the normal, up .7–1.6, out .6–1.2, 1.2 s.
  - dustRing (1218): DUST puffs .16–.26→.5–.85 m, .55–.9 s.
  - grains (1227): matte drops .01–.022 m.

## 2. FX catalogue — recipe:line · contents · **trigger**

**Contract API**
- burst 1241 · count·q drops (default 12 at 4 m/s, size .1, cone spread·90°, 1.6–2.2 s) + 45% satellites. Crown shell if count ≥4: .35→1.1·splash, where splash = size(1.6+.5√n). Ripple; optional WAVE ring or mist. **Triggers:** shot impacts (weapons.js:1222: 5 drops at 3 m/s, size .07; blast 14 at 5 m/s), wall hits, slosh landings, squid transforms and jumps in ink, sea falls (WATER), super-jump launch and land.
- ring 1278 · WAVE decal (r 1.5, .35 s) snapped to a surface. Skipped if there is no surface.
- explosion 1295 · Rv = min(R, 2.4), spd = √(R/3).
  - Glows: ×4.5 .4→.85Rv (.12 s), plus ×1.15 .9→1.6Rv.
  - Shell .2→.78Rv (.34 s).
  - Drops: 26q ligaments (.03–.06, (6–13)·spd, 30% paint); 6q gloops (.07–.105, 2.2 s, all paint); 18q fine spray.
  - Ground ripple and 4q mist puffs.
  - **Triggers:** Splat Bomb (R 3.1), blaster burst, Tidal Slam (R 5.2).
- splatted 1342 · glow ×3.6 .8→1.6; shell .28→.9; drops 30/7/22; 3 puffs; ripple. **Trigger:** death (actor.js:198), in the killer's colour.
- wake 1361 · k = speed/11.8. Each call emits (.5+3k²)q rooster-tail drops (up 1.5–2.8+1.5k, .016–.046 m, .6 s) plus bubbles. **Trigger:** every .05 s while swimming (actor.js:937).
- swimCarve 1381 · a spray fan off the outside of hard turns (yaw rate >3.2 rad/s).
- muzzle 1391:
  - Shooter: glow ×4 .2→.38 (70 ms) + a ×1.2 glow; 5q drops (16° cone, 6–13 m/s, .28–.4 s); mist.
  - Blaster: glow ×4.5 .35→.7; THIN ring .55 flying forward; 9q drops (23°); 2 puffs.
  - Charger: STAR .7→.4; THIN .38; 5q drops (8°, 10–18 m/s).
  - **Trigger:** every shot (weapons.js:632-634, 784; `weapon:fire`).
- spawnFlash 1437 · geyser r 1.15 h 10 (1 s); glow ×4 2.2→3.8; WAVE 2.8 + THIN 3.6 (+.12 s); 40q drops up at 7–16 m/s; 8q puffs; 6 stars. **Trigger:** respawn (actor.js:153).
- rain 1466 · R²·8.5·q drops/s falling at 15–20 m/s, stretch 3.2. **Trigger:** Ink Tempest, every frame (weapons.js:1309).

**Movement**
- footstep 1489 · three variants by surface. **Trigger:** actor:footstep; the fallback fires every .45+.12·hs m of stride.
  - Dry (≥3.2 m/s): DUST puff .1–.15→.34–.48 (.5–.7 s) + 2 grains.
  - Own ink: (2+2.5k)q drops, where k = speed/7, + ripple.
  - Enemy ink: 3q slow heavy drops + a sluggish ripple + sizzle.
- land 1525 · k = (speed−3)/12. **Trigger:** actor:land at ≥3.5 m/s.
  - Dry: DUST ring .8+1.1k + (4+6k) dust puffs + grains.
  - Ink: crown of (8+16k) drops at 2.4+2.2k m/s + crown shell + ripple.
- jumpOff 1548 · ink: 8q drops up + ripple; dry: 2 dust puffs, grains, DUST ring .45. **Trigger:** actor:jump.
- formPop 1571 · puff .22→.62, camera-facing THIN .5, 5q drops. **Trigger:** actor:form (not in own ink).
- dive 1588 · crown of (10+.6·speed), crown shell, ripple, 3 bubbles. **Trigger:** actor:dive.
- emerge 1597 · 8q drops up + ripple, then .5 s of drips off the body. **Trigger:** actor:emerge.
- bubbles 1609 · BUBBLE glows .04–.08→.1, .3–.55 s, rising. **Trigger:** idle swimming, every .35 s.
- climbDrip 1620 · a drop sliding down the wall (1.4 s) + ripple. **Trigger:** every .07 s while climbing.
- climbPop 1629 · 10q drops up and over. **Trigger:** topping a wall.
- hurtDrip 1642 · enemy-ink drops falling off the body. **Trigger:** 7·(1−hp/100) per second once more than 8% hurt.
- enemyInkSizzle 2159 · 1–2 bubble glows at the feet. **Trigger:** every .11 s standing in enemy ink.

**Combat**
- hitSplash 1649 · k = clamp(dmg/60, .3, 1.5). Shell .08→.26+.12k toward the shooter; (6+8k)q drops, a third splashing back and the rest carrying through; flash ×2.6 (70 ms); mist. **Trigger:** non-lethal hit, at the victim +.95 m, in the attacker's colour.
- ghost 2120 · GHOST puff w.3 .55→.85, 1.5 s, rising .5 m/s with sway. **Trigger:** splatted (plus waterSplash if drowned).
- specialSparkle 2148 · STAR glints .26–.38→.07 orbiting at r .38–.56, rising. **Trigger:** special gauge full, at 12 Hz for the local player and 9 Hz for others. special:ready fires a burst of 10 + THIN 1.3.

**Weapons**
- shotTrail 1678 · mist puff .07→.21 (blast .15→.45), .26 s (blast .4), + a micro-drop 35% of the time (blast 80%). **Trigger:** every .8 m of shot flight (blast every .55 m), max 48 per frame.
- sloshTrail 1916 · drops every .45 m for the wave head, every 1 m otherwise.
- sloshImpact 1927 · crown shell .3→1.05, 18q surge drops (30% paint), 5q painting gloops, deep ripple. **Trigger:** wave head lands.
- chargeGlow 1691 · muzzle glow .07+.2k, flickering and whitening ×(1.5+2.5k); (10+36k)/s sparks converging within .17 s. **Trigger:** charger charging.
- chargeFull 1705 · STAR 1→.5, THIN .6, 8 sparks. **Trigger:** charger reaches full charge.
- laserDot 1719 · immediate STAR + BLOT .12+.12k. **Trigger:** laser-sight hit point.
- beamTrail 1745 · mist every .75 m (max 40) + drizzle. **Trigger:** charger shot.
- beamImpact 1727 · glow ×4, STAR, WAVE .55+.6c, THIN .9+c, (8+10c)q drops. **Trigger:** charger shot impact.
- rollerSpray 1762 · 30k·q drops/s across the 1.1 m drum (30% paint) + edge puffs. **Trigger:** rolling.
- flickCurtain 1779 · 30q drops fanned ±27°, 6–11 m/s; the big ones paint. **Trigger:** roller flick, at most once per .25 s.
- spinUp 1823 · barrel glow + tangential slung drops at (3+38k²)/s (30/s while streaming). spinFull 1846 · flash, THIN .46, 16q drops. **Trigger:** splatling spin-up / full.
- dodgeSplash/Skid/Plant 1868-1912 · push-off: 14q drops + crown shell; skid: (10+46f)/s; plant: 9q + ripple. **Trigger:** dualies roll.
- dryFire 1686 · grey wisp. **Trigger:** lowink.

**Bombs and specials**
- dangerRing 1800 · immediate DANGER ring r 3.1, k = fuse progress. **Trigger:** every frame of the fuse.
- beepPulse 1801 · glow + a ground THIN ring at full radius. **Trigger:** each beep (every .3−.2k s).
- bounceSplash · crown of 6 drops.
- Tidal Slam, in phase order:
  - slamLaunch 1950 · WAVE 1.5 + 18q drops up.
  - slamCharge 1966 · glow + converging stars (hang phase).
  - slamFall 1979 · speed streaks (fall phase).
  - slamWave 1989 · WAVE 1.45R, THIN 1.85R (+.1 s), DUST ring 1.1R + 14 puffs, 20q painting gloops .1–.16, geyser r 1.3 h 5.5. **Trigger:** special:slam, layered on top of explosion.
- Ink Tempest:
  - stormStart 2010 · (10q+2) mist puffs blasting out, glow, THIN 1.4R.
  - rainSheet 2023 · bright streaks R²·3.2·q/s at 19–23 m/s.
  - stormPuddle · 16 ground ripples/s.
  - stormFlash · a flicker in the cloud every .5–1.7 s.
- Super jump (charge lasts .75 s):
  - superJumpCharge 2047 · star swirl at (24+30k)/s, drops, glow.
  - jumpMarker 2097 · TARGET ring r 1.5 + pillar r .5 h 9 at the destination.
  - superJumpLaunch 2067 · geyser r .9 h 12, WAVE 2.2 + THIN 2.9, 30q drops at 9–16 m/s.
  - superJumpTrail 2088 · every frame in flight.
  - superJumpLand 2104 · WAVE 2.4 + THIN 3, crown of 26, crown shell .2→.9, glow, dust.

**World**
- waterSplash 2126 · WATER crown 22s, FOAM ripples 1.2s + 2.2s, disc, puffs, plume. waterPlop 2141 · **Trigger:** projectiles hitting open sea.
- seaSpray 2173 · (16+20s)q FOAM drops shot up at (7.5–12)·(.75+.3s) m/s over the deck edge, + (5+4s)q foam plumes + ripples. **Trigger:** every (.3–.8)/seaState s, at a deck edge 2–48 m ahead of the camera. Off on the marina map.
- feather 2195 · .24 m, lives 11–15 s, sinks ~.45 m/s with sway. **Trigger:** every 7–16 s ahead of the camera.
- Swim wake (swimWake.js:8; levelMaterial.js:662-715) · up to 4 swimmers, with a trail point every .75 m (1.15 s life).
  - Each trail segment sheds an expanding ripple (r .1+.95·age); together they form a V-wake.
  - A glossy mound sits over the body (h .05, length .3+.2·speed), plus a bow ridge.
- `glint` and `mist` exist but are never called.

## 3. Screen FX
- **Post stack** (renderer.js:126-134): HDR → GTAO → UnrealBloom (strength .28, radius .45, threshold 2.4; sunset theme .4/.55/1.7) → Grade → ScreenFX → NeutralToneMapping (exposure .94).
- **Grade** (renderer.js:14-59; themes in environment.js:50/69/94). Values are listed day/sunset/golden:
  - exposure .9/1/.95
  - saturation 1.1/1.05/1.05, plus vibrance .12 on muted colours only
  - log contrast 1.09/1.07/1.1
  - split tone (cool shadows, warm highlights) on neutral colours only
  - vignette .2/.28/.22
  - Low HP (<55): up to −36% saturation and −20% brightness at the rim (main.js:955).
- **ScreenFX** (screenfx.js) runs only for the local player, only during a live match, and switches itself off when idle.
  - Motion scale I = cameraShake setting × (.35 if prefers-reduced-motion). It multiplies streaks, stretch, zoom punch, blast and chroma; aura, kill flash and whiteout are scaled partially (805-834).
  - Lens ink, edge goo, heartbeat and flood are not scaled.

| Effect | Trigger | Params |
|---|---|---|
| Damage lens splat | Damage to you (gathered over 60 ms) | Size .045+.05k screen-heights (k = dmg/70). Placed on the edge toward the attacker, never over the crosshair or character. 6–9 arms, 5–9 satellites, life 1.5+.9k s. A 2nd splat if k >.7 |
| Hit kick | Damage | Chromatic split +.12+.4k (k = dmg/60). Zoom punch only if dmg ≥40 |
| Kill confirm | You splat someone | Own-colour edge flash (decays 2.4/s), chroma +.3, punch |
| Blast | Bomb (.6), slam (1.0), positional shake | k = amount·(1−(d−3)/24). Radial blur, shock-ring warp (0→.9 over .55 s) and glow at the blast's screen point, plus chroma and punch |
| Swim speed | Swimming with hs >6.5 | 96 radial streak lanes (own colour w.6), edge radial blur, barrel stretch up to .045 |
| Submerged | Swim form | Edge tint in own colour, caustic glints, UV wobble |
| Enemy ink underfoot | Standing in it | Gooey glossy band on the screen edges (up to .08 screen-heights at the bottom), plus lens drops while walking |
| Heartbeat | hp <50 (maximum at 12) | Lub-dub at 80+70k bpm. Edge vignette up to .9 with a dark red / enemy-colour tint |
| Super jump | Charge / launch / flight / land | Charge: aura ramp + slow zoom-in. Launch: whiteout .5 + chroma. Flight: streaks .55+.45·abs(cos πt). Land: punch, blast glow at low centre, flash .35 |
| Special aura | Special active | Edge rim glow + 26 flowing dash lanes (own colour ×1.6) |
| Charger focus | Charging | Edges darken by .5·(.25+.75c); a ring contracts .95→.3 at full charge |
| Spawn shimmer | Invulnerable | Rippling own-colour edge glow |
| Splatted flood | You're splatted | Killer-colour ink covers the screen in .24 s, holds to .5 s, then recedes to 17% with 19 hanging drips. Desaturate .62. Drowned: refractive sea-blue + 34 water drops |
| Respawn iris | Respawn | Own-colour cover; an iris opens from .1 to .82 s with a bright rim |
| GO pop | Match starts | Saturation +.28, chroma, punch |
| Final 10 s | Each count | Hot (1, .16, .05) edge pulse over a rising baseline |
| Time's up | Finish | Desaturate .45 |

- **Lens ink** (361-530): a metaball field (up to 220 sprites; enemy/own/water channels) rendered at ⅓ resolution, glossy and refractive.
  - A splat is a core + lumps + bulb-tipped arms + satellites.
  - Drops stick for .25–1.2 s, then slide down in stick-slip steps leaving film trails, and evaporate over .55 s.
  - Lens drops also come from enemy impacts within 2.4 m, storm rain and fast emerges.
- **Camera shake** (cameraRig.js:104-111, 200-211):
  - Each shake adds trauma += .75·amount·clamp(1−(d−4)/22). Trauma is fed in at up to 14/s and decays at 2.1/s.
  - Amplitude = trauma² × the shake setting, using smooth noise ≤4.5 Hz: pitch .014 rad, yaw .010, roll .008, position ±.025 m.
  - Sources: bomb .6, slam 1.0, your own super-jump landing .35, hits ≥40 dmg (dmg−30)/220 capped at .4, boss steps .12s, boss impacts .5s, boss defeat .9.
- **Recoil:** a pitch spring (up to .035 rad). Blaster .012, flick .007, charger .005+.013c.

## 4. SFX engine (audio.js)
- **Graph** (102-143):
  - Each voice runs distance lowpass → HRTF panner → SFX bus.
  - Each voice also sends to a shared "plaza" convolution reverb (1.5 s, 12 ms pre-delay, return .6).
  - The music bus runs through a duck gain.
  - Master: HP 25 Hz → glue compressor (−12 dB, 3:1, 3/180 ms) → limiter (−2 dB).
  - Volume sliders use a v^1.5 taper. Defaults: master .8, music .6, sfx .85.
- **3D** (194-215):
  - Inverse distance model with a 3 m reference (boss sounds 5–20 m), rolloff 1.2, no hard maximum.
  - Lowpass is 22 kHz within 10 m, halves every 13 m beyond that, and floors at 900 Hz.
  - Reverb send rises with distance (up to +.25).
  - The listener is the game camera. Your own sounds are mostly 2D.
- **Voices** (25-26, 257-352):
  - Caps: 48 one-shots and 24 loops.
  - Each sound has a per-name max; the oldest voice is stolen with a 25 ms fade.
  - Repeats within minGap (18 ms) are dropped.
  - Pitch jitter is ±jitter (default 6%). `pitch` scales the oscillators, not the timing.
  - Loops fade in over 60 ms and out over .15 s.
- **Duck** (362-376): music drops to 1−amount in 80 ms, holds, then restores over .6 s. Being splatted uses duck(.45, 2.2); boss defeat uses duck(.7, 3).
- **Grain textures** (34-79, seamless loops):
  - bubbles: rising sine blips at 230–950 Hz, 46/s
  - bright bubbles: 650–2300 Hz
  - squelch: 110–460 Hz
  - rain: 1.5–5.5 kHz, 280/s
  - sizzle: noise crackles, 450/s
- **Routing:**
  - Footsteps (main.js:473-480): surface 1 → step_ink, surface 2 → step_enemy, otherwise step_dry. Kid form only; other players only within 18 m. Volume is .7 for the local player or .45 for others, × min(1, .45+speed/8).
  - Local loops (1019-1034): swim (volume up to .6 by speed, pitch .6+hs/11.8), climb (pitch .6+|vy|/7.5), enemy_ink_sizzle.
  - Weapon loop pitch: charger_charge 1+1.5c; roll .6+speed ratio; splatling_spin .6+.85c, and 1.5 while streaming.
  - Throttles: hit_marker at least 60 ms apart; hurt at least .25 s apart.
  - ink_hit_body drops to pitch .8 for hits ≥60 dmg. blaster_pump plays .27 s after the shot.
- **Harbour ambience** (main.js:981-1016):
  - harbor_ambience is a 2D loop at .55 (.12 in the lobby).
  - A gull calls every 7–19 s, far out over the water, 12–20 m up, pitch .9–1.15.
  - Halyard Marina adds halyard_clink bursts every 2.5–6.5 s and a ferry_horn every 55–85 s, about 95 m out.
- **Match flow:**
  - Intro: music off + `ready`. Start: `go_horn` + battle music.
  - 1:00 left: `one_minute` + battle_final. Last 10 s: `final_count`.
  - Finish: `times_up`, music stops.
  - Judge: `judge_drumroll` at .8 s, `judge_reveal` at 3.45 s.
  - Results: fanfare or jingle, then the results track 2.6 s later.

### SFX catalogue
**Legend:**
- S/T/Q/W = sine/triangle/square/saw oscillator; a→b = sweep (Hz; k = kHz).
- N = noise burst, bandpass unless marked hp/lp; noise may be pink or brown. res = resonant filter.
- plip = bubble sound (sine rising ~×1.7 in 30 ms). bloops = falling sine blips at 350–700 Hz.
- **bigSplat** = S120→40 + pink lp2.5k→300 + res N1.6k→320 + bloops + hiss.
- bell = FM synthesis (ratio 3.5). brass = 3 detuned saws with a pitch scoop into an opening lowpass.
- Brackets give [gain / max voices / jitter % / reverb send].

**UI**
- ui_hover [.14/3/2/0] S1.9k→1.45k 50 ms + hp tick
- ui_click [.26/3/3/.03] S380→1.15k + T octave + tick
- ui_confirm [.2/2/0/.06] C6→G6 blips (S f/2→f in 18 ms)
- ui_back [.19/2/0/.05] G5→C5
- ui_toggle [.32/2/2/.02] Q640→540 + S1280 + tick
- ui_slider [.22/3/0/0] S2.6k 22 ms
- ui_error [.13/2/0/.02] beating Q155+163 buzz ×2

**Weapons**
- shoot_shooter [.72/8/5/.07] 3 voicings: N4.2k snap + S2.6k→820 chirp + N2.8k↓ "pshk" + S175→62 thump + res N1.7k→600 splort + plip
- shoot_blaster [.55/4/4/.1] valve click, S150→40 thoomp .3 s, pink lp, res N320→950 rising gloop, N700→2.4k whoosh
- blaster_pump [.62/3/3/.06] two metallic clacks (N3.1k + S1870/3050 + S230→120) at 20 and 190 ms + air puff
- blaster_boom [.55/4/5/.22] S110→34, crack, pop, pink lp3.5k→250, bloops, 9-drop plip patter
- charger_charge [.28/2/0/.05, loop] W250 through res bp1k + S500 + S753, 7 Hz tremolo, hp hiss
- charger_full [.24/2/0/.2] inharmonic dings G6, D7
- shoot_charger [.55/4/3/.18] hp crack, res N6k→900 "pshew", W2.6k→260 zap, S140→46 sub, .55 s splash tail (pitch 1.08−.16c)
- roller_flick [.6/3/5/.16] pink bp320→1.7k→600 heave, S120→45, 4 staggered wet slaps, bloops
- roll [.24/2/0/.04, loop] squelch texture + brown rumble + squish AM at 5 Hz
- shoot_dualies [.8/10/4/.06] snap + slide clack + "pff" + S210→80 + wet (pitch .97 / 1.05 per hand)
- dualies_roll [.55/3/5/.08] whoosh, rubber skid, ink smear, plant thump at .29 s
- slosh_throw [.6/3/5/.14] swing whoosh, rising "shloop" at .12 s, body, tearing sheet
- slosh_land [.58/4/6/.15] bigSplat + slap + drop patter
- splatling_spin [.21/3/0/.05, loop] W180 motor + Q364 whine + gear rattle gated at 30 Hz + air
- splatling_ready [.3/2/0/.18] clunk + chime G6, C7
- shoot_splatling [1/10/5/.05] 12 ms snap + short "pff" + S160→70 + fizz
- splatling_wind [.34/2/3/.08] W270→60 wind-down + vent sigh

**Ink**
- splat_small [.42/8/7/.08] S170→65 + N2.5k→1k spray + bloop + plips
- splat_big [.55/4/6/.16] bigSplat
- ink_hit_wall [1/6/7/.07] res N1.3k→500 + falling S900
- bomb_throw [1/3/5/.05] T330→210 + N500→2.2k whoosh
- bomb_beep [.2/3/0/.05] Q+S 1480 Hz, 50 ms (pitch rises 1→1.25 with the fuse)
- bomb_explode [.6/3/5/.28] S90→30 .7 s, crack, driven pink lp5k→180, bloops, hiss

**Squid / movement**
- squid_in [.4/3/6/.05] S950→240 + res N900→380 + plips
- squid_out [.48/3/6/.05] S260→1050 + res N600→1.4k
- swim [.18/2/0/.03, loop] bubbles (lowpass wobbling at .7 Hz) + brown swell
- climb [.16/2/0/.03, loop] bright bubbles + scrape AM at 7 Hz
- swim_splash [.8/3/6/.08] N1.6k→700 + S500→200 + plips
- jump [.48/3/5/.03] T+S 280→620 + whoosh
- land [.4/3/6/.03] S140→55 + res N750→420
- step_dry [.16/6/8/.02] S120→70 + N2.6k grit
- step_ink [.2/6/8/.03] res N1.3k→520 + S190→110 + plips
- step_enemy [.2/6/6/.02] slow res N700→330 + S140 + tacky click at 70 ms
- ink_drip [.18/4/12/.05] one plip (never triggered)

**World**
- gull [.2/2/10/.35] two W glides, 1450→980 and 1320→900, through a nasal bp2.3k
- harbor_ambience [.12/1/0/.1, loop] brown lp520 wash swelling at .11 Hz + pink bp2.6k hiss
- ferry_horn [.3/1/2/.55] W98 + W123.5 + Q49 (lp820), one long and one short blast
- halyard_clink [.07/6/12/.3] metal partials at 1850 Hz × (1, 2.76, 5.4, 8.93) + a bounce

**Combat**
- hit_marker [.48/4/0/0] tick + "tsk" + S1650→1250 plink. Each hit within .55 s of the last climbs +1.5 semitones (up to 8 steps) and +5% level.
- ink_hit_body [.5/5/7/.06] S190→70 smack + wet slap + plip
- hurt [.5/3/6/.03] S130→50 + res N700→260, through lp1.4k
- splat_enemy [.45/3/0/.18] crack, pop, splat + sparkle E6-G#6-B6-E7
- splatted_self [.55/1/0/.22] bigSplat + a sad Q620→150 through a wah-ing lowpass with vibrato
- ally_splatted [.34/2/0/.15] swish + T D5→A4
- enemy_ink_sizzle [.26/2/0/.02, loop] crackle texture + fizz AM at 11/17 Hz + rumble

**Status**
- low_ink [.38/1/0/.04] two S520→300 blips
- empty_click [.6/2/3/0] double click + sputter + a last plip
- refill_full [.26/1/0/.12] S400→1.2k + bells C6, G6
- special_ready [.35/1/0/.25] pulse arpeggio C4→C6 (45 ms steps), bell C7, noise riser, C pad
- special_activate [.45/2/0/.2] whoosh + two saws (110→440, 165→660) opening a lp600→4k, impact at .35 s
- special_slam [.48/2/3/.32] S70→24 1.1 s, driven pink, rushing wave, bloops
- storm_rain [.22/2/0/.1, loop] rain texture + hiss + brown
- storm_thunder [.6/2/5/.35] 3–5 cracks + 2.2 s brown rumble with swells + S60→35
- respawn [.35/2/0/.25] S300→1.3k swell, 8 rising plips, bells G5-C6-E6
- super_jump [.42/2/3/.2] T200→900 + S600→2.4k + whoosh + thump

**Match**
- ready [.4/1/0/.25] 1.25 s riser: noise sweep + saw chord C3-G3-C4-E4 gliding up an octave
- go_horn [.5/1/0/.28] brass C4-E4-G4-C5-E5 + crash + kick
- countdown_tick [.3/2/0/.06] 880 Hz, 50 ms
- final_count [.38/2/0/.08] 1320 + 660 Hz beep
- one_minute [.36/1/0/.2] pulse G4-C5-E5-G5 + bells
- times_up [.27/1/0/.3] referee whistle at 2.6 kHz trilled at 28 Hz, then a brass Bb stinger + drums
- judge_drumroll [.42/1/0/.2] snare roll (hp noise + T190, amplitude-modulated at 22 strokes/s) swelling over 3 s
- judge_reveal [.5/1/0/.35] crash + brass C chord + bells
- victory_fanfare [.28/1/0/.3] 132 bpm brass G4-C5-E5 → G5 … A5 B5 → C6 over C–Am–F G–C, snare triplets, bells
- defeat_jingle [.3/1/0/.25] muted-horn "wah" C5-G4-Ab4-G4 (the last note wobbles) + sub
- xp_tick [.4/4/1/.02] Q1.9k + S3.8k, 25 ms
- level_up [.4/1/0/.3] bell arpeggio C5→C7 + pad + shimmer

**Boss** (played by bossAudio.js; "ref" = reference distance in m)
- boss_roar [.37/2/4/.34, ref 16] 1.9 s of driven detuned saws (50→80→38 Hz) through moving formants (bp300→720, 900→1.5k), 24 Hz growl flutter, breath, gurgle
- boss_step [.62/6/8/.12, ref 10] S72→32 + brown thud + container clank/ring
- boss_slam [.4/2/4/.3, ref 16] S82→25 1.25 s, driven pink, claw-armour ring at 183/497/1130/1720 Hz, bigSplat, rolling wave
- boss_tele [.34/2/2/.25, ref 16] low brass D2-A2-D3 "bwaamp" + metal creak
- boss_whistle [.21/6/6/.1, ref 8] falling S2.1k→640 over .95 s
- boss_barrel [.6/6/7/.18, ref 9] stave cracks + thump + bigSplat
- boss_cannon_charge [.23/2/2/.15, ref 14] 1.25 s saw riser 110→640 through res lp500→5.2k + bubbles
- boss_cannon_sweep [.27/2/0/.12, ref 14, loop] hiss AM at 6 Hz + squelch + W55
- boss_gallop [.42/2/0/.1, ref 12, loop] 8.5 Hz thud AM on S58 + rattle
- boss_crash [.49/2/4/.32, ref 16] S96→30, driven pink, sagging inharmonic metal partials, debris ticks
- boss_dizzy [.1/1/0/.2, loop] cartoon birdie chirps
- boss_frenzy [.26/1/0/.12, loop] whoosh swept at 3.2 Hz + squelch
- crablet_chitter [1/4/10/.05, ref 5] 9 clicks + 2 square chirps
- crablet_pop [.45/5/8/.08, ref 5] S900→170 + bloops
- boss_hit [.56/4/6/.04] armoured S190→88 thunk
- boss_crit [.46/3/3/.1] crack + bells G6/D7
- boss_phase [.42/1/0/.34] crash, descending toms, diminished brass over D
- boss_title [.31/1/0/.32] D-minor brass stab, then a Bb stab at .72 s
- boss_defeat [.36/1/0/.36, ref 20] groan 92→30 Hz, crumples, deck hit, geyser, splats (3.4 s)
- boss_sunk [.3/1/0/.3] major brass flourish D→E→F#

**Boss cues** (bossAudio.js:78-176):
- Telegraphs play boss_tele or boss_roar.
- Barrage: 3–5 whistles, then barrels at the landing points.
- Sweep, charge, frenzy and stun start loops that follow the boss's sockets (~11 Hz updates) and stop on their own.
- Phase change: boss_phase + roar + the next music track.
- Defeat: music off, duck, boss_defeat, then boss_sunk at +1.35 s.

## 5. Music (music.js)

| id | Title | BPM | Key | Swing/pump | Bass · chords · lead (/lead2) | Order (bars) → loop from | Loop |
|---|---|---|---|---|---|---|---|
| title | Splash Attitude | 128 | D min | .05/.22 | punk · power-chord guitar riff (+bass) · saw | intro4 A8 B8 A8 break4 B8 → A | 36 bars, 67.5 s |
| menu | Harbor Lounge | 105 | F maj | .16/0 | funk · FM keys · soft flute | intro2 A8 B8 A8 → A | 24, 54.9 s |
| battle | Turf Riot | 150 | E min | 0/.28 | punk · guitar · 25% pulse / saw | intro2 A8 B8 A8 break4 B8 → A | 36, 57.6 s |
| battle_final | Final Splash | 150 | E min | 0/.32 | same + harmony line | lift1 F1 8 F2 8 build4 → F1 | 20, 32 s |
| results_win | Fresh Victory | 124 | G maj | 0/.18 | funk · pluck · FM bell | A8 | 15.5 s |
| results_lose | Next Time | 84 | A min | .1/0 | sub · FM keys · soft | A8 | 22.9 s |
| boss | Hull Alarm | 140 | D min | 0/.26 | punk · guitar riff (+bass) · saw / pulse | intro2 A8 B8 A8 B8 → A | 32, 54.9 s |
| boss_2 | Brood Tide | 140 | D min | 0/.3 | same + harmony | lift1 A8 B8 → A | 16, 27.4 s |
| boss_3 | Shell Shock | 140 | D Phrygian | 0/.34 | punk · guitar · saw / saw | lift1 A8 B8 → A | 16, 27.4 s |

- **Harmony** (811-1055):
  - battle: A = Em7–Cmaj7–Am7–B7 with a 16th-note arp. B = C–D–Bm–Em–C–D–B7sus4–B7 with four-on-the-floor kick, clap and pad. Break = Am7–Bm7–Cmaj7–D at half time.
  - battle_final: one lift bar (B5, snare roll, riser). Then the B and A material returns with a harmony line (the chord tone 3–9 semitones under the lead), 16th hats and octave-pumping bass. It ends on a 4-bar build C–D–Em–B7 with the snare accelerating from quarters to 8ths to 16ths.
  - title: Dm riff; B = Gm7–Bb–F/A–A7.
  - menu: Fmaj7–Am7–Bbmaj7–C7sus4, swung, with rim ghost notes and shaker.
  - results_win: G–Em7–Cadd9–D. results_lose: Am7–Fmaj7–Dm7–E7.
  - boss_3: a riff built on the flat 2nd (Eb); B = Dm–Eb–Dm–C#dim.
  - Songs are stored as data in a small DSL (564-573), so they are easy to export as MIDI.
- **Instruments** (343-562):
  - Drums: kick S165→46; snare T205 + hp noise; clap; hats hp7.5k (an open hat is cut off by the next hat); crash.
  - Bass: punk (saw+square, resonant lowpass envelope, drive, sub), funk (squelchy resonant lowpass) or sub.
  - Guitar: 2 detuned saws per note, heavy drive, palm mutes.
  - Also FM keys, saw pad, pluck (res lp 5.2k→520), FM bell, brass.
  - Leads: 25% pulse, 2 saws, or soft flute, with 14-cent vibrato at 5.6 Hz.
  - Riser: noise bandpass 350→7k + saw.
- **Sequencer** (1094-1237):
  - 16th-note grid with .16 s look-ahead, ticked every 25 ms from a Web Worker.
  - Swing delays the odd 16ths; velocities are humanised ×.93–1.05.
  - Mix levels: kick .6, snare .5, hats .22, bass .36, chords .3, pad .1, arp .1, lead .28, lead2 .13, fx .22.
  - A dotted-8th ping-pong delay (feedback .36) on leads and arp; a 2.2 s reverb (sends from pad .35 down to hats .04).
  - The kick sidechains ("pumps") chords, pad and arp down by the song's `pump` value, recovering in ~75 ms.
  - Music bus: HP 30 Hz → compressor (−18 dB, 3:1) → ×.42 (≈ −14 LUFS, sitting under the SFX).
- **Intensity** (1071-1074): layers fade in by smoothstep as intensity rises — hats 0, bass .08–.28, then pad, arp, chords, kick .38–.52, snare .48–.62, lead .62–.78, lead2 .8–.95. **The game never calls setIntensity, so music always runs at full intensity.** Only the audio lab and test harness change it.
- **Transitions** (1312-1343):
  - Same BPM: beat-matched. The new track enters on the next bar line (at least .12 s ahead), the old one fades within .25 s, and a riser fills the gap.
  - Different BPM: crossfade (old out over 1.2 s, new in over .6 s).
  - Final minute: `match:oneminute` switches to battle_final (main.js:482). Both are 150 BPM, so the switch lands on battle_final's lift bar.
  - Boss mode: bossAudio remaps battle/battle_final to the current phase track. boss → boss_2 → boss_3 are bar-synced at 140 BPM.

## 6. Roblox port notes

**FX → Roblox**
- **Cosmetic droplets** (sprays, crowns, muzzle, trails, rain): pooled Attachments with ParticleEmitter `:Emit(n)`.
  - SpreadAngle = cone; Speed range; Acceleration = −gravity; Drag .35.
  - Size sequence for pop-in and end shrink; Orientation VelocityParallel + Squash for velocity stretch.
  - Team Color; LightInfluence ~.6. Scale counts by q from the graphics level.
- **Painting droplets** (the paint-flagged gloops, flick, roller, slosh and dodge drops): particles can't collide, so these need a scripted path.
  - Use pooled anchored sphere Parts (CanCollide, CanQuery and CanTouch off).
  - Run a Luau ballistic sim with per-step `workspace:Raycast` (budget ~150–300 raycasts per frame).
  - Move them with `workspace:BulkMoveTo` and stretch them along velocity.
  - On hit, call paint.splat. Keep this local-only; the original disables it online.
- **Puffs:** ParticleEmitter, FacingCamera, lit, with RotSpeed/Drag/Acceleration. The ghost is a single unrotated particle. The feather needs one scripted Part to keep its sway.
- **Glows:** LightEmission 1 + Brightness 2–5 so BloomEffect catches them; add a brief PointLight on explosions.
- **Rings:** either a ParticleEmitter with Orientation VelocityPerpendicular and a tiny velocity along the surface normal (flat, growing, fading), or pooled thin Parts with a Decal on top. DANGER/TARGET need a persistent Part with a static rim decal, a spinning dash/chevron layer and a pulsing ring.
- **Shells:** pre-rendered OneShot flipbooks (tearing balloon, crown splash).
- **Geysers and pillars:** Beam between two Attachments (FaceCamera, width taper, scrolling TextureSpeed, LightEmission 1). Cross 2–3 Beams for volume.
- **Motes:** ParticleEmitter on a box Part that follows the camera.
- **Swim wake:** flat Trail + ring particles every .75 m + a glossy mound mesh scaled by speed.

**Custom textures and flipbooks needed** (≤1024², 2×2/4×4/8×8 layouts):
- Particles: glossy droplet (+teardrop), ink mist puffs (×4), dust puff, storm-cloud puff, soft glow, star glint, bubble, halo.
- Rings: WAVE (thinning flipbook), RIPPLE, DISC, DUST, BLOT, THIN; DANGER layers; TARGET layers.
- Other world FX: squid ghost, feather, shell flipbooks, geyser streak strip.
- Screen: lens-splat atlas (cores, arms, satellites, drips, film trail, water drops), edge goo, flood drip curtain, iris hole, radial vignette, aura rim/dashes, speed lines, caustics.
- Capture them from `tools/fx-lab.html` against a transparent background.

**Post-processing**
- Native Roblox equivalents:
  - BloomEffect, using the theme strength (.28, or .4 at sunset).
  - A ColorCorrectionEffect for the theme grade: Saturation +.05–.1, Contrast +.07–.1, TintColor ≈ split tone, Brightness ≈ exposure.
  - A second ColorCorrectionEffect for gameplay: GO +.28 saturation, time's up −.45, splatted −.62, low-HP desaturation, swim tint.
  - BlurEffect (Size 4–10, fast decay) in place of the radial blur.
  - DepthOfFieldEffect for the charger focus; SunRaysEffect for the golden theme.
  - Camera.FieldOfView springs for zoom punch and stretch.
  - CFrame noise applied after the camera update (BindToRenderStep after Camera) for shake and recoil.
  - Highlight for hit and invulnerability flashes (at most 31 at once).
- Faked with ScreenGui (IgnoreGuiInset, under the HUD; CanvasGroup for fades):
  - Lens splats and drips: atlas ImageLabels slid by Luau. There is no metaball merging or refraction.
  - Edge goo; heartbeat, urgency, focus, aura, kill and shimmer vignettes (radial images + UIGradient).
  - Speed lines; blast shock ring (placed with WorldToViewportPoint); splat flood + drips; respawn iris (a scaled hole image); edge-weighted whiteout.
- Drop entirely: chromatic aberration and the UV warps.

**Audio production** (Roblox can't synthesize audio at runtime)
- **Render the originals with the existing harness:** run `python3 tools/serve.py`, then `node tools/audio-test.mjs --wav <dir> [--only a,b] [--bars N]` (needs puppeteer-core + Chrome).
  - It runs the real engine in an OfflineAudioContext and writes 48 kHz/16-bit stereo WAVs.
  - One-shots come out as 5.3 s files with the sound starting at .3 s (trim it), through the master glue/limiter, with a fixed seed (so only one variation).
  - Loops come out as a test pattern (pitch jump at 1.3 s, stop at 2.5 s) and are not loopable as rendered.
  - Music renders the first N bars (default 16) including the intro, plus `_seam` and `_low` versions.
  - `audio-lab.html` auditions everything live but has no export.
- **Adapt a copy of the harness:**
  - Use raw mode (no master dynamics) so per-sound gain is preserved.
  - Render 4–6 seeds per one-shot as variants; voicings and plips are randomised on every play.
  - Render loops for 20–30 s at fixed pitches (charger 1/1.75/2.5, splatling .6/1/1.5) and crossfade-loop them in a DAW.
  - For music, render the intro plus two full loop passes and keep pass 2 as the loop body. It already contains pass 1's reverb and delay tails, so it loops seamlessly. Bar length = 240/BPM s.
  - The renders are un-spatialised, which is what Roblox 3D audio wants.
- Creator Store SFX or licensed music are a fallback. The renders keep the game's own identity and carry no licensing risk.

**Mixing**
- **New Audio API:**
  - AudioPlayer → Wire → AudioEmitter on the actor or projectile Attachment; AudioListener on the camera.
  - AudioFaders as buses (UI, SFX, Ambience, Music) → AudioCompressor (−12 dB, 3:1) → AudioLimiter → AudioDeviceOutput.
  - `AudioEmitter:SetDistanceAttenuation` with the inverse curve: 1 at ≤3 m, .45 at 6 m, .22 at 12 m, .11 at 24 m, .04 at 60 m (boss sounds use ref 16).
  - Distance lowpass via an AudioFilter on each 3D chain. Plaza reverb via AudioReverb on an aux bus, or bake it into the files.
- **Legacy fallback:** SoundGroups, Inverse RollOffMode (MinDistance = ref), SoundService.RolloffScale 1.2, Compressor/EqualizerSoundEffect.
- **Luau voice manager:**
  - 48 one-shot / 24 loop caps; per-name max with steal-oldest (25 ms fade); minGap merge.
  - PlaybackSpeed jitter. Note that this also changes duration, which is fine at ±5–12%.
  - Hit-marker combo: PlaybackSpeed 2^(1.5n/12).
- **Duck:** tween the Music fader to 1−amount over .08 s, hold, restore over .6 s. An AudioCompressor sidechain also works.
- **Bar-synced music switches:** work out the next bar from TimePosition, `task.delay` the swap, and play a riser over the gap.

**Upload limits and moderation** (my best knowledge; check the current Creator Hub rules before planning around them):
- Audio uploads are free but capped: about 100 per 30 days for ID-verified accounts, 10 otherwise.
- Each file must be ≤7 min and ≤20 MB. Formats are .mp3/.ogg; newer importers also accept .wav/.flac.
- Every file is moderated (minutes to hours; false positives happen).
- Uploads are private to the uploading user or group. Upload under the group that owns the experience, or grant permissions.
- 94 SFX × variants + loops + ~18 music files is well over the quota. Pack the one-shots into per-category "sound sheets" (fixed slots separated by silence) and play them with PlaybackRegion. Upload loops and music as individual files. That comes to roughly 25–35 uploads in total.
