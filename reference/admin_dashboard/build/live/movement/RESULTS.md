# Admin dashboard live checks: movement, aim, spectate (2026-10-14)

Session: admin-movement-live. Studio WIP `83455a0d-…`.

| Playtest | Time (EDT) | Notes |
|---|---|---|
| 1 | 18:34–19:01 | Studio stopped drawing partway through |
| 2 | 20:31–20:47 | Studio drawing at 15–60 fps; includes a fix and a short verification playtest |

Every one of the 13 movement-area scripts matched its recorded checksum before each playtest. MovementController
changed between the rounds (GameplayNew slide, below).

**One bug found and fixed:** AdminSpectate's free-mouse drag orbit (details below). Everything else passed or is
noted.

## How it was measured

- **Powers** were set through the real server path: a temporary server Script calling
  `AdminService:Dispatch(player, …)` (speed, jump, fly, autoaim, spectate, freezebots, respawn) or
  `Powers.SetForPlayer`. After each change I read `MovementValidationService:IsExempt(7)` (the player is combatant 7).
- **Security flags:** a temporary server Script was connected to `MovementValidationService.Flagged` all through
  playtests 1 and 2. That is the speed / flight / teleport validator.
- **Match movement:** `MovementController.DevBridge` `Override { Move, Squid }` / `Jump`. `State` was sampled on every
  PreSimulation step. "Steady" = the mean over the last 0.3–0.5 s of a leg started from a standstill, in the named
  state. Ink came from `TurfGridService:FillOwners(team)`.
- **Config (PlayerConfig):**

  | Setting | Value |
  |---|---|
  | Kid TopSpeed | 24 |
  | Dry squid | 11.6 |
  | Swim | 47.2 |
  | ClimbSpeed | 30 |
  | Gravity | 100 |
  | JumpVelocity | 33.6 |
  | SwimJumpVelocity | 37.6 |
  | Apex band | ±6.4 at ×0.82 |
  | Fall gravity | ×1.2 |
  | FlyConfig Speed | 40 (Space up, LeftControl down) |
  | Lobby walker | WalkSpeed 20, JumpHeight 7.5 |

- **Lobby walker:** I held W / S / Space with `user_keyboard_input` and sampled the walker root's speed and height on
  Heartbeat.
- **Camera:** `CameraController.DevBridge:Invoke("CameraController", "GetDebugState")` (AimAssist, AdminSpectate),
  `GetYawPitch`, `GetLookScale`.
- **Spectate without a second player** (solo Studio has none):
  - A runtime LocalScript, which shares the live module cache, wraps `AdminSpectate.track`'s lookup so that a fake id
    `-77` resolves to a bot's character.
  - The attribute itself was written by the server (`Powers.SetForPlayer(p, "Spectate", "-77")`), and spectate was
    turned off with the real `spectate` command (no player).
  - Everything after the lookup is the shipped code: render step, orbit, input, give-back.

## Results

| # | Check | Result | Evidence |
|---|---|---|---|
| 1a | Speed, kid on the ground | **PASS** | steady KidGround: 1x 24.00, 2x 48.00, 0.5x 12.00, 3x 72.00 |
| 1b | Speed, dry squid | **PASS** | steady SquidDry: 1x 11.60, 2x 23.20, 0.5x 5.80, 3x 34.80 |
| 1c | Speed, swimming | **PASS** | steady SquidSwimming: 1x 47.20, 2x 94.40, 0.5x 23.60, 3x 141.60 |
| 1d | Speed, wall climbing | **PASS** | max ClimbSpeed (not near the top): 1x 30.00, 2x 60.00, 0.5x 15.00, 3x 90.00; same ~0.17 s to top speed at every scale |
| 1e | Server exemption (re-checked after review fix #3, AdminService 1332876533 / PowerEffects 1766566060) | **PASS** | Playtest 2: 1x false · **0.5x false** · 2x true · 3x true · Jump 4x alone true · all 1x false. (Playtest 1, before the fix: 0.5x was true, and the exemption was re-applied after `respawn me`.) |
| 1f | No Movement.* security flags while on | **PASS** | `Flagged` for combatant 7 = **0** in both playtests: every speed (incl. 0.5x unexempt: kid 12.00, squid 5.80, swim 23.60, climb 13.86 on a short container), jump and fly run. Other flags were all bots. Playtest 1 also logged 8 Low `Movement.State` request rejections for me (NoHeadroom / NoFriendlyInk / NoFriendlyWall). Those are state-request rules the exemption doesn't cover, and the first came at 1x with no power; they trace to a TestingMap trench and wall bumps. |
| 2 | Super Jump 2x / 4x | **PASS** | kid apex at an open spawn: 1x 5.67 (formula 5.69), 2x 11.33 (formula 11.33), 4x 22.61 (formula 22.62) = ×2.00 / ×3.99; squid 22.61 at 4x; swim jump 1x 7.10 (formula 7.11); exempt while on |
| 2-note | The first 2x jumps (9.45 / 13.04) | not a bug | taken in a trench under a floor slab: the ceiling. Repeated in the open. |
| 3a | Fly on, hover, horizontal | **PASS** | AdminFly true → FlyOn / Flying, KidAir, constant y 9.20, 40.0 studs/s, 0 at rest |
| 3b | Fly lands when switched off | **PASS** | from 9.2 studs up: `fly me off` ("Landed: you") → grounded after 0.40 s at y 0.00, KidGround |
| 3c | Fly: Space up / Ctrl down | **PASS** | Space held 1.20 s: y 11.20 → 55.15 (+40.0 studs/s); LeftControl held 0.62 s: y 60.57 → 40.48 (−39.7 studs/s) |
| 4 | Lobby walker speed and jump | **PASS** | walker top speed: 1x 20.00 · 2x 40.00 · 3x 60.00 · 0.5x 10.00 (median and max). Jump apex: 1x 7.61 · 2x 15.16 · 4x 30.71. WalkSpeed / JumpHeight = 20 / 40 / 60 / 10 and 7.5 / 15 / 30. |
| 5 | Auto Aim on a mouse | **PASS** | a frozen enemy bot 14 studs ahead, 5° to the side; RMB held (zoom, 199 frames each). **Off:** Device KeyboardMouse, Strength 0, Aimed 0 frames, no pull, yaw stayed −6.98°. **On** (`autoaim me on`): Admin true, Strength 1.00, Aimed in all 199 frames, Target = combatant 1 (the bot), pull up to −7.01°/s, yaw −6.98° → −9.20° toward the bot's bearing −10.44°. |
| 6a | Spectate from the lobby | **PASS** | Bound, Mode Follow, camera 14.00 studs from the bot's focus, look dot 1.0000, pitched 18° down, own look muted (LookScale "AdminSpectate" = 0). It follows a 13.4-stud move of the bot (still 14.00 / 1.0000). |
| 6b | Spectate wheel zoom | **PASS** | 3 notches up 14 → 8; 2 notches down 8 → 12 (2 studs a notch), lobby and match |
| 6c | Spectate drag orbit, free mouse (lobby) | **FAIL → FIXED** | Before: a right-drag of 180 px turned nothing. 71 MouseMovement events, all with `Delta` = 0 (MouseBehavior Default); the drag itself had started (MouseButton2 not game-processed). After the fix: the same drag turned yaw −56.72° and pitch −12.61°, exactly 180 × 0.0055 rad and 40 × 0.0055 rad. |
| 6d | Spectate orbit, locked mouse (match) | **NOT VERIFIABLE here** | Studio's virtual mouse gives Delta = 0 and `GetMouseDelta()` = 0 with LockCenter (74 moves / 296 frames). The game's own aim doesn't turn either. Code path unchanged: `input.Delta` while the mouse is locked. |
| 6e | Spectate in a match + clean give-back | **PASS** | Deployed while spectating; it kept following (Follow, 8.00 studs). `spectate` (off) → Bound false, Muted false, LookScale cleared. Camera back on me: CameraController Follow, subject my HumanoidRootPart, boom 18, 19.7 studs. CameraType Scriptable throughout. |
| 6f | Spectate give-back in the lobby | **PASS** | off in the lobby → camera on the walker at 8.9 studs (lobby CameraDistance 9), look dot 0.998, CameraType Scriptable |
| 6g | Review "Uncertain" (giveBack's CameraType after deploying while spectating) | **does not happen** | the lobby (LobbyWalk) and match (CameraController) cameras are both Scriptable, so AdminSpectate never stores a RestoreType; checked above |

## Fix: AdminSpectate free-mouse drag

| Script | before → after | What |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.AdminSpectate` | 2967605439 → **270108831** (17872 → 18895 bytes) | The free-mouse drag is now measured from `UserInputService:GetMouseLocation()` differences, as LobbyWalk does. Details below. |
| `ServerStorage.Tests.InputCamera.AdminSpectate.spec` | 3616185930 → **4236451937** | + `dragDelta` test (first sample zero, 60/20 px, a 180 px drag turns the orbit by 180 × MouseRadiansPerPixel) |

The AdminSpectate change in detail:
- a new pure helper `AdminSpectate.dragDelta(last, at)`;
- `state.DragLast` is set on the button press and cleared when the drag ends and on release;
- a locked mouse (`MouseBehavior ~= Default`) still uses `input.Delta`;
- touch and stick are unchanged.

- Edited with `multi_edit`: 8 exact hunks. The spec has a dot in its name, so it went through
  `ScriptEditorService:UpdateSourceAsync`, guarded by a checksum check.
- Copies: `live/movement/before/` and `live/movement/after/` (rebuilt locally from before + hunks; checksums equal the
  live ones).
- Specs (Edit): AdminSpectate 11/0/0; Camera 156/0/0.
- Rollback: if AdminSpectate is still 270108831, put `before/Client.CameraController.AdminSpectate.lua` back (and the
  spec copy).

## Coordinator's captures (`live/visual/`)

| File | Looks right? |
|---|---|
| `1_match_hud_admin_row.jpg` (GameplayNew HUD, dashboard closed, Auto Aim on) | **No.** See "HudEntry" below. |
| `2_players_page_match.jpg` | **Yes.** Target "Pick a player", all 16 rows laid out, nothing overlapping. |
| `3_weapon_dropdown_open.jpg` (Powers › Equip Weapon) | **Yes.** "My Loadout" ticked green, then ASSAULT RIFLES (Ink AK, Ink Burst Rifle) / SHOTGUNS / SNIPERS / PISTOLS / EXPLOSIVES (Ink RPG), no hidden guns; the Auto Aim toggle shows on. |

**HudEntry (coordinator's file):** with GameplayNew live, the injected **AdminKey row sits exactly on InspectBtn**.
- Both are at Y 0.8982 (abs 548.96 / 548.97). InspectBtn's ZIndex 4 covers AdminKey's 1.
- On screen you see only the lime "1 ON" chip, sticking out left of "Inspect V". The "Admin ]" label is hidden.
- The Controls column now holds EmoteBtn 0.102, SettingsBtn 0.367, SlideBtn 0.633, InspectBtn 0.898, LobbyKey 1.164
  (row step 0.2655).
- Suggested fix: HudEntry should find a free slot, e.g. below LobbyKey at about 1.429, instead of "above Lobby".

## Review UI checks (coordinator's fixes)

| Check | Result | Evidence |
|---|---|---|
| Players page starts at "Pick a player" | **PASS** | `Players.RowL1.Body.Dropdown.Label` = "Pick a player" after Open → Page Players (in a match) |
| Target Everyone → Splat asks "Sure?" first | **PASS** | after the first press the Splat button read "Sure?" on a **red** background (255,0,14), with black text. 10 combatants alive before and after, and nothing in the server log. The second press sent it: log `[Admin] dashboard sent kill` once, then `LiamBorn ran kill all: ok`. The match had just reached Results, so it only splatted me. |

## Notes

- A mouse-wheel notch while spectating in the lobby also zooms the lobby walker camera underneath. That camera shows
  again on release, at 9 studs instead of 15. Cosmetic; I didn't change it.
- The lobby's MonetizationPack "TEST BUNDLE" card opens at boot and turns walking off until it is closed.
- **Test artifact, not a bug:** moving a frozen bot with a server `PivotTo` gave it repeated `Movement.Teleport` flags
  ("moved 134.2 studs (budget 77.4); still there after a pull-back").
- `Players.LiamBorn.PlayerGui.AdminDashboardScreen.Screen.Board.Grid.RowR3` (sub "Pick a weapon, any weapon ;)") sits
  directly under Grid, outside any page. It may be a stray row. It didn't show in the captures.
- Playtest 1:
  - Deploying through the lobby DevBridge hung while Studio wasn't drawing.
  - A second `respawn me` while deployed returned the player to the lobby. admin-code-review traced this to the round
    closing.
  - `fillink` refuses a bare team id. Both items went to admin-code-review.
- **MovementController** is now 1874578293, changed by the GameplayNew slide.
  - The admin hooks are intact.
  - The slide composes with Speed: `(adminScale.Speed or 1) * Slide.SpeedScale(elapsed)`, set after line 817's admin
    scale, and `Slide.StartVelocity(direction, adminScale.Speed)`.
- Bots on TestingMap raise `Movement.Flight` flags while airborne. This existed before the tests.
