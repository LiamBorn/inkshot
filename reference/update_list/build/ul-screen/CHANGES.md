# Update List build: ul-screen record (2026-11-11)

Session **ul-screen** of the Update List build (CONTRACT.md §4: the screen's controller, binder, motion and device layouts).
Plan: `reference/update_list/PLAN.md` (all 23 ★ picks); the numbers are the preview engine's (`preview/updatelist.js`).

## What is new in Studio (WIP)

All four are NEW (nothing existed at these paths; no live script was edited by ul-screen).

| Script | What |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UpdateListController` | the controller (PartyController's pattern): Open / Close / IsOpen / ShouldAutoOpen / MarkSeen / Inspect, `Changed` signal, CAS 3102 keys while shown, the wheel (sunk), touch swipe, Blur 6, the seen mark, the PlayerDataSync gate, Studio DevBridge. Attributes `Enabled`, `AutoOpen`, `Wrap`, `Shine`, `InkFx`, `Blur`, `DetailCard` (all true) |
| `…UpdateListController.UpdateListScreen` | the binder: cards = clones of `Card1`, the page strip (wrap, edge fades, short last page centred), the pager (35 %, lights + grows, arrows only from page 2, the count roll), the ✕, the dark space, M1 / M8 / M14, the opened card (9-slice panel), the pad ring, white click splats (InkSplat kit), the CardShine pass, D4 text layout, the four device layouts |
| `…UpdateListController.UpdateListMotion` | PLAN §5 as data (`T.Open`, `T.Turn`, `T.Swipe`, `T.Detail`, `T.Close`, …) + Roblox easing + the clock-driven tween value `Val` + the pure paging rules (`relPage`, `edge`, `swipeTarget`, `wheelOk`, `pageCount`, `place`) |
| `…UpdateListController.UpdateListLayout` | PLAN §6: `kind(device, viewH, tenFoot)` → PC / TV / Tablet / Phone, `geom(kind, W, H)` (the preview's `UL.geom`), `slotX`, `unitPx`, `tagLength`, the card's design px |
| `ServerStorage.Tests.UpdateList.UpdateListScreen.spec` | the spec (see below) |

Checksums (`(h*31+byte) % 2^32` over the UTF-8 bytes) and lengths: see "Pushed" below; local copies in `code/`.

## Pushed (Edit mode, 2026-11-11 17:49–18:40; every one read back by length + checksum + `loadstring`)

| Script | Length / checksum | How |
|---|---|---|
| `…Controllers.UpdateListController` | **26081 / 1917833846** | created first as a 535-byte placeholder (`Open` → false), children pushed, then the placeholder replaced (so a playtest started mid-push boots safely: it did — the weapon-inspect session's playtest at 17:58 got the placeholder) |
| `…UpdateListController.UpdateListMotion` | **14786 / 3249383249** | multi_edit (create: 14735 / 2239481182), then one hunk: `wheelOk` takes a whole 0.18 s gap despite float noise (`Gap - 1e-6`) |
| `…UpdateListController.UpdateListLayout` | **8844 / 673718702** | multi_edit (create) |
| `…UpdateListController.UpdateListScreen` | **62631 / 199585630** | multi_edit create (part 1: 36454 / 3256311582 + a marker) + marker → part 2 |
| `ServerStorage.Tests.UpdateList.UpdateListScreen.spec` | **21713 / 3319906469** | multi_edit under a plain name (21597 / 156890179), renamed, then one splice (UpdateSourceAsync): the phone worlds use 844 x 390 points |

No existing script was edited; nothing to roll back but deleting these five (or `UpdateListController.Enabled = false`, which
makes News say "Soon!" again and stops the join pop — ul-lobby's code reads it).

## How it plugs in

- Open: `LobbyController:OpenScreen("UpdateList")` (TopBar: the SPAWN wipe) / `OpenScreen("UpdateList", { Wipe = false })`
  (Join, M14) — ul-lobby's optional second argument; `LobbyController:Back()` to close (called 0.12 s into M8's fade, so the
  lobby comes back while the screen finishes; a direct `UiScreens:Hide` if the flow didn't take it away).
- M1 starts at the open wipe's reveal + 0.05 s (Party's `whenRevealed`: OpenWipe's handle phase Clearing / Done); with no
  wipe (join) the black fades in 0.20 s and M1 starts 0.12 s later.
- The binder writes every animated transparency each RenderStepped while stepped, and writes them all hidden in
  `Prepare` before the screen is shown, so UiScreens' "Fade" transition (ScreenPolicy) never captures ours; after a close
  the controller waits until UiScreens has disabled the gui and its transition is done, then `Rest(false)`.
- Seen mark: `SettingsController:GetValue / Set("LastSeenUpdate")` (ul-data), MarkSeen on every close (M8 or an
  unexpected hide). `ShouldAutoOpen` is false until the first PlayerDataSync arrived (unless the mark is already > 0).

## Tested

- Every push read back in Studio: length + checksum = the local copy in `code/`, and `loadstring` compiles.
- `RunDetailed({ Filter = "UpdateList" })` (in `task.spawn`, lock held): first run **77 passed / 3 failed** — the phone worlds
  used the preview's 1097 x 507 *pixels* as PreviewSize, which the layout rule (Party's: under 500 *points* = phone) reads as a
  tablet (2 failures), and `wheelOk(10, 10.18)` was false from float noise (1 failure). Fixed (spec: 844 x 390 points, the
  same 1097 x 507 board; Motion: `Gap - 1e-6`). Second run: **TESTS PASSED: 80 passed, 0 failed, 0 skipped [filter:
  UpdateList]** = ul-data's UpdateLogModel 57 + UpdateListScreen 23.
- The spec (fake clock, a clone of `StarterGui.UI.UpdateListScreen`, never the draft or the live template edited): cards / pages
  for 10 entries at 4 (PC, TV) and 3 (phone, tablet) a page, newest first, "1/3" / "1/4"; the "UPDATE N" tags (and the bottom
  end kept); D4 text (TextScaled off, 25 / 16 px at 1080p, the description right under the name, "…"); turns + count roll,
  the wrap and Wrap off; a short last page centred; the wheel's 0.18 s gate (none while a card is open); swipe threshold /
  flick (pure + through the binder); the opened card (whole text, "Update 5 · 10 Nov 2026", 9-slice panel, others at 30 %, no
  turns, B closes it first; sideways on a phone; DetailCard off); one page ("1/1", no arrows) and two pages (arrows); the
  shine once for Update > LastSeenUpdate; M8 timings (fade at 0.14 s, lobby +0.12, done +0.24; +0.20 with a card open); the
  pad ring (starts on the newest card, ▶ past the edge turns, ◀ back to the last card, A opens, hidden while open, back after).
- A playtest by another session (weapon inspect, 17:58–18:24) booted all 40 client units with the 535-byte placeholder
  (News said "Soon!"); no UpdateList warnings in its log.

## Only a playtest can show (owed to the lead's playtest)

- The real paths: News → SPAWN wipe → M1 at the hole's reveal; the join pop (`Wipe = false` → M14: black fades 0.20 s, M1
  +0.12); close → M8 → `LobbyController:Back()` 0.12 s into the fade (the lobby's own entrance), no flash of UiScreens' Fade.
- Input: CAS 3102 keys (Q / E, LB / RB, B / Backspace, D-pad, A, left stick), the wheel sunk (the lobby camera must not
  zoom), touch swipe 1 : 1 with real fingers, hover (cards x1.04 + art lift; boxes 35 % → 100 % + 6 %), touch-down presses,
  UiFx's hover / click sounds, white splats on clicks only (pager ±14°, ✕, the opened card's panel left end).
- Looks at real sizes: TextService-fitted text vs what draws, the 9-slice panel (SliceScale) while it grows, CardShine's band,
  the ring + glow, pad glyph pictures, Blur 6, phone / tablet layouts in real safe areas, the TV board x 0.92.
- Data: `MarkSeen` saving LastSeenUpdate (then `ShouldAutoOpen()` false), the PlayerDataSync gate on a fresh join.
- Studio helper: `PlayerScripts.Client.Controllers.UpdateListController.DevBridge:Invoke("State" | "Open" Source |
  "Close" | "Turn" dir | "Wheel" dir | "Card" slot | "Back" | "Pad" "Left"/"Right"/"A" | "Swipe" {Px, Velocity} | "Seen" |
  "Unsee" | "Preview" {Device, TenFoot, Size = {w, h}})`; `Preview` sets the gui's ForceDevice / ForceTenFoot / PreviewSize
  for the device layouts on a PC playtest.

## Later change by the lead (2026-11-12 00:22Z)
D4's "…": the binder now cuts a card's description itself (`clipText`), because Roblox's AtEnd left the "…" out at
full-line cuts and under the hover UIScale. The opened card now shows the entry's whole text. The binder is now
**63880 / 2621128302** and the spec **22489 / 4181090069** (one new case). UpdateList specs 81 / 0 / 0. Record:
`../lead/CHANGES.md` § "Lead fix: D4's …"; the after-copies are in `../lead/code/`, and `code/` here keeps this session's
originals.
