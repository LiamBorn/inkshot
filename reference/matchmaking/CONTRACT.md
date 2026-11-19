# Lobby matchmaking — shared brief for the parallel plan sessions (2026-10-20)

Lead: the "Lobby matchmaking plan" session (writes `PLAN.md`, the artifact page and the final review).
This is a **PLAN + VIDEOS job only. Nothing is built in the WIP place.** No Studio edits, no playtests, no Figma edits.

## What the user asked (their words, 2026-10-20)
> Create me a detailed plan for the lobby consisting of matchmaking, include videos of how to make this. After the plan
> is created let me polish it if needed then we'll implement it.
> This will be for when a user wants to queue up for a 1v1, 2v2, 3v3, 4v4 matchup, Roblox will look into anyone that is
> queueing up for this and pair all the players up.
> 1. Look at the LobbyHUDNew inside of figma and add a matchmaking animation for loading into a match (See Video)
> 2. When a player wants to click one of the game modes the Matchmaking UI will pop up (See video)
> 3. Make it so that it searches across all servers to find people that is queuing up for the same gamemode and it'll
>    directly put the same players into a match. Unless the user is playing solo for a unique game mode they it'll just
>    put the player in a single player match
> 4. Make it just for right now if a player clicks "Spawn" then the matchmaking will be prompted (I want to see how this
>    looks as a test)
>    1. Before it tho make it so that the user can select the gamemode they want to play, and then after they select
>       it'll teleport them into the server.
> (then:) Open multiple chats/worktrees to speed this up

## The reference video (copied; never read the Desktop original)
`reference_video/matchmaking_ref.mov` — 8.8 s, 2940×1670, 60 fps, a **RIVALS** recording (a webcam box sits on the left:
ignore it, never describe or crop the person). Frames: `frames/` (`sheet_all.jpg`, `sheet_0to2.jpg`, `sheet_2to6.jpg`,
`sheet_banner_in.jpg`, `sheet_tp_in.jpg`, `banner_full.png`, `tp_2.0.jpg`, `hi/` = full-res 0–2.4 s every 0.1 s).
Tools: `tools/framegrab <video> <outdir> <step> [start] [end]` (env MAXW), `tools/sheet` (usage in its .swift).
- 0.0–0.70 s: the mode menu (big cards; "Gargoyle Tower — There's.. more?" with a separate **SOLO** card, 4v4, 5v5, a
  ranked card, a red ✖ close). The SOLO card is hovered (white border) and clicked at ~0.70 s.
- 0.75 s: the menu cuts away (1–2 frames of dark), the lobby world is back and the player can walk.
- 0.784 s: a **status banner pops in** at the top centre (no slide): sparkle icon · "Searching for players..." (small,
  light grey) over "SOLO" (bold white) · timer "0:00" · a red ✖ cancel button. Dark translucent rounded panel.
- 1.30 s: the status text swaps to "Waiting for server." (dots animate). Still 0:00 (solo needs nobody).
- 1.684 s: the **Teleporting screen** pops on: three white dots in the centre (a size wave: one dot grows at a time,
  ~0.5 s cycle), a tip bubble bottom-left ("The bell in Graveyard can ring") with a mascot that hops up from the bottom
  edge (1.72–1.75 s), "Teleporting / 0" bottom-right. Behind it the world blurs and tints green over ~0.25 s.
- 2.75 s (new server): "Loading 0"; logo pieces fly in from both edges, the game logo slams in big at 3.05 s and
  settles by 3.2 s; "Loading 1"; tip changes.
- 4.25 s: the blurred background cross-fades to the match's own blurred scene; 4.85 s the logo shrinks to the bottom
  and the match's start screen shows "Map: Gargoyle Tower" + a weapon pick row (Random / Handgun / Revolver / Shorty).

## The user's design (Figma *Splatoon UI* `6bTQxv11dp3IMSu63qjgwm`, page InkShot)
- **LobbyHUDNew** `1049:606` (1920×1080, LIVE in the game since 10-19) now also holds **Group 501 `1160:241` ›
  "Matchmaking Banner" `1160:242`** at (658, 60), 604.6 × 110.3: `Offset Shadow` 1160:243 (lavender, offset 8,9),
  `Panel` 1160:244 (#030919 navy with `Halftone` 1160:245 + `Grain` 1160:246 + `Top Edge` 1160:247), `Mode Icon` vector
  1160:248 (white gun-hand silhouette), text `Mode` "1V1" 1160:249, `Status` "MATCHMAKING..." 1160:250 (grey #8C8F9C),
  `Timer` "0:46" 1160:251, `Back` 1160:257 (red ✖ button, 50×50, child `Label`). Screens: `figma/lobbyhudnew_1049-606.png`
  (whole HUD with the banner), `figma/banner_1160-242.png`. The banner's first version lives in "InkShot Matchmaking
  HUD" 1158:1029 (`figma/matchmaking_hud_1158-1029.png`) — use 1160:242, it is the one in LobbyHUDNew.
- **Gamemodes** `962:26` (`figma/gamemodes_962-26.png`, LIVE as StarterGui.UI.GamemodesScreen since 10-19): COMPETITIVE
  row 1v1 (tall), 2v2, 3v3, 4v4, RANKED (locked "UNLOCKED AT LEVEL 100"); second row Gun Game / Team Deathmatch /
  Free For All (ARCADE chips); party row (your headshot + 3 "+"), BACK (red), version line. Live card names
  `Duel1v1Card` / `Duo2v2Card` / `Trio3v3Card` / `Squad4v4Card` / `RankedCard` / `GunGameCard` / `TeamDeathmatchCard`
  (the only Playable one: Join = deploy into the lobby's bot rotation round) / `FreeForAllCard`; the rest say "Soon!".
- Export what you need yourself with the Figma MCP (`get_screenshot` per node, `maxDimension`), read-only.

## What exists in the code (the code-map session confirms with line refs)
- A full cross-server matchmaker from the INKWAVE port (Chat 21/22), **built but switched off**:
  `QueueConfig.Deployment.Mode = "SinglePlace"` (phase 1). Phase 2 = `"LobbyAndMatch"`: queues in MemoryStore sorted
  maps `Inkwave_Queue_<QueueId>` shared by every lobby server, one matchmaker per playlist via a 10 s lease
  (`Inkwave_Leases`), formation every 1 s (MatchFormer: oldest first, parties never split, team balance), launch =
  `TeleportService:ReserveServer` + the authoritative match record in `Inkwave_Matches[privateServerId]`, a
  MatchTicket per player (`Inkwave_Tickets`, 120 s), each lobby server polls its searching players' tickets every 2 s
  and teleports them (`TeleportAsync` + `ReservedServerAccessCode`), the reserved server's MatchPlaceReceiver reads the
  record, waits ≤ 20 s for the roster, starts the match (bots fill no-shows), and sends everyone back to the lobby place
  at the end; MatchReconnect sends a dropped player back (15 min). Studio uses MockMemoryStore + a mock teleport.
- Client contract already there: `RequestJoinQueue {QueueId}` / `RequestLeaveQueue {}` → `QueueStatus { QueueId, State
  = "Idle"|"Searching"|"Found"|"Joining", SearchStartedAt (server time), EstimatedWait, Reason }` and `MatchFound
  { MatchId, ModeId, MapId, Teleporting }`.
- Playlists: `Duels1v1`, `Duels2v2` (mode **Duel**: round elimination, no respawns in a round, first to 3 round wins,
  60 s rounds, 5:00 clock; capped at 2 per team today), Quick TW/TDM/CTF 4v4, FFA, Gun Game, Ranked (humans only), Dev
  playlists. Search expansion: Duels may start with bots after 20 s; quick play half-humans at 15 s, bots at 30 s.
- Today every public server runs the **wave H rotation** (bot TDM/CTF rounds, humans deploy with SPAWN), and while it
  runs every queue search is refused ("RotationRunning").
- Lobby today: SPAWN (F / pad X) → the Equip frame (LoadoutSelect) → deploy with the lime splat wipe. Loading screen V2
  (`reference/loading_screen_v2/`, RIVALS-style: NL card, INKSHOT logo, dev tip bubble + avatars, ink bar, blur reveal,
  10 s minimum) plays on every join.

## Recommended answers (★) the videos show — the lead finalises them in PLAN.md
| # | Question | ★ shown in the videos |
|---|---|---|
| D1 | SPAWN (the test) | SPAWN opens the **Gamemodes screen** (with today's menu-open wipe); picking 1v1/2v2/3v3/4v4 queues it; switch back = today's Equip + deploy |
| D2 | Rules of 1v1–4v4 | **Duels** (rounds, first to 3) with team sizes 1–4 |
| D3 | Where matches run | Reserved servers of the same place (no second place) |
| D4 | Nobody else searching | Search 20 s, then the banner says "ADDING BOTS..." and you get a match vs bots (single-player if alone) |
| D5 | Solo modes ("unique" modes) | A playlist flag `Solo`: no search at all, banner "SOLO · STARTING..." → your own server at once. No live card is solo yet: videos use a clearly labelled **example** card |
| D6 | Parties | Solo queue first; party "+" stays Soon |
| D7 | The lobby's bot rotation | Keeps running; TDM Join unchanged; queueing allowed while it runs |
| D8 | Banner motion | Lands like the lobby buttons (InkSplat "Splat land", 1/4-speed ink), dots + timer tick only, ✖ = jelly hover / shake + dries away |
| D9 | Teleport screen | Our own look (loading screen V2 style), kept up across the teleport (SetTeleportGui), then the arrival loading screen holds until the roster is in |
| D10 | Match start | Today's Equip frame + a "TIDEWATER · 2V2 DUEL" line, then "ROUND 1" |
| D11 | After the match | Results in the match server, then back to a lobby server with the lobby's full opening |

Banner strings: Mode `1V1` `2V2` `3V3` `4V4` `SOLO` · Status `MATCHMAKING...` (dots cycle 3×/s), `ADDING BOTS...`,
`MATCH FOUND!` (lime), `TELEPORTING...`, `STARTING...` (solo), `CANCELLED` · Timer counts up from 0:00 (m:ss).
Teleport screen: `TELEPORTING` + `2V2 DUEL · TIDEWATER`; arrival: `LOADING`, `WAITING FOR PLAYERS 3/4` → `4/4`.
Maps: Tidewater (TidewaterPlaza) and Testing Map are the live maps.

## Owner picks to keep (never show the reversed version)
- 10-09 ink look at 1/4 speed (InkSplat TimeScale 4) for splats; press/hover feedback at full speed.
- 10-10 SPAWN plays the lime respawn SplatWipe; 10-13 menus open with the lime splat wipe, **Back plays no wipe**.
- 10-12 calm lobby: at rest only SPAWN idles (breath + shine) — the banner adds only its dots + timer.
- 10-12 Reduce Motion ignored game-wide. 10-12 badges show real counts only.
- 10-17/18 the Equip frame (LoadoutSelect) at every respawn; only the lobby's own SPAWN deploys.
- 10-19 LobbyHUDNew: no Players list, no SPAWN keycap, "Loadout" title, goo trail, SoonBubble "Soon!" for unbuilt
  buttons, Gamemodes TDM card = Join. 10-11 loading screen V2 with its 10 s minimum and dev tip bubble.
- The user keeps their Figma look and trims additions: don't invent new panels; any addition must be small and listed.

## Folder (`reference/matchmaking/`) — who owns what
| Path | Owner | Content |
|---|---|---|
| `CONTRACT.md`, `PLAN.md`, `page/`, `figma/` | lead | this brief, the plan, the artifact page, Figma screenshots |
| `code_map/` | **mm-code-map** | `MAP.md`, `BACKEND.md`, `TESTING.md` |
| `preview/lobby/`, `tools/lobby/` | **mm-lobby** | lobby-side engine + videos `mm_spawn`, `mm_gamemodes`, `mm_banner`, stills `mm_phone.jpg` |
| `preview/teleport/`, `tools/teleport/` | **mm-teleport** | teleport/arrival engine + videos `mm_teleport`, `mm_solo`, `mm_return` |
| `preview/explainer/`, `tools/explainer/` | **mm-explainer** | the "how it works" video `mm_how_it_works` + `mm_architecture.png` |
| `videos/<name>.mp4` + `videos/poster_<name>.jpg` | the video's owner | ≤ 11 MB, 1920×1080, 30 fps, H.264 (`tools/mp4`) |
| `notes/<session>.md` | each session | your notes, measured timings, recommendations ★ and D-candidates for the lead |
| `tools/{mp4,framegrab,sheet,lock.sh}` | shared, read-only | encoder, frame tools, machine-wide render lock |
Never edit another session's files; ask it via SendMessage (the lead relays if unsure).

## Video engine (copy, don't share live files)
Start from the LobbyHUDNew preview: `reference/lobby_hud_new/preview/` (record.html, src/kit.js = captions / mock badge /
title cards, src/lobbynew.js = the HUD with its motion M1–M15, src/parts.js + art/parts = the exported layers, fonts/)
and `reference/lobby_hud_new/tools/record.mjs` (headless Chrome, scene clock stepped by hand, frames → `tools/mp4`).
Copy what you need into YOUR folder; keep scenes a pure function of t (seeded randomness only). Same caption / badge
look as the LobbyHUDNew videos so the set reads as one. Loading screen V2 look: `reference/loading_screen_v2/`
(PLAN.md, media/*.mp4, art/, stills/). Background: `reference/lobby_hud_new/preview/art/bg_lobby_clean.jpg` (the
real lobby, old HUD painted out) or the Figma sky render.

## Machine sharing
- Ports: mm-lobby 9991/9992, mm-teleport 9993/9994, mm-explainer 9995/9996, lead 9997–9999. record.mjs must refuse a
  port that already answers (another session's Chrome).
- Heavy renders: `tools/lock.sh chrome <cmd>` (machine-wide lock shared with other sessions).
- Node scripts under "Roblox Splatoon": `fileURLToPath(import.meta.url)`, never `new URL(...).pathname` (the space).
- Studio is NOT connected (2026-10-20 15:00). Nobody edits Studio or starts a playtest. If Studio shows up, only
  mm-code-map may use read-only tools (script_read / script_grep / script_search) to confirm line numbers.
- Don't write memory files (the lead does). Stop any server / Chrome you start.

## Done = each session ends with
1. its files in its folders (+ `notes/<session>.md` with ★ recommendations and D-candidates);
2. a short report: what was made, paths, sizes, what's unverified, anything the lead must decide.
