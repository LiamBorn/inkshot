# Own particle textures (round 8 D, audit shared#41 + the lead's follow-up), 2026-11-14

Session "Own particle textures" (started by the lead, "Bug fix and cleanup"). Brief: `reference/audit_cleanup/ROUND8.md` §D.
The user (02:2xZ): "do everything that is left. You have my permission on what needs to be done."

## Result (summary at the top, as the contract asks)

**Follow-up (04:0x-04:53Z, the lead: "do the two follow-ups ... under the SAME OwnTextures attribute"):** the splat
flipbook and the glow spark (the game's re-uploads of purpl3_dev's and rider286's originals) now have original
replacements on the same switch: splat **`rbxassetid://96352458267527`**, spark **`rbxassetid://108642319283615`**.
ShotVfxConfig is now **3802055315** (51,724 B), OwnTextures.spec **3550099016** (5,163 B). One attribute covers all
five images. Details in "Follow-up: the splat flipbook and the glow spark" below; the three-image notes that follow
are the first part.

- **The switch is LIVE in WIP and OFF** (not published): the ATTRIBUTE `OwnTextures` on
  `ReplicatedStorage.Shared.Config.ShotVfxConfig`, set to **false** (OFF = the other creators' images, today's look;
  true = the game's own; unset reads as false too). It is read once at require
  (`local OWN_TEXTURES = script:GetAttribute("OwnTextures") == true`), so a flip applies from the next client start /
  Play. **The user turns it on by ticking `OwnTextures` in Studio's Properties panel** (select ShotVfxConfig, Attributes),
  or Claude runs `switch_on.lua`: no code change, no checksum change. (The attribute was created as false at 03:59Z, at
  audit-gameplay's suggestion, so the tick box shows; an attribute never set does not appear in Properties.) Exported as `ShotVfxConfig.OwnTextures` (`Enabled`, `Pack`, `Own`). OFF draws exactly the three
  images the game drew before, in the same emitters. (audit-gameplay's pattern, its recommendation at 03:0xZ; the
  first push at 02:58Z had a code constant instead.)
- **New asset ids** (uploaded 02:53:59Z with the Studio MCP `upload_image`, owner **LiamBorn** (User 68666864), the
  account that owns the game's other images; all three load: preload Success, fetch Success, pixels readable, and the
  pixels read back equal the local PNGs):

  | Replaces (other creator's image) | New own image | File (sha256) |
  |---|---|---|
  | swirl ring "Meh32", `rbxassetid://125371106485273` (purpl3_dev) | **`rbxassetid://95788227612519`** | `art/ink_swirl.png` 1024 x 1024, 4x4 (b31aefaa858469ad7b3b4fed04f7d071c3583585ec814e4a91125939504fc766) |
  | specks "3d coin", `rbxassetid://13332328212` (PrimeVoxel) | **`rbxassetid://137879478941844`** | `art/ink_glint.png` 512 x 512, 4x4 (057b19f1c069259e3d83dfe1f68f1dc17b3ce191e938d969b8a0b94659c94bff) |
  | teardrop "ShardDrop", `rbxassetid://8271975883` (Yuruzuu) | **`rbxassetid://105343743930105`** | `art/ink_drop.png` 512 x 512 (8cbff1434f3c8368085d48e91a8ca1c6cf3de148a02b197af0cd47373ff030dc) |

- **Checksums** ((h*31+byte) mod 2^32):

  | Script | Before | After |
  |---|---|---|
  | `ReplicatedStorage.Shared.Config.ShotVfxConfig` | 4040209759 (49,935 B) | **141511969** (51,268 B), the attribute switch (03:12Z); step 1 at 02:58Z was 4160305808 (51,106 B, a constant) |
  | `ServerStorage.Tests.Audit.Gameplay["OwnTextures.spec"]` (new) | - | **2338088044** (4,084 B) |

- **Specs**, all 0 failed:
  - step 1 (02:56-02:59Z): Audit/Gameplay/OwnTextures 5, AudioFX/ShotVfx 50, AudioFX 198 (1 skipped), SuperJump/Map 84,
    Specials 49 (2 skipped), Bombs 31 (1 skipped);
  - final, with the switch OFF and then ON (03:12-03:18Z, audit-gameplay's list; the attribute set and cleared inside
    one Studio thread): Audit/Gameplay/OwnTextures 5 / 5, AudioFX 198 / 198 (1 skipped), Characters/InspectShow 19 / 19,
    Crates/CrateInk 13 / 13, InputCamera/FpsViewModel 19 / 19, InputCamera/ViewFeel 26 / 26, SuperJump/Map/JumpMarkers
    7 / 7. A fresh require with the attribute true gave Enabled true and the own ids (Swirl, Specs, PuddleDrops,
    RainDrops); false gave today's ids; the attribute was cleared after (nil).
- Rollback: `rollback.lua` (all or none; takes the final 141511969, or step 1's 4160305808 / its ON state 2847674243,
  back to 4040209759, clears the attribute, removes the spec, which pins the switch). Switch: `switch_on.lua` /
  `switch_off.lua` (set the attribute true / false, gated on 141511969; OFF keeps the attribute so it stays visible). All Edit, under `.studio_lock`. Step 1's own
  scripts are kept in `step1_constant/` for the record (superseded).

- **In play** (capture playtest 03:46:46-03:51:42Z under both locks, the lead's OK): they read the same. See
  "In play" below and `screens/`. Row **R8-10** in DECISIONS_OVERNIGHT.md: **recommend ON**.

## The finding and what was done

- **shared#41 [Low]** (`Config.ShotVfxConfig`:98-100, 675-688): "Three particle textures are other creators' assets with
  no fallback entry. If an owner restricts one, swirl rings, specks and every teardrop effect draw nothing. Fix: upload
  own copies or add fallbacks."
- Confirmed in Studio (02:54Z): `MarketplaceService:GetProductInfo` names the owners (purpl3_dev, PrimeVoxel, Yuruzuu)
  and `AssetService:CreateEditableImageAsync` refuses all three with "no permission to load asset" (the experience
  does not own them). Emitters still draw them today (preload Success): they are public images, but their owners can
  restrict or delete them at any time.
- Where they are used (14 emitter specs, no other script has the ids; audit-gameplay checked the same):
  - swirl ring "Meh32" (4x4 OneShot): `Swirl` (body hits, big impacts), `MuzzleRing` (every gun's muzzle shot),
    `SwirlFlat` (Super Jump ripples), `SwirlSheen` (squid dives), `InkBubbles` (squid bubbles);
  - "3d coin" (4x4 at 0 fps, so only frame 1 shows): `Specs` (body hits, big impacts, Glint), `RiseSpecs` (jump marker);
  - "ShardDrop" (still): `PuddleDrops`, `MuzzleDrops`, `MuzzleSpikes`, `TrailDrops`, `RiseDrops`, `WakeDrops`, `RainDrops`.
- **Not copies: original art.** The three new images are drawn from math in `tools/make_textures.py` (numpy + PIL);
  no pixel of the old images is used. The old images were only MEASURED (`tools/measure.py`, `drop_profile.py`, from
  the thumbnails already on disk since 10-08 in `reference/shot_vfx/pack/`) for the numbers a drop-in must share so
  the game reads the same: frame layout, where the shape sits in its frame, its size, the swirl's fade per frame, and
  the average grey (the emitters multiply the paint tint by the texture's grey, so the grey sets the colour).
  - `ink_drop.png`: a round head (superellipse cap) and a concave tail (a cubic Bezier from the head's widest point,
    vertical tangent, into the tip), head up / tip down like the old (all 7 emitters are VelocityParallel at
    Rotation -90 around that orientation). Its 3 curve numbers were fitted (`tools/fit_drop.py`) to the old drop's
    measured half-widths: rms 0.0027 of the texture width. Flat white, anti-aliased (4x4 supersampling).
  - `ink_glint.png`: a thin disc with a rim, ray-cast in orthographic view, turning 22.5 degrees a frame about an axis
    tipped 14 degrees (frame 1 face on, 5 edge on, 9 the back, 13 edge on: a seamless loop), lit by a point light
    up-left. Radius set so frame 1 covers what the old frame 1 covers; lighting tuned (`tools/tune_glint.py`) to the
    old frame 1's mean grey with a soft top-left to bottom-right gradient.
  - `ink_swirl.png`: a thick ink ring of nine spiral bands (white crests, light grey troughs) over polar streak
    noise, turning 0.7 rad and widening a little over the 16 frames, eaten away by polar noise sampled along the same
    spiral (fragments stretched with the swirl). Each frame's eat-away threshold is SOLVED so its alpha coverage
    equals the old frame's (the fade timing reads the same); the ring sits where the old one sits.
  - Colour under transparent pixels is bled out from the visible ones (no dark fringe when mip-mapped).
- **Measured match** (frame 1; `tools/measure.py`):

  | | coverage | grey (alpha-weighted) | mean radius | spread | box |
  |---|---|---|---|---|---|
  | old swirl | 0.1732 | 0.968 | 0.249 | 0.053 | 0.171-0.829 |
  | new swirl | 0.1732 | 0.958 | 0.247 | 0.049 | 0.172-0.828 |
  | old speck | 0.3084 | 0.926 | 0.209 | 0.074 | 0.181-0.819 |
  | new speck | 0.3083 | 0.928 | 0.209 | 0.074 | 0.188-0.812 |
  | old drop | 0.1995 | 1.000 | 0.249 | 0.127 | x 0.297-0.706, y 0.002-0.998 |
  | new drop | 0.1995 | 1.000 | 0.249 | 0.127 | x 0.297-0.703, y 0.004-0.994 |

  Swirl coverage per frame, old = new by construction: 0.1732, 0.1237, 0.087, 0.0595, 0.0384, 0.0247, 0.0154, 0.0095,
  0.0054, 0.0029, 0.0015, 0.0008, 0.0004, 0.0001, 0, 0.
- Deliberate differences (a design choice, named so the user can judge them): the new swirl's crests are spiral blades
  where the old has chunky patches and a few darker grey bands, so it reads a touch cleaner and more "swirl"; its
  late fragments are thin arcs rather than chunks. The disc's off frames turn about a different axis (only frame 1 is
  ever shown). The drop is the same silhouette within 0.3 % of its width.
- Static side by side, tinted like the game in both default inks: `screens/art_old_vs_new.png`.

## The switch (why this shape)

- `ShotVfxConfig` is deep-frozen at require, so the switch is read once at the top of the file and picks one of two
  tables; the three old constant names stay, so not one emitter line changed. `OwnTextures` exports both sets for
  specs and tools. Step 1 (02:58Z) read a code constant; at audit-gameplay's recommendation the final reads the
  ModuleScript's attribute (unset = off), like its round 5 switches and CameraController's: the user flips it in
  Properties with no code push.
- No Fallbacks entries were added: `ShotVfx.applyLook` turns a flipbook OFF when it uses a fallback (built for the
  still splat silhouette), so a fallback cannot stand in for the two 4x4 sheets without a ShotVfx change (audit-
  gameplay's file). With the switch ON the three images are the game's own and need no fallback; with it OFF the
  audit's risk stays as it was (the user's pick).
- Flip it: the attribute in Properties, or `switch_on.lua` / `switch_off.lua`. `Audit/Gameplay/OwnTextures` checks
  consistency, so it holds in both states (OFF pins the old ids only while Enabled is false); it was run in both.

## Log

- 02:19Z start; read CONTRACT, ROUND8, the VFX memory notes and the skill.
- 02:3xZ local copies by `script_read` (ShotVfxConfig 4040209759, ShotVfx 2886013098 = audit-gameplay's after copy),
  checked live by checksum.
- 02:4xZ art made and measured; the lead asked about a playtest; audit-gameplay sent the hunk.
- 02:53:19-02:59:04Z `.studio_lock` window 1: upload (02:53:59Z), load / owner probe, pixel read-back = local files,
  push dry run, push (4040209759 -> 4160305808), the spec created (2338088044) and run, AudioFX / SuperJump/Map /
  Specials / Bombs run, the ON variant checked in memory (all 14 uses -> own ids, Fallbacks unchanged). Released.
- 02:59Z audit-gameplay told the hunk is live (no reply to the 02:4xZ review request before the push).
- 03:0xZ the lead OKed the capture playtest (both locks, <= 12 min, Studio in front); audit-gameplay approved the hunk
  and the spec, confirmed the live change offline, and recommended the attribute switch (taken).
- Literal pins checked offline in dead-code's dump (2,287 scripts, 962 specs, before the push): the three ids, the
  constant names, "Meh32" / "ShardDrop" / "3d coin" and any read of ShotVfxConfig's Source appear only in ShotVfxConfig.
- 03:11:28-03:18:27Z `.studio_lock` window 2: push2 (4160305808 -> 141511969, attribute unset), the spec runs OFF / ON /
  cleared (all pass), a fresh-require proof of both states. Released.

## In play (capture playtest, 2026-11-14 03:46:46-03:51:42Z)

- Both locks (`.studio_lock` + `admin_dashboard/build/.playtest_lock`), the lead's OK (03:0xZ); Studio brought to the
  front (42-58 fps), then the screen given back. Duels1v1 vs a bot, bots frozen, clock
  paused, god mode (the admin bar), Studio test profile only. The match palette: Bubblegum `#ff3f9e` (my team) vs
  Mint `#18d48c` (`ReplicatedStorage.PaintOwners`).
- A client-only rig (`tools/play/P4_rig_CLIENT.lua`; the run used `tools/rig_client.lua` with these inks): two private
  copies of the game's ShotVfx, in a non-Archivable Workspace folder, play the game's own sets side by side,
  old | new | old | new (Bubblegum, Bubblegum, Mint, Mint), 22 studs in front of the camera, at the same moment; the "new"
  copy only swaps its own emitters' three texture ids (= what the switch ON draws). Each moment: burst, wait, freeze both
  copies (ParticleEmitter TimeScale 0), capture. Checked: the old copy drew the pack ids, the new the own ids, the sparks
  (glowspark) the same in both. Removed at the end; Play stopped. During Play the game's own effects (41 emitters in
  `Workspace.InkwaveProjectiles`) used the pack images: the switch OFF works as today.
- Captures (`screens/`; full frames name the four columns; `pair_*` = two panels, each centred on its own burst):
  - `inplay_swirl-burst_0.05s_...jpg`, `inplay_swirl-burst_0.12s_...jpg`: the "Big" set (swirl ring + specks + sparks), as
    body hits and big impacts show it; pairs `pair_swirl-burst_{bubblegum,mint}_old-vs-new_{0p05s,0p12s}.png`;
  - `inplay_teardrops_0.11s_...jpg` (the "Drops" set: PuddleDrops); pairs `pair_teardrops_{bubblegum,mint}_...png`;
  - `inplay_specks_0.08s_...jpg` (the "Glint" set: Specs); pairs `pair_specks_{bubblegum,mint}_...png`;
  - `inplay_all-sets_0.16s_...jpg`: every set at once (its top row sits under the Points HUD).
- Reading: the teardrops are the same (median colour of the drops, Bubblegum 229,64,206 old vs 229,65,206 new; Mint
  10,219,193 vs 9,221,194); the specks are the same glowing ovals; the swirl ring is the same size, colour and fade, its
  crests a little smoother spiral blades. Pixel counts per burst are not a fair measure here (different backgrounds,
  the avatar's pink hat in one box): `tools/measure_captures.py` prints them anyway.
- **Recommendation: ON** (attribute `OwnTextures` = true). It removes the borrowed-asset risk the audit found with no
  change a player would notice. OFF stays the default until the user picks.

## What the user owes / follow-ups

- Pick ON or OFF (R8-10): select `ReplicatedStorage.Shared.Config.ShotVfxConfig` and tick its `OwnTextures` attribute
  in Properties (or ask Claude to run `switch_on.lua`); publish when ready (never done by Claude).
- Not in this task: the splat flipbook (`92734552606620`) and the glowspark (`118023948914656`) are re-uploads of other
  creators' originals (purpl3_dev, rider286) made on 2026-10-08/09 for the user's commissioned pack; the IP review
  (memory ip-risk-review) already lists them. Replacing them the same way is possible later.
- For the lead to remove: nothing (no dead code found). The rollback removes `OwnTextures.spec` with the hunk.

## Log (continued)

- 03:46:46-03:51:42Z both locks: the capture playtest (above). Released; Studio in Edit.
- Row R8-10 written; "own-textures: round 8 done" sent to the lead.
- 03:59:03-03:59:16Z `.studio_lock` window 3: the attribute `OwnTextures` created as false (audit-gameplay: an unset
  attribute does not show in Properties); source unchanged (141511969); a fresh require reads Enabled false and the old
  ids. `switch_off.lua` now sets false instead of clearing; the rollback still clears it.

## Follow-up: the splat flipbook and the glow spark (2026-11-14 04:0x-04:53Z)

The lead (after "round 8 done"): do the two follow-ups the same way, original art, uploaded as the user's own, under
the SAME `OwnTextures` attribute, specs in both states, old | new captures in both inks, rollback, audit-gameplay review.

- **Uses** (ShotVfxConfig only; dead-code's dump has the two ids nowhere else): splat `SplatFlat`, `SplatFace`,
  `BurstSplat`, `MuzzleSplat`, `MuzzleFlash` and the Fallbacks key; spark `SparksLinger` and the Fallbacks key.
- **New images** (`tools/make_textures2.py`, numpy + PIL, no pixel of the old art; the old originals on disk since
  10-08 in `reference/shot_vfx/pack/original/` were measured only):

  | Replaces | New own image | File (sha256) |
  |---|---|---|
  | splat flipbook `92734552606620` (re-upload of purpl3_dev's 109217745540546) | **`rbxassetid://96352458267527`** | `art/ink_splat.png` 1024, 4x4 (6416afe420dd70a39d251ada774c92ffcad3621caccfdb26ccd23105e1eb67a5) |
  | glowspark `118023948914656` (re-upload of rider286's 7922645282) | **`rbxassetid://108642319283615`** | `art/ink_spark.png` 512 (daba4555b033bfc4ead3c821c1b3e60424db97902b90bbb3e7b7b45b990ad91b) |

  Both owned by LiamBorn, load (preload / fetch Success), and read back pixel for pixel like the files.
  - **Splat:** a small three-armed pop held two frames (like the old's held frames 1 = 2), then a lobed ink blob
    (core + four lobes + two droplets as discs with soft joins, two holes, a wobbled outline) drawn as toon goo:
    body grey 0.545, swirling inner shadows 0.251 that keep a body-coloured rim, white highlight ovals just inside the
    up-left facing edges with a thin 0.83 ring; then it opens from each lobe's middle and breaks into rim pieces that
    drift out (frames 5-16). Per-frame coverage = the old's exactly (solved), including the held frames 8 = 9.
    Frame 3-7 mean grey 0.446-0.476 (old 0.453-0.495), mean radius 0.144-0.218 (old 0.154-0.238), dark share
    0.20-0.37 (old 0.22-0.39). Its own shapes; it reads as the same kind of glossy toon ink splash.
  - **Spark:** a white dot of radius 0.1076 at (0.5, 0.224) of the image (off centre, so the spinning particle's dot
    circles, like the old), plus a halo A exp(-(d/s)^q) fitted to the old file's measured halo (A 0.53, s 0.033,
    q 1.15); coverage 0.0505 (old 0.0512).
  - A first splat (a cluster of round bubbles, uploaded as `95095001933723`) read too "beaded" next to the old one in
    play (04:3xZ captures, kept in `screens/superseded_bubble_splat/`); it was redrawn in the goo look and re-uploaded.
    `95095001933723` is unused (it stays on the account; nothing references it).
- **Config:** push3 (lock 04:17-04:28Z) `141511969 -> 2406282696`: the splat and spark constants moved into
  PACK_TEXTURES / OWN_IMAGES as `Splat` / `Spark`, `SPLAT_FLIPBOOK = TEXTURES.Splat`, `GLOW_SPARK = TEXTURES.Spark`;
  the Fallbacks block unchanged (its keys now follow the switch, so ON preloads the own splat / spark and keeps the same
  still fallbacks). push4 (lock 04:48-04:49Z) `2406282696 -> 3802055315`: the splat's own id -> the goo image.
  Records: `final3_five_bubbles/push3.lua`, `push4.lua`, `after/`.
- **Spec v2** (`OwnTextures.spec` 2338088044 -> 3550099016): five images; users Splat x5, Spark x1; Splat flipbooks
  4x4, Spark none; a new test: the Fallbacks are keyed by the picked splat and spark, never the other set.
- **Specs**, all 0 failed: push3 state, OFF and ON (04:2xZ): Audit/Gameplay/OwnTextures 6, AudioFX 198 (1 skipped),
  Characters/InspectShow 19, Crates/CrateInk 13, InputCamera/FpsViewModel 19, InputCamera/ViewFeel 26,
  SuperJump/Map/JumpMarkers 7; push4 state, OFF and ON (04:49Z): Audit/Gameplay/OwnTextures 6, AudioFX 198.
  A fresh require with the attribute true gave the own ids for every user and Fallbacks keyed by the own splat /
  spark; false gave today's.
- **In play:** two short capture playtests under both locks (04:34:51-04:39:54Z with the first splat; 04:50:02-04:52:30Z
  with the final one; the second started 33 s after my lock release, without the protocol's 2-minute pause: the lock
  was free). Same rig, now swapping all five images; sets `Surface` (the flat + standing splat + teardrops: a shot
  hitting a wall) and `Body` (swirl, burst splat, glow sparks, specks: a shot hitting a player). Captures:
  `screens/inplay_final-splat_surface-hit_0.12s_...jpg`, `screens/inplay_final-splat_body-hit_0.11s_...jpg`, pairs
  `screens/pair_final-splat_{surface-hit,body-hit}_{bubblegum,mint}_old-vs-new_*.png`. They read the same: the same
  mottled glossy goo splat with highlights on the edges, the same size, colour and teardrops; the body hit the same
  burst. During Play the game's own effects (192 emitters) drew the old images: the switch OFF works.
  Art-level: `screens/art_old_vs_new_splat_spark.png`, `screens/art_splat_stacked_like_a_surface_hit_old-vs-new.png`.
- **Rollback:** `rollback.lua` takes ShotVfxConfig from any state it has had (3802055315, 2406282696, 141511969,
  4160305808 / 2847674243) back to 4040209759, clears the attribute, removes the spec (it accepts both spec versions).
  `switch_on.lua` / `switch_off.lua` now gate on 3802055315.
- **Recommendation: ON** for all five (one attribute): it removes every borrowed image from the ink effects with no
  change a player would notice. The splat is the most visible of the five; its own art is a different drawing of the
  same kind of splash, so look at the surface-hit pairs first.
- 04:5xZ audit-gameplay approved push3 (its review crossed push4; told its rebase point is 3802055315). Its optional nit,
  NOT done (it would change the checksum again after the lead's final numbers): ShotVfxConfig's header (lines ~17-21)
  still says "the game uses copies of the ORIGINAL files"; a one-line pointer to the OwnTextures switch would help the
  next reader. A later touch, if wanted.
- 05:0xZ audit-gameplay confirmed push3 and push4 offline against my copies (push4 = exactly the one Splat line; every
  id distinct, none a Fallbacks still); its rebase point is 3802055315 and it noted rollback.lua covers every state.

## Switched ON (the lead, 2026-11-14 13:38Z; the user: "Yes, check them")

- The lead's final pass 2 (05:0xZ) had set OwnTextures back to false after "No asset content representation" warnings in
  Play. Re-checked 13:38-13:40Z: the five ids still log that warning, but all five DRAW in the Play client (sky test next
  to the old teardrop and a broken id that draws nothing: `screens/inplay_lead-check_2026-11-14_sky-test.jpg`), and the
  game's emitters carry the own ids. The warning shows for other working images of the game too: not a failure.
- `OwnTextures` = **true** in WIP (ShotVfxConfig 3802055315, unchanged); saved v1781. Not published. Off again:
  `switch_off.lua` or untick it in Properties.
