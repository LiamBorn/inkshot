# Lobby button on the match HUD (WIP place, 2026-10-11)

## The user's request

> Right above the "Settings" button on the right of the screen make a "Lobby" button allowing the user to be able
> to teleport to the lobby to see the lobby HUD

Asked and answered: should leaving be limited, since a quit + redeploy gives full health and can dodge a splat?
**"Out of combat only"**: leaving works unless the player lost health in the last 5 s.

## What the player sees

The match HUD's right column, where "Settings [K]" sits, now has **"Lobby [L]"** right above it. The row is a copy of
the Settings row in the hidden Emote row's slot (1080 p: Lobby 442-488, Settings 502-548, the same 14 px gap as
Inspect under Settings).

- **L** (or a click on the row, when the cursor is free) arms it: the label turns yellow, reads **"Leave?"**, and the key cap bumps.
- **L again within 3 s** sends the request. The row reads **"Leaving..."**, and the player is taken to the lobby: the
  match HUD goes, the lobby screen comes back, and SPAWN deploys them into the round again.
- Hit in the last 5 s: the server refuses. The row reads **"In combat"** in red for 2 s, with the error sound.
- Any other refusal or no answer: **"Can't now"** in red for 2 s.
- Keyboard only: every gamepad button is taken. On touch the column is hidden anyway, and touch has its own SETTINGS
  gear on the left. It is also hidden while the stage map is open, like the rest of the column.

A player who leaves mid-round loses that round's results row (no end-of-round rewards) unless they deploy back in.
This is the existing QUIT MATCH rule. Splat coins already earned are kept.

## How it works

Server (QUIT MATCH, Chat 27B, reused):
- `RotationService` ROTATION_POLICY: `AllowQuit = true` (it was false since Chat 44) and the new `QuitCombatLock = 5`
  (local `QUIT_COMBAT_LOCK`).
- `MatchMachine`:
  - `RosterPolicy.QuitCombatLock` (validated: a finite number >= 0).
  - `MatchEnvironment.SecondsSinceDamage` (optional).
  - `_inCombat(id)`; `LeaveMatch` passes it to `LeaveRules.check`.
- `LeaveRules.check`: new last argument `inCombat`; the new reason **"InCombat"** is checked after every other rule.
- `MatchService.Environment.live`:
  - Records `os.clock()` per victim from `DamageService.Damaged` when `Applied > 0`.
  - Forgets it on `RespawnService.Respawned` and on `CharacterService.CombatantRemoving`.
  - `SecondsSinceDamage` returns `math.huge` when there is no record.
- The rest is the existing path. `MatchService` benches the player. `RotationMachine.HandleParticipantLeft` sets
  Deployed = false and the lobby comes back. A RequestDeploy brings them back into the same round with their stats
  (`AddParticipant` clears Benched).

Client:
- Template `StarterGui.UI.GameplayHUDScreen.Screen.Controls.LobbyKey`: a clone of SettingsKey at EmoteKey's Y, with
  Label "Lobby", Keycap.Key "L", and a transparent full-row `Hit` TextButton (anchor 0.5, 0.5; not Selectable). Its
  attribute `Note` says the same. There was no ChangeHistory undo step (TryBeginRecording returned nil).
- `MatchHud.Models.LobbyLeave` (new, pure): Idle → Armed (3 s) → Sending (6 s timeout) → Left, or Refused (2 s).
  `LobbyLeave.label` gives the text and tone.
- `MatchHud`:
  - `_hookLobbyKey`: UserInputService L. Not when a GUI processed it or a TextBox has focus. Live source only.
  - `PressLobby`: only while the GameplayHUDScreen shows and the map is closed. It sends RequestLeaveMatch
    { MatchId = the ReplicatedStorage MatchId attribute }.
  - The Notify LeftMatch reply goes to the model.
  - Step writes the label through `GameplayScreen:SetLobby`, and resets the model when the HUD hides (unless a request is out).
  - `Inspect().Lobby` shows the model's state.
- `GameplayScreen`:
  - Options `Lobby` (the Hit click).
  - The `_lobbyRow` / `_lobbyCap` / `_lobbyLabel` fields.
  - `_stepDevice` writes the key and shows the row only where KeyHints has a key.
  - `SetLobby(text, tone)`.
  - `Inspect().Hints["Controls.LobbyKey"]` and `Inspect().Lobby`.
- `KeyHints` FALLBACK `Lobby = { KeyboardMouse = "L", Gamepad = "" }`. L is read directly, like Tab, because an
  InputConfig action needs pad and touch inputs (Glyphs / CrossPlatform Coverage specs).
- `Menus.onNotify`: settings-only mode (live) ignores LeftMatch replies, so the old menu no longer toasts over the HUD.
- `QuitModel` REASON_TEXT gained `InCombat` (used only by the old menu flow).

## Scripts

Checksums use `(h*31 + byte) mod 2^32` over the source. Local copies are in `code/` (`*.before.lua`, `*.after.lua`, `*.new.lua`).

| Script | Before | After |
|---|---|---|
| ServerScriptService.Server.Services.MatchService.LeaveRules | 714718476 | 2430131284 |
| ServerScriptService.Server.Services.MatchService.MatchMachine | 3901006887 | 3434965620 |
| ServerScriptService.Server.Services.MatchService.Environment | 3325826888 | 3010059877 |
| ServerScriptService.Server.Services.RotationService | 2798926787 | 3933734181 |
| ...UIController.MatchHud | 901833895 | 2116194519 |
| ...UIController.MatchHud.Screens.GameplayScreen | 2346855510 | 1205184646 |
| ...UIController.MatchHud.KeyHints | 3338618910 | 1500750036 |
| ...UIController.MatchHud.Models.LobbyLeave | (new) | 799584048 |
| ...UIController.Menus | 1527512134 | 3393581508 |
| ...UIController.Menus.Model.QuitModel | 3722883679 | 1960768730 |
| ServerStorage.Tests.Rotation.RotationGuards.spec | 3785113971 | 3946776791 |
| ServerStorage.Tests.Rotation.Integration.RotationLive.spec | 415176955 | 2642593993 |
| ServerStorage.Tests.Hud.HudScreens.spec | 2651415353 | 1365791926 |
| ServerStorage.Tests.Hud.LobbyLeave.spec | (new) | 2708210678 |

## Rollback

- To turn the feature off but keep the code: in RotationService, set `AllowQuit = false` and remove `QuitCombatLock`.
  The server then refuses every leave ("QuitDisabled"), and the row shows "Can't now".
- To remove it fully: restore every `*.before.lua`, delete `MatchHud.Models.LobbyLeave` and `Tests.Hud.LobbyLeave.spec`,
  and delete the template's `Controls.LobbyKey`.

## Checks

- Before pushing, every script's Studio checksum still matched its `*.before.lua`, and every new source compiled
  (`loadstring`). Each went in as one UpdateSourceAsync, and each after-checksum was verified.
- Targeted specs:
  - Hud/LobbyLeave: 4/0/0
  - Rotation/RotationGuards: 9/0/0
  - Menus: 138/0/2
  - Hud/HudScreens: 28/0/0
- Full suite: 4415 passed, 1 failed, 92 skipped. The one failure is the known Maps/TidewaterPlaza "TestingMap
  validates" (`Paint.UnsupportedShape` on a Cylinder part). It failed the same way before this change. Studio was in
  the background, but no tween-timing spec failed.
- Live playtest (TeamDeathmatch on TidewaterPlaza, deployed through LobbyController DevBridge):
  - The HUD showed "Lobby [L]" above "Settings [K]" (`live_lobby_row.jpg`), with Hints LobbyKey = "L".
  - A real L keypress armed it; the armed state is in `live_lobby_row_armed.jpg`. A full five-pill kill feed stays
    clear of it.
  - Left alone, the row went back to "Lobby" after 3 s.
  - L, 0.7 s, L: "Leaving...". The server logged `combatant 10 quit (Playing)`, Deployed became false, the match HUD
    closed, and the model was reset.
  - The server's answer arrived about 8 s after the request, by the client's clock. Studio was likely throttled in
    the background, but this was not measured: the playtest was stopped (by the user) before a timed rerun.
  - No MatchHud or game warnings in the log.
- Still owed: a live redeploy after leaving, a live "In combat" refusal, and the Rotation/Integration live spec
  (`DevBridge:Invoke("RunTests", { Filter = "Rotation/Integration" })` in a playtest). The rewritten RotationLive spec
  covers all three. The redeploy and the in-combat rule are already covered by RotationGuards on the real
  MatchMachine.
- The playtest wrote to the Studio test profile (DataStore "InkwaveProfiles_Studio"): two autosaves. Live profiles
  are untouched.
