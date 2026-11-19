# FinalInventory build — lead record

2026-11-04. Contract: `../CONTRACT.md`. Sessions: inv-import, inv-binder, inv-ink, inv-layout, inv-specs (titles in the
contract §1).

## Pushed by the lead

| Script | Before | After | Note |
|---|---|---|---|
| `InventoryController.InventoryMotion` | new → 16839 / 701847494 (`before_InventoryMotion_v1.lua`) | 17016 / 3793594840 | PLAN §5 as data (`InventoryMotion.lua`); v2 (inv-specs' InventoryMotionFinal.spec): `Return.OwnedPop` Peak 1.08 → 1.12 (the preview's popK 0.12), `Arrive.OwnedPop` added, the `CloseScreen.AllAfter` comment = Stagger × n + 0.04; spec 24 / 0 |
| `InventoryController.InventoryScreen` (dispatcher) | 2681 / 2101398060 (`before/InventoryScreen.lua`) | 3312 / 1738450961 (`after/InventoryScreen.lua`) | `designOf` → "Final" when the gui has `Look = "Final"` and a `Final` frame; checked: the live template still binds Min |

## Notes

- Studio's HttpService refuses localhost today ("not in the Assistant HTTP allowlist"); `upload_image` from localhost works
  (probe `lead/test/plate_white_probe.png` → rbxassetid://73394659132180, a throw-away 540 × 670 white plate).
- Port 8861 was taken by another python server; this build uses 8871–8876.
- Baseline before the sessions' pushes (2026-11-04 ~21:55Z, after InventoryMotion + the dispatcher): Inventory 193 / 0 / 0,
  Crates 165 / 0 / 0.
- Shop build (lead "Detailed Shop Plan with videos") agreed: "+" → `ShopController:OpenAtPacks()`, SHOP →
  `ShopController:Open()` (lazy pcall at press time, "Soon!" fallback); gems = `view.Gems` (Flow already reads it).
- Sessions' pushes verified by the lead in Studio: `InventoryModel` 53694 / 2867579509 (inv-specs), `InventoryInk`
  43437 / 3008083163 and `InventoryFx` 38817 / 3793533977 (inv-ink, 22:45Z); specs `InventoryModelFinal.spec` 17 / 0,
  `InventoryMotionFinal.spec` 24 / 0.
- The app restarted twice (~21:45Z, ~22:20Z) and stopped every session; each was woken with
  `mcp__ccd_session_mgmt__send_message`. Studio's id changed to b278d768-3c21-4f96-8fee-002646e87c81.
- inv-specs: `InventoryFinal.spec` 33370 / 2392896766 in Studio (skips until the binder + template land);
  `InventoryScreenV2.spec` retargeted 15748 / 1414113534 → 16153 / 2265214278 (its clone clears `Look` and drops `Final`;
  14 / 0 before, dry-checked after). Swap notes from inv-specs: every Final descendant Archivable (UIKit clone
  completeness), every Final GuiObject AnchorPoint 0.5 (V2's template walk).
- inv-import (22:54Z): `Drafts.InventoryScreen_Final` (template.lua 23583 / 2026709146; Frame 38, ImageButton 10, ImageLabel 46,
  ScrollingFrame 1, TextLabel 37; 0 anchors off) and `Drafts.InventoryScreen_FinalImport` (build.lua 36619 / 2325465779;
  0 anchors off) built. Tree in `../import/tree.txt`. Differences from CONTRACT §3: no `Popup.BorderSplat` (the splat
  1637:51 is no longer in the user's Figma frame: followed the frame), `PlusBtn` holds an ImageLabel `Plus` (the Figma
  glyph), extras `Card.Lift` (M2's hover shadow), `Empty.TitleShadow`, Grid attrs `SlotOrigin` / `SlotStep`, `Box` attr
  `Panel`; splat art 130896131250780 (FinalSettings' 384 px Map Voting splat copy). 11-size checks running.
- inv-layout (~23:05Z): `InventoryLayout` 23527 / 2144883957, `InventoryPad` 27966 / 2683230419 (API in `../layout/API.md`;
  numbers sliced from the preview by `../layout/tools/gen_fixture.mjs`, overlays on the 7 rest_* stills in
  `../layout/overlays/`). Deliberate: the touch canvas keeps H 800 / 507 with W = H × the screen's aspect; the phone strip
  fits the cards you have (a < 12 px scroll snaps to none); past 10 stacks the board / tablet grid scrolls by rows (D14);
  the pad's X binds at CAS 3101 only while `RunService:IsRunning()`.
- Studio froze ~23:16Z–23:3xZ (the user answered it / reconnected it); the Mac was locked until then.
- inv-ink DONE: `InventoryInk` v2 43885 / 3941180375 (the flash sized from `Popup.Flash` = the panel; the "+" burst not
  cut by the 0.35 s hold), `InventoryFx` 38817 / 3793533977; `InventoryInk.spec` 22885 / 181947843 (23 / 0),
  `InventoryFx.spec` 17125 / 3027989898 (13 / 0). Live checks owed by the lead's playtest: I1 flash, "Soon!", press splats.
- ~23:50Z: the Mac ran out of memory (swap 9.5–10.4 GB of 10–11 GB); Studio paged out, calls time out. The user asked to
  archive each Inventory session when it's done: inv-ink archived. The Shop build paused; the FinalWeapons lead asked for
  Studio first (~30–40 min, its last steps): every Inventory session told to hold Studio calls until "Studio free".
  inv-binder's push is half staged (InvStage: binder_StandIn, binder_ISF_1, _2, maybe _3; nothing applied).
- ~00:20Z: inv-import and inv-layout archived (the user's "Yes, archive them"); the lead took over their last Studio steps:
  (1) `Drafts.InventoryScreen_Final.Final.Board.Grid.CanvasSize = UDim2.fromScale(1540 / 1920, 820 / 1080)`, (2) clear the
  attributes ProbeResult / LoadCheck / InnerDump on both drafts, (3) the image-load check of the template's 46 ids (18 / 46
  Success before the drop), (4) push `../layout/InventoryLayout.spec.lua` (42592 / 250583395) and `InventoryPad.spec.lua`
  (18653 / 1797341039) and run "Inventory/InventoryLayout >" / "Inventory/InventoryPad >" in task.spawn (the pad spec
  yields once). Running sessions: inv-binder, inv-specs.

## 2026-11-05 (after the Studio save + full restart)

- 03:41Z: Studio back as `5ba61b59-c4fe-4c66-8797-77c63de7e1a1` (CONTRACT §1 updated). The Weapons lead: no Weapons
  playtest now (the user chose "Playtest later"), Studio is ours; the Missions lead told.
- Read in Studio: every pushed IC module intact (dispatcher 3312 / 1738450961, InventoryMotion 17016 / 3793594840, Ink
  43885 / 3941180375, Fx 38817 / 3793533977, Layout 23527 / 2144883957, Pad 27966 / 2683230419, Model 53694 / 2867579509);
  InvStage holds binder_StandIn ✓ + binder_ISF_1 ✓ and OLD binder_ISF_2 / _3 (told inv-binder to delete and re-stage).
- 03:5xZ (lead takeover from inv-import, one recording): `Drafts.InventoryScreen_Final.Final.Board.Grid.CanvasSize` =
  `UDim2.fromScale(1540 / 1920, 820 / 1080)` (= the Grid's own Size, so it doesn't scroll until the layout asks);
  ProbeResult / LoadCheck / InnerDump cleared on both drafts (only DesignWidth / DesignHeight / Figma / Version / Note left).
- inv-binder woken to push the binder + run check_flows / check_activate; inv-specs woken to push + run the two layout specs
  now and InventoryFinal.spec v2 once the binder lands.
- ~03:58Z image-load check (lead takeover from inv-import): the 46 unique image ids of both drafts, each preloaded as an
  unparented ImageLabel (`ContentProvider:PreloadAsync({label})`) + a control id from a live screen: **47 / 47 Success**
  in 0.5 s. (Preloading the bare id strings reports Failure for every id, the control too: a check artefact, not the art.)
- 03:50Z inv-specs (lead-verified in Studio 03:5xZ): `Tests.Inventory.InventoryLayout.spec` 42592 / 250583395 and
  `Tests.Inventory.InventoryPad.spec` 18653 / 1797341039 pushed (staged spec_IL_1/2 + spec_IP_1, removed); first runs:
  "Inventory/InventoryLayout >" 34 / 0, "Inventory/InventoryPad >" 21 / 0, no module changes. inv-specs told to push
  InventoryFinal.spec v2 now and run it once the binder lands.
- 03:52Z inv-binder: `IC.InventoryScreenFinal` 128449 / 2709789608 and `IC.InventoryFinalStandIn` 14132 / 1969384313
  created (6 staged chunks + StandIn, joined, checksummed, compiled, UpdateSourceAsync, re-checksummed; stages removed).
  Lead-verified in Studio ~03:57Z. inv-binder runs check_flows / check_activate; inv-specs runs InventoryFinal.spec v2.
- ~04:05Z lead Edit preview (`lead/preview_edit.lua`: the real template cloned into a non-Archivable
  StarterGui.InvLeadPreview, bound through FreshRequire, fixed clock; removed after): rest (7 cards x12 x7 x3 x1 x2 x5 x1,
  corner splats, coins 143,879, gems 0, BACK) and the Koi pop-up (dark Box, red X splat, Koi Crate x7, CONTENTS,
  x1 / x5 / x7, the Selected halftone on the Koi card, the I1 flash at the ink's pace) match the Figma frame. CONTENTS:
  rows LEGENDARY 6 % / EPIC 11 % / RARE 18 % / UNCOMMON 30 % / COMMON 35 % (Inspect; the viewport capture was covered by
  the Missions build's own preview in the shared viewport).
  - Koi Crate picture = `InventoryModel.CrateIcons.KoiCrate` 84947905280829 = the game's koi-pattern case (the Inventory
    v2 export's R2, also the crate frame's / CrateOpenModel's), per PLAN §4 ("each crate's own icon"); the Figma frame's
    sample picture is a peach crate (preview/art/crate_koi.png). Told the user; a one-id change if they want the Figma one.
  - BUG found → inv-binder: with a mouse the pop-up opened with x1 in SelectedBuy (InventoryPad tracks focus while
    disabled and OnFocus sets b.Focus / rec.Focus; _btnLook / _cardLook count Focus whatever the device).
- 04:01Z inv-specs (lead-verified): `Tests.Inventory.InventoryFinal.spec` v5 35409 / 1851882850 — real template 22 / 0
  (19.1 s), stand-in 21 / 0 / 1 skipped; PC / Console / Tablet + Wide 2520×1080 + Phone 844×390 via SetViewport; spec-side
  fixes only (source switch attr InventoryFinalSource, ink-fade wait, title-safe ×0.92 on Board.Size, rig pins
  1920×1080 + Mouse). Asked to add the pad-focus regression (mouse: nothing Selected on open; pad: x1) after inv-binder's fix.
  Owed after the swap: re-run InventoryScreenV2 (retargeted) and InventoryFinal against the live Final.
- 04:08Z: the binder in Studio is already 128923 / 2768214886 (inv-binder re-pushing; report pending).
- 04:1xZ inv-binder final: `IC.InventoryScreenFinal` 128923 / 2768214886 (lead-verified): pad focus counts only on Gamepad
  (+ every look re-run on an input change); the `_popOwned` field / method clash fixed (it had broken M10 and the USE
  chain, hidden by Step's pcall); InputController required only while running. check_flows + check_activate pass on the
  real template and the stand-in (binder/CHANGES.md). inv-specs asked to add M10 / USE-chain / pad-focus assertions.
- **04:1xZ SWAP** (lead, `lead/swap.lua` inline, one recording "FinalInventory swap"): `StarterGui.UI.InventoryScreen`
  now holds Scaler, Screen (v2), Minimal (Lobby Minimal = the rollback look), **Final** (131 GuiObjects, Visible false until
  bound) with `Look = "Final"`, `FinalFigma = "1606:1144 FInalInventory"`; the dispatcher's `designOf(live)` = "Final".
  Rollback: `lead/rollback.lua` (Look = nil → the Lobby Minimal Inventory binds again; no code change).
- Filtered runs after the swap (lead, task.spawn, FreshRequire): **Inventory 347 / 0 / 0** (9.6 s), **Crates 165 / 0 / 0**
  (11.2 s); UIKit 128 / 3 / 1 — the 3 are UiFx "Button (detached, reduced motion)" ×2 + UiFxOoze (a known load flake),
  none touches the Inventory: re-run alone pending; Lobby pending.
- 04:06–04:12Z: UIKit 128 / 3 / 1 and Lobby 946 / 3 / 1; alone: UIKit/UiFx > 24 / 2, UIKit/UiFxOoze 9 / 1, Lobby/LobbyDrips
  1 / 1, Lobby/LobbySpawnShine 2 / 2. **Cause: the Mac's screen is locked** (`ioreg` CGSSessionScreenIsLocked = true,
  ~04:10Z): Studio doesn't draw, so TweenService is frozen in Edit (a 0.3 s Linear tween still "Playing" at 0.000 after
  0.62 s); every failing spec waits on a real tween (UiFx.spec:312 `task.wait(0.35) -- the fade out`). LobbyDrips /
  LobbySpawnShine also failed before any Inventory change (the 2026-11-04 22:02Z Lobby run, previous Studio log). The
  Inventory specs run on the binder's own clock: unaffected. Re-run UIKit / Lobby + the full suite + the live playtest once
  the Mac is unlocked (the user asked).
- ~04:15Z inv-binder archived (done; the user's "Yes, archive them"). Remaining Inventory session: inv-specs (M10 / USE / pad-focus assertions).
- 04:12Z inv-specs (lead-verified): `InventoryFinal.spec` v8 39384 / 3101546628 vs binder 128923 / 2768214886 — real
  template 23 / 0, stand-in 22 / 0 / 1 skipped. Added: selection follows the device (mouse: nothing Selected on open, hover
  x5 → only x5, close → no card lifted; pad: x1; pad → mouse while open → nothing), M10 timings (first frame x7 / 143,879;
  +0.3 s x2 "x1 x2"; +1.3 s 146,379), the USE x5 chain with profile updates (4th / 5th ≥ 1.05 s apart). A used-up boost
  that is still running keeps its card at x0 and the pop-up open (PLAN D2: "consumables with a count or a running boost");
  the run-out case (D12, M11) is checked on the last Quest Reroll. inv-specs' earlier "passes on 128449" isn't established
  (its 03:57–04:01Z runs overlapped inv-binder's patches): corrected in specs/CHANGES.md §7.
- ~04:20Z inv-specs archived (done; specs/CHANGES.md §9 = hand-off). No Inventory build sessions remain.
- 04:29Z full suite by the Missions lead (its .playtest_lock, Edit, screen locked) with BOTH swaps live (Inventory Look
  "Final" + Missions): **7609 passed / 8 failed / 94 skipped** (381 s; lead-checked in Studio's log). No Inventory/*,
  Crates/*, Missions or Shop failure. The 8: InputCamera/KeyBindsRuntime "HudKeycaps…" + Maps/TidewaterPlaza "TestingMap
  validates" (both known before these builds) + the 6 draw-timed ones (UiFx ×2, UiFxOoze, LobbyDrips, LobbySpawnShine ×2)
  from the locked screen. So the Inventory skips a second full suite: after the unlock, re-run those draw-timed filters +
  the Inventory filter (spec v8), then the live playtest; the Missions lead's live playtest goes after (message it).
- ~04:35Z memory: after the full suite Studio is at 10.7 GB (Lua heap 3.3 GB) on the 8 GB Mac, swap 9.9 / 11.3 GB (the
  Missions lead's numbers). A Play session on top could crash Studio: the live playtest waits for a full Studio restart
  (⌘Q, Save if asked, reopen WIP) + the screen unlocked. After it: re-check `UI.InventoryScreen` Look = "Final" + Final,
  binder 128923 / 2768214886, spec v8 39384 / 3101546628, then take .playtest_lock (Inventory first, Missions after).

## 2026-11-05 ~11:15Z — screen unlocked, same Studio (not restarted)
- The user answered "Done, it's back". Studio is still PID 10911 from 03:39Z: no quit or reopen in the log, and
  `onMonitorOn` 11:14Z. It holds 10 GB, all compressed; swap is 8.7 / 9.2 GB; the studio id is unchanged
  (5ba61b59-…). The place is in **Team Create** (the log has "team create connect" and "Joining game … place
  116196356143708"), so a crash would cost a reopen, not edits.
- Re-check in Edit (11:16Z):
  - all 12 Inventory modules and specs match their checksums (binder 128923 / 2768214886, spec v8 39384 / 3101546628);
  - `UI.InventoryScreen` has Look = "Final" with Final (131 GuiObjects); PassScreen Version = "Missions"; InvStage is empty;
  - a 0.15 s tween completes, so Studio draws again; Heartbeat runs at 62 /s; the Lua heap is 3.4 GB.
- `.playtest_lock` taken 11:16Z (owner file); the Missions lead was told.
- Re-runs (Edit, task.spawn), done 11:19Z:

  | Filter | Passed / failed | Time |
  |---|---|---|
  | UIKit/UiFxOoze | 10 / 0 | |
  | Lobby/LobbyDrips | 2 / 0 | |
  | Lobby/LobbySpawnShine | 4 / 0 | |
  | **Inventory** | **348 / 0** | 74.5 s |
  | UIKit/UiFx > | 25 / 1 | |

  - The UiFx failure is "Button (detached, reduced motion) > hides a button's drips … fades the authored shape in / out"
    at UiFx.spec:313: `drip.Visible` is still true after `task.wait(0.35)`. It's a real-tween timing check on a swapped
    Studio and doesn't touch the Inventory; it goes to the Missions lead and is re-run after the restart.
  - A Shop/ShopInk filter run (37 / 0) from the Shop lead landed in the same window.
- The Missions lead asked to hold the playtest until the user has done the ⌘Q + reopen (it asked the user again, and
  its watcher sends the new id). Holding with the lock kept; a watcher waits for a new RobloxStudio PID that has
  joined the place.

## 2026-11-05 11:26–11:50Z — Studio restarted, live playtest, two fixes
- **Restart.** The user quit Studio and reopened WIP: PID 22974, studio id `5bfbe2fc-ef4a-48c4-88ec-3846648332f5`
  (CONTRACT §1 updated). Swap is now 4 / 7 GB.
- **Re-check in Edit.** All 12 modules and specs match their checksums; `UI.InventoryScreen` has Look = "Final"; tweens
  run; the Lua heap is 17 MB.
- **Draw-timed filter.** UIKit/UiFx > is 26 / 0 (the 11:19Z failure was the swapped Studio).
- **Live playtest** (Play from Edit, `.playtest_lock` held). Helpers: `lead/playtest_client.lua` (`_G.PT`). The Studio
  test profile was given Koi Crate ×7, Street Paint ×1 and Neon Arcade ×3 with the admin `crate` command. The
  timeline:
  - **Bind.** Binder Design = "Final"; history `bound:InventoryScreen`; the cards follow the profile at once.
  - **Open (E1 + M1).** The SPAWN wipe (InkSplatterScreen) covers at 0 s and the Inventory shows under it at 1.23 s.
    The cards drop in 1.67 → 2.26 s, 40 ms apart, and the wipe is gone at 2.49 s.
  - **Hover (M2).** With a real mouse the Koi card goes to 1.04 with its halftone (D27); only the hovered card is lit.
  - **Click (M5, I1).** The pop-up opens with "Koi Crate", x7, CONTENTS and x1 / x5 / x7 (D8). The orange landing ink
    shows, there is no dim (D28), and with a mouse nothing is pre-selected.
  - **Hover x5 (M6).** x5 turns −2° with its halftone and shows no ink; x1 and x7 stay at rest.
  - **CONTENTS (M7).** The odds read LEGENDARY 6 / EPIC 11 / RARE 18 / UNCOMMON 30 / COMMON 35 %, with skin and owned
    counts and bars in tier colours. Its blue click splat lands at the LEFT end (D26); a second click goes back.
  - **Open x1 (M9).** The spinner shows on x1 and the CrateOpenScreen is up at 0.26 s; Done shows at 1.86 s. The result
    was Lotus (Rare, a duplicate, +2,500).
  - **Done (M10).** The Inventory is back at 0.11 s with no wipe, with the pop-up still on Koi. x7 → x6 at 0.46 s, the
    amounts become x1 x5 x6, and the coins count 144,350 → 146,850 from 0.58 to 1.09 s.
  - **Closing the pop-up.**
    - The X (M8) shrinks it to 0.4 and fades it out in 0.19 s.
    - A click outside (D32) closes it: Neon Arcade showed x1 / x3 and closed.
    - Backspace closes the pop-up first (D23) and then the screen.
  - **BACK (M13).** The cards fold bottom-first for 0.13 s, then the screen fades out, gone at 0.30 s.
  - **XP Boost.** The Desc reads "Doubles XP / 30 min each use", with amounts x1 / x4. Use x1 takes it 4 → 3 (x1 / x3)
    and shows the notice "2× XP Boost on: +30 min".
  - **Run-out (M11).** The last Street Paint opened (Traffic Cone, Common, a duplicate, +750). On Done, x1 → x0 at
    0.33 s and the pop-up closed at 0.83 s. The card left at 1.08 s and the rest slid over 30 ms apart, with Quest
    Reroll moving up into the row; the corners moved to the new grid corners.
  - **Gamepad.** The tool's ButtonX / DPad / ButtonB arrive as Keyboard input, and VirtualInputManager's gamepad calls
    need RobloxScript. So a temporary LocalScript in PlayerGui called the live `InventoryController:GetBinder():
    SetDevice("Gamepad")` (destroyed afterwards). What it showed:
    - the console layout (title-safe, board ×0.92) and the pad ring on the focus;
    - the graph links (XP Boost: L Neon / R Coin / U + / D BACK);
    - the ring following Roblox's selection, and Enter on the ring's card opening its pop-up;
    - ButtonX toggling CONTENTS both ways;
    - Backspace (the same InputRouting Back as B) closing the pop-up and putting the ring back on its card.
  - **Touch** (`SetDevice("Touch")` at this 1464×640 window = the Tablet layout). One row of cards, the bigger coin, gem
    and BACK bars, no hover; the pop-up is bigger with large tap targets. The phone strip (≤ 844×390) is covered by
    InventoryLayout.spec.
  - **Logs** (Client and Server): no Inventory, Crate or Consumable errors. The server shows `[CrateService] … opened 1
    KoiCrate … +2500`, `[ConsumableService] … used XpBoost` and `[CrateService] … opened 1 StreetPaint … +750`. Known
    noise only: TurfGrid "unsupported PaintSurface shape", the asset type of rbxassetid://203785492, the Assistant
    camera resets.
  - **Not a loop.** A periodic "4 values moving" for ~0.3 s about once a second while the pop-up is open changes no
    GuiObject property (2.4 s sampled), so no idle motion is on screen.
- **Found and FIXED (11:47Z, `.push_lock`):**
  1. **B / Backspace skipped M13** (PLAN §5 M13 says "BACK, B, Backspace"). LobbyController's Back action asked
     `InventoryCall("CloseCard")` and then went Back at once. Now:
     - `Binder.HandleBack()` (the pop-up first, else `_back()` = M13, then Back; true while folding);
     - `InventoryController:HandleBack()` (only a binder that has it, not on a Studio mount);
     - a 5-line hook in LobbyController's Back branch after the CloseCard block (the Shop / Missions pattern).
       `LobbyController:Back()` dispatches directly, so the fold's own Back can't re-enter the hook.
  2. **The pad's x1 focus fell to CONTENTS** (D17) after a pop-up that hid x1 (the Street Paint run-out). Step writes
     the row's Visible a frame late and Roblox won't select a hidden button, so the card turning unselectable sent
     the selection to the nearest button, CONTENTS. Reproduced live by hiding x1 before Enter.
     - Attempt 1: write the row's Visible in `_popOpen` before `_padPopup(true)`. It **failed live**: the first pad
       focus comes earlier, from `_popAmounts` → `_padPopup(false)`, while x1 is still hidden. The pad then thinks it is
       on x1, so the later focus never asks Roblox again.
     - Round 2 (final): the Visible write sits in `_popAmounts` right before its `_padPopup(false)`, and `_popOpen` is
       back to its original lines.
     - Spec v10 spies on the pad's `Focus` and records any pop-up button that is hidden when focused. Against the
       attempt-1 binder it FAILED with `"Open1"`, so the spec now catches the live bug; with the final binder it passes.

  | Module | before | after |
  |---|---|---|
  | `IC.InventoryScreenFinal` | 128923 / 2768214886 | **130052 / 3437631941** (attempt 1 was 129997 / 3077508121) |
  | `Controllers.InventoryController` | 53769 / 3575865724 | **54318 / 1241190754** |
  | `Controllers.LobbyController` (shared) | 129590 / 3203544509 | **129958 / 3855641186** |
  | `Tests.Inventory.InventoryFinal.spec` (v10) | 39384 / 3101546628 | **42203 / 3025792745** (v9 was 41516 / 600367699) |

  - Local copies: `binder/InventoryScreenFinal.lua` (after), `lead/fix_1105/before/InventoryScreenFinal.lua` (before,
    rebuilt and checksum-verified), `lead/fix_1105/InventoryScreenFinal_attempt1.lua`, `lead/fix_1105/InventoryScreenFinal_after.lua`
    (= `binder/`), `specs/InventoryFinal.spec.lua` (v10, also `lead/fix_1105/`).
  - Revert of the controller hunks: delete `InventoryController:HandleBack` and the 5 lines after LobbyController's
    `InventoryCall("CloseCard")` block. That restores the before checksums exactly.
  - Spec v9 / v10 add two cases: "HandleBack (B / Backspace)" and "a pop-up's row is Visible on the frame it opens" (v10:
    plus the Focus spy).
  - The Missions and Shop leads were told about the LobbyController change.
- **Tests after the fixes (Edit).** First pass: Inventory 350 / 0, Lobby 951 / 0 / 1 (after the LobbyController change),
  UIKit/Contracts 10 / 0, Crates 165 / 0. After round 2: Inventory 350 / 0.
- **Live re-test** (11:52–11:55Z):
  - Backspace with no pop-up now plays M13: the cards fold bottom-first from 0.23 s, the screen fades at 0.37 s, and the
    lobby is up at 0.53 s, the same as BACK.
  - Gamepad emulation with x1 hidden first (as a run-out leaves it): Enter on the ring's Koi card selects **Open1**
    (x1 in its turned + halftone look, the ring on it). Capture: `captures/12_pad_x1_after_fix.jpg`.
  - Backspace closes the pop-up (the ring goes back to the Koi card); a second Backspace plays M13.
  - Logs are clean. The one new warning, rbxassetid://81504106 "Request asset was not found" (client and server), is
    used nowhere in the place (all 32,901 instances searched): an outside asset, likely an avatar item.
- **Released** `.playtest_lock` at 11:55Z and told the Missions lead (it goes next) and the Shop lead (the Inventory no
  longer needs Studio).
- **Not checked live, and why:**
  - real gamepad hardware: the tool's ButtonX / DPad / B are keyboard-type, so B was checked through Backspace, which
    takes the same InputRouting Back;
  - a real phone: the phone strip layout (≤ 844×390) is checked by InventoryLayout.spec;
  - a running boost reaching x0: covered by spec v8.
- **Studio test profile, now:** Koi Crate ×6, Neon Arcade ×3, XP Boost ×3 (one running, until 1793880425), Coin Boost ×3,
  Quest Reroll ×2, 147,600 coins.
  - The admin bar gave Koi ×7, Street Paint ×1 and Neon Arcade ×3.
  - The playtest spent one Koi (Lotus, a duplicate, +2,500), the Street Paint (Traffic Cone, a duplicate, +750) and
    one XP Boost.
- **Captures:** `captures/01…12` and `captures/live_playtest_sheet.jpg`.

## 2026-11-05 ~12:28Z — the pop-up's count sits under its picture (the user: "Yes, move it")
- **Why.** The pop-up's "xN" overlapped tall pictures (the XP potion in the playtest; the same in the plan's own still
  `page/stills/pop_use.jpg`). Measured from the uploaded PNGs (alpha > 40, Fit in the 147.84 × 144.96 Art box):
  every game picture reaches into the count's spot.
  - Koi R2 ends at 0.789 of the box.
  - The cube crates end at 0.966–0.975.
  - The 512 px consumable icons end at 0.852–0.889.
  - The count's glyphs start near 0.73 (the Figma sample crate was flatter).
- **Change** (binder only; the template is untouched):
  - The count drops `OWNED_DROP = 13` Popup px into the gap above the row: its box is now 251.8–292.2 and the row
    starts at 297.5.
  - Each picture is drawn at `fit = min(1, ART_LINE / bottom)` of its rest size, `ART_LINE = 0.786` (a visible
    bottom at 255 px, 3 px above the glyphs), with its top edge kept. `ART_BOTTOM` is a per-asset table; an unknown
    picture counts as full height.
  - The resulting sizes:

    | Picture | Fit |
    |---|---|
    | Koi | 0.996 (unchanged) |
    | Neon Arcade | 0.813 |
    | Street Paint | 0.814 |
    | Cosmic Vault | 0.806 |
    | XP Boost | 0.885 |
    | Coin Boost | 0.924 |
    | Quest Reroll | 0.901 |

  - `InventoryScreenFinal.ArtBottom` / `.ArtLine` / `.OwnedDrop` are exposed for the spec.
- **Code.**

  | Module | before | after |
  |---|---|---|
  | `IC.InventoryScreenFinal` | 130052 / 3437631941 | **131867 / 2198199200** |
  | `Tests.Inventory.InventoryFinal.spec` (v11) | 42203 / 3025792745 | **43473 / 2809450260** |

  - Local copies: `binder/InventoryScreenFinal.lua`, `specs/InventoryFinal.spec.lua`; versions are in `lead/fix_1105/`
    (`_130052_fixes`, `_131867_count`, `spec_v10`, `spec_v11`).
  - The push used the verified hunk lists (`.push_lock`, 12:28Z).
- **Spec v11** adds "the xN sits under its picture": for every item, the picture's visible bottom ≤ the count's glyph
  top, and the Koi's size is > 0.99 of its rest. Inventory filter: **351 / 0**.
- Preview script for an on-screen look: `lead/preview_popup.lua` (ITEM = one id, then "cleanup").
- **On-screen check (Edit preview, ~12:40Z, the Missions lead's window).** The live template and binder 131867, after
  preloading 160 pictures (the fresh Studio had none cached):
  - XP Boost: the potion is above and "x4" fully under it;
  - Neon Arcade: the cube is a little smaller and "x3" is under it;
  - Koi: the crate is unchanged and "x7" is just under it;
  - Quest Reroll: the dice is above "x2".

  The preview is removed and the Missions lead was told. Captures: `captures/13_count_before_after.jpg` and
  `captures/14…17_count_*_after.jpg`.


## Legendary shine (2026-11-08)

Cards in the Legendary colour (Koi Crate) carry a looping band like the lobby PLAY button (`Templates.Card.LegendaryShine`, `UI.CardShine`). Record: `reference/game_loadout/build/CHANGES.md`.
