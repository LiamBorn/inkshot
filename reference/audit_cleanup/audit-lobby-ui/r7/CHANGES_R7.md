## Round 7 (2026-11-14; `../ROUND7.md`, the "audit-lobby-ui" list: phone / touch)

Every change ships OFF: each switch is a boolean attribute on its ModuleScript (unset = today), so it can be turned on
in Studio without a code change; the look stays the user's design. Previews: `round7/` (README + six pictures, each
switch OFF vs ON on an iPhone 15 in landscape, drawn from the code's own numbers: Studio's capture tool returns images
only to the chat and macOS screen capture is not allowed here, so no pixel screenshots could be saved).

### Window and results
- Window 04:39:55-04:46:07Z (studio f5befaa2, Edit only): batch_R7 (7 scripts) LIVE 04:41Z, every compile gate passed;
  the spec's first run failed 3 of 8 and showed two facts, measured right after: **a ScreenGui with IgnoreGuiInset = true
  IS DeviceSafeInsets** (Roblox maps the legacy flag onto ScreenInsets; a new ScreenGui is CoreUISafeInsets), so the
  code-built toast, stick, emote wheel and crate overlay were never under a notch; and **GUI offsets are whole px**
  (UDim2.fromOffset(20.71) = 20, a 43.3 px area). Fix-ups LIVE 04:4xZ: `tools/r7_partytoast_2.py` (header says what
  SafeTouch really adds; hitBoxes rounds up: 4188432848 → 2406276730), `tools/r7_walktouch_2.py` (header: the switch only
  places the base; 1622325017 → 3622966451), `tools/r7_emotewheel_2.py` (hitExtra rounds up; 4184028985 → 1109528424);
  the spec's off-case expectations corrected (1969205524 → 1212286809).
- Runs: Audit/Lobby/TouchSafe **8 / 0**; pinned: Social/PartyClientR2 16 / 0, Lobby/LobbyPlate 23 / 0, Hud/Emote 25 / 0,
  Equip/EquipViewV5 40 / 0, Equip/EquipControllerV4 10 / 0, Lobby/MissionsScreen 27 / 0 (149 / 0 in all). The check:
  8 / 8 at their after-checksums, every switch unset, no spec folder left behind.
- Measured for the previews (Studio, pure layout code): the Missions phone layout (Scale 0.775 / 0.734 on the full /
  safe iPhone 15 screen; DAILY 14,296,276,60; RESET 14,364,248,57; BACK 14,437,176,58 canvas px), the emote names and
  offsets (Wave, Cheer, Dance, Point, Laugh, Salute; 175 / 177.5 x 87.5 design px), the crate opener UI (Minimal = true,
  OpenerUi Auto, CrateOpenScreen registered), UserInputService.PreferredInput present (KeyboardAndMouse here).

### client_ui_lobby #42: the invite toast and the touch stick (2 switches)
- **PartyToast** (`tools/r7_partytoast_1.py` + `_2`, 2365296761 → 2406276730), attribute **SafeTouch**: the gui is
  notch-safe already (IgnoreGuiInset = true is DeviceSafeInsets; the switch also sets it explicitly); ON measures the
  no-lobby spot in the gui (the whole viewport put it past an inset gui's edge) and adds the promised 44 pt touch areas: two invisible TextButtons over ACCEPT / DECLINE (`PartyToast.hitBoxes(k)`: at least 44 screen px
  each way at the toast's scale k, from 4 design px above the bars down so the invite text is never a tap target,
  ACCEPT growing left and DECLINE right, never across the gap's middle; whole design px), visible on touch only,
  running the same Press. On a phone (k 0.473) the bars draw 61 x 16 / 56 x 16 pt; the areas are 63 x 44 / 58 x 44 pt.
- **WalkTouch** (`tools/r7_walktouch_1.py` + `_2`, 1077325263 → 3622966451), attribute **SafeInsets**: the gui is
  notch-safe already (IgnoreGuiInset = true), so JUMP was inside the safe area (no change). ON places the stick's base at
  the touch position minus the gui's AbsolutePosition (the usual input-to-gui conversion): under the thumb where the gui
  does not start at the screen's corner (a notch on the left); whether today's base is off there depends on the touch
  position's origin, which a notched phone has to confirm. JUMP (92 pt) and the base (140 pt) are over 44 pt already.
- Not moved to templates (the finding's other half): both are code-built on purpose (runtime guis), and their
  IgnoreGuiInset = true already gives them the templates' DeviceSafeInsets.

### client_ui_meta #24: the emote wheel (1 switch)
- **EmoteWheel** (`tools/r7_emotewheel_1.py` + `_2`, 2205479351 → 1109528424), attribute **TouchTargets**: on a touch
  screen each option gets an invisible `Hit` TextButton over it, at least 44 px each way (`EmoteWheel.hitExtra(f)`, whole
  px; Resize keeps
  it, Render arms it with the option); `EmoteWheel.ForceTouch` (specs / previews) makes them on any screen. On an iPhone
  15 the options draw at 55 x 23 pt; their areas are 55 x 44 pt and never overlap (20 pt between rows). Nothing drawn
  changes.
- **EmoteController** (`tools/r7_emotectl_1.py`, 3791946847 → 437627022): a tap on `Hit` is the same pick.

### client_ui_meta #36: the loadout frame's way back on touch (2 switches)
- **Checked:** the live lobby never opens the Join frame (LobbyScreen's SpawnAction = "Matchmaking": PLAY opens the
  Gamemode Selector; Join only via a direct Spawn), and the match server's Respawn / Prematch frames close by
  themselves (respawn cover, phase change) and need no Back; the death screen's LOBBY stays above the frame (the frame's
  gui is under every other screen). So no touch dead end today.
- **EquipController** (`tools/r7_equipctl_1.py`, 988862406 → 3935595456), attribute **TouchBack**: for the rollback path
  (SpawnAction "Deploy"), under a Join frame the existing dim behind it (EquipBackdropDim) is made a TextButton and a tap
  on it is BACK, as Backspace / pad B are (no new UI). Respawn / Prematch dims stay plain frames, so taps there still
  reach the world.
- **EquipViewV5** (`tools/r7_equipv5_1.py`, 334877282 → 2056581855), attribute **PhoneTouchOnly**: the phone layout
  also needs a touch-first screen (`EquipViewV5.touchScreen()`: UserInputService.PreferredInput when the engine has
  it, else touch with no mouse), so a short PC window keeps the PC layout. ForcePhone (specs) still wins.

### client_ui_meta #8, the lobby screens (1 switch, 2 closed)
- **PassScreen** — **Missions** (`tools/r7_missions_1.py`, 203999892 → 1192103110), attribute **SafeInsets**: bind sets
  the bound PassScreen to DeviceSafeInsets (the only lobby screen on None; its phone layout's DAILY / RESET / BACK sat
  11 pt from the glass, under the notch band; ON: 69 pt). The whole screen, its dark panel too, then sits inside the
  safe area (the bands show the lobby behind): the user's call. The template is not touched.
- **The crate overlay** — closed, no change: the live lobby is Minimal (MinimalStyle.isMinimal() = true) with OpenerUi
  Auto and the CrateOpenScreen frame registered, so the opener sees the frame (a DeviceSafeInsets template) and the lobby
  feed uses the kit toast; and the overlay's own gui sets IgnoreGuiInset = true, which is DeviceSafeInsets anyway.
- **The Inventory's top-bar box** — closed, no change: the live Inventory (Look = Pages) never draws InventoryLayout's
  fixed TopBar box (only the replaced 11-05 Final look did); the Pages screen is DeviceSafeInsets, its top-left holds
  nothing tappable (coins / gems are top-right, BACK bottom-left inside the safe area).

### Specs
`Audit/Lobby/TouchSafe` (new, 1212286809, 8 / 0): every switch ships unset; PartyToast.hitBoxes at five scales (44 px, the gap, below the
body bar); the toast with / without SafeTouch (insets, areas on touch only, sized for its scale); WalkTouch's insets;
EmoteWheel.hitExtra and the Hit areas (sized, armed with the wheel); EquipViewV5.touchScreen; Missions.bind with /
without SafeInsets (the template untouched). TouchBack needs a live Join frame (not spec'd).

### Dead-code scan (round 8 B, FYI from dead-code-scan, 02:4xZ)
Nothing of mine removed (the scan removed nothing; checksums and rollback gates untouched). Six of my modules are never
loaded by the running game but still have spec readers, so they stay and the call is the user's
(`../dead_code/REPORT.md` list A): LobbyController.Screens.LoadoutScreen (233048917) and LoadoutEditScreen (3727950313),
replaced 10-13 by WeaponsScreen, read only by Tests.Lobby.LobbyScreens (kept by the 11-12 pick); and four StandIn test
templates in client code (~77 KB): InventoryController.InventoryFinalStandIn (1969384313), InventoryPagesStandIn
(2771588269), LobbyController.Screens.ShopFinal.StandIn (1069185873), ShopPage.StandIn (742217285). If the user wants
them moved under ServerStorage.Tests, that restructure is mine (their specs' require paths move with them).

### Rollback
`rollback_r7.lua` (7 scripts back to `base_r7/`, all or none) FIRST, then `rollback_r6.lua`, then the Gamemode
Selector's `rollback_hunks.lua`, then `rollback.lua`.
