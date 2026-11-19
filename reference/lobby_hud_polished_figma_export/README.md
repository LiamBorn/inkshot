# LobbyHUDNewPolished import (Figma 1256:83 + Leaderboard 1443:69 + TopBar 1522:1791 → Studio), 2026-11-02

The request (2026-11-02, the user): "Now implement the "LobbyHUD" into Studio under the WIP place owned by NightXLiam.
1. Import all the frames from Figma into Roblox Studio, and make sure they are all scaled for Mobile, Console, and PC.
2. Make sure to look at the plan of how its Animated, Tweened, and add the effects from the plan", then "Open up multiple
Chats/Worktrees to speed up the process". This import is the lhp-import session's part
(`../lobby_hud_polished/build/CONTRACT.md` §2 / §5.1): the Figma import plus the runtime template; the binders, the
Matching Bar and the swap belong to the other sessions.

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot › GROUP **LobbyHUDNewPolished** `1256:83`
  (1920 × 1080) plus the two page-level overlays laid over it: **Leaderboard** `1443:69` and **TopBar** `1522:1791`
  (they are not children of the frame, so Figma's render of the frame leaves them out). Left out: the frame's
  `Background` (`1256:84`, the mock baseplate) and the **Matching Bar** `1528:1946` (lhp-matchbar imports it).
  Bounds re-read after the build: unchanged (frame at −6471, 4566; Leaderboard 1546, 77 340 × 246; TopBar 1647, 29
  207 × 64.1; Server Status 1261, 37, where the user moved it).
- **Built:** `StarterGui.UI.Drafts.LobbyScreen_PolishedImport` in WIP (Enabled = false, 171 descendants: Frame 39,
  ImageButton 16, ImageLabel 40, TextLabel 31; 0 anchors off 0.5, 0.5). The runtime template the binders use is
  `Drafts.LobbyScreen_Polished`, built from it by `../lobby_hud_polished/build/import/template_v3.lua` (its tree, boxes
  and binder notes: `../lobby_hud_polished/build/import/TREE.md`; record: `.../build/import/CHANGES.md`).
- Not live: nothing reads either draft yet (the lead adds the dispatcher branch and swaps).

## Tree (the import; what each part is)

```
LobbyScreen_PolishedImport  ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1256:83 LobbyHUDNewPolished"
  Scaler                     LocalScript (the importer's standard one; the template uses the live screen's)
  Screen
    Hotbar                   Group 522: the bottom tab bar (633–1289 × 950–1052)
      Plate                  bar + halftone + grain + edge, one picture (R1)
      LoadoutBtn … PassBtn   ImageButtons (Figma's 124 × 98 cells; Inventory 134)
        Glow / Shadow / Holder   (LoadoutBtn only) the lit blue splat as drawn: blurred glow, 30 % copy, splat
        IconShadow           (LoadoutBtn only) Figma's lit-icon drop shadow as a black copy 3 px down
        Icon                 the tab picture (27 % on the dim tabs, as drawn)
        Title                FredokaOne 18 for all five (★ D4; Figma had Luckiest Guy on three)
        Badge { Dot, Count } native red dot + "2" (27 % on the dim tabs, as drawn)
    SpawnBtn                 Group 440 (836–1086 × 818–929)
      Blob                   Bubble1–6 (5, 6 = the drips), Body, Rim (Figma's second Body layer), Shade (empty), Swirls, Shine
      Title { Shadow, Text } "SPAWN" FredokaOne 40, 3 px stroke, hard shadow
    Status                   Server Status: Region, Pin, Ping, Fps, Version (Montserrat ExtraBold)
    Players                  the Leaderboard overlay: Slot1–5 { Bar, PlayerName, Wins } (Slot3 = the white "you" row),
                             Header { Bar, Title, Trophy }, Arrow (ImageButton)
    TopBar                   the TopBar overlay: Pill, SettingsBtn / CloseBtn / NewsBtn / DailyRewardsBtn / CodesBtn /
                             PlaytimeRewardsBtn { Hover, Icon | Label "X" }, Tip { Pill, Label, Pointer }
    Party                    Me { Headshot }, InviteBtn { Plus } (the two AudioCategory squares)
    Currency                 Coins / Gems { Holder, AddBtn { Icon }, Counter, Icon }
```

## Buttons and recolouring

- Buttons are ImageButtons (tabs, SPAWN, InviteBtn, the + tiles, the arrow, the top bar buttons); texts are
  TextLabels (FredokaOne ≈ Figma Fredoka Bold at 1.155 ×, Montserrat ExtraBold for the status line).
- Native (recolour in Studio): the badge dots, the coin / gem bars, the party squares (stroke faded from the top by a
  UIGradient), the top bar pill and hover circles, the name pill.
- One-colour pictures are white with `ImageColor3` (the party +, the AddBtn +, the pointer). The template adds the
  white splat / gloss / glow art that takes every tab's ink (TREE.md).

## Pictures → asset ids (`uploads.json`; `pieces.json` maps merged copies)

| Part | Asset | Key |
|---|---|---|
| Hotbar Plate | 115164306027248 | R1 |
| LoadoutBtn Glow / Shadow + Holder (blue, as drawn) | 75267916021575 / 83099814038535 | R2 / R3 (= R4) |
| Tab icons Loadout / Inventory / Shop / Gamemodes / Pass (+ IconShadow) | 118247423631342 / 129209190631898 / 88495255795837 / 121914134635947 / 109766753752958 | R5 R7 R9 R11 R13: LobbyHUDNew's uploads (pixel-identical, not re-uploaded) |
| SPAWN Bubble1 / 2 / 3 / 4-6 | 110547948718380 / 84209463061183 / 139477652120703 / 80127049845159 | R15 R16 R17 R18 (= R19, R20) |
| SPAWN Body / Rim / Swirls / Shine | 91804491133261 / 93011333767558 / 140061352423756 / 71438584118810 | R21–R24 |
| Status Pin | 116317270625202 | R25 |
| Players Slot1 / Header / Slot2+4 / Slot3 (white) / Slot5 bars | 103194460355511 / 86824988123910 / 89435490100362 / 121936300807246 / 71078854003507 | R26 R27 R29 (= R31) R30 R32 |
| Players Trophy / Arrow | 74266135015636 / 106895643467385 | R28 / R33 |
| TopBar Settings / News / Daily Rewards / Codes / Playtime Rewards icons | 87269882894021 / 109752726061338 / 131606417600308 / 125271364512985 / 112055665226306 | R36 R39 R41 R43 R45 |
| TopBar Tip Pointer | 118827383288466 | R46 |
| Party Headshot (Figma's sample picture) / Plus | 132848446092332 / 111394863007931 | R48 / R50 |
| Coins AddBtn tile / Gems AddBtn tile / AddBtn + | 120074651072654 / 102149696488941 / 110793993585052 | R52 / R56 / R53 (= R57) |
| Coin / gem icon | 93848657319439 / 79625077946047 | R54 / R58 |
| Template art: white splat / gloss / white glow / SPAWN ShineMask | 91880491965778 / 99697612870993 / 132187367138024 / 80312964130239 | X1–X4 (`final/X*.png`, made by `.../build/import/make_art.py`) |

Pictures that became native parts were never uploaded (badge dots R6 R8 R10 R12 R14, coin / gem bars R51 / R55,
party panels R47 / R49, top bar pill R34, hover circles R35 R37 R38 R40 R42 R44).

## Scaling (phone, tablet, console, PC)

HUD mode (no Board): each top-level section (Hotbar, SpawnBtn, Status, Players, TopBar, Party, Currency) is a Frame
in Scale, aspect-locked (FitWithinMaxSize) and centred on its design spot, so the corners spread on wide screens and
the centre stays put; `ScreenInsets = DeviceSafeInsets`; every GuiObject is anchored at 0.5, 0.5 (0 exceptions);
the Scaler keeps strokes, shadows and big text proportional. The plan's per-device layouts (phone ×1.5 bottom row,
TV safe area …) are the binders' job (CONTRACT §3.1).

## Pipeline (the `figma-roblox-ui-import` skill)

1. `make_params.py` → `params.json` (renames, skips, `extra` overlays, `flatten` Group 522, `keep` the SPAWN jelly
   and Me, `move` SPAWN's text / the trophy / the name pill, `groups` Party + Currency).
2. Planner tree, then the sheet run (TEMP page `1555:38`, sheet `1555:39`, stored plan `1555:179`): 127 elements,
   58 pictures; `plan_raw.lua` copied and verified (len 9825, hash 1008823245: MATCH); `rects_raw.txt`.
3. `download_assets`: `sheet.png` (2×, 3804 × 940) and the 15 source images in `raw/` (`dl/` holds every download).
4. `fix_plan.py` → `plan_fixed.lua` + `rects.txt` (changes listed in its docstring: native parts, D4 titles, text
   widths, the AddBtn tiles, the icon shadow, the top bar boxes, and the Plate moved 4 px down: the planner measured the
   flattened art on a clone without the tab buttons).
5. `prepare.py prepare.json` → `final/` (42 pictures → 37 files; merges R4→R3, R19/R20→R18, R31→R29, R57→R53),
   `pieces.json`, `plan.lua`.
6. Uploads: 32 new + the 4 template extras (batches of 3–6; one batch hit "Target is not reachable" while peers ran
   specs and was retried), 5 reused ids → `uploads.json`.
7. `gen_build.py LobbyScreen_PolishedImport "1256:83 LobbyHUDNewPolished"` → `build.lua` 31299 bytes, checksum
   3946846314 (the first build, 2468488227, had the Plate 4 px high; it was rebuilt and the old copy destroyed).
8. `post_build.lua`: 31 UITextSizeConstraints removed from FitLine labels; the two party strokes faded (UIGradient).

## Checks

- `probe.lua` (11 sizes, iPhone SE 667 × 375 … 4K): no section off screen, **no new overlaps** (the design's own:
  the blurred glow under SPAWN, the name pill over the players header, the status line under the open bar), max section
  error vs Figma **0.00 px**, 30 labels, none squeezed.
- `inner.lua`: 124 plan parts, 126 boxes, worst **0.00 px**, nothing missing, every ImageLabel has an image.
- Visual, exact: the import laid out at 1920 × 1080 in Studio, dumped (`.../build/import/tools/dump.lua`) and redrawn with
  the uploaded pictures and Studio's own fonts over Figma's Background (`tools/redraw.py`), against Figma's renders of
  the frame and both overlays: `compare.jpg` (Figma / Studio redraw / 4 × difference). Every section lines up best at a
  0, 0 shift; the whole frame differs by 1.12 / 255 on average (Matching Bar masked); what is left is FredokaOne vs
  Fredoka Bold glyphs and Montserrat Bold standing in for ExtraBold in the redraw.
- `studio_preview_first_build.jpg`: Studio's own capture of the first build (1464 × 640 viewport). A capture of the
  rebuild wasn't possible: Studio had stopped drawing (window in the background).

## Not done here

- Not wired / live: the binders (`HudPolished`, `HudCorner`), the dispatcher branch and the swap are the other sessions'.
- The Matching Bar is lhp-matchbar's import (`reference/matching_bar_figma_export/`).
- Figma's TEMP import page was deleted after the export; nothing else in Figma was changed.
