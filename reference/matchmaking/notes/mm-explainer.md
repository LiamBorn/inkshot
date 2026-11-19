# mm-explainer — "how cross-server matchmaking works" (video + one still)

2026-10-20, session **mm-explainer** (brief: `../CONTRACT.md`; facts checked against `../code_map/MAP.md`, which landed
mid-session; `BACKEND.md` had not landed when this was written). Mock-up only: nothing built or opened in Studio,
Figma read-only (`get_metadata` + `get_screenshot` of the banner's layers 1160:242 / 243-248 / 257).

## 0. What was made

| File | What |
|---|---|
| `videos/mm_how_it_works.mp4` | 59.2 s, 1920 × 1080, 30 fps, H.264 (`tools/mp4`), silent. An animated diagram in the InkShot look: 4 lobby servers, the shared MemoryStore band (2V2 QUEUE / LEASE / MATCHES / TICKETS), reserved match servers below. LobbyHUDNew-set captions (one line each) + tag |
| `videos/poster_mm_how_it_works.jpg` | frame 24.6 s: the match server turns RUNNING, Kai still flying in, Mika "left the game", every banner on TELEPORTING |
| `videos/mm_architecture.png` | 1920 × 1080 still for the plan page: the same diagram posed at the formation moment with 9 numbered steps, a step legend, a line key and three notes (alone / SOLO / testing) |

Re-render: `tools/explainer/render.sh [bitrate]` (from `reference/matchmaking/`; Chrome runs go through
`tools/lock.sh chrome`; record port 9995, stills 9996; refuses a port that already answers).
Stills: `node tools/explainer/record.mjs still arch 0 <file.png>` · `… still calib 0 <file>` (the banner drawn over its
own Figma export) · `… frames how <t1,t2,…> <dir>`.

Engine: `preview/explainer/` — `record.html` + `stage.css` (the LobbyHUDNew caption / tag CSS, copied), `src/kit.js`
(the LobbyHUDNew InkSplat curves, copied: land / dry / punch / burst / press / drops), `src/explainer.js` (one 1920 × 1080
canvas, every frame a pure function of t; springs are closed-form, drops seeded), `fonts/FredokaOne-Regular.ttf`,
`art/` (banner panel / icon / back / full = `get_screenshot` 1×; `card_2v2.jpg` = the live Gamemodes 2v2 card cropped
from `figma/gamemodes_962-26.png`; `av_Liam.png` = the party slot's headshot; the other players are drawn
Roblox-style faces, made up names). The banner is drawn from its own layer exports at its own layer boxes; text sizes
were width-calibrated against the Figma export (FredokaOne "1V1" = 57 px, "MATCHMAKING..." = 218 px, "0:46" = 77 px),
checked with the `calib` still (glyphs on the Figma boxes).

## 1. Scene list (times in seconds)

| Time | Tag / caption | What moves |
|---|---|---|
| 0.0–2.6 | *Matchmaking · How it works* (no caption) | the banner lands (Splat ×4) ticking "2V2 · MATCHMAKING... 0:00→0:02"; "HOW MATCHMAKING WORKS" stamps; "one queue per mode, shared by every server"; chip "already in the code · switched off today"; all dry away at 2.2 |
| 2.6–11.4 | **1 Join the queue** | lobby servers A–D land (2.7–3.1), players pop in: A Liam + Nova (a party), B Kai, C Mika + Rex, D Jett + Zoe; the MemoryStore band + its 4 slots (3.3–3.8) with an oldest → newest axis |
| 2.8–5.4 | "Lots of **lobby servers**, each with its own players" | rows 1–2 sit centred (camera +120 px) until the match row is needed |
| 5.4–8.9 | "Pick 2V2 → a **ticket** per player (or party) drops into one shared 2V2 queue" | A 4.3: the live 2v2 card pops, cursor click 4.6, it shrinks into the banner (4.75), a PARTY ticket (Liam + Nova) drops into the queue 5.05–5.6; B (Kai) 5.8–7.1; C (Mika) 7.1–8.4; ticket ages count up; each searching banner pings softly every 2 s |
| 8.9–11.4 | "The queue lives in **MemoryStore**, so every server sees the same tickets" | dotted sight lines from all four servers to the queue (9.0–11.2), the queue outline pulses |
| 11.4–21.0 | **2 The matchmaker** | others dim to 45 % |
| 11.6–13.8 | "One server holds the 2V2 **lease** (the crown) and runs the matchmaker" | the crown lands on B (11.6); LEASE slot "2V2 → SERVER B" + a 10 s ring, chip "renewed every 5 s" (the plan's rate), gold renew pulses at 12.2 / 17.2 / 22.2 (the ring drains to about half, then refills) |
| 13.8–16.5 | "Every 1 s it takes the **oldest** tickets and makes two teams (parties stay together)" | 13.8 lime beam B → queue (then a faint one every 1 s, chip "every 1 s"); the three tickets light up oldest first (14.22 / 14.37 / 14.52); 14.95 two teams: the party → TEAM BLUE, Kai + Mika → TEAM PINK (borders, rings, brackets); 15.8–16.8 the camera springs up to make room |
| 16.5–19.0 | "It **reserves** a fresh match server (an access code) and writes the match record" | the RESERVED MATCH SERVERS row fades in (16.5); a key flies from the crown ("ReserveServer", 16.8–17.5) into a new MATCH SERVER card (dashed, RESERVED, code 7F3A, empty BLUE / PINK sockets, 17.35); 18.0 the team tickets fly out of the queue into a MATCH RECORD (2V2 DUEL · TIDEWATER, 7F3A, the four players) in MATCHES (18.5) |
| 19.0–21.0 | "…and posts a **match ticket** for each player" | four lime match tickets (→ 7F3A) fly from the record into TICKETS (19.1–19.9) |
| 21.0–29.6 | **3 Match found → teleport** | D dims; the queue and MATCHES at 50 % |
| 21.2–23.2 | "Each lobby server checks **its own players'** tickets every 2 s" | pings A 21.4, B 21.9, C 22.4 (dotted line to TICKETS, chip "every 2 s"); each takes its players' tickets up into its banner → **MATCH FOUND!** (lobby lime #B2F02C, glow, the ✖ dries away) A 22.15, B 22.65, C 23.15 |
| 23.2–25.3 | "**MATCH FOUND!** The teleport screen stays up while they move" | each banner becomes the teleport screen (three dots · TELEPORTING · 2V2 DUEL · TIDEWATER): A 23.3, B 23.7, C 23.75; Liam 23.6, Nova 23.7, Kai 24.0 fly with team-ink trails into their sockets; the server turns RUNNING (lime) at 24.45; Mika "left the game" (24.4) |
| 25.3–29.6 | "Empty servers close; when the lease runs out, **another server** takes the crown" | A (25.3) and B (25.6) dry away to dashed "closed (empty)"; B's crown falls into the LEASE slot (25.7–26.3), the ring drains red "running out…" (26.3–27.75), server C takes the crown (28.0–28.55), "2V2 → SERVER C" |
| 29.6–40.8 | **4 The match server** | cards / queue / lease dim |
| 29.8–32.3 | "The match server reads the record and waits **up to 20 s** for everyone" | a copy of the record flies into the server (29.8–30.4), "2V2 DUEL · TIDEWATER"; WAITING FOR PLAYERS 3/4 with a yellow 20 s ring, chip "⏩ sped up" (30.5–32.3) |
| 32.3–33.5 | "Someone missing? **A bot** takes the spot" | a BOT lands in Mika's socket (32.4), "4/4 · STARTING" |
| 33.5–35.0 | "Then the **Duel**: first team to win 3 rounds" | 3 pips a side, ROUND n: R1 blue 33.7, R2 pink 34.4 |
| 35.0–38.65 | "Dropped out? Rejoin and you're **sent back** into your match" | Kai shakes grey "disconnected" (35.0), flies up into lobby D "rejoins the game" (35.35–36.2), chip "MatchReconnect: back to your match" (36.35), flies back into his socket (36.8–37.65); R3 blue 38.0, R4 blue 38.6 |
| 38.65–40.8 | "Match over: after the results, everyone goes **back to a lobby**" | **BLUE WINS!** stamp (38.75, over the players); 39.5 Liam, Nova, Kai fly to lobby C (rings back to white), the bot dries, the server and the record dry away (40.5) |
| 40.8–49.8 | **5 Alone · SOLO modes** | D in focus |
| 40.9–47.45 | "Alone in the queue? After **20 s** bots join: a single-player match" | Jett (D) picks 2V2 (41.0), his ticket drops alone (41.6–42.15); timer ⏩ ×12 to 0:20 (42.0–43.65); ADDING BOTS... (43.65); C's crown reads the queue (43.75), 3 BOT chips join his ticket (43.85–44.05) → TEAM BLUE Jett + bot, TEAM PINK two bots (44.2); key → a new server on the left (44.25 / 44.65), record 9C1E (44.8), his match ticket (44.95); D pings 45.05 → MATCH FOUND! 45.8 → teleport 46.65 → "1 PLAYER + 3 BOTS" |
| 47.45–49.8 | "**SOLO** modes skip the queue: straight to your own server" | Zoe picks a dashed **SOLO · EXAMPLE** card (47.65), banner "SOLO · STARTING..." (48.1), a key from lobby D itself ("ReserveServer") → SOLO SERVER on the right (48.2 / 48.35), she teleports (48.75) over the store, chip "SOLO: no ticket, no queue" → "JUST YOU · STARTING" |
| 49.8–57.0 | **6 Testing it** | the diagram dries away (49.8–50.25) |
| 50.0–53.3 | "In **Studio**: no real teleports. Same screens, the match runs in the same server" | a Studio window (centred) "IN STUDIO · one test server · TeleportService can't run in a playtest": one STUDIO SERVER split LOBBY / MATCH + a MockMemoryStore chip; 1V1 banner → ADDING BOTS... → MATCH FOUND! (51.95) → the TELEPORTING screen plays anyway (52.25–53.05) → You + BOT in the MATCH half, "mock teleport · the same server" |
| 53.3–57.0 | "The real cross-server test: **publish**, then queue 1V1 on two accounts" | the Studio window springs left; PUBLISHED GAME lands: Account 1 in LOBBY SERVER A, Account 2 in LOBBY SERVER B, both "1V1 · MATCHMAKING..." → MATCH FOUND! (54.7) → both fly into one MATCH SERVER (55.0–55.85) → "✔ SAME MATCH, TWO SERVERS" (56.0) |
| 57.0–59.2 | *Matchmaking · How it works* (no caption) | end card: the banner "2V2 · MATCH FOUND!", "Already in the code, switched off today", `QueueConfig.Deployment.Mode` `"SinglePlace"` (today) → `"LobbyAndMatch"` (phase 2: what this video shows) |

## 2. Facts as drawn, and where they come from

Matches MAP.md §3h end to end: queue entries in `Inkwave_Queue_<QueueId>` sorted by `EnqueuedAt` (one entry per player
or per party); the lease holder (`Inkwave_Leases`, 10 s; renewed every 5 s in the plan, every 1 s by every lobby in today's
code) reads the queue every 1 s, snapshots it and runs `MatchFormer.Form` (oldest first, parties never split, each group to the team with the most room →
the party = team 1 BLUE, Kai and Mika = team 2 PINK); `ReserveServer` → the record in `Inkwave_Matches[privateServerId]`
(1800 s) → entries removed → one `MatchTicket` per user (`Inkwave_Tickets`, 120 s); every lobby polls its **own**
searching players every 2 s (`TakeTicket` = Get + Remove) → `MatchFound` → `MatchReconnect.RememberAsync`
(`Inkwave_Reconnect`, 900 s = the "15 min") → `TeleportToReserved`; the match server reads the record, waits ≤ 20 s
(`RosterWait`), starts the match (bots fill), and on `MatchEnded` teleports everyone present to the lobby place in one
call; a rejoining player is looked up on `PlayerAdded` and teleported back. Duels expansion: one human is enough after
20 s (`DUEL_EXPANSION`). Duel = first to 3 round wins. Queued duels land on Tidewater (Cat skips test maps).

## 3. Simplified, compressed, or not in today's code (unsure / for the lead)

1. **Studio, scene 6.** The brief's behaviour ("same screens, the match runs in the same server") is **not what today's
   code does** in Studio: `TeleportAdapter.mock` only records teleports, nothing moves (MAP §3e), and phase 2 with
   `MatchPlaceId = 0` refuses every launch ("NoMatchPlace", MAP §3b). The video shows the plan's intended Studio path;
   the build needs it (e.g. phase 1's in-server launcher behind the same screens). MockMemoryStore is one per server VM
   (MAP §2d), as drawn.
2. **1V1 on two accounts (scene 6) meets a known bug:** today `BuildSettings` carries no `TeamSize`, so a queued
   Duels1v1 fills to 2v2 with bots (MAP §7). The test the video recommends only shows a true 1V1 once that is fixed.
3. **Two accounts, two lobby servers:** Roblox may put both accounts into the **same** lobby server (it fills servers);
   the MemoryStore + reserved-server path is real either way. How to force two lobbies is for TESTING.md — note that a
   VIP server of the match place counts as a match server (`IsMatchServer` ignores `PrivateServerOwnerId`, MAP §1),
   which matters with D3 (same place).
4. **Time is compressed** where it would be dull: the 20 s roster wait and Jett's 20 s search are sped up (labelled ⏩);
   the crown moves ~2.3 s after server B closes (really: the lease expires 10 s after its last renewal, then the next
   `AcquireLease` of any lobby takes it); empty servers close at once (Roblox closes them shortly after the last player
   leaves); the formation tick is shown slower than 1 s.
5. **MATCH FOUND! hold:** in the code the teleport starts right after `MatchFound` (no hold); the video holds MATCH
   FOUND! ~1.15 s before the teleport screen, close to mm-lobby's 1.2 s (their B8). The teleport screen is drawn inside
   the banner's box here (a stand-in for mm-teleport's full-screen D9 look).
6. **Return order:** the video plays BLUE WINS! and then the trip back, captioned "after the results". Today
   `MatchEnded` fires as Results *begins* (MAP §3f), so players would leave before the show; the plan sends them back at
   Resetting, after the end show (lead, 2026-10-20), which is what the video shows.
7. **Parties:** drawn because the brief asks ("parties stay together") and the backend supports them, but the party UI
   is still "Soon" (D6) and parties are per server (MAP §4): Liam and Nova are in the same lobby for that reason.
8. **SOLO:** there is no `Solo` playlist field today (MAP §2a); the video uses a labelled EXAMPLE card and shows the
   lobby reserving the server itself (no queue, no lease). Whether that launch also writes a match record is a build
   detail (the receiver reads one, so probably yes).
9. **Mika's no-show** is drawn as "left the game" during her teleport. Teleport *failures* are not handled at all today
   (`TeleportToReserved`'s result is ignored, nothing listens to `TeleportInitFailed`, MAP §3b) — not shown.
10. Labels: the **still** follows the plan's fixes (lead, 2026-10-20): `ReserveServerAsync`, match records 5 min and
    deleted once read, "10 s lease, renewed every 5 s" under the LEASE box. The **video's** flying-key label still reads
    "ReserveServer" (as today's code calls it; deprecated, MAP §3e), and nothing in the video shows the record's TTL. Access codes
    "7F3A" / "9C1E" / "D4B8" are short stand-ins for the real long codes. Player names and faces are made up (Liam's
    is the party slot's headshot).
11. The lease is drawn as the plan has it (lead, 2026-10-20, after BACKEND.md): the holder renews it every 5 s and still
    reads the queue every 1 s; only servers with a search for that mode try for it (others every 5 s). Today's code
    calls `AcquireLease` per playlist on every lobby every second (a MemoryStore cost, MAP §3b / BACKEND §G).

## 4. ★ Recommendations / D-candidates for the lead

| # | Question | ★ | Why |
|---|---|---|---|
| e1 | Where the still goes | `mm_architecture.png` at the top of the plan's "how it works" section, the video under it | one picture of all 9 steps + the three side cases |
| e2 | Studio test path (see §3.1) | Studio = the same screens over the in-server launch (no reserved server), clearly labelled as a mock | it is what the brief and the video promise; today's mocks don't move anyone |
| e3 | Results before the trip back (§3.6) | send players back after the Results show, not at `MatchEnded` | already the plan's choice (back at Resetting); listed so the build doesn't miss it |
| e4 | Teleport failures (§3.9) | listen to `TeleportInitFailed`, retry once, then back to Searching with a toast | today a failed teleport just falls back to Idle after `FoundHold` (3 s, MAP §2c): no match, no message, and a bot takes the seat |
