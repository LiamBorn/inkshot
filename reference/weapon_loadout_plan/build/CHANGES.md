# WEAPONS (Weapon Loadout) — build record, 2026-11-17

The user: *"Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP
1. Make sure to remove the current Weapon Loadout frame and replace it with the new one"* (with a screenshot of the Figma
WEAPONS frame; the coins pill had been deleted from it).

Plan: `reference/weapon_loadout_plan/PLAN.md` (every ★ D1–D23; the ink splats removed 11-17). Figma: Splatoon UI ›
NewInkShot 2214:918 › GROUP "Teleporting" 2214:919. Import record: `reference/weapon_loadout_figma_export/`.

## What is live in WIP (not published)

- `StarterGui.UI.WeaponsScreen` **is the Figma WEAPONS frame** (gui attributes `Design = "Loadout"`,
  `Version = "WeaponLoadout"`, `Swapped = "2026-11-17"`). Same ScreenGui name, so Keys.UiScreens, ScreenPolicy
  (Menu 41, Pop, OpenWipe) and the 27-screen counts are unchanged. LOADOUT in the lobby opens it.
- The FinalWeapons screen it replaced was **parked** as `StarterGui.UI.Drafts.WeaponsScreen_FinalV3` (the rollback), then
  **deleted on 2026-11-18 at the user's request** ("Delete the parked old Weapons frame"; see "Old frame deleted" below).
- `EquipController` attribute `BlankJoin = false` (D9; `BlankJoinBefore = true` kept for the rollback): the join /
  prematch loadout picker opens on your saved loadout, so a lobby EQUIP counts from your first spawn.

## How it behaves (PLAN §4–§6, every ★)

| Part | What the player gets |
|---|---|
| Tabs 1–4 | your four saved loadouts (`actions.SelectLoadout`); the open one white with the navy number; LT / RT on a pad |
| 3 slots | the loadout's PRIMARY / SECONDARY / UTILITY (the match hotbar 1 / 2 / 3) with the game's own gun pictures (worn skin); the open slot wears your slanted white + gold look; LB / RB (Q / E) step through them |
| Rows | the open slot's guns, owned first, in their rarity colours (your green / teal / purple / orange, Common slate); the gun's silhouette in the card; a padlock while not owned; the green check on the one in this loadout; the selected row = your white card + yellow outline with the gun in colour. Rows stay put while the screen shows (a bought gun doesn't jump) |
| Title card | the gun's name (INK AK…), the game's description (Burst / Pistol say "six" hits), the FAVORITE star (owned guns; gold while on) |
| Mastery ring | the number = passive tiers reached (10 / 50 / 150 kills); the arc + "38 / 50" = kills to the next tier; MAX at 150 |
| Stats | DAMAGE (per hit, "21 ×8"), Ammo, Range, Fire Rate (RPM), Reload Time; the grenade reads DAMAGE / Per Tank / Throw / Cooldown / Fuse (140 / 2 / 72 / 10 s / 0.95 s). Numbers count up |
| Action button | EQUIP (green, shown at once, the check moves) · EQUIPPED (inert) · BUY 1,500 (yellow; one press = one purchase; short → a shake + "Not enough coins") · in SKINS: WEAR / WORN / IN CRATES. Hidden when there's nothing to do |
| Buying | the padlock pops off, the name turns white, BUY → EQUIP, then the toast "INK BURST RIFLE IS YOURS" |
| D22 | equipping the Ink RPG over the grenade: "INK RPG REPLACES YOUR INK GRENADE" |
| SKINS (Y) | the gun's looks in the same rows (14 on the AK: Default first, yours, then the rest with where they drop); WEAR → `actions.WearSkin`, the check moves, "Ink AK now wears Rice Paper"; B / SKINS again → back to the guns on the same gun |
| CHARMS / WRAPS | a SOON! bubble (no such items in the game yet) |
| PREVIEW | the Test Range with the gun and its worn / picked skin (`actions.Preview`) |
| 3-D gun | LoadoutStage (drag to spin), the worn skin; swaps with a small pop |
| World behind | the lobby blurred (`Lighting.WeaponsBlur` 0 → 12, live only) under a 22 % navy scrim |
| Server line | region · ping · FPS · version (ServerStatus' words and colours), live only |
| Open (M1) | at the SPAWN wipe's reveal: title, tabs, slots, list, rows 35 ms apart, info, ring sweep + counts, stats, action, bar, gun, PREVIEW — ≈ 0.75 s |
| Close (M11) | X / B / Backspace: rows fold bottom-first, everything fades, the blur goes, then Back (no wipe) |
| Devices | PC / ultrawide: the board as drawn; console × 0.92; tablet: no description / server line; phone: re-flowed into three columns (PLAN §6) |
| No ink | no splats anywhere (the user, 2026-11-17); no coins pill (removed from the frame) |

## Code (LobbyController; checksum = (h·31 + byte) mod 2³², read back from Studio)

| Module | Path | Bytes | Checksum | |
|---|---|---|---|---|
| WeaponLoadoutModel | `LobbyController.WeaponLoadoutModel` | 11,612 | 3632370472 | new |
| WeaponLoadoutMotion | `LobbyController.WeaponLoadoutMotion` | 10,091 | 3933100220 | new |
| WeaponLoadoutLayout | `LobbyController.WeaponLoadoutLayout` | 14,191 | 2945952672 | new |
| WeaponsScreenLoadout (binder) | `LobbyController.Screens.WeaponsScreenLoadout` | 84,269 | 2715379682 | new |
| WeaponsScreen (dispatcher) | `LobbyController.Screens.WeaponsScreen` | 4,594 → 5,982 | 2792608574 → 1537651163 | + the Loadout route |

Unchanged (verified against `before/`): LobbyController 148,224 / 3045770531 and every other module in `pull/`.
Sources: `code/`. Pushed with `tools/stage_push.py` (`push.json`: staged into `ServerStorage.ImportStage`, every file's
bytes + checksum + compile checked before anything changed, read back after).

## Specs (ServerStorage.Tests.Lobby)

| Spec | Bytes / checksum | |
|---|---|---|
| WeaponsScreenLoadout.spec | 21,803 / 2730195285 | new (22 cases) |
| WeaponsScreen.spec | 43,054 / 343018008 → 43,206 / 1475834998 | skips the Loadout frame (its temp template stays Drafts.WeaponsScreen_Temp) |
| WeaponsScreenV2.spec | 29,551 / 411942369 → 29,994 / 484666740 | the V2 frame from Drafts.WeaponsScreen_FinalV3 |
| WeaponsScreenFinal.spec | 43,465 / 2422948396 → 43,862 / 4292235652 | the Final frame from Drafts.WeaponsScreen_FinalV3 |
| WeaponsFinalLayout.spec | 22,084 / 1489193695 → 22,481 / 3081392047 | the same |
| WeaponsScreenMin.spec | 12,698 / 915136087 → 13,099 / 237147629 | the Minimal frame from Drafts.WeaponsScreen_FinalV3 |

The retargets: `spec_retarget.lua` (each old text found exactly once, nothing changed unless all five applied).

## Checks

- Import (figma-roblox-ui-import, `--board`): 11 screen sizes, nothing off screen, 1080p section error 0.00 px, inner
  worst 0.00 px, no squeezed text, no missing pictures (`reference/weapon_loadout_figma_export/`).
- Smoke test (Edit, FreshRequire, a clone in ServerStorage): open → select → EQUIP (check moves) → BUY (one purchase
  sent, lock pops, toast) → UTILITY → SKINS → WEAR → back → loadout 2 → SOON → phone → close → Back; Destroy left 0
  runtime parts and the template as drawn; no warnings. It found two things, fixed: the grenade's Throw read "–"
  (the speed is `Throw.Speed`, 72) and Inspect's Blur now reports the target and the applied blur apart.

## Test results (Edit, filtered; 2026-11-18 ~02:10–02:20 UTC)

| Filter | Result |
|---|---|
| WeaponsScreenLoadout | 22 passed, 0 failed |
| WeaponsScreen (before the swap) | 122 passed, 0 failed |
| Weapons (after the swap: every Weapons* spec, the retargeted ones included) | 649 passed, 0 failed, 12 skipped |
| UIKit | 142 passed, 3 failed, 1 skipped — UiFx "reduced motion" ×2 and UiFxOoze: timing tests, the flakes the Inventory session reported before this build; UiFx is unchanged (53,977 / 1964745552) |
| Lobby | 1,350 passed, 4 failed, 5 skipped — LobbyLayout's audit flagged the scrim (2 × 2 screen to cover notches) → **fixed**: Scrim 1 × 1 as PLAN §3 says (LobbyLayout re-run 7 / 7); LobbySpawnShine ×2 and LobbyDrips sample real-time UiFx animations (Shine / drips) and fail while Studio isn't drawing (the Mac was locked); not touched by this build |

The template change after the swap: `UI.WeaponsScreen.Screen.Scrim.Size` 2 × 2 → 1 × 1 (template_live.lua updated too).

## Live playtest (2026-11-18 12:54–13:03 UTC, under the shared lock; the user back at the Mac)

Real clicks (`user_mouse_input`) on the WIP place's lobby, Studio test profile (162,489 coins; owns every gun of the three
slots; loadout 1 = Sniper / Pistol / RPG). Loaded in 10.5 s, 10–15 fps. Captures: `captures/live_*.jpg`.

| Step | Result |
|---|---|
| Bind | LobbyController State: `Weapons.Design = "Loadout"`, Mode Wide, View Guns |
| LOADOUT (lobby hotbar) | Shown = WeaponsScreen at 1.5 s (SPAWN wipe), blur 0 → 12 in ~0.45 s, intro Opening → Shown 2.22 → 3.00 s (≈ 0.78 s). PRIMARY: AK / Burst / Shotgun / Sniper in their rarity colours, Sniper selected + checked, mastery 2 (70 / 150), 120 / 5 / 138 / 60 / 2.4s, EQUIPPED |
| Select BURST RIFLE | EQUIP (green), INK BURST RIFLE, "six hits" description, mastery 1 (13 / 50), 36 / 24 / 77 / 409 / 1.8s |
| EQUIP | the server saved Primary = InkBurstRifle; the check moved, slot 1's picture swapped, EQUIPPED (~0.3 s) |
| SECONDARY / UTILITY | Pistol (1 row) / Grenade + RPG (RPG checked) |
| SKINS (AK) | 14 looks (Default, 10 owned, 3 locked), Tide Pool worn (WORN). WEAR Koi: the check moved, the gun took the Koi look, "Ink AK now wears Koi" for 2 s; WEAR Tide Pool back |
| Locked skin | Wildstyle: IN CRATES, "Drops from the Street Paint Crate" |
| CHARMS | SOON! bubble |
| SKINS again | back to the guns on the AK; EQUIP Sniper back |
| Tab 2 / Tab 1 | loadout 2 = AK (favourite: gold star) / Pistol / Grenade; tab 1 back (Selected 1) |
| Close (X) | Closing → faded in 0.35 s, blur 12 → 0, Back to the lobby at 0.35 s, the gui off at 0.57 s; the lobby HUD returns |
| Backspace | re-opened, Backspace closes the same way |
| Logs (Client + Server) | no errors; one warning on both, the known `rbxassetid://203785492` (wrong asset type), not from this screen |

- **Spent on the test profile: nothing.** Coins 162,489 before and after; loadout 1 (Sniper / Pistol / RPG), the AK's
  Tide Pool skin and the selected loadout (1) were put back as they were.
- **BUY was not tried live:** the test profile owns every gun of the three slots, and a BUY press on an owned gun only
  tests the refusal (and might charge test coins). It's covered by the smoke test and the spec (ShopModel's real
  two-step press); the BUY look is in the Edit capture below.
- **Found and fixed:** the gun's name ran under the FAVORITE star on long names (INK BURST RIFLE,
  `captures/live_2_select_burst.jpg`): the import's WeaponName box spanned 0.12–0.94 of the card, the star starts at
  0.90. The box is narrowed to 0.7050 of the card around the same centre (TextScaled shrinks long names to fit): the live
  template (`UI.WeaponsScreen…TitleCard.WeaponName`) and `template_live.lua` §6b.

## Edit capture + re-run (2026-11-18 13:06–13:10 UTC, under the shared lock)

- **Title fix applied in Studio:** `UI.WeaponsScreen.Screen.Board.Info.TitleCard.WeaponName.Size` 0.8205 → 0.7050 × 0.3394
  (one ChangeHistory recording). Measured on a preview: INK BURST RIFLE's text now ends 5 px left of the star (it ran
  ~30 px under it). `captures/edit_2_title_fixed_star.jpg`.
- **Preview** (a non-Archivable clone in StarterGui, fresh code, a profile without the Burst Rifle, removed afterwards):
  BUY 1,500 in yellow on the selected Burst Rifle row, the check still on the equipped AK, mastery 0 (0 / 10)
  (`captures/edit_1_buy_1500.jpg`); the phone layout (`_mode("Phone")`): three columns, no description / header / server
  line, nothing drawn off screen (the Info frame's empty box reaches 691 px of 640, its panel ends at 602 px)
  (`captures/edit_3_phone.jpg`).
- **Specs re-run after the fix** (Edit, Studio drawing): WeaponsScreenLoadout 22 / 0, LobbyLayout 7 / 0, LobbySpawnShine 4 / 0,
  LobbyDrips 2 / 0, UIKit 145 / 0 (1 skipped). The UiFx / Shine / drips failures of 11-17 were only Studio not drawing.

## Old frame deleted (2026-11-18 13:15–13:17 UTC, under the shared lock)

The user: *"Delete the parked old Weapons frame"*. `build/delete_finalv3.lua` (every check first, one ChangeHistory
recording):

- Removed `StarterGui.UI.Drafts.WeaponsScreen_FinalV3` (858 descendants: the FinalWeapons screen live 11-10..11-17 with its
  Final / Minimal / V2 frames). Nothing in the game's code named it; `Drafts.WeaponsScreen_Loadout` (this frame's raw
  import) is kept.
- The specs that bound it would have fallen back to the 11-04 raw import (`Drafts.WeaponsScreen_Import`, older than its
  binder), so they skip now, saying why: WeaponsScreenFinal.spec 43,862 / 4292235652 → 43,972 / 133016111,
  WeaponsFinalLayout.spec 22,481 / 3081392047 → 22,591 / 506958884, WeaponsScreenMin.spec 13,099 / 237147629 →
  13,138 / 1051160628 (skip text only). WeaponsScreenV2.spec skips by itself (its fallback draft doesn't exist).
- Weapons filter after: 554 passed, 0 failed, 16 skipped (before: 649 / 0 / 12; the 95 cases that stopped are the
  FinalWeapons specs, now four skips).
- Left as it is (not asked): the old binder code (`Screens.WeaponsScreenV1`, `WeaponsScreenV2`, `WeaponsScreenFinal`,
  `WeaponsScreenMin`, `WeaponsFinalLayout`). No template reaches it now, but the dispatcher still requires V1 at load, so
  removing it is a code change of its own.

Then the user (*"Yes, delete them"*), 13:20 UTC: `build/delete_old_weapons_drafts.lua` (ran as 4,361 bytes / 3568781284;
every check first, one ChangeHistory recording) removed the seven older parked Weapons frames, 1,951 descendants:

| Draft | What it was | Descendants |
|---|---|---|
| WeaponsScreen_Temp | the 10-13 temp WEAPONS frame | 944 |
| WeaponsScreen_Import_Loadout1015 | the 10-15 InkShot Loadout import | 335 |
| WeaponsScreen_Import | the 11-04 FinalWeapons raw import | 132 |
| WeaponsScreen_FinalV1 | FinalWeapons as of 11-05 | 131 |
| WeaponsScreen_V3 | the 11-08 FinalWeapons rework draft | 133 |
| WeaponsScreen_FinalV2 | FinalWeapons as of 11-08 | 133 |
| WeaponsScreen_V4 | the 11-10 FinalWeapons update draft | 143 |

- Kept: `WeaponsScreen_Loadout` (the live frame's raw import), `WeaponShopScreen_Group317` / `_Group364` / `_Final` and
  `WeaponsFrameSettingsScreen_Import` (the gameplay HUD's "Weapons Frame & Settings", 1785:38): other screens.
- Only WeaponsScreen.spec still bound one (`_Temp`); it already skipped without it, so only its skip text changed:
  43,206 / 1475834998 → 43,214 / 1558045531. Nothing in the game's code named any of them.
- After: Weapons filter 545 passed, 0 failed, 17 skipped (the temp frame's spec is the new skip); UIKit 145 passed,
  0 failed, 1 skipped. Shared lock held 13:20–13:23 UTC.
- The earlier builds' own swap / rollback scripts (`reference/loadout_inkshot/build/`, `reference/final_weapons/build_v2/`,
  `build_v3/`) name these drafts; they are records of finished runs and can't be re-run now.

**14:02 UTC: Studio closed WIP.** Team Create lost its connection because the network's SSL inspection is back
(curl to roblox.com: ssl_verify_result 20), and Studio wrote AutoRecovery_11.rbxl; the Inventory session asks that the
recovery file be skipped (not deleted) and WIP opened from the cloud. So the Ctrl+Z route above is gone. WIP is a Team
Create place, so the deletions and patches above were most likely already in the cloud copy (Team Create syncs edits as
they happen): re-check by checksum when WIP is open again (title box 0.7050; Drafts without WeaponsScreen_FinalV3 and the
seven drafts; WeaponsScreen.spec 43,214 / 1558045531, WeaponsScreenFinal.spec 43,972 / 133016111, WeaponsFinalLayout.spec
22,591 / 506958884, WeaponsScreenMin.spec 13,138 / 1051160628). Version History still has the frames.

## Old code removal (staged 2026-11-18, NOT applied yet)

The user: *"Yes, remove it"* (the old Weapons screen's code and specs). Ready in `build/removal/`, not run: Studio closed
WIP (above) before the Inventory session's playtest lock came free. Nothing of it is in the place.

- `removal/push.json` → `removal/stage_out/RM_*.lua`, `removal/push_dry.lua` / `push.lua` (`tools/stage_push.py`, chunks
  ≤ 16 KB; each target must still be its 11-17 source, rebuilt in `removal/before/`):
  - `Screens.WeaponsScreen` → Loadout only (5,982 / 1537651163 → 3,504 / 2489386893): no V1 require; V1's `Actions` /
    `View` / `Binder` types copied as they were (LobbyController's 14 `WeaponsScreen.Binder` casts and 2 `View` uses
    type-check as before); `isV2` / `isFinal` / `isMinimal` and V1's constants dropped (only the old binders used them).
  - `WeaponLoadoutLayout` (14,191 / 2945952672 → 14,546 / 1367877586): `WeaponsFinalLayout.mode` / `.input` ported
    verbatim (its own fallback copy missed pad / controller, TV mode and touch-only phones), no lookup of that module.
  - `WeaponsScreenLoadout.spec` (21,803 / 2730195285 → 24,179 / 1248760320): + "devices: the mode per screen and input"
    (4 cases from WeaponsFinalLayout.spec).
- `removal/delete_old_code.lua` (after push.lua; refuses unless the push is in and no remaining script names a module
  that goes, comments excluded): `Screens.WeaponsScreenV1` / `V2` / `Final` / `Min`, `LobbyController.WeaponsFinalLayout`,
  `WeaponsMotion` (only WeaponsScreenFinal used it); Tests.Lobby `WeaponsScreen` / `V2` / `Final` / `Min` / `FinalLayout`
  specs. Kept (the live screen uses them): WeaponsFinalModel, WeaponsMinModel (WeaponsFinalModel needs it), WeaponsModel,
  LoadoutModel, LoadoutStage, WeaponPreview.
- Local copies to compare with Studio's before deleting (bytes / checksum): V1 70,544 / 1600911805
  (`mobile_gameplay/live/src/…`), V2 55,654 / 2999708456 (`loadout_inkshot/build/lead/code/`), Final 154,521 / 3738170033
  and WeaponsFinalLayout 52,554 / 3647200382 and WeaponsMotion 39,838 / 866248651 (`build/pull/`), Min 64,328 / 4089551258
  (`lobby_minimal/build/weapons/code/`).
- **To apply** (Edit, under the shared lock): the re-check above, run the four `RM_*` chunks, `push_dry.lua`, `push.lua`,
  `delete_old_code.lua`, then the Weapons / UIKit / Lobby specs and a live LOADOUT open.

## Not done / owed

- Not published by this session (publishing is the user's call).
- A live BUY needs a profile that lacks a gun (a second test account); the phone layout is checked in code, specs and
  the Edit capture, not on a phone.

## Rollback

**None since 2026-11-18:** the FinalWeapons frame was deleted at the user's request, so `build/rollback.lua` (marked
RETIRED) stops at its first check and changes nothing. To go back anyway: Ctrl+Z in the same Studio session (one recording,
"WEAPONS: delete the parked FinalWeapons frame"), or take it from an older version of the place (Version History: any
version saved between 2026-11-04 and this deletion has it, live before 11-17 and parked after), park it as
`Drafts.WeaponsScreen_FinalV3`, then run rollback.lua.

Before 11-18: `build/rollback.lua` in Studio (Edit) put UI.WeaponsScreen back to the FinalWeapons screen, the Weapon Loadout
frame back to Drafts.WeaponsScreen_LoadoutLive, BlankJoin back to true, with no code change.

## Files

`code/` (sources), `code/specs/`, `pull/` + `before/` (the 17 live sources as they were), `template_live.lua` (the
runtime template from the raw import), `swap.lua`, `rollback.lua` (retired 11-18), `spec_retarget.lua`,
`delete_finalv3.lua` (11-18; ran as 4,865 bytes / 2057075304, one header comment corrected after),
`delete_old_weapons_drafts.lua` (11-18; 4,361 bytes / 3568781284), `push.json` +
`tools/stage_push.py`, `specs_push/`, `captures/`.
