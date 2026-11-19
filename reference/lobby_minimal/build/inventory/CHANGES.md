# Lobby Minimal — Inventory build (lm-inventory, 2026-10-29/30)

The user: "After the plan is completely finished please look everything over and implement all of the UI, make sure
everything is scaled for Mobile, Console, and PC." Built every ★ pick of `../../screens/inventory/NOTES.md` (I1–I13),
under `../BUILD_CONTRACT.md`. **Nothing is live yet:** the template is in Drafts; the lead's swap moves it in.

## What is built

| ★ | Built |
|---|---|
| I1 two panes | The tab's owned items are on the left (3 columns of 360 × 328 cards). The selected item's panel is on the right and always visible. Selecting cross-fades the panel (K3 content, 60 + 90 ms). |
| I2 tabs | **Crates 23 · Consumables 6** (kit shell tabs; RichText total in T3 plus an accent dot while the tab holds NEW). Q / E and LB / RB go through the live controller (`CycleTab`). Each tab remembers its selection. |
| I3 odds | Odds by rarity, best first, are always in the panel (Koi: Legendary 6 %, Epic 11 %, Rare 18 %, Uncommon 30 %, Common 35 %). **See all 12 skins** opens every skin (skinned-gun viewport, its own %, OWNED, fine print) in the same panel; the Open buttons stay under it. |
| I4 buttons | **Open ×1 · ×5 · ×10**, or your max under 10 (unchanged `useCounts`: 12 → 1/5/10, 7 → 1/5/7, 5 → 1/5, 3 → 1/3, 2 → 1/2, 1 → 1). Three equal primary buttons pinned to the panel's bottom; the row re-centres for 1–2 buttons. |
| I5 busy / refused | While `Busy`, every Open is disabled and the line above reads spinner + "Your crates are opening on the plate…". Pressing one anyway shakes it (K9) with "Wait for your crates to finish." While sending, the pressed button shows a spinner and the others are disabled (4 s timeout). Refusals shake the button and show the controller's notice in `--danger` for 3 s (on phones as an error toast). |
| I6 quest reroll | **Choose a quest** → a picker of the week's quests (finished ones greyed, "That quest is already done.") → **Reroll** → `actions.Use("QuestReroll", slot)`. Needs `State.Quests` (see "Not done"). |
| I7 boosts | The status box (ACTIVE · 29:59 + accent bar, or NOT ACTIVE · Lasts 30:00) and the card's meta "Active · 29:59" tick from the binder's clock. The button reads **Use** → **Add 30 min** while it runs → **Maxed (10 h)** (disabled) at the cap. Use shows a toast "2× XP Boost on · +30 min". |
| I8 currency | Shell coin / gem chips, read-only. They tick (K8) when the value changes on screen or on the next open. |
| I9 after the show | lm-crates' `CrateHandoff = "Frame"`: the Inventory is hidden while the crate frame is up. Counts and coins changed while hidden are **held, then tick on the next open** (Koi ×7 → ×2, coins +2,500), with the same crate still selected. |
| I10 empty | Owned items only. An empty tab gets one line plus one action: "No crates yet. They'll be sold in the Shop when it opens." + **See consumables (6) →**, or **Back to lobby**. |
| I11 NEW | Accent NEW chip plus the tab dot. It clears when the player **leaves** an item after it was shown (select another, switch tab, close): `actions.Seen` fires then. |
| I12 pictures | No uploads: crates use `InventoryModel.CrateIcons`, consumables `ConsumableConfig` icons, skins `WeaponModels.icon` viewports. |
| I13 phone | 1097 × 507 layout (Kit.fit). Two panes: 2 columns of 256 × 196 cards (four crates fit 2 × 2); the panel drops the big picture, fine print and hint lines; 56 px taps (buttons, tabs, All skins, Back); phone text ≥ 17 px. In the skin list, OWNED folds into the second line. |
| Party | Not in this template (stand-by; the parked V2 keeps its hidden SideBar). |

Motion: the kit's K1 (open, staggered: top / divider / grid / panel / footer), K2 (the Back button closes, then `actions.Back`),
K3 (tabs, panel swaps, list / picker), K4–K6 (kit fx), K7 toast, K8 counts, K9 deny, the spinner. Everything is driven
by `Step(dt)`. No goo, drips, glows or wipes (UiScreens.showsMinimal: lead).

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| `Client.Controllers.InventoryController.InventoryScreenMin` | 71143 | 1141614002 | NEW — binder + `buildTemplate` + `layout(refs, mode)` + `layoutCard`; hooks `SetMode` / `Refit` |
| `Client.Controllers.InventoryController.InventoryScreen` (dispatcher) | 2681 | 2101398060 | 1610 / 959772842 — `designOf`: "Min" when the gui has `Minimal` and `MinimalStyle.isMinimal()`, then V2 / V1 as before |
| `Client.Controllers.InventoryController.InventoryModel` | 43775 | 86426369 | 29782 / 1242836559 — appended "Min" section (MinLayout, minTab / minTotal / minHasNew / minTabText, minTiers, minSkins, minButtons, minStatus, minMeta, minPanelMeta, minWhere, minQuests, minCells, minButtonRow, minBoostCap, minFine / minListFine); nothing above it changed |
| `ServerStorage.Tests.Inventory.InventoryScreenMin.spec` | 20725 | 4120360997 | NEW — 15 cases |
| `ServerStorage.Tests.Inventory.InventoryScreenV2.spec` | 15748 | 1414113534 | 15267 / 3259878899 — its clones drop `Minimal`, so the Figma V2 stays tested after the swap |
| `ServerStorage.Tests.Inventory.InventoryModel.spec` | 21836 | 516736458 | 15891 / 950062406 — + describe "Min" (6 cases, incl. the 0–30 owned property loop) |

Unchanged by me: InventoryController + Flow (lm-crates owns them; their CrateHandoff is live in Studio, 53769 /
3575865724 when read), Motion, V1, V2, the server. Local copies: `code/`, `pull/` + `before/` (the 10-14 sources),
pushes `push_b1..b4.json/.lua` (all "match, compiles").

## Template

`StarterGui.UI.Drafts.LobbyMinimal.InventoryScreen` (Folder) > **`Minimal`** (Frame), 178 GuiObjects, 274
descendants, every anchor 0.5 / 0.5 (asserted by the builder and the spec). Builder: `build_template.lua` (FreshRequire
→ `InventoryScreenMin.buildTemplate(holder)`; it refuses to overwrite: renames the old one, builds, checks, then
destroys the old one). Tree: `Minimal > Scrim, Canvas [Fit] > Shell { Top { Back, Title, Tabs, Currency }, Divider,
Content { Grid, Empty, Panel { Plate, Body { Main, List, Picker, Foot } } }, Foot }, Toast; Templates { Card, SkinRow }`.

## Checks

- **Specs** (filter "Inventory"): baseline 164 / 0 before any change → **192 passed, 0 failed** after (both binders: V2
  spec green with the Minimal frame present; V1 untouched).
- **Edit preview** (non-Archivable clone of the live InventoryScreen + the draft, the real binder via FreshRequire):
  `screen_capture` unreachable (Studio not drawing), so the lead's `dump_layout.lua` + `render_dump.py` were used
  (renders in `captures/dump_*.jpg`, dumps in `dumps/`). States: crates, every skin, boost running, quest picker, busy,
  empty, gamepad focus (ring on Open ×5, pad hints).
- **Device check, 11 sizes** (crates state): 1920×1080, 2560×1440, 3840×2160, 1366×768, 1280×720, 1024×768, 1180×820
  (desktop) and 932×430, 844×390, 800×360, 667×375 (phone): **0 issues**. List / boost / picker / empty were also checked at
  1920×1080, 844×390 and 667×375: 0 issues, except phone skin rows below the list window, which the ScrollingFrame clips
  (the dump tool doesn't model clipping).
  - Fixed on the way: phone cards kept desktop proportions (children were placed before the card was resized). The
    "where" line overlapped its icon (AutomaticSize doesn't lay out in Edit; now fixed boxes). Phone tabs / All skins /
    list Back were < 32 pt (now 56 px). Small caps text on phones (now ≥ 17 px).
  - Render-tool artifacts, not bugs: RichText tab labels show raw tags in the HTML; the NEW pill shows no text (the HTML
    uses global z; the gui is Sibling).

## What the swap must do (lead)

1. Move `StarterGui.UI.Drafts.LobbyMinimal.InventoryScreen.Minimal` into `StarterGui.UI.InventoryScreen` (beside
   `Screen`). Same ScreenGui name, so Keys / ScreenPolicy / counts are unchanged; your `UiScreens.showsMinimal(gui)` drops
   the wipe.
2. Nothing else from me. Rollback: `MinimalStyle` LobbyStyle = "Current" (the dispatcher binds V2 again; Min's Destroy
   shows `Screen` again), or move `Minimal` back to Drafts.
3. Playtest paths (InventoryController DevBridge `Press { Path }`): `Minimal.Canvas.Shell.Content.Grid.Card_<Id>.Hit`,
   `...Content.Panel.Body.Foot.Use_1..3`, `...Body.Main.AllSkins`, `...Body.List.Back`, `...Body.Picker.Quests.Quest_<i>.Hit`,
   `...Body.Picker.Back`, `Minimal.Canvas.Shell.Top.Back`, `...Content.Empty.Action`. `Inspect()` (DevBridge State →
   Binder) gives `Design = "Min"`, Tab, Order, Counts, New, Panel { Buttons, Rows, Status, Where, View, Skins, Quests }.

## Not done / open

- ~~Quest Reroll picker data~~ **done 2026-10-30:** lm-crates added `Quests = synced.Quests` to `Flow.buildState` (and
  `Quests: any?` to the State type), credited in both records. `InventoryController.Flow` is 19439 / 2520541423 (was
  19126 / 1370166871); checked in Studio that `buildState` carries it. lm-crates' runs: InventoryController 31/0,
  CrateHandoff 7/0, InventoryScreenMin 15/0. Under their "Frame" hand-off: State `Busy = true` from the press to the
  CrateResult (Min disables the Open buttons), no `Throw`; on Done, Shown → `PlayEntrance()` → `PunchCount(id)`.
- K2 plays only on the frame's own Back button; Esc / B / Backspace go through LobbyController → UiScreens (hidden at
  once, no transition).
- Gamepad X (All skins) is a binder `InputBegan` while the gui is enabled; NextSelection links cover cards → panel
  buttons → All skins / list Back / quest rows.
- No live playtest (the lead's); no `screen_capture` (Studio not drawing).
