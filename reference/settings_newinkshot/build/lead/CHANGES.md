# NewInkShot Settings (5 tabs): build + go-live (lead records, 2026-11-18 → 19)

The user, 2026-11-18 (after "Add the ★ picks"): **"Build it"**. Plan: `reference/settings_newinkshot/PLAN.md` (every ★ D1–D26).
Contract: `build/CONTRACT.md`. Helpers: binder (`build/binder/CHANGES.md`), systems (`build/systems/CHANGES.md`).

## What is live (WIP, not published)

`StarterGui.UI.SettingsScreen` is the NewInkShot design (`Design = "Tabs"`, `Backdrop = "Clear"`, `LiveSince = 2026-11-19`), bound
by `Menus.Screens.SettingsTabs` through the Settings facade. The FinalSettings template is parked as
`StarterGui.UI.Drafts.SettingsScreen_Final` (SettingsFinal untouched). **Rollback:** run `build/lead/rollback.lua` (template swap;
no code change).

## Lead pushes (bytes / checksum `h = (h*31 + byte) % 2^32`)

| When (EST) | Script | Before | After | What |
|---|---|---|---|---|
| 11-18 23:41 | `Menus.Model.SettingsTabsMotion` (new) | — | 12224 / 674280800 | PLAN §5 as data (`lead/SettingsTabsMotion.lua`) |
| 11-19 07:17 | `Menus.Screens.Settings` (the facade) | 7349 / 826277414 | 8670 / 1822365741 | `Design == "Tabs"` → SettingsTabs; `HandleBack` forwarded to the Tabs design only; `Kind` "Tabs" |
| 11-19 07:17 | `UIController.Menus` | 78402 / 1164436075 | 78974 / 2705469388 | `settingsBackdrop()`: the Settings template's `Backdrop = "Clear"` → the backdrop's Clear mode (else "Pause" as before) |
| 11-19 07:17 | `Menus.Overlays.Backdrop` | 4097 / 707862241 | 4408 / 4183125659 | mode "Clear": the pause layer stays up (takes the clicks) at transparency 1, no blur of its own (the screen blurs, D18) |
| 11-19 07:17 | `Menus.Screens.SettingsTabs` | 31780 / 3747607595 | 33238 / 2987641938 | `_lobbyHud`: the lobby HUD (LobbyScreen) hides while the screen is up, comes back on close if still in the lobby and nobody re-showed it (E2 / D18) |
| 11-19 07:23 | `Tests.Audit.Hud["Teardown.spec"]` | 14408 / 3511224610 | 14914 / 4098821124 | the SettingsFinal case binds the parked `Drafts.SettingsScreen_Final` once the live template is Tabs |
| 11-19 07:24 | `Tests.Menus["SettingsLobby.spec"]` | 36100 / 577115752 | 36466 / 2441624875 | the FinalSettings LOBBY cases use the parked template before the code-built stand-in |

Local copies: `lead/before/`, `lead/after/`; the exact edit strings: `lead/edits.py` / `edits.json`, `lead/edits_r2.py`.

## Template

- Figma import: `reference/settings_tabs_figma_export/README.md` (TEMP kit 2427:3 → `Drafts.SettingsScreen_TabsImport`, 31 uploads).
- Runtime template: `lead/template_tabs.lua` → `Drafts.SettingsScreen_Tabs` (now live); tree in `lead/TEMPLATE_READY`.
- Swap: `lead/swap.lua` (1976 / 3423494013), run 2026-11-19 07:22 EST (12:22 UTC), the TASKS build OK'd it during its lock.
  Rollback: `lead/rollback.lua` (1340 / 3635429721).

## Specs (Edit, filtered)

- Before the swap (binder, 11-19 00:23–00:26): Menus/TabsLayout 9 / 0, Menus/SettingsTabs 12 / 0, Menus 328 / 0 / 2.
- After the swap (11-19 07:22 EST): Menus/TabsLayout 9 / 0; Audit/Hud/Teardown 9 / 0; Audit/Hud/DeviceSettle 3 / 0;
  Audit/Hud/PhoneLayout 6 / 0; Menus/Settings 154 / 3 → the two SettingsLobby LOBBY cases (they fell back to the code-built stand-in:
  retargeted, see above) and SettingsTabs "does not step while idle" (the DevBridge clock: Freeze 1000 then unfreeze onto a freshly
  restarted Studio's os.clock() < 1000 → the open looked unstarted; fixed in round 2 below).

## Round 2 (pushed 2026-11-19 07:32 EST, after the TASKS build's playtest)

`lead/edits_r2.py`: `SettingsTabs._now` + `_clockShift`; the bridge's `Freeze false` continues from the frozen moment and `Freeze` /
`Step` read the shifted clock. After: `Menus.Screens.SettingsTabs` 33397 / 4273461944, `…SettingsTabs.Bridge` 8098 / 1913662404 (both
read back equal, compile). Local: `lead/after/SettingsTabs_r2.lua`, `lead/after/SettingsTabs.Bridge.lua` (copied to `binder/src/`).

Specs after round 2 (Edit, 12:32–12:33 UTC): **Menus 328 / 0 / 2 · UIKit 145 / 0 / 1 · SettingsSystems 75 / 0 · SettingsTabs 35 / 0**.

## Full suite (Edit, 2026-11-19 12:34:44 → 12:39:13 UTC, screen locked)

**TESTS FAILED: 9445 passed, 6 failed, 104 skipped (268 s).** The 6 are the draw-dependent tween specs (Studio drew 0 frames on the
locked screen): Lobby/LobbyDrips (1), Lobby/LobbySpawnShine (2), UIKit/UiFx (2), UIKit/UiFxOoze (1). The TASKS build saw them pass with
the display on (12:31: UIKit 145/0, LobbyDrips 2/0, LobbySpawnShine 4/0), and UIKit passed 145/0 in this build's own run at 12:33.
Nothing in Menus / Settings / SettingsSystems / Hud / Input failed. The same run served the TASKS build (its areas: no failures).
Studio memory: 5.7 GB fresh → 6.3 GB mid-run. `.playtest_lock` released 12:39 UTC.

## Playtest 1 (2026-11-19 12:33 UTC): not possible — the Mac's screen was locked

The client drew 0 frames, the loading screen never ended and the lobby took no input. Stopped after 1 min; nothing spent.

## Playtest 2 — on screen (2026-11-19 12:50–13:02 UTC, the user: "Run the playtest"; Studio in front, `.playtest_lock` held)

Lobby (PC, Studio test profile LiamBorn):
- Lobby gear (LobbyController Press `Screen.TopBar.SettingsBtn`) → SPAWN wipe → open in 1.37 s; `Design = Tabs`, DisplayOrder 57; lobby HUD
  hidden; backdrop Clear (PauseDim transparency 1, InkMenuBlur 0); Lighting `SettingsTabsBlur` 12. Capture `captures/live_01`.
- GENERAL at the live values (82 / 1.00 / 0.11, toggles, kept rows); RESET TAB shown because the profile's CAMERA VIEW is 3RD PERSON
  (`MatchView` Third) — correct (hide-until-usable). Real mouse hover = the white outline + the info swap (JUMP, `live_04`).
- VISUALS: DAMAGE MARKER TYPE dropdown (STACKED / STATIC / OFF, arrow turned, `live_02`) → OFF → `DamageMarkerType = "Off"`; SHOW DEATH
  EFFECTS off → `ShowDeathEffects = false`; RESET TAB appears (`live_03`).
- KEYBINDS: listen on RELOAD + a REAL F key → RELOAD F, MELEE "—" (the D8 clash rule); trash on SLIDE → "—" (both keys, D24); RESET TAB
  → SURE? in pink (`live_05`) → second press within 3 s → R / F / C + LCTRL back, RESET TAB hides. (A second press after > 3 s only
  re-arms: the disarm works; mind MCP latency when testing.)
- CROSSHAIR: palette of 8 (`live_06`) → green → `CrosshairR/G/B = 73, 243, 101`; RESET TAB → 255, 255, 255. The live crosshair draws in
  the preview box; the preview module adds four small corner marks just outside the box (not in the Figma board).
- AUDIO: 80 / 60 / 85 / 100 / 100 / 85 %, fills with the light end at the value (`live_07`).
- Real click on the X → closed in 0.30 s; lobby HUD back, blur and backdrop gone.

Bot duel (`MatchmakingController` Join "Duels1v1" + server Skip 12 s; Starter1v1):
- Real K → open in 1.16 s with LOBBY at the foot (leavable match). **Found:** the match HUD (GameplayHUDScreen DO 8, CombatTextScreen
  DO 9) showed through the see-through panels and around the window (two status lines, the medal behind the tabs; `live_08`).
  **Fixed (round 3 below)** and rechecked in a second duel: HUD frames hidden while open (`live_09`), back on Backspace.
- LOBBY first press → LEAVE? in pink (`live_10`); not confirmed (it would leave the duel).
- SHOW DEATH EFFECTS off: a scripted splat of the bot (temp server Script, DamageService 999) → FXController trace `DeathBurstOff`, the
  coins still drop (`CoinBurst`, `CoinDrop`, `CoinSplat`). DAMAGE MARKER TYPE off: CombatTextScreen `MarkerType = Off`.
- Both settings set back to their defaults afterwards; RELOAD / MELEE / SLIDE and the crosshair colour were already reset.
- Console (Client + Server): no errors from Menus / SettingsTabs / the readers (only the known asset-id warnings).
- Note: after typing in the admin bar, its TextBox kept the keyboard focus and swallowed K (release the focus first).

## Round 3 (pushed 2026-11-19 ~13:00 UTC, between the two duels)

`lead/edits_r3.py`: `SettingsTabs._lobbyHud` hides each HUD screen's top-level frames (LobbyScreen.Screen in the lobby;
GameplayHUDScreen.Screen / .Overlays + CombatTextScreen.Screen in a match) and always shows them again on close; ScreenGui.Enabled stays
with its owners (UiScreens / the lobby flow / MatchHud). Switch `SettingsTabsMotion.HideMatchHud = false` leaves the match HUD.
After: `Menus.Screens.SettingsTabs` 33793 / 2927394092 (read back equal, compiles). Specs: Menus/Settings 157 / 0.

## Round 4 — the crosshair preview fits its box (2026-11-19 13:26–13:30 UTC, the user: "Fix the crosshair preview corner marks")

**What the marks were:** the CROSSHAIR info box draws the real match crosshair (`MatchHud.Screens.CrosshairPreview` → CrosshairRig →
NewCrossHair: a ring, a dot and four spread lines at (±177, ±56) of the rig's 200-px box, `CrosshairConfig.New.Spread`). SettingsTabs drew
it at match size (`DesignHeight` = the box's height), so the four lines (the ones LINE LENGTH / the colour change) reached ~±189 design px
around a 322 × 167 box (±161): they stood past its left and right sides (`captures/live_06`). They stay; the whole crosshair draws smaller.

**Fix (SettingsTabs only; CrosshairPreview / CrosshairRig / CrosshairConfig, shared with the match HUD, untouched):**
- `SettingsTabs.PreviewScale = 0.68` (CrosshairPreview's own `Scale` option): every line picture fits even at the longest LINE LENGTH
  (30 = ×3.75): (177 + 15.5 × 3.75) × 0.68 = 159.9 ≤ 161; at the default (8) the lines end ~30 design px inside the box's sides.
- The crosshair draws in its own clipping frame `CrosshairClip` (the box's full size, ClipsDescendants, runtime-marked), so nothing can
  stand outside the box (e.g. the rig's land, lines ×1.6 for a moment) while the box's own stroke and corners stay as they are.
- Round 4b: in Edit there is no LocalPlayer, so the screen never found the module (it looks in PlayerScripts) and Edit specs / previews drew
  no crosshair. The screen now takes it from `App.CrosshairPreview` when given (specs, Edit previews); the game still finds it in
  PlayerScripts.
- Spec `SettingsTabs.spec` "fits the crosshair preview inside its box at every LINE LENGTH, and clips it" (`build(nil, nil, true)` hands
  over the real module): the clip, the preview's frame and scale, and the fit at the longest LINE LENGTH from the live config numbers.

Pushed with one checksum-guarded execute_luau per round (every before checked, both scripts compile, nothing changes unless all match;
`lead/edits_r4.py` / `edits_r4.json`, `lead/edits_r4b.py` / `edits_r4b.json`):

| Script | Before | After r4 | After r4b |
|---|---|---|---|
| `Menus.Screens.SettingsTabs` | 33793 / 2927394092 | 34824 / 3167046375 | **35004 / 3336825781** |
| `Tests.Menus["SettingsTabs.spec"]` | 14138 / 1887831917 | 15796 / 2951121089 | **16072 / 1253206516** |

Both befores matched after the user's Studio restart (the restart reloaded the round-3 code). Local copies: `lead/after/SettingsTabs_r4b.lua`,
`lead/after/SettingsTabs.spec_r4b.lua` (= `binder/src/`).

**Checked (Edit preview at 1249 × 640, the real module handed over):** the box is ±95.4 × ±49.5 px; the crosshair's parts span x ±77.6,
y −40.3..28.9 at the default and x ±94.8, y ±46.0 at LINE LENGTH 30 — inside both times, holder in `CrosshairClip`. Captures
`captures/edit_04` (default white: faint on the white box, as on your board), `edit_05` (green), `edit_06` (green, LINE LENGTH 30),
`crosshair_fit_before_after.jpg` (before → after → longest).

**Specs:** Menus/Settings **158 / 0** (157 + the new case), Menus/TabsLayout 9 / 0, Menus/SettingsTabs 13 / 0. A first Menus/Settings run had
one failure in the parked FinalSettings design (`SettingsFinal: RESET asks SURE? first …`, a real-clock case that waits 0.6 s while Studio
was short of memory); it passed on the rerun (Menus/SettingsFinal 31 / 0) and in the full run above. Not live-playtested (Edit only).

Studio: its MCP transport hung at 13:09 UTC (found by the TASKS session); the user restarted Studio (new id 63973b75-…). `.playtest_lock`
held 13:25:45–13:30:40 UTC; the Edit preview closed (no `SettingsTabsPreview`, no `SettingsTabsBlur`, `_G.TabsPreview` cleared).

## Round 5 — OVERRIDE SPECIAL only swaps the special crosshairs (2026-11-19 13:38–13:40 UTC, the user: "Fix the OVERRIDE SPECIAL default crosshair issue")

**The issue:** OVERRIDE SPECIAL ("When enabled, the special crosshairs will be overridden with the default one") was built to give
EVERY gun the default class (Rifle) while on (systems record, PLAN §4a). Since 10-28 every gun draws the same NewCrossHair; only two
classes draw something of their own: the sniper (kind Brackets: its lines close with the charge and ticks fill the ring) and the
rocket (kind Blast: its ring at 45 % until loaded, then re-arming ticks and a pop). The pistol, SMG and shotgun draw the default
crosshair at their own rest spread and bloom (×0.85 / ×1.1 / ×1.3 and per-class PerDeg / Kick: how accurate the gun is), so the
override also shrank e.g. the shotgun's crosshair to a rifle's, showing it as more accurate than it is.

**Fix (CrosshairRig only; OVERRIDE SPECIAL off = unchanged):** `Sim.step` swaps a gun's class for `CrosshairConfig.Default` only when
that class is special: new `isSpecial(style)` (its `Kind` is Brackets or Blast; `CrosshairRig.isSpecial` exported for specs). A forced
class (the Settings preview) still wins; `styleFor` is unchanged. With it on: InkSniper and InkRPG draw the plain default crosshair (no
charge ticks / closing lines, no 45 % ring or re-arming ticks); InkShotgun, InkPistol, the SMGs and the rifles keep their own.

| Script | Before | After |
|---|---|---|
| `…MatchHud.Screens.CrosshairRig` | 114914 / 3763275019 | **116200 / 3980800162** |
| `Tests.SettingsSystems["SettingsTabsReaders.spec"]` | 20773 / 4140817144 | **21419 / 2419244787** |

Pushed with one checksum-guarded execute_luau (befores checked, both compile; `lead/edits_r5.py` / `edits_r5.json`; local copies
`lead/before/*_r5.lua`, `lead/after/CrosshairRig_r5.lua`, `lead/after/SettingsTabsReaders.spec_r5.lua`). The spec's OVERRIDE SPECIAL case 1
now checks the sniper and the rocket take the default while the shotgun and the pistol keep theirs, and `isSpecial` for all six classes.

**Specs (Edit, from the Studio log):** SettingsSystems **75 / 0**, Hud/Crosshair 76 / 0, Hud/FinalV5Crosshair 21 / 0,
CrossPlatform/TouchLayout 25 / 0, Menus/SettingsTabs 13 / 0. Checked by specs only: not on screen, not in a live match (the
visible difference is in a match: the shotgun / pistol keep their spread with the setting on; the sniper's charge ticks and the
RPG's re-arm ring go). `.playtest_lock` held 13:38:13–13:40 UTC.
