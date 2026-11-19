# DeathScreenFinal: BUILT + LIVE in WIP (2026-10-21)

The request (2026-10-21): "Studio is open, build this entire plan. 1. Import from figma into Roblox Studio 2. Make sure
everything is under the WIP Place owned by Night X Liam. If there is anymore recommendations please do it", then "Open
up multiple Chats/Worktrees to speed this up". Plan: `../PLAN.md` (every ★ pick, D1-D16, M1-M14, extras E1-E4).
Contract between the sessions: `CONTRACT.md`.

**The place:** WIP, placeId 116196356143708, owned by the group **NightKillerYT X LiamBorn** (342089293). Every change
below is in that place. M0 (lead): all 59 MAP checksums matched Studio before anything was built.

## Who built what

| Part | Session | Record |
|---|---|---|
| Figma import → `StarterGui.UI.Drafts.DeathScreenFinalScreen_Import` (59 parts, 6 uploads, all 41 pictures load); Figma "DeathScreenFinal · Build" (1239:2) with C1-C7 | ds-import | `reference/deathscreen_final_figma_export/README.md` |
| Runtime template `Drafts.SplattedScreen_Final` (card centred, SPAWN + LOBBY, 252 wave strips) | lead | `lead/template_final.lua`, `lead/NOTES.md` |
| `SplattedScreenV2` Final mode + `FinalMotion` (fill, LOBBY states, splat wiggle M13, border wave M14) | ds-binder | `binder/CHANGES.md` |
| MatchHud `RequestLeave` / `PressDeathLobby` / lock / leave wipe, KeyHints `DeathLobby`, RespawnFlow "Leave", LobbyController hold, CameraConfig 1.6, RotationService `QuitCombatLock` | ds-hud | `hud/CHANGES.md` |
| Specs: SplattedScreenV2 (31), DeathLeave (9, new), RespawnGrace / DeathFlow load fixes | ds-specs; pushed + run by lead at the user's word | `specs/CHANGES.md` |

## Code (live in WIP; checksum = (h*31+byte) % 2^32)

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.SplattedScreenV2` | 93846 / 4147041590 | **130462 / 969125808** |
| `MatchHud.Screens.SplattedScreenV2.FinalMotion` | new | **12219 / 3455567082** |
| `UIController.MatchHud` (shared; FinalGameplayHUD's 4 hunks first) | 132208 / 1126930258 | **143313 / 3662601318** |
| `MatchHud.RespawnFlow` | 10269 / 3658082944 | **12930 / 2131018033** |
| `MatchHud.KeyHints` | 5197 / 2448401514 | **6468 / 3584299131** |
| `CC.LobbyController` | 115583 / 3811192118 | **116653 / 2985942841** |
| `Shared.Config.CameraConfig` | 20589 / 740440295 | **20816 / 4012931970** |
| `Server.Services.RotationService` | 39356 / 2919432417 | **39632 / 1183356265** |
| `Tests.Hud.SplattedScreenV2.spec` | 28793 / 245641894 | **70622 / 3773995351** |
| `Tests.Hud.DeathLeave.spec` | new | **22761 / 2360517928** |
| `Tests.Hud.RespawnGrace.spec` | 11978 / 3511338013 | **13161 / 116775059** |
| `Tests.Hud.DeathFlow.spec` | 34113 / 3840265661 | **34768 / 1888112126** |

Unchanged: the dispatcher `SplattedScreen` (1867 / 490879802; the new template keeps Layout InkShot + a SpawnButton),
`SplattedScreenV1`, `LobbyLeave`, `Preview` (21517 / 615113707 after the Top 3 build's own edit).
All pushes were checksum-verified in Studio by the lead.

## Tests (filters, 2026-10-21, Studio shared with ~10 sessions)

| Filter | Result |
|---|---|
| Hud/SplattedScreenV2 | 31 / 0 |
| Hud/SplattedScreen (V1 rollback) | 33 / 0 |
| Hud/DeathLeave | 9 / 0 (alone and in a set; 6 / 3 once beside a peer's 15-min full run → hardened, see specs/CHANGES.md) |
| Hud/HudCues | 18 / 0 |
| InputCamera/DeathCamRig | 8 / 0 |
| Hud/DeathFlow | 25 / 0 (24 / 1 once under load: the "slow boot" test's 5 s preview respawn) |
| Hud/RespawnGrace | 6 / 0 (5 / 1 twice under load, runs of 78-95 s vs 27 s: `:280` count 4 vs ≤ 3) |

Known load flakes, not this build: RespawnGrace `:280` and DeathFlow's slow-boot test fail only when a run takes 3-5×
its normal time (other sessions' full suites in the same Studio).

## Swap: DONE (2026-10-21, ~23:20 UTC)

`lead/swap.lua` (1991 / 152021078): `UI.SplattedScreen` (Spawn = Lobby) → `Drafts.SplattedScreen_InkShotJelly`;
`Drafts.SplattedScreen_Final` (Spawn = Final) → `UI.SplattedScreen` (Enabled / ResetOnSpawn / DisplayOrder copied from
the old one: false / false / 0; ScreenPolicy sets its order at runtime).
- The first attempt was refused by the auto-mode safety check; the user then said "Yes, swap the new death screen live
  now (run swap.lua)." The second call timed out while Studio's MCP connection dropped (the plugin's websocket hung under
  load); after the user reconnected it, the state read back: live `Spawn = Final, Version = DeathScreenFinal`, the jelly
  parked with `Spawn = Lobby`, no `Drafts.SplattedScreen_Final` left.

**Rollback:** run `lead/rollback.lua` (1985 / 787202440) in Edit: the reverse move. No code change: the binder's Jelly
mode drives the parked template again, MatchHud's new calls are no-ops on it (L / Y go back to their old routes).

## Not done yet
- The full suite after the swap, and the live playtest (PLAN §11 M5), queued behind the Top 3 build's playtest lock.
