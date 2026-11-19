# Lobby matchmaking — build record (lead)

2026-10-20. The user: "Go with the recommendations and make it live", plus Gun Game → Capture the Flag, arcade queues
(CTF / TDM / FFA, bots + up to 4 real players per server), Duels 1v1–4v4 "just bots for right now" (humans-only later),
baseplate starter maps for 1v1–4v4; then "open up multiple chats to speed this up".

Plan: `../PLAN.md` (all ★) · change list: `../code_map/BACKEND.md` · contract: `CONTRACT.md` · per-session records:
`srv/`, `banner/`, `gm/`, `tp/`, `maps/` (each with its own CHANGES.md, before/ copies and checksums).

## Sessions
| Session | id | Scope |
|---|---|---|
| mm-srv | local_1f48dd19-2af2-4c68-873c-4327e14ef9f6 | server: playlists, phase 2 same place, match servers, teleports, arcade join-in-progress, Studio trip, Keys |
| mm-banner | local_543af63d-8ee6-4c94-bcf5-7ae382757422 | banner import + MatchmakingScreen + MatchmakingController + SPAWN switch |
| mm-gm | local_be6972b6-588f-4633-bdc0-2e28243dcc9d | Gamemodes: CTF card (Figma + Studio), cards queue, SEARCHING chip |
| mm-tp | local_ad664054-0ea9-42c9-99a7-0f36df8590bb | teleport screen + arrival + match-server client flow |
| mm-maps | local_e0980194-f81d-4fb1-9521-780e96c3448b | Starter1v1 … Starter4v4 baseplate arenas |

## Timeline
- 17:06–17:10 sessions started.
- 17:13 the WIP place closed (Studio back on its start page; cause unknown). 17:14 reopened by the lead
  (`open roblox-studio:…EditPlace…`); new studio_id `a46a9051-c218-4187-8343-e9b3055f4398`; contract + sessions told.
- 17:19 full-suite baseline started (`DevTools` attribute `MMBaseline`).

## Baseline (before the build)
Full suite started 17:19 (Studio in the background, five sessions working, so it took 487 s):
**6193 passed / 4 failed / 93 skipped.** The 4 failures existed before any matchmaking change landed:
- `Maps/TidewaterPlaza` › TestingMap validates — the known failure (TestingMap: 23 errors).
- `Admin/PanelView` › tweens open and closed in time — a tween-timing spec (Studio not drawing).
- `Hud/DeathFlow` and `Hud/RespawnGrace` — "expected Covered to be Dead": death-screen timing under load (re-run with
  Studio in front before blaming anything).
(mm-srv's Keys edit landed at 17:25, mid-run; Core/Contracts passes 10/0 after it.)

## Integration (lead)

**Restart:** all five sessions stopped together at 17:54–17:55 (the desktop app restarted); each was told to re-check its
last push and continue; nothing was lost in Studio (mm-banner: "the restart killed nothing of mine").

**What each session finished** (records: `srv/`, `banner/`, `gm/`, `tp/`, `maps/` CHANGES.md):
- **mm-srv**: all 8 server steps; join-in-progress SHIPPED (`JoinInProgress = true`); `Deployment.Mode = "LobbyAndMatch"`,
  `Places = "Same"`; `CompetitiveFill = "Bots"`; TeleportDelay 3.0; PrematchHold (Intro held until formation + 21 s so the
  opening Equip frame shows first). New modules QueueRules, TeleportWatch, OpenMatches, StudioTrip.
- **mm-banner**: Figma 1160:242 imported (`Drafts.MatchmakingScreen_Import`, checks 11 sizes / 0 overlaps) → live
  `StarterGui.UI.MatchmakingScreen` (Version "MatchmakingBanner", DisplayOrder 54, 24 screens); MatchmakingController
  (+ Model + Banner binder, B1–B12); LobbyController role gate + `SpawnAction = "Matchmaking"` (SPAWN opens Gamemodes);
  HudNew SPAWN handler; old Menus silenced.
- **mm-gm**: Figma Gamemodes 962:343 Gun Game → **Capture the Flag** (crossed flags + splats, vectors); template card
  `CaptureTheFlagCard`; every card but Ranked queues (`QueueId`), SEARCHING chip, TDM strip removed; old template parked
  `Drafts.GamemodesScreen_PreMatchmaking`.
- **mm-tp**: `Client.UI.TeleportScreen`, the Teleport mode of LoadingGuiV2 (dots flipbook), LoadingBoot arrival, LoadingScreen
  "Match" variant (roster stage, shared 10 s minimum), LoadingController roster, EquipController `OpenPrematch`,
  MatchTripController (mode line, ROUND 1 / GO!, RETURNING TO LOBBY, Studio trip client half).
- **mm-maps**: `ServerStorage.Maps.Starter1v1 … Starter4v4` (MapKit `MapBuilders/StarterArena` + 4 builders), MapCheck strict
  0 errors / 0 warnings each, Duel only.

**Cross-check (18:42):** all 50 touched live scripts match their session's latest local copy byte for byte (checksums): no
session overwrote another's edit.

**Full suite (18:41, Studio in the background): 6362 passed / 7 failed / 94 skipped** (baseline 6193 / 4 / 93; +169 new
tests). The 7: `Maps/TidewaterPlaza` TestingMap (known) + the six tween-timing specs that fail whenever Studio isn't drawing
(LobbyDrips, LobbySpawnShine ×2, UiFx Button ×2, UiFxOoze — memory: "re-run with Studio in front"). The baseline's
Admin/PanelView and Hud/DeathFlow / RespawnGrace failures passed this time (load flakes).

**Timing specs with Studio drawing (03:5x UTC):** LobbyDrips 2/0, LobbySpawnShine 4/0, UiFxOoze 10/0, UiFx 35/1 (the one
fail = an Ooze case that passes 10/0 on its own run: a timing flake). So the only real failure left is the known TestingMap.

**The user's own playtests (2026-10-21 03:36–03:49 UTC, three runs):** lobby → Gamemodes → Team Deathmatch → formed (1 human,
7 bots, Tidewater) → Studio trip → arrival screen (7.3 / 7.8 / 8.6 s) → Intro → Playing, three times. Found: QUIT in a Studio
trip left the player in the match ("a Studio player stays") → mm-srv fixed (StudioTrip 11385 / 656934993, MatchmakingService
59538 / 2137810995, Social 252/0). A transient `MatchmakingService:1440 attempt to call missing method 'HandlePlayerRemoving'`
appeared in the user's third run: the MMS hook landed before StudioTrip could be pushed (Studio was in Play); gone once
StudioTrip was pushed.

**Lead playtest (03:5x UTC):** F → Gamemodes (live, CTF card) → click 1v1 → `formed for Duels1v1: 1 human(s), 1 bot slot(s), map
Starter1v1` (F1 fixed: 1 vs 1) → Studio trip → "STARTER ARENA 1V1 · 1V1 DUEL" + the prematch Equip frame ("Map: Starter Arena
1v1") → `started: 1 of 1 human(s) here, 2 seat(s)` → ROUND 1 on Starter1v1, the bot inking the baseplate + cover → L (QUIT) →
`the last player left the match (Quit): the trip ends ... back to the lobby` (role Lobby, rotation back, Deployed false).
Captures: tool-results `mcp-Roblox_Studio-blob-1792554669895…` (Gamemodes), `…704232…` (prematch), `…721439…` (duel),
`…764922…` (back on the plate).
Two bugs found, sent to their owners:
1. After a Studio-trip Return the **lobby HUD stays hidden** (LobbyScreen.Enabled false, UiScreens shows nothing, while
   LobbyController thinks LobbyScreen is shown; MatchTripController ReturnShown false) → mm-tp.
2. The queued duel's **HUD clock read 8:40** (Duel = 5:00) → mm-srv to check the Duration source.


**Fixes after the playtests (2026-10-21):**
- mm-srv: the Studio-trip QUIT runs the trip's Return (abandon, ServerRole Lobby, Notify Return { Reason = "Quit" }, rotation
  back); the PlayerRemoving → StudioTrip call is feature-detected + pcall'd; the duel's 8:40 clock was the paused lobby
  rotation's stale RoundEndsAt on the client (Studio trip only) → the trip republishes a "Loading" rotation state. Final:
  MatchmakingService 60588 / 3962106121, StudioTrip 12209 / 1254723291, Social 254 / 0 / 7, Rotation/MatchServerBoot 3 / 0,
  Hud/HudText 8 / 0. A queued duel does run the Duel definition's 300 s.
- mm-tp: the lobby HUD stayed hidden after a Return because `TeleportScreen.Show` hid the shown screens through UiScreens and
  the trip's hand-off dropped the list; it now COVERS (switches the ScreenGuis off without telling UiScreens) and gives each
  back while UiScreens still has it shown. mm-banner's LobbyController already re-arms its loading gate on
  `LoadingScreen.Started` (the full opening after a Return). Loading 125 / 0, Equip 128 / 0, Lobby/Matchmaking 32 / 0.
- Re-test of the return + the clock: started 00:0x local, but Studio wasn't drawing (viewport 1 × 1: the screen was asleep or
  locked), so it was stopped. **Owed:** one Studio playtest with the screen awake: 1v1 → QUIT → the lobby HUD + full opening;
  the duel clock 5:00; CTF / FFA drop-in.

## Status
LIVE in WIP (Studio): Mode `LobbyAndMatch` (Places Same), CompetitiveFill "Bots", arcade JoinInProgress on, SPAWN test on,
banner + Gamemodes (CTF card) + teleport / arrival + 4 starter maps. Not published. Rollback switches: CONTRACT.md "Switches".
Full suite 6362 / 7 (known TestingMap + 6 timing specs that pass with Studio drawing) / 94 before the late fixes; each fix
was specced by its session (filtered).
