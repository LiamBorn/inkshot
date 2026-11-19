# DeathScreenFinal: code map of the live death screen and its neighbours (WIP, mapped 2026-10-21)

Read-only. No script, instance, playtest or ChangeHistory was touched in WIP. The only side effect: a Studio
instance I launched to reach the place (it never loaded the place) was closed again (§0).

The new design, as briefed: the killer card moves to the bottom centre (design box **x 669-1251, y 656-1012** on
1920x1080), no killer avatar, no killer HP bar, and under the card two buttons side by side: **SPAWN** (lime, sub-label
"[SPACE]", countdown digit at its top-right corner) and a new grey **LOBBY** ("[M]").

---

## 0. Source of truth (read this first)

- **Studio could not be reached today.** `list_roblox_studios` returned nothing at 10:51 EDT. The last Studio log
  (`~/Library/Logs/Roblox/0.743.0.7431133_20261020T211441Z_Studio_78fc8_last.log`) ends with Studio closing at
  11:55 UTC (07:55 EDT). I opened the place (`open roblox-studio:1+launchmode:edit+task:EditPlace+placeId:116196356143708+universeId:10768615314`).
  Studio started but failed to load the place: `OpenPlaceFailure / DataModelLoadingFailure`, and every HTTPS call
  failed with `TlsVerificationFail` ("unable to get local issuer certificate"; log `…20261021T145250Z_Studio_512d9_last.log`).
- **Cause: the network intercepts TLS.** `openssl s_client -connect clientsettings.roblox.com:443` shows the issuer
  `O=Fortinet, CN=FG-5KET021900018` (FortiGate SSL inspection). The Roblox Player tray process has logged the same
  failure since 12:58 UTC (`…20261021T120828Z_Player_3b933_last.log`). Studio needs another network, or the
  FortiGate CA trusted by Roblox. I closed the Studio instance I had started. A peer session this morning hit the
  same wall (`reference/final_gameplay_hud/code_map/MAP.md` §"Source of truth").
- **Every fact below comes from the newest local copy of each script**, from the pull/push records under
  `reference/`. Each copy is saved byte for byte in `live/` (table §0.2).
  - Each copy's checksum equals the last pushed or pulled checksum named in its record.
  - Nine of them were also read in Studio on 2026-10-19 by the LobbyHUDNew code map, and match:
    MatchHud 2282628231, SplattedScreenV2 4147041590, EquipViewV3 3546558450, StageMapScreen 1132907470,
    SettingsInkShot 1462347791, KeyBinds 1045084884, MobileController 3178204466, UIController 383128895,
    Remotes 704329971 (`reference/lobby_hud_new/code_map/MAP.md:700-725`).
  - Not seen: edits made in Studio after the last record (matchmaking's final pass, 2026-10-21 04:10 UTC).
  - **Before building, re-check each checksum in Studio** (`(h*31+byte) mod 2^32` over `.Source`).
- The **template trees** (A1) come from the template builder scripts and the 2026-10-18 layout dumps
  (`reference/deathscreen_inkshot/build/template_inkshot.lua`, `template_spawn.lua`, `captures/layout_jready.json`,
  `captures/layout_jwait.json`), not from an inspection today.
- **Specs (G) were not run** (no Studio). The counts given are the last recorded runs.
- Line numbers below are the lines of the files in `live/` (script_read numbering).

### 0.1 Aliases
- `CC` = StarterPlayer.StarterPlayerScripts.Client.Controllers. `SV` = ServerScriptService.Server.Services.
  `RS.` = ReplicatedStorage.Shared. `T.` = ServerStorage.Tests. `ref:` = a file under `reference/`.
- **Client:**
  - `MH` = CC.UIController.MatchHud
  - `SSD` / `SSV1` / `SSV2` = MH.Screens.SplattedScreen (the dispatcher) / SplattedScreenV1 / SplattedScreenV2
  - `GS` = MH.Screens.GameplayScreen; `GHN` = MH.Screens.GameplayHUDNew; `TRY` = GHN.Trythis
  - `KH` = MH.KeyHints; `LL` = MH.Models.LobbyLeave; `RF` = MH.RespawnFlow; `DC` = MH.DeathCam; `PREV` = MH.Preview
  - `UIC` = CC.UIController; `CAT` = UIC.Catalog; `MENUS` = UIC.Menus; `QM` = MENUS.Model.QuitModel
  - `SP` = CC.UiScreens.ScreenPolicy
  - `IC` = CC.InputController; `IP` = IC.InputProcessor; `IB` = IC.InputBindings; `MOB` = CC.MobileController
  - `MAPC` = CC.MapController; `SMS` = MH.Screens.StageMapScreen; `MR` = CC.CameraController.ModeRigs
  - `EC` = CC.EquipController; `EV3` = EC.EquipViewV3; `EMO` = EC.EquipMotion
  - `LC` = CC.LobbyController; `HN` = LC.Screens.LobbyScreen.HudNew; `IR` = LC.InputRouting
  - `MTC` = CC.MatchTripController; `TPS` = Client.UI.TeleportScreen
- **Shared:** `INCFG` = RS.Config.InputConfig; `CAMCFG` = RS.Config.CameraConfig; `KB` = RS.Input.KeyBinds;
  `GLY` = RS.Input.Glyphs; `REM` = RS.Networking.Remotes
- **Server:**
  - `MS` = SV.MatchService; `ENV` = MS.Environment; `LR` = MS.LeaveRules; `MM` = MS.MatchMachine
  - `ROT` = SV.RotationService; `RMACH` = ROT.RotationMachine; `DM` = SV.DamageService.DamageModel
  - `MMS` = SV.MatchmakingService; `MPR` = MMS.MatchPlaceReceiver; `TW` = MMS.TeleportWatch; `TRIP` = MMS.StudioTrip

### 0.2 Saved sources (`reference/deathscreen_final/code_map/live/`), byte length and checksum

| Saved copy | Studio script | Bytes | Checksum | Lines | Local source (`reference/…`) | Last record |
|---|---|---|---|---|---|---|
| `live/SplattedScreen.lua` | `CC.UIController.MatchHud.Screens.SplattedScreen` | 1867 | 490879802 | 45 | `deathscreen_inkshot/build/code/SplattedScreen.lua` | 10-17 push (deathscreen_inkshot/build/CHANGES.md) |
| `live/SplattedScreenV2.lua` | `CC.UIController.MatchHud.Screens.SplattedScreenV2` | 93846 | 4147041590 | 2524 | `deathscreen_inkshot/build/code/SplattedScreenV2.lua` | 10-18 push7 (deathscreen_inkshot/build/CHANGES.md) |
| `live/SplattedScreenV1.lua` | `CC.UIController.MatchHud.Screens.SplattedScreenV1` | 92121 | 1200720383 | 2248 | `deathscreen_inkshot/build/pull/SplattedScreen.lua` | 10-17 rename, source unchanged (deathscreen_inkshot/build/CHANGES.md:45) |
| `live/MatchHud.lua` | `CC.UIController.MatchHud` | 130801 | 2282628231 | 3097 | `gameplay_hud_trythis/build/feed/code/MatchHud.lua` | 10-19 feed push (gameplay_hud_trythis/build/feed/CHANGES.md:88) |
| `live/GameplayScreen.lua` | `CC.UIController.MatchHud.Screens.GameplayScreen` | 228640 | 2929813250 | 5611 | `gameplay_hud_trythis/build/feed/code/GameplayScreen.lua` | 10-19 feed push (gameplay_hud_trythis/build/feed/CHANGES.md:89) |
| `live/GameplayHUDNew.lua` | `CC.UIController.MatchHud.Screens.GameplayHUDNew` | 89897 | 3116460032 | 2487 | `gameplay_hud_trythis/build/weapons/code/GameplayHUDNew.lua` | 10-19 weapons push (gameplay_hud_trythis/build/weapons/CHANGES.md:32) |
| `live/Trythis.lua` | `CC.UIController.MatchHud.Screens.GameplayHUDNew.Trythis` | 67917 | 3424375660 | 1883 | `gameplay_hud_trythis/build/fixes2/code/Trythis.lua` | 10-19 fixes2 push (gameplay_hud_trythis/build/fixes2/CHANGES.md:15) |
| `live/HudKeycaps.lua` | `CC.UIController.MatchHud.HudKeycaps` | 21929 | 2607741112 | 564 | `gameplay_hud_trythis/build/lead/code/HudKeycaps.lua` | 10-19 lead push (gameplay_hud_trythis/build/lead/CHANGES.md:76) |
| `live/KeyHints.lua` | `CC.UIController.MatchHud.KeyHints` | 5197 | 2448401514 | 114 | `deathscreen_inkshot/build/pull/KeyHints.lua` | unchanged since 10-16 (read 10-17, deathscreen_inkshot/build/CHANGES.md:51) |
| `live/LobbyLeave.lua` | `CC.UIController.MatchHud.Models.LobbyLeave` | 6426 | 2138916268 | 166 | `gameplay_new/code_map/src/StarterPlayer__StarterPlayerScripts__Client__Controllers__UIController__MatchHud__Models__LobbyLeave.lua` | 10-11 one-press push (lobby_leave_instant/CHANGES.md), pulled 10-14 |
| `live/RespawnFlow.lua` | `CC.UIController.MatchHud.RespawnFlow` | 10269 | 3658082944 | 301 | `gameplay_new/code_map/src/StarterPlayer__StarterPlayerScripts__Client__Controllers__UIController__MatchHud__RespawnFlow.lua` | 10-11 respawn grace; same sum read 10-17 (deathscreen_inkshot/code_map/MAP.md) |
| `live/DeathCam.lua` | `CC.UIController.MatchHud.DeathCam` | 9319 | 979873056 | 288 | `gameplay_new/code_map/src/StarterPlayer__StarterPlayerScripts__Client__Controllers__UIController__MatchHud__DeathCam.lua` | same sum read 10-17 (deathscreen_inkshot/code_map/MAP.md) |
| `live/Preview.lua` | `CC.UIController.MatchHud.Preview` | 20856 | 684465220 | 544 | `gameplay_hud_trythis/build/feed/before/Preview.lua` | pulled 10-19 (after remove_test_arena 10-18) |
| `live/UIController.lua` | `CC.UIController` | 15336 | 383128895 | 388 | `matchmaking/build/banner/before/UIController.lua` | pulled 10-20 (unchanged by matchmaking) |
| `live/Catalog.lua` | `CC.UIController.Catalog` | 12191 | 3542973649 | 307 | `matchmaking/build/maps/after/StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Catalog.lua` | 10-20 maps push (matchmaking/build/maps/CHANGES.md) |
| `live/ScreenPolicy.lua` | `CC.UiScreens.ScreenPolicy` | 11388 | 1243448429 | 182 | `matchmaking/build/banner/after/ScreenPolicy.lua` | 10-20 banner push (matchmaking/build/banner/CHANGES.md:72) |
| `live/UiScreens.lua` | `CC.UiScreens` | 27824 | 1843097722 | 800 | `matchmaking/build/banner/before/UiScreens.lua` | pulled 10-20 (unchanged by matchmaking) |
| `live/InputConfig.lua` | `ReplicatedStorage.Shared.Config.InputConfig` | 19449 | 3195665017 | 517 | `lobby_camera/code/mirror/ReplicatedStorage.Shared.Config.InputConfig.lua` | 10-16 push (teleport_inkshot/build/camera-input/CHANGES.md), mirrored 10-18 |
| `live/InputController.lua` | `CC.InputController` | 35736 | 3588695793 | 724 | `lobby_camera/code/new/StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.lua` | 10-18 lobby camera push (lobby_camera/CHANGES.md) |
| `live/InputProcessor.lua` | `CC.InputController.InputProcessor` | 35669 | 1902805285 | 935 | `lobby_camera/code/new/StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.InputProcessor.lua` | 10-18 lobby camera push (lobby_camera/CHANGES.md) |
| `live/InputBindings.lua` | `CC.InputController.InputBindings` | 17431 | 646206714 | 443 | `lobby_camera/code/mirror/StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.InputBindings.lua` | 10-16 push, mirrored 10-18 |
| `live/KeyBinds.lua` | `ReplicatedStorage.Shared.Input.KeyBinds` | 29150 | 1045084884 | 864 | `teleport_inkshot/build/camera-input/after/KeyBinds.lua` | 10-16 push (teleport_inkshot/build/camera-input/CHANGES.md:214) |
| `live/KeyBindsController.lua` | `CC.KeyBindsController` | 14287 | 3892378412 | 407 | `gameplay_hud_new/build/input/pull/Client.KeyBindsController.lua` | 10-15 push, pulled 10-16 |
| `live/Glyphs.lua` | `ReplicatedStorage.Shared.Input.Glyphs` | 19920 | 142758916 | 508 | `gameplay_hud_new/build/input/pull/ReplicatedStorage.Shared.Input.Glyphs.lua` | 10-15 push, pulled 10-16 |
| `live/InputRouting.lua` | `CC.LobbyController.InputRouting` | 4197 | 1094005340 | 104 | `matchmaking/build/banner/before/InputRouting.lua` | pulled 10-20 |
| `live/MobileController.lua` | `CC.MobileController` | 44358 | 3178204466 | 1098 | `lobby_camera/code/mirror/StarterPlayer.StarterPlayerScripts.Client.Controllers.MobileController.lua` | mirrored 10-18 |
| `live/MapController.lua` | `CC.MapController` | 71542 | 2380569689 | 1756 | `gameplay_hud_trythis/build/minimap/code/MapController.lua` | 10-19 minimap push (gameplay_hud_trythis/build/minimap/CHANGES.md:44) |
| `live/StageMapScreen.lua` | `CC.UIController.MatchHud.Screens.StageMapScreen` | 45242 | 1132907470 | 1129 | `teleport_inkshot/build/after/StageMapScreen.lua` | 10-16 push (teleport_inkshot/build/CHANGES.md) |
| `live/CameraConfig.lua` | `ReplicatedStorage.Shared.Config.CameraConfig` | 20589 | 740440295 | 398 | `lobby_camera/code/new/ReplicatedStorage.Shared.Config.CameraConfig.lua` | 10-18 lobby camera push (lobby_camera/CHANGES.md:75) |
| `live/ModeRigs.lua` | `CC.CameraController.ModeRigs` | 11062 | 1767821820 | 274 | `lobby_camera/code/mirror/StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.ModeRigs.lua` | mirrored 10-18 (same sum as 10-17) |
| `live/EquipController.lua` | `CC.EquipController` | 54210 | 1326630994 | 1477 | `matchmaking/build/tp/code/EquipController.lua` | 10-20 tp push (matchmaking/build/tp/CHANGES.md:37) |
| `live/EquipViewV3.lua` | `CC.EquipController.EquipViewV3` | 85674 | 3546558450 | 2434 | `matchmaking/build/tp/before/EquipViewV3.lua` | 10-18 arrows push (loadout_select/build/lead/CHANGES.md), pulled 10-20 |
| `live/EquipMotion.lua` | `CC.EquipController.EquipMotion` | 16584 | 498704270 | 397 | `deathscreen_inkshot/build/code/EquipMotion.lua` | 10-17 push Fit 0.82 (deathscreen_inkshot/build/CHANGES.md:48) |
| `live/EquipView.lua` | `CC.EquipController.EquipView` | 2741 | 3582773125 | 67 | `matchmaking/build/tp/before/EquipView.lua` | pulled 10-20 |
| `live/HudNew.lua` | `CC.LobbyController.Screens.LobbyScreen.HudNew` | 70468 | 2225503965 | 1931 | `matchmaking/build/banner/after/HudNew.lua` | 10-20 banner push (matchmaking/build/banner/CHANGES.md:77) |
| `live/LobbyScreen.lua` | `CC.LobbyController.Screens.LobbyScreen` | 27613 | 4005114055 | 727 | `matchmaking/build/banner/before/LobbyScreen.lua` | pulled 10-20 |
| `live/LobbyController.lua` | `CC.LobbyController` | 115583 | 3811192118 | 2965 | `matchmaking/build/banner/after/LobbyController_v3.lua` | 10-21 banner push (matchmaking/build/banner/CHANGES.md:76) |
| `live/MatchService.lua` | `SV.MatchService` | 25192 | 3801256076 | 573 | `matchmaking/build/srv/pull/MatchService.lua` | pulled 10-20 (unchanged by matchmaking) |
| `live/LeaveRules.lua` | `SV.MatchService.LeaveRules` | 3567 | 2430131284 | 89 | `matchmaking/build/srv/pull/LeaveRules.lua` | pulled 10-20 (unchanged since 10-11) |
| `live/MatchMachine.lua` | `SV.MatchService.MatchMachine` | 132203 | 3606091354 | 3514 | `matchmaking/build/srv/pull/MatchMachine.lua` | pulled 10-20 (unchanged by matchmaking) |
| `live/RotationService.lua` | `SV.RotationService` | 39356 | 2919432417 | 970 | `matchmaking/build/srv/after/RotationService.lua` | 10-20 srv push (matchmaking/build/srv/CHANGES.md:283) |
| `live/MatchPlaceReceiver.lua` | `SV.MatchmakingService.MatchPlaceReceiver` | 18503 | 1571158564 | 478 | `matchmaking/build/srv/after/MatchPlaceReceiver.lua` | 10-20 srv push §9 (matchmaking/build/srv/CHANGES.md:274) |
| `live/MatchmakingService.lua` | `SV.MatchmakingService` | 60588 | 3962106121 | 1610 | `matchmaking/build/srv/after/MatchmakingService.lua` | 10-21 srv push §11 (matchmaking/build/srv/CHANGES.md) |
| `live/StudioTrip.lua` | `SV.MatchmakingService.StudioTrip` | 12209 | 1254723291 | 317 | `matchmaking/build/srv/after/StudioTrip.lua` | 10-21 srv push §11 |
| `live/TeleportWatch.lua` | `SV.MatchmakingService.TeleportWatch` | 11339 | 1961897988 | 309 | `matchmaking/build/srv/after/TeleportWatch.lua` | 10-20 srv push §5 |
| `live/MatchTripController.lua` | `CC.MatchTripController` | 33793 | 1539397120 | 946 | `matchmaking/build/tp/code/MatchTripController.lua` | 10-21 tp push (matchmaking/build/tp/CHANGES.md:39) |
| `live/TeleportScreen.lua` | `Client.UI.TeleportScreen` | 23062 | 3543787660 | 672 | `matchmaking/build/tp/code/TeleportScreen.lua` | 10-21 tp push (matchmaking/build/tp/CHANGES.md:38) |
| `live/SettingsInkShot.lua` | `CC.UIController.Menus.Screens.SettingsInkShot` | 75788 | 1462347791 | 2257 | `settings_inkshot/build/code/new/SettingsInkShot.lua` | 10-15 push (settings_inkshot/build/coordinator/CHANGES.md) |
| `live/SplattedScreen.spec.lua` | `ServerStorage.Tests.Hud.SplattedScreen.spec` | 49905 | 423710034 | 1048 | `deathscreen_inkshot/build/code/specs/SplattedScreen.spec.lua` | 10-17 push (deathscreen_inkshot/build/CHANGES.md:70) |
| `live/SplattedScreenV2.spec.lua` | `ServerStorage.Tests.Hud.SplattedScreenV2.spec` | 28793 | 245641894 | 632 | `deathscreen_inkshot/build/code/specs/SplattedScreenV2.spec.lua` | 10-18 push (deathscreen_inkshot/build/CHANGES.md:149) |
| `live/RespawnGrace.spec.lua` | `ServerStorage.Tests.Hud.RespawnGrace.spec` | 11978 | 3511338013 | 299 | `deathscreen_inkshot/build/code/specs/RespawnGrace.spec.lua` | 10-17 push (deathscreen_inkshot/build/CHANGES.md:71) |
| `live/DeathFlow.spec.lua` | `ServerStorage.Tests.Hud.DeathFlow.spec` | 34113 | 3840265661 | 885 | `deathscreen_inkshot/build/pull/DeathFlow.spec.lua` | pulled 10-17 |
| `live/QuitModel.lua` | `CC.UIController.Menus.Model.QuitModel` | 2881 | 1960768730 | 71 | `settings_inkshot/build/code/mirror/StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.QuitModel.lua` | mirrored 10-15 (lobby_button 10-11) |
| `live/Remotes.lua` | `ReplicatedStorage.Shared.Networking.Remotes` | 13877 | 704329971 | 150 | `matchmaking/build/srv/pull/Remotes.lua` | pulled 10-20 |
| `live/MatchService.Environment.lua` | `SV.MatchService.Environment` | 13877 | 641126319 | 366 | `teleport_inkshot/build/incombat/before/MatchService.Environment.ref.lua` | read 10-16 (unchanged since 10-12) |
| `live/RotationMachine.lua` | `SV.RotationService.RotationMachine` | 67118 | 923290748 | 1727 | `matchmaking/build/srv/pull/RotationMachine.lua` | pulled 10-20 (unchanged by matchmaking) |
| `live/Menus.lua` | `CC.UIController.Menus` | 65767 | 2688741807 | 1956 | `matchmaking/build/banner/after/Menus.lua` | 10-20 banner push |
| `live/DeathCamRig.spec.lua` | `ServerStorage.Tests.InputCamera.DeathCamRig.spec` | 10056 | 1764021592 | 201 | `settings_inkshot/build/code/mirror/ServerStorage.Tests.InputCamera.DeathCamRig.spec.lua` | mirrored 10-15 |
| `live/DamageModel.lua` | `SV.DamageService.DamageModel` | 41324 | 637474744 | 1039 | `teleport_inkshot/build/incombat/after/DamageModel.lua` | 10-16 push (same sum read 10-17) |

---

## A. Today's death screen

### A1. Template `StarterGui.UI.SplattedScreen` (InkShot design, "Jelly" SPAWN)
- **Gui:**
  - ScreenGui, `Enabled = false`, `IgnoreGuiInset = true`, `ScreenInsets = None`, `ZIndexBehavior = Sibling`,
    `DisplayOrder = 0`, `ResetOnSpawn = false` (`ref:deathscreen_inkshot/build/template_inkshot.lua:71-78`; the spec
    pins Enabled / IgnoreGuiInset / ScreenInsets: `T.Hud.SplattedScreenV2.spec:250-252`).
  - UiScreens gives the bound clone **DisplayOrder 22** (Overlay 22 + Order 0: `SP:74,92`).
- **Gui attributes:**
  - `Layout = "InkShot"`, `FullMotion = true` (`template_inkshot.lua:78-79`; spec `:246-247`);
  - `DesignWidth = 1920`, `DesignHeight = 1080` (spec `:248-249`);
  - `Figma` = `FigmaNode` = "Splatoon UI › InkShot › DeathScreen (1025:583)", `Note` (`template_inkshot.lua:80-82`);
  - **`Spawn = "Lobby"`** (`ref:deathscreen_inkshot/build/spawn_swap/redo_lobby_spawn.lua:11-13`).
  - No `MotionStyle`, so the motion is "Splat" (`SSV2:1290`).
- **Tree.** Boxes are design px on 1920x1080, from the 2026-10-18 dump `captures/layout_jready.json` (1464x640
  viewport, 16:9 board at x 163-1301; scale 1.687).

| Part | Class | Box (design px) | Notes |
|---|---|---|---|
| `Scaler` | LocalScript | — | the import's scaler; UiScreens strips it from the clone (deathscreen_inkshot/code_map/MAP.md A1) |
| `Screen` | Frame | full screen | |
| `Screen.Border` | Frame | full screen, Z0 | today's tiles + `Drips` (cut-out drips), cloned unchanged from the old Deathscreen (`template_inkshot.lua:88-92`); attr `BaseShade` |
| `Screen.Board` | Frame | centred 16:9, ZIndex 5 | UIAspectRatioConstraint 1.778 FitWithinMaxSize (`ref:deathscreen_inkshot_figma_export/README.md`); `template_inkshot.lua:92` |
| `Board.SplatCard` | Frame | **x 1035-1856, y 578-989** (821x411) | attrs `DesignW 821`, `DesignH 411` (`template_inkshot.lua:93-94`) |
| `.Splat` (+`Shine`), `.SplatOutline` | ImageLabel | x 1194-1671, y 586-861 | white tint art, `InkTint`; Shine `NoTint` (`template_inkshot.lua:97-110`) |
| `.LeftGloss` / `.BottomGloss` / `.TopGloss` | ImageLabel | small, inside the splat | rotations -81 / 62 / 144 |
| `.Droplet` (+`Shine`) | ImageLabel | x 1211-1240, y 769-799 | `InkTint`; its art feeds the border's falling drops (`SSV2:1149`) |
| `.SplattedBy` > `Pill` > `Outline`, `Label` "SPLATTED BY" | Frame / TextLabel | x 1277-1586, y 571-673, rot -5 | |
| `.KillerName` > `Shadow`, `Text` | Frame / TextLabels | x 1283-1583, y 676-734, rot -6 | name written into both (`SSV2:1478`) |
| `.WeaponLine` | TextLabel | x 1290-1590, y 738-766, rot -6 | "Splatted by …"; UIStroke 2 #0A0712 at 0.45 (`template_inkshot.lua:177-184`) |
| `.KillerGun` > `Render`, `Glint` (UIGradient) | Frame / ImageLabels | x 1569-1856, y 578-868 | `template_inkshot.lua:141-175` |
| `.AvatarWell` > `AvatarClip` (CanvasGroup) > `Avatar`, `Glyph`, `Photo`; `KillerDown` | Frame | x 1035-1185, y 648-798 | `KillerDown` = red FredokaOne "X", Z10, hidden, UIStroke 5 (`template_inkshot.lua:112-139`) |
| `.KillerHealth` > `Track`, `Ghost`, `Fill` > `Flash` | Frames | x 1035-1185, y 810-822 | Fill: UIGradient #DAFA19→#6AF105, UIStroke 1.5 (`template_inkshot.lua:186-211`) |
| **`.SpawnButton`** | **ImageButton** | **x 1283-1583, y 861-997 (300x136)**, centre (1433.5, 929) | copy of the 10-18 lobby `SpawnBtn`; `AutoButtonColor = false`, `Selectable = false`; attrs `Note`, `From = "StarterGui.UI.LobbyScreen.Screen.SpawnBtn"` (`template_spawn.lua:57-110`) |
| `SpawnButton.Blob` | Frame | x 1286-1581, y 860-998 | `Bubble1-6` (5 and 6 are the lower drops), `Body` (attr `ShineMask`), `Rim`, `Swirls`, `Shine`; **each has a `Grey` child** (`template_spawn.lua:93-108`) |
| `SpawnButton.Label` > `Shadow`, `Text` | Frame / TextLabels | x 1316-1538, y 900-950 | "SPAWN" (the lobby's `Title`, renamed) |
| `SpawnButton.KeyCap` > `Key` | Frame / TextLabel | x 1252-1333, y 918-961, rot -8, hidden | the lobby's `Keycap` at Position (0.03, 0.58), Z5, text "SPACE" (`template_spawn.lua:79-86`) |
| `SpawnButton.Seconds` | TextLabel | x 1535-1607, y 850-917, Z4 | the countdown digit at the top right (`template_spawn.lua:88-91`) |

- **The jelly's art is the old LobyHUD art.** Body 92518904166128, Rim 75464132957331, Swirls 122772327467409,
  Shine 129023299284801, bubbles 95950604624316 / 131905133463707 / 71179381063233 / 102322346817630
  (`captures/layout_jready.json`). Its Grey copies are listed at `template_spawn.lua:25-36`.
- **Runtime parts the binder adds** (none are in the template):
  - `Screen.FloodTop / FloodBottom / FloodLeft / FloodRight` (`SSV2:1159-1171`);
  - `Screen.InkHit` (Z1000) and the `InkFx` droplet layer (`SSV2:1294-1313`);
  - `Blob.Drop1-4` (`SSV2:1251-1267`);
  - UIScales: `FloodScale` on Border, `EnterScale` on each card child except SpawnButton, `StampScale` on Label
    and KillerDown, `BumpScale` on Seconds, `PopScale` on KeyCap (`SSV2:1191,1277,1320,1347,1365,1368`);
  - `UiFxShine` on Body (`SSV2:2223-2230`).
- **Parked alternatives in `StarterGui.UI.Drafts`** (`ref:deathscreen_inkshot/build/CHANGES.md:8-11,105-108,163-168`):
  - `SplattedScreen_InkShotFigmaSpawn`: the same card with the Figma SPAWN face, gui `Spawn = "Figma"`, still bound
    by V2 in "Face" mode (spec `T.Hud.SplattedScreenV2.spec:459-480`);
  - `SplattedScreen_Deathscreen`: the pre-InkShot card, bound by V1 (the full rollback);
  - `SplattedScreen_Group310`, `SplattedScreen_PreGoo`, `SplattedScreen_InkShotImport`.
- **The new box vs today's card.** Today's card is at the bottom right (x 1035-1856, y 578-989). The new group
  (x 669-1251, y 656-1012) is about 75 px lower at the bottom and centred on x 960.

### A2. Dispatcher and binder: versions, and anything changed since 2026-10-18
- **Dispatcher `SSD`** (1867 bytes / **490879802**, equal to the last-known value):
  - `Dispatcher.new` binds **V2 when `V2.supports(gui)`**, else V1 (`SSD:37-42`).
  - `__index = V1` keeps every pure V1 function reachable (`SSD:27`); `designOf` is at `SSD:33-35`.
- **`SSV2.supports(gui)`** = gui attribute `Layout == "InkShot"` and a `SplatCard` (found recursively under `Screen`)
  holding a `SpawnButton` (`SSV2:559-566`).
- **`SSV2`** (93846 bytes / **4147041590**, equal to the last-known value):
  - 2026-10-17 74138 / 1554279036, then 2026-10-18 93846 / 4147041590 (Jelly mode)
    (`ref:deathscreen_inkshot/build/CHANGES.md:44,140`).
  - Read again in Studio on 2026-10-19 with the same checksum (`ref:lobby_hud_new/code_map/MAP.md:717`).
- **`SSV1`** (92121 / 1200720383) is the pre-2026-10-17 binder, renamed with its source unchanged
  (`ref:deathscreen_inkshot/build/CHANGES.md:45`).
- **Changed since 2026-10-18?** No record after 10-18 touches SSD, SSV1, SSV2, the template, `DC`, `RF`, `KH`, `LR` or
  `MS`. The searched records: trythis lead / feed / arc / minimap / weapons / fixes2, lobby_hud_new, gamemodes,
  pass_quests, remove_test_arena, matchmaking srv / banner / gm / tp / maps.
  - MatchHud changed once since (10-19, the Trythis feed, B1 / B2) without touching the death code
    (`deathInfo` / `KillerHealth` are as on 10-17).
  - Not verifiable today (§0).

### A3. How MatchHud drives it
- **Binding:**
  - `MH:961-1009` waits for UiScreens (`WaitFor(name, 40)`: `MH:797-801`), then calls
    `SplattedScreen.new(host, function() return gui end)`.
  - Late binding: a screen bound after the 40 s wait binds on UiScreens.Bound / Ready, and `catchUpDeath` shows the
    current death (`MH:816-834,1743-1752`).
- **Host:**
  - `LocalColor` (`MH:963-966`).
  - **`RequestRespawnNow`** (`MH:967-975`): calls `options.OnRespawnNow` (live only) and starts the respawn cover
    `RF:Cover("RespawnNow")`.
    - `UIC:158-167` defines OnRespawnNow: `EquipController:BeforeRespawnNow()`, then
      `Net.Client.Fire("RequestRespawnNow", {})`.
  - **`SetShown(shown, instant)`** (`MH:976-989`): remembers `_splatWanted`. While the stage map is open it only
    marks `_splatMapHidden`; otherwise `ui:Show(SplattedScreen, {Transition = "None"})` /
    `ui:Hide(…, "None" if instant else "Fade")`.
  - `IsHudVisible` = `_hudAllowed` (`MH:990-993`).
  - `CanRespawn` = `RF:CanRespawnNow()` (`MH:994-996`).
  - **`KillerHealth(id)`** (`MH:997-1005`): returns `{HP, MaxHP, Alive, Present}` from `store:Get(id)`, or nil.
- **Show / Update / Hide:**
  - `showDeath` (`MH:1674-1703`) on the viewer's splat: `Show(info, now)` for a fresh death, `Update(info)` when the
    elimination message comes after the record. It also starts the death cam `DC:Start(spot, killerId, localId)`
    (live source only, `MH:1697-1702`).
  - `stepDeath` (`MH:2370-2404`) re-runs `Update` when the record's RespawnAt changes (`MH:2399-2403`).
  - It calls `endDeath` when the viewer is no longer deployed or the phase is not live (`MH:2383-2386`).
    `endDeath` = `RF:Abort`, `Hide()`, `DC:Stop(false)` (`MH:1706-1717`).
  - The respawn swap `_swapToRound` (`MH:1723-1739`) = `Hide(true)` + `DC:Stop(true)` under the cover.
  - Every frame: `splatted:Step(frame)` (`MH:2780-2783`; frame = {Now, ServerNow, Dt, Device, Camera},
    `MH:2615-2621`).
- **Jump = respawn now.**
  - `INCFG:120-126` binds Jump to Space and ButtonA. `IC:220-221` fires `JumpPressed`.
  - `UIC:193-203` skips it when `EquipController:BlocksJump()` (a pad with the selection inside the Equip frame,
    `EC:1388-1398`), else calls `hud:TryRespawnNow()`.
  - `MH.TryRespawnNow` (`MH:2890-2897`) needs `_hudAllowed` and `RF:CanRespawnNow()` (phase Dead), then calls
    `SSV2:TryRespawnNow` (`SSV2:1795-1821`). That needs state Ready, no request in the last 2 s
    (`PENDING_TIMEOUT`, `SSV2:108`), `host.RequestRespawnNow` and `host.CanRespawn()`.
  - The Equip frame's pad X calls `EquipController.RespawnNow` = `hud:TryRespawnNow` (`UIC:205-207`, `EC:563-575`).
- **Key caps.**
  - On every device change, and when `KeyBinds.Changed` resets `_keysDevice` (`MH:1306-1312`), MatchHud calls
    `SetRespawnKey(KeyHints.text("Jump", device))` and `SetHintKey(GameplayScreen.mapKeyText(device))`
    (`MH:2566-2571`).
  - V2: `SetHintKey` only stores the key (`SSV2:1767-1769`, D9: no hint). `SetRespawnKey` writes `KeyCap.Key`
    and widens the cap x1.9 for keys longer than 2 characters (`SSV2:1771-1792`).
  - The start value is `Catalog.key("KeyboardMouse", "Jump")` (`SSV2:1685`).
- **DeathInfo** (`MH.deathInfo`, `MH:1604-1643`; type `SSV2:73-86`):

  | Field | Source |
  |---|---|
  | KillerName | `event.KillerName`, else `store:Name(killerId)`; only when the killer is not the viewer (`MH:1611-1614`) |
  | KillerUserId | killer's AvatarUserId > 0, else UserId > 0, else nil (`MH:1616-1618`) |
  | KillerSkin | `killerSkinOf` (`MH:1587-1602`): the killer's slot holding the killing item (SubWeaponId for a Bomb) |
  | Color | `store:InkColor(killerId)`, else the other team's colour (`MH:1622-1628`) |
  | WeaponId / SubWeaponId / SpecialId / SourceKind | the elimination event |
  | RespawnAt / ReadyAt | the viewer's record `RespawnAt` / `RespawnReadyAt` (`MH:1636-1637`) |
  | DiedAt | `event.ServerTime`, else `GetServerTimeNow` (`MH:1638`) |
  | KillerId | only when KillerName is set (`MH:1640`); V2 uses it only for the HP bar (`SSV2:1470`) |

- **splatGate.**
  - `MH.splatGate(asked, hiddenByMap, mapOpen)` (`MH:2231-2241`) and `stepSplatGate` (`MH:2315-2331`): the death
    screen **fades out while the stage map is open** and fades back when it closes.
  - Called right after `applyScreens` every frame (`MH:2607-2610`). Pinned by `T.Hud.DeathFlow.spec`
    (deathscreen_inkshot/code_map/MAP.md H2: `:581-600`).
- **Screen policy while splatted.** `MH.wanted` (`MH:2122-2156`) puts `hud = allowed and splatted ~= true`
  (`MH:2133`), so **GameplayHUDScreen and CombatTextScreen hide** while RespawnFlow hides the HUD.
  - StageMapScreen = `allowed and mapHeld`: the map can still open while splatted.
  - The Tab board = `allowed and boardHeld and not mapHeld` (`MH:2152-2154`).
- **DisplayOrder:** SplattedScreen `{Layer "Overlay", Order 0, Transition "Fade", FreeCursor true}` → **22**
  (`SP:74,92`). Neighbours:

  | Screen | DisplayOrder | Source |
  |---|---|---|
  | StageMapScreen | 23 | `SP:93` |
  | LeaderboardQuestsScreen | 24 | `SP:95` |
  | EquipScreen | 53 | `SP:127`, Popup 46 + 7 |
  | MatchmakingScreen | 54 | `SP:123` |
  | QuestCompletedScreen | 55 | `SP:119` |
  | SettingsScreen | 57 | `SP:117` |
  | InkSplatterScreen | 70 | `SP:128` |

- **Inspect:** `MH:Inspect().Splatted = {Showing, Headline, View = SSV2:Inspect()}` (`MH:2985`). The V2 fields are
  listed at `SSV2:449-478`: Count, CountPhase, ButtonText, ButtonFace, Gun, Health, KeyCap, Shine, Jelly…
- **Timing in TDM / CTF** (from deathscreen_inkshot/code_map/MAP.md D1-D4, read 2026-10-17, not re-read today):
  - ready at splat + 5 s; automatic respawn at ready + `AutoGrace` 5 s;
  - the timer's cover starts 1.4 s before RespawnAt (SplatWipe.CoverLead).
  - SSV2's corner number counts to the ready time in white, then to the automatic spawn in lime (`SSV2:574-590`,
    `2254-2290`; lime = (201,255,59), `SSV2:141`).

### A4. What exists only for the avatar well and the HP bar (unused if they go)
- **Template parts:**
  - `SplatCard.AvatarWell` with `AvatarClip.Photo` / `Glyph` / `Avatar`, and `AvatarWell.KillerDown`
    (`template_inkshot.lua:112-139`);
  - `SplatCard.KillerHealth` with `Track` / `Ghost` / `Fill` / `Fill.Flash` (`template_inkshot.lua:186-211`).
- **SSV2 code** (only these parts use it):
  - `KillerHealth` type and `host.KillerHealth` (`SSV2:60-70`); `DeathInfo.KillerId` (`:84`) and `KillerUserId` (`:83`);
  - `CARD_ROLES` AvatarWell = "Avatar", KillerHealth = "Health" (`:119,122`); `ENTER.Health` (`:125`);
  - `HEALTH_*`, `DOWN_*`, `HP_LIME`, `HP_RED` (`:132-136,297-298`); `healthFraction` (`:632-641`);
  - build: well, clip, KillerDown, health, fill, Ghost, Flash, `DownScale` (`:1205-1214,1344-1357`);
  - applyInfo: the headshot (`rbxthumb AvatarHeadShot`, `:1490-1501`) and the bar's visibility (`:1507-1509`);
  - Show resets `Down` / Photo (`:1727-1731`);
  - `stepHealth` (`:2312-2411`: live HP, drain, ghost, low pulse, the grey photo, the X stamp), called from Step
    (`:2494`); `resetDeath` HP fields (`:1614-1622`); Inspect `Avatar` / `Health` (`:1848,1859-1866`);
  - roleMotion "Health" (`:1920-1924`).
- **MatchHud:** the host's `KillerHealth` (`MH:997-1005`), and in `deathInfo` the `KillerUserId` lookup
  (`MH:1615-1618`) and `KillerId` (`MH:1640`). `killerSkinOf` is still needed for the gun picture.
- **Preview:** the Death scene's killer #4 has slots, a skin and HP 118 for the bar (`PREV:188-200`).
- **Specs** that require these parts: `T.Hud.SplattedScreenV2.spec:265-267` (template paths `AvatarWell.*`,
  `KillerHealth.*`), `:316` (headshot url), `:493-532` (the HP bar and the X), `:567` (Glyph).
- **Kept by the new design** (only the avatar and the HP bar go):
  - KillerName, SplattedBy, the splat art, Droplet (the border's falling drops need its art, `SSV2:1149`);
  - KillerGun / WeaponLine, only if the plan keeps them.

---

## B. The LOBBY action

### B1. Today's "Lobby [L]" in the match HUD
- **Where the button is:**
  - **Trythis HUD (live):** the key hint `StarterGui.UI.GameplayHUDScreen.Screen.KeyBar.LobbyBtn` (ImageButton:
    `Label`, `Keycap` > `Key`).
    - Template: `ref:gameplay_hud_trythis/build/lead/template_trythis.lua:347-400`. The bar runs along y 1029-1060
      from the right edge (x 1883); Lobby is the rightmost hint; `Fold = true`.
    - Bound by `TRY` (`TRY:902-913`). A click calls `ctx.Act("Lobby")` (`TRY:1800-1801`) → `MH.hudNewActions`
      `actions.Lobby = self:PressLobby()` (`MH:783-788`).
    - Its look follows `info.LobbyTone`: it pops on Busy and shakes red on Refused (`TRY:1671-1687`; MatchHud
      passes `LobbyText` / `LobbyTone`, `MH:2652-2661`).
  - **Older templates:** the row `GameplayHUDScreen.Screen.Controls.LobbyKey` (`Keycap`, `Label`) in GameplayScreen
    (`GS:997-999`), drawn by `GS:SetLobby(text, tone)` (`GS:3398`), visible only when
    `KeyHints.text("Lobby", device) ~= ""` (`GS:3846`); its click goes through `options.Lobby` (`MH:865-868`).
- **The key:**
  - `MH:_hookLobbyKey` (`MH:1292-1314`, hooked at `MH:591`) reads UserInputService.InputBegan:
    `KeyBinds.Matches("Lobby", input)`, not `processed`, no TextBox focused, live source → `self:PressLobby()`.
  - L by default: KeyBinds row `{Id = "Lobby", Hud = {"L"}}` (`KB:289`).
- **What it sends.** `MH.PressLobby` (`MH:1456-1486`):
  1. Returns false unless `self._wanted[GameplayHUDScreen] == true` and the stage map is not wanted (`MH:1457-1459`).
  2. `matchId` = the ReplicatedStorage MatchId attribute.
  3. `LobbyLeave:Press(now, matchId, phase)`: one press sends at once, no confirm (`LL:78-102`).
     - It refuses "NoMatch" outside Loading / Intro / Playing / FinalPhase (`QM:22-23,63-68`), and "RateLimited"
       when the client copy of the remote's token bucket is empty (Burst 2, 0.2/s: `LL:52-58,89-93`;
       `REM:79`).
  4. Confirm cue, then `Net.Fire("RequestLeaveMatch", {MatchId})` (`MH:1475-1484`).
- **The answer:**
  - `Notify {Kind = "LeftMatch", Data = {MatchId, Ok, Reason}}` → `LobbyLeave:Reply` (`MH:1974-1986`).
  - The row reads "Leaving..." (Busy) while Sending / Left, "In combat" / "Wait a sec" / "Can't now" (Refused, for
    2 s), else "Lobby" (`LL:137-147`, `RefusedHold = 2`, `LL:49`).
  - No answer within `QuitModel.Timeout` 6 s → "Timeout" (`LL:119-126`, `QM:19`).
- **Server.** The remote is `RequestLeaveMatch = c2s("LeaveMatchRequest", "MatchService", 2, 0.2, …)` (`REM:79`).
  1. `MS:171-178`: validator `LeaveRules.validateRequest` (`LR:35-37`), handler `MS:HandleLeaveRequest`
     (`MS:349-370`).
  2. → `MS:LeaveMatch` (`MS:328-337`) → `MM.LeaveMatch` (`MM:2726-2767`).
  3. `LeaveRules.check(phase, currentMatchId, requested, combatantId, isParticipant, policy.AllowQuit,
     self:_inCombat(id))` (`LR:47-78`). The refusals, in order: QuitDisabled, MatchOver, NoMatch, WrongMatch,
     NoCombatant, NotParticipant, **InCombat (last)**.
  4. On success:
     - mode `OnPlayerLeft`; the combatant leaves the roster and is `Departed` and `Benched`; its loadout is restored;
     - `env.Bench(id)`; `ParticipantLeft` fires with Reason "Quit" (`MM:2741-2766`).
- **The InCombat lock:**
  - **Policy:** the rotation's `QuitCombatLock = QUIT_COMBAT_LOCK = 5` s and `AllowQuit = true` (`ROT:155-176`),
    applied only while the rotation runs (`SetRotationPolicy(true)` in `RMACH.Enable`, `RMACH:575`; false at
    `RMACH:625`; `ROT:306-308`).
  - **The check:** `MM._inCombat` (`MM:2769-2780`) = `env.SecondsSinceDamage(id) < lock`. No lock (nil or 0) or no
    hook means not in combat.
  - **What sets it:** `ENV:117-142,290-294`. Each `DamageService.Damaged` with `result.Applied > 0` stores
    `hurtAt[victim] = os.clock()`. **Only a respawn (`RespawnService.Respawned`) or the combatant's removal clears
    it, not a death.**
  - **Being splatted counts as in combat.** A weapon / bomb / special splat goes through `ApplyDamage`, which fires
    `Damaged` with Applied > 0 for the killing hit (`DM:693-712`). So in a rotation round **the leave is refused
    "InCombat" for 5 s after the killing hit, even while dead**.
  - `DM.Kill` (sea, kill volumes, mode rules, admin) fires no `Damaged` (`DM:862-891`). After such a death only the
    last real hit counts.
  - Being dead does not block the leave by itself: LeaveRules never looks at Alive. `ENV.Bench` is written for "a
    dead player quit": `RespawnService:SetHeld` cancels the pending respawn, then the character is despawned
    (`ENV:278-289`).
- **Another, separate "InCombat"**: the record attribute `InCombat` (`Keys.CombatantAttributes.InCombat`, written by
  DamageModel's CombatWindow: 4 s, dealt or took, **cleared on a splat**; `ref:teleport_inkshot/build/incombat/CHANGES.md:5-28`).
  The Super Jump pins use it; the quit lock does not.
- **"QUIT MATCH":**
  - The old pause overlay's QUIT MATCH (`MENUS.quitMatch`, `MENUS:534-552`, `app.QuitMatch` `:770-771`) is
    unreachable in the live game.
  - `Menus` runs in settings-only mode when `RotationConfig.Enabled` (`MENUS:28-34,833`): only the Settings panel
    opens (`MENUS:296-322`), and it ignores the LeftMatch answer (`MENUS:511-517`).
  - The InkShot Settings panel has no quit button (no match for quit / leave in `SettingsInkShot.lua`).
  - So the **Lobby key / hint is the only way out of a round** today.
- **One press** since 2026-10-11 (`LL:6-14`; `MH:72-77,1449-1455`).

### B2. While splatted: is the Lobby button there? Does L work?
- **The HUD is hidden while splatted** (`MH:2133`), so the KeyBar.LobbyBtn and the Controls row are not on screen.
- **L does nothing while dead.** The key handler calls `PressLobby`, which returns false at `MH:1457` because the
  gameplay HUD is not wanted. No request, no sound, no row change. The row's model resets when the HUD goes
  (`MH:2624-2629`) unless a request is out.
- The server would accept a leave from a dead player once out of the 5 s lock (B1). Only the client blocks it.
- **What a leave does to the death flow.** The player becomes not deployed (rotation) or is teleported (match
  server). `MH.stepDeath` then calls `endDeath` (`MH:2383-2386`): RespawnFlow aborts, the death screen hides, the
  death cam stops.

### B3. What the server does after the leave
- **Rotation rounds (lobby servers):**
  - `ParticipantLeft` → `RMACH.HandleParticipantLeft` (`RMACH:1640-1652`): `Deployed = false`, the rotation state is
    resent, and the player stays on the same server.
  - The client sees `Deployed` change (`LC:2736-2738`, `LC:1072-1095`) and the lobby comes back. There is no
    teleport and no arrival screen.
  - A later deploy into the same match re-adds the player: `Benched[id] = nil` (`MM:2582`); "a deploy brings them back
    with their stats" (`ROT:160-161`).
- **Matchmade matches (reserved servers, since 2026-10-20):**
  - The rotation never runs on a match server (`ROT:126-128`), so **no roster policy is set: AllowQuit nil, no
    QuitCombatLock**. A quit is accepted at once, even right after the splat (`MM:2771-2779`, `LR:56`).
  - `MPR.HandleParticipantLeft` (`MPR:416-427`) → `sendToLobby({player}, {Kind = "Return", FromMatchId,
    Reason = "Quit"})` (`MPR:205-232`).
  - → `MMS` `SendToLobby` = `TeleportWatch:Send({Kind = "ToLobby", Players, PlaceId = Deployment.GetLobbyPlaceId(),
    Data})` (`MMS:1000-1005`; port hook `MMS:1025-1029`).
  - The lobby place is this same place (`Places = "Same"`), so the player is teleported to a public lobby server.
  - TeleportWatch retries ToLobby every 5 s and kicks with "Please rejoin INKSHOT…" after 60 s (`TW:18-19,92-93`).
  - In Studio, `TRIP` handles a QUIT (the last human out ends the trip) (`ref:matchmaking/build/srv/CHANGES.md` §10).
- **Confirmation UI:** none, anywhere (one press).
- **Rewards:**
  - QUIT counts as leaving: "no results entry = no rewards" (`MS:17-21,320-327`).
  - "QUIT MATCH quitters still get none (Chat 27B: no rewards for them)" (`MM:1886-1890`): no results row, so no
    end-of-round XP or coins for that match.
  - In a rotation round, redeploying into the same match puts the player back on the roster with their stats.
- **Client on a match server:**
  - `MTC` prepares the trip back's travel picture at the arrival ("since a QUIT or an aborted match teleports at
    once", `MTC:243-252`), using `TPS.Prepare` / `TeleportService:SetTeleportGui`.
  - "RETURNING TO LOBBY" (`TPS:557`).
  - On the lobby server, `ReplicatedFirst.LoadingBoot` reads TeleportData `Kind = "Return"` → the LoadingScreen V2
    "Return" variant (`ref:matchmaking/build/tp/CHANGES.md:12-14`). The lobby then plays its full opening at that
    screen's reveal (`LC:2797-2831`).

### B4. Gamepad and touch for Lobby today
- **Gamepad: none.**
  - `KeyHints` FALLBACK `Lobby = {KeyboardMouse = "L", Gamepad = ""}`: "keyboard only: every pad button is taken"
    (`KH:45-47`).
  - On a pad the Trythis hints with `Fold` (Lobby, Leaderboard) fold away (`TRY:1696`; template `Fold = true`).
  - KeyBinds rebinding is keyboard and mouse only (`ref:settings_inkshot/build/rebind/CHANGES.md:4,49`).
- **Touch: none confirmed.**
  - `KH.text` returns "" on Touch (`KH:89-92`), so GS hides the Controls row (`GS:3846`).
  - Memory 2026-10-11: "Touch has no Lobby button".
  - The Trythis `KeyBar.LobbyBtn` is an ImageButton that TRY does not hide on Touch. Whether the touch layout hides
    the KeyBar is unverified (Open question 9).
  - Everything above is moot while splatted: the HUD is hidden (B2).

---

## C. Keys

### C1. M = the Super Jump map
- **Binding:** `INCFG:152-163`. Map is a Hold action, keys `{M}`, pad `{ButtonSelect}` (Xbox VIEW, PlayStation
  TOUCHPAD), `TapLatch = 0.3` unless the InputConfig attribute `MapLatch = false` (`INCFG:43-46,77`).
- **Tap-latch / hold-peek** (`IP:45-50,180-217`, `IB:261`):
  - a key or pad press shorter than 0.3 s latches the map open; a longer hold peeks (the release closes it);
  - a press while latched closes it;
  - menus, locked phases, `ReleaseAll` or `Unlatch` clear the latch;
  - the touch MAP target toggles its own virtual source;
  - a latched map keeps the input context "Map" (`IP:195`).
- **Opening:** MapController opens while `InputController:IsDown("Map")` (`MAPC:6-8,714`). MatchHud shows
  StageMapScreen when `allowed and mapHeld` (`MH:2138`, `mapHeld` `MH:2187-2197`).
- **While splatted:**
  - The map opens (the Map context keeps Jump on: `INCFG:391-409`).
  - The death screen fades out while it is open and back when it closes (`MH:2231-2241,2315-2331`; host `SetShown`
    `MH:979-982`).
  - Picking a teammate while splatted is a respawn plan: Super Jump at the respawn
    (`MAPC:14-21`, server `RespawnRules.SuperJumpOnRespawn`).
  - The stage map counts "Respawn in N", then "Auto respawn in N" (`SMS:379-391,973-978`).
  - Damage closes the open map only while alive (`MAPC:725-735`).
  - The Equip frame hides while the map shows (`EC:995`).
- **The "Hold … to plan a Super Jump" history:**
  - V1's template `Screen.SuperJumpHint` and its code-built fallback read "Hold [key] to plan a Super Jump", or "Tap"
    with "MAP" on touch (`SSV1:28,43,887,901,1806-1819`).
  - The key was TAB until 2026-10-10. Tab now holds the leaderboard and Map is M only (`INCFG:155-157`).
    `GS.mapKeyText` returns "TAB" only while Tab is bound to Map (`GS:604-625`).
  - The InkShot V2 dropped the hint (D9): `SetHintKey` stores the key and draws nothing (`SSV2:31,1766-1769`).
  - Since 2026-10-16 M is a tap-latch (`INCFG:43-46`); "hold to plan" is no longer the only way.
- **Conflict with the new design.** The brief puts **"[M]" on LOBBY**, but today M = Map / Super Jump planning
  (`INCFG:155`, `KB:287`) and L = Lobby (`KB:289`).
  - KeyBinds' clash rule: "a key belongs to one action". Giving M to Lobby moves it off Map
    (`ref:settings_inkshot/build/rebind/CHANGES.md:65-72`).
  - Lobby is not an InputConfig action. MatchHud reads it from UserInputService (`MH:1292-1303`), so an M press
    would reach both Map (ContextActionService at priority 3000, `INCFG` ActionPriority) and a Lobby handler.

### C2. L = Lobby
- **Binding:** KeyBinds row `{Id = "Lobby", Label = "Lobby", Group = "INTERFACE", Hud = {"L"}}` (`KB:289`).
  - Matched by `KB.Matches("Lobby", input)` (`KB:791-799`) in `MH:_hookLobbyKey` (`MH:1292-1303`).
  - `KB.IsHeld` (`KB:801-820`) is used by Trythis for the held look (`TRY:1609-1639`).
- Keyboard only (B4). Today it does nothing while splatted (B2).

### C3. Space / Jump = respawn now while splatted
- Jump `{Space}`, pad `{ButtonA}` (`INCFG:120-126`); it is active in the Gameplay and Map contexts (`INCFG:378`,
  `INCFG:391-409`).
- The chain is in A3: `IC:220-221` → `UIC:193-203` → `MH:2890-2897` → `SSV2:1795-1821`.
- `SpawnButton.Selectable = false`, so on a pad A presses Jump rather than selecting the button (`SSV2:1220`).
- A click or tap on SPAWN goes through `UiFx.Button(...).Activated` → `TryRespawnNow`: the Confirm cue when sent, the
  Error cue while Waiting (`SSV2:1578-1587`).
- In Jelly mode UiFx keeps still and the binder plays the hover / press (`SSV2:1555-1577`).

### C4. Gamepad today
| Action | Pad input | Source |
|---|---|---|
| Map (tap-latch) | ButtonSelect: Xbox "VIEW", PlayStation "TOUCHPAD" | `INCFG:160-162`, `GLY:84,105-106` |
| Respawn now | ButtonA: "A" / "CROSS" | `INCFG:125`, `GLY:72,93` |
| Respawn now from the Equip frame | ButtonX | `EC:563-575` |
| Equip frame: tiles / category | L1 / R1, while it has the selection; A picks (BlocksJump) | `EC:537-540`, `EC:1388-1398` |
| Lobby | none | `KH:45-47` |
| Super Jump pins on the map | d-pad left / up / right = 1-3, down = base | `INCFG:164-245` |

### C5. Rebinding and reading the current key
- **Settings:** the InkShot Settings CONTROLS tab builds its rows from KeyBinds through `KeyBindsController` when
  they exist (`SettingsInkShot.lua:22-23,824-847`). It captures keys with `KeyBindsController:Capture` (`:1284-1300`).
- **Rows:** KeyBinds has 18 rows, among them **Jump (Space)** `KB:273`, **Map (M)** `KB:287`, **Lobby (L)**
  `KB:289`, Leaderboard (Tab) `KB:288` and FreeCursor `KB:290`.
- **Limits:**
  - Keyboard and mouse only; pad buttons are ignored (`ref:settings_inkshot/build/rebind/CHANGES.md:4,49`).
  - Reserved keys: Escape, **K** (Settings), F9-F12, system keys, "/", "\", "]", WASD and the arrows (`KB:122-140`).
- **Key text, exact API.** `KeyHints.text(action, device)`, with device `"KeyboardMouse" | "Gamepad" | "Touch"`
  (`KH:88-111`). It returns "" on touch.

  | Action | Keyboard / mouse | Gamepad |
  |---|---|---|
  | Jump | a rebound key first, through Glyphs (`KB.GlyphInputs`, `GLY:372-380`); default "SPACE" (`GLY:152`) | `CAT.key("Gamepad", "Jump")`: "A" (Xbox) / "CROSS" (PlayStation), pad style detected once (`CAT:268-302`) |
  | Map | same path; default "M" | "VIEW" / "TOUCHPAD" |
  | Lobby | `reboundText("Lobby")` from `KB.Rebound("Lobby")` (`KH:55-77`), else FALLBACK "L" (`KH:47`) | "" |

  - Use `KH.text("Lobby", …)`, not `CAT.key`: `CAT.key` covers only InputConfig actions and returns "" for Lobby
    (its fallback table has no Lobby, `CAT:137-146`).
  - `GameplayScreen.mapKeyText(device)` is the HUD's map-card variant: "TAB" only when Tab is bound to Map
    (`GS:620-625`).
- **Refreshing.**
  - MatchHud rewrites the death screen's keys on a device change and after `KeyBinds.Changed` (`MH:1306-1312,2566-2571`).
  - Today the screen gets only the Jump key (`SetRespawnKey`) and the map key (`SetHintKey`, a no-op in V2).
  - A "[M]" / "[L]" label on LOBBY would need a new host call or a reused `SetHintKey`.
- `LC.InputRouting` is the lobby's router (F / pad X deploy; `spawnPrompt` = "Press F" / "Tap to Spawn",
  `IR:96-102`), not used in a match.

---

## D. The death camera
- **Where:**
  - `DC.Start(spot, killerId, localId)` from `showDeath` (`MH:1697-1702`; `DC:147-178`). It takes the camera only from
    Follow, then sets the spectate target and mode "Spectate".
  - `DC.Step` picks the killer, their last-seen spot or the splat spot, and searches for the killer's root at most
    every 0.25 s (`DC:61,211-255`).
  - `DC.Stop(true)` cuts back under the respawn cover (`DC:261-273`, `MH:1728`).
  - The rig is `MR` (`MR:1-15,164-191`); the numbers live in `CAMCFG.Spectate` (`CAMCFG:195-222`).
- **Numbers:**

  | Setting | Value | Source |
  |---|---|---|
  | HoldTime (on the splat spot) | 0.7 s | `CAMCFG:201` |
  | Swing | 0.65 s + 0.004 s per stud, at most 1.2 s; lost killer 0.9 s | `CAMCFG:203-206` |
  | FollowBoom | 18 studs | `CAMCFG:208` |
  | **FollowPivotHeight** | **2.6 studs above the killer's feet**, comment "their chest sits mid-screen, clear of the death card at the bottom" | `CAMCFG:209-210` |
  | FollowPitch | -15° | `CAMCFG:211` |
  | FollowYawRate / PlanarRate / HeightRate | 3.2 / 20 / 9 | `CAMCFG:212-214` |
  | FollowSnapDistance | 40 | `CAMCFG:215` |
  | Orbit without a killer | radius 20, height 10, 9°/s | `CAMCFG:216-218` |
  | Blends | into Spectate 0.55 s, back to Follow 0.7 s | `CAMCFG:188-190` |
  | FOV kick | `Fov.SpectateKick = -6`, × 0.8 = -4.8° vertical | `CAMCFG:131,144` |

- **Where the killer sits on screen.** The pivot (feet + FollowPivotHeight) is on the optical axis, so it is
  **exactly mid-screen**: `lens = pivot - look × boom`, `LookAt = pivot + look × boom` (`MR:164-191`).
  - Computed for the default FieldOfView setting (82° horizontal → 52.1° vertical, -4.8° kick = 47.3°), an
    unblocked boom of 18 and pitch -15°. Head top taken as 4.0 studs (eyes 3.45: `CAMCFG:306` FirstPerson.EyeHeight).

  | FollowPivotHeight | Head top | Eyes | Chest (2.6) | Feet |
  |---|---|---|---|---|
  | **2.6 (today)** | 41 % | 45 % | **50 %** | **65 %** |
  | 2.0 | 37 % | 41 % | 46 % | 62 % |
  | 1.6 | 35 % | 38 % | 44 % | 60 % |
  | 1.0 | 31 % | 34 % | 40 % | 56 % |

  - The new card's top edge is at 656 / 1080 = **61 %**. Today the killer's shins and feet (61-65 %) sit behind the
    centred card. The old bottom-right card did not cover the screen centre.
  - FOV range: at FieldOfView 65 the feet drop to about 72 %, at 100 to about 61 %. Walls shorten the boom, which
    makes the killer bigger.
- **The number that moves the killer up is `CAMCFG.Spectate.FollowPivotHeight`** (lower = higher on screen).
  - `T.InputCamera.DeathCamRig.spec:94-97` pins it between 1.5 and 4 ("frames the killer mid-screen (above the death
    card)"). About 1.6 is the lowest the spec allows: feet at about 60 %.
  - Lower values need the spec moved.
  - There is no screen-space offset knob today (the look always goes through the pivot).

---

## E. LoadoutSelect after a death
- **Opens** once per death, `EMO.T.OpenDelay` **0.55 s** after the client saw `Alive = false` (`EMO:30`,
  `EC:1042`). Conditions (`EC:1029-1053`):
  - the frame's `Enabled` and `Respawn` attributes;
  - deployed, a live phase (Playing / FinalPhase, `EC:124`), RespawnAt known;
  - not GunGame (`EC:123`), a profile loaded;
  - `ServerNow < RespawnAt - coverLead - 0.5` (`EC:1045-1048`); no wipe playing.
- **Hides** while StageMapScreen or LeaderboardQuestsScreen shows, **or while `UiScreens:IsShown("SplattedScreen")`
  is false** (`EC:995-1004`): its keys unbind and the blur goes. The death screen must keep the name
  `SplattedScreen`.
- **Locks:**
  - at `RespawnAt - coverLead` (`SplatWipe.CoverLead` = 1.4 s, `EC:938-941,987-992`);
  - when alive, on leaving, and on RESPAWN NOW (`EC:1380-1385`).
- **Keys** (ContextActionService at priority **3100**, only while shown; `EC:505,579-605`): 1-9 and 0 (tiles),
  Q / E, L1 / R1, ButtonX, Backspace, ButtonB. Not M, L or Space, so no clash with Map, Lobby or Jump.
- **DisplayOrder 53, above the death screen (22)** (`SP:125-127`). It blurs the 3D view with BlurEffect size 6 on
  respawn (`EMO:41`, `EC:640`); the UI itself is not blurred.
- **Layout** (design px; Board = Content = full 16:9; from `ref:loadout_select/build/binder/template_tree.txt:6-194`,
  the 2026-10-17 template; the 2026-10-18 changes are attributes only):

  | Part | Box | Note |
  |---|---|---|
  | Header (pill "Map: …") | x 612-1308, y 101-176 | |
  | Heading (Weapons / Abilities) | x 806-1114, y 176-267 | |
  | Arrows | y 191-260 | hidden unless gui `ShowArrows = true` (`EV3:1748-1751`) |
  | Slots (3 slots) | x 746-1174, y 301-436 | |
  | List | x 614-1306, y 477-748 (693x271) | tiles 125 px, 142 / 146 px steps, 5 a row, each row centred (`EMO:175,354-361`; `EV3:913-918`) |
  | One row (≤ 5 items) | y 477-602 | no fit |
  | **Two rows** | **x 676-1244, y 409-631** | `FitTarget = 0.82` when Mode Respawn and rows ≥ 2 (`EV3:1398-1400`); Content scales about y 100: `Position.Y = pivot + (0.5 - pivot) × k` (`EV3:2041-2054`; `EMO:226-229`: "ends at y 631, above … the avatar (y 648)") |
  | SpawnBtn | x 822-1098, y 792-892 (275x100) | join only, and only with gui `OwnSpawn = true` (`EV3:1735-1736`) |
  | Hint, BackBtn | — | join only (`EV3:1737-1738`) |

  - Prematch mode on match servers shows the respawn look, without SPAWN, Back or the hint (`EC:47-60`).
- **Overlap with the new card (x 669-1251, y 656-1012):**
  - The list never reaches it: one row ends at y 602, two rows at 631 (25 px above).
  - **The locked-tile / SOON toast does** (M12 / M15, 1.6 s). On respawn it sits at
    `y = listTop + 125 + (rows - 1) × 146 + 40` in Content px (`EV3:1080-1095`):
    - one row: centre 642, y 617-667;
    - two rows, scaled: centre about 664, y 644-685;
    - width 320-1200 px (`#text × 11 + 90`).
  - The toast is in EquipScreen (53), so it draws over the card's top band.

---

## F. The lobby's SPAWN today (LobbyHUDNew) vs the DeathScreenFinal SPAWN
- **Template:**
  - `StarterGui.UI.LobbyScreen.Screen.SpawnBtn`: ImageButton, **300x136 at (960, 828)**, aspect 2.20
    (`ref:lobby_hud_new_figma_export/README.md:34-36`).
  - Parts: `Blob` {`Bubble1-6` (5 and 6 are the drips), `Body`, `Rim`, `Swirls`, `Shine`}, `Title` {Shadow, Text
    "SPAWN", 4 px stroke}, a hidden `Keycap` (50 px).
  - The `Body` has a ShineMask (137170343863179) (`ref:lobby_hud_new/build/template_v2.lua:121-134`).
  - Art (pictures, not native shapes): Body / Rim / Swirls / Shine 110600559455605 / 76021291896478 /
    113818028648525 / 120474026717910; bubbles 91672524815814 / 94313590489356 / 125847989460208 /
    104903702732130 (`README.md:63-64`).
  - **No gradient colours**: the lime is in the picture; `Blob.Body` can be tinted with ImageColor3 (`README.md:46`).
- **Binder `HN`.** The SPAWN rules are at `HN:9-13,229-250,879-960,1171-1260,1603-1625`.
  - **Idle:** breathe; bubbles bob; swirls drift; shine `UiFx.Shine` on the Body mask, a 0.8 s pass every 2 s
    (`HN:85`); faster while queued (0.9 s, `HN:86`).
  - **Hover / select:** x1.06 + lift 4 px, a wobble (0.06, 2.6 Hz), side bubbles pushed out, the title yellow
    (255,226,64), the two lower drops drip (`HN:1176-1228`).
  - **Press:** a squash, a lime ring + splash in ink (128,218,19) (`HN:70,905-912`).
  - **Spawning:** "SPAWNING" with cycling dots (`HN:1233-1237`).
  - **Focus:** pulses while the Equip frame is open over the lobby (D7).
  - **Key label: none shown** (D10). `SetSpawn` writes the prompt's key into the hidden Keycap and shows it only with
    gui `SpawnKeycap = true` (`HN:1603-1614`). The prompt is "Press F" / "Press X" / "Tap to Spawn" (`IR:96-102`).
- **The death screen's SpawnButton today is a copy of the OLD lobby button** (LobyHUD, copied 2026-10-18 before
  LobbyHUDNew went live; different art ids, A1).
  - V2 "Jelly" mode copies that button's motion with the same numbers (`SSV2:146-296,2116-2251`). The lobby template
    swap did not change it (`ref:lobby_hud_new/code_map/MAP.md:472-477`).
- **Are they the same style as DeathScreenFinal's SPAWN?** **No.**
  - DeathScreenFinal's SPAWN: a 275x100 native rounded rectangle, radius 19, gradient #E1FF98 → #AFFF00 → #72CC00,
    "SPAWN" Fredoka Bold 40 with a 3.6 px #0A0712 outline and a 0/2 shadow, "[SPACE]" 20 white.
  - **It matches the InkShot Figma face that was live on 2026-10-17**, parked as `Drafts.SplattedScreen_InkShotFigmaSpawn`:
    Face 275x100, corner 19, gradient keys (225,255,152) / (175,255,0) / (114,204,0), Label "SPAWN" 46.2 px with
    stroke 3.6 (10,7,18) and shadow (0,2) (`ref:deathscreen_inkshot_figma_export/plan_fixed.lua:18-21`).
  - It also matches LoadoutSelect's own `SpawnBtn` (Face, lime gradient, r19; 275x100 at y 842;
    `ref:loadout_select/build/binder/CHANGES.md:45`, `template_tree.txt:105-109`).
  - **SSV2 still binds that face ("Face" mode):**
    - `FaceGradient` from FACE_GREY to FACE_LIME (the same three colours, `SSV2:143-144,2013-2022`);
    - the label dimmed while waiting, a 0.3 s white flash on a press, the shine band every 2 s (`SSV2:2042-2088`);
    - the corner `Seconds`, the ready punch x1.12, UiFx hover / press (`SSV2:1556-1559`).
  - Differences from that face:
    - text size (40 vs 46.2);
    - the "[SPACE]" sub-label under SPAWN, where the face had a tilted key cap on the left end
      (`template_inkshot.lua:262-282`);
    - the new LOBBY button.

---

## G. Specs that touch SplattedScreen (not run today; the last recorded results)

| Spec | Tests | Last result | What it pins |
|---|---|---|---|
| `T.Hud.SplattedScreen.spec` (49905 / 423710034) | 33 | | drives **SSV1** on `Drafts.SplattedScreen_Deathscreen` and Group 310 (the rollback) |
| `T.Hud.SplattedScreenV2.spec` (28793 / 245641894) | 15 | Hud/SplattedScreen 48 / 0 (33 V1 + 15 V2), 2026-10-18 (`ref:deathscreen_inkshot/build/CHANGES.md:151`) | template contract `:239-292` (parts incl. AvatarWell.\*, KillerHealth.\*, SpawnButton.Blob…, no SuperJumpHint / Countdown / RespawnLabel, anchors 0.5); motion; SPAWN states `:342-389`; Jelly `:390-458`; the parked Figma face `:459-480`; HP `:493-532`; pictures `:534-575` |
| `T.Hud.DeathFlow.spec` (34113 / 3840265661) | 25 | 25 / 0 | DeathCam, RespawnFlow, death detection, the splatted screen policy + splatGate, late binding (`:806` needs a `SplatCard`) |
| `T.Hud.RespawnGrace.spec` (11978 / 3511338013) | 6 | 6 / 0 | Store, RespawnFlow, the Death preview; MatchHud → death screen branches on `Design == "V2"` |
| `T.InputCamera.DeathCamRig.spec` (10056 / 1764021592) | 8 | — | FollowPivotHeight in (1.5, 4) `:94-97` |

- On the 2026-10-20 baseline under load, DeathFlow and RespawnGrace failed ("expected Covered to be Dead") and passed
  in the later full run (`ref:matchmaking/build/CHANGES.md` "Baseline"). Full suite 6362 / 7 known
  (`matchmaking/build/CHANGES.md` "Full suite").
- **Others that mention SplattedScreen** (newest copies):
  - `T.Hud.HudCues.spec` (fake UiScreens binds a SplattedScreen copy);
  - `T.Hud.Integration.HudLive.spec` (a "Splatted" checkpoint);
  - `T.UIKit.UiScreens.spec` (**24** registered screens since 2026-10-20, unique orders, SplattedScreen frees the
    cursor; `ref:matchmaking/build/banner/CHANGES.md:86`);
  - `T.UIKit.OpenWipe.spec` (not an OpenWipe screen);
  - from the 2026-10-17 map: `T.UIKit.Contracts.spec`, `T.UIKit.Integration.UiTemplatesLive.spec`,
    `T.UIKit.UiPreload.spec`, `T.Hud.Emote.spec:293` (EmoteWheel below SplattedScreen).
- **The test commands to run once Studio is back:** `RunDetailed({Filter = "Hud/SplattedScreen"})`, `"Hud/RespawnGrace"`
  and `"Hud/DeathFlow"`.

---

## H. Anything else on screen while splatted near the bottom centre
- **Hidden while splatted** (GameplayHUDScreen and CombatTextScreen are not wanted, `MH:2133-2137`):
  - the Trythis top bar and roster, the round map (`Minimap`), the strip kill feed (`Screen.KillFeed`);
  - the KeyBar (y 1029-1060, bottom right), the WeaponSlots cards, the ink arc and crosshair;
  - HudCallouts (kill banner, countdown, call-outs), damage arcs, the ink warning;
  - EnemyBars, hidden when the HUD is off: `MH:2740-2745`.
- **Can show over or near the death screen:**

  | Screen | DisplayOrder / place | Can it overlap the new card? |
  |---|---|---|
  | LoadoutSelect (EquipScreen) | 53; list and header above the card | its toast (E) can |
  | Tab leaderboard (LeaderboardQuestsScreen) | 24, while Tab is held | over everything below it (`MH:2152-2154`) |
  | StageMapScreen | 23 | the death screen fades out while it is open (A3) |
  | QuestCompletedScreen | 55; pops "at the top centre" with the coin eruption (`ref:quest_toast_live/CHANGES.md:23`) | not near the card |
  | MatchmakingScreen | 54 | inert on match servers (`ref:matchmaking/build/banner/code/MatchmakingController.lua:26`); in rotation rounds a deployed player cannot search ("InRound") and a deploy cancels a search (`ref:matchmaking/build/srv/CHANGES.md` §4); not shown during a death |
  | MatchTripController `MatchTripFx` | 56 (`MTC:63`) | mode line at y 60; in Duels "ROUND n" / "GO!" stamps at (960, 478) over a team-ink splat (`MTC:334`): above the card |
  | TeleportScreen | 69 | covers everything (a QUIT on a match server) |
  | InkSplatterScreen | 70 | the respawn wipe covers everything |

- **Touch while dead:** MobileController runs "MapOnly": only the MAP target stays (`MOB:8-9,344,440`). There is no
  touch JUMP, so SPAWN is a tap on the card.

---

## Changes since 2026-10-17
- **10-17:**
  - The InkShot death screen went live: SSD, SSV2 74138, V1 renamed; MatchHud `KillerHealth` + DeathInfo `KillerId` /
    `KillerSkin`; EquipMotion Fit 0.86 → 0.82; the Preview Death scene (`ref:deathscreen_inkshot/build/CHANGES.md`).
  - LoadoutSelect went live (EV3).
- **10-18:**
  - SPAWN became the lobby's jelly: SSV2 93846 / 4147041590; template `SpawnButton.Blob` with Grey copies; gui
    `Spawn = "Lobby"`; the Figma face parked as `Drafts.SplattedScreen_InkShotFigmaSpawn`.
  - LoadoutSelect `OwnSpawn` (only the lobby's SPAWN deploys) and `ShowArrows` (Q / E arrows hidden): EV3
    3546558450.
  - The lobby camera (CameraConfig 740440295; the Spectate block unchanged); Test Arena removed.
- **10-19:**
  - The Trythis HUD: L as a clickable key hint `KeyBar.LobbyBtn` (MH 2282628231 `hudNewActions.Lobby`,
    `LobbyText` / `LobbyTone`).
  - LobbyHUDNew: the lobby's SPAWN is new art, while the death screen keeps the old LobyHUD jelly.
- **10-20 / 21:** matchmaking phase 2.
  - Match servers have no rotation, so no QuitCombatLock. QUIT teleports to a lobby with `Kind = "Return"`.
  - `EquipController:OpenPrematch` (EC 54210); MatchTripController; TeleportScreen; 24 registered screens; the Studio
    trip QUIT fix.
- **No change recorded** to SSD, SSV1, SSV2, the death template, DeathCam, RespawnFlow, KeyHints, LeaveRules or
  MatchService since 10-18.

## Open questions
1. **Verify live.** Studio was unreachable (Fortinet TLS inspection). Check every checksum in §0.2 and inspect
   `StarterGui.UI.SplattedScreen` before building. Were any of these scripts edited after 2026-10-21 04:10 UTC?
2. **[M] on LOBBY clashes with M = Map / Super Jump planning**, which also hides the death screen while open (C1).
   Options: keep L and change the label, move Lobby to M and Map elsewhere, or make M mean Lobby only while splatted.
   Any of these touches KeyBinds defaults (`KB:287-289`) and its clash rule.
3. **The 5 s InCombat lock** refuses a leave for 5 s after the killing hit in rotation rounds, about until SPAWN
   turns ready (5 s in TDM / CTF); there is no lock on match servers (B1, B3). Options: grey LOBBY until then, show
   "In combat", or drop the lock for dead players (the dead can't dodge a splat).
4. LOBBY needs a client path that works while dead: `PressLobby` refuses whenever the HUD is hidden (`MH:1457`). This
   could be a new host call, e.g. `host.RequestLobby`, reusing LobbyLeave / QuitModel, with the reply shown on the
   card.
5. **Gamepad:** no free pad button for Lobby (`KH:45-47`); A = respawn, VIEW = map, X / B / LB / RB are taken by the
   Equip frame while it is open. **Touch:** LOBBY must be tappable on the card.
6. **The death cam** frames the killer's feet behind the new centred card (D). Lower FollowPivotHeight (the spec
   allows down to 1.5), or change the spec.
7. **LoadoutSelect overlap:** its toast (y 617-685) can cover the card's top; its list ends 25-54 px above the card.
   Does the frame stay on top (53 > 22) of the new buttons? (It never covers y > 685.)
8. **Does the new card keep KillerGun / WeaponLine / SplattedBy?** The brief only drops the avatar and the HP bar.
   The specs' template contract (`T.Hud.SplattedScreenV2.spec:262-283`) must follow.
9. **Touch Trythis:** is `KeyBar.LobbyBtn` tappable on phones? (Unverified; not relevant while dead.)
10. **Duels on match servers:** a splat may end a round (Delay 2 between rounds). How the death screen and LOBBY
    behave there is unplayed since wave H (`ref:matchmaking/code_map/MAP.md:725`).
