# Matching Bar import (Figma 1528:1946 → Studio), 2026-11-02

The request (the user, relayed by the LobbyHUDNewPolished lead): "implement the LobbyHUD into Studio… import all the
frames from Figma… scaled for Mobile, Console, and PC… the plan's animations, tweens and effects". This folder is the
Matching Bar's part of it, done by session **lhp-matchbar** with the `figma-roblox-ui-import` skill (contract
`reference/lobby_hud_polished/build/CONTRACT.md` §3.3 / §5.4; build record `../lobby_hud_polished/build/matchbar/CHANGES.md`).

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot › **LobbyHUDNewPolished** `1256:83` › **Matching Bar**
  `1528:1946`, at (661, 77) in the 1920 × 1080 frame, **582 × 167** (render `figma_group.png`).
- **Figma changed after the plan:** the plan (written earlier on 11-02) gives the bar as 661–1261 × 77–253 with a 170 px
  cancel button at 1091–1261 × 83–253. The file now has a **150 px** button at 1093–1243 × 94–244 (centre 1168, 169; its X
  52.98 px); everything else is as planned. This import follows the file.
- **Built:** `StarterGui.UI.Drafts.MatchmakingScreen_MatchingBarImport` in WIP (Enabled = false, not live). The runtime
  template is `Drafts.MatchmakingScreen_V2`, built from this import by `../lobby_hud_polished/build/matchbar/template_v2.lua`.
- **Left out (D26, never uploaded):** `Card Art (Image)` 1528:1954 (the whole `Card Art` group 1528:1952 with its
  `Card Shape` mask, which draws nothing without the picture) and `Character (Art)` 1528:1956: Fall Guys-style
  placeholder art, another studio's IP. The card comes back as its **shape alone** (exported separately, white, tinted
  grey in Roblox); the character is the player's **avatar thumbnail** at runtime.

## Pipeline

`make_params.py` → `params.json` (root = the whole LobbyHUDNewPolished frame so the bar keeps its design spot; every other
layer of the frame skipped; the Matching Bar group cut and rebuilt as ONE section `Bar`; the Status Panel and the Cancel
Button flattened, their hourglass and X kept as their own parts) → `planner_run.js` (sheet mode; stored plan **MATCH**,
len 875, hash 1221768946; TEMP page `1563:38`, sheet `1563:39`) → `plan_raw.lua` → `fix_plan.py` (Mode widened to 114
px from its left edge, Clock to 110 px centred) → `plan_fixed.lua` → `prepare.py` → `final/R1–R5.png` → uploads →
`build.lua` (20800 bytes / 268283984).

**Extras** (same TEMP page, then deleted; `extras/`, ids in `extras_uploads.json`):
- `card_shape.png`: the `Card Shape` vector 1528:1953 unmasked, white, in a 180 × 118 holder (1 px margins);
- `cancel_lime.png`: the Cancel Button 1528:1965 without its X, the face's radial gradient re-coloured #C1F439 → #9FDB22
  (the plan's lime button, `preview/art/parts/mm2_cancel_lime.png`), rim, ring and halftone kept; 152 × 152 holder;
- `check.png`: the ✓ (the preview's path scaled to the 52.98 px X: M 7,31 L 22.5,46.5 L 53,14 × 0.883, stroke 12.36, round
  caps and joins), white (tinted #023846 in Roblox), in the X's 55 × 55 box.

The TEMP page was deleted and the Figma lock released at 21:10:56; the bar's bounds were re-read after (unchanged).

## Tree (the import)

```
MatchmakingScreen_MatchingBarImport   ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1528:1946 Matching Bar (LobbyHUDNewPolished 1256:83)"
  Scaler                   the standard designer Scaler
  Screen
    Bar                    the section, 582 x 167 at (952, 160.5) design px, aspect-locked (3.485)
      Pill                 ImageLabel, white (tint)                                      R1
      Card                 Frame (the "1v1" text box)
        Mode               TextLabel FredokaOne "1v1", black 52 %, UIStroke white 5 (box widened to 114, left edge kept)
      Panel                Frame 237.9 x 112.3
        Art                ImageLabel: panel + grunge + splats                           R2
        Status             TextLabel FredokaOne "Matching..." white
        Clock              TextLabel FredokaOne "0:45" white (box 110)
        Hourglass          ImageLabel, white (tint)                                      R3
      CancelBtn            ImageButton 150 x 150
        Art                ImageLabel: rim, ring, pink face, halftone                    R4
        X                  ImageLabel, white (tint)                                      R5
```

## Pictures → asset ids

| Part | Picture | Bytes / checksum | Asset |
|---|---|---|---|
| Pill | `final/R1.png` 882 × 260 | 3240 / 2001229115 | 93371108530550 |
| Panel.Art (→ Plate) | `final/R2.png` 480 × 230 | 9696 / 1721987317 | 102627835687412 |
| Panel.Hourglass | `final/R3.png` 38 × 46 | 760 / 659451301 | 105800431744341 |
| CancelBtn.Art (→ Base) | `final/R4.png` 304 × 304 | 76440 / 2086340701 | 135703369063001 |
| CancelBtn.X | `final/R5.png` 110 × 110 | 1275 / 3210930740 | 103429325022173 |
| Card.Shape (template) | `extras/card_shape.png` 360 × 236 | 3323 / 2178673529 | 132470378866296 |
| CancelBtn.BaseLime (template) | `extras/cancel_lime.png` 304 × 304 | 75620 / 3852411737 | 74700706673680 |
| CancelBtn.Check (template) | `extras/check.png` 110 × 110 | 1149 / 1031738904 | 98172893634937 |

All 8 preloaded with `AssetFetchStatus.Success` (ImageLabel preload). The binder's three ink-ring pictures are in
`../lobby_hud_polished/build/matchbar/art/` (`uploads.json` there).

## Checks (make_checks.py)

- post_build: 3 UITextSizeConstraints removed (FitLine labels).
- probe, 11 sizes (iPhone SE … 4K): no section off screen, no new overlaps, max section error vs Figma **0.00 px**;
  texts: 3 labels, none squeezed.
- inner: 12 parts, 12 boxes, worst **0.00 px**; nothing missing; every ImageLabel has its picture.
- Every GuiObject anchored 0.5, 0.5 (0 exceptions).
- Visual: `studio_preview.jpg` (Edit preview over a peer's Settings preview, 1464 × 640 viewport) and `compare.jpg`
  (Figma render on top, Studio below): the layout matches; the card picture and the character are absent by design.

## Not done here

- Not live: the lead swaps `Drafts.MatchmakingScreen_V2` in as `StarterGui.UI.MatchmakingScreen`.
- The "1v1" black-52 % fill with a white OUTSIDE stroke can't be drawn as such in Roblox (a UIStroke is centred on the
  letter edge, so it shows through a see-through fill): the runtime template uses an opaque pre-mixed fill and a 10 px
  outline (5 px shows) instead.
