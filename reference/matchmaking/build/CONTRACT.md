# Lobby matchmaking — BUILD contract for the parallel sessions (2026-10-20)

Lead: the "Lobby matchmaking system plan" session (this contract, the integration, the full suite, the ONLY playtests,
CHANGES.md, memory). Studio: **WIP (placeId 116196356143708)**, studio_id **`a46a9051-c218-4187-8343-e9b3055f4398`** (changed 17:17 after the place was closed and reopened; the old `35f21548-…` is gone — if a call says "not connected", run `list_roblox_studios` and use the one named "WIP (placeId: 116196356143708)", never the unnamed start-page instance)
(load the Studio tools with ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,
mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__script_search,mcp__Roblox_Studio__multi_edit,
mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,
mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_console_output`).

## What the user asked (2026-10-20, their words)
> Go with the recommendations and make it live
> 1. Make sure to import this frame from Figma and put it within Studio   (= the Matchmaking Banner 1160:242 in LobbyHUDNew)
> 2. Change Gun Game to "Capture the Flag"
>    1. Whenever people queue up for "Capture the Flag, Team Deathmatch, and Free For All" make it so that a user is able to
>       join a match with the bots, up to 4 real players per one of those servers.
>    2. If people queue up for 1v1, 2v2, 3v3, and 4v4 make it so that there is only real players but for right now it should
>       be just bots
>       1. Create base plates for these modes for right now
> 3. Make some starter maps for "1v1, 2v2, 3v3, and 4v4"
> (then:) Open up multiple chats/worktrees to speed this up

**The plan is the spec:** `reference/matchmaking/PLAN.md` (all ★), `code_map/BACKEND.md` (file-by-file change list, §J who
edits what), `code_map/MAP.md` (line refs + checksums of LOCAL COPIES: re-read the live script before editing),
`code_map/TESTING.md`, motion numbers in `notes/mm-lobby.md` (banner B1–B12, Gamemodes G1–G6) and `notes/mm-teleport.md`
(teleport / arrival). The user's new points above override the plan where they differ:

| Plan said | Now (user, 2026-10-20) |
|---|---|
| D6: Gun Game / FFA stay "Soon!"; TDM card = Join the lobby rotation | **Gun Game card → Capture the Flag.** CTF, TDM and FFA cards **queue** (arcade playlists, below). The lobby's rotation keeps running (D7) but no card deploys into it any more; `SpawnAction = "Deploy"` is the rollback path to it. |
| D4: Duels search 20 s, then bots | **Competitive (1v1–4v4) = "just bots for right now"**, with a switch to humans-only later (below) |
| Duels play on Tidewater | **Four starter "baseplate" maps**, one per size, are the Duels' map pools |
| D16: Figma states first | Skipped for now (the user said make it live): the banner frame is imported as designed; states are code-driven |

## Shared values (nobody changes these without the lead)

**Playlists** (`QueueConfig.Playlists`; server session edits):
| Card (GamemodesScreen) | QueueId | Mode | Team size | Humans | Bots |
|---|---|---|---|---|---|
| `Duel1v1Card` | `Duels1v1` | Duel | 1 | competitive fill switch | yes for now |
| `Duo2v2Card` | `Duels2v2` | Duel | 2 | 〃 | 〃 |
| `Trio3v3Card` | `Duels3v3` (new) | Duel | 3 | 〃 | 〃 |
| `Squad4v4Card` | `Duels4v4` (new) | Duel | 4 | 〃 | 〃 |
| `CaptureTheFlagCard` (was `GunGameCard`) | `QuickCaptureTheFlag` | CaptureTheFlag | 4 (4v4) | **≤ 4 per server** | fill to 8 |
| `TeamDeathmatchCard` | `QuickTeamDeathmatch` | TeamDeathmatch | 4 (4v4) | **≤ 4 per server** | fill to 8 |
| `FreeForAllCard` | `QuickFreeForAll` | FreeForAll | — (8 players) | **≤ 4 per server**, MaxPartySize 1 | fill to 8 |
| `RankedCard` | — | locked | | | |
| (Studio only) | `DevSolo` | Duel 1v1, `Solo = true` | 1 | 1 | 1 bot |

- **Competitive fill switch** `QueueConfig.Matchmaking.CompetitiveFill`: `"Bots"` (**now**: Duels start at once with bots,
  SearchExpansion `{ {After = 0, MinHumansFraction = 0} }`, BotFill true; two humans searching in the same second still meet),
  `"BotsAfter"` (plan D4: 20 s then bots), `"HumansOnly"` (BotFill false, a full lobby of humans). The banner reads ADDING
  BOTS... only in `"BotsAfter"` at the playlist's last stage.
- **Arcade = drop-in with bots, ≤ 4 humans per server** (`Playlist.MaxHumans = 4`, `JoinInProgress = true`): the lease holder
  first sends searchers into an **open** arcade match server of that playlist (a MemoryStore registry the match server keeps
  fresh while it has < MaxHumans humans and > 60 s left), else reserves a new server and starts at once (bots fill the rest).
  A late joiner replaces a bot. Fallback if join-in-progress isn't done in time: start after a 5 s gather window with up to 4
  humans (`JoinInProgress = false`). Each arcade match is one match; at its end everyone goes back to a lobby (D13).
- **Starter maps** (maps session builds; ids are contract): `Starter1v1`, `Starter2v2`, `Starter3v3`, `Starter4v4`
  (DisplayName "Starter Arena 1v1" … "Starter Arena 4v4"), `SupportedModes = "Duel"`, `IsTestMap = false`, `MaxPlayers` 2 / 4 / 6
  / 8. Playlist `MapPool`: Duels1v1 → {Starter1v1}, Duels2v2 → {Starter2v2}, Duels3v3 → {Starter3v3}, Duels4v4 → {Starter4v4}.
  Arcade playlists use today's quick-play maps (Tidewater).
- **Keys** (server session is the ONE owner of `Shared.Types.Keys`): `Keys.UiScreens.MatchmakingScreen = "MatchmakingScreen"`,
  `Keys.MatchmakingAttributes = { ServerRole, MatchQueueId, MatchTeamSize, MatchSize, MatchBots, MatchRosterExpected,
  MatchRosterReady, MatchTeamId }` (ReplicatedStorage attributes; `MatchTeamId` on the Player). Ask the server session for any
  other key.
- **Status sequence** (QueueStatus.State): `Idle` → `Searching` → `Found` (formed; MATCH FOUND!) → (`TeleportDelay` = **3.0 s**,
  `QueueConfig.Matchmaking.TeleportDelay`) → `Joining` (TeleportAsync now; held 30 s) → (`Joining` + Reason `TeleportRetry`)* →
  gone (teleported) or `Searching` + Reason `TeleportFailed`. New reasons: `InRound`, `Deployed`, `MatchServer`, `Cooldown`,
  `TeleportRetry`, `TeleportFailed`, `Full`.
- **`MatchFound`** (s2c, additive fields): `{ MatchId, ModeId, MapId, Teleporting, QueueId, TeamSize?, JoinInProgress? }`.
- **TeleportData** (display hint only): to a match `{ Kind = "Match", MatchId, QueueId, ModeId, MapId, TeamSize, SentAt =
  GetServerTimeNow(), Late = true? }`; back `{ Kind = "Return", FromMatchId, Reason?, RewardLine? }`.
- **`ServerRole`** ReplicatedStorage attribute `"Lobby"` | `"Match"`, set in `Server.Bootstrap` before `Net.Server.Init()`.
- **Studio trip**: `Notify { Kind = "MatchTrip", Data = { Phase = "Arrive" | "Return", Hint = <TeleportData> } }`.
- **Client APIs**:
  - `Client.Controllers.MatchmakingController` (banner session): `:Join(queueId) -> boolean`, `:Leave() -> boolean`,
    `:GetState() -> { State, QueueId, StartedAt?, Reason? }`, `.StateChanged` (Signal). Gamemodes calls these.
  - `Client.UI.TeleportScreen` (teleport session) — the lobby/match side of the teleport screen:
    `.Prepare(hint) -> ScreenGui` (clone + fill + `TeleportService:SetTeleportGui`), `.Show(hint)` (under the wipe's cover),
    `.SetPhase("Teleporting" | "Joining" | "Retry" | "Failed" | "Returning")`, `.Hide()`. MatchmakingController calls them.
    Arrival lives in ReplicatedFirst (LoadingBoot / LoadingScreen "Match" variant), owned by the teleport session.
- **Display order**: MatchmakingScreen = ScreenPolicy layer Toast, Order −1 → DisplayOrder **54**; registered screens 23 → **24**.
- **Switches / rollback**: `QueueConfig.Deployment.Mode = "SinglePlace"`; LobbyScreen gui `SpawnAction = "Deploy"`;
  GamemodesScreen gui `Matchmaking = false`; `MatchmakingScreen.Enabled = false`; LoadingScreen without `Variant`.

## Who owns what (edit ONLY your files; ask the owner via SendMessage otherwise)
| Session | Files |
|---|---|
| **server** (`mm-srv`) | QueueConfig, QueueService (+QueueCore, QueueTypes, MemoryStoreQueuePool, LocalQueuePool), SocialKit (Deployment, MockMemoryStore), MatchmakingService (+MatchFormer, Launcher, TeleportAdapter, MatchPlaceReceiver, SettingsRules, MatchPort, Catalog, NEW TeleportWatch, NEW StudioTrip, NEW OpenMatches), DuelMode, ModeCatalog, RotationService (boot gate + deploy cancels search), LobbyPlateService (gate), Bootstrap (`ServerRole`), DataConfig / DataService lock retry, MatchService (only if needed for late join / quit), **Keys**, Types/Net additive fields, the server specs |
| **banner** (`mm-banner`) | the banner import (`Drafts.MatchmakingScreen_Import` → `StarterGui.UI.MatchmakingScreen`), NEW `Client.Controllers.MatchmakingController` (+ Model + Banner binder + motion), ScreenPolicy, LobbyController (line 198 role gate, actions `SpawnAction`, `:Spawn({Direct})`), HudNew SPAWN handler, UIController.Menus (silence E2), UIKit / Lobby specs |
| **gamemodes** (`mm-gm`) | Figma 962:26 Gun Game card → Capture the Flag (art + texts), `StarterGui.UI.GamemodesScreen` template (card rename / art / chips), GamemodesController (+ Model + Screen): every card but Ranked queues through MatchmakingController, SEARCHING chip, the TDM card's rotation strip goes; Gamemodes specs |
| **teleport** (`mm-tp`) | NEW `Client.UI.TeleportScreen`, the teleport look as a "Teleport" mode of `ReplicatedFirst.LoadingGuiV2` (+ the dots flipbook asset), LoadingBoot, LoadingScreen (+V2), LoadingController, EquipController (`OpenPrematch`), the match-start line + ROUND 1 / GO!, RETURNING TO LOBBY, the Studio-trip client half, Loading / Equip specs |
| **maps** (`mm-maps`) | NEW MapKit builders `ServerStorage.DevTools.MapBuilders.Starter1v1` … `Starter4v4`, the 4 models in `ServerStorage.Maps`, the hard-coded map lists that must name them (UIController.Catalog MAPS, Menus.Screens.Room MAPS; NOT RotationConfig), map specs |
| **lead** | this contract, `build/CHANGES.md`, full suite, playtests, the plan page, memory |

## Studio sharing rules (every session)
1. Re-read a live script before editing it; **existing scripts: `multi_edit` exact strings only** (or a checksum-guarded whole
   push: check the old source's `(h*31+byte) mod 2^32` first, recipe in memory / `reference/lobby_hud_new/build/push_*.lua`).
   Whole-file pushes only for scripts you created. Keep a `before/` copy of every script you touch in your folder.
2. **Never start or stop a playtest.** Only the lead plays. If `get_studio_state` shows Play, wait (Edit-mode calls fail then).
3. **Filtered specs only** (`TestRunner.RunDetailed({ Filter = "<your folder>" })` through FreshRequire, run inside
   `task.spawn` with the result in an attribute for anything > 20 s). Never the full suite.
4. Specs: create with `multi_edit` under a plain name, then rename to `X.spec` (execute_luau can't parent into Tests).
5. Write in your own folder `reference/matchmaking/build/<session>/` (CHANGES.md with checksums before/after, before/ copies,
   pushes). Don't write memory files.
6. Announce cross-session needs early with SendMessage (session ids are in your brief). The lead relays if unsure.
7. Studio must be drawing for tween specs / captures: if a timing spec fails while Studio is in the background, note it, don't
   "fix" it.
8. End with a report: what changed (script + new checksum), specs run (pass / fail), what is unverified, what the lead must do.

## Session ids (SendMessage `to`)
| Session | id |
|---|---|
| mm-srv (server, Keys owner) | `local_1f48dd19-2af2-4c68-873c-4327e14ef9f6` |
| mm-banner (banner + MatchmakingController + SPAWN) | `local_543af63d-8ee6-4c94-bcf5-7ae382757422` |
| mm-gm (Gamemodes + CTF card) | `local_be6972b6-588f-4633-bdc0-2e28243dcc9d` |
| mm-tp (teleport + arrival) | `local_ad664054-0ea9-42c9-99a7-0f36df8590bb` |
| mm-maps (starter maps) | `local_e0980194-f81d-4fb1-9521-780e96c3448b` |
| lead | the session named "Lobby matchmaking system plan" (ListAgents) |
