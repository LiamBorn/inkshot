# Map Voting — plan (2026-10-22)

Your Figma group **MapVoting** (Splatoon UI › InkShot, `1259:419`) replaces today's vote screen (`StarterGui.UI.MapVotingScreen`,
Figma Group 333). It opens right after a round ends, splats on as goo, shows **one card per classic mode** (Capture the Flag,
Team Deathmatch, Free For All, each on a map) with every voter's headshot landing on the card they picked, a timer bar that
fills from the middle, and a winner reveal. Every button works with a mouse, a tap, a gamepad and the 1 / 2 / 3 keys.

**Decided 2026-10-22 (user): "Show me what it'll look like after the recommendations are completed within the plan" —
every ★ pick, D1–D23, is chosen (§16), and §20 shows the finished look (`videos/map_vote_final.mp4` + a phone still).**

**Status: BUILT + LIVE in WIP (2026-10-22), record `build/CHANGES.md`.** The user asked: "Replace the images with the actual
pics of the map 1. Import the from figma to studio 2. Make sure everything is scaled for all devices (Mobile, Console,
and PC) 3. Look at the plan and build it". Every ★ pick is built (lobby rotation + arcade match servers, phase 1 + 2);
the import passes the 11-size probe; full suite 6692 / 7 known / 94; a server-side playtest passed (`build/lead/PLAYTEST.md`).
2026-10-23: real map captures on the cards (MapPictures + Figma) and the on-screen playtest (lobby round + lobby player)
passed; a first-load picture fix was added; not seen on screen: the arcade vote, real keys / gamepad, a phone emulator.
Rollback: `build/lead/rollback_all.lua`. Page https://claude.ai/artifact/XLN317RCnAwtUrbw3CBnvc.

Files: `code_map/MAP.md` (today's vote, A–H) · `videos/map_vote_*.mp4` (7 videos) + posters · `preview/` (the mock-up:
`src/vote.js` = the Figma frame rebuilt layer by layer + all motion, `src/demos.js` = the videos, `src/heads.js` = stand-in
headshots) · `tools/record.mjs` (port 9927) + `tools/render_videos.sh` · `figma/` (exports, `mapvoting_frame.png`) ·
`video_ref/reference.mov` (your recording, copied) · `frames/` (its contact sheets and measurements) · `shots/` (checks,
including `figma_compare.jpg`: the mock-up against the Figma render).

---

## §1 What you asked → where it is

| # | Your ask | Plan |
|---|---|---|
| 1 | Animate, tween and add effects (slime / gooey welcome) | §7 entrance E1–E6, §8 idle I1–I7, §10 voter splats V1–V8, §11 reveal R1–R5 + exit X1. The goo: the panel splats on with lavender goo droplets and a jelly settle, every ballot is an ink splat that lands, the winner gets a goo burst |
| 2 | Make sure all the buttons work | §9 B1–B11 (hover, press, vote, change, gamepad, touch, keys, close, the lobby's Vote button, refusals) + §18 how each one is proven (specs + live clicks) |
| — | "It appears after a round ends" | §2: **today the vote only runs on lobby servers**, after the bots-only rotation rounds. Real players end their matches on match servers, where they get RETURNING TO LOBBY instead. D1 ★ adds the vote to arcade match servers |
| — | "See the video of how to make it" | §4: what the video does, measured frame by frame, and what the plan takes from it |
| 3 | "Anything else I'm missing that I included for other plans" | §2 the catch, §6 what a card means (map + mode), §12 sounds, §13 phone / tablet / console / low graphics, §14 edge cases, §15 what goes and what stays, §16 decisions D1–D23 ★, §17 build outline (sessions, rollback), §18 tests and live checks, §19 the videos, plus a before/after video |

**Your earlier picks this plan keeps** (memory check, per the owner-picks rule):
- the vote always runs its **full 10 s**, even when everyone has voted (your 10-11 fix: `VoteLockWhenAllVoted = false`);
- in the lobby, **Gamemodes turns into "Vote"** with the seconds on its badge and opens the vote (LobbyHUDNew D1, 10-19);
- the round-end show is untouched: MVP → bars → **Top 3** (10-21), its plates dry away at l 6.0 just before the vote;
- **no drips** anywhere (your 10-21 trims on every goo plate): goo droplets fly out and fade, nothing drips;
- **calm motion** for pop-ups (your 10-21 "reduce the amount of motion"): jelly settles stay at ±2.5–3 %, tilts ≤ 1° on hover;
- Reduce Motion stays ignored game-wide; FredokaOne at ×0.93 keeps the Fredoka Bold footprint (the Top 3 rule);
- the vote screen keeps **no open wipe** and its place in the screen stack (Results layer, draw order 49, cursor free);
- admin `skip`, `map`, `mode`, `startround` keep working.

**Changes from today, stated** (each behind a switch, §16): today's X button, "Map Voting (N)" title, "Ns / LOCKED" text, the
per-card count and the 2-column grid go (your Figma has none of them); voter splats are **white as drawn** instead of team-ink
tinted; options become **map + mode** (D2); lobby players are **no longer pulled into** the show and the vote (D4); the Top 3
podium **stays behind the vote**, blurred, instead of a hard cut to your character (D6).

---

## §2 The catch: where the vote runs today (D1)

- Today the vote runs **only on lobby servers**, as part of the rotation: round → Results (20.35 s show) → **Voting (10 s)** →
  Loading → next round (code_map A). Match servers never start the rotation and the client drops any rotation state there
  (code_map F).
- Since matchmaking went live (10-20/21), SPAWN opens Gamemodes and every card queues into a **match server**. Nobody joins the
  lobby's rotation rounds any more; they are bots-only. Real players finish their match on a match server, where the client
  shows **RETURNING TO LOBBY** at T ≈ 18.75 s and the server teleports everyone back. So, as things stand, **no player sees a
  vote after their own match**. The only people who see it are players waiting in the lobby, and those get pulled out of
  their menus every rotation round (code_map H3).
- **D1 ★: add the vote to arcade match servers** (Capture the Flag, Team Deathmatch, Free For All, the modes your frame's
  "Classic Modes" cards draw). After the Top 3 the vote picks the next mode + map and **the next match starts on the same
  server**, with the same players and bots refilled. Players who want to leave press the show's LOBBY button or L (today's
  QUIT MATCH path) and get RETURNING TO LOBBY as now. **Duels are unchanged** (back to the lobby; a rematch vote can come later).
- The lobby rotation keeps its vote too, on the same screen (bots-only rounds, opened from the lobby's "Vote" button, D4).
- Cost: D1 is real server work (§17 phase 2): a vote on match servers, a "next match here" loop instead of the return trip,
  the open-match registry following the new mode. The screen itself (phase 1) works the same in both places.
- Arcade pools hold **Tidewater Plaza only** today (test maps are skipped), so on match servers all three cards say
  "Tidewater Plaza" and the vote really picks the **mode** until more maps are added. The card titles are the map names, so
  they vary as soon as a second arcade map exists.

---

## §3 The Figma frame (MapVoting, `1259:419`)

A 1920 × 1080 GROUP at (−6470, 3336) on the InkShot page:
- `Background` (baseplate picture, a stand-in for the world, not imported) and `Version` ("v12544 (BETA) • United States • 31ms",
  Fredoka Bold 20, black at 38 %, centred at y 1043).
- **Title** `Group 524`: `Label` "VOTING" at (888, 383) 145 × 48, Fredoka Bold 40, top-to-bottom gradient #EADCFF → #B994FF,
  hard shadow 0 / 2 #2A0660 at 40 %; two 40 × 39 **stars** with the same gradient at (835, 383) and (1046, 389); two 3 px
  **lines** with r 2, #E2D2FF from 95 % at the title to 15 % at the ends: left 332 → 822 at y 411, right 1099 → 1587 at y 410.
- **Panel** `Rectangle 10892`: (334, 437) 1252 × 241, #272727 at 50 %, radius 10.
- **Cards** in `Classic Modes` (354, 455): 393 × 210 at x 354 / 763 (394 wide) / 1173, 16 px apart. Each card: a top-to-bottom
  gradient, a 3 px inside stroke black 85 %, radius 8, drop shadow 0 / 6 r 10 at 55 %, inner shadows (0, 2) white 25 % and
  (0, −3) black 40 %, clipped. Layers, bottom to top: `Rays` (668 px, 22 %), `Clouds` (12 %), the art, `Grain` (tile at 0.5,
  6 %), `Bottom Shade` (y 84, black 0 → 62 %), `Halftone` (120 px top right, 12 %), `Gloss` (white 16 % → 0, 73.5 px), `Title`
  "Map N" (Fredoka Bold 48 white, 3.4 px outside stroke #0A0A14 at 95 %, hard shadow 0 / 3.4 at 45 %).
  - **Capture the Flag** (#F2F4F8 → #AEB4C2 55 % → #4A5262): magenta + lime splats, two crossed flags (±18°) with poles and
    gold finials.
  - **Team Deathmatch** (#6A7AF2 → #3A3AC8 → #14146A): yellow + purple splats, 4 blocky players (2 yellow, 2 purple).
  - **Free For All** (#7ACCFF → #2E6AD8 → #0E1A5A): 4 small splats (red, orange, red, pink), 4 blocky players in 4 colours.
  - **Voter splats** `Group 335 / 336 / 337` on every card: the white ink splat `image 6` (77 px) at (12, 66), (128, 60) turned
    3°, (190, 5) turned −6°, each holding your avatar picture `image 8` (23 px).
- **Bar** `Group 525`: track (331, 690) 1252 × 20, #272727 50 %, r 10; fill `Rectangle 6` (876, 690) 179 × 20, left-to-right
  #EADCFF → #B994FF (50 %) → #EADCFF, 1.5 px inside stroke white 40 %, capsule. The fill sits in the middle: it is the timer,
  growing outward (your video).
- The track is drawn 3 px left of the panel and the fill 5.5 px right of the frame's centre; the build grows the fill from the
  track's own centre (x 957).
- **Fonts:** Fredoka Bold becomes FredokaOne in Roblox, ~7 % wider, so sizes × 0.93 (48 → 44.6, 40 → 37.2).
- **Art for Roblox:** every card layer becomes its own picture (rays, clouds, each splat, each flag, each player, grain,
  halftone) so the idle can move them; the gradients, strokes, corners and shadows are native (UIGradient / UIStroke /
  UICorner / UIShadow); one white splat picture is shared by every voter splat.
- The mock-up rebuilds the frame from these values; `shots/figma_compare.jpg` puts it under the Figma render.

---

## §4 What your reference video shows (11.4 s, `video_ref/reference.mov`)

Measured from the frames (`frames/`):
- A dark panel with **4 map cards** in one row, over a **blurred** game world; each card: a mode word on top (TDM, FFA), a map
  picture, the map name at the bottom.
- **"REPLAY!"** in yellow italics sits above the first card (the map just played) and sways gently.
- **Your pick** has a white frame round the card the whole time.
- **Voters** appear as round headshots on the card they chose. A new one shows as a flat disc first (the thumbnail loading),
  then the face. They jostle and drift inside the card.
- **The timer bar** under the panel fills **from the middle outward**, linearly (65.7 px/s at the video's 1470 px width:
  71 px at 0 s → 813 px at 11.3 s, so ≈ 12.4 s for the full bar). **Once per second a white shine sweeps across the fill,
  left to right, in ≈ 0.25 s** (peaks at 1.2, 2.2, 3.25 … 11.25 s).
- It ends with the bar full (the reveal isn't in the clip).

Taken from it: voter headshots on the card they chose, jostling (V1–V3); the white frame on your pick (B3); the middle-out bar
with the once-a-second shine (I4); the blurred world (E1); the mode word on each card (D7); REPLAY! on the card of the round
just played (D5). Kept from your Figma instead: 3 cards (one per classic mode) with your mode art in place of map pictures
(no map pictures exist), the white splat around each headshot, the lavender title and bar.

---

## §5 Timeline: where it plays

**Lobby server** (today's place), T = seconds since Results started (code_map A):

| T (s) | v (s) | Beat |
|---|---|---|
| 0 → 20.35 | — | the round-end show: MVP → bars → Top 3 (unchanged) |
| 20.10 | — | the Top 3 plates dry away (their F11) |
| 20.35 | 0 | phase **Voting** arrives: the screen opens (E1–E6). The podium shot holds behind it, blurred (D6) |
| 21.1 | 0.75 | the fill starts at the vote's own clock (`EndsAt − 10`) — at once for late joiners |
| 21.55 | 1.2 | the entrance is done; ballots land as they come (V2) |
| 25.35 → 30.35 | 5 → 10 | VoteTick each second 5…1 (today); the fill pulses 3…1 (I5) |
| 30.35 | 10 | **lock** (R1); the server picks the winner (ties random) |
| 30.5 / 31.5 | — | clear winner: reveal R3–R5 at once · tie / no votes: roulette R2 for 1.15 s, then R3 |
| ≥ 32.4 | — | the next round's Intro clears the vote → the screen dries away (X1) |

**Arcade match server** (D1 ★): the same screen and timing. MatchService's Results becomes show + vote = 30.35 s, as on lobby
servers; after the lock: Resetting 1 s → the winning mode + map load **on this server** → Intro. RETURNING TO LOBBY plays
only for players who pressed LOBBY / L.

---

## §6 What a card means: one per classic mode (O1–O7, D2 / D3 / D5)

Today an option is a **map only** (2 maps → always 2 cards); the mode is picked after the lock and alternates TDM / CTF
(code_map B). Your cards are drawn per mode, so:
- **O1** One card per classic mode, in the order drawn: **CTF · TDM · FFA** (D18). Each card is on a map that hosts that mode:
  random among the hosts, avoiding the map just played when another host exists.
- **O2 REPLAY!** (D5 ★): the card of the mode just played keeps its map and wears REPLAY! (your video's tag), so there is always
  a "same again" choice.
- **O3** The winner sets **both** the map and the mode (no more mode pick after the lock).
- **O4** A mode no map hosts drops out (2 cards); a 4th classic mode later gives 4 cards (§14).
- **O5** Server data (Types.Net): `Vote.Options[i] = { Id, MapId, ModeId, DisplayName, Replay, Votes, Voters }` with `Id =
  "<MapId>:<ModeId>"`; `Vote.MyVote` = an option Id; new `WinnerOptionId` (+ `WinnerMapId` kept for the lobby notice).
  The client gets the mode's short name (CTF / TDM / FFA) and the card art from `ModeId` (UI Catalog / ModeCatalog).
- **O6** The remote stays `RequestMapVote`, its payload becomes `{ OptionId }` (1–64 chars; "TidewaterPlaza:TeamDeathmatch" is
  29): RequestSchemas, Contracts, RemoteFuzz and RotationService's handler follow.
- **O7** Lobby rotation (D3 ★): FreeForAll joins `RotationConfig.Modes` (its length / score limit copied from the arcade FFA
  settings at B0), so the rotation offers all three as drawn. Admin `map` / `mode` pins force their pair into the options
  (replacing that mode's card) and win, as pins do today.

---

## §7 Entrance (E1–E6)

v = seconds since the screen opened. Curves are the game's InkSplat ones (`Client.UI.InkSplat`, ported 1:1 in the mock-up's
`kit.js`) at 2–2.5× time: the ink look's ¼ speed would eat the first second of a 10 s vote.

| Id | What | Timing / curve |
|---|---|---|
| E1 | The world blurs | Lighting BlurEffect 0 → 14 px and a #0B0816 tint 0 → 18 % over 0.4 s (lobby players: 8 px / 12 %); off on low graphics |
| E2 | The panel splats on like goo | from v 0.05: 0.55 → 1.05 (0.225 s) → 1 (0.4 s), then a jelly settle ±3 % (width / height opposite) at 3.1 Hz, τ 0.25 s; **10 lavender goo droplets** (#CDB6FF) fly off its edges and fade (v 0.12, ≈ 0.45 s); nothing drips |
| E3 | VOTING stamps, the stars spin in, the lines draw out | Stamp 1.6 → 0.96 → 1 at v 0.25 (0.36 s); stars −150° / +150° → 0 with an overshoot (0.45 s) at v 0.32 / 0.38; the lines grow outward from the title, v 0.40 → 0.75 |
| E4 | The cards drop in, left → right | v 0.30 / 0.42 / 0.54: 0.55 → 1.05 → 1, rise 40 px, turn ±5° → 0; jelly settle ±2.5 % at 3.4 Hz, τ 0.22 s |
| E4a | Each card's art comes alive | 0.08 s after its card: the splats bloom (InkSplat Splat: 0.2 → 1.12 → 1 with a 24° turn), 0.05 s apart; the flags pop up 80 px (overshoot, 0.42 s); the blocky players hop in 60 px, 0.05 s apart |
| E4b | Name, mode tag, REPLAY! | the map name stamps at +0.30 s; the mode tag (D7) slides in from −18 px at +0.36 s; REPLAY! stamps at +0.42 s |
| E5 | The bar opens | the track opens from its centre, v 0.62 → 0.97; the fill appears as a 20 px dot when the vote clock starts and grows linearly to the full 1252 px at `EndsAt` |
| E6 | Opening late (late join, reopening from the lobby) | the screen opens at the current moment: the bar at the right width, the existing voter splats appear at rest (0.2 s fade) |

---

## §8 Idle (I1–I7)

| Id | What | Timing |
|---|---|---|
| I1 | Card art life (D16) | rays turn 6°/s · clouds drift ±6 px · splats wobble ±2.5 % at 0.5 Hz, out of phase · flags flutter ±2.5° round the pole's foot + cloth stretch ±2.5 % · the blocky players hop 4 px in turn every 1.7 s |
| I2 | Gloss glint | a white diagonal band crosses each card every 4.5 s, cards 0.6 s apart, 0.7 s per pass (UiFx.Shine with the card's rounded mask: coloured art needs a white silhouette, the 10-06 lesson) |
| I3 | The stars twinkle | every 3 s: a ×1.18 punch, a 14° turn and a sparkle; the right star 0.25 s after the left |
| I4 | The bar ticks | once per second a white shine sweeps the fill left → right in 0.25 s (your video) |
| I5 | The last 3 seconds | each tick swells the fill ×1.3 tall with a 35 % white flash (0.25 s) |
| I6 | REPLAY! sways | ±3° at 0.5 Hz with a ±4 % pulse |
| I7 | Your card breathes | the lavender glow round your pick pulses gently (0.38 Hz) |

---

## §9 Buttons (B1–B11)

The three cards are the buttons (runtime `Pick` buttons over each card, as today). Input map:

| Input | Does |
|---|---|
| Mouse | hover = B1, click = vote / change (B2–B4) |
| Touch | tap = vote / change (no hover); tap outside the panel = close (lobby server) |
| Gamepad | selection starts on your vote, else the middle card; D-pad / stick ← → moves (no wrap); A votes; B closes (lobby server) |
| Keyboard | 1 / 2 / 3 (/ 4) vote straight away (D11); Esc closes (lobby server) |
| Lobby | the Gamemodes → "Vote" button (live) opens it |

| Id | What | Detail |
|---|---|---|
| B1 | Hover / gamepad selection | ×1.035, 4 px up, a white 3 px inner frame at 75 % + a soft glow (in 0.1 s / out 0.12 s); on entering, a calm wiggle (±2 %, 1°, 3 Hz, τ 0.18 s); UiHover. The select look = the hover look (your lobby rule) |
| B2 | Press | 0.93 → 1.06 → 1 in 0.26 s (HudMotion.press); UiConfirm |
| B3 | Your vote | your splat lands at once (today's pending rule: shown before the server confirms, 2 s timeout); the card keeps a 4 px **white frame** (your video) + a breathing lavender glow |
| B3b | Pressing your own card again | your splat hops (×1.2 punch) + UiDrip — replaces today's "move my icon" re-roll |
| B4 | Change your vote | press another card: your splat lifts and flies there on a 70 px arc (0.42 s), squashes on landing with 5 droplets; the old frame fades in 0.12 s. The server keeps your newest ballot (today's rule) |
| B5 | Locked | at 0 the cards stop reacting; a press plays UiError and sends nothing (today's kit rule) |
| B6 | Gamepad | see the input map; the Modal layer keeps the selection inside the screen (today) |
| B7 | Keys 1 / 2 / 3 (D11) | bound with ContextActionService only while the screen is open (weapons are off during Results); unbound at close / lock |
| B8 | Touch | tap votes; cards are ≥ 76 pt tall on a 390 pt phone (≥ 44 pt rule) |
| B9 | Close (D15) | lobby server only: Esc / B / tap outside the panel = today's X: back to the lobby screen; the "Vote" button reopens it. Arcade servers: no close (everyone is in the next match; LOBBY / L leave) |
| B10 | Lobby entry and notice | the live Gamemodes → "Vote" button (seconds on its badge) opens it (unchanged); at the lock the lobby notice reads "Next: TDM · Tidewater Plaza" (today's "Next map" notice + the mode) |
| B11 | A refused vote (D19) | today nothing reads the server's answer (`Notify` Kind "MapVote", Ok = false): your splat flies back (or dries away), UiError, the frame returns |

---

## §10 Voter splats (V1–V8)

| Id | What | Detail |
|---|---|---|
| V1 | The look | the Figma's white splat (77 px) holding the voter's headshot (`rbxthumb://type=AvatarHeadShot`, 150 px) as a **44 px circle** (D9; drawn 23 px) — white for everyone (D10); a placeholder disc until the thumbnail loads (your video's flat discs) |
| V2 | A ballot lands | the splat splats on (InkSplat Splat at 2×: 0.2 → 1.12 → 1, 24° turn, 0.46 s) with 5 white droplets; the headshot pops 0.06 s later (0 → 1.15 → 1) |
| V3 | They jostle (your video) | soft circles (r 25 px) push apart and wander ≤ 10 px/s inside the card's top two-thirds and off the mode tag, so the name and tag stay readable; a slow ±6° wobble |
| V4 | Changes and leavers | a changed ballot flies (B4); a player who leaves loses their ballot (today's server rule) and their splat dries away |
| V5 | A crowd (D8) | ≤ 5 full size · 6–8 at 86 % · 9–12 at 74 % · more → a "+N" splat in the card's top-right corner |
| V6 | You | ×1.15 with a 3 px lavender ring, drawn on top |
| V7 | Late join / reopen | splats already there appear at rest (E6) |
| V8 | Placement | client-side and random per player, like today's icons (only the ballots are shared); bots never vote (server rule) |

---

## §11 Lock and reveal (R1–R5, X1)

| Id | What | Detail |
|---|---|---|
| R1 | 0: the bar pops | the fill flashes white and pops ×1.45 tall (0.3 s) with 12 lavender droplets; the bar fades 1.2 → 1.5 s later; UiVoteLock |
| R2 | Tie or no votes (D14) | a white 5 px frame hops between the tied cards (all three when nobody voted), intervals 0.07 → 0.26 s (×1.22 each), for 1.15 s, and stops on the **server's** pick (the server picks first; the roulette only shows it); a soft tick per hop |
| R3 | The winner | ×1.1 with an overshoot and 8 px up (0.45 s); a lavender goo burst behind it with 12 droplets (≈ 0.9 s); its voters' splats bounce in turn (×1.18) |
| R4 | The others | shrink to ×0.94 and dim 55 % (0.3 s); their splats fade 45 %; your frame dims if your pick lost |
| R5 | NEXT! | the title VOTING stamps into **NEXT!** (D13, today's word) |
| X1 | Out | when the next round's Intro clears the vote (≥ 2 s after the lock): everything dries away (InkSplat dry at 2×: ×0.85 + fade, 0.32 s), the blur lifts (0.3 s), and the held podium shot ends (D6) |

---

## §12 Sounds (D20: existing cues only)

| Id | When | Cue |
|---|---|---|
| S1 | open / close | UiOpen / UiClose (ScreenPolicy, today) |
| S2 | hover | UiHover |
| S3 | your vote / change | UiConfirm (today) |
| S4 | pressing your own card | UiDrip (today's re-roll sound) |
| S5 | others' ballots (D21) | UiSplatIn, quiet, at most one per 0.15 s |
| S6 | 5…1 s | UiVoteTick (today) |
| S7 | lock / reveal | UiVoteLock (today) |
| S8 | roulette hops | UiVoteTick at a lower pitch |
| S9 | a locked or refused press | UiError |

---

## §13 Phones, tablets, consoles, low graphics

- **Scaling:** the InkShot screens' Scaler (sized by screen height, with its phone minimum), anchored at the centre.
  - 19.5:9 phone (844 × 390 pt): the panel ≈ 452 pt wide, cards ≈ 142 × 76 pt (above the 44 pt touch rule), headshots
    ≈ 16 pt (the Scaler's phone minimum makes them bigger).
  - 4:3 tablet: the 1252 px panel fits in 1440 px.
- **Gamepad:** B6; the selection never leaves the cards; the hover look is the selection look.
- **Low graphics** (`SavedQualityLevel ≤ 3`, today's LowQuality flag): no blur, no card idle (I1), no droplets or goo burst; the
  entrance, the bar, the splats, the frames and the reveal stay.
- **Reduce Motion:** ignored, as everywhere since 10-12.

---

## §14 Edge cases

| Id | Case | What happens |
|---|---|---|
| C1 | 2 options (a mode with no map, or the rotation without FFA) | 2 cards centred, the panel shrinks to fit (video: cases) |
| C2 | 4 options (a 4th classic mode later) | 4 cards at 80 % in the same panel width |
| C3 | 1 option | no vote: the card shows as NEXT! for 2 s |
| C4 | Nobody voted | the roulette over all cards (R2), landing on the server's random pick |
| C5 | A tie | the roulette over the tied cards |
| C6 | A voter leaves | ballot dropped (server), splat dries away |
| C7 | 20 humans | the crowd rule (V5) |
| C8 | Joining during the vote | the state arrives at once; the screen opens at the right moment (E6) |
| C9 | A refused vote | B11 |
| C10 | Admin `skip` during the vote | locks now; the reveal plays as usual |
| C11 | Admin `map` / `mode` pins | the pinned pair replaces that mode's card and wins |
| C12 | Arcade server: everyone leaves | the server closes (today); a party that queued TDM plays the vote's winner |
| C13 | Arcade server: someone queues in during the vote | the open-match registry hides the server during Results (today's "> 60 s left" rule) and lists it again under the winning mode when the next match starts (D22) |
| C14 | Long map names | the title shrinks to fit 360 px |
| C15 | Thumbnail not loaded | the placeholder disc (V1) |
| C16 | A Studio matchmaking trip | the lobby rotation pauses (today): no lobby vote then |

---

## §15 What goes, what stays (today's screen)

- **Goes:** the Group 333 jelly window and its **X** (Esc / B / tap outside replace it, D15), "Map Voting (N)", the "Ns" /
  "LOCKED" text (the bar is the timer, D12), the per-card count with its yellow leader, team-ink voter splats and rings (D10),
  the 6-slot 2-column grid, the re-roll. The template is parked as `Drafts.MapVotingScreen_Group333` and its binder stays as
  V1 (the rollback).
- **Stays:** the ScreenGui name `MapVotingScreen` (24 registered screens), its ScreenPolicy layer and order 49, the 10 s vote,
  the full-time rule, the remote name, the server tally / tie rules, the lobby "Vote" button, the sounds, admin commands,
  the DevBridge (`VoteClick` takes an option id) and the Preview scenes "Voting" / "Reveal" (their fake options gain modes).

---

## §16 Decisions — all ★ chosen (user, 2026-10-22)

The user took every recommendation; the final look (§20) shows them. The other choices stay listed: each is one switch away
(§17 rollback, the D-switches in RotationConfig / QueueConfig / the screen).

| Id | Decision | ★ Chosen | Not chosen |
|---|---|---|---|
| D1 | Where the vote runs | lobby rotation (today) **and arcade match servers**: the next match starts on the same server; Duels unchanged | lobby rotation only (screen + motion; players never see it after their matches); also Duels (a rematch vote) |
| D2 | What a card is | one per classic mode (CTF · TDM · FFA), each on a map; the winner sets map + mode | map-only cards as today (2 cards, the mode art would mean nothing) |
| D3 | FFA in the lobby rotation | add it (all three cards as drawn) | keep TDM + CTF (2 cards there) |
| D4 | Lobby players | not pulled into the show + vote; the "Vote" button opens it | today: everyone, menus close |
| D5 | REPLAY! | the card of the mode just played keeps its map, tagged REPLAY! | never offer the same map + mode; tag only when it comes up by chance |
| D6 | Behind the vote | the Top 3 podium stays, blurred 14 px + 18 % tint, until the screen leaves | today's hard cut to your character (+ blur) |
| D7 | Mode tag on cards | the short name (CTF / TDM / FFA) top left, like your video | the art only, as drawn |
| D8 | A crowd | 86 % / 74 % sizes, then "+N" | today's cap of 12, no "+N" |
| D9 | Headshot size | 44 px in the 77 px splat | 23 px as drawn |
| D10 | Voter splat colour | white as drawn; yours with a lavender ring | today's team-ink splat + ring |
| D11 | Keys 1 / 2 / 3 | on while the screen is open | off (today) |
| D12 | Countdown | the bar only, as drawn (+ ticks 5…1) | a small "Ns" under the bar |
| D13 | Reveal word | VOTING → NEXT! | keep VOTING |
| D14 | Ties / no votes | a 1.15 s roulette landing on the server's pick | the winner at once |
| D15 | Closing | lobby server: Esc / B / tap outside = today's X; arcade server: no close | a small X button (new art) |
| D16 | Card idle | flags, splats, players, rays, glint move | static art |
| D17 | Version line | as drawn, static (the Top 3 rule) | left out |
| D18 | Card order | fixed CTF · TDM · FFA, as drawn | random order (today shuffles) |
| D19 | Refused votes | read the server's answer: your splat flies back + UiError | today's silent 2 s revert |
| D20 | Sounds | reuse today's cues | new vote sounds |
| D21 | Others' ballots | a quiet UiSplatIn (≤ 1 per 0.15 s) | silent (today) |
| D22 | Arcade queue after a mode change | the server's open-match entry follows the winning mode | the server stays listed under the mode it was queued as |
| D23 | Drips | none (your 10-21 trims); droplets fly and fade | lobby-style ooze drips under the panel |

---

## §17 Build outline (on "build it")

**Phase 1: the screen + the lobby rotation.**
- **B0** Studio connected; re-pull and checksum the stale copies (MapVotingScreen, VoteModel, VoterIcons, Scaler,
  RotationRules, RequestSchemas: 10-13/14), the template dump, RotationMachine, RotationService, RotationConfig, MatchHud,
  RoundEnd, LobbyFlow, HudNew, Types.Net. Every push checksum-guarded (shared Studio, Rojo / InkSync risk); local copies +
  `build/CHANGES.md`.
- **B1 Import** MapVoting with the figma-roblox-ui-import skill (tree mode) into `StarterGui.UI.Drafts`: `Title { Label (UIGradient),
  StarL, StarR, LineL, LineR }`, `Panel`, `Cards.Card1-3 { Face, Clip { Rays, Clouds, Art.*, Grain, Shade, Halftone, Gloss },
  Rim, Name, ModeTag, Replay }`, `VoterSplat` template (white splat + `Head` circle + `Ring`), `Bar { Track, Fill (UIGradient +
  UIStroke), Shine }`, `Version`. FredokaOne × 0.93.
- **B2 Go live** with the roblox-ui-go-live skill: the ScreenGui keeps the name `MapVotingScreen` with `Version = "InkShot"`; a
  dispatcher picks the new binder (V2) or today's (V1 = rollback); swap.lua / rollback.lua. Same API: `new(gui, store, onVote,
  onClose)`, `GetDefaultSelection`, `Step`, `Reset`, `Inspect`, `Click`, `Destroy`.
- **B3 The V2 binder:** E / I / B / V / R / X (§7–§11); a `VoterField` module (the splat physics, pure, like VoterIcons);
  mode art + tag + REPLAY from `ModeId` / `Replay`; keys (B7), close (B9), refusal (B11); the blur + tint (one client
  helper, low-graphics aware).
- **B4 Server (rotation):** `RotationRules.PickModeOptions` (O1 / O2), option ids, `WinnerOptionId`, `RequestMapVote { OptionId }`,
  FFA in `RotationConfig.Modes` + `VoteModes` / `VoteReplay` switches, pins (O7). `Types.Net`, RequestSchemas, Contracts,
  RemoteFuzz.
- **B5 Client wiring:** MatchHud hands the podium to the vote (RoundEnd holds the Top 3 shot until X1 instead of
  `_interrupt`, D6); LobbyFlow stops closing lobby menus for the show + vote (D4); the lobby notice adds the mode (B10);
  DevBridge `VoteClick <optionId>`, Preview scenes with modes.

**Phase 2 (D1 ★): arcade match servers.**
- **B6** A shared vote core (options, ballots, tally, lock) taken out of RotationMachine so the rotation and match servers use one
  implementation; on arcade servers MatchService's Results = show + vote (30.35 s); the vote state goes out on the same remote
  shape; the client stops dropping it there.
- **B7** "Next match here": at Resetting, arcade servers start the winning mode + map instead of `ReturnAll` (MatchPlaceReceiver);
  bots refill for the new mode; the open-match registry follows the mode (D22); everyone empty → close (today).
- **B8** MatchTripController: RETURNING TO LOBBY only for players who pressed LOBBY / L; on arcade servers the show's LOBBY
  button means "leave now" (today it only skips the show, because everyone leaves anyway). Duels unchanged.

**Both phases:**
- **B9 Specs:** update VoteModel (ids, modes, Replay), HudScreens + HudData (new binder, close rules), VoterIcons (V1 kept for the
  rollback) + a new `VoterField.spec`, UiScreens (24 screens, order 49, cursor), OpenWipe (none), Contracts, RemoteFuzz,
  RotationMachine / RotationRules (mode options, replay, pins), VoteCountdown, AdminRound, MatchCommands, RotationLive,
  LobbyFlow + LobbyHudNew (D4), DeathFlow / HudCues lists; phase 2: a `MatchVote.spec` + the match-trip specs.
- **B10 Checks + records:** §18, then `build/CHANGES.md` (checksums, specs, playtests, what wasn't seen) + `build/rollback.lua`.

**Sessions** (as the last builds did, under `build/CONTRACT.md`): mv-import (B1) · mv-screen (B2–B3) · mv-server (B4 + B6) ·
mv-flow (B5 + B8) · mv-match (B7), the lead doing B0, the swap, specs and playtests. Phase 2 can start after phase 1 is live.

**Rollback:** `MapVotingScreen` dispatcher → V1 + `RotationConfig.VoteModes = nil` (map-only options again) + the arcade switch
`QueueConfig.Arcade.NextMatchVote = false` (back to RETURNING TO LOBBY).

---

## §18 Tests and live checks (proving every button works)

- **Specs** (B9): every card sends `RequestMapVote { OptionId }`; a change sends the new id; a locked press sends nothing; keys
  1 / 2 / 3 map to cards; Esc / B close only on the lobby server; the default selection; a refused answer reverts; the roulette
  lands on `WinnerOptionId`; the crowd sizes and "+N"; the server's mode options, replay and pins.
- **Edit-mode preview:** UIController DevBridge Scene "Voting" / "Reveal" with mode options; screenshots at 16:9, 19.5:9, 4:3.
- **Live, lobby server:** deploy into a rotation round (SpawnAction "Deploy"), admin `time 10`, watch Top 3 → vote:
  - click each card with real mouse input (hold ≈ 120 ms), change the vote, check `Inspect().MyVote` and the server's ballot;
  - drive the gamepad through UiFx selection;
  - force a tie with RotationService DevBridge `Vote { UserId, OptionId }`;
  - check X1 and the next round's map + mode.
  - Keys 1–3 can't be sent from Studio's virtual input (CoreGui binds the number keys), so they are proven by spec + a DevBridge key event.
- **Live, arcade server** (phase 2): a Studio trip into TDM, `time 10`, vote FFA, the next match starts on the same server;
  LOBBY during the vote → RETURNING TO LOBBY for that player only.
- **Devices:** UIController `Device "Touch"` / gamepad; low graphics (quality 1).
- Studio playtests write to the Studio test profile (as always).

---

## §19 The videos

| File | Length | Shows |
|---|---|---|
| `videos/map_vote_flow.mp4` | 18 s | an arcade server after a CTF match: the Top 3 plates dry away, the vote splats on over the blurred podium, ballots land, you vote CTF then change to TDM, REPLAY! on CTF, the bar ticks, the last 3 s pulse, TDM wins, the next match loads here |
| `videos/map_vote_motion.mp4` | 18.5 s | the entrance at 1×, again at 0.4× part by part (E2–E5), then the idle up close on each card and the stars (I1–I3) |
| `videos/map_vote_buttons.mp4` | 25 s | mouse hover / press / vote / change, the gamepad selection + A, a tap, the 1 / 2 / 3 keys, a press after the lock |
| `videos/map_vote_voters.mp4` | 19 s | ballots splatting on, jostling, your splat, a changed vote flying over, a leaver drying away, a crowd of 14 with "+N" |
| `videos/map_vote_ending.mp4` | 30 s | the last 3 seconds, the lock pop, a clear winner (NEXT!), a tie roulette, a no-vote roulette |
| `videos/map_vote_cases.mp4` | 27 s | 2 options, 4 options, a 19.5:9 phone, a 4:3 tablet, low graphics, the lobby (Gamemodes → Vote, close), Duels (RETURNING TO LOBBY) |
| `videos/map_vote_compare.mp4` | 10 s | today's vote screen (live 10-21 capture) next to the new one |
| `videos/map_vote_final.mp4` | 25 s | **the final look** (§20): every ★ pick, no captions |

The mock-up uses stand-in headshots and names (the game uses real Roblox headshots); map names are the real ones; no sound.

---

## §20 The final look (every ★ pick, 2026-10-22)

`videos/map_vote_final.mp4` (25 s, no captions) and `page/art/phone_still.jpg` show the screen as it will look once the plan is
built with every recommendation:
- **After a match on an arcade server** (D1): a Capture the Flag match on Tidewater ends, the Top 3 plates dry away, the vote
  splats on over the podium, which stays behind it blurred (D6). Three cards in the order drawn, CTF · TDM · FFA (D2, D18), each
  with its short mode tag (D7); CTF, the mode just played, wears REPLAY! (D5); all three say Tidewater Plaza because it is the
  only arcade map today.
- Ballots land as white splats with 44 px headshots (D9, D10) and jostle; you hover CTF, vote TDM, and your splat wears the
  lavender ring; another player changes their vote, one leaves and dries away. The bar fills from the middle with a shine every
  second, the last three seconds pulse (D12), TDM wins: VOTING stamps into NEXT! (D13), a lavender goo burst, the others dim.
  The screen dries away and the next match, Team Deathmatch on Tidewater Plaza, loads on the same server.
- **In the lobby** (D4, D15): Gamemodes reads "Vote" with the seconds; a press opens the vote over the blurred lobby; the
  player votes Free For All, then a tap outside the panel closes it and they keep browsing.
- **Phone still** (19.5:9, 2340 × 1080 px): the same screen sized by height (the cards stay 76 pt tall on an 844 × 390 pt
  phone); the wider screen shows more of the blurred world at the sides. The InkShot Scaler's phone minimum can make it a
  little bigger in game.
- Not visible in a video: the keys 1 / 2 / 3 (D11), refusals (D19), the sounds (D20, D21), the queue entry following the mode
  (D22); the tie roulette (D14) is in `map_vote_ending.mp4`. No drips anywhere (D23).
