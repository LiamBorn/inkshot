# Death screen missing after a slow client boot (2026-10-08)

## The bug
In one playtest on 2026-10-08 (CaptureTheFlag on TestArena, `[Loader:Client] booted 20 unit(s) in 1242.6 ms`), a splat
never showed the death screen. `PlayerGui.SplattedScreen` stayed disabled for the whole session. The client logged
`[MatchHud] SplattedScreen is not available; that part of the HUD is off` before `[UiScreens] bound 14 ...`.

## Root cause
`UiScreens:WaitFor` returned nil because **its 40 s deadline ran out**. The entries were never reset and no error was
swallowed.

- Studio log (`~/Library/Logs/Roblox/0.742.0.7421053_20261008T200501Z_Studio_75d69_last.log`):
  - client booted at 02:36:07.3Z
  - the MatchHud warning came at 02:36:56.8Z (+49.5 s)
  - `bound 14` came at 02:37:02.0Z (+54.8 s)
  - That client was starved: the log shows Studio rearranging plugin dock widgets and memory at ~3.7 GB. Binding the 14
    screens one per frame took ~55 s. A normal boot takes 5–11 s.
- `MatchHud._bindScreens` waits for each screen in turn, each with its own 40 s timeout (GameplayHUD → CombatText →
  SplattedScreen → …). SplattedScreen's wait started once GameplayHUD/CombatText were bound (~+9.5 s) and ran out at
  ~+49.5 s, just before UiScreens reached SplattedScreen (12th alphabetically). `try` then switched that part off for good.
- Playtest A instrumented the original code and held SplattedScreen's bind until released. The log on
  LocalPlayer.DbgUiLog / DbgHudLog showed:
  - one `build` only, `ready` set once, entries only ever added
  - `WaitFor(SplattedScreen) out: ready=false entry=false deadlinePassed=true`
  - `wait(SplattedScreen) after 40.02 s: pcall ok=true, result=nil`
  - then a forced splat: HUD hidden and the respawn flow ran (dead, cover, swap), but the death screen never showed and
    `Inspect().Splatted = nil`. Same console order as the incident.

## The fix
**MatchHud** (StarterPlayerScripts.Client.Controllers.UIController.MatchHud):
- `_bindScreens.try`: a screen that is not bound when its wait runs out goes on `_lateScreens` (history `late:<name>`)
  instead of being switched off. The screens after it bind in the same order as before. Each bound screen logs
  `bind:<name>` in History.
- `_watchLate` / `_bindLate`: after the first pass, and on `UiScreens.Bound` (a screen was bound) and `UiScreens.Ready`,
  each late screen binds once UiScreens has it.
  - A UiScreens that is ready without the screen still prints the old warning ("not available; that part of the HUD is
    off").
  - Still-late screens warn "is not bound yet (UiScreens is still binding); it binds when it appears".
  - Connections are dropped when nothing is late, and in Destroy.
- `catchUpDeath`: a death screen bound while the viewer is splatted (RespawnFlow phase Dead) shows that death at once.
  It uses `_deathEvent`, the elimination of the current death, which `showDeath` now remembers, so the killer's name
  and headshot are kept. History records `death:late:<killer>`.
- `Inspect().LateScreens` lists the screens still waiting.

**UiScreens** (StarterPlayerScripts.Client.Controllers.UiScreens):
- New `UiScreens.Bound: Signal<(name)>` fires as each screen is bound, before Ready.
- The log line now gives the bind time: `bound 14 designer screen(s) from UITemplates in 10.8 s`.

**Spec**: `ServerStorage.Tests.Hud.DeathFlow.spec` has a new describe, "(2026-10-08) screens bound after their wait ran
out (slow boot)". It uses a fake UiScreens over detached copies of the authored screens:
- the late bind (wait order and bind order checked)
- the catch-up of a death in progress
- the Ready path without Bound
- a ready UiScreens without the screen, and Destroy while a screen is late

## Checksums ((h*31+byte) mod 2^32)
| script | before | after |
|---|---|---|
| UIController.MatchHud | 2634153568 | 3539869488 |
| UiScreens | 4070375709 | 1992219810 |
| Tests.Hud.DeathFlow.spec | 2586622326 | 3210106968 |

Local copies: `orig/` (before), `fix/` (live now). `make.py` / `make_spec.py` rebuild `fix/` and `instr/` from `orig/`;
every anchor must match once. `instr/` holds the temporary instrumented builds used in playtests A/B. They are NOT in
the place any more: the live sources were checked free of `DbgUiLog`.

## Tests (Edit mode, after the push)
- DeathFlow: 25 passed, 0 failed, 0 skipped (4 new)
- Hud: 197 passed, 0 failed, 3 skipped
- UiScreens: 17 / 0 / 0
- Contracts: 19 / 0 / 0

## Playtests
- **A** (original code + instrumentation, SplattedScreen held): reproduced the bug as above.
- **B** (fix + instrumentation, held):
  - `late:SplattedScreen`; the other screens bound in order (StageMap, Results, Judging, MapVoting).
  - After the release, `bind:SplattedScreen`. A later forced splat showed the screen 0.04 s after the death: SplatCard
    visible, headline = killer.
  - B2: splatted **while** the screen was held (Respawn Dead, no screen in PlayerGui), then released. The screen bound
    and was Enabled 0.18 s later; history `death:late:Asher756`; SplatCard visible (15 visible parts at 621,643 /
    835×273).
- **C** (clean fix, normal boot):
  - All 7 screens bound in order, none late; no MatchHud warnings; `bound 14 ... in 10.8 s`.
  - A forced splat (temporary server Script, `DamageService:ApplyDamage` 999 from an enemy bot) showed
    `PlayerGui.SplattedScreen` Enabled 0.04 s after the splat and `Screen.SplatCard` visible, headline = killer.
- The playtests wrote to the Studio test profile (`InkwaveProfiles_Studio`) only.

## Not changed (same latent pattern)
`LobbyController.bindScreens` / `bindShowroomScreens` call `UiScreens:WaitFor(name)` with the default 30 s timeout and
skip that screen for good when it returns nil. A boot slow enough could leave the lobby / shop / loadout / showroom
screens unbound in the same way. Suggested as a separate task.

Done the same day for LobbyController: see reference/lobby_bootrace/CHANGES.md (LateScreens).
