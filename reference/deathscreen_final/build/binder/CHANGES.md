# DeathScreenFinal binder: SplattedScreenV2 "Final" mode, pushed in WIP (2026-10-21)

The request (user, 2026-10-21): "Studio is open, build this entire plan … If there is anymore recommendations please
do it", split over parallel sessions (`../CONTRACT.md`). This session (ds-binder) owns only
`…UIController.MatchHud.Screens.SplattedScreenV2` and its new child `FinalMotion`. Plan `../../PLAN.md` (every ★
pick), motion reference `../../preview/src/ds.js` (the approved videos' engine).

**Nothing changes in the live game until the lead's swap.** Today's live template (`Spawn = "Lobby"`) still binds the
Jelly mode, unchanged. The Final mode runs only on a template with a `SplatCard.LobbyButton`
(`Drafts.SplattedScreen_Final`).

## What was built (the contract's binder section, items 1-7)

| # | Contract item | Built |
|---|---|---|
| 1 | Feature-detect | `LobbyButton` in the SplatCard → **Final** (wins over a Blob); `SpawnButton.Blob` → **Jelly**; else **Face**. `view.Mode`, `Inspect().Mode` in every mode. Jelly / Face code paths unchanged (their only additions are no-op checks on fields that stay nil there). |
| 2 | Roles | No Avatar / Health parts (the existing code skips missing parts). New role `Lobby` (`CARD_ROLES.LobbyButton`), ENTER 0.53 plan s = 2.12 s, V1's SPLAT_WELL landing turning in from the other side (sign +1; SPAWN is −1). Posed by Size like SPAWN (UiFx owns its UIScale). |
| 3 | SPAWN (Final) | Face mode's states plus D3: the face is `FACE_LIME × 0.42` while waiting, and a lime `Fill` grows from the face's left edge with server time since the splat (`FinalMotion.fillFor`), never narrower than its height. The word is at 75 % (V2's LABEL_WAIT) and the key line at 60 %. Key line = `"[" .. key .. "]"` from SetRespawnKey; `""` hides it. Kept: the ready punch ×1.12, green droplets, "SpecialReady" cue, shine every 2 s, "SPAWNING...", the 2 s re-arm. New: hover ×1.05, 3 px up, the word #FFE240; press 0.93 → 1.06 → 1 (Jelly.press) with the 0.3 s white flash; the key line fades over 0.3 s once asked or once the cover starts. |
| 4 | LOBBY | States `Locked / Lit / Leaving / Refused / Gone / Hidden` (below). `SetLobbyKey`, `SetLeave(text, tone)`, `TryLeave(now)`; its own click / tap → `TryLeave`. Locked face ×0.62, word 60 %, key 45 %; at the lock's end a pop ×1.08 (full speed) and locked → lit over 0.15 s. Hover ×1.05, 3 px up, face +18 % white, word yellow (once lit). Leave press: 0.93 → 1.06 → 1, white flash 0.3 s, "LEAVING...", SPAWN and its number dry away (InkSplat.dry, full speed). Refusal: shake ±6 px 12 Hz 0.3 s, the reason in red #FF5A5A with the key line's UIStroke on, for 2 s. |
| 5 | M13 wiggle | `FinalMotion.wiggle` (ds.js `splatWiggle` 1:1, WIGGLE numbers) from 1.64 s (the splat's landing), eased in 0.4 s. Splat, outline and the three glosses: home Size × (1+w, 1−w) along each part's own axes, offsets from the splat centre × the same, sway on Rotation. The landing's EnterScale stays uniform. Droplet bobs ±4 px; texts still. Impacts: ready time, SPAWN press, LOBBY leave press, refused LOBBY presses (own or the row's). |
| 6 | M14 wave | `Border.Wave` strips (252, read from their `Edge / Along / Depth` attributes and the Wave frame's attributes) stretch from their screen edge so the slime's inner edge moves by the wave (`FinalMotion.waveAt`, ds.js 1:1; From 0.62 s, eased 0.5 s). The slam (FloodScale on Border) and the killer's ink (`paint`: every non-NoTint ImageLabel in Border) apply to the strips as to the tiles. The drips ride the top edge's wave at their column; a let-go drop keeps its release offset and falls straight. `BorderWave = false` → the 8 tiles show, Wave hidden, nothing moves. Reduce Motion (FullMotion off) or `MotionStyle = "Goo"` → border still. |
| 7 | Inspect | `Mode`, `SpawnFill`, `SpawnKey`, `Lobby = {State, Text, Key, LockedUntil, Reason}`, `Wave = {Strips, Running, Amp}`, `Wiggle = {Running, Squash}`, plus `SpawnKeyShown`, `SpawnHover`, `Lobby.Hover`, `Lobby.Shown`. Everything V2 reported before stays. |

### LOBBY state machine (priority order)
- **Hidden:** `DeathInfo.LobbyAllowed == false` (also the reported state off-screen).
- **Gone:** SPAWN was pressed (TryRespawnNow sent) or the cover started (`CanRespawn()` false) without a leave of ours. LOBBY dries away. It stays gone for this death even if SPAWN's request re-arms after 2 s.
- **Leaving:** TryLeave sent (`host.RequestLeave()` returned true), or SetLeave tone "busy" (e.g. a leave sent from the HUD just before the splat). Once a leave is out, only a "refused" tone cancels it; then SPAWN fades back in over 0.15 s. A later "Idle" is ignored, so MatchHud resetting its row while the HUD is hidden can't flash LOBBY back after "Left".
- **Refused** (2 s): the row's refusal (SetLeave tone "refused": its text, Reason "Leave") first, else the card's own. "IN COMBAT" means pressed during the lock, nothing sent (Reason "InCombat"). "Can't now" means `RequestLeave` returned false, errored or is missing (Reason "NotSent").
- **Locked:** `serverNow < LobbyLockUntil`. LobbyLockUntil absent, not a number, or ≤ DiedAt: no lock (lands lit).
- **Lit:** otherwise.

TryLeave(now): `now` is the Step clock (MatchHud's `self._now`, as for TryRespawnNow). The lock check converts it with the last frame's `ServerNow − Now`. Ignored (false, no cue) when not Final, Hidden, Gone, already Leaving, SPAWN pending, or the cover started. **Cues: TryLeave owns them**: Confirm when sent, Error on a lock or not-sent refusal. SetLeave plays nothing; MatchHud keeps its own Error for the server's late refusal.

## Code (`StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens`; checksum = (h*31+byte) % 2^32)

| Module | Before | After (live now) | What |
|---|---|---|---|
| `SplattedScreenV2` | 93846 / 4147041590 (= MAP §0.2) | **130462 / 969125808** | the Final mode (above), Jelly / Face unchanged |
| `SplattedScreenV2.FinalMotion` | new | **12219 / 3455567082** | pure: the Final numbers and curves (ds.js 1:1) + `stripOffset` (seams) |

Pushes, each checksum-guarded both ways and compile-checked (port **8877**: the contract's 8873 was already taken by
the FinalGameplayHUD lead's server):
1. `push.json` / `push.lua`: V2 93846 / 4147041590 → 130365 / 3945611901; FinalMotion new 10922 / 1889025808.
2. `push2.json` / `push2.lua`: FinalMotion → 11036 / 237412353. `hover()` returns 0 when the clock is before the hover's
   end (a fresh death on a restarted clock read as hovered in the smoke test).
3. `push3.lua` (inline): FinalMotion → 12219 / 3455567082, V2 → 130462 / 969125808. The wave seams (below).

Local copies: `before/` (the pull), `code/` (now), `pull/` (dispatcher, V1, the four specs, read-only). Not touched:
the dispatcher `SplattedScreen` 1867 / 490879802, `SplattedScreenV1` 92121 / 1200720383, MatchHud, any template.

## Choices where ds.js / the contract left room (tell the lead if any should change)
- **No dark dip at the ready time.** ds.js hides the fill the frame SPAWN turns ready and blends the face dark → lime,
  which flashes dark for 0.15 s. Here the fill stays full width until the face is lime, so it reads as the fill
  completing (M7).
- **Wave seams (M14).** ds.js stretched every strip. That opened 1-2 px lines of background where the top / bottom
  corner pools meet the side bands (y 240 / 840), and the side strips moved up to ±7 px right at those junctions
  (a step). `FinalMotion.stripOffset` keeps strips whose slime runs to their far end (Depth ≥ Reach, the corner
  pools) still, and eases the side strips to zero within 100 px of the junctions (`Taper`), per the plan's "the
  seams between the strip groups stay still". `captures/junctions_zoom_before_fix.png` / `_after_fix.png`.
- **Goo / Reduce Motion "only fade"** for SPAWN and LOBBY in Final: no landing scale or turn (Goo: alpha only; LOBBY
  0.12 s after SPAWN), no ready punch, no hover growth / lift, no press squish, no shake, and the dries are fades. The
  colours and words still change (yellow hover word, lighter face, red refusal).
- The fill's minimum width is its height (the contract), not ds.js's 0.62 × height. Identical in TDM / CTF (40 % at
  landing).
- The text dims ramp with the 0.15 s locked → lit blend (ds.js jumps).
- A leave before the ready time (no lock: matchmade) skips SPAWN's ready punch, droplets, cue and wiggle impact.
- LOBBY has no shine sweep (ds.js); its template `Shine` stays hidden.
- The wiggle's and the wave's clock is the time since the splat (ds.js used scene time): same motion, another phase.
- Test hook: `screen:_setHover("Spawn" | "Lobby", hot)` (what UiFx's StateChanged calls).

## Specs (run through FreshRequire + TestRunner.RunDetailed, own filters only)

| Filter | Baseline (before any push) | After push 1 | Final (after push 3) |
|---|---|---|---|
| `Hud/SplattedScreenV2` | 15 / 0 | 15 / 0 | 15 / 0 |
| `Hud/SplattedScreen` | 48 / 0 | 48 / 0 | 48 / 0 |
| `Hud/RespawnGrace` | 6 / 0 | 6 / 0 | 6 / 0 |
| `Hud/DeathFlow` | 24 / 1 * | 25 / 0 | 25 / 0 |

\* `DeathFlow.spec:529` "expected Covered to be Dead": MatchHud / RespawnFlow timing under load (the 10-20 records
note the same flake). Other sessions' runs of the filter at the same minute passed 25 / 0, and it isn't in the binder.
The specs were still the 10-18 versions (`SplattedScreenV2.spec` 28793 / 245641894); ds-specs is writing the Final
specs against this binder.

## Verified
- **Final smoke test** (`smoke_final.lua`, FreshRequire dispatcher on a ServerStorage clone of
  `Drafts.SplattedScreen_Final`, whole deaths through `Step`):
  - TDM: Locked LOBBY with "[L]" at 2.3 s; fill 0.64 at 3.2 s; a press at 4.0 s is refused ("IN COMBAT", red, stroke
    on, shake 3.7 px, Reason InCombat, nothing sent); ready at 5 s (face blends, Count 5/Auto); Lit at 6.2 s;
    hovered: yellow word, ×1.05; a lit press sends once, then "LEAVING...", and `TryRespawnNow` is false. The row's
    "In combat" refusal brings SPAWN back; Idle returns to Lit.
  - SPAWN path: hover 1.0, the press sends once, "SPAWNING...", LOBBY Gone (dried by 0.18 s), TryLeave false, the key
    line gone 0.3 s after.
  - No lock (`LobbyLockUntil` 0): lands Lit; RequestLeave false → "Can't now" / NotSent. A leave before the ready time
    stays Leaving.
  - `LobbyAllowed = false`: Hidden, TryLeave false. Touch keys: no key lines; the refusal still shows.
  - Destroy leaves 0 runtime instances.
- **Switches and other modes** (`smoke_switches.lua`):
  - A clone of today's live template still binds Jelly: the Jelly fields are there, the Final ones nil; TryLeave false,
    SetLeave / SetLobbyKey change nothing; TryRespawnNow still works.
  - `BorderWave = false`: 8 tiles shown, Wave hidden, strips home, drips don't ride (Drip03 0.154 vs 0.160 with the
    wave).
  - `SplatWiggle = false`: splat at home size / rotation.
  - Goo, and Reduce Motion with FullMotion off: no wave, no wiggle, LOBBY rotation 0, SPAWN at home size.
- **Edit-mode previews:** Studio isn't drawing (`screen_capture` times out), so the layouts were dumped from the real
  binder (`dump_final.lua`, Screen laid out at 1920 × 1080) and redrawn with the game's art (`render_layout.py`, from
  the 10-17 build; no missing art).
  - `captures/render_fwait.png` (3.2 s), `render_fready.png` (6.0 s), `render_frefused.png` (a LOBBY press at 4.0 s,
    drawn at 4.12 s), `render_fleaving.png` (a lit press at 6.2 s, drawn at 6.32 s).
  - `captures/compare_final.jpg`: the approved `mock_waiting.jpg` / `mock_ready.jpg` beside the redraws. They match:
    card place, dark face + fill, key lines, the corner number, LOBBY locked / lit, the border and drips.
  - The redraw fits text to its box, so word sizes are approximate; ViewportFrames would be boxes (none here).

## Rollback
- The whole screen: the lead's `rollback.lua` (template swap back to `Drafts.SplattedScreen_InkShotJelly`). Jelly mode
  binds it; no code change.
- The wave alone: gui `BorderWave = false`. The wiggle alone: gui `SplatWiggle = false`.
- The code: re-push `before/SplattedScreenV2.lua` (93846 / 4147041590) over 130462 / 969125808, and delete
  `SplattedScreenV2.FinalMotion`.

## Not done / open
- **Live playtest** (lead): real clicks and taps, L / pad Y through ds-hud's MatchHud wiring, the leave wipe, the
  combat lock against the server's answer, a matchmade leave.
- **On-screen captures:** Studio wasn't drawing; the redraws stand in. Hover yellow and the shine sweep weren't
  captured (shown by Inspect and in the redraw of `fready`).
- **Phone sizes** not checked here: the strips are Scale-laid on the Border like the tiles, and the card sits in the
  16:9 board, as today.
- **Cost:** 252 strips × (Size + Position) writes a frame while the screen shows (only changed ones) was not measured on
  a phone. If needed, the template can use 40 px strips (plan §12).
- ds-hud conventions sent 2026-10-21 (TryLeave clock, cues, SetLeave every frame with LobbyLeave.label's tones); no
  reply received in this session.
