# Update List build: lead record (2026-11-11)

## Before launch
- Import: `StarterGui.UI.Drafts.UpdateListScreen_Import` (record `reference/update_list_figma_export/README.md`).
- Rollback snapshots (clones + Checksum / Length / Path attributes) in `ServerStorage.UpdateList_Rollback`:
  Keys 20104 / 2175026744, Types.Player 10188 / 3417441161, SettingsConfig 6848 / 3486830765, ScreenPolicy 12168 / 3837344957,
  LobbyController 131762 / 302032660, LobbyFlow 18461 / 1092999667, InputRouting 4416 / 1160459010,
  MonetizationPackScreen 28323 / 2062626853, HudCorner 94079 / 54016359, HudPolished 114245 / 2086540522,
  UiScreens.spec 18683 / 3898698740, LobbyHudCorner.spec 52287 / 1491930980, LobbyFlow.spec 23284 / 2223953146;
  added at registration: Contracts.spec 24347, OpenWipe.spec 12622 (checksums on the clones).
- Sessions started (linked, shared folder, no worktrees): ul-data, ul-lobby, ul-screen (CONTRACT.md).

## Registration (lead-owned)
| Script | Change | After (bytes / checksum) |
|---|---|---|
| `ReplicatedStorage.Shared.Types.Keys` | `UiScreens.UpdateListScreen` | 20369 / 3014588491 |
| `…UiScreens.ScreenPolicy` | `UpdateListScreen = { Layer = "Menu", Order = -4 (DisplayOrder 36), Transition = "Fade", OpenSound, CloseSound, OpenWipe = true }` | 12632 / 2929453656 |
| `ServerStorage.Tests.UIKit.UiScreens.spec` | 26 → 27 screens (title + count) | 18763 / 3053079892 |
| `ServerStorage.Tests.UIKit.Contracts.spec` | 26 → 27 | 24414 / 1529632871 |
| `ServerStorage.Tests.UIKit.OpenWipe.spec` | + UpdateListScreen in the wiped menus | 12761 / 1215414067 |
- Live ScreenGui `StarterGui.UI.UpdateListScreen` = a clone of the draft (54 descendants, Enabled false, attrs Version
  "UpdateList", Build).
- Specs (filtered): UIKit/UiScreens 16 / 0, UIKit/Contracts 12 / 0, UIKit/OpenWipe 10 / 0.

## ul-data (verified by the lead in Studio, 2026-11-11 ~17:35)
All seven pushes match the session's report (len / checksum): Shared.Config.UpdateLog 5046 / 1802532562 (new),
Shared.UpdateLogModel 10018 / 1654937146 (new), SettingsConfig 7480 / 2109582001, Types.Player 10422 / 2426852021,
Tests.UpdateList.UpdateLogModel.spec 15362 / 2783152109 (new), Tests.InputCamera.Settings.spec 9532 / 2460578314,
Tests.Data.Settings.spec 6801 / 2096430174 (the two settings specs' before-copies are in build/ul-data/before/).
Read back: 10 entries newest first (5: WEAPON INSPECT, PARTIES ARE HERE!, SNIPER REBUILT, THIRD PERSON; 4: FREE FOR ALL,
SPLASH SPECIAL, INK GRENADES; 3: ROCKET LAUNCHER, 36 NEW SKINS, RAIN CLOUD), latest 5, pageCount(4) 3, no problems.
Session's spec runs: UpdateList 57, Settings 51, LastSeenUpdate 8, Menus/SettingsBinding 17, SettingsDesigner 10,
OnboardingFlag 4, SettingsSystems/NewFields 7, Data/ProfileSchema 24 — all pass. Left for the full suite: MenusSmoke,
SettingsFinal, FinalRows.

## Shared Studio
- 17:3x: the FinalInventory pages build (lead "FinalInventory frame design plan", 3 sessions) works in the same Studio; it owns
  InventoryController + UI.InventoryScreen, will send its one LobbyController hunk to us first; both leads ask before a full
  suite or playtest. The weapon-inspect session playtested around 17:30.

## ul-lobby (verified by the lead in Studio)
All match the session's report (len / checksum): LobbyFlow 18795 / 3072827172 (route UpdateList → UpdateListScreen),
MonetizationPackScreen 31486 / 3225446610 (PopContext.UpdateList: the bundle card waits; the D14 pop runs first in its poll,
profile-gated), HudCorner 95626 / 2084974259 (pill "Update List"; News → actions.Has / Open("UpdateList"), else shake +
"Soon!"), LobbyController 142065 / 678543562 (6 Update List hunks + 4 Shop v2 hunks, all intact), specs LobbyHudCorner 56504 /
3461501293, LobbyFlow 25298 / 3536972346, BundleCard 20743 / 2165426281 (+2 D14 cases).
- **Rollback warning:** Shop v2 edited LobbyController and HudPolished after our snapshots (HudPolished now 114486 / 1675719551).
  Never restore `LobbyController_before` / `HudPolished_before` (attribute DoNotRestore set on both); undo with
  `build/ul-lobby/rollback/undo_*.lua` (reverse hunks). `UpdateListController.Enabled = false` = "Soon!" + no pop.
- Session spec runs: Lobby 872 / 3 failed, Loading + UIKit 254 / 3 / 1 skipped, Hud/HudData 20 / 0; the 6 failures
  (LobbyDrips, LobbySpawnShine ×2, UiFx ×2, UiFxOoze) need Studio drawing (RenderStepped was 0/s): re-run with Studio in front.
- FinalInventory build: adds no screen (count stays 27). Its inv2-data session will hunk `UIKit.Contracts.spec` (REQUESTS + one
  remote, RequestEquipTitle) after our edit, so our after-checksum 1529632871 will move: undo our count change by hunk, never by
  restoring `Contracts.spec_before`. Its LobbyController hunk comes to us before it is applied.
- 2026-11-12 00:25Z: inv2-data applied its insert-only hunks to `UIKit.Contracts.spec`. They add RequestEquipTitle to
  REQUESTS with its accepts / rejects lines, and move the client-remote count 17 → 18. Our UpdateListScreen line and count 27 are
  untouched. The file is now **25,274 / 2000352646** (was 24,414 / 1529632871). Shop v2 store systems will rebase on it later
  (count → 19). No LobbyController change came from the Inventory build after all (its lead, 00:3xZ).

## The place closed and reopened (23:43–23:49Z)
- Studio's MCP link dropped ~23:40Z under memory pressure (swap 10.3 / 11.3 GB, Studio paged out, process state U). The place
  was closed at 23:43:24Z (`PlaceCloser::closePlace force=false`, a normal close; Team Create, cloud place 116196356143708),
  Studio quit and restarted at 23:47:53Z, and the place reopened at 23:49:06Z (new studio id `8d7e5f7d-…`).
- **Nothing was lost.** At 23:50Z every script the build touched read back with the after-checksum above. The exception was
  LobbyController, now **142348 / 3139991**. The only change is Shop v2's hunk at lines 1760–1764 (gem buys "Offer" and
  the Shop page's gifts go to ShopController). It was found with a line-hash diff against `build/ul-lobby/live/LobbyController.live.lua`,
  and the 6 Update List hunks are intact. The live screen (54 descendants, Enabled false), the draft and `ServerStorage.UpdateList_Rollback`
  are all there.

## ul-screen (verified by the lead in Studio, 23:50Z)
All five match the session's report (len / checksum), each compiled by the session with `loadstring`:
`Client.Controllers.UpdateListController` 26081 / 1917833846, `.UpdateListScreen` 62631 / 199585630, `.UpdateListMotion`
14786 / 3249383249, `.UpdateListLayout` 8844 / 673718702, `ServerStorage.Tests.UpdateList.UpdateListScreen.spec` 21713 /
3319906469. Its record: `build/ul-screen/CHANGES.md` (playtest checklist, DevBridge commands).

## Filtered suites after the reopen (lead, 23:5xZ, one run in `task.spawn`, result on `DevTools.UL_SpecResult`)
- UpdateList **80 / 0 / 0** (12.7 s), UIKit **145 / 0 / 1 skipped** (26.4 s).
- Lobby **1049 / 1 / 1 skipped** (214.5 s): the one failure is `Lobby/LobbyDrips` "the bound lobby shows the droplets at rest
  and drips only the hovered plate" (expected 1.2357 to be within 0.0001 of 1, spec line 124). LobbySpawnShine, UiFx and
  UiFxOoze pass now that Studio is drawing.
- Settings **328 / 0 / 0**, Loading **132 / 0 / 0**, Data/ **374 / 1 / 2 skipped**. The run carried on in Studio while the
  MCP link was down (~00:02Z, swap 11.1 / 12.3 GB) and finished at 00:05:43Z.
- **Both failures were there before this build, and neither touches Update List code.** `Lobby/LobbyDrips:124` has failed
  in every Studio log since 2026-10-17. Run alone at 00:07Z it fails the same way: the drip stays at 1.5 × after PointerLeave.
  `Data/ItemRarity:224` (the match HUD's WeaponName gradients) has failed since 2026-11-10 21:54Z.

## Device previews in Edit (lead, 00:13–00:25Z) → `lead/captures/`
A temporary clone of the live template (`StarterGui.UL_DevicePreview`, Archivable false, deleted after each capture) was
bound to the real binder through FreshRequire, with a fake clock and the gui's ForceDevice / ForceTenFoot / PreviewSize. Each
layout was opened and stepped to rest, then captured from the 1464 × 640 Edit viewport:
- `edit_pc.jpg`: PC, 4 a page, 1/3.
- `edit_tv.jpg`: Console / TV, board × 0.92, the green + white pad ring on the focused card, and A / B / shoulder chips. In
  Studio, with no pad attached, the game-wide Glyphs module labels the shoulders "L1 / R1" and the face buttons "A / B". On
  a console it uses that console's style.
- `edit_tablet.jpg`: Tablet 800 × 600 pt, 3 a page, descriptions kept.
- `edit_phone.jpg`: Phone 844 × 390 pt, 3 a page, names only, 1/4.
- `edit_phone_opened.jpg`: Phone with a card opened sideways, the whole text, and "Update 5 · 10 Nov 2026".
- `devices_sheet.jpg`: all five on one sheet.
The magenta frame on the touch captures is the device's screen edge, drawn for the capture only.

## Lead fix: D4's "…" on the cards (2026-11-12 00:22Z)
- **Seen:** on PC and TV the PARTIES ARE HERE! card ended "…and you stay together" with no "…" (TextFits false). Roblox's
  `TextTruncate.AtEnd` leaves the "…" out when the cut falls at the end of a full line, and under a UIScale ≠ 1 (the 1.04
  hover grow). See `captures/ellipsis_uiscale_probe.jpg`: labels with no UIScale show "…you stay…"; the one under UIScale
  1.6 shows "…you stay together" with no "…". The tablet layout happened to show it.
- **Fix** (`lead/code/patch_ellipsis.py`, hunks `hunks_ellipsis.json`, pushed with UpdateSourceAsync after a before-checksum
  check):
  - `clipText` in the binder: the most whole words that fit in the card's 3 / 4 lines (TextService, width − 1 px), with
    trailing punctuation dropped, then "…". `fitCard` sets the card's text with it, and AtEnd stays on as a backstop.
  - The opened card now shows `c.Entry.Description` (the whole text) instead of copying the card's text.
- **Pushed:** `UpdateListController.UpdateListScreen` 62631 / 199585630 → **63880 / 2621128302**;
  `Tests.UpdateList.UpdateListScreen.spec` 21713 / 3319906469 → **22489 / 4181090069**. The new case checks the cut ends
  in "…" with whole words of the original, a short text stays whole, and the opened card shows the whole text.
- **Specs:** UpdateList **81 / 0 / 0** (7.1 s).
- **Re-captured:** PC "…every match, and you stay…", and TV (focused, grown 1.04) "…every match, and…".
- **Rollback:** push `lead/code/UpdateListScreen.before.lua` and `UpdateListScreen.spec.before.lua` back (gate on the
  after-checksums above).

## Live playtest (lead, 2026-11-12 00:36–00:52Z) → `lead/captures/play_*.jpg`
The slot was agreed with the FinalInventory lead, the Shop v2 lead (the user paused the Shop) and the two polish sessions.
The place-wide `admin_dashboard/build/.playtest_lock` was held 00:36–00:52Z. Studio drew 1–15 fps (swap 9.2 / 10 GB), and
MCP input landed late. The Studio test profile started with LastSeenUpdate 0.
| Check | Result |
|---|---|
| Join pop (D14) | After loading, the list was already open with no wipe: page 1/3, PC layout, ShownThisSession true. The bundle card (MonetizationPackScreen) stayed hidden while it was up (`play_join_pop.jpg`: board over the blurred lobby, "…" on PARTIES) |
| Keys / wheel (M3, M4, D11) | Real **E** → 2/3. Two wheel notches at once → only one taken (0.18 s gate) → 3/3. Another notch wraps → 1/3. Real **Q** → 3/3 (wraps back) |
| Short last page (D9) | 3/3 = 36 NEW SKINS + RAIN CLOUD centred, "UPDATE 3" tags (`play_page3.jpg`) |
| Card (M7) | A real mouse click on RAIN CLOUD opened it: the whole text, "Update 3 · 28 Oct 2026", the other card dimmed, pager hidden (`play_card_open.jpg`) |
| Back (Backspace / B) | Real Backspace presses arrived late (key log: 3 × Backspace, gameProcessed true, taken by `Inkwave.UpdateListKeys` at priority 3102, above Lobby's 3050). The first closed the card, the next closed the screen |
| Seen mark (D15) | After the close: LastSeen 5, ShouldAutoOpen false. The **server profile** (DataService:GetProfileData / GetView) read `Settings.LastSeenUpdate = 5`. The bundle card came up right after the close, and the lobby was back |
| Top bar (D1 / D2) | A real click on the gear opened the bar (Gift / Codes / Daily / News / ⚙ / ✕). Hovering News showed the tip **"Update List"** (`play_topbar_hover.jpg`). A real click played the SPAWN splat wipe (`InkSplatterScreen`), then the list opened on page 1 (D20) (`play_topbar_open.jpg`) |
| ✕ (M8) | A real click closed it: the lobby came back 0.2 s into the fade, and the gui was disabled at 0.5 s |
| Logs | No Update List errors or warnings on the client or the server. Noise only: `LobbyController` "WeaponsScreen is not bound yet", asset ids 203785492 / 106704634675254 (not ours), the Assistant's camera-reset lines, bot `Movement.Flight` security warnings, KeyframeSequence warnings |
| Shop v2 lead's check | SHOP tab → ShopController State: Live true, Bound true, Page false, LastError nil, Binder.Design "Final". Prices show (R$ 799 bundle, gem packs R$ 99 / 219 / 479). BACK closes it (`play_shop_check.jpg`) |
- **Afterwards:** DevBridge `Unsee` set LastSeenUpdate back to **0** (server read 0, RequestSave called), so the next Studio
  playtest shows the join pop once. Play stopped at 00:52Z, the lock was released, and the FinalInventory lead, the Shop v2
  lead (queued) and the two polish sessions were told.
- **Not checked live:** touch swipes with real fingers, a real gamepad (ring + glyph pictures), the wheel not zooming the
  lobby camera, and a second join with the mark at 5. The specs cover the logic; the server profile shows 5 was saved.
