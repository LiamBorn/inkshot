# Crate opening (Lobby Minimal) — BUILT in WIP Drafts, 2026-10-29 (lm-crates)

User (2026-10-29): "After the plan is completely finished please look everything over and implement all of the UI,
make sure everything is scaled for Mobile, Console, and PC." Plan: `../../screens/crates/NOTES.md`, every ★ pick
C1-C16 built. Contract: `../BUILD_CONTRACT.md`. **Nothing changes live until the lead's swap**: the frame, its
hand-off and the feed toast all switch on together when `CrateOpenScreen` is registered and MinimalStyle is Minimal.

## What's built

| Where | What |
|---|---|
| `StarterGui.UI.Drafts.LobbyMinimal.CrateOpenScreen` | The crate frame ScreenGui. `Version = "CrateMinimal"`, `Enabled = false`, IgnoreGuiInset, DeviceSafeInsets, 68 GuiObjects, every anchor 0.5, 0.5. Built by `code/template_crates.lua` on MinimalKit: `Minimal > Scrim + Canvas [Fit] > Shell` (Back, title, coins, gems, divider, Content, Foot) plus Content `Tap`, `Build { Crate [Pose], Line }`, `Cards`, `Line` (RichText), `Row { Again [Row.Left], Done }`, `SkipRow { Skip }`, hidden `Templates { Card }` |
| `CrateController.CrateOpenScreen` (new) | The binder. Build-up (1 s, 3 × K5 on the crate picture), cards lowest rarity first (K1 in, K10 turn, 260 / 160 ms), Legendary beat (+0.3 s, K5), summary (RichText line, K8 coin count, Open ×N, Done). Tap / Space / A = next; Skip / Back / B = all at once; Back on the summary = Done; 0.4 s guard. Its static `Screen.layout(refs, shell, mode, n, againVisible)` / `Screen.placeCard` are used by the builder AND the binder (desktop 1920 × 1080 / phone 1097 × 507 via `Kit.fit`) |
| `CrateController.CrateOpenModel` (new) | Pure: item order, names, refunds, titles, `again`, summary text, timing plan, layout boxes, crate icons (InventoryModel's ids) |
| `CrateController.CrateFeedToast` (new) | C13: the Legendary+ lobby feed line as the kit toast (top centre, rarity star, 4 s), own ScreenGui `CrateFeedMinimal` (DisplayOrder 45) |
| `CrateController` | `OpenerUi = "Auto"` (frame when Minimal + the screen is registered, else the overlay). Adds `:FrameAvailable`, `:OpenFrame(request)`, `:CloseFrame(instant?)`, `:FrameBack()`, `:FrameDeny(text)`, `:IsFrameShown()`, `:StepFrame(dt)`, `:UseFrame` (specs), `:InspectFrame()`. While the frame is up, the opener's own 3D show is not drawn (C2: entry `Suspended`, overlay opening cleared); when it closes the show restarts from now − StartAt. Guests' shows are untouched (C1). Leaving the lobby closes the frame. DevBridge `"Frame" { CrateId, Count, Rarities?, Dupes?, Left?, Coins? }` = a local results frame, nothing spent; `"FrameState"` |
| `InventoryController` | `CrateHandoff = "Auto"` (Frame when the crate frame is available, else today's Wipe path, unchanged). Frame mode: on CrateResult Ok (opened from the shown Inventory, or Open again from the frame) → `CrateController:OpenFrame` with `Left = count before − opened`, `Coins` (held), `Gems`; the opening ends at once (no throw, no wipe, no automatic return). Done → `UiScreens:Show(InventoryScreen, { Wipe = false })` + entrance + `PunchCount(crateId)`; not when the lobby moved on. Open ×N = `:RequestOpen` (refusals return their notice; server refusals → `FrameDeny`). `:CloseCard()` gives Esc / B to the frame while it is up |
| C11 server | `CrateConfig.QueueMax = 12`. `CrateService` passes it to CrateCore. `CrateCore:QueueFull` replaces `IsBusy` in `Open`; `_broadcast` starts a new show at `max(now + lead, the player's running show's end)`. CrateCore without `QueueMax` (nil / 0) = exactly the old lock (the old specs still cover it) |

## Decisions → built

| # | Built |
|---|---|
| C1 | The plate show for everyone is unchanged; the opener gets the frame |
| C2 | The opener's own show is suspended while the frame is up and joins mid-way when it closes |
| C3 | Done returns to the Inventory (reverses 10-14 D3); rollback `CrateHandoff = "Wipe"` |
| C4 | No walking while the frame is up (part of the 10-13 picks); `"Wipe"` keeps WalkDuringShow + HideLobbyHud |
| C5-C8 | 1 s build-up with 3 K5 thumps; lowest rarity first; 300 ms Legendary beat + K5; auto 260 / 160 ms, tap = rest |
| C9 | Back = everything at once, then Done; never cancels |
| C10 | "Open ×N" (what's left) + "N left"; default focus Done |
| C11 | Server queue (above) |
| C12 | "Duplicate + coin + amount" on the card; coins count up at the summary |
| C13 | Feed toast (switches at the swap with the frame) |
| C14 | The kit's rarity colours (lead D10: ItemRarity) |
| C15 | A StarterGui template + binder (registered at the swap) |
| C16 | The frame opens on CrateResult Ok; refusals stay in the Inventory (or show in the frame for Open again) |

## Code (checksum = (h*31+byte) % 2^32; pushed checksum-guarded with gen_push, all "match, compiles")

| Script | Before | After |
|---|---|---|
| `Client.Controllers.CrateController` | 30358 / 964358602 | 45263 / 753494168 |
| `...CrateController.CrateOpenScreen` | new | 32254 / 426073869 (first push 31968 / 840173172) |
| `...CrateController.CrateOpenModel` | new | 12288 / 2843791653 |
| `...CrateController.CrateFeedToast` | new | 4176 / 3283284148 |
| `Client.Controllers.InventoryController` (lm-crates owns the main module; lm-inventory the binders) | 48120 / 3476210457 | 53769 / 3575865724 |
| `...InventoryController.Flow` (lm-inventory's line, written here: one writer per file) | 19126 / 1370166871 | 19439 / 2520541423: `State.Quests = synced.Quests` for the Min binder's Quest Reroll picker |
| `Shared.Config.CrateConfig` | 12487 / 741579088 | 12987 / 464130085 |
| `Server.Services.CrateService` | 15676 / 2368472031 | 15783 / 3122023772 |
| `Server.Services.CrateService.CrateCore` | 28676 / 993069572 | 29865 / 3428518961 |

Local copies: `code/` (after), `pull/` + `before/` (as pulled at 00:57Z). Template builder `code/template_crates.lua`
(7339 / 889653927). Device check tools: `code/dump_layout.lua` (+ `dump_<state>.lua`) and `code/check_layout.py`.

## Specs (new; nothing existing was edited)

| Spec | Bytes / checksum | Cases |
|---|---|---|
| `Tests.Crates.CrateOpenModel.spec` | 7944 / 3827583465 | 7: order, names, again (0-30 property loop), summary texts, plan timings, ×5 / ×1 / ×10 boxes, every count inside desktop + phone |
| `Tests.Crates.CrateOpenScreen.spec` | 12113 / 3668351417 | 11: bind + anchors, build-up → reveals → beat → summary + K8, guard + Done, Next, Skip / Back, Open again (accept, one at a time, restart, none left), refusal + FrameDeny, late CrateShow wait, ×1 / ×10 layout, phone layout, Reset / Destroy / template untouched |
| `Tests.Crates.CrateFrame.spec` | 9346 / 2580711503 | 9: Overlay rollback, takes the opener's show (stop + overlay cleared + Begin), guests untouched, frame before CrateShow (Wait → Begin), match without session id, resume on close, Back / Deny / Step, deploy closes, Open again restarts |
| `Tests.Crates.CrateQueue.spec` | 7215 / 1773210228 | 6: QueueMax 12, queued StartAt, third refused then allowed, others never held / past show no delay, saving still refuses, QueueMax 0 / nil = old lock |
| `Tests.Inventory.CrateHandoff.spec` | 10063 / 2012757538 | 7: Wipe unchanged, Frame hand-off (Left / Coins / no throw / no wipe), Open again + refusal + Ok, Done return + punch, no return when the lobby moved, CloseCard → frame, no frame / not from the Inventory = old path |

Results (Edit, filtered): baseline before the change `Crates` 132/0, `Inventory/InventoryController` 31/0,
`Inventory/RequestOpenCrate` 14/0. After: `Crates` **165/0** (132 + 33 new), `Inventory/InventoryController` 31/0,
`Inventory/RequestOpenCrate` 14/0, `Inventory/CrateHandoff` 7/0; after the last binder push `Crates/CrateOpenScreen`
11/0, `CrateOpenModel` 7/0, `CrateFrame` 9/0. After the Flow push: `Inventory/InventoryController` 31/0,
`Inventory/CrateHandoff` 7/0, `Inventory/InventoryScreenMin` (lm-inventory's) 15/0, `Inventory/RequestOpenCrate` 14/0;
`State.Quests` carried (also through a fake merge), nil without quests.

## Device check (BUILD_CONTRACT "Done means" 4)

Studio was in the background (`screen_capture` timed out), so the Edit preview was checked by layout dumps. The
binder was bound to a non-Archivable clone in StarterGui (`StarterGui.CratePreview`, removed afterwards) and stepped
to each state. For each of the 11 sizes, the `Minimal` root was resized, the fit refreshed, a frame stepped, and every
visible GuiObject's box posted (`captures/<state>_<w>x<h>.json`). `code/check_layout.py` then checked them:

| State | Sizes | Problems |
|---|---|---|
| ×5 summary (Koi, one duplicate, a Legendary) | all 11 (7 desktop, 4 phone mode) | 0 |
| ×1 summary (Street Paint, Hazard Tape) | all 11 | 0 |
| ×10 summary (two rows, two duplicates) | all 11 | 0 |
| build-up | all 11 | 0 |
| gamepad summary (ring on Done, pad hints) | 1920 × 1080 | 0 |

Checks: nothing off the root (scrim / tap catcher / focus rings aside), cards / Again + Done / summary line / title vs
currency not overlapping, touch targets ≥ 44 design px in phone mode, text ≥ 13 design px. Redraws (boxes, fills,
strokes, texts; pictures as outlines): `captures/x5_desktop.png`, `x5_phone.png`, `x10_phone.png`,
`sheet_states.png` (×1, ×10, build-up, gamepad). Found and fixed: the summary line didn't follow a mode change
(phone ×10 drops "Best"); phone ×10 rows were 4 px too tall (caught by the model spec before the push).

## What the swap must do (lead)

1. Move `StarterGui.UI.Drafts.LobbyMinimal.CrateOpenScreen` → `StarterGui.UI.CrateOpenScreen` (keep `Enabled = false`).
2. Register it: `Keys.UiScreens.CrateOpenScreen = "CrateOpenScreen"`; ScreenPolicy
   `CrateOpenScreen = { Layer = "Menu", Order = -2, Transition = "None", OpenSound = false, CloseSound = false }`
   (DisplayOrder 38, unique; the Menu layer is exclusive, so showing it hides the Inventory and showing the Inventory
   hides it; Transition None because the binder animates its own K1 / K2; no OpenWipe). Any free Menu order works.
   UIKit / Lobby screen-count pins +1.
3. No switch to flip: `CrateController.OpenerUi` and `InventoryController.CrateHandoff` are `"Auto"`. They (and the feed
   toast) switch on by themselves once the screen is registered and `MinimalStyle.isMinimal()`.

**Playtest:**
- `CrateController.DevBridge:Invoke("Frame", { CrateId = "KoiCrate", Count = 5, Rarities = { "Common", "Common", "Uncommon", "Rare", "Legendary" }, Dupes = true, Left = 2, Coins = 133711 })` shows the frame locally (nothing spent); `"FrameState"` returns `InspectFrame()`.
- A real Inventory Open ×N spends the Studio test profile's crates.

**Rollback:** `LobbyStyle = "Current"` (MinimalStyle) turns the frame off with every other lobby frame. Alternatively:
- `CrateController.OpenerUi = "Overlay"` + `InventoryController.CrateHandoff = "Wipe"` = today's flow exactly;
- `CrateConfig.QueueMax = 0` = today's lock.

## Not done / open

- **Live playtest** (lead's): the real Inventory → frame → Done round trip, the queued plate show seen by a second player, and gamepad / keyboard keys in Play.
- **Real screen captures:** Studio wasn't drawing; the layout dumps + redraws stand in.
- **Gamepad hint label:** the summary's pad hint reads `A Done`. The focus starts on Done; it's a select if the player moves to Open ×N.
- **Blur:** a frame → Inventory return may dip the lobby blur for ~0.18 s, because the Inventory binder re-opens its own blur from 0.
- **Ownership (agreed with lm-inventory 2026-10-29):** lm-crates writes `InventoryController` (main) + `InventoryController.Flow` (including lm-inventory's `Quests` line); lm-inventory writes `InventoryScreen` (dispatcher), `InventoryScreenMin`, the InventoryModel section and their specs.
