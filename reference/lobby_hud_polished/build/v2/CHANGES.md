# LobbyHUD v2 parts — the 11-05 Figma bottom bar + Matching Bar, LIVE in WIP (2026-11-05)

The user: "Look back at the "LobbyHUDNewPolished1" located within figma and replace the current Bottom bar with the
new one I made in figma. Also replace the Match Making with the new one as well" (+ a screenshot of the frame).

"LobbyHUDNewPolished1" is the same Figma group the lobby was built from (`1256:83`, InkShot page; renamed with a 1).
The user edited two of its parts after the 11-02 build:

| Part | Figma | What changed (vs the 11-02 / 11-03 live screen) |
|---|---|---|
| Bottom bar | `1256:393` Group 522 | the dotted halftone strip → `1256:87` "Bar": a trapezoid (top 30.8 px in from each end, r 15) filled with a vertical gradient #171B2D 0 % → 86 % at 0.42 → #10131F 97 %; five even 124 px tab cells (651–1271) instead of the old uneven ones; icons on one rest row (top 956); LOADOUT drawn lit 29.3 px up (was 24.5); every label Fredoka Bold 18.6 #E8F4FF; no sample "2" badges |
| Matching Bar | `1528:1946` | the status panel 237.9 → 262 px wide, its round end now under the cancel button; the cancel button 4 px higher (rim 1093–1243 × 90–240) with three 8.5 % black ink splats on its face (`1696:38/42/45`); the pill 1 px shorter |

Unchanged and reused: the five tab icons (same Figma image hashes), the lit splat art (Holder / Gloss / Shadow / Glow),
the card shape, hourglass, X, ✓; every binder behaviour.

## What is live now (WIP, Edit)

| Instance | What |
|---|---|
| `StarterGui.UI.LobbyScreen` | the 11-03 template with `Screen.Hotbar` rebuilt (gui `BarDesign`, `LightLift = 29.3`; every size / look switch kept: HotbarSize 1.25, LitRest None, DimTabs false, …) |
| `StarterGui.UI.MatchmakingScreen` | the 11-02 template with `Screen.Bar.Pose` re-art (gui `BarArt`) |
| `Drafts.LobbyScreen_PolishedV1` | the 11-03 bar (rollback) |
| `Drafts.MatchmakingScreen_MatchingBarV1` | the 11-02 Matching Bar (rollback) |

### The bar (`Screen.Hotbar`, section box unchanged 583–1339 × 898–1080)

- `Plate`: ImageLabel, a WHITE trapezoid picture (r 15) at 638.5–1284 × 953.96–1050.96 + a native `UIGradient`
  (Rotation 90; Color #171B2D → #171B2D at 0.42 → #10131F; Transparency 1 → 0.14 at 0.42 → 0.03) = Figma's fill.
  Recolour / refade the strip in Studio on that UIGradient.
- `Light` moved to 667–752 × 949–1038 (LOADOUT's spot in the new frame, −14 / +3 px); its parts keep their offsets.
- `Categories` 651–1271 × 953–1050.8; tab cells 124 wide; icons 116.3 × 78.2 at Figma's boxes (LOADOUT raised as drawn);
  IconShadow 3 px under each icon; Title 120 × 21.48 (FredokaOne 18.6, centred on Figma's label centre, y 1039.9);
  Badge (only shows with a real count: Loadout "!", Inventory "9+" in the playtest) at each icon's top-right
  (centre = icon right − 3.6, 967).

### The Matching Bar (`Screen.Bar.Pose`, section box unchanged 661–1243 × 77–244 = MatchingBar.lua SEC_*)

- `Pill` / `PillLime` new picture at 699.26–1140.26 × 103.95–232.95.
- `Panel` 869.83–1131.79 × 112.28–224.62 (wider); `Panel.Plate` new picture (panel + grunge + splats) at
  868.83–1132.83 × 111.28–225.78; Status / Clock / Hourglass on the same spots (0.45 px higher, as Figma).
- `CancelBtn` 1093–1243 × 90–240 (4 px higher); `Base` / `BaseLime` new pictures (with the splats; lime = the face
  #C1F439 → #9FDB22 as before); X, Check, Hi keep their offsets.

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 100808 | 2694829890 | 100461 / 2034047828 (the Shop build's, `before/HudPolished.lua`) | gui `LightLift` (design px the lit icon rises; unset = Motion.Light.Lift 24.5): `lightLift()` in the rest-row detection, the icon / shadow lift and the press ring |
| spec `Lobby/LobbyHudPolished` | 60477 | 2398649770 | 58022 / 532900377 | new case "the 11-05 bar": one rest row, LOADOUT lifts 29.3 (unset 24.5), the strip is a white picture under its UIGradient, even tab widths |

MatchingBar / Banner / MatchmakingController / HudCorner: untouched (54694 / 2272300200, 35711 / 3616477660,
36657 / 3193184217, 94079 / 54016359).

Pushes: Studio's HttpService to this Mac is still blocked ("not in the Assistant HTTP allowlist"), so HudPolished went
by `multi_edit` (5 exact edits, checksum checked before and after) and the spec by an `execute_luau` insertion
(`tools/push_spec.lua`: `multi_edit` can't address a script whose Name has a dot, "LobbyHudPolished.spec"). The
drafts were built by pasting `tools/build_drafts.lua` (8861 / 3493939304) inline.

## Art (Figma TEMP page with a transparent background, deleted by id; Figma lock taken and released)

| File (`art/final/`) | Px | Bytes / checksum | Asset |
|---|---|---|---|
| `hotbar_plate_white.png` (1256:87 white, ×2 then 1024 wide) | 1024 × 154 | 4777 / 1039833474 | 112965983256554 |
| `matching_pill.png` (1528:1947, +1 px) | 882 × 258 | 4455 / 252642477 | 82849283782975 |
| `matching_panel_plate.png` (1528:1957 − texts / hourglass, +1 px) | 528 × 229 | 10149 / 1844127924 | 130036844177292 |
| `matching_cancel_base.png` (1528:1965 − X, cropped to the rim + 1 px) | 304 × 304 | 81137 / 2030872076 | 116641264063609 |
| `matching_cancel_lime.png` (the same, face lime) | 304 × 304 | 78280 / 1767585243 | 123008101281676 |

All five: PreloadAsync Success in Edit; loaded on the playtest client (the lime ones load when first drawn).

## Checks

- Layout (drafts laid out at 1920 × 1080): every part on its Figma box (bar, light, 5 cells, icons, titles, badges;
  pill, panel, plate, texts, cancel button and its parts); 0 GuiObjects off AnchorPoint 0.5, 0.5.
- Edit preview with the real binders (`tools/preview_v2.lua`): `captures/compare_bar.jpg` (Figma / before / after
  at rest / after hovering LOADOUT: the icon at 965.8 and the splat at 709.5, 993.5 = Figma's lit LOADOUT exactly),
  `captures/compare_matching.jpg` (Figma / before / searching / Match found! with the lime face and ✓).
- Specs (Edit): before the swap Lobby 956 / 0 / 1; after the swap Lobby 956 / 0 / 1, UIKit 131 / 0 / 1; with the new
  case LobbyHudPolished 26 / 0, MatchingBar 30 / 0, Matchmaking 44 / 0.
- **Live playtest** (shared `.playtest_lock` taken and released; ~15 fps, viewport 1464 × 640): PlayerGui.LobbyScreen
  carries BarDesign + LightLift 29.3 and MatchmakingScreen BarArt; LobbyController `Lobby.Design =
  LobbyHUDNewPolished`; the bundle card closed; rest (`captures/play_rest.jpg`: the new strip at HotbarSize 1.25, real
  badges "!" / "9+"); mouse over SHOP (`play_hover_shop.jpg`: icon up, yellow splat); injected QueueStatus Searching
  (Duels1v1, −12 s) → the new Matching Bar landed (`play_searching.jpg`: "Matching.", 0:17); DevBridge ✖ → cancelled,
  the screen hid 1.3 s later (server `Queue.Rejected Leave: NotQueued`, expected for an injected search). Logs: nothing
  from HudPolished / HudCorner / MatchingBar / LobbyController; only the known asset notes (203785492, 1640036) and
  bot Movement.Flight info. Nothing bought or spent on the Studio test profile.
- Not seen live: real touch / gamepad input, a real queue's "Match found!" (checked in the Edit preview), 2 players.

## Rollback

`rollback_v2.lua` (DRY by default; `ONLY = "LobbyScreen"` or `"MatchmakingScreen"` rolls back one of the two). It swaps
the parked `Drafts.*V1` screens back in and parks the 11-05 ones as `Drafts.*V2`. No code change needed: without
`LightLift` HudPolished lifts 24.5 px as before. The swap that made it live: `swap_v2.lua` (DRY by default; it copies
any switch the live screen gained meanwhile onto the new one).

## Rebuild from scratch

`../import/template_v3.lua` (the 11-02 template + the size pass switches) then `tools/build_drafts.lua` on top of it,
then `swap_v2.lua`. Figma source: 1256:393 and 1528:1946 as of 2026-11-05 (renders in `figma/`).

## No badges, bottom row lower (2026-11-05, later)

The user (playtest screenshot): "1. Remove the red notification bubbles around the icons on the bottom bar 2. Move the
currency, bottom bar, and spawn button down more". Two new gui switches on `StarterGui.UI.LobbyScreen` (HudPolished):

- `Badges = false`: no badge ever shows on the bar (counts, the "!" alert, and the Gamemodes vote countdown). Counting
  goes on underneath; remove the attribute to bring them back.
- `BottomDrop = 18` (design px, scaled like each section): the bar, SPAWN and the party move down together (SPAWN
  stays on the bar), the coins / gems by the same amount at their own scale. Capped 2 design px above the bottom edge
  (inside TV's safe area); a live change re-lays at once. At 1080p (HotbarSize 1.25): the strip's bottom gap 36 → 14 px,
  the gems' 32 → 17 px (measured on an Edit preview: 8.2 / 10.1 px at a 640 px tall view).

`badges_drop.lua` (DRY) / `tools/badges_drop_apply.lua`; undo: remove `Badges` and `BottomDrop`.

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 102178 | 903435764 | 100808 / 2694829890 | `Badges` in the badge show test; `BottomDrop` after the party's home (bar group by fBar, coins by their F, capped by the strip / coins bottom); listener; `Inspect().Drop` |
| spec `Lobby/LobbyHudPolished` | 62604 | 4202771887 | 60477 / 2398649770 | `sample()` clears Badges / BottomDrop; new case "Badges false and BottomDrop" |

Tests: LobbyHudPolished 27 / 0, Lobby 958 / 0 / 1 (before the switches were set; the working copies clear them).
Not captured: Studio's screen capture timed out (the window wasn't in front); checked by numbers on an Edit preview.
