# Real players first (2026-11-06)

The user asked:

1. Duels **1v1, 2v2, 3v3 and 4v4**: matchmaking searches for about 10–15 s; if no other player queues, the player faces bots.
2. **Team Deathmatch, Capture the Flag and Free-for-all**: the same wait, then a botted match. If a different player
   queues one of these modes, "teleport them into the lowest scoring gamemode".
3. No waiting when a second player queues: pair them with the real player at once.

Asked on 11-06 (AskUserQuestion), the user picked **"Same mode only"**. A drop-in only joins matches of the card it
picked; among those it joins the lowest-scoring one and takes a bot's seat on the team that's behind.

## What it does now (LIVE in WIP, not published)

| Situation | Before (10-20 build) | Now |
|---|---|---|
| Alone in a Duels queue | bot match at once | waits **12 s** for a real opponent, then bots fill (banner: Matching… → Adding bots… → Match found!) |
| Second player queues the same Duels mode within the 12 s | met only if both searched in the same 1 s pass | **paired at once**, on opposite sides; bots fill the other seats (2v2–4v4) |
| A party alone in Duels 2v2–4v4 | bots at once | waits 12 s for an opposing human (a party fills one side only) |
| Alone in TDM / CTF / FFA, no open match with a human | new bot match at once | waits **12 s** for another searcher, then a new bot-filled match |
| Two searchers in the same arcade mode | each started their own match | one match together at once (TDM/CTF: opposite teams; FFA: both in) |
| Arcade search while matches of that mode with real players are running | the open match with the **most humans** | the **lowest-scoring** open match (top team's / top player's score, then total, then most humans, then the most time left); matches with no human left are never picked |
| Late joiner's team in a full bot-filled match | a bot left the largest team (ties: highest id) | ties: the bot leaves the team that's **behind**, so the joiner fills the losing side |
| A party that fills the arcade human cap (4) | starts at once | starts at once (nobody else could join it anyway) |

Not changed: Quick Turf War, Gun Game, Ranked, the Dev playlists, Solo (DevSolo), the 4-human arcade cap, the open-match
join-in-progress itself, the map vote.

## Switches (QueueConfig)

- `REAL_PLAYER_WAIT = 12` (seconds; one number for all seven playlists) — mirrored as `Matchmaking.RealPlayerWait`.
- `COMPETITIVE_FILL = "RealFirst"` (Duels). Rollback: `"Bots"` (bots at once, the 10-20..11-06 behaviour).
- `ARCADE_REAL_PLAYER_FIRST = true` (TDM/CTF/FFA). Rollback: `false` (a new bot match starts at once).
- The lowest-score pick and the team-that's-behind seat need no switch (with no scores they act as before).
- Full code rollback: run `tools/rollback.lua` in Studio (Edit, execute_luau; checksum-guarded: it writes nothing unless all
  15 scripts are exactly at the "after" checksums below), then set
  `StarterGui.UI.GamemodesScreen.Minimal.Canvas.Shell.Content.List.Sec_Duels.Sub.Text` back to
  `Rounds · one life each · vs bots for now`.

## Changes (pushed checksum-guarded via `tools/push_{server,client,specs}.lua`; checksum = (h*31+byte) mod 2^32)

| Script | Before | After | What |
|---|---|---|---|
| ReplicatedStorage.Shared.Config.QueueConfig | 22357 / 3172140645 | 24529 / 106367575 | `Playlist.RealPlayerWait`, `REAL_PLAYER_WAIT`, `COMPETITIVE_FILL "RealFirst"`, `ARCADE_REAL_PLAYER_FIRST`, `Matchmaking.RealPlayerWait / ArcadeRealPlayerFirst` |
| MatchmakingService.MatchFormer | 7949 / 1775319448 | 9919 / 2768900372 | `RealPlayerWait(playlist)`; `Form` waits until real players stand on 2 sides (or full of humans) or the wait ran out; `Plan.Sides`; `SecondsUntilStart` counts the wait |
| MatchmakingService.OpenMatches | 16106 / 3277655208 | 17960 / 2501761112 | entry `Score` / `ScoreTotal` (parse, Keep); `pick` = lowest score first, humans > 0 only |
| MatchmakingService.MatchPort | 8566 / 2644864911 | 10128 / 180882112 | `GetScores()` → (top, total): team scores, or FFA players' Kills; feature-detected |
| MatchmakingService | 61815 / 4194984112 | 63239 / 515675145 | new arcade matches published at Score 0; the match server's keeper writes the score every 5 s; formation log says sides / "vs a real player" / wait; late-joiner safety net uses `FillPlan.SeatToFree` |
| Server.Bots.FillPlan | 2805 / 1742868791 | 3872 / 3040047843 | `SeatToFree(bots, counts, scores)` (pure) |
| Services.BotService | 59724 / 3141972038 | 60003 / 3402041101 | a human joining a full match: the bot leaves via `FillPlan.SeatToFree` (largest team, ties: the team behind) |
| Client MatchmakingModel | 27661 / 3233170495 | 28201 / 3486586282 | `botsAfter` = the playlist's RealPlayerWait (banner "Adding bots…" after 12 s) |
| Client GamemodesModel | 25344 / 3302550330 | 25862 / 576749217 | Duels texts: Sub "bots fill empty seats" (was "vs bots for now"), step "a few seconds" (was "starts at once"), facts for "RealFirst" ("A real player first, else a bot" / "Real players first · bots fill the rest") |
| StarterGui.UI.GamemodesScreen.Minimal…Sec_Duels.Sub (TextLabel) | "Rounds · one life each · vs bots for now" | "Rounds · one life each · bots fill empty seats" | template text (the binder builds it at Edit time) |
| Tests.Social.MatchFormer.spec | 14681 / 3956216207 | 19184 / 1989312644 | live Duels now RealFirst; new "real players first" block (4 cases) |
| Tests.Social.Structure.spec | 9785 / 2733306791 | 10480 / 1223196231 | "RealFirst" allowed; RealPlayerWait on the 7 playlists |
| Tests.Social.OpenMatches.spec | 13881 / 828601156 | 17481 / 3462454183 | lowest-score pick, no-human matches skipped, score parse, Keep stores the score, `SeatToFree` |
| Tests.Social.MatchPort.spec | 5721 / 620910967 | 7643 / 2456923269 | `GetScores` (teams, FFA, broken, missing, empty) |
| Tests.Lobby.Matchmaking.spec | 41017 / 305226519 | 41927 / 628848796 | `botsAfter` live = 12 s for Duels + arcade; the model reaches AddingBots at 12 s |
| Tests.Lobby.GamemodesMinimal.spec | 32481 / 3009963573 | 32881 / 1027664722 | the new Duels sub line and RealFirst facts |

Exact copies: `before/` (pulled live 2026-11-06, every checksum matched) and `after/`; the hunks in `tools/edits_*.json`.

## Verified (2026-11-06)

- Specs (Edit): **Social 295 / 0 / 7** (was 286: +9 new), Lobby/Matchmaking 32 / 0, Lobby/GamemodesMinimal 23 / 0,
  Lobby/GamemodesScreen 25 / 0, Lobby/MatchingBar 30 / 0, Menus/PlaylistQueue 11 / 0, Menus/QueueReasons 10 / 0,
  Modes/Duel 15 / 0 / 1, Bots 118 / 0 / 10, Rotation/MatchServerBoot 3 / 0, Core/Contracts 10 / 0.
- Studio playtest (one player, the Studio trip):
  - A. Duels 1v1 alone → `formed for Duels1v1: 1 human(s) on 1 side(s) (vs bots, oldest search 12.2 s), 1 bot slot(s)`.
  - B. A fake searcher from another lobby job in the shared Duels 1v1 queue, then the player queues →
    `2 human(s) on 2 side(s) (vs a real player …), 0 bot slot(s)`; the player's search ended 2.5 s after queueing.
  - C. TDM alone → `1 human(s) on 1 side(s) (vs bots, oldest search 12.9 s), 7 bot slot(s)`; the client banner read
    Matching… (0–12 s) → Adding bots… (+12.1 s) → Match found! (+13.9 s) → Teleporting… (+15.2 s); the running trip
    match's open-match entry read `score=2 total=4` against live team scores 2–2 (the keeper → GetScores → Keep path).

## Not verified (needs the published two-player test, like the existing drop-in item)

- A real second player dropping into a running arcade match: the lowest-score pick across several live servers, and the
  bot seat on the losing team (both covered by specs only).
- Two real players pairing across two lobby servers (the shared MemoryStore queue; covered by the fake searcher above).

## Seen, not changed (Studio only, older than this change)

During test B the fake opponent never arrived, so the trip's match was still waiting for its roster (RosterWait 20 s) when
the trip was ended by hand. That waiting `MatchPlaceReceiver:Run` was not cancelled: 4.5 s after the Return it tried
`StartMatch` over the resumed lobby round and logged `StartFailed` (nobody was sent anywhere; the round played on). A real
match server has no lobby round, so it never meets this. A fix would be to have `stopReceiver` cancel a receiver that is
still waiting.

## Round 2 (2026-11-06, later): three live-audit items folded in

Asked by the "Gameplay settings, camera, and join bugs" session (its user picked "All code fixes"). The items are from
`reference/live_audit_2026-11-06/FINDINGS.md` #7 and `server_roles_matchmaking.md` 1.4 / 1.5 / 2.3. Folder:
`audit_fixes/` (before = the round-1 after state).

- **#7, stale open-match entries.**
  - At shutdown, a match server's BindToClose now also closes its open-match entry, under every arcade playlist:
    `registry:Close(queueId, privateServerId)`. Every playlist, because a vote server's entry follows the winning mode.
  - Every Keep now stamps `KeptAt`. `OpenMatches.pick(…, staleAfter)` skips an entry not kept for more than
    `2 × OpenMatchRefresh` (10 s). `placeLate` passes it as `StaleAfter`.
  - **Deviation from the audit sketch:** the sketch said to skip by UpdatedAt. I skip only entries whose server has kept
    them at least once (KeptAt set). A just-formed entry isn't kept until its match starts (roster wait + prematch, up to
    ~30 s). Judging it by age would hide new matches from a second real player, which the round-1 pairing needs. Such an
    entry still lives by its TTL (RosterWait + OpenMatchTtl), and BindToClose covers a server that dies before its first
    Keep.
  - Not done: the sketch's third part (a lobby re-queues a Return whose Reason is NoMatchRecord).
- **1.5:** `BotService.prebuildGraphs` returns on a match server (`isMatchServer()`, Deployment, pcall'd: a failure keeps
  the old behaviour). A match server's map builds its own graph when it loads, during the stretched Loading.
- **1.4:** `RequestCustomLobbyAction` is refused first thing on a match server (`Lobby.Rejected` Info "…: MatchServer"),
  and the party ready interceptor passes through there.

| Script | Before (round 1 after) | After |
|---|---|---|
| MatchmakingService.OpenMatches | 17960 / 2501761112 | 19195 / 2280845285 |
| MatchmakingService | 63239 / 515675145 | 64654 / 2579830389 |
| Services.BotService | 60003 / 3402041101 | 60567 / 406643623 |
| Tests.Social.OpenMatches.spec | 17481 / 3462454183 | 19931 / 3340055443 (+2: stale pick / KeptAt, placeLate StaleAfter) |
| Tests.Rotation.MatchServerBoot.spec | 3493 / 3840602710 | 5605 / 3566278108 (+3 source checks, the spec's own style) |

**Runs:** Social 297 / 0 / 7, Rotation/MatchServerBoot 6 / 0, Bots 118 / 0 / 10, Lobby/Matchmaking 32 / 0,
Menus/QueueReasons 10 / 0, Security/QueueRace 1 / 0, Core/Contracts 10 / 0. Specs only: no playtest, because a lobby boot
is unchanged and a match-server boot can't run in Studio.

**Rollback:** `audit_fixes/tools/rollback_round2.lua` (checksum-guarded), then `tools/rollback.lua` for round 1.

## Round 3 (2026-11-07): TDM / CTF / FFA join an ongoing match first, else start at once

The user: "When a player queues up for TDM, Capture the Flag, or FFA it should prioritize them joining a current ongoing
match for right now". Folder: `arcade_no_wait/` (before = the round-1 after state; Studio matched it).

- **What changed:** `QueueConfig` `ARCADE_REAL_PLAYER_FIRST = false`. Every formation pass already sends a search into an
  ongoing match first (`OpenMatches.placeLate`, the lowest-scoring one with room and a real player in it). What changes
  is the case with no such match: before, the search waited 12 s for another searcher; now a bot-filled match starts at
  once. The next player who queues drops into it (a just-formed match is published open). Two searchers in the same
  pass still start one match together. The Duels keep their 12 s wait (`COMPETITIVE_FILL = "RealFirst"`).
- **This reverses the user's 11-06 pick** for the arcade cards ("go for about 10-15 seconds ... then a botted match"),
  on their 11-07 request. Rollback: `ARCADE_REAL_PLAYER_FIRST = true` (one line), or `arcade_no_wait/tools/rollback.lua`
  (checksum-guarded, both scripts below).
- **No code bug was found in the drop-in.** Today's logs show TDM searches in Studio (16:41, 16:59, 17:04 UTC, waits of
  13-18.5 s) and in the published game (~16:57, ~16:59) on the same account (LiamBorn). Studio's matchmaking is a local
  simulation (mock MemoryStore, the Studio trip), so a Studio session and the live game never see each other's searches
  or matches. One account also can't be two players live. The drop-in needs two accounts in the published game.

| Script | Before | After |
|---|---|---|
| ReplicatedStorage.Shared.Config.QueueConfig | 24529 / 106367575 | 25129 / 2452158546 |
| Tests.Social.MatchFormer.spec | 19184 / 1989312644 | 19902 / 64467348 (the 3 arcade cases follow `Matchmaking.ArcadeRealPlayerFirst`) |

**Runs:** Social 300 / 0 / 7, Lobby/Matchmaking 32 / 0, Lobby/GamemodesMinimal 23 / 0, Lobby/MatchingBar 30 / 0,
Menus/QueueReasons 10 / 0, Menus/PlaylistQueue 11 / 0, Security/QueueRace 1 / 0, Rotation/MatchServerBoot 6 / 0,
Core/Contracts 10 / 0. **Studio playtest:** TDM alone → `formed for QuickTeamDeathmatch: 1 human(s) ... (vs bots, oldest
search 0.3 s)`. The running trip match's registry entry read `open=true humans=1 max=4 free=3 kept 1.3 s ago, 251 s
left`, and `OpenMatches.pick(size 1)` returned it (what a second searcher's lobby sees). Still owed: the published
two-account test.
