# Settings · NewInkShot (5 tabs) → live code map

Written 2026-11-18, read-only (no Studio, no edits other than this file). Paths are relative to
`/Users/liamsantos/Roblox Splatoon/reference/`. "L123" = line 123 of the file named in §A.

Status legend: ✅ live as-is · ✅≈ live, but the control or unit differs · 🆕 small client work (a new
`SettingsConfig` field + one simple reader) · 🔧 needs a new system.

---

## A. Sources used

**How the "newest live copy" was chosen.** On 2026-11-14 02:36Z (= 11-13 21:36 local) the dead-code scan recorded
every live script's bytes and checksum (`h*31+byte mod 2^32`) in `audit_cleanup/dead_code/status_0236Z.tsv`. It also
saved exact copies as `audit_cleanup/dead_code/dump/src/s<checksum>_<bytes>.lua`. I checked every file below against
that manifest. All of them match it, with one exception: **SettingsFinal**. Its last two edits (audit rounds 7–8, 22:44
and 23:05 local) came after the scan, so I used the round-8 `after` copy. Its checksum, 687002191, equals the final
value in `audit-hud-ui/CHANGES.md` L986 ("SettingsFinal 209820269 -> 687002191").

No copy of these modules is dated after 11-14. The later builds (Weapon Loadout, Select A Mode, Inventory tabs, Pick A
Map, Party Invite) did not touch them. Their CODE_MAPs cite the same 11-14 dump, for example
`select_a_mode_plan/code_map/CODE_MAP.md` L225 and `weapon_loadout_plan/code_map/CODE_MAP.md` L245.

**Trap:** several files are the newest *by mtime* but are not live. These are the `audit_cleanup/dead_code/test_dump/src/*`
copies of FinalLayout, KeyBinds, KeyBindsController, AudioController and SettingsConfig (11-13 21:31–21:32). They are
re-copies of **older** versions: 20370 / 29815 / 14287 / 48778 / 7480 B, while the scan has 20453 / 30164 / 16633 /
50292 / 8062 B. I did not use them. The 7480 B SettingsConfig, which every `*SettingsConfig*.lua` mirror holds, lacks
`MissionsPanel`.

| Module (live path) | File used | mtime | bytes | = 11-14 scan? |
|---|---|---|---|---|
| `…UIController.Menus.Screens.SettingsFinal` | `audit_cleanup/audit-hud-ui/after/StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal.lua` | 2026-11-13 23:05 | 133463 | newer (687002191, round 8) |
| `…Menus.Screens.Settings` (facade) | `audit_cleanup/audit-hud-ui/after/…Menus.Screens.Settings.lua` | 2026-11-12 16:59 | 7349 | yes (826277414) |
| `…Menus.Model.FinalLayout` | `audit_cleanup/audit-hud-ui/after/…Menus.Model.FinalLayout.lua` | 2026-11-13 08:05 | 20453 | yes (1595043086) |
| `…Menus.Model.FinalRows` | `audit_cleanup/dead_code/test_dump/src/…Menus.Model.FinalRows.lua` | 2026-11-13 21:32 | 111449 | yes (1281944763) |
| `…Menus.Model.SettingsMotion` | `audit_cleanup/dead_code/test_dump/src/…Menus.Model.SettingsMotion.lua` (byte-identical to `final_settings/build/coordinator/SettingsMotion.lua`) | 2026-11-13 21:32 | 8717 | yes (4280265712) |
| `…Menus.Model.SettingsLayout` | `audit_cleanup/dead_code/test_dump/src/…Menus.Model.SettingsLayout.lua` | 2026-11-13 21:32 | 17977 | yes (834626416) |
| `…Menus.Model.SettingsBinding` | `audit_cleanup/audit-hud-ui/after/…Menus.Model.SettingsBinding.lua` | 2026-11-12 16:59 | 7742 | yes |
| `…UIController.Menus` (menu facade) | `audit_cleanup/audit-hud-ui/after/…UIController.Menus.lua` | 2026-11-12 16:59 | 78402 | yes (1164436075) |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `audit_cleanup/dead_code/dump/src/s3665448808_8062.lua` (pulled from Studio by the scan) | 2026-11-13 21:38 | 8062 | yes |
| `ReplicatedStorage.Shared.Input.KeyBinds` | `audit_cleanup/audit-gameplay/after/ReplicatedStorage.Shared.Input.KeyBinds.lua` (round5/after 19:37 identical) | 2026-11-13 19:10 | 30164 | yes (48962823) |
| `…Controllers.KeyBindsController` | `audit_cleanup/audit-gameplay/after/…KeyBindsController.lua` | 2026-11-13 16:16 | 16633 | yes (426793604) |
| `…Controllers.AudioController` | `audit_cleanup/audit-gameplay/after/…AudioController.lua` | 2026-11-13 19:10 | 50292 | yes (475232051) |
| `…DisplaySettingsController` (+ `.UiScaler`, `.Shadows`, `.FpsCounter`) | `audit_cleanup/dead_code/test_dump/src/…DisplaySettingsController*.lua` | 2026-11-13 21:32 | 9739 / 11434 / 2800 / 7942 | yes |
| `Shared.Config.CrosshairConfig` | `audit_cleanup/dead_code/test_dump/src/ReplicatedStorage.Shared.Config.CrosshairConfig.lua` | 2026-11-13 21:31 | 21228 | yes |
| `Shared.Config.CameraConfig` | `audit_cleanup/dead_code/test_dump/src/ReplicatedStorage.Shared.Config.CameraConfig.lua` | 2026-11-13 21:31 | 31281 | yes |
| `Shared.Config.InputConfig` | `audit_cleanup/dead_code/dump/src/s3571600716_20692.lua` | 2026-11-13 21:37 | 20692 | yes |
| `Shared.Config.TeamConfig` | `…/dump/src/s60507614_3387.lua` | 2026-11-13 21:37 | 3387 | yes |
| `Shared.Config.FXConfig` | `…/dump/src/s4142395065_36635.lua` | 2026-11-13 21:37 | 36635 | yes |
| `Shared.Config.WeaponConfig` | `…/dump/src/s3220521057_36297.lua` | 2026-11-13 21:37 | 36297 | yes |
| `Shared.Config.TouchConfig` | `…/dump/src/s1241545214_11326.lua` | 2026-11-13 21:37 | 11326 | yes |
| `Shared.Config.LobbyPlateConfig` | `…/dump/src/s4168517481_5543.lua` | 2026-11-13 21:37 | 5543 | yes |
| `Shared.Config.InspectConfig` | `…/dump/src/s3955580104_9623.lua` | 2026-11-13 21:37 | 9623 | yes |
| `Shared.Types.Player` | `…/dump/src/s3792432726_10676.lua` | 2026-11-13 21:38 | 10676 | yes |
| `Shared.Types.Combat` | `…/dump/src/s3908177119_6765.lua` | 2026-11-13 21:37 | 6765 | yes |
| `Server…DataService.SettingsSchema` | `…/dump/src/s2773865602_5792.lua` | 2026-11-13 21:37 | 5792 | yes |
| `Server…AvatarService.TemplateBuilder` | `…/dump/src/s4259705553_18000.lua` | 2026-11-13 21:37 | 18000 | yes |
| `Server…AdminService.Commands.nametags` | `…/dump/src/s3366162168_3414.lua` | 2026-11-13 21:37 | 3414 | yes |
| `…SettingsController` / `.SettingsSchema` | `…/dump/src/s1397022980_6442.lua` / `s835187634_2669.lua` | 2026-11-13 21:36 | 6442 / 2669 | yes |
| `…CameraController` / `.FirstPerson` | `…/dump/src/s831888873_61262.lua` / `s3102776287_20831.lua` | 2026-11-13 21:36 | 61262 / 20831 | yes |
| `…InputController` / `.InputProcessor` | `…/dump/src/s3652072895_44619.lua` / `s3962586540_42480.lua` | 2026-11-13 21:36 | 44619 / 42480 | yes |
| `…FXController` / `.ScreenFx` | `…/dump/src/s3342032859_99782.lua` / `s4002631345_8387.lua` | 2026-11-13 21:36 | 99782 / 8387 | yes |
| `…WeaponController.InspectVignette` / `.AimSettings` | `…/dump/src/s2096434553_3426.lua` / `s828417118_4889.lua` | 2026-11-13 21:36 | 3426 / 4889 | yes |
| `…CharacterVisualController.TeamOutline` | `…/dump/src/s2163498303_5482.lua` | 2026-11-13 21:36 | 5482 | yes |
| `Client.Rendering.PaintRenderer.InkPalette` | `…/dump/src/s2270299940_13037.lua` | 2026-11-13 21:37 | 13037 | yes |
| `…UIController.MatchHud` | `…/dump/src/s28609225_165363.lua` | 2026-11-13 21:36 | 165363 | yes |
| `…MatchHud.Screens.CrosshairRig` / `.CrosshairPreview` | `…/dump/src/s751885590_94142.lua` / `s1814354628_10224.lua` | 2026-11-13 21:36 | 94142 / 10224 | yes |
| `…MatchHud.Screens.CombatTextScreen` | `…/dump/src/s1382609662_100352.lua` | 2026-11-13 21:36 | 100352 | yes |
| `…MatchHud.Screens.EnemyBars` | `…/dump/src/s3335408309_29694.lua` | 2026-11-13 21:36 | 29694 | yes |
| `…MatchHud.Screens.GameplayScreen` | `…/dump/src/s90158967_105781.lua` | 2026-11-13 21:36 | 105781 | yes |
| `…MatchHud.Models.DamageArcModel` | `…/dump/src/s790706879_9390.lua` | 2026-11-13 21:36 | 9390 | yes |
| `…Menus.Screens.SettingsInkShot` / `Model.InkShotLayout` | `…/dump/src/s1462347791_75788.lua` / `s2702791779_13491.lua` | 2026-11-13 21:36 | 75788 / 13491 | yes |
| `…UiScreens.ScreenPolicy` / `.OpenWipe` | `…/dump/src/s2929453656_12632.lua` / `s857187326_10754.lua` | 2026-11-13 21:36 | 12632 / 10754 | yes |
| `…LobbyController` / `.InputRouting` | `…/dump/src/s3045770531_148224.lua` / `s1160459010_4416.lua` | 2026-11-13 21:36 | 148224 / 4416 | yes |
| `…MobileController` | `…/dump/src/s538673065_44670.lua` | 2026-11-13 21:36 | 44670 | yes |
| `…TitleController` | `…/dump/src/s3359938720_15810.lua` | 2026-11-13 21:37 | 15810 | yes |

Records read:

| File | mtime | bytes |
|---|---|---|
| `audit_cleanup/dead_code/status_0236Z.tsv` (live manifest) | 2026-11-13 22:12 | 222340 |
| `audit_cleanup/audit-hud-ui/CHANGES.md` | 2026-11-13 23:35 | 102416 |
| `final_settings/PLAN.md` (§4 field map, §8 D1–D22) | 2026-11-03 07:40 | 37480 |
| `final_settings/build/CONTRACT.md` | 2026-11-02 20:15 | 17244 |
| `final_settings/build/coordinator/CHANGES.md` | 2026-11-03 07:40 | 14618 |
| `camera_view_setting/build/CHANGES.md` | 2026-11-11 21:15 | 15499 |
| `settings_tabs_screen/NOTES.md` (the 11-17 rough mapping, checked here) | 2026-11-17 15:11 | 9117 |
| `settings_tabs_screen/ref_1_general … ref_5_audio.webp` (frame captions read from them) | 2026-11-17 14:24 | 124–155 KB |
| `settings_newinkshot/source/user_screenshot.webp` (the 5 Figma boards) | 2026-11-18 14:58 | 134476 |
| memory: final-settings-build.md, titles-plan.md, damage-numbers-pop.md, hit-markers-kill-streak.md | — | — |

---

## B. Row → game table

Notes that apply to every row:

- **Units.** Live values stay in game units (FinalSettings D3, `final_settings/PLAN.md` §8). The frame's numbers
  ("85.0", "1.2", "0.1", "100.0%") are the reference game's placeholders.
- **Row controls that exist.** FinalRows can build only Slider, Toggle, Picker, Stepper (touch), Key, Header and Preview
  rows (`FinalRows.kindOf` L459-482).
- **Row controls that don't exist.** A slider has no on-screen − / + buttons: it has only `Track / Fill / Knob / Value`
  parts (FinalRows prototype L642-736). There is no dropdown and no colour-swatch row kind.
- **Slider steps.** They come from `SettingsLayout` STEP L77-82: Multiplier 0.05, Percent 0.05, Degrees 1, Number 1.

### GENERAL
| Row | Control (frame) | Live field | Live type / range / step / unit / default | Read by | Status | Notes |
|---|---|---|---|---|---|---|
| FIELD OF VIEW | slider, − / +, value box "85.0" | `FieldOfView` | number 65–100, step 1 (Format "Degrees", SettingsLayout L145). **Horizontal** degrees at 16:9, "Hor+" (CameraConfig L149-151). Default 82 (SettingsConfig L54). FinalSettings shows "82" (Display "Number", FinalLayout L125; `formatValue` L381-393). ◀▶ moves ±1. | CameraController render step: `GetValue("FieldOfView")` → `FirstPerson.fov` → `CameraMath.horizontalToVerticalFov` (CameraController L798-800). In first person it adds FovExtra 30, up to a cap of 125 (CameraConfig L389-390), so 82 becomes 112. Also read by FOV kicks (L1139), FpsViewModel and the Showroom camera. | ✅≈ | Display differs: one decimal vs whole degrees. Matches default to first person (`MatchView` "First"), so the FOV the player feels is setting + 30. The − / + buttons are new UI. |
| CONTROLLER SENSITIVITY | slider "1.2" | `GamepadSensitivity` | number 0.2–3.0, step 0.05 (Multiplier), default 1 (SettingsConfig L51). Shown as "1.00" (Display "Decimal", 2 dp). | InputProcessor.Update: yaw and pitch rates × GamepadSensitivity (InputProcessor L917-919). InputConfig.Gamepad gives YawRate 206.26°/s and PitchRate 137.51°/s. Also read by Showroom.Range.Input L368. | ✅≈ | Live has **one** SENSITIVITY row that edits the field of the device in use. Its DeviceKeys (FinalLayout L149-153) are KeyboardMouse → `MouseSensitivity`, Gamepad → `GamepadSensitivity`, Touch → `TouchSensitivity`. A controller-only row must pin `Key = "GamepadSensitivity"` without DeviceKeys, which leaves mouse and touch sensitivity without a row (§D). The frame shows 1 decimal; live shows 2. |
| CONTROLLER DEADZONE | slider "0.1" | **none** | Fixed constants in InputConfig.Gamepad (L487-492, deep-frozen): MoveDeadZone 0.14 (outer 0.95) and LookDeadZone 0.11 (outer 0.96). | InputProcessor applies them via `radialDeadZone`: left stick L309, right stick L894. Showroom.Range.Input reads `pad.LookDeadZone`, falling back to 0.11. | 🆕 | Add a number field (e.g. 0–0.5, default 0.11 = today's look dead zone). InputController passes it in ProcessorSettings the way it passes `GamepadSensitivity` (InputController L171 / L410; InputProcessor L96 / L569), and InputProcessor uses it instead of the constant. The lobby and menu sticks have their own dead zones: LobbyWalk 0.2, Showroom 0.15, emote wheel 0.5, PlayerConfig CursorStickDeadZone 0.15. |
| AUTO FIRE | toggle (on), caption "AUTOMATICALLY FIRE WHEN AIMING AT ENEMIES" | **none** | — | Nothing auto-fires. Closest: `AimAssist` (boolean, default true; pad and touch only; `AimSolver.deviceStrength`, CameraController L553). `ReticleState.TargetHostile` (Types.Combat L101, set in WeaponClient L354) knows when an enemy is under the crosshair. | 🔧 | `Weapons.Archetypes.Common.AutoFire` is only the hold-to-repeat cooldown of automatic guns. The Ink Pistol is semi-auto, and the server requires one trigger press per shot (WeaponConfig L166-171 `SemiAuto.PressSlack`, L238-261). This row needs: a client auto-trigger (press Fire while TargetHostile, through InputController's virtual actions), a rule for semi-auto guns, and a device policy (all devices, as in the reference, or touch only). |
| SCROLL WHEEL EQUIP | toggle (on) | **none** | Fixed constant `InputConfig.Mouse.WheelCyclesSlots = true`, WheelInterval 0.08 s (InputConfig L466-474). | `InputProcessor.HandleWheel` (L727-747): wheel up = SlotPrevious, wheel down = SlotNext. Glyphs shows "WHEEL". | 🆕 | The behaviour exists and is always on. Add a boolean field (default true = today), and have HandleWheel check it next to the constant (InputController hands settings to the processor, as it does for ToggleAim). |
| TOGGLE MATCH INFO | toggle (off); info: "pressing the Match info bind toggles the screen…" | **none** | — | `MatchHud.boardHeld` (L2718-2735) shows the score-board (`LeaderboardQuestsScreen`, MatchHud L258; ScreenPolicy Overlay 22) **while** the KeyBinds "Leaderboard" key is held (Tab; `KeyBinds.IsHeld("Leaderboard")`). The HUD's Score-Board click and the touch BOARD button already *toggle* it through `_boardToggled` (MatchHud L883-885, L1029-1033). | 🆕 | Keyboard is hold-only today. Add a boolean field (default false = hold); when it is on, a Tab press flips `_boardToggled` instead of using the held state. A pad has no score-board key (KeyHints: Scoreboard Gamepad = ""). |
| SAFE AREA | dropdown "CONTROLL[ER]", caption "CHOOSE WHEN UI STAYS INSIDE THE SCREEN SAFE AREA" | **none** | — | Each screen decides for itself. ScreenGuis use `ScreenInsets = DeviceSafeInsets`; the Settings template does (coordinator CHANGES L59). TV title-safe scaling applies **only on a ten-foot interface**: SettingsFinal TV_SCALE 0.92 (L94; `_computeLayout` L1118-1123 checks `Gamepad and IsTenFootInterface`), InventoryScreenFinal / Pages (board ×0.92), ShopFinal / ShopPage `ShopLayout.ConsoleScale` 0.92, Showroom.Range `Hud.ConsoleScale` 0.92, GamemodesLayout (90 % title-safe ×1.12), lobby HudPolished (TvSafe 90 %, TvScale 1.12). The nearest player setting is `UiScale` (0.8–1.2, UiScaler). | 🔧 | There is no player option. "CONTROLLER" probably means "use the console (title-safe) layout whenever a pad is the device". That needs one shared rule, a helper called in place of each screen's own `_tenFoot()` / `IsTenFootInterface`, across at least 7 layout modules and the HUD. |

### VISUALS
| Row | Control | Live field | Live type / default | Read by | Status | Notes |
|---|---|---|---|---|---|---|
| SHADOWS | toggle (on) | `Shadows` | boolean, default true (SettingsConfig L92) | `DisplaySettingsController.Shadows`: off forces `Lighting.GlobalShadows = false` on this client; on restores the place's own value (DisplaySettingsController header) | ✅ | Live row: GRAPHICS › SHADOWS, "Turn off for a big FPS boost" (FinalLayout L126). |
| REDUCED VIGNETTES | toggle (off) | **none** | — | Edge effects that exist today: **InspectVignette** (edge darkening 0.16 during the Showcase inspect; InspectConfig L82, WeaponController L1009). **GameplayScreen LowHealthEdge**: red edges pulse at ≤ 30 % HP (`lowHealthAlpha` L1627); Reduce Motion only stops the pulse. **GameplayScreen EnemyInkBorder** while you stand in enemy ink (L1454). **ScreenFx** kill-confirm edge flash and hurt contrast pulse. Also the CrateOverlay soft vignette (Legendary+), the Showroom scope vignette, and the loading screen's tint vignette. | 🆕 | Add a boolean field (default false). InspectVignette.set, GameplayScreen's edge alpha and ScreenFx's flash / pulse each multiply by it. GameplayScreen runs beside GameplayHUDNew (MatchHud L1006-1012). Whether the live HUD template still has `Overlays.LowHealthEdge` cannot be checked in the mirrors. |
| SHOW DEATH EFFECTS | toggle (on) | **none** (closest: `Particles`) | `Particles` is an enum Low / Medium / High, default High; it only caps particle counts (Quality.capParams, FXController L1939-1943) | `FXController.playDeathBurst` (L707) plays `FXConfig.Effects.DeathBurst` (L477): the burst part, the "Death" goo strings, a ripple and a mist. It is `Critical = true`, so the effect budget never drops it (L534). | 🆕 | Add a boolean field (default true); `playDeathBurst` returns early, or plays a small pop, when it is off. Decide whether it also covers the victim's own death screen (DeathScreenFinal goo and drips). The reference caption says "when players die". |
| PREFERRED TEAM COLOR | dropdown "DYNAMIC" | `ColorblindInks` (closest) | boolean, default false (SettingsConfig L64) | `PaintRenderer.InkPalette` remaps on the client: your ink → Sun #ffd21a, every other owner → Sea #2a52ff (TeamConfig.ColorblindPalette L74). `CharacterVisualController.TeamOutline` does the same for outlines. | ✅≈ | A toggle vs a dropdown. DYNAMIC = today's match palette: the server picks one of 5 (TangerineCobalt by default, BubblegumMint, LemonGrape, AquaCherry, LimeMagenta; TeamConfig L64-72). DYNAMIC and a "colour-blind" option map onto the live boolean. More fixed colours need an enum field plus a more general InkPalette / TeamOutline remap (🆕). FinalSettings D6 noted that new palettes mean new art. |
| SHOW NAMETAGS | toggle (on) | **none** | — | Roblox's own names are off (AvatarService.TemplateBuilder L208-211, DisplayDistanceType None). Names over heads come from: **EnemyBars** (the enemy's `PlayerName` above its bar while aimed at or hurt; teammates while hurt; EnemyBars header, L266), **TitleController.OverheadTitles** (cosmetic titles), **LobbyWalk** name tags (L684; LobbyPlateConfig NameTag Height 4.4, MaxDistance 90), and the admin `nametags` command (AdminController.NameTags). | 🆕 | Add a boolean field (default true) that hides EnemyBars' PlayerName, the overhead titles (`handle:SetShown(false)`) and the lobby walker tags. The 10-12 "name tags" plan became TITLES; the admin `nametags` tool is a separate feature (memory titles-plan.md). |
| SHOW VERIFIED BADGE | toggle (on), caption "ENABLE OR DISABLE YOUR VERIFIED BADGE" | **none** | — | Nothing. No live script reads `HasVerifiedBadge` or draws the verified glyph (searched all 1,987 scripts in the dump). | 🔧 | The badge has to exist first, in the name surfaces: leaderboard rows, kill feed, roster, EnemyBars. Because it is *your* badge that others see, it also needs a replicated per-player preference (the server sets a player attribute from the setting). |
| DAMAGE MARKER TYPE | dropdown "STATIC" | **none** | Only dev switches on the template: `DamageNumbers.Look` = "Pop" (the default), "Ink" or "Classic" (`lookOf`, CombatTextScreen L929-941); `Stack` (default true: every hit is its own stacked number, StackMax 3; false = one running total; `stackedOf` L920-926) | CombatTextScreen (HudText layer) | 🆕 | Add an enum field, read in `lookOf` / `stackedOf` before the template attributes. "STATIC" is closest to Pop with Stack = false (one running total pinned at the shoulder). Look and Stack are template attributes today, so they apply to everyone, not per player. |

### KEYBINDS (the 8 rows visible in the frame; the list scrolls)
| Row | Frame keys | Live action (FinalSettings label) | Live keys: main / spare | Pad (fixed) | Status | Notes |
|---|---|---|---|---|---|---|
| AIM DOWN SIGHTS | (blank box) | `Zoom` (AIM) | RMB / — | L3 (toggles: `ToggleOn`) | ✅ | The mouse holds by default; `ToggleAim` (AIM MODE) makes it toggle. |
| JUMP | (blank box) | `Jump` (JUMP) | SPACE / — | A | ✅ | Reference info text: "Propel your character into the air…". |
| USE ITEM | (blank box) | most likely `Fire` (SHOOT) | LMB / — | RT | ✅≈ | The reference game's "items" are its guns, and its ADS and JUMP boxes are blank too (probably icon glyphs). If the plan means the grenade instead, map it to `SubWeapon` (GRENADE, G / pad B). |
| INSPECT ITEM | V | `Inspect` (INSPECT) | V / — | ▼ tap (a 0.3 s hold is Emote) | ✅ | |
| RELOAD | R | `Reload` (RELOAD) | R / — | X | ✅ | |
| SLIDE | C + CTR[L] | `Slide` (CROUCH / SLIDE) | C / LCTRL | LB | ✅ | Both keys are in the data. FinalSettings shows only C. |
| SLOT 1 | 1 | `Slot1` (PRIMARY) | 1 / — | D-pad ◀ | ✅ | On the held map, 1 is also Super Jump pin 1. Different input contexts, so they never clash. |
| SLOT 2 | 2 | `Slot2` (SECONDARY) | 2 / — | ▲ | ✅ | |
| *Key 2 box on every row* | | slot 2, the "spare" | | | ✅≈ | `KeyBinds.MaxKeys = 2` (L99). FinalRows shows and edits **slot 1 only**: `currentKeys(self)[1]` L1961, `controller.Set(action, 1, key)` L2111. SettingsInkShot had a MainBtn and a SpareBtn per row (L605-611). |
| *trash "unbind" button* | | — | | | 🆕 | `KeyBinds.Clear` empties slot 2 only; slot 1 returns "MainRequired" (L672-689). The stored form already allows an action with no key: a stored `{}` = no key (`Resolve` L436-483), and `validateBinds` accepts 0 keys. Readers already cope with "NoKey", which the clash rule can produce today. So the change is: allow `Clear(id, 1)` (or a clear-all) in KeyBinds and KeyBindsController, and show "—" (`FinalRows.keyText(nil)`). |

### CROSSHAIR
| Row | Control | Live field | Live type / default | Read by | Status | Notes |
|---|---|---|---|---|---|---|
| COLOR | white swatch | `CrosshairR`, `CrosshairG`, `CrosshairB` | 3 numbers 0–255, step 1, default 255 each = white (SettingsConfig L83-85) | `CrosshairRig.lookFrom` (L526-556): the colour replaces NewCrossHair's white; a rig follows SettingsController live. `MatchHud.Screens.CrosshairPreview` redraws. | ✅≈ | One swatch needs a new colour-picker or preset row kind. Today these are three tinted R / G / B sliders. |
| OVERRIDE SPECIAL | toggle (off); info: "the special crosshairs will be overridden with the default one" | **none** | — | `CrosshairRig.styleFor` (L307) picks a class per gun (CrosshairConfig.Weapons / ByReticle: Rifle, SMG, Sniper "Brackets", Explosive "Blast" ring, Shotgun "Ring", Pistol). Since 10-28 every class draws the same NewCrossHair (CrosshairConfig header). Only the motion differs (bloom and kick), plus the sniper's charge ticks and the rocket's ring. | 🆕 | Add a boolean field (default false); when on, `styleFor` returns `CrosshairConfig.Default` ("Rifle"). InkShot no longer has separate special crosshair drawings. |
| (crosshair preview box, info panel) | preview | the `Crosshair*` fields | | `MatchHud.Screens.CrosshairPreview`, handed to rows as `ctx.CrosshairPreview` (SettingsFinal.new), with FinalRows' drawn cross as the fallback | ✅ | Live as GRAPHICS › CROSSHAIR PREVIEW. SettingsInkShot drew it inside its `InfoPanel.Preview`. |

### AUDIO
| Row | Control | Live field | Live type / default | Read by | Status | Notes |
|---|---|---|---|---|---|---|
| MASTER VOLUME | slider "100.0%" | `MasterVolume` | 0–1, step 0.05 (Percent), default 0.8 (SettingsConfig L58) | AudioController Master bus (`SoundService.InkAudio`, the INKWAVE taper in AudioMath). MuteInBackground also holds it silent. | ✅≈ | Unit: 0–1 is shown as an integer 0–100 ("80", no "%", no decimal; `FinalLayout.formatValue` L388). ◀▶ moves ±5. |
| MUSIC VOLUME | slider | `MusicVolume` | 0–1, 0.05, default 0.6 | Music bus (MusicDirector, HoldMusic) | ✅≈ | Listed twice today, on GENERAL and AUDIO. |
| SOUND EFFECTS VOLUME | slider | `SfxVolume` | 0–1, 0.05, default 0.85 | SFX bus. The Weapons and Movement buses play at SfxVolume × WeaponsVolume / MovementVolume (AudioController header). | ✅≈ | The Weapons, Movement and UI volumes have no row in the frame (§D). |
| VISUALIZE SOUND EFFECTS | toggle (off), caption "SHOW INDICATORS FOR NEARBY ENEMY SOUNDS" | **none** | — | Nothing. Nearest pieces: MatchHud `DamageArcModel` (damage-direction arcs, from hits only); remote footsteps, heard within `FootstepDistance` 0 / 56 / 72 studs by graphics tier (FXConfig L142-174, FXController L1793); positional `AudioController:Play(cue, position)`. | 🔧 | Needs an indicator system: a HUD ring like the damage arcs, fed by enemy sound events (steps, shots, charger loops) at their positions. |

### Screen-wide parts of the frames
| Part | Status | Live fact |
|---|---|---|
| Info panel (title + description of the hovered / focused row) | ✅≈ | **FinalSettings has no info panel.** Each row's description is its grey second line (FinalRows `descOf` L911-914), hidden on narrow touch (`HideDesc`). The text exists (§E9), and so do hover and focus hooks: `SettingsFinal._hoverRow` / `_pointerAt` L2935-2990, and the pad's `_focus` ring. The rollback design **SettingsInkShot** has the whole mechanism (§E10). |
| Pink X close, top-right | ✅ | Works the same as BACK: `SettingsFinal._pressBack` → `app.Back()` (L2736-2747). Backspace and pad B already close (InkMenu.Back). SettingsInkShot's `CloseBtn` did the same. |
| 5 tabs across the top | ✅≈ | FinalSettings has a vertical **4-tab rail** whose 4 tab buttons are required by name (SettingsFinal L535-540). FinalLayout.Tabs is a fixed table of 4 (L84-177). Q / E / LB / RB cycle the tabs and wrap (`HandleTab` L3261). SettingsInkShot had top tabs with a sliding underline. |

---

## C. Key binds

### C1. Every bindable action in live `Shared.Input.KeyBinds`
The rows come from `ROW_SPECS` (L276-312). Default keys are InputConfig's keyboard keys, then its mouse buttons, trimmed to
`MaxKeys = 2` (L335-369). `Source "Hud"` rows are read straight from UserInputService. FinalSettings labels a row
`string.upper(Label)` (FinalLayout `controlItems` L277-295). Pad text comes from `FinalLayout.padGlyph` (L251-267)
over InputConfig.

| # | Id | FinalSettings label | Group | Main key (cap text) | Spare | Pad button (fixed) | Source / reader |
|---|---|---|---|---|---|---|---|
| 1 | Fire | SHOOT | COMBAT | MouseButton1 (LMB) | — | RT (Trigger Right) | Input |
| 2 | Zoom | AIM | COMBAT | MouseButton2 (RMB) | — | L3 (toggles) | Input |
| 3 | Reload | RELOAD | COMBAT | R | — | X | Input |
| 4 | Melee | MELEE | COMBAT | F | — | R3 | Input |
| 5 | SubWeapon | GRENADE | COMBAT | G | — | B | Input |
| 6 | Inspect | INSPECT | COMBAT | V | — | ▼ tap | Input |
| 7 | Squid | SQUID FORM | MOVEMENT | LeftShift (LSHIFT) | RightShift (RSHIFT) | LT (Trigger Left) | Input |
| 8 | Jump | JUMP | MOVEMENT | Space (SPACE) | — | A | Input |
| 9 | Slide | CROUCH / SLIDE | MOVEMENT | C | LeftControl (LCTRL) | LB | Input |
| 10 | Slot1 | PRIMARY | EQUIPMENT | One (1) | — | ◀ | Input |
| 11 | Slot2 | SECONDARY | EQUIPMENT | Two (2) | — | ▲ | Input |
| 12 | Slot3 | UTILITY | EQUIPMENT | Three (3) | — | ▶ | Input |
| 13 | Special | SPECIAL | EQUIPMENT | X (4 / Q if `HudNewInput = false`) | — | Y | Input |
| 14 | Emote | EMOTE | INTERFACE | B | — | ▼ hold 0.3 s (`LongPress`) | Input |
| 15 | Map | MAP | INTERFACE | M | — | VIEW (ButtonSelect; a tap latches it) | Input |
| 16 | Leaderboard | SCORE-BOARD | INTERFACE | Tab (TAB) | — | — | Hud (MatchHud `boardHeld`) |
| 17 | Lobby | LOBBY | INTERFACE | L | — | — | Hud (MatchHud; "While alive, use LOBBY in Settings", L306) |
| 18 | FreeCursor | FREE CURSOR | INTERFACE | LeftAlt (LALT) | — | — | Hud (InputController) |
| 19 | CameraView | not listed | INTERFACE | P | — | — | Hud (CameraController.ViewToggle). `FinalLayout.unlistedBind` hides it while `CameraConfig.FirstPerson.ForceInMatch` is true (L273-275; ForceInMatch = true at CameraConfig L372). |

So FinalSettings lists **18** bind rows. Cap text uses FinalRows `KEY_TEXT` first (LSHIFT, RSHIFT, LALT, RALT, LCTRL,
RCTRL; L82-89) and otherwise `KeyBinds.DisplayName` (LMB, RMB, SPACE, TAB, 1 …; L160-228). An action with no key shows
"—" (`FinalRows.keyText` L522-539).

### C2. Rules
- **Second slot.** Every action has 2 slots, a main and a spare (`MaxKeys` L99). The shipped spares are Squid
  (RightShift) and Slide (LeftControl). The FinalSettings UI has **one keycap per row** (the KeyRow prototype's
  `Keycap`; FinalRows `buildKey` L1831-1935). It shows slot 1 (L1961) and capture writes slot 1 (L2111). The spare only
  shows up indirectly: a row whose main key was taken shakes, then shows its spare (`_moveAway` L2039, MOVED_HOLD 0.45 s).
- **Unbind / clear.** `KeyBinds.Clear(overrides, id, slot?)` empties slot 2 only. Slot 1 → Error `"MainRequired"`
  (L672-689). `KeyBindsController:Clear` (L290) exposes it, but FinalSettings never calls it: there is no clear button,
  and Backspace is captured as an ordinary key. SettingsInkShot cleared the spare on Backspace / Delete (L1313).
- **Reset.** `KeyBindsController:Reset(action)` (L298) restores one row; `ResetAll` (L306) restores all. The page RESET
  calls Reset for each key row through `FinalRows.ResetToDefault` (L2741), except on a pad.
- **Capture window.** `KeyBindsController:Capture` (L322):
  - It binds CAS `"Inkwave.KeyCapture"` at **3200**, above Menus (3100), the lobby (3050) and gameplay (3000), and
    sinks keyboard keys and MouseButton1-3.
  - It listens for **5 s** (`KeyBinds.CaptureSeconds` L101). The row shows "PRESS A KEY" with a 1.4 Hz glow pulse
    (SettingsMotion `Rebind`), and FinalRows has a safety stop at 5 + 1 s.
  - Escape, the Roblox menu opening, or the timeout end it with `nil`: the row stops listening and nothing changes.
  - Pad buttons and the wheel are ignored. A captured mouse button keeps `IsCapturing()` true until it is released, so
    the click doesn't press the panel. A new capture cancels the old one.
  - While capturing, SettingsFinal ignores tabs, SAVE, RESET and LOBBY (`_capturing`; `HandleTab` returns true, so Q
    and E stay usable as keys).
  - It is read-only when the KeyBinds module's attribute `Enabled = false` (the rollback to the shipped keys).
  - On a pad, pressing a key row just shakes, because pad binds are fixed (FinalRows `listenKey` L2140).
- **Reserved keys** (the row shakes red and keeps listening; `RESERVED` L134-158): Escape, **K** (Settings), F9–F12,
  Win / Cmd / Menu / Print, "/" (chat), "\" (admin bar), "]" (admin dashboard), W A S D and the arrows.
- **Conflicts: the D8 clash rule** (`KeyBinds.Set` L629-670). A key belongs to one action. Setting a key that another
  action holds **moves** it (`Result.Moved {Action, Slot}`), and that action's spare moves up to main. If the other
  action is left with no key, its defaults come back when free (`Restored`); otherwise it has none (`NoKey`). A key
  already in the other slot of the same action swaps the two slots. FinalRows shows a move by shaking the other row
  red, then showing its spare.
- **Saving.** KeyBindsController fires `RequestSaveKeyBinds {Version 1, Binds}` 1 s after the last change
  (`SAVE_DEBOUNCE` L66). Only rows that differ from the defaults are sent, and the server validates them
  (`validateRequest`). They are stored in the profile's `KeyBinds` (Types.Player L186-188, schema v12). SAVE flushes the
  pending save at once.
- **Readers.** InputController via `InputBindings.Rebuild(KeyBinds.InputOverrides())`, Glyphs, MatchHud (Tab and L via
  `IsHeld` / `Matches`), HudKeycaps, KeyHints, InputController's Left Alt, CameraController.ViewToggle (P).
- **Devices.** There are no binds on touch: D15, FinalLayout `BIND_DEVICES = {KeyboardMouse, Gamepad}` L82. On a pad
  the rows are read-only glyphs, with the header hint "Fixed on a controller" (L173).
- **Never bindable:** WASD and the arrows, Escape, K, the held map's Super Jump keys 1–9 and 0, the wheel and RB
  (SlotNext / SlotPrevious).

### C3. Frame rows → live actions
AIM DOWN SIGHTS → `Zoom` · JUMP → `Jump` · USE ITEM → `Fire` (most likely; else `SubWeapon`) · INSPECT ITEM → `Inspect`
· RELOAD → `Reload` · SLIDE → `Slide` (C + LCTRL = main + spare) · SLOT 1 → `Slot1` · SLOT 2 → `Slot2`.

### C4. Live actions the frame does not show (in its 8 visible rows)
`Melee` F · `SubWeapon` G (unless USE ITEM means it) · `Squid` LShift / RShift · `Slot3` 3 · `Special` X · `Emote` B
· `Map` M · `Leaderboard` Tab (this is the "Match info bind" that TOGGLE MATCH INFO refers to) · `Lobby` L ·
`FreeCursor` LAlt. Also `Fire` LMB if USE ITEM is the grenade. `CameraView` P is never listed today. The frame's list
scrolls, so these rows can follow SLOT 2.

---

## D. Live rows the new frames DROP

FinalLayout.Tabs (L84-177) shows these rows today; each needs a home in the new frames. Rows are filtered per device:
`FinalLayout.items` / `onDevice`, then `SettingsLayout.isRowShown` in `SettingsFinal._buildPages` L1461.

| Live page | Row | Field | Default (as shown) | Shown when | Natural new tab |
|---|---|---|---|---|---|
| GENERAL | MUSIC | `MusicVolume` | 0.6 ("60") | always | kept: AUDIO › MUSIC VOLUME (the duplicate goes) |
| GENERAL | SOUND EFFECTS | `SfxVolume` | 0.85 ("85") | always | kept: AUDIO › SOUND EFFECTS VOLUME |
| GENERAL | CAMERA SHAKE | `CameraShake` (number 0–1) | 1, shown as a toggle (On 1 / Off 0, D5) | always | VISUALS |
| GENERAL | SHOW FPS | `ShowFps` | false (FpsCounter, matches only) | always | VISUALS |
| GENERAL + GRAPHICS | GRAPHICS QUALITY | `GraphicsQuality` | "Auto" (AUTO / LOW / MEDIUM / HIGH) | always (listed twice) | VISUALS, next to SHADOWS |
| GENERAL | AVATAR TYPE | `AvatarRig` | "R6" (R6 / R15) | only for players with the `CanPickR15` attribute (FinalLayout L299-309) | GENERAL |
| GENERAL | PARTY INVITES | `PartyInvites` | "Everyone" (EVERYONE / FRIENDS / NOBODY; PartyService enforces it) | always | GENERAL |
| AUDIO | MASTER VOLUME | `MasterVolume` | 0.8 ("80") | always | kept |
| AUDIO | WEAPONS | `WeaponsVolume` | 1 ("100") | always | AUDIO |
| AUDIO | MOVEMENT | `MovementVolume` | 1 ("100") | always | AUDIO |
| AUDIO | UI SOUNDS | `UiVolume` | 0.85 ("85") | always | AUDIO |
| AUDIO | HIT SOUNDS | `HitSounds` | true (AudioController mutes the HitMarker / Headshot / HitImmune cues) | always | AUDIO |
| AUDIO | MUTE IN BACKGROUND | `MuteInBackground` | false (AudioController `HoldMaster`) | always | AUDIO |
| GRAPHICS | FIELD OF VIEW | `FieldOfView` | 82 | always | kept: GENERAL |
| GRAPHICS | SHADOWS | `Shadows` | true | always | kept: VISUALS |
| GRAPHICS | PARTICLES | `Particles` | "High" (LOW / MEDIUM / HIGH) | always | VISUALS, next to SHOW DEATH EFFECTS |
| GRAPHICS | COLORBLIND INKS | `ColorblindInks` | false | always | VISUALS: an option inside PREFERRED TEAM COLOR, or its own toggle |
| GRAPHICS | UI SCALE | `UiScale` | 1 ("100"), 0.8–1.2 | always | GENERAL next to SAFE AREA, or VISUALS |
| GRAPHICS | CROSSHAIR header + CROSSHAIR PREVIEW | — | — | always | CROSSHAIR (the preview moves into the info panel) |
| GRAPHICS | DOT SIZE | `CrosshairDot` | 3 (0–10) | always | CROSSHAIR |
| GRAPHICS | LINE WIDTH | `CrosshairWidth` | 3 (0–10) | always | CROSSHAIR |
| GRAPHICS | LINE LENGTH | `CrosshairLength` | 8 (0–30) | always | CROSSHAIR |
| GRAPHICS | RED / GREEN / BLUE | `CrosshairR` / `G` / `B` | 255 each (tinted tracks) | always | CROSSHAIR › COLOR (kept as one swatch) |
| GRAPHICS | OUTLINE | `CrosshairOutline` | true | always | CROSSHAIR |
| GRAPHICS | OUTLINE OPACITY | `CrosshairOutlineT` | 0.2, shown inverted as "80" (`Invert`) | always | CROSSHAIR |
| CONTROLS | SENSITIVITY | `MouseSensitivity` / `GamepadSensitivity` / `TouchSensitivity` | 1.00 each | the field of the device in use | GENERAL. The controller field stays as CONTROLLER SENSITIVITY; **mouse and touch** need rows, or a device-aware row as today. |
| CONTROLS | AIM SENSITIVITY | `AimSensitivity` | 1.00 (0.2–3) | always | GENERAL |
| CONTROLS | INVERT CAMERA | `InvertY` | false | always | GENERAL |
| CONTROLS | AIM MODE | `ToggleAim` | false (HOLD / TOGGLE) | keyboard + mouse only | GENERAL, or KEYBINDS beside AIM DOWN SIGHTS |
| CONTROLS | AIM ASSIST | `AimAssist` | true | pad / touch only (`HideOnOtherDevices`) | GENERAL, beside AUTO FIRE |
| CONTROLS | AIM ZOOM | `AimFovScale` | 1.00 (0–1) | always | GENERAL |
| CONTROLS | TOGGLE SQUID | `ToggleSquid` | false | always | GENERAL, beside TOGGLE MATCH INFO |
| CONTROLS | CAMERA VIEW | `MatchView` | "First" (1ST / 3RD PERSON) | while `ForceInMatch` and `MatchViewChoice` (both true, CameraConfig L372 / L383) | GENERAL (or VISUALS) |
| CONTROLS | (CAMERA VIEW, old) | `CameraView` | "Third" | never while ForceInMatch (`Unlisted`) | — |
| CONTROLS | KEY BINDS header + 18 binds | KeyBinds | §C1 | keyboard + mouse, and pad (read-only); never touch | KEYBINDS |
| Footer | SAVE | — | flushes both saves + "SETTINGS SAVED" toast | always | nowhere (auto-save covers it) |
| Footer | RESET (asks SURE? first) | — | this page's defaults | always | nowhere. It could become a per-row reset in the info panel, as SettingsInkShot's `ResetBtn` was. |
| Footer | LOBBY (asks LEAVE? first) | — | leaves the match through `App.QuitMatch(true)` | only in a match the player can leave | **nowhere. It needs a home:** since 11-10 it is the only way to leave a match while alive (KeyBinds L300-308) |
| Footer | version line "V<PlaceVersion> (BETA) • COUNTRY" | — | — | not on phones | nowhere |
| Board | BACK | — | close | always | the pink X |

Never listed today, so nothing is lost: Language (D7) and Announcer (D8) (`FinalLayout.HIDDEN` L79), and the hidden
fields `OnboardingDone`, `LastSeenUpdate` and `MissionsPanel` (`Hidden = true`).

---

## E. Screen plumbing facts

**E1. How Settings opens.** Every route ends in `UIController:OpenMenu("Settings")`.
- **Lobby server:** LobbyController binds `"Inkwave.Lobby"` at 3050 (L137-138, L2344) with
  `InputRouting.Keys.Settings = {K, ButtonStart}` (InputRouting L39).
  - **K toggles** (`openSettings(true)`: open, or `CloseMenu`; L1021-1035, L2312).
  - **Start only opens** and passes the input on, so the Roblox menu may open too (L2320-2333).
  - The lobby HUD gear (HudCorner key "Settings") opens it the same way.
- **Match server:** there is no LobbyController, so the menu facade binds `"InkMenu.SettingsKey"` (K toggles, Start
  opens) at **3040**, only while `"Inkwave.Lobby"` is unbound (Menus L1593-1628).
  - A pad's Roblox-menu open also opens Settings underneath (`GuiService.MenuOpened`).
  - While it is open, the facade holds the Gameplay input context at "Menu" (`holdSettingsContext` L1307-1335).
- **Match HUD:** GameplayHUDNew's Settings click → `OpenMenu` (MatchHud L876-881). HudKeycaps shows K / Start.
- **Touch:** MobileController's SETTINGS gear (`TouchConfig.Settings` Size 112, Gap 14; L189-192). It shows with the
  full controls, and while splatted since 11-06 (MobileController L12-19, L514-522).
- Escape is never bound; it opens only Roblox's menu. There is no pause overlay (Menus header L22-34, L26). K is a reserved
  key (§C2).
- **Chain:** Menus settings-only dispatch (L331-344) → presentation `{Screen "Settings", Backdrop "Pause", InputContext
  "Menu"}` (L1279-1293) → `Screens.Settings:Show` (the facade) → `SettingsFinal.Show` (L3072).
  - Show calls `UiScreens:Show("SettingsScreen", {Select, OnPresent, OnReveal})`.
  - OpenWipe plays, and the M1 open starts on reveal (`_beginOpen`).
  - If the reveal never comes, the screen opens anyway after 3 s (L3136).

**E2. Facade and Design switch.** `Menus.Screens.Settings.tryDesigner` (L75-97) reads the template's gui attribute
**`Design`**:
- `"Final"` → `SettingsFinal.new`
- `"InkShot"` → `SettingsInkShot.new`
- anything else → `SettingsDesigner.new`
- a template that is not bound, or a build that errors → the code-built `SettingsClassic`

`Settings:Kind()` returns `"Final"`, `"InkShot"`, `"Designer"` or `"Classic"` (L196-204).
- **Live:** `StarterGui.UI.SettingsScreen` with `Design = "Final"`. The InkShot template is parked as
  `Drafts.SettingsScreen_InkShot`; `final_settings/build/coordinator/rollback.lua` swaps it back with no code change
  (coordinator CHANGES L58-60).
- SettingsFinal refuses a second bind of the same clone (gui attribute `SettingsBound`, L504-506).
- **A new design needs a new `Design` value and a branch in `tryDesigner`.** Only "Final" and "InkShot" are routed;
  anything else becomes SettingsDesigner.

**E3. Z-order, insets and the wipe.**
- **ScreenPolicy `SettingsScreen`:** Layer "Settings", base DisplayOrder **57** (over results and the menu dim at 56,
  under the ink transition at 70), Order 0 → **57**. Exclusive false, FreeCursor true, Modal true. Transition "Pop".
  OpenSound and CloseSound false (the facade plays its own cues). **`OpenWipe = true`** (ScreenPolicy L30-31, L81,
  L128).
- **OpenWipe attributes:** Enabled; Style "Full"; Hold 0.1 s; Speed 3, about 0.8 s from click to open (OpenWipe
  header). Closing plays no wipe (M13).
- **Template ScreenGui:** `IgnoreGuiInset = true`, **`ScreenInsets = DeviceSafeInsets`**. ResetOnSpawn and
  DisplayOrder were copied at the swap (coordinator CHANGES L59; audit-hud-ui CHANGES L925).
- **Phone margin:** on top of the safe area, the phone layout adds 57 canvas px (44 pt) per side, unless
  `SettingsFinal.PhoneEdge` is on (off by default, L497-501).

**E4. Saving: auto-save (D16).**
- Rows write through `SettingsBinding` → `SettingsController:Set`, which validates, clamps and fires Changed. The
  change applies live. `RequestSaveSettings` is sent **1 s after the last change** (SettingsController `SAVE_DEBOUNCE`
  L39). Key binds use the same 1 s debounce.
- **SAVE** flushes SettingsController and KeyBindsController and shows the toast (`_save` L2505-2532; ToastHold
  1.6 s, D19).
- `Hide` does not flush. A frame without SAVE loses nothing except the confirmation toast; a Flush on close would make
  saving immediate.

**E5. RESET** (`_resetPress` L2544-2585).
- The first press arms "SURE?" (red art) for **3 s** (`T.Reset.Disarm`).
- The second press resets **this page's** rows to the SettingsConfig defaults, 0.04 s apart, with sliders gliding over
  0.38 s. Key rows → `KeyBindsController:Reset(action)`, skipped on a pad.
- Pad: X. The older screens used `SettingsBinding.ResetGroup`.

**E6. CAS bindings in play while Settings is up**
| Action name | Owner | Priority | Inputs | Effect |
|---|---|---|---|---|
| InkMenu.Back | Menus `bindMenuActions` (L1519-1566), bound while the panel shows | 3100 | Backspace, ButtonB | `back()` → `HandleBack` is nil → `dispatch Back` → settings-only closes |
| InkMenu.Tabs | Menus | 3100 | Q, E, ButtonL1, ButtonR1 | `HandleTab(±1)`, wraps; sinks |
| InkMenu.Adjust | Menus | 3100 | Left, Right, DPadLeft, DPadRight | `HandleAdjust(selected, ±1)` → the row's Adjust; otherwise Left / Right navigate |
| InkMenu.Navigate | Menus | 3100 | Up, Down, Return, KeypadEnter | keyboard focus moves / activates |
| SettingsFinalPad | `SettingsFinal._bindPad` (Show → Hide, L2992-3011) | 3101 | ButtonX, ButtonY | X = RESET, Y = SAVE |
| Inkwave.KeyCapture | KeyBindsController:Capture | 3200 | Keyboard, MouseButton1-3 | key capture (5 s) |
| InkMenu.SettingsKey | Menus (match servers only) | 3040 | K, ButtonStart | open / close |
| Inkwave.Lobby | LobbyController | 3050 | K / Start (+ the lobby's F/X, Backspace/B, Q/LB, E/RB, R/Y) | `InputRouting` skips its own actions while `SettingsOpen` (InputRouting L57-60) |
| (gameplay) | InputController | 3000 | — | the context is "Menu" while open |

**E7. Pad (D14).**
- On a TV the board scales ×0.92 (ten-foot only). Row 1 is focused on open (FocusRing delay 0.21 s). The ring is
  white 4 px plus a green glow.
- ▲▼ uses engine GUI selection along `_chain` (L1576-1620): the first row goes ▲ to its tab, the last row ▼ to RESET /
  SAVE, and LOBBY sits between BACK and RESET when it shows.
- ◀▶ adjusts, LB / RB change pages, A activates, B closes, X resets, Y saves.
- Key rows can't be focused on a pad: `DefaultFocus` L3234 and `_chain` skip them.
- Glyphs (L993-1021): B on BACK, X on RESET, Y on SAVE, LB / RB around the rail.

**E8. Touch (D13 / D15; `_computeLayout` L1115-1206).**
- A touch screen under 500 GUI px tall is a phone (`PHONE_PT`, 1.3 canvas px per pt). A tablet canvas is 800 tall.
- Rail 208 / 290 px wide; rows 72 / 76 px; row scale 0.82 / 0.86.
- **Descriptions are hidden when the canvas is under 1000 wide** (`HideDesc`).
- Steppers (◀ ▶) replace pickers (`FinalLayout.rowKind` L346-361). Scrolling is native ScrollingFrame momentum. There
  are **no key binds** on touch.
- On a narrow phone, LOBBY, RESET and SAVE share the footer row.
- The switches `PhoneTap`, `PhoneEdge` and `SettleDevice` are all off (L486-501).

**E9. Description text: what already exists.**
- **FinalLayout** has a `Desc` on every setting row (`setting(key, label, desc)` L68-74). Examples: FOV "See more of
  the arena around you", Shadows "Turn off for a big FPS boost".
  - `DeviceDesc` gives SENSITIVITY its Gamepad and Touch wording (L151).
  - `BIND_DESC` covers every action (L180-200), falling back to the KeyBinds Hint.
  - The KEY BINDS header has Hint / PadHint (L173), and the Preview row's Desc is "Every change shows here right away".
  - These show as each row's grey second line (FinalRows `descOf`).
- **SettingsLayout `Hint`** is a second wording per field (L84-237), used by the Classic and Designer screens.
- **InkShotLayout `Title` + `Info`** is an info-panel heading plus a multi-paragraph description for each 10-15-era
  field. It has none for HitSounds, MuteInBackground, Shadows, Particles, UiScale, PartyInvites, AvatarRig or MatchView.
- **KeyBinds `ROW_SPECS.Hint`** has longer sentences for every action (L276-312).
- New rows with no field use the reference frames' copy (placeholders).

**E10. Info-panel precedent: SettingsInkShot.** It is still in the place: the `Design = "InkShot"` rollback, kept on
11-13 (audit-hud-ui CHANGES L473).
- **Template:** `Screen.Board.Tabs.{General,Crosshair,Controls,Credits}TabBtn` + Underline, `Board.CloseBtn` (Back),
  `Board.InfoPanel.{Backing, Preview, InfoHeader, Description, ResetBtn}`, and a List with a two-box `BindRow`
  (MainBtn + `SpareBtn`). Header L10-15.
- **Info panel:** `_pickInfo(view)` (L1086-1096) sets InfoHeader to the row's Title and Description to its Info, with
  a typewriter effect (`setGraphemes`). Mouse hover calls it (L1432); pad focus calls it through `_focusView`
  (L1098-1104). The panel's ResetBtn resets **just that row** (`_resetInfoRow` L1157). The crosshair preview sits in
  `InfoPanel.Preview` on the CROSSHAIR tab.

**E11. SettingsMotion numbers** (`Menus.Model.SettingsMotion`, L48-159). Each entry is time in s, easing, then extras.
- **Open (M1, starts on OnReveal after the SPAWN wipe):**
  - Background 0.15 Quad Out
  - Fades 0.22 Cubic Out, delay 0.04
  - TabFade 0.16, delay 0.05, stagger 0.05
  - TabSlide 0.24, delay 0.05, stagger 0.05, from −26 px X
  - PanelFade 0.22, delay 0.08
  - PanelScale 0.28 Cubic Out, delay 0.08, from 0.97
  - HeaderFade 0.18, delay 0.16
  - HeaderSlide 0.24, delay 0.16, from −10 px Y
  - RowFade 0.17, delay 0.21, stagger 0.04
  - RowSlide 0.24, delay 0.21, stagger 0.04, from −16
  - BackFade 0.18, delay 0.43
  - BackSlide 0.26, delay 0.43, from −30
  - FooterFade 0.16, delay 0.47
  - FooterScale 0.26 Back Out, delay 0.47, from 0.9
  - FocusRing 0.15, delay 0.21
- **Tab switch (M2):**
  - Grow 0.23 Cubic Out (tab height 117.73 → 144.07)
  - Arrow 0.23, from −16
  - Pop 0.30 Sine InOut, peak 1.05
  - OldHeader 0.09 Quad In, to −8
  - OldRows 0.09 Quad In, to −12
  - NewHeaderFade 0.17, delay 0.07
  - NewHeaderSlide 0.23, delay 0.07, from 10
  - NewRowFade 0.16, delay 0.09, stagger 0.035
  - NewRowSlide 0.23, delay 0.09, stagger 0.035, from 16
- **Selected-tab splat:** Size 147, Rotation −9, Offset (8, 66), Drops 8, Delay 0.04, OpenDelay 0.12.
- **Hover (M3):** 0.12 Quad Out, peak 1.05, glow 0.6 → 0.1, TabNudge 8 px, ArtBrighten 1.3.
- **Press (M4):** Down 0.07 Quad Out to 0.94; Up 0.17 Back Out.
- **Slider (M5):** KnobGrow 0.12, peak 1.34; Nudge 0.16 Cubic Out (±5 on 0–100 rows, repeat after 0.4 s every
  0.08 s); ValuePop 0.16 Sine InOut, peak 1.12.
- **Toggle (M6):** Flip 0.24 Cubic Out, squash 1.24; Flash 0.42 Sine InOut, peak 1.4.
- **Picker (M7):** Select 0.23 Cubic Out (112.15 × 45.12 → 140.99 × 56, label 17 → 26, gap 9.7); Pop 0.28, peak 1.08.
- **Stepper (M8):** 0.24 Cubic Out, Slide 0.8, Nudge 0.96.
- **Rebind (M10):**
  - Sink 0.07 Quad Out, 4 px down
  - Rise 0.14 Quad Out
  - Pulse 1.4 Hz
  - Timeout 5 s
  - Pop 0.26, peak 1.15
  - Shake 0.30 Linear, amplitude 7, 3 swings
  - RedGlow 0.60 Sine InOut
- **Save (M11):** Pulse 0.52 Sine InOut, peak 1.2; ToastIn 0.24 Back Out from 24 px; ToastHold 1.6; ToastOut 0.20
  Cubic In.
- **Reset (M12):** Arm 0.14 Quad Out; Stagger 0.04; Slider glide 0.38 Cubic Out; Disarm 3 s.
- **Close (M13), no wipe:** RowFold 0.11 Cubic In, stagger 0.022, to −12 (rows fold bottom-first); Screen 0.17 Cubic
  In, delay 0.12, to scale 0.985 (0.85 with ink).
- **Focus ring (M14):** 0.15 Cubic Out, 4 px.
- **Scroll (M15):** 0.42 Cubic Out, MaxTime 0.52, soft edges top 24 / bottom 30; wheel step 90 px (SettingsFinal L95).
- **Switches:** `InkFx = true` (the SettingsInk splats, D25), `CornerSplats = true` (D28).
- **Colours `C`:** Green #49F365, Dark #1F9C3C, Red #FF3D5E, Row #262626, RowHi #303030, Desc #BDBDBD, Sub #C8C8C8, Off
  #1A1A1A, Track #151515, Version #6A6A6A, DenyText #FF6B7D.
- **Also:** LOBBY pop 0.28 Back Out (SettingsFinal L112); OpenWipe Speed 3 and Hold 0.1 (E3).

**E12. What SettingsFinal requires from the template.** `need()` raises an error, and the facade then falls back to
Classic (SettingsFinal L503-549). Required parts:
- `Screen`, `Board`, `Panel`, `Header.Title`
- `List.Prototypes.{SliderRow, ToggleRow, PickerRow, KeyRow, HeaderRow, PreviewRow}`
- `Footer.{Reset, Save}`, `Back`
- `Rail.{TabGeneral, TabAudio, TabGraphics, TabControls}`

FinalLayout's tab table is fixed at 4 tabs. The 5-tab frames, with no rail, footer or BACK, therefore need a new binder
and layout model, or a deep rework of SettingsFinal and FinalLayout. The live FinalSettings stays as the rollback, the
way InkShot was kept.

---

## F. Summary

**Counts (the 28 setting rows across the five tabs):**

| Status | Count | Rows |
|---|---|---|
| ✅ | 8 | SHADOWS; AIM DOWN SIGHTS, JUMP, INSPECT ITEM, RELOAD, SLIDE, SLOT 1, SLOT 2 |
| ✅≈ | 8 | FIELD OF VIEW, CONTROLLER SENSITIVITY, PREFERRED TEAM COLOR, USE ITEM, COLOR, MASTER / MUSIC / SOUND EFFECTS VOLUME |
| 🆕 | 8 | CONTROLLER DEADZONE, SCROLL WHEEL EQUIP, TOGGLE MATCH INFO, REDUCED VIGNETTES, SHOW DEATH EFFECTS, SHOW NAMETAGS, DAMAGE MARKER TYPE, OVERRIDE SPECIAL |
| 🔧 | 4 | AUTO FIRE, SAFE AREA, SHOW VERIFIED BADGE, VISUALIZE SOUND EFFECTS |

Screen parts: info panel ✅≈, X close ✅, 5 top tabs ✅≈, Key-2 box ✅≈, trash unbind 🆕, crosshair preview ✅.

**Key facts for the plan writer:**
1. **Most rows are already backed.** 16 of the 28 rows map onto live fields or actions. The 8 🆕 rows are additive. A
   new field goes in `SettingsConfig.Fields` (client SettingsSchema and server DataService.SettingsSchema / Net
   validator derive from it) plus a type line in `Types.Player`, with no migration. That is how HitSounds … MatchView
   were added. Then each needs one reader: InputProcessor, MatchHud.boardHeld, FXController, InspectVignette /
   GameplayScreen / ScreenFx, EnemyBars / TitleController, CombatTextScreen.lookOf, CrosshairRig.styleFor.
2. **Keep game units (D3).** FOV is 65–100 horizontal degrees in steps of 1 (+30 in first person); sensitivities are
   0.20–3.00; volumes are 0–1, shown as 0–100 in steps of 5. The frames' "85.0 / 1.2 / 0.1 / 100.0%" are placeholders.
3. **New controls are needed.** FinalRows has no slider − / + buttons, no dropdown and no colour swatch. The frames use
   all three: SAFE AREA, PREFERRED TEAM COLOR and DAMAGE MARKER TYPE are dropdowns; COLOR is a swatch.
4. **SettingsFinal can't bind these frames.** SettingsFinal and FinalLayout are hard-wired to 4 rail tabs, a footer and
   BACK. The facade routes only `Design` "Final" and "InkShot". The plan needs a new binder, a new Design branch, and
   FinalSettings kept as the rollback.
5. **SettingsInkShot is the closest existing code.** It is still in the place and already has: top tabs, an X close, a
   hover- and focus-driven **info panel** with a crosshair preview and per-row reset, and **two key boxes per bind**
   with spare clearing. KEYBINDS data already supports 2 keys per action and empty rows. Only `KeyBinds.Clear`'s
   "MainRequired" rule blocks the trash button.
6. **The frames drop about 30 live rows.** These are mouse and touch sensitivity, aim sensitivity / mode / assist / zoom,
   invert, toggle squid, camera view (MatchView), graphics quality, particles, UI scale, show FPS, camera shake, 6
   crosshair sliders, 5 extra audio rows, party invites, avatar type, and 10–11 binds. FinalSettings D12 chose to keep
   such rows as extra rows on the matching page; don't silently undo that pick.
7. **The frames also drop the whole footer.** Auto-save makes SAVE safe to drop. **LOBBY must move somewhere:** since
   11-10 it is the only way to leave a match while alive. The pad's X and Y (RESET / SAVE at 3101) would also lose
   their jobs.
8. **Plumbing stays the same under a re-skin.** K, Start, the lobby gear and the touch gear all call
   `OpenMenu("Settings")` → SettingsScreen (DisplayOrder 57, OpenWipe, DeviceSafeInsets, IgnoreGuiInset). Q / E / LB / RB
   change tabs, B / Backspace close, and key capture runs at 3200 with a 5 s window and the D8 clash rule. Touch shows
   no binds; the pad shows fixed glyphs.
9. **Minor:** the INKWAVE MIT notice (`InkShotLayout.MIT_NOTICE`) lost its Credits row with the Account page. Memory
   final-settings-build.md says it still needs a home before release, and the new frames have none.
