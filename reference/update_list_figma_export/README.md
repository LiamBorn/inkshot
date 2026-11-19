# UpdateList import (Figma 1701:101 → `StarterGui.UI.Drafts.UpdateListScreen_Import`)

**Request (2026-11-11):** "Build the Update List into Studio, scaled for Mobile, Console, and PC" (plan
`reference/update_list/PLAN.md`, all 23 ★ picks applied in Figma the same day), then "Open up multiple chats/worktrees to speed
up the process" (build contract `reference/update_list/build/CONTRACT.md`).

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot › GROUP `1701:101` "UpdateList" (1920 × 1080 at −10957, 12911, re-read
after the import: unchanged). Built with `--board` (a composed menu: everything on one centred 16:9 Board).

## The built tree (anchors 0.5, 0.5 everywhere; sizes in scale)

| Part | What it is |
|---|---|
| `Screen.Scrim` | added after the build: black, BackgroundTransparency 0.2 (your 80 %), 2 × the screen so it covers notches, under the Board. Figma's `Background` picture was a stand-in for the live lobby (skipped) |
| `Board.Title` | Frame with `Shadow` + `Text` ("WHAT’S NEW", FredokaOne 86.6 px, the 50 % drop shadow), centred on the board |
| `Board.CloseBtn` | ImageButton: `Box` (white, 0.65 transparent) + `Glyph` "X" (black, 0.65) — the ✕ box added with the picks (D7) |
| `Board.Cards.Card1…4` | ImageButtons 350 × 459, 400 px apart: `Art` (the update picture), `Panel` (white torn panel, tinted), `UpdateName`, `Description` (paragraph boxes the binder sizes per screen), `Tag` ("UPDATE 5", turned −90, grows upward) |
| `Board.Pager` | `Count` (`Pill` ticket picture 0.65 + `CountText` "1/3"), `NextBtn` / `PrevBtn` (`Box` + `Glyph`), each part at its own 35 % (not a CanvasGroup, so one box can light up) |

Raw build: Frame 7, ImageButton 7, ImageLabel 9, TextLabel 18; anchors not 0.5: 0; no missing assets.

## Pictures (uploaded 2026-11-11)

| Key | Part | Asset |
|---|---|---|
| R1 | Pager pill (white, tint) | rbxassetid://136009915459530 |
| R2 | Card1 Art (WEAPON INSPECT sample) | rbxassetid://80668492854686 |
| R3 (= R5, R7, R9) | Panel (white torn panel, 704 × 308; 9-slice SliceCenter 40, 60, 664, 264 for the opened card) | rbxassetid://104578988844899 |
| R4 | Card2 Art (PARTIES ARE HERE!) | rbxassetid://79973072185837 |
| R6 | Card3 Art (SNIPER REBUILT) | rbxassetid://136812102879088 |
| R8 | Card4 Art (THIRD PERSON) | rbxassetid://103759012617544 |
| extra | arsenal / skins / raincloud / ffa / specials / grenade / tidepool (the UpdateLog's other sample pictures, 700 × 672) | 76316938167879 / 102114117333381 / 106138414045781 / 98291442862906 / 84329480351948 / 104528174874275 / 83942664520413 |

## Pipeline (skill `figma-roblox-ui-import`)

1. `make_params.py` → `params.json`: Background, the "What's New Popup" wrapper, the hidden Opened Card (state) 2034:38 and the four
   "Mechanic's Shack" wrappers skipped; Title / News Cards promoted (`move`), each card's Panel and tag moved up to the card;
   cards are buttons; Box / Label → Box / Glyph.
2. Planner tree → sheet (`2039:39`, 1637 × 684) + stored plan (39 parts, len 3860, hash 45913080: MATCH).
3. `fix_plan.py` (F1–F8): Panel drawn under the texts; per-part 35 % for the pager and ✕; ‹ box upright with "<"; UpdateName and
   Description as paragraph boxes at the Figma spots; Tag 82 px long, bottom end kept; Title centred.
4. The four card pictures came straight from `../update_list/preview/art/sample/` (their SHA-1 = Figma's imageHash) into `raw/`;
   `prepare.py`: 9 pictures → 6 uploads (the four panels merged).
5. HTTP into Studio is blocked (Assistant allowlist): `build_min.lua` (comments stripped, 20968 bytes, checksum 3435143283) staged
   into `ServerStorage.ImportStage.UpdateListBuild` and run after the length + checksum check.
6. Post-build: the FitLine UITextSizeConstraints removed (10), the Scrim added.

## Checks

- `probe.lua` (inline): no section off screen and no new overlaps at all 11 sizes (iPhone SE … 4K), max section error vs Figma
  **0.00 px** at 1080p. "Squeezed" texts = the paragraph boxes (UpdateName, Description), which the binder sizes per screen.
- `inner.lua` (inline, plan pasted): 39 parts, 41 boxes, worst **0.00 px**, nothing missing, every ImageLabel has an image.
- Figma TEMP page `2039:38` deleted; the local server stopped.

## Not done here

The draft is not live. The live screen `StarterGui.UI.UpdateListScreen`, its controller, the top bar route and the join pop are
the build's (`reference/update_list/build/`).
