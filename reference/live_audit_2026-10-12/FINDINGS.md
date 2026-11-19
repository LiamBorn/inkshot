# Live-vs-Studio audit (WIP, 2026-10-12)

The user asked: "check to see if anything else is failing when the game is published but working within studio".

**Method:**
- Read the user's three live client logs (`~/Library/Logs/Roblox/*_Player_*_last.log`, place 116196356143708).
- Compared the Roblox Player settings with Studio's.
- Ran 4 read-only code audits (anti-cheat, timing/streaming, Studio-only paths/services, assets).

Nothing was changed in Studio by this audit.

**Live server errors:** not checked. They are in Creator Hub > INKWAVE (universe 10768615314) > Analytics > Error Report, which needs a login; the built-in browser isn't signed in.

## Live-only: confirmed

1. **Anti-cheat penalties only run live.**
   - `SecurityConfig.Actions.EnforceInStudio = false` and `SecurityService:588`; Kick is enabled live.
   - **Ignore causes a kick spiral.** Ignore drops every request except ClientReady, RequestPaintSnapshot, RequestLeaveQueue and RequestSaveSettings. That includes `RequestCharacterState`, so the server keeps the old (slower) state while the client swims. `MovementValidator:908-923` then reports `Movement.Speed` every 0.5 s. After 5 sustained windows those reports are promoted to hard evidence (`SuspicionModel:324-326`), and the player is kicked about 15-35 s after Ignore starts. While ignored they can't shoot, deploy, respawn early or quit.
   - **Lag artefacts stack.** The per-category Noise cap (25) does not limit the total: Weapon.Muzzle + Movement.Speed = 50, which is Throttle. Promotion removes the ping discount. The ping discount starts at 200 ms only.
2. **Server size.** `Players.MaxPlayers = 60` (Game Settings), against `RotationConfig.MaxPlayers = 20`. `RotationRules.PickTeam` falls back to "every team" when all are full, so busy servers can run rounds of up to about 30 v 30 humans.
3. **Hits silently rejected when the server's view lags.** `WeaponService.validateOrigin:1083-1115` only rewinds the chest history; it never extrapolates forward.
   - Tolerance is 8.32 studs for shots and 6 for grenades (`BombService:508-525`). Shots fired during jump-pad launches (~89 studs/s), falls or high-ping jitter are rejected; the client shows the hit, the server ignores it.
   - `Bomb.Origin` counts as Plausibility evidence.
4. **Bunched shots dropped after hiccups.**
   - `FireValidator:95-119` allows a burst of 4 fire intervals. After a hiccup longer than about 0.26-0.4 s the queued shots are rejected (`Weapon.FireBurst`).
   - Stalls over 1 s also count as `ClockSkew`.
5. **Rubber-band and CTF flag drop after a lag stall of about 1.6 s or more.**
   - The teleport budget stops growing after `MaxStall = 1` s (`MovementValidator:747`).
   - The result is a pull-back, 2 s of distrust, and `ObjectiveService:269-276` dropping a carried flag.
6. **Round start assumes the map has arrived.**
   - `RespawnService.ClientArea:162-167` waits a fixed `MapSettle 2` / `MapWait 6`; `MatchConfig.Loading = 1`.
   - On slow devices the intro plays over the sea, or a spawn falls through the floor: up to 5 fall-guard put-backs, then a real splat.
   - Studio has the map in 0.55 s.
7. **Slow-motion movement below 24 fps.**
   - `MovementCore:528` clamps dt to `WorldConfig.MaxStepDt = 1/24` and drops the rest.
   - The player moves at 83 % speed at 20 fps and 62 % at 15 fps (phones).
8. **Reduce Motion (the user's Player has it on).**
   - Every `UiFx.IsReducedMotion` path runs live: loading screen, HUD motion, call-outs, combat text, lobby, results, crosshair tilt and transitions.
   - The death screen and wipe were fixed (`reference/live_bugs_2026-10-12`).

## Live-only: suspected

- **Streaming pop.** Enemies that stream out and back in replay the spawn pop (`CharacterVisualController:613-618`). Bot and player character models aren't Persistent.
- **Image ownership.** Most UI and VFX images are owned by LiamBorn, not the group; they load for LiamBorn live (402 preloaded, 0 failed).
  - Two textures owned by nightycode refuse anonymous access: the TestingMap JumpBoost pad texture 112929180509646 and the BaseField stripe 120664693107851.
  - Check with a second account.
- **Third-party textures** that their owners could archive, like 13980004222: swirl 125371106485273, specs 13332328212, ShardDrop 8271975883, JumpBoost beam 9006027964.
- **`GetNetworkPing` scale.** The code assumes it returns a round trip; unverified.

## Broken everywhere (cheap fixes)

- **AudioController sound preload.**
  - Lines 1198-1213 call `PreloadAsync` with plain id strings, so the sounds are fetched as images and fail. That is 52 errors per boot, including `impact_water.mp3`.
  - The sounds still play, but the first play of each cue loads late.
  - All 55 audio ids are public domain.
- **`Workspace.Model`.**
  - An unused 941-instance VFX pack (303 emitters) in the live Workspace, replicated to every client.
  - It holds the archived texture 13980004222 and a private sound (5540424854).
  - Move it to ServerStorage (a copy already exists there).
- **Profile "N min ago".** It uses the client's `os.time()` (`Menus.Screens.Profile:86`, `UIController.Menus:415`).

## Settings and accounts for the user

- **Server size:** Game Settings > Places > WIP > Max Players, set to 20 (or a chosen size, matched in `RotationConfig.MaxPlayers`).
- **Bundle:** `BundleCatalog` TestBundle has `ProductId` and `GiftProductId` = 0, so live Buy and Gift are dead ("can't be bought yet").
- **Admin kick, ban and unban** only run live (`StudioDryRun`). Test once on an alt account.

## Checked and fine

- All times the server publishes use `GetServerTimeNow` on both sides.
- `IsStudio` branches are dev tooling.
- DataService live store, migrations v0-v8, locking and BindToClose.
- No Teleport, MemoryStore or Messaging in use.
- Admins `{2353469988, 68666864}`.
- No animation assets.
- All audio public.
- No deleted or moderated images except 13980004222.
- PlayerList hidden; graphics-quality reads correct; EditableImage works live.
