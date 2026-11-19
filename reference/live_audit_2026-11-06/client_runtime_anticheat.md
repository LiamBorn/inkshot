# Client runtime + anti-cheat: live vs Studio (audit 2026-11-06)

Auditor: client runtime / anti-cheat. Read-only: no Studio edits, no playtests, no spec runs. Studio WIP
(`2e70ede5…`), Edit mode, plus the Studio and Player logs in `~/Library/Logs/Roblox/` and the user's Roblox settings
files (`~/Library/Roblox/GlobalBasicSettings_13.xml` = Player, `…_13_Studio.xml` = Studio).

Scope: features added or changed since the 10-12 audit. The 10-12 fixes were re-checked and are intact:
- `SecurityConfig` NonEvidenceCap 45 (:212), LagArtefacts (:229-250);
- Ignore.Allowed still has RequestCharacterState / AimUpdate / MapReady (:281-292);
- `PlayerConfig.Movement.Validation.MaxStall = 3` (:210);
- maps and characters Persistent (`MapManager:225`, `CharacterService.KeepStreamed:21`).

Line numbers are the real script lines (script_read), unless marked as a log line.

---

## 1. Live-only: confirmed

### C1 (M): the parked Drafts screens (15,407 instances) are replicated to every client on every join and teleport
- **Evidence**
  - `StarterGui.UI` has 22,622 descendants. `UI.Drafts` is 15,407 of them (59 parked screens, 761 distinct image ids).
    The live screens are much smaller: GameplayHUDScreen 1,076, WeaponsScreen 846, and so on.
  - `UiTemplateService.Relocate` (`ServerScriptService.Server.Services.UiTemplateService:82-98`) moves the WHOLE
    `StarterGui.UI` folder, Drafts included, to `ReplicatedStorage.UITemplates` at server boot. So every client
    downloads it while joining.
  - No runtime code reads Drafts: every match for "Drafts" in client, shared and server code is a comment.
  - For comparison, ReplicatedStorage has 664 instances, ReplicatedFirst 508, and the biggest map is about 380 parts.
- **Live symptom**
  - The live "Join snapshot timer" for lobby joins keeps growing: 2.3 s (10-20), 4.5 s (10-22), 7.6 s (10-28),
    11.4 s (10-30), 18.9 s (11-07 00:39).
  - The 11-07 match-server teleport took 16.4 s; earlier teleports took 0.3-1.6 s.
  - This goes with Drafts growing (every Figma import parks one more copy). It is a correlation: the timer also
    counts the Persistent map.
  - Every match teleport and every return to the lobby downloads the folder again. Phones pay the most in join time
    and memory.
- **Studio repro:** Play Solo replicates locally, so it never shows. In a playtest (Client), run
  `#game.ReplicatedStorage.UITemplates.Drafts:GetDescendants()`: it should return about 15.4k.
- **Fix sketch:** in `Relocate`, move `source.Drafts` to ServerStorage (or destroy it) before
  `source.Parent = destinationParent`. Or keep Drafts out of StarterGui.UI. The swap / rollback scripts run in Edit
  mode against StarterGui.UI, so they are unaffected.

### C2 (L): the loading screen's "Pictures" stage times out on a cold cache. Pictures pop in; nothing stays blank
- **Evidence**
  - Stage `Pictures` has `Timeout = 6` (`ReplicatedFirst.LoadingScreen:548` lobby, `:560` match).
  - `LoadingController:144-160` (`pollPictures`) finishes the stage only when `UiScreens:InspectPreload()` is Done.
  - `Client.UI.UiPreload` warms every bound designer screen + gun models, 40 at a time (`:33`), in tree order. The
    visible lobby screen gets no priority.
- **Live logs:**

  | Session | Pictures stage | UiPreload |
  |---|---|---|
  | 11-07 00:39, lobby (Player_e28c1, log line ~256) | `2.18 Lobby, 8.29 Pictures timed out, … 10.12 done` | `preloaded 582 UI asset(s) in 16.1 s (2 failed)` |
  | 10-28, lobby | `10.40 Pictures timed out` | |
  | 10-22, match server | `6.84 Pictures timed out` | |
  | Warm cache | done in 2-5 s | 576 assets in 3.6 s |

  The preload has grown from 463 assets (10-20) to 582.
- **What times out:** the background warm-up of all 25 designer screens' pictures, not the lobby itself.
  - After 6 s the screen reveals anyway (9.2-10.1 s).
  - Roblox still fetches any picture when it is first drawn, so nothing stays blank.
  - On a first join (and on phones), lobby art can pop in during the first ~6 s after the reveal, because the
    preload queue competes with it for bandwidth.
  - A screen first shown before the queue ends (≈16 s on the user's M2 Mac) can also pop in: for example a fast
    deploy, then a death screen.
  - The 2 failures are not named. A retry runs after RetryDelay 5 s, and the warm run had 0 failures, so they were
    probably timeouts.
- **Fix sketch:**
  - Preload the screen that is about to show first (LobbyScreen; the HUD on a match server), then the rest.
  - Log the failed ids once.
  - Optionally use Timeout 10 on a first join only.
- **Studio:** never reproduces (local and cached content).

### C3 (L): an Ignored player cannot leave a live match back to the lobby
- **Evidence:**
  - `SecurityService:Admit` (`:595-612`) drops everything not in `Ignore.Allowed` once the player reaches Ignore.
    This only happens live: `IsEnforcing` (`:587-589`) is false in Studio, since `EnforceInStudio = false`
    (SecurityConfig:271).
  - `Ignore.Allowed` (`SecurityConfig:282-291`) has RequestLeaveQueue, RequestSaveSettings and
    RequestSaveKeyBinds, but not:
    - `RequestLeaveMatch`: the HUD's L, the death screen's LOBBY (pad Y / tap) and Menus' quit
      (`MatchService:172-178`);
    - `RequestMapVote`: the vote's LOBBY, `MatchTripController` → `MatchPlaceReceiver.Leave` (`:857-886`).
- **Live symptom:** a player at Ignore on a match server presses LOBBY and nothing happens.
  - They stay until the match ends; `ReturnAll` is server-driven, so that still works.
  - Or they leave Roblox through the Esc menu.
  - Settings saving and matchmaking LEAVE do pass.
- **Why only L:** Ignore needs evidence-class reports (NonEvidenceCap), so honest players rarely get there. S1 below
  is the one honest path.
- **Studio repro:** `SecurityService:SetPolicyOverrides({ Actions = { EnforceInStudio = true } })`, push the player
  to Ignore with spec-style reports, then press L.
- **Fix sketch:** add `"RequestLeaveMatch"` to `Ignore.Allowed`. Its handler still runs LeaveRules, and its rate is
  2 / 0.2 s. Optionally also allow `RequestMapVote` (cosmetic, rate-limited).

---

## 2. Live-only: suspected

### S1 (M): honest players can collect Movement.Flight *evidence*. The bots' Flight reports show the mechanism
- **What the Studio log shows:** bots only, every report "from server". Examples:
  - `Medium Movement.Flight … combatant 7: airborne 7.3s, 4.7 studs up, no fall`;
  - heights 4.0-8.7 studs, durations 1.5-15.4 s;
  - a few `inf studs up` (no walkable ground within ProbeLength 64);
  - on both Tidewater and TestingMap: Studio logs 11-05 `_47b56` (lines ~7339-14139) and 10-28 `_440d6`.
- **Why bots are not scored:** `SecurityService` report with `player == nil` only logs (`:393-398`).
- **Why bots trip the check:**
  - Bots run the same CharacterDriver + MovementCore as clients (`Server.Bots.BotBody:3-16`).
  - Their motor keeps its *predicted* state when the validator rejects or demotes it (backoff, then resync).
    Human clients do exactly the same (`MovementController:21-24`).
  - The bot brain climbs walls in squid form (`Navigator:314`, "inks the wall and swims up it").
  - When the server's wall-ink probe (`MovementValidator.FriendlyWallNear`) disagrees, the server state becomes
    SquidAir while the body keeps climbing. The same logs have
    `SquidSwimming with no friendly ink under it: demoted to SquidAir`.
  - The Flight check (`MovementValidator:1136-1163`) exempts only:
    - the WallSwim profile;
    - grace / exempt / Locked states (`:758-763`);
    - jump-pad launches.
  - It does not exempt bots or a just-demoted state: only the sustained-speed check skips ServerDriven (`:1085`).
  - A second possible cause is the round collider (Radius 1.52, `PlayerConfig:53`) wedged on geometry that the 9-ray
    foot probe (ring 0.96, `:58`) doesn't count as walkable.
  - Read-only, I could not tell which cause it is.
- **Would a human be scored? Yes.** `Movement.Flight` is **Plausibility**:
  - Hard (counts toward a kick), Promotable, not in LagArtefacts (SecurityConfig:151).
  - Each report adds 4 points. While the condition lasts there is about one report per HoverTime (1.5 s).
  - Each report distrusts the player, and a carried CTF flag drops (`ShouldDropCarried`).
  - Rough thresholds, with a 60 s half-life, counting time in the condition:

    | Level | Score | Time in the condition |
    |---|---|---|
    | Throttle | 50 | ~20 s |
    | Ignore | 90 | ~40 s |
    | Kick | 140, with 60 evidence | ~80 s |

  - Live latency widens the client/server ink disagreement: the client's ink is the PaintController replica, which
    arrives a ping later (`MovementController:17-18`). This is the live-only part.
  - No human Flight report appears in the Studio logs. The scripted hunts don't wall-swim much.
- **Studio repro:**
  - In a playtest, `SecurityService:SetReportListener` (`:664`) logs each Flight report together with the root
    position, `CharacterService:GetState`, and `MovementValidationService:GetGroundSample`.
  - Then wall-swim a human at those spots with `EnforceInStudio = true`.
- **Fix sketch:**
  1. Add the position and state to the Flight detail, to find the spots.
  2. Don't report Flight within RecentStateWindow after the server demoted or rejected that combatant's squid / wall
     state, or report it as Lag there.
  3. Consider Noise class + LagArtefacts for `Movement.Flight` when the last state request was refused.

### S2 (L): live mouse look = InkShot sensitivity × the player's Roblox Camera Sensitivity
- `InputController:617-618` reads `UserInputService:GetMouseDelta()`, and `InputProcessor:841` scales it by
  `DegreesPerPixel × MouseSensitivity` (InkShot's own setting).
- Roblox's documentation says GetMouseDelta is already scaled by the user's Roblox sensitivity.
- The user's Player has `MouseSensitivity 0.84` (and `MouseSensitivityFirstPerson 0.84`); Studio has `1.0`.
- So the 11-05 "match Rivals" first-person look (LookScale 1.5) was tuned at 1.0, and the user's live look is about
  16 % slower. Other players' look speed also varies with their Roblox setting.
- No code sets `MouseDeltaSensitivity`.
- Not verified live. Fix only if wanted: divide by `UserGameSettings.MouseSensitivity`, or just note it in Settings.

### S3 (L): no live FPS or perf data is kept, so the "phones at 15-30 fps" question can't be answered
- `DiagnosticsController` sends `ReportClientDiagnostics` (Fps, Ping, GraphicsQuality).
- `AnalyticsService:164-185` keeps only in-memory aggregates (latest, average, min) per player.
- There is no `LogCustomEvent` anywhere and no log line, so nothing reaches Creator Hub.
- Fix sketch: once per player per match, log `AnalyticsService:LogCustomEvent("ClientFps", avg)`, or log min/avg
  FPS at leave.

### S4 (L, not verified): per-frame cost and memory on real phones
- **Per-frame hooks:** 61 per-frame hooks in client code (RenderStepped / Heartbeat / PreRender / BindToRenderStep
  across 52 scripts). Most are gated to their screen; I did not profile them.
- **First-person rig:** `CharacterVisualController.FpsViewModel` adds a per-frame rig step. It is light: CFrames and
  animation tracks on about 40 template parts.
- **Paint:**
  - Up to 4 EditableImage pages of 1024² at the High tier, plus CPU mirrors (about 9 MB per page).
  - Capped by `PaintVisualConfig.MaxEditableImageBytes` = 16 MB (`:19`), with lower tiers and a decal fallback
    (`SurfaceCanvas:93-118`).
  - The map's EditableImage (`TurfRaster`) has its own fallback.
- **Preload:** UiPreload pulls 582 pictures into memory at boot, including screens a phone never opens.
- **Streaming:** effectively off for gameplay content (map + characters Persistent).
- **Studio can't show any of this:** desktop GPU, and memory shared with Studio. A real low-end phone check is owed.

### S5 (L, not verified): real gamepad
- Studio's virtual pad buttons never reach the game's bindings (memory `wip-place-codebase`). So the following has
  never been pressed on a real pad:
  - the first-person pad look (game GamepadSensitivity × LookScale 1.5; Roblox's GamepadCameraSensitivity is not
    applied);
  - Settings on pad Start (today's Menus binding at priority 3040). Whether the console's own Roblox menu takes Start
    first is unknown.

---

## 3. Broken everywhere (not live-only)

- **(L) Cosmetic constants still pinned to the old run speed 24 (not anti-cheat):**
  - `CameraConfig:372`, `:389` (BobSpeed 24, "the kid's top speed");
  - `CameraConfig:25`, `:134` (SwimExtraStartSpeed / SwimKickStartSpeed 24);
  - `FXConfig:740` (EnterBurstSpeed 24).

  At run 26.4 the head bob and whoosh simply saturate a little early. Derive them from
  `PlayerConfig.Movement.Run.TopSpeed` if exact feel matters.
- **(L) `RequestWearSkin` is rate-limited at 4 burst / 1 per s** (Remotes:109) and is fired once per click with no
  client coalescing (`LobbyController:2685-2691`).
  - Fast skin swaps drop the latest request.
  - Each drop is reported as `Net.RateLimit` (Noise; promotable only after 5 straight windows).
  - The Equip frame already coalesces (`EquipController.EquipSender:111-113`). `RequestUseItem` is one-at-a-time
    (`InventoryController:911-913`).

---

## 4. Needs the user

- **Publish:** today's ForceInMatch first person, the K / Start Settings fix and the TouchDeviceGuard are not live
  yet. The 11-07 00:39 live log predates them.
- **Players.MaxPlayers is still 60** (Studio reads the place setting), against `RotationConfig.MaxPlayers = 20`.
  Owed since 10-12.
- **Real-device checks after publishing:**
  - a phone match (FPS, first-person touch look, SETTINGS while splatted);
  - a real pad (first-person look speed; Start opens Settings, not only the Roblox menu; View opens the map);
  - a first join on a cold cache, watching for lobby art popping in;
  - wall-swimming in a live match, then the server log (Creator Hub > Error Report / server output) for
    `Movement.Flight` from a real player.
- **Live server logs and errors** (Creator Hub, universe 10768615314) need the user's login. Not read.

---

## 5. Checked and fine

**Anti-cheat vs the new movement**
- Every MovementValidator limit derives from live config:
  - `CapFor` (`:201-224`) reads Run / Air / EnemyInk / DrySquid / Swim / WallSwim from `PlayerConfig`;
  - `FASTEST_LOCOMOTION` (`:174`) and the sustained cap (`:1020`) read `Run.TopSpeed`;
  - the slide grant uses `RUN_SPEED = PlayerConfig.Movement.Run.TopSpeed` (`Shared.Movement.Slide:33`);
  - the jump-pad grant uses the pad's own Rise and Forward (`MovementValidationService:285-300`).
- No hard-coded 24 / 280 is left in the movement, validator, bot, weapon or objective code; only the cosmetic
  constants listed in section 3.
- The 11-05 change (run 26.4, Accel 308) is therefore enforced consistently.
- **Bot `Movement.Speed … in KidEnemyInk (limit 15.9)`:**
  - The limit is `EnemyInk.SpeedCap 7.6 × 1.3 + 6` (`PlayerConfig:44`, `:200-201`; `MovementValidator:1055`).
  - The bot's motor runs on its own ink probe after a refused KidGround, past `RecentStateWindow` 1.5 s
    (`PlayerConfig:203`).
  - For a human this is `Movement.Speed` = Noise and a LagArtefact (never promoted; Cap 25, NonEvidenceCap 45), so
    it reaches Watch at most.
  - Distrust starts only above 2 × the limit (31.8).
  - Not a risk.
- **Other movement features:**
  - Slide (C): `RequestSlide` → GrantSlide.
  - Super Jump: SuperJumpCharge / SuperJumpTravel are "Locked" (`CharacterState:150-151`), so exempt.
  - Admin fly / speed / jump / settle: `SetExempt` (`AdminService.Actions:286-308`, `PowerEffects:263-269`).
  - Admin god mode doesn't touch movement.
  - Emotes: kid form only, server-checked (EmoteService).
  - Mantle and wall-run are not built.
  - Lobby plate walker: not a combatant, put back by bounds (`LobbyPlateService:9-17`).
  - Showroom / try-out range: client-only (`Showroom.Range`; the `Lobby/TestRange` spec forbids remotes).
- **First person and shot origins:** shots start from the chest-based muzzle, not the first-person view model
  (`WeaponController:443-460`). First person doesn't change `Weapon.Muzzle`. Studio shows only rare single refusals,
  8.7-11 studs, unrelated to first person.

**Remotes and security plumbing**
- Every new c2s remote is in the canonical `Remotes` list (`Shared.Networking.Remotes:55-124`) with a rate limit:
  - emote 4/2, slide 4/2, melee 3/2;
  - missions claim 8/4, missions reset 2/0.5;
  - use item 3/1, open crate 2/0.67;
  - store 2/1, purchase 3/1, wear skin 4/1;
  - map vote 5/2, join / leave queue 3/1;
  - key binds 3/1, MapReady 4/0.5.
- The admin dashboard rides `DebugCommand` (10/5).
- Remotes are never created outside the Net layer: no `Instance.new("Remote…")` in game code, and the only
  `OnServerEvent` is in `Net:501`.
- `QA/Integration/RemoteFuzz.spec` has a TEMPLATE for all 45 c2s remotes (my diff found none missing; the spec checks
  it at `:508-515`).
- `Ignore.Allowed` lets settings, key binds and matchmaking leave through. Quit and vote-leave are blocked: see C3.

**Studio-only paths**
- 61 scripts call `RunService:IsStudio()`. Every DevBridge is a `BindableFunction` created only under `IsStudio()`,
  for example `Server.Bootstrap:84`, `UiScreens:752`, `MatchTripController:925`, `CameraController:768`. There are
  no RemoteFunctions.
- `StudioOnly` playlists are only DevSolo / DevDummy / DevTurfWar / DevRanked (`QueueConfig:241-326`).
- The first-person live branch: `FirstPerson.allowedView` returns First whenever ForceInMatch is on, whatever `studio`
  is (`CameraController.FirstPerson:116-124`; `CameraConfig:331` StudioOnly = false, `:349` ForceInMatch).
- The match-server live branch `inMatch()` (`MatchTripController:159-164`) and the real TeleportService path ran
  live on 11-07 00:39: reserved-server teleport, `V2 Match Night … done`.
- `UseMocksInStudio` (`QueueConfig:361`, `SocialKit.Deployment:46`) is Studio-only.
- `ShopCatalog.StudioTestPurchases` only affects product id 0 in Studio. Live ids are owed, as the shop auditor
  reports.
- **Admin:**
  - The admin list is hard-coded (`AdminService.AdminConfig:36`: 2353469988, 68666864), and the server writes
    `IsAdmin`.
  - `AdminController` sends nothing before IsAdmin (`:6-10`).
  - `AdminDashboardService:30` checks IsAdmin and Enabled.
  - A non-admin's DebugCommand is scored as `Security.DebugCommand` Integrity (`SecurityService:468-469`).

**First person live**
- Shift Lock can't fight LeftShift (squid): `StarterPlayer.EnableMouseLockOption = false`.
- The stock PlayerModule controls are disabled (`MovementController:356-371`). The Roblox camera-mode and
  movement-mode settings don't apply in matches (Scriptable camera).
- **Mouse lock and the Esc menu:**
  - MouseBehavior is written only while `GuiService.MenuIsOpen` is false.
  - Opening the menu, losing window focus or focusing a TextBox releases every input (`InputController:580-616`).
  - No mouse delta is read while the window is unfocused.
  - Touch never locks the centre (`:600`).
  - `AutoSelectGuiEnabled` is on only in the Menu context (`:420-426`), so pad View = Map doesn't trigger Roblox's GUI
    selection.
- The FPS template animations are owned by **Roblox (User 1)** (GetProductInfo on all 8 ids), so they load in any
  experience.
- `ReplicatedStorage.FPSViewModels` (88), WeaponModels and WeaponSkins are never streamed.
  `FpsViewModel._build` returns nil and retries while a template is missing (`:356-374`), falling back to ViewGun.
- No code hides the view model at low graphics quality.
- **Near clip:** the engine's fixed near plane is the same in Studio, so it is not live-only. The view-model distance
  was not measured.

**Touch and gamepad**
- **TouchDeviceGuard:**
  - The live branch reads the real `UserInputService.MouseEnabled` / `KeyboardEnabled`.
  - `DevHardware "Phone"` applies only in Studio (`InputController:389-404`).
- **Emote, map and settings:**
  - Emote has a touch EMOTE button and pad d-pad hold (InputConfig:32).
  - Map is on pad View (`InputConfig:161-170`).
  - Touch SETTINGS shows while splatted (today's fix).
- **Lobby key:**
  - Lobby (L) is keyboard-only mid-match (`MatchHud.HudKeycaps:93`).
  - Pad and touch players leave from the death screen (pad Y / tap LOBBY).
  - The user has already decided against a touch LOBBY button (11-03), so this is not a finding.
- **Graphics-quality reads** compare correctly against the enum (`MatchHud:607-612`; TitleController / InkSplat use
  `.Value`).

## Could not verify
- Live server output and errors (needs a login).
- Real phone, pad and console behaviour.
- Actual FPS and memory on devices.
- Which geometry the bots hover on (S1).
- Whether GetMouseDelta uses `MouseSensitivity` or `MouseSensitivityFirstPerson` (S2).
- Per-frame cost of the 61 client hooks (no profiling in this read-only pass).
