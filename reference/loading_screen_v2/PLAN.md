# INKSHOT loading screen v2 (plan + preview)

Status: **BUILT and LIVE in WIP on 2026-10-11** with every recommendation in §10 (see CHANGES.md). v1 stays as the
rollback (`Style = "V1"`).

> Change the loading screen, create a plan see new video of how to make it. (After the plan is completed show me a
> video of how it'll look) Include the 2 logos listed above. (1st image is the group logo, and the 2nd image is the
> game logo)
> 1. Make the animations smooth like the video reference, make a similar design but not exact. Use your own creativity
> 2. Add a little tip/easter egg in the loading screen
> 3. Add a Loading Bar

**Preview** (rendered at 60 fps from the exact timings below):
- `media/loading_v2_join.mp4`: a normal join, 11.4 s.
- `media/loading_v2_easter_eggs.mp4`: both easter eggs, 9.2 s.
- `media/stills/`: 16 stills, including Night as the speaker (`s16_night`).

## 1. In short

The same beats as your reference (a RIVALS join), retold in INKSHOT's ink style:

1. **Studio card, about 2.7 s.**
   - The group logo's **N** and **L** fly in as dark ink silhouettes from opposite corners, spinning. They thud
     together, then fill white from the bottom up.
   - They land with a soft glow, a ring burst and droplets, and a shine sweeps across them. The caption reads
     "NightKillerYT × LiamBorn". (2026-10-11: your transparent NL logo replaced the blue-tile emblem; there's no
     tile.)
   - The letters tumble apart off-screen.
2. **Game logo:** the **INKSHOT** logo pops in (0.86 → 1.035 → 1) with a blue/purple glow and a spray of droplets.
   It then floats very slightly and a shine crosses it every 3.5 s.
3. **While loading:**
   - Bottom-left: a **developer silhouette** (Liam or Night, their real avatar) talks in a **speech bubble** with typed
     tips and jokes. That's the tip/easter-egg spot.
   - Bottom-right: **LOADING 64%** over an ink **loading bar** that follows the real loading, with a status line.
4. **Reveal:**
   - The bar hits 100% and flips to **READY!**.
   - The screen fades while the logo pushes forward.
   - The lobby appears **blurred** and comes into focus over 1.4 s. The 3D world clears while the lobby buttons stay
     sharp, as in the reference.
5. **Easter eggs:**
   - Tap the developer 5 times and they light up in their real colours with a thank-you line.
   - Click the crosshair "O" in the logo and an ink shot splats the screen.
   - 1 join in 20 gets a rare line.

## 2. The reference, measured

`source/reference_video.mov`: 20.15 s, 2922×1836, about 38.6 fps, no audio. Frames are in `frames/` (every 0.5 s),
`fine_intro/` and `fine_reveal/` (every 0.1 s), and `fine_logo/` (every 0.026 s).

| Time (s) | What happens |
|---|---|
| 0 – 2 | Dark purple blurred backdrop (it brightens slowly until about 4.5 s). Bottom-left: a speech-bubble tip ("Only my followers can play my secret gamemode…"). Bottom-right: "Loading" and a counter |
| 1.8 – 2.6 | The studio letters **N** and **G** fly in from opposite off-screen corners, as black silhouettes, tilted |
| 2.6 – 3.0 | They settle side by side (black) |
| 3.1 – 3.45 | **White fills each letter from the bottom up** (about 0.35 s); they become white 3D letters |
| 3.5 – 4.1 | Hold |
| 4.2 – 4.8 | The letters **tumble apart** in 3D and fly off left and right |
| 4.8 – 5.3 | Empty |
| 5.30 – 5.41 | The game logo **pops** in from 96 % to 100 % in 0.1 s, then stays perfectly still |
| about 4.5 | The developer's silhouette (black, red accent) is in the bottom-left corner beside the bubble |
| 10.9 → 11.0 | A hard cut to the lobby, **heavily blurred** |
| 11.0 – 12.6 | The blur clears over about 1.6 s; the lobby UI is sharp throughout |

Layout, as fractions of the screen:
- the game logo: x 0.31–0.68, y 0.38–0.62 (centre 0.50, 0.50);
- the studio letters: about 0.25 of the width;
- the bubble: x 0.12–0.60, y 0.91–0.98;
- the silhouette: x 0.03–0.10, y 0.79–1.0;
- "Loading": x 0.88–0.99, y 0.80–0.97.

The recording drops frames during the fly-in (the client was busy). Ours is driven every frame, so it stays smooth.

## 3. The new design, beat by beat

All numbers are 1920×1080 design pixels and seconds at 1×. They are the exact values the preview uses (`preview/src/main.js`, `T` table).

### 3.1 Backdrop (first frame)
- A navy → plum gradient (#0B0C1E → #170E2C).
- Three big soft ink glows drift slowly like a lava lamp: blue left, purple right, violet low.
- v1's two faint splats land and drift (as now).
- A vignette.
- It fades in from black over 0.35 s. No pictures are needed for the first frame.

### 3.2 Studio card (S = when the art is ready, about 0.35 s)

| S + (s) | Beat |
|---|---|
| 0 – 0.72 | **N** flies in from below-left and **L** from above-right on curved paths (ease-out cubic), spinning from −165° / +150°. They are dark silhouettes (#0B0914) with a faint violet rim and a 3-copy motion trail; a soft spotlight fades in behind the card |
| 0.72 | **Thud:** both squash 1.07 × 0.91 and settle; the rotation overshoots 7° / −6° and settles by 1.0 |
| 0.86 – 1.28 | **White fill rises** from the bottom (ease-in-out): the real letter art is revealed over the silhouettes |
| 1.28 | **Landing:** a soft blue-white glow blooms behind the letters, a white ring bursts out (0.5 s), 12 blue/white droplets fly, and the letters punch ×1.07 |
| 1.38 – 2.02 | Caption "NightKillerYT × LiamBorn" (30 px, letter-spaced) fades in under the letters |
| 1.48 – 2.10 | A shine sweeps across the letters |
| 2.14 – 2.66 | **Exit:** the letters tumble apart (ease-in, spinning −235° / +215°, ×1.12) and the glow fades |

The letters come from your transparent logo (`source/group_logo_NL_transparent.webp`, 1586×992), drawn 640 px wide.

### 3.3 Game logo (G = S + 2.74)
- **Pop:** alpha 0 → 1 in 0.1 s; scale 0.86 → 1.035 in 0.18 s (ease-out quart), then back to 1 in 0.24 s.
- A blue/purple **glow** blooms behind (0 → 0.55 → 0.3).
- **14 droplets** fly out (blue left, purple right).
- **Idle:** a 4 px float over 3.2 s and a shine every 3.5 s (the first at G + 1.0). The reference is perfectly still;
  this is the "own creativity" part, and it's D6 if you'd rather keep it still.

### 3.4 Bottom-left: the developer and the tip bubble
- **The developer:** an avatar silhouette.
  - It's the real Roblox avatar, `rbxthumb://type=Avatar&id=…` with ImageColor3 near-black, so nothing is uploaded.
  - It has an ink-coloured rim: Liam blue, Night purple.
  - Liam is drawn 300 px tall; Night 430 px, with the legs cut by the screen edge.
  - It slides up at 0.4–1.0 s. Idle: a slight breathing scale and sway.
- **Speech bubble:**
  - A white pill with a tail pointing at the developer, and a "LIAM • DEV" tag above it.
  - The text is typed out at 44 characters a second with a blinking caret (Roblox: `TextLabel.MaxVisibleGraphemes`).
    The bubble pops on every new line.
  - Lines change about every 5 s, mixing gameplay tips with developer jokes (§4).

### 3.5 Bottom-right: the loading bar (your point 3)
- **LOADING** (Fredoka One 36, letter-spaced) and **64%** on one row.
- The **ink bar** (420 × 24):
  - a dark track with a white rim;
  - a blue → purple fill with moving diagonal stripes and a gloss strip;
  - v1's splat head riding the edge.
- A status line underneath ("Fetching your save…").
- The bar follows the **real** loading stages, reusing v1's core:
  - the stages are Join, Boot, Save, Lobby and Pictures, with their weights and timeouts;
  - it starts from 0 once visible and fills at most 0.55 bar-widths a second;
  - it never goes backwards;
  - the 45 s cap and the failed-boot path still apply.
- At 100% the label flips to **READY!** (punch ×1.18), the fill flashes white, and the status reads "Let's go!".

### 3.6 Reveal (R = loading done and the logo has shown for at least 1.2 s)

| R + (s) | Beat |
|---|---|
| 0 | READY! |
| 0.04 – 0.30 | The logo dips 3 % (anticipation) |
| 0.32 – 0.82 | The screen fades out while the logo pushes to ×1.12. **Revealing fires**: the lobby's entrance plays underneath, as now |
| 0.32 | A `BlurEffect` (Size 28) in Lighting holds for the first 0.3 s of the fade, then clears over 1.4 s (ease-out cubic). BlurEffect blurs the 3D world, not the UI, so the lobby buttons stay sharp, exactly like the reference |
| 0.82 | **Done**: the loading GUI is destroyed. The blur finishes on its own and is destroyed too |

The lobby already uses `Camera.InkLobbyDepth` (DepthOfField), and there's no BlurEffect. Ours would be a uniquely
named one, so nothing else is touched.

## 4. Tip + easter eggs (your point 2)

**Lines.** These are drafts; edit freely. None use the Splatoon terms the IP review flagged. Keys come from the device
at runtime, as v1's LoadingController already does.
- **Tips:**
  - "Tip: splat enemies to drop coins. Assists pay too!"
  - "Tip: hold [Right Mouse] to zoom for steadier shots."
  - "Tip: a grenade costs half your ink tank, so make it count."
  - "Tip: press [V] mid-match to inspect your gun."
  - "Tip: hold [Tab] for the leaderboard and your weekly quests."
  - "Tip: swim through your own ink to move fast and refill."
  - "Tip: your special charges as you ink. Use it when it glows!"
- **Developer lines:**
  - Liam: "Hey! Welcome to INKSHOT. Grab a snack, we're almost in."
  - Liam: "I tested this loading screen 40 times. You're welcome."
  - Liam: "Psst… the crosshair in the logo does something."
  - Night: "If you're reading this, you're early. Respect."
  - Night: "Liam says this bar is accurate. Liam lies."

**Easter eggs.** Everything is client-only: no server, save or reward changes.
1. **Poke the developer.** Each tap makes them hop (24 px, squash on landing) and reply:
   - "Hey!" → "Stop poking me!" → "I'm loading as fast as I can!" → "Okay, okay…";
   - on the **5th tap** the silhouette floods into their **real colours**, with a white flash and droplets, for 2.5 s;
     the bubble turns pale gold: "You found me! I'm Liam, dev of INKSHOT. Thanks for playing!" (or Night's version).
2. **Shoot the logo.**
   - Clicking or tapping the crosshair "O" snaps a lock-on ring onto it and gives the logo a recoil kick.
   - A big purple **ink splat hits the screen** at the top right, drips for 1.2 s, then dries.
   - The developer says "Nice shot!". It can be repeated; it reuses v1's splat art.
3. **Rare line:** 1 join in 20 opens with "Rare line! Only 1 in 20 players see this. Screenshot it."

## 5. Layout

| Part | Design px (1920×1080 board, 16:9, aspect-locked, centred) |
|---|---|
| Studio card | centre (960, 452); the NL letters 640 px wide, each letter's box from `art/nl_layout.json` |
| Caption | centre (960, 722), 30 px |
| INKSHOT logo | 960 × 384, centre (960, 452) |
| Developer | bottom-left, centred at x 196, standing on the bottom edge (Liam 300 px tall) |
| Bubble | left edge x 344, centre y 1004, pill height 64 (two lines: 102), maximum text width 820, name tag above |
| Loading block | x 1440–1860: label/percentage baseline y 958, bar y 982–1006, status y 1040 |

Phones: the bottom UI sits inside the 16:9 board, so a wide phone keeps it clear of the notch. The bubble wraps to
two lines and the text has a 20 px minimum size.

## 6. Art

| Image | Source | Upload? |
|---|---|---|
| `nl_N`, `nl_L` (art) and `nl_N_mask`, `nl_L_mask` (white silhouettes) | Cut from your transparent NL logo: each letter's fill, shading and gloss kept; the black (37 px) and white (18 px) outlines re-stroked, so each letter is complete on its own; the L's white ring clipped where it lies on the N, as in the logo (`tools/make_nl2.py`, check `art/nl_check.jpg`) | 4 uploads (≤1024 px) |
| Soft glow (backdrop blobs, spotlight, logo bloom) | Drawn: a 512 px radial gradient | 1 upload |
| INKSHOT logo, its masks and glow | v1's uploads (LogoInk / LogoShot / masks / LogoGlow) | reused |
| Splats, droplets, splat head | InkSplat.Art.Splats, plus a circle Frame for droplets | reused / native |
| Developer avatars | `rbxthumb` Avatar 420 at runtime, tinted (Liam 68666864, Night 2353469988) | none |
| Ring burst, lock-on ring, bar, bubble | Native: UIStroke circles, Frames, UIGradient | none |

That's 5 uploads in total, under LiamBorn like every other game image, checked with ContentProvider in Edit and Play.

## 7. Code (when you say go)

**Kept from v1 (the core):**
- LoadingBoot;
- the real-progress stages (Progress), the 45 s cap and the failed-boot path;
- LoadingController (Save / Lobby / Pictures, device tips, music hold, outro sounds);
- the LobbyController gate (`LoadingHeld` until Revealing, `LoadingUp` until Done);
- UiScreens:InspectPreload, AudioController:HoldMusic and the DevBridge.

**New:**
- `ReplicatedFirst.LoadingScreen` becomes a small core plus **style modules**:
  - `LoadingScreen.V1` (today's look, moved as-is);
  - `LoadingScreen.V2` (this plan: timeline, parts, bubble, easter eggs);
  - the attribute `Style = "V2"` picks one (D9).
- `ReplicatedFirst.LoadingGui_V2`: the new template, built by a builder script. The v1 template stays as `LoadingGui`.
- The reveal blur: `Lighting.LoadingRevealBlur`, tweened by the core and destroyed after.
- Easter eggs: the developer is an ImageButton (Active), and the logo has an invisible circular button over the O.
  Both are client-only and live only while the screen is up.
- Studio: `StudioMode` "Short" skips the studio card and shortens the outro (D8), so playtests stay quick.

**Tests:**
- new LoadingTimelineV2.spec (card beats, pop, reveal, reduced motion);
- new LoadingTipsV2.spec (typing, line cycle, 5-tap secret, rare line seeded, the O's hit circle);
- LoadingAssets.spec for the V2 template;
- the existing Progress and Gate specs keep passing unchanged (the core is the same).

**Reduced motion:** no flying, tumbling, push or blur. The card and logo fade in, the reveal is a plain fade, and the
easter eggs still work.

**Rollback:** set `Style = "V1"` (instant), or delete LoadingBoot (no loading screen at all).

## 8. Build order

| Step | Work |
|---|---|
| V0 | Your answers to §10; tell the peer sessions; re-pull checksums |
| V1 | Art: upload the 4 NL pictures and the soft glow; ContentProvider check; `assets.json` |
| V2 | Template: builder → `LoadingGui_V2`; Edit captures at the preview's still times, compared with `media/stills` |
| V3 | Runtime: core/style split (V1 unchanged, its specs green), then V2 timeline, bubble and easter eggs; specs |
| V4 | Reveal blur and Studio Short; full suite |
| V5 | Studio join (Full), the easter eggs clicked live, a phone-size capture; CHANGES.md with checksums and rollback |

## 9. Risks

- **Avatar thumbnails load over the network.** The silhouette fades in once `IsLoaded`; until then the bubble shows
  alone, which still works.
- **Splitting the logo.** The N and L are cut from your transparent logo and compared with it side by side
  (`art/nl_check.jpg`).
- **ClipsDescendants (the bottom-up fill) only clips unrotated frames.** The letters are upright by the time the fill
  starts (the rotation settles by S + 1.0, and the fill starts at S + 0.86 with less than 2° left).
- **Typing uses MaxVisibleGraphemes**, so emoji count as one grapheme. The drafts avoid emoji anyway.
- **The reference has no sound.** ReplicatedFirst can't use AudioConfig cues before the game loads (D10).
- **Studio playtests show the screen (Short).** Scripted deploys must wait for `LoadingDoneAt`, as now.

## 10. Decisions (my recommendation in bold)

| # | Question | Options |
|---|---|---|
| D1 | Studio card | **N + L fly in as silhouettes → white fill → glow + ring → tumble out** / the whole logo just pops in |
| D2 | Caption under the logo | **"NightKillerYT × LiamBorn"** / none / your own text |
| D3 | Who talks in the corner | **Liam or Night at random each join** / always Liam / always Night |
| D4 | Easter eggs | **all three: poke the dev ×5, shoot the crosshair, rare line** / pick some |
| D5 | Loading bar | **bottom-right LOADING 64% + ink bar + status** / a wide bar at the bottom centre |
| D6 | Game logo idle | **tiny float + shine every 3.5 s** / perfectly still like the reference |
| D7 | Reveal | **fade + push, lobby blur clearing over 1.4 s** / add v1's power-up (chevrons + ink shot) before it |
| D8 | Studio playtests | **Short: skip the studio card** / Full / Off |
| D9 | v1 | **keep it as a fallback (`Style` attribute)** / delete it |
| D10 | Sound | **silent, like the reference** / add a whoosh, a thud and a pop (new sound ids needed) |
| D11 | Tip and joke lines | **the drafts in §4** / your own list |

## Files

- `source/`: the reference video, both logos, and the Studio captures (emblem, avatars, lobby with and without UI).
- `frames/`, `fine_*/`, `measure/`, `sheet_*.jpg`: reference measurements.
- `art/`: rebuilt NL letters and masks, `nl_layout.json`, developer cut-outs, checks.
- `preview/`: the renderer (`src/main.js`, `build.py` → `record.html`), with assets inlined.
- `tools/`: `make_nl.py`, `record.mjs` (headless Chrome over CDP), `mp4.swift` (AVAssetWriter; there's no ffmpeg).
- `media/`: the two MP4s, stills and check sheets.
