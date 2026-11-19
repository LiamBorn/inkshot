# mm-tp — teleport screen, arrival, match start, return (2026-10-20)

Session **mm-tp** of the lobby matchmaking build (brief: `../CONTRACT.md`; spec: `../../PLAN.md` §2, §5,
`../../code_map/BACKEND.md` E5, E6, F, `../../notes/mm-teleport.md`). Everything below is LIVE in WIP (Studio
`a46a9051-c218-4187-8343-e9b3055f4398`). No playtest was run (only the lead plays).

## What is in WIP now

| Where | What |
|---|---|
| `ReplicatedFirst.LoadingGuiV2` (template, +200 parts) | `Fader.Tint` (v2's navy → plum at 62 % + vignette), `Fader.Board.Dots` (`Glow`, `Sheet` = the dots flipbook, `Pop1-3` native discs, 21 `Drops`), `Fader.Board.Loading.Segments` (`Seg1-8`: Back / Ink (Pop, Shade) / Gloss / Flash / You, 12 `Drops`); attribute `TeleportParts = 1`. All `Visible = false`: the join never shows them. Built by `code/build_teleport_parts.lua` (idempotent; 211 → 411 descendants) |
| `ReplicatedFirst.LoadingScreen.V2` | `options.Variant`: **"Teleport"** (the teleport screen: no card / logo, three gooey lime dots, TELEPORTING or RETURNING TO LOBBY, "2V2 DUEL · TIDEWATER" (lime + white RichText), one typed tip, bar 8 → 20 → 32 → 40 %, the 62 % tint over the world with `Lighting.TeleportBlur` 22, then v2's solid backdrop at `:SetSolid(true)` or 1.5 s by itself; DisplayOrder 69; never reveals, no events; `:Snapshot()` = the posed travel copy stamped for the arrival; `:Handoff()` for the Studio trip; `:SetLabel / :SetNote / :SetHint / :Freeze`), **"Match"** (takes over from `options.Arriving` in one frame after its pictures load, ≤ 1 s: same dev, line, label, status, fill, dots frame, and its clock carries on; LOADING stamps at +0.05, a new line, the dots pop ×1.32 into droplets at +0.30 and the INKSHOT logo lands at +0.37; stages Join, Boot, Save, **Roster**, Pictures; the roster splits the bar into one seat per player in team ink with YOU: WAITING FOR PLAYERS n/N → ADDING BOTS (a seat every 0.25 s) → YOU VS BOTS; READY at the trip's minimum: `MinSeconds` counted from the teleport screen's first frame (the copy's `ShownAt`, else `Hint.SentAt`); `Hint.Late` skips the roster; the 45 s cap stays; the reveal blur stops at 14 for the Equip frame, then clears after 3 s), **"Return"** (the same take-over, the lobby's stages, no NL card, the normal reveal: the lobby's gate opens at Revealing). No Variant = today's join, line for line (its spec still passes). Pure helpers for specs (`dotFrame`, `dotBump`, `stamp`, `modeText`, `mapText`, `statusParts`, `statusRich`, `tripElapsed`, `rosterLabel`, `readArriving`) |
| `ReplicatedFirst.LoadingScreen` (core) | `MatchStages`; `Progress.new(stages?)` (each state keeps its list; old callers unchanged); `Start` fires the new `Started` signal; NEW `StartArrival(options)` (a new screen once the last is gone: the Studio trip), `NewTeleport(options)` (nil in Style V1 / without the parts), `Variant()`, `SetRoster(roster)`, `ReleaseRevealBlur()` (eases the Match reveal blur out over 0.5 s); a V1 fallback destroys an arriving copy; DevBridge `Teleport`, `Arrive`, `Roster` |
| `ReplicatedFirst.LoadingBoot` | First thing: `GetLocalPlayerTeleportData()` + `GetArrivingTeleportGui()`; the copy goes into PlayerGui at once and Roblox's default screen is removed; `Kind "Match"` → `Variant "Match"`, `Kind "Return"` → `Variant "Return"` (Hint = the data, Arriving = the copy); a copy that no screen takes over is destroyed (any failure path too) |
| `Client.Controllers.LoadingController` | Reports **Roster** on a Match screen: `MatchRosterReady / MatchRosterExpected`, done when all are in, when `MatchPhase` leaves Waiting / Lobby (or `MatchBots` is set), or when `ServerRole` isn't "Match"; hands the screen the seats every 0.2 s (`LoadingController.rosterSnapshot`, pure: your team first, YOU first, team inks from `ReplicatedStorage.Teams.<id>.Color` else Tangerine / Cobalt, bots grey once everyone is in or the match started; FFA: you lime, others lavender). Re-attaches to a later screen (`LoadingScreen.Started`: the Studio trip), finishing Save at once when a profile already synced |
| `Client.Controllers.EquipController` | NEW `:OpenPrematch(preview?)`: the opening pick on a match server (BACKEND E6, D12): the respawn look's parts (no SPAWN / Back / hint), the join's blur 14, picks auto-saved as at join (V3 D11), no auto-deploy, pad X / Confirm do nothing; locks `PrematchLead` 0.5 s before Loading ends (Intro spawns everyone), when the phase moves on, or after 90 s (the lock sends `RequestEquipLoadout`, which the server keeps for the next spawn in any phase). Pure rules `prematchOpens`, `prematchLocks`, `viewMode`. Attribute `Prematch = false` = off. DevBridge `Preview { Mode = "Prematch" }` |
| NEW `Client.UI.TeleportScreen` | The CONTRACT API: `Prepare(hint) -> ScreenGui?` (a posed, never-shown travel picture + `TeleportService:SetTeleportGui`; again at MATCH FOUND with the map), `Show(hint?) -> boolean` (the live screen at 69 under the caller's wipe; hides every shown UiScreens screen under 69 through `UiScreens:Hide`, the ink transitions stay; the travel picture follows the live screen every 0.5 s and at each phase), `SetPhase("Teleporting" / "Joining" / "Retry" / "Failed" / "Returning")` (Failed: a lime `OpenWipe` covers, the screen goes and the covered screens go back to their owners), `Hide()`, `ShowUnderWipe(hint)`, `IsShown()`, `Freeze`, `Handoff()`, `Inspect()`; catalog names added to the hint; specs `_setEnv / _live / _reset`. mm-banner's MatchmakingController calls it (checked: Prepare at search start and MATCH FOUND, Show under its wipe, SetPhase Joining / Retry / Failed) |
| NEW `Client.Controllers.MatchTripController` | Match server (`ServerRole "Match"`): at the Match screen's reveal `EquipController:OpenPrematch()` + the mode line **TIDEWATER · 2V2 DUEL** (FredokaOne 40, dark outline, y 60, stamped; dries when the frame locks or after 3 s); `ReleaseRevealBlur` 1 s after the frame opened; Intro: a team-ink `SplatWipe` over the spawn; Duel: **ROUND 1** 1.15 s before the round goes live, **GO!** when it does (`Notify Banner RoundStart` or `MatchPhase Playing`), later rounds ROUND n + GO! from their banner; Results: `TeleportScreen.Prepare` of RETURNING TO LOBBY with the match's coins ("+60 COINS · quests saved", else BACK TO THE LOBBY), shown under a lime wipe 1.6 s before Results end, at Resetting, or on `Notify MatchTrip { Phase = "Leave" }`; gives up after 25 s if no teleport comes. **Studio trip** (Studio only): `Notify MatchTrip Arrive { Hint }` → the teleport screen (shown if needed) goes solid, holds still 1.1 s, `Handoff` → `LoadingScreen.StartArrival { Variant "Match", Arriving }`; `Return` the same into a Return screen. Own ScreenGui `MatchTripFx` (DisplayOrder 56, built in code; not a registered screen). Attribute `Enabled = false` = off. DevBridge `State / Arrive / Return / Round / ModeLine / Leave`. Start is pcall-wrapped (never stops the client's boot) |
| NEW specs | `Tests.Loading.LoadingArrival.spec` (28), `Tests.Loading.TeleportScreen.spec` (8), `Tests.Equip.EquipPrematch.spec` (5) |

## The dots flipbook (the uploaded asset)

`rbxassetid://72402566294452` — `art/teleport_dots_sheet.png` (1024 × 1024, checked 1024 × 1024 in Studio), made by
`make_dots_sheet.py` (a port of `preview/teleport/src/screens.js` `drawDots`: sin² size wave 21 → 34 px + 6 px hop,
0.2 s apart, 1.2 s cycle; metaballs = Gaussian σ 9 px + the outline / fill thresholds; gloss + underside per dot; 4×
supersampled). 24 frames of 340 × 120 design px, 3 columns × 8 rows; frame k at `(k % 3 · 340, ⌊k / 3⌋ · 120)`, stepped
with `ImageRectOffset`. Every frame reads as "working" when frozen (`art/teleport_dots_sheet_preview.jpg`).

## Checksums ((h·31 + byte) mod 2³², `code/` copies are identical; `before/` = the live sources pulled 2026-10-20)

| Script | Before | After |
|---|---|---|
| ReplicatedFirst.LoadingScreen | 58330 / 4595204 | 65111 / 300674042 |
| ReplicatedFirst.LoadingScreen.V2 | 48776 / 3123250078 | 94803 / 1810968039 |
| ReplicatedFirst.LoadingBoot | 1894 / 3090781581 | 3993 / 4085122341 |
| Client.Controllers.LoadingController | 7118 / 1298382510 | 16312 / 2512398985 |
| Client.Controllers.EquipController | 49217 / 3698175285 | 54210 / 1326630994 |
| Client.UI.TeleportScreen | — | 23062 / 3543787660 |
| Client.Controllers.MatchTripController | — | 33793 / 1539397120 |
| Tests.Loading.LoadingArrival.spec | — | 27537 / 4228738973 |
| Tests.Loading.TeleportScreen.spec | — | 13542 / 1965308286 |
| Tests.Equip.EquipPrematch.spec | — | 6223 / 2334550175 |
| (template builder) code/build_teleport_parts.lua | — | 8785 / 4291511445 |

Every push was checksum-guarded (the live source had to equal the `before/` copy or my last push). The patches are
reproducible: `patch_core.py`, `patch_v2.py`, `patch_controller.py`, `patch_equip.py` (exact-string edits on `before/`).

## Specs (filtered runs only, Studio drawing)

- `Loading`: **122 passed, 0 failed** (the 86 existing ones + LoadingArrival 28 + TeleportScreen 8; 1 run failed once on
  my own spec: deferred events need a `task.wait()`, fixed).
- `Equip`: **128 passed, 0 failed** (123 existing + EquipPrematch 5).
- `Core/Contracts` 10 / 0 and `Core/Loader` 18 / 0 (the new controller's unit contract).
- Edit-mode smoke runs before the first push: the join (no variant) still reads `ready 3.97, reveal 4.30, done 4.80`
  without a minimum; teleport → snapshot → Match take-over → READY at exactly 10.0 s from the teleport screen's first
  frame; solo vs bots; Return; a copy-less arrival from SentAt.

## Captures (`captures/`, Edit mode, manual clock, 1910 × 945 viewport)

1. `01_teleport_tint.jpg` — the teleport screen over the world (blur 22 + 62 % tint), the dots mid-wave, the tip typing.
2. `02_teleport_solid_travel.jpg` — solid: the travel picture's look (what Roblox shows frozen between the servers).
3. `03_arrival_waiting_3of4.jpg` — the match server: INKSHOT, the arrival line, WAITING FOR PLAYERS 3/4, team-ink seats + YOU.
4. `04_arrival_ready_4of4.jpg` — READY! 4/4 (lime), the seats' white flash.
5. `05_arrival_you_vs_bots.jpg` — YOU VS BOTS 4/4: YOU + three bot-grey seats (Night talking, STARTER ARENA 2V2).

## Rollback (one switch each, lightest first)

- `MatchTripController` attribute `Enabled = false` (no prematch frame, no mode line / stamps / return screen / Studio trip).
- `EquipController` attribute `Prematch = false`.
- Delete the template parts (`Fader.Tint`, `Fader.Board.Dots`, `Fader.Board.Loading.Segments`) + `TeleportParts`:
  `NewTeleport` returns nil, TeleportScreen answers nil / false, MatchmakingController keeps Roblox's default teleport screen.
- An arrival without TeleportData is today's join already; `Style = "V1"` on `ReplicatedFirst.LoadingScreen` = v1 (an
  arriving copy is destroyed under it).
- Everything: `rollback.lua` (serve this folder, set PORT, DRY = false): restores the five `before/` sources while they
  still hold this build's code, removes the two new modules, the three specs and the template parts. Dry run checked.

## Follow-up the same day (after mm-srv's and mm-banner's answers)

- mm-srv: the trip back is at Resetting + 1 s (TeleportData `{ Kind = "Return", FromMatchId, Reason }`, no reward line), a
  QUIT on a match server at once. So MatchTripController now sets the RETURNING TO LOBBY travel picture as soon as the
  player arrives (and again at Results with the coins): a quit / an aborted match also carries it.
- A picture of a screen nobody saw (`TeleportScreen.Prepare`, `V2 :Snapshot({ Prepared = true })`) carries no `ShownAt`
  (attribute `TeleportPrepared = true`): the next server's minimum then counts from its own first frame instead of from
  a stale stamp. Show's own pictures keep `ShownAt`.
- mm-banner: `SetPhase("Failed", { OnCovered = fn })` runs `fn` under the Failed wipe's cover, right after the screen is
  gone and the hidden screens are back (their banner can land there instead of a fixed 0.65 s). Their LobbyController
  re-arms its loading gate on `LoadingScreen.Started` (115033 / 424486102): the Studio trip's Return plays the full M1.
- mm-srv's Studio trip is live and starts the recorded match at once (Loading → Intro → Playing in ~5 s), sooner than
  the arrival's 10 s trip minimum. New rule: the roster snapshot carries `Live` (MatchPhase Intro / Playing /
  FinalPhase) and a live match is never held for the minimum (nor the bar's even fill): the arrival reveals as soon as
  loading is done, so nobody sits under it in a running round (the opening Equip frame then can't open: the saved
  loadout spawns). Asked mm-srv again for Intro ≥ SentAt + ~16 s so the Equip frame gets its window.
- mm-srv then held Intro as asked: StartMatch when the roster is in, Loading stretched so Intro lands at the formation
  + 21 s (≈ SentAt + 16-18 s, Loading ≤ 20 s), so the arrival reveals during Loading and the opening Equip frame gets
  ≈ 6-8 s; it locks 0.5 s before PhaseEndsAt. Fixed with it: the prematch frame no longer locks on the `Deployed`
  attribute (the Studio trip's suspended rotation sets it for everyone before the match; real match servers never use
  it), so it would have closed the moment it opened in the Studio trip.
- mm-srv: a QUIT in the Studio trip now ends it like a real match server (the last human: AbortMatch, no Results;
  an earlier quitter gets their own `Notify MatchTrip Return` while ServerRole is still "Match"). The client's Return
  never depended on ServerRole; now (1) a Return with no RETURNING screen up shows it under a lime wipe first, waits for
  it, turns it solid, holds, hands over; (2) the return hint gets the coins line when the server's has none; (3) in
  Studio only the client that came through the trip's arrival and hasn't been sent back counts as in the match
  (`inMatch()`): an early quitter gets no more round stamps and no second RETURNING screen when the others' match ends.
- Specs after: Loading 124 / 0 (one more test from another session), Equip 128 / 0, Core/Contracts 10 / 0.

## Fix 2026-10-21: the lobby HUD never came back after a Studio-trip Return (the lead's playtest, ~03:52 UTC)

- Seen: SPAWN → 1v1 → trip → QUIT. The Return ran (log: `[MatchService] match … aborted in Playing: StudioTrip`, then
  `[LoadingScreen] V2 Return Liam: … 6.76 reveal, 7.26 done`), but afterwards `PlayerGui.LobbyScreen.Enabled == false`,
  UiScreens showed nothing, while LobbyController had Shown = LobbyScreen.
- Cause (mine): `TeleportScreen.Show` hid every shown screen through `UiScreens:Hide`. On the way back the server sets
  Deployed = false right after the Notify, so LobbyController presented the lobby (and played its intro) before the
  RETURNING screen's wipe covered; Show then hid it, and the Studio trip's `Handoff` dropped the hidden list. UiScreens
  thought the lobby hidden, LobbyController thought it shown, and its `showScreen` returns early for "the same screen".
- Fix: TeleportScreen now COVERS instead of hiding: the ScreenGuis under it are switched off (UiScreens never told),
  every frame before drawing (a screen its owner shows meanwhile is covered too), and whenever it goes (Hide, Failed,
  Handoff) each covered screen comes back only while UiScreens still has it shown: the lobby LobbyController presented on
  the way back is up again under the opaque arrival screen; the match HUD its owner hid stays off. Same for every return
  reason (Quit, match over, abort / failure all end in the hand-off). `Hide(options)` no longer takes Restore = false.
- New spec case (TeleportScreen.spec): "a Return gives the lobby back: the screen its owner showed on the way back is up
  after the hand-off, the match HUD its owner hid is not" (+ the cover / give-back cases rewritten on real ScreenGuis).
- Full opening: done by mm-banner in their LobbyController (**115583 / 3811192118**, verified live; recipe
  `../banner/edits/LobbyController_return.json`): its `LoadingScreen.Started` handler, when the new screen holds and the
  lobby is the shown screen, calls `lobbyBinder:PlayExit()` (unseen under the opaque screen) and sets `IntroOwed = true`,
  so its Revealing handler plays PlayIntro = the full opening M1 at the Return screen's reveal. (On a Match arrival the
  lobby is already hidden by then: Deployed flips at the Notify, ~2.7 s before the hand-off.) Their run: Loading 125 / 0,
  Lobby 565 / 3 (the 3 = LobbyDrips + LobbySpawnShine ×2, real-time tween specs, Studio not drawing at the time; 565 / 0
  earlier with Studio drawing).
- LoadingController: `Init` returns again when no screen is up and there is no LocalPlayer (an Edit-mode boot logged
  "cannot listen to PlayerDataSync" since the re-attach change).
- Specs after: Loading 125 / 0, Equip 128 / 0, Core/Contracts 10 / 0, Lobby/Matchmaking 32 / 0.

## For the lead / peers

- **mm-srv (asked, no answer yet):** (1) the prematch frame only opens while `MatchPhase` is Waiting / Lobby / Loading at
  the arrival reveal (≈ SentAt + 9.7 s at the earliest): if the receiver starts the match the moment the roster is in,
  Intro usually comes first and nobody gets the Equip frame (the saved loadout still applies). Proposal: Intro no sooner
  than `SentAt + 16` (e.g. a stretched Loading via `SetPhaseDurations`). (2) a `Notify MatchTrip { Phase = "Leave", Hint }`
  ≥ 1.6 s before the return TeleportAsync (LOBBY / QUIT / end); without it RETURNING TO LOBBY shows 1.6 s before Results
  end or at Resetting. (3) `StudioTrip` isn't in Studio yet: my client half waits for its `Notify MatchTrip Arrive / Return`.
- **mm-banner:** their MatchmakingController already calls the API as designed. For the Studio trip's Return to play the
  lobby's FULL opening, LobbyController's loading gate (≈ 2778-2797) must re-arm on `LoadingScreen.Started` (sent them
  the exact hook); today it arms only for the first screen.
- **MatchHud (not mine):** in a Duel it also shows its own small "ROUND 1" / "GO!" toasts under the kill bar; with the
  big stamps they say the same thing twice. Follow-up for the HUD owner if the lead wants one.
- **Lead's playtest checklist (Studio trip):** banner → TELEPORTING → wipe → teleport screen (tint, dots, tip) → solid →
  held frame → Match arrival (LOADING, dots pop, logo, WAITING FOR PLAYERS / ADDING BOTS, READY at ~10 s from the
  teleport screen) → reveal → Equip frame (if the phase allows) + TIDEWATER · 2V2 DUEL → wipe at Intro → ROUND 1 → GO! →
  results → RETURNING TO LOBBY → Return arrival → lobby. Logs: `[LoadingScreen] V2 Match <dev>: ...`,
  `MatchTripController DevBridge State` (Log), `TeleportScreen.Inspect().Log`.

## What only a published two-server test can prove

- That `SetTeleportGui` from the client applies to the server's `TeleportAsync`, and whether Roblox snapshots the GUI at
  the call or at the teleport (both handled: the travel picture is re-set every 0.5 s and at each phase).
- That attributes / the `TeleportMeta` StringValue survive on `GetArrivingTeleportGui()`'s copy (the arrival also reads
  the copy's parts, and `SentAt` backs up `ShownAt`).
- The frozen transfer (the travel picture between servers), the arriving copy shown before LoadingBoot runs, and the
  take-over frame (pictures cached across the teleport?).
- The real Roster numbers (`MatchRosterExpected / Ready`, `MatchTeamId`, `MatchBots`) from mm-srv's receiver, team
  colours before Loading, and the prematch window vs the match's start.
- RETURNING TO LOBBY before the real return teleport, and the lobby server's Return arrival + full opening.
- Phone / gamepad sizes of the new parts (all scale with the 16:9 board; not captured on a phone viewport).
