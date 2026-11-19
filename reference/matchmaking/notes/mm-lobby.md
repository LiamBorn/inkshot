# mm-lobby — the lobby side of matchmaking (videos + motion spec)

2026-10-20, session **mm-lobby** (brief: `../CONTRACT.md`). Mock-up videos only: nothing built in Studio, nothing edited
in Figma (read-only `get_metadata` / `get_design_context` / `get_screenshot` on file `6bTQxv11dp3IMSu63qjgwm`).
Every number below is what the videos draw, so the build can copy it. Times are seconds; "×4" = the InkSplat curve at
the game's TimeScale 4 (the 1/4-speed ink look); press / hover feedback runs at full speed (×1).

## 0. What was made

| File | What | Size |
|---|---|---|
| `videos/mm_spawn.mp4` | Requirement 4, the SPAWN test: rest → SPAWN (M8) → lime wipe → Gamemodes → cards land → hover 1v1, 2v2 → pick 2v2 → quick Back → lobby quick pop → the banner lands 2V2 → ticks to 0:06 | 14.5 s · 6.0 MB |
| `videos/mm_gamemodes.mp4` | Requirement 2: Gamemodes (M7) → wipe → pick 1v1 → banner; reopen while searching: the banner **docks** on top (★ D8), the 1v1 card wears **SEARCHING 0:0x**, pick 3v3 = switch (1V1 → 3V3, timer 0:00) → Back, the banner settles | 12.2 s · 5.7 MB |
| `videos/mm_banner.mp4` | Requirement 1, close-up ×1.6: land, dots, timer tick, ✖ hover, ✖ press → shake → CANCELLED → dries; queue again → ⏩ 16 s → ADDING BOTS... at 0:20 → MATCH FOUND! → TELEPORTING... → lime wipe → end card "→ mm_teleport" | 16 s · 5.9 MB |
| `videos/poster_mm_spawn.jpg`, `poster_mm_gamemodes.jpg`, `poster_mm_banner.jpg` | posters (9.6 s / 8.4 s / 12.3 s) | |
| `videos/mm_phone.jpg` | 844 × 390 pt phone (rendered 1920 × 887 = 2.275 px/pt, like LobbyHUDNew's phone stills), ×1.2 phone scale, the banner under the Roblox top bar | |
| `videos/mm_states.jpg` | every banner state on one sheet (1920 × 1080) | |

All 1920 × 1080, 30 fps, H.264 (`tools/mp4`, 4 Mbit/s), same caption / mock-badge look as the LobbyHUDNew videos.
Captions sit **under the banner** (top 200) in the lobby and **along the bottom** (bottom 12) on the Gamemodes
screen, so they never cover the banner; the close-up has them at the bottom. The badge stays top-left.

**Re-render:** `tools/lobby/render_videos.sh [mm_spawn mm_gamemodes mm_banner]` (record.mjs on port 9991 for video,
9992 for stills, every Chrome run inside `tools/lock.sh chrome`). Stills: `node tools/lobby/record.mjs still <scene> <t>
<file>` (scenes `figma`, `gmrest`, `states`), `… phone phone 0.5 1.2 <file>`.

**Engine** (`preview/lobby/`): a copy of the LobbyHUDNew preview (`record.html`, `stage.css`, `src/kit.js`,
`src/parts.js`, `art/`, `fonts/`; `src/lobbynew_orig.js` = the untouched source) plus `src/mm.js` = the lobby motions
these videos use, unchanged (M2 quick pop, M3 rest, M4 hover, M5 goo trail, M6 drips, M7 press, M8 SPAWN press, the
menu-open wipe) + the banner (class `Banner`) + the Gamemodes screen (class `GMCard` …) + the demos. Scenes are a pure
function of t (seeded drops), stepped at 1/240 s.

## 1. The banner as designed (Figma `1160:242`, in LobbyHUDNew `1049:606`)

Group 501 at **(658, 60)**, 604.57 × 110.29 design px (top centre: the panel's centre is x 956.3, y 111.1).

| Layer | Node | Box (banner space) | Look |
|---|---|---|---|
| Offset Shadow | 1160:243 | 8.02, 9.02 · 595.55 × 100.26 | flat **rgba(228, 228, 228, 0.44)** (reads lavender on the sky), no radius |
| Panel | 1160:244 | 0, 0 · 596.55 × 102.27 | **#030919**, clips its children, no radius |
| › Halftone | 1160:245 | 0, 36.09 · 596.55 × 66.17 | image fill (white dots growing downwards), **9 %**, cover |
| › Grain | 1160:246 | full panel | noise image, tiled **128 px**, **8 %** |
| › Top Edge | 1160:247 | 0, 0 · 596.55 × 2.005 | white **6 %** |
| Mode Icon | 1160:248 | 17.04, 15.04 · 96.25 × 75.20 | white vector (gun-hand), drop shadow 0, 2, black 40 % |
| Mode | 1160:249 | left 129.78, top 14.99 | Fredoka Bold **37 px**, white ("1V1") |
| Status | 1160:250 | left 133.89, top 52.92 | Fredoka Bold **29.3 px**, **#8C8F9C** ("MATCHMAKING...") |
| Timer | 1160:251 | left 396.57, top 26.76 | Fredoka Bold **41.8 px**, white ("0:46"), left aligned |
| Back | 1160:257 | 536, 26 · 50 × 50 | gradient **#F53B30 → #A20E0A**, radius 5, clips |
| › Label | 1160:258 | centred, 32 × 50 | "X", Fredoka Bold **40 px**, white, shadow 0, 2, black 45 % |

No strokes on the banner texts. Exports (read-only, `preview/lobby/art/banner/`):
- `halftone_src.png` (512 × 160, the Halftone fill), `grain_tile.png` (256 × 256), `mode_icon.svg` (the Mode Icon
  vector with its shadow filter) — downloaded from `get_design_context`'s asset list: these are the true layer sources
  and are what the engine draws;
- `panel_1x.png`, `offset_shadow_1x.png`, `mode_icon_1x.png`, `back_1x.png`, `banner_figma_1x.png` — `get_screenshot`
  per layer. **Note:** get_screenshot renders 1× only (maxDimension does not upscale) and on Figma's opaque canvas
  (30, 30, 30), so these are references, not transparent layers. Text-free exports were therefore taken from the
  sources above; the texts are drawn live.

**Check:** the rebuilt banner vs Figma's own render: icon pixel-exact; Mode / Status / Timer / X glyph boxes within
0–3 px (measured, `figma` scene).

## 2. Fonts

- Figma uses **Fredoka Bold** (the variable "Fredoka", wdth 100) for every banner text and the competitive card texts.
- **Roblox:** use **FredokaOne** (`Enum.Font.FredokaOne`), as every other LobbyHUDNew / Gamemodes text already does.
  Not verified: whether Roblox's font library has the variable "Fredoka" family with a Bold weight; FredokaOne is the
  same design's one-weight original and the closest built-in match.
- FredokaOne draws **~8 % larger** than Fredoka Bold at the same px. The videos use FredokaOne at **0.925 × the Figma
  px** with the text tops lowered to Fredoka's baseline (banner, measured: Mode +3, Status +2, Timer +3, X +2 px;
  cards ≈ +0.07 × size), which puts the glyphs on Figma's boxes (Mode 34.2 px, Status 27.1, Timer 38.7, X 37).
  In Roblox, size them with the import pipeline's FredokaOne sizing and check against Figma.
- Gamemodes chips / version line: **Montserrat Black** (Roblox has Montserrat with a Black weight).

## 3. Banner motion (B1–B12)

Pivot for every banner scale = the **panel's centre** (298.3, 51.1). Banner FX (rings, drops) draw **behind** the panel.

| # | Beat | Exactly |
|---|---|---|
| **B1** | **Land** (QueueStatus Searching) | InkSplat land, preset **Splat with Turn 6** (From 0.2 → Peak 1.12 → 1; Hit 0.09, Settle 0.14) ×4: peak at 0.36 s, at rest at 0.92 s; alpha 0 → 1 over the first 0.16 s; tilt −6° → 0. At the hit (0.27 s): an **ellipse ring** rx 330 / ry 84, pale lavender rgba(236, 234, 255, 0.95), width 10 (InkSplat burst ×1.6: ×0.35 → 1 → 1.12, 0.64 s) and **9 navy drops** #1D2550 (InkSplat drops: size 11–19, distance 0.12–0.42 of r 300, squash 0.32, ×1.6). Then the parts arrive in order: Mode Icon Dot land (0 → 1.15 → 1, ×3, 0.42 s) at +0.20 · **Mode** stamps 1.5 → 0.94 → 1 (0.32 s) at +0.28 · **Status** slides in (x −14 → 0, outCubic 0.3 s, fade 0.2 s) at +0.36 · **Timer** stamps 1.4 → 0.95 → 1 (0.3 s) at +0.42 · **✖** Dot land at +0.48. All at rest by ~0.92 s. |
| **B2** | **Searching** (the calm state) | Status "MATCHMAKING" + **1–3 dots cycling 3×/s** (".", "..", "..." each 1/3 s). Timer m:ss from the server's `SearchStartedAt`; each new second the timer **punches ×1.12** (InkSplat punch ×1: up 0.06 s, back 0.16 s). Nothing else moves (no idle bob). |
| **B3** | **✖ hover / gamepad select** | Eases in 0.12 s / out 0.15 s: ×1.1, a white overlay 16 % (brighter), **jelly**: a spring (k 320, c 9) kicked +2.4 on enter (−1.2 on leave), squash (1 + 0.11x, 1 − 0.11x) clamped ±0.16, pivot 85 % down the button. Same numbers as the jelly buttons' hover wobble. |
| **B4** | **✖ press = cancel** (`RequestLeaveQueue`) | Press dip 0.93 → 1.06 → 1 (0.26 s) · a **red ring** #F53B30 r 48 at the ✖ (burst ×1.2) + **7 red drops** (gravity 900, ×1.3) · the whole banner **shakes** ±9 px at 13 Hz, decaying over 0.42 s · Status stamps (1.3 → 0.96 → 1, 0.3 s) to **CANCELLED** in **#FF5040** · timer and dots stop · at +0.85 s the banner **dries away** (InkSplat dry ×2: ×1 → 0.85 + fade, 0.32 s). |
| **B5** | Queue again | B1 again. |
| **B6** | **ADDING BOTS...** (★ D4, at 0:20 with nobody found) | Status stamps (1.3 → 0.96 → 1) to ADDING BOTS..., grey, dots cycling. |
| **B7** | **MATCH FOUND!** (`MatchFound`) | Status stamps to MATCH FOUND! in **lime #B2F02C** · timer freezes · banner **punch ×1.05** (×1.4) · icon punch ×1.18 · a **lime band** (190 × 6 px, glow 16 px) runs **along the Top Edge** left → right in 0.5 s (outCubic), fades 0.1 s · the Top Edge turns lime and a 30 px lime glow under it fades in 0.12 s and out over 1.0 s · **lime ellipse ring** rx 345 / ry 96, width 14 (×1.5) + **14 lime drops** (size 11–21, distance 0.2–0.7 of r 300, squash 0.34, gravity 700, ×1.4) · the **✖ dries away** at +0.12 s (the matchmaker has claimed you: a cancel could not undo it). |
| **B8** | **TELEPORTING...** | **1.2 s** after MATCH FOUND! (PLAN §2.4): status stamps to TELEPORTING... (lime, dots). Then today's lime SPAWN splat wipe covers the screen and mm-teleport's screen takes over. |
| **B9** | Solo (★ D5) | Mode **SOLO**, status **STARTING...** (grey, dots), timer 0:00; then B8 straight away (sheet state 7; mm-teleport's `mm_solo` shows the flow). |
| **B10** | **Switch** the search (a different card while searching) | The Mode text **flips**: old text squashes flat (scaleY 1 → 0, outQuart 0.09 s), the new one springs open (0 → 1, outBack 2.2, 0.2 s) · timer restarts at 0:00 with a punch ×1.2 (×1.2) · icon punch ×1.12. |
| **B11** | **Dock** over menus (needs ★ D8 "its own screen above the menus") | When a menu's open wipe has covered the screen (wipe + 0.62 s) the banner springs (k 260, c 22) to **×0.8 at the top edge** (panel top y 10, centre x unchanged) so it clears the Gamemodes header (y 117) and cards (y 152); on Back it springs back while the HUD quick-pops. Layer order: menus < banner < the wipes (the deploy / teleport wipes cover it). |
| **B12** | **Phone** | Same anchors, scaled with LobbyHUDNew's phone rule: × (839 / 1080) × 1.2 = **0.932** of design; top centre, panel top **6 pt under the 58 pt Roblox top bar** (y 146 px in the 1920 × 887 frame). See D-candidate (a): the ✖ is only ~20 pt there. |

Banner strings: Mode `1V1` `2V2` `3V3` `4V4` `SOLO` · Status `MATCHMAKING...` `ADDING BOTS...` `MATCH FOUND!`
`TELEPORTING...` `STARTING...` `CANCELLED` · Timer `m:ss` from 0:00.

## 4. Gamemodes screen motion (G1–G6) — Figma `962:26`, live `StarterGui.UI.GamemodesScreen`

| # | Beat | Exactly |
|---|---|---|
| **G1** | Open | Today's lime (178, 240, 44) **menu-open SplatWipe** from the pressed button (SPAWN for the D1 test, else the Gamemodes jelly): covers in 0.62 s (outQuart), holds 0.35 s, the splat hole opens over 0.95 s (outCubic). The press before it is M7 (jellies) or M8 (SPAWN: squash 1.1 × 0.86, lime ring 160 + 10 drops; the title stays SPAWN). The screen and its first poses wait under the cover. |
| **G2** | Entrance (live, unchanged) | From the hole: headers **Stamp** (×4), the 8 cards **Splat land** (×4, ±24°, sign alternating) at **0.08 + 0.12 × i** s in reading order 1v1, 2v2, 3v3, 4v4, Ranked, Gun Game, TDM, FFA; party row **Panel** at 0.80; BACK **Panel** at 0.88; 1.84 s in all. Visible = alpha > 0 (no fades), as GamemodesScreen writes. |
| **G3** | Hover / select (live) | Lift **6 design px**, **×1.04**, title → **#FFE240**; exponential rate 18/s. |
| **G4** | Pick a queue card | Press dip **×0.97** (rate 36/s, live) + *(addition)* a **lime ring** r = 0.42 × min(w, h) (×1.2, width 12) and **9 lime drops** (gravity 900, ×1.3) → `RequestJoinQueue`. |
| **G5** | Close = the quick Back (no wipe, 10-13 rule) | The screen fades and shrinks to ×0.94 over 0.25 s, then the lobby HUD **quick-pops** (M2: 0.26 s outBack from ×0.15; bar 0, SPAWN 0.04, coins 0.07, party 0.09, gear / version 0.1); the banner **lands (B1) 0.17 s** after the pop starts. |
| **G6** | The searched card *(addition, ★ D17)* | A **lime 3 px inner outline** + a **SEARCHING m:ss** chip at (10, 11) of the card: the live NOW PLAYING chip's look (22 px tall, lime gradient #E6FF74 → #A9E42C, inner stroke 1.5 px black 50 %, drop 0, 2 black 45 %, **Montserrat Black 13.8 px** #1A1A1A); the time is the banner's clock. It moves to the new card on a switch. |

The TDM card keeps its live strip (lime outline, NOW PLAYING, "● Team Deathmatch on Tidewater • m:ss", JOIN) as built
on 10-19. Card art: the four competitive cards are rebuilt from their layers so the title can turn yellow (picture,
Bottom Shade black 0 → 62 %, Gloss white 16 % → 0, 3 px border black 85 %, inner shadows, Fredoka Bold titles with a
~0.07 × size dark stroke and a 0.07 × size drop); Ranked and the arcade cards are their own Figma renders.

Exports (`preview/lobby/art/gm/`): `figma/card_*.png` = `get_screenshot` of every card (1×; Ranked has an 18 px effect
margin, the others 10 px left/right, 4 px top); `pic_1v1…4v4.png` = the competitive pictures (2× crops, from
`reference/gamemodes_figma_export/final`); `icon_competitive.png`, `icon_arcade.png`, `plus.png`.

## 5. Additions (not in the Figma) — all small

1. Banner states beyond MATCHMAKING...: ADDING BOTS..., MATCH FOUND!, TELEPORTING..., STARTING..., CANCELLED, and
   their colours (lime for found / teleporting, red for cancelled; grey as designed otherwise).
2. The lime **Top Edge flash** + glow on MATCH FOUND!
3. The ✖ hover tint (+16 % white) and jelly.
4. Ink splashes: land (pale ring + navy drops), found (lime ring + drops), cancel (red ring + drops), queue-card press
   (lime ring + drops).
5. The **SEARCHING m:ss** chip + lime outline on the searched card (D17).
6. The **dock** (×0.8 at the top edge while a menu is open, D8).
Nothing else: no new panels, the banner's layout and art are the Figma frame's.

## 6. D-candidates for the lead

| # | Question | ★ shown in the videos | Other |
|---|---|---|---|
| a | **Phone ✖ size.** PLAN §7 says "about 44 pt"; the math says otherwise: 50 design px × 0.932 = 47 px of 1920 × 887 = **~20.5 pt** (LobbyHUDNew's + buttons, 46 px, are 20 pt at ×1.2). | Keep the look, give the ✖ an invisible **44 pt hit box** (≈ 108 design px square, centred) on touch | Scale the whole banner ×2 on phones (covers too much of the 3D view) |
| b | The banner over menus (follows PLAN D8 ★) | **Dock** ×0.8 at the top edge (B11) | Leave it at y 60 (it covers the Gamemodes header and the top of the cards) · hide it on the Gamemodes screen only (the chip says it) |
| c | ✖ during MATCH FOUND! | **Dries away at MATCH FOUND!** (a cancel can't undo a formed match) | Keep it until TELEPORTING... (a press = no-show, a bot takes the seat) |
| d | The land's tilt | **6°** (the jellies' 24° looks wild on a 600 px panel) | 24° as the jellies · 0° |
| e | The land's ink | Pale ring + navy drops (the banner's own ink) | None (RIVALS pops in plainly) |
| f | Status colours | Lime = found / teleporting, red = cancelled, grey = the rest | All grey as the frame |
| g | Queue-card press splash | Lime ring + drops (success) | None (only the live ×0.97 dip) |
| h | Fonts | FredokaOne sized to the Figma boxes | Upload Fredoka Bold as a custom font asset |

## 7. Unverified / notes for the build

- Nothing here was seen in Roblox: the engine draws the Figma layers in a browser. Background = the 10-12 lobby
  capture with the old HUD painted out (`bg_lobby_clean.jpg`, as the LobbyHUDNew videos); the walker held a gun then.
- The ⏩ "16 s later" in `mm_banner` is a cut (labelled) so 0:20 arrives inside 16 s.
- `mm_gamemodes`' chip shows the live time (0:03–0:05 there); the brief's "0:07" was an example.
- The Gamemodes screen's second header still reads "COMPETITIVE" (as designed, noted on 10-19).
- In the videos the banner is drawn above the menus and below the wipes; in Roblox that is a ScreenGui DisplayOrder
  between the menu screens and the wipe layer.
- Preview-engine fix (found by mm-teleport): the SplatWipe outline is now built at radius 100 and scaled by size / 100;
  at radius 1 the path's 0.1 rounding gave the hole flat steps at ×1300. The LobbyHUDNew preview engine
  (`reference/lobby_hud_new/preview/src/lobbynew.js`) still has the old line; its videos show small steps on the hole.
- mm-teleport copied the `Banner` class (read-only) so `mm_teleport` opens on the same MATCH FOUND! → TELEPORTING...
  → wipe; the hand-off note is `side-session-notes/…/mm-lobby-banner.md`.
