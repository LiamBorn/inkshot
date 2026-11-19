# Inventory v2 — LIVE in WIP (2026-10-14)

The request: "Go with all the recommendations and make it live", for `../PLAN.md` (D1–D10 all on their
recommendation).

## What is live

`StarterGui.UI.InventoryScreen` is now the Figma Inventory (797:159). It was built by `template_v2.lua` from the
import, and its gui attribute is `Version = "InventoryV2"`. The temp frame from 2026-10-13 is parked as
`StarterGui.UI.Drafts.InventoryScreen_Temp` (`Design = "InventoryTemp"`). The screen count and name are unchanged
(21 in UI), so Keys.UiScreens, ScreenPolicy (Menu, OpenWipe) and the count specs needed no change.

| Decision | Built |
|---|---|
| D1 pop-up | The card grows from the slot to the screen centre over a dim. Contents / VIEW swaps in **Your Odds** (crates) or **What it does** (consumables) on a spring. ✖ there goes back to the card; ✖ on the card, the dim, or the big ✖ closes it. Esc / B steps back the same way. |
| D2 ×5 rule | `InventoryModel.useCounts`: ×1, ×5 and ×10. Under 10 owned, the last button is your max; ×5 shows only while it isn't your max (12→1/5/10, 7→1/5/7, 5→1/5, 3→1/3, 1→1). The row re-centres. The server already took counts 1–10. |
| D3 return | Unchanged: InventoryController's wipe → lobby-plate show → back to the Inventory. |
| D4 tabs | None. One grid: NEW first, then crates by value, then consumables. SetTab / CycleTab are no-ops. |
| D5 currency | None on this screen. |
| D6 consumables | Details / VIEW (description + boost bar with time left) and Use ×1 → ACTIVE! / REROLLED! stamp, then the card closes. |
| D7 phone | On screens under 500 px tall: `Backpack.Phone` UIScale 1.3, `Popup.Phone` 1.8. |
| D8 icons | Crate pictures: `InventoryModel.CrateIcons` (Koi = Figma art; the other three are the preview renders). A crate missing there falls back to its 3D model in a ViewportFrame. |
| D9 party | `Board.SideBar` stays in the template, hidden (`PartyEnabled = false`), not wired. |
| D10 | OWNED chip on owned skins; fine print under the odds list. |

Motion: the temp frame's InkSplat kit (`Motion`) is reused unchanged:
- **Entrance:** heading Panel, then the slots in a Dot wave, then counts Stamp, then NEW Dot.
- **Card:** grows with a 2× kit, a burst plus droplets on presses, the throw (the crate leaps out, the card shakes and
  dries), and the dry on close.
- **Grid:** hover ring + lift + icon bob. A used-up slot dries out, then the ones after it slide over (0.18 s,
  0.28 s). Use buttons turn to the baked grey face (and the error click) while an opening runs or a press is out.

## Code (InventoryController children; checksum = (h*31+byte) % 2^32)

| Module | Bytes | Checksum | What |
|---|---|---|---|
| `InventoryScreen` | 1610 | 959772842 | NEW dispatcher: `designOf(gui)` is "V2" when `Screen.Board.Popup` exists, else "V1"; `bind` requires that binder. The controller still requires `InventoryScreen` — no controller change. |
| `InventoryScreenV2` | 59191 | 1680505465 | NEW binder for the Figma tree, same API as V1 (bind, SetState, PlayEntrance, Step, OpenCard / CloseCard / IsCardOpen / CardItem, Throw, Feedback, PunchCount, SetTab / CycleTab, Reset, GetDefault, Inspect, Destroy). |
| `InventoryScreenV1` | 86370 | 393091925 | The temp frame's binder, renamed from `InventoryScreen`; source unchanged. |
| `InventoryModel` | 29782 | 1242836559 | Was 23346 / 3151197045. Appended the v2 section: Slots, OddsList, CrateIcons, Faces (+ Grey), useCounts, slotCentre / slotCell, gridHeight, wellCount, oddsList, oddsHeight, faceOf. Nothing above it changed. |

Unchanged: InventoryController (48120 / 3476210457), Flow, Motion, the server.
Local copies: `code/` (new), `pull/` + `before/` (as they were before).

## Template (`template_v2.lua`, run once in Studio)

`Screen > Backdrop, Board > Backpack [Phone] { Heading, CloseBtn, Grid (ScrollingFrame) }, SideBar (hidden),
PopupDim, Popup [Phone] > Card > Plate, Clip > CardView / OddsView / DetailsView; Templates { Slot, Well, OddsRow }`.
141 GuiObjects, every anchor 0.5, 0.5. It has the Scaler. ScreenGui settings match the other Figma screens
(IgnoreGuiInset, DeviceSafeInsets, Enabled false, ResetOnSpawn false).

Baked art (`art/`, uploads in `art/uploads.json`):
- 3 crate icons;
- the six rarity thumb faces plus the grey face, each with its Glow / InnerLine / Shine pictures.

## Specs (ServerStorage.Tests.Inventory)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `InventoryScreenV2.spec` | 15267 | 3259878899 | NEW, 14 cases: dispatcher, grid, NEW, dry + slide, the ×1/×5/×max rule on real cards, Odds / Details and back, big ✖, Use ×10 → Open 10 + grey + throw, Use ×7, refusal notice, Busy grey, consumable stamps, send timeout, Reset / Destroy, template untouched + anchors. |
| `InventoryModel.spec` | 15891 | 950062406 | +5 cases: useCounts for 0–30 owned and consumables, slot maths, odds list per crate. |
| `InventoryScreen.spec` | 17841 | 799668297 | Retargeted to `InventoryScreenV1` + `Drafts.InventoryScreen_Temp` (the rollback stays tested). |

Results after the swap:
- Inventory: 157 passed / 0 failed (138 before).
- UIKit: 129 passed / 0 failed / 1 skipped.
- Lobby: 332 passed / 0 failed / 1 skipped.
- Full suite: 5258 passed / 1 failed / 92 skipped. The one failure is the known `Maps/TidewaterPlaza` TestingMap
  validation (geometry z-fighting), which has nothing to do with this change.

## Verified

- **Edit-mode preview** (a bound clone in StarterGui, captured, then removed):
  - the grid: NEW pill, the boost timer, counts, wells;
  - the card for Street Paint ×12 (×1 / ×5 / ×10) and Koi ×7 (×1 / ×5 / ×7);
  - Your Odds: 12 rows with skinned guns, rarity faces, % and the white pill thumb;
  - What it does with the live boost bar;
  - phone scales (1.3 / 1.8), which stay inside the board.
  - Found and fixed there: the grid's scrollbar showed with nothing to scroll; it now shows only past 12 items.
  - Gun ViewportFrames take a frame to draw; an immediate capture shows empty thumbs.
- **Live playtest, Studio in front, ~15 fps** (test profile: Neon Arcade ×6, Cosmic Vault ×1, Street Paint ×1, three
  consumables):
  - The binder bound `Design = V2`. The join bundle card opened over it as usual; closed via LobbyController
    DevBridge Press `MonetizationPackScreen` `Screen.Bundle.CloseBtn`.
  - Slot_NeonArcade showed the card with ×1 / ×5 / ×6.
  - Contents showed 12 rows with 4 OWNED chips; ✖ went back to the card.
  - **Use ×6:** Open NeonArcade 6, then the throw, the wipe away, the lobby-plate show, and the return by itself at
    11.5 s. The Neon Arcade slot was gone (all 6 spent; the server: best Rare, 3 duplicates +4500 coins) and the
    buttons un-greyed.
  - **2× XP Boost Use ×1:** ACTIVE! stamp at 0.2 s, the card closed, ×2 became ×1, and the timer chip showed 29:55.
  - The big ✖ closed the screen.
  - No client errors or warnings; the server logged only the known TestingMap cylinder warning.
  - The Studio test profile (DataStore "InkwaveProfiles_Studio") spent those 6 crates and 1 XP Boost.
- Playtest DevBridge paths for the new tree:
  - InventoryController DevBridge Press `{ Path = "Screen.Board.Backpack.Grid.Slot_<Id>" }`;
  - `Screen.Board.Popup.Card.Clip.CardView.{ContentsBtn, Use1Btn, Use5Btn, Use10Btn, CloseBtn}`;
  - `...Clip.OddsView.CloseBtn`;
  - `Screen.Board.Backpack.CloseBtn`.

## Rollback

Run `rollback.lua` in Studio (1285 bytes / 3807935387). It puts the temp frame back as `StarterGui.UI.InventoryScreen`
and the Figma one back to `Drafts.InventoryScreen_V2`. The dispatcher then binds V1; no code edits are needed.
`swap.lua` (1367 / 1289327420) is the go-live and redoes it.

## Not done / open

- Party system: stand-by (D9).
- Crates bought with Robux: none yet (PLAN §8).
- The Figma heading copy ("…to be redeem") is the user's text; it was left as designed.
