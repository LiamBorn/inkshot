# Live-only fixes, 2026-10-12 (WIP, Edit mode; not live until published)

The user chose every fix from FINDINGS.md and asked for parallel agents. Seven fixers ran, one area each, and each
kept its own record (CHANGES.md, before/ and after/ copies, rollback steps):

| Area | Record | Quick rollback |
|---|---|---|
| Anti-cheat: lag can't freeze or kick | `reference/live_fix_security` | SecurityConfig: delete `NonEvidenceCap`, set `LagArtefacts = {}`, trim `Ignore.Allowed` |
| Shots and grenades from fast or lagging players; bunched shots | `reference/live_fix_shots` | WeaponConfig `BurstSeconds = 0`, `OriginLeadMax = 0` |
| Rubber-band and flag drop after lag; full speed below 24 fps; sustained over-speed pull-back | `reference/live_fix_movement` | PlayerConfig `MaxStall = 1`, `SustainTolerance = math.huge`; WorldConfig `MaxFrameDt = 1/24` |
| Map-ready handshake (new remote `MapReady`) | `reference/live_fix_mapready` | PlayerConfig `ClientArea.MapAck = false`, MatchConfig `MapReady.Enabled = false` |
| Characters kept streamed in; spawn pop only after a real death | `reference/live_fix_streaming` | `CharacterService.KeepStreamed.Mode = Default` |
| Reduce Motion ignored game-wide | `reference/live_fix_motion` | `HonorReducedMotion = true` on `Client.UI.UiFx` and `ReplicatedFirst.LoadingScreen` |
| Sound preload, VFX pack moved, profile clock | `reference/live_fix_cleanups` | `rollback.lua` there |

**Coordinator edits:**
- `SecurityConfig.Actions.Ignore.Allowed` gained `MapReady`.
- Stale comments fixed in `Menus.MenuTypes` (EndedAt is now the server clock) and `BotConfig` (`Tick.MaxDt`).
- Before this batch: `reference/live_bugs_2026-10-12`, covering the squid tilt and the death screen / wipe `FullMotion`.

**Still for the user (Roblox settings, not code):**
- Game Settings > Places > WIP > Max Players = 20. It is 60 now; `RotationConfig.MaxPlayers` is 20.
- Developer Products for the store bundle: `BundleCatalog` `TestBundle` `ProductId` and `GiftProductId` are 0.
- Live server errors: Creator Hub > INKWAVE > Analytics > Error Report.
- Join once from a second account, to check that the images owned by LiamBorn and nightycode show for others.

## Full suite and playtest

- **Full suite (Edit mode, Studio not drawing):** TESTS FAILED: 5000 passed, 1 failed, 92 skipped (91 s).
  - The failure is the old TestingMap map validation, which was failing before this batch.
  - Before tonight the suite stood at 4904 passed.
- **Playtest with Studio's simulated lag** (`settings().Network.IncomingReplicationLag = 0.2`, reset to 0 afterwards):
  - The client sent `MapReady` for TestArena 1.7 s after the map appeared.
  - Server logs: "Loading held 1.38 s until every player's client had the map", then "map confirmed by its client".
  - All 10 bots and the deployed player were Persistent.
  - No security reports for the player.
  - One `Movement.Flight` report for a bot: this was already happening (90 of them in an earlier session the same day).
- **Play-mode integration specs:**
  - Character/Integration: 3/0.
  - QA/Integration/RemoteFuzz: 5/0.
  - Security/Integration/ExploitSimulations: 12/0 with the lag off.
    - Under the 0.2 s lag, 2 tests failed because of the test setup, not the code:
      - a bot's health regenerated during an "unchanged health" check;
      - the equip had not replicated yet, so a shot was refused as NotEquipped instead of Muzzle.
  - Weapons/Integration: 35/0, after one test fix:
    - WeaponLive.spec `restarts the fire cadence…` back-dated its first shot behind the previous test's spam shots. The burst fix now accepts those spam shots up to `MaxFutureSkew` ahead.
    - The test now waits `MaxFutureSkew + 0.3 + FireInterval` first.
    - Checksum: 2363804703 -> 281078548.

## Live checks owed after publishing

The per-area CHANGES.md files have the details.
- A laggy session logs at most Watch.
- Shoot while launching off a jump pad: the hits count.
- A 2-3 s freeze while carrying the CTF flag: no snap-back, no drop.
- On a phone or capped frame rate (15-20 fps), movement is at full speed.
- A new round on a slow device: the intro plays over the map; SPAWN gives no fall-guard put-backs.
- Far enemies don't "re-spawn" when they stream back in.
- Full animations play with Reduce Motion on.
- No audio 403 errors in the boot log.
- In play mode, run these:
  - `Security/Integration`
  - `Weapons/Integration`
  - `Character/Integration`
  - `QA/Integration/RemoteFuzz`
