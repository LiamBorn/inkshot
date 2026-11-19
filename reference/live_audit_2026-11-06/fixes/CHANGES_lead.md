# Live audit fixes by the lead (2026-11-06)
See `../FINDINGS.md`. The user picked "All code fixes".

## #1 Profile schema v13: version-only bump (data_v13/)
- **Why:** SkinByGun, Gems and Missions were added at v12 with no version bump. `ProfileSchema.reconcile` keeps only
  the fields it knows, so an older v12 build still running after a publish erased them on its first save.
  Matchmaking hops make mixed builds reachable live.
- **Fix:** Migrations step `[12] = v12ToV13`, version only, the same as the v10ToV11 precedent; `CurrentVersion = 13`.
  Servers before v13 now refuse v13 profiles as FutureVersion ("This server is out of date. Please rejoin") instead
  of saving over them.
  - Header rule in Migrations + ProfileSchema: **every new top-level field = a version bump + a step.**
  - Carrying unknown fields through instead was rejected: `validate` refuses unknown fields, and
    `ProfileSchema.spec` deliberately drops retired fields (`OwnedWeapons`) and junk (`Hacked`).
- **Specs:**
  - Migrations.spec: the chain ends at 13; a `ProfileCurrent()` helper (the golden fixture at the current version)
    for the reconcile inputs; the golden v12 load now expects `Migrated = true` + version 13.
  - New describe "v12 -> v13": every field kept; a newer profile is Future and returned untouched.
  - ProfileSchema / RecentMatches / WearSkin / StorePacks specs: 12 → 13 where they pinned the chain end.

| Script | Before | After |
|---|---|---|
| DataService.Migrations | 25130 / 4188261818 | 26292 / 3968465937 |
| DataService.ProfileSchema (comment only) | 73790 / 2096706258 | 74141 / 1594820641 |
| Tests.Data["Migrations.spec"] | ? / 4267122121 | 69413 / 4289509922 |
| Tests.Data["ProfileSchema.spec"] | ? / 1332224950 | 24482 / 1698924782 |
| Tests.Data["RecentMatches.spec"] | ? / 121732234 | 11153 / 3329376096 |
| Tests.Data["WearSkin.spec"] | ? / 2967217694 | 17994 / 482090809 |
| Tests.Shop["StorePacks.spec"] | ? / 152953841 | 27951 / 2109855005 |

Spec edits are listed in this file (exact strings in the lead's transcript); the module copies are in `data_v13/`.

## #5 Ignored players can leave (mine/)
`SecurityConfig.Actions.Ignore.Allowed` gains `RequestLeaveMatch` and `RequestMapVote`.
SecurityConfig: 17435 / 3847583416 → 17708 / 4057411268.

## #6 Match-record read retries (mine/)
`MatchPlaceReceiver.Run` reads the match record up to 3 times on a MemoryStore error (1 s, then 2 s waits), and an
empty read once more, before failing with `RecordUnavailable` / `NoMatchRecord`.
- MatchPlaceReceiver: 40456 / 3281343381 → 41247 / 2044092613, then 41293 / 2595977948 (the leave log line no longer says "from the vote" for a Duel LOBBY).
- New Social/Teleport test "retries a failed match-record read before giving up".
- Teleport.spec: 24658 / 2836788330 → 26075 / 2480837228.

## Tests (02:50–02:52 UTC 11-07)
- Social/Teleport: 26 / 0.
- Security: 83 / 0 / 3 skipped.
- Data: 465 / 0 / 2 skipped.
- Earlier, before the Migrations.spec helper: Shop/StorePacks 15 / 0, WearSkin 15 / 0, Missions 120 / 0, Inventory 350
  (its one failure was a Data/Migrations reconcile test, since fixed).
