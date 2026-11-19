# FinalSettings build: systems session

2026-11-02, session **fs-systems** (systems), for the lead **SettingsPlan**. Contract: `../CONTRACT.md` §6.
Studio `be834789-…` (WIP, placeId 116196356143708), Edit mode only, no playtests, filtered specs only.

## What it does

Five new `SettingsConfig` fields and the systems behind them, plus the Show FPS counter. **Every system is inert at
its default**, so a player who never opens the settings plays exactly today's game.

| Field | Default | System | Behaviour |
|---|---|---|---|
| `HitSounds` | `true` | AudioController | Off: `:Play` refuses the hit-marker family before playing (HitMarker, Headshot, HitImmune = everything CombatFeedback plays, INKWAVE aliases too). Trace result `HitSoundsOff`. Read live on every play. |
| `MuteInBackground` | `false` | AudioController | On: `UserInputService.WindowFocusReleased` fades Master to 0 over 0.2 s; `WindowFocused` fades it back. Turning the setting off while in the background restores at once. Nested buses, so Master silences every InkAudio bus. |
| `Shadows` | `true` | DisplaySettingsController/Shadows | Off: client `Lighting.GlobalShadows = false`. On: gives back the place's own value. Nothing is written while on. A change someone else makes while forced off (a map, the weapon showroom restoring the lobby) is remembered and kept off. |
| `Particles` | `"High"` (`Low`, `Medium`, `High`) | FXController + Quality, ProjectileRenderer | Low / Medium cap the particle fields of the graphics tier (`FXConfig.ParticleCaps`: CountScale, MaxBanks, MinQuality, GlowRate, MaxWakes, WakeRate) at that tier's own values; the lower value wins, so the graphics tier still caps. High = the same params table as today. Distances, budgets, footsteps, screen grade and blur stay on the graphics tier. The ink VFX (ShotVfx) take the lower of the two tiers (picked up within `ShotVfxConfig.TierRefresh`). |
| `UiScale` | `1` (0.8–1.2) | DisplaySettingsController/UiScaler | Every screen UiScreens binds (except InkSplatterScreen), part by part: each direct part of a root frame gets a `SettingsUiScale` UIScale around its own anchor. A widget grows only until it touches its root's edge, and shrinks freely. `Board` / `Canvas` only shrink. Parts ≥ 98 % of the root (backdrops, scrims, borders, template holders) stay. The SettingsScreen takes a new value 0.4 s after it closes, so its own slider never moves under the pointer. k = 1 creates and connects nothing. |
| `ShowFps` (existing) | `false` | DisplaySettingsController/FpsCounter | Plan D18: "60 FPS" in a dark pill, top left under the Roblox top bar. Preview numbers: 22 px in, 20 px down, Builder Sans ExtraBold 20 px, white on black 55 %, 6 px corners, at 1920×1080. Scaled with the screen (never under 75 %) and by UI Scale. Fades in over 0.2 s. Updates twice a second. Counts frames (PreRender) only while shown; the ScreenGui `FpsCounter` (DisplayOrder 90) is only created the first time it turns on. |

### Why UI Scale is per part and not one UIScale per ScreenGui (contract §6 said "a UIScale ... on every ScreenGui")

Found in Studio, measured in Edit mode:
- **Today's fit.** The designer screens are scale-based: a full-screen root with centre-anchored parts, or a 16:9 Board, or a 1920×1080 Canvas with a `Fit` UIScale. `Client.UI.UiScale` only rescales pixel values (strokes, shadows, big text) by min(w/1920, h/1080).
- **A UIScale under the ScreenGui** changes only offset-sized things. A 0.2×0.1 part stayed 292.8×64 px at 0.8 and at 1.2.
- **A UIScale on a root frame** scales around the screen centre. At 1.2 a bottom-left HUD card ends 9 % off screen. It would also collide with `UiScreens.Transitions`' "UiScreensPop" UIScale on the same roots.
- **Roblox applies only the first UIScale child of an object.** Measured: adding a second UIScale changed nothing until the first was moved.

So `SettingsUiScale` goes first among a part's UIScales: the existing ones are re-parented after it, keeping their names and the references binders hold. It carries k × the Scale of every other UIScale child, followed live. Binder poses, pops and MinimalKit's `Fit` keep animating, k times larger or smaller.

Measured in Edit mode:
- At 1.2, a 292.8 px centre part became 351.36 px.
- An edge card stopped at 1.0777× (its room).
- A binder's 0.5 pose became 0.6 and followed it to 0.96.
- At 0.8, the board shrank to 0.8.
- Back to 1, no `SettingsUiScale` was left and the binder's pose applied again.

Side effect only while UI Scale ≠ 100 %:
- Two binders add their UIScale only when a part has none (`PassController` Pose, `QuestToast` QuestCover), so they take their no-UIScale paths. QuestToast hides the HUD parts it covers instead of shrinking them; Pass parts skip their pose.
- A `FindFirstChildOfClass("UIScale")` user gets ours; its value counts as one more factor.

## Scripts touched (before → after, `(h*31+byte) mod 2^32`)

Before copies are in `live/`, after copies in `after/`. Every edit was an exact-string `multi_edit`, made after its old checksum matched.

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.SettingsConfig` | 559224208 | **3397307951** | + 5 fields, dated header note |
| `ReplicatedStorage.Shared.Types.Player` | 223072098 | **3141752396** | `PlayerSettings` + 5 fields, `ParticleLevel` type |
| `…Menus.Model.SettingsLayout` | 965069538 | **3459608322** | rows: AUDIO Hit sounds, Mute in background; GRAPHICS Shadows, Particles (LOW/MEDIUM/HIGH), UI scale (Percent: 80–120 % in 5 % steps). Needed because SettingsBinding / SettingsDesigner / MenusSmoke require one row per field. |
| `…Controllers.AudioController` (hot) | 4280188676 | **100514297** | Hit Sounds gate in `:Play`, `:IsCueMuted(cue)`, `:HoldMaster(held, fade?)`, `:SetWindowFocused(focused, fade?)`, background hold in `refreshBuses` / `step`, focus events + setting in `Start`, DevBridge `Focus` / `Gates` (an intermediate push was 921137660) |
| `ReplicatedStorage.Shared.Config.FXConfig` | 3768022935 | **4120294952** | + `ParticleCaps` |
| `…Controllers.FXController.Quality` | 1886409325 | **3425388286** | + `capTier`, `capParams` (pure) |
| `…Controllers.FXController` | 1379175978 | **3094279205** | `applyTier` caps params by `Particles`; `Changed` re-applies on `Particles`. No new top-level local: it is at 199 of Luau's 200. |
| `…Client.Rendering.ProjectileRenderer` | 3405626399 | **2135240967** | `graphicsTier()` takes `Quality.capTier(tier, Particles)` |
| `ServerStorage.Tests.InputCamera.Settings.spec` | 4256250429 | **4138419749** | `CONTRACT_KEYS` + the 5 keys |
| `ServerStorage.Tests.Menus.SettingsBinding.spec` | 566959647 | **2550426887** | AUDIO row list + HitSounds, MuteInBackground |

**Not changed:** DataService. Its validator, sanitize, reconcile and isValid all derive from SettingsConfig. A profile saved before today loads with the new defaults and no repairs (spec NewFields). RemoteFuzz's `RequestSaveSettings` template lists a subset on purpose (partial saves), so it needed nothing.

## New scripts (pushed: GetAsync from port 8955 → checksum → parented)

| Script | Checksum |
|---|---|
| `StarterPlayerScripts.Client.Controllers.DisplaySettingsController` (Loader unit after SettingsController + UiScreens; `:GetState()`; DevBridge `State` / `Rescan`) | **226768887** (pushes: 3430101636, then 4033909042 for "UiScaleSelf", then this for "FPS pill hidden in the lobby (D17)") |
| `…DisplaySettingsController.Shadows` | **3708315174** |
| `…DisplaySettingsController.UiScaler` | **44336519** (first push 1852592708) |
| `…DisplaySettingsController.FpsCounter` | **2945488971** (first push 937327578) |
| `ServerStorage.Tests.SettingsSystems.NewFields.spec` | 2456581166 |
| `ServerStorage.Tests.SettingsSystems.HitSounds.spec` | 2259933190 |
| `ServerStorage.Tests.SettingsSystems.BackgroundMute.spec` | 3397071084 |
| `ServerStorage.Tests.SettingsSystems.ParticleCap.spec` | 2858094250 |
| `ServerStorage.Tests.SettingsSystems.Shadows.spec` | 1119365930 |
| `ServerStorage.Tests.SettingsSystems.UiScale.spec` | 349450106 (first push 1710521544) |
| `ServerStorage.Tests.SettingsSystems.FpsCounter.spec` | 3627897142 (first push 4184801298) |

Sources: `new/` (specs in `new/specs/`).

## Specs (filtered, Edit mode)

- `Filter = "SettingsSystems"`: **48 passed, 0 failed**.
- Regression filters, all passed (335 tests in all):
  - InputCamera/Settings 9, Menus/SettingsBinding 15, Data/Settings 7, Data/NetValidators 4, Data/ProfileSchema 21, Data/Migrations 67;
  - Menus/SettingsDesigner 7, Menus/SettingsVisibility 8, Menus/MenusSmoke 13, Menus/SettingsInkShot 21, Menus/UiVolume 3, Menus/ColorblindInks 6;
  - AudioFX/AudioBuses 19, AudioFX/CueMapping 25, AudioFX/Quality 13, AudioFX/FxUnits 13, AudioFX/ShotVfx 50;
  - UIKit/UiScale 16, Core/Loader 18.
- The full suite was not run (the lead runs it).

## Live checks owed (the lead's playtest)

1. **Boot.** No Loader error for `DisplaySettingsController`. `DisplaySettingsController.DevBridge:Invoke("State")` → UiScale 1, Screens {}, ShadowsForced false.
2. **Hit Sounds.** Off, then hit a bot: no tick or headshot ding. `AudioController.DevBridge:Invoke("Trace", 5)` shows `HitSoundsOff`. On again: ticks come back.
3. **Mute In Background.**
   - On, then click another window: the game goes silent within 0.2 s; click back: sound returns.
   - `AudioController.DevBridge:Invoke("Focus", false / true)` simulates it, and `("Gates")` reads the state.
   - Off: tabbing out changes nothing.
4. **Shadows.**
   - Off: shadows disappear. On: back.
   - Open and close the weapon showroom with shadows off: still off after.
   - Turn them on again: the lobby's shadows return.
5. **Particles.** LOW vs HIGH on a High graphics tier: fewer ink globs and impacts, fewer wakes. FX DevBridge `Stats` (tier / banks).
6. **UI Scale.**
   - 80 % and 120 % on the match HUD: widgets shrink and grow in place, edge widgets stay on screen.
   - Lobby HUD, the minimal Weapons / Inventory / Gamemodes / Pass frames, the death screen and results: boards only shrink.
   - Binder pops and poses still animate.
   - The settings screen keeps its size while open and takes the new size when reopened.
   - Back to 100 %: `State.Widgets` = 0.
   - Phone emulation at 80 %.
7. **Show FPS.**
   - On: "NN FPS" top left under the top bar on PC; check phone and console too.
   - Off: it fades away. `State.Fps` reads it.
8. **Save / rejoin.** All five fields persist through a rejoin (profile save).

## Notes for the screen / rows sessions

Field names, kinds and ranges as above. `SettingsLayout.findRow(key)` now has a row for each field:
- UiScale: Slider, Step 0.05, Format Percent.
- Particles: Choice with ValueLabels LOW / MEDIUM / HIGH, values in order Low, Medium, High.

`AudioController:IsCueMuted("HitMarker")` reads the Hit Sounds gate if a row wants to preview it.

## UiScaleSelf (later on 2026-11-02, for the LobbyHUD build)

The lead (SettingsPlan) relayed a request from the LobbyHUD build lead ("LobbyHUD design plan with animations",
`local_881e3be2-…`). Their LobbyScreen (and maybe MatchmakingScreen) folds UI Scale into its own layout: HudPolished
reads `SettingsController:GetValue("UiScale")` and scales each section from its own edge. Until now they stripped our
`SettingsUiScale` UIScales by hand.

Change:
- **UiScaler.** A ScreenGui with the attribute `UiScaleSelf = true` gets no `SettingsUiScale`. New `UiScaler.scalesItself(gui)` and `UiScaler.SelfAttribute = "UiScaleSelf"`.
  - An attachment remembers the setting it was given (`wanted`) and draws 1 while the attribute is true.
  - While the setting is not 1 it follows the attribute live (one `GetAttributeChangedSignal`):
    - turning it on releases every `SettingsUiScale` at once, and the binder's own UIScales apply again;
    - turning it off scales the screen again.
  - At k = 1 nothing is connected, as before.
- **DisplaySettingsController.** The bind loop, the `UiScale` changes and DevBridge `Rescan` all go through `UiScaler.attach` / `:SetScale`, so they skip such screens. `GetState()` / DevBridge `State` now list them in `SelfScaled`.

| Script | Before | After |
|---|---|---|
| `…DisplaySettingsController.UiScaler` | 1852592708 | **44336519** |
| `…Controllers.DisplaySettingsController` | 3430101636 | **4033909042** |
| `ServerStorage.Tests.SettingsSystems.UiScale.spec` | 1710521544 | **349450106** (+2 cases: a UiScaleSelf screen gets nothing; one already scaled is released when the attribute turns on and scaled again when it turns off) |

Before copies: `before_uiscaleself/`. Pushed checksum-first (old sources matched). `Filter = "SettingsSystems"`: **50 passed, 0 failed**.

Live check owed: with UI Scale at 80 % or 120 % in the lobby, `DisplaySettingsController.DevBridge:Invoke("State").SelfScaled` lists LobbyScreen, and no `SettingsUiScale` exists under `PlayerGui.LobbyScreen`.

## FPS pill hidden in the lobby (D17; later on 2026-11-02)

The lead (SettingsPlan) asked for this on behalf of the LobbyHUD lead. It applies the user's ★ D17 in `reference/lobby_hud_polished/PLAN.md` §10: "The lobby line always shows FPS (it's your design); the toggle drives the in-match counter". In that day's live playtest, Show FPS on put two FPS readouts in the lobby: our pill and their status line.

**Rule:** the pill shows when Show FPS is on **and** the player is not in the lobby.

**In the lobby** means either of:
- the Player attribute `Deployed` is false (the check LobbyController and AudioController already use);
- `UiScreens:IsShown("LobbyScreen")`.

**Live, no polling.** These re-apply the rule:
- `Player:GetAttributeChangedSignal("Deployed")`;
- `UiScreens.Shown` / `UiScreens.Hidden` for LobbyScreen;
- the ShowFps change, as before.

Going into a round shows the pill and coming back to the lobby hides it. The counter is only created, and only counts frames, while the pill shows.

**Switch:** `FpsCounter.LobbyHidden = true`, commented with D17. `false` gives the first build: the pill wherever Show FPS is on. The rule itself is the pure `FpsCounter.wanted(showFps, inLobby, lobbyHidden?)`. DevBridge `State` gained `InLobby`.

| Script | Before | After |
|---|---|---|
| `…Controllers.DisplaySettingsController` | 4033909042 | **226768887** |
| `…DisplaySettingsController.FpsCounter` | 937327578 | **2945488971** |
| `ServerStorage.Tests.SettingsSystems.FpsCounter.spec` | 4184801298 | **3627897142** (+2 cases: the rule with and without the switch; the controller wiring, no polling, `InLobby` false in Edit mode) |

How it was pushed:
- After the LobbyHUD playtest lock was free, under the build's `.push_lock` (taken 03:21:05 UTC, released 03:21:42 UTC).
- Studio was in Edit mode. Old checksums were matched and every new source compiled before any write.
- Before copies: `before_fpslobby/`.

`Filter = "SettingsSystems"`: **52 passed, 0 failed**.

**Live checks owed:**
- Show FPS on: no pill in the lobby, including with the Settings, Inventory or other lobby menus open.
- Deploy into a round: the pill fades in.
- Show FPS off and on again mid-match: the pill follows.
- Back to the lobby (L / QUIT MATCH, or the round ends): the pill goes.

## Rollback

Every system is a no-op at its default, so resetting a player's settings to defaults is a full functional rollback. Code rollback:
1. Push the `live/` copies back (checksum the current source against the **after** column first).
2. Delete `Controllers.DisplaySettingsController` and `ServerStorage.Tests.SettingsSystems`.

Removing the fields from SettingsConfig is safe: DataService's reconcile drops unknown stored fields.
