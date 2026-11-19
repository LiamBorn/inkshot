# Death screen (InkShot redesign): live code map (WIP place, read 2026-10-17)

Read-only map of everything the Figma InkShot death screen touches: the killer card moving to the bottom right, a big
picture of the killer's gun ("Render"), the killer's lime HP bar, the "Splatted by <weapon>" sub-line, a lime SPAWN
button with the countdown digit on its corner (replacing the countdown well, the "Respawn" label, the press area and the
key cap), no Super Jump pill, and the same slime border. The card's MOTION numbers (entrance stagger, goo / splat
border, drips, droplets, ink hit) are mapped separately by the coordinator; this map covers everything else.

Every fact was checked in Studio (studio 9708c834…, place WIP). Another session started a playtest twice during the
read. While it ran, client modules were read from the playtest's copies (`Players.LiamBorn.PlayerScripts…`). Their
cited lines were re-checked in Edit afterwards, and every checksum below was computed in Edit. Server scripts, specs
and the template were read in Edit only.

Checksums are `(h*31 + byte) mod 2^32` over the source. Line counts use script_read numbering: a source that ends in
a newline has an empty last line.

Path aliases:
- `CC` = StarterPlayer.StarterPlayerScripts.Client.Controllers. `UIC` = CC.UIController. `MH` = UIC.MatchHud.
  **`SS` = MH.Screens.SplattedScreen (the binder).** `Cat` = UIC.Catalog.
- MH children: `RF` = RespawnFlow, `DC` = DeathCam, `WI` = WeaponIcon, `Store`, `Bind` = Bindings, `KH` = KeyHints,
  `Prev` = Preview, `FM` = Models.FeedModel, `GS` = Screens.GameplayScreen, `GHN` = Screens.GameplayHUDNew,
  `SMS` = Screens.StageMapScreen, `EB` = Screens.EnemyBars.
- `EC` = CC.EquipController. `EMo` / `EV` / `EV3` = its EquipMotion / EquipView / EquipViewV3. `US` = CC.UiScreens,
  `SP` = CC.UiScreens.ScreenPolicy. `CamC` = CC.CameraController, `MR` = CamC.ModeRigs. `LWM` =
  CC.LobbyController.WeaponModels, `WP` = CC.LobbyController.WeaponPreview. `AC` = CC.AudioController, `IC` =
  CC.InputController, `MC` = CC.MobileController.
- `UI.` = StarterPlayer.StarterPlayerScripts.Client.UI: `SW` = UI.SplatWipe, `GW` = UI.GooWipe, `IS` = UI.InkSplat,
  `UiFx` = UI.UiFx.
- `RS` = ReplicatedStorage.Shared: `Keys` = RS.Types.Keys, `Combat` = RS.Types.Combat, `PC` = RS.Config.PlayerConfig,
  `CamCfg` = RS.Config.CameraConfig, `InCfg` = RS.Config.InputConfig, `WSl` = RS.Weapons.WeaponSlots, `Rem` =
  RS.Networking.Remotes, `GGC` = RS.Config.GunGameConfig.
- `SV` = ServerScriptService.Server.Services: `DM` = SV.DamageService.DamageModel, `RM` = SV.RespawnService.RespawnModel,
  `RAd` = SV.RespawnService.Adapter, `RNR` = SV.MatchService.RespawnNowRules, `MS` = SV.MatchService, `MM` =
  SV.MatchService.MatchMachine, `WS` = SV.WeaponService, `SK` = SV.WeaponService.Archetypes.Common.ServerKit, `Bla` =
  …Archetypes.Blaster, `Mel` = SV.WeaponService.Melee, `BS` = SV.BombService, `TS` / `ITm` =
  SV.SpecialService.TidalSlam / InkTempest. `Modes.` = ServerScriptService.Server.Modes.
- `T.` = ServerStorage.Tests. `Tpl` = StarterGui.UI.SplattedScreen.

**Checksums of the scripts cited** (lines / checksum):

| Script | Lines | Sum | Script | Lines | Sum | Script | Lines | Sum |
|---|---|---|---|---|---|---|---|---|
| **SS** | 2248 | **1200720383** | EC | 1382 | 3698175285 | Keys | 291 | 3837839135 |
| **MH** | 2945 | **600583338** | EMo | 395 | 4026682280 | Combat | 164 | 4126151015 |
| RF | 301 | 3658082944 | EV | 67 | 3582773125 | PC | 455 | 1839912404 |
| DC | 288 | 979873056 | EV3 | 2425 | 1187683378 | CamCfg | 393 | 1907323707 |
| WI | 284 | 3876377206 | SP | 169 | 2828751578 | InCfg | 517 | 3195665017 |
| Store | 600 | 61361296 | US | 800 | 1843097722 | WSl | 219 | 3250433720 |
| Bind | 388 | 390309547 | CamC | 1083 | 3026260036 | Rem | 150 | 704329971 |
| KH | 114 | 2448401514 | MR | 274 | 1767821820 | DM | 1039 | 637474744 |
| Prev | 533 | 4061138824 | LWM | 187 | 2287490988 | RM | 790 | 2500724111 |
| FM | 226 | 825569259 | AC | 1292 | 4280188676 | RAd | 232 | 3782382376 |
| GS | 5447 | 3622858290 | IC | 692 | 355479270 | RNR | 90 | 114852137 |
| GHN | 2253 | 1314432439 | MC | 1098 | 3178204466 | MS | 558 | 1848179114 |
| SMS | 1129 | 1132907470 | SW | 515 | 54102899 | MM | 3475 | 1363804990 |
| EB | 716 | 1299929134 | GW | 435 | 3007284266 | WS | 2341 | 3195592237 |
| UIC | 388 | 383128895 | IS | 447 | 477999377 | SK / Bla / Mel | 228 / 121 / 314 | 1242989006 / 3766831618 / 2023153279 |
| Cat | 303 | 3103635111 | UiFx | 1588 | 3393644005 | BS / TS / ITm | 821 / 195 / 362 | 2674920433 / 299418163 / 2334826899 |

- **Modes:** TeamDeathmatchMode 322 / 1705569172, CaptureTheFlagMode 372 / 819055580, FreeForAllMode 317 / 3692817549,
  DuelMode 514 / 2698596135, TurfWarMode 288 / 2633095576, GunGameMode 493 / 1380399236, DummyMode 149 / 864884684,
  GGC 51 / 971707213.
- **SS is unchanged since 2026-10-12.** 1200720383 is the "after" value in `reference/live_bugs_2026-10-12`.
- **EquipController changed today.** It is now the LoadoutSelect frame (EquipViewV3). Its numbers differ from
  `reference/loadout_select/code_map/MAP.md`.

---

## A. Template `StarterGui.UI.SplattedScreen` (inspected in Edit)

### A1. The ScreenGui
- **Properties:**
  - ScreenGui, `Enabled = false`, `DisplayOrder = 0`. UiScreens gives the clone 22 (`US:6-13`; `SP:89,146-149`).
  - `IgnoreGuiInset = true`, `ScreenInsets = None`, `SafeAreaCompatibility = FullscreenExtension`,
    `ClipToDeviceSafeArea = true`, `ResetOnSpawn = false`, `ZIndexBehavior = Sibling`.
- **Attributes:**
  - `DesignWidth = 1920`, `DesignHeight = 1080`;
  - `Figma` = `FigmaNode` = "Splatoon UI › Gameplay HUD › DeathScreen (486:474)";
  - **`FullMotion = true`**.
  - **No `MotionStyle`**, so the motion is "Splat" (`SS:1336`). No `Version` / `Layout` attribute.
- **102 descendants.** Children:
  - `Scaler` (LocalScript, 148 lines). UiScreens strips it from the clone, and `UI.UiScale` does its job
    (BaseThickness, BaseBlur / BaseOffset / BaseSpread, FitLine BigText) (`US:6-13`).
  - `Screen` (Frame {1,1}, centred, Z1).
- **Anchors:** every GuiObject is anchored at 0.5, 0.5. The spec pins this (`T.Hud.SplattedScreen.spec:417-422`).

### A2. Tree
Sizes are scale. Pixels are design px at 1920×1080. Card parts are in card units (card = 836×273 px).

| Part | Class | Size → px | Position (centre, px) | Z | Notes / attributes |
|---|---|---|---|---|---|
| `Screen.SplatCard` | Frame | {0.4354,0.2528} → 836×273 | {0.5417,0.7754} → (1040,837); x 622–1458, y 701–974 | 5 | UIAspectRatioConstraint 3.062 (Width) |
| `.Splat` | ImageLabel | {0.5706,1.007} → 477×275 | {0.4755,0.511} → (1020,840) | 1 | white tint art 112711447809673, ImageColor3 (224,0,208) = the design magenta; `InkTint = true`, `PinkImage` = …107816705291599, `Note`; child `Shine` 105984343343329, `NoTint = true` |
| `.SplatOutline` | ImageLabel | {0.5634,0.989} | {0.4755,0.5128} | 2 | 96038751573022, white |
| `.KillerName` | Frame | {0.5335,0.3597} → 446×98 | {0.4767,0.511} | 3 | `Shadow` TextLabel (P y 0.5407, TC (10,7,18), Z1) + `Text` TextLabel (white, Z2). Both "LIAMBORN", FredokaOne, TextScaled, `FitLine`, UIStroke 5 (10,7,18) Contextual `BaseThickness = 5` |
| `.LeftGloss` / `.BottomGloss` / `.TopGloss` | ImageLabel | {0.0203,0.3223} / {0.0526,0.1319} / {0.0455,0.0806} | {0.5535,0.774} / {0.5993,0.2835} / {0.2821,0.7447} | 4 / 5 / 6 | rotations −80.8 / 62 / 143.5; images 72296300842582 / 77625707636770 / 74804384646975, white |
| `.Droplet` | ImageLabel | {0.0347,0.1099} → 29×30 | {0.2279,0.7333} | 7 | tint 84428461470346, `InkTint = true`, `PinkImage` = …73316813157697; `Shine` 93631142647517 `NoTint` |
| `.SplattedBy` | Frame | {0.3693,0.374} → 309×102 | {0.4744,0.1392} | 8 | rotation −5. `Pill`: white BG, Clip, UIGradient 90, UICorner 0.5, UIStroke 2.57 dark. Its `Outline` has UIStroke 1.28 white. `Pill.Label` "SPLATTED BY": white, FitLine, UIStroke 4 black |
| `.AvatarWell` | Frame | {0.1794,0.5495} → 150×150 | {0.0897,0.5095} → (697,840) | 9 | white BG, UIGradient 90, UICorner 0.5, UIStroke 3 dark. `AvatarClip` CanvasGroup (Clip, UICorner 0.5) holds: `Avatar` (empty Frame); `Glyph` ImageLabel 109222731252970 (S 0.68, P y 0.833, Z2); `Photo` ImageLabel (S 1, Z3, **hidden**, Image "", ScaleType Crop) |
| `.Countdown` | Frame | {0.1794,0.5495} → 150×150 | {0.8684,0.5095} → (1348,840) | 10 | `Note`. `Well` (white BG, Clip, UIGradient, UICorner 0.5, UIStroke 3) holds an empty `Avatar` Frame and `Seconds` TextLabel "5" (S {0.8,0.655}, FitLine, UIStroke 4 black) |
| `.RespawnLabel` | TextLabel | {0.2824,0.2326} → 236×64 | {0.869,0.8667} → (1348,938) | 11 | "Respawn", white, FitLine, UIStroke 5 black |
| `Screen.SuperJumpHint` | Frame | {0.249,0.0463} → 478×50 | {0.5078,0.9398} → (975,1015) | 6 | UIAspectRatioConstraint 9.56. `Pill` (white, UIStroke 2.57) → `Outline` holds `HoldLabel` "Hold" (P x 0.114) and `PlanLabel` "To Plan A SuperJump" (P x 0.631). `TabKey` (S {0.096,0.52}, P x 0.2615, Z2) → `Keycap` (white, UICorner 0.385, UIStroke 3, UIShadow `BaseOffset = (0,3)`, `BaseSpread = 6`, `BaseBlur = 0`) → `Key` "TAB", TC (28,23,51) |
| `Screen.Border` | Frame | {1,1} | centre | 0 | `BaseShade = 0.851`, `Note` |
| `Border.TileR{r}C{c}` ×8 (no R1C1) | ImageLabel | {1/3 + 1 px, 1/3 + 1 px} | cell centres (1/6, 1/2, 5/6) | 0 | ImageColor3 magenta; `PinkImage`; the top row has `DripsCut = true`; each has a `Shine` child (`NoTint`) |
| `Border.Drips` | Frame | {1,1} | centre | −1 | `Note`; 18 ImageLabels (below) |

**Border tiles** (tint / Shine / PinkImage):

| Tile | Tint | Shine | PinkImage |
|---|---|---|---|
| R0C0 (DripsCut) | 96376749771995 | 92506940616446 | 91439083432935 |
| R0C1 (DripsCut) | 102330288160366 | 86857004176876 | 113825515963845 |
| R0C2 (DripsCut) | 129799455407304 | 95648574539728 | 138292704893252 |
| R1C0 | 140169663893507 | 73519620237331 | 94414195920235 |
| R1C2 | 80232260237758 | 102005520115009 | 135842095593528 |
| R2C0 | 77467090568621 | 100543914529717 | 111109489646671 |
| R2C1 | 125818436839248 | 74890917454226 | 132673463123337 |
| R2C2 | 98986484513418 | 77093464494207 | 108737228493639 |

**Drips.** Each drip is a tint picture (Z1, magenta) and a `…Shine` picture (Z2, white, `NoTint`). The pair share
size, position and every attribute.

| Drip | Size | Position | Tint / Shine image | PixelSize | StretchFrom–To | DH | Grow | Start |
|---|---|---|---|---|---|---|---|---|
| 01 | {0.0333,0.0698} | (0.1087,0.0954) | 92496946420079 / 85696804661511 | (96,113) | 74–79 | 75.33 | 230 | 0.80 |
| 02 | {0.0212,0.0605} | (0.1661,0.0926) | 101975042090672 / 81021117347443 | (61,98) | 40–45 | 65.33 | 211 | 0.71 |
| 03 | {0.0465,0.1296} | (0.2455,0.1543) | 94550336174483 / 138434742841514 | (134,210) | 76–81 | 140 | 430 | 0.56 |
| 04 | {0.0264,0.1068} | (0.2819,0.1361) | 108154089201335 / 109070149780896 | (76,173) | 71–76 | 115.3 | 343 | 0.58 |
| 05 | {0.0278,0.0759} | (0.3583,0.0855) | 123057872533336 / 113616784943520 | (80,123) | 38–43 | 82 | 328 | 0.63 |
| 06 | {0.0375,0.0728} | (0.6285,0.0877) | 90095117984319 / 110858806821489 | (108,118) | 47–52 | 78.67 | 281 | 0.84 |
| 07 | {0.0212,0.0630} | (0.7564,0.0840) | 92231008460406 / 131504052636951 | (61,102) | 40–45 | 68 | 199 | 0.68 |
| 08 | {0.0542,0.1463} | (0.8243,0.1392) | 75805683754532 / 75683062224246 | (156,237) | 107–112 | 158 | 430 | 0.55 |
| 09 | {0.0254,0.0883} | (0.9182,0.1225) | 120836329673530 / 139017217673299 | (73,143) | 74–79 | 95.33 | 191 | 0.70 |

**What the binder reads from a drip** (`SS:913-1009`):
- `PixelSize` (Vector2) and `StretchFrom` / `StretchTo` (the stem rows);
- `DH` (design height);
- `Grow` > 0, which marks a Deathscreen drip;
- `Start` (seconds) and `NoTint`.
- A drip's rhythm comes from its name with "Shine" removed.

### A3. Parts the binder adds at runtime (none are in the template)
- **Flood panels:** `Screen.FloodTop` / `FloodBottom` / `FloodLeft` / `FloodRight`, Frames with a UIGradient, at
  `Border.ZIndex + 1` (`SS:1159-1172`; panel `SS:802-817`).
- **`SplatCard.Countdown.RespawnButton`:** a transparent TextButton, Z40, P {0.5,0.681}, S {1.573,1.362} of the well.
  The box covers the well plus the label under it (`SS:1204-1219`).
- **`SplatCard.Countdown.RespawnKey`:** a clone of `SuperJumpHint`'s `TabKey` (P {0.88,0.12}, S {0.42,0.24}, rotation 8,
  Z41, hidden) (`SS:1233-1251`). Without a TabKey it is a code-built `KeyCap` (`SS:839-861,1252-1254`).
- **`SplatCard.AutoRespawn`:** a TextLabel in the label's font, white, UIStroke 2.5 black. X = RespawnLabel's,
  Y = 1.05, S {0.32,0.1} (`SS:128-130,1303-1332`).
- **`Screen.InkHit`** (InkSplat.Art.Splats[1], Z1000) and the **`InkFx`** droplet layer (Splat motion only,
  `SS:1334-1354`).
- **UIScales** (`SS:1297,1359-1400`): `FloodScale` (Border), `CardScale` (SplatCard), `EnterScale` (each card part
  except RespawnLabel), `BumpScale` (Seconds), `PromptScale` (RespawnLabel), `HintScale` (hint).
- **Drip pieces:** `InkTop` / `InkStem` / `InkDrop` under each drip (`SS:913-951`). The falling drops
  `DripNN[Shine]Fall` are made from **`SplatCard.Droplet`'s art** (`SS:1011-1055`).

### A4. `StarterGui.UI.Drafts` children with "Splat" or "Death" in the name
| Draft | Enabled | Descendants | Attributes | What |
|---|---|---|---|---|
| `SplattedScreen_Group310` | false | 100 | DesignWidth / DesignHeight | the pre-2026-10-06 layout (InkBorder + SplatBanner). The binder still drives it, and the spec's rollback test needs it (`T.Hud.SplattedScreen.spec:59-65,1011-1034`) |
| `SplattedScreen_PreGoo` | false | 83 | Figma / FigmaNode 486:474; `Note` "2026-10-07: the death screen before the goo animation (drips cut out of the top tiles)" | the Deathscreen before `Border.Drips` |

StarterGui.UI holds 21 ScreenGuis plus `Drafts` (inspected).

---

## B. Binder API (`SS`: 2248 lines, 92,121 bytes, checksum 1200720383)

### B1. Contract
- **`DeathScreenModule.new(host, source)`** (`SS:1696-1748`).
  - `source()` returns the ScreenGui to drive **in place**: the UiScreens clone in MatchHud, a detached copy in specs.
  - It builds the view at once (`ensureView`).
- **Host** (`SS:94-101`):
  - `LocalColor()`;
  - `RequestRespawnNow?()`;
  - `SetShown?(shown, instant?)` (default: `gui.Enabled`);
  - `IsHudVisible?()`;
  - `CanRespawn?()`.
- **`DeathInfo`** (`SS:203-214`): KillerName?, WeaponId?, SubWeaponId?, SpecialId?, SourceKind?, Color, RespawnAt?,
  ReadyAt?, DiedAt, KillerUserId?.
  - **It has no KillerId, no skin and no HP.**
- **`FrameInfo`** = {Now, ServerNow} (`SS:103`).

| Method | Lines | Does |
|---|---|---|
| `:Show(info, now)` | 1750-1778 | resets the death's state (pending, count, ready time, auto text), puts the drips at rest, resets the splat, `applyInfo` |
| `:Update(info)` | 1780-1786 | only while showing: `applyInfo` again. MatchHud calls it when RespawnAt changes or the message comes late |
| `:Hide(instant?)` | 1789-1804 | clears the info, `setShown(false, instant)` (instant = under the respawn cover) |
| `:IsShowing` / `:GetTint` / `:GetHeadline` / `:WantsCursor` | 1701-1715 | info ~= nil / the 0..1 tint fade / the name line / the button is up |
| `:SetHintKey(key)` | 1806-1819 | the hint's key text. "" becomes "MAP" with "Tap" (touch) |
| `:SetRespawnKey(key)` | 1821-1833 | the Jump cap's text. On the Deathscreen the cap shows only when Ready |
| `:TryRespawnNow(now?)` | 1836-1862 | needs Ready, no request pending for 2 s, `host.RequestRespawnNow` and `host.CanRespawn()`. Sends the request; true when sent |
| `:Inspect()` | 1864-1892 | Built, Flood, RespawnNow, Pending, Count, InkColor, Visible, Drip, ButtonText, ButtonFace (hex), ReadyAt, Layout, Avatar, Entered, Motion, Hit, Falling, Droplets, AutoText |
| `:Step(frame)` | 2071-2227 | every frame (B3) |
| `:Destroy()` | 2229-2245 | disconnects, hides, destroys the Spray, `Fade.forget`; the gui stays |

- **Pure, spec'd functions:**
  - motion: `floodScale` 387, `gooScale` 398, `cardMotion` 540, `entranceEnd` 549, `splatFrame` 566, `splatHit` 581,
    `dripCycle` 606, `dropFall` 635, `gooDripLength` 641, `dripLength` 650;
  - respawn and words: `readyTime` 660, `respawnNowState` 674, `autoRespawnText` 694, `buttonText` 708,
    `respawnLabelText` 718, `buttonFace` 728, `headlineFor` 733.
- **Requires** (`SS:80-91`): UIC.Catalog, UIC.UI.Create, UIC.ViewModels.Easing, UIC.UI.Fade, UIC.UI.Icons,
  Client.UI.InkSplat, RS.Config.PlayerConfig, UIC.Theme, Client.UI.UiFx, MH.WeaponIcon.

### B2. Layout detection and required parts (`build`, `SS:1136-1422`)
- **Required:** `Screen`, plus `Screen.InkBorder` or `Screen.Border` (`SS:1137-1142`).
  - Without them `build` returns nil, and `ensureView` warns once: "[MatchHud] SplattedScreen: the screen could not
    be used: nil" (`SS:1661-1667`).
  - With no gui at all it warns "…the designer's SplattedScreen is not bound; the splatted screen is off"
    (`SS:1653-1660`).
  - Either way nothing is ever shown: `Step` returns before `setShown` (`SS:2130-2134`).
  - The RESPAWN NOW state still runs, so Jump still respawns (`SS:2087-2107,1836-1862`; spec `:516-530`).
- **The card:** `SplatBanner` (Group 310) or `SplatCard`. The layout is "Deathscreen" only when the card is named
  `SplatCard` (`SS:1175-1176,1394`).

**Deathscreen parts read:**

| Part | Used for | If missing |
|---|---|---|
| `SplatCard.KillerName` (or `PlayerName`) | the name line, written into every TextLabel inside (`setTexts SS:769-783`) | no name |
| `SplatCard.SplattedBy` | hidden for "Splatted!" (`SS:1588-1590`) | — |
| `SplatCard.WeaponName` | `headlineFor`'s weapon line; hidden when "" (`SS:1374,1584-1587`) | **not in today's template, so the Deathscreen never shows a weapon name** |
| `SplatCard.Splat` | the splat centre for the entrance (`SS:1279-1282`); painted when `InkTint` | the group turns about (0.5,0.5) |
| every `InkTint` ImageLabel under the card | ImageColor3 = the killer's ink (`SS:1265-1272,1594-1596`) | — |
| `SplatCard.Droplet` (+ `Shine`) | **the art of the border's falling drops** (`SS:1149,1014-1055`) | **the drips never let a drop fall** |
| `SplatCard.AvatarWell.AvatarClip.Photo` / `.Glyph` | the headshot / the person icon (`SS:1273,1597-1608`) | no headshot |
| `SplatCard.Countdown` (+ `Well.Seconds`) | the count text; parent of the RespawnButton press area and the RespawnKey (`SS:1204-1251`) | no press area: RESPAWN NOW by Jump only |
| `SplatCard.RespawnLabel` (TextLabel) | "Respawn" / "Respawn Now" / "Respawning..." and the AutoRespawn line (`SS:1178,1305-1332`) | no label, no auto line |
| the card's `UIAspectRatioConstraint` | CardAspect, for the splat group's turn (`SS:1283-1288`) | the AbsoluteSize ratio |
| `Screen.SuperJumpHint` | the hint: `HoldLabel`, `TabKey…Key`, and the source of the RespawnKey copy (`SS:1235-1263`) | **`buildHint` makes a code-built pill, "Hold [TAB] to plan a Super Jump" (Z80, bottom centre: `SS:864-905,1256`), and the Deathscreen step shows it with the "Hint" entrance (`SS:2208-2219`)**. The RespawnKey then falls back to the code-built KeyCap |
| `Border` attribute `BaseShade` | the flood panels' tone (`SS:1157-1158`) | 204/255 |
| `Border.Drips` | the drips (`SS:953-1009`) | none |
| gui attributes `MotionStyle` / `FullMotion` | "Goo" vs "Splat"; full motion despite Reduce Motion (`SS:1336-1337,197-201`) | Splat; Reduce Motion honoured |

- **Entrance roles** (`SS:160-161,1289-1299`):

  | Role | Parts |
  |---|---|
  | "Splat" (`SPLAT_PARTS`) | Splat, SplatOutline, LeftGloss, BottomGloss, TopGloss |
  | `CARD_ROLES` | KillerName = Name, Droplet, SplattedBy = Tag, AvatarWell = Avatar, Countdown |
  | "Label" | RespawnLabel |
  | "Hint" | the hint |
  | "Card" (fades in with the splat) | **any other direct child of SplatCard** |

  - A new Render, HP bar, sub-line or SPAWN placed directly under SplatCard gets the generic "Card" fade unless roles
    are added.
  - Parts nested inside AvatarWell / Countdown move with them.
- **Group 310 parts** (the rollback), `SS:1177-1201,1188-1199,1220-1221`:
  - `RespawnPrompt` (found recursively), with `RespawnButton` (`Face`, `Label`, `KeyCap.Key`);
  - `ProgressBar.Fill`;
  - the `WeaponIcon.Icon` disc (`Pictogram`);
  - `Badge.Count`;
  - `PlayerName` and `WeaponName`.

### B3. What applyInfo / Step do (API level, not motion)
- **`applyInfo`** (`SS:1573-1630`):
  - `headlineFor` gives (name line, weapon line, pictogram).
  - `paint` colours the border images (not `NoTint`) with the ink, and the flood panels with ink × BaseShade
    (`SS:1562-1571`).
  - It writes the name / weapon texts, hides `SplattedBy` for "Splatted!", and gives the `InkTint` images the ink.
  - Photo = `rbxthumb://type=AvatarHeadShot&id=<KillerUserId>&w=150&h=150` when the id is > 0, else the Glyph shows.
  - Group 310 disc: `WeaponIcon.Set(holder, Bomb ? SubWeaponId : WeaponId, 1.55)` for a credited non-special kill,
    else the pictogram (`SS:1612-1629`).
- **`ensureView`** (`SS:1649-1689`):
  - binds the press area with `UiFx.Button(button, {Sound = false, HoverSound = false})`;
  - Activated → `TryRespawnNow` → the Confirm cue, or the Error cue while Waiting (`SS:1671-1685`);
  - writes the hint key and the respawn key.
- **`Step`** (`SS:2071-2227`):
  1. No info: hide.
  2. Visible = `host.IsHudVisible()`.
  3. State = `respawnNowState(info, ServerNow)`. Waiting → Ready sets `_readyAt` and plays "SpecialReady"
     (`SS:117,2088-2095`).
  4. A request pending longer than `PENDING_TIMEOUT` 2 s re-arms (`SS:125,2096-2099`).
  5. `respawning` = a pending request, or `not host.CanRespawn()`. It keeps the label at "Respawning..."
     (`SS:2100-2107`).
  6. The count text (D3). `setShown(visible)` (`SS:2136`). `stepPrompt` (`SS:2196-2206`).
- **`stepPrompt`, Deathscreen branch** (`SS:1910-1977`):
  - the label text (`respawnLabelText`);
  - colour: READY_FACE (64,220,96) when usable, else white; a 0.3 s white flash on a press (`SS:124`);
  - dimmed 0.25 while Waiting (`SS:116`);
  - the ready pop: `InkSplat.punch(…, 1.12)` with Splat motion, 1.14 → 1 in 0.35 s with Goo;
  - the AutoRespawn line's text and 0.3 s fade-in (`SS:130`);
  - `button.Active` = Ready and not respawning; the key cap shows when key ~= "", Ready and not respawning.
- **MatchHud's inspect:** `Inspect().Splatted = {Showing, Headline, View}` (`MH:2833`).

---

## C. Data at death

### C1. The splat event
- **Remote:** `CombatantEliminated` = s2c, owner DamageService, "Kill feed and death screens." (`Rem:131`). It is
  reliable (`T.Core.Contracts.spec:86-100`).
- **Type:** `EliminationEvent` (`Combat:142-158`). `DamageSourceKind` = "Weapon" | "Bomb" | "Special" | "EnemyInk" |
  "Environment" | "System" (`Combat:120`).
- **Built and sent:** built by `DM._markEliminated` (`DM:806-843`). Sent to everyone by `DM._announce` after the victim
  bursts into the killer's ink (`DM:846-860`).
- **Fields:**
  - VictimId; KillerId (nil when it equals the victim: `DM:810-812`); AssistIds;
  - SourceKind, WeaponId, SubWeaponId, SpecialId;
  - Position (the victim's feet), ServerTime, Headshot;
  - KillerName / VictimName (display names at the splat, `DM:791-799`).
- **Not in the event:** the weapon's skin, its display name, the killer's HP / MaxHP, and the killer's UserId /
  AvatarUserId.
- **Pinned exactly:** `T.Damage.DamageModel.spec:208-220` compares the whole table with `toEqual`.
- **Client:** `Bind` validates only VictimId (`Bind:87-89`). `MH._onEvent` calls `showDeath` when VictimId is the
  local id (`MH:1763-1771`).

### C2. What each kind of splat carries
| Splat | SourceKind | Ids | Source |
|---|---|---|---|
| Gun round (AK, Burst Rifle, Shotgun, Sniper, Pistol) | Weapon | WeaponId = the gun (`definition.Id`) | `SK:114-115`, `DM:698-706` |
| RPG (direct hit and splash) | Weapon | WeaponId "InkRPG" | `Bla:68-80`, `SK:179-187` |
| Quick melee (F) | Weapon | WeaponId = `MeleeConfig.WeaponId`. Catalog: "Melee" = "Quick Melee", icon "Melee" | `Mel:235-243`, `Cat:87-89` |
| Ink Grenade | Bomb | SubWeaponId = the bomb's ("InkGrenade"), no WeaponId; the thrower is never hit | `BS:399-415` |
| Tidal Slam / Ink Tempest | Special | SpecialId, no WeaponId | `TS:112-124`, `ITm:268-281` |
| Sea / kill volume / fall | Environment | KillerId = the last attacker within `SeaDeath.KillCreditWindow` 4 s who may still damage the victim, else nil; no WeaponId | `DM:964-982,781-787`, `PC:450` |
| Admin `kill` | System | no killer | `SV.AdminService.Commands.kill:32` |
| Enemy ink | never splats ("Enemy ink can never splat") | — | `DM:680-682` |
| Admin blast power | Weapon | WeaponId "InkRPG" by default | `WS:626-637` |

- **No teammate or self kills.** `env.CanDamage` blocks a hit from a teammate or from yourself ("Teammate without
  friendly fire, or yourself", `DM:654-657`).
- **FriendlyFire** defaults to false (`RS.Config.MatchConfig:164`) and is set per match (`MM:1665`).
- So the killer is always an enemy. The one exception is a match with FriendlyFire on, where a teammate can splat you
  in your own team's ink.
- No weapon can self-splat. A "self" death is a sea or fall death with nobody credited, or a System kill.

### C3. DeathInfo (`MH.deathInfo`, `MH:1485-1520`)
| Field | From |
|---|---|
| KillerName | `event.KillerName`, else `store:Name(killerId)`; only when killerId ~= the local id (`MH:1491-1494`) |
| KillerUserId | the killer's Store entry: AvatarUserId > 0 (bots wear one), else UserId > 0, else nil (`MH:1496-1499`; record attributes `Keys:17,49` → `Store:230-233`) |
| Color | `store:InkColor(killerId)`; with no killer, the other team's colour (`MH:1501-1507`) |
| WeaponId / SubWeaponId / SpecialId / SourceKind | the event |
| RespawnAt / ReadyAt | the local record's RespawnAt / RespawnReadyAt (`MH:1515-1516`) |
| DiedAt | `event.ServerTime`, else ServerNow (`MH:1517`) |
- **Order:**
  - The record's `Alive = false` and the message can arrive in either order; the second refines the first through
    `Update` (`MH:1546-1580`).
  - `stepDeath` uses the last message if it came within `DEATH_EVENT_WINDOW` 3 s (`MH:204,2254-2261`).
  - A changed RespawnAt calls `Update` again (`MH:2262-2266`).

### C4. The killer's weapon, skin and name on the client
- **The skin is derivable on the client.**
  - The killer's record carries `WeaponPrimary` / `WeaponSecondary` / `WeaponUtility` and `SkinPrimary` /
    `SkinSecondary` / `SkinUtility` (`Keys:56-61`).
  - `WS.publishSlots` writes them for every combatant (`WS:902-918`).
  - They land in Store `entry.Weapons[1..3]` / `entry.Skins[1..3]` (`Store:133-142,292-309`).
  - The skin of the killing gun is the skin of the slot whose item equals `event.WeaponId` (SubWeaponId for a Bomb).
    The server does exactly this for the match-end showcase: `MM.skinOf` (`MM:1998-2017`, nil = default).
  - Traps:
    - `entry.WeaponId` is the PRIMARY, not the killing gun (`WS:91-93`).
    - A killer who left keeps their last entry with `Present = false` (`Store:7-8`).
    - The default skin is "Default" (`LWM:33`).
- **Display names:**
  - `Catalog.weapon(id).Name` takes WeaponConfig's DisplayName first (`Cat:173-199`): Ink AK, Ink Pistol, Ink Sniper,
    Ink Shotgun, Ink Burst Rifle, Ink RPG.
  - `Catalog.subName` gives "Ink Grenade" (`Cat:97-104,212-218`).
  - `Catalog.specialName` gives "Tidal Slam" / "Ink Tempest" (`Cat:92-95,205-210`).
  - **No item is called "Ink Blaster".** Blaster is the RPG's archetype.
- **A ready-made "what made the kill" mapper:** `FM.iconFor(event)` returns (kind Weapon / Bomb / Special /
  Environment / EnemyInk / Unknown, id, model id, pictogram). The grenade's model comes from SubWeaponConfig
  `Visual.Model` (`FM:104-138`).

### C5. The killer's health
- **Replicated per combatant:** record attributes `HP` / `MaxHP` (`Keys:22-23`), written by `DM._publish`
  (`DM:476-497`).
  - **Written at once:** on every landed hit (`DM:708`), a heal (`DM:912`), a reset (`DM:930`), and the splat (→ 0,
    `DM:819`).
  - **Throttled:** continuous changes are written at most every `ReplicationInterval` 0.1 s, and always on reaching
    full (`DM:481-489,1004-1036`; `PC:20-26`). These are regen (after `RegenDelay` 1.3 s, at 44 HP/s, or 120
    submerged) and enemy-ink damage.
  - Max HP is 200 (`PC:21`).
- **Live on the client:** the client watches every record (`Bind:238-261`) into `entry.HP` / `entry.MaxHP`
  (`Store:246-250`, MaxHP default 200). EnemyBars reads the same fields (`EB:445-464`).
- **Nothing stops while the viewer is dead.** The killer's bar would move live, and usually refills a few seconds
  after their last hit.
- **The binder can't read it today:** it has no killer id (C3).

### C6. What the card shows per case
Sources: `headlineFor SS:733-752`, `deathInfo`, `DC`.

| Case | Name line | Weapon line (computed; not drawn on the Deathscreen) | Pictogram | Ink | Avatar well | "SPLATTED BY" | Camera |
|---|---|---|---|---|---|---|---|
| Enemy gun / RPG / melee | killer | `Catalog.weapon(id).Name` ("Ink RPG", "Quick Melee") | `Icons.forWeapon` | killer's | headshot | shown | follows the killer |
| Grenade | killer | "Ink Grenade" | "Bomb" | killer's | headshot | shown | follows |
| Tidal Slam / Ink Tempest | killer | "Tidal Slam" / "Ink Tempest" | `Icons.forSpecial` | killer's | headshot | shown | follows |
| Sea / fall, attacker credited | killer | "The sea" | "Skull" | killer's | headshot | shown | follows |
| Sea / fall, nobody credited (incl. a "self" fall) | "The sea" | "" | "Skull" | the other team's | Glyph | shown | orbits the spot |
| Admin kill (System) | "Splatted!" | "" | "Skull" | the other team's | Glyph | hidden | orbits |
| Teammate (FriendlyFire on only) | teammate | their weapon | per weapon | your team's | headshot | shown | follows |
| Enemy ink (can't happen) | "Enemy ink" | "" | "Droplet" | — | — | — | — |

---

## D. Respawn

### D1. Delay per mode
The mode's `RespawnRules.Delay` reaches `RespawnService:SetDelay` through `MM:1686,1718`.

| Mode | Delay (s) | Source |
|---|---|---|
| TeamDeathmatch | 5 | `Modes.TeamDeathmatchMode:67,191` |
| CaptureTheFlag | 5 | `Modes.CaptureTheFlagMode:81,212` |
| TurfWar | `PC.Respawn.Time` 5.5 | `Modes.TurfWarMode:187`, `PC:320` |
| FreeForAll | 3 | `Modes.FreeForAllMode:68,178` |
| Duel | 2 (between rounds) | `Modes.DuelMode:87,271` |
| GunGame | 3 | `GGC:47`, `Modes.GunGameMode:281` (no Equip frame: `EC:114,987`) |
| DummyMode | 2 | `Modes.DummyMode:51` |

- **Rotation:** only TDM / CTF are played (`RS.Config.RotationConfig:70-72`). `T.Match.RespawnNow.spec:20,171-191` pins
  both at 5.
- **Times:** `RespawnReadyAt` = splat + delay. `RespawnAt` = ReadyAt + AutoGrace (`RM:375-385`; `RAd:104-118,179-183`;
  `PC:341-345`):
  - a player, while RESPAWN NOW is on: AutoGrace = 5 s;
  - a bot: no grace.
- **Publishing:** ReadyAt is written before RespawnAt (`RM:312-327`). A hold (QUIT MATCH) clears both (`RM:330-342`).
- **AdminFastRespawn** (`Keys:97`): ready at once, RespawnAt = now + 1.5 (`RAd:63-69,185-187`; `RM:376-382`).
- **In TDM / CTF:** a 5 s countdown, then 5 s of grace.

### D2. RESPAWN NOW
- **Server rules:** `RNR.check` (`RNR:50-87`) refuses with Disabled, NoCombatant, Locked (`MatchPhases.ControlsLocked`),
  Benched, Held, Spawning, NotPending, AlmostDue (≤ `MinRemaining` 0.3 s left) and TooEarly (before ReadyAt).
  - When allowed, `RespawnService:SpawnNow` (`MS:376-392`).
  - Handler at `MS:180-186,398-409`. Refusals are only logged at Debug.
- **Remote:** `RequestRespawnNow` = c2s "ClientReady", owner MatchService, burst 3 at 1/s (`Rem:31,80`). Validator
  `{ClientVersion?}` (`RNR:31-33`).
- **Client state** (`SS:674-687`):
  - Hidden: no info, RESPAWN NOW off, no ready time, or ≤ MinRemaining left;
  - Waiting: before ReadyAt;
  - Ready: from ReadyAt.
- **What presses it:**
  - the card's press area (UiFx Activated, `SS:1671-1685`);
  - **Jump:** `IC:210-211` → `UIC:195-203` → `MH.TryRespawnNow` (`MH:2739-2745`) → `SS:TryRespawnNow`.
    - `UIC` skips it when `EC:BlocksJump`: a pad with the selection inside the Equip frame (`EC:1293-1302`).
    - `MH.TryRespawnNow` needs `_hudAllowed` and RespawnFlow phase Dead.
  - the Equip frame's pad X (`EC:528-536`) and its `Confirm` (`EC:1271-1282`), through
    `EquipController.RespawnNow = hud:TryRespawnNow` (`UIC:205-207`).
- **Sending:**
  1. `host.RequestRespawnNow` (`MH:948-956`) calls `options.OnRespawnNow` (live source only).
  2. That is `EC:BeforeRespawnNow()`, which locks the frame and sends its picks, then
     `Net.Client.Fire("RequestRespawnNow", {})` (`UIC:158-167`).
  3. The respawn cover starts at the press: `RF:Cover("RespawnNow")` (`MH:954`).
- **Keys:**
  - Jump = Space / ButtonA (`InCfg:121-126`).
  - The cap reads `KH.text("Jump", device)` (Glyphs, else "SPACE" / "A": `KH:39,89-111`), and "" on touch
    (`KH:90-92`). MatchHud rewrites it on every device change (`MH:2429-2434`).
- **Touch:**
  - While dead the touch controls are "MapOnly" (`MC:344,440`), so there is no touch Jump.
  - RESPAWN NOW on touch = tapping the card.

### D3. What the countdown counts
- **The digit counts to the READY time** (ReadyAt, else RespawnAt). `remaining = target − ServerNow`, shown as `ceil`,
  "GO" at 0 (`SS:2109-2120`; `readyTime SS:660-670`). **It does not count to the automatic respawn.**
- **The grace:** after 0, "Auto respawn in N" (`autoRespawnText`) counts to RespawnAt while Ready and not pending, only
  with a grace ≥ 0.5 s (`SS:694-705`).
- **Label words** (`SS:718-725,2100-2107`):
  - "Respawn" (dimmed) → "Respawn Now" (green) → "Respawning..." once asked or once the cover has started.
  - Group 310: "RESPAWN IN n" / "RESPAWN NOW" / "RESPAWNING..." (`SS:708-715`).
- **Sounds:**
  - AudioController: "CountdownTick" at 3-2-1 before RespawnReadyAt (`AC:987-1016`), and the splatted cue on the event
    (`AC:22-25`).
  - The binder: "SpecialReady" when Ready (`SS:2093`), the UiFx Confirm / Error cue on a press.
- **The stage map, when open,** counts the same way: "Respawn in N", then "Auto respawn in N" (`SMS:377-387,972-979`).

### D4. The respawn transition (RespawnFlow + SplatWipe)
- **Phases:** Idle / Dead / Covering / Covered / Clearing (`RF:8-19,30`).
  - Dead = HUD hidden, death screen and death cam up (`RF:139-142`).
  - `CanRespawnNow` = phase Dead (`RF:145-147`).
- **Which wipe:** the live InkSplatterScreen has `Screen.SplatWipe` (and `GooWipe`) (inspected), so it is SplatWipe
  (`MH:348-363,484-493`).
- **The timer's cover** starts at `RespawnAt − CoverLead` (`RF:83-88,226-235`).
  - `CoverLead` = `SW.CoverLead` = `InkSplat.scaled(0.35)` = **1.4 s** (`SW:108`, `IS:31,77-79`, `MH:495-498`).
  - Others: GooWipe 0.45 (`GW:88-93`), the splatter's default 0.5 (`RF:73`).
- **SplatWipe timings:** covered at `coverTime` = 0.3 × 4 = 1.2 s (`SW:100,135-137`); Hold 0.12 (`SW:106`); the reveal
  0.45 × 4 = 1.8 s (`SW:101`).
- **The swap:** once covered, it waits for Alive and the new character (at most `CharacterWait` 1.2 s). Then
  `_swapToRound` runs `Splatted:Hide(true)` and `DeathCam:Stop(true)`, and shows the HUD with no transition
  (`RF:245-251`, `MH:1600-1616`).
- **Giving up:** after 1.6 s for a refused RESPAWN NOW, 3 s for the timer; it goes back to Dead (`RF:76-77,252-266`).

**TDM / CTF timeline** (seconds after the splat):

| t (s) | What happens |
|---|---|
| 0 | death screen + death cam |
| 0.55 | the Equip frame opens (E3) |
| 2–4 | the 3-2-1 ticks |
| 5.0 | ReadyAt: "GO", green "Respawn Now", "Auto respawn in 5" |
| 8.6 | RespawnAt − 1.4: the timer's cover starts and the Equip frame locks ("Timer") |
| 9.8 | covered |
| 10.0 | RespawnAt → swap → reveal 1.8 s |

RESPAWN NOW works from 5.0 to 9.7. The cover starts at the press and the server spawns at once.

---

## E. MatchHud wiring

### E1. Policy and binding
- **ScreenPolicy:** `SP:89` SplattedScreen = {Layer "Overlay", Order 0, Transition "Fade", FreeCursor true}.
  - DisplayOrder **22** (`SP:71,146-149`). Fade in 0.18 s / out 0.14 s (`SP:119-124`).
  - Neighbours: StageMapScreen 23 (`SP:90`), LeaderboardQuestsScreen 24 (`SP:92`), EquipScreen 53 (`SP:114`),
    QuestCompleted toast 55, InkSplatterScreen 70 (`SP:115`).
  - Not an OpenWipe screen (pinned: `T.UIKit.OpenWipe.spec:65-84`).
  - Key: `Keys.UiScreens.SplattedScreen = "SplattedScreen"` (`Keys:245`).
- **Binding:** `MH._bindScreens` runs `try(SCREENS.SplattedScreen, …)`, third after GameplayHUD and CombatText.
  It waits up to 40 s for UiScreens (`MH:778-783,942-981`). The host functions:
  - **`SetShown`** (`MH:957-970`) remembers `_splatWanted`.
    - While the stage map is open it only marks `_splatMapHidden`.
    - Otherwise `ui:Show(…, Transition "None")` / `ui:Hide(…, "None" if instant, else "Fade")`.
  - **`IsHudVisible`** = `_hudAllowed`; menus, results and the vote hide it (`MH:971-974`).
  - **`CanRespawn`** = `RF:CanRespawnNow` (`MH:975-977`).
- **Late binding:** `_bindLate` / `_watchLate` (`MH:1636-1688`).
  - A screen not bound within 40 s binds on `UiScreens.Bound` / `Ready`.
  - A late SplattedScreen catches up the current death (`catchUpDeath`, `MH:1620-1629`).
  - A ready UiScreens without it warns "…is not available; that part of the HUD is off" (`MH:1658-1660`).
  - Pinned by `T.Hud.DeathFlow.spec:602-885`.

### E2. Every frame
- **`MH.Step`** (`MH:2399-2653`):
  1. **Device keys:** `SetRespawnKey(KH.text("Jump"))` and `SetHintKey(GS.mapKeyText)` (`MH:2429-2434`). The map
     key is "TAB" only if Tab is bound to Map; otherwise it is Map's own key (`GS:590-606`).
  2. **`stepDeath`** (`MH:2233-2282`).
  3. **`wanted`** (`MH:1985-2019`): while splatted (`RF:HidesHud`), GameplayHUDScreen and CombatTextScreen hide.
  4. **`applyScreens`, then `stepSplatGate`** (`MH:2470-2473`).
  5. **`splatted:Step(frame)`** inside `stepScreen`, which stops a screen after 5 errors (`MH:2284-2297,2628-2632`).
- **`splatGate`** (`MH:2094-2104`) + **`stepSplatGate`** (`MH:2177-2194`): the death screen fades out while the stage
  map is open and back when it closes (pinned: `T.Hud.DeathFlow.spec:581-600`).
- **The Tab leaderboard while splatted** (`MH:2015-2017,2069-2086`):
  - It is wanted when `allowed and boardHeld and not mapHeld`, which includes while splatted.
  - The held key is KeyBinds "Leaderboard" (Tab), or the HUD's board button toggles it.
  - It draws above the death screen (24 > 22).
- **A death that ends without a respawn** (left the round, results, a new source) runs `endDeath` (`MH:1583-1594`;
  `MH:632-633`).
- **DevBridge preview:** the `Prev` "Death" scene (`Prev:11,451-461`):
  - the killer is #4 with the InkSniper, assist #2;
  - the viewer's ReadyAt is now + 5 and RespawnAt adds AutoGrace (`Prev:167-174`);
  - killer #4 has HP 200 / 200, AvatarUserId 0 and **no slot or skin attributes** (`Prev:137-150`).
  - The views: `Inspect().Splatted.View`, `.Respawn`, `.DeathCam` (`MH:2833,2870-2871`).

### E3. The Equip respawn frame (LoadoutSelect) vs the death screen
- **Template:** the live `StarterGui.UI.EquipScreen` has `Version = "LoadoutSelect"`, so EquipViewV3 binds it
  (`EV:36-52`; inspected).
- **When it opens:** once per death, `EMo.T.OpenDelay` **0.55 s** after the client saw `Alive = false` (`EMo:30`,
  `EC:993`). Conditions (`EC:981-1004`):
  - the frame and its `Respawn` attribute are on;
  - the player is deployed and the phase is Playing / FinalPhase;
  - RespawnAt is a number, the mode isn't GunGame, and the profile is loaded;
  - ServerNow < RespawnAt − coverLead − 0.5;
  - no wipe is playing.
- **Where it draws:** **above** the death card (53 vs 22). It also blurs the 3D view with a BlurEffect of Size 6 on
  respawn (`EMo:41`, `EC:386-391`). UI isn't blurred.
- **Hide vs close:**
  - It **hides** (doesn't close) while StageMapScreen or LeaderboardQuestsScreen shows, **or while
    `UiScreens:IsShown("SplattedScreen")` is false** (`EC:956-967`).
  - It locks at RespawnAt − 1.4 ("Timer"), when the player is alive again, on leaving, and on RESPAWN NOW
    (`EC:950-954,1285-1290`).
- **Footprint** (Board = full screen, design px):

  | Part | Size (px) | Position (px) |
  |---|---|---|
  | Header | 696×75 | y 138 |
  | Heading | — | y 221 |
  | Slots | 427×135 | y 368 |
  | List | 693×271 | centre (960,612): x 614–1306, y 477–748 |

  - SpawnBtn, BackBtn and Hint are join-only, hidden on respawn (`EV3:1725-1732`).
  - A respawn list with 2 or more rows scales the content ×0.86 about 100 design px from the top, "above the killer
    card" (`EV3:1395-1397`, `EMo:227`). That rule was designed for today's bottom-centre card (y 701–974).

---

## F. Weapon pictures and names on the client
| Module | API | Skins? | Used by |
|---|---|---|---|
| `WI` (HUD) | `Set(container, id, size?, "Model" \| "Sketch")`: a ViewportFrame "WeaponView" with a clone of `ReplicatedStorage.WeaponModels.<id>` as authored (`WI:206-257`); also `SetTint`, `HasModel`, `Clear` | **no** | the Group 310 disc (`SS:1618`), the kill feed (`GS:2665`, Sketch on polished rows), HUD slots (`GS:3340,3391`; `GHN:1832` Model; the G icon `GHN:1888`), CrateOverlay |
| `LWM` | `icon(container, itemId?, skinId?, tilt?)`: a ViewportFrame "LobbyIcon" keyed "item/skin" (a repeat is skipped), the skin applied by `Shared.Weapons.SkinLook.apply` (`LWM:20,45-53,127-175`) | **yes** | EquipViewV1 / V2 / V3, LoadoutStage, and the Weapons / Loadout / Shop / GunPreview / Inventory screens |
| `EV3.setPicture` | `(render, itemId, skinId, image?)` (exported, `EV3:417`): the uploaded Figma render `EV3.Images` for the default skin, in `EV3.Boxes` (Gun 1.22×0.7 of the cell, −18°) sized by `EV3.PictureSize`; a skinned gun, or one without a render, gets `LWM.icon(label, id, skin, 0)` (`EV3:94-138,385-417`) | yes | LoadoutSelect slots and tiles |
| `WP` | the big spinnable 3D preview: `:SetItem(id, skin)`, stepped every frame (`WP:1-17`) | yes | LoadoutStage, shop, editor |
| Pictograms | `UIC.UI.Icons.forWeapon` / `forSpecial` (`SS:736,744`), `FM.iconFor` (`FM:117-138`) | — | the death card's disc fallback, the kill feed |

- **Render ids** (`EV3:96-106`; EquipViewV2 has the same):

  | Item | Render |
  |---|---|
  | InkAK | 111065336247886 |
  | InkBurstRifle | 124722380147483 |
  | InkShotgun | 130211859010797 |
  | InkSniper | 93123389535738 |
  | InkPistol | 107787265805588 |
  | InkGrenade | 111038891178405 |
  | InkRPG | 78019984292297 |
  | TidalSlam | 124187274230405 |
  | InkTempest | 117359846651815 |

- **Names:** see C4.
- **Rarity, for a coloured name:** `RS.Config.ItemRarity` (new today: LoadoutSelect D5) is read by EV3 / GHN /
  LoadoutModel (`EV3:48-58,189-190`; `GHN:185-196`).
- **Best fit for "the killer's gun, with its skin":** the `EV3.setPicture` rule.
  - The render for the default skin, `LWM.icon` for a skin, and the ability art for specials.
  - Feed it `event.WeaponId` (SubWeaponId for a Bomb, SpecialId for a special) and the skin from the killer's Store
    entry (C4).
  - `WI` cannot draw skins.
  - MatchHud would require `CC.LobbyController.WeaponModels`. EV3 already crosses controllers this way (`EV3:43`).

---

## G. Death camera
- **Start:** `DC.Start(spot, killerId, localId)` from `showDeath`, live source only (`MH:1574-1579`).
  - It takes the camera only from mode "Follow" (`DC:147-178`).
  - Then `SetSpectateTarget(spot)` and `SetMode("Spectate")`.
- **Every frame:** `DC.Step` runs while the RespawnFlow isn't Idle (`MH:2268-2273`). Targets (`DC:70-79,211-255`):
  - Killer (present, alive, has a root): follow them;
  - lost: LastSeen, a latched orbit of their last position;
  - no killer, or self: Spot, an orbit of the splat spot.
  - It searches for the killer's root at most every 0.25 s (`DC:61,186-208`).
- **What the camera does** (`MR:4-12,120-125`; `CamCfg:197-220`):
  1. **Hold 0.7 s on the splat spot**, turning to look at it.
  2. **Swing to the killer:** eased, 0.65 s + 0.004 s per stud, at most 1.2 s.
  3. **Follow from behind and above:** boom 18 studs; pivot 2.6 studs above the feet ("their chest sits mid-screen,
     clear of the death card at the bottom"); pitch −15°; yaw follows the killer's facing.
  - Without a killer it orbits the spot instead: radius 20, height 10, 9°/s.
  - A lost killer gets a 0.9 s swing into an orbit.
- **Blends:** into Spectate 0.55 s, Spectate → Follow 0.7 s (`CamCfg:186-187`, `CamC:850-866`). FOV kick −6
  (`CamCfg:141-142`, `CamC:551`).
- **Stop:** `Stop(true)` cuts back to the player at the swap, under the cover (`DC:261-273`, `MH:1605`).

---

## H. Specs that pin the death screen

### H1. `T.Hud.SplattedScreen.spec` (1037 lines, 718743976): 33 tests
- **The rig:**
  - `ScreenCloner.CloneScreen(StarterGui.UI.SplattedScreen, host, 22)`, renamed "SplattedScreen".
  - A fake host that logs Requests / Shown / CanRespawn (`:87-126`).
  - DeathInfo: Juno, InkSniper, magenta, KillerUserId 156, ReadyAt = DIED + 5, RespawnAt + GRACE (`:128-138`).
  - The rollback uses `Drafts.SplattedScreen_Group310` (`:59-65`).

| Line | Test | Requires |
|---|---|---|
| 159-339 | 11 timeline tests (flood, words, ready / auto rules, goo, splat, drips) | the pure functions only |
| 357 | names the killer, their weapon and its pictogram | `headlineFor` (+ "The sea", "Enemy ink", "Splatted!") |
| 385 | the template has every part the screen drives | see the list below |
| 427 | drives the screen in place | Layout "Deathscreen"; FloodTop Z > Border, < SplatCard, **< SuperJumpHint** |
| 458 | drips drip in the killer's ink | `Border.Drips` with `Grow` on each, tint / Shine pairs, InkStem colours, `DripNNFall` falling |
| 516 | works without a template | Built false |
| 534 | hit + border + card painted | `Screen.InkHit`, FloodTop hidden, `TileR0C0` + Shine, `SplatCard.Splat` / `Droplet` / `Splat.Shine` colours, `KillerName.Text` + `.Shadow` = "Juno", Photo headshot url, Glyph hidden |
| 581 | FullMotion | gui attribute `FullMotion = true`; drops fall under Reduce Motion |
| 623 | MotionStyle Goo (on a copy) | Flood 0, FloodTop colour = ink × BaseShade, no InkHit |
| 647 | person icon without an avatar | Glyph visible, `KillerName.Text` "The sea" |
| 662 | counts down on the server clock | Count, `Countdown.Well.Seconds` "GO" |
| 675 | hides at once under the cover | the Shown log, Enabled false |
| 691 | a new splat starts in the new ink | InkColor, Hit, Waiting |
| 714 | dims Respawn, then green; one request per press | RespawnLabel text / colour, **`Countdown.RespawnButton`** Active, AutoText, 2 s pending |
| 760 | no press while the transition runs | RespawnButton inactive, "Respawning..." |
| 778 | nothing without a timer / request hook | RespawnLabel "Respawn", RespawnButton inactive |
| 796 | Auto respawn in n | **`SplatCard.AutoRespawn` under RespawnLabel** (same font, same X, lower, smaller) |
| 838 | frees the cursor only while the button is up | WantsCursor |
| 849 | the device's keys | **`Countdown.RespawnKey`** (+ `Key`); **SuperJumpHint `HoldLabel` "Tap" / "Hold", `TabKey.Keycap.Key` "MAP" / "TAB"** |
| 877, 931 | entrance roles in order (Splat, Name, Tag, Droplet, Avatar, Countdown, Label, Hint); Goo jelly | `cardMotion` |
| 954 | plays it on the template | SplatCard hidden at 0.1 s; `Splat.EnterScale`; SuperJumpHint hidden, then home; every card child back to its authored Position / Rotation with EnterScale 1; `AvatarWell.EnterScale` |
| 1012 | rollback: drives Group 310 | `Drafts.SplattedScreen_Group310`: `InkBorder.Border.TopLeft`, `SplatBanner.PlayerName.Text`, `Badge.Count.Text`, "RESPAWN IN n" |

**Parts the template test (`:385-425`) requires:**
- `Border.TileR0C0.Shine`, `Border.TileR2C2.Shine`;
- `SplatCard.Splat.Shine`, `SplatCard.Droplet.Shine`, `SplatCard.SplattedBy`, `SplatCard.KillerName.Text`;
- `SplatCard.AvatarWell.AvatarClip.Photo` / `Glyph`, `SplatCard.Countdown.Well.Seconds`, `SplatCard.RespawnLabel`;
- **`SuperJumpHint.Pill.Outline.HoldLabel`, `SuperJumpHint.TabKey.Keycap.Key`**.

It also checks: no InkBorder; `BaseShade` is a number; Splat / Droplet have `InkTint`; every tile's Shine is
`NoTint`; every GuiObject is anchored 0.5, 0.5; Group 310 is still parked.

### H2. Other specs
- **`T.Hud.DeathFlow.spec`** (885 lines, 3840265661):
  - DeathCam (`:161-308`), RespawnFlow (`:310-485`), death detection (`:486-566`);
  - the screen policy while splatted (`:567-601`: `wanted` hides HUD + CombatText; `splatGate`);
  - late-bound screens (`:602-885`). These use `screenCopy(SCREENS.SplattedScreen)`, and **`:806` needs a
    `SplatCard`** somewhere in the bound screen.
- **`T.Hud.RespawnGrace.spec`** (291, 3916354726):
  - Store (`:60`), RespawnFlow (`:104,119`), StageMapScreen (`:136`), the Preview Death scene (`:153`).
  - **MatchHud → death screen (`:210-288`)** clones the live template and expects `Splatted.View.Count` "3" → "GO",
    RespawnNow Waiting → Ready, ButtonText "Respawn Now", AutoText "Auto respawn in 5".
- **`T.Hud.HudCues.spec:110-121`:** binds a SplattedScreen copy in its fake UiScreens.
- **`T.Hud.Integration.HudLive.spec:129-142`:** a live round with a "Splatted" checkpoint.
- **`T.Hud.Emote.spec:293`:** the EmoteWheel's DisplayOrder must be below SplattedScreen's.
- **`T.UIKit.UiScreens.spec`:**
  - 21 screens with unique display orders (`:32-38`);
  - CombatText < SplattedScreen (`:58`);
  - SplattedScreen frees the cursor (`:90-92`);
  - every screen has DesignWidth / DesignHeight (`:259-268`) and clones script-free and complete (`:270-282`).
- **Screen counts:** `T.UIKit.Contracts.spec:248-258` (21 `Keys.UiScreens`; `:220-243` record attributes incl.
  HP / MaxHP / Weapon* / Skin*) and `T.UIKit.Integration.UiTemplatesLive.spec:62` (≥ 21).
- **`T.UIKit.OpenWipe.spec:65-84`:** SplattedScreen is not an OpenWipe screen.
- **`T.UIKit.UiPreload.spec:230-255`:** `SplattedScreen.Screen.Border.TileR0C0`'s image is preloaded. The check is
  skipped if the part is gone.
- **Behaviour only, no template parts:**
  - `T.Match.RespawnNow.spec` (rules, the remote, 5 + 5 for the rotation modes);
  - `T.Respawn.FastRespawn.spec`, `T.Damage.RespawnGrace.spec`;
  - `T.UIKit.SplatWipe.spec` / `GooWipe.spec`;
  - `T.InputCamera.DeathCamRig.spec:94-106` (FollowPivotHeight between 1.5 and 4: "above the death card");
  - `T.Damage.DamageModel.spec:208-220` (the exact event table);
  - `T.Hud.Integration.KillFeedLive.spec` (event names), `T.Hud.FeedModel.spec`;
  - `T.Damage.NoClientDamage.spec:18-20`, `T.QA.Integration.RemoteFuzz.spec:63` (RequestRespawnNow).

### H3. Specs the new template would break
- **`T.Hud.SplattedScreen.spec`:**
  - `:385` (part list incl. SuperJumpHint), `:427` (the hint's ZIndex);
  - `:714` / `:760` / `:778` (`Countdown.RespawnButton`), `:796` (AutoRespawn under RespawnLabel);
  - `:849` (RespawnKey + hint keys), `:954` (the hint's home);
  - `:534` / `:647` (card part paths), and `:1012` if Group 310 stops being the rollback.
- **`T.Hud.DeathFlow.spec:806`:** SplatCard.
- **`T.Hud.RespawnGrace.spec:265-279`:** the View fields, only if they are renamed.
- **`T.UIKit.UiPreload.spec:245`:** only if the border tiles are renamed.
- **`T.Damage.DamageModel.spec:208-220`:** only if a field is added to the event.

---

## I. Gaps and risks for the new design
1. **No killer id in DeathInfo** (`SS:203-214`, `MH:1485-1520`).
   - The HP bar needs `KillerId` in DeathInfo, or a host callback reading `store:Get(id)` every Step.
   - Fields needed: `HP`, `MaxHP`, `Alive`, `Present`.
   - The data itself is live (C5).
2. **No skin in the event.**
   - Derive it on the client from the killer's Store slots (C4, like `MM:1998-2017`).
   - Adding it to the event touches `DM`, `Combat` and `T.Damage.DamageModel.spec:208-220`.
   - Bots, killers who left, Bomb (SubWeaponId) and specials each need a rule.
3. **Many splats have no gun** (C6):
   - specials (SpecialId only);
   - credited sea / falls (a killer, but "The sea");
   - uncredited / System (no killer, no HP, no avatar).
   - The Render, the HP bar and "Splatted by …" each need a fallback per row.
4. **"Splatted by Ink Blaster" is not a real name.** Use `Catalog.weapon` / `subName` / `specialName` (C4).
   - Today the Deathscreen draws no weapon name.
   - `applyInfo` already fills a `SplatCard.WeaponName` TextLabel if one exists (`SS:1374,1584-1587`), but without the
     "Splatted by " prefix.
5. **Removing the Super Jump pill makes the binder build one.**
   - `buildHint` creates it (`SS:1256,864-905`) and the Deathscreen step shows it (`SS:2208-2219`).
   - The RespawnKey cap is copied from that pill's TabKey (`SS:1235-1250`), else a code-built cap (`SS:1252-1254`).
   - So a V2 binder (or a dispatcher) is needed. `SetHintKey` must stay callable (`MH:2433`).
   - Touch players lose the "Tap MAP" line. The touch MAP button still shows (`MC:344`).
6. **The press area is wired to `Countdown`.**
   - It is a TextButton sized for the well + label (`SS:1204-1219`).
   - The new SPAWN ImageButton should be the target. UiScreens already UiFx-binds template buttons (`US:12`,
     `UiFx:1379-1388`), and `UiFx.Button` merges options on a second call (`UiFx:1185-1198`).
   - Everything that today targets `RespawnLabel` must move to SPAWN: the green colour, the dim, the ready pop and the
     flash (`SS:1910-1977`).
   - The digit on SPAWN's corner reads "GO" at 0 (`SS:2120`). Decide whether it hides at 0 or switches to the
     auto-respawn seconds.
   - "Auto respawn in N" is placed under RespawnLabel (`SS:1305-1332`). It needs a new home, or it goes.
7. **The border's falling drops use `SplatCard.Droplet`** (`SS:1149,1014-1055`).
   - Keep a `Droplet` (+ `Shine`) in the new card, or give the binder another source.
   - Otherwise no drop falls. The FullMotion spec (`:581`) counts falling drops.
8. **Entrance roles go by name** (`SS:160-161,1289-1299`). New parts get the generic "Card" fade.
   - The splat group turns about `Splat`'s centre using the card's aspect (`SS:1276-1288`).
   - The camera's framing note assumes a bottom card (`CamCfg:206-207`). A bottom-right card is fine for it.
9. **Overlap with the LoadoutSelect respawn frame.**
   - It draws above (53 vs 22). Its list spans x 614–1306, y 477–748, and its ×0.86 fit was tuned for the old card
     (`EV3:1395-1397`). The Tab board (24) also draws above.
   - The frame hides whenever the death screen isn't shown (`EC:957`), so the ScreenGui must keep the name
     `SplattedScreen`.
10. **`Update` re-applies everything** (`MH:2262-2266` → `applyInfo`).
    - A new binder must not restart the gun render or the HP-bar entrance on Update.
    - `LWM.icon` skips a repeat of the same item and skin (`LWM:128-132`).
11. **Phones and the safe area.**
    - The gui uses `ScreenInsets = None` + `IgnoreGuiInset` (A1), so a bottom-right card can sit under rounded
      corners or the home bar.
    - This screen has no Touch* phone attributes.
12. **Swap and rollback.**
    - Keep the registered name: Keys plus the 21-screen counts (`T.UIKit.UiScreens.spec:38`,
      `T.UIKit.Contracts.spec:258`).
    - Park today's template, e.g. as `Drafts.SplattedScreen_Deathscreen`.
    - `Drafts.SplattedScreen_Group310` must stay for `T.Hud.SplattedScreen.spec:1012`, or that test moves.
    - The go-live dispatcher pattern fits: V1 = today's binder for Group310 / Deathscreen.
13. **Live HP behaviour.**
    - HP replicates at up to 10 Hz while regenerating, and refills within seconds.
    - A killer who dies shows 0 and not Alive. A removed bot's HP goes stale (`Present = false`).
    - EnemyBars' easing, ghost and flash (`EB:445-464`) are the model for a smooth bar.
14. **The preview can't show the new parts yet.**
    - The DevBridge "Death" killer (#4) has full HP and no Weapon* / Skin* attributes (`Prev:137-150`).
    - Give it slots, a skin and lower HP to see the gun picture and the HP bar in Studio.
