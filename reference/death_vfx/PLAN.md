# Death VFX plan: the ink goo burst (players, teammates, enemies)

Status: **plan only, nothing built yet** (2026-10-09).

Your request: "create me a plan for an enemy & players death effect. Use the current VFX for the impact, trail, and
meshes to design this. When a user, teammate, or enemy gets killed then this explosion effect will play with ink
gooey effect coming out of the player."

Reference: `~/Desktop/Screen Recording 2026-10-09 at 1.37.44 PM.mov` (3.0 s, 60 fps). Frames are in `frames/`:
- `overview.jpg`: the whole clip;
- `burst_a.jpg` / `burst_b.jpg`: the burst frame by frame;
- `zoom_0.38s.jpg` / `zoom_0.52s.jpg`: close-ups.

---

## 1. What the reference shows

The player shoots an enemy about 60 studs away. Times are from the kill marker (0.28 s in the video).

| After the kill | What you see |
|---|---|
| +0.03 s | a small two-colour puff on the enemy's chest |
| +0.10 s | the burst: a dense cluster of round blobs (red and blue), about one body wide, inside a soft light-blue mist |
| +0.15 – 0.30 s | the blobs fly outward in **10–12 strings**. Each string has a **big blob at the tip and smaller ones trailing back toward the body**, like a goo jet breaking into drops. The mist swells to about 2× the body. |
| +0.30 – 0.80 s | the strings keep going but **slow down and hang**, drooping a little. The blobs fade, and the mist thins out. At the widest the strings reach about 2.5–3 body heights from the chest (~15 studs). |
| +0.80 s | gone |

What it's made of:
- about 70–90 blobs in two colours, roughly half and half (probably the two teams' colours);
- a soft light-blue mist cloud;
- a few tiny dark specks.

These are not part of the effect:
- the white laser of the shot;
- the hit and kill crosshair markers;
- the "+100 … tué" text;
- the body falling to the ground (that game ragdolls it; see decision D2).

## 2. What the game does today

1. **Server:**
   - DamageService sends `CombatantEliminated`, with the killer and the position.
   - It also **paints a 6.8-stud splat in the killer's ink** under the victim (`PlayerConfig.Respawn.VictimBurstRadius`).
2. **Every client, the body:** the victim's state turns Dead. PuppetAnimator **hides the character instantly** and
   raises "Died". CharacterVisualController then fires `Burst` with the chest (or squid body) position.
3. **Every client, the effect:**
   - FXController joins that Burst with the elimination, so it can use the killer's colour (it waits up to
     0.35 s for the other half).
   - It plays the `DeathBurst` recipe in the **killer's ink**.
4. **The `DeathBurst` recipe:**
   - the pack's burst set at size 1.8: swirl ring, burst splat, sparks, specks;
   - 9 ink globs thrown up (short-lived, heavy gravity);
   - a swirl ripple and a ring of 16 globs racing out along the ground;
   - 3 mist puffs and the SplatBig sound.
5. **Around it, unchanged by this plan:**
   - for the **victim**, a camera shake, the splatted screen, and a death cam that **holds on the splat spot for
     0.7 s** and then swings to the killer;
   - for the **killer**, a kill flash, an FOV punch and the coin drop.

**Against the reference:**
- **Same:** a burst of ink at the chest, mist, specks.
- **Missing:** the gooey strings. Today the 9 globs fall back within half a second, so nothing hangs in the air.
  The reference has 70–90 blobs in strings for about 0.8 s.
- **Different:** the reference uses two colours; the game uses only the killer's ink.

I haven't captured today's death in a playtest yet (Studio was closed). Step 0 below does that, so you can compare
before and after side by side.

## 3. The design: "goo burst"

It's built only from what the game already draws. The **impact** is the pack's burst. The **trail** is the round
ink trail. The **meshes** are the ink-mesh globs and goo drips.

| Moment (after the burst) | Piece | Built from |
|---|---|---|
| 0.00 s | **Core burst** at the chest: swirl ring, burst splat, sparks, specks (as today, size 1.8) | the pack's impact (Body set) |
| 0.00 s | **Swirl ripple** on the ground under the victim (as today) | the pack's swirl (JumpRipple) |
| 0.00 s | **Mist puff**, a bit bigger than today (5 instead of 3, Medium quality and up) | the existing mist |
| 0.00 – 0.25 s | **12 goo strings** shoot out of the body. Each one is a **head glob with the ink trail behind it**, followed by **6 smaller globs strung out behind it** (big at the tip, small near the body, like the reference). Goo drips fall off the heads. | ink-mesh globs + the round trail (TrailUno) + JumpGoo drips |
| 0.25 – 0.70 s | the strings **slow down and hang**, drooping a little, while their globs shrink | ShotVfx steps them |
| 0.70 – 0.90 s | gone. The **paint splat the server already lays** stays on the ground. | (server paint, unchanged) |

Starting numbers (all in config, tunable):
- **Heads:** leave at 30–45 studs/s with strong drag and light gravity. They're ~6 studs out after 0.25 s and
  ~10 studs out at the end, so the strings reach about 10 studs (decision D3).
- **Beads:** the trailing globs leave at 45–95 % of the head's speed along the same line, ±5°. That's how a string
  stretches out behind its head.
- **Sizes:** heads 0.7–0.9 studs, beads 0.65 down to 0.3 studs.
- **Lifetimes:** heads 0.75–0.95 s, beads 0.5–0.85 s, all shrinking over the last 40 %.
- **Directions:** spread evenly (a spiral pattern, not random clumps) over the half-sphere above the ground, plus
  15° below the horizon.
- **Removed from today's recipe:** the 9 short-lived globs and the ground ring of globs. The strings replace both
  (decision D4).

**Colours** (decision D1): two tones, like the reference.
- About 2/3 of the strings are the **killer's ink**, which is also the colour of the paint splat left behind.
- About 1/3 are the **victim's own ink**.
- A death with no killer (the sea, a fall) uses one tone.
- Everything goes through the paint look, so it matches the ground paint as all the other ink effects do.

**On a floor, a wall, or in the air:**
- **Standing or swimming on the floor:** strings go up and out.
- **A wall swimmer:** strings spray out of the wall, using the same floor-or-wall check as the squid splashes.
- **In mid-air:** strings go in all directions.

**Every point of view:**
- **Others' deaths (enemies, teammates, bots):** the full effect up close, thinned with distance:
  - within 70 studs: everything;
  - 70–150 studs: half the strings, no trails or drips;
  - beyond that: the core burst and ripple only.
- **The killer:** the same, plus today's kill flash, punch and coins.
- **The victim (you dying):**
  - You watch your own burst during the death cam's 0.7 s hold, from where your camera was.
  - It plays in full, but **camera-safe**: strings aimed at the camera are turned aside, and globs that come within
    3 studs of the lens are hidden, so goo never covers the screen.
  - The splatted screen's goo border frames it, as it does today.

**The body** (decision D2):
- Today it vanishes the instant you die and the ink bursts where it was.
- The plan adds an optional 0.1 s **swell and pop**: the character puffs up slightly, then pops into the goo
  burst. That reads as "ink coming out of the player".
- A ragdoll that stays on the ground, like the video, is possible but a separate, much bigger job, and not
  recommended (see D2).

**Cost** (decision-free, but measured):
- A full burst is 12 × 7 = 84 globs plus 12 trails for under a second.
- Bot rounds have about one death every 3 s (vfx_audit measured 8 in 25 s), and most are far away.
- The goo gets its **own glob budget** per graphics level (High 220, Medium 140, Low 60), so it doesn't fight
  impact globs for the shared 120.
- At most 3 full bursts run at once; extra deaths in that moment get the thinned version.
- Graphics levels:

  | Level | Strings | Globs per string | Trails | Drips |
  |---|---|---|---|---|
  | High | 12 | 7 | yes | yes |
  | Medium | 8 | 5 | yes | no |
  | Low | 5 | 3 | no | no |

## 4. How it would be built

All of it is client-side and visual only: no server, damage, paint or respawn changes.

| Script | Change |
|---|---|
| `ShotVfxConfig` | `GooBursts.Death` (string count, beads, speeds, drag, gravity, sizes, lifetimes, two-tone share), trail preset `Trails.Goo`, the goo budget per quality level |
| `ShotVfx` | new reusable primitive **`GooBurst(position, axis, color, altColor?, preset, scale?, camera?)`**. It steps heads and beads (drag + gravity), moves each head's trail through the existing pooled trail carriers, sheds JumpGoo drips, applies the distance thinning, the camera-safe rule and the goo budget, and adds stats. Clear / Destroy clean up. |
| `ProjectileRenderer` | `PlayInkGoo(...)`: a new call alongside the existing ones. Existing calls stay the same. |
| `FXConfig` | InkLine Kind `"Goo"`. `DeathBurst` = core burst + goo strings + ripple + a bigger mist, same sound. |
| `FXController` | `playDeathBurst` passes the victim's colour as the second tone, finds floor / wall / air for the direction (the squid splashes' rule), and marks your own death as camera-safe. The coin drop and kill flash code in the same function stays untouched. |
| (optional, D2) `PuppetAnimator` + `CharacterVisualController` | the 0.1 s swell before the hide; Burst fires at the pop |
| Specs | **ShotVfx.spec:** string and bead counts per level; heads lead their strings; drag slows them; everything is gone after 1.2 s and the trails are released; half-sphere on the floor; two-tone share; camera-safe; budget and thinning. **Quality.spec:** DeathBurst uses Body + Goo + ripple, and no Ring or loose Globs. (+ PuppetAnimator.spec for D2.) |

Steps, with checkpoints for you:
0. **Before shots.**
   - Pull fresh sources and checksums (peers edit FXConfig and FXController).
   - Capture today's death burst in a bot round and in an Edit preview, at the reference's times: +0.1, +0.25, +0.5
     and +0.8 s.
1. **`GooBurst` in ShotVfx** + its specs.
2. **Recipe and FXController wiring** + Quality.spec.
3. **Edit preview** (`death_preview.lua`: a stand-in character on a test floor, a burst every 2.5 s, freeze frames).
   - **Checkpoint:** I send you the preview frames next to the reference frames at the same times before anything
     goes live.
4. **Push** (checksum-guarded), then the **live checks** in a bot round:
   - deaths seen nearby and far away;
   - your own death, through the sea (the death cam view);
   - a bot you kill (the killer view, coins still pop);
   - a squid death;
   - frame time with 10v10 bots, before and after;
   - no console errors.
5. **Optional (D2):** the swell and pop.
6. **Record:** CHANGES.md with checksums and a re-apply script, memory, and the skill.

## 5. Decisions for you (my recommendation in bold)

- **D1, colours:** **two tones: killer's ink + the victim's own (like the video)**, or the killer's ink only (as
  today, Splatoon-style).
- **D2, the body:** **a quick swell and pop into the goo**, or vanish instantly (as today), or a ragdoll that stays
  on the ground like the video. The ragdoll isn't recommended:
  - the characters are custom animated puppets with no physics rig;
  - a body lying there would clash with the splat paint, the death cam and the respawn pop;
  - it's a separate, much bigger job.
- **D3, size:** **about 10 studs of reach**, or the video's ~15. 15 would fill the screen whenever someone dies
  close to you in a 10v10 fight.
- **D4, the ground ring of globs from today's burst:** **drop it** (the strings replace it), or keep it.
- **D5, your own death:** **the full burst, camera-safe**, or a smaller version for the victim only.

## 6. Risks and how they're handled

- **Many deaths at once** (specials, bot fights): the separate goo budget, the 3-burst limit, distance thinning,
  and frame time measured live before and after.
- **Goo covering your screen when you die:** the camera-safe rule, checked in the death cam.
- **Shared files:**
  - FXConfig and FXController are edited by other sessions; the coin drop owns its block and shares
    `playDeathBurst`.
  - The push is checksum-guarded, and the coin and kill-flash code isn't touched.
- **InkSync / Rojo overwrites:** a re-apply script plus the sources kept in `code/`, as in the earlier VFX tasks.
- **Studio busy:** other sessions playtest. I announce my push and playtests and wait my turn.
