# NewInkShot Settings (5 tabs) build: systems helper

2026-11-18 23:15 → 11-19, the **systems** helper of the NewInkShot Settings build (the user: "Build it" for
`reference/settings_newinkshot/PLAN.md`). Contract: `../CONTRACT.md` §6 (the 8 🆕 fields + D24). Studio WIP
(placeId 116196356143708, studio id `48705b83-…`), Edit mode only, no playtests, filtered specs only.

## What it does

Eight new `SettingsConfig` fields and the systems that read them, plus the D24 trash rule. **Every default is today's
game**: a player who never touches these rows plays exactly as before. Every reader follows a change live.

| Field | Type · range · default | Reader | Behaviour when changed |
|---|---|---|---|
| `ControllerDeadzone` | number 0–0.5 (rows step 0.01) · **0.11** (= InputConfig `Gamepad.LookDeadZone`) | `InputProcessor.Update` via `Processor.lookDeadZone(settings)` (InputController passes it) | the right (look) stick's inner dead zone; clamped to `LookOuterDeadZone − 0.05`; nil / NaN = 0.11. Move stick, lobby, showroom and menu sticks keep their own. |
| `ScrollWheelEquip` | boolean · **true** | `InputProcessor.HandleWheel` (InputController passes it) | false: the wheel no longer presses SlotNext / SlotPrevious (InputConfig `WheelCyclesSlots` still gates first). |
| `ToggleMatchInfo` | boolean · **false** | `MatchHud.boardHeld` + pure `MatchHud.boardKeyStep` | true: each press of the Match Info key ("Leaderboard", Tab unless rebound) flips a latch: the board opens / closes. The latch is the key's own (a splat, which clears the click / touch BOARD toggle, doesn't clear it); it clears while the round HUD may not show (`_hudAllowed` false: results, vote, lobby, a menu) and whenever the setting is off. Off = hold-to-show exactly as before. `Inspect().BoardKeyLatch`. Pads have no Match Info key (unchanged). |
| `ReducedVignettes` | boolean · **false** | `SettingsController.Readers.vignetteScale()` in InspectVignette, GameplayScreen, ScreenFx | true: every screen-edge vignette's opacity × **`Readers.REDUCED_VIGNETTE_SCALE = 0.4`**: the inspect's edge darkening (`InspectVignette.amountFor`), the low-health red edges (GameplayScreen `stepAimHealth`), the enemy-ink border's images (both border paths; visibility and squeeze unchanged), ScreenFx's kill-confirm edge flash. Not touched: ScreenFx's hurt contrast / GO / respawn grades, the swim tint, blur (not vignettes); the crate overlay, the showroom scope and the loading screen tint (not gameplay vignettes; say if wanted). |
| `ShowDeathEffects` | boolean · **true** | `FXController.playDeathBurst` (reads SettingsController directly: FXController is at the 200-local limit) | false: no goo burst (burst part, goo strings, ripple, mist) for anyone's splat, own included; the coins still drop; the trace logs `DeathBurstOff`. The death screen's own UI goo is untouched. |
| `ShowNametags` | boolean · **true** | EnemyBars (`stepBars`), OverheadTitles + LobbyTitle (option `Unnamed`, wired by TitleController), LobbyWalk (`LobbyWalk.tagShown` + a Changed hook) | false: no name above any health bar (enemies' and teammates'; the bars stay), no cosmetic title over anyone's head in a match (OverheadTitles reason `"Nametags"`), no title over other walkers in the lobby (yours stays), no lobby name tags. Within one frame (bars), 0.1 s (match titles), 0.25 s (lobby titles), at once (lobby tags). |
| `DamageMarkerType` | enum `"Stacked"` / `"Static"` / `"Off"` · **"Stacked"** | CombatTextScreen `markerType()` → `stackedOf` and `OnHit` | Stacked = the numbers exactly as the template's `Look` / `Stack` / `AutoVideo` give them today; Static = `stackedOf` false: one running total per enemy updated in place, whatever `Stack` says; Off = `OnHit` draws nothing (no damage numbers; the "+5p" points feed is not a damage number and stays). `Inspect().MarkerType`. **See the note below about FinalV5.** |
| `OverrideSpecial` | boolean · **false** | CrosshairRig: `SimState.OverrideSpecial` (ApplySettings from the rig's settings source; `Sim.step` picks `CrosshairConfig.Default`) | true: every gun draws the default class ("Rifle") instead of its special one (the sniper's brackets + charge ticks, the rocket's re-arming ring, the shotgun's ring). The Settings preview's forced class still wins; the exported pure `CrosshairRig.styleFor` is unchanged; kept through `Rig:Reset()` (a new round); off with the crosshair's `UseSettings = false` switch like the rest of the look. |

**D24, the trash:** `KeyBinds.Clear(overrides, id, 1)` now empties the whole row (`binds[id] = {}`, stored as `{}`); slot 2
(the default) still empties only the spare; any other slot is `"BadSlot"`; `"MainRequired"` is never produced. The
action then has no keyboard / mouse key: `InputOverrides` gives it empty Keys / MouseButtons, so `InputBindings.Rebuild`
binds no keyboard input (its fixed pad button stays) and InputController never fires it from a key; the Hud rows
(`IsHeld` / `Matches`) see no key. The freed keys stay free. Saving and loading already accepted an empty row (no
server change): `KeyBinds.validateBinds` allows 0 keys, `sanitize` keeps `{}`, DataService `onSaveKeyBinds` stores it,
ProfileSchema validates it with `validateBinds` (Data/KeyBindsStorage already round-trips `Lobby = {}`).
`KeyBinds.Reset(id)` / KeyBindsController `:Reset` give the defaults back. `KeyBindsController:Clear` passes slot 1
straight through (doc line updated); its DevBridge `"Clear" { Id, Slot = 1 }` works for live checks.

### Where the fields are validated (no server change, like HitSounds … MatchView)

- `ReplicatedStorage.Shared.Config.SettingsConfig.Fields`: the single source of kinds, ranges, defaults, values.
- Client: `SettingsController.SettingsSchema` (defaults, `sanitizeValue` clamps / refuses) derives from it.
- Server: `DataService.SettingsSchema` derives from it: the `RequestSaveSettings` Net validator (`validateRequest`:
  numbers finite, enums known, `maxLength 16`), `sanitize` (clamps), `reconcile` (an old profile gets the defaults, no
  repairs), `isValid` (profile validation). Checked by spec.
- `ReplicatedStorage.Shared.Types.Player.PlayerSettings` + `export type DamageMarkerType`.

### `SettingsController.Readers` (new, a private helper of SettingsController)

The readers ask here so that each one reads the player's real setting only in a running client, its SettingsConfig
default in Edit mode (specs, previews) or on the server, and the caller's fallback (today's game) if a field is ever
removed from SettingsConfig. Specs and previews pin values with `Readers.override(key, value)` /
`Readers.clearOverrides()`. API: `value(key, fallback)`, `flag(key, fallback)`, `changed(key, fn) -> {Disconnect}`,
`vignetteScale()`, `REDUCED_VIGNETTE_SCALE = 0.4`, `overrides()`. Each reader finds it through a 10-line nil-safe
lookup (`script:FindFirstAncestor("Controllers").SettingsController.Readers`), so a reader outside the client tree reads
today's game. The Loader boots only Controllers' direct children, so it is not a unit.

### SettingsLayout rows (for the binder's `TabsLayout`: ranges and steps come from here)

All `Optional = true` (listed once SettingsConfig has the field). The Controls / Camera / Audio groups are pinned by
Menus specs, so the rows sit on ACCESSIBILITY and GRAPHICS (only the rollback Classic / Designer screens list groups):
- ACCESSIBILITY: `ToggleMatchInfo` (Devices KeyboardMouse), `ScrollWheelEquip` (KeyboardMouse), `ControllerDeadzone`
  (Gamepad; **new Format `"Decimal"`: Step 0.01, `SettingsLayout.format` → "0.11"**), `ReducedVignettes`.
- GRAPHICS: `ShowDeathEffects`, `ShowNametags`, `DamageMarkerType` (Choice, ValueLabels STACKED / STATIC / OFF),
  `OverrideSpecial`.
- FinalLayout / InkShotLayout use explicit key lists, so the live FinalSettings and the InkShot rollback don't list them.

## Scripts (checksum = bytes / `(h*31+byte) mod 2^32`; every push verified in Studio after it, all compile)

Every existing script was edited with exact-string `multi_edit` after its live checksum matched the `before/` copy
(checked 23:3x EST; the exact strings guard drift; all re-verified at 00:01). Copies: `before/`, `after/`; the edit lists
`edits/<file>.json` (built by `tools/hunks.py`, `tools/spec_hunks.py`, each old string matching exactly once);
`rollback/<file>.json` = the reverse lists, proven to turn `after/` back into `before/`.

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.SettingsConfig` | 8062 / 3665448808 | **9959 / 1553603158** | + 8 fields, header note |
| `ReplicatedStorage.Shared.Types.Player` | 10676 / 3792432726 | **11797 / 1990227475** | `PlayerSettings` + 8, `export type DamageMarkerType` |
| `…UIController.Menus.Model.SettingsLayout` | 17977 / 834626416 | **20471 / 1270919025** | Format `"Decimal"` (Step 0.01, "0.11"), 8 Optional rows |
| `…Controllers.SettingsController.Readers` (new) | — | **5837 / 2837301671** | the nil-safe reader, `REDUCED_VIGNETTE_SCALE = 0.4` |
| `…Controllers.InputController.InputProcessor` | 42480 / 3962586540 | **44242 / 3101776637** | `ProcessorSettings.ControllerDeadzone? / ScrollWheelEquip?`, `Processor.lookDeadZone` (pure), Update + HandleWheel |
| `…Controllers.InputController` | 44619 / 3652072895 | **45229 / 684813815** | `INPUT_SETTING_KEYS` + 2, `applySettings` passes both |
| `ReplicatedStorage.Shared.Input.KeyBinds` | 30164 / 48962823 | **30707 / 1732532971** | `Clear(id, 1)` empties the row (D24), docs |
| `…Controllers.KeyBindsController` | 16633 / 426793604 | **16745 / 1923015365** | doc line only |
| `…UIController.MatchHud` | 166381 / 2728395085 | **168899 / 2505843188** | Readers lookup, `boardKeyDown`, `MatchHud.boardKeyStep`, `boardHeld` latch, `Inspect().BoardKeyLatch` |
| `…MatchHud.Screens.GameplayScreen` | 107953 / 2894237145 | **109320 / 1602269707** | Readers lookup + `vignetteScale()`; low-health edge alpha and both enemy-ink border paths × it |
| `…WeaponController.InspectVignette` | 3426 / 2096434553 | **4857 / 2419461612** | `InspectVignette.amountFor(value)` (× vignetteScale), `set` uses it |
| `…FXController.ScreenFx` | 8387 / 4002631345 | **9560 / 2910627567** | kill flash alpha × vignetteScale |
| `…Controllers.FXController` | 99782 / 3342032859 | **100288 / 3427743009** | `playDeathBurst` guard (no new top-level local) |
| `…MatchHud.Screens.EnemyBars` | 29694 / 3335408309 | **30906 / 1402807354** | `stepBars`: PlayerName Visible = ShowNametags |
| `…TitleController.OverheadTitles` | 16930 / 2761626106 | **17354 / 937729239** | option `Unnamed` → reason `"Nametags"` |
| `…TitleController.LobbyTitle` | 13022 / 3936659872 | **13421 / 3985765430** | option `Unnamed` → only the local walker's title |
| `…Controllers.TitleController` | 15810 / 3359938720 | **17056 / 2100909738** | Readers lookup, `unnamed()` passed to both |
| `…LobbyController.LobbyWalk` | 59289 / 2738556818 | **60965 / 2117152832** | `LobbyWalk.tagShown(userId)`, both tag writers use it, a `Readers.changed("ShowNametags")` hook in `plateConnections` |
| `…MatchHud.Screens.CombatTextScreen` | 119355 / 934681085 | **121229 / 4032857828** | `markerType()`; Static → `stackedOf` false; Off → `OnHit` returns; `Inspect().MarkerType` |
| `…MatchHud.Screens.CrosshairRig` | 113345 / 3168007903 | **114914 / 3763275019** | `SimState.OverrideSpecial`, `Sim.step`, `OVERRIDE_KEY` (+`IS_SETTING`, `readSettings`, `ApplySettings`), `Reset` keeps it |

The 11-13 audit dump was stale for the match HUD files (the 11-18 FinalV5 build changed them); the before copies of
MatchHud, CombatTextScreen, CrosshairRig come from `reference/gameplay_ui_build`, GameplayScreen was rebuilt from its
piece-E copy + the lead's C1 hunk (= 107953 / 2894237145, matched live).

### Specs

| Spec | Before | After | Change |
|---|---|---|---|
| `Tests.SettingsSystems.SettingsTabsSystems.spec` (new) | — | **16031 / 1573614243** | 12 cases: fields + both schemas, SettingsLayout rows, Readers, CONTROLLER DEADZONE / SCROLL WHEEL EQUIP, TOGGLE MATCH INFO, the trash |
| `Tests.SettingsSystems.SettingsTabsReaders.spec` (new) | — | **20773 / 4140817144** | 11 cases: REDUCED VIGNETTES (3), SHOW DEATH EFFECTS, SHOW NAMETAGS (4), DAMAGE MARKER TYPE, OVERRIDE SPECIAL (2) |
| `Tests.InputCamera.Settings.spec` | 9634 / 207318846 | **10166 / 4159151508** | `CONTRACT_KEYS` + the 8 keys (sorted) |
| `Tests.InputCamera.KeyBinds.spec` | 17129 / 5307237 | **17371 / 345349832** | "clears the spare only" → slot 1 empties the row (it pinned `"MainRequired"`) |

### Spec runs (2026-11-19 00:13–00:21 EST, Edit, one FreshRequire loader, `tools/run_specs.lua`; the Mac's screen was locked, so Studio drew 0 frames)

| Filter | Passed / failed / skipped |
|---|---|
| `SettingsSystems` (the 2 new specs = 23 cases + the 7 FinalSettings ones) | **75 / 0 / 0** |
| `InputCamera/` (Settings, KeyBinds, KeyBindsRuntime, InputProcessor, AimSettings, ZoomInput …) | **290 / 0 / 0** |
| `Menus/Settings` (Binding, Designer, Visibility, Final, InkShot, InMatch, Ink, Lobby) | **145 / 0 / 0** |
| `Menus/MenusSmoke` · `Menus/FinalRows` · `Menus/UiVolume` · `Menus/ColorblindInks` · `Menus/OnboardingFlag` | 13 / 0 · 41 / 0 · 3 / 0 · 6 / 0 · 4 / 0 |
| `Data/KeyBindsStorage` · `Data/Settings` · `Data/NetValidators` | 5 / 0 · 11 / 0 · 4 / 0 |
| `Titles/` · `AudioFX/` · `CrossPlatform/` | 92 / 0 / 0 · 198 / 0 / 1 · 92 / 0 / 1 |
| `Lobby/LobbyPlate` · `Lobby/LobbyCamera` · `Weapons/InspectGate` | 23 / 0 · 15 / 0 · 27 / 0 |
| `Audit/` | **598 / 0 / 1** |
| `Hud/` (also matches `Audit/Hud/`) | **806 / 1 / 3** |

The one `Hud/` failure is `Audit/Hud/LeaveTiming` ("LeaveQueue on … a press at +0.5 s queues", `expected: 1 to be 0`). It is
a real-time flake, not this build: the same spec passed 7 / 7 in the `Audit/` run three minutes earlier, and a re-run of
it alone failed a different case (6 / 1, "a server InCombat queues ONE retry"). It busy-waits on
`Workspace:GetServerTimeNow()` with `os.clock` guards while Studio was throttled (screen locked); it drives MatchHud on a
preview source, where `boardHeld` takes its unchanged preview branch, and builds only the death screen and an empty
EquipScreen (none of the other readers). It passed in tonight's earlier full suite. Worth one re-run with the screen
unlocked in the lead's full suite.

## Notes for the lead / binder

- **DAMAGE MARKER TYPE on FinalV5.** Since tonight's FinalV5 swap the live damage numbers are the "Video" look (one
  running total per enemy, a pop per hit), chosen by `lookOf` because the HUD beside it is FinalV5. That look is already
  one running total, so on the live HUD **STACKED and STATIC look the same**; they differ on the Pop look (FinalV4
  rollback, or `DamageNumbers.AutoVideo = false`), where STACKED stacks every hit. OFF works on every look. If the user
  wants STATIC to differ on FinalV5 (e.g. no per-hit pop, the number just changes in place), that is a small follow-up in
  the Video branch; not done (default must stay today's).
- **OVERRIDE SPECIAL** follows PLAN §4a / code_map ("`styleFor` returns the default class"): every gun's special crosshair
  → the default one. **(Changed 2026-11-19, lead round 5, the user: "Fix the OVERRIDE SPECIAL default crosshair issue": only the
  special classes — kind Brackets, the sniper; kind Blast, the rocket — take the default; the pistol, SMG and shotgun keep their
  own spread. `CrosshairRig` 116200 / 3980800162, `SettingsTabsReaders.spec` 21419 / 2419244787; see `../lead/CHANGES.md`.)** The contract's wording "while a special is out" has no separate meaning in this code (the specials
  have no crosshair class of their own; the InkRPG is a Utility with the "Explosive" class), so this covers them too.
- **SHOW NAMETAGS** also hides teammates' names on their bars and other walkers' lobby titles (titles replace name tags
  there); your own lobby title stays (OverheadTitles never shows your own).
- **TOGGLE MATCH INFO** reads the key by polling each frame like the hold did (a press shorter than one frame can be
  missed, as before).
- **Not covered (scope):** the weapon showroom's TEST range (`LobbyController.Showroom.Range.Input`) reads its own
  `pad.LookDeadZone` (0.11), so it does not follow CONTROLLER DEADZONE yet; a one-line follow-up if wanted.
- **Rows for the binder:** `SettingsLayout.findRow(key)` has a row for each field (Min / Max / Step / Default / Values /
  ValueLabels); `ControllerDeadzone` is Format `"Decimal"`, Step 0.01, `SettingsLayout.format(row, 0.11)` = "0.11".
  `KeyBindsController:Clear(id, 1)` is the trash; `:Reset(id)` restores.
- **Process:** (1) `multi_edit`'s `replace_all: true` silently did nothing (LobbyWalk: "5 edits applied", both
  occurrences still there; caught by the checksum): fixed with two exact single edits; use separate edits, never
  `replace_all`. (2) The TASKS build took `admin_dashboard/build/.playtest_lock` at 23:45:22 EST ("Edit-mode code push +
  smoke test"), 30 s after my pre-push check; my pushes (23:46–00:00) ran while it was held. None of my scripts are
  theirs, all compiled and matched; I waited for it to clear before the spec runs.

## Live checks owed (the lead's playtest)

Set settings live with `CameraController.DevBridge:Invoke("SettingsController", "Set", key, value)` (or the new screen),
read them with `"GetValue"`; put each back to its default after.

1. **Boot:** no Loader / require errors; `MatchHud` Inspect `BoardKeyLatch = false`; CombatTextScreen Inspect `MarkerType = "Stacked"`.
2. **CONTROLLER DEADZONE** (pad): 0.30 → a light right-stick push no longer turns the camera; 0.02 → it does; 0.11 = today.
3. **SCROLL WHEEL EQUIP** off → the wheel doesn't switch guns; 1 / 2 / 3 still do; on → the wheel cycles again.
4. **TOGGLE MATCH INFO** on → a Tab tap opens the board, the next closes it; open while splatted works; opening Settings or the
   round ending closes it; off → hold-to-show as before; the HUD's Score-Board click / touch BOARD unchanged.
5. **REDUCED VIGNETTES** on → the low-health red edges (≤ 30 % HP), the enemy-ink border, the kill-confirm edge flash and the
   V-inspect edge darkening are visibly weaker (40 %); off → today's.
6. **SHOW DEATH EFFECTS** off → splat a bot: no goo burst, coins still pop; `FXController.DevBridge` trace shows `DeathBurstOff`.
7. **SHOW NAMETAGS** off → no name above an aimed / hurt enemy's bar (bar stays), no titles over heads in a match; in the lobby
   no name tags and no titles over other walkers (yours stays); on → all back at once.
8. **DAMAGE MARKER TYPE** OFF → no damage numbers; STATIC / STACKED → numbers as today on FinalV5 (see the note); with
   `DamageNumbers.AutoVideo = false` (Pop) STACKED stacks, STATIC keeps one running total.
9. **OVERRIDE SPECIAL** on → the sniper / shotgun / RPG show the default crosshair (no sniper charge ticks); survives a new round; off → back.
10. **Trash:** `KeyBindsController.DevBridge:Invoke("Clear", { Id = "Reload", Slot = 1 })` → R does nothing, the pad's X still
    reloads; rejoin → still unbound (saved); `"Reset", "Reload"` → R again.
11. **Save / rejoin:** all 8 fields persist through a rejoin.

## Rollback

Every reader is a no-op at its default, so resetting a player's settings is a full functional rollback. Code rollback:
apply `rollback/<file>.json` with `multi_edit` (each live checksum must equal the After column first), delete
`SettingsController.Readers` and the two new specs. Removing the fields from SettingsConfig is safe: DataService's
reconcile drops unknown stored fields, and every reader falls back to today's game when a field is missing.
