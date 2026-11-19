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
