# Bug batch 2026-11-06 — lead record

The user's three bugs, fixed by two linked sessions plus the lead. Ownership and rules are in `CONTRACT.md`. Each piece has
its own record:

| # | Bug | Owner | Record |
|---|---|---|---|
| 1 | Settings can't be opened during a match | `bf-settings` | `settings_in_match/CHANGES.md` |
| 2 | Third person removed from gameplay (first person only) | `bf-fp-only` | `fp_only/CHANGES.md` |
| 3 | Joining keeps "booting" players (clip) | lead | `join_kick/CHANGES.md` |

## Causes, in one line each
1. On a live match server LobbyController is off, and it was the only code bound to K / Start for Settings. Studio's trip
   keeps the lobby client, so no playtest saw it.
2. A user request, not a bug: `CameraConfig.FirstPerson.ForceInMatch = true` is the switch, and `false` rolls it back.
3. A stale 15-min matchmaking reconnect record bounced players lobby → dead reserved server (fresh instance:
   NoMatchRecord) → lobby → … The clip shows exactly this: LOADING · MATCH, then LOADING · BACK TO THE LOBBY, looping.

## User picks (2026-11-06)
- Emotes: **"3rd person while emoting"**. `ForcedThirdPersonKeys = { "Emote", "Lobby" }`.
- Death cam: **"Keep 3rd-person killcam"**. No change.
- Studio restart before the playtest: yes.
  - It was quit at 01:30 UTC; WIP reopened as studio_id `2e70ede5-ac95-4bce-b83c-56ca77fb587c`.
  - Memory went from 8.3 GB to 5.8 GB.
  - All pushes persisted (cloud-edit).

## Verification by the lead
- Every reported checksum was re-checked in Studio: 22 scripts after round 1, then the 5 emote-round scripts. All OK.

### Live playtest, 2026-11-07 01:35–01:42 UTC (Studio, Duels1v1 bot duel via the Studio trip)
The saved view was set to "Third" beforehand, so the check proves the setting is ignored.

| Check | Result |
|---|---|
| Deploy into the duel | first person (FirstPerson 1, FPS arms + Ink Sniper) with saved view "Third" |
| P ×3 | nothing changes; FirstPerson stays 1, and the saved value is untouched ("Third") |
| K, lobby path (Studio trip) | LobbyKeys true; unchanged |
| K on the simulated live match server (`UnbindAction("Inkwave.Lobby")`) | FinalSettings opens (capture), InputContext Menu, HeldContext Gameplay, MouseBehavior Default |
| CONTROLS page | no CAMERA VIEW row; TOGGLE SQUID goes straight to KEY BINDS; no CAMERA VIEW bind |
| K again | closes; context Gameplay, LockCenter, FirstPerson 1 |
| Emote (EmoteController Pick 1) | FirstPerson 1 → 0.02 at 0.5 s → 0 while it plays → 0.46 at 2.5 s → 1 at 3.0 s |
| Splatted (DamageService from the frozen bot) | camera Spectate (third-person killcam) for ~7 s |
| K while splatted | Settings opens over the death screen; ctx Menu |
| Touch while splatted (ForceTouch) | mode MapOnly, SETTINGS gear visible, tap opens Settings; Close works |
| Respawn | Spectate → Follow with FirstPerson already 1.00 (cut to the eyes, no ease) |
| Pad Start (`SettingsKey "Start"`) | "Pass", opens; Close → Gameplay + LockCenter |
| QUIT MATCH → lobby | Deployed false in 1.7 s, role Lobby, LobbyScreen on, Roblox camera; LOADING · BACK TO THE LOBBY then the lobby |
| Console | no warnings from the changed code (forget / BindToClose / Menus / touch) |

### Not checkable in Studio
- The live loop itself. Studio's trip runs on mocks in one server, and no reserved-server instance restarts.
- The real match-server boot without LobbyController. It was simulated by unbinding the lobby's action.

Both need a publish and the live checks in `join_kick/CHANGES.md` and `settings_in_match/CHANGES.md`.

## Tests
- Filtered runs by each owner: see each record.
- The lead's run of the affected folders after the playtest: see `## Suite` below.
- The full 7.7k suite was not run: Studio was at 7.2 GB and swap at 14.5 / 15.3 GB, and one full suite added ~5 GB
  on 11-05.

## Suite
Run in Edit mode after the playtest, 01:42–01:45 UTC 11-07, from task.spawn. Results come from the Studio log.

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| Menus | 270 | 0 | 2 |
| InputCamera | 222 | 1* | 0 |
| Hud | 724 | 1* | 3 |
| Lobby | 969 | 0 | 1 |
| Social | 286 | 0 | 7 |
| Matchmaking | 44 | 0 | 0 |
| Queue | 99 | 0 | 0 |
| CrossPlatform | 92 | 0 | 1 |
| Characters | 204 | 0 | 1 |
| UIKit | 135 | 0 | 1 |

\* Both are the same known pre-existing failure:
- `InputCamera/KeyBindsRuntime › HudKeycaps press their caps … refresh on Changed` (`nil ~= {1="Reload"}`,
  KeyBindsRuntime.spec:225);
- the Hud filter matches it through "HudKeycaps";
- it was recorded failing alone on 11-02 (final-settings-build), and KeyBinds / HudKeycaps are untouched here.

Studio memory after the run: 4.9 GB.
