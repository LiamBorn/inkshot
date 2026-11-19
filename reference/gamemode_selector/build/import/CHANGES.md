# gs-import: GamemodeSelector Figma picks + import (2026-11-13)

**Status (23:15Z): LIVE.** The lead's swap MOVED the template to `StarterGui.UI.GamemodesScreen` (Version
"GamemodeSelector", `LiveSince` attribute). No Drafts copy is left; any further template edit goes there.
- Checked read-only at 23:18Z: 281 descendants, FoundChip 126 with its right edge at card w − 12 on all three cards.
- Today's Minimal list is parked by the lead as `Drafts.GamemodesScreen_Minimal`.

**Summary (for the lead).** The four owed Figma edits are done: D1, D2, D6 and D23 (five hidden "(Hover / Selected)"
copies). The template is built: `StarterGui.UI.Drafts.GamemodesScreen_Selector` follows CONTRACT §4's names, with Figma's
own geometry. It has 281 descendants (Frame 56, CanvasGroup 3, ImageButton 5, ImageLabel 48, TextLabel 26), no
scripts, and is Enabled false.
- **Checks:** all 11 sizes pass: Content on screen, Board fit right, no overlaps, every text fits its box. 0 anchors
  off 0.5, 0.5 (CloseX is 1, 0 by contract). All 29 distinct pictures load. At 1080p every measured part is within
  0.6 px of Figma.
- **Captures:** rest, hover and search, against Figma and the plan stills (`checks/`).
- **Uploads:** 11 new pictures; the rest reuse the 10-19 uploads and the game's InkSplat art.
- **Open — one binder line:** Roblox's UIGradient multiplies the frame's BackgroundColor3. With the contract's
  `#251A4B` base, the purple backdrop renders ~6× darker (top (9, 5, 32) instead of (57, 41, 110)). Fix in
  gs-binder's applySwitches (§6 below). Until then the unbound template looks dark in Edit.
  - Verified in a preview with the base set white: the backdrop matches Figma within a mean 1.05 / 255 above the header
    (top (55, 42, 111) vs (57, 41, 110)). See `checks/studio_rest_whitebase.jpg` and `checks/compare.jpg`.
- **Trap:** `card.Selected` / `InviteBtn.Selected` with a dot reads GuiButton's own `Selected` property (a boolean).
  Always use `:FindFirstChild("Selected")`.
- **23:10Z, the lead's runtime-scale review (§8):**
  - No `Base*` attributes remain under `Screen.Board` (31 strokes, 17 shadows); the Board's UIScale scales them once.
    Only CloseX keeps them.
  - TextSizes are whole numbers: 45 / 37 / 18 / 25 / 16.
  - The CloseX ✕ bars are now Scale-sized.
  - Runtime-like captures at 2560 × 1440 and 1280 × 720 with `UiScale.ApplyAll` look the same as 1080p.
  - Descendants: 281 (unchanged).
- **23:14Z (§9):** FoundChip is 126 px (was 116) and grows left from the same right edge. SearchChip stays 140 with its
  pair re-centred for the widest clock.

Session: gs-import ("GamemodeSelector: Figma picks + import"), coordinated by the lead "Gamemode Selector plan with
animations". Contract: `reference/gamemode_selector/build/CONTRACT.md` §4, plus the lead's "Figma's own geometry
wins" paragraph (~22:1xZ).

## 1. Figma (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot `863:146`)

`GamemodeSelector` **1761:1111** is a GROUP, 1920 × 1080 at page (−8679, 15636). I checked its bounds after every edit:
unchanged. Every edit hides rather than deletes, and the user's layer names are kept.

| Pick | What changed | Node ids |
|---|---|---|
| D1 | New group `Backdrop Purple`, index 1, just above `Background`:<br>• `Frame Mask`: a 1920 × 1080 mask, so nothing grows the group.<br>• `Gradient`: #382970 → #251A4B @52 % → #140F2D, top to bottom.<br>• `Glow`: #43253C radial, centre 50 % / 54 %, radii 50 % × 55 %, alpha 0.95 → 0.5 @42 % → 0.<br>• `Splat BL`: InkSplat splat1, 470 px, centre (115, 985), turned like Roblox −18°.<br>• `Splat BR`: splat4, 660 px, centre (1690, 940), Roblox 12°.<br>Each splat is the picture as an ALPHA mask over an `Ink` #372F52 rectangle. `Background`'s two fills (baseplate picture 93247630…, black 80 %) are set hidden. | `Backdrop Purple` 2105:47:<br>• mask 2105:38, Gradient 2105:39, Glow 2105:40<br>• Splat BL 2105:43 = art 2105:41 + ink 2105:42<br>• Splat BR 2105:46 = art 2105:44 + ink 2105:45<br>`Background` 1761:1112 |
| D2 | `Background`'s #BFBFBF 10 px inside stroke hidden (kept); corner radius 50 → 0. | 1761:1112 |
| D6 | CTF `Subtitle`: "Race to the final weapon to win!" → "Steal the enemy flag to score!".<br>FFA `Subtitle`: "The player with the points wins" → "The player with the most points wins!".<br>Each is re-centred on its own centre. `image 2` is kept as the headshot placeholder. | 1761:1469, 2090:39; `image 2` 2092:56 |
| D23 | Five hidden clip frames named like the user's GameLoadout copies ("… (Hover / Selected)"), each just above its source. Each is card + 16 px or square + 10 px a side, with PNG ×2 export settings.<br>**Cards**, bottom to top:<br>• `Art` group: the card's art, clipped by a `Lean Mask` vector (the lean quad inset 6.5 px). The art is a clone of the card frame inside a `Card Art` group, with Title / Subtitle / Arcade Chip, its outer stroke and its drop shadow hidden.<br>• `Ring`: inset 4 px, #0A0A14 92 %.<br>• `Outline`: the lean quad, white, drop shadow 0 / 9 / 12 / 50 %.<br>**Squares:**<br>• `Outline`: lean on 100 px, shadow 0 / 6 / 8 / 50 %.<br>• `Ring`: inset 3 px, #1A1A1A.<br>• The square's `image 2` / `Plus`, cloned and hidden. | • Gun Game (Hover / Selected) **2107:38**<br>• Team Deathmatch (…) **2107:65**<br>• Free For All (…) **2107:127**<br>• AudioCategory (Hover / Selected) **2107:199** (you), **2107:203** (+) |

Source nodes:
- cards: Gun Game 1761:1450, Team Deathmatch 1761:1472, Free For All 1761:1529;
- squares: AudioCategory 2092:54 (`image 2`) and 2092:57 (`Plus`);
- header: Group 547 1761:1136 (Classic Header 1761:1441).

**Figma lessons:**
- A mask does not clip a FRAME sibling. Wrap the frame in a group (`Card Art`) first.
- `useAbsoluteBounds` export settings are only allowed on TEXT; use a clip frame of the export size instead.
- WebP uploads didn't decode (`getSizeAsync` failed and the fill drew nothing). Upload PNG.
- Exports of design-page nodes bake the 30, 30, 30 canvas grey, so the white art was made locally.

**Figma checks** (`checks/`):
- `rest_vs_figma.jpg`: the plan's rest still over the edited frame. Mean |diff| is 0.72 / 255 on the backdrop top and
  0.75 in the splat corner.
- `hover_{ctf,tdm,ffa}_vs_figma.jpg`, `hover_tile_vs_figma.jpg`, `outline_now_vs_figma_tdm.jpg`.

## 2. Real Figma geometry vs the contract's screenshot numbers

The lead accepted Figma's values and CONTRACT §4 now carries them.

| Part | Figma (built) | Contract before |
|---|---|---|
| Cards top y | 454 | 456 |
| Squares | 100 × 100, 8 px apart, y 854..954, centres 906 / 1014 | 96 px, 12 px apart, "900 / 1008" |
| Square Selected | 120 × 120 | 116 |
| Headshot | 92 × 92 centred at (50, 48) of the square | inset 5 |
| Header lines | 2 px at y 429 (left, 354..793) / 428 (right, 1128..1566); alpha 0.85 → 0.12 / 0.12 → 0.85 | 3 px; 795 / 1127; the right line 0.06 → 0.42 |
| Stars | 22 × 24 pictures (the star + its hard 1.5 px shadow); the star itself centred (814.1, 430) / (1107, 430) | 17 × 16 at (815, 430.5) |
| Header label | centre (960.3, 429.8), Text with a 1.5 px black 60 % outline (Figma) + 2 px 45 % shadow | (960, 430.5) |
| Title centres (card y) | 71 (CTF) / 78.5 | 69.4 / 75.8: card-local values from the old 456 top; the absolute positions agree within 0.7 px |
| Subtitle centre (card y) | 107.5 | 104.8 (same reason) |
| Title / subtitle centre x | CTF 196.5 / 196.2, TDM 198.2 / 197.9, FFA 198.2 / 198.4 (Figma's text boxes) | — |

**Text sizes.** Roblox's TextSize is 1.21 × the font's em for FredokaOne and Montserrat (line-height units). The
contract's px are CSS em. The template sizes every string to Figma's text box width, measured at build time with
`TextService:GetTextBoundsAsync`:

| Text | TextSize | Equivalent em | Contract |
|---|---|---|---|
| CTF title | 45 (measured 45.3) | 37.2 | 36.5 |
| TDM / FFA titles | 37 (measured 36.8) | 30.6 | 29.5 |
| Subtitles | 18 (measured 17.8) | 14.9 | 14.6 |
| Header | 25 (measured 25.4) | 20.7 | 21 |
| Chips | 16 | 13.2 | 13.2 |

TextSize is stored as a whole number: the first build's 36.8 / 17.8 became 36 / 17, and §8 set the rounded values.

The binder reads these as its base sizes (good). Layout's `TitleSize 36.5` etc. would shrink them if written to
TextSize as is.

## 3. The template (`StarterGui.UI.Drafts.GamemodesScreen_Selector`)

**Units.** Positions are Scale of the parent (exact); sizes are Offset design px. Everything inside `Board` follows the
Board's UIScale `Fit` (1 in the template; the binder sets it).

**ScreenGui:**
- DisplayOrder, SafeAreaCompatibility, ScreenInsets, IgnoreGuiInset, ResetOnSpawn and ZIndexBehavior are copied from
  today's `UI.GamemodesScreen`. Enabled is false.
- `ClipToDeviceSafeArea` is false, so the 2 × 2 Backdrop covers the insets (gs-specs checks this).
- Attributes as in §4, with `Figma "1761:1111 GamemodeSelector"`. No `Minimal` child.

**Backdrop:**
- The 2 × 2 frame, BackgroundColor3 #251A4B (the contract's).
- UIGradient Rotation 90, keypoints 0 #382970, 0.25 #382970, 0.51 #251A4B, 0.75 #140F2D, 1 #140F2D. The frame is twice
  the screen, so the design's ramp sits on its middle half. This passes gs-specs' first / last / 0.52 ± 0.02 checks.
- `Fill` (0.5 × 0.5):
  - `Glow`: the radial picture, ImageColor3 #43253C, Position Scale (0.5, 0.54), Size Scale (1, 1.1).
  - `SplatBL`: `InkSplat.Art.Splats[1]`, 470 px, Position (0, 115, 1, −95), Rotation −18, UIScale `Scale`.
  - `SplatBR`: `Splats[4]`, 660 px, Position (1, −230, 1, −140), Rotation 12, UIScale `Scale`.
  - Both splats are edge-anchored; the binder rescales them by u.
- `FigmaBackdrop` (Visible false): `Picture` (baseplate, Crop) + `Dim` (black, BackgroundTransparency 0.2).

**Screen › Board › Content.** Content is 1212 × 536 at (960, 685.5), with UIScale `Scale`. Its children:
- `Header`: board 354..1566 × 416..444. Children: LineLeft, StarLeft (UIScale `Scale`), `Label { Shadow, Text }`,
  StarRight, LineRight.
- `ClickInk`, then `Cards`.
- Each card is an ImageButton with ModeId / QueueId / InkColor / Order attributes and UIScale `Scale`. Its children:
  - `Shadow`: 9-slice ImageLabel, card + 15 px a side, 6 px lower.
  - `Body`: CanvasGroup, UICorner 8, holding:
    - `Face`: UIGradient; UICorner 8; two UIShadow Inset: a 2 px white 25 % top and a 3 px black 40 % bottom (Figma's inner shadows).
    - `Art`: the layers named in §4. Every moving layer has UIScale `Scale`.
    - `Shine`: 110 × 300, white transparency 1 / 0.58 / 1, Rotation 18 (Roblox can't skew), parked at card x −115, Visible false.
    - `Border`: UIStroke 3 px black 0.15, BorderStrokePosition Inner, UICorner 8.
  - `Selected`: card + 16 px, ImageTransparency 1, UIScale `Scale` 0.85.
  - `Text`: Title / Subtitle `{ Shadow, Text }` (TextScaled off; UIStroke on both, the Shadow's in its own colour), and three chips:
    - `ArcadeChip`: 84 × 22, gradient, UICorner 4, UIStroke 1.5 Inner 0.5, UIShadow (0, 2, 0) 0.55, UIScale `Scale`. Its `Label` is "ARCADE".
    - `SearchChip`: lime, Visible false. `Label` is right-aligned, `Clock` left-aligned 7 px after it; the clock grows rightwards.
    - `FoundChip`: lime, "MATCH FOUND!", Visible false.
  - `SearchGlow`: card + 6 px a side, UICorner 13, UIStroke 3 px #B2F02C Outer, Visible false. Its `Glow` is a lime 9-slice ring glow.
- `Party`: 208 × 100 centred at (960, 904). Me and InviteBtn sit at X Scale 0.2404 / 0.7596; PartyRow's pitch is
  0.5192 = 108 px.
  - Both squares are 100 px, #1A1A1A, UICorner 5, UIStroke 4 Inner #666 with a UIGradient fading it in from the top,
    UIShadow (0, 7, 5) 0.65, UIScale `Scale`.
  - Each has a `Selected` (120 px, transparency 1, UIScale `Scale` 0.85).
  - `Me.Headshot` is 92 px at (50, 48), Image = SampleImage = R46.
  - `InviteBtn.Plus` is 27 px, #6A6A6A, at (49.15, 49.15).

**Screen.CloseX:** AnchorPoint (1, 0), Position (1, −24, 0, 24), 64 × 64, the squares' look, Visible false, UIScale `Scale`.
The ✕ is two white bars `X1` / `X2` (37 × 7, round ends, ±45°).

## 4. Pictures

New (`final/`, served on 127.0.0.1:8796 for the upload; `uploads.json`):

| File | What | Asset id |
|---|---|---|
| sel_ctf.png 850 × 484 | 2× export of 2107:38 | 80975494104394 |
| sel_tdm.png 852 × 484 | 2× export of 2107:65 | 137238827129200 |
| sel_ffa.png 850 × 484 | 2× export of 2107:127 | 133742468707061 |
| sel_square.png 240 × 240 | 2× export of 2107:199 | 71641876929381 |
| rays_full.png 512² | The rays' raw Figma image (d0545007), NOT clipped. The 10-19 R17 was baked-clipped to the card box, so the open's −15° turn would show its cut corners. | 98224419330690 |
| splat_white.png 384² | The white splat: the union of the 10-19 R26 + R27 alphas (same shape, each clipped on a different side). One picture serves SplatYellow / SplatPurple / Splat1..4, which are one vector shape scaled; boxes are frame × 192 / 190. | 73437091017013 |
| star_white.png 44 × 48 | The header star (Figma path, white) + its hard 1.5 px 40 % shadow | 100946532223232 |
| glow_radial.png 512² | Backdrop glow, white, alpha 0.95 → 0.5 @42 % → 0 | 132023884192935 |
| card_shadow.png 188² | The cards' drop shadow (0, 6, blur 10, 55 %), 9-slice (60, 60, 128, 128), SliceScale 0.5 | 97907646801123 |
| glow_ring.png 360² | E9 lime glow (CSS box-shadow 0 0 20px 55 % outside the ring), 9-slice (146, 146, 214, 214), SliceScale 0.5 | 87643289306231 |
| baseplate.png 1024 × 553 | The frame's baseplate picture (93247630, 2161 × 1168), for Backdrop "Figma" | 123240616528536 |

Reused, from `reference/gamemodes_figma_export/uploads.json`:
- R18 / R25 clouds, R19 / R20 / R21 guns, R22 / R32 grain, R23 halftone;
- R28 / R30 TDM players, R40–R43 FFA players;
- R46 `image 2` (its raw hash 3defc764 = Figma's), R47 plus.

The backdrop splats are the game's own `InkSplat.Art.Splats[1]` / `[4]` (100490368720940 / 109015510302567). They are
the same shapes as Figma's Splat BL / BR (`checks/backdrop_splats_figma_vs_studio.jpg`).

## 5. Checks (Studio, Edit)

**`code/check_selector.lua`.** It lays out a copy at the skill's 11 sizes (iPhone SE … 4K, Board fit = min(W / 1920, H / 1080)):
- every size: Content on screen and the Board scale right; no overlaps between header / cards / squares; 19 labels per
  size, all fitting their boxes;
- 1080p: every part checked against Figma's box within 0.6 px. The Selected pictures were measured at their rest UIScale
  0.85 (361.2 × 205.7 = 0.85 × 425 × 242, centred on the card), which is right;
- 0 anchors off;
- 29 distinct pictures, 29 Success.

**Captures** (viewport 1249 × 640, board fit 0.593; `code/preview_selector.lua`, a non-Archivable copy, removed afterwards):
- `studio_rest.jpg`: the template as built, dark backdrop (§6).
- `studio_rest_whitebase.jpg`: the same with the binder fix emulated.
- `compare.jpg`: Figma over the white-base capture. Backdrop mean |diff| 1.05 / 255 above the header.
- `compare_cards_zoom.jpg`: the header and cards row, Figma above Studio; same layout, texts, chips and art.
- `studio_hover.jpg`: all five Selected looks on at once (cards ×1.04, bodies faded): the plan's hover look, text upright.
- `studio_search.jpg`: TDM SEARCHING 0:12 + lime ring, FFA MATCH FOUND!, the ✕ (unscaled in the preview).
- `backdrop_splats_figma_vs_studio.jpg`: same splats; darker background (§6).

**Edit-capture gotcha:** the first capture after making a Selected picture visible came back without it. The next
capture drew it; the image had to be fetched and drawn once.

## 6. For gs-binder / the lead (not done here: no scripts)

1. **Backdrop colour.** UIGradient.Color multiplies BackgroundColor3, so on `#251A4B` the ramp renders ~6× too dark. In
   `GamemodesSelector` `applySwitches`:
   - old: `backdrop.BackgroundColor3 = if mode == "Dim" then Color3.new(0, 0, 0) else bdColor`
   - new: `backdrop.BackgroundColor3 = if mode == "Dim" then Color3.new(0, 0, 0) elseif mode == "Purple" then Color3.new(1, 1, 1) else bdColor`
   With a white base the gradient shows #382970 → #251A4B → #140F2D as drawn. The template keeps #251A4B as the flat
   colour for "Figma" (the specs check it).
2. **`Selected` children of ImageButtons:** `card.Selected` / `InviteBtn.Selected` is the GuiButton property (boolean).
   Use `FindFirstChild("Selected")`.
3. **Layout numbers to refresh** (if the binder writes them): title / subtitle centres 71 / 78.5 / 107.5; TextSize bases
   as listed in §2; header line ends 793 / 1128.

## 7. Files

- `code/build_selector.lua` (source)
- `code/build_selector.paste.lua` (what ran: 21,310 bytes, checksum 1994831259; `gen_paste.py` fills the asset ids)
- `code/check_selector.lua`, `code/preview_selector.lua`
- `figma_export/`: Figma exports, raw baseplate
- `final/`: uploaded PNGs; `uploads.json`
- `checks/`

No scripts were created or changed in the place, so there are no CHECKSUMS.tsv lines. The template is the only thing
added (and the TEMP probe and preview copies, removed).

**Studio lock windows** (`reference/audit_cleanup/.studio_lock`):
- 22:29:51–22:36:16Z: uploads, build, checks, captures;
- 22:48:37–22:49:00Z: the white-base capture;
- 23:09:21–23:10:57Z: the §8 fix, the shadow test, runtime captures;
- 23:13:36–23:14:11Z: the §9 chip widths and their capture.

## 8. Runtime-scale fix (23:10Z; the lead's independent review)

UiScreens runs `UiScale.Attach(gui)` (`StarterPlayer.StarterPlayerScripts.Client.UI.UiScale`) on every bound screen.
It sets UIStroke.Thickness = BaseThickness × f and UIShadow blur / offset / spread = Base* × f (whole px), with
f = min(W / 1920, H / 1080). The Board's UIScale "Fit" = f scales its descendants as well. So every stroke or shadow
under the Board that carried `Base*` (all of them; the builder borrowed the skill's Scaler convention) would get f²:
×1.78 at 1440p, ×4 at 4K, thinner at 720p.

1. **UIShadow test** (`code/shadow_test.lua`, `checks/uishadow_under_uiscale_test.jpg`). The left column is 100 px
   boxes with offset 20, blur 0 / 10 and no UIScale. The right column is 200 px boxes with offset 40, blur 0 / 20 under
   UIScale 0.5. They are identical, so a UIScale scales UIShadow offset and blur too.
2. **Fix** (`code/fix_runtime_scale.lua`, STRIP_SHADOWS = true), all under Screen.Board:
   - `BaseThickness` removed from 31 UIStrokes;
   - `BaseBlur` / `BaseOffset` removed from 17 UIShadows;
   - their 1920 × 1080 values kept;
   - left with `Base*`: only `Screen.CloseX`'s UIStroke (BaseThickness 4) and UIShadow (BaseBlur 5, BaseOffset (0, 7)),
     which are outside the Board's UIScale.
3. **TextSize is stored whole.** The builder's 36.8 / 17.8 had become 36 / 17. Now CTF title 45, TDM / FFA titles 37,
   subtitles 18, header 25, chips 16 (Shadow labels too), the nearest whole sizes to Figma's widths.
4. **CloseX bars** `X1` / `X2`: Size UDim2.fromScale(37 / 64, 7 / 64). They were Offset 37 × 7 and did not follow the
   binder's CloseX sizing.
5. **Runtime-like captures** (`code/preview_runtime.lua`). The draft is laid out on a clipped 2560 × 1440 / 1280 × 720
   holder scaled down to the viewport, with Board Fit = f, the binder's white Purple base and u-placed splats, then
   the game's own `UiScale.ApplyAll(gui, f)`:
   - `checks/runtime_2560x1440.jpg`: f 1.333; the CTF Border stroke stays 3 (×1.333 by the UIScale only); CloseX
     stroke 5.33 = 4 × f.
   - `checks/runtime_1280x720.jpg`: f 0.667; Border 3; CloseX 2.67.
   - Both look like the 1080p capture.
6. Descendants: 281 (only attributes, TextSize and two Sizes changed).

`code/build_selector.lua` now builds this state directly (no `Base*` in stroke() / shade(), CloseX's added explicitly,
whole sizes, Scale bars). `build_selector.paste.lua` was regenerated for the record (21,465 bytes, checksum
3969165452); the live template was patched in place, not rebuilt.

The 127.0.0.1:8796 picture server is stopped.

## 9. Chip padding (23:14Z; the lead's ask from gs-binder's previews)

At TextSize 16 (Montserrat Heavy, measured with GetTextBoundsAsync), "MATCH FOUND!" is 114 px wide and filled the
116 px FoundChip to its right edge.
- **FoundChip:** now 126 × 22, so the label has 6 px a side. The right edge stays at card w − 12 (381 / 382 / 381) and
  the chip grows left.
- **SearchChip:** stays 140 × 22. "SEARCHING" (86 px) + 7 px + the widest clock of 0:00 / 0:12 / 0:59 / 9:59
  (32.5 px) = 125.5 px, so there are 7.25 px a side.
  - `Label` (right-aligned) and `Clock` (left-aligned) are re-placed so that pair is centred.
  - A clock past 9:59 runs a few px into the right padding.
- **Capture:** `checks/chips_widened.jpg` (zoomed ×1.6): SEARCHING 9:59 on CTF, SEARCHING 0:12 + ring on TDM, MATCH
  FOUND! on FFA.
- Descendants: 281. `code/build_selector.lua` builds the same widths.
- `build_selector.paste.lua` regenerated for the record: 21,647 bytes, checksum 1122558756.

## 10. Lessons for the figma-roblox-ui-import skill (not merged into the skill: outside this session's scope)

**Figma**
1. **A mask does not clip a FRAME sibling.** Inside a group, an isMask vector clipped a RECTANGLE but not a FRAME. The
   group's bounds stayed the frame's, which is how to spot it. Wrap the frame in its own group (`Card Art`), then the
   mask works.
2. **WebP uploads (upload_assets) don't decode.** `getImageByHash(..).getSizeAsync()` fails ("Could not read image size
   from image metadata") and the fill draws nothing, even as a mask. Upload PNG (same art, re-encoded).
3. **`useAbsoluteBounds` export settings are refused on anything but TEXT**, and the failed call rolls back. To export
   an exact box (a picture + margin that crops its own drop shadow), make the copy a clip FRAME of that size with
   fills [].
4. **Exports of design-page nodes bake the 30, 30, 30 canvas grey** (download_assets of a splat frame / an icon). For
   white art:
   - rasterise the node's SVG path locally (the star: a plain polygon + its hard 1.5 px 40 % shadow);
   - or rebuild it from earlier pictures (the splat: the union of two 10-19 pictures clipped on different sides).
5. **Earlier imports' pictures may be baked-clipped to their card box** (prepare.py's round-well clip). A part that
   turns or scales inside a CanvasGroup (rays −15° → 0, splats 0.5 → 1) needs the unclipped art: the raw image fill
   for image layers, a fresh silhouette for vectors.

**Roblox**
6. **UIGradient.Color multiplies BackgroundColor3.** A gradient on a coloured frame renders darker (#251A4B base →
   ~6× darker). Use a white base where the gradient must show its own colours (here: the binder, in Purple mode).
7. **A child named like a property of its parent is shadowed:** `ImageButton.Selected` is GuiButton's boolean, not
   the `Selected` child. Use `FindFirstChild("Selected")` (and `FindFirstChild("Scale")` for UIScales).
8. **TextSize:**
   - It is stored as a whole number (36.8 → 36).
   - For FredokaOne and Montserrat it is ≈ 1.21 × the CSS em, i.e. the line height.
   - Size each string to Figma's text box width with `TextService:GetTextBoundsAsync` (FredokaOne ≈ Fredoka Bold
     width at TextSize = 1.13 × Figma px), then round.
9. **Montserrat Black is `Enum.FontWeight.Heavy`.** There is no `Black` member: the first build failed on it before
   creating anything.
10. **`Base*` attributes under a UIScale scale twice.** UiScreens' `UiScale.Attach` (Client.UI.UiScale) sets UIStroke
    Thickness = BaseThickness × f and UIShadow blur / offset = Base* × f. A UIScale also scales strokes AND UIShadow
    offset / blur (tested: `checks/uishadow_under_uiscale_test.jpg`). So on a UIScale-fitted Board, leave Base* off
    everything under it and keep it only on parts outside the UIScale (here CloseX). The skill's builder writes
    Base* everywhere (made for its Scaler on Scale layouts), so a --board build under a UIScale must strip them.
11. **Children of a button that a binder resizes must be Scale-sized.** The ✕ bars were Offset 37 × 7 and stayed put
    when CloseX was resized.
12. **Edit captures:** the first capture after a picture turns visible can come back without it; capture again.
    PreloadAsync of instances may report failures for empty / transparent images while every id loads; check ids
    with fresh ImageLabels.
