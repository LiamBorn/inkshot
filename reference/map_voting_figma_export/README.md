# Map Voting — Figma → Studio import (2026-10-22)

> "Replace the images with the actual pics of the map 1. Import the from figma to studio 2. Make sure everything is
> scaled for all devices (Mobile, Console, and PC) 3. Look at the plan and build it"

- **Figma:** Splatoon UI (`6bTQxv11dp3IMSu63qjgwm`) › InkShot (`863:146`) › group **MapVoting** `1259:419`
  (1920 × 1080, the "Map Voting" frame). The REPLAY! label (`1264:8`) sits on the page over the group and was moved in.
- **Studio (WIP):** `StarterGui.UI.Drafts.MapVotingScreen_Import` (Enabled = false). It is the raw import. The game
  uses `Drafts.MapVotingScreen_V2`, built from it by `../map_voting/build/lead/template_v2.lua`, which the swap makes
  `StarterGui.UI.MapVotingScreen` (record: `../map_voting/build/CHANGES.md`).
- **Not a Board import:** the screen is a HUD-style overlay. Each section keeps its own aspect lock at its design spot,
  as the other InkShot screens do.

## Parts (Explorer names)

```
Screen
  Title            Frame: LineL / LineR (gradient lines), Label (VOTING: Shadow + gradient Text), StarL / StarR
  Panel            dark rounded panel behind the cards
  Cards
    Card1..3       one per mode (CTF / TDM / FFA)
      Picture      the map picture (ImageLabel; MapPictures.For(mapId, modeId) at runtime)
      Grain        film grain (picture)
      Shade        bottom shade (native UIGradient)
      Halftone     halftone dots (picture, top right)
      Gloss        top gloss (native UIGradient)
      ModeTag      CTF / TDM / FFA (Shadow + Text)
      MapName      "Map 1" (Shadow + Text)
      VoterSplat   (Card1 only) the white splat + headshot: the runtime template's VoterSplat comes from it
      Border       the card's 3 px inside outline (UIStroke, BorderStrokePosition Inner) above the picture
  Bar              Track (the timer track; the Fill is native in V2: lavender gradient pill, white outline)
  Replay           REPLAY! (Shadow + Text, hidden until a replay option)
  Version          "v12544 (BETA) • United States • 31ms"
```

Texts are TextLabels (Shadow + Text pairs, the Text's outline as a UIStroke); every colour, gradient and outline that
Roblox can draw is native (UIGradient / UIStroke / UICorner / UIShadow), so the frame recolours from Studio.

## Pictures

| Part | Asset | What |
| --- | --- | --- |
| StarR (R1) / StarL (R2, merged with R1) | rbxassetid://134710549156870 | lavender star |
| Card1 Picture (R3) | rbxassetid://127807476283988 (10-23; was 81190150391940) | real Tidewater capture, CTF card (a base end) |
| Card2 Picture (R8) | rbxassetid://81297703493685 (10-23; was 106462000877136) | real Tidewater capture, TDM card (the centre) |
| Card3 Picture (R11) | rbxassetid://86001896754087 (10-23; was 101121258042302) | real Tidewater capture, FFA card (the whole deck) |
| Grain (R4; R9; R12 merged) | rbxassetid://131313175838890, rbxassetid://119896586600626 | film grain |
| Halftone (R5; R10, R13 merged) | rbxassetid://112266516092530 | halftone dots |
| VoterSplat.Splat (R6) | rbxassetid://104354803303416 | white voter splat |
| VoterSplat.Photo (R7) | rbxassetid://132848446092332 | Figma's sample headshot (runtime uses the player's own) |

The card pictures are real Studio captures of the maps (2026-10-23, `../map_voting/build/lead/capture/`): the same three
Tidewater pictures are on the Figma cards (`1264:2 / 1264:4 / 1264:6`), the import and the live template; the vote screen
picks each option's picture from `ReplicatedStorage.Shared.Config.MapPictures` (per map + mode, Tidewater and Testing Map),
so a new capture only needs a new asset id there.

## Scaling (phone, tablet, console, PC, ultrawide)

- Every size and position is Scale inside aspect-locked sections; DeviceSafeInsets on the ScreenGui; AnchorPoint
  0.5, 0.5 on every GuiObject (the builder asserts it: 0 exceptions).
- The generated `Scaler` keeps outlines, shadows and big text proportional (`BaseThickness`, `BaseBlur`, `BaseOffset`).
- The V2 binder adds the phone mode (a `Phone` UIScale per top-level group) and the 44 px voter heads stay legible.

## Pipeline

1. Tree preview + params: `make_params.py` → `params.json` (skips the hidden art and the runtime-only parts, cuts the
   Title / Label wrappers, moves Panel / Bar / REPLAY! to the root, groups the cards, scoped card names).
2. Sheet + stored plan (`planner_run.js`), `rects.txt`, `plan_raw.lua` (MATCH 4547 / 664648487).
3. `fix_plan.py` → `plan_fixed.lua` (labels widened, the card outlines moved to `Border` frames over the pictures).
4. `prepare.py` (original image bytes in `raw/<sha1[:8]>`), upload (`uploads.json`).
5. `gen_build.py MapVotingScreen_Import "1259:419 MapVoting"` → `build.lua` (24910 / 1645007056), built in Edit.
6. `post_build.lua`, `probe.lua`, `inner.lua` (results below), `preview.lua`.

## Checks (2026-10-22, Edit mode)

- `post_build.lua`: 0 UITextSizeConstraints left to remove.
- `probe.lua` (the import) and `probe_v2.lua` (the runtime template `Drafts.MapVotingScreen_V2`, hidden parts and
  `Templates` skipped; 5342 / 1310319460): at all 11 sizes (iPhone SE 667×375, iPhone 15 safe area, Android 20:9,
  iPad 4:3, iPad Air, console 720p, Steam Deck, PC 1080p, 21:9, ultrawide 3440×1440, 4K) no section off screen and
  no new overlaps; max section error vs Figma 0.00 px at 1080p; texts squeezed: none (9 labels import, 11 V2).
  The import's only overlap is the design's own: REPLAY! sits on card 1's corner.
- `inner.lua`: 42 planned parts, 58 boxes, worst 0.21 px, none over 0.5 px, nothing missing, every ImageLabel has
  an image.
- Visual: Studio was in the background (not drawing), so the template was dumped (`../map_voting/build/check/
  dump_v2.lua`, 69 parts) and redrawn locally with the uploaded pictures (`../map_voting/build/check/redraw.py` →
  `compare.jpg`, Figma above, redraw below): every part sits where Figma has it. By design the static template has no voter splats
  (spawned per vote) and REPLAY! hidden (shown on a replay option).

## Not done here

- The import itself is not wired: the game uses the V2 template and the binder (see the build record).
