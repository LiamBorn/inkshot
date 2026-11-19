# inv-binder — InventoryScreenFinal + InventoryFinalStandIn (FinalInventory build, 2026-11-04/05)

Session inv-binder of the FinalInventory build (`../CONTRACT.md` §2, §4.1). The user's request (2026-11-04): "Look at
the entire plan and implement it into Studio ... Make sure all the features that are from the plan are working with
Studio", then "Open up multiple chats/worktrees to speed up the process". Plan: `../../PLAN.md` (all 33 ★ picks); the
motion spec: `../../preview/finalinventory.js` + `demos.js`; numbers: `IC.InventoryMotion` (`../lead/InventoryMotion.lua`).

`IC` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController`.

## Pushed (WIP, Edit; the live `UI.InventoryScreen` is NOT swapped: its Look is still nil)

| Script | Before | After | Local copy |
|---|---|---|---|
| `IC.InventoryScreenFinal` | new | 128923 / 2768214886 | `InventoryScreenFinal.lua` |
| `IC.InventoryFinalStandIn` | new | 14132 / 1969384313 | `InventoryFinalStandIn.lua` |

Checksums are `(h * 31 + byte) mod 2^32` over the source bytes. First push with CONTRACT §1's staged recipe (Studio's
HttpService refuses localhost): the binder in 6 staged chunks (each checksummed), joined, checked, compiled, then
`ScriptEditorService:UpdateSourceAsync` into new modules (`apply_push.lua`); the patches after it with `multi_edit` on
the module, each re-checksummed against the local copy and compiled.

## What the binder does (CONTRACT §4.1)

- Same API as `InventoryScreenMin`: `bind(gui, { Back, Open, Use, Seen })`, `SetState`, `PlayEntrance`, `Step`, `Reset`,
  `Destroy`, `GetDefault`, `Inspect`, `OpenCard`, `CloseCard`, `IsCardOpen`, `CardItem`, `SetTab` / `CycleTab` (no-ops),
  `Throw` (0), `Feedback`, `PunchCount`, `Refit`, `SetDevice`; test hooks `_press(name)` / `_hover(name, on)`; plus a
  test hook `SetViewport(size?)`: a gui parked in ServerStorage still measures the Studio window in Edit (inv-specs,
  2026-11-05: 1249 × 640 on that Studio, mode "Wide" for a mouse), so checks / specs pin the canvas with it (1920 × 1080,
  phone, tablet, wide). (The binder's own comment on it still says a parked gui has no size: fixed at the next push.)
- Motion M1–M15 on its own clock (`Step(dt)`, `InventoryMotion.T`), ink through `InventoryInk` (I1–I10), effects through
  `InventoryFx` (E5–E7, E11, "Soon!"), geometry through `InventoryLayout`, the pad through `InventoryPad`, the model's
  Final section (colours, subtitles, descriptions, amounts, odds); each optional with a plain fallback.
- The return (D11): `PlayEntrance()` + `PunchCount(id)` in one frame → M10 on the next `Step` (the pop-up at rest on that
  item; +0.25 s the counts roll, the buttons re-lay, a refund counts up; a stack that ran out closes the pop-up at
  +0.75 s and leaves at +0.98 s, the rest slide, the corner splats follow). Counts / coins shown are kept across `Reset`.
- A USE xN = N `Use` calls, each after the last `Feedback("Used")`: the first three at once, then 1.05 s apart (the
  server's burst of 3 at 1 / s); the buttons re-lay as the count drops; the last one names the boost and its minutes.
- Transparency vs UiScreens' Transitions: a part's transparency is written only when the binder's own value changes
  (plus once after a screen fade ends); `Reset` waits for the fade-out to end (the gui turning `Enabled = false`) before
  it puts anything back, so the crate frame's Done fades back in exactly what was on screen.
- Hover vs pad focus (M2, M6, M15; the lead's find 2026-11-05): InventoryPad keeps tracking focus (and calling
  `OnFocus`) while it is disabled, so the binder counts pad focus only while the input is a gamepad. With a mouse
  nothing is selected when a pop-up opens and no card stays lifted after it closes; on a gamepad the pop-up opens with
  x1 selected (the ring) and the card is lifted again on close. Switching input re-runs every look at once.

## The device rule (the lead, 2026-11-04)

The binder follows the game's single device rule: `Client.Controllers.InputController:GetDevice()` ("KeyboardMouse" |
"Gamepad" | "Touch", required lazily at bind) and its `DeviceChanged` signal, like every other screen (it fixed the
phone's emulated-mouse flicker on 2026-11-03 and honours the Studio switch `InputController:SetAttribute("DevHardware",
"Phone")`). Touch → the touch layouts (InventoryLayout's Tablet / Phone); the console layout (board ×0.92, title-safe)
only on `GuiService:IsTenFootInterface()`; a PC gamepad keeps the PC layout and gets the pad ring / graph.
`SetDevice(...)` still overrides everything (previews, specs). Without InputController: the last input type, as
before. In Edit (`RunService:IsRunning()` false: checks, specs, previews) the binder does not load InputController at
all (no device to follow; under FreshRequire it would compile the whole controller tree): `SetDevice` decides.

## Engine facts found here (2026-11-04, probed in Studio)

- Two UIScales on one GuiObject: only the FIRST child UIScale applies (a 0.5 "Pose" then a 1 / 2 "UiFxScale": 50 px
  either way). The template's `Pose` is made before UiFx adopts a button (UiFx's `UiFxScale` comes second), so `Pose`
  drives the button and UiFx's scale is inert; the binder still passes `HoverScale = 1, PressScale = 1`. The board's own
  motion scale rides its Size (no second UIScale).
- `ScrollingFrame.CanvasSize` Scale is relative to the ScrollingFrame's PARENT (a 500 x 250 frame in a 1000 x 500 parent
  with CanvasSize (1, 2) → AbsoluteCanvasSize 1000 x 1000); Scale children size from that canvas.

## Lessons (2026-11-05)

- A field named like a method shadows it: `self._popOwned = capture(P.Owned)` hid `Binder._popOwned`, so the return's
  pop-up count ("attempt to call a table value" inside a scheduled moment, swallowed by Step's pcall) and the USE chain
  broke. Before a push, intersect `function Binder.X` names with `self.X =` targets (a 10-line Python check).
- FreshRequire routes every nested `require` of a ModuleScript through its own loader: a module that requires a client
  controller in Edit compiles that controller's whole tree. Guard such requires with `RunService:IsRunning()`.
- A failed Bash lock-take does NOT cancel the later tool calls of the same message: take `build/.push_lock` in its own
  call (a short wait loop), then write and release in the next message.

## Push log

- 2026-11-04 23:30–23:52Z: staged in `ServerStorage.InvStage` (multi_edit, CONTRACT §1): `binder_StandIn` 14132 /
  1969384313 ✓, `binder_ISF_1` 23998 / 1783679303 ✓, `binder_ISF_2` 23979 / 3308955516 ✓, `binder_ISF_3` sent (unread:
  Studio's link dropped). Studio's Assistant plugin then hung ("Assistant is not responding" dialogs 23:28:55Z /
  23:30:19Z after a peer's script_grep, the Mac out of memory); the lead paused every Studio call at ~00:05Z. Lock
  released 00:02:30Z.
- 2026-11-05 (Studio restarted, studio_id 5ba61b59-…): the old `binder_ISF_2` / `_3` stages deleted, `binder_ISF_2..6`
  staged fresh from the device-rule version (each read back: 23976 / 601996561, 23973 / 1318466252, 23933 /
  3361411406, 23998 / 4118366747, 8571 / 2161670333), `apply_push.lua` at 03:52Z: joined 128449 / 2709789608, compiled,
  both modules created and re-checksummed (128449 / 2709789608, 14132 / 1969384313), stages removed.
- 03:54Z patch: InputController only while the game runs (`RunService:IsRunning()`) → 128659 / 3200028184.
- 03:57Z patch: the `_popOwned` name clash (the Owned label's fader list is now `_popOwnedParts`) → 128674 / 3213732948.
- 04:00Z patch: pad focus counts only on a gamepad; `_setInput` re-runs every card / button look → 128923 / 2768214886.
- Each write took `build/.push_lock` for its seconds only (owner line `binder: …`).

## Checks (Edit, 2026-11-05)

inv-specs' `InventoryFinal.spec` on this binder (2026-11-05): stand-in 21 / 0 (1 skipped by design), real template
22 / 0.

`check_flows.lua` (both guis in one run, ~0.45 s each), on the real template (a clone of
`StarterGui.UI.Drafts.InventoryScreen_Final`) and on the stand-in — identical results (these runs laid the main flows
out for the Studio window, mode "Wide"; the scripts now pin 1920 × 1080 right after bind):
- M1: 7 cards drop in (alpha 0 at the first frame), 5 + 2 rows at x 260…1436 / y 205, 586; coins 143,879; the Screen /
  Minimal looks hidden; helpers all real (Layout, Pad, Ink, Fx, Model Final section); the pop-up's Box measured from
  the template's `Panel` = (0, 68, 635.5 × 308.2).
- M2 hover: selected, scale 1.04. Focus: mouse open "x1 x5 x7" (nothing selected), mouse close → nothing lifted; gamepad
  open "x1* x5 x7", close → the card lifted (the ring); back to the mouse → nothing lifted.
- M5 Koi Crate: grows 0.4 → 1 out of its card, "Koi Crate" x7, x1 x5 x7, CONTENTS shown, the catcher on. M6: x5 selected
  on hover. M7: CONTENTS on → 5 rows LEGENDARY 6 % … COMMON 35 % (bars 0.17 … 1.00), again → off.
- M9 Open x5: `Open:KoiCrate:5`, the spinner up. M10 (Reset, then KoiCrate 2 / coins 146,379, PlayEntrance + PunchCount):
  "Return", the pop-up at rest on x7 / x1 x5 x7 with 143,879; +0.3 s x2 / x1 x2 and the card x2; +1.3 s 146,379.
- M8 X: shut, hidden after 0.4 s, no card lifted. M11 the last Street Paint: x1 → back with none: x0, no amounts, the
  pop-up shut, the card gone, the rest slid (6 cards), nothing left leaving.
- Consumable Coin Boost: the description ("Doubles coins" / "30 min each use") where CONTENTS is, x1 x5; USE x5 = 5
  calls at 10.40 10.40 10.40 11.45 12.50 s, re-lay x4[x1 x4] x3[x1 x3] x2[x1 x2] x1[x1] x0[]; the notice
  "2× Coin Boost on: +150 min"; the stack ran out → pop-up shut, 5 cards.
- Empty state: "No crates yet" / "They'll be in the Shop when it opens", SHOP, `GetDefault` = ShopBtn.
- Devices (SetDevice + SetViewport): Touch 844×390 → Phone 1097×507, one scrolling row, cards ×0.90; Touch 1024×768 →
  Tablet 1067×800, ×0.70; Mouse 2520×1080 → Wide; Gamepad 1920×1080 → Console, board 0.92; Mouse 1920×1080 → PC.
- M13 BACK: `actions.Back`, moment Close. Destroy: the template back as it was (Final hidden, Screen shown, 0 runtime
  instances).

`check_activate.lua` (both guis): every wired button answers `UiFx.Activate` (the DevBridge "Press" path) like a click —
a card opens its pop-up, CONTENTS toggles, Open x1 sends `Open:KoiCrate:1`, `Feedback("OpenRefused")` shows its notice
and drops the spinner, the X and the catcher close it, both "+" squares and the empty state's SHOP say "Soon!", BACK
calls `actions.Back`.

Next push (held: the lead asked for no Studio calls during the swap + live playtest, 2026-11-05): correct the binder's
`SetViewport` comment (a parked gui measures the Studio window, it is not size-less); `Inspect().BoardScale` is the
motion's share (1 at rest) while the title-safe 0.92 shows only in `Board.Size` (inv-specs): add a field for the
device scale (e.g. `BoardDevice = geo.BoardScale`) or say so in a comment.

Edit preview captures: not needed (the lead, 2026-11-05: they captured rest + the Koi pop-up from the real template
themselves; both match the Figma frame). The swap of `UI.InventoryScreen` to Look = "Final" and the live playtest are
the lead's (2026-11-05); anything it finds comes back here. Open design point with the lead (to put to the user after
the playtest; the plan's behaviour kept meanwhile): when a USE xN uses the last of a stack, M11 closes the pop-up, so
the "on: +N min" notice is never seen.

## Lead note (2026-11-05 ~04:20Z, after this session was archived)

`InventoryFinal.spec` (inv-specs) on the final binder 128923 / 2768214886: v8 39384 / 3101546628 — real template
**23 / 0**, stand-in **22 / 0 / 1 skipped** (supersedes any older 21 / 0 / 22 / 0 above, which ran against earlier
binder builds). After the swap the whole "Inventory" filter ran 347 / 0 / 0 (with spec v5). Record:
`../lead/CHANGES.md`, `../specs/CHANGES.md` §9.

## Lead note (2026-11-05 ~11:55Z): two fixes from the live playtest
The binder is now **130052 / 3437631941** (was 128923 / 2768214886). Before copy: `../lead/fix_1105/before/`. The record
is in `../lead/CHANGES.md`, "Studio restarted, live playtest, two fixes".
- `Binder.HandleBack()`: Esc / B / Backspace via LobbyController after its CloseCard. The pop-up closes first, else
  M13 plays and the binder goes Back itself; it returns true while folding. InventoryController:HandleBack and a
  LobbyController hook call it.
- `_popAmounts` writes the pop-up row's Visible before its `_padPopup(false)`. Otherwise Roblox refused a hidden x1
  and the selection fell to CONTENTS after a run-out (D17).
