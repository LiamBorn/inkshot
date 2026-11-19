# Import: XP Feed + NewCrossHair (Figma NewPolishedGameplay, 2026-10-27)

> "Studio is open, go with the recommendations and make it live 1. make sure to import it from figma first into studio
> 2. Make sure its scaled for all devices Mobile, Console, and PC"

**Where:** `StarterGui.UI.Drafts.NewPolishedHUDScreen_Import` (Enabled = false). It is the reference copy of the two
new parts as drawn; the live HUD uses their pictures through the template (`Drafts.GameplayHUDScreen_FinalV2`,
swapped live) and the binders (CrosshairRig "New", Final.XPFeed).

**Figma:** Splatoon UI › InkShot › NewPolishedGameplay (`1309:12`) › FinalGameplayHUD (`1059:1884`): only
**XP Feed** (`1244:2`) and **NewCrossHair** (`1308:2`) were imported (`params.json` skips every other layer). The two
icons the frame doesn't draw (D35) were drawn on the import's TEMP page in the drawn icons' style and kept in Figma
beside the frame: frame `1348:38` "XP Feed extra icons (2026-10-27)" (CrownIcon `1344:38`, AssistIcon `1344:44`,
Blot `1344:49`, BlotRim `1344:51`).

## Tree
- `Screen.XPFeed` (section, aspect-locked) > `Line1` (Icon > Art skull; Words > Shadow + Text "[+75 Coins] Kill") and
  `Line2` (Icon > Art target; Words "[+25 Coins] Headshot"). Text: FredokaOne, UIGradient white → #F1E2D8 (top to
  bottom), UIStroke 1 px black 28 %, a Shadow copy 1.8 px down at 42 %.
- `Screen.NewCrossHair` (section) > `Ring` (Art: ring + glows), `Dot` (Art), `SpreadTL` / `SpreadTR` / `SpreadBL` /
  `SpreadBR` (lines with their glows).
- Built: Frame 10, ImageLabel 8, TextLabel 4; every anchor 0.5, 0.5.

## Pictures (2x; `uploads.json` + `assets_extra.json`)
| Part | File | Asset |
|---|---|---|
| Kill icon (skull, shadow baked) | final/R1.png 74×70 | rbxassetid://78052185367506 |
| Headshot icon (target) | final/R2.png 70×72 | rbxassetid://80477072316444 |
| Ring (+ glows) | final/R3.png 138×138 | rbxassetid://71385350160873 |
| Dot | final/R4.png 38×38 | rbxassetid://101600187796117 |
| Spread TL "/" | final/R5.png 62×62 | rbxassetid://90526589149233 |
| Spread TR "\" | final/R6.png | rbxassetid://82634968309458 |
| Spread BL "\" | final/R7.png | rbxassetid://126226550603299 |
| Spread BR "/" | final/R8.png | rbxassetid://93523841522781 |
| Dominating icon (crown, new) | final_extra/X1_crown.png 70×63 | rbxassetid://86754218727371 |
| Assist icon (skull + badge, new) | final_extra/X2_assist.png 70×65 | rbxassetid://80339633883974 |
| Ink blot (white, tinted to the team ink) | final_extra/X3_blot.png 88×88 | rbxassetid://124841341279463 |
| Ink blot rim (#0A0712) | final_extra/X4_blotrim.png 88×88 | rbxassetid://86353517125578 |

## Checks (Edit mode, `probe.lua` / `inner.lua`, 2026-10-27)
- 11 screen sizes (iPhone SE 667×375 … 4K 3840×2160, consoles 1280×720, Steam Deck, ultrawide): no section off screen,
  no new overlaps; max section error vs Figma at 1080p **0.00 px**; no squeezed texts.
- Every planned part (18, 22 boxes): worst **0.00 px**; nothing missing; every ImageLabel has its image.
- Visual: `studio_preview.jpg` (Studio's render of the draft) matches the Figma frame's two parts.

## Pipeline (figma-roblox-ui-import)
`params.json` (keep NewCrossHair so it splits; flatten Ring / Dot / both Icon frames so their glows and shadows bake
into the pictures) → `planner_run.js` (sheet `1343:226`, plan stored + hash MATCH 1353 / 585651371) → `sheet.png`
(2x) → `prepare.py` (8 pictures) → uploads → `gen_build.py` (build.lua 21412 / 2402571795) → `make_checks.py`.
Lesson: a Figma vector made from path data lands at the path's own box; setting x / y to 0 afterwards moves it (the
crown's body and the plus first came out offset) — set x / y to the path's minimum instead.
