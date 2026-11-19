# Bug batch 2026-11-06 — contract

User's list (verbatim intent):
1. Players can't open Settings during gameplay (a match). They should be able to.
2. Remove 3rd person from gameplay entirely: matches are 1st person only.
3. Players joining the game keep getting booted (clip: https://medal.tv/games/roblox/clips/nSAOZ1QnRfYDSxZeQ).

## Sessions
| Piece | Owner | Folder |
|---|---|---|
| 1 Settings in match | session `bf-settings` | settings_in_match/ |
| 2 First person only | session `bf-fp-only` | fp_only/ |
| 3 Join kick + coordination, full suite, playtests | lead (this chat: "bug fixes") | join_kick/ |

## Studio
- One Studio: WIP (placeId 116196356143708), studio_id `3c81f016-ae75-4887-8324-6bca6de2dba7`. Cloud-edit place: edits save as made.
- Mac is short on memory (swap ~11.4 / 12 GB at start). Keep execute_luau calls small; no full suite (lead only).
- Only the LEAD starts / stops playtests. If Studio is in Play mode, do read-only work (script_read / script_grep) and wait.
- Spec runs: Filtered only, in `task.spawn` writing an attribute if > 20 s.
- Edit existing scripts only with `multi_edit` exact strings (never whole-file pushes of scripts you didn't create). Save before/after copies + checksums ((h*31+byte) mod 2^32) in your folder.

## File ownership
- `bf-settings`: UIController `Menus` open/close/input gating (Menus, Menus.Screens.Settings facade, SettingsFinal only if needed), any match-HUD settings button / MatchHud hook that opens Settings, ScreenPolicy entries for Settings.
- `bf-fp-only`: CameraController (+ FirstPerson, ViewToggle), CameraConfig, CharacterVisualController (FpsViewModel / ViewGun / puppet hide), SettingsConfig / SettingsLayout CAMERA VIEW row, KeyBinds "CameraView" (P).
- Shared / hot: `KeyBinds` / `InputConfig`, `SettingsLayout`, `MatchHud`, `LobbyController` (199/200 locals at top level!). Before editing one of these, SendMessage the other owner (by session title) with the exact strings you will change.
- Lead: join/kick path (server: anti-cheat / security, PlayerService, Matchmaking / TeleportWatch / StudioTrip, Data / profile load).

## Reports
Each session writes `<folder>/CHANGES.md` (what changed, why, checksums before/after, specs run + results, live checks owed) and ends with a short report. Don't write memory files.
