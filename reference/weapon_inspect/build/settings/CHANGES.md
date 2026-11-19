# Settings LOBBY button (weapon inspect build, decision D2)

Helper "settings". Built 2026-11-10 evening (11-11, 01:40 to 02:16 UTC). Place WIP, not published. No playtest was
started or stopped by this helper; the lead runs the combined playtest.

## What it is

The match HUD's "L Lobby" pill made way for "V Inspect" and L no longer leaves a match while alive (the hud piece).
So the Settings screen (K / pad Start / the touch gear, in the lobby and in matches) has a **LOBBY** button that
leaves the match.

- **Where:** in the footer, left of RESET, one button and the footer's own 7.3 px gap away (x 1294.75 to 1471.75 of
  the 1920 board, y 845.9 to 901.6). RESET and SAVE do not move. It is the plan's place ("a LOBBY button in the
  Settings footer").
- **Look:** a copy of RESET: the same grey art (`rbxassetid://122113390874124`), the same red art
  (`rbxassetid://78669665099177`) and the same label style. No upload, no new art.
- **Shown only when leaving is possible**, never greyed out: a match id, a quittable phase (Loading / Intro / Playing
  / FinalPhase) and the player's `Deployed` attribute not false. In the lobby it is hidden and nothing else changes.
- **It asks first. This is the default, because the plan the user approved says so** (PLAN.md D2 and section 6:
  'a LOBBY button in the Settings footer: asks "Leave the match?", same 5 s combat lock'). The first press turns the
  button red and it reads **LEAVE?** for 3 s; a second press inside that time leaves; otherwise it falls back to
  LOBBY. RESET's SURE? and LEAVE? never ask at the same time (arming one lets the other go; a tab switch lets both
  go).
- While the request is out it reads LEAVING... and stays red. **A refusal** (the 5 s combat lock) **shakes the
  button, with no text** (the rows' deny shake: 0.3 s, 7 px, 3 swings; the facade plays the error sound, as the
  pill did), and the button works again at once. An accepted leave closes the Settings screen.
- **Devices:** mouse, touch, and gamepad (no face button is free, so it is reached with the D-pad: RESET left ->
  LOBBY, LOBBY left -> BACK, and back; A presses it, twice to leave; the screen's own focus ring sits on it).

## Switches (gui attributes on `StarterGui.UI.SettingsScreen`)

| Attribute | Default | Meaning |
|---|---|---|
| `LobbyButton` | true | false = the button is hidden everywhere (it follows the attribute live) |
| `LobbyConfirm` | **true** | false = one press leaves, with no question (as the HUD's Lobby pill did) |

Both defaults also hold when the attribute is missing (a template without them): the code reads `~= false`.

**History of `LobbyConfirm`, so nobody trips on it:** round 1 and 2 of this build shipped one press as the default,
on the lead's resume answer ("one press leaves, as the Lobby pill does today"). That answer was a mistake, corrected
by the lead the same evening: the approved plan asks first. Round 3 made asking the default in the template and in
the code. One press is kept behind `LobbyConfirm = false`.

## The leave path (no new remote)

`SettingsFinal._lobbyPress` (the second press) -> `App.QuitMatch(true)` (the facade's existing `quitMatch`, now
with `quiet`) -> `QuitModel.request(matchId, phase)` -> `Net.Fire("RequestLeaveMatch", { MatchId })` -> MatchService
`HandleLeaveRequest` -> `LeaveRules` -> `Notify { Kind = "LeftMatch", Data = { MatchId, Ok, Reason } }` ->
`Menus.onNotify` -> `App.QuitChanged` -> the button.

On Ok the server does the rest, as for the HUD's own leave: a lobby server sets `Deployed = false` and
LobbyController brings the lobby back; a match server's `MatchPlaceReceiver.HandleParticipantLeft` sends the player
back to a lobby (in Studio: the trip returns).

## What changed

### Scripts (edited with `multi_edit` exact strings; the JSON given to it is in `tools/`)

| Script | Before (bytes / sum) | After (bytes / sum) |
|---|---|---|
| `Menus.Model.QuitModel` | 2881 / 1960768730 | **9771 / 435344653** |
| `Menus.MenuTypes` | 4572 / 1182778033 | **5219 / 60815891** |
| `UIController.Menus` (the facade) | 71984 / 1688783434 | **77694 / 2582331186** |
| `Menus.Screens.SettingsFinal` | 111870 / 1016641697 | **127549 / 197109708** |
| `Tests.Menus.SettingsLobby.spec` (new) | none | **36100 / 577115752** |

SettingsFinal went through three rounds (125950 / 1174691640, then 127339 / 2700202798 with the touch re-flow, then
the asks-first default); the spec too (32265 / 812944433, 34576 / 2469021284). Only the last is in Studio.
Every push was checked right after it: checksum equal to the local `after/` file, `loadstring` compiles, a fresh
require works. `before/` and `after/` hold the exact copies. `tools/*_edits.json` are round 1, `*_edits2.json`
round 2, `*_edits3.json` round 3 (`python3 -I tools/apply_edits.py Name` then `--on-after Name:file` rebuilds
`after/` from `before/`).

- **`QuitModel`** (additive, pure): `canLeave(matchId, phase, deployed)`; the button's state (`newLeave`,
  `pressLeave(leave, now, confirm?)`, `replyLeave`, `refuseLeave`, `stepLeave`, `resetLeave`, `leaveLabel`); a copy of
  the server's rate budget for `RequestLeaveMatch` (2 requests, 0.2 / s, read from `Remotes`), so a press the server
  would drop unanswered is refused here instead (it shakes). It now requires `Shared.Networking.Remotes`.
  `pressLeave`'s `confirm` argument is what the screen passes (true unless `LobbyConfirm = false`).
- **`MenuTypes`**: `QuitMatch: (quiet: boolean?) -> (boolean, string?)`, optional `CanQuitMatch`, `QuitChanged`,
  `MatchChanged`.
- **`Menus`**:
  - `MenuSystem._matchFacts()`: the live MatchId / MatchPhase / Deployed (a field, so specs can stand in);
  - `quitMatch(self, quiet)`: judged by the LIVE phase in settings-only mode (it read `self._flow.Phase`, which
    settings-only never updates), `quiet` = no toasts, returns `(sent, reason)`;
  - `App.CanQuitMatch`, `App.QuitChanged`, `App.MatchChanged` (fired on MatchPhase, MatchId and Deployed changes);
  - **`onNotify`**: before, settings-only mode dropped every `LeftMatch`. Now it takes one only when it answers a
    request this facade sent (a request is out and the MatchId matches): Ok fires `QuitChanged("Left")` and closes
    the panel; a refusal fires `QuitChanged("Refused", reason)`. Any other `LeftMatch` is still left to the match
    HUD (its `LobbyLeave` row, the death screen's LOBBY), as before. The full menus (not settings-only) behave as
    before, plus the signal;
  - the 6 s timeout moved into `quitTimeout` (same behaviour; a quiet request tells the button instead of a toast);
  - `Inspect().CanQuitMatch`.
- **`SettingsFinal`**: binds `Footer.Lobby` (or makes a copy of RESET when a template has none), `_lobbyWanted` /
  `_syncLobby` / `_lobbyChanged` / `_lobbyPress` / `_lobbyDisarm` / `_toastBox`, the footer render (red while it
  asks or leaves, the shake on a refusal, a pop if it appears while the screen is up), hover, the pad's links, the
  SAVE toast's box, the touch re-flow (below), `Inspect().Lobby`, `FinalBridge` "Press" "Lobby" and a "Lobby" verb
  ("Force" true / false, "Refuse" reason, "Sync") for previews and playtests.

Nothing outside `UIController.Menus`, the SettingsScreen template and `Tests.Menus` was edited. No existing spec
was edited: none broke (the button is hidden wherever the app has no `CanQuitMatch`).

### Template `StarterGui.UI.SettingsScreen`

- `Screen.Board.Footer.Lobby` added: a copy of `Footer.Reset` (Art, SureArt, Label), Label "LOBBY", Position
  `{0.64469, 0}, {0.49910, 0}`, ZIndex 1 (under RESET, whose pad glyph sits on that corner), **`Visible = false`**
  (the binder shows it; with the old code it would simply stay hidden), a `Note` attribute.
- gui attributes `LobbyButton = true`, `LobbyConfirm = true`.
- 134 -> 138 descendants. Nothing existing was changed. (No undo step: `TryBeginRecording` returned nil.)
- **Parked:** `ServerStorage.WeaponInspect_Rollback_Settings` holds `Menus_before`, `MenuTypes_before`,
  `QuitModel_before`, `SettingsFinal_before` (ModuleScripts, children stripped, attributes `Path` / `Sum`) and
  `SettingsFooter_before` (the untouched Footer frame). The lead's `WeaponInspect_Rollback` was not touched.

### What the button makes room for (only while it shows)

- **The SAVE toast.** It sat at x 891 to 1361 of the board, over LOBBY's place. It now ends 14 px before LOBBY: it
  slides 81 px left on the board (x 810.75), narrows on a phone (330 -> 258 px at 844 x 390), and stays as designed
  where there is no room for three quarters of it (it then covers the button for its 1.6 s, as it already covers
  RESET on small phones). Approved by the lead.
- **A phone under ~635 pt wide** (iPhone SE 1st gen, 568 x 320) has no room for three footer buttons: the three
  share the panel's width evenly and SAVE keeps its right edge.
- **A 4:3 tablet (iPad):** LOBBY would sit on the version line's words, so the version line steps aside, as it
  always does on a phone. A wider tablet (1464 x 640) keeps it. Approved by the lead.

Without LOBBY (the lobby, or `LobbyButton = false`) every one of these is exactly as before.

## Specs (Edit mode, final code, under `.studio_lock`, results read from the Studio log)

| Filter | Passed | Failed | Skipped | When (UTC) |
|---|---|---|---|---|
| `Menus/SettingsLobby` (new) | 32 | 0 | 0 | 02:12 and again 02:15 |
| `Menus/SettingsFinal` | 31 | 0 | 0 | 02:12 and again 02:15 |
| `Menus/QuitMatch` | 11 | 0 | 0 | 02:12 |
| `Menus/SettingsInMatch` | 8 | 0 | 0 | 02:12 |
| `Menus` (the whole folder) | **305** | **0** | 2 | 02:15 |
| `Lobby/Matchmaking` (pins the facade's source) | 32 | 0 | 0 | 02:13 |
| `MatchEnd/MatchServerLobby` (pins the facade's source) | 16 | 0 | 0 | 02:13 |
| `Hud/LobbyLeave` (uses QuitModel) | 4 | 0 | 0 | 02:13 |
| `MatchEnd/MatchServerLobbyKey` (uses QuitModel) | 5 | 0 | 0 | 02:13 |

**One run to know about:** the first `Menus` folder run of round 3 (02:12:23 to 02:12:49) read 304 passed, 1 failed,
2 skipped. Someone's playtest started at 02:12:23, in the same second, and Studio spent the run booting it (26.7 s
instead of 9.6 s). The failure was `Menus/SettingsFinal > RESET asks SURE? first, then puts the page back to its
defaults`: a real-clock case (`task.wait(0.6)` for rows that reset 40 ms apart). The same case passed in its own
filter 15 s earlier and in the 02:15 re-run with no playtest starting (305 / 0 / 2). It is a timing flake under
that load, not a change in behaviour; I did not touch the spec.

`Menus/SettingsFinal.spec` is the camera-view session's current version; I did not edit it.

`Menus/SettingsLobby` covers: QuitModel (canLeave, one press and confirm, the answers, the rate budget); the facade
(CanQuitMatch on the live facts, one quiet RequestLeaveMatch, refusal, accepted leave closes the panel, a LeftMatch
it did not ask for is left alone, timeout, one sender only); the screen (hidden in the lobby; shown in a match
beside RESET with RESET's art; `LobbyButton = false` live; **asks first by default and with no attribute at all**:
LEAVE? lit red, the second press sends one quiet request, LEAVING...; LEAVE? runs out after 3 s; RESET's SURE? and
LEAVE? never together; `LobbyConfirm = false`: one press; a refusal shakes with no text and the button works again;
a request that could not go; no answer; following the match with a pop; a request on its way keeps it up; the
toast on board / phone / tablet; a very narrow phone; a 4:3 tablet; the pad's links, ring and A twice; a template
without the part; idle and no dead buttons); and the screen on the real facade end to end (LEAVE? -> press again ->
RequestLeaveMatch, refusal, accepted leave).

## Rollback

`rollback.lua` (paste into execute_luau, Edit mode, no playtest). It restores the four scripts from the parked
copies, removes `Footer.Lobby`, clears the two attributes and removes the spec. A script is restored only when its
live checksum still equals the "after" value recorded in the file (the final values above); if any of the four was
edited since, **nothing is changed** and the report says which (the four depend on each other). Checked: a full dry
run (round 1), the same pre-flight numbers against Studio after round 3, and the write mechanism on a scratch
script. It has not been run for real.

The soft way out needs no code: `LobbyButton = false`.

## Not checked (needs the lead's playtest)

1. **How it looks on screen.** No capture was taken (the Mac's screen was locked, Studio was not drawing; the lead
   checks it in the combined playtest). Geometry, texts and transparencies are checked by the specs only.
2. **A real leave:** in a match (Studio: `MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")`), K, press
   LOBBY (LEAVE?, red), press again: LEAVING..., the panel closes, the trip returns to the lobby. Also from a
   rotation round on the lobby server (Deployed false, the lobby comes back).
3. **LEAVE? running out** after 3 s on the real clock, and the red art fading back.
4. **The real refusal:** LOBBY twice within 5 s of being hit in a rotation round: a shake, the error sound, no
   text. For the look alone: `PlayerGui.SettingsScreen.FinalBridge:Invoke("Lobby", "Refuse", "InCombat")`.
5. **In the lobby:** no LOBBY; the SAVE toast in its designed place.
6. **A real pad:** D-pad left from RESET puts the ring on LOBBY, A asks, A again leaves (specs check the links,
   the ring and the activation path only).
7. **Real touch:** two taps; the layouts at 844 x 390, 1024 x 768 (version line hidden) and 1464 x 640
   (`FinalBridge:Invoke("Device", "Touch")`, `("Viewport", Vector2.new(...))`).
8. **A real match server** (published game): `Deployed` is true there by RotationService's code; not runnable in
   Studio.
9. Handy: `FinalBridge:Invoke("Inspect").Lobby`, `("Lobby", "Force", true)` shows it without a match,
   `("Press", "Lobby")`, `PlayerGui.InkMenu.DevBridge:Invoke("Inspect").CanQuitMatch`.

## Findings (from the live code)

1. The facade's `self._flow.Phase` is stale in settings-only mode (`dispatchSettingsOnly` drops Phase events), so
   the old `quitMatch` would have refused "NoMatch" in most matches. The leave is judged by the live attribute now.
2. `Deployed` is true on a match server (RotationService sets it when no rotation runs there) and false in the
   lobby of a lobby server, whose bot round still shows `MatchPhase = Playing`.
3. `LobbyLeave.reply` ignores answers it did not ask for, so a leave sent from Settings does not disturb the HUD
   row or the death screen's LOBBY, and the facade ignores theirs.
4. `multi_edit` and `execute_luau` can answer "Target is not reachable" while the edit or the run still lands:
   check the checksum (or the Studio log) before trying again.
5. `.studio_lock` does not stop playtests: one started in the middle of a spec run while this helper held the lock
   (02:12:23). Spec runs that overlap a playtest start are slow and their real-clock cases can flake.

## Changed since by the bug-fix batch (2026-11-12, 21:58Z)

The batch's HUD / menus session (audit-hud-ui) sent its hunks here first, got the OK, and landed them. Their run
afterwards: `Menus/` 305 / 0 (`SettingsLobby` 32 and `SettingsFinal` in it).

| Script | As this piece left it | Now | What they changed (their words) |
|---|---|---|---|
| UIController.Menus | 2582331186 (77694 B) | **1164436075** (78402 B) | #17 the 8 old screens are loaded on first open and settings-only skips the per-frame Tick; #37 `onLobby` has the settings-only guard |
| Menus.Screens.SettingsFinal | 197109708 (127549 B) | **558203659** (129156 B) | #24 SAVE flushes; #30 Audio / CrosshairPreview found once; #47 the bridge is Studio-only; #48 the prototype isn't cloned twice; #49 a row Step error warns once |

Checked from this side at 22:04Z (read-only, in Studio):

- Both live checksums. Their before copies (`ServerStorage.AuditRollback.Hud.Menus_before`, `SettingsFinal_before`)
  are this piece's after-versions byte for byte, so their rollback hands back exactly what this piece's gates expect.
- No line that went or came mentions Lobby or Inspect (Menus 18 out / 30 in, SettingsFinal 2 out / 26 in), and the
  counts of `Lobby`, `Footer.Lobby`, `LobbyButton` and `LobbyConfirm` are unchanged in both scripts.
- `onLobby` in the facade is the custom-room update handler (there are no rooms in settings-only mode). It is not on
  the LOBBY button's path.
- #47: `SettingsFinal` installs its dev bridge only when `RunService:IsStudio()`. The handy `FinalBridge` calls in
  step 9 above still work in Studio playtests and specs; the live game has no such bridge any more.

`rollback.lua` now refuses for these two scripts (it gates on 2582331186 / 197109708), which is right: roll their
build back first (`reference/audit_cleanup/audit-hud-ui/rollback.lua`). The switch still works on its own
(`StarterGui.UI.SettingsScreen` attribute `LobbyButton = false`). `tools/check_recovery.py` holds the 11-11
checksums and prints DIFFERENT for both.
