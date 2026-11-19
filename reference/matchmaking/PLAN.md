# Lobby matchmaking: plan (1v1–4v4 queues, the matchmaking banner, teleporting into a match)

2026-10-20. **Status:** PLAN, nothing built. Polish it, then say go.

- **Design:** Figma *Splatoon UI* › InkShot › **LobbyHUDNew** `1049:606`, with your new **Matchmaking Banner** `1160:242` (Group 501), and **Gamemodes** `962:26`.
- **Reference:** your RIVALS recording, copied to `reference_video/matchmaking_ref.mov` and read frame by frame (§1).
- **Files:** everything is in `reference/matchmaking/`:
  - `PLAN.md` (this);
  - `code_map/`: `MAP.md` (the live code with line numbers), `BACKEND.md` (the change list, file by file), `TESTING.md` (Studio + live recipes);
  - `videos/`, `preview/` (the mock-up engines), `figma/` (exports), `page/` (the artifact page);
  - `notes/`: each part's measured notes. `mm-lobby.md` has the banner and Gamemodes motion and `mm-teleport.md` has the teleport and arrival screens, with exact times and sizes the build copies;
  - `CONTRACT.md`: the brief the four parallel sessions shared.
- **Made by** four parallel sessions (code map, lobby videos, teleport videos, explainer) plus the lead (this plan).

## 0. In one look

| | |
|---|---|
| **What the player does** | Presses SPAWN (the test) or Gamemodes and picks **1v1 / 2v2 / 3v3 / 4v4**. The screen closes and your banner lands at the top: "2V2 · MATCHMAKING... · 0:00". They can walk around and open menus while it counts. Then MATCH FOUND!, the teleport screen, the match server loads, a Duel, and back to the lobby. |
| **Across all servers** | Every lobby server writes its searching players into one shared queue per mode (Roblox **MemoryStore**, which every server of the game reads). One server at a time is that mode's matchmaker: it pairs the players who waited longest, **reserves a private match server**, and tells each player's own server to teleport them there. |
| **Already in the game** | Most of that machinery. The INKWAVE port built it ("phase 2" in `QueueConfig`) but it was never switched on, because every public server runs the bot rotation. Also there: the **Duel** mode (one life per round, first to 3 round wins) with Duels 1v1 / 2v2 playlists, and your loading screen V2. |
| **New** | Duels 3v3 / 4v4 and Duel up to 4 a side. Phase 2 switched on, with reserved servers of this same place. Your banner and its motion. Gamemodes cards that queue. The SPAWN test switch. The teleport screen and an arrival version of the loading screen. The match-server flow. Solo modes. A Studio simulation. Plus nine fixes the code map found in the old phase-2 code (§3). |
| **Can you see it in Studio?** | Yes, simulated. The same screens play, and the match runs in the same server, because Roblox never teleports in Studio. The real cross-server test needs the published game and two accounts (§12). |

## 1. Your reference video, beat by beat

| t (s) | RIVALS | Ours |
|---|---|---|
| 0.00–0.70 | The mode menu (big cards). The SOLO card is hovered (white border) and clicked. | Your Gamemodes screen. Hover = today's lift 6 px, ×1.04, yellow title. The press dips the card and adds a lime splash. |
| 0.75 | The menu cuts away; the lobby is back and the player can walk. | Today's quick Back (no wipe, your 10-13 rule), then the lobby's quick pop. |
| 0.78 | A banner **pops in** at the top centre: sparkles · "Searching for players..." over "SOLO" · 0:00 · red ✖. | Your Figma banner **lands as an ink splat**: "2V2 / MATCHMAKING... / 0:00". |
| 1.30 | The text swaps to "Waiting for server." | Solo: "STARTING...". Team modes: "MATCH FOUND!", then "TELEPORTING...". |
| 1.68 | The Teleporting screen: 3 white dots in a size wave, a tip bubble with a mascot hopping up, "Teleporting"; the world blurs. | The lime SPAWN splat wipe, then **our** teleport screen: the blurred lobby under an ink tint, 3 gooey lime ink dots, your dev tip bubble, TELEPORTING · mode · map, ink bar. |
| 2.23–2.73 | The dots **freeze** for 0.5 s: the client is between servers and no script runs. | Ours is designed to read well frozen too (§5). |
| 2.75–4.2 | In the new server: "Loading", the logo flies in, a new tip. | Arrival: your loading screen V2 in a "match" version (no NL card). The dots pop into the INKSHOT logo, then LOADING, then WAITING FOR PLAYERS 3/4 → 4/4. |
| 4.25–4.85 | The blur clears to the match; "Map: Gargoyle Tower" plus a weapon pick. | The blur reveal into the match: "TIDEWATER · 2V2 DUEL" + your Equip frame, then ROUND 1 → GO!. |

## 2. The flow, step by step

1. **Pick.** SPAWN (while the test switch is on, D1) or the Gamemodes button opens your Gamemodes screen with today's lime menu-open wipe.
2. **Queue.** A competitive card sends today's `RequestJoinQueue { QueueId }`. The card → playlist table is in §6.
3. **Banner.** The screen closes and the banner lands. It counts up from the server's `SearchStartedAt`, so every device shows the same time. The player can walk, drag the camera and open Loadout / Shop / Inventory. Over a menu, the banner docks at ×0.8 at the top edge (D8).
4. **Found.** MATCH FOUND! in lime, and the ✖ dries away (a formed match can't be undone). 1.2 s later TELEPORTING..., then the lime splat wipe and the teleport screen. The server starts the teleport 3.0 s after MATCH FOUND (`TeleportDelay`), so the screen is always up first.
5. **Teleport.** The teleport screen stays up while Roblox moves the player (`SetTeleportGui`). It is a still picture during the transfer.
6. **Arrive.** The match server's loading screen picks the same screen up (`GetArrivingTeleportGui`). It holds until everyone is in (at most 20 s; bots take empty seats, D4) and until the 10 s minimum is met, counted from the teleport screen's first frame (D11).
7. **Play.** The Equip frame for the opening pick and "TIDEWATER · 2V2 DUEL", then ROUND 1 → GO!. Duel rules: one life a round, first side to 3 round wins.
8. **Back.** Your full match-end show plays first. Then RETURNING TO LOBBY, and the group lands together in a lobby server with the lobby's full opening.

**Edge cases**

| Case | What happens |
|---|---|
| ✖ (click, tap, or gamepad select + A) | `RequestLeaveQueue`; a red splash, the banner shakes, reads CANCELLED and dries away. |
| A different card while searching | One request switches the search: the server cancels the old one ("Requeued"). The banner's mode flips and the timer restarts. |
| Nobody else searching | At 20 s the banner reads ADDING BOTS... and the match starts with bots. Alone, that is a single-player match (D4). |
| A solo mode (D5) | No search: SOLO · STARTING..., your own server at once. |
| TDM Join (the bot rotation) while searching | The search is cancelled first, then today's deploy. A deployed player can't queue (refused "InRound"). |
| The teleport fails | Retried up to 3 times; the screen says "Teleport failed, retrying...". If it still fails, the wipe opens on the lobby and the player is back to searching with their original time: "Couldn't join, searching again". |
| A matched player never arrives | The match server waits 20 s, then a bot takes the seat. |
| Disconnect mid-match | Rejoining the game within 15 min sends them back into their match (MatchReconnect, already built). |
| QUIT MATCH on a match server | Straight back to a lobby (today it would bench them until the match resets). |
| Leaving the game while searching | The search is removed at once. If the whole lobby server dies, its searches expire within a minute (C7). |
| Something goes wrong on the match server (no record, nobody arrived, start failed) | Everyone present is sent back to a lobby, never stranded (C4). |

## 3. How it works across servers

`videos/mm_how_it_works.mp4` animates this, and `videos/mm_architecture.png` is the one-page diagram.

1. **Join.** The player's lobby server checks the request (eligible, party leader, mode available) and writes the search into the MemoryStore sorted map `Inkwave_Queue_<QueueId>`, oldest first. Every server shares it. The entry is re-written every 20 s with a 60 s lifetime, so a dead server's searches vanish within a minute.
2. **Matchmaker.**
   - **Who leads:** a lobby server with a search for that mode takes the mode's **lease** (`Inkwave_Leases`). Others retry every 5 s, the holder renews every 5 s, and it lets go when the queue is empty.
   - **Forming:** the holder reads the 64 oldest searches every second. `MatchFormer` keeps parties together, balances the teams and allows bots after 20 s.
   - **Claiming:** it claims the chosen players all at once, so two servers can never take the same player.
3. **Reserve.**
   - The holder reserves a match server of this place (`ReserveServerAsync`).
   - It writes the authoritative **match record** `{ MatchId, Settings (Duel, TeamSize, map, teams, bot fill), UserIds }` under the new server's id (`Inkwave_Matches`, 5 min).
   - It removes the searches and posts a **match ticket** per player, keyed by the player's own lobby server.
4. **Teleport.** Every 2 s, each lobby server reads all its tickets in one call. On a ticket:
   - `MatchFound` → **Found** (MATCH FOUND!);
   - wait `TeleportDelay` 3.0 s → **Joining**;
   - `TeleportAsync` with the access code, plus a reconnect record.
   A failure (`TeleportInitFailed`) is retried and finally puts the player back to searching.
5. **Match server.**
   - **Role:** a reserved server with no owner knows it is a match server (VIP servers stay lobbies). It tells its clients with `ServerRole = "Match"`. It runs no bot rotation, no lobby plate and no queue.
   - **Record:** it reads its record, deletes it so a restart can't replay the match, and ignores TeleportData, which passes through the client.
   - **Roster:** it waits up to 20 s for the roster (arrived and save loaded), fills empty seats with bots and starts the Duel.
   - **Strangers:** anyone not in the record goes back to a lobby.
6. **Back.** After the match-end show (at Resetting, +1 s), everyone is teleported back to this place as one group and lands in a public lobby server. The reconnect records are cleared.

**Solo modes skip 2–4.** The player's own server reserves the server and teleports at once, with a 10 s cooldown per player.

**Studio:** MemoryStore and teleports are mocked (already built). The new Studio trip plays the same screens, pauses the lobby rotation and runs the match in the same server (§12).

**Fixes to the old phase-2 code** (found by the code map, all in `BACKEND.md`):

| # | Today | Fix |
|---|---|---|
| F1 | A queued Duels 1v1 is filled to **2v2** with bots (the settings never carry `TeamSize`) | carry `TeamSize` in the settings and the stored record |
| F2 | Players would be teleported back as the results **start**, skipping your 20 s match-end show | go back at Resetting + 1 s |
| F3 | A failed match server leaves players **stranded**; a restarted one would **replay the old match** | send everyone back; delete the record after reading; record life 30 → 5 min |
| F4 | Every lobby server polls every mode's lease **every second**: two test accounts would already be **throttled** | lease only with a local search, every 5 s; one ticket read per server |
| F5 | `ReserveServer` is deprecated; teleport failures are **silently dropped** | `ReserveServerAsync`; TeleportWatch retries, then re-queues |
| F6 | `Joining` is sent at once and lasts 3 s, then `Idle` while the player still waits | Found → (3 s) → Joining, held 30 s |
| F7 | The old INKWAVE menus would show a **second toast** over the new banner | they stay silent in settings-only mode |
| F8 | Relaxing "RotationRunning" would let a crafted **ranked** search take the server | ranked stays refused on lobby servers |
| F9 | Nothing opens the Equip frame when a Duel starts (it opens on respawn and on join) | `EquipController:OpenPrematch()` |

**MemoryStore budget** (Roblox allows 1000 + 120 × players in the game per minute, for all calls together):

| Case | Allowed | Today's cadence | With the fixes |
|---|---|---|---|
| The first live test: 2 accounts in 2 lobby servers, both searching | 1,240 | ≈ 1,680, **throttled** | ≈ 200 |
| 100 players, 5 lobby servers, 20 searching | 13,000 | ≈ 3,840 | < 600 |

Memory (64 KB + 1.2 KB × players) is fine once match records live 5 minutes. Live, watch Creator Hub › Analytics › Memory Stores.

**Security:**
- No new client→server remotes: `RequestJoinQueue` / `RequestLeaveQueue` already have schema validators, rate limits and fuzz entries.
- Access codes never reach a client.
- The server picks the teams, map and server.
- A match server trusts only its MemoryStore record.

## 4. The banner: parts and motion

Your banner `1160:242` at (658, 60), 604.6 × 110.3, is drawn from its own Figma layers:
- a navy #030919 panel with Halftone 9 %, Grain 8 % and a white Top Edge 6 %;
- a lavender-grey offset shadow;
- the white Mode Icon;
- Fredoka Bold texts (Mode 37 px white, Status 29.3 px #8C8F9C, Timer 41.8 px white);
- the red ✖ (#F53B30 → #A20E0A).

In Roblox the texts use **FredokaOne**, as every LobbyHUDNew text does. It draws about 8 % larger, so it is sized to the Figma boxes. The rebuilt banner matches Figma's render within 0–3 px.

| # | Beat | What you see |
|---|---|---|
| B1 | **Land** | An InkSplat land at 1/4 speed (×0.2 → 1.12 → 1, tilt −6° → 0, at rest by 0.92 s), with a pale ring and 9 navy drops. Then the parts arrive in order: icon pop, mode stamp, status slide, timer stamp, ✖ pop. |
| B2 | **Searching** | MATCHMAKING with 1–3 dots cycling 3×/s. The timer counts m:ss from the server's start and punches ×1.12 on each second. Nothing else moves (your calm-lobby rule). |
| B3 | **✖ hover / select** | ×1.1, 16 % brighter, the jelly wobble the lobby buttons use. |
| B4 | **Cancel** | A press dip, a red ring and 7 red drops, the banner shakes ±9 px, CANCELLED stamps in red, then it dries away at +0.85 s. |
| B6 | **ADDING BOTS...** | At 20 s with nobody found, the status stamps to ADDING BOTS... (grey). |
| B7 | **MATCH FOUND!** | Lime status stamp, the timer stops, a ×1.05 punch, a lime flash runs along the Top Edge, a lime ring and 14 drops. The ✖ dries away. |
| B8 | **TELEPORTING...** | 1.2 s later, in lime; then the lime splat wipe from the banner. |
| B9 | **Solo** | SOLO · STARTING... · 0:00, straight to B8. |
| B10 | **Switch** | The mode text flips (1V1 → 3V3), the timer restarts at 0:00 with a punch. |
| B11 | **Dock** | While a menu is open the banner springs to ×0.8 at the top edge, clear of the menu's header and cards; it springs back on Back. Layers: menus < banner < the wipes. |
| B12 | **Phone** | The same anchors at LobbyHUDNew's phone scale (×0.932 of design), 6 pt under the Roblox top bar. |

**Gamemodes screen:**
- the lime menu-open wipe opens it;
- the cards land in reading order as today;
- hover = lift 6, ×1.04, yellow title;
- a queue card's press dips ×0.97 and adds a lime ring + 9 drops;
- the close is today's quick Back, the lobby quick-pops, and the banner lands 0.17 s later;
- the searched card wears a **SEARCHING m:ss** chip in the NOW PLAYING chip's look, with a lime outline (D17).

Exact numbers: `notes/mm-lobby.md` §3–§4. Every state is on one sheet: `videos/mm_states.jpg`.

## 5. Teleport, arrival, match start, return

**The teleport screen** is made from your loading screen V2's own parts (backdrop, dev + typed tip bubble, the LOADING block), plus:
- **three gooey lime ink dots**: a size wave on a 1.2 s cycle, with metaball necks between the dots. In Roblox they are a 24-frame flipbook, so any frozen frame still reads as "working";
- a label: TELEPORTING / RETURNING TO LOBBY / LOADING / WAITING FOR PLAYERS / ADDING BOTS / YOU VS BOTS / READY!. Every change stamps;
- a status line: lime mode + white map, e.g. **2V2 DUEL · TIDEWATER**;
- the ink bar. In the roster stage it **splits into one segment per player** in their team's ink, with YOU on yours; each arrival splats its segment in and the count punches.

**Backdrop:** first the blurred lobby under a 62 % ink tint. It turns into V2's solid backdrop before the client leaves (on Joining, or 1.5 s after the screen shows), because the 3D world doesn't travel and the GUI does.

**The frozen moment:** while the client is between servers, Roblox keeps showing the screen but runs no scripts (the reference froze for 0.5 s). Nothing on it may depend on motion: no countdowns, and the tip finishes typing before the hand-off.

**Arrival:**
1. `LoadingBoot` takes the arriving screen (`GetArrivingTeleportGui`) at once. Roblox's default screen never shows.
2. LoadingScreen V2 binds to it in a **Match** variant: no NL studio card. The dots pop into the INKSHOT logo, then LOADING → WAITING FOR PLAYERS n/N → READY!.
3. The reveal stops the blur at 14, because the Equip frame opens at once with its own scrim.

**The 10 s minimum (D11):** one minimum for the whole trip, counted from the teleport screen's first frame (`SentAt` travels in the teleport data). The transfer and the roster usually fill most of it, so it adds 0–3 s.

**Match start:**
- "TIDEWATER · 2V2 DUEL" stamps above today's Equip frame (opened by the new `OpenPrematch`);
- SPAWN plays the team-ink wipe, then **ROUND 1** and **GO!** stamp over a team-ink splat;
- the Duel mode's own round banners (`RoundStart` / `RoundOver`) drive them.

**Return:**
- after the match-end show (or its LOBBY button), the lime wipe, then RETURNING TO LOBBY with the reward line (+60 COINS · quests saved);
- a lobby server's arrival screen (logo only);
- READY at the minimum, then the lobby's **full opening** (LobbyHUDNew M1), because V2's reveal already releases the lobby's gate.

**What the arrival screen reads:**
- from the teleport data: mode, map, team size and `SentAt`, for display only;
- from the match server's attributes: `MatchSize`, `MatchRosterExpected`, `MatchRosterReady`, `MatchBots`, each player's `MatchTeamId`, and today's `MatchPhase` / `PhaseEndsAt`.

Exact numbers: `notes/mm-teleport.md` §2–§6.

## 6. Gamemodes and the SPAWN test

| Card (live name) | Today | In this plan |
|---|---|---|
| 1v1 `Duel1v1Card` | Soon! | Queues **Duels1v1** (exists) |
| 2v2 `Duo2v2Card` | Soon! | Queues **Duels2v2** (exists) |
| 3v3 `Trio3v3Card` | Soon! | Queues **Duels3v3** (new) |
| 4v4 `Squad4v4Card` | Soon! | Queues **Duels4v4** (new) |
| Ranked | locked "UNLOCKED AT LEVEL 100" | unchanged (ranked stays off on lobby servers) |
| Team Deathmatch | Join = deploy into this server's bot rotation | unchanged, except it cancels a running search first and deploys directly (SPAWN no longer deploys while the test is on) |
| Gun Game, Free For All | Soon! | unchanged (D6: they could queue, the playlists exist) |

Each card gets a `QueueId`. A GamemodesScreen attribute `Matchmaking = false` turns the cards back to "Soon!".

**The SPAWN test (D1):**
- a LobbyScreen attribute `SpawnAction = "Matchmaking"` makes SPAWN (F / pad X / tap) open the Gamemodes screen, also between rounds;
- `"Deploy"` is today's Equip frame + deploy, so rollback is one attribute;
- while a search runs, SPAWN still opens Gamemodes, where the searched card shows its SEARCHING chip.

## 7. Phone, tablet, console

- **Banner:** top centre, 6 pt under the Roblox top bar, inside the safe insets. It never covers the 3D area with an `Active` frame (your 10-18 free-mouse rule).
- **Phone ✖:** at LobbyHUDNew's phone scale the ✖ draws only about **20 pt**. ★ It keeps its look and gets an invisible **44 pt hit box** on touch (`videos/mm_phone.jpg`).
- **Gamepad:** the ✖ joins the selection path (Up from the party row). No keycap (your no-keycap rule, D18).
- **Teleport and arrival screens:** full-screen, with the status line shrinking (26 → 20 px) to fit its bar on narrow screens.

## 8. Your earlier picks: kept, reversed, added

**Kept** (from memory, with dates):
- **10-09:** the 1/4-speed ink look for splats; press and hover feedback at full speed.
- **10-10:** SPAWN's lime splat wipe, reused for "teleporting".
- **10-13:** menus open with the lime wipe, and Back plays none.
- **10-12:** the calm lobby. The banner moves only its dots and timer.
- **10-12:** Reduce Motion ignored.
- **10-11:** loading screen V2 with its dev tip bubble and the **10 s minimum**. D11 keeps one 10 s across the trip instead of adding a second.
- **10-17/18:** the Equip frame (LoadoutSelect), and only the lobby's own SPAWN deploys.
- **10-19:** LobbyHUDNew as built: no Players list, no SPAWN keycap, goo trail, "Soon!" bubbles, the TDM card = Join.
- **10-03 / 10-05:** bots that look like players; friends on one team in the rotation (the rotation is unchanged).

**Reversed** (each behind a switch):

| # | What | Was | Switch |
|---|---|---|---|
| R1 | SPAWN opens Gamemodes instead of the Equip frame + deploy | 10-12 / 10-18 SPAWN deploys | LobbyScreen `SpawnAction` |
| R2 | Duels show the Equip frame only at the match start | 10-13 the Equip frame at every respawn | `DuelRoundPick` (D12) |
| R3 | Queue searches allowed while the lobby rotation runs | Chat 44: "RotationRunning" refused them | only in phase 2 (`QueueConfig.Deployment.Mode`) |
| R4 | No NL studio card on arrival and return | 10-11 every join shows it | the Match variant only (T6) |

**Added** (not in your Figma, all small):

| # | What | Why |
|---|---|---|
| A1 | Banner states FOUND / ADDING BOTS / CANCELLED / SOLO / TELEPORTING, their colours, the lime Top Edge flash, the ✖ hover tint | your frame shows the searching state only (D16 puts them in Figma first) |
| A2 | Ink splashes: the land (pale ring + navy drops), found (lime), cancel (red), the queue-card press (lime) | the lobby's own ink language |
| A3 | The banner's dock (×0.8 at the top edge) over menus | so it never covers a menu's header (D8) |
| A4 | The SEARCHING chip + lime outline on the searched card | a reopened Gamemodes screen shows what's running (D17) |
| A5 | The teleport screen, the arrival labels, the roster bar segments, the three ink dots | "the matchmaking animation for loading into a match" |
| A6 | The "TIDEWATER · 2V2 DUEL" line and the ROUND 1 / GO! stamps | the reference's "Map: …" moment |

## 9. Videos (`videos/`, 1920 × 1080, 30 fps)

| Video | Shows |
|---|---|
| `mm_spawn.mp4` (14.5 s) | Your test: SPAWN → Gamemodes → 2v2 → the banner lands and counts |
| `mm_gamemodes.mp4` (12.2 s) | The Gamemodes button → 1v1 → banner; reopen while searching (the banner docks, the SEARCHING chip) → switch to 3v3 |
| `mm_banner.mp4` (16 s) | Every banner state up close: land, dots, timer, ✖ hover / cancel, ADDING BOTS, MATCH FOUND!, TELEPORTING |
| `mm_teleport.mp4` (18.6 s) | MATCH FOUND! → wipe → teleport screen → between servers → arrival → WAITING FOR PLAYERS 3/4 → 4/4 → Equip frame → ROUND 1 → GO! |
| `mm_solo.mp4` (15.4 s) | A solo mode (a labelled EXAMPLE card): no search, straight to your own server, YOU VS BOTS |
| `mm_return.mp4` (14.5 s) | Match end → RETURNING TO LOBBY → the lobby's full opening |
| `mm_how_it_works.mp4` | How the cross-server matchmaking works, animated |
| `mm_architecture.png`, `mm_phone.jpg`, `mm_states.jpg` | The diagram, the phone layout, every banner state |

The teleport videos keep your 10 s minimum, so they run a little longer than the reference. Stand-ins (the Tidewater stage render, the results, the Equip frame from its own preview) are labelled in the videos. Everything else is your Figma art or the game's own screens.

## 10. Decisions (★ = recommended, and shown in the videos)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | What SPAWN does for the test | Opens your **Gamemodes** screen (pick a mode, then the banner). Switch `SpawnAction`. | A small mode picker above SPAWN · keep today's deploy |
| **D2** | Rules for 1v1–4v4 | **Duels** for all four: one life per round, first to 3 round wins, 60 s rounds. Built for 1v1/2v2; raised to 4 a side. | Team Deathmatch with small teams · Turf War |
| **D3** | Where matches run | **Reserved servers of this same place.** No second place to publish and keep in sync. | A separate "match" place |
| **D4** | Nobody else is searching | Search **20 s**, then ADDING BOTS... and start (alone = a single-player match vs bots) | Start vs bots at once when nobody else searches · humans only (wait or cancel) |
| **D5** | Solo ("unique") modes | Supported by a playlist flag **`Solo`**: no search, your own server at once (a Studio-only `DevSolo` example). No live card uses it until you add a unique mode. | Make Gun Game and Free For All solo-vs-bots now |
| **D6** | The Arcade cards (Gun Game, FFA) | Stay "Soon!" (this plan is about 1v1–4v4) | Queue them too: 8 players, bots after 30 s |
| **D7** | The lobby's bot rotation | **Keeps running.** TDM Join is unchanged; queueing works while it runs. | Turn it off: the lobby becomes a hub only |
| **D8** | Where the banner lives | **Its own screen above the menus** (DisplayOrder 54), docked at ×0.8 at the top edge while a menu is open | Inside the lobby HUD (menus hide it) · hide it on Gamemodes only |
| **D9** | Banner motion | As in the videos (ink land with a 6° tilt, dots, timer tick, jelly ✖, lime FOUND burst, red cancel) | RIVALS' plain pop-in |
| **D10** | The teleport screen | **Our own look**, made from loading screen V2's parts, kept across the teleport, then the Match variant on arrival | Roblox's default teleport screen |
| **D11** | The 10 s loading minimum across a teleport | **One 10 s for the whole trip**, from the teleport screen's first frame; the screen also holds until everyone is in | A fresh 10 s on arrival · none on arrival (RIVALS ~3 s) · a shorter `TeleportMinSeconds` |
| **D12** | Loadout in Duels | The Equip frame **at the match start only**; keep it between rounds | At every round (today's every-respawn rule) |
| **D13** | After the match | Your full match-end show, then **back to a lobby server together** (also via its LOBBY button) | A "Play again" button that re-queues · only when the results end |
| **D14** | Parties | **Later.** The party "+" stays Soon; parties live per server and a teleport doesn't carry them yet. | Build invites now |
| **D15** | Regions | **One global queue** for now | Region queues (NA / EU / Asia), widening after 30 s |
| **D16** | Figma first? | **Yes:** add the banner states and their animation, the teleport screen and the arrival screen to your InkShot page, so you can polish them before the build | Build straight from the videos |
| **D17** | The searched card on a reopened Gamemodes screen | A small **SEARCHING m:ss** chip + lime outline | Nothing |
| **D18** | Gamepad cancel | The ✖ is in the selection path, no keycap | Hold B |

**Detail decisions** (each ★ is in the videos or the change list):

| # | Question | ★ | Other |
|---|---|---|---|
| a | Phone ✖ (draws ~20 pt) | Same look + an invisible 44 pt touch hit box | Scale the banner ×2 on phones |
| b | The ✖ at MATCH FOUND! | Dries away (a formed match can't be undone) | Keep it until TELEPORTING (a press = a no-show) |
| c | Status colours | Lime = found / teleporting, red = cancelled, grey = the rest | All grey as the frame |
| d | Fonts | FredokaOne sized to the Figma boxes | Upload Fredoka Bold as a custom font |
| T1 | Teleport backdrop | Blurred lobby under a 62 % tint, solid V2 backdrop before leaving | Solid from the first frame |
| T2 | The dots | Three gooey lime ink dots (flipbook) | White dots like the reference · team ink |
| T4 | Showing the roster | The bar splits into one segment per player, in team ink, n/N | Headshots in a row · the count only |
| T6 | NL studio card on arrival / return | None: logo only | The full V2 opening every time |
| T7 | Mode line vs the Equip frame's map pill | A separate TIDEWATER · 2V2 DUEL line above it | The pill itself reads "Tidewater · 2v2 Duel" |
| T8 | Lobby HUD during TELEPORTING... | Stays until the wipe covers it | Steps out like a deploy |
| T9 | Round start | ROUND 1 → GO! stamps over a team-ink splat | Only the Duel mode's own round banner |
| T10 | Which dev talks on the teleport screen | Liam or Night at random (V2's rule) | One fixed dev |
| T11 | The return's status line | +60 COINS · quests saved (the match's reward) | "BACK TO THE LOBBY" |
| DC1 | Save lock on arrival | Keep the release when the player leaves; the match server retries every 1 s for the first 10 s | Release before the teleport (re-load if it fails) |
| DC2 | Can a deployed player queue? | No: refused "InRound"; a deploy cancels a search | Allow it and pull them out at MATCH FOUND |
| DC3 | Maps for duels | Tidewater only for now (TestingMap is a test map) | Add TestingMap through the playlist's map pool |
| DC4 | Ticket delivery | One batched MemoryStore read per lobby server, every 2 s | MessagingService push + a slow fallback poll |
| DC5 | Teleport failure | Retry, then back to searching with the original time | Stop the search with a message |
| DC6 | QUIT on a match server | Back to a lobby at once | Stay benched until the end |
| DC7 | VIP (private) servers | Lobbies: rotation + queue; the trip back lands in a public lobby | No queue on VIP servers |
| DC8 | Rewards in solo / bot-filled duels | As today's queue / rotation rewards | No or reduced rewards vs bots |

## 11. Build plan (when you say go)

**B0. Pull and announce.**
- Re-pull every script in `code_map/MAP.md` §16 and compare checksums. The map was made from local copies while Studio was closed: queue / matchmaking code from 10-13, lobby / Gamemodes from 10-19.
- Freeze peers on Keys, ScreenPolicy, LobbyController, HudNew, MatchmakingService, QueueService and RotationService.

**B1. Figma (D16).** On the InkShot page next to LobbyHUDNew:
- the banner's states and its animation (Figma's animation timeline);
- the teleport screen and the arrival screen;
- the SEARCHING chip.

You polish them; they are then imported with the `figma-roblox-ui-import` skill (scaled for phone / tablet / console / PC, anchors 0.5, checked at 11 screen sizes).

**B2. Server** (`BACKEND.md` A–D, G):
- **C1:** Duels3v3 / Duels4v4, Duel to 4 a side, settings carry `TeamSize` (F1).
- **C2:** the `Solo` flag (local only, launched by the player's own server, 10 s cooldown, `DevSolo` in Studio).
- **C3:** phase 2 on with `Places = "Same"`. `IsMatchServer` also needs `PrivateServerOwnerId == 0`. `ServerRole` is set in Bootstrap before any remote exists.
- **C4:** match servers boot without the rotation, the lobby plate or the queue. The receiver fixes F2–F3, presence = arrived + save loaded, roster attributes, strangers and quitters go back.
- **C5:** lobby servers may queue while the rotation runs (ranked still refused, F8). A deployed player can't queue, and a deploy cancels a search.
- **C6:** `ReserveServerAsync`, `TeleportDelay` 3.0 s, the Found → Joining sequence (F6), TeleportWatch (F5).
- **C7:** entry life 60 s with a 20 s refresh.
- **C8:** the lease gating and the batched ticket read (F4).
- **C9:** the save-lock retry (DC1).
- **C10:** specs (`BACKEND.md` §H).

**B3. Banner import → `StarterGui.UI.MatchmakingScreen`:**
- registered screen 24, ScreenPolicy layer Toast −1 → DisplayOrder 54 (over the menus and the Equip frame, under the quest banner, Settings and the ink transition);
- no full-screen `Active` frame.

**B4. `MatchmakingController`** (+ a pure model + the banner binder):
- maps `QueueStatus` / `MatchFound` to the banner states, with the timer from `SearchStartedAt`;
- ADDING BOTS at the playlist's last search stage;
- ✖ → leave;
- `SetTeleportGui` at search start and at MATCH FOUND;
- the motion in §4;
- gamepad and touch;
- the old menus silenced (F7).

**B5. Gamemodes + SPAWN:**
- the cards' `QueueId`, the Queue action, the SEARCHING chip;
- TDM Join cancels a search and deploys directly;
- `SpawnAction`, checked before the between-rounds deploy queue;
- LobbyController stays at 194 / 200 top-level locals (no new local).

**B6. Teleport + arrival:**
- the teleport screen as a "Teleport" mode of `ReplicatedFirst.LoadingGuiV2`;
- `LoadingBoot` takes the arriving screen;
- LoadingScreen's Match variant (Roster stage, `MinSeconds` from `SentAt`);
- LoadingController's roster reporting;
- `EquipController:OpenPrematch` (F9);
- the mode line, ROUND 1 / GO!, and RETURNING TO LOBBY.

**B7. Studio trip** (`BACKEND.md` §F):
- mock teleport → `RotationService:SuspendForTests()` → `ServerRole = "Match"` → the receiver starts the Duel in this server → at the end the rotation resumes and the lobby's full opening plays;
- DevBridge commands `State`, `Queue`, `Form`, `Skip`, `Arrive`, `Return`, `FailTeleport` and `FailReserve`.

**B8. Specs + the full suite** (from a `task.spawn`, with the summary in an attribute; baseline 6191 / 1 known / 93).

**B9. Studio playtest with you** (simulated), with Studio in front.

**B10. Publish + live test** with two accounts (`code_map/TESTING.md` §5). Then decide whether the SPAWN test stays.

**In parallel after B1** (one CONTRACT.md, as in the LobbyHUDNew build; `BACKEND.md` §J has each stream's files):
- **server:** B2 + the server half of B7, and the one owner of `Keys`;
- **lobby client:** B3–B5;
- **teleport client:** B6;
- **lead:** B0, B1, B8–B10.

**Rollback** (one switch each):
- `QueueConfig.Deployment.Mode = "SinglePlace"`;
- LobbyScreen `SpawnAction = "Deploy"`;
- GamemodesScreen `Matchmaking = false`;
- `MatchmakingScreen.Enabled = false`;
- LoadingScreen without a `Variant` is today's join screen.

## 12. Testing

`code_map/TESTING.md` has the exact steps, DevBridge commands and log lines.

| | Studio (simulated) | Live (the real thing) |
|---|---|---|
| **Proves** | The banner, cards, SPAWN switch, ✖, ADDING BOTS, MATCH FOUND, the whole simulated trip, a Duel vs bots, the return. Two-player pairing with Test › 2 players on one server. | Two lobby servers sharing one queue, the real teleport and arrival, `SetTeleportGui` across servers, the save hand-off, reconnect, the return as a group, the MemoryStore budget. |
| **How** | `SpawnAction = "Matchmaking"`, Play, SPAWN → 1v1; `DevBridge Skip 20` skips the wait. Then 2v2 / 3v3 / 4v4 (check the sizes: 1 vs 1 is one bot) and `DevSolo`. | Publish with phase 2 on. Account A on a public server, account B on its **own private server** (a different server, and it checks that VIP servers stay lobbies). Both pick 1v1 within ~10 s: within ~2–5 s both see MATCH FOUND! and meet in one match server. |
| **Then** | Failure drills: cancel, switch, TDM Join while searching, queue while deployed, `FailReserve`, `FailTeleport`, no old toast. | Timer sync, cancel, switch, a no-show (close B during the teleport), reconnect, QUIT, save carried over. Watch the server log (F9) and Analytics › Memory Stores. |

**Don't lower Max Players** to split the accounts: reserved match servers use the same setting, so a 1-player server can't hold a 1v1.

## 13. Risks and notes

- **The live game sees the test.** `SpawnAction` changes SPAWN for every player in the published game while it is on.
- **Only the published game proves the cross-server part,** and it needs a second account (a private server is easiest).
- **Duel hasn't been played since the rotation came in (wave H).** Expect UI work on the match server (death screen and Equip frame in rounds without respawns).
- **Tidewater's live map settings** (`SupportedModes`, MaxPlayers 8) were not re-read from the live model. If the Blender Tidewater dropped "all modes", duels report "NoMapForMode".
- **Reserved servers take a few seconds to start**; the teleport and arrival screens cover it (2–6 s transfer).
- **One global queue** can pair far-apart players (D15).
- **Duel rules at 3v3 / 4v4 are new:** 60 s rounds may be short. Tune after playtests.
- **Bots in Duels:** with few players, most duels will be vs bots at first.
- **`SetTeleportGui` from the client on a server-started teleport** is how Roblox documents it, but it is unverified here. An attribute stamp surviving on the arriving copy is also unverified; the teleport data's `SentAt` is the backup.
- **Not seen in game:** everything here comes from the code, Figma and the mock-up engines.
