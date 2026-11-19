# InkShot release checklist (run before every publish)

From the audit plan's "Team rules" and "Make it tested". Do the steps in order. Nothing is live until step 7.
State on 2026-11-14 05:10Z (the lead's final pass 2, after rounds 6-8): steps 1-5 DONE in WIP. Tests 9,357 passed / 0 failed (Studio in front); launch check OK (0 errors, 2 warnings: AuditRollback until you accept the audit batch, and the Drafts you chose to keep); a playtest with 0 script errors (the Gamemode Selector queues; leaving mid-round works); 10 accepted rollback folders removed (v1731); Max Players 20. Left for you: the compliance answers (5), the switches table (5b: every switch built tonight is listed there; OwnTextures was turned ON 11-14 13:38Z after a Play check, saved as v1781), a named save (6), publishing (7), the live checks (8) and the load test (9).

## 1. Tests are green
Studio in front (Edit mode), command bar:

```lua
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); print((F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({}).Report:match("^[^\n]*")))
```

Expect `0 failed`. It takes about 3 minutes with Studio in front, about 9 in the background. In the background, the
real-time UiFx button specs can fail; re-run them with Studio in front before treating them as real.
Today: 8880 passed, 2 failed (those two UiFx timing specs; Studio was in the background), 95 skipped.

## 2. The launch check is clean
Same command bar:

```lua
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local r = F.new():Require(game.ServerStorage.DevTools.LaunchCheck).Run(); print(r.Ok, #r.Errors, #r.Warnings); for _, e in r.Errors do print(e) end
```

Expect `true 0`. Today: `false 128 12`:
- **124 product ids are 0.** Create the Developer Products in the Creator Dashboard and put each id in its config:
  48 Shop deal skins (buy + gift each = 96), 5 deal gift tiers, 10 gem / coin packs (buy + gift = 20), the Featured
  bundle's gift product, and the Koi bundle's buy + gift (`ShopCatalog`, `BundleCatalog`).
- **"TEST BUNDLE"** is still the bundle's player-facing name (2 places): renamed in round 4 (audit-server).
- **Ranked:** `RankedConfig.Storage.UseDataStores` is off while `RankedTeamDeathmatch` and `RankedTurfWar` are
  queueable. Either open ranked (turn on `UseDataStores` and `UseProfile`; the profile-backed ranked record is built
  and tested) or keep those two playlists out of the live queue. Your call.
- Warnings (clear them as you accept builds, step 4): 11 rollback folders, and `StarterGui.UI.Drafts` (77 parked
  screens, 20,209 instances; the server parks them at start so players don't download them, but they double the
  place's size; you chose to keep them for now).

## 3. One full loop by hand, console open
View > Output open, then Play: lobby > queue > match > results > map vote > next match > back to the lobby.
Expect zero red errors and no "Failed to load" or "No asset content representation" lines.
Today: the last loop (11-13 06:23Z) had 0 script errors. One asset fails: the Party screen's Back / Leave / Remove
icon (rbxassetid://79115521440368, and the old 106704634675254). Both are fine files that preload in Edit, so check the
asset's moderation / processing state in the Creator Dashboard.

## 4. Rollback folders out of the place
"Rollbacks live outside the place": once you accept a build, its folder goes (Version History keeps the old place).
Tell Claude "the <build> is accepted" and it removes them with a backup:
- Weapon inspect: `WeaponInspect_Rollback`, `_Hud`, `_Settings`, `_Third`, `_Third2`, `_Wall`
- First-person polish: `FpsPolish_Rollback`; third-person polish: `TpsPolish_Rollback`
- Update List: `UpdateList_Rollback`; Avatars R6: `AvatarR6_Rollback`
- This audit batch: `ServerStorage.AuditRollback` (each session's `rollback.lua` files stay in `reference/audit_cleanup/`)
Accepting weapon inspect also unblocks three small audit items (the HUD's two leave budgets, the R15 setting switch,
the view-gun dedupe) and 9 gameplay items in the polish files.

## 5. Game settings
Creator Dashboard / Game Settings: Max Players 20 (the 10-12 live audit). DONE 13 Nov ~22:3xZ (the user: "Yes, set it to 20"): WIP's Maximum Visitor Count 50 -> 20 in the Creator Dashboard (Places > WIP > Access); social slots left on Roblox optimized; WIP is the experience's only place. Check that the experience's maturity /
compliance answers cover the crates: they are paid random items (the game already asks PolicyService before selling
or opening one).

## 5b. Switches: check each one's setting
The audit put every change players could notice behind a switch. Today's settings and the recommendation (full rows
in DECISIONS_OVERNIGHT.md):

| Switch | Today | Recommended | Why |
|---|---|---|---|
| `Shared.Utilities.Log.LiveLevel` | unset = "Info" | "Warn" at launch | Info lines help while you test live; players' consoles don't need them |
| `CameraController.RawFrameVelocity` | on (13 Nov, recommended) | keep on | no camera jump after a hitch in a scripted flight |
| `CameraController.NoPadAssistOnMouse` | on (13 Nov, recommended) | keep on | no pad aim assist on mouse moves while a pad is plugged in |
| `GameplayHUDNew.SameGPress` | on (13 Nov, recommended) | keep on; check the error sound on a device | the Ink RPG's slot tap and G hint act like the G key; a refused grenade click on the hint gives the slot's refusal |
| `MatchHud.ServerPayout` | on | keep on | the coin feed shows what the server really paid |
| `QueueConfig.Matchmaking.ReserveFlow` | "AccessCode" | switch only after the live two-server test | Roblox deprecated the access-code calls |
| `MissionsConfig.AutoPayAtRollover` | off | your call | off keeps your pick: dailies pay only when claimed |
| `TitleRender.LiteSimple` | off | on, after a look on a phone | cheaper fancy titles on low graphics |
| `TitleRender.RowWordLabels` | off | leave off unless a full TAB board is slow | |
| Loading screen `MinSeconds` attribute | 10 | your pick; 3–5 s for returning players | |
| `AvatarConfig.HideFriendIds` | on | keep on | bots don't send a friend's user id |
| `RewardPolicy.PayFailedMatches` / `MinRewardSeconds` | false / 30 | keep | no rewards for failed or very short rounds |
| `Movement.GracePullBack`, `Movement.FlightPullBack`, `CANCEL_ABANDONED_SPAWNS` | on | keep on | movement fixes, checked in a bot duel |
| `RankedConfig.Enabled` | false (your "Remove Ranked") | keep off | Ranked is hidden everywhere; records are kept |
| `MatchConfig.SettleAtShutdown` (round 5) | off | your call; a live check first | a match running when its server closes pays results and rewards |
| `DamageModel` `LEAVE_KILL_CREDIT` (round 5) | off | your call; a live check first | a fall or vanish credits the last attacker |
| `SuperJumpModel` `JUMP_COOLDOWN` (round 5) | 0 (no cooldown) | your design pick | seconds between super jumps |
| `MatchConfig.QuitResultsRow` (round 5) | off | your design pick | QUIT MATCH gets a results row and participation, like a disconnect |
| `SecurityConfig.Actions.Kick.Record` (round 5) | off | your call | a capped kick record (own DataStore "InkwaveKicks"); brings a data-deletion duty |
| `MissionsConfig.PayTiersAtNewSeason` (round 5) | off | your call | a new season pays reached-but-unclaimed tiers; copy the old Track into PastTracks first |
| Projectile cap (`ValidationConfig`, round 5) | on, 128 per player | keep | far above normal play |
| Round 5 gameplay look options (Auto quality, rocket effects tier, seconds-based timers, sound priority) | all off | your call after a phone / 30 fps look | each changes the look or sound |
| `SoftShutdown.Config.Enabled` (round 8, R8-2) | off | keep off; your update test (step 8) decides | on an update, a lobby server teleports its players to a new server after their saves. Roblox's own "Restart Servers for Updates" already reconnects players by itself (since 2024): turn it on only if your test shows players disconnected instead |

### 5c. Switches added in rounds 6-8 (11-14)

| Switch | Today | Recommended | What it does |
|---|---|---|---|
| `SplattedScreenV2.LeaveQueue` + `LobbyBack` | on | keep on | a LOBBY / L / Y press during the 5 s combat lock queues the leave; LOBBY comes back if a respawn stalls |
| `ValidationConfig.Movement.BotFastPath` | on | keep on | bot movement checks cost 56% less (A/B in a 10v10 match) |
| `MapVotingScreenV2.VoteCooldown` | on | keep on | vote presses over the server's limit do nothing on the client |
| `ProjectileRenderer.FireFollowsTier`, `AudioController.VoicePriority`, `LoadingScreen.V2.StatusFromStage` | on | keep on (VoicePriority: a listen on a touch device) | rocket effects follow the quality tier; your own sounds are never cut off; the loading status follows the real step |
| `ShotVfxConfig` attribute `OwnTextures` | **on** (11-14 13:38Z, after a Play check: all five draw; v1781) | keep on | your own ink textures instead of other creators' |
| `FXController.Quality.SharedAuto`, `CountSeconds` (Puppet, ShotVfx) | off | on after a phone / 30 fps look | one Auto quality meaning; seconds-based pose / trail timers |
| `CrateController.LiveLod` | off | your call | the crate show drops heavy effects at low detail |
| `LobbyController` attribute `StartEarly` | off | on after a slow-phone check | the lobby starts as soon as its screen is ready (10.7 -> 6.8 s in a slow-boot test) |
| `SettingsFinal.SettleDevice` | off | on after a look with a pad | Settings rebuilds only on a real mouse / pad switch |
| `SettingsFinal.PhoneTap`, `PhoneEdge` | off | on after a phone look | 44 pt Settings buttons; no extra phone margin |
| `GameplayHUDNew.TopBarClear` | off | your call | the HUD top row keeps clear of Roblox's bar on phones |
| Lobby touch attributes: `PartyToast` SafeTouch, `WalkTouch` SafeInsets, `EmoteWheel` TouchTargets, `Missions` SafeInsets, `EquipController` TouchBack, `EquipViewV5` PhoneTouchOnly | off | your call after a notched-phone look (previews in audit-lobby-ui/round7/) | touch areas and safe-area fits |
| `BotConfig.QuirkFixes` | off | leave off (no visible difference in TDM; its Turf War part can't matter today) | bot grenade / target / pathing fixes |
| `QueueConfig.Matchmaking.WatchAllTeleports` | off | on after the live two-player test | room and reconnect teleports get retries |
| `QueueConfig.Matchmaking.RegionFirst` | off | your call after a two-region live test | same-region matching first, widening after 6 s |
| `ValidationConfig.Movement.NoclipCheck` | off | on after a live look for false pull-backs | a server check for moving through walls |
| `SoftShutdown.Config.Enabled` | off | leave off unless a live update disconnects players | moves lobby players to a fresh server on update day |
| Bots `SPLIT_TICK` | off | leave off (it collapsed Studio's frame rate) | splits the bot tick across two frames |

## 6. A named save
File > Save to Roblox As..., or note the current number in Version History, so you can go back.

## 7. Publish
File > Publish to Roblox. Update day is handled in code: servers that close for the update show the notice and save
everyone first. A soft-shutdown teleport (moving lobby players to new servers after the saves) is built but OFF (5b,
`SoftShutdown.Config.Enabled`); Roblox's own "Restart Servers for Updates" already reconnects players to new servers.

## 8. On the live game, right after
- Join with the console open (F9): zero errors, no failed assets.
- Queue a match: the teleport to the match server works, and you come back to the lobby after.
- Two accounts: party invite / join / leave, and one gift.
- A phone (touch) and a gamepad: HUD, menus, loadout, shop.
- Analytics (Creator Dashboard > Analytics > custom events): QueueTime, MatchFill, TeleportFailed, Kick, SaveFailed.
- Update day: publish an update while two accounts sit in a lobby (and one in a match). Expect the banner, then everyone
  on a new server with their progress kept (lobby players together; the match player back in a lobby). If players are
  disconnected instead, see 5b (`SoftShutdown`).

## 9. Before opening to many players
A private load test with real players across several servers. While it runs, the admin command `budgets` prints the
MemoryStore and DataStore requests per minute against Roblox's limits. Matching by region (players far apart) needs
players in two regions to decide.
