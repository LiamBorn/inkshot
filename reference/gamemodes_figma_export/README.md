# InkShot Gamemodes — Figma → Studio import (2026-10-19)

**Request:** the LobbyHUDNew build (plan `reference/lobby_hud_new/PLAN.md`, decision D1 ★, "go with the recommendations
and import and implement everything for the new LobbyHUD"); the lead session's contract
`reference/lobby_hud_new/build/CONTRACT.md` §2.1: import the Figma group "Gamemodes" 962:26 into
`StarterGui.UI.Drafts.GamemodesScreen_Import` without the Roblox top-bar mock and the background picture, `--board`,
anchors 0.5, 0.5, checks at 11 sizes. The runtime template built from it is `Drafts.GamemodesScreen_V2`
(`reference/gamemodes/build/`).

## What the node is

- Figma file `6bTQxv11dp3IMSu63qjgwm` ("Splatoon UI"), page **InkShot**, group **962:26 "InkShot Gamemodes"** at
  (6220, 2663), 1920 × 1080: the frame 962:27 "Gamemodes" (background, dim, two headers, two card rows, BACK, version)
  and the frame 962:539 "Party Slots" (four slots, each a GROUP rotated 90°).
- Render: `figma_group.png` (group, 1×; it includes the background picture and the top-bar mock).
- **The second header also reads "COMPETITIVE"** in the design although its cards are tagged ARCADE (kept as designed).

## Studio result

`StarterGui.UI.Drafts.GamemodesScreen_Import` (Enabled = false; Frame 70, ImageButton 12, ImageLabel 49, TextLabel 44).

```
GamemodesScreen_Import (ScreenGui, Scaler LocalScript; Figma "962:26 Gamemodes")
└ Screen (DeviceSafeInsets) └ Board (16:9, --board)
  ├ Dim                        black 18 % (the design's dim; the background picture is left out)
  ├ CompetitiveHeader {Icon{Art}, LineRight, LineLeft, Label{Shadow, Text}}     "COMPETITIVE" (gradient text)
  ├ ArcadeHeader {LineRight, LineLeft, Label{Shadow, Text}, Icon}               "COMPETITIVE" (as designed)
  ├ Competitive
  │  ├ RankedCard  {Rays, Checker, CheckerFade, Sparkle1-5, Specks, RankEmblem{Art}, Title, Season, LockShade,
  │  │              LockIcon{Art}, Requirement, Gloss, Border}
  │  ├ Duel1v1Card / Duo2v2Card / Trio3v3Card / Squad4v4Card  {Picture, BottomShade, Gloss, Title, Subtitle, Border}
  ├ Arcade
  │  ├ GunGameCard        {Rays, Clouds, Sniper{Art}, Pistol{Art}, Pistol2{Art}, Grain, BottomShade, Halftone, Gloss,
  │  │                     Title, Subtitle, ArcadeChip{Label}, Border}
  │  ├ TeamDeathmatchCard {Rays, Clouds, SplatYellow, SplatPurple, Player1-4, Grain, BottomShade, Halftone, Gloss,
  │  │                     Title, Subtitle, ArcadeChip{Label}, Border}
  │  └ FreeForAllCard     {Rays, Clouds, Splat1-4, Player1-4, Grain, BottomShade, Halftone, Gloss, Title, Subtitle,
  │                        ArcadeChip{Label}, Border}
  ├ BackBtn {Gloss, Label{Shadow, Text}}       red gradient (native)
  ├ Version                                    TextLabel (Montserrat Black Italic)
  └ Party {Me{Plate, Avatar}, Invite1{Plate, Plus}, Invite2{…}, Invite3{…}}
```

- **Buttons:** the 8 cards (`…Card`), `BackBtn` and `Invite1-3` are ImageButtons. Cards keep the names the runtime
  template and the lead's specs pin (`Duel1v1Card` … `FreeForAllCard`).
- **Native colours:** card faces, shades, glosses, chips, the BACK face, the header lines and the slot plates are
  Frames with UIGradient / UIStroke / UICorner / UIShadow (recolour them there). Titles / subtitles are
  Frame{Shadow, Text} (Fredoka One for the competitive cards and BACK, Montserrat Black / Bold for the others).
- **Tinted pictures:** the splats (`SplatYellow`, `SplatPurple`, `Splat1-4`) and the `Plus` icons are white art
  tinted with ImageColor3.
- **Card borders** are a top-most `Border` frame (Figma draws a frame's stroke above its children; Roblox draws a
  UIStroke under them). Glosses / shades that touch a card's rounded corners got the card's corner radius.
- **Party plates** are native (planner skipped the rotated 90° groups): gradient #262626 → #0B0B0B, 3 px inside
  stroke #666 whose UIGradient fades it in from the top (added after the build, as in Figma), corner 5.

## Pictures (39 uploads)

`uploads.json` = picture key → asset id; `assets.json` = every plan element → asset (merged copies included).

| Key | Asset id | Parts |
|---|---|---|
| R1 | 135088857918783 | CompetitiveHeader.Icon.Art |
| R2 | 103756653014390 | ArcadeHeader.Icon |
| R3 | 107214188630562 | RankedCard.Rays |
| R4 | 125566154044323 | RankedCard.Checker |
| R5-R9 | 136614466167733, 86529257071539, 81427243480759, 130690445123120, 135265348445463 | RankedCard.Sparkle1-5 |
| R10 | 78650689817272 | RankedCard.Specks |
| R11 | 92571127342137 | RankedCard.RankEmblem.Art |
| R12 | 112006767422264 | RankedCard.LockIcon.Art |
| R13 / R14 / R15 / R16 | 109617928210732 / 103865891317288 / 136521336193411 / 96728404236374 | 1v1 / 2v2 / 3v3 / 4v4 Picture |
| R17 | 116184011955092 | Rays (all three arcade cards) |
| R18 / R25 | 80331364043648 / 82500654448681 | Clouds (Gun Game + FFA / TDM) |
| R19 / R20 / R21 | 137136207269620 / 82916536559845 / 132416914859675 | GunGameCard Sniper / Pistol / Pistol2 Art |
| R22 / R32 | 131313175838890 / 119896586600626 | Grain (Gun Game + FFA / TDM) |
| R23 | 80223874150265 | Halftone (all three) |
| R26 / R27 | 133013893604591 / 95535022922522 | TDM SplatYellow / SplatPurple |
| R28 / R30 | 82069570327093 / 137747712409184 | TDM Player1+2 / Player3+4 |
| R36-R39 | 72118974849673, 87442161538434, 82408751435098, 91353959251020 | FFA Splat1-4 |
| R40-R43 | 84976773517075, 102323029603763, 91802441304323, 125679347162173 | FFA Player1-4 |
| R46 | 132848446092332 | Party.Me.Avatar (the design's sample avatar) |
| R47 | 80049929443490 | Party.Invite1-3.Plus |

**Stuck uploads:** 7 first uploads (R6, R8, R9, R14, R21, R36, R39) returned ids that never loaded
(`AssetFetchStatus.Failure`; a re-upload of the same file returned the same id). Copies with one corner pixel nudged
by 1/255 (`final_v2/`) got new ids that load; `uploads_stuck.json` lists both. All 49 pictures of the build load.

## Pipeline (checksums `(h*31 + byte) % 2^32`)

1. `make_params.py` → `params.json` (root 962:27, skips, renames, moves, flatten, party `groups`); tree preview.
2. Sheet + plan (`--store`): `plan_raw.lua` **123 elements, 14,049 chars, hash 900219289 → MATCH**; `rects.txt`,
   `sheet.png` (2×, 3670 × 6922). Raw sources in `raw/` by SHA-1 prefix.
3. `fix_plan.py` → `plan_fixed.lua` (135 lines, 44 changes: card borders, corners, LineLeft, party plates, Version
   520 px, Invite buttons).
4. `prepare.py` → `final/` (49 pictures → 39 uploads; 38 clipped to their card's rounded box).
5. Upload 39/39 (+7 re-uploads, above) → `uploads.json`.
6. `gen_build.py GamemodesScreen_Import "962:26 Gamemodes" --board` → `build.lua` **36,722 bytes, checksum
   2177365687**: built with `anchors not 0.5,0.5: 0`, no MISSING ASSETS.
7. `post_build.lua` (643 / 1555543571): 44 UITextSizeConstraints removed + the 4 plate stroke fades.
8. Checks: `probe.lua` — 11 sizes (iPhone SE … 4K) no section off screen, no new overlaps, **max section error vs
   Figma 0.00 px**, 24 labels, none squeezed (the only design overlaps are the Rays pictures, larger than their cards
   and clipped by them); `inner.lua` — 135 parts, 175 boxes, **worst 0.00 px**, nothing missing, every ImageLabel has
   an image. `preview.lua` → `studio_preview.jpg`; `compare.jpg` stacks Figma over Studio.
9. The Figma TEMP page (1138:2) was deleted afterwards; the group's bounds were unchanged.

## Not done here

Wiring, the runtime template (`Drafts.GamemodesScreen_V2`), the controller and the spec are in
`reference/gamemodes/build/` (CHANGES.md). The import itself is never edited after the build.
