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

## Playtest (2026-11-19 12:33 UTC): NOT DONE — the Mac's screen was locked

Play started from Edit (lock `admin_dashboard/build/.playtest_lock` taken after the TASKS build released it). The client drew 0
frames (screen locked, `loginwindow` in front): the loading screen never ends, so the lobby took no input (the gear's DevBridge
Press returned true, nothing opened). Stopped after 1 min; nothing spent. The on-screen pass is owed (list below).

Owed on screen (PC, then pad / touch through `TabsBridge` Device + Viewport): open from the lobby gear and K (the wipe, M1),
tabs (M2), hover outline, wheel scroll, every control, the dropdown upward near the bottom, the palette + the live crosshair
preview, key capture + the D8 clash + trash, RESET TAB SURE?, LOBBY in a bot duel (LEAVE?), the X / K / Backspace close, the
lobby HUD back + the blur lifted; the systems' live checks (`build/systems/CHANGES.md` "Live checks owed").
