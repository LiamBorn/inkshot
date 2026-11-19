# Audit findings: Client gameplay (71)

Source: the InkShot code audit (12 Nov 2026), findings.json. Each id is AREA#n. Line numbers are from the audit's read of the place on 12 Nov; re-check the live source before editing.

## client_gameplay#1 [High] C.MatchTripController:706-710, 934-940, 807, 895
- **What:** `state.ReturnShown` is set to true when RETURNING TO LOBBY shows and is never set back. The 25 s give-up hides the screen but only clears `ReturnShownAt`. `nextMatch()` (721-738) does not reset it either. Confirmed by a grep: the only assignments are line 137 (start value) and 709.
- **Why:** The trip back to the lobby fails. After 25 s the screen hides and the player stands on the match map. `leaveRoute` returns nil, so the LOBBY button sends nothing; `hudLeaveRoute` returns "Done", so the L key is swallowed. The player can only quit the game. On a vote server the flag stays true for every later match.
- **Fix:** In the give-up branch also set `state.ReturnShown = false` and `state.LeaveAsked = nil`. In `nextMatch()` reset `ReturnShown` and `ReturnShownAt`.
- **Library page:** Library/Roblox docs/TeleportService ("Handling failures")

## client_gameplay#2 [High] C.MapController.TurfRaster:19-23, 51-53; C.MapController.MinimapView:1052-1061, 1263
- **What:** When EditableImage is not usable, the turf picture is up to 3,000 Frames per view ("Runs" mode). The TurfRaster header says this place is such a case. In round mode the minimap turns and pans that layer from its own `RenderStepped` every frame.
- **Why:** The script's own desktop numbers are about 1 ms per turn and 1.2 to 2.2 ms per full redraw. A phone is roughly 4 times slower, against about 2 ms for all client scripts. High only if Runs mode is really live: the log line at MapController:502 prints the mode at each match start. Not measured.
- **Fix:** Check the mode in the log, then measure on a phone. Then: turn on the experience's Mesh / Image API setting so the EditableImage path runs, or on phones use north-up and a 20 to 30 Hz step.
- **Library page:** Library/UI and UX/Minimap and World Map UI - Projection, Rotation and Fog of War ("Fog as thousands of frames", "10 to 20 Hz")

## client_gameplay#3 [High] R.PaintRenderer.RendererCore:534-539, 1712-1716; R.PaintRenderer.DecalFallback; C.MapController.TurfRaster:21
- **What:** Cross-check between two scripts: TurfRaster's header says EditableImage "is not accessible" in this place. PaintRenderer's main path is EditableImage pages. If the header is true today, all ink is drawn by the fallback: 320 pooled decal plates that cannot rebuild old paint.
- **Why:** Either the header is out of date (then finding 2 is smaller), or players see the fallback ink and not the real renderer. One playtest answers it.
- **Fix:** In a playtest read which mode PaintRenderer and TurfRaster report (both log it; PaintRenderer has a DevBridge). Fix the setting or the header.
- **Library page:** Library/Game design/2D games/EditableImage for Pixel Buffers and Procedural 2D

## client_gameplay#4 [Medium] C.WeaponController:1695 (shape in Shared.Weapons.WeaponClient:310-320)
- **Note:** the server must check these (Critical if a check is missing)
- **What:** `RequestWeaponFire { Seq, WeaponId, Origin, Direction, ClientTime, Charge, Variant }` once per round.
- **Why:** Send full charge at once, an origin behind a wall, an old `ClientTime` to rewind targets, or a `WeaponId` that is not in hand.
- **Fix:** Origin near the server position; `ClientTime` clamped; charge recomputed; weapon equals the server's active slot; fire rate, ammo and ink from server state.
- **Library page:** Library/Networking and multiplayer/Server Authority and Validation; Library/Roblox docs/Validating remotes on the server

## client_gameplay#5 [Medium] C.MovementController:807, 827, 949-960; C.WeaponController.AdminTuning:63-82; C.CameraController:540; C.CameraController.AdminSpectate:474
- **Note:** the server must check these (Critical if a check is missing)
- **What:** The client owns its character physics. Admin powers are read on the client from Player attributes: `AdminFly`, `AdminSpeed`, `AdminJump`, `AdminInfInk`, `AdminFireRate`, `AdminAutoAim`, `AdminSpectate`.
- **Why:** Set the attributes locally (local writes do not replicate) and fly, fire up to 3 times faster, or get pad aim assist on a mouse.
- **Fix:** The server's admin exemptions come from its own list, never from these attributes. A non-admin who flies or fires fast is corrected.
- **Library page:** Library/Security/How Exploits Work - The Client Boundary; Library/Lessons/Never trust the client

## client_gameplay#6 [Medium] C.WeaponController:1405, 1579, 1602; C.MovementController:396-425, 1149; C.SubSpecialController:253-260, 324-330, 362-369
- **Note:** the server must check these (Critical if a check is missing)
- **What:** `RequestMelee`, `RequestReload`, `RequestSwitchSlot`, `RequestCharacterState`, `RequestSlide`, `RequestThrowBomb` (client `Origin`), `RequestUseSpecial`, `RequestSpecialAction`. All carry a client time, state, slot or direction. Cooldowns are checked on the client only.
- **Why:** Fire `RequestSlide` every frame, ask for swim state on dry ground, send a NaN or non-unit direction, throw a bomb from a false origin.
- **Fix:** Rate limit each one; check type and finiteness; keep cooldowns on the server clock; compare bomb origin with the server position.
- **Library page:** Library/Networking and multiplayer/Remote Abuse Patterns and Rate Limiting in Practice

## client_gameplay#7 [Medium] C.PaintController:90; C.PaintController.MapAck:170; C.MatchTripController:669; C.SettingsController:69; C.KeyBindsController:91-98; C.DiagnosticsController:65
- **Note:** the server must check these (Critical if a check is missing)
- **What:** `RequestSnapshot {}`, `MapReady { MapId }`, `MatchLoadedIn {}`, `RequestSaveSettings` (about 45 fields), `RequestSaveKeyBinds { Version, Binds }`, `ReportClientDiagnostics`.
- **Why:** Spam `RequestSnapshot` (each answer is a large buffer); send any `MapId`; never send `MatchLoadedIn`; send oversized bind tables.
- **Fix:** Rate limits on all; `MapId` equals the active map; the roster wait has a timeout (see finding 12); bind and settings tables are validated field by field.
- **Library page:** Library/Roblox docs/Validating remotes on the server

## client_gameplay#8 [Medium] C.FXController.Quality:26-44; CVC:1405-1411; R.PaintRenderer:77-82; C.MapController (whole); C.DiagnosticsController:64-69
- **What:** "Auto" graphics quality means three different things: FX and projectiles use Roblox's saved level, else Medium on every device; puppets use Medium on every device; paint uses Medium on touch-without-keyboard and High elsewhere. The map and minimap read no tier at all. Diagnostics reports the raw "Auto", not the tier in use.
- **Why:** A low-end phone left on automatic never gets Low. A phone with a keyboard gets High paint (about 36 MB). Analytics cannot split FPS by tier. The tier does come from the player's setting first, which matches the lesson; the device half is missing.
- **Fix:** One shared function for "Auto" (small screen gives Low, else Medium or High) used by all four systems; report the resolved tier.
- **Library page:** Library/Lessons/Pick the quality tier from the player's setting; skill nighty-roblox-vfx ("Budgets and quality tiers", use `GuiService.ViewportDisplaySize`)

## client_gameplay#9 [Medium] C.FXController:307-318, 349-367, 1724-1798
- **What:** The Heartbeat step looks every combatant record up by name several times per frame and builds new tables, closures and `pcall`s each frame.
- **Why:** With 16 combatants: about 70 `FindFirstChild`, 25 `pcall` and 10 to 40 small tables per frame, also in the lobby. `RecordState.Folder` already holds the folder.
- **Fix:** Read from `state.Folder`; cache local id, colour and state once per frame; reuse arrays with `table.clear`.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#10 [Medium] C.FXController.CoinDrop:294-352, 547, 685; C.FXController.QuestBurst:466-501
- **What:** Coins are not pooled and ignore the quality tier. Each coin is 7 new instances; each collected coin makes a 4-instance flash; each flying coin raycasts every frame. Caps are the same on every tier (96 live, 24 per splat, 60 per quest burst).
- **Why:** A 1,000-coin quest reward on a Low phone: about 660 instances made and destroyed within 6 s and up to 60 raycasts per frame.
- **Fix:** Pool coin and flash rigs; scale counts by the tier; raycast every second frame.
- **Library page:** Library/Lighting, VFX and audio/VFX Performance Budgets and Culling (section 5)

## client_gameplay#11 [Medium] C.Bootstrap:40-54 (Shared.Core.Loader:59-85)
- **What:** The boot is all-or-nothing. One error or yield in any `Init` or `Start` of the 40 units stops every later unit. Nothing retries and nothing tells the player.
- **Why:** If unit 20 throws in `Start`, units 20 to 40 (menus, weapons, FX, HUD, lobby, map, touch controls) never start. The loading screen leaves after 5 s and the player sees a world with no HUD.
- **Fix:** Keep fail-fast for `require` and `Init`; run each `Start` under `xpcall`, log, go on; show a "could not start, rejoin" message when BootState is "Failed".
- **Library page:** Skill nighty-roblox-architecture ("Bootstrapping services")

## client_gameplay#12 [Medium] C.MatchTripController:647-674, 1138-1149
- **What:** `MatchLoadedIn` only fires when the loading screen reveals with Variant "Match", which comes from the client's own teleport data. `showLine()` at 661 is not in a `pcall` and runs before the fire.
- **Why:** The server waits for every player's `MatchLoadedIn` before the countdown. It is never sent if the loading screen did not start, the teleport data lacks `Kind = "Match"`, or the screen revealed early on a slow phone.
- **Fix:** Fire it from a path that does not depend on the screen (on `Start` when the server role is Match). Wrap `showLine` in `pcall`.
- **Library page:** Library/Roblox docs/TeleportService ("Teleport data is NOT secure")

## client_gameplay#13 [Medium] C.CameraController:810; C.CameraController.AdminSpectate:437; C.CameraController.FollowRig:232-235
- **What:** The camera pose is written with no finite check. World values (`root.Position`, velocity) are not checked.
- **Why:** One NaN root position makes the FollowRig springs NaN. The snap test uses `>`, which is false for NaN, so the rig never recovers. The screen stays broken until respawn.
- **Fix:** Before the write: if not finite, skip, reset the rig and the eye, keep last frame's pose.
- **Library page:** Library/Lessons/Clamp dt and guard every CFrame write; Library/Field notes/Springs That Survive Long Frames - dt Clamps and NaN Guards

## client_gameplay#14 [Medium] C.CameraController:619; C.CameraController.FollowRig:352-390
- **What:** The full third-person rig runs every frame even in forced first person (`ForceInMatch = true`).
- **Why:** About 21 to 23 raycasts per frame, of which about 19 feed a pose that is dropped. Every frame, on phones too.
- **Fix:** At full first person, skip the 15-ray probe (or run it every 4th frame). Measure with the "CameraController" profiler label.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations; skill nighty-roblox-performance

## client_gameplay#15 [Medium] C.CameraController.AimTargets:86-109
- **What:** The aim target list is rebuilt from scratch every frame.
- **Why:** With 16 combatants: 16 tables, 16 strings, about 50 instance lookups and 80 attribute reads per frame.
- **Fix:** Keep one entry per character; update only the position per frame; refresh the rest on attribute signals.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#16 [Medium] C.InputController:621; C.InputController.InputProcessor:887-919; C.MovementController:672, 807, 827; C.WeaponController:1765, 1791, 1807; CVC:1189, 1245; CVC.FpsViewModel:903-909
- **What:** Raw frame time goes into gamepad look, the movement step, weapon prediction, the puppet step and first-person recoil with no clamp. (The camera, ShotVfx, ViewFeel and the map springs do clamp.)
- **Why:** After a 0.5 to 1 s hitch (app resume, map load): the pad view jumps, several shots may release in one frame, recoil turns the aim by a full second. Movement itself is safe: a later grep showed `Shared.Movement.MovementCore:66` cuts a long frame to `WorldConfig.MaxFrameDt = 0.2` and sub-steps it, so only the slide camera dip (672) is unclamped there. Whether `PuppetAnimator` clamps inside was not read.
- **Fix:** `dt = math.min(dt, 0.1)` at the top of each of these steps.
- **Library page:** Library/Lessons/Clamp dt and guard every CFrame write

## client_gameplay#17 [Medium] CVC:1083-1187; CVC.FpsViewModel:222-238, 928, 1153
- **What:** The first-person frame builds new tables, closures and strings and reads about 10 attributes every frame, plus a `require` call per frame.
- **Why:** Steady garbage in the most common view on phones.
- **Fix:** Cache switches for 0.25 s (ViewFeel already does); reuse the input and exclude tables.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations; Library/Lessons/Read Configs once per refresh

## client_gameplay#18 [Medium] C.WeaponController:827, 902-912, 1472-1502, 1621-1638
- **What:** The weapon render step rebuilds tables and strings every frame even when nothing changed.
- **Why:** About 8 tables, 5 strings and 15+ attribute reads per frame.
- **Fix:** Set a dirty flag in `RecordAttributeChanged` and sync slots only then.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#19 [Medium] CVC.Binder:219, 233, 300, 313
- **What:** Maids and connections for removed combatant records and for players who left are never released.
- **Why:** Every combatant record ever seen stays in memory; grows each round on a long-lived server with bots.
- **Fix:** One maid per record, cleaned in `removeRecord`; remove the player's maid on leave.
- **Library page:** Library/Roblox docs/Cleaning up connections; Lessons/Clean up when players leave

## client_gameplay#20 [Medium] C.SubSpecialController.SpecialVisuals:123-144; C.SubSpecialController:404-425; C.MapController.JumpMarkers:324-341; C.FXController:1486-1509
- **What:** Three effects end only on a server event and are not cleared at match end: the Ink Tempest cloud (`CloudEnd`), a super jump "Charge" mark (`Cancel`), and the storm rain and charger loops.
- **Why:** If the event is missed, 14 parts and an emitter are stepped every frame for the session; a ring stays on the ground; rain plays over the results screen for up to 12 s.
- **Fix:** Give each its own end time; clear bombs, specials, marks and loops when the match phase leaves play.
- **Library page:** Library/Lessons/Give every freeze or lock its own end time

## client_gameplay#21 [Medium] R.ProjectileRenderer:725-753, 918-959
- **What:** Rocket and fireball fire, smoke, sparks and light ignore the quality tier and the camera distance. The ink part of the same blast obeys both.
- **Why:** Full-count particles and a light at any distance on Low.
- **Fix:** Pass the tier's count scale and max distance into `PlayExplosion` and the rocket emitters.
- **Library page:** Library/Lighting, VFX and audio/VFX Performance Budgets and Culling (section 6)

## client_gameplay#22 [Medium] R.ProjectileRenderer.ShotVfx:1430, 2096, 2191
- **What:** A new `NumberSequence` is built and written every frame for each live charger ribbon, muzzle streak and fading beam.
- **Why:** Steady garbage in the render step during fights.
- **Fix:** Build about 12 faded sequences once and pick one.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#23 [Medium] R.ProjectileRenderer:1004-1075, 637-672
- **What:** Raycast load has no tier and no distance limit: one cast per live round per fixed step (up to 160 rounds, several steps per frame when the frame rate drops), plus `HitTargets()` per step and one cast per laser.
- **Why:** Cast count goes up exactly when the phone is slow.
- **Fix:** Measure first. Then lower the round cap on Low and step far remote rounds at half rate.
- **Library page:** Library/Gameplay/Physics and vehicles/Projectiles and Ballistics (section 8)

## client_gameplay#24 [Medium] C.SubSpecialController:373-402
- **What:** While the bomb aim is held, every frame resolves the sub definition twice, predicts the arc, and does 4 `FindFirstChild`.
- **Why:** Runs for the whole hold on phones.
- **Fix:** Resolve once when the aim starts; recompute the arc only when the aim moved.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#25 [Medium] C.FXController.Particles:163-202
- **What:** One emitter bank per ink colour, oldest destroyed past `MaxBanks` (4 on Low). A team match already uses 5 colours. Eviction destroys the attachments with their live particles.
- **Why:** On Low every 5th colour evicts a bank: particles vanish mid-air and emitters are rebuilt. Constant in free-for-all.
- **Fix:** Raise Low `MaxBanks` to 6 or keep fixed colours out of the eviction.
- **Library page:** Library/Lighting, VFX and audio/VFX Performance Budgets and Culling (section 5)

## client_gameplay#26 [Medium] R.PaintRenderer.SurfaceCanvas:383-443
- **What:** `Flush` writes every dirty page in one frame and always starts at page 1.
- **Why:** The Library quotes Roblox docs that only one EditableImage refreshes per frame. After a snapshot the last page can wait 24 frames or more. The code and the Library disagree; not tested.
- **Fix:** Test on a phone. If true, flush one page per frame and rotate the start page.
- **Library page:** Library/Game design/2D games/EditableImage for Pixel Buffers and Procedural 2D (sections 1, 4.3)

## client_gameplay#27 [Medium] C.PaintController:309-313; C.PaintController.Replica:253-260
- **What:** Removing the map frees nothing on the client. Paint pages (18 MB at Medium, 36 MB at High) and references to the destroyed map parts stay until the server's next snapshot.
- **Why:** Memory held between matches on phones.
- **Fix:** When the bound map is removed, clear the grid and mark the replica not ready.
- **Library page:** Library/Performance and debugging/Hunting Memory Leaks Step by Step

## client_gameplay#28 [Medium] R.PaintRenderer.RendererCore:1757-1781; C.PaintController:131-132
- **What:** Every snapshot destroys all ink Textures and clears all pages before redrawing. PaintController also treats the renderer's own Textures as map changes, which can cause a full re-layout and an extra snapshot request at round start.
- **Why:** A mid-match hash mismatch makes all ink vanish and come back over many frames.
- **Fix:** Repaint faces in place on an unchanged layout; ignore non-BasePart descendants in `queueLayoutRefresh`.
- **Library page:** Skill nighty-roblox-performance (instance churn)

## client_gameplay#29 [Medium] R.PaintRenderer.SplatGenerator:974-1018, 1067-1069
- **What:** The splat sort cannot be interrupted and four rules run past the deadline, so the 1 to 2 ms budget is a target, not a cap. Each stamp also allocates about 5 KB of tables at about 200 stamps per second.
- **Why:** The code says a bomb's sort alone is about 1 ms on the dev machine; about 4 ms on a slow phone. About 1 MB of garbage per second (estimate).
- **Fix:** Measure with the DevBridge; make the sort resumable; pool the two tables.
- **Library page:** Library/Performance and debugging/Mobile and Low-End Optimization

## client_gameplay#30 [Medium] C.MapController.TurfRaster:565-586
- **What:** Every ink refresh loops over every pixel and redraws every active view in full. No dirty region.
- **Why:** About 3 to 6 full refreshes per second in a fight (240,000 pixels each on a 400 x 600 map).
- **Fix:** Have PaintController report the changed rows and refresh only those.
- **Library page:** Library/Game design/2D games/EditableImage for Pixel Buffers and Procedural 2D (section 2)

## client_gameplay#31 [Medium] C.MapController.MinimapView:57, 588-604
- **What:** The card-mode minimap has 12 dots for allies and enemies together.
- **Why:** In 10 v 10 up to 7 players are missing with no warning. Round mode is fine.
- **Fix:** Build dots on demand; draw allies first.
- **Library page:** none (bug)

## client_gameplay#32 [Medium] C.MapController.MapView:83-84, 540-551, 1229
- **What:** The tap target of a map pin shrinks with the screen and the crowd.
- **Why:** On an 844 x 390 phone with 10 pins it is about 39 x 44 px with 2 px gaps: a tap can send a Super Jump to the wrong teammate.
- **Fix:** A 44 px minimum on the hit button on touch.
- **Library page:** Skill nighty-roblox-ui-code ("Tap targets at least 44 px")

## client_gameplay#33 [Medium] C.MapController:292-321, 689-701, 1226-1317; C.MapController.MinimapView:919-941, 1077-1085
- **What:** The map step re-reads the same record data several times, walks the minimap's ancestors three times per frame, and creates a closure per frame.
- **Why:** Over 100 attribute reads and about 25 tables per step at 20 Hz, plus per-frame work all match.
- **Fix:** One read pass per step; cache on-screen state from signals.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#34 [Medium] C.InputController:472, 531-591; C.KeyBindsController:355; C.MobileController:1074-1076; C.MapController:1100-1110, 1641-1663; C.MovementController:356-371
- **What:** All input uses ContextActionService and UserInputService. There are no Input Action System instances. `MovementController` disables default controls through `PlayerModule:GetControls()`. The map reads `Gamepad1` and `ButtonA` directly and ignores `processed`.
- **Why:** Not a bug today. The Library says `GetControls()` is expected to break when Roblox's player scripts move to the Input Action System (planned early 2027). A player on Gamepad2 cannot move the map cursor. Gamepad and touch cannot be rebound.
- **Fix:** No change now. Plan the move context by context; add "MapPick" and "MapCursor" actions to InputController.
- **Library page:** Library/Platform features/Server Authority and Input Migration 2026; Library/UI and UX/Input - UserInputService and ContextActionService; skill nighty-roblox-input

## client_gameplay#35 [Medium] C.MovementController:981-986
- **What:** The F6 developer overlay has no Studio check and works in the live game (confirmed by reading the lines).
- **Why:** Any player can open the debug panel; while on, it formats a 30-value string every physics step.
- **Fix:** Gate the key behind `RunService:IsStudio()` or a tester flag.
- **Library page:** Library/Performance and debugging/Gated Tester Commands and Debug Panels

## client_gameplay#36 [Medium] C.MovementController:778-784, 926-928
- **What:** Jump presses made while there is no character are kept and used on the first step of the next life.
- **Why:** A player who taps jump on the death screen jumps the moment they spawn.
- **Fix:** Set `inputControllerJumps = 0` in `onCharacterAdded`.
- **Library page:** Skill nighty-roblox-characters (rebuild per-character state on respawn)

## client_gameplay#37 [Medium] C.SettingsController:59-70, 79-94; C.KeyBindsController:122-135
- **What:** A profile sync that the server sent before it handled a save still carries the old values, and the client applies them.
- **Why:** Dragging the UI Scale slider: the value jumps back until the next sync. Same for a rebound key.
- **Fix:** Ignore an incoming key while it differs from the last sent value, for a short time.
- **Library page:** Skill nighty-roblox-code-review (race conditions)

## client_gameplay#38 [Medium] C.RankedController.RankedPanel:72-86, 136-278
- **What:** The ranked panel is built with `Instance.new` at a fixed 360 x 470 px, with Gotham fonts, 34 px buttons and 13 px text. It is live: `UIController.Menus.Screens.Play:220` mounts it.
- **Why:** Taller than an 844 x 390 phone screen; buttons under the 44 px tap size.
- **Fix:** Design the panel in Nighty Design and keep only the data wiring.
- **Library page:** Skill nighty-roblox-ui-code; Library/Engine reference/Roblox Changes 2025-2026 (fonts)

## client_gameplay#39 [Medium] CVC:1022-1054; C.PaintController:61-79; C.InputController:285; C.CameraController:202-274; C.MapController:123, 211-212; C.FXController.QuestBurst:70
- **What:** Work runs when modules are required (objects built, a delayed rig warm-up started, another controller required), and CVC and WeaponController need each other, hidden with requires inside callbacks.
- **Why:** Breaks the project rules "nothing runs at require time" and "no circular requires". A renamed remote makes MapController fail at require and, with finding 11, stops the boot.
- **Fix:** Build these objects in `Init`; pass callbacks in from the owner.
- **Library page:** InkShot AI rules

## client_gameplay#40 [Low] CVC.TeamOutline:24-25; CVC.TeamOutline.Budget:3
- **What:** The Highlight budget assumes a limit of 31 (`MaxHighlights = 27`). The Library says the limit is 255 and that disabled Highlights count. Both sides reported; the Library can be out of date.
- **Why:** 
- **Fix:** Keep the budget; fix the comments.
- **Library page:** Library/Lighting, VFX and audio/Highlights and Selection Effects

## client_gameplay#41 [Low] CVC.Puppet:1375-1377
- **What:** One raycast per wall-swimming puppet every frame, before culling.
- **Why:** 
- **Fix:** Probe after the LOD decision.
- **Library page:** Library/Roblox docs/Performance and the MicroProfiler

## client_gameplay#42 [Low] CVC.Puppet:699-763
- **What:** Every weapon switch destroys and re-clones the held gun model.
- **Why:** 
- **Fix:** Keep 2 or 3 clones per puppet. Measure first.
- **Library page:** Library/Performance and debugging/Mobile and Low-End Optimization

## client_gameplay#43 [Low] CVC:228, 301, 306; CVC.InkColors:48-50
- **What:** Per-id tables (`flights`, `aims`, `heldOverrides`) and one connection per colour value are never cleared. Small growth.
- **Why:** 
- **Fix:** Clear on unbind.
- **Library page:** Library/Roblox docs/Cleaning up connections

## client_gameplay#44 [Low] CVC:1184, 1302; CVC.FpsViewModel:1268; R.ProjectileRenderer:1165-1168, 530-548
- **What:** No finite check before `BulkMoveTo`, `PivotTo`, joint writes, `Spawn` and `PlayBeam`. No NaN source found.
- **Why:** 
- **Fix:** Reject non-finite input.
- **Library page:** Library/Lessons/Clamp dt and guard every CFrame write

## client_gameplay#45 [Low] CVC.AvatarKid:460; C.PaintController.MapAck:90
- **What:** Weak-keyed tables keyed by an Instance. Work today by luck of other references.
- **Why:** 
- **Fix:** Use normal tables and clear entries.
- **Library page:** Library/Lessons/Weak tables lose Instance keys

## client_gameplay#46 [Low] CVC.Puppet:1496-1506; R.ProjectileRenderer.ShotVfx:2055-2059
- **What:** Pose LOD and trail expiry count frames, not time.
- **Why:** 
- **Fix:** Count seconds.
- **Library page:** Library/Performance and debugging/Mobile and Low-End Optimization

## client_gameplay#47 [Low] CVC.FpsViewModel:559-569, 601-607; C.FXController.ScreenFx:189-195
- **What:** A missing rig template is looked up every frame; rigs and post effects are parented under `CurrentCamera` and die if the camera is replaced.
- **Why:** 
- **Fix:** Remember the failure; parent to a folder or Lighting.
- **Library page:** Library/Bug symptoms

## client_gameplay#48 [Low] CVC:260; R.ProjectileRenderer:280-314; C.FXController:2245-2252
- **What:** Hidden dependencies not listed in `Dependencies` (see Systems/Client gameplay/Client boot and start order). A failed lookup in ProjectileRenderer silently gives the Medium tier.
- **Why:** 
- **Fix:** List them, or log once on failure.
- **Library page:** InkShot AI rules

## client_gameplay#49 [Low] C.CameraController:378-383, 920-934; C.CameraController.FirstPerson:78-90; C.InputController.InputProcessor:666; C.WeaponController:444-493, 1237-1262; C.WeaponController.ShotRecoil:26-31; C.MovementController:209-283; C.MobileController:373-442, 504-510; C.FXController.QuestBurst:544-592; R.PaintRenderer.RendererCore:348-365; R.PaintRenderer:189-194; C.MapController.MapView:1233-1342
- **What:** Smaller per-frame or per-shot allocations, `pcall` guards and name lookups. The touch step also runs on PC and console.
- **Why:** 
- **Fix:** Cache and reuse; skip the touch layout when the device is not Touch.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations

## client_gameplay#50 [Low] C.CameraController:462-470
- **What:** Velocity of an anchored subject divides by the clamped dt, so it reads up to 5 times too high after a hitch.
- **Why:** 
- **Fix:** Use the raw frame time for that division.
- **Library page:** Library/Lessons/Clamp dt and guard every CFrame write

## client_gameplay#51 [Low] C.InputController.InputProcessor:828-844; C.CameraController:537-548
- **What:** A PC player with a pad plugged in can keep pad aim assist while making slow mouse moves under 2 pixels per frame.
- **Why:** 
- **Fix:** Give strength 0 on any frame whose look came from the mouse.
- **Library page:** Library/UI and UX/Player QoL/Aim Assist and Generous Hitboxes

## client_gameplay#52 [Low] C.KeyBindsController:91-105, 335-352; C.SettingsController:34-35, 59-77
- **What:** Saves are lost if the player leaves inside the 1 s window; `heldMouse` is not cleared on focus loss; the settings save is a throttle that sends all 45 fields each second while dragging.
- **Why:** 
- **Fix:** Flush on panel close; send only changed keys.
- **Library page:** Library/UI and UX/Accessibility/Input Remapping and One-Handed Play

## client_gameplay#53 [Low] C.MatchTripController:1150-1155, 442, 572-575
- **What:** `RenderStepped` runs every frame for the whole session, lobby included; a failing step logs every frame; ROUND / GO text uses `TextSize` above the 100 cap on large screens.
- **Why:** 
- **Fix:** Connect only while something is showing; animate a UIScale.
- **Library page:** Library/Roblox docs/Avoiding per-frame allocations; skill nighty-roblox-ui-code

## client_gameplay#54 [Low] C.DisplaySettingsController.UiScaler:161-183
- **What:** The UI Scale setting adds a second `UIScale` to each widget. The Library says never two on one object; the code explains why it does. Not tested.
- **Why:** 
- **Fix:** Check on a phone at 0.8 and 1.2.
- **Library page:** Skill nighty-roblox-ui-code

## client_gameplay#55 [Low] C.LoadingController:208-227
- **What:** `pollPictures` uses `loading` with no nil check after `Finish`. Not reachable today.
- **Why:** 
- **Fix:** Read into a local each turn.
- **Library page:** Skill nighty-roblox-code-review (deferred events)

## client_gameplay#56 [Low] C.MatchTripController:188-193
- **What:** "Lobby runs here" is detected by asking ContextActionService whether "Inkwave.Lobby" is bound. Breaks if input moves to Input Actions.
- **Why:** 
- **Fix:** Ask LobbyController directly.
- **Library page:** Skill nighty-roblox-input

## client_gameplay#57 [Low] C.AudioController.VoiceAllocator:104-141; C.AudioController:540-577
- **What:** Voice stealing is oldest-first with no priority; 48 voices on every device. The Library suggests about 16 on touch and never stealing the player's own hurt sound.
- **Why:** 
- **Fix:** A "do not steal" flag for 2D voices.
- **Library page:** Library/Lighting, VFX and audio/Combat Sound Design and Feedback

## client_gameplay#58 [Low] C.FXController:1357-1385, 1630-1654
- **What:** A stolen loop leaves a dead handle: a third charger's loop cuts the first, which stays silent.
- **Why:** 
- **Fix:** Check `handle:IsPlaying()` and restart.
- **Library page:** Library/Lighting, VFX and audio/Sound Design Pitfalls - Reused Ids Onsets and Layered Loops

## client_gameplay#59 [Low] C.AudioController:412-425, 469-489, 1368-1379
- **What:** Positional one-shots are re-parented twice per play; every sample (music too) is preloaded at start.
- **Why:** 
- **Fix:** Leave the Sound in place; preload combat sounds first.
- **Library page:** Skill nighty-roblox-audio

## client_gameplay#60 [Low] C.FXController:1854-1886, 2366-2379, 2483-2495
- **What:** Raw dt into wake and glow accumulators; `PlayerGui` looked up once with no wait; the Combatants folder watcher disconnects after the first folder.
- **Why:** 
- **Fix:** Clamp; wait with a timeout; keep the watcher.
- **Library page:** Library/Lessons/Clamp dt and guard every CFrame write

## client_gameplay#61 [Low] R.ProjectileRenderer:551-584, 1106-1110, 1485-1503; R.ProjectileRenderer.ShotVfx:913-965, 1023-1031
- **What:** Laser parts are not pooled; `Alive` can be overwritten by a callback; `Stop` leaves pools with dead instances; cap scans; far impacts spawn globs.
- **Why:** 
- **Fix:** Small pool; `Alive and step()`; clear pools.
- **Library page:** Library/Lighting, VFX and audio/VFX Performance Budgets and Culling

## client_gameplay#62 [Low] C.SubSpecialController.BombVisuals:331, 432, 489-497; C.SubSpecialController.SpecialVisuals:198, 308-318
- **What:** Hard-coded "Combatants" name; a double size write; per-part CFrame writes; the Tempest cloud ignores the tier.
- **Why:** 
- **Fix:** Use the key; `BulkMoveTo`; scale the rain rate.
- **Library page:** Library/Lighting, VFX and audio/VFX Performance Budgets and Culling

## client_gameplay#63 [Low] C.BaseFieldController:133-146; C.PaintController:324-335; C.WeaponController:2406-2412; C.CharacterController:116-127
- **What:** Forever polls: 0.5 s base field apply, the paint retry loop, a 1 Hz exclusion refresh, a per-frame wait for the rig.
- **Why:** 
- **Fix:** React to signals.
- **Library page:** Skill nighty-roblox-performance (event-driven)

## client_gameplay#64 [Low] C.CharacterController:89-95; C.WeaponController.AdminTuning:160-166
- **What:** `WaitForChild` with no timeout on the combatant record.
- **Why:** 
- **Fix:** Timeout, warn, retry.
- **Library page:** Skill nighty-roblox-code-review (infinite yields)

## client_gameplay#65 [Low] R.PaintRenderer.PaintRenderScheduler:279-297; R.PaintRenderer.RendererCore:754-791, 1547-1590; R.PaintRenderer.SplatGenerator:287, 428, 1066
- **What:** Blocked urgent jobs rescanned (quadratic); diagnostics rings run in live games; an expired prediction copies a whole face; a config value hard-coded three times; no `--!native` on the per-texel modules.
- **Why:** 
- **Fix:** Cap the scan; gate diagnostics; try `--!native` and measure.
- **Library page:** Library/Game design/2D games/EditableImage for Pixel Buffers and Procedural 2D

## client_gameplay#66 [Low] C.PaintController:105, 303-313; C.PaintController.Replica:126-129
- **What:** `FindFirstChild("ActiveMap")` can pick the old map during a swap; the join snapshot is requested once with no retry. Depends on the server.
- **Why:** 
- **Fix:** Register the bound map; retry while not ready.
- **Library page:** Skill nighty-roblox-networking

## client_gameplay#67 [Low] C.MapController.TurfRaster:211-220, 549-552; C.MapController:493-497; C.MapController.MapCursor:55-63; C.MapController.MapView:742-750
- **What:** A one-frame hitch at match start (3 full-image loops); an unseen full-size tactical EditableImage in diorama mode; the pad cursor uses raw dt; pin buttons can sit under the Roblox top bar.
- **Why:** 
- **Fix:** Slice the fills; create the view on demand; clamp; set `ScreenInsets`.
- **Library page:** Library/Game design/2D games/EditableImage for Pixel Buffers and Procedural 2D; skill nighty-roblox-ui-code

## client_gameplay#68 [Low] C.MapController:1464
- **What:** Swimming enemies are hidden from the minimap by the client only; their data is still replicated. Note for the server audit.
- **Why:** 
- **Fix:** Nothing on the client.
- **Library page:** Library/UI and UX/Minimap and World Map UI - Projection, Rotation and Fog of War

## client_gameplay#69 [Low] C.RankedController.RankedPanel; C.MovementController.DebugOverlay:52; C.MatchTripController:361, 1150; C.DisplaySettingsController.FpsCounter:96; C.MapController.MinimapView:1263; C.MapController.MapView:745
- **What:** Superseded APIs: `Enum.Font.Gotham*` and `Enum.Font.Code`, `IgnoreGuiInset`, `RunService.RenderStepped`. No `wait`, `spawn`, `delay`, `Humanoid:LoadAnimation`, body movers or old raycasts anywhere in this part.
- **Why:** 
- **Fix:** `FontFace`, `ScreenInsets`, `PreRender` when next touched.
- **Library page:** Library/Engine reference/Deprecated APIs

## client_gameplay#70 [Low] all 117 scripts
- **What:** Line 2 is the start of a `--[[` block (Puppet and AvatarKid have `--!native` on line 2), not a one-line `--` job comment. Line 1 is `--!strict` everywhere. Controllers use `Init` / `Start` with capitals.
- **Why:** 
- **Fix:** Decide whether the block comment counts; update the rule or the scripts.
- **Library page:** InkShot AI rules

## client_gameplay#71 [Low] C.WeaponController (2,559 lines), C.FXController (2,544), CVC (2,163), R.PaintRenderer.RendererCore (2,154), R.ProjectileRenderer.ShotVfx (2,446), C.MapController (1,756), C.MapController.MapView (1,935)
- **What:** Each holds several jobs. WeaponController and FXController comments say they hit Luau's local-variable limit. UI is built in code in RankedPanel, MatchTripFx, FpsCounter, the minimap and the classic map.
- **Why:** 
- **Fix:** Split when next touched.
- **Library page:** InkShot AI rules ("one job per ModuleScript"); skill nighty-roblox-ui-code
