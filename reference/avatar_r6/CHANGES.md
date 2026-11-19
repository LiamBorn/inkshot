# Avatars default to R6, with an R15 option (2026-11-08)

User request, from a tester's Discord bug report: "Players Avatar is not displaying correctly. The head accessory
appears be floating above my characters body. A solution have it just default to roblox R6 and then create a settings
that allows a player to change it to R15 or make it just for special people."

## What was found

The bug screenshot shows a tester with a crown and hair over the shoulders, no visible head, and a thin section
between the shirt and the legs.

- Measured in Edit mode with a stand-in avatar (`captures/r6_vs_r15_headless.jpg`, left to right R6 Headless, R15
  Headless, R6 with a head, R15 with a head): hair and hats sit within 0.1 stud of the same place relative to the head
  on R15 and R6. The game's template pipeline does not move them.
- The tester's own Roblox headshot (the party slot in the screenshot) also shows hair and crown with no head, so the
  avatar very likely wears an invisible head such as Headless. On such an avatar the items hover on both rigs. R6 does
  NOT change that.
- What R6 does change: one solid torso (no waist seam or thin waist), no narrow bundle body parts.
- The tester's real Roblox account was not identified. `RIP_LUFFY` on Roblox is someone else (different outfit).

## Rule

- Every player is R6 unless Settings > General > AVATAR TYPE says R15. Bots and the Default stand-in are R6.
- `AvatarConfig.Rig`: `Enabled` (false = the old R15 for everyone, row gone), `Bots`, `R15Access` ("Special" since the user's pick:
  admins + `SpecialUserIds` only, row hidden for the rest and the server ignores their pick; "Everyone" opens it), `ChangeDelay`.
- R6 drops layered clothing (`TemplateBuilder.dropLayered`), the same as Roblox's own R6 games. Those players can pick R15.
- Mannequin (the last-resort avatar when Roblox can't build one) stays R15.

## Code

New: `Shared.Characters.RigChoice`, spec `Tests.Avatars["AvatarRigR6.spec"]` (22 tests).

Edited: `AvatarConfig`, `SettingsConfig` (`AvatarRig`), `Types.Player`, `RigContract` (`RigType` attribute), `GearRig`
(`GripDropRigid`), `AvatarRig` (R6 describe / solveR6 / rigid armChain + reachArm / rigidGripTurn), `AvatarKid`, `Puppet`
(rigid carry, `GripOverride`), `CharacterVisualController` (Avatar debug feet), `TemplateBuilder` (`info.Rig`), `AvatarService`
(rig pick, rebuild on change), `DataService` (`SettingsChanged`), `SettingsLayout`, `FinalLayout` (row above PARTY INVITES,
which still closes GENERAL). Spec lists: `Menus/SettingsFinal`, `InputCamera/Settings` (also the missing `PartyInvites`).

How R6 is posed: the kid animation skeleton has elbows and knees and R6 has none. Each R6 joint folds in the bone it has no
part for: torso = Pelvis + Chest, a limb = its shoulder or hip + half the elbow or knee (equal segments, so the limb points
at the hand or foot). The grip gets the leftover elbow + wrist, so the gun aims exactly as on R15. Rigid legs can't bend, so
the root lifts by the less-bent leg's shortening and feet stay on the floor in a crouch.

Rebuild: `DataService.SettingsChanged` / `ProfileLoaded` -> `scheduleRigRefresh` (waits `ChangeDelay`, one per player) ->
`refreshRig` compares the template's `RigType` with the player's rig. Clients swap straight to the new template.

## Verified

- Live playtest 2026-11-08 ~21:05 UTC: player, bots and Default all R6 (7 parts + accessories, height 5.30), no script errors.
  R6 lobby seen from behind and in front (`captures/r6_lobby_front.jpg`).
- Setting R15 through SettingsController -> RequestSaveSettings -> server rebuilt 16-part R15. Five quick toggles = one
  rebuild, ending on R6 (the Studio test profile is back on R6).
- Tests: `Avatars/AvatarRigR6` 22 / 0 (real Puppet carry included). Avatars, Characters, SettingsSystems, Menus/SettingsFinal,
  Menus/FinalRows, InputCamera/Settings, Data/Settings all pass.
- Full suite 21:19 UTC, with the Mac locked (Studio not drawing): 8008 passed, 6 failed, 94 skipped. Baseline 20:48 UTC: 7987 / 5 / 94.
  None of the 6 are avatar, character or settings specs: Data/ItemRarity (HUD name gradients), Hud/HudScreens CombatText Pop x2,
  Lobby/LobbySpawnShine x2 (known to fail when Studio isn't drawing), Maps/TidewaterPlaza TestingMap. Not re-run with Studio
  drawing: a playtest started right after the suite.
- Left behind, harmless: attributes R6Result / R6Done on ServerStorage.DevTools.

## R15 is special people only (user pick, 2026-11-08)

`AvatarConfig.Rig.R15Access = "Special"`. Special = admins (AdminService.AdminConfig: 68666864 LiamBorn, 2353469988) plus
`SpecialUserIds` (empty today). Everyone else: no AVATAR TYPE row, and the server ignores an R15 request.

Live playtest ~21:30 UTC, Studio drawing:

- Admin: the row shows above PARTY INVITES (`captures/settings_avatar_type_row.jpg`); a real mouse click on R15 saved it and the
  walker's puppet swapped to R15 (`captures/r15_lobby_after_click.jpg`). PARTY INVITES is one scroll down for admins.
- Ordinary player (IsAdmin false for the session): General lists six rows without AVATAR TYPE; a client forcing R15 got no
  rebuild and stayed R6. IsAdmin and the setting were restored.
- Real Duel: both puppets R6, the bot holding its sniper (`captures/r6_bot_holding_gun_in_match.jpg`), no script errors.
- Re-runs with Studio drawing: Lobby/LobbySpawnShine 4 / 0 (the locked-screen failures). Hud/HudScreens still 35 / 2 (CombatText
  Pop look); that screen uses no rig code. After the switch: Avatars/AvatarRigR6 22 / 0, Menus/SettingsFinal 30 / 0.

## Not verified

- A running R6 seen on screen (carry pose): the specs with the real Puppet cover it, the live frame was a bot standing and aiming;
- phone and console; the tester's actual avatar (needs their Roblox username).

## Rollback

`AvatarConfig.Rig.Enabled = false` is enough. `rollback.lua` restores every script from `ServerStorage.AvatarR6_Rollback`.
Nothing is published yet.
