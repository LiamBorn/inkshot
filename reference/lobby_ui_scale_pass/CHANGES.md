# Lobby UI scale pass — CHANGES (2026-11-20, WIP place 116196356143708; NOT published)

Task (from the "Bug fix and cleanup" session): bug-fix pass on the new lobby UI — every lobby screen centred and scaled
at phone, tablet, console (1080p, 4K) and PC sizes incl. ultrawide and a notched phone; measure first, list every
problem by screen + size, fix in the live code / templates, re-check the same sizes; before / after screenshots,
findings with what was fixed, the relevant specs and a live playtest.

- Findings (before -> after, per screen and size): `FINDINGS.md`.
- Tools (measuring library, SurfaceGui stage harness, per-screen specs, splice pusher): `tools/README.md`.
- Captures: `captures/before_*.jpg`, `captures/after_*.jpg` (yellow = Roblox's top-bar buttons box, red = a notched
  phone's unsafe strips; each cell is the real binder's layout at that device size, shrunk to fit Studio's viewport).

## What changed in WIP (all checksum-gated, read back; sums are bytes / (h*31+byte) mod 2^32)

| Script (StarterPlayer.StarterPlayerScripts.Client.Controllers.…) | before | after | fixes |
|---|---|---|---|
| PassController.Tasks | 113280 / 466533980 | 114434 / 1682551964 | T1 SafeInsets switch at bind; T2 `_topBand()` handed to TasksLayout.place |
| PassController.Tasks.TasksLayout | 20325 / 271592111 | 20919 / 3548682708 | T2 phone list starts TopBarGap (4) px under Roblox's band; ListBottom keeps the bottom |
| UIController.Menus.Screens.SettingsTabs.Layout | 25685 / 2025011891 | 27837 / 299115327 | S1 / S2 phone window top clears the band + the X; S4 phone content centred; S5 status line in the screen's corner on > 16:9 |
| UIController.Menus.Screens.SettingsTabs | 35004 / 3336825781 | 35261 / 3705491780 | S4 PhoneContentW 1123.4 -> 993 (touch has no KEYBINDS tab) |
| LobbyController.Screens.ShopNew | 103276 / 1352152199 | 104497 / 469040994 | H1 phone title starts under the band (kept above the first card) |
| InventoryController.InventoryScreenTabs | 94119 / 3773680538 | 95242 / 3833200472 (r2) -> 95361 / 1363671930 (r3) | I1 card names: drop a trailing CRATE when the name can't fit its line or only fits under 11 px |
| InventoryController.InventoryScreenTabs (round 5, the user: "Make the CONTENTS label bigger on phones too") | 95361 / 1363671930 | 96129 / 1317528923 | I2 on a phone the CONTENTS pill's Label + LabelShadow TextSize 22 -> 27 board px (10.2 pt SE, 11.2 iPhone 15, 12.9 Android); other devices 22; bases in a Lua table (UiScale reads Base* attributes) |
| LobbyController.WeaponLoadoutLayout (round 4, the user: "Make the console description bigger too") | 14191 / 2945952672 | 14859 / 2079897856 | W2 Console: the description's box x1.06 wide / x1.15 tall from its top-left (Layout.ConsoleDescription) -> 16 px lines at 1080p (14), 11 at 720p (9), 33 at 4K (28); restore() undoes it on a device switch |

Each fix reads Roblox's top-bar buttons from `GuiService.TopbarInset` (they own the band above `Max.Y`, left of
`Min.X`, as GameplayHUDNew's TopBarClear measured on PC: 208 x 58), in the gui's own px; a gui attribute `TopbarBand`
(Vector2) stands in for it in Edit specs / previews. No top bar (TopbarInset.Max.Y = 0) = the old layout.

Templates / attributes (Edit, one ChangeHistory recording):
- `PassController.Tasks` attribute `SafeInsets = true` (new; the bound PlayerGui copy gets `DeviceSafeInsets`; the
  template `StarterGui.UI.PassScreen` keeps `ScreenInsets = None`, as Lobby/TasksScreen + Audit/Lobby/TouchSafe expect).
- `StarterGui.UI.LobbyScreen` `QuestsPhoneSize` 1.45 -> 1.75 (`QuestsPhoneSizeBefore = 1.45`).
- `StarterGui.UI.LobbyScreen.Screen.Hotbar` Position X 0.500520825 -> 0.5, `SpawnBtn` 0.500390649 -> 0.5 (each keeps
  `PositionXBefore`).

Spec updated: `ServerStorage.Tests.Lobby["LobbyHudQuests.spec"]` 26247 / 1549378785 -> 26440 / 357534574 (line 310 pinned
QuestsPhoneSize 1.45; now 1.75 + QuestsPhoneSizeBefore 1.45). Local before / after: `before/LobbyHudQuests.spec.lua`,
`specs/LobbyHudQuests.spec.after.lua`. Rollback: put the before text back (exact-string, same check).

New spec `ServerStorage.Tests.Lobby["LobbyScalePass.spec"]` 16986 / 1496424689 after round 5 (I2 checks in the Inventory case; 16517 /
3802941141 after round 4, 15130 / 2313532140 before it; local
`specs/LobbyScalePass.spec.lua`):
T1, T2, S1/S2/S4, H1, I1, L1/L3 on real-size SurfaceGui stages, + W2 (round 4) — **10 passed, 0 failed** (installed 14573 / 3529961793,
then its own measure fixed twice: clip by ClipsDescendants, count filled frames).

Pushes: `push_r1.lua` (5 scripts), `push_r2.lua` + `push_r3.lua` (Inventory), `push_r5.lua` (Inventory CONTENTS on phones, 01:42Z), `push_r4.lua` (Loadout console description, 01:35Z, after the Loadout session finished and released the locks; it does not touch WeaponLoadoutLayout); each also as `_dry` and `_rollback`.
Before / after copies: `before/*.lua`, `code/*.after.lua`.

## Specs (Edit, 2026-11-20 01:19-01:23Z, after the pushes and the playtest)
| filter | result |
|---|---|
| Lobby/LobbyScalePass (new) | 9 / 0 |
| Lobby/TasksScreen | 20 / 0 |
| Lobby/PassScreen | 22 / 0 |
| Audit/Lobby (incl. TouchSafe: the PassScreen template keeps None) | 89 / 0 |
| Shop/ (ShopNew 23, ShopShowcase 20, …) | 170 / 0 |
| Lobby/LobbyHud (HudPolished, HudQuests, HudCorner …) | 135 / 1 -> 136 / 0 after LobbyHudQuests.spec took the new QuestsPhoneSize |
| Lobby/LobbyLayout | 5 / 0 |
| Inventory/ | 407 / 0 |
| Menus/ (SettingsTabs, Settings, …) | 327 / 0 / 2 skipped |
| UIKit/ | 145 / 0 / 1 skipped |
Round 4 (01:3xZ): Weapons 546 / 0 / 17 skipped, Lobby/LoadoutCheckSpin 12 / 0, Lobby/LobbyScalePass 10 / 0 (W2 added),
Lobby/LobbyLayout 5 / 0. Round 5 (01:42-01:45Z): Lobby/LobbyScalePass 10 / 0 (with I2), Inventory/ 407 / 0.
Full suite not run (an 8 GB Mac; the filters cover every touched module).

## Live playtest (2026-11-20 01:18-01:21Z, Studio Play, PC window 1464 x 640 = 2.29:1; both locks held)
- Roblox's real top bar: `GuiService.TopbarInset` = (208, 0)-(1464, 58), GetGuiInset (0, 58), the lobby gui at (0, -58):
  the band the fixes read (right edge 208, height 58, in the gui's px) is exactly what Roblox reports.
- Lobby: bottom bar and PLAY centre offset 0.00 px (L3).
- TASKS (LobbyController Open "Pass"): its PlayerGui copy is `DeviceSafeInsets` (T1), board centred (0, 0); forced
  to the phone layout at this window (PassController DevBridge Missions SetDevice "Phone") the TASKS banner starts at
  gui y 58, under Roblox's buttons (T2). `captures/live_tasks_pc.jpg`, `live_tasks_phone_layout.jpg`.
- Shop forced to the phone layout (ShopController DevBridge Device Phone): the title's words start at y 88.6 (> 58)
  (H1; at this window's fit the Figma spot is already clear). `live_shop_phone_layout.jpg`.
- Settings (K): window centred (0, 0); this window is wider than 16:9, so S5 shows live: the status line sits 47 px from
  the screen's right edge (in the 16:9 board it sat ~210 px in). Closed with Backspace. `live_settings_wide.jpg`.
- Inventory (Open "Inventory") on the Studio profile's real items: every card name TextFits; at this small window the
  two long crate names drop CRATE ("NEON ARCADE", "STREET PAINT"), the selected card and the info panel keep the full
  "COSMIC VAULT CRATE". `live_inventory.jpg`.
- Logs: no game-script errors (only Studio's localhost HTTP trace lines and the known font-preload lines).
- Not tried live: a real phone / tablet / console (Studio's Device Emulator isn't drivable over MCP); phone and notch
  sizes are covered by the Edit stages and the spec.

## Rollback (all or none; Edit; DRY first where offered)
1. `push_r5_rollback.lua` (Inventory CONTENTS on phones), `push_r4_rollback.lua` (Loadout console description), `push_r3_rollback.lua`, then `push_r2_rollback.lua`, then `push_r1_rollback.lua` (each refuses unless the live
   source is exactly the "after" it expects).
2. `rollback_templates.lua` (set DRY = false): SafeInsets off, QuestsPhoneSize back to 1.45, bar / PLAY X back to
   the Figma rounding.
3. Delete `ServerStorage.Tests.Lobby["LobbyScalePass.spec"]` (its template / layout checks would then fail).

## Kept as is (by design / Figma / the user's picks) and noted
See FINDINGS.md "D" and "N" rows. Not changed on purpose: the tucked players list on phones (D8), Select A Mode's
Figma place (cards 67 px above centre at 1080p) and its board-spot party column on ultrawide (spec-asserted), the Shop's
sideways phone row and scrolling tablet page, console 0.92 sizes, the 9-10 pt texts at the floor.

## Shared Studio log (locks: reference/audit_cleanup/.studio_lock, admin_dashboard/build/.playtest_lock)
- Studio windows 00:28-00:29, 00:30-00:40, 00:40-00:49, 00:50-01:02, 01:05-01:08, 01:18-01:23, 01:33-01:37, 01:41-01:46Z (+ .playtest_lock
  01:18-01:21Z). Twice I re-took the lock under the 2-minute gap (00:30, 00:40, 00:50) while nobody else was waiting;
  at 01:08 the gap let the Loadout session in, and I queued behind it.
- The user's own playtests 00:19-00:26Z and 00:44-00:4xZ were left alone.
- Coordinated with "Loadout: checkmark inside frame + drag to spin" (local_9c65f097): the Loadout + ShopShowcase +
  DragTurn are theirs; this pass changed no Loadout script until round 4 (WeaponLoadoutLayout only, not on their list,
  pushed after they released the locks at 01:33Z). Their live sums at 01:18Z: DragTurn 18610 / 759829929 (new),
  ShopShowcase 34963 / 4225358389, WeaponPreview 18550 / 1198139345, LoadoutStage 35247 / 3489391954,
  WeaponsScreenLoadout 88544 / 3618350827, Tests.Lobby.LoadoutCheckSpin.spec (new). Their final (01:41Z, the M17 step-aside):
  WeaponsScreenLoadout 91477 / 1922956354, LoadoutCheckSpin.spec 22252 / 1657038993 (13 tests); the rest unchanged; their
  specs LoadoutCheckSpin 13/0, WeaponsScreenLoadout 22/0, ShopNew 23/0. Records: reference/loadout_check_spin/. These go
  into the studio/ export with this pass's scripts when the export can run (see "Not done / owed").

## Not done / owed
- GitHub `studio/` export refresh: blocked — 127.0.0.1:8897 (the only port Studio may post to) is held by the Shop
  build's file server (python serve.py, PID 96293, cwd reference/shop_newinkshot/build, up ~4 h). Another session's
  process: not stopped. Once it is stopped (its owner / the user), run tools/studio-export (memory github-repo). This
  pass's records are committed.
- Real phone / tablet / console hardware and Studio's Device Emulator (not drivable over MCP).
- Publishing is the user's.
