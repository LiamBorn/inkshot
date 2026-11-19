# Matchmaking Banner import (Figma 1160:242 → Studio), 2026-10-20

The request (2026-10-20, the user, relayed by the lead): "Make sure to import this frame from Figma and put it within
Studio" — the **Matchmaking Banner** the user added to LobbyHUDNew. Done by the matchmaking build's banner session
(mm-banner) with the `figma-roblox-ui-import` skill.

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot › **LobbyHUDNew** `1049:606` › Group 501 `1160:241` ›
  **Matchmaking Banner** `1160:242`, at (658, 60) in the 1920 × 1080 HUD, 604.57 × 110.29.
- **Built:** `StarterGui.UI.Drafts.MatchmakingScreen_Import` in WIP (Enabled = false). The runtime template the game uses
  is `StarterGui.UI.MatchmakingScreen`, built from this import by `../template.lua` (record: `../CHANGES.md`).
- **Pipeline:** the skill without `--board` (a HUD piece). `make_params.py` → `params.json` (root = the whole LobbyHUDNew
  group so the banner keeps its design spot; every other LobbyHUDNew layer skipped; Group 501 cut and rebuilt as one
  section `Banner`) → `planner_run.js` (sheet mode, stored plan **MATCH**, len 1092, hash 2016436976) → `plan_raw.lua`
  → `fix_plan.py` → `plan_fixed.lua` → `prepare.py` with `prepare.json` (`raw_px` 512 for the halftone source) →
  `final/R1-R3.png` → 3 uploads (`uploads.json`) → `build.lua` (20937 bytes / 562323735).

## Tree

```
MatchmakingScreen_Import   ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1160:242 Matchmaking Banner (LobbyHUDNew 1049:606)"
  Scaler                   the standard designer Scaler (4123 / 4277262801)
  Screen
    Banner                 the section, 603.6 x 109.3 at (959.8, 114.6) design px, aspect-locked
      OffsetShadow         Frame rgb(228, 228, 228) 44 %, offset 8, 9
      Panel                Frame #030919, clips
        Halftone           ImageLabel (the Figma image fill, FILL crop, 9 %)            R1
        Grain              ImageLabel (the tiled noise, 8 %)                             R2
        TopEdge            Frame white 6 %, 2 px
      ModeIcon             ImageLabel (the white gun-hand vector, its drop shadow baked) R3
      Mode                 TextLabel FredokaOne "1V1"           (box widened to 250: SOLO / TDM fit)
      Status               TextLabel FredokaOne "MATCHMAKING..." #8C8F9C (box 258)
      Timer                TextLabel FredokaOne "0:46"          (box 128: 10:00+ fits)
      CancelBtn            ImageButton: gradient #F53B30 -> #A20E0A (UIGradient), UICorner 5, clips
        Label              Frame { Shadow, Text } "X" (2 px #4E0503 outline, drop 0, 2 black 45 %)
```

Note: the Figma Mode text reads "1 V1" (a plain space); its render shows 1V1 and the game writes 1V1 / 2V2 / SOLO / TDM,
so the sample text is "1V1" (`fix_plan.py`).

## Pictures → asset ids (`uploads.json`)

| Part | Picture | Asset |
|---|---|---|
| Panel.Halftone | R1 (512 × 57, the Figma source cropped as FILL) | 99933468059213 |
| Panel.Grain | R2 (1024 × 176, the 2× sheet export of the tiled grain) | 119886931603689 |
| ModeIcon | R3 (198 × 160, white + its shadow) | 113841969940064 |

The runtime template adds one more picture, a white ellipse ring for the banner's ink rings
(`../art/ring_ellipse.png`, 81398703053757).

## Checks (make_checks.py: post_build / probe / inner / preview)

- post_build: 5 UITextSizeConstraints removed (FitLine labels).
- 11 screen sizes (iPhone SE … 4K): no section off screen, no new overlaps, max section error vs Figma **0.00 px**;
  texts: 4 labels, none squeezed.
- inner: 12 parts, 14 boxes, worst **0.00 px**; nothing missing; every ImageLabel has its picture.
- Every GuiObject anchored 0.5, 0.5 (0 exceptions).
- Visual: `studio_preview.jpg` (Edit preview, 1464 × 721 viewport) and `compare.jpg` (Figma 2× render on top, Studio
  below): layout matches; FredokaOne vs Fredoka Bold as expected.

## Not done here

- (Done) the import's TEMP sheet page (1173:2) was deleted afterwards; the banner's bounds re-read unchanged
  (658, 60, 604.57 × 110.29). The import never changed the user's design.
- No memory note (the lead writes memory for this build).
