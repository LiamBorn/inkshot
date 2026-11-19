# INVENTORY (tabs) — built and LIVE in WIP, 2026-11-17

The user: "Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP
1. Make sure to remove the current Lobby frame and replace it with the new one" (screenshot = the INVENTORY frame).

- **Figma:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › page **NewInkShot** › GROUP "Teleporting" `2214:1093` (the INVENTORY
  screen, ★ picks applied the same day). Read only; the art was exported from clones on my own temp page
  "TEMP inventory export (delete me)" (2327:2), deleted by id afterwards.
- **Plan:** `reference/inventory_v3/PLAN.md` (§7 build route; D1–D29 all ★).
- **Live now:** `StarterGui.UI.InventoryScreen` has Look = **"Tabs"**; the dispatcher
  (`InventoryController.InventoryScreen`) binds **`InventoryController.InventoryScreenTabs`** to the new `Tabs` frame.
- **"Remove the current frame":** the 11-12 Pages frame left the live screen whole and is parked as
  `StarterGui.UI.Drafts.InventoryScreen_PagesParked` (attributes `Parked`, `PreviousLook = "Pages"`). The older looks
  (Screen v2, Minimal, Final) stay in the live screen, hidden, as before.
- **Not published.** Publishing the place is yours.

## Rollback

Run `lead/rollback.lua` in the Edit datamodel (execute_luau or the command bar): it moves the parked Pages frame back,
sets Look = "Pages" and hides Tabs. No code change is needed either way (the Tabs code is additive). `lead/swap.lua`
redoes the swap (it refuses while a parked Pages frame exists).

## What was added / changed

| Where | What | Size / checksum (h*31+byte mod 2^32) |
|---|---|---|
| `Drafts.InventoryScreen_Tabs` | runtime template (ScreenGui, Enabled false), built by `template/build_tabs_template.lua` | script 27935 / 4183941719 |
| `UI.InventoryScreen.Tabs` | a copy of the template's `Tabs` frame (swap.lua), attributes Version "InventoryTabs", switches | — |
| `InventoryController.InventoryScreenTabs` | the binder (`code/InventoryScreenTabs.lua`) | 94119 / 3773680538 (r6d, 2026-11-18) |
| `InventoryController.InventoryTabsData` | what each tab lists, defaults, actions | 10898 / 512994158 |
| `InventoryController.InventoryTabsLayout` | PC / Wide / Tablet / Console / Phone geometry | 4613 / 2859443470 |
| `InventoryController.InventoryTabsMotion` | switches + every tween (PLAN §5) | 5742 / 3165294926 |
| `InventoryController` (patched) | UNEQUIP: `RequestUnequip`, pending key, result + timeout | 73440 / 4102518166 |
| `InventoryController.Flow` (patched) | `unequipPlan` (skin → Default, title → "") | 36380 / 790458586 |
| `InventoryController.InventoryScreen` (patched) | dispatcher: Look "Tabs" → "Tabs" | 5126 / 1708480350 |
| `ServerStorage.Tests.Inventory["InventoryTabs.spec"]` | new spec (`specs/InventoryTabs.spec.lua`) | 22280 / 315393053 (r6d) |
| `Tests.Inventory["InventoryFinal.spec"]` | its live-frame source also accepts Look "Tabs" (the Final frame is still live, hidden) | 45313 bytes |
| `Tests.Inventory["InventoryPages.spec"]` | tests the real parked Pages frame (`Drafts.InventoryScreen_PagesParked`) | 44851 bytes |

Patches: `patches/` (before/after files, `edits_*.json`; binder rounds r1 userPicked default, r2 Studio bridge,
r3 centre anchors, r4 playtest fixes, r5 the camera measured around the avatar's root; 2026-11-18: r6 phone + console
fixes, r6b / r6c the touch hits' size, r6d UiFx stands down + the button's hit). Pictures: `reference/inventory_tabs_figma_export/` (README there).

### The Tabs frame (all GuiObjects AnchorPoint 0.5, 0.5)
`Scrim` · `Board` (1920 × 1080, UIScale `Fit`) with board-sized groups (UIScale `Place`): `Stage` (View = your avatar in
a ViewportFrame, Picture, SkinView, Tag, Burst, Odds › Panel, Title, Row1–5 › Rarity, Skins, Chance, Track › Fill),
`Header` (Title, Underline), `Close` (CloseBtn), `TabBar` (Tab1–5 + LB / RB glyphs), `Grid` (Scroller, Track › Thumb),
`Info` (name roll, Description, ContentsBtn), `Action` (ActionBtn: OPEN / USE / EQUIP / UNEQUIP), `Amounts` (Chip1–3,
InspectBtn), `Wallet` (Coins, Gems, plus buttons), `Fx` (Toast, FocusRing) · `Templates.Card` (RestLook, SelLook,
Badge).

## Checks

- Suites after the swap and the fixes: **Inventory/ 401 passed, 0 failed**; Inventory/InventoryTabs 11/0 after r5,
  Lobby/LobbyFlow 20/0, Titles/ 92/0, UIKit/ 144/1 — the one is `UiFx > animates hover, leave, click…`, a real-time drip test that
  failed on a different line each run (366, then 378) and whose sibling passed on the rerun: the known "Studio not
  drawing" tween flake, nothing here touches UiFx.
- First post-swap run found 4 failures, all fixed: InventoryScreenV2's "every anchor 0.5, 0.5" over the live screen
  (the odds bar `Fill` and scroll `Thumb` were left-/top-anchored → now centre-anchored, the binder keeps
  Position = Size / 2); InventoryFinal's Legendary shine (its spec fell back to a stand-in once Look was no longer
  "Final"/"Pages"); the two UiFx timing flakes above.
- **Live playtest (PC, Studio viewport 1464 × 640 = Wide layout), captures in `playtest/`:**
  1. INVENTORY opens from the DevBridge and from the lobby's INVENTORY button: lobby blur 12, the SPAWN wipe, ALL with
     COSMIC VAULT CRATE selected, the crate on the stage, CONTENTS, ×1, OPEN, coins 162,489 / gems 5,170 (01, 08).
  2. EMOTES: six cards, DANCE selected, **your own avatar dancing on the stage** (02).
  3. KOI CRATE › CONTENTS: the odds panel with the five rarity bars growing, ×1 / ×5 (04).
  4. NAME TAG: DEVELOPER worn (check), the title over your avatar, UNEQUIP → the server took it off
     ("[TitleService] title taken off"), the check went and the button became EQUIP (05, 06); EQUIP put DEVELOPER
     back ("title Developer") — your Studio profile is as it was.
  5. X closes: back to the lobby, blur gone, camera Custom (07). No InventoryScreenTabs warnings in the output.
- **Found in the playtest and fixed (r4):**
  - a 1 px line at the grid's right edge: Roblox draws a scroll line even at ScrollBarThickness 0 →
    `ScrollBarImageTransparency = 1` (template + build script + spec);
  - a tall avatar (antlers) was cut at the top of the stage → the stage camera now fits the avatar's largest box seen
    (× 1.15, never closer than the plan's 12.6 studs, eased; re-measured every 0.2 s while accessories load);
  - two cards looked selected after a tab switch: a click while the tab's default card was still growing in let that
    delayed grow land after its shrink → `_select` drops the old card's waiting tweens first (spec added).
- **Second playtest (r4):** the tab-switch click left one card enlarged (KOI CRATE only; 10) and the grid's 1 px line
  was gone. But the camera backed off to its 20-stud limit and showed only the antlers (09): while the avatar loads, a
  part sits far above it for a moment and the "largest box seen" kept it. **r5:** the box is measured around the
  avatar's root and parts farther than 9 studs from it are skipped (spec: a stray part at y 21 is ignored).
- **Third playtest (r5): could not run** — the Mac had been idle ~15 min, Studio stopped drawing (viewport 1 × 1, the
  loading screen never finished). Stopped, lock released at 01:55Z.
- **Fourth playtest (r5), 2026-11-18 13:03–13:06Z (PC, Wide), the camera seen live:** a fresh play session, the same
  condition that misfit in the second playtest. INVENTORY › EMOTES: the stage camera settled at height 3.68 / distance
  16.45 within 1.5 s (nowhere near the 20 limit); closed and reopened: 3.69 / 16.48. Every visible part's box lands
  inside the stage view (top 0.83, bottom 0.91, sides 0.56 of the view's half-size, sampled over 3 s of the dance) and
  no part was skipped as far away. Your whole avatar, antlers and feet included, stands in the stage box (11). No
  InventoryScreenTabs warnings in the output.

## Phone + console playtest and the r6 fixes (2026-11-18)

The user: "test it on phone and console layouts". The MCP can't drive Studio's device emulator, so the playtest forced the
binder's device and screen size (`SetDevice` / `SetViewport`; the Studio bridge now has "Device" / "Viewport" commands
too) and drew the device over Studio's viewport: black outside its screen, red over a notched iPhone's unsafe strips.
Captures 12–18 in `playtest/`.

**Found and fixed** (binder r6–r6d, 6 new spec tests):

| # | Device | Found | Fix |
|---|---|---|---|
| 1 | Phone | The board was sized from the camera's ViewportSize (the whole screen), but the ScreenGui clips to its DeviceSafeInsets area. On an iPhone 13 (844 × 390 screen, 750 × 369 safe area) the X, the grid's left edge, OPEN, the ×1 chip, the gem "+" and the bottom card row sat under the notch / home-bar strips (12). | The board fits the gui's AbsoluteSize (`InventoryScreenTabs.screenSize`, the Gamemodes build's rule) and refits when it changes (15). |
| 2 | Phone | The item info (name, description, CONTENTS) was off the screen: the Info group is also a slide-in motion node, and every frame put it back at its PC spot (12). | `_layout` moves the node's base with the group (15). |
| 3 | Phone / tablet | Touch targets under 44 pt: the wallet "+" 13–15 pt, CONTENTS 18–20 pt tall, the ×N chips 26–29, the X 37–42, the tabs' own hits 40 once the board fits the safe area, OPEN / UNEQUIP 41 on an iPhone SE. | Invisible Hit frames (the tabs' template ones plus new ones), shown on touch layouts and sized to ≥ 44 pt from the layout's scales (r6b: only Place × Fit count; r6c: offsets are whole px, round up). |
| 4 | Console | The focus ring framed the card button's own box, so on the selected card (1.27×, moved up-left) it cut through the name (13, 14). | The ring frames the card's visible look (SelLook / RestLook). |
| 5 | Console | After LB / RB the pad's focus stayed on a destroyed card of the old tab: no ring, and A did nothing until the stick moved. | The focus moves to the new tab's selected card, and comes back whenever the focused card is destroyed. |
| 6 | All | UiScreens binds every button to UiFx, and the Tabs binder (unlike the Pages look) never told it to stand down: the cards wore UiFx's white ring under the FocusRing, hover / press scaled twice, and on real touch devices UiFx puts a tap area on top of a small button that fires only UiFx's own Activated. | Every button and Hit gets UiFx with HoverScale 1, PressScale 1, SelectionRing off, MinTouchSize 0 and its sounds off (the screen plays its own), as the Pages look did (r6d). |

**Checked live (Studio, device forced):**
- Phone, iPhone 13 (safe area 750 × 369, board 0.684): nothing in the unsafe strips; title, X, tabs, grid, avatar, item
  info, wallet row, chips and button all on screen; no tap target under 44 pt; EMOTES dances (16); CONTENTS toggles; the
  grid scrolls and its thumb follows; NAME TAG shows UNEQUIP and the tag over the avatar.
- Phone, iPhone SE (667 × 375, board 0.608): the same (18).
- Console (gamepad, a 16:9 TV drawn at 1138 × 640, board × 0.92): the LB / RB / X / Y / B glyphs; the first focus on the
  selected card; A selects the focused card, Y opens CONTENTS, B closes it, RB switches tabs, X took DEVELOPER off and
  put it back (your Studio profile is as it was), B closes the screen (13, 14). After r6 the ring frames the enlarged card.
- PC with nothing forced: Wide, unchanged.
- Tests: Inventory/InventoryTabs 17/0, Inventory/ 407/0 (with r6d).

**Open, your call:** on a phone the CONTENTS odds panel opens over the stage at the stage's 50 % scale. It overlaps the
item name and the coin pill, and its small lines are 5 pt (17). The plan never placed it on phones.

**Not re-checked live after r6d:** WIP closed at 14:02Z (09:02 local): the network's SSL inspection dropped Team Create,
and Studio wrote `AutoSaves/116196356143708_AutoRecovery_11.rbxl` (it holds r6d: binder 94119 / 3773680538, spec
22280 / 315393053, read with `reference/weapon_inspect/tools/rbxl_scripts.mjs`). Owed once WIP is open again: re-check
both checksums in the cloud place, then on a pad the single ring and the focus after LB / RB, one real mouse click on
PC, and the Lobby/LobbyFlow suite.

## Owed / not done

- **Emote cards** all use the frame's one DANCE silhouette (placeholder art: there is one emote picture in the frame).
- **Emotes and EFFECTS have no button** (D15): emotes are the fixed match-wheel set, effects have no system yet
  (EFFECTS lists GOO BURST as worn). Owning / equipping them is a separate plan.
- Phone and console were played in Studio with the device forced (2026-11-18, above); a real phone, tablet or pad was
  not tried. The odds panel on phones is your call; the live re-check after r6d is owed (above).
- Not published.
