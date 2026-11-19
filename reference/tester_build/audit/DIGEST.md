## BOTS: BOTS: fill, navigation, aim, tactics, difficulty, behaviour per mode and map (ServerScriptService.Server.Bots/*, Services.BotService)

- now: One fixed 30 Hz bot tick with a 4 ms CPU budget (BotService.lua:1025-1133, BotConfig.lua:113-129). Each bot's brain runs every 2nd tick, staggered across bots, and all bots share an A* budget of 900 expansions per tick, 300 of them guaranteed. Bots go through the same paths players use: WeaponService:SubmitFire, BombService:SubmitThrow, SpecialService:SubmitUse, SuperJumpService and MovementValidation (BotWeapon.lua:1-39, BotActions.lua:1-20, BotBody.lua:1-19).
- now: Rotation fill: each team is filled with bots up to RotationConfig.MinTeamSize. That is 5 per team, except TestingMap, which has 10, so 10v10 (RotationConfig.lua:72,86). Every rotation bot is spawned at BotConfig.DefaultDifficulty, which is "Fresh" (RotationService.lua:338-341). A human who deploys replaces a bot, and a dead bot is picked first (RotationRules.lua:116-137). Friends land on the same team (RotationRules.lua:80-104), and a leaver's slot is backfilled.
- now: The brain is a port of INKWAVE's. Perception: awareness range of 64/84/104 studs by difficulty, line-of-sight checks against map geometry and base-field panels, and players swimming submerged are hidden beyond 12 studs. UtilityAI ranks modes Retreat > Refill > Objective > Fight > Paint. AimModel uses a spring with wander error plus a first-look error, and fires on the actual aim ray. There are three difficulties: Chill, Fresh and Fierce (BotConfig.lua:70-110, Perception.lua, AimModel.lua, UtilityAI.lua).
- now: TDM and CTF use mode tactics (Tactics.lua, BotConfig.lua:445-501). Bots never pick goals near the enemy pad (CampRadius 40 in TDM, 20 in CTF), leave the enemy spawn zone after 3 s, never shoot spawn-protected players, roam toward the front line, hunt a target's last sighting and regroup with fighting teammates. In CTF they attack, escort, hunt the carrier, return their own flag and carry home, with 70% of bots attacking (UtilityAI.lua:213-262). Today's console shows several bot captures in one CTF round on TidewaterPlaza. Turf War keeps INKWAVE's paint AI.
- now: Squid and abilities: bots swim through own ink to travel, refill, retreat and close distance. They climb walls via climb edges (they ink the wall, then swim up it). They throw the Ink Grenade at 24-80 studs when they have 58+ ink, and use kit specials: Tidal Slam within 18 studs, Ink Tempest within 64. After 50% of respawns they super jump to the teammate nearest the action (BotBrain.lua:583-605, 941-1111; SubWeaponConfig.lua:127-133; SpecialConfig.lua:87,138).
- now: Navigation: a NavGrid is built per map from geometry and prebuilt for the rotation maps. TidewaterPlaza has 4,224 nodes, TestArena 1,692 and TestingMap 13,291. The grid keeps a Core and a WalkCore (the strongly connected parts the bot can reach and leave), A* is ink-aware, and the BotJumpMax map attribute raises the jump limit per map. Stuck recovery goes hop → skip a waypoint → full replan, plus idle and search rescue walks (BotBrain.lua:834-907, 1225-1249; reference/map_bots/CHANGES.md).
- now: Identity: bots get made-up Roblox-style usernames on purpose (BotIdentity.lua:3-6). They wear real Roblox avatars, and 40% of them wear the avatars of friends of the humans in the server, with that user's AvatarUserId used for HUD headshots (AvatarService.lua:16-38, AvatarConfig.lua:91). No client code checks Kind == "Bot" (a grep finds none outside the admin dashboard), so nothing in the UI marks a bot.
- now: Admin and diagnostics: `bots <perTeam>` (max 8) and `freezebots` exist. BotService:GetBotInfo / GetStats report mode, target, path, Counters and StuckSpots, and DevBridge has a BotStats command. Spec folders: Tests/Bots (BotLive, BotMatch, BotObjectives, BotWeapons, BotClimb, BotSpawnZoneLive), Perf/BotProgressLive and QA/BotSoak. On 2026-10-09 the Bots suite ran 114 passed / 0 failed in Edit mode.
- now: Measured on TestingMap with 20 bots in Studio: bot tick averages 3.4 ms, p95 is 4.5 ms, and 14% of ticks go over the 4 ms budget. There were 108 stuck hops in 90 s across all bots (reference/map_bots/CHANGES.md). Movement.Flight security reports against bots still show up: four in today's console, and 90 in one session on 2026-10-12.

- **BOTS-1** add P1 M: Bots can't be told apart from real players (made-up usernames, friends' avatars, friends' headshots)
  - This was decided on 2026-10-03 ("Bots must look like real players"). BotIdentity makes up realistic usernames such as Matt0860 or carlos; these are very likely real Roblox accounts. AvatarService dresses 40% of bots in the avatars of the humans' friends and sets AvatarUserId, so the death screen and HUD headshots can show a tester's friend's face as the killer. No client screen checks Kind == "Bot". For the closed test: (a) add a small BOT chip or robot glyph next to bot names on the roster/kill bar, the TAB leaderboard, the kill feed, the death-screen killer card and the results / top-5 line-up. The record attribute Kind already replicates (Keys.CombatantAttributes.Kind). (b) Set AvatarConfig.Friends.Share = 0 for the test build. (c) Show "playing with bots (difficulty)" on the lobby round card. This may also be a Roblox policy risk (bots posing as players and wearing real users' avatars). That is a guess; the owner should check the rules.
  - evidence: ServerScriptService.Server.Bots.BotIdentity:3-6; ServerScriptService.Server.Services.AvatarService:16-38; ReplicatedStorage.Shared.Config.AvatarConfig:91 (Share = 0.4); ServerScriptService.Server.Services.BotService:1199-1200; grep 'Kind == "Bot"' finds no client UI hits
  - testers: Testers will report bot behaviour as other players cheating, lagging or being AFK, or think a friend was in their game. That makes feedback unreliable and the team can't tell bot difficulty apart from human skill.
- **BOTS-2** polish P1 S: Rotation bots are always Fresh, with a near-instant first shot and 360° awareness: likely too sharp for first-time testers
  - Every rotation bot spawns at DefaultDifficulty "Fresh". Fresh Reaction is 0.32 × U(0.7, 1.3), minus a 0.2 s ReactionCredit, so the first allowed shot comes 0.02-0.22 s after the bot spots you. Fierce is effectively 0. Perception has no field-of-view check: a bot notices any enemy in line of sight within 84 studs, including one directly behind it, so flanking doesn't pay off. The aim spring (10 rad/s turn cap) is the only delay. An earlier session already noted "bots splat a walking player fast". Suggested changes: a RotationConfig.BotDifficulty knob, default Chill for the first test; a reaction floor (≥0.25 s on Fresh); and a rear-awareness rule, for example +0.35 s reaction for targets outside ±75° of the bot's facing, or no notice beyond ~20 studs from behind unless the target fires. This is a tuning finding, not measured with testers.
  - evidence: ServerScriptService.Server.Services.RotationService:340; ReplicatedStorage.Shared.Config.BotConfig:88-98,143-144; ServerScriptService.Server.Bots.AimModel:137-145; ServerScriptService.Server.Bots.Perception:85-101 (distance + submerge only, no facing); memory crosshair-redesign-plan.md line 24
  - testers: New players who get splatted by bots they never saw, from behind, read the game as unfair and quit before they learn movement or squid play.
- **BOTS-3** add P1 S: No way to change bot difficulty live during a test session
  - BotService:SetDifficulty exists, but nothing calls it. The admin `bots` command and the rotation both hard-code DefaultDifficulty. Add an admin command `botdifficulty <Chill|Fresh|Fierce>` that re-tunes every live bot (agent.Brain.Profile) and sets the difficulty the next spawns use. Add a 3-way switch on the admin dashboard's Match page so the host can adjust it mid-session based on how testers are doing.
  - evidence: ServerScriptService.Server.Services.BotService:1506-1514 (no callers per grep 'BotService:SetDifficulty'); ServerScriptService.Server.Services.AdminService.Commands.bots:99; ServerScriptService.Server.Services.RotationService:340
  - testers: Lets the team ease off when beginners get stomped, or raise the challenge for veterans, without republishing.
- **BOTS-4** fix P1 M: Bots wedge in mid-air and trigger Movement.Flight security reports (and lose position trust)
  - The server reports bots as "airborne 2.4-5.6 s, 5.5-8.6 studs up, no fall". The likely cause is bots caught on a rail, lip or ledge where they are neither grounded nor falling (a guess; the spots haven't been logged). Every report calls distrust(), so for DistrustSeconds the bot's position is ignored by consumers such as flag touches. Steps: add the feet position to the report (or to BotBrain.StuckSpots), collect the spots over a soak run, then fix the nav edges or map collision at those spots. In the meantime, treat a bot Flight report as a stuck signal (see BOTS-5).
  - evidence: Studio console 2026-10-18: '[Security] Medium Movement.Flight x1 from server: combatant 10: airborne 3.9s, 5.7 studs up, no fall' (also combatants 1, 5, 7; the human was 11); reference/live_audit_2026-10-12/FIXES.md:37 ('90 of them in an earlier session'); ServerScriptService.Server.Services.MovementValidationService.MovementValidator:1142-1157,1167-1170
  - testers: Bots hovering or stuck on geometry look broken and become free kills. In CTF a distrusted bot can't take or score the flag, which stalls rounds.
- **BOTS-5** add P1 S: No last-resort unstick for a bot that is physically wedged
  - Recovery stops at hop → skip a waypoint → replan, plus idle and search rescue walks. All of these steer the same body, so a bot that is caught (BOTS-4) or hop-looping at a corner stays there. TestingMap still logged 108 stuck hops in 90 s. Add a watchdog: if a living, active bot outside Fight mode has moved less than ~4 studs in ~8 s while asking to move, teleport it to the nearest WalkCore node with a small ink puff, or respawn it quietly. Count these as 'Unsticks' in GetStats and log the spot so the map can be fixed.
  - evidence: ServerScriptService.Server.Bots.BotBrain:834-907 (rescue walks), 1225-1249 (hop/skip/replan); reference/map_bots/CHANGES.md 'Stuck hops (all bots) 108 in 90 s'
  - testers: A visibly stuck or bouncing bot is the most common 'this game is broken' moment in a bot-filled playtest.
- **BOTS-6** fix P1 M: 10v10 bot load (TestingMap) has never been measured on a live server with humans
  - In Studio, 20 bots already average 3.4 ms (p95 4.5 ms) against the 4 ms bot budget, and 14% of ticks go over (optional work is then deferred, so bots react and path later). The server-wide cost of 20 bots' shots, paint, damage and character replication was never measured on a Roblox live server, and neither was client FPS on phones with 20 avatars in view. TestingMap is the biggest graph (13,291 nodes; full-map searches cost up to ~7,700 expansions). Before the test: run a live soak with 4 humans, one of them on a phone, and read AnalyticsService:GetServerHealth and BotStats. Fallback: set TestingMap MinTeamSize to 6-8, or use BrainEvery 3 above 14 bots.
  - evidence: reference/map_bots/CHANGES.md (Live check table, 'Not done' tick-budget note); ReplicatedStorage.Shared.Config.BotConfig:113-129; ReplicatedStorage.Shared.Config.RotationConfig:72
  - testers: Server hitches or phone frame drops in the 10v10 map would swamp every other piece of gameplay feedback.
- **BOTS-7** add P1 S: No bot or round telemetry to tune difficulty from the test
  - AnalyticsService only keeps events in memory, and there are no bot events. Add a round-end Track('Round.Bots', ...) with: difficulty, map/mode, kills and deaths of humans vs bots, each human's K/D against bots, bot stuck hops, unsticks, bot Flight reports, and bot tick avg/p95. Then export or print it so it can sit next to the testers' feedback forms.
  - evidence: ServerScriptService.Server.Services.AnalyticsService:1-23 (Track only, in-memory); grep 'AnalyticsService:Log' and no bot events; BotService:GetStats/GetBotInfo exist (BotService:1551-1648)
  - testers: Without numbers the team can't tell whether "too hard" came from one player or from everyone, or which map has stuck bots.
- **BOTS-8** polish P2 S: A live bot vanishes mid-fight when a human deploys and no bot is dead
  - RotationRules removes a dead bot first. If none is dead, it removes the newest living bot instantly, with no effect. A tester shooting that bot sees it disappear. Add a short ink 'poof' plus a sound at its position, or wait up to ~6 s for a bot that is out of combat or dead before removing one.
  - evidence: ServerScriptService.Server.Services.RotationService.RotationRules:116-137; ServerScriptService.Server.Services.BotService:1217-1224 (removeManaged: unregister at once)
  - testers: An enemy blinking out of existence looks like a bug or a teleport cheat.
- **BOTS-9** polish P2 S: Bots spray-paint the floor while roaming in TDM/CTF (constant gunfire, empty magazines)
  - The Paint branch runs in every mode, tactic modes included. Bots sweep-fire whenever the area 16 studs ahead is under 75% own ink. In a gun shooter this means near-constant gunfire noise across the map, bots reloading at bad moments, and bots shooting at nothing. Suggestion: in tactic modes, paint only to lay swim lanes toward the goal or when low on ink, and stay quiet otherwise. This is from reading the code (BotBrain.lua:1152-1179); not yet observed live.
  - evidence: ServerScriptService.Server.Bots.BotBrain:1152-1179; ReplicatedStorage.Shared.Config.BotConfig:232-235 (NeedPaintAhead 16, NeedPaintOwnBelow 0.75)
  - testers: Constant bot gunfire masks real threats' audio, and bots firing at the floor look dumb.
- **BOTS-10** polish P2 S: About 27% of bot shots skip the barrel-tip muzzle VFX
  - The muzzle shot rides the visible barrel for players. For bots, ~27% of shots fall back to the old chest-height muzzle splash, either because there is no barrel hint or because the barrel is beyond MaxGap 6. Undiagnosed. A possible cause (guess): bots don't face their aim while painting or strafing (FaceAim false), so the barrel is far from the gameplay origin.
  - evidence: memory muzzle-shot.md ('bots fall back ~27 % of shots ... undiagnosed'); ServerScriptService.Server.Bots.BotBrain:1268 (FaceAim only when fighting/firing)
  - testers: Shots that appear from a bot's chest instead of its gun make hits and misses harder to read.
- **BOTS-11** add P2 L: Bots never use jump pads; TestingMap's upper decks are a safe perch for humans
  - Bots don't plan routes over the JumpBoost pads, and the upper decks (y 152-183) are only reachable by pad. A human there can only be shot at from below. Bots fighting them snap their paths to the ground beside the deck, so this doesn't starve the A* budget, but it is cheese. Options: add launch edges for the pads to NavGrid, or have bots break line of sight from targets they can't reach and retreat.
  - evidence: reference/map_bots/CHANGES.md 'Not done' (pads); memory jump-pads.md ('Bots never launch', 'Bots don't route over the pads'); ServerScriptService.Server.Bots.Navigator:130-134
  - testers: Testers will find the perch and farm bots, which skews feedback on balance and fun.
- **BOTS-12** polish P2 S: Bot loadouts are a uniform pick of 4 primaries, with no composition rules
  - Bots draw InkAK, InkBurstRifle, InkShotgun or InkSniper uniformly at random, and get the default Pistol and Ink Grenade plus the kit special. One team can roll several snipers, which charge and stand still, while the other gets none. Bots never use the RPG or the abilities players pick in LoadoutSelect. Suggestion: weight the draw and cap snipers at 1-2 per team so testers meet every gun.
  - evidence: ReplicatedStorage.Shared.Config.BotConfig:585-590; ServerScriptService.Server.Services.BotService:1175-1195 (pickWeapon uniform)
  - testers: Lopsided bot teams make a round feel random and hide how each gun plays against people.
- **BOTS-13** fix P2 S: Admin `bots` command caps at 8 per team, but TestingMap's default is 10
  - The command's Max is 8, so an admin who changes the fill on TestingMap can't restore 10v10. The override also applies to every map, replacing the per-map MinTeamSize. Raise Max to 10 and add a 'clear override' option.
  - evidence: ServerScriptService.Server.Services.AdminService.Commands.bots:88 (Max = 8), 94-96; ReplicatedStorage.Shared.Config.RotationConfig:72
  - testers: Hosts adjusting bot counts during the session can't get back to the intended 10v10.
- **BOTS-14** polish P2 S: Bots respawn faster than humans who don't press RESPAWN NOW
  - Humans respawn automatically 5 s after the ready time unless they press RESPAWN NOW. Bots respawn at the ready time. A tester who doesn't notice the prompt is always 5 s behind. Make the prompt very visible in the tester build, or give bots the same grace.
  - evidence: memory bugfix-batch-2026-10-11.md:33 ('RespawnAt = ready + AutoGrace 5, for humans only; bots respawn at the ready time')
  - testers: Teams with more humans quietly lose tempo against bot-heavy teams.
- **BOTS-15** fix P2 M: Off-rotation modes (FFA, Duel, Gun Game) fall back to the Turf War paint AI
  - Tactics.ByMode only maps TeamDeathmatch and CaptureTheFlag. In other modes bots use INKWAVE's paint goals, and in free-for-all there is no enemy pad, so progress is 0.5 everywhere. That's harmless today because RotationConfig only runs TDM and CTF. If the owner adds another mode for testers, it needs a tactic profile first.
  - evidence: ReplicatedStorage.Shared.Config.BotConfig:446; ServerScriptService.Server.Bots.Tactics:58-71; ServerScriptService.Server.Services.BotService:816-818
  - testers: Bots wandering aimlessly in a newly enabled mode would make that mode look unfinished.

assets:
- UI | BOT chip / robot glyph on bot names | missing | P1 | when: Wherever a bot's name shows: roster/kill bar, TAB leaderboard, kill feed, death-screen killer card, results and top-5 line-up, nameplate | look: A small rounded pill in neutral grey or the team's ink with the word BOT or a robot glyph, sitting left of the name, the same height as the text
- UI | Admin bot controls (difficulty switch, count, freeze, unstick all) | partial | P1 | when: Admin dashboard Match page during a test session | look: A 3-way segmented switch (Chill / Fresh / Fierce) next to the existing bots-per-team stepper and Freeze toggle, plus an 'Unstick all' button
- UI | Round card note: playing with bots + difficulty | missing | P2 | when: Lobby SPAWN plate or round card before deploying; match intro | look: One line, e.g. "5v5 · bots fill empty slots · Difficulty: Chill"
- UI | Bot debug overlay (admin only) | missing | P2 | when: Admin toggle during a session | look: Small billboard above each bot showing mode (Paint/Fight/Objective/Refill/Retreat), target name and stuck counter, plus a thin path line to its goal
- VFX | Bot leave poof | missing | P2 | when: A living bot is removed because a human deployed or an admin lowered the fill | look: A quick team-ink splash burst with a few droplets and a 0.2 s squash of the puppet before it disappears
- SFX | Bot leave pop | missing | P2 | when: Same moment as the leave poof | look: Soft wet 'bloop', short and quieter than a splat so it doesn't read as a kill
- VFX | Unstick teleport puff | missing | P2 | when: The stuck watchdog (BOTS-5) moves a wedged bot | look: A small ink puff where the bot was and where it lands, reusing the super-jump landing splash at 40% size
- VFX | Bot muzzle shot on the visible barrel | partial | P2 | when: Every bot shot | look: Same rig as players: splat-flipbook flash, teardrop spikes, swirl ring and a short streak from the barrel tip
- VFX | Bot charger laser-sight telegraph | exists | P1 | when: A bot with the Ink Sniper charges | look: Team-ink laser line, 0.08-0.2 studs wide, refreshed every 0.5 s
- VFX | Bot grenade arc, beeps and danger ring | exists | P1 | when: A bot throws an Ink Grenade (24-80 studs, ink ≥58) | look: Grenade mesh with ink band, beeps every 0.3 → 0.1 s, a ground ring filling with the fuse, then the blast splat
- VFX | Bot spawn pop, super jump trail and landing marker, death goo burst, coin drop to the killer | exists | P1 | when: Bot spawns, super jumps after 50% of respawns, gets splatted | look: Shared player effects: spawn pop, ink-column landing marker and splash, two-tone goo burst, gold coin fountain for the killer
- SFX | Bot gunfire, footsteps, swim and squid sounds (positional) | exists | P1 | when: Any bot action within earshot | look: Shared remote cues: footsteps heard within 56-72 studs (max 3-4 sources), swim wake, shot sounds per weapon
- Model | Bot avatars | exists | P1 | when: Every bot from the round intro on (prebuilt looks) | look: Random real Roblox avatars, 40% of them the present humans' friends' looks; generated R15 or a mannequin as fallback
- Animation | Bot puppet locomotion, aim, squid, wall swim and dodge hop | exists | P1 | when: Always while a bot is alive | look: Same CharacterVisualController puppet as players: run cycle with gun, upper-body aim from WeaponService:SetAim, squid swim, wall swim, hop
- UI | Kill feed line when a bot fills or leaves a slot | missing | P2 | when: A bot backfills a leaver, or a human takes a bot's place | look: Grey system line, e.g. "BOT Matt0860 joined Team 1" or "LiamBorn replaced a bot"

questions:
- For the closed test, should bots be visibly labelled as bots (BOT chip on names, a 'playing with bots' note) and stop wearing testers' friends' avatars? This reverses the 2026-10-03 decision that bots must look like real players.
- Which difficulty should testers face first (Chill, Fresh or Fierce), and should bots be given a rear-awareness / reaction-floor handicap so being flanked or surprised feels fair?
- Keep TestingMap at 10v10 for the tester build, or drop it to 5v5 like the other maps until it has been measured on a live server?
- Should bots learn to use the jump pads on TestingMap, or should the pad-only upper decks be closed off or limited for the test?
- In TDM/CTF, should bots keep painting the floor the way Turf War bots do (swim lanes, more noise), or mostly hold fire until they see an enemy?
- Should bots get the same loadout variety players have (Pistol, RPG, abilities), with a cap on snipers per team, or stay on the four primaries?
- Should a human who deploys mid-round wait for a bot to die before taking its slot, or replace a living bot at once with a visible leave effect?


## MOVE: MOVE: movement, squid and swim form, jumping, jump pads, Super Jump, camera (third and first person), and input on PC, gamepad and touch

- now: Client movement is predicted and velocity-driven. MovementController (1208 lines) runs Shared.Movement.MovementCore on every PreSimulation and covers kid run/jump, squid dry/swim/wall-swim, ledge pops, the enemy-ink slow, hard landings, jump pads, slide and admin fly. States go to the server through RequestCharacterState with correction backoff. A free F6 debug overlay works in live games too (MovementController:115, 981-986).
- now: The INKWAVE numbers are ported (PlayerConfig:96-163): run 24, swim 47.2, dry squid 11.6, wall climb 30 studs/s, jump 33.6 and swim jump 37.6. The 2026-10-12 live fix steps slow frames in pieces, so movement keeps full speed below 24 fps (WorldConfig.MaxFrameDt 0.2, reference/live_fix_movement/CHANGES.md §4).
- now: Squid feedback already exists. VFX: form, dive and emerge splashes, swim wake rings and globs, wall wake, emerge drips, swim speed lines, the submerged tint and the enemy-ink HUD border (FXController:1200-1279, 1654-1684). SFX: SquidIn/Out, SwimSplash, Swim/Climb loops, Jump/Land, dry/ink/enemy footsteps and the EnemyInkSizzle loop (AudioConfig:211-222).
- now: CameraController is the INKWAVE third-person rig. It has a 15-ray collision probe with a shoulder slide, a Hor+ FOV setting (65-100), recoil, trauma shake, FOV kicks, a death cam and the Super Jump flight camera. First person is Studio-only (CameraConfig.FirstPerson.StudioOnly = true). Since 2026-10-18 the lobby uses the match camera with a free mouse.
- now: Input is defined in InputConfig. Keyboard: LMB fire, Shift squid, Space jump, G grenade, X special, R reload, RMB zoom, C/LCtrl slide, F melee, B emote, V inspect, M map (tap latch), 1-3 slots, Tab board, L lobby, K settings. Pad: RT fire, LT squid, A jump, B grenade, Y special, X reload, LB slide, RB slot cycle, L3 zoom toggle, R3 melee, View map, d-pad slots plus emote/inspect. Touch has 9 round buttons (TouchConfig:47-130) plus MAP, SETTINGS, INSPECT, EMOTE and BOARD. Only keyboard keys can be rebound (Shared.Input.KeyBinds).
- now: Server checks run in MovementValidationService and MovementValidator: speed, rise, teleport, hover/flight and ink-state checks, with teleport and sustained over-speed pull-backs and 3 s stall tolerance (live fix 2026-10-12). Jump pads, slides, Super Jump hand-back and admin powers each get their own allowance. Base forcefields fence players out of enemy bases, and flag-drop rules apply (ShouldDropCarried).
- now: SuperJumpService is server-authoritative: a 0.75 s vulnerable charge, then the arc flight, then the landing splat, with cancel rules. The map opens with a tap of M or View, pins 1-9 pick teammates and 0 is the base. Teleport VFX cover the launch, trail, ink-column landing marker and landing splash (memory teleport-vfx).
- now: Extra moves. Jump pads exist only on TestingMap (6 parts in Interactables.JumpBoost, 40-stud launch; bots never use them). Slide: a 0.45 s burst at 1.6x speed with a 1.6 s cooldown (SlideConfig). Quick melee F: 70 damage, Range 2.6, 0.25 s wind-up, 0.9 s cooldown (MeleeConfig).
- now: Comfort settings: FOV, Camera Shake 0-1 (it scales shake, the kill punch and speed lines), Toggle Squid, Toggle Aim, per-device sensitivity, Invert Y, and aim assist on pad/touch only (SettingsConfig, InkShotLayout:96-130). Roblox's own Reduce Motion is ignored game-wide on purpose (memory live-reduce-motion).

- **MOVE-1** add P0 M: New testers are never taught squid, swim, refill, jump, slide or Super Jump
  - In the live rotation flow the first-time tips never open. Menus runs in settings-only mode while RotationConfig.Enabled is true, and in that mode dispatchSettingsOnly ignores the ProfileLoaded/FirstTime event. The live HUD (GameplayHUDNew) has key caps only for Board, Melee, Emote, Menu, Reload and Map. There is no cap for Squid, Jump, Slide or Zoom. The 'hold squid to refill' hint was planned (PlayerConfig.Ink.SwimHintThreshold 25) but nothing reads that value. The Onboarding tip text is also stale: it says 'Hold {key} to open the map' and 'THROW A BOMB', and has nothing on slide, melee, reload, zoom or slots. Fix: show device-aware contextual prompts during a player's first matches, using Glyphs for the key names: 'Hold SHIFT / LT / SQUID to swim in your ink and refill' (on low ink or after the first shots), 'Swim up inked walls', 'C / LB to slide', 'M to Super Jump to a teammate'. Also refresh the Onboarding tips and make HOW TO PLAY reachable from the lobby.
  - evidence: UIController.Menus:303-325 (dispatchSettingsOnly ignores everything but Settings); Menus:825 (_settingsOnly defaults to RotationConfig.Enabled); RotationConfig:68 Enabled = true; a scan of StarterGui.UI.GameplayHUDScreen (Layout = GameplayHUDNew) found only Actions.ScoreboardKey/QuickMeleeKey/ReloadKey, Minimap.Keycap and KeyBar.BoardBtn/MeleeBtn/EmoteBtn/MenuBtn caps; PlayerConfig:36 SwimHintThreshold is referenced nowhere else (script_grep); Menus.Model.Onboarding:40-83
  - testers: Swimming in your own ink is the core mechanic. A first-time PC tester will never press Shift, so they run out of ink, cannot climb, and judge the game as a slow shooter.
- **MOVE-2** fix P1 M: Movement.Flight reports in a normal CTF round: possible false positive that drops the flag
  - The latest Studio CTF round on TidewaterPlaza logged 4 Medium Movement.Flight reports for bots, for example 'airborne 3.9s, 5.7 studs up, no fall'; others were 5.6 s at 5.5 studs and 3.2 s at 8.6 studs. A bot is only logged. A human in the same spot is distrusted for 2 s (no flag pickups or captures), and under the 2026-10-12 rules a Flight report also drops a carried flag. Find where these bots hover. Likely candidates (a guess): standing on geometry the walkable 9-ray probe rejects (steep or edge tops), or squid air pressed against a wall that the 'WallSwim' profile exemption misses. Then fix the probe or exemption and run Security/Playtest/NoFalsePositive with a human route on all 3 rotation maps.
  - evidence: Studio console, last playtest: '[Security] Medium Movement.Flight x1 from server: combatant 10: airborne 3.9s, 5.7 studs up, no fall' (also combatants 1, 5, 7); MovementValidator:1136-1160 (report + distrust); reference/live_fix_movement/CHANGES.md §2 (Movement.Flight sets DropUntil)
  - testers: A CTF carrier losing the flag for no visible reason feels like a bug or cheating, and is exactly what testers report.
- **MOVE-3** fix P1 S: Gamepad cannot open the scoreboard or leave to the lobby, and Start may also open the Roblox menu
  - The scoreboard is Tab only; the pad has no key (KeyHints FALLBACK gamepad ''), and ToggleBoard is wired only to the touch BOARD button. Lobby is L only, and the gamepad cannot click HUD rows during play. Start opens Settings, but the code itself notes the Roblox menu may open with it. Fix: give the pad a scoreboard (for example hold View = scoreboard, tap View = map) and add a Leave Match row to the Settings panel. Then check Start on real Xbox and PlayStation pads.
  - evidence: UIController.MatchHud.KeyHints:36-37 and :47 (Scoreboard/Board/Lobby Gamepad = ''); InputController:668 ToggleBoard callers are MobileController only (script_grep); HudKeycaps:93 'keyboard only: every pad button is taken'; LobbyController:2138-2144 'never toggle: the Roblox menu may open with it'
  - testers: Pad testers cannot check the score or leave a round without the Roblox menu.
- **MOVE-4** polish P1 S: Touch: holding SQUID and jumping need the same thumb, so swim jumps are lost
  - SQUID (-441,-95) and JUMP (-91,-95) are both in the right-hand cluster, 350 design units apart, and SQUID is a hold. To jump, the player releases SQUID and turns back into a kid at once, so there are no swim jumps (37.6) and no squid hops. Toggle Squid fixes this but defaults to off on every device. Options: default ToggleSquid ON for touch (a per-device default), or treat a JUMP within ~0.2 s of releasing SQUID as a squid jump.
  - evidence: TouchConfig:63-76 (Squid and Jump offsets, both Anchor (1,1)); SettingsConfig:37 ToggleSquid Default = false; Movement.SquidForm 'most recent press wins' (MovementController:256-273)
  - testers: Phone testers get a weaker, clumsier version of the core movement than PC and pad players.
- **MOVE-5** polish P1 S: Shift as squid can open the Windows Sticky Keys prompt mid-fight
  - Squid is LeftShift/RightShift and players tap it constantly (shoot, swim, shoot). On Windows, five Shift presses in a row opens the Sticky Keys dialog and takes focus away from the game. This is known Windows behaviour, not yet seen in this game. Mitigations: tell testers to turn off the shortcut, mention Toggle Squid in the CONTROLS hint, and consider a second default squid key (Q has been free since HudNew).
  - evidence: InputConfig:113-119 (Squid Keys LeftShift, RightShift); InputConfig:49-50 ('4 and Q are free'); KeyBinds:9 (Squid LeftShift / RightShift)
  - testers: Being thrown to the desktop in the middle of a fight is a session-ruining annoyance on the most common tester platform.
- **MOVE-6** polish P1 M: Slide has no sound, other players don't see it, there is no HUD cooldown, and refusals are silent
  - The slide plays speed lines and an ink kick only for the local player. There is no slide cue in AudioConfig. The skid pose is played only on the local puppet, so other players see someone glide upright. The live GameplayHUDNew has no Slide key cap, so the cooldown is invisible. A refused slide (still, squid, air, enemy ink, cooldown) gives no feedback. Also, RequestSlide is not in SecurityConfig Ignore.Allowed, so slides of an Ignored player are not granted. Fix: add a skid/whoosh SFX, a replicated slide attribute so remote puppets play 'Slide' (like MeleeAt), a slide cap with a cooldown fill, and a soft deny tick.
  - evidence: FXController:2403-2423 (PlayAction only for localId, no sound); reference/gameplay_new_live/slide/CHANGES.md follow-ups ('Pose for other players', 'Slide sound. None yet.', 'Ignored players'); GameplayHUDScreen has no Controls.SlideBtn (HudKeycaps:81 path missing); MovementController:1136-1139; SecurityConfig:282-291
  - testers: A new action with no sound and no visible cooldown feels broken, and opponents can't read it.
- **MOVE-7** polish P1 S: Quick melee reach is too short to land on moving targets, and its SFX is borrowed
  - Melee hits within Range 2.6 studs of the chest to the victim's hurtbox surface (about 0.65 m at 4 studs/m), after a 0.25 s wind-up. A running target covers 6 studs in that time, so swings mostly miss unless bodies touch. The swing sound reuses the roller whoosh (RollerFlick) and the hit reuses InkHitBody. My view (needs a tester playtest; notes say melee on a bot was never seen live): Range about 5-6 studs, a short forward lunge or magnet within ~8 studs, and a dedicated swing and thwack sound.
  - evidence: MeleeConfig:45-49 (Damage 70, Range 2.6, HalfAngle 60, WindUp 0.25), MeleeConfig:74-79 (Sounds Swing = RollerFlick); PlayerConfig:67 PushSeparation 2.58; memory gameplay-new-plan 'Not seen live: melee on a bot'
  - testers: F is advertised on the HUD key bar, so testers will try it and conclude it doesn't work.
- **MOVE-8** polish P1 S: Motion-comfort settings miss the swim, takeoff and flight FOV pulses
  - Camera Shake scales shake, the kill FOV punch and speed lines. The automatic FOV kicks are not scaled: swim speed (up to 7 kick units, about 5.6° vertical), takeoff and Super Jump flight. The landing dip and the slide camera dip are not scaled either. Roblox Reduce Motion is ignored by design. Fix: multiply output.AutoKick and the dips by the CameraShake value (or add a 'Reduce motion' toggle), and rename the row 'Camera Shake & Effects'.
  - evidence: CameraController:531 (fovKick damps toward output.AutoKick + widen, unscaled) vs :696-697 (only shake uses CameraShake); CameraConfig:134-139 (SwimKickMax 7, FlightKick 6, TakeoffKick 1.2); FXController:1673 (speed lines scaled)
  - testers: Fast swimming with FOV pumping is the most likely trigger of motion sickness, and turning Camera Shake to 0 doesn't stop it.
- **MOVE-9** add P1 S: Record movement pull-backs and flags per player so rubber-band reports can be checked
  - Pull-backs (teleport, sustained over-speed, base field), catch-up distrust and Flight reports appear only as server log lines and in an in-memory AnalyticsService. On live servers the team won't see them. Count them per player per match and attach the counts to the tester feedback or match report (for example 'pull-backs 3, last: Movement.Speed sustained'). Optionally show a short 'connection hiccup' toast when a pull-back happens, so testers can tell lag from a bug.
  - evidence: MovementValidationService:269-277 (pullBack is silent), :361-367 (reports go to SecurityService + Flagged only); ServerScriptService.Server.Services.AnalyticsService header 'Never gameplay-critical' (in-memory Track); memory live-audit-2026-10-12 (live logs need the owner's Creator Hub login)
  - testers: 'I got teleported back' is the movement complaint most likely to come in, and without data the team can't tell lag, a validator bug and a map problem apart.
- **MOVE-10** add P1 M: Do a real-device controls pass (phone, Xbox/PS pad, Windows and Mac) before testers
  - Touch and pad were only checked through overrides and specs. TouchLayout is checked by spec (25/0) against GameplayHUDNew, but no real phone or pad has played a round since GameplayNew and GameplayHUDNew. Write a checklist covering: every action on each device, squid toggle, swim jump, wall climb, slide, melee, the map with Super Jump pins (pad cursor for pins 4-9), d-pad hold vs tap (Emote vs Inspect), L3 zoom toggle, aim assist on pad, and touch button reach on a small phone.
  - evidence: memory gameplay-new-plan ('Not seen live: ... real touch / pad'); reference/gameplay_hud_new/build/lead/CHANGES.md (CrossPlatform/TouchLayout 25/0, spec only); InputConfig:28-30 (pins 4-9 pad cursor only)
  - testers: The test explicitly covers phone and gamepad; layout bugs there are invisible in Studio.
- **MOVE-11** polish P2 S: Jump pad launch has no feedback of its own
  - A 40-stud pad launch fires Jumped(false), so it plays the ordinary hop 'Jump' cue and no VFX. The only marker is the pad's Beam column. Add a launch boing/whoosh, an ink geyser burst and a light trail. Pads exist only on TestingMap, and bots never route over them.
  - evidence: MovementController:629-647 (tryPadLaunch -> Jumped:Fire(false)); FXController:1243-1249 (non-swim jump plays only 'Jump'); JumpPadConfig:7-10 (Beam = visual column only); ServerStorage.Maps.TestingMap.Interactables.JumpBoost (6 parts), no JumpPad tags elsewhere
  - testers: The launch feels like a physics glitch instead of a designed feature.
- **MOVE-12** polish P2 S: Camera close-ups: nothing fades your own character when the lens is pushed in
  - The boom can shrink to 1.8 studs (Boom.Min) against walls and during wall-swims. INKWAVE hid this with a see-through dither, which the port dropped, and nothing fades the local puppet when the camera is close. Ramp the local puppet's LocalTransparencyModifier when the boom is under about 5 studs. How often this shows up in play is a guess; check it on TestingMap's tight decks.
  - evidence: CameraConfig:33-35 (comment on INKWAVE's dither, MaxPastHard 0), CameraConfig:32 Boom.Min 1.8; no near-camera fade found (script_grep LocalTransparencyModifier: only first-person/form hiding)
  - testers: A screen full of your own body next to a wall reads as a camera bug.
- **MOVE-13** fix P2 S: Stale control labels and text
  - The CONTROLS row says 'Crouch / Slide' although there is no crouch. InkShotLayout.FALLBACK_BINDS still lists Special as 4 / Q (live: X). The Onboarding tips say hold M for the map (live: tap latches) and 'THROW A BOMB' (live: a grenade on G). LeftCtrl as the slide spare clashes with macOS, where Ctrl+click becomes a right click (zoom). Clean up the text and decide on the Mac spare key.
  - evidence: InkShotLayout:66 and :70; KeyBinds:274; Menus.Model.Onboarding:63-81; InputConfig:342
  - testers: Wrong key names make the controls page untrustworthy.

assets:
- UI | First-matches movement prompts (swim/refill, wall climb, slide, Super Jump) | missing | P0 | when: First 1-2 matches of a profile: on spawn, on ink below 25 %, near an inked wall, first time the map is opened | look: Small bottom-centre ink-blob card with the device glyph (SHIFT / LT / SQUID button) and one line, fades after the action is done
- UI | Squid / Jump / Slide key caps on the live HUD (with slide cooldown fill) | missing | P1 | when: Always in a match on keyboard and pad | look: Key caps in the GameplayHUDNew key bar style; the slide cap drains and refills over 1.6 s
- SFX | Slide skid / whoosh | missing | P1 | when: SlideChanged(true) for the local player and remote players | look: Short wet skid with a whoosh tail, about 0.4 s, on the Movement bus
- Animation | Slide skid pose on remote puppets | partial | P1 | when: Another player slides (needs a replicated SlideAt attribute) | look: The same low skid as the local pose (Crouch 1, Lean -0.12)
- VFX | Slide ink kick + speed-line burst | exists | P2 | when: Slide start | look: JumpSplash recipe at 0.8 scale in the player's ink, plus a 0.6 speed-line burst
- SFX | Quick melee swing and body/wall thwack | placeholder | P1 | when: F / R3 / MELEE swing; a hit on a body or a wall | look: A short gun-butt whoosh plus a heavy wet thump on hit (distinct from shot hits)
- VFX | Melee smack splat / miss spray | exists | P2 | when: Melee hit or miss | look: Body splat + 5 globs on a hit, 3 globs on a miss, a wall splat
- VFX | Squid form change / dive / emerge / ledge-pop splashes | exists | P2 | when: FormChanged, Dived, Emerged, LedgePopped (local and remote) | look: Lit ink-mesh globs, pale swirl rings, bubbles in team ink
- VFX | Swim wake + wall wake + swim speed lines + submerged tint | exists | P2 | when: Swimming or wall-swimming above 4 studs/s | look: Rings/globs on floor ink, teardrops on walls, white-ink streaks at screen edges, tinted screen
- SFX | Squid in/out, swim splash, swim loop, climb loop | exists | P2 | when: Form change, dive/emerge, swimming, wall climbing | look: Kerplunk / pacifier pop / water impact / underwater movement loop (climb = the swim loop at pitch 1.1)
- SFX | Jump, land, footsteps (dry/ink/enemy), enemy-ink sizzle loop | exists | P2 | when: Jumped/Landed/foot contacts; standing on enemy ink | look: Suction pop, foot stomp, wet steps, whipped-cream sizzle
- UI | Enemy-ink border on the HUD | exists | P2 | when: Standing in enemy ink (KidEnemyInk / SquidEnemyInk) | look: Gooey border in the enemy's ink with hit drips
- VFX | Jump pad launch geyser + light trail | missing | P2 | when: Pad launch (local and remote) | look: An upward ink geyser from the pad top in the jumper's ink, a short spiral trail for ~0.5 s
- SFX | Jump pad boing / launch whoosh | placeholder | P2 | when: Pad launch | look: Springy boing plus a rising whoosh, louder than the hop
- Model | Jump pad prop (readable pad with arrow/ring) | partial | P2 | when: Placed on maps with pads | look: A raised round pad with a glowing ring and up-arrow decal so testers know to step on it
- VFX | Super Jump launch, flight trail, landing marker, landing splash | exists | P2 | when: SuperJumpEvent Charge / Launch / Land | look: Ink column marker with rising teardrops, dotted goo arc, big landing splat ring
- SFX | Super Jump charge build-up | partial | P2 | when: The 0.75 s vulnerable charge | look: A rising charge loop that ends in the launch whoosh (today one 'Launch' whoosh plays at the charge)
- Animation | Super Jump charge pose / squid flight | exists | P2 | when: SuperJumpCharge and SuperJumpTravel states | look: Squid crouch while charging, flying squid along the arc
- UI | Touch controls (FIRE, SQUID, JUMP, BOMB, SPECIAL, RELOAD, ZOOM, MELEE, SLIDE + MAP/SETTINGS/INSPECT/EMOTE/BOARD) | exists | P1 | when: Touch device in a match | look: Round code-built buttons, right cluster, dynamic move stick on the left
- UI | Gamepad scoreboard / leave-match access | missing | P1 | when: Pad player wants the score or the lobby mid-match | look: A View-hold scoreboard and a LEAVE MATCH row in the pad-navigable Settings panel
- UI | Reduce motion / FOV-effects toggle | missing | P1 | when: Settings, GENERAL | look: Toggle that zeroes FOV kicks, camera dips and speed lines
- UI | Rubber-band / connection-hiccup toast | missing | P2 | when: The server pulls the local player back (teleport or sustained-speed correction) | look: Small grey 'Connection hiccup — position corrected' line for 2 s
- Other | Near-camera fade of the local character | missing | P2 | when: Camera boom under about 5 studs (walls, wall swim) | look: Local puppet fades to ~70 % transparent, back when the camera pulls out
- UI | F6 movement debug overlay | exists | P2 | when: F6 (any player, live included) | look: Monospace text panel with state, form, speed, ink, timers

questions:
- Touch: should Toggle Squid be ON by default on phones (or for everyone) so phone testers can swim-jump? Or should a quick SQUID release + JUMP count as a squid jump?
- Gamepad: which input should open the scoreboard (for example hold View = scoreboard, tap View = map), and is a LEAVE MATCH row in Settings acceptable for pad players?
- PC: keep Shift as the only default squid key despite Windows Sticky Keys, or add a second default (for example Q, which has been free since the GameplayHUDNew input change)?
- Motion comfort: honour Roblox's Reduce Motion for testers, or add our own 'Reduce motion' toggle (FOV pulses, camera dips, speed lines)? It is ignored game-wide today by your earlier decision.
- Quick melee: keep today's touching-distance reach (Range 2.6), or lengthen it to about 5-6 studs with a small lunge?
- Should the F6 movement debug overlay stay available to testers (useful for bug-report screenshots) or become Studio-only?
- Gamepad layout: keep LT = squid (Splatoon style) even though shooter players expect LT = aim, or offer an alternate pad preset?
- Jump pads exist only on TestingMap. Should TidewaterPlaza and TestArena get pads for the test, and should bots learn to use them?


## ABIL: ABIL: Abilities, specials and utility (X Special, G grenade, Z SOON, Quick Melee, Slide, Emotes, passives, cooldown rules)

- now: Ability row in the live HUD is X / G / Z (StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew:1128-1177, 1970-2095). X is the loadout Special (Tidal Slam or Ink Tempest). G is the Ink Grenade, or the Ink RPG, which has no cooldown and makes G select slot 3. Z is "Rain Cloud", shown as SOON: pressing it only shakes the slot and plays UiError. Each slot has a liquid cooldown fill, a per-second count, its key letter, a tier-coloured name, and a red shake when a press is refused.
- now: Special timing: SpecialConfig.Lock sets Seconds = 5 (lock after spawning) and UseSeconds = 10 (lock after a use) (ReplicatedStorage.Shared.Config.SpecialConfig:32-35). The gauge fills itself when the lock ends (ServerScriptService.Server.Services.SpecialService:667-678), for players and bots alike, so the Special is really just a 10 s cooldown. The input is X / pad Y / touch SPECIAL (InputConfig attribute HudNewInput = true). The server rejects early presses with "Locked".
- now: Tidal Slam: leap, hang, then a slam that deals 360 inside 12.8 studs (a one-shot at 200 HP) and 110-185 out to 20.8 studs. The user takes x0.25 damage during the leap and is invulnerable for 0.3 s after landing (SpecialConfig:41-88). Ink Tempest: a thrown canister becomes a cloud of radius 13.6 that lasts 6.5 s and deals 68 DPS (SpecialConfig:94-139). VFX: slam shockwave, cloud and rain (SubSpecialController.SpecialVisuals). SFX: PowerUp / Slam / Thunder / Rain library samples (AudioConfig:204-207).
- now: Grenade: costs 50 ink (half the tank) with a 10 s GrenadeCooldown (SubWeaponConfig:25, 71). Accepted throws write GrenadeLockedUntil, and early throws are rejected with "Cooldown" (BombService:587-590, 631-634). Hold G to aim with an arc preview and release to throw. It already has a model, ink band, trail, bounce splats, a danger ring that fills with the fuse, beeps and an explosion (BombVisuals).
- now: Quick Melee on F / R3 / touch MELEE: 70 damage (3 hits kill), reach 2.6 studs from chest to hurtbox, 60 deg cone, 0.25 s wind-up, 0.9 s cooldown, no ink (MeleeConfig:45-50). The server judges hits in WeaponService.Melee. Local feedback is a smack plus the RollerFlick / InkHitBody / InkHitWall sounds (WeaponController:1116-1187). It shows as "Quick Melee" in the kill feed.
- now: Slide on C / LB / touch SLIDE: 0.45 s burst at x1.6 run speed, 1.6 s cooldown, server speed grant (SlideConfig:43-51). Feedback is a speed-line burst and an ink kick at the feet. The slide pose shows only to the local player, there is no sound, and the HUDNew KeyBar has no hint for it (GameplayHUDNew:1201-1204 binds only Score / Melee / Emote / Menu; plan D14).
- now: Emote wheel on B / hold d-pad down / touch EMOTE: 6 emotes (Wave, Cheer, Dance, Point, Laugh, Salute; EmoteConfig:46-53), checked by EmoteService and drawn as a runtime native ScreenGui. While the player carries a CTF flag, B drops the flag instead (InputController.FlagCarry). The poses are first-guess values and there are no sounds.
- now: Passives: 21 weapon passives that unlock at 10 / 50 / 150 kills with a weapon, 2 equipped per weapon (ReplicatedStorage.Shared.Config.PassiveConfig:47-89). Their combat effects are live through Shared.Weapons.WeaponTuning and they are edited on the Weapons screen (LobbyController.Screens.WeaponsScreenV2:829). Nothing in the match shows which passives are active.
- now: Rollback switches are all ON: the Enabled attribute on MeleeConfig, SlideConfig, EmoteService and EmoteController, plus HudNewInput / GameplayNewInput on InputConfig. The cooldown lengths are config values (Lock.UseSeconds, GrenadeCooldown).

- **ABIL-1** fix P0 M: Do one live pass of every ability before testers (several have never run in a real round)
  - Run one 2-player Team Test plus one bot round, using real keys on PC and also on phone and gamepad. Things to check:
- the G grenade press and its 10 s cooldown, liquid fill and refusal;
- melee landing on a bot and on a player under real latency;
- a second client seeing an emote and having it stop;
- B dropping a carried flag;
- pad B closing the emote wheel without throwing a grenade;
- slide in a real round;
- RemoteFuzz in play for RequestMelee / RequestSlide / RequestEmote.
Record the results and fix what breaks.
  - evidence: The only live playtest of GameplayHUDNew says: "A G key press never reached the game ... so the grenade cooldown was checked in the specs only" (reference/gameplay_hud_new/build/lead/CHANGES.md, Live playtest).

Other unchecked items:
- "Not seen live: the melee hitting a bot ...; a second player seeing the emote" (reference/gameplay_new_live/CHANGES.md:172).
- "Live checks owed" lists in reference/gameplay_new_live/melee/CHANGES.md:186-206, emote/CHANGES.md:107-124 and gameplay_hud_new/build/input/CHANGES.md (B drop, X on map).
- The slide session says "No playtest was run".
  - testers: These are core buttons that every tester will press in the first minute, and their live paths have never been run. If one of them breaks it ruins the session, and the team learns about it from testers instead of ahead of time.
- **ABIL-2** fix P1 S: Ghost grenade: pressing G during the 10 s cooldown shows an arc, throws and the grenade vanishes
  - The client only checks ink. During the cooldown, holding G draws the full team-colour arc. Releasing it plays the throw pose and spawns a predicted grenade. The server refuses the throw ("Cooldown"), so the grenade flies for up to 1.2 s and then disappears with no explosion. The client also holds back 50 ink for 1.5 s (pendingSpend), so the next arc turns grey for no visible reason.

The same happens when throwing from the utility slot (slot 3 + Fire) and from the touch BOMB button.

Fix: in canAimBomb / throwBomb, read the record's GrenadeLockedUntil against GetServerTimeNow(). Show no arc, or a dim "cooling" arc, and treat a release as a refusal. The HUD already shakes the G slot.
  - evidence: SubSpecialController:191-200 (canAimBomb) and :226-270 (throwBomb) only check InkCost, and :266 calls bombs:SpawnPredicted.

BombService:587-590 rejects with "Cooldown".

BombVisuals:91 has PREDICTION_TIMEOUT = 1.2.

A grep for GrenadeLockedUntil on the client finds only MatchHud.Store and GameplayHUDNew, not SubSpecialController or MobileController.
  - testers: Testers will reasonably report "my grenade disappeared" or "the grenade doesn't explode". That is misleading feedback on a core button.
- **ABIL-3** polish P1 S: Special pacing: a one-shot Tidal Slam every ~11 s for every player and bot
  - Because the gauge fills itself when the lock ends, painting doesn't matter and the Special is a flat 10 s cooldown. Tidal Slam:
- kills outright inside 12.8 studs;
- takes x0.25 damage during the leap;
- is invulnerable for 0.3 s after landing.

Bots run the same rule. In 10v10 bot rounds, expect a slam or a storm somewhere roughly every second, and slam-spam deaths that testers can't counter.

Options:
- (A) a longer cooldown, e.g. 30-45 s;
- (B) the INKWAVE paint-charged gauge, keeping the lock as a minimum;
- (C) keep 10 s but cut the slam's kill radius or remove the armour.

Whichever is chosen, keep it to one or two config values so it can be tuned between test sessions.
  - evidence: SpecialConfig:32-35 (Seconds 5, UseSeconds 10) and :63-73 (ArmorMultiplier 0.25, InvulnerableAfter 0.3, KillRadius 12.8, DamageMax 360).

SpecialService:667-678 fills the gauge at lock end for every record.

reference/special_unlock/CHANGES.md: "8 of 9 bots became ready, and 8 used a special ... Expect specials far more often now".
  - testers: Balance is the main thing testers will judge. An unavoidable AoE one-shot this often will dominate their feedback and hide everything else.
- **ABIL-4** add P1 S: Slide makes no sound
  - Add a skid / wet-swoosh cue that plays when SlideChanged(true) fires, in FXController's inline slide handler, through AudioController so it lands on the Movement bus. A shorter variant could play when the slide ends.
  - evidence: reference/gameplay_new_live/slide/CHANGES.md follow-ups: "Slide sound. None yet."

MovementController has 0 AudioController calls.

AudioConfig.Cues (:160-288) has no slide cue.
  - testers: The test bar is that every action has clear audio feedback. A silent dash reads as a glitch or as lag.
- **ABIL-5** polish P1 S: Slide can't be discovered and fails silently
  - Nothing on the HUD mentions C / LB, by the D14 choice. TrySlide also refuses with no feedback when the player:
- is standing still (move input < 0.2);
- is in the air;
- is on enemy ink;
- pressed it within the last 1.6 s.

Add a Slide cap to the KeyBar (or to a controls card / tips line), plus a small refusal cue: a dim cap flash and UiError, or a one-time "Move + C to slide" tip.
  - evidence: GameplayHUDNew:1201-1204 binds only BoardBtn / MeleeBtn / EmoteBtn / MenuBtn, and the template's KeyBar has 4 buttons (Score TAB, Melee F, Emote B, Menu K).

reference/gameplay_hud_new/build/lead/CHANGES.md D14: "Reload / Slide / Inspect / Lobby keep working with no hint".

SlideConfig:47-51 sets the refusal rules, and MovementController:1137 records LastRefusal only for the DevBridge.
  - testers: Testers either never find slide, or they press C while standing still and report it as broken.
- **ABIL-6** add P1 M: No in-match explanation of what X and G do
  - The slots show only a name and an icon. One-line descriptions already exist for both specials and the grenade. Show them:
- when each slot first becomes ready in a session (a tip under the ability row: "X  Tidal Slam: leap into the air and slam down in a huge wave of ink");
- on hover or hold over a slot;
- on the respawn / equip screen.

Also say that the Special is on a 10 s cooldown.
  - evidence: Menus.Model.LoadoutModel:100-113 holds DESCRIPTIONS (TidalSlam, InkTempest, InkGrenade) but GameplayHUDNew doesn't use them. The ability slot only draws Names, Count and Key (GameplayHUDNew:2057-2084).
  - testers: A first-time tester has to understand what their big button does without reading a guide.
- **ABIL-7** polish P1 M: No telegraph for the specials: no slam landing marker, no Tempest danger zone
  - Enemies get no warning of where a Tidal Slam will land: the Rise and Hang phases draw only the pose. The Ink Tempest's damage column (radius 13.6, 68 DPS) has no ground ring, only rain.

Add two things in the thrower's team ink:
- a ground ring or reticle at the slam's projected landing spot during Rise / Hang, filling until impact;
- a soft translucent circle under the storm cloud that drifts with it.

The grenade already does this with its DangerRing, which can be reused.
  - evidence: SubSpecialController.SpecialVisuals header (:5-11) only mentions the Impact shockwave and the canister / cloud / rain. A scan for ring / marker / zone / Rise / Hang finds only the impact shockwave (:229-240).

FXController:1476-1507 handles only Activate, Slam, Cloud / Storm and End.

BombVisuals:225 shows the existing DangerRing pattern.
  - testers: Deaths testers can't read feel unfair, and "I died and didn't know why" will be the top complaint.
- **ABIL-8** polish P1 S: G slot looks ready even when there isn't enough ink to throw
  - The grenade needs 50 ink, but the G slot only shows the cooldown. With low ink, the arc turns grey while held, and on release the throw is cancelled with no sound or message.

Fix: dim the G icon and add an ink-drop / "LOW INK" badge whenever ink < InkCost. Play the LowInk cue (it already exists) on a refused release.
  - evidence: GameplayHUDNew stepAbilities (:1990-2003) reads only GrenadeLockedUntil.

SubWeaponConfig:71 has InkCost = 50.

SubSpecialController:234-237 only bumps LowInkReleases and plays ThrowCancel.

AudioConfig:232 already has a LowInk cue.
  - testers: "G did nothing" right after a fight is the most common grenade report, and the HUD says the grenade was ready.
- **ABIL-9** polish P1 S: Z "Rain Cloud SOON" is a dead key and clashes with Ink Tempest's rain-cloud icon
  - Z only shakes and plays the error sound. Its name and icon are a rain cloud, and Ink Tempest (on X) is also drawn as a rain cloud, while Tidal Slam uses a generic splash icon.

For testers, either:
- hide Z (plan D8 option C), or
- keep the slot but rename it to a different planned ability and give it a distinct icon.

Give Tidal Slam its own slam icon too.
  - evidence: Template Abilities attributes: Icon_InkTempest = rbxassetid://91607049072825 (the user's rain-cloud icon), Icon_RainCloud = rbxassetid://86076751100347, Icon_TidalSlam = rbxassetid://77976707559129 (splash).

GameplayHUDNew:121 has NAMES RainCloud = "Rain Cloud" and :923 sets Soon = key == "Z".

reference/weapon_ideas/PLAN.md:123: "Ink Tempest ... Thrown rain cloud".

reference/gameplay_hud_new/PLAN.md:370 D8 option C: "Z hidden until Ability 2".
  - testers: A slot that says SOON invites "what is this?" questions. Two cloud icons also make it unclear which button is the storm.
- **ABIL-10** polish P1 M: Quick Melee feel: short reach, an untuned swing, borrowed sounds, no cooldown readout
  - Reach is 2.6 studs from the chest to the target's hurtbox surface, with a 0.25 s wind-up. Against bots running at 24 studs/s it is likely to whiff often; this is a guess and should be checked by watching ABIL-1. The swing angles were set by numbers and never checked by eye.

The sounds are reused library cues: the RollerFlick whoosh for the swing and InkHitBody for the hit. There is no swing streak VFX, and the Melee keycap in the HUDNew KeyBar has no 0.9 s cooldown sweep. GameplayNew had one, but MatchHud doesn't pass Cooldowns to GameplayHUDNew.

To do:
- tune reach (e.g. 4 studs) and decide whether to add a small lunge;
- tune the pose by eye;
- add a white / ink swing arc;
- give the swing and hit dedicated thud / smack cues;
- wire Cooldowns into the KeyBar.
  - evidence: MeleeConfig:45-50 (Range 2.6, WindUp 0.25, Cooldown 0.9) and :74-79 (Sounds Swing = RollerFlick).

reference/gameplay_new_live/melee/CHANGES.md:205: "the swing's angles were chosen by numbers, not by eye".

MatchHud:860-866 creates GameplayHUDNew without Cooldowns, while :873-879 passes Cooldowns to GameplayNew.
  - testers: Melee is the first thing many testers try up close. If it whiffs and sounds generic, it feels broken.
- **ABIL-11** polish P1 S: Emote wheel refuses silently and has no sound
  - If the player picks an emote while moving, in the air, or within 1 s of the last one, the option still rings white and the wheel closes, but nothing plays. Opening while squid or splatted does nothing either.

The wheel has no open / hover / pick sounds. The mouse wheel still cycles guns while the wheel is open.

To do:
- on a refused pick, shake the option and show a "Stand still to emote" line;
- add UiOpen / UiClick / UiConfirm cues (they already exist in AudioConfig);
- sink the mouse wheel while the emote wheel is open.
  - evidence: EmoteController:590-595 marks the pick as "Picked", then on refusal only bumps stats.Refused. EmoteController and EmoteWheel have 0 AudioController / PlaySound calls (source scan).

reference/gameplay_new_live/emote/CHANGES.md Known limits: "The mouse wheel still cycles guns while the wheel is open".
  - testers: A tester presses B while running, picks Dance and nothing happens. That is a press with no result, exactly what the test bar rules out.
- **ABIL-12** polish P2 S: X slot looks ready while the Special is running; pressing it does nothing
  - The use lock only starts when the special ends, so during a slam or right after a Tempest throw the X slot shows a white, ready icon. Pressing X then sends nothing (SpecialReady is false) and gives no refusal shake.

Fix: show an "active" state (pulsing ring or drained fill) while SpecialService reports Active, or while SpecialReady is false and nothing is locked.
  - evidence: SpecialService:657 calls lockFrom(... "Use") only after finish.

GameplayHUDNew:1161 shakes only when ability.Locked.

SubSpecialController:312-314 returns silently when SpecialReady ~= true.
  - testers: A small one, but it is another case of a button that looks ready and does nothing.
- **ABIL-13** polish P2 S: Touch SPECIAL / BOMB buttons don't show the same cooldowns as the HUD
  - The touch SPECIAL ring fills from the paint charge (SpecialCharge / SpecialReady), not from the lock, so painting can light it during the 10 s lock and the tap is then refused. The touch BOMB button shows no grenade cooldown at all.

Fix: drive both buttons from SpecialLockedUntil / GrenadeLockedUntil, matching the X / G slots.
  - evidence: MobileController.TouchView:456 sets level = SpecialReady and 1 or SpecialCharge.

TouchConfig:85: "lit while the record's SpecialReady is true, filled by SpecialCharge".

MobileController never reads SpecialLockedUntil or GrenadeLockedUntil (script_grep).
  - testers: Phone testers get mixed signals between the ability row and their thumb buttons.
- **ABIL-14** add P2 M: Other players never see the slide pose
  - Only the local puppet plays "Slide", so to everyone else a sliding player runs at 38 studs/s with striding legs.

Fix: publish a SlideAt record attribute, the same way melee uses MeleeAt, and play it in CharacterVisualController.
  - evidence: reference/gameplay_new_live/slide/CHANGES.md: "Third person only for now. Other players don't see the pose yet (no replication)" and Follow-ups: "Pose for other players".
  - testers: In 2-player tests, opponents sliding with running legs looks like lag or a speed hack.
- **ABIL-15** add P2 S: No ready cue when the grenade cooldown ends
  - When the Special is ready it gets a sparkle, a glow and a chime. When the grenade's 10 s cooldown ends, the icon only stamps back in.

Add a soft ready tick on the UI bus, plus a short glint on the G slot.
  - evidence: FXController:923-926 plays the SpecialReady recipe + sound.

GameplayHUDNew:2013-2015 and :2083 only set ReadyAt and scale the icon.
  - testers: It lets players time their grenades without looking down at the HUD.
- **ABIL-16** polish P2 S: Passives are invisible in the match, and four of them were never checked live
  - Passive mods change reloads, magazines, fuses and blast radii in combat, but nothing in the match says which passives are active. The grenade, RPG, Burst Rifle and Sniper passives were never verified live.

The owner should decide whether testers get passives at all (WeaponTuning Enabled). If they do:
- add a small passive pip next to the held gun's name;
- confirm the grenade's ShortFuse / BigSplash match between client and server.
  - evidence: PassiveConfig:47-89 and EffectsEnabled = true at :49.

WeaponsScreenV2:829 is the only place passives are edited.

memory weapons-redesign-plan: "Still owed: live checks of the grenade, RPG, Burst Rifle and Sniper passives".
  - testers: Unexplained stat differences between testers make balance feedback noisy.
- **ABIL-17** add P2 M: Replace the placeholder special looks: Tempest canister and cloud, slam rise trail
  - Placeholders today:
- the Tempest canister is a plain Ball part;
- the cloud is Ball "Puff" parts in SmoothPlastic;
- the Tidal Slam rise has only a pose: no ink jet trail and no rising whoosh beyond the Activate cue.

Replace them with commSplats2 / pack meshes: a canister mesh with a team band, a soft cloud mesh with a dark underside, and an ink jet plus droplets during the rise.
  - evidence: SpecialVisuals:243 creates the canister with newPart(Enum.PartType.Ball, "TempestCanister"), and :163-165 builds the puffs from Ball parts in SmoothPlastic.

FXController:1476-1507 has no Rise or Hang branch.
  - testers: These are the most visible moments in a match, and placeholder shapes make the game feel unfinished.

assets:
- VFX | Special ready glow + sparkles | exists | P1 | when: SpecialReady turns true (the lock just ended) | look: The tank ink turns neon, the avatar glows, and rising specks plus a glint burst play in the team ink
- VFX | Tidal Slam rise ink jet | missing | P2 | when: SpecialEvent Rise / Hang | look: Team-ink jet and droplets trailing under the player as they leap, a swirl at the apex
- VFX | Tidal Slam landing marker | missing | P1 | when: Rise to Slam (visible to everyone) | look: A ground ring at the projected landing spot, blast radius 20.8 with an inner kill ring of 12.8, filling until impact, in the slammer's ink
- VFX | Tidal Slam impact shockwave | exists | P1 | when: SpecialEvent Slam / Impact | look: A flat swirl ring as wide as the blast, a ring of ink globs, an Explosion recipe at x1.3, and camera shake
- VFX | Ink Tempest canister in flight | placeholder | P2 | when: SpecialEvent Throw | look: A small team-banded canister mesh spinning, with an ink trail and drips
- VFX | Ink Tempest cloud + rain | partial | P1 | when: SpecialEvent Cloud until CloudEnd (6.5 s) | look: A team-tinted cumulus that grows and fades, teardrop rain, and small splats where the drops land
- VFX | Ink Tempest danger zone | missing | P1 | when: While the cloud is active | look: A soft translucent circle of radius 13.6 under the cloud in the owner's ink, drifting with it
- VFX | Grenade aim arc + landing ring | partial | P1 | when: Holding G / slot-3 Fire | look: Bead arc and landing ring in team ink, grey when ink is below 50. It should also hide or dim during the cooldown.
- VFX | Grenade flight, fuse and explosion | exists | P1 | when: BombEvent Thrown / Bounced / Exploded | look: Ivory grenade model with an ink band, ink trail, bounce splats, a danger ring filling with the fuse, a swell to x1.35, a big splat and shake
- VFX | Melee smack | exists | P1 | when: Melee strike (0.25 s after the press) | look: Body splat + 5 globs and an outline flash on the target; a wall splat; or a small spray on a miss
- VFX | Melee swing streak | missing | P2 | when: Melee press | look: A quick white / team-ink arc swept across the screen in front of the gun
- VFX | Slide burst + skid spray | partial | P2 | when: SlideChanged(true) and during the 0.45 s slide | look: Speed-line burst and an ink kick at the feet (exist); missing: a continuous low ink spray / skid trail behind the feet
- VFX | Emote flourishes | missing | P2 | when: Emote start (Cheer / Laugh / Dance) | look: Small team-ink confetti / bubble puffs over the head
- SFX | Special activate / slam / storm | placeholder | P1 | when: SpecialEvent Activate, Slam, Cloud, End | look: Rising whoosh (PowerUp), deep impact (Slam), thunder + rain loop (library samples)
- SFX | Tidal Slam airborne whoosh | missing | P2 | when: Rise to Slam | look: A rising, then falling, wind whoosh so nearby enemies hear the slam coming
- SFX | Special ready chime | exists | P1 | when: SpecialReady turns true | look: Sparkle / magic chime on the UI bus
- SFX | Grenade throw / beep / explode | placeholder | P1 | when: BombEvent | look: Whoosh throw, ticking beeps speeding up, wet explosion
- SFX | Grenade ready tick | missing | P2 | when: GrenadeLockedUntil passes | look: Soft click / pop on the UI bus
- SFX | Refused ability press | exists | P1 | when: X / G during cooldown, Z (SOON) | look: Wobble-board UiError
- SFX | Low-ink grenade refusal | missing | P1 | when: G released with ink below 50 | look: LowInk boink
- SFX | Melee swing / hit body / hit wall | placeholder | P1 | when: Melee press / strike | look: Today: reused roller whoosh + squish / wet slap. Wanted: a dedicated gun-butt swish and a meaty ink thud.
- SFX | Slide skid | missing | P1 | when: Slide start (and end) | look: Short wet skid / swoosh on the Movement bus
- SFX | Emote wheel UI sounds | missing | P2 | when: Wheel open, hover, pick, refused pick | look: UiOpen whoosh, UiHover tick, UiConfirm on pick, UiError on refusal
- Animation | Tidal Slam leap / slam poses | exists | P1 | when: SpecialEvent Rise / Slam | look: Crouch-leap, airborne tuck, and a downward slam pose
- Animation | Throw wind-up / throw / cancel | exists | P1 | when: Grenade aim and release, Tempest throw | look: Arm back while aiming, throw snap, cancel
- Animation | Quick Melee gun-butt swing | partial | P1 | when: Melee press (local), MeleeAt (remote) | look: Drawn back and up, snapped forward and down stock-first, 0.68 s, both camera views
- Animation | Slide skid pose | partial | P2 | when: SlideChanged | look: Crouched skid leaning back, legs stop striding; must also show on other players
- Animation | Six emote poses | partial | P2 | when: Emote attribute set | look: Wave, Cheer, Dance, Point, Laugh, Salute with ease in/out (a cancel snaps)
- UI | Ability slots X / G / Z | exists | P1 | when: Always in a match | look: Oversized icon, liquid cooldown fill with a wavy surface and bubbles, per-second count, key cap, tier name, refused shake
- UI | Z Ability 2 slot | placeholder | P1 | when: Always | look: Dim cloud icon with "SOON"
- UI | G slot low-ink state | missing | P1 | when: Ink below 50 | look: Dimmed icon plus an ink-drop / LOW INK badge
- UI | Ability tooltip / first-ready tip | missing | P1 | when: First time X / G is ready each session, or hover / hold | look: One line under the row: "X  Tidal Slam - leap and slam down in a huge wave of ink (10 s cooldown)"
- UI | Slide / Inspect key hints | missing | P1 | when: Always (keyboard + pad) | look: A 5th KeyBar cap "Slide C / LB" (and Inspect V), or a controls card
- UI | Melee / Slide cooldown sweeps on key caps | missing | P2 | when: After a melee / slide | look: A radial or bottom-up sweep on the cap for 0.9 s / 1.6 s
- UI | Emote wheel | partial | P2 | when: B / hold d-pad down / touch EMOTE | look: Native black six-option wheel with key caps, pop in, white ring on pick. Needs a refusal message.
- UI | Touch SPECIAL / BOMB / MELEE / SLIDE / EMOTE buttons | partial | P1 | when: Touch devices in a match | look: Round thumb buttons in the right cluster; SPECIAL and BOMB should show the same cooldowns as the HUD
- UI | Ability icons | partial | P1 | when: Ability slots, loadout, kill feed | look: Distinct white sketch icons: slam fist / wave for Tidal Slam, storm for Tempest, a new icon for Ability 2
- UI | Kill-feed pictograms for specials / melee | exists | P2 | when: A splat by a special or melee | look: TidalSlam, InkTempest, Melee pictograms; "Quick Melee" name
- UI | Active-passive pips | missing | P2 | when: In a match, next to the held gun's name | look: 1-2 small passive glyphs (reload, grip, ammo...) that show the passive name on hover
- Model | Ink Grenade | exists | P1 | when: Grenade in flight / in hand | look: Ivory arsenal grenade with a team ink band
- Model | Ink Tempest canister | placeholder | P2 | when: Tempest throw | look: A small ink canister / bulb with a team band
- Model | Ink Tempest cloud | partial | P2 | when: Cloud phase | look: A soft stylised cloud mesh, dark underside in team ink
- Model | Ability 2 (Z) item | missing | P2 | when: When Ability 2 ships | look: Depends on the chosen ability (e.g. Ink Dash: none; Patch Up: a heal canister)

questions:
- Special pacing for testers: keep the current flat 10 s cooldown (a one-shot Tidal Slam about every 11 s, bots included)? Or go back to a paint-charged gauge, or use a longer cooldown (e.g. 30-45 s)? Should bots use specials at the same rate as players?
- Z slot in the tester build: keep "Rain Cloud SOON", hide it (plan D8 option C), or ship a real Ability 2 now (e.g. Ink Dash or Patch Up from weapon_ideas)? If it stays, can it be renamed, since Ink Tempest is already a rain cloud?
- Plan D14 hid the Slide / Inspect / Reload hints. For testers, is it OK to add a Slide cap to the KeyBar, or a one-time controls card / tips line?
- Should passives be ON for testers (WeaponTuning Enabled), or OFF so everyone plays with the same numbers during balance feedback?
- Melee direction: keep the short gun-butt quick melee (2.6 studs, 3 hits)? Or give it RIVALS-style reach with a small lunge, or a 2-hit kill?
- Should the Ink Tempest damage zone and the Tidal Slam landing spot be shown to enemies (counterplay), or stay hidden for surprise?


## INK: INK: ink painting, turf coverage, own and enemy ink effects, paint rendering and its performance

- now: The server owns the paint. PaintService:Paint (ServerScriptService.Server.Services.PaintService:297-332) validates each splat, clips it out of enemy bases (clipForFields :273-287) and quantises it into a SplatRecord. It then rasterises the record into the shared TurfGrid (TurfGridService:175-181) and sends batches 20 times a second on a reliable channel, with a grid hash (Flush :353-380). Every reset or new map starts a new session: PaintReset plus a snapshot (onSessionChanged :190-196).
- now: The grid uses 1-stud cells on the faces of Block and Wedge parts tagged PaintSurface. Floor, Slope and Wall faces are registered; Ceiling faces are skipped. A face scores turf when its normal Y > 0.7, and walls can be swum on by default. Dead and void cells and fully buried faces are dropped (ReplicatedStorage.Shared.Paint.SurfaceMapping.Build:742-897; Config.PaintConfig). At runtime TidewaterPlaza registers 275 surfaces / 140,660 cells (console log).
- now: Each client keeps a replica of the grid (Client.Controllers.PaintController + Replica:262-335). It applies the same records with the same code, detects sequence gaps and hash mismatches and then re-requests a snapshot, retries the layout while the map streams in, and has a Studio DevBridge 'PaintState'. The last Studio session logged no hash mismatches.
- now: Paint is drawn by PaintRenderer (Client.Rendering.PaintRenderer + RendererCore, SplatGenerator, SurfaceCanvas, AtlasLayout, GridRebuild, DecalFallback). It writes to EditableImage atlas pages of 1024² (4 pages on High, 2 on Medium, 1 on Low; PaintVisualConfig:28-71), shown through one 'InkPaint' Texture per face. Splats are organic (rays, droplets, spatter, wall drips) with growth, wet-then-dry colour and a contact halo (High only). The local player's own ink is predicted, there is LOD and a backlog catch-up, plus a pooled-decal fallback and a colour-blind palette remap (InkPalette, setting ColorblindInks).
- now: Quality: 'Auto' picks Medium on touch-only devices and High on everything else (PaintRenderer.deviceQuality:77-82). The live audit confirmed EditableImage works live (reference/live_audit_2026-10-12/FINDINGS.md:78).
- now: Enemy ink: kid and squid speed is capped at 7.6 (run is 24), jumps are x0.72, and it deals 40 HP/s up to 80 HP per exposure but can never splat (Shared.Config.PlayerConfig:39-50). Feedback today is a sizzle audio loop (FeedbackMap.loopTargets:276, AudioConfig:222), the HUD EnemyInkBorder with HitInk goo (GameplayScreen:1140, 2957-2972) and StepEnemy footsteps.
- now: Every confirmed record plays an impact burst plus a sound: SplatSmall, InkHitWall or SplatBig (FXController:811-862). Squid dive, emerge and swim-wake ink VFX exist, and ink VFX colours are calibrated to the paint (memory vfx-color, squid-vfx).
- now: Bots route by ink: enemy ink costs extra and own ink is cheaper (Server.Bots.NavInk:129-143). They also use region stats (BotService:264).
- now: Turf coverage is only judged by TurfWarMode, frozen at time's up (TurfWarMode:224-246). The rotation runs only TeamDeathmatch and CaptureTheFlag, 600 s each, on TidewaterPlaza, TestArena and TestingMap (10v10) (Shared.Config.RotationConfig:69-78). Turf % is therefore never shown to testers. Turf points still feed the special gauge (SpecialService:1108) and the awards.
- now: Paint never fades. It is cleared only at round start (MatchMachine env.ResetPaint :1008/:2182) and by the admin commands clearink / fillink. Team palettes rotate every match (MatchConfig.RotateTeamPalettes = true, MatchMachine._paletteFor:3268-3274).

- **INK-1** fix P1 M: TestingMap ink is about 4x lower resolution, and its walls lose all ink on Low
  - TestingMap (the 10v10 map in rotation) has about 1,770 paintable faces and about 800k cells. The map budget is at most 900 faces and 300k cells. I ran AtlasLayout.pack's packing rules over the map's parts; the same estimate for TidewaterPlaza matches its live log exactly (275 surfaces, 140,660 cells). The density is shrunk to 0.242: floor ink lands at 1.58 texels/stud on High, 1.09 on Medium (the phone default) and 0.85 on Low. Tidewater gets 5.06, 2.97 and 1.80. On Low, about 1,416 wall faces fall under MinDensity 0.75 and are 'unplaced', so they are never drawn, while the server still paints them and players can still swim them. Fix options: trim paint faces (PaintFaces="Top" or NoPaint on faces nobody can reach, merge coplanar strips), give TestingMap its own page budget or more pages, or drop the map from the tester rotation.
  - evidence: AtlasLayout.tryPack:249-252 (density < MinDensity -> unplaced, not drawn); PaintVisualConfig:28-71 (4/2/1 pages); reference/new_map/PLAN.md:104 (budget 900 faces / 300k cells); RotationConfig:72 (TestingMap MinTeamSize 10); read-only execute_luau packing simulation on ServerStorage.Maps
  - testers: On the biggest, busiest map, ink looks like blurry blocks on phones, and on Low quality players swim up walls that show no ink. That reads as a bug and hides where you can move.
- **INK-2** fix P1 S: Ink can be covered by TestingMap's own textures and blends into its floor colours
  - SurfaceCanvas.CreateTexture never sets ZIndex, so InkPaint is ZIndex 1. TestingMap carries 1,893 nearly opaque Textures (rbxassetid://112929180509646, Transparency 0.1, ZIndex 1) on its paint surfaces, which leaves the draw order between the two undefined. The base colours are navy #003b5e (252 parts) and olive #a5ad10 (93 parts). The rotating palettes put Cobalt #2f5bff on navy and Lime #a6f01a / Lemon #f2e312 on olive, all low contrast. Fix: set InkPaint ZIndex above any map texture (one line), make paintable bases a light neutral (TeamConfig.NeutralColor #ced1d8), and check all 5 palettes on all 3 maps. Not verified in a playtest: which texture draws on top.
  - evidence: SurfaceCanvas.CreateTexture:185-193 (no ZIndex); execute_luau: TestingMap 1929 Textures (1893 on PaintSurface parts), colours Plastic 003b5e x252, a5ad10 x93; TeamConfig.Palettes:66-72
  - testers: If testers can't tell their ink from the floor or from enemy ink, they can't read the map, swim or avoid enemy ink.
- **INK-3** fix P1 M: Decal fallback hides most ink and never redraws existing paint
  - When EditableImages are refused (a tester place without Game Settings > Security > 'Allow Mesh / Image APIs', or a phone over its editable-memory budget), the renderer falls back to 320 pooled decal plates, recycled oldest first. Over a 600 s 10v10 round almost all ink then goes invisible while it still drives swimming, refill and enemy-ink slow. RebuildFromGrid returns early without a canvas, so a late joiner on the fallback sees no existing ink. If an upload fails mid-match, the renderer switches to the fallback without a rebuild and all visible paint is lost. Fix: (1) check the API setting on whatever place or universe the testers use; (2) on fallback, redraw from the grid with coarse per-face plates for the cells near the camera; (3) report the fallback (see INK-11).
  - evidence: PaintVisualConfig.Fallback.PoolSize = 320 (:208-218); RendererCore.RebuildFromGrid:1782-1785 (returns when canvas == nil); RendererCore.Step:1712-1716 (canvas.Failed -> SetSurfaces, no rebuild); RendererCore.buildLayout:534-540
  - testers: A tester on a low-memory phone, or in a misconfigured test place, would play on a map that looks unpainted while ink still slows and hurts them. That feels broken, and nobody would know why.
- **INK-4** add P1 M: No world VFX when someone stands in enemy ink
  - Standing in enemy ink only shows the local HUD border and plays a sizzle loop. Nothing in 3D shows at the feet, so you can't see that an enemy is stuck and burning in your ink, and the victim's own camera shows nothing on the character. Add an 'EnemyInkFeet' recipe: hissing bubbles and steam puffs plus small sticky splashes in the ENEMY ink colour around the feet. Play it local and remote while State is KidEnemyInk / SquidEnemyInk; FXController already receives remote State for footsteps. Add a one-shot 'stuck' cue on entry.
  - evidence: FeedbackMap.loopTargets:276 (audio only); GameplayScreen.onEnemyInk:2957-2972 (HUD only); script_grep 'Sizzle' finds no particle recipe
  - testers: The bar is clear visual feedback for every action. Enemy ink slowing and hurting you is a core rule that new players need to see, on themselves and on others.
- **INK-5** add P1 S: Tell players which ink colour is theirs (palettes change every match)
  - RotateTeamPalettes = true gives every round a new pair of colours (Tangerine/Cobalt, Bubblegum/Mint, Lemon/Grape, Aqua/Cherry, Lime/Magenta). HudCallouts.inkName exists, but only the specs call it, so nothing tells a new player 'your ink is LIME'. Add a 'YOUR INK: <NAME>' banner with a colour swatch at Intro/Go and on deploy, and a small persistent swatch on the ink tank or crosshair. Or lock one palette for the test (see questions).
  - evidence: MatchConfig:171 RotateTeamPalettes = true; MatchMachine._paletteFor:3268-3274; HudCallouts.inkName:436 (script_grep: no live caller)
  - testers: A first-time player can't tell friendly ink (swim and refill) from enemy ink (slow and damage), and the colours change every round.
- **INK-6** add P1 M: Stress-test paint at the tester configuration (10v10 TestingMap, 600 s, phone)
  - The renderer was tuned on TestArena with 16 combatants, where the queue backed up (the Lod comments). Nobody has measured a full 600 s round with 20 combatants on TestingMap's roughly 800k-cell grid on a phone at Medium. Run one with the PaintRenderer DevBridge (Stats, Latency, BeginMeasure/EndMeasure), PaintService:GetStats (ApplyMicros, BytesSent, SnapshotBytes) and the PaintController PaintState. Record FPS, PendingJobs, the record-to-canvas latency, the snapshot bytes for a late deploy, and server ms/frame. Set budgets and fix whatever breaks them.
  - evidence: PaintVisualConfig.Lod:173-191 ('16 combatants ... let the queue back up'); RotationConfig:72-77 (10v10, Duration 600); no measurement in reference/ for TestingMap paint
  - testers: Paint is the heaviest client system. Frame drops or ink lagging seconds behind shots on phones would wreck the session and the feedback.
- **INK-7** fix P2 S: TestingMap paint faces z-fight, and one cylinder can't be painted
  - MapValidator reports 23 geometry errors on TestingMap: overlapping parts whose tops or sides are coplanar, plus a Cylinder tagged PaintSurface. Both coplanar faces get their own InkPaint Texture, so the ink flickers. The cylinder is skipped ('unsupported PaintSurface shape'), so shots hitting it leave no ink. Fix the overlaps in the map builder and untag or replace the cylinder.
  - evidence: reference/map_bots/CHANGES.md:58-60; SurfaceMapping.Build:773-780 (unsupported shape skipped); execute_luau: TestingMap shapes Part/Cylinder=1
  - testers: Flickering ink and a pillar that won't take paint look like rendering bugs and draw noisy bug reports.
- **INK-8** fix P2 M: Late-deploy snapshot and map registration may stall on TestingMap
  - The snapshot is one run-length buffer sent on the reliable channel. On TestingMap's roughly 800k cells after minutes of 10v10 fighting, it could reach hundreds of KB (estimate, not measured). It goes to every human who deploys mid-round and after any hash-mismatch resync, and it delays that client's other reliable messages. Separately, every client registration of a map runs SurfaceMapping.Build on the main thread: 22.5 ms on the server for Tidewater's 140k cells, TestingMap has about 5.7x the cells, and phones are slower. Each registration also makes the renderer destroy and recreate its EditableImage pages. Measure both (part of INK-6). If they are large, split the snapshot into chunks and spread the registration over frames.
  - evidence: PaintCodec.EncodeSnapshot:441-470; PaintService.snapshotPayload:183-188; console '[TurfGridService] registered 275 surfaces ... (22.5 ms)'; PaintRenderer.syncSurfaces:122-137 -> RendererCore.SetSurfaces:570-596
  - testers: Testers deploy into running rounds all the time. A freeze or a delay on deploy, or a hitch at each map load, feels like lag.
- **INK-9** polish P2 S: Enemy-ink footsteps sound the same as own-ink footsteps
  - StepEnemy reuses the StepWet sample with pitch 0.85, so it is nearly the same sound as StepInk. Give enemy ink its own sticky squelch with a hiss, and make the step on entering enemy ink louder.
  - evidence: ReplicatedStorage.Shared.Config.AudioConfig:220-221
  - testers: Audio should tell you which ink you're standing in, especially when your eyes are on a fight.
- **INK-10** polish P2 S: Paint quality 'Auto' ignores the Roblox graphics level
  - On Auto, the paint picks High on any device with a keyboard and Medium on touch-only devices. The FX and shot VFX follow the player's Roblox graphics level. A low-end laptop therefore gets the heaviest paint tier (4 pages: 16 MB of images plus CPU mirrors), and a tablet with a keyboard gets High. Use FXController.Quality's tier for paint too.
  - evidence: PaintRenderer.deviceQuality:77-90; FXConfig:122 (Auto follows the Roblox graphics level); FXController.Quality
  - testers: It avoids frame drops on weak PCs and keeps paint detail consistent with the rest of the visuals.
- **INK-11** add P2 S: Paint health in tester telemetry
  - The paint diagnostics (Fallback, ImagesRefused, density scale, PendingJobs, replica Ready, HashMismatches, SnapshotRequests) are only reachable through Studio DevBridges. Add them to DiagnosticsController's ReportClientDiagnostics, next to FPS and GraphicsQuality, so live tester sessions show which devices fell back, desynced or backed up.
  - evidence: PaintRenderer.createDevBridge:272-341 and PaintController.createDevBridge:210-255 (Studio only); DiagnosticsController:6, 64-68 (Fps, Ping, GraphicsQuality only)
  - testers: When a tester says 'the ink didn't show' or 'I couldn't swim', the team can see why without reproducing it.
- **INK-12** polish P2 M: Fresh ink has no wet gloss or glint
  - Ink is a flat-lit Texture. 'Wet' only multiplies the colour by 0.9 after 4.5 s. PLAN §4.2 promised a short-lived glint on fresh ink, and nothing in the code does that. Add a cheap glint: a few sparkle particles or a short white flash at the centre of large fresh splats near the camera, plus a slightly brighter fresh tone on Medium.
  - evidence: PaintVisualConfig.Wet:123-126; PLAN.md §4.2 'Skipped or faked: wet gloss ... a short-lived glint'; script_grep 'Glint' shows no paint use
  - testers: Glossy fresh ink is what makes painting feel juicy, and it shows where the fight just happened.
- **INK-13** add P2 S: First-time hint for enemy ink
  - The first time a player enters enemy ink in a session, show a short call-out: 'Enemy ink slows and hurts you. Jump out or swim back to your colour.' The HUD already has a call-out system and the EnemyInkBorder trigger.
  - evidence: GameplayScreen.onEnemyInk:2957; PlayerConfig.EnemyInk:39-50 (slow + damage rules exist but are never explained)
  - testers: Testers who have never played Splatoon won't know why they suddenly crawl and lose HP.
- **INK-14** add P2 L: Optional ink decay for the 600 s TDM/CTF rounds
  - Paint persists for the whole 10-minute round, while Splatoon's Turf War lasts 3 minutes. By mid-round the map is saturated, and the losing side lives in enemy ink, constantly slowed and burned. Consider a slow decay of old cells back to neutral (server grid plus a renderer fade), or splats that fade after N seconds. This is also the IP plan's 'fading impact splats'. It needs an owner decision (see questions), plus grid and renderer work.
  - evidence: RotationConfig:76-77 (Duration 600); no fade anywhere in PaintConfig / TurfGrid / RendererCore; memory ip-risk-review (recommended fading splats)
  - testers: Long rounds that snowball into 'the whole map is enemy ink' are a common frustration in feedback.

assets:
- VFX | Ink paint on surfaces (splat textures) | exists | P0 | when: Every confirmed SplatRecord (shots, trails, rollers, bombs, specials, death bursts) | look: Organic team-colour blobs with rays, droplets, spatter, wall drips and growth; fresh ink dries to x0.9 colour after 4.5 s
- VFX | Paint impact burst (PaintImpact / PaintImpactBig) | exists | P0 | when: A shot or bomb splat lands near the camera | look: Ink globs and droplets bursting off the surface in the painter's ink, colour-matched to the paint
- SFX | Splat impacts (SplatSmall / InkHitWall / SplatBig) | exists | P0 | when: Impact-sized records on floors, walls; big splats from bombs and bursts | look: Wet splat (splat.wav), wet slap on walls, a heavy cake-splat for big ones
- VFX | Enemy-ink feet sizzle | missing | P1 | when: While a combatant's state is KidEnemyInk / SquidEnemyInk (local and remote) | look: Hissing bubbles and small steam puffs plus sticky splashes in the ENEMY ink colour at the feet, a faint ring ripple per step
- SFX | Enemy-ink sizzle loop | exists | P1 | when: Local player standing or swimming in enemy ink | look: Fizzing hiss loop (PSE 'Whip Cream 1')
- SFX | Enemy-ink footstep / entry squelch | placeholder | P2 | when: Each step on enemy ink; first contact with enemy ink | look: Sticky, tacky squelch with a short hiss, clearly different from the wet own-ink step
- SFX | Own-ink and dry footsteps | exists | P1 | when: Footsteps by ground relation | look: Wet slap on own ink, dry stomp on bare ground
- UI | Enemy-ink screen border + hit goo | exists | P1 | when: Local player on enemy ink / taking ink damage | look: Gooey screen-edge border in the enemy's ink with oozing drips
- UI | 'Your ink' colour banner + swatch | missing | P1 | when: Round Intro/Go, deploy into a running round, palette change | look: 'YOUR INK: LIME' splat banner in team ink with a small persistent swatch by the ink tank
- UI | First-time enemy-ink hint call-out | missing | P2 | when: First entry into enemy ink in a session | look: Short call-out: 'Enemy ink slows and hurts — jump out or swim in your colour'
- UI | Colour-blind inks setting | exists | P1 | when: Settings > Graphics | look: Remaps both teams to Sun (yellow) vs Sea (blue) everywhere ink is drawn
- VFX | Fresh-ink wet glint | missing | P2 | when: Large fresh splats near the camera, first ~1 s | look: A quick white specular sparkle or sheen sweep on the new ink, then it settles to the satin dry tone
- VFX | Floor ink contact halo | partial | P2 | when: Floor splats | look: Soft darker rim just outside the ink so it reads as a raised layer
- VFX | Wall drips | exists | P1 | when: Splats that really hit a wall | look: Meandering ink streams with a bulb at the head, creeping down over 1-3 s
- VFX | Squid dive / emerge / swim wake in ink | exists | P1 | when: Form change, dive into own ink, swimming | look: Ink globs, pale swirl rings and bubbles; wake rings and globs while swimming; teardrops on walls
- VFX | Post-emerge body drips | exists | P2 | when: Shortly after popping out of ink | look: Ink droplets falling off the character in own colour
- Model | Neutral paintable map surfaces (TestingMap) | partial | P1 | when: Always (map base under the ink) | look: Light, low-saturation grey/off-white paintable floors and walls so every palette pops; grid texture under the ink, never over it
- UI | Minimap ink layer | exists | P2 | when: Map / Super Jump view | look: Team ink drawn over the stage layout
- Animation | Stuck-in-enemy-ink trudge | missing | P2 | when: Kid walking on enemy ink | look: Heavier, high-knee trudge with feet lifting out of sticky ink

questions:
- Should Turf War (the paint-scoring mode with the turf % judge) be in the tester rotation? Today only TeamDeathmatch and CaptureTheFlag run, so turf % is never shown and painting only matters for swimming, refills and the special gauge. The IP plan also recommends removing Turf War.
- Keep TestingMap (10v10) in the tester rotation as it is? Its ink is about 4x blurrier than the other maps, and on Low quality its walls show no ink at all. The alternatives are a pass that trims its paintable faces first, or testing on TidewaterPlaza / TestArena only.
- Lock one ink pair for the closed test (e.g. Tangerine vs Cobalt, or always the colour-blind-safe Sun vs Sea) instead of rotating palettes every match?
- Paint persists for the whole 600 s round. Do you want ink to fade or decay over time in TDM/CTF? That would cut map saturation and match the IP plan's 'fading splats'.
- Are the enemy-ink numbers final for testers: speed 7.6 (vs 24 run), 40 HP/s, up to 80 HP per exposure, jump x0.72? Or soften them for newcomers in 10-minute rounds?
- For the closed test, keep the Splatoon-patented paint rules (colour underfoot changes movement, shots that both paint and damage, the victim splat burst)? Or start any of the IP-safe redesign decisions D1-D9 first?
- Which place or universe will testers use? If it isn't the current WIP universe, 'Allow Mesh / Image APIs' must be enabled there, or every tester gets the decal fallback with mostly invisible ink.


## MATCH: MATCH: match flow and game modes (rotation, lobby deploy, intro, spawn/respawn, objectives, round end, judging, results, rewards)

- now: The live flow is the server rotation (RotationConfig.Enabled = true). One round runs at a time: Team Deathmatch or Capture the Flag only, on TidewaterPlaza, TestArena or TestingMap. Bots fill teams to 5v5 (TestingMap: 10v10). Humans wait in the lobby and press SPAWN (RequestDeploy). They can join during Intro, Playing or FinalPhase, and each one replaces a bot. Friends are put on the same team. Evidence: ReplicatedStorage.Shared.Config.RotationConfig:67-88; ServerScriptService.Server.Services.RotationService.RotationMachine:1494-1586.
- now: Round timeline: Loading (at least 1 s; MapReady waits up to 6 s), Intro 4.2 s, Playing 600 s (TDM first to 100 team splats, CTF first to 10 captures), then sudden death of up to 60 s on a tie. After that come Ended 2.6 s and the Results show (20.35 s: MVP shot, then team bars, then the top-5 line-up with a +XP/+coins strip), then a 10 s map vote. Every human is then sent back to the lobby and the next round starts at once. Players vote on maps only; the mode alternates (PickMode avoids the previous one). Evidence: MatchConfig:87-94; RotationMachine:750-821, 867-908; MatchEndConfig:17-67.
- now: Queue, Party, Matchmaking, Ranked and custom lobbies are still in the code but dormant: they never find MatchService idle, and the old menus run in settings-only mode (LobbyController:25-28, RotationService:24-25). TurfWar, FreeForAll, GunGame and Duel modes exist with specs but cannot be reached. They are not in RotationConfig.Maps[].Modes, and an admin SetNextRound pin can only choose rotation candidates (RotationMachine:989-1021, 1061-1086).
- now: Spawn safety: team spawn pads, 1.6 s of SpawnProtected, and FallGuard put-backs (PlayerConfig:319-372). All 3 maps have base forcefields (TeamForcefields + BaseZone tags). Shots stop at the panels from both sides, enemies are fenced out, nobody takes damage inside their own zone, and enemy ink is clipped (BaseFieldConfig:55-123). Spawn camping is covered.
- now: Respawn: a 5 s countdown, then RESPAWN NOW. Humans who don't press it respawn automatically 5 s later; bots respawn at 5 s (PlayerConfig:332-345). The LoadoutSelect picker shows after every death, and the InkShot death screen is live.
- now: Leaving: Lobby [L] (keyboard L or a click on the HUD row) has a 5 s in-combat lock. A quitter is benched; redeploying in the same round keeps their stats, but a quitter who does not come back gets no results row and so no reward. A disconnect keeps a Left row. A leaver's slot is refilled by a bot within about 2 s (RotationService:150-167; MatchMachine:1846-1891, 2687-2728; RotationMachine:1419-1441).
- now: Rewards: ProgressionService pays a base reward (Win 1200 XP / 200 coins, Loss 500 / 80, Draw 50 %) scaled by the share of the round played (at least 10 % and 30 s). On top come 40 XP / 5 coins per splat, +3 per headshot, +5 per Dominating streak, +3 per assist and +20 per medal. These match what the HUD points feed shows (KillRewards). Players who used admin powers are skipped. Evidence: ProgressionService.Rewards:223-283; ProgressionConfig:64-132; Shared.Modes.KillRewards.
- now: How modes are explained: only the HUD top label (mode name plus "First to N!", GameplayScreen:654-664). ModeCatalog.Description is used only by the dormant menus. CTF has team call-outs ("Magenta Took Your Flag!") and SFX (GameplayHUDNew:127-131). The flag itself is a placeholder Neon pole and banner built on the server (ObjectiveService.FlagVisual:3-7). There are no objective markers.
- now: Gaps found: no AFK handling anywhere (no AFK/Idled code). No match telemetry is kept: AnalyticsService only holds events in memory, and nothing in the match flow calls Track. Game Settings Max Players is still 60 (Players.MaxPlayers read in Edit mode), while RotationConfig.MaxPlayers is 20.

- **MATCH-1** fix P0 S: Server size 60 vs rotation cap 20: tester 21+ is stuck in the lobby
  - Game Settings Max Players is still 60, but the rotation and the TDM/CTF modes cap a round at 20 combatants (RotationConfig.MaxPlayers = 20; mode MaxPlayers = 20). Once 20 humans are deployed, the next human's Deploy reaches MatchMachine.AddParticipant, which returns "Full". The lobby only shows "The round is full". There is no queue, no spectating and no move to another server, so they wait until someone leaves or the round ends, and then have to race for SPAWN. Fix: set Creator Hub > Places > WIP > Max Players = 20, so Roblox opens a new server for the 21st tester (it gets bots). This was owed since the 2026-10-12 live audit and is still not done.
  - evidence: execute_luau (Edit): Players.MaxPlayers=60 PreferredPlayers=60; ReplicatedStorage.Shared.Config.RotationConfig:87 (MaxPlayers = 20); ServerScriptService.Server.Modes.TeamDeathmatchMode:181; ServerScriptService.Server.Services.MatchService.MatchMachine:2337-2344, 2606-2608 ("Full"); StarterPlayer...LobbyController.LobbyFlow:111; reference/live_audit_2026-10-12/FIXES.md:22
  - testers: In a big closed test some testers could not get into any match at all, which ends their session.
- **MATCH-2** polish P1 S: Rounds are 10 minutes (+~45 s between rounds): too long for a tester session
  - RotationConfig.Modes sets TDM to 600 s / 100 team splats and CTF to 600 s / 10 captures, plus up to 60 s of sudden death. Between rounds come Ended 2.6 s, Results 20.35 s, the vote 10 s, Resetting 1 s, Loading 1-6 s and Intro 4.2 s. A tester asked to play "several full matches" therefore needs 35-45 minutes for three. The config notes that bots rarely capture: CTF 0-0 rounds used to run into long sudden death. Proposed tester values (owner decision): TDM 5:00 to 50, CTF 5:00 to 3, OvertimeMax 45, through RotationConfig.Modes only, a pure config change (Contracts.spec may pin the values). Check how long rounds really take with the new values (RotationService DevBridge SetTestOverrides).
  - evidence: ReplicatedStorage.Shared.Config.RotationConfig:43-46, 74-78, 85; ReplicatedStorage.Shared.Config.MatchConfig:87-94
  - testers: Testers lose interest before a round ends, so you collect feedback on far fewer full matches (end screen, vote, rewards).
- **MATCH-3** add P1 M: No mode intro or rules card: humans always deploy into a running round
  - Every round starts while all humans are held in the lobby (RotationMachine.Enable / _startNext; _closeRound sends everyone to the lobby). The Intro's spawn-all and the READY? / GO! call-outs only reach bots. A human's first sight of a round is the deploy wipe, then the HUD, whose only rule text is "TEAM DEATHMATCH / First to 100!". The live HUD never shows ModeCatalog.Description. Add a 3-4 s card after the deploy wipe opens, once per round per player: mode name, goal ("First team to 50 splats" / "Steal their flag, bring it to your base"), your team colour, time left and the score, and for CTF the carrier rules (see MATCH-10). It should also play the GO horn. Reuse the HudCallouts / InkSplat kit.
  - evidence: ServerScriptService.Server.Services.RotationService.RotationMachine:566-595, 795-821; ServerScriptService.Server.Services.MatchService.MatchMachine:1699-1707 (Intro spawns the roster only; humans are not on it yet); ReplicatedStorage.Shared.Modes.ModeCatalog:49,64 (Description only read by UIController.Menus/PlaylistModel per grep); StarterPlayer...MatchHud.Screens.GameplayScreen:654-664
  - testers: A first-time tester dropped into CTF doesn't know the goal or the rules, so their feedback is about confusion rather than the gameplay.
- **MATCH-4** add P1 M: Lobby shows nothing about the running round
  - While in the lobby a tester cannot see what they would deploy into: the mode, the map, the time left, the score, or how many humans and bots are on each team. They also get no "next round in N s" during Results, Vote or Loading. SPAWN only reads Ready / "Next round...". RotationState already carries Phase, MapId, ModeId and RoundEndsAt, and Vote.EndsAt, so this is client-only work: a small card above SPAWN. Also play a cue and pulse SPAWN when a new round becomes joinable.
  - evidence: StarterPlayer...LobbyController.LobbyFlow:384-401 (SpawnState only); grep RoundEndsAt: consumers are GameplayScreen only, none in LobbyController/LobbyScreen; ReplicatedStorage.Shared.Types.Net:531 (RotationState.RoundEndsAt)
  - testers: Testers deploy blind, or wait in the lobby not knowing a round is about to end or start.
- **MATCH-5** polish P1 M: Kicked to the lobby after every round; SPAWN can't be queued
  - At Resetting, every deployed human is sent back to the lobby (Hold + Deployed=false). SPAWN is disabled while the next map loads: the client allows it only in Phase Round, and the server refuses "Loading" / "RoundOver". So after each match every tester must notice the lobby and press SPAWN again, and the room trickles in one by one. Options (owner decision): let SPAWN pressed during Results, Vote or Loading queue a deploy that fires when Phase becomes Round; or add a "Stay in for the next round" default that redeploys the last round's players automatically. Respect the 199/200-locals limit in LobbyController and keep the state in LobbyFlow.
  - evidence: ServerScriptService.Server.Services.RotationService.RotationMachine:795-821, 1494-1500; StarterPlayer...LobbyController.LobbyFlow:170-172, 184-191, 384-401
  - testers: "Play several matches in a row" turns into "why am I in the menu again", and the next round starts half-empty.
- **MATCH-6** fix P1 S: Lobby [L] mid-round forfeits ALL rewards for that round
  - A QUIT MATCH (the HUD's Lobby [L]) benches the player. Unless they redeploy into the same round, _finishRows gives quitters no results row, so ProgressionService pays nothing: no base, no splat coins, no XP. This applies even after 9 minutes of play, and even though the points feed already showed "+5 Eliminated" etc. as they earned it. Pick one (owner decision): pay quitters a Left row (Participation-scaled base plus per-action earnings, the same as disconnect rows), or show a clear "Leaving now forfeits this round's rewards" warning on the Lobby row.
  - evidence: ServerScriptService.Server.Services.MatchService.MatchMachine:1846-1891 ("QUIT MATCH quitters still get none"; leavers loop skips match.Benched), 2687-2728; ReplicatedStorage.Shared.Modes.KillRewards:1-7 (feed shows what the payout adds)
  - testers: Testers see coins earned, then find the coins missing. Testers report that as a bug, and the reward loop looks unreliable.
- **MATCH-7** add P1 S: No way back to the lobby on phone or gamepad
  - Lobby [L] is keyboard L or a mouse click on the HUD row. The touch HUD hides that Controls column, and no pad button is bound (an InputConfig action would break the Glyphs/Coverage specs). Phone and controller testers are locked in a 10-minute round: they can't change mode, go to the shop or rejoin a friend. Add a Leave entry to the touch HUD (or the settings/pause panel, reachable on touch and pad: K/Start already opens Settings) that sends the same RequestLeaveMatch.
  - evidence: StarterPlayer...UIController.MatchHud:72-77; memory lobby-button.md ("Touch has no Lobby button"; "no free pad button")
  - testers: Cross-platform testers can't leave a round, and some will quit the game instead.
- **MATCH-8** add P1 M: CTF has no objective markers (enemy flag, own base, carrier, dropped flag)
  - The client keeps flag state only to drive the B-to-drop key (InputController.FlagCarry), plus the team call-outs and SFX. There is no on-screen or off-screen marker for the enemy flag, your own stand, a teammate or enemy carrier, or a dropped flag with its 15 s return timer. The minimap and the stage map show no flags either, and the GameplayHUDScreen template has no Flag/Objective parts. Add BillboardGui waypoints (clamped to the screen edge, distance in studs) in team ink, plus a small flag-status strip by the score (Home / Taken / Dropped with a countdown). ObjectiveUpdated already carries Status, CarrierId, Position and ReturnAt.
  - evidence: StarterPlayer...InputController.FlagCarry:1-31; StarterPlayer...MatchHud.Screens.GameplayHUDNew:127-131, 347-351; execute_luau: GameplayHUDScreen has no flag/objective/waypoint parts; ReplicatedStorage.Shared.Objectives.FlagConfig:44-46 (ReturnTime 15)
  - testers: On unfamiliar maps testers can't find the flag or their base, so CTF reads as aimless TDM.
- **MATCH-9** add P1 M: CTF flag is a grey-box placeholder and its events have no VFX
  - FlagVisual builds a server-side SmoothPlastic pole, a Neon block banner and a 0.35-transparent cylinder disc ("placeholder look"). Taking, dropping, returning and capturing a flag play only a SFX cue and a HUD call-out, with no world effect. Needed: a flag model (cloth banner in team ink, waving), a team stand ring, a pickup ink burst, a dropped-flag beacon pillar with a return ring, a capture explosion at the base, and a carrier trail. Render them on the client from ObjectiveUpdated so the server parts can be hidden.
  - evidence: ServerScriptService.Server.Services.ObjectiveService.FlagVisual:3-7, 24-55; ReplicatedStorage.Shared.Objectives.FlagConfig:62-70; grep FlagCaptured: only AudioCues/AudioConfig/GameplayHUDNew text, nothing in FXController
  - testers: The core objective of half the rounds looks unfinished, and testers miss flag events in the middle of a fight.
- **MATCH-10** polish P1 S: Hidden CTF carrier rules (squid / Super Jump drops the flag) never explained
  - Hidden rules: a carrier who turns into a squid (swimming, squid jump, Super Jump) drops the flag and can't retake it for 1.5 s (Reason "Squid"). A capture counts even while your own flag is away, and a dropped flag returns on a teammate's touch or after 15 s. A Splatoon player's first instinct is to swim home, and the flag silently falls. Show a carrier banner while carrying ("You have the flag. Walk it home. Swimming drops it.") and a reason line when the drop Reason is Squid. Also put these rules in the MATCH-3 card.
  - evidence: ReplicatedStorage.Shared.Objectives.FlagRules:15-27; ReplicatedStorage.Shared.Objectives.FlagConfig:44-52
  - testers: Testers will report "the flag randomly falls off" as a bug.
- **MATCH-11** add P1 M: No round telemetry for the playtest
  - AnalyticsService:Track exists, but its events stay in server memory, and the only caller is the SecurityService telemetry hook. Nothing records rounds. For a tester build, log one record per round: match id, mode, map, real duration, end reason, team scores, humans and bots, deploys, quits, disconnects, refused deploys by reason, overtime, and MVP. Log per human: time to first deploy, K/D/A, deaths, RESPAWN NOW use, and leave reason. Send them to Roblox AnalyticsService custom events (or a DataStore or HTTP log) so the team can match feedback to real matches.
  - evidence: ServerScriptService.Server.Services.AnalyticsService:3-23, 92-102, 196-199; grep ':Track("' -> no callers
  - testers: Without data you can't tell whether "rounds feel long" or "I couldn't spawn" was a one-off or happened to everyone.
- **MATCH-12** fix P1 M: Round-end show, respawn grace, Lobby button and MapReady never verified live in key cases
  - Live checks still owed: the round-end show in Capture the Flag ("FLAGS"), a draw, a round with fewer than 5 players, phone and gamepad layouts (LOBBY selection), and the GUI inset under the real top bar. Respawn grace was never playtested live. The Lobby button still owes a live in-combat refusal and a live redeploy. MapReady still owes a phone or slow-device check. Run one scripted matrix before testers arrive, using the DevBridges and `\time 10`: TDM win, TDM draw, CTF capture win, CTF 0-0 draw, a 1-human round, a quit followed by a redeploy, and a phone plus a gamepad client. Fix whatever breaks.
  - evidence: reference/match_end/CHANGES.md:173-179; reference/respawn_grace/CHANGES.md:115; reference/lobby_button/CHANGES.md:120; reference/live_fix_mapready/CHANGES.md:98-107
  - testers: The round end is the moment every tester sees. A broken CTF or draw show, or no button reachable on a pad, ruins the payoff.
- **MATCH-13** add P1 M: Turf War (the signature mode) can't be played, and its MaxPlayers 8 would break the rotation
  - TurfWar is in no RotationConfig.Maps[].Modes list, so it never comes up in the rotation, and admins can't pin it either. Enabling it needs: TurfWarMode.MaxPlayers 8 changed to RotationConfig.MaxPlayers (as TDM/CTF did); otherwise _rosterCapacity = 8 leaves 2 of the 10 rotation bots out, and every human deploy fails "Full". It also needs a RotationConfig.Modes.TurfWar entry (Duration 180), the mode added to the maps' lists, and a check of the live GameplayHUDNew in a hidden-score mode (HideScoreDuringMatch). The judge already has a "%" unit (MatchEndConfig:46-51). Meanwhile the loading screen's first tip talks about Turf War.
  - evidence: ReplicatedStorage.Shared.Config.RotationConfig:69-73; ServerScriptService.Server.Modes.TurfWarMode:177, 182; ServerScriptService.Server.Services.MatchService.MatchMachine:2337-2344, 2606-2608; ServerScriptService.Server.Services.RotationService.RotationMachine:1061-1086; ReplicatedFirst.LoadingScreen:643
  - testers: Turf War is the mode an inking game is judged on, and the tips promise it.
- **MATCH-14** add P2 L: Free-for-all / Gun Game / Duel can't run in the rotation (deploy returns NoTeam)
  - For a FreeForAll mode, RotationService GetTeamCount returns 0. RotationMachine._teams then builds no team views, so Deploy's PickTeam returns nil and every human gets "NoTeam" ("No team has room right now"). The bot fill also assumes teams. Adding these modes needs a free-for-all deploy and fill path (target = MaxPlayers or MinTeamSize×2, team 0) and HUD and results checks. Leave them out of the first test unless the owner wants them.
  - evidence: ServerScriptService.Server.Services.RotationService:283-286; ServerScriptService.Server.Services.RotationService.RotationMachine:1352-1361, 1386-1398, 1534-1537
  - testers: More variety for later tests; adding these modes to the config alone would lock every tester out of the round.
- **MATCH-15** fix P2 S: No AFK handling: idle deployed players feed kills and hold a slot
  - There is no idle detection anywhere (no hits for AFK or Idled in the game). A deployed tester who walks away keeps the human slot (a bot was removed for them) and auto-respawns every 10 s at the pad, giving the other team free splats. The only safety is Roblox's 20-minute idle kick. Add: no input for 60-90 s while deployed → a "Still there?" prompt, then a server-side return to the lobby (the same path as Quit). The bot refill then restores the team at the next _reconcile.
  - evidence: script_grep "AFK" / "Idled" (no gameplay matches); ReplicatedStorage.Shared.Config.PlayerConfig:341-345; ServerScriptService.Server.Services.RotationService.RotationMachine:1419-1441
  - testers: One AFK tester skews a 5v5 match and the feedback from the other players in it.
- **MATCH-16** fix P2 S: Spawn ring has 4 slots but teams are 5-10: combatants spawn on top of each other
  - SpawnModel puts each combatant at ring slot (index among its team) mod RingSlots, and RingSlots = 4. A rotation team is 5 (TestingMap: 10), so at the Intro's mass spawn 2-3 combatants share the exact same point, and later respawns can collide the same way. Raise RingSlots to 10, or add a second ring or radius per wrap.
  - evidence: ReplicatedStorage.Shared.Config.PlayerConfig:323-325; ServerScriptService.Server.Services.SpawnService.SpawnModel:375-392; RotationConfig:72, 86
  - testers: Stacked spawns look broken and can trap bodies at the start of a round.
- **MATCH-17** polish P2 S: Non-top-5 players get no personal result (rank, K/D/A, did MY team win)
  - The round-end show shows the MVP, the team bars ("LIME WINS!") and five cards, then the XP/coins strip. A tester outside the top 5 never sees their own score, rank or K/D/A, or a plain YOU WIN / YOU LOSE (they must work out their team's ink). The VICTORY/DEFEAT board is retired (MatchEndConfig.Board = false). Add a "You" line to the XpStrip area: "#7 · 12 / 4 / 3 · 1,240 pts · VICTORY".
  - evidence: StarterPlayer...MatchHud.Screens.Top5PlayersScreen:7-14, 26-27; ReplicatedStorage.Shared.Config.MatchEndConfig:19-21; reference/match_end/CHANGES.md:166-170
  - testers: Most testers in a 10-player round are not top 5. They should still see how they did.
- **MATCH-18** polish P2 S: Players in the lobby are pulled out of shop/weapons/inventory when a round they weren't in ends
  - On Phase Results, LobbyFlow closes every lobby menu (backToLobby when screensHidden) for every client that didn't press LOBBY, deployed or not. The round-end show then covers the screen for about 30 s. A tester browsing the shop loses their place to watch someone else's results. Gate screensHidden / backToLobby on having been deployed in that round. (This reading comes from the code; the behaviour is not seen live.)
  - evidence: StarterPlayer...LobbyController.LobbyFlow:174-177, 303-318
  - testers: It feels like the menu glitches for anyone shopping between rounds.
- **MATCH-19** polish P2 S: Match audio beds are thin placeholders (no results/vote bed; lobby reuses battle loop)
  - Music: one APM "Up For Anything - Lite" loop plays for the whole 10-minute round, the lobby track is the same sample at 0.5 volume and 0.92 pitch, and Ended / Results / the vote are silent apart from stingers. Every match-flow cue reuses generic library samples (READY = "Round One", flag events reuse Alert/Tick/Chime/Cymbal). Pick a dedicated lobby loop, a results/vote bed and 2-3 battle tracks that rotate, plus distinct flag stingers per event for your team versus the enemy.
  - evidence: StarterPlayer...AudioController.MusicDirector:5-10, 30-46; ReplicatedStorage.Shared.Config.AudioConfig:134-157, 237-263, 282-287
  - testers: Audio carries the round's energy; silence during the 30 s results and vote feels dead.
- **MATCH-20** polish P2 S: Stale or misleading mode text shown to players
  - Loading-screen tip 1 is "Ink the ground: the team with the most turf wins." while no Turf War exists. ModeCatalog PlayersLabel says "4v4" for TDM/CTF, but rounds are 5v5 or 10v10. The lobby GAMEMODES plate says "Soon". Rewrite the tips for TDM/CTF, or add Turf War (MATCH-13), and fix the labels.
  - evidence: ReplicatedFirst.LoadingScreen:642-648; ReplicatedStorage.Shared.Modes.ModeCatalog:40, 52, 68; StarterPlayer...LobbyController.Screens.LobbyScreen.Hud:56
  - testers: Testers are told about a mode they can't play.

assets:
- UI | Mode intro / rules card on deploy | missing | P1 | when: Once per round per player, as the deploy splat wipe opens (and when a new round starts for deployed players) | look: Ink-splat panel: mode name, one-line goal, team ink swatch, time left and score; for CTF two extra lines of carrier rules. Stamps in, holds 3 s, dries away.
- UI | Lobby current-round card + next-round countdown | missing | P1 | when: Always in the lobby above SPAWN; switches to "Next round in N s" during Results/Vote/Loading | look: Mode icon + map name, clock, team scores in ink colours, humans/bots per team
- UI | Top bar: mode + "First to N!" + clock + team scores | exists | P1 | when: Whole round | look: GameplayHUDNew top bar (Figma 965:1066)
- UI | Time call-outs, final 10-1 countdown, OVERTIME / TIME'S UP pill | exists | P1 | when: 60 s / 30 s left, last 10 s, tie at time, round end | look: Sliding call-out, a stamped number in a red ring, ink burst at 0
- UI | CTF objective waypoints (enemy flag, own stand, carriers, dropped flag + return timer) | missing | P1 | when: Whole CTF round; edge-clamped when off screen | look: Team-ink flag icons with distance in studs; dropped flag shows a shrinking 15 s ring
- UI | CTF flag-status strip by the score | missing | P1 | when: CTF rounds | look: Two flag pips per team: Home / Taken (carrier name) / Dropped (countdown)
- UI | CTF carrier banner + drop-reason line | partial | P1 | when: While the local player carries a flag; on a drop with Reason Squid | look: "YOU HAVE THE FLAG: walk it home (swimming drops it)" plus the existing B Drop hint
- UI | Leave-to-lobby control on touch and gamepad | missing | P1 | when: In a round, from the HUD or the pause/settings panel | look: Lobby button matching the keyboard Lobby [L] row, with the in-combat refusal state
- UI | Round-end show (MVP shot, team bars, top-5 cards, XP/coins strip, LOBBY) | exists | P1 | when: Results phase, 20.35 s | look: MVPWinnerScreen, JudgingMeterScreen with "??" suspense, Top5PlayersScreen, splat wipes between the parts
- UI | Personal result line for every player (rank, K/D/A, points, VICTORY/DEFEAT) | missing | P2 | when: Line-up part of the show, beside the XP strip | look: "#7 · 12/4/3 · 1,240 pts · VICTORY" in the player's ink
- UI | Map vote screen | exists | P1 | when: 10 s after the show | look: MapVotingScreen (Figma Group 333) with voter icons and countdown
- UI | Deploy refusal notices (round full, loading, round over) | partial | P1 | when: SPAWN refused | look: Text notice on the lobby for 4 s with the UiError sound
- UI | Game modes screen (lobby GAMEMODES plate) | placeholder | P2 | when: Lobby hotbar | look: RIVALS-style list of mode cards (reference/gamemodes_screen)
- UI | AFK "Still there?" prompt | missing | P2 | when: 60-90 s without input while deployed | look: Centre pill with a 10 s countdown, then return to the lobby
- VFX | Deploy splat wipe (lobby to round) | exists | P1 | when: SPAWN accepted | look: Five team-ink splats cover the screen, then a splat-shaped hole opens onto the spawn (1/4-speed InkSplat)
- VFX | Respawn splat wipe + spawn-protection shimmer | exists | P1 | when: Respawn; 1.6 s SpawnProtected | look: Same wipe; a puppet flash for the protection time
- VFX | Base forcefield panels + shot-blocked ripple | partial | P2 | when: Always (panels); a shot or enemy body hitting a panel | look: ForceField material with moving stripes; a team-ink ripple ring and a soft zap where shots stop
- VFX | Flag pickup burst / dropped-flag beacon / capture explosion / carrier trail | missing | P1 | when: FlagTaken / FlagDropped (beacon until it returns) / FlagReturned / FlagCaptured | look: Ink burst in the taker's ink; a tall translucent pillar with a return ring; a big team-ink splash dome at the stand; a dripping trail behind the carrier
- Model | CTF flag (pole + waving banner in team ink) | placeholder | P1 | when: Standing at home, dropped, or on the carrier's back | look: Stylised pole with a cloth banner and squid emblem; leans on the carrier's back
- Model | Flag stand / capture ring | placeholder | P1 | when: Each team's base | look: Raised team-ink ring with a glowing rim and a "CAPTURE" decal
- Model | Team spawn pads | exists | P2 | when: Spawns and respawns | look: Team pads tagged SpawnPoint on all 3 maps
- Animation | Results poses (Victory / Defeat / line-up) | exists | P2 | when: MVP shot and top-5 line-up | look: Procedural KidPoser emotes
- Animation | Flag-carry pose | partial | P2 | when: While carrying a flag | look: One hand on the pole over the shoulder, gun still usable
- SFX | Round flow cues (READY, GO horn, 1-minute alert, final ticks, OVERTIME, TIME'S UP) | placeholder | P1 | when: MatchService call-outs | look: APM / Pro Sound Effects library stingers
- SFX | Flag stingers (taken / dropped / returned / captured, ours vs theirs) | placeholder | P1 | when: CTF banners | look: Today: reused Alert, Tick, Chime and Cymbal at different pitches; want distinct good-news and bad-news stingers
- SFX | Round-end show cues (drumroll, reveal, Victory/Defeat, MVP reveal, line-up pops, XP tick, level up) | placeholder | P2 | when: ResultsTimeline beats | look: APM drumroll and cymbal plus library chimes
- SFX | "Round ready" lobby ping | missing | P1 | when: A new round becomes joinable while the player waits in the lobby | look: Short bright ink-pop plus the SPAWN plate pulse
- Music | Battle loops (normal + final minute) | placeholder | P2 | when: Playing / FinalPhase / overtime | look: Today: one APM loop for the round plus a rock track for the final minute; want 2-3 rotating tracks
- Music | Lobby loop | placeholder | P2 | when: Not deployed | look: Calm dedicated track (today: the battle sample at half volume, slowed)
- Music | Results / vote bed | missing | P2 | when: Ended / Results / Voting | look: Upbeat 30 s bed under the show and the vote

questions:
- Round length for the test: keep 10:00 to 100 splats (TDM) / 10 captures (CTF), or shorten to something like 5:00 to 50 / 5:00 to 3?
- Should Turf War (the signature inking mode) be in the tester rotation? It needs MaxPlayers fixed and a HUD check. Should FFA, Gun Game or Duel wait for a later test?
- Map pool: keep TestArena (grey-box test map) and TestingMap (10v10, 23 known authoring errors) in the vote, or test on a curated list such as TidewaterPlaza first?
- Testers who are Roblox friends or came together are always put on the same team (up to 5) against bots. For the test, do you want co-op against bots, or PvP with friends split across teams? A per-server switch would let you choose per session.
- After a round ends, should players be redeployed into the next round automatically, or go back to the lobby and press SPAWN (today)?
- A player who leaves with Lobby [L] and doesn't come back currently loses all rewards for that round. Should they be paid for their time played, or just warned?
- Can you set Game Settings Max Players to 20 now? Will testers join through a private server or by joining a friend, so the whole group lands in the same server?
- Bots use human-looking usernames and real avatars. Should bots be labelled (e.g. a BOT tag on the leaderboard and kill feed) during the test, so feedback separates bots from people?
- Respawn pace: keep the 5 s countdown plus 5 s auto grace (10 s if you don't press), or shorten the auto grace for the test?
- Should XP and coins earned in the closed test be wiped before public launch? Should testers get a starting coin grant so they can try the shop?


## WEAPONS: WEAPONS: weapons, shooting, projectiles, damage, hit registration, ADS zoom, ink tank and recharge, grenade and RPG utility

- now: Seven Ivory weapons are live, and every one has a hand-held model in ReplicatedStorage.WeaponModels with a Grip and Muzzle (checked in Studio). Primaries: Ink AK (34 dmg, 10 shots/s, 30 rounds), Ink Burst Rifle (40 dmg, 3-round bursts), Ink Shotgun (8 x 16 pellets, falloff 13-36 studs), Ink Sniper (hitscan charge: 120 body, 210 head). Secondary: Ink Pistol (semi-auto, 32 dmg). Utility: Ink RPG (150 direct hit plus splash) or Ink Grenade (140 to 40 blast). Numbers are in ReplicatedStorage.Shared.Config.WeaponConfig:198-630 and SubWeaponConfig:64-134. The old Roller, Slosher and Splatling are marked Retired.
- now: Firing is server-authoritative. WeaponService:20-28 checks every shot in order: schema, sequence, clock, controls, rate, muzzle (with the origin lead from the 2026-10-12 live fix), ink, then the gun's own rules. Victims are rewound by up to 0.3 s for lag (NetworkConfig:32). The client predicts tracers, impacts and ammo at once (WeaponController, ArsenalPredictor). TriggerGate stops a gun firing on after a death. Shots go dead straight across each gun's Range (WeaponConfig:54-65).
- now: Damage: 200 HP (PlayerConfig:21). Hit zones multiply head x1.75 and limb x0.8 (WeaponConfig:150-155). Friendly fire is off and you never damage yourself (TeamService:209-212). Health regenerates 44 HP/s after 1.3 s. Spawn protection and the base shelter block hits and send the attacker an 'immune' hit (DamageModel:14-17, 41-47).
- now: Ammo and recharge: shots spend magazine rounds, and reloads draw from the 100-ink tank. The gun in hand refills one round at a time 0.5 s after the last shot (Arsenal.TopUp:314-350, run on the server in WeaponService:1951-1966). R reloads, an empty magazine reloads by itself, and a respawn refills everything. A grenade costs 50 ink and has a 10 s cooldown (SubWeaponConfig:25, :71; record attribute GrenadeLockedUntil).
- now: Hit feedback exists end to end. Each confirmed hit (CombatFeedback, DamageModel:725-761) drives: a hit tick, a head ding or an immune sound (AudioCues:83-99); white, gold or red crosshair ticks and tint (CrosshairRig:7-11, GameplayScreen:5039-5058); one damage number per enemy (CombatTextScreen); an enemy health bar; and hit or immune sparks (FXConfig:447-463). A kill adds the kill sound, kill banner, coins and the red tick.
- now: Every gun has an aim-down-sights zoom block, and the server tracks zoom accuracy (WeaponConfig Zoom blocks; Shared.Weapons.Zoom). Each weapon class has its own crosshair (CrosshairConfig). Quick melee is on F (70 dmg, 0.9 s cooldown, WeaponService.Melee), gun inspect is on V, and the kill-unlocked passives are live (WeaponTuning).
- now: VFX come from the commSplats2 pack: ink trails, impacts, globs, a muzzle shot riding the visible barrel tip (barrel tips measured for all 6 guns at ShotVfxConfig:806-813), the sniper laser and beam, the pooled rocket with smoke trail and fireball, and the grenade arc preview, danger ring and swell (ProjectileRenderer header).
- now: Weapon audio is repurposed free library samples (AudioConfig:90-99, :163-191). The AK and Burst Rifle share 'Pop Airy 8'. The Pistol and Shotgun use 'Suction Pop 6' at different pitches. The RPG fires a 'Whoosh Rising'. The Sniper uses 'Water Hose Gun'. Every gun shares one reload pair (Pump plus DryClick).
- now: Ownership: the AK, Pistol and Grenade are free starters. The Burst Rifle costs 1500 coins, the Shotgun 2000, the Sniper 3000 and the RPG 3500 (ItemCatalog:30-31, :153-154). Bots carry the AK, Burst Rifle, Shotgun or Sniper (BotConfig:589). Rotation rounds are TDM and CTF on 3 maps.
- now: No weapon errors appeared in the latest Studio console log. Many live checks are still recorded as owed in the notes: the crosshair per gun, inspect, the passives for 4 guns, straight shots seen in a match, and the burst rifle's muzzle shot.

- **WEAPONS-1** fix P0 M: Run a live gun-by-gun verification pass before testers
  - Many weapon features were built and checked by specs, but were never played live. Before the build ships, run a scripted pass with every gun on PC, gamepad and phone, with 2 players plus bots. For each gun: fire, land body and head hits, splat an enemy, R reload, empty-magazine reload, top-up refill, zoom, inspect, switch slots, and switch slots mid-reload. Also cover: sniper partial vs full charge, RPG direct hit vs splash and re-arm, the grenade cooldown and its ink refusal, melee, and firing while launched off a jump pad. In each case check that the crosshair ticks, damage numbers and sounds fire. Log results to a checklist.
  - evidence: Owed checks recorded in the notes: memory crosshair-redesign-plan.md ('Live checks still owed: sniper charge, RPG re-arm, shotgun/pistol in hand, hit/kill ticks, gauge low/reload, map-open gate, touch'); gun-inspect-plan.md ('STILL OWED: live playtest of V ... 2-player'); weapons-redesign-plan.md ('Still owed: live checks of the grenade, RPG, Burst Rifle and Sniper passives'); straight-shots.md ('in-match visual check was not done'); muzzle-shot.md ('burst rifle not fired live'); reference/live_audit_2026-10-12/FIXES.md 'Live checks owed after publishing'.
  - testers: A single broken gun, a hit that never registers, or a missing tick will ruin first impressions and pollute the balance feedback. Today nobody has confirmed several guns work end to end in a real match.
- **WEAPONS-2** add P1 S: Give testers the whole arsenal (tester access flag)
  - Only the AK, Pistol and Grenade are free. The Burst Rifle, Shotgun, Sniper and RPG cost 1500-3500 coins, and a match pays about 100-500. In a few test sessions most testers will never fire 4 of the 7 weapons. Add a server-side tester grant: a group rank, an allow-list, or a TesterAccess attribute that grants the arsenal for the test and can be revoked or reset afterwards. The Studio profile owns everything, so the team never sees the locked path.
  - evidence: ReplicatedStorage.Shared.Config.ItemCatalog:30-31 (prices) and :153-154 (InkGrenade Starter, InkRPG Price 3500). script_grep 'Tester' finds only mode MinPlayers comments: no tester flag exists. Console: 'LiamBorn ... level 14' (owner profile).
  - testers: The test is meant to produce gameplay feedback on every gun. Without access, the Sniper, Shotgun, Burst and RPG get no feedback at all.
- **WEAPONS-3** fix P1 S: RPG one-shots on a direct hit with no cooldown
  - The RPG sits in the Utility slot beside a full primary. A direct hit deals 150 plus the blast (DirectSplash, about 85), which splats a 200-HP target in one rocket. Its cycle is only about 2.2 s (1-round magazine, 0.2 s auto-reload delay plus 2.0 s reload, 25 ink). The grenade it competes with has a 10 s cooldown plus 50 ink. The HUD explicitly exempts the RPG from the cooldown. Once testers own it (WEAPONS-2), RPG spam will dominate. Options: share GrenadeCooldown (or 6-8 s), drop DirectSplash so a direct hit is 150, or cut the splash to 70.
  - evidence: ReplicatedStorage.Shared.Config.WeaponConfig:564-568 (comment: 'any direct hit splats'), :575 Slot Utility, :581 Damage 150, :583 Magazine {Size 1, ReloadTime 2.0, InkPerRound 25}, :617 DirectSplash. SubWeaponConfig:25 GrenadeCooldown 10. UIController.MatchHud.Screens.GameplayHUDNew:29 ('the RPG: no cooldown'), :1999-2001.
  - testers: A free splat every 2 s from a side slot makes matches feel cheap. Testers would report 'RPG broken' instead of the useful feedback.
- **WEAPONS-4** fix P1 S: Shotgun loses to the free AK even at point blank
  - One pump is at most 8 x 16 = 128 to the body, and a full head pattern is 8 x 24 = 192, still under 200 HP. So the shotgun always needs 2 pumps: 0.6 s, and only within 13 studs before falloff. The starter AK splats in 0.5 s (6 x 34) at any range up to its ~109-stud landing point, with no falloff. The 2000-coin shotgun has no niche. Options: a one-pump splat inside ~6-8 studs (e.g. 26 per pellet near), or a 0.45 s pump.
  - evidence: WeaponConfig:446-449 comment ('Two full pumps splat at close range (0.6 s)'), :461 FireInterval 0.6, :462 Damage 16, :464 Zones Head 1.5, :465 Falloff {13, 36, 0.4}, :497 Count 8. AK at :206-210 (Damage 34, FireInterval 0.1). PlayerConfig:21 Max 200.
  - testers: Testers who buy or try the shotgun will lose close-range duels to AK users and report it as useless.
- **WEAPONS-5** fix P1 S: Rifles have no falloff; a Burst Rifle head burst kills in 0.14 s at sniper range
  - Since straight shots, the AK, Pistol and Burst Rifle deal full damage to the end of flight (they land at 109, 100 and 128 studs). The sniper reaches 138 and the RPG only 98. The Burst Rifle hits for 70 on the head (40 x 1.75), so one 3-round burst (0.14 s) splats. Zoomed, its cone is 0.56 degrees. It is also the cheapest gun (1500). The AK and Burst Rifle also share a role (mid-range rifle) and a sound. Add Falloff blocks to the AK, Pistol and Burst (e.g. Start ~ Range, End ~1.6x Range, MinScale 0.6-0.7). Consider head x1.5 on the burst so a head burst no longer splats. Give the AK a closer-range identity.
  - evidence: WeaponConfig:54-65 (straight shots; lands AK 109, Pistol 100, Burst 128), :507-561 (Burst: Damage 40, Burst {3, 0.07}, Zoom SpreadScale 0.35), :153 Head multiplier 1.75. No Falloff on the AK/Pistol/Burst (only the shotgun at :465). reference/bullet_drop/CHANGES.md:97-102 lists 'Damage falloff on the AK, Pistol and Burst Rifle' as an open follow-up. ItemCatalog:30.
  - testers: Cross-map instant deletes from a cheap rifle make the sniper pointless and feel unfair to new players.
- **WEAPONS-6** polish P1 M: Give each gun its own fire, reload and switch sounds
  - Every gun sound is a repurposed library sample: squirt and suction pops, a whoosh, a water hose. The AK and Burst Rifle play the same sample. All guns share one reload sound (wood 'Pump' plus 'clickfast'), changed only in pitch. The guns look like real Ivory firearms, but they sound like water toys and can't be told apart by ear. Make or license a per-gun set: close fire, distant tail, reload start, reload end, equip, and empty click for each. Keep the ink flavour (a wet layer under a punchy transient) once the owner picks the direction.
  - evidence: ReplicatedStorage.Shared.Config.AudioConfig:90-99 (Squirt 'Pop Airy 8', BlasterShot 'Suction Pop 6', Pump 'Wood Hits Wood Lodge Pole 7', ChargerShot 'Water Hose Gun 1', DryClick 'clickfast.wav'), :163-191 (ShootShooter / ShootBurst both use Squirt; ShootPistol / ShootShotgun both use BlasterShot; one ReloadStart / ReloadEnd / WeaponSwitch for all). Client.Controllers.FXController.FeedbackMap:209-250.
  - testers: Audio is half of gun feel. Testers will call the shooting 'weak' or 'floaty', and can't hear which gun is shooting at them.
- **WEAPONS-7** polish P1 S: Ink tank and grenade ink cost aren't shown on the HUD; refill is never taught
  - For every magazine gun, the crosshair gauge shows the magazine, not the 100-ink tank. The tank only shows when no magazine weapon is in hand. The HUD has no ammo count (AmmoCount=false). The G ability slot shows only the 10 s cooldown, so with under 50 ink it looks ready, but the throw is refused (only the aim arc turns grey). The tank pays every reload, top-up, grenade and RPG round, yet it only appears as the GearRig tank on the character's back. PlayerConfig has SwimHintThreshold 25 for a 'hold squid to refill' hint, but nothing reads it. Add: a tank level on the HUD (e.g. the gauge's drop icon = tank, the bar = magazine); a 'needs ink' state on the G slot; and a swim-to-refill hint for low ink.
  - evidence: UIController.MatchHud.Screens.GameplayScreen:3086-3121 (magazine fraction; tank only in the `else` branch), :3154. StarterGui.UI.GameplayHUDScreen attribute AmmoCount=false (inspected). GameplayHUDNew:1996-2002 and :2059 (G = cooldown only). ReplicatedStorage.Shared.Config.PlayerConfig:36 SwimHintThreshold (script_grep: only this one reference). SubSpecialController header:6-8 (arc grey when ink < cost). Shared.Characters.GearRig header (the back tank).
  - testers: New players won't understand why grenades or reloads fail, or that swimming refills them. That is the core Splatoon loop.
- **WEAPONS-8** add P1 M: Weapon balance telemetry and 'ghost hit' tracking for the test
  - Nothing saves per-weapon combat data. AnalyticsService keeps events in memory only (no LogCustomEvent, no store). ShotRejected is consumed only by specs, so hits the client drew but the server refused (Muzzle, FireBurst, ClockSkew, Charge) are invisible except as Security log lines. Per match, record for each player and weapon: shots, hits, head hits, damage, splats, deaths by, time-to-kill samples, rejected shots by reason, and ping. Send them to Roblox AnalyticsService custom events, or a DataStore or webhook log, and add an admin dashboard page.
  - evidence: ServerScriptService.Server.Services.AnalyticsService:1-23 (in-memory Track / GetRecentEvents; script_grep 'LogCustomEvent' finds nothing). ServerScriptService.Server.Services.WeaponService:321 and :765 (ShotRejected fired; only Tests/Security/Integration/ExploitSimulations.spec connects to it). Profile WeaponKills is the only persisted weapon stat (DataService.ProfileSchema:25).
  - testers: Balance calls (WEAPONS-3, 4 and 5) and 'my shots don't register' complaints can't be settled from tester opinions alone. Data makes the test worth running.
- **WEAPONS-9** fix P1 S: Client doesn't predict the auto top-up, so the gun can run dry early under high ping (plausible)
  - The server tops up the gun in hand from 0.5 s after the last shot. The client's ArsenalPredictor has no top-up rule. It only adopts the server's Ammo once 'settled' (round trip + 0.35 s with no own action), and every shot resets that timer. A player at 200-300 ms who pauses about 0.6-1.0 s and resumes keeps the client's lower count for the whole next burst. Up to one round trip's worth of top-up rounds go missing (about 5 for the AK at 0.3 s). The client then clicks empty and requests an auto reload while the server and the HUD gauge (which reads the server Ammo) still show rounds. Fix: run Arsenal.TopUp in ArsenalPredictor with the predicted ink, or adopt upward server Ammo while unsettled. Also update the stale WeaponController header, which says a part-used magazine never refills. Mark: PLAUSIBLE. Confirm with WeaponController.DevBridge SetLatency 0.25.
  - evidence: ReplicatedStorage.Shared.Weapons.Arsenal:314-350 and ServerScriptService.Server.Services.WeaponService:83-89, :1951-1966 (server top-up). StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.ArsenalPredictor:42 (SETTLE_MARGIN 0.35), :156-158 (IsSettled), :194-212 (Reconcile returns early unless settled; no TopUp anywhere in the module). WeaponController:43-48 (stale 'never reloads by itself'). GameplayScreen:3086-3091 (gauge from the server Ammo).
  - testers: Outside testers play on real ping. A gun that randomly 'runs out' and reloads while the gauge shows ammo feels broken.
- **WEAPONS-10** add P1 M: No reload or weapon-switch animation in the live game
  - The only in-match reload motion is the first-person ViewGun drop and tilt. First person is Studio-only, so live players (always third person) and every remote player show no reload. There is also no draw motion on a slot switch; the model just swaps with a sound. The lobby Showroom already has 'Draw' and 'Reload' motion keys. Port them to the match puppet: local and remote reload from ReloadEndsAt, draw on ActiveSlot change. This also lets testers read an enemy who is reloading.
  - evidence: StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController:981-998 (ReloadEndsAt feeds only ViewGun.step). ReplicatedStorage.Shared.Config.CameraConfig:319 StudioOnly = true (CameraController.FirstPerson:90-92 forces Third outside Studio). LobbyController.Showroom.Motion:27 (Kind Draw / Inspect / Reload) and :126.
  - testers: Reloads and switches feel unresponsive with no visible action, and an enemy's reload window is invisible.
- **WEAPONS-11** polish P1 S: Grenade has no fuse or bounce sound; decide whether it keeps both cooldown and ink cost
  - BombBeep is defined but never played (BombVisuals plays no sounds), and there is no bounce sound. A cooking grenade near you is visual-only: swell and danger ring. The user once rejected a harsh beep, so use a soft wet tick that speeds up. Separately, the grenade now has both a 10 s cooldown (2026-10-16 HUD plan D10) and a 50-ink cost, although on 2026-10-10 the user chose ink as the only limit. Testers may find grenades rarely usable. Confirm the intent.
  - evidence: ReplicatedStorage.Shared.Config.AudioConfig:202 BombBeep (no client source references 'BombBeep' or the alias 'bomb_beep'; execute_luau scan). SubSpecialController.BombVisuals has no cue calls. SubWeaponConfig:110-115 (cosmetic beep intervals), :21-25 GrenadeCooldown 10, :69-71 InkCost 50. Tests.AudioFX CueMapping.spec bans asset 12221990 ('the beep the user complained about'). Memory grenade-limit.md ('user prefers ink as the only limit').
  - testers: Without audio, testers get splatted by grenades they never noticed and blame the game.
- **WEAPONS-12** fix P1 M: Lag pass on hit registration (ping scale unverified, jump-pad shots unchecked live)
  - Every timing allowance and the origin lead use Player:GetNetworkPing()/2 as one-way latency, and the live audit lists the GetNetworkPing scale as unverified. If it's already one-way, the allowances are halved and more legit shots are refused at real ping. Run a lag session with IncomingReplicationLag 0.15-0.25 plus WeaponController.DevBridge SetLatency with jitter. Measure the rejected-shot rate per gun and reason, sniper full-charge acceptance, pistol semi-auto presses, and shots fired off jump pads. Adjust tolerances from the data.
  - evidence: reference/live_audit_2026-10-12/FINDINGS.md ('GetNetworkPing scale. The code assumes it returns a round trip; unverified'). WeaponService header:39-55 (one-way = GetNetworkPing()/2; origin lead). NetworkConfig:32 MaxLagCompensation 0.3. FIXES.md 'Live checks owed: Shoot while launching off a jump pad'.
  - testers: 'My shots don't count' is the number-one complaint in Roblox shooters, and outside testers won't have Studio's zero ping.
- **WEAPONS-13** polish P2 S: Hit marker waits a full round trip
  - Ticks, the head ding, damage numbers and the crosshair pop all wait for the server's CombatFeedback, while the predicted body splat lands instantly. At 150-250 ms the confirmation visibly trails the hit. Option: a light predicted tick on a predicted body impact (LocalImpact), then the server-confirmed sound and number.
  - evidence: UIController.MatchHud:1778-1794 (hits only from CombatFeedback). AudioController.AudioCues:83-99. WeaponController header:22-23 (the server answers with CombatFeedback later). ProjectileRenderer header:6-9 (local predictions stop at hostile hurtboxes).
  - testers: Delayed confirmation reads as input lag on live servers.
- **WEAPONS-14** add P2 S: Headshots get no world VFX and no kill-feed mark
  - Head hits change the sound (ding), the crosshair tick (gold) and the damage number (gold), but the world spark is the same HitSpark as a body hit. The kill feed doesn't mark a headshot splat, even though EliminationEvent.Headshot exists (it feeds only coins and quests). Add a small gold pop at the head and a headshot icon in the kill feed.
  - evidence: ReplicatedStorage.Shared.Config.FXConfig:447-455 (one HitSpark recipe). script_grep 'event.Headshot' finds only FXController:692, MatchHud:1804/1825, MatchMachine and quests (no kill feed). DamageModel:705.
  - testers: Rewarding precision makes gunplay feel skilful and readable for spectators.
- **WEAPONS-15** polish P2 S: Gamepad zoom is a left-stick click toggle (left trigger = squid)
  - On pad, RT fires, LT holds squid, and zoom is toggled by clicking L3. Testers used to Roblox and console FPS games expect LT to aim down sights. Consider an 'FPS' pad preset (LT zoom, B or L3 squid), or at least surface the binding in the tutorial or key hints.
  - evidence: ReplicatedStorage.Shared.Config.InputConfig:104-119 (Fire Trigger Right, Squid Trigger Left). Memory gun-zoom-ads.md ('Pad: left-stick click toggles zoom').
  - testers: Gamepad testers will press LT to aim and turn into a squid mid-fight.
- **WEAPONS-16** add P2 S: Missing sounds: rocket in flight, zoom, top-up and switch
  - There is no in-flight sound for the slow 82 studs/s rocket, so it can't be heard coming. There are also no zoom in/out sound, no top-up refill sound, and the switch sound is the reload pump at a higher pitch. Add a positional rocket hiss loop, soft aim-down-sights in/out, a quiet top-up trickle and per-gun equip sounds.
  - evidence: AudioConfig:163-191 (no Zoom / RocketLoop / TopUp cue; WeaponSwitch = Pump pitched 1.45). FeedbackMap:220-224 (rocket: launch only). WeaponConfig:587 Speed 82.
  - testers: Audio cues for incoming threats and state changes make fights readable.
- **WEAPONS-17** fix P2 S: Bot muzzle shot falls back on about 27% of bot shots
  - Bot shots often miss the barrel hint (barrel nil, or more than MaxGap 6 from the gameplay origin), so the muzzle effect appears at the chest offset instead of the gun tip. The cause hasn't been diagnosed.
  - evidence: Memory muzzle-shot.md ('bots fall back ~27 % of shots (barrel nil or > MaxGap 6), undiagnosed'). ShotVfxConfig:814 HintRadius 1.5.
  - testers: In bot matches the effect visibly comes out of the wrong place.
- **WEAPONS-18** polish P2 S: Low-capacity guns have no round count
  - With AmmoCount=false, the Sniper (5 rounds), Shotgun (6) and RPG (1) show only a continuous gauge, so players can't tell 1 shot left from 2. Add small round pips under the gauge for guns with 6 or fewer rounds.
  - evidence: StarterGui.UI.GameplayHUDScreen attribute AmmoCount=false. WeaponConfig:398 (Sniper Size 5), :466 (Shotgun Size 6), :583 (RPG Size 1). GameplayScreen:3086-3091.
  - testers: Knowing your last shot matters most on the slow guns.

assets:
- VFX | Ink round trail and head (all shooters, shotgun pellets) | exists | P1 | when: Every local or remote shooter round | look: Team-ink trail from the commSplats2 pack behind a small ink blob, shedding drips; fades where the round ends
- VFX | Muzzle shot on the barrel tip | partial | P1 | when: Every gun shot (local, remote, bots) | look: Splat-flipbook flash, teardrop spikes, swirl ring and a short streak at the visible tip
- VFX | Impact splats (ground, wall, body) | exists | P1 | when: A round hits geometry or a body | look: Pack ground splat plus ink globs; a body hit plays the burst in the attacker's ink
- VFX | Confirmed-hit sparks and immune sparks | exists | P1 | when: CombatFeedback to the attacker (immune when Blocked) | look: Glowing sparks and teardrops at the hit point; dull grey sparks on protected targets
- VFX | Headshot pop | missing | P2 | when: A head-zone hit by the local player | look: Small gold burst and ring at the victim's head, slightly bigger than body sparks
- VFX | Sniper laser sight, charge orb and beam | exists | P1 | when: Charging (seen by others via telegraph) and the release | look: Thin laser growing with the charge, ink orb at the muzzle, ribbon beam on the shot
- VFX | Rocket and fireball explosion | exists | P1 | when: RPG fire, impact or mid-air expiry | look: Ivory rocket with ink nose, fins, flame and smoke trail; fireball, ink burst, sparks, light and camera shake
- VFX | Grenade arc, danger ring, swell and blast | exists | P1 | when: Hold G to aim, the fuse after the first floor contact, the blast | look: Bead arc plus landing ring (grey when ink is short), ground ring filling with the fuse, x1.35 swell, ink blast
- VFX | Melee ink smack | exists | P2 | when: F quick melee strike | look: Team-ink splat and globs on the enemy, a wall or the air
- VFX | Near-miss streak | missing | P2 | when: An enemy round passes within about 3 studs of the camera | look: Brief brighter streak or whoosh distortion along the round
- SFX | Per-gun fire sounds (AK, Burst, Pistol, Shotgun, Sniper, RPG) | placeholder | P1 | when: Every shot: a 2D local version and a positional remote version | look: Distinct punchy transient per gun with a wet ink layer; a distant tail for remote shots
- SFX | Per-gun reload (start, end) and empty click | placeholder | P1 | when: R or auto reload start/finish; trigger pull on an empty magazine | look: Mag out/in, pump rack, bolt cycle, rocket load; a dry click
- SFX | Weapon switch / equip | placeholder | P2 | when: Slot change (1/2/3, wheel, LB/RB) | look: Short handling clack per gun class
- SFX | Sniper charge loop and full-charge chime | exists | P1 | when: Holding the sniper trigger; reaching full charge | look: Rising hum; a clear ping at full
- SFX | Rocket launch, flight hiss and explosion | partial | P2 | when: RPG fire, rocket in flight (positional loop), impact | look: Thump-whoosh, sizzling hiss that can be heard approaching, deep wet boom
- SFX | Grenade throw, bounce, fuse tick, explosion | partial | P1 | when: Throw, each bounce, the fuse burning, the blast | look: Whoosh, wet clunk, soft accelerating tick (not a harsh beep), boom
- SFX | Hit marker, headshot ding, immune, kill confirm | exists | P1 | when: CombatFeedback / your splat | look: Crisp tick, higher ding on head, dull shield thud, satisfying pop for a splat
- SFX | Aim-down-sights in/out | missing | P2 | when: Zoom on/off (RMB, L3, touch ZOOM) | look: Soft cloth/whoosh in, lighter out
- SFX | Top-up / tank refill | partial | P2 | when: Gun refilling after a pause; tank full | look: Quiet ink trickle while rounds return; RefillFull blip
- SFX | Melee swing and hit | exists | P2 | when: F swing, strike on body or wall | look: Whoosh plus a wet smack
- Model | Seven Ivory weapon models | exists | P1 | when: Held in the hand, lobby displays, death card | look: Ivory/Dark two-part guns with a Grip at the palm and a Muzzle attachment
- Model | Rocket projectile | exists | P2 | when: RPG shot | look: Ivory body, ink-coloured nose, fins (pooled parts)
- Model | Crate / premium weapon skins | placeholder | P2 | when: Equipped skin on a gun | look: Unique modelled or textured skins per collection
- Model | Ink cartridge / shell eject | missing | P2 | when: Reload or each pump/bolt | look: Small ink canister or shell popping out and dissolving into ink
- UI | Per-class crosshair with hit / head / kill ticks and tint | exists | P1 | when: Always in a match; ticks on CombatFeedback / splat | look: Rifle, SMG, Sniper, Explosive, Shotgun and Pistol shapes; white, gold and red ticks
- UI | Damage numbers | exists | P1 | when: Each confirmed hit (one number per enemy) | look: White body, gold head, red on the splat, accumulating
- UI | Magazine gauge, NO INK / RELOAD warnings | exists | P1 | when: Always; warnings when empty or unpaid | look: Team-ink pill bar with a drop icon and bubbles; red pulse when low
- UI | Ink tank meter on the HUD | missing | P1 | when: Always; pulses when the tank can't pay a reload, grenade or RPG round | look: Separate tank level (e.g. the drop icon fill) next to the magazine bar
- UI | Grenade slot 'needs ink' state and swim-to-refill hint | missing | P1 | when: Ink < 50 for G; ink < 25 in kid form | look: G slot greyed with an ink-drop badge; 'Hold SHIFT to refill' hint
- UI | Kill feed weapon icons and headshot mark | partial | P2 | when: Every splat | look: Sketch gun icon; a small head/crosshair badge for headshot splats
- UI | Round pips for low-capacity guns | missing | P2 | when: Sniper, Shotgun or RPG in hand | look: 1-6 small pips under the gauge
- UI | Sniper scope overlay | missing | P2 | when: Zoomed or fully charged sniper | look: Soft vignette ring with the bracket crosshair
- UI | Incoming damage arcs and hurt feedback | exists | P1 | when: DamageTaken | look: Directional arc in the attacker's ink; hurt sound; low-health edges
- Animation | Reload (third person, local and remote) | missing | P1 | when: ReloadEndsAt set on the combatant record | look: Gun dips and tilts, free hand slaps in a new ink cartridge, timed to ReloadTime
- Animation | Weapon draw on slot switch | missing | P2 | when: ActiveSlot change | look: Quick lower-and-raise during SwitchTime 0.3 s
- Animation | Fire pose and recoil kick | exists | P1 | when: Each shot | look: Procedural aim pose, per-gun kick, body faces the aim
- Animation | Gun inspect (V) | exists | P2 | when: V / D-pad down / touch INSPECT | look: Flip and settle of the gun with a camera push-in
- Animation | Grenade throw and melee swing | exists | P2 | when: G release; F | look: Overhand throw; gun-butt swing

questions:
- For the closed test, should testers get every gun unlocked (a tester flag, reset afterwards), or is earning coins for guns part of what you want tested?
- RPG: should it share the grenade's 10 s cooldown (or a longer re-arm), and should a direct hit still splat in one rocket?
- Grenade: keep both the 10 s cooldown and the 50-ink cost, or go back to ink as the only limit (your 2026-10-10 choice)?
- Shotgun identity: a one-pump splat at very close range, or a faster pump with the current damage?
- Add damage falloff to the AK, Pistol and Burst Rifle, and stop a 3-round Burst Rifle head burst from splatting? What role should each rifle own?
- Gun sound direction: wet 'ink' sounds (Splatoon style) or punchy firearm sounds that match the realistic Ivory models? Is there budget for custom or licensed SFX?
- Gamepad: keep zoom on the L3 click with LT as squid (Splatoon style), or move zoom to LT (FPS style) and squid elsewhere?
- Where should tester combat telemetry go: Roblox custom analytics events, a DataStore log you read in the admin dashboard, or an external sheet or webhook?
- Should hit markers stay server-confirmed (accurate, but late at high ping) or show a quick predicted tick first?
- Is the current speed of fights intended: about 0.5 s to splat with the AK, and health regenerating after 1.3 s (RIVALS-like), or should time-to-kill be slower and closer to Splatoon?


## AUDIO: AUDIO: SFX for every gameplay action, UI sounds, music and match stingers, announcer call-outs, 3D positional mix, volume settings

- now: The engine is complete and runs on the client. Client.Controllers.AudioController:271-321 builds SoundService.InkAudio at runtime, with SoundGroup buses Master > SFX / UI / Music / Weapons / Movement and a 'Glue' compressor on SFX, Weapons and Movement. On top of that: pooled voices with per-cue caps, MinGap merge windows and a 48-voice / 24-loop cap (AudioController:343-548), loops with fades, music crossfade (SetMusic :759), Duck (:788), and HoldMusic for the loading screen. Studio has a DevBridge with Trace and VerifyCatalog. Specs live in ServerStorage.Tests.AudioFX (AudioBuses, AudioMath, CueMapping, CoinDrop, SamplePreload).
- now: The catalogue is ReplicatedStorage.Shared.Config.AudioConfig: 100 cues on only 57 samples. By source: 40 Pro Sound Effects, 11 APM Music, 4 classic Roblox .wav, 1 built-in, 1 DailySoundsFX. All are free Creator Store library sounds, so none is INKWAVE's own sound; the PLAN.md §4.13 plan to render the original synth into WAVs was not carried out. Many samples are reused: Whoosh x7, Tick x5, Squirt / Cymbal / Chime / SplatBig / UiClick x4. 99 of the 100 cues are referenced in code. The only one never played is BombBeep (AudioConfig:202).
- now: Covered in a match, with library sounds: every gun's shot through FeedbackMap.shotCues (FXController.FeedbackMap:209-250, with Shotgun / Rocket / Pistol / BurstRifle variants from WeaponConfig Sound). Also reload start / end and weapon switch (WeaponController:1352/1375/1434), empty click, the sniper charge loop and full chime, and the RPG boom (WeaponController:2085). Paint impacts, wall hits and body squish (FXController:835/907/1307). Melee swing / hit (WeaponController:1107-1184), gun inspect (:984), grenade throw / bounce / explode (FXController:1452-1465), Tidal Slam and Ink Tempest (:1467-1507), Super Jump (MapController:611-640), coins (FXController:1848).
- now: Movement is covered on the Movement bus. Footsteps change with the ink underfoot (dry, own ink, enemy ink: FXController:1719). Also jump / land, squid in / out, the dive splash, swim and climb loops, and the enemy-ink sizzle loop (FXController:1101-1264, :1638).
- now: Combat and match audio comes from server messages (AudioController.AudioCues). That covers: hit marker / headshot / immune tick, hurt, kill confirm, and splatted-self, which ducks the music to 0.45 for 2.2 s. Also: ally down, death-screen 3-2-1 ticks (AudioController:955-1016), the Ready / Go / 1-minute / 10..1 / Overtime / Time's Up call-outs, and the CTF / Duel / GunGame banners (AudioCues:30-48). The round-end show plays MvpReveal, drumroll, reveal cymbal, Victory / Defeat / Draw jingle, line-up pops, XP ticks and LevelUp from its timeline (UIController.MatchHud.Models.ResultsTimeline:483-520).
- now: Music (AudioController.MusicDirector:30-47, AudioConfig:155-156/282-287): APM 'Up For Anything - Alt4, Lite' loops while Playing. It switches to APM 'Recre Rock' at the 1-minute call-out or in overtime. The lobby plays the same battle sample slowed to 0.92. Intro, Ended and Results are silent, so the 17.5 s match-end show has stingers only.
- now: Positional mix: remote shots, impacts, footsteps, explosions, storms and charger loops play 3D. They use pooled Attachments on one anchor part (Workspace.InkAudioEmitters) with InverseTapered roll-off from 12 to 240 studs, and are culled beyond that (AudioController:440-509). Your own actions, combat feedback and UI play 2D. There is no reverb (SoundService.AmbientReverb = NoReverb) and no map ambience (no Sound in Workspace).
- now: Volume: the InkShot Settings AUDIO section has 6 sliders: Master, Weapons, Movement, Effects, Music and Interface (UIController.Menus.Model.InkShotLayout:117-123; SettingsConfig:40-57). They apply live through SettingsController.Changed (AudioController:1206-1218) with a v^1.5 taper. The SplitBuses attribute is the rollback. The defaults (Music 0.6 x bus gain 0.6 x Master taper) put music fairly low.
- now: SoundService holds 26 saved Sound instances, all rbxasset://sounds/electronicpingshort.wav, Volume 0.5, Playing = true, Archivable (execute_luau count). No game script creates them: only AudioController makes Sounds, and it creates them at runtime. The project's notes say none of the recent audio work has been listened to in a live playtest (reference/coin_sound/CHANGES.md 'Not heard in a playtest'; reference/settings_inkshot/build/audio/CHANGES.md 'Nothing is playtested yet').

- **AUDIO-1** fix P1 S: Remove the 26 stray electronic-ping Sounds saved in SoundService
  - SoundService has 26 child Sounds. Each is rbxasset://sounds/electronicpingshort.wav, Volume 0.5, Playing = true, Archivable = true, with no SoundGroup. They will be saved and published with the place. SoundService replicates, and a Sound saved with Playing = true normally starts on load, so every client would probably hear a stack of electronic pings on join. Those pings ignore the volume sliders, and AudioConfig:85 says this sample is 'banned outright'. No game script creates them: only AudioController calls Instance.new('Sound'), and its voices go to SoundService.InkAudio at runtime. So something in Studio, likely a plugin or tool run in Edit mode, is leaking them and the count may keep growing. Fix: delete them before publishing, find the tool that makes them, and add a spec that SoundService has no saved Sound children. Whether they really auto-play needs one join test to confirm.
  - evidence: execute_luau (read-only, Edit): SoundService children = 26 x Sound, SoundId rbxasset://sounds/electronicpingshort.wav, IsPlaying=true, Archivable=true; ReplicatedStorage.Shared.Config.AudioConfig:85; only StarterPlayer...Controllers.AudioController contains Instance.new("Sound") outside tests
  - testers: A burst of loud pings on joining, outside the volume settings, is the first thing a tester would hear and makes the build feel broken.
- **AUDIO-2** polish P1 M: Give each gun its own punchy shot sound (today: shared library squirts)
  - Every gun's shot is a generic PSE pop. The Ink AK, the main primary, plays 'Pop Airy 8' at volume 0.55. The Burst Rifle, Dualies and Splatling cues use the same sample at other pitches. Pistol and Shotgun reuse 'Suction Pop 6', with a wood-hit 'Pump' as the shotgun rack. The sniper is 'Water Hose Gun 1'. The RPG is a rising whoosh plus a suction pop, and its boom is 'Food Valley 13'. Nothing has a transient or body, and the guns are hard to tell apart by ear, enemies' included. Build a small per-gun set: a body or click transient, the ink squirt layer, and a short tail, with 3-4 variants each. Rocket and sniper also need distinct far-distance versions.
  - evidence: ReplicatedStorage.Shared.Config.AudioConfig:90-99 (samples), :163-191 (weapon cues); StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.FeedbackMap:209-250
  - testers: Testers judge gunfeel first. Weak, same-sounding shots make the weapons feel cheap and make enemy weapons impossible to recognise by sound.
- **AUDIO-3** polish P1 M: Stronger hit marker, headshot and kill-confirm sounds, plus a combo pitch climb
  - The hit marker is 'Ping Pong Ball Bouncing On Wood Paddle 3', a dull wooden tick. The headshot is the same sample at 1.55x pitch, and the kill confirm is 'Balloon Pop 1'. AudioCues.combatFeedback always uses pitch 1, so the 1.5-semitone hit-combo climb from PLAN.md §4.13 was never built. Pick a crisp, short hit tick, a clearly different headshot 'ding', and a heavier kill thump layered with a short sting. Add the combo climb, reset after about 0.6 s without a hit.
  - evidence: AudioConfig:124 (HitTick), :127 (KillConfirm), :225-230 (cues); StarterPlayer...Controllers.AudioController.AudioCues:83-99; PLAN.md §4.13 'Playback' (hit-marker combo)
  - testers: Hit confirmation is the core feedback loop of a shooter. If testers can't hear clearly that they hit or got a kill, they will report the guns as unreliable.
- **AUDIO-4** add P1 S: Slide (C) has no sound
  - The slide-start handler shows speed lines, kicks up ink and plays the Slide pose, but plays no cue. Add a 'SlideStart' cue on the Movement bus: a fabric or ink skid whoosh, 2D for you and positional for others. Optionally add a short loop while the slide lasts. Remote slides need a source event, or a check on the puppet's Slide action.
  - evidence: StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController:2403-2423 (SlideChanged handler: SpeedLines:Burst + playRecipe JumpSplash, no play()); MovementController:1150 SlideChanged:Fire(true)
  - testers: A core movement key that makes no sound feels unresponsive, and the target is that every action has audio feedback.
- **AUDIO-5** add P1 S: Kill feats (Double / Triple Splat, Revenge, ...) need a stinger
  - The 'important feed' banner can take over (Double -> Triple Splat), but HudCallouts has no audio at all. The only sound is the per-kill balloon pop, so a triple kill sounds like three single kills. Map each feat kind to a short stinger, rising in pitch or adding layers per chain step, and play it from the banner's take-over moment.
  - evidence: StarterPlayer...UIController.MatchHud.Screens.HudCallouts:8-10, :1215, :1346 (KillBanner / chain take-over), no PlayCue/AudioController/Sound reference in the module (read-only source scan)
  - testers: Multi-kills are the big 'feel good' moment. A silent banner falls flat and testers miss the feat.
- **AUDIO-6** polish P1 S: Make CTF flag stingers good-news vs bad-news for the listener's team
  - AudioCues.banner maps FlagTaken / FlagDropped / FlagReturned / FlagCaptured to one cue each and ignores the TeamId the mode sends. So 'we took their flag' and 'they took ours' play the same 'Alert' hit, and both teams hear the same Cymbal on a capture. CTF is one of the two modes in rotation on every map. Pick a variant from TeamId against the local team: a bright ally version and a darker, alarm-like enemy version.
  - evidence: StarterPlayer...AudioController.AudioCues:40-48, :75-81; ServerScriptService.Server.Modes.CaptureTheFlagMode:181 (Announce Banner with TeamId); ReplicatedStorage.Shared.Config.RotationConfig:70-72 (TDM + CTF)
  - testers: Without good/bad sounds, testers can't tell by ear when their own flag is being stolen, so a core CTF mechanic is unreadable.
- **AUDIO-7** add P1 M: Choose real music: lobby, battle, final minute, results bed, intro riser
  - Today: battle = APM 'Up For Anything - Alt4, Lite'; final = APM 'Recre Rock'. The lobby is the battle sample slowed to 0.92, so it sounds like a detuned battle track. Intro is silent, and music stops at Ended, so the whole MVP / judge / top-5 show (about 17.5 s) runs over silence plus stingers. Needed: a lobby loop, a battle loop, a final-minute lift, a short results bed under the show (ducked under the drumroll and jingle), and a countdown riser into Go. MusicDirector only needs track names added for Intro and Results.
  - evidence: AudioConfig:155-156, :282-287 (MusicLobby = loop("MusicBattle", ..., 0.92)); StarterPlayer...AudioController.MusicDirector:30-47; AudioController:916-918 (SetMusic(nil) at Ended)
  - testers: Music sets the mood across a whole session. A detuned lobby track and a silent end show make the build feel unfinished.
- **AUDIO-8** add P1 S: Listen-through pass and catalogue check in a real playtest before testers
  - The notes say the recent audio work was never listened to in a live playtest. Run a checklist playtest: (1) the DevBridge 'VerifyCatalog' command (AudioController:1068) to confirm all 57 samples load, including the third-party DailySoundsFX coin id 130378474223829 on a published server; (2) trigger each of the 100 cues once and note the levels; (3) a 10v10 TestingMap match to check the mix and the 48-voice cap (Stats Dropped / Stolen); (4) move each of the 6 sliders and confirm the right sounds react. Record the results in reference/<audio>/CHANGES.md.
  - evidence: reference/coin_sound/CHANGES.md ('Not heard in a playtest'); reference/settings_inkshot/build/audio/CHANGES.md ('Nothing is playtested yet'); AudioConfig MaxVoices = 48; StarterPlayer...AudioController:1068 verifyCatalog
  - testers: A broken asset id or a mix that is far too loud or quiet would make whole actions silent or painful, and testers would report it as a bug.
- **AUDIO-9** add P2 S: '30 Seconds Left!' call-out is silent
  - The HUD shows call-outs at 60 s and 30 s, but the server only announces OneMinuteLeft and the 10..1 Countdown, so only the 1-minute one has a sound. Play the 'Alert' cue at pitch 1.1 when HudCallouts fires the 30 s mark, or add a ThirtySecondsLeft server call-out mapped in AudioCues.CALLOUTS.
  - evidence: StarterPlayer...MatchHud.Screens.HudCallouts:164-165 (Marks {60, 30}); ServerScriptService.Server.Services.MatchService.MatchMachine:3140-3150 (only OneMinuteLeft + Countdown); AudioCues:30-38
  - testers: Audio timing cues tell players to push the objective without looking at the timer.
- **AUDIO-10** add P2 S: Grenade fuse warning beep (cue exists, never played)
  - BombBeep is defined (Tick sample, pitch 1.3) but nothing references it. The grenade has throw, bounce and explode sounds only. Play a positional 2-3 beep pattern from landing until the explosion, so players can hear a grenade near them.
  - evidence: AudioConfig:202 (BombBeep); source scan: BombBeep is the only unreferenced cue; StarterPlayer...Controllers.FXController:1452-1465 (onBombEvent: Thrown / Bounced / Exploded)
  - testers: A grenade that kills without warning feels unfair. A beep gives counter-play.
- **AUDIO-11** add P2 S: Ready pings for the grenade / ability cooldowns, and a quest-complete sting
  - Only the Special has a ready cue (SpecialReady sparkle). The G grenade's 10 s cooldown ending is silent. The Quest Completed toast is shown with Sound = false and relies on the coin pickups. Add a soft 'ready' tick on the UI bus for cooldowns, and a short success sting under the quest toast.
  - evidence: StarterPlayer...Controllers.FXController:926 (onSpecialReady only); StarterPlayer...Controllers.QuestController:196 (UiScreens:Show(..., { Sound = false })); memory gameplay-hud-new-plan (10 s X/G cooldowns)
  - testers: Players learn their cooldowns by ear, so they don't have to keep looking at the HUD.
- **AUDIO-12** polish P2 S: Jump pads need their own launch sound
  - A pad launch fires MovementController.Jumped(false), so it plays the same small 'Jump' suction pop as a normal jump. The 40-stud launch deserves a bouncy whoosh, plus a positional version for other players launching.
  - evidence: StarterPlayer...Controllers.MovementController:635-646 (pad launch -> Jumped:Fire(false)); FXController:1244 (onLocalJumped plays "Jump"); ReplicatedStorage.Shared.Config.JumpPadConfig (no sound fields)
  - testers: Pads are a key route on TestingMap. A distinct sound teaches testers what happened.
- **AUDIO-13** add P2 M: Rocket and grenade flight sound
  - RPG rockets and grenades in flight make no sound until they bounce or explode, so an incoming rocket can't be heard. Add a positional whoosh or hiss loop on ProjectileRenderer rockets (AudioController:StartLoop with handle:Set({ Position }) each frame), stopped on Exploded.
  - evidence: StarterPlayer...Controllers.FXController:2427-2431 (ProjectileRenderer.Exploded only shakes); no StartLoop for projectiles in FXController (StartLoop calls only at :1369 ChargerCharge, :1488 StormRain, :1638 local loops)
  - testers: Hearing danger coming is basic shooter readability.
- **AUDIO-14** add P2 M: Map ambience and light reverb
  - No map plays an ambient bed: no Sound in Workspace, and SoundService.AmbientReverb = NoReverb. Between fights the match is dead silent apart from music. Add one ambient loop per map (wind, harbour, crowd hum) on its own bus with a slider, and a mild reverb preset per map.
  - evidence: execute_luau: Sound count Workspace = 0, SoundService.AmbientReverb = NoReverb; PLAN.md §4.13 catalogue lists world ambience (gulls, harbour)
  - testers: Ambience makes the maps feel like places, and quiet stretches otherwise feel empty or broken.
- **AUDIO-15** add P2 M: Low-health warning sound
  - The only damage audio is Hurt per hit (0.25 s gap). Nothing tells you by ear that you are nearly splatted. Add a heartbeat or ink-gurgle loop under about 30% HP, plus a gentle low-pass on the SFX bus (an EqualizerSoundEffect on SFX) that releases on heal or respawn.
  - evidence: StarterPlayer...AudioController.AudioCues:101-110 (damageTaken -> Hurt only); AudioConfig:228
  - testers: Helps new players learn to retreat. Without it, deaths feel sudden.
- **AUDIO-16** add P2 S: Emote wheel and emotes are silent
  - EmoteController and EmoteWheel have no audio references. Add wheel open / hover / select UI cues and a short positional sound per emote.
  - evidence: Source scan: StarterPlayer...Controllers.EmoteController and .EmoteWheel contain no AudioController / Sound / Cue reference
  - testers: Emotes are the social part of a test session. A silent emote feels unfinished.
- **AUDIO-17** fix P2 S: Sounds outside the InkAudio buses ignore the volume sliders (lobby walker, menu fallback)
  - Guess, not yet confirmed. The lobby plate walker is a Humanoid with its state machine on (LobbyWalk only disables a few states), and StarterPlayerScripts has no RbxCharacterSounds override. Roblox's default footstep and jump sounds therefore probably play in the lobby, outside the InkAudio buses, so Master / Effects don't affect them. In matches this is fine (EvaluateStateMachine = false). The MenuSounds fallback also uses Master x Sfx and ignores Interface (UiVolume). Fix: add an empty RbxCharacterSounds, or route walker steps through AudioController, and have MenuSounds follow UiVolume.
  - evidence: StarterPlayer...Controllers.LobbyController.LobbyWalk:461-479; StarterPlayer.StarterPlayerScripts children = only Folder 'Client'; ReplicatedStorage.Shared.Movement.CharacterRig:198 (match rigs: EvaluateStateMachine=false); StarterPlayer...UIController.Menus.MenuSounds:64-67
  - testers: Testers who mute effects still hearing footsteps will report the settings as broken.
- **AUDIO-18** polish P2 S: Switch music on the bar with a riser (final minute, lobby to battle)
  - SetMusic crossfades for 1.2 s at any moment, so the switch to the final track can land mid-phrase. PLAN.md §4.13 asks for switches on the next bar with a riser. Store BPM per track in AudioConfig, delay the swap to the next bar (240/BPM s) from the voice's TimePosition, and play a riser cue over the gap.
  - evidence: StarterPlayer...Controllers.AudioController:759-785 (SetMusic: immediate crossfade); PLAN.md §4.13 'Music switches land on the next bar, with a riser'
  - testers: A small polish that makes the final minute feel like a deliberate escalation.
- **AUDIO-19** add P2 M: Announcer voice for the key match beats (optional)
  - Every call-out (Ready, Go, 1 minute, Overtime, Time's Up, Victory / Defeat) is an APM music hit or a tick. There is no voice. A small set of announcer lines would make objectives and results clearer, especially for testers who don't read the banners. This needs voice recording or licensing, plus audio uploads, which have a quota.
  - evidence: StarterPlayer...AudioController.AudioCues:30-48 (callouts -> music cues); AudioConfig:135-142 (APM stings)
  - testers: Voice call-outs explain the match to first-time players without them having to read the HUD.
- **AUDIO-20** add P2 M: Crate opening show is silent (lobby)
  - The whole crate drop / open / reveal sequence (Client.Crates.CrateShow, CrateReveal, CrateFx, CrateInk) has no sound. Add a landing thud, a latch creak, a rarity-coloured reveal sting and a dupe-refund coin. This is outside gameplay, so do it after the first test unless crates are in the tester build.
  - evidence: Source scan: StarterPlayer.StarterPlayerScripts.Client.Crates.* and Controllers.CrateController.* contain no AudioController / Sound / Cue reference
  - testers: If testers get crates, a silent reveal undercuts the reward moment.

assets:
- SFX | Gun shots (Ink AK, Pistol, Shotgun, Burst Rifle, Sniper, RPG, Roller flick, Slosher, Splatling) | placeholder | P1 | when: Every shot: 2D for your own gun, positional for others (FXController onLocalShot :1530 / remote ShotFired :1434) | look: Per-gun layered shot: mechanical transient + wet ink squirt + short tail; 3-4 variants each; distinct far version for sniper / RPG
- SFX | Reload start / end, weapon switch, empty click | placeholder | P2 | when: Reload begins / completes, slot change, firing with an empty tank | look: Mag-out / mag-in clicks pitched to the reload time, quick holster swish, dry click
- SFX | Sniper charge loop + full-charge chime | placeholder | P2 | when: Holding fire on the Ink Sniper; positional for enemy chargers | look: Rising hum that ends in a bright 'ready' ping
- SFX | Rocket / grenade flight loop | missing | P2 | when: While an RPG rocket or a grenade is in the air (positional, follows the projectile) | look: Hissing whoosh with a slight doppler
- SFX | Explosions (RPG, grenade, Tidal Slam) | placeholder | P1 | when: Exploded / Slam events (positional) | look: Wet ink blast: low thump + splatter tail
- SFX | Ink impacts on surfaces / walls / bodies | placeholder | P2 | when: Paint records and body hits (positional) | look: Small wet splats, a slap on walls, a squish on bodies
- SFX | Hit marker / headshot / kill confirm | placeholder | P1 | when: CombatFeedback for your hits; CombatantEliminated with you as killer | look: Crisp tick that climbs in pitch on a combo, a bright headshot ding, a heavy kill thump + sting
- SFX | Hurt / splatted / ally down / immune | placeholder | P2 | when: DamageTaken, own elimination (with music duck), teammate eliminated, hitting a shielded target | look: Wet hurt splat, gooey splat-out, low bubble for an ally, shield clank
- SFX | Low-health heartbeat / muffle | missing | P2 | when: Local HP under about 30% until healed or respawned | look: Soft heartbeat or ink gurgle loop + low-pass on effects
- SFX | Footsteps (dry / own ink / enemy ink), jump, land | placeholder | P2 | when: Gait steps, jump, landing; positional for others | look: Light shoe steps, wetter on ink, a sticky squelch on enemy ink; pop on jump, thud on landing scaled by speed
- SFX | Slide | missing | P1 | when: Slide start (C) and while sliding | look: Skid / ink-slick whoosh, short loop while it lasts
- SFX | Jump pad launch | partial | P2 | when: Standing on a JumpBoost pad (MovementController pad launch) | look: Springy 'boing' + air whoosh
- SFX | Squid in / out, dive splash, swim and climb loops, enemy-ink sizzle | placeholder | P2 | when: Form changes, diving, swimming in own ink, standing in enemy ink | look: Plunk in, pop out, underwater swish loop, sizzle loop
- SFX | Grenade throw / bounce / fuse beep / explode | partial | P2 | when: Bomb events (G) | look: Throw whoosh, bounce splat, 2-3 warning beeps after landing, blast
- SFX | Specials (Tidal Slam, Ink Tempest) + special ready / activate | placeholder | P2 | when: Special charged, activated (X), slam impact, storm rain / thunder | look: Sparkle on ready, power-up rise on use, deep slam, rain loop + thunder
- SFX | Ability / grenade cooldown ready | missing | P2 | when: The G grenade cooldown ends | look: Soft UI 'ready' tick
- SFX | Super Jump launch / land | placeholder | P2 | when: Teleport from the stage map; positional for others | look: Rising launch whoosh, splash landing
- SFX | Melee swing / hit, gun inspect | placeholder | P2 | when: F melee, V inspect | look: Swipe whoosh, body squish / wall slap; inspect foley
- SFX | Coin pickup / coin splat | exists | P2 | when: Splat coins reaching the player; coin landing | look: Bright 0.5 s coin pickup, pitch rising along a quick run
- SFX | Kill-feat stingers (Double / Triple Splat, Revenge, ...) | missing | P1 | when: HudCallouts KillBanner line or chain take-over | look: Short stinger escalating per chain step
- SFX | CTF flag stingers, ally / enemy variants | partial | P1 | when: Banner FlagTaken / Dropped / Returned / Captured, by TeamId | look: Bright ally version, alarm-like enemy version
- SFX | Match call-outs: Ready, Go, 1 minute, 30 seconds, 10..1, Overtime, Time's Up | partial | P1 | when: Server Notify Callout (MatchMachine) and HUD marks | look: Clear hits / horn, ticking final count, end sting
- SFX | Results show stingers (MVP reveal, drumroll, reveal, Victory / Defeat / Draw, line-up pops, XP ticks, level up) | placeholder | P2 | when: ResultsTimeline.showCues during the round end | look: Cymbal hit, snare roll, reveal crash, win and lose jingles, card pops, ticks
- SFX | Quest completed sting | missing | P2 | when: QuestToast shows | look: Short bright success jingle under the coin eruption
- SFX | Emote wheel + emote sounds | missing | P2 | when: B wheel open / select, emote plays | look: UI ticks for the wheel; a short positional sound per emote
- UI | UI kit sounds (hover, click, confirm, back, error, open / close, splat wipe in / clear, vote tick / lock) | placeholder | P2 | when: Menus, Equip / Loadout screens, SPAWN wipe, map vote | look: Soft wooden clicks, swishes, a wet splat for the wipe
- Music | Lobby loop | partial | P1 | when: Player not deployed (Deployed == false) | look: Calm, upbeat lounge loop, different from the battle track
- Music | Battle loop | placeholder | P1 | when: Phase Playing | look: Energetic loop (about 150 BPM), seamless
- Music | Final-minute / overtime track + riser | placeholder | P1 | when: 1-minute call-out, FinalPhase, overtime; bar-synced switch | look: Higher-intensity lift of the battle theme with a riser into it
- Music | Intro countdown riser | missing | P2 | when: Intro phase into Go | look: Short build-up that lands on the Go horn
- Music | Results / match-end bed | missing | P2 | when: Ended / Results phases under the MVP, judge and top-5 show | look: Light bed ducked under the drumroll and jingle, ending in the win / lose sting
- SFX | Map ambience + reverb | missing | P2 | when: Always while on a map | look: Wind / harbour / distant crowd loop per map, mild reverb
- SFX | Announcer voice lines | missing | P2 | when: Ready, Go, 1 minute, Overtime, Victory / Defeat, flag events | look: Energetic announcer, short lines
- SFX | Crate drop / open / reveal (lobby) | missing | P2 | when: Crate show on the lobby plate | look: Landing thud, latch creak, rarity sting, refund coin
- Other | Volume settings (Master, Weapons, Movement, Effects, Music, Interface) | exists | P2 | when: InkShot Settings, AUDIO section | look: Six sliders applied live through SoundGroup buses

questions:
- What sound direction do you want for the Ivory arsenal guns: soft ink-squirt pops (Splatoon-like, as today), or punchy real-gun shots with an ink layer (RIVALS-like)?
- Where should the tester build's sounds come from: keep the free Roblox library placeholders, render INKWAVE's original synth sounds (PLAN.md §4.13), or buy or commission a sound pack? Audio uploads have a monthly cap.
- Which music do you want for lobby, battle, final minute and results? Keep APM library tracks, pick new Creator Store tracks, or use original music? Should the 17.5 s match-end show have a music bed?
- Do you want an announcer voice for Ready / Go / 1 minute / Victory, or are stingers enough for the first test?
- May the 26 'electronicpingshort' Sounds in SoundService be deleted? Do you know which Studio plugin or tool might be creating them?
- Should CTF flag sounds and kill-feat stingers differ for good news vs bad news, for example an alarm when your own flag is taken?
- Are crates, emotes and the lobby part of the tester build? That decides whether their missing sounds count before the first test.


## HUD: HUD: in-match HUD and gameplay screens (GameplayHUDNew, crosshair, kill feed, damage indicator, TAB scoreboard, stage map / Super Jump, death screen, LoadoutSelect / Equip, judging + results, call-outs, combat text)

- now: The match HUD is the Figma GameplayHUDNew design on StarterGui.UI.GameplayHUDScreen (Layout = GameplayHUDNew). MatchHud.Screens.GameplayHUDNew (2304 lines) draws the roster, Points cards, clock, HP bar, gun row, X/G/Z ability slots, key bar and version line. GameplayScreen draws the kill feed, CrosshairRig, minimap card and overlays. HudCallouts, DamageArcs, EnemyBars and CombatTextScreen draw the rest. MatchHud.wanted (MatchHud:2017-2051) decides which screens show.
- now: Combat feedback already live: crosshair hit tint (white hit, yellow headshot, red splat) with HitMarker / Headshot / SplatEnemy cues (AudioCues:83-130); damage numbers; an incoming-damage arc in the shooter's ink; the enemy-ink border with hit goo; Overlays.LowHealthEdge plus an HP-bar pulse (GameplayScreen:4609-4624); NO INK / RELOAD text (InkWarningModel:51-54); gold and red kill-feed pills; the kill-feat banner; the last-10 s ring; 1 min / 30 s call-outs; CTF team call-outs; the coin feed; Leading!.
- now: Death: the SplattedScreen dispatcher picks SplattedScreenV2 for the InkShot card (MatchHud.Screens.SplattedScreen:37-42). It shows the killer's gun, skin and HP, the lobby-style SPAWN button (grey until ready, SPACE / pad A) and an automatic respawn after the grace. RespawnFlow plays the SplatWipe.
- now: Join and respawn loadout: EquipScreen is LoadoutSelect (EquipViewV3). Picks auto-save, number keys 1-0 pick, Q/E or LB/RB change category, and pad X spawns at join or respawns after a death (EquipController:528-537). A fresh profile owns only InkAK, InkPistol and InkGrenade (ItemCatalog:148-154). Locked tiles show coin prices.
- now: Stage map: StageMapScreen (TeleportingInkShot). Tapping M keeps it open, holding M peeks, X closes, taking damage closes it. Super Jump pins use keys 1-9.
- now: TAB leaderboard: LeaderboardQuestsScreen. Held Tab opens it on keyboard and the BOARD button toggles it on touch (MatchHud:2101-2118). There is no gamepad binding. The Quests panel shares the screen.
- now: Round end: MVP shot, then JudgingMeter bars, then the Top-5 line-up (MatchEndConfig), then MapVotingScreen and the lobby.
- now: UI boot: UiTemplateService moves all of StarterGui.UI, including 48 parked Drafts, to ReplicatedStorage.UITemplates. UiScreens then clones the 21 registered screens. In the latest Studio join log, '[UiScreens] bound 21 designer screen(s) from UITemplates in 15.9 s' and the loading screen finished at 26.5 s ('25.53 Pictures timed out').
- now: All HUD audio cues come from free-library samples in AudioConfig (Samples:124-147, Cues:224-262). Examples: the hit tick is a ping-pong ball sample and the kill confirm is a balloon pop.

- **HUD-1** fix P1 S: Mode name and win condition never appear on the live HUD
  - On the GameplayHUDNew layout the binder hides ModeLabel every frame. GameplayScreen places the runtime 'First to N!' goal inside ModeLabel, so it is hidden too. The template's Top has no GoalLabel, and the Points cards always read 'Points', even in CTF where they count captures. A tester who deploys mid-round, which is the normal path because the lobby SPAWN joins a running round, never learns whether this is TDM or CTF or what score wins. Fix: show a small mode + goal line under the clock (reuse ModeLabel.Mode/Goal; stop hiding it, move it to the clock), and show a 2-3 s mode splash ('CAPTURE THE FLAG - first to 3 captures') on the first deploy of each round. In CTF, rename the Points label to 'Captures'.
  - evidence: MatchHud.Screens.GameplayHUDNew:2193-2196 (ModeLabel.Visible = false every Step); GameplayScreen:884 (_mode = ModeLabel.Mode) and :1040-1046 (copyText(mode,'Goal') parents the goal under ModeLabel); live template Screen.Top children are only Score/Ally/Enemy (Edit inspect); GameplayHUDNew stepPoints:1463-1500 never changes the label; ModeCatalog has Description text the HUD never reads.
  - testers: First-time players can't tell what they are trying to do or how close a team is to winning.
- **HUD-2** add P1 M: CTF has no objective markers, arrows or flag status
  - ObjectiveUpdated is documented as 'Objective state for HUD/markers', but its only client consumer is InputController.FlagCarry, which swaps the B hint to 'Drop'. Nothing shows where either flag is, whether it is home, taken or dropped, who carries it, or where to bring it. The flag is a server placeholder (neon banner on a pole). Add: (a) a flag-status pair beside the Points cards (home / taken / dropped icon per team, carrier's name); (b) a world marker over each flag and carrier in team ink, with an off-screen edge arrow; (c) a 'YOU HAVE THE FLAG - return to base' banner plus a base arrow while carrying; (d) flag icons on the minimap card. CTF is in every map's rotation (TDM + CTF).
  - evidence: ReplicatedStorage.Shared.Networking.Remotes:134; InputController.FlagCarry:6-9 is the only client reader (script_grep 'ObjectiveUpdated'); ServerScriptService.Server.Services.ObjectiveService.FlagVisual:3-7 ('placeholder look ... Clients can render a nicer flag later'); RotationConfig:70-72; console 'CaptureTheFlag on TidewaterPlaza'.
  - testers: Half the rotation is CTF; without markers, testers wander and report the mode as broken or confusing.
- **HUD-3** add P1 M: No first-match teaching; core controls have no on-screen hint
  - The old Onboarding / HowToPlay flow is unreachable because Menus runs in settings-only mode. Its copy is also stale ('the team with the most turf wins'; 'Bomb'). On the HUD the key bar shows only Score TAB, Melee F, Emote B and Menu K. By design (D14), Reload R, Slide C, Inspect V, Lobby L, Squid Shift, Jump and Map/Super Jump have no hint. Add a first-match coach-mark overlay, device-aware through KeyHints: Shoot, Squid to swim and refill, Jump, X Special, G Grenade, M Map / Super Jump, L Lobby. Show it during the first 1-2 deploys and dismiss it after each verb is used. Rewrite the Onboarding tips for TDM/CTF and X/G.
  - evidence: UIController.Menus:28 and :124 (settings-only mode, default RotationConfig.Enabled); Menus.Model.Onboarding:40-83 (Turf War copy); live KeyBar = BoardBtn/MeleeBtn/EmoteBtn/MenuBtn; reference/gameplay_hud_new/build/lead/CHANGES.md table row D14 'Reload / Slide / Inspect / Lobby keep working with no hint'.
  - testers: Testers who have never played a Splatoon-like game won't find squid-swim refill, Super Jump or the special without being told.
- **HUD-4** fix P1 S: Every client downloads 17k unused Draft UI instances; UI bind takes 15.9 s
  - UiTemplateService.Relocate moves the whole StarterGui.UI folder, Drafts included, into ReplicatedStorage.UITemplates. Drafts holds 17,041 of 23,449 UI instances (73%) and 2,453 of 3,322 images, all of which replicate to every client. UiScreens' bind timer, which includes waiting for UITemplates, read 15.9 s in the last Studio join, and the loading screen's picture wait timed out at 25.5 s. On phones this will be longer. Fix: before relocating, have UiTemplateService move Drafts to ServerStorage, or leave it in StarterGui and skip it. The only runtime reader is the Studio-only InventoryController DevBridge 'Mount'; specs read StarterGui in Edit.
  - evidence: ServerScriptService.Server.Services.UiTemplateService:82-99,116-117; UiScreens:260-313 (timer starts before WaitForChild(UITemplates, 20)); Edit count via execute_luau: 'UI total 23449, Drafts 17041 (73%), images 3322 (Drafts 2453)'; console '[UiScreens] bound 21 designer screen(s) from UITemplates in 15.9 s', '[LoadingScreen] V2 Liam: ... 25.53 Pictures timed out, 25.79 ready ... 26.53 done'; InventoryController:1007-1013.
  - testers: Long joins, and timeouts on low-end phones, are the first thing a tester experiences.
- **HUD-5** fix P1 S: Gamepad players can't open the scoreboard or go back to the lobby
  - Scoreboard/Board and Lobby have no gamepad key in KeyHints. MatchHud reads Tab and L straight from the keyboard ('keyboard only for now'), so on a pad the Score and Lobby hints hide and there is no way to see the leaderboard. Bind a pad input. Suggestion: hold D-pad Up for the board (Map already uses View), and add a 'Leave match' row to the Settings panel for pad and touch.
  - evidence: MatchHud.KeyHints:36-37 (Scoreboard/Board Gamepad = ''), :47 (Lobby Gamepad = ''); MatchHud:2094-2118 (boardHeld keyboard only); MatchHud.HudKeycaps:95 ('keyboard only until InputConfig binds Scoreboard').
  - testers: The brief requires full matches on gamepad; pad testers can't check scores or leave.
- **HUD-6** polish P1 S: 'SOON' placeholder ability slot (Z) is on screen and errors when pressed
  - The third ability slot always shows Rain Cloud with a dim icon and 'SOON'. Pressing Z shakes it and plays the error sound. It has no gamepad key. LoadoutSelect also shows two SOON ability slots (Rain Cloud, Splash). For a gameplay test this reads as a broken or locked feature. Either hide AbilityZ and centre X/G for the tester build (one template attribute), or keep it and show a one-line 'Coming soon' tooltip with no error sound.
  - evidence: MatchHud.Screens.GameplayHUDNew:923 (Soon = key == 'Z'), :2005-2007, :2059, :2097-2102 (Refused -> UiFx Error sound); KeyHints:48-49 (Ability2 pad ''); EquipController.EquipViewV3:10, :111-114.
  - testers: Placeholders invite 'this button doesn't work' reports and distract from the gameplay feedback you want.
- **HUD-7** add P1 S: No prompt teaches refilling ink by swimming
  - The LOW INK text was removed at the user's request, so the gauge only pulses red until 'NO INK' appears. A new player has no cue that holding Squid in their own ink refills the tank. Add a one-time contextual tip per session, e.g. 'Hold SHIFT in your ink to refill' with the device's key from KeyHints. Show it the first time NO INK fires, or the first time ink drops below 25% with no swim in the last 10 s. Keep it small, beside the gauge, and never show it again once the player has refilled by swimming.
  - evidence: MatchHud.Models.InkWarningModel:50-54 ('remove the low ink text': Low has no TEXT); memory crosshair-redesign-plan (LOW INK removed 2026-10-12).
  - testers: Running dry with no idea why is the most common new-player frustration in ink shooters.
- **HUD-8** fix P1 M: Run a live verification pass on HUD paths only checked in specs or captures
  - Several flows have never been watched live on the target devices. (1) The InkShot death screen with the lobby SPAWN button: its own live playtest is still owed; the 10-18 LoadoutSelect playtest only saw the card under the respawn picker. (2) The grenade G cooldown on the HUD: a G key press never reached the game in the 10-16 playtest. (3) Stage map motion v2, the Pan 0.17 drift, and Tidewater. (4) The match-end show's framing. (5) Gamepad and phone for the HUD, LoadoutSelect, the map and the death card. Run one scripted session per device (PC, phone emulator, pad) through deploy, a splat, respawn, map + Super Jump, TAB, a CTF capture and round end, with Studio in front. Promote any failure to P0.
  - evidence: reference/deathscreen_inkshot/build/CHANGES.md:90-91,101,162 ('Live playtest: still owed'); reference/gameplay_hud_new/build/lead/CHANGES.md:131 ('A G key press never reached the game ... checked in the specs only'); reference/loadout_select/build/lead/CHANGES.md:114 ('Gamepad, phone sizes and a 4K window live (specs and captures only)'); memory teleport-inkshot-plan ('Gamepad, touch and Tidewater were not checked live', motion v2 'Live check NOT done'); memory match-end-plan ('Not yet verified in a real playtest').
  - testers: These are the screens every tester sees in every match; an unseen layout or input bug would softlock or confuse all of them.
- **HUD-9** add P1 M: No way for testers to report bugs or feedback from inside the game
  - There is no feedback or bug-report entry point. The version line shows place version, country and ping but no server or match id, so a screenshot can't be matched to logs. Add: (a) a short session code on the Version line (the first 6 characters of game.JobId plus the match id); (b) a 'Report' button in the Settings panel and on the results screen, with a keyboard key such as F8, that opens a small form (category, free text, auto-attached map, mode, weapon, device, ping, recent errors) and sends it to the server for storage (DataStore or webhook; owner choice). The HUD side is small; the backend belongs to the tester-infrastructure area.
  - evidence: script_grep '[Bb]ug[Rr]eport' -> no matches; MatchHud.Screens.GameplayHUDNew:2145-2171 (Version = 'v<PlaceVersion> (BETA) • country • ping', no JobId); live Version text 'v12544 (BETA) • United States • 31ms'.
  - testers: The build's goal is to collect tester feedback; without a hook it gets lost or arrives with no context.
- **HUD-10** add P1 S: Testers can only use 3 of the 7 weapons
  - A fresh profile owns InkAK, InkPistol and InkGrenade. Burst Rifle costs 1500 coins, Shotgun 2000, Sniper 3000 and RPG 3500, while a kill pays about 5. LoadoutSelect shows the other four as padlocked tiles with prices, so most of the arsenal and its HUD paths (sniper charge, RPG re-arm, shotgun spread rig) won't be tested. Add a tester switch, such as an ItemCatalog / DataService flag or a tester group rank, that grants every weapon and special, or starting coins. Prefer something that doesn't write permanent ownership to real profiles.
  - evidence: ReplicatedStorage.Shared.Config.ItemCatalog:148-154 (Starter flags and prices); EquipController.EquipViewV3:12-14 (items not owned are locked: padlock + coin price); memory crosshair-redesign-plan ('Live checks still owed: sniper charge, RPG re-arm, shotgun/pistol in hand').
  - testers: Weapon feel and balance can't be tested if most weapons are locked behind a grind.
- **HUD-11** add P1 S: Missing audio for ability ready, kill feats and low health; hit sounds are generic
  - Most HUD moments have sound, but four gaps break the 'every action has audio' bar. (1) The end of an X/G cooldown has only a visual shine; only the refused press plays a sound. (2) Kill-feat banners (Double Splat, Revenge...) play no stinger; HudCallouts plays no sound. (3) Low health has the red edge but no audio cue. (4) The hit and headshot cues are the same ping-pong-ball sample pitched up, which is weak next to the RIVALS-style visuals. Add AbilityReady, KillFeat and LowHealth cues in AudioConfig and fire them from GameplayHUDNew.stepAbilities (ReadyAt edge), HudCallouts:Banner and the LowHealthEdge on-edge. Pick a crisper hit or headshot sample.
  - evidence: MatchHud.Screens.GameplayHUDNew:2013-2014 and :2083 (ready = visual stamp only), :2097-2102 (sound only on Refused); MatchHud.Screens.HudCallouts (no PlaySound / AudioController call); ReplicatedStorage.Shared.Config.AudioConfig:124 (HitTick = 'Ping Pong Ball Bouncing...'), :225-226, :224-235 (no low-HP cue).
  - testers: Audio confirms hits and readiness without looking away from the fight; testers judge 'feel' heavily on it.
- **HUD-12** polish P2 S: The respawn stacks three things on screen at once
  - After a splat, the respawn picker opens 0.76 s later, on top of the InkShot death card, the killer-cam spectate and the SPAWN countdown. Each has its own keys: SPACE / pad A respawns, 1-0 pick, pad X respawns. For a first-time player that is a lot to read in 5-8 s. Options: hold the picker until the card's entrance ends (~2 s), or collapse the picker to the slot row until it's touched, or make the picker opt-in (press a key to change loadout).
  - evidence: reference/loadout_select/build/lead/CHANGES.md, 2026-10-18 on-screen playtest: 'After a death ... the screen opens 0.76 s later, shown with its keys bound over the InkShot death card'; UIController:193-207 (Jump and pad X both respawn).
  - testers: Testers will ask what to press after dying; a clear respawn reduces noise in the feedback.
- **HUD-13** polish P2 S: SOON abilities in LoadoutSelect reuse the real specials' icons
  - EquipViewV3 draws 'Rain Cloud' with the Ink Tempest icon (rbxassetid://91607049072825) and 'Splash' with the Tidal Slam icon (77976707559129). The HUD's own Rain Cloud art is 86076751100347. Testers see two identical icons with different names. Use the HUD's Rain Cloud art and a neutral silhouette for Splash, or hide both (see HUD-6).
  - evidence: EquipController.EquipViewV3:111-114; live template GameplayHUDScreen.Screen.Abilities attributes Icon_InkTempest = rbxassetid://91607049072825, Icon_TidalSlam = rbxassetid://77976707559129, Icon_RainCloud = rbxassetid://86076751100347.
  - testers: Duplicate icons look like a bug and muddy feedback about the specials.
- **HUD-14** polish P2 S: LoadoutSelect's join hint overlaps the lobby's bottom bar
  - Seen live on 10-18 and not changed: the hint line ('Pick your weapons, then your abilities · 1-5 pick · F spawn now') sits over the lobby's Weapons / Inventory icons and the Inventory '!' badge, and Back touches the coin counter. Move the hint above the bar, or hide the lobby bar while the picker is open.
  - evidence: reference/loadout_select/build/lead/CHANGES.md 'Seen on screen, not changed' (2026-10-18).
  - testers: Overlapping text in the first screen after join looks unfinished.
- **HUD-15** add P2 M: Teammates have no names or markers in a match
  - OverheadTitles shows a name only for players with a title; for everyone else the rule is 'Nobody else gets a name (D3)'. Teammates in view get no outline, which appears only while they are hidden behind walls. Testers playing together, or players picking a Super Jump target, can't tell who is who. Add a small team-ink name or chevron over teammates, distance-faded and hidden in squid form like the title rule. Optionally add enemy names only while aimed at.
  - evidence: TitleController.OverheadTitles:6-9 ('Nobody else gets a name (D3)'); CharacterVisualController.Puppet:937-946 (Ally outline only while AllyHidden; 'Off (a teammate in view)').
  - testers: In multi-tester sessions, people need to find friends and call out positions.
- **HUD-16** polish P2 S: Gamepad Start opens Settings and may open the Roblox menu too
  - The lobby routes ButtonStart to Settings, and the code itself notes 'the Roblox menu may open with it'. On console, Start can open both menus. Prefer a non-reserved button for the in-game menu, or open Settings from a HUD button only.
  - evidence: LobbyController:2138-2144; LobbyController.InputRouting:38 (Settings = K, ButtonStart); HudKeycaps:94.
  - testers: Two menus fighting for input is a classic gamepad confusion report.
- **HUD-17** polish P2 M: Phone HUD keeps the full desktop top bar (12 avatar cards)
  - On touch, only the gun row and ability row move (TouchSlots / TouchAbilities). The 6+6 roster cards with headshots and HP, both Points splats, Leading!, the kill feed (5 pills), coin feed and version line all stay at desktop proportions, plus Roblox's move stick and action buttons. On a ~390 px tall phone the top third is mostly roster. Consider a compact touch top bar (team counts or 3 cards a side) and fewer kill-feed rows on touch, then check it at the TouchLayout spec's smallest size.
  - evidence: MatchHud.Screens.GameplayHUDNew:78 (CardsPerTeam = 6), :88-89, :1828, :1975 (only slots and abilities have touch positions); GameplayScreen header (feed keeps 5 rows for 8 s on this layout).
  - testers: Phone testers will report the screen as cluttered and small.
- **HUD-18** polish P2 S: Per-frame config requires and possible per-frame warn spam in the HUD binder
  - stepAbilities calls config('SpecialConfig') and config('SubWeaponConfig') every frame. Each call walks FindFirstChild and runs pcall(require) (cached, but still work on every frame, on phones too). Every Step stage is pcall'd and warns on error, so a broken stage prints a warning every frame and floods tester logs. Cache both configs at bind, and rate-limit the stage warnings to once per stage per 10 s.
  - evidence: MatchHud.Screens.GameplayHUDNew:180-189 (config()), :1977-1978 (called inside stepAbilities each frame), :2212-2216 (warn per failing stage per frame).
  - testers: Keeps frame time and the output log clean, so real tester errors are easy to find.

assets:
- UI | Match HUD (GameplayHUDNew) | exists | P0 | when: Deployed in a round | look: Figma InkShot HUD: 6+6 roster splats, Points cards, clock, HP pill, gun row 110/100, X/G/Z ability slots, key bar, version line
- UI | Mode + goal line and per-round mode splash | missing | P1 | when: First deploy of each round, then always under the clock | look: 'CAPTURE THE FLAG · First to 3' small line under the clock; 2-3 s splash card in team ink on deploy
- UI | CTF flag status widget | missing | P1 | when: CTF rounds, on every ObjectiveUpdated | look: Two flag icons beside the Points cards: home / taken (carrier name) / dropped (return timer), in team inks
- UI | Objective world markers + off-screen arrows | missing | P1 | when: CTF: always for both flags and carriers; base arrow while you carry | look: Billboard flag pin with distance in team ink; arrow clamped to the screen edge when off-screen
- UI | 'You have the flag' carrier banner | partial | P1 | when: Local player picks up the enemy flag | look: Persistent pill 'RETURN TO BASE · B to drop' in the enemy's ink, pulsing
- UI | First-match coach marks | missing | P1 | when: First 1-2 deploys per profile; each mark clears once its verb is used | look: Small device-aware key-cap cards: Shoot, Squid swim/refill, Jump, X Special, G Grenade, M Map/Super Jump, L Lobby
- UI | Refill-ink contextual tip | missing | P1 | when: First NO INK or first <25% ink without swimming in a session | look: One line beside the gauge: 'Hold SHIFT in your ink to refill'
- UI | Crosshair rig + ink gauge + hit tint | exists | P0 | when: Always in a round; tint on hit / headshot / splat | look: Per-class reticle, horizontal team-ink gauge with recharge bubbles, white/yellow/red hit tint
- UI | Damage numbers | exists | P1 | when: Local player damages an enemy | look: Red gradient numbers near the target, stamped
- UI | Incoming damage arc | exists | P0 | when: DamageTaken | look: Jelly arc around the crosshair toward the shooter, in the shooter's ink, fades when they die
- VFX | Enemy-ink border + hit goo + dripping ink | exists | P1 | when: Standing in enemy ink; each hit splashes the side it came from | look: Goo rim in the enemy's ink, drips falling from the tips
- UI | Low-health edge vignette + HP bar pulse | exists | P1 | when: HP at or below 30% | look: Red pulsing screen edges, HP bar red pulse
- UI | Kill feed (gold / red / normal pills) | exists | P1 | when: Any splat | look: Pills slide in top right; gold = your splat, red = you were splatted
- UI | Kill-feat banner | exists | P2 | when: Double Splat, Revenge and other feats | look: Green jelly banner under the top bar, ink-splat motion
- UI | Countdown ring + time call-outs + team call-outs | exists | P1 | when: Last 10 s; 1 min / 30 s; CTF flag events | look: Red ring countdown; slide-in pills; '<Ink> Took Your Flag!'
- UI | Coin feed | exists | P2 | when: Kill / headshot / assist / dominating rewards | look: [+5 Coins] Kill lines stamping in bottom right
- UI | Ability Z slot (Rain Cloud) | placeholder | P1 | when: Always shown | look: Dim icon + 'SOON'; Z press shakes + error sound
- UI | TAB leaderboard | partial | P1 | when: Hold Tab (PC) / BOARD toggle (touch); none on gamepad | look: Teams' sections with Score/Kills/Deaths/Assists, your row highlighted; Quests panel beside
- UI | Stage map / Super Jump (InkShot) | exists | P1 | when: M tap (latch) / hold (peek), View on pad, map card tap on touch | look: Tilting diorama of the real map, teammate pins with key caps, X close
- UI | Death screen (InkShot card + lobby SPAWN) | exists | P0 | when: Local player splatted | look: Card with killer avatar, gun, live HP; grey SPAWN turning lime with countdown; auto respawn
- UI | LoadoutSelect (join + respawn) | exists | P0 | when: Lobby F / SPAWN, and after each death | look: Weapons then abilities slots, rarity-named tiles, padlocks with prices
- UI | Round-end show (MVP, team bars, Top 5) + results | exists | P1 | when: Round ends | look: Splat wipes between the MVP shot, '??' suspense bars and the Top-5 line-up with LOBBY
- UI | In-game Report / feedback form + session code | missing | P1 | when: Settings 'Report' button, results screen, a key such as F8 | look: Small form (category, text) with auto-attached map/mode/weapon/device/ping; JobId code on the version line
- UI | Teammate name / chevron markers | missing | P2 | when: Teammates within range, kid form | look: Small team-ink name + chevron, distance-faded
- SFX | Hit marker tick / headshot ding | placeholder | P1 | when: CombatFeedback on someone else | look: Today: ping-pong-ball sample (headshot pitched x1.55). Wanted: crisp wet 'tik' and a brighter 'ding'
- SFX | Kill confirm | exists | P1 | when: You splat someone | look: Balloon pop sample; wanted: a juicy splat-pop sting
- SFX | Splatted self / hurt / ally down | exists | P1 | when: Eliminated / DamageTaken / teammate splatted | look: Gooey body fall, watery flop, deep bloop
- SFX | Ability ready (X / G cooldown end) | missing | P1 | when: SpecialLockedUntil / GrenadeLockedUntil reached | look: Short rising bubbly 'pop-shing'
- SFX | Ability refused | exists | P2 | when: Press while cooling / SOON | look: Wobble-board error
- SFX | Kill-feat stinger | missing | P2 | when: Kill banner shows (Double Splat, Revenge...) | look: Two-note jingle, rising per streak
- SFX | Low-health warning | missing | P2 | when: HP crosses 30% downward | look: Soft heartbeat / wet thump loop under the music, stops on heal
- SFX | Low ink / no ink | exists | P1 | when: Ink at or below threshold; refused reload | look: Hollow suction blip; error on refusal
- SFX | Match flow: Ready / GO / 1 min / overtime / final count / time's up | exists | P1 | when: Notify callouts | look: APM hits and stings, temple-block ticks
- SFX | CTF flag taken / dropped / returned / captured | partial | P1 | when: Mode banners | look: Reused Alert / Tick / Chime / Cymbal samples; wanted: distinct ally-vs-enemy stings
- SFX | Respawn ready / SPAWN press | exists | P2 | when: Death-screen SPAWN arms / pressed | look: Sparkle (SpecialReady reused) + confirm
- Model | CTF flag + base | placeholder | P1 | when: CTF rounds | look: Today: neon banner part on a white pole, translucent disc. Wanted: inked flag model in team colour with cloth sway and a base pad
- VFX | CTF flag beacon | missing | P1 | when: Flag at home / dropped / carried | look: Vertical team-ink light pillar or ring pulse readable across the map; carrier trail
- VFX | Respawn SplatWipe | exists | P1 | when: Respawn / deploy | look: Five splats of your ink land, a splat-shaped hole blasts open
- Animation | HUD intro / reland motion | exists | P2 | when: Match start (after cover) / respawn | look: Parts land in sequence over ~2 s
- Animation | Ability cooldown liquid | exists | P1 | when: X / G use | look: Dark liquid floods the slot and drains with wave bumps and bubbles, the number stamps each second
- Music | Battle / final-minute / lobby music | partial | P2 | when: Match phases | look: APM 'Up For Anything' (battle), 'Recre Rock' (final); lobby reuses the battle 'Lite' mix slower

questions:
- Is Capture the Flag in the tester rotation? If yes, approve building flag markers, off-screen arrows and a flag-status widget (HUD-2), and say whether they should match a Figma design you'll draw or use a native placeholder look. If no, set the rotation to TDM only.
- The Z slot (Rain Cloud 'SOON') and the two SOON abilities in LoadoutSelect: hide them for the tester build, or keep them as a teaser with a tooltip?
- Should testers get every weapon and special unlocked (or a big coin grant) so all 7 guns get tested? If yes: a tester-only flag (no permanent ownership written), or real grants on their profiles?
- How should tester feedback be collected: an in-game Report form stored server-side (DataStore or webhook), a Discord channel, or an external form linked from the HUD? Is showing a short server/session code on the version line OK?
- Gamepad scoreboard: which button should hold the leaderboard (suggestion: D-pad Up)? Should gamepad and touch players get a 'Leave match' option in Settings since L is keyboard-only?
- Onboarding: a short first-match coach-mark overlay on the HUD, a 'How to play' card in the lobby, or both? Should it show once per profile or for the first few matches?
- At respawn, should the LoadoutSelect picker open automatically over the death card (today), wait until the card has landed (~2 s), or open only when the player presses a key?
- Mode and goal display: OK to put a small 'MODE · First to N' line under the clock plus a 2-3 s mode splash on deploy, or do you want to design these in Figma first?
- The version line shows the player's full country name ('United States') and ping to anyone watching a stream or screen share. Keep, shorten to a code, or remove for testers?


## CHAR: CHAR: Characters, models and animation (avatar puppets, ink backpack, gun models and holds, first-person gun, locomotion/squid/death/spawn animations, emotes, team outlines, overhead titles)

- now: Every combatant is a client-side puppet. Its body is the player's own Roblox R15 avatar: AvatarService builds a cleaned-up template, height-normalised to 5.3 studs, with Back accessories and giant accessories dropped. Bots wear random real users' avatars, or the avatars of the testers' friends. All animation is code keyframes (PuppetAnimator, KidPoser, AvatarRig); the place has 0 Animation instances. Refs: CharacterVisualController:16-26, AvatarService:1-41, AvatarConfig:16-46 and 66-105.
- now: Animations that exist today: idle/walk/run gait with a two-handed chest carry (IK reach), jump/air/landing squash, the kid-to-squid gesture, squid hop/swim/wall-climb/air arc, aim and recoil, grenade windup/throw, Tidal Slam leap/slam, gun inspect (V, replicated via InspectEndsAt), quick melee gun-butt swing (F, replicated via MeleeAt), slide skid (local player only), flinch on HP loss, death (0.1 s swell, then a pop into the goo burst), spawn pop with a 6 Hz protection flash, Victory/Defeat poses. Refs: PuppetAnimator:61-85 and 632-716, CharacterVisualController:548-611, CharacterVisualConfig:115-305.
- now: Gear: the InkBackpack mesh (Canister Ivory/Dark/Glass/Liquid) is cloned at boot by WeaponService:2183-2219. Its liquid is tinted with the team ink and its height follows the ink level (Puppet:728-791). ReplicatedStorage.WeaponModels has 7 Ivory guns (InkAK, InkBurstRifle, InkShotgun, InkSniper, InkRPG, InkPistol, InkGrenade), each with Grip and Grip.Muzzle. None has a Grip.Support attachment; the support hand uses a computed point.
- now: The squid form is code-built from primitives (SquidRig:41-75): an ellipsoid mantle, arrow-head fins, a dark eye mask with eyes, and 6 tentacles in team ink. An unused rigged Ivory squid mesh sits in Workspace.Ivory_Squid_Rigged, with a Squid_Swim_Demo KeyframeSequence in ServerStorage.RBX_ANIMSAVES.
- now: Team readability: each puppet has one Highlight. Enemies get a red outline (only when in view) plus a red fill flash on your hits. Teammates get a green outline only while hidden behind the map; a visible teammate gets nothing. There's a colour-blind palette. Refs: TeamOutline:1-26 and 96-106. Enemy name and health bar show when aimed at or hurt; teammate bars only when hurt (EnemyBars:1-39). There are no plain overhead names (OverheadTitles:9).
- now: Titles: 24 cosmetic titles. They show overhead on a billboard sized in studs, on TAB rows, and in the lobby (TitleController, Client.UI.Titles). Developers get the Developer title on load; admins use `title`.
- now: Emotes: a 6-emote wheel (Wave, Cheer, Dance, Point, Laugh, Salute) on B / D-pad / touch. The server validates them and replicates them through the Player attributes Emote/EmoteAt; every puppet plays them (EmoteConfig:46-68, EmotePoser). They have no sounds and work in match phases only.
- now: First person: ViewGun does bob, run carry, inertia, inspect and a reload dip, but CameraConfig.FirstPerson.StudioOnly = true (CameraConfig:316-319). Testers outside Studio always play in third person.
- now: The lobby plate's walkers are unarmed and use the match follow camera (memory lobby-camera). The pedestal fallback still holds a gun.
- now: No P0 (session-breaking) defect was found in this area; the risks are missing feedback animations, readability, IP look and perf sizing.

- **CHAR-1** add P1 M: Third-person reload animation (and a remote reload sound)
  - Live puppets have no reload pose. PuppetAnimator's actions have no Reload. ReloadEndsAt is read only to drop the first-person ViewGun, and first person is Studio-only. Every gun reloads often: magazines of 1-30 rounds, 1.1-2.4 s reloads, auto-reload 0.2 s after the last shot. Meanwhile the character just stands in the hold. Reload sounds play only in 2D for the local player. Proposal: add a PuppetAnimator "Reload" action driven by each record's ReloadEndsAt, like the inspect. Reuse Showroom.Motion's Reload keys (tilt the mag toward you, mag out, mag in, charging-handle snap), stretched to Magazine.ReloadTime, through the existing applyGunPose path. A shot or a switch cancels it. Also play ReloadStart/ReloadEnd in 3D on remote puppets, at low volume.
  - evidence: ReplicatedStorage.Shared.Characters.PuppetAnimator:68-85 (no Reload action); StarterPlayerScripts.Client.Controllers.CharacterVisualController:981-998 (ReloadEndsAt -> ViewGun only); ReplicatedStorage.Shared.Config.WeaponConfig:170, 210, 266, 398, 466, 525, 583; LobbyController.Showroom.Motion:13-17, 95-100 (Reload keys exist for the display character); AudioConfig:187-191 (reload cues are local 2D)
  - testers: Reloading is the most frequent action after shooting. Without a body tell, testers can't read 'he's reloading, push now', and their own reload feels like the gun froze.
- **CHAR-2** fix P1 S: Other players' slides are not animated
  - Only the local player's puppet gets the "Slide" pose. FXController sends it from MovementController.SlideChanged for localId() only. The server only grants the speed envelope and replicates nothing. Everyone else sees a slider run at up to 38 studs/s (1.6x run speed) in the normal run cycle, which looks like a speed hack. Fix: on a granted RequestSlide, the server writes a record attribute (e.g. SlideAt). CharacterVisualController plays "Slide" {Active} for SlideConfig.Duration, exactly like applyMelee/MeleeAt. Add a short skid sound and the ink kick for remote slides too: there's no slide cue in AudioConfig today.
  - evidence: StarterPlayerScripts.Client.Controllers.FXController:2403-2410; ServerScriptService.Server.Services.MovementValidationService:338-354 (grant only, no attribute); CharacterVisualController:558-574 (the MeleeAt pattern to copy); ReplicatedStorage.Shared.Config.SlideConfig:41-47, 72-87
  - testers: Slide is a core GameplayNew move (C / LB / touch). Seeing enemies skate in a run cycle reads as lag or cheating and gets reported as a bug.
- **CHAR-3** fix P1 S: Avatar pre-warm and puppet pool are sized for 5v5, but TestingMap is 10v10
  - CharacterVisualConfig.Avatar.CacheSize, Prewarm.WarmSize, Pool.Prewarm and MaxPooled are all 12. The spec that guards them uses 2 x RotationConfig.MinTeamSize (5) + 2 = 12. TestingMap sets its own MinTeamSize = 10, which means 20 combatants. On those rounds about 9 bot avatars are cloned and enter the Workspace at the Intro (the config's own note puts that at 10-18 ms each), and puppets get built (2-9 ms each). That brings back the round-start stutter Chat 48 removed, worst on phones. Fix: size these values to 2 x (largest per-map MinTeamSize) + 2 = 22, or derive them, and make the spec read the per-map maximum. PLAUSIBLE: not measured live; check CharacterVisuals stats (UpdateMs, Built) at a TestingMap Intro.
  - evidence: ReplicatedStorage.Shared.Config.CharacterVisualConfig:60-80, 348-354; ServerStorage.Tests.Characters.AvatarCache.spec:347-356; ReplicatedStorage.Shared.Config.RotationConfig:72 (TestingMap MinTeamSize = 10), :86 (MinTeamSize = 5)
  - testers: A hitch at the start of every 10v10 round is the first thing a tester feels, and phone testers feel it most.
- **CHAR-4** add P1 S: Visible teammates have no marker
  - TeamOutline.style returns "Off" for a teammate in plain view. Nobody gets an overhead name unless they have a title. A teammate's bar shows only while they are hurt. Bodies are random real Roblox outfits with no team colour; only the small backpack liquid carries the ink. A new tester can only learn the rule 'no red outline = friend'. Add an always-on, small marker over visible teammates: a team-ink chevron, or their name in team ink, fading with distance. Optionally add a team-ink band on the avatar (glove, armband or pack glow) so allies read from behind. Keep the enemy rules as they are.
  - evidence: StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline:96-106; TitleController.OverheadTitles:9 ('Nobody else gets a name'); UIController.MatchHud.Screens.EnemyBars:28-33; AvatarConfig:66-105 (bots wear real avatars)
  - testers: Testers who have never seen the game will shoot at, or hesitate on, teammates. 'Who is on my team?' is a top first-session complaint in team shooters.
- **CHAR-5** fix P1 M: Carried CTF flag is a laggy server placeholder that clips the backpack
  - The carried flag is a set of server-side anchored Parts: a 9-stud white pole plus a neon banner. ObjectiveService re-places them at the server's root CFrame each step, offset (0, 1, 1.2), so they sit inside the 2.7-stud backpack. Because they follow the server copy of the root, the flag probably trails the client-interpolated puppet. That is most visible on the carrier's own back, where the puppet uses client prediction (likely, not verified live). The flag also stays at kid height when the carrier turns squid. CTF is one of the two modes in the rotation. Fix: draw the flag on the client from ObjectiveUpdated, attached to the carrier puppet's back (SquidTop in squid form), with a team-ink banner, a small sway and a carrier highlight; keep the server parts for the dropped and home states only.
  - evidence: ServerScriptService.Server.Services.ObjectiveService:223-238; ObjectiveService.FlagVisual:3-7, 72-74; ReplicatedStorage.Shared.Objectives.FlagConfig:62-70; ReplicatedStorage.Shared.Config.RotationConfig:70-72 (CTF in rotation)
  - testers: The flag carrier is the most important character on screen in CTF. A pole stuck through the backpack that lags behind its carrier looks broken.
- **CHAR-6** fix P1 L: Squid model and ink-tank look are Splatoon's registered silhouette (IP)
  - The squid form has arrow-head fins, a mantle with an eye mask and tentacles, plus the glass ink-tank backpack and the hold-Shift form change. The IP plan lists these as high risk: the squid character design mark 7,583,228 and patent '986. Outside testers can record and post footage. Decide before the test: (A) the IP plan's recommended Ink Surge (no squid: the avatar slides with an ink spray); (B) Goo Form (a shapeless blob); or (C) keep it for a strictly closed test, with no recording allowed. The unused Ivory_Squid_Rigged mesh is still a squid, so it doesn't fix the risk.
  - evidence: ReplicatedStorage.Shared.Characters.SquidRig:41-75; reference/ip_safe_redesign/PLAN.md lines 31-34, 166, 175, 202, 228-286; Workspace.Ivory_Squid_Rigged + ServerStorage.RBX_ANIMSAVES (unused)
  - testers: Testers are the first outside eyes. A takedown or an IP report during the test would end it, and the squid is the most recognisable Splatoon element in the game.
- **CHAR-7** polish P1 S: Run the owed live checks for character features
  - Several character features were built and spec-tested but never checked live: (1) the Weapons/Integration/InspectLive spec and a 2-player inspect check; (2) titles: an overhead close-up, squid form on SquidTop, two players, and low graphics quality, plus whether a title and the enemy-bar name overlap above one head; (3) remote melee, emote and inspect on a second client; (4) a perf capture of the CharacterVisuals folder attributes (UpdateMs, Parts, Active) on a phone in a 10v10 round. Record the results in one checklist before testers arrive.
  - evidence: reference/gun_inspect/CHANGES.md ('Not yet run: Weapons/Integration/InspectLive'); memory titles-plan ('Not yet checked live: a clean overhead close-up, squid SquidTop, two players, low graphics quality'); CharacterVisualController:832-844 (stats attributes)
  - testers: These features are on every screen and replicate between clients. A multi-client bug found by testers costs a whole session of feedback.
- **CHAR-8** polish P2 S: Hit flinch is not directional
  - When a record's HP drops, CharacterVisualController plays Flinch with only {Amount}. PuppetAnimator can push the torso away from the attacker when given From, but without it every hit knocks the body straight back, wherever the shot came from. Pass From (the CombatFeedback source position, or the attacker's root) so hits read as coming from a side. Optionally add a small stagger step on big hits (RPG, shotgun close).
  - evidence: CharacterVisualController:603-609; ReplicatedStorage.Shared.Characters.PuppetAnimator:698-715
  - testers: Directional hit reacts tell both shooter and victim where damage came from: cheap, clearer combat feedback.
- **CHAR-9** fix P2 S: Special-ready glow and low-ink cue missing on the worn backpack
  - Puppet.SetSpecialReady switches Neon on the code-built tank's ink part. That tank is hidden whenever the InkBackpack is worn, which is always, and the backpack's liquid keeps SmoothPlastic. So the pack never lights up; only the whole-body Highlight pulse remains. There's also no low-ink blink on the pack (INKWAVE blinks at 3.2 Hz). Fix: drive the backpack liquid's material/colour (Neon pulse at GlowHz) for special-ready, and a blink when ink < 20 %.
  - evidence: StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet:572-579 (tank only), :774-781 (backpack liquid SmoothPlastic), :1139-1141 (tank hidden under the backpack); CharacterVisualConfig:376-386
  - testers: In third person your back is always on screen. A glowing pack is the in-world 'special ready / out of ink' signal.
- **CHAR-10** add P2 M: Weapon-switch draw animation on live puppets
  - Changing slots (1-4, wheel, LB/RB, grenade G) swaps the held model the same frame, with no motion. Showroom.Motion already has a 0.6 s Draw (the gun swings up from low right with a small overshoot), used only by the lobby display character. Play it on live puppets when Weapon<ActiveSlot> changes, through the same gun-pose path as the inspect.
  - evidence: CharacterVisualController header :9-12 (model = active slot item); LobbyController.Showroom.Motion:13, 79-83
  - testers: Instant model pops look unfinished. A draw also shows enemies that you just switched guns.
- **CHAR-11** polish P2 M: One generic hold for every gun; no authored support points
  - KidPoser and PuppetAnimator have no per-weapon hold. The RPG (3.3 studs) is carried like the AK, the sniper has no cheek weld, and only the pistol has a listed support point. None of the 7 WeaponModels has a Grip.Support attachment, so the left hand uses a computed point under the barrel. Add Grip.Support attachments to each model and a small per-archetype hold table (rifle chest, pistol two-hand low, RPG shoulder, sniper cheek), including the aim offset.
  - evidence: WeaponModels inspection (7 models, Support=false); CharacterVisualConfig:197-218 (Support.Points only for InkPistol); ReplicatedStorage.Shared.Characters.KidPoser (no weapon-specific branches)
  - testers: Distinct silhouettes let players tell an RPG or sniper threat at a glance.
- **CHAR-12** polish P2 S: Clipping pass across avatars
  - Known or likely clips: (1) the inspect's first side passes behind the ink tank (gun-inspect preview note); (2) in third person the gun has no wall pull-back, since ViewGun's Clearance is first-person only, so barrels go through walls when hugging cover; (3) long hair, capes and Waist accessories go through the 2.7-stud backpack, because only the Back type is dropped; (4) the CTF flag pole goes through the pack (CHAR-5). Build a 10-avatar sheet (bots' random looks) at idle, run, aim, inspect and emote. Tune Backpack Gap/Lift, add accessory types to DropTypes, and nudge the inspect's FirstSide yaw.
  - evidence: memory gun-inspect-plan ('first side partly behind the ink tank'); CharacterVisualController.ViewGun:16-17; AvatarConfig:36-46; CharacterVisualConfig:376-386
  - testers: Clipping is the most screenshotted kind of visual bug in tester feedback.
- **CHAR-13** fix P2 S: Source art models left unanchored in Workspace
  - Workspace holds Ivory_Arsenal_Library (14 colliding unanchored mesh parts, 49 studs wide), InkBackpack (4 parts, authored 29 studs tall), Ivory_Squid_Rigged and KoiCrate. They sit next to Workspace.SpawnLocation at about (250, 2.5, 830), inside TidewaterPlaza's bounds (over the sea). They replicate to every client and fall under physics after boot. The only runtime reader is WeaponService.prepareBackpackTemplate. Move them to ServerStorage and point Backpack.Source there, the same as the live audit's Workspace.Model fix.
  - evidence: execute_luau inspection of Workspace (unanchored=14/4/3/3, CanCollide true); ServerScriptService.Server.Services.WeaponService:2183-2219; CharacterVisualConfig:370-378; reference/live_audit_2026-10-12/FINDINGS.md (Workspace.Model precedent)
  - testers: Less join-time download and replication, and no stray props falling near the default spawn.
- **CHAR-14** add P2 S: Emote sounds and lobby emotes
  - The 6 emotes are silent: AudioConfig has no emote cue and EmoteController plays none. They also only work in Intro/Playing/FinalPhase, not on the walkable lobby plate where testers hang out between rounds. Add a short sound per emote (a wave whoosh, cheer pop, a 4-beat loop for Dance, a laugh-like squish, a salute snap) on the SFX bus, positional for other players. Allow the wheel on the lobby plate for LobbyWalk walkers.
  - evidence: ReplicatedStorage.Shared.Config.EmoteConfig:46-53, 64; ReplicatedStorage.Shared.Config.AudioConfig:160-288 (no emote cue); StarterPlayerScripts.Client.Controllers.EmoteController:1-42
  - testers: Social moments drive retention in playtests. A silent emote feels like a placeholder.
- **CHAR-15** add P2 S: Hidden weapons without models are reachable in Gun Game and rooms
  - SwellRoller, TidebucketSlosher and GyreSplatling are hidden catalog items with no WeaponModels entry. They are still in the Gun Game ladder and in QueueConfig.FallbackWeaponIds. If testers reach Gun Game (a private room or the GAMEMODES plate), they hold the placeholder weapon at those steps. Either hide Gun Game and rooms for the test, or remove these ids from the ladder.
  - evidence: ReplicatedStorage.Shared.Config.GunGameConfig:28-38; ReplicatedStorage.Shared.Config.QueueConfig:355-365; ReplicatedStorage.WeaponModels (7 models only); ItemCatalog:211 (SwellRoller hidden)
  - testers: A grey stand-in gun reads as a broken build.
- **CHAR-16** fix P2 S: Bots wear real users' and testers' friends' avatars with their real headshots
  - Bots dress as random real Roblox users, or (40 % while humans are present) as the testers' own friends. They show those users' headshots (AvatarUserId) and carry made-up names, with no bot marker. In a test, players may believe they are fighting real people, which skews feedback on difficulty and netcode, or may be confused to see a friend's look on a bot. For the tester build, consider AvatarConfig.Friends.Enabled = false and a small BOT tag in the TAB board / kill feed.
  - evidence: ReplicatedStorage.Shared.Config.AvatarConfig:66-105; ServerScriptService.Server.Services.AvatarService:16-38
  - testers: Feedback is only useful if testers know whether they faced bots or humans.
- **CHAR-17** add P2 S: Idle fidgets and life when standing still
  - The idle stance is only breathing. INKWAVE had 7 timed fidgets: mask adjust, weapon twirl, shoulder look, stretch, tank tap, toe bounce, ink shake. Add 2-3 short code-keyframe fidgets after 4-8 s idle in the lobby and between fights (a gun check, a tank tap, a shoulder roll), cancelled by any input.
  - evidence: docs/inkwave-review/07-characters-animation-showcase.md §4 Idle; ReplicatedStorage.Shared.Characters.KidPoser (no fidget layer)
  - testers: The lobby plate and respawn moments show characters standing still. Small fidgets make the build feel finished.
- **CHAR-18** add P2 M: First-person view gun has no arms, recoil kick or draw
  - ViewGun floats the held gun with no hands. Its inputs have no Fire/recoil, switch or throw, so shots don't kick the model and grenades/melee have no first-person motion. First person is Studio-only today (FirstPerson.StudioOnly), so this matters only if first person is opened to testers.
  - evidence: StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun:54-86; ReplicatedStorage.Shared.Config.CameraConfig:316-319
  - testers: Only relevant if first person ships to testers; otherwise it can wait until after the first test.

assets:
- Animation | Locomotion: idle breath, walk/run gait, two-handed chest carry | exists | P0 | when: Every kid-form frame on the ground | look: Soft-knee idle, stride cycle 3.4-7.6 studs, lean/bank into turns, gun across the chest with both hands on it while moving
- Animation | Jump / air / landing squash | exists | P0 | when: Jumped / Landed events (root vertical speed) | look: Stretch on take-off, tuck at apex, crouch-squash on landing scaled by fall speed
- Animation | Kid-to-squid transform gesture + squid hop/swim/wall/air | exists | P0 | when: Squid hold (Shift / pad / touch), swimming, wall climbing, swim-jumps | look: Kid dips and shrinks 0.1 s while the squid pops up with a stretch wobble; hops on dry ground, undulates just under the ink, belly to the wall when climbing
- Model | Squid form | placeholder | P1 | when: Whenever a combatant is in squid form | look: Team-ink ellipsoid mantle, arrow-head fins, dark eye mask, 6 tentacles (primitives); IP-sensitive silhouette
- Animation | Aim, fire recoil, aim-hold | exists | P0 | when: Fire / AimStart / AimEnd actions | look: Gun arm raised along aim pitch/yaw, a recoil spring kick per shot, aim held 0.5 s after the last shot
- Animation | Third-person reload | missing | P1 | when: Record ReloadEndsAt in the future (R, empty magazine auto-reload), for every combatant | look: Gun tilts toward the body, mag drops out, new mag jolts in, charging-handle snap, back to aim; stretched to the gun's ReloadTime (1.1-2.4 s)
- SFX | Remote reload sounds | partial | P1 | when: Another combatant starts/finishes a reload | look: Quiet 3D pump + dry click at the reloading player's gun (today's ReloadStart/ReloadEnd cues, positional)
- Animation | Remote slide skid | partial | P1 | when: Any player's slide (C / LB / SLIDE), seen by other clients | look: Low skid: knees bent, body tilted back, legs stop striding for 0.45 s
- SFX | Slide skid sound | missing | P1 | when: Slide start (local and remote) | look: Short wet skid / whoosh with a tail, on the Movement bus
- Animation | Weapon draw on slot switch | missing | P2 | when: Weapon<ActiveSlot> changes (1-4, wheel, LB/RB, G) | look: 0.6 s swing up from low right into the aim with a small overshoot
- Animation | Grenade windup / throw | exists | P0 | when: G hold and release; InkTempest canister throw | look: Arm cocks back while held, overhand throw 0.42 s with release at 0.14 s
- Animation | Quick melee gun-butt swing | exists | P1 | when: F / R3 / touch MELEE (replicated via MeleeAt) | look: 0.25 s wind-up, 0.07 s strike, hold, 0.28 s recover
- Animation | Gun inspect (V) | exists | P2 | when: V / D-pad down / touch INSPECT (replicated via InspectEndsAt) | look: 3 s: lift, show one side, flip, show the other side, swing back; camera push-in
- Animation | Hit flinch (directional) | partial | P2 | when: HP drops on any combatant | look: Torso snaps away from the attacker's side, head whips, small stagger on big hits
- Animation | Death swell + pop | exists | P0 | when: Combatant splatted (Died event) | look: Body puffs up 18 % for 0.1 s, then pops into the team-ink goo burst
- Animation | Spawn pop + protection flash | exists | P0 | when: Respawn / Spawned | look: Avatar rises out of the ground with an overshoot pop; white fill flashes at 6 Hz while protected
- Animation | Super Jump flight + Tidal Slam leap/slam | exists | P1 | when: Super Jump launch; Tidal Slam Rise/Slam phases | look: Squid arc, kid form back at 82 % of the flight; leap rise pose then a dive smash
- Animation | 6 match emotes | exists | P2 | when: Emote wheel (B / D-pad / touch) | look: Wave, Cheer (hopping fist pumps), Dance (hip sway groove), Point, Laugh, Salute; free hand gestures, gun stays in hand
- SFX | Emote sounds | missing | P2 | when: An emote starts (local and others in earshot) | look: Wave whoosh, cheer pop, 4-beat dance loop, giggle-squish laugh, salute snap
- Animation | Victory / Defeat results poses | exists | P1 | when: Round-end show / results podium | look: Victory hops and waves; defeat slump/sway
- Animation | Idle fidgets | missing | P2 | when: 4-8 s without input (lobby plate, between fights) | look: Gun check, tank tap, shoulder roll, cancelled by any input
- Animation | Per-weapon hold profiles | missing | P2 | when: Holding RPG / sniper / pistol | look: RPG on the shoulder, sniper cheek to the scope, pistol two-hand low ready
- Model | Player avatars (own R15) and bot avatars | exists | P0 | when: Every combatant's kid form | look: Player's own Roblox avatar normalised to 5.3 studs; bots wear random real users' or friends' avatars; generated plain avatar / Mannequin fallback
- Model | Ink backpack | exists | P0 | when: Worn by every kid puppet | look: Ivory canister with glass window; liquid in team ink, height = ink level
- VFX | Backpack special-ready glow + low-ink blink | partial | P2 | when: SpecialReady true / ink below ~20 % | look: Liquid turns neon and pulses at 1.6 Hz; blinks at ~3 Hz when low
- Model | 7 gun models (AK, Burst Rifle, Shotgun, Sniper, RPG, Pistol, Grenade) | exists | P0 | when: Held in the active slot; kill feed / HUD renders | look: Ivory/Dark two-tone meshes at hand size with Grip + Muzzle
- Model | Grip.Support attachments on every gun | missing | P2 | when: Two-handed hold / reach IK | look: Authored left-hand point under each handguard
- Model | Swell Roller / Tidebucket Slosher / Gyre Splatling | missing | P2 | when: Gun Game ladder steps, room fallback weapons | look: Roller drum, bucket, gatling, matching the Ivory style
- Model | CTF flag carried on the back | placeholder | P1 | when: A combatant carries a flag | look: Client-side team-ink banner on a short pole clipped to the backpack, swaying with the run; SquidTop in squid form
- UI | Team outlines (red enemies, green hidden allies, red hit fill) | exists | P0 | when: Live match phases while deployed | look: Red outline on enemies in view, green through-wall outline on hidden teammates, solid red flash on your hits; colour-blind palette
- UI | Visible-teammate marker | missing | P1 | when: A teammate is on screen and not hidden | look: Small team-ink chevron or name over the head, fading with distance
- UI | Enemy / teammate overhead health bars with names | exists | P1 | when: Enemy aimed at or hurt; teammate hurt | look: Thin bar with name, drain ghost and hit flash
- UI | Overhead titles | exists | P2 | when: Combatant with a TitleId | look: Animated name plate sized in studs above the head; LOD by distance
- UI | Emote wheel | exists | P2 | when: B / hold D-pad down / touch EMOTE | look: 6-option radial wheel, pop in 0.16 s
- Animation | First-person view gun (bob, run carry, inertia, inspect, reload dip) | partial | P2 | when: CameraView First (Studio only) | look: Gun bottom right, swaying with steps and turns; no arms
- SFX | Footsteps, jump, land, squid in/out, swim loop | exists | P0 | when: Footstep / Jumped / Landed / FormChanged events | look: Dry/wet/enemy-ink steps, suction pop jump, stomp land, kerplunk dive, pop-out
- SFX | Inspect handling clicks | exists | P2 | when: Gun inspect beats | look: Soft weapon handling clicks at 35 % volume, local only

questions:
- Squid and IP: for the closed test, do we keep today's squid, ink-tank backpack and hold-Shift transform, or start the IP plan's D1 first (Ink Surge with no squid, or Goo Form)? Can testers record or stream?
- Bots' looks: keep bots in random real users' avatars and in the testers' own friends' avatars, or turn Friends off and/or add a visible BOT tag so feedback separates bots from people?
- Visible teammates: which marker do you want? An always-on name in team ink, a small chevron, a thin permanent green outline, or a team-colour band or glove on the avatar?
- Should first person stay Studio-only for testers? If it opens up, first-person arms, recoil and draw move up to P1.
- Will testers be able to reach Gun Game or private rooms, where the hidden Roller, Slosher and Splatling have no models? Or is the test TDM and CTF rotation only?
- Animation pipeline: keep code keyframes (today's way, no assets), or start authoring Roblox AnimationTracks for reload, draw and per-gun holds? The rigged Ivory squid already has an Animation Editor save.


## VFX: VFX: shots, impacts, splats, muzzle, squid dive/swim, Super Jump, death goo, coins, specials, grenades, hit flashes, outlines, screen effects

- now: Shot look is complete for every gun in rotation (InkAK, BurstRifle, Shotgun, Sniper, RPG, Pistol). It is built from the commSplats2 pack in Client.Rendering.ProjectileRenderer.ShotVfx (2446 lines), tuned in Shared.Config.ShotVfxConfig (1169 lines): round trail + ink head + drips, surface splat + globs, body burst, a muzzle shot that rides the visible barrel (ShotVfxConfig:792-833 has measured Tips for all 6 WeaponModels guns), sniper ribbon + charge orb, and rocket / grenade / canister ink carriers. Every ink colour goes through ShotVfx.paintTint (ShotVfxConfig:1161-1165), so VFX match the ground paint for all inks; the colour-blind remap reaches the VFX too, because InkPalette overrides the PaintOwners values on the client (InkPalette:5-19).
- now: FXController (2520 lines) turns game events into recipes. All 25 FXConfig.Recipes use the new ink look (FXConfig:418-642): the death goo burst in the killer's ink with 1/3 the victim's own (FXController:705-805), squid form / dive / emerge / swim and wall wakes / emerge drips (1051-1279), respawn pop, special-ready sparkle + glow trickle, hit sparks, grey immune sparks, dry-fire sputter, jump/land splashes in ink, the coin drop (FXController.CoinDrop) and the quest coin eruption (QuestBurst).
- now: Screen effects: FXController.ScreenFx (kill-confirm edge flash in your ink, hurt contrast pulse, GO pop, respawn pop, submerged ink tint, explosion blur) and FXController.SpeedLines (swim / slide streaks). The live HUD template (GameplayHUDScreen, Layout=GameplayHUDNew) also has Overlays.LowHealthEdge, Screen.EnemyInkBorder (+ GameplayScreen.HitInk goo) and Screen.IncomingShot.Indicator.
- now: Utilities and specials: SubSpecialController.BombVisuals draws the grenade model, arc preview, danger ring, fuse beeps and bounce splats. SpecialVisuals draws the Tidal Slam swirl shockwave + glob ring at 'Impact' (SpecialVisuals:225-241) and the Ink Tempest canister, cloud and teardrop rain (242-264). MapController.JumpMarkers draws the Super Jump marker column, flight trail and landing splash through ShotVfx Field/PlaySet.
- now: Characters: CharacterVisualController.TeamOutline draws enemies red only when in view, allies green only when hidden, and a red fill flash on your hits. It has a colour-blind palette and a 27-Highlight budget (CharacterVisualConfig:89-100). There is also a spawn-protection flash (PuppetAnimator.SetSpawnProtected), a death swell-and-pop (CharacterVisualConfig.Death) and an ink tank on the back that shows the fill level.
- now: Quality tiers: FXConfig.Quality (Low / Medium / High: counts, distances, effects per frame, banks) and ShotVfxConfig.Quality (impacts per frame, glob/drip/goo budgets, death-goo MaxLive 60/140/260). 'Auto' only follows Roblox SavedQualityLevel and otherwise falls back to Medium (Quality.lua:24-42, FXConfig:124). Graphics Quality is a setting in the live InkShot settings (InkShotLayout:125). DiagnosticsController reports FPS + ping + the setting to AnalyticsService.
- now: Verification so far: specs (ShotVfx, Quality, CoinDrop, FxUnits, TrailNearFade) plus bot-round playtests of shots, squid, deaths, coins, Super Jump and the muzzle. Never seen live (per reference/vfx_audit, squid_vfx, death_vfx, muzzle_vfx CHANGES): Ink RPG fireball, Tidal Slam, Ink Tempest, wall dives, Low/Medium tiers, death-goo frame time. Bots' muzzle shots fall back to the splash on ~27 % of shots.
- now: Nothing in the VFX area can crash or softlock a session: every recipe / ink line is pcall-wrapped (FXController:484-518, 1865-1877) and purely cosmetic. No P0 found.

- **VFX-1** add P1 M: Tidal Slam has no wind-up / armor / landing telegraph
  - Activation only plays the SpecialActivate sound (FXController:1476-1477). Rise and Slam only switch puppet poses (SubSpecialController:481-485), and SpecialVisuals reacts to 'Impact' alone. The slammer is Armored x0.25 and deals 360 damage inside 12.8 studs, yet enemies see nothing that warns them before the shockwave. Add, in the pack look: (1) a launch splash + ripple at the feet on 'Rise'; (2) an ink glow / gathering specks on the body while it hangs, plus an armor shimmer (Highlight fill pulse) for the whole special; (3) speed streaks on 'Slam' (the fall); (4) a danger ring on the ground under the slammer during hang and fall, sized to KillRadius / Radius. Reuse ShotVfx sets (JumpRipple, Glint, TrailDrops) and the grenade's DangerRing, so no new art is needed.
  - evidence: FXController:1467-1508 (Activate = sound only); SubSpecialController:479-485; SpecialVisuals:221-266 (only Impact/Throw/Cloud/CloudEnd); SpecialConfig:63-73 (ArmorMultiplier 0.25, DamageMax 360, KillRadius 12.8); INKWAVE reference/inkwave/src/fx/fx.js:1950-1989 had slamLaunch/slamCharge/slamFall; fxHooks.js:447-448
  - testers: Testers get one-shot by a slam they never saw coming and report it as unfair or as a bug. A readable telegraph turns that into a moment they can counter.
- **VFX-2** add P1 L: CTF flag is a server placeholder with no pickup/drop/capture VFX
  - The flag is FlagVisual's anchored pole + Neon banner + disc, created on the server and moved by ObjectiveService.followCarriers to the carrier's SERVER root CFrame (ObjectiveService:223-238). The visible body is the client puppet, so the carried flag probably trails or stutters behind it; this is a guess and was not seen live. FXController has no objective hook at all (onNotify handles only QuestComplete and the GO call-out), so Taken / Dropped / Returned / Captured get the HUD line and a UI sting but nothing in the world. Add: a client-rendered flag that rides the puppet's back attachment; an ink pillar beacon over the flag / carrier, seen through walls, in the flag team's ink (ShotVfx Field like the Super Jump marker); a pickup burst, a drop splash, a return 'whoosh' at home and a big capture burst + swirl ripple at the base. CTF is in the rotation on all three maps.
  - evidence: ServerScriptService.Server.Services.ObjectiveService.FlagVisual:3-7, 43-81 ('placeholder look', 'Clients can render a nicer flag later'); ObjectiveService:223-238; FXController:1580-1596 (no Flag* handling); RotationConfig:70-72 (TeamDeathmatch + CaptureTheFlag on every map); console this session: 'flag Flag1 captured by combatant 2'
  - testers: Half the rotation is CTF. Testers have to find the flag, see who carries it and feel a capture land, and today that relies on HUD text and a cymbal.
- **VFX-3** polish P1 M: Phones run Medium VFX by default; no device rule or FPS governor
  - Quality.resolve picks a tier from the GraphicsQuality setting or Roblox SavedQualityLevel, and when it is Automatic (the usual phone case) it falls back to AutoQuality.Default = 'Medium'. There is no touch/device rule (PaintRenderer has one, FX does not) and no frame-time downgrade. Medium keeps the death-goo trails (Goo MaxLive 140, 3 full bursts), 6 banks, 10 full impacts a frame, drips and glow trickles. The 10v10 TestingMap with bots is the worst case. Plan: (a) for touch-only devices on Auto, use Low (or a 'MediumLite'); (b) add a governor that drops one tier when the average FPS stays under ~40 for 5 s and restores it after a minute above 55; (c) measure on a real mid-range phone in a 10v10 bot round before testers arrive.
  - evidence: FXController.Quality:24-42; FXConfig:124 (AutoQuality Default Medium), FXConfig:126-175; ShotVfxConfig:1109-1146; PaintRenderer:77-82 (device rule FX lacks); reference/death_vfx/CHANGES.md and memory death-vfx-plan ('Not verified live: frame time'); RotationConfig:72 (TestingMap MinTeamSize 10)
  - testers: Phone testers are part of the bar. Frame drops in a busy fight read as 'the game lags' and hide every other kind of feedback.
- **VFX-4** polish P1 S: VFX pools aren't pre-warmed: first death / big impact may hitch
  - ShotVfx creates its pooled parts, banks and emitters lazily. The death-goo build recorded that 'the first burst of a fresh ShotVfx creates ~290 parts, which stalled Edit mode once'. Puppets, avatars and audio samples are pre-warmed, but ShotVfx and FXController.Particles are not (no Warm/Prewarm in either). On a phone, the first kill of the match (goo burst + coins + kill flash) is when a hitch would happen. Fix: during Loading / Intro, build the goo bit pool, glob and drip pools, and both team inks' banks at the common buckets, spread over several frames.
  - evidence: reference/death_vfx/CHANGES.md 'Preview lessons' (~290 parts on the first burst); script_grep '[Ww]arm' finds pre-warm only in CharacterVisualController/AvatarKid/AudioController, none in ShotVfx or FXController.Particles
  - testers: A stutter on the very first splat lands on the most important feedback moment and makes the game feel unoptimised.
- **VFX-5** polish P1 M: Run a recorded VFX checklist playtest (PC + phone) before testers
  - Several effects have only passed specs or Edit previews: the Ink RPG fireball, Tidal Slam shockwave, Ink Tempest cloud/rain, wall dives, far squid-glob thinning, the Low/Medium tiers, death-goo frame time and wall/air deaths. Bots fall back to the old muzzle splash on ~27 % of shots, cause unknown. Do one scripted bot-round pass with DevBridge 'Play' + Stats per recipe, on High and on Low. Capture each moment as a short clip for the plan, and diagnose the bot muzzle fallback while doing it.
  - evidence: reference/vfx_audit/CHANGES.md ('Not seen in this playtest: an Ink RPG fireball… Tidal Slam or Ink Tempest'); reference/squid_vfx/CHANGES.md 'Not verified live'; memory death-vfx-plan 'Not verified live'; memory muzzle-shot 'bots fall back ~27 %, undiagnosed'
  - testers: Testers will hit every one of these in their first few matches, and anything broken or ugly will be the first feedback they give.
- **VFX-6** fix P2 S: Slam boom/shake/blur fire at the fall's start, mid-air
  - FXController plays the Explosion recipe (mist, blur 0.8, shake 0.6) + SpecialSlam sound + shake(1) on the 'Slam' phase. TidalSlam fires 'Slam' when the fall BEGINS, at the slammer's feet up in the air (TidalSlam:12, :152). The ground hit is 'Impact', which SubSpecialController shakes again and where SpecialVisuals draws the shockwave. Result: the boom and blur come early, ~12 studs up, and the shake is applied twice. Move FXController's 'Slam' branch to 'Impact' (or drop its shake) so the sound, blur and swirl land together.
  - evidence: FXController:1478-1483; ServerScriptService.Server.Services.SpecialService.TidalSlam:12 ('"Slam" (the fall begins), "Impact"'), :152; SubSpecialController:490-494; SpecialVisuals:225
  - testers: The slam's payoff feels off-beat: the boom comes before the ink hits the ground.
- **VFX-7** fix P2 S: Grenade explosions shake the camera twice
  - On BombEvent 'Exploded', FXController plays the Explosion recipe, which carries Shake = 0.6. SubSpecialController also calls CameraController:AddShake(definition.Camera.Shake = 0.6) for the blast BombVisuals returns. CameraEffects.addShake adds trauma, so a nearby grenade gets about twice the tuned shake. Keep one source, e.g. pass NoShake from FXController.
  - evidence: FXController:1462-1463 + FXConfig:577-585 (Explosion Shake 0.6); SubSpecialController:445-452; BombVisuals:402-415 (returns the blast on Exploded); CameraController.CameraEffects:59-68 (additive Pending)
  - testers: Too much shake on every grenade (players throw them often: InkCost 50, 10 s cooldown) is tiring and makes aiming feel bad.
- **VFX-8** add P2 S: Enemy-ink step and footsteps have no world VFX
  - Standing in enemy ink gives the sizzle loop, a StepEnemy footstep sound, the EnemyInkBorder UI and the puppet's struggle pose. In the world nothing shows. FXController.footstep only plays audio. INKWAVE drew sticky strands + sizzle bubbles under a kid in enemy ink, ink drops + ripples on own ink and dust puffs on dry ground. Add a cheap 'sizzle' set (rising bubbles + small strands in the enemy ink, ~9/s, local + near remotes) and ink footstep drops on High. Both reuse the pack emitters.
  - evidence: FXController:1686-1720 (footstep = play(cue) only); FeedbackMap:270-288 (sizzle loop); reference/inkwave/src/fx/fx.js:1489-1525 and 2159-2172; fxHooks.js:380-385
  - testers: New players don't know why they suddenly slowed down and lost health. Seeing your feet sizzle in the enemy's colour teaches the core ink rule.
- **VFX-9** add P2 S: Headshot hits look the same as body hits
  - CombatFeedback carries Zone = 'Head'. AudioCues plays a pitched ding and CombatTextScreen colours the number gold, but FXController.onCombatFeedback plays the same HitSpark for every zone. Add a 'Crit' set (brighter, white-cored sparks + a small star pop at the head) when payload.Zone == 'Head'.
  - evidence: FXController:1285-1308 (no Zone branch); AudioController.AudioCues:94-97; UIController.MatchHud.Screens.CombatTextScreen:652
  - testers: Seeing a headshot in the world rewards accuracy and teaches that heads take more damage.
- **VFX-10** add P2 S: Jump pads launch with no effect of their own
  - A pad launch fires the ordinary MovementController.Jumped(false), so the player gets the normal jump pop and no VFX. Add a launch burst (an upward ink-coloured or white geyser + swirl ripple on the pad), a short whoosh, and a soft idle shimmer on pads so testers can tell they are interactive. TestingMap with pads is in the rotation.
  - evidence: MovementController:627-647 (ApplyImpulse then Jumped:Fire(false)); RotationConfig:72; memory jump-pads
  - testers: Testers won't find or understand the pads without a visual cue, and a launch with no feedback feels like a physics glitch.
- **VFX-11** polish P2 S: Quick Melee: no swing arc and a placeholder whoosh
  - The hit smack exists (pack ink splat + globs, MeleeConfig.Vfx). The swing has no arc/streak, though, and its sound is the Roller flick placeholder (Sounds.Swing = 'RollerFlick'). Add a short ink-coloured arc ribbon (reuse the Beam ribbon / MuzzleShot streak look) and a dedicated swing sound.
  - evidence: ReplicatedStorage.Shared.Config.MeleeConfig:66-79
  - testers: A missed melee shows nothing, so testers can't tell whether F did anything.
- **VFX-12** polish P2 S: Fixed red/green outlines clash with some team inks
  - Enemies are always outlined (255,36,36) with a red hit fill, and hidden allies green, whatever the match palette. In AquaCherry (#ff4150) and BubblegumMint (#18d48c) one team's own ink is red or green, so 'red = enemy' contradicts a red own team, and a green ally outline matches the Mint team. Options: outline in the enemy's ink colour, use palette-aware outline colours, or drop the two clashing palettes for the test.
  - evidence: CharacterVisualConfig:89 (EnemyColor), TeamOutline:46-51; TeamConfig:66-72 (palettes)
  - testers: Friend-or-foe has to read instantly. A mismatch causes friendly hesitation and 'I thought they were on my team' feedback.
- **VFX-13** polish P2 S: Base forcefields: no team colour, no feedback when shots stop
  - Every visual round stops at a base panel (WorldQuery), but the panels are the map-authored white ForceField material with stripes for both teams, and nothing reacts where a shot dies on them. Tint each panel in its team's ink and play a small ripple / ImmuneSpark where rounds hit a panel. The look is a guess from BaseFieldConfig.Build (TestingMap's authored look); check on each map.
  - evidence: ReplicatedStorage.Shared.Config.BaseFieldConfig:70-72 (Shots stop), 112-122 (white ForceField build look)
  - testers: Testers shooting into a base see their ink disappear with no reason and report it as a hit-registration bug.
- **VFX-14** add P2 M: Multi-kill and match win only show in the HUD
  - Every local kill gets the same KillFlash + FOV punch (FXController:768-774), whether it is a Double, Triple or Quad Splat (KillFeats is HUD-only). The match end has the MVP show and a sting but no world moment. Options: let the edge flash and punch grow with the chain; play a team-ink burst/confetti over the winning team at TimesUp. The owner has been trimming slime from the HUD, so ask first.
  - evidence: FXController:754-777; UIController.MatchHud.Models.KillFeats:7, 27; memory match-end-plan
  - testers: Peak moments drive 'that was fun' feedback; today they look the same as an ordinary kill.
- **VFX-15** add P2 S: No water splash for sea deaths or rounds falling into water
  - TidewaterPlaza has open sea, and a fall into it counts as a death ('The sea' in the feed). That death plays the normal goo burst at the event position, and rounds that drop into the water play nothing. INKWAVE had waterSplash for sea splats and waterPlop for rounds. Add a white water column + ring for sea deaths and a small plop for rounds.
  - evidence: script_grep 'WaterSplash' = none; reference/inkwave/src/fx/fxHooks.js:186, 510; GameplayScreen:24 ('The sea')
  - testers: Falling off the map with an ink burst in mid-air looks wrong and confuses the cause of death.
- **VFX-16** polish P2 S: Killer's camera not kept clear of point-blank death goo
  - CameraSafe (keep goo off the lens) is only on for the VICTIM (FXController:707, 717). The goo strings reach ~10 studs (death-vfx D3), so shotgun or melee kills at 1-3 studs can throw goo across the killer's view just when they need to see the next enemy. Turn on CameraSafe (or thin the strands) whenever the burst is within ~6 studs of the camera. This is a guess and needs checking in a playtest.
  - evidence: FXController:705-718; memory death-vfx-plan (D3 ~10 studs, D5 camera-safe for own death only); MeleeConfig:46 (Range 2.6)
  - testers: Losing sight right after a kill makes the next fight feel unfair.
- **VFX-17** fix P2 S: Three pack textures by other creators have no fallback
  - The swirl ring (125371106485273, purpl3_dev), the specks (13332328212, PrimeVoxel) and the teardrops (8271975883, Yuruzuu) are used by nearly every effect, but Fallbacks only covers the splat flipbook and the glowspark. Two pack images from other creators already failed in the group game ('no permission'). Re-upload these three originals to the game's account, as was done for the other two.
  - evidence: ShotVfxConfig:95-102 (texture ids + authors), 674-688 (Fallbacks for 2 only); memory shot-vfx (two pack textures failed with 'no permission')
  - testers: If Roblox permissions change, swirls, specks and teardrops vanish from every impact at once with no error.
- **VFX-18** fix P2 S: Stray unanchored import models sit in Workspace
  - Edit-mode Workspace holds KoiCrate (3 parts), Ivory_Squid_Rigged (315 descendants), Ivory_Arsenal_Library (14 parts) and InkBackpack (4 parts), all unanchored and visible, plus a default SpawnLocation, at roughly x 130-270, z 830-870. That is inside TidewaterPlaza's 2048-stud bounds (centre 0,13,0), so they replicate and fall in every server, as the VFX pack did before it was moved. Move them to ServerStorage. Not strictly VFX, but found in this audit.
  - evidence: execute_luau inspection of Workspace children (unanchored=3/3/14/4) and ServerStorage.Maps.TidewaterPlaza bounding box; memory shot-vfx (pack 'unanchored parts fell in every playtest')
  - testers: Random falling guns or crates seen from the map edge look broken and waste physics on phones.
- **VFX-19** add P2 S: Diagnostics can't tie tester FPS to device or VFX tier
  - ReportClientDiagnostics sends Fps, Ping and the GraphicsQuality SETTING (usually 'Auto'). It does not send the resolved FX tier, the device class (touch / gamepad / desktop) or the VFX load (ShotVfx Goo / Blobs / Banks). Add those fields so the team can see from tester data whether phones need a lower tier.
  - evidence: StarterPlayer.StarterPlayerScripts.Client.Controllers.DiagnosticsController:56-70; AnalyticsService:19, 59
  - testers: Testers won't say 'low FPS on the death goo'. The telemetry needs to say it for them.

assets:
- VFX | Ink shot trail + head + drips | exists | P0 | when: Every ink round (local predicted and remote ShotFired) | look: Glossy ink blob with the pack's tapered TrailUno ribbon in paint-matched team ink, shedding small falling ink-mesh drips; near end hidden in first person
- VFX | Surface impact splat | exists | P0 | when: Round hits floor/wall/ceiling | look: Flat splat flipbook on the surface + camera-facing splat + teardrops + 2-4 ink globs; wall/floor sound split
- VFX | Body hit burst / confirmed hit sparks | exists | P0 | when: Any hit near camera (HitSplash) / my confirmed hit (HitSpark) | look: Swirl ring + small splat + glowing sparks + teardrops thrown back toward the shooter; enemy outline flashes solid red
- VFX | Headshot crit spark | missing | P2 | when: CombatFeedback Zone == 'Head' | look: Brighter white-cored spark star + tiny ink crown at the head, slightly bigger than the body spark
- VFX | Immune / blocked spark | exists | P1 | when: Hit on spawn-protected / invulnerable / base-sheltered target | look: Grey sparks, no ink, shield-impact tick
- VFX | Muzzle shot on barrel | exists | P0 | when: Every gun shot | look: Quick splat flash + teardrop spikes + swirl ring at the visible barrel tip, short streak along the shot, occasional drip
- VFX | Sniper charge orb + laser sight + beam ribbon | exists | P1 | when: InkSniper charging / firing | look: Ink orb growing at the muzzle, ink laser line seen by enemies, fading dripping ribbon on fire
- VFX | Ink RPG rocket + fireball | partial | P1 | when: InkRPG shot / explosion | look: Ivory rocket with ink nose, flame/smoke trail; fireball of Roblox fire/smoke/sparks + white flash + pack ink burst
- VFX | Grenade throw/bounce/danger ring/explosion | exists | P0 | when: G throw, bounce, fuse, Exploded | look: Ivory grenade with ink band, ink carrier trail, bounce splats, filling danger ring + beeps, big pack splat + swirl + specks + mist + blur
- VFX | Tidal Slam launch / hang glow / fall streaks / danger ring | missing | P1 | when: SpecialEvent Activate/Rise/Hang/Slam | look: Launch splash + ripple; glowing ink gathering around the body and an armor shimmer while hanging; speed streaks while falling; ground danger ring at KillRadius/Radius
- VFX | Tidal Slam shockwave | exists | P1 | when: SpecialEvent Impact | look: Flat pack swirl ring as wide as the blast + ring of ink globs + big impact splat
- VFX | Ink Tempest canister, cloud and rain | partial | P1 | when: SpecialEvent Throw/Cloud/CloudEnd | look: Ink-trailing canister, team-tinted puff cloud drifting, pack teardrop rain with small splats underneath, thunder + rain loop
- VFX | Squid form / dive / emerge splashes + wakes | exists | P0 | when: Form change, dive, emerge, ledge pop, swimming | look: Crown of 22 ink globs, pale swirl rings, bubble rings; wake rings/globs on floor ink, teardrops on walls; drips after emerging
- UI | Swim speed lines + submerged tint | exists | P1 | when: Swimming fast in own ink / slide start | look: Ink-white streaks gathering at screen edges, slight ink tint + saturation
- VFX | Enemy-ink sizzle at feet | missing | P2 | when: Standing/moving in enemy ink (KidEnemyInk / SquidEnemyInk) | look: Small rising bubbles + sticky strands in the enemy's ink around the feet (~9/s), alongside the existing sizzle loop and border
- VFX | Ink / dry footstep splashes | missing | P2 | when: Foot contact (puppet Footstep event) | look: Own ink: 2-4 tiny drops + ripple; dry: faint dust puff (High only)
- VFX | Jump / land splashes | exists | P1 | when: Jump or land on ink | look: Teardrops + swirl ripple in the ink colour under the feet
- VFX | Death goo burst + swell | exists | P0 | when: CombatantEliminated / puppet Burst | look: Body swells 0.1 s then pops: burst swirl + splat at the chest, ~12 goo strings with trailed heads in the killer's ink (1/3 victim ink), ripple on the floor/wall, mist; SplatBig
- VFX | Water splash / plop | missing | P2 | when: Death by falling into the sea; rounds dropping into water | look: White water column + ring for a body, small plop for rounds
- VFX | Coin drop, ground splat, pickup | exists | P1 | when: My splat / assist (coins), Headshot/Dominating bonus fountain | look: Gold coin art bursting in arcs with trails, gold ground splats, fly-in pickup sparkles, rising-pitch coin sound
- VFX | Respawn pop + screen respawn flash | exists | P1 | when: AnimationEvent Spawned after a death | look: Big swirl ripple, upward splash, shiny specks on the pad; brief brightness pop; Respawn chime; SplatWipe reveal (UI)
- VFX | Spawn-protection flash | exists | P1 | when: SpawnProtected attribute (1.6 s) | look: Puppet flashes at 6 Hz while protected
- VFX | Special ready sparkle + glow trickle | exists | P1 | when: SpecialReady false->true; while ready | look: Specks + ripple on ready, one rising speck per trickle in the player's ink, chime
- VFX | Super Jump charge / marker / flight / landing | exists | P1 | when: SuperJumpEvent Charge/Launch/Land | look: Launch splash up + ripple, dotted teardrop arc + goo trail, ink-column landing marker with rising specks, big landing splat + glob ring
- VFX | Slide kick-up | exists | P2 | when: Slide start (C) | look: Ink kicked up at the feet + speed-line burst
- VFX | Quick Melee smack + swing arc | partial | P2 | when: F melee swing / hit | look: Hit: small body splat + 5 globs (exists); swing: short ink arc ribbon across the gun's path (missing)
- SFX | Quick Melee swing whoosh | placeholder | P2 | when: Melee swing start | look: Short gun-butt whoosh, lower and heavier than the roller flick
- VFX | Dry-fire sputter | exists | P1 | when: Trigger pulled with no ink | look: Grey teardrop sputter at the barrel + dry click
- Model | CTF flag (pole + banner + base) | placeholder | P1 | when: CTF rounds: standing at home, carried, dropped | look: Client-rendered ink flag riding the carrier's back attachment, waving banner in the flag team's ink, glowing home pad
- VFX | Flag beacon + pickup/drop/return/capture bursts | missing | P1 | when: ObjectiveUpdated / Notify Banner FlagTaken/Dropped/Returned/Captured | look: Ink pillar over the flag/carrier seen through walls; pickup splash ring; drop splat; home return swirl; big capture burst + ripple at the base
- VFX | Base forcefield team tint + hit ripple | partial | P2 | when: Base panels always; a shot stopped by a panel | look: Panels tinted in their team's ink with the moving stripes; small ripple / grey spark where a round dies on them
- VFX | Jump pad launch burst + idle shimmer | missing | P2 | when: Launch from a JumpBoost pad; pads idle | look: Upward geyser + swirl ripple on launch, soft rising specks above idle pads
- SFX | Jump pad launch whoosh | missing | P2 | when: Jump pad launch | look: Rising airy whoosh + spring thump (reuse the Launch sample pitched up)
- UI | Kill-confirm edge flash + FOV punch | exists | P0 | when: My splat | look: Screen edges flash in my ink for ~0.5 s, quick FOV kick, kill pop sound
- UI | Multi-kill escalation | missing | P2 | when: Double/Triple/Quad Splat chain | look: Edge flash grows thicker / longer with the chain, slightly bigger punch (HUD banner already exists)
- UI | Hurt pulse, incoming-shot indicator, hit goo border, low-health edge | exists | P0 | when: DamageTaken / low HP | look: Contrast pulse + shake on heavy hits, directional indicator, enemy-ink goo at the screen edge, pulsing low-health edge below 30 %
- VFX | Hurt drips on damaged characters | missing | P2 | when: Any combatant below ~90 % HP | look: Occasional drops of the attacker's ink running off the body, faster as HP drops
- VFX | Team outlines | exists | P0 | when: Live round | look: Red outline on enemies in view, green outline on hidden teammates, colour-blind palette option
- VFX | Match win ink celebration | missing | P2 | when: TimesUp / Results for the winning team | look: Burst of the winning team's ink confetti / splats over their base or across the screen before the MVP show
- UI | GO pop | exists | P1 | when: Notify Callout Go | look: Saturation pop + FOV punch with the horn

questions:
- Tidal Slam telegraph: should enemies get a loud warning (danger ring on the ground + armor glow on the slammer for the whole special), or only a subtle glow? It decides how fair the 360-damage slam feels.
- Team outlines are fixed red (enemy) / green (hidden ally) on every palette. Keep that, switch to the enemy's ink colour, or drop the AquaCherry and BubblegumMint palettes for the test?
- Should phones (touch-only, 'Auto' graphics) default to the Low VFX tier, and can an automatic FPS-based downgrade change the VFX tier mid-match?
- CTF flag: do you want to design the flag model and beacon (Figma/Blender), or should we build an ink-look flag + pillar from the existing VFX pack? Should a carried flag be visible through walls to everyone?
- Headshots, multi-kills and the match win: add world/screen VFX for them, or keep them HUD-only? You have been trimming added slime from the HUD.
- Reduce Motion is ignored game-wide. Should testers get a 'screen effects' toggle (shake / flashes / speed lines) for comfort, separate from the Camera Shake slider?
- Can the stray imported models in Workspace (KoiCrate, Ivory_Squid_Rigged, Ivory_Arsenal_Library, InkBackpack, SpawnLocation) be moved to ServerStorage or deleted?
- Will testers ever play in first person? It is Studio-only today, and that decides whether muzzle globs and point-blank death goo near the camera need extra tuning.

