# Admin dashboard live checks: rules for the parallel sessions (2026-10-14)

Several Claude sessions share ONE Roblox Studio (WIP place, `studio_id = 83455a0d-3272-4550-a3b7-b347f563ba7d`).
Only one playtest can run at a time, and while it runs nobody can edit scripts (the Edit datamodel is gone).

## The playtest lock

```bash
LOCK="/Users/liamsantos/Roblox Splatoon/reference/admin_dashboard/build/.playtest_lock"
# take it (run this wait in the background, run_in_background: true; you're told when it exits)
until mkdir "$LOCK" 2>/dev/null; do sleep 10; done; echo "<your session name> $(date)" > "$LOCK/owner"
# ... get_studio_state must say Edit, then start_stop_play(true) ... checks ... start_stop_play(false) ...
# give it back right after the stop
rm -rf "$LOCK"
```

- Keep each playtest under ~10 minutes. Prepare every check script in Edit mode before taking the lock.
- **Never stop a playtest you didn't start.** Another Claude session, "Guns & Ability equipping frame", doesn't use the
  lock. If `get_studio_state` shows Play and the lock isn't yours, wait.
- **A stale lock** (its `owner` file is older than 20 minutes and Studio is in Edit) may be removed.
- Script edits (Edit mode only) are `multi_edit` exact-string hunks.
  - Check the script's checksum `(h*31+byte) mod 2^32` before and after each edit.
  - Keep before / after copies in your own `live/<area>/` folder.
  - Edit only your area's files; for anything else, write the hunk in your RESULTS.md for the coordinator.
- **Studio drawing:** when `workspace.CurrentCamera.ViewportSize` is 1×1, or a 0.05 s tween on a NumberValue doesn't
  move, the window isn't drawing.
  - Client code driven by RenderStepped (movement, the match HUD, the camera) doesn't run then. Server-side checks
    still work.
  - Never report a client check as passed without it actually running.
- Read `/Users/liamsantos/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first: the
  playtest recipes, temporary server Scripts to reach live modules, DevBridges and input timing.

## Useful handles

- **Dashboard, client datamodel:**
  - Path: `Players.LocalPlayer.PlayerScripts:FindFirstChild("AdminDashboardController", true).DevBridge`.
  - `Invoke("Open" | "Close" | "Page", id)`, `Invoke("Press", { Page, Title, What = "On"|"Off"|"Button"|"Confirm"|"Open", Index })`,
    `Invoke("Pick", { Page, Title, Label })`, `Invoke("Value", { Page, Title, Value })`, `Invoke("State")`.
  - Client `loadstring` is blocked in play: inline the code in each `execute_luau`.
- **Server:** a temporary non-Archivable `Script` in ServerScriptService. `require` there returns the LIVE modules, for
  example `AdminService:Dispatch(player, "speed", { "me", 2 })`.
  - Put the result on the script as an attribute; read it, then destroy the script.
- **Bases have forcefields** that block damage at a spawn. Test hits outside a base.
- **Deploying from the lobby:** the dashboard's Quick Actions › Deploy (`respawn me`), or the RotationService DevBridge
  "Deploy".
- **Results:** `live/<area>/RESULTS.md`, one line per check with pass / fail and the evidence (numbers, log lines).
