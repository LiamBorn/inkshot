# DeathScreenFinal build: specs (ds-specs, 2026-10-21)

Session: ds-specs (started by lead `local_c555cc54-6ea1-4936-aea6-2de9bda73da2`). Studio `f25a5253-f018-42e7-afd6-ff40cae8f61e`
= WIP (placeId 116196356143708, group NightKillerYT X LiamBorn). Port 8876 (`serve.py` on `build/specs/`).
Owns: `ServerStorage.Tests.Hud.SplattedScreenV2.spec`, `…Hud.SplattedScreen.spec`, `…Hud.RespawnGrace.spec`,
`…Hud.DeathFlow.spec`, new `…Hud.DeathLeave.spec`, `…InputCamera.DeathCamRig.spec` (CONTRACT.md "Ownership").

## Pulled (before/, 2026-10-21 16:21) — every checksum = MAP §0.2

| Spec | Bytes | Checksum |
|---|---|---|
| Hud.SplattedScreenV2.spec | 28793 | 245641894 |
| Hud.SplattedScreen.spec | 49905 | 423710034 |
| Hud.RespawnGrace.spec | 11978 | 3511338013 |
| Hud.DeathFlow.spec | 34113 | 3840265661 |
| InputCamera.DeathCamRig.spec | 10056 | 1764021592 |
| Hud.HudCues.spec (read only, not ours) | 34456 | 2709068288 |
| Hud.DeathLeave.spec | — | new |

## Baseline (before any push; Studio shared with ~10 sessions, so timings are loaded)

| Filter | Result |
|---|---|
| `Hud/SplattedScreenV2 >` | 15 / 0 (2.8 s) |
| `Hud/SplattedScreen >` (V1 on Drafts.SplattedScreen_Deathscreen) | 33 / 0 (2.6 s) |
| `Hud/RespawnGrace` | 6 / 0 (6.2 s) |
| `Hud/DeathFlow` | 24 / 1 (34.8 s): the known load flake "expected Covered to be Dead" (`DeathFlow.spec:529`, MAP §G); rerun 25 / 0 (20.1 s) |
| `Hud/HudCues` | 18 / 0 (52.2 s) |
| `InputCamera/DeathCamRig` | 8 / 0 (2.3 s) |

Other sessions' concurrent runs showed the same flakes (RespawnGrace "expected 4 / 2 to be 5" at `:294`, DeathFlow
`:529`): timed MatchHud specs under load, not caused by this build.

## What changed, per spec (local: `code/specs/`)

### `Hud.SplattedScreenV2.spec` (rewritten; 15 → 31 tests)
- **Templates:** `final()` = the live `UI.SplattedScreen` once it has gui `Spawn = "Final"`, else
  `Drafts.SplattedScreen_Final`; `jelly()` = `Drafts.SplattedScreen_InkShotJelly` after the swap, else the live template
  (Spawn ≠ "Final"); `figmaFace()` = `Drafts.SplattedScreen_InkShotFigmaSpawn`. The rig's default template is Final; its
  host gains `RequestLeave` (a `NoLeave` option leaves it out). Every test drives detached script-free clones.
- **Dispatcher:** V2 for Final / jelly / face, V1 for the old card + Group 310; Final binds `Mode = "Final"`, the parked
  cards never do.
- **Final template contract:** gui attributes (Layout, Spawn, Version, FullMotion, BorderWave, SplatWiggle, Design size,
  FigmaNode, no MotionStyle), Enabled / IgnoreGuiInset / ScreenInsets; the 8 tiles hidden (+ Shine), ≥ 18 drip pictures,
  BaseShade; `Border.Wave` (Frame, Visible, Z0, the 10 attributes) with T01-T96 / B01-B96 / L01-L30 / R01-R30 = 252
  ImageLabels, each Edge / Index / Along (= its centre) / Tile (the right tile, same Image) / Depth (0 < d ≤ 240) /
  InkTint, slot + 1 px, and a NoTint Shine with the tile Shine's image and the same slice; the card 582 × 356 at
  (960.2, 834.1); all card parts; gone: AvatarWell, KillerHealth, Blob, KeyCap (and LOBBY has no Fill / Seconds);
  SPAWN / LOBBY ImageButtons at (806.5 / 1112.5, 962.2) 275 × 100 with Kind; faces r 0.19 with the drawn gradients
  (lime / grey); Fill hidden (UICorner, lime gradient, UIStroke); Shines hidden; FredokaOne words / key lines / number;
  "[SPACE]" / "[L]" with their UIStroke off; the number on SPAWN's top-right corner; every GuiObject anchored 0.5.
  (Label / Key positions are not pinned: lead moved them by ~1 px to the import's values.)
- **Final mode:** today's motion on the new card (hit, slam, the killer's ink on the strips with white Shines, tiles
  hidden, drips, landing home with SplatWiggle off, no headshot / HP bar); SPAWN's fill (0 at the splat, 0.5 / 0.7 at
  2.5 / 3.5 s, 1 at the ready time; from the face's left edge, growing), dark lime (not the 10-17 grey) then lime, the
  lime count, the shine, one request per press; the key lines (before Show, rebound / pad keys, "" on touch, 60 % while
  waiting, no key cap); LOBBY Locked → Lit at LobbyLockUntil (face × 0.62, word dimmed), no lock / an old lock = Lit; a
  locked press refused (false, ±6 px shake, red "IN COMBAT" with its outline for 2 s, nothing sent, a second press too);
  a lit press (one RequestLeave, "LEAVING...", SPAWN dries away and can't be pressed); a host that answers false or has
  no RequestLeave ("Can't now", SPAWN stays); SetLeave busy / refused (In combat, Wait a sec, red) / Idle / nil; a SPAWN
  press or the cover → LOBBY Gone; LobbyAllowed = false → Hidden (and back on the next death); the wave (still before
  0.62 s, ≥ 8 of 12 sampled strips move between two frames, Strips 252, Amp > 0; still with BorderWave = false (tiles
  back, Wave hidden), Goo, Reduce Motion + FullMotion off); the wiggle (not before 1.64 s, then x / y in opposite phase,
  within ±12 %, the texts still; SplatWiggle = false still); the new calls are no-ops on the jelly card and the face;
  Reduce Motion with FullMotion keeps the wave; Goo has no wiggle.
- **Kept, retargeted:** the jelly template contract, "SPAWN waits in grey…", the jelly SPAWN motion, the jelly card's
  kept motion and HP bar → `jelly()`; the Figma face → `figmaFace()`; the picture / words test and Update / Hide / Destroy
  run on both Final and jelly (the HP / glyph checks only where the card has them); SPAWNING... and Reduce Motion / Goo on
  Final.

### `Hud.DeathLeave.spec` (new; 9 tests)
- Pure: `MatchHud.leaveLock` (gun / grenade / special / unknown → diedAt + lock; sea, admin, match server, lock 0 / nil →
  none); KeyHints `"DeathLobby"` (= the Lobby key on a keyboard, Y / TRIANGLE on a pad, "" on touch; `"Lobby"` keeps no
  pad key).
- MatchHud on a preview source with a Final clone: the death info's lock (gun splat → Locked until diedAt + the
  QuitCombatLock attribute or 5 s, unless a match server; sea → Lit; no MatchId → Hidden and PressDeathLobby false);
  `:RequestLeave` (false without the death screen; one LobbyLeave press with MatchId "m1", "leave:send", the card
  "LEAVING...", the leave's cover on a lobby server, not twice); the answer (Refused InCombat holds on the card while
  splatted, the cover clears back to Dead; Ok + Deployed = false → the death screen goes, "leave:swap"); `:PressDeathLobby`
  (false without the death screen; locked → the card refuses with IN COMBAT, nothing sent, "leave:key"; lit → one
  request, the card Leaving, a second press ignored by the card); the key lines per device (KeyHints Jump / DeathLobby;
  "[Y]" / "[TRIANGLE]" on a pad; none on touch).
- RespawnFlow "Leave" with a fake splatter: Cover → Covering (LeaveHolds) → Covered → Left → OnLeave, Clearing, Idle;
  a refused leave → Dead; refused with the timer due → stays covered as "Timer"; no answer → gives up after LeaveWait.

### `Hud.RespawnGrace.spec` (load flake fixed; template unchanged)
- The MatchHud check's digits ("3" waiting, GRACE after the ready time, "Auto respawn in n") are bounded by the server
  times read just before and after its real-clock frames instead of exact (Top 3 build's report: "expected 4 to be 5"
  at `:279` under load). The `Design == "V2"` branch holds for the Final card.

### `Hud.DeathFlow.spec` (load flake fixed; template unchanged)
- "a splat in a live round hides the HUD until the respawn swap": the preview splat's RespawnAt +5 → +30 s and a
  second frame, so a slow frame can't start the timer's cover before the check ("expected Covered to be Dead" at
  `:529`). The late-binding checks need only a `SplatCard` (`:806`): the Final template has one.

### `InputCamera.DeathCamRig.spec`, `Hud.SplattedScreen.spec` (V1): unchanged
- DeathCamRig pins FollowPivotHeight in (1.5, 4): D12's 1.6 is inside, and the follow / wall / ceiling checks use the
  config value. V1's spec drives `Drafts.SplattedScreen_Deathscreen` (parked since 10-17), untouched by this swap.

## Pushed by lead (2026-10-21, the user: "Push and run the ds-specs specs from here.")

ds-specs stayed paused in its own session, so the lead pushed its local files with `push_lead.json`
(`gen_push.py`, served from this folder on port 8876; dry run first, every expect check passed):

| Spec | Before (bytes / sum) | After (bytes / sum) |
|---|---|---|
| `Tests.Hud.SplattedScreenV2.spec` | 28793 / 245641894 | **70622 / 3773995351** |
| `Tests.Hud.DeathLeave.spec` | new | **21884 / 574725710** |
| `Tests.Hud.RespawnGrace.spec` | 11978 / 3511338013 | **13161 / 116775059** |
| `Tests.Hud.DeathFlow.spec` | 34113 / 3840265661 | **34768 / 1888112126** |

All four match and compile. `SplattedScreen.spec` and `DeathCamRig.spec` are unchanged.

### Results (after the push, the live code: SplattedScreenV2 130462 / 969125808 + FinalMotion 12219 / 3455567082,
MatchHud 143313 / 3662601318)

| Filter | Result |
|---|---|
| `Hud/SplattedScreenV2` | **31 / 0** (81.4 s, Studio shared with other sessions' full runs) |
| `Hud/SplattedScreen >` (V1 rollback on Drafts.SplattedScreen_Deathscreen) | **33 / 0** (17.7 s) |
| `Hud/DeathLeave` (first push, beside another session's 15-min full run) | 6 / 3: `:284` "Lit" vs "Locked", `:370` "Covered" vs "Dead", `:418` "Gone" vs "Refused" |
| `Hud/DeathLeave` (alone, right after) | **9 / 0** (31.8 s) |

**DeathLeave hardened by lead (load-proof timers, the same class of fix as RespawnGrace / DeathFlow):** the three
failures were the splat's 5 s clocks running out under load (the lock expiring before the check; the 5 s respawn
making a refused leave stay covered "keptForTimer"). Changes, in `code/specs/DeathLeave.spec.lua`:
- `splat()`: ReadyAt / RespawnAt now + 30 (+ GRACE) instead of + 5;
- the lock test: `State = "Locked"` only while `GetServerTimeNow() < diedAt + lock - 0.25`, else Locked or Lit;
- the L / Y test: the locked-press checks only while the lock still runs (1 s margin), Sent 0 or 1 at the boundary.
Pushed with `push_lead2.json`: 21884 / 574725710 → **22761 / 2360517928** (match, compiles).

## Final state (ds-specs, 2026-10-21)

**In Studio** (`ServerStorage.Tests`, pushed by lead from this folder):

| Spec | Before → after (bytes / sum) | Tests before → after |
|---|---|---|
| `Hud.SplattedScreenV2.spec` | 28793 / 245641894 → 70622 / 3773995351 | 15 → 31 |
| `Hud.DeathLeave.spec` | new → 22761 / 2360517928 (lead's load guards on top of ds-specs' 21884 / 574725710) | — → 9 |
| `Hud.RespawnGrace.spec` | 11978 / 3511338013 → 13161 / 116775059 | 6 → 6 |
| `Hud.DeathFlow.spec` | 34113 / 3840265661 → 34768 / 1888112126 | 25 → 25 |
| `Hud.SplattedScreen.spec` (V1) | 49905 / 423710034, unchanged | 33 |
| `InputCamera.DeathCamRig.spec` | 10056 / 1764021592, unchanged | 8 |

**Numbers, baseline → after** (normal load; lead's runs on the live binder 130462 / 969125808 + FinalMotion
12219 / 3455567082 and MatchHud 143313 / 3662601318):

| Filter | Baseline | After |
|---|---|---|
| `Hud/SplattedScreenV2` | 15 / 0 | 31 / 0 |
| `Hud/SplattedScreen >` (V1) | 33 / 0 | 33 / 0 |
| `Hud/DeathLeave` | — | 9 / 0 |
| `Hud/RespawnGrace` | 6 / 0 | 6 / 0 |
| `Hud/DeathFlow` | 24 / 1 (flake), 25 / 0 | 25 / 0 |
| `Hud/HudCues` | 18 / 0 | 18 / 0 |
| `InputCamera/DeathCamRig` | 8 / 0 | 8 / 0 |

**What these cover on which template:**
- V2 runs the Final mode on `Drafts.SplattedScreen_Final` (the live template once swapped) and both rollbacks (the
  jelly card, live now / `Drafts.SplattedScreen_InkShotJelly` after the swap; the Figma face); all green.
- DeathLeave drives MatchHud with a Final clone.
- RespawnGrace, DeathFlow and HudCues drive the LIVE template, still the jelly card until the swap. The pre-swap
  Final-clone copies (`check/`, `push_finalcheck.json`) were not run (lead: after the swap the regular specs drive the
  Final card in the full suite).

**Open / owed:**
- The swap (lead; waiting for the user's OK), then the full suite on the Final card: the first run of RespawnGrace /
  DeathFlow / HudCues against it.
- `ServerStorage.DsSpecsCheck` (ds-specs' temporary check folder, outside Tests): lead deletes it with the full suite.
- Load flakes left (only in runs 3-5× slower than normal): RespawnGrace `:280` (the waiting count read 4 where its
  bound allows ≤ 3), DeathFlow's slow-boot test. A 4 for a ready time 3 s away fits neither a slow frame (that lowers
  the count) nor the bound's logic. It would need the death info without its ReadyAt (the fallback counts to
  DiedAt + Respawn.Time) or a server clock that stepped back. Not investigated: ds-specs was paused in Studio by the user.
- ds-specs ran nothing in Studio after the user's stop (its last Studio actions: the temp-root dry runs).
