# FinalSettings: BUILT + LIVE in WIP (2026-11-02)

## The request

The user, 2026-11-02:
- "Now implement the SettingsPlan into Studio under the WIP place";
- import every frame, scaled for Mobile, Console and PC;
- the plan's animation, tweens and effects;
- remove the Account page;
- before that, add the splat on the left side of the selected category;
- then: "Open up multiple chats/worktrees to speed up the process".

The plan is `reference/final_settings/PLAN.md` (artifact https://claude.ai/artifact/5p73XSRkXePNxJmkFkVMdV, version 11). The contract is `../CONTRACT.md`.

## What is live

`StarterGui.UI.SettingsScreen` is the FinalSettings template (`Design = "Final"`, Figma "FinalSettings · Build" 1549:38), bound through the facade by `Menus.Screens.SettingsFinal`.
- **Pages:** four (General, Audio, Graphics, Controls). Account is gone, as the user asked.
- **Motion and effects:**
  - M1 open after the SPAWN wipe, M2 tabs, M3–M15 from `SettingsMotion` (the preview's numbers);
  - ink splats I1–I10 through `SettingsInk` (the game's InkSplat kit, TimeScale 4, size 0.6);
  - E1–E11.
- **Textures:** halftone corners only, baked into the panel and active-tab pictures.
- **Splats:** corner splats, plus the selected-tab splat, which jumps to the new tab and lands (Stamp, 6 droplets).
- **Devices:**
  - PC: the 1920 board, scaled to fit;
  - console: board ×0.92 in the safe area, LB / RB / B / X / Y glyphs, focus ring;
  - phone and tablet: the touch layout (D13: rail, 72 px rows, steppers, key binds hidden).
- **New settings and systems (fs-systems):**
  - Hit Sounds, Mute In Background, Shadows, Particles (Low / Medium / High) and UI Scale (80–120 %);
  - the Show FPS counter;
  - UI Scale skips screens tagged `UiScaleSelf = true` (asked by the LobbyHUD build).

## Sessions and their records

| Session | Folder | Pushed (final checksums) |
|---|---|---|
| fs-import | `../import/` (README.md, tree.txt, CHANGES.md) | `Drafts.SettingsScreen_Final` (build.lua 3066397373, Scaler 4277262801, 18 images), now live as UI.SettingsScreen |
| fs-screen | `../screen/` | FinalLayout 1453924470, SettingsFinal 2534986789 (+ StandIn 3961568857), Menus.SettingsFinal.spec 2871055150 |
| fs-rows | `../rows/` | FinalRows 745245080, Menus.FinalRows.spec 2813016432 |
| fs-ink | `../ink/` | SettingsInk 1359466778, Menus.SettingsInk.spec 2048213854 |
| fs-systems | `../systems/` | the SettingsConfig / Types.Player / SettingsLayout fields; AudioController, FXConfig, FXController (+ Quality), ProjectileRenderer; the new DisplaySettingsController (+ Shadows, UiScaler, FpsCounter) and SettingsSystems specs. Its CHANGES.md has the table. |
| fs-plan | `reference/final_settings/` | PLAN.md, page and preview without Account; the selected-tab splat; videos re-rendered; artifact v10 → v11 (touch-close ink fix) |

## Lead pushes

| Script | Before | After | Change |
|---|---|---|---|
| `Menus.Model.SettingsMotion` (new) | n/a | **4280265712** (8717 B) | The PLAN §5 table as data plus helpers. Earlier pushes: 2812491199, then 3904797122 (SelectedSplat Drops 8 / OpenDelay 0.12), then + the InkFx / CornerSplats switches. |
| `Menus.Screens.Settings` (the facade) | 255443371 | **1241045375** (7260 B) | `Design == "Final"` → SettingsFinal, required lazily inside the build's pcall; `Kind()` returns "Final" |
| `ServerStorage.Tests.Menus.SettingsDesigner.spec` | 4217272128 | **943095929** | parked-template pick when the live template has any `Design` (it only checked "InkShot") |
| `ServerStorage.Tests.Menus.SettingsVisibility.spec` | 3926205617 | **3317560810** | the same |

Before / after copies are in `before/`, `code/`, `code/specs/` and `pull/`.

## Swap

- `swap.lua` (1972 B, 1003259258), after a passing `dry/swap_dry.lua`: UI.SettingsScreen (InkShot) → `Drafts.SettingsScreen_InkShot`, and `Drafts.SettingsScreen_Final` → UI.SettingsScreen.
- Enabled, ResetOnSpawn and DisplayOrder were copied over. The new template keeps its own IgnoreGuiInset = true and DeviceSafeInsets, and its importer Scaler.
- **Rollback:** run `rollback.lua` (1971 B, 682569312) through the 8950 loader; it is in the skill's loader format. No code change is needed: the facade binds InkShot again by its `Design` attribute.

## Tests

**Filtered, before the swap:** Menus 259 / 0 / 2 skipped; SettingsSystems 48 / 0; Data/Settings 7 / 0; UIKit 128 / 3.

**After the swap:**
- Menus first showed 251 / 9: the SettingsDesigner / Visibility specs picked the live (Final) template. They are retargeted (above).
- UIKit/UiScreens 16 / 0, Contracts 10 / 0, OpenWipe 9 / 0.
- Menus/SettingsFinal 28 / 0 and Menus/FinalRows 40 / 0, on the final pushes.

**Full suite (02:27–02:30 UTC):** 7056 passed, 11 failed, 94 skipped (161 s). Studio was not drawing (the Mac's screen was locked). None of the 11 is from this build:

| Failure | Count | Cause |
|---|---|---|
| UiFx Button | 2 | Tween timing with Studio not drawing (known, memory wip-place-codebase) |
| UiFxOoze, LobbyDrips | 1 each | the same |
| LobbySpawnShine | 2 | the same |
| Lobby/LobbyHudPolished | 3 | The LobbyHUD build's own spec, mid-build (their lead said to ignore it) |
| Maps/TidewaterPlaza TestingMap validation | 1 | The accepted known failure |
| InputCamera/KeyBindsRuntime "HudKeycaps press their caps…" | 1 | A stale spec, not from this build. The 2026-10-28 old-HUD cleanup (stage 1) removed the Reload cap from `MatchHud.HudKeycaps.Caps` (601634423; its own comment says so), but KeyBindsRuntime.spec:225 still expects `_byKey[R] = { "Reload" }`. It fails alone too, and KeyBinds is unchanged (1045084884). Left for the HUD's owner. |

## Live playtest (2026-11-02, ~02:55–03:12 UTC, Studio in front at ~15 fps, caffeinate on with the user's OK)

Captures are in `captures/live_*.jpg`.

| Check | Result |
|---|---|
| K opens Settings | PASS: enabled 1.09 s after K (the SPAWN wipe, then M1); General page with the selected-tab splat, the corner splats, the halftone corner, the open ink flash drying |
| Real mouse click on the AUDIO tab | PASS: M2 grow, the splat jumps and lands, 8 rows (incl. Hit Sounds / Mute In Background) |
| Real slider drag (Master 80 → 35) | PASS: the value counts, knob grow + glow |
| Mouse wheel | PASS: Audio scrolled to its end (176.7), top soft edge on |
| Toggles (Hit Sounds off, Show FPS on) | PASS: the toggle ink burst; the FPS counter pill appears at the top left |
| Rebind | PASS: a click puts Reload in PRESS A KEY with the green pulse; K inside the window is blocked (Settings stays open); T binds Reload = T (KeyBinds override); the 5 s timeout puts the cap back. A first K, sent after the timeout, closed Settings as the toggle should, so that is not a bug |
| SAVE | PASS: the press burst + the "SETTINGS SAVED" toast landing as a splat in the footer middle |
| RESET | PASS: SURE? (red art + red burst), then the second press restored the Controls page and the key binds (Reload R, no overrides) |
| Graphics Shadows off | PASS: `Lighting.GlobalShadows = false` on the client (DisplaySettingsController forced) |
| UI Scale 120 % | PASS: applied after the close to 15 screens (the LobbyHUD's LobbyScreen excluded through UiScaleSelf) |
| BACK | PASS: closed in 0.29 s, no ink left in the hidden screen |
| The LobbyHUD's new top bar (gear → bar → Settings) | PASS: opened in 1.15 s |
| Console / gamepad layout (FinalBridge Device "Gamepad") | PASS: LB / RB on the rail; B on BACK, X on RESET, Y on SAVE |
| Touch layouts (Device "Touch": Tablet at 1464×640, Phone at 844×390) | **BUG 1:** the header title / subtitle / version render ~10× too big (Title 884×349 vs 474×33.5 on PC; BigText UIScale 3.49). Only live; the screen session's Edit captures looked right. Sent to fs-screen. |
| Touch → back to the board layout | **BUG 2:** the title stays centred / shifted right (474 px box). Sent to fs-screen. |
| Console | No errors from the settings code. |
| Studio test profile | Every setting changed during the test was reset (RESET on General / Audio / Graphics / Controls): Master 80, Hit Sounds on, Show FPS off, Shadows on, UI Scale 1, Reload R. |

Observation for the LobbyHUD build (sent to its lead): with Show FPS on, the lobby showed two FPS readouts, our pill (top left) and their status line's "15 FPS". Settled below by the user's ★ D17.

## Fixes after the playtest (2026-11-02, 03:17–03:22 UTC)

All three were pushed after the LobbyHUD playtest released `.playtest_lock`. They went in one at a time under a new build push lock (`build/.push_lock`: mkdir = take, owner file, rm = release). fs-rows pushed before the rule reached it, overlapping fs-screen's window on different files; the lead's rerun below covers it.

| Session | Script | Before | After | Why |
|---|---|---|---|---|
| fs-screen | `Menus.Screens.SettingsFinal` | 2534986789 | **1016641697** (111870 B) | **Touch header bug.** UiScreens' `UiScale.Attach` (live only, never in Edit) re-fits every FitLine label from its `BaseSize` attribute whenever its parent resizes, and on Show. On touch the screen grows Header / Footer to the whole canvas, so the imported title measured 349 px and got BigText 3.49. Back on the board it snapped to the imported 800 px box (shifted). Now every label the screen sizes writes its box into `BaseSize` and calls `UiScale.FitLine` (the QuestPanel / DashView pattern). Repro: `build/screen/repro_fitline.lua`; record in `build/screen/CHANGES.md`. |
| fs-rows | `Menus.Model.FinalRows` | 745245080 | **1281944763** (111449 B) | The same snap-back guard for row labels (toggle ON / OFF labels, re-placed titles, picker labels 17 → 26, stepper labels, PRESS A KEY). Nothing snapped in practice (row text stays under 100 px), but a stale `BaseSize` could. Record: `build/rows/CHANGES.md` "Fourth pass". |
| fs-rows | `Tests.Menus.FinalRows.spec` | 2813016432 | **689846940** | + a case: every FitLine label keeps `BaseSize` = Size, on phone rows and mid-motion on board rows (41 cases). |
| fs-systems | `DisplaySettingsController` | 4033909042 | **226768887** (9739 B) | **The user's ★ D17** in the LobbyHUD plan (`reference/lobby_hud_polished/PLAN.md` §10): "The lobby line always shows FPS (it's your design); the toggle drives the in-match counter (FinalSettings D18)". The pill hides while the player is in the lobby: `Deployed == false` or LobbyScreen shown. It follows the player in and out live. |
| fs-systems | `DisplaySettingsController.FpsCounter` | 937327578 | **2945488971** (7942 B) | `FpsCounter.LobbyHidden = true`: the switch (false = shown wherever Show FPS is on, as before); `FpsCounter.wanted(showFps, inLobby, lobbyHidden?)` |
| fs-systems | `Tests.SettingsSystems.FpsCounter.spec` | 4184801298 | **3627897142** | + the D17 cases |

The lead verified every script by checksum in Studio afterwards (all 14 FinalSettings scripts match the local copies).

**Tests after the fixes (03:23 UTC, Studio drawing):**
- Menus 261 / 0 / 2 skipped;
- SettingsSystems 52 / 0;
- Data/Settings 7 / 0;
- UIKit 131 / 0 / 1 (the tween-timing flakes pass with Studio drawing).

## Live recheck (2026-11-02, 03:25–03:34 UTC, lock taken and released, LobbyHUD lead told before and after)

Captures are `captures/recheck_16…20`.

| Check | Result |
|---|---|
| Touch, tablet (1464×640) | **FIXED.** Title 1129×36, Subtitle 1129×14, Version 480×14, no BigText (was 884×349 at BigText 3.49). It matches fs-screen's repro numbers exactly. |
| Touch, phone (Viewport 844×390) | **FIXED.** Title 548×26, no BigText (was 509×212 at 2.13). Subtitle and Version are hidden on phone by design. |
| Touch → PC, twice, then a tab switch | **FIXED.** The title is back at 785×33, x 481, left-aligned (was 474×33 at x 637), and stays there. |
| The selected-tab splat on PC | As designed: the plan's approved still (`page/stills/audio.jpg`) shows the same small nub. The splat sits mostly behind the open tab, clipped at the board's left edge (`Rail.SplatClip`). |
| Show FPS on, in the lobby | **D17 PASS.** Only the LobbyHUD status line shows FPS; our pill isn't created (`InLobby = true`). |
| Deployed (the client's Deployed attribute set true locally, LobbyScreen hidden) | **D17 PASS.** The pill shows "15 FPS" at the top left of the match HUD (just above the minimap's ring). It hides again when Deployed goes false. |
| Console | No errors from the settings code. The three asset warnings at load (203785492 ×2, 1648954) and the LobbyHUD lead's 81504106 are older noise (tester_build PLAN N5; hit_kill_fx and final_gameplay_hud records), not from this build. |
| Studio test profile | Show FPS turned back off (State `ShowFps = false`). Nothing else was changed. |

The old Studio shortcut (LobbyScreen `SpawnAction = "Deploy"` + LobbyController `Action "Deploy"`) opened the Equip screen but didn't deploy. The LobbyHUD lead found why: since 2026-10-23 the Equip frame is a "blank join". EquipController's `lock("Spawn")` refuses while any of the 4 slots is empty; fill them and it auto-deploys.

## Real-match check (2026-11-02, 03:42–03:45 UTC, lock taken and released)

`MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")` gives a bot duel on Starter Arena 1v1 through a Studio trip. Capture: `captures/recheck_21`.

| Check | Result |
|---|---|
| Show FPS on in the lobby (a real toggle click) | No pill (`InLobby = true`) |
| Deployed by the duel trip | **PASS:** the pill shows "15 FPS" at the top left through the loadout pick and the match (`InLobby = false`), over the splatted screen too |
| L back to the lobby | **PASS:** `Deployed = false`, the pill is hidden |
| Console | No errors from the settings code. The trip formed, started, quit and returned cleanly. |
| Studio test profile | Show FPS back off |

## Live checks still owed

- **Systems:**
  - Mute In Background on a focus loss;
  - the Hit Sounds gate in a match.
- **Touch and pad, by hand:**
  - touch: steppers, native scroll, close;
  - gamepad: the focus ring moving, A / B, Aim Assist in Aim Mode's slot.
- **Your Player** (Reduce Motion on): nothing changes.
- **Left for later (the user's call, 2026-11-03):** the MIT notice (10-15 D12) and the texture credits (amz, Akie) lost their home with the Account page's Credits row. Offered a Credits row at the end of GENERAL, the user said "Leave it for later". Nothing was added; it still needs a home before release.

## Coordination

The LobbyHUD build (lead session "LobbyHUD design plan with animations") shared the Studio. We agreed on file ownership, and each side messages the other before a full suite or a playtest. Their UiScaleSelf request was done by fs-systems.
