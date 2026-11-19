# Reduce Motion ignored game-wide (2026-10-12, live fix)

User decision: "Reduce Motion: ignore it game-wide — every animation plays in full for everyone, like in Studio.
One switch; can be reverted."

Why: the user's Roblox Player has Reduce Motion ON (`GlobalBasicSettings_13.xml` ReducedMotion = true), Studio has
it off, so the published game ran every reduced-motion path (loading screen, HUD motion, call-outs, combat text,
lobby, results, transitions). Earlier today only the death screen and the respawn wipe got a per-template opt-out
(`FullMotion = true`, reference/live_bugs_2026-10-12/CHANGES.md); those attributes stay as they are (harmless).

## What changed (WIP place, Edit mode)

| Script | checksum before -> after | length |
|---|---|---|
| StarterPlayer.StarterPlayerScripts.Client.UI.UiFx | 4162576909 -> 3393644005 | 52245 -> 53686 |
| ReplicatedFirst.LoadingScreen | 2168065807 -> 4595204 | 56806 -> 58330 |
| ReplicatedFirst.LoadingScreen.V2 | 1353085820 -> 3123250078 | 48314 -> 48776 |
| ServerStorage.Tests.UIKit["UiFx.spec"] | 4294295685 -> 3405595101 | 21582 -> 23224 |
| ServerStorage.Tests.Loading["LoadingV2.spec"] | 2014560995 -> 4143005575 | 11792 -> 14208 |

Checksum = (h*31 + byte) mod 2^32 over the whole Source. Exact copies: `before/` and `after/`.

Attributes added (both explicitly `false`, so the switch is discoverable in the Properties panel):
- `StarterPlayer.StarterPlayerScripts.Client.UI.UiFx` : `HonorReducedMotion = false`
- `ReplicatedFirst.LoadingScreen` : `HonorReducedMotion = false`

### UiFx
- `UiFx.resolveReduced(override, honor, robloxValue)` (pure): a `Configure({ ReducedMotion })` override wins;
  otherwise Roblox's value counts only when `honor` is true.
- `UiFx.HonorsReducedMotion()` = the module's `HonorReducedMotion` attribute == true.
- `UiFx.IsReducedMotion()`: override first (unchanged, the specs depend on it); else reads
  `GuiService.ReducedMotionEnabled` ONLY while the switch is on; by default returns false. Every HUD / lobby /
  results / call-out / combat-text / InkSplatter path goes through this one function, so they all play in full now.
- Header doc updated.

### LoadingScreen (v1 core) and V2
- `LoadingScreen.resolveReduced(override, honor, robloxValue)` (pure, same rule) and
  `LoadingScreen.HonorsReducedMotion()` (the LoadingScreen module's attribute).
- The local `reducedMotion()` reads GuiService only while the switch is on; `o.Reduced` still wins
  (`if o.Reduced ~= nil then o.Reduced else reducedMotion()`, unchanged line).
- `CORE.ReducedMotion = reducedMotion`: V2 no longer reads GuiService itself; its `reducedMotion(core)` asks the
  core (a core without the function = full motion). V2's unused `local GuiService` was removed; its
  `if o.Reduced ~= nil then o.Reduced else reducedMotion(core)` keeps the explicit option.

### Specs
- UIKit/UiFx: new describe "the Reduce Motion switch": the pure rule (switch off + Roblox true = false, rollback,
  override wins) and the attribute (exists as a boolean, HonorsReducedMotion follows it, IsReducedMotion false
  with no override while it is off).
- Loading/LoadingV2: new describe "the core's Reduce Motion switch": the same pure table, the attribute, and a
  Manual V2 screen without a Reduced option reports `Reduced = false` with the real core and `true` with a core
  whose ReducedMotion says true (v2 follows the core).

## Results (filtered only, no full suite)
- UIKit/UiFx: 36 passed, 0 failed (first run under ~6 fps throttle: 2 timing failures in the "with motion" Button
  and UiFxOoze specs, which set the override themselves; passed on the re-run at ~39 fps).
- Loading/: 71 passed, 0 failed.
- Hud/HudCues: 18 passed, 0 failed.  Hud/CrosshairRig: 21 passed, 0 failed.

## Rollback (no code)
Set `HonorReducedMotion = true` on BOTH `StarterPlayer.StarterPlayerScripts.Client.UI.UiFx` and
`ReplicatedFirst.LoadingScreen`, then publish: Roblox's Reduce Motion is honoured again everywhere (the death
screen and respawn wipe still ignore it while their `FullMotion` attributes are true).
Full code rollback: push the `before/` copies (check the live checksum equals the `after/` one first).

## Other direct readers of GuiService.ReducedMotionEnabled
None left outside UiFx / LoadingScreen (script_grep of the whole place, Tests included). SplattedScreen only
mentions it in a comment (line ~75). Everything else uses `UiFx.IsReducedMotion()`.

## Notes
- Rojo / InkSync could overwrite these Studio edits or drop the attributes; re-apply from `after/` (absent
  attribute = false = full motion, so a dropped attribute keeps the new behaviour, and the specs flag it).
- Not yet seen live after publishing.
