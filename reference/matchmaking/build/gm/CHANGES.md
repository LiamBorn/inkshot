# mm-gm — Gamemodes for matchmaking: Capture the Flag card, queue cards, SEARCHING chip (2026-10-20)

Session **mm-gm** of the matchmaking build (`../CONTRACT.md`; spec: `../../PLAN.md` §6, `../../code_map/BACKEND.md`
§E3, `../../notes/mm-lobby.md` G1–G6). The user: "Change Gun Game to Capture the Flag"; CTF, TDM and FFA queue
(arcade playlists), 1v1–4v4 queue Duels. Everything below is in WIP (Edit mode), nothing was playtested (only the lead
plays).

## 1. Figma (file `6bTQxv11dp3IMSu63qjgwm`, page InkShot, Gamemodes `962:26`)

| Node | Change |
|---|---|
| `962:343` | frame **"Gun Game" → "Capture the Flag"** (frame, size, corner, 3 px border, shadows, gradient, Rays / Clouds / Grain / Bottom Shade / Halftone / Gloss and the ARCADE chip kept) |
| `962:346` Sniper, `962:351` Pistol, `962:354` Pistol 2 | removed |
| `1174:2` **Splat Magenta** (at −23, −2), `1174:7` **Splat Lime** (at 236, 8) | NEW: the TDM card's splat vectors (`962:368` / `962:373` clones), recoloured #EC28CE / #96E210 — "an ink-splash background like the TDM card" |
| `1174:12` **Crossed Flags** (frame 393 × 210, no fill) › `1174:13` **Flag Lime** (rotation 18°) and `1174:21` **Flag Magenta** (−18°) | NEW, all vectors (built from SVG, `figma/flags.py`): each flag = Pole (white→#8A91A1), Cloth (5-stop wave gradient in team ink: lime #D8FF7A / #A2F00C / #5E9E00, magenta #FF9CF4 / #FD3AE4 / #B5109C), Cloth Shade, Cloth Shine (white 40 %), Outline (#0A0A0E 2.6 px), Finial (gold); drop shadow 0, 4, r 6, 40 % like the old Sniper. Finials at (154.3, 16) / (238.7, 16), the poles cross at x 196.5 under the subtitle. (An ink-drop emblem was tried and removed: the title covered it.) |
| `962:361` Title | "Capture the Flag", Montserrat Black **33** px (the TDM title's size), stroke 3, shadow 0, 3.08 — centred (46, 58.54, 301 × 40) |
| `962:362` Subtitle | "Steal the enemy flag to score!" (Montserrat Bold 16, centred at x 72, y 98) |
| page `1176:2` | a temporary transparent export page, deleted after the export |

Screens: `figma/before_gamemodes_962-27.png`, `figma/after_gamemodes_962-27.png`, `figma/before_classic_row.png`,
`figma/after_ctf_card.png`, `figma/before_after_row.png` (old row over new row).

## 2. Studio template `StarterGui.UI.GamemodesScreen` (`template_mm.lua` 11,458 / 1936387689, then `template_mm_fix1.lua` 2,114 / 369742092)

- **Parked first:** `StarterGui.UI.Drafts.GamemodesScreen_PreMatchmaking` = the template as it was (Gun Game card, TDM
  strip), Enabled = false, attribute `Parked`.
- `Arcade.GunGameCard` → **`CaptureTheFlagCard`** (`ModeId = "CaptureTheFlag"`, `Figma = "962:343 Capture the Flag"`):
  Sniper / Pistol / Pistol2 gone; `SplatMagenta` / `SplatLime` = the TDM card's white splat pictures
  (rbxassetid://133013893604591 / 95535022922522) tinted (236, 40, 206) / (150, 226, 16), 5 % see-through, at the Figma
  spots; `CrossedFlags` (Frame, Z 5) › `FlagLime` / `FlagMagenta` = the 2× renders of `1174:13` / `1174:21` with their
  shadow (**rbxassetid://72444788517234 / 118529287936074**, `art/`, both preload Success); Title (Shadow + Text)
  "Capture the Flag" at the TDM title's size (stroke 3); Subtitle "Steal the enemy flag to score!".
- **QueueId** on every card but Ranked (CONTRACT "Playlists"): Duel1v1Card `Duels1v1`, Duo2v2Card `Duels2v2`,
  Trio3v3Card `Duels3v3`, Squad4v4Card `Duels4v4`, CaptureTheFlagCard `QuickCaptureTheFlag`, TeamDeathmatchCard
  `QuickTeamDeathmatch`, FreeForAllCard `QuickFreeForAll`; RankedCard none. No card is `Playable`.
- **TeamDeathmatchCard**: `NowPlaying`, `Live` (strip + JOIN) and `JoinGlow` removed, `Playable = false` — it looks like
  the other ARCADE cards.
- **SEARCHING chip (G6)** on every queue card, hidden: `SearchChip` (the NOW PLAYING chip's build: gradient
  #E6FF74 → #A9E42C, inner stroke 1.5 px black 50 %, drop 0, 2 black 45 %, corner 4; `Label` Montserrat Black,
  #1A1A1A, "SEARCHING 0:00") **142 × 22 design px at (10, 11)** of the card, Z above the border; `SearchGlow` = lime
  (178, 240, 44) 3 px **inner** stroke with the card's corner. Fix 1: the first build sized the chip for TextSize 13.8
  (120 px); G6's 13.8 px is the CSS em and Roblox TextSize is the line height (Montserrat ≈ 1.219 em), so the chip is
  125.1 + 16 = 142 px and the label box 16.8 / 22.
- gui attributes **`Matchmaking = true`** (the switch; `false` = rollback) and `MatchmakingBuilt`.

## 3. Code (checksum = (h*31 + byte) mod 2^32; pushed with `push.json` → `push.lua` 5,647 / 3965561291, every line "match, compiles")

| Script | Before | After |
|---|---|---|
| `Client.Controllers.GamemodesController` | 27,065 / 2201809237 | **34,009 / 2471126069** |
| `…GamemodesController.GamemodesModel` | 8,003 / 2421720470 | 10,972 / 554692694, then **11,142 / 472494936** (fix 2) |
| `…GamemodesController.GamemodesScreen` (binder) | 16,277 / 1901927980 | **23,643 / 285405956** |
| `ServerStorage.Tests.Lobby["GamemodesScreen.spec"]` | 17,289 / 3144301207 | 28,195 / 3207360522, then **28,195 / 390827914** (fix 2) |

`before/` = the exact live copies (checked against Studio before the push); `code/` = what is live now (`code/*.v1.lua` =
the first push). **Fix 2** (after mm-banner's reply): `SearchStates` also holds `Starting` (a Solo playlist), the
spec's state lists follow; applied in place with exact-string replacements guarded by the old checksums.

- **GamemodesModel**: `Cards` carry `QueueId` (CaptureTheFlagCard replaces GunGameCard); `DefaultCard = "Duel1v1Card"`;
  `SearchStates = { Requesting, Searching, AddingBots, Starting }`; `elapsed(s)` (count-up, floor: the banner's clock);
  `searching(state, serverNow) -> (queueId?, "SEARCHING m:ss")`; `Splash` (G4 numbers) and `QueueBack = 0.25`;
  `Hover.PressHold = 0.12`. `JoinCard` (the TDM fallback) is gone.
- **GamemodesScreen (binder)**: a card with a QueueId (model's, or the template's `QueueId` attribute; `""` = none)
  while the gui's `Matchmaking` isn't false → press dip ×0.97 (also for presses without a mouse: held 0.12 s) + **lime
  ring** r = 0.42 × min(w, h), 12 design px, the InkSplat burst at ×1.2, + **9 lime drops** (InkSplat.Spray, gravity
  900, ×1.3, Distance 0.25–0.9, Size 9–20, radius 0.9 × the ring's) → `actions.Queue(card, queueId)`. Otherwise a
  `Playable` card → `actions.Join`, else `actions.Soon`. `:SetSearching(queueId?, text?)` shows / moves the chip +
  outline (Visible and the label text only). The splash draws on `Screen.GamemodesInkFx` (made at bind,
  non-Archivable, attribute `GamemodesRuntime`, destroyed with the binder). Gamepad default = the 1v1 card. A Join card's
  strip code stays, inert without the strip parts.
- **GamemodesController**: `ACTIONS.Queue` → `:Queue(queueId, card)`: `MatchmakingController:Join(queueId)` (lazy,
  pcall-guarded require of the sibling `MatchmakingController`; no Loader dependency) → if it took the request, the
  quick Back (`LobbyController:Back()`, no wipe) **0.25 s later** from the frame step (so the splash reads first; never
  from a hidden screen); a refused Join (false) keeps the screen up; no MatchmakingController → "Soon!". The SEARCHING
  chip from `MatchmakingController:GetState()` (`Model.searching`), refreshed on `.StateChanged` (connected at Start /
  bind / Shown; payload ignored), at bind / Shown, and 4×/s while shown (the m:ss ticks). `:Join()` (a Playable card)
  leaves a running search, then `LobbyController:Spawn({ Direct = true })`. DevBridge adds "Queue" <queueId>,
  "Searching", "Matchmaking" <bool>. Inspect adds `MatchmakingListening`, `Searching`, `Queues`, `BackPending`.

## 4. Specs (filtered, Edit mode, through FreshRequire in a `task.spawn`)

| Filter | Result |
|---|---|
| `Lobby/GamemodesScreen` | **25 passed, 0 failed, 0 skipped** (6.2 s, 2.7 s; after fix 2 again 25 / 0 / 0, 14.8 s) |
| `UIKit/Contracts` | 9 / 0 / 0 |
| `Lobby/LobbyFlow` | 17 / 0 / 0 |
| `UIKit/UiScreens` | 16 / 0 / 0 |
| `UIKit/OpenWipe` | 9 / 0 / 0 |

GamemodesScreen.spec now checks: the template (Matchmaking switch, ModeId + QueueId per card, no Playable card, the CTF
art / texts / no gun art, no TDM strip, hidden chips + outlines at 142 × 22 @ (10, 11) in G6's colours, Ranked without,
anchors 0.5 / no full-screen Active); the model (clock, elapsed, searching per state, maps, a Join card's strip,
version); the controller (inert, bind + listens + 1v1 default, every queue card → Join(queueId) + splash + dip + Back
after 0.25 s, a real UiFx click, refused join / no controller, the Matchmaking = false rollback, a Playable card →
Leave + Spawn Direct, Ranked / invites → Soon, BACK, the SEARCHING chip: shows / ticks / switches / AddingBots / drops at
Found / shows at bind / Idle, version + headshot, entrance, hover on CTF, Stop leaves the clone at rest and removes the
splash layer).

## 5. Captures (Edit-mode preview of the live template bound by the real binder, `preview_mm.lua` 3,265 / 1094192868; 1464 × 721 viewport, 50 pictures, 0 failed)

- `captures/mm_rest.jpg` — the screen at rest: the Capture the Flag card, TDM without its strip.
- `captures/mm_hover_ctf.jpg` — CTF hovered (lifted, ×1.04, yellow title).
- `captures/mm_searching_1v1.jpg` — SEARCHING 0:07 + lime outline on the 1v1 card.
- `captures/mm_searching_ctf_splash_2v2.jpg` — the chip on CTF and, 0.12 s after a press on 2v2, the dip + lime ring +
  drops.
- `captures/mm_searching_ctf_chip120_superseded.jpg` — the first chip size (before fix 1), kept for the record.

The preview copy was destroyed afterwards; no spec folder or runtime layer was left behind.

## 6. Not verified / open

- **MatchmakingController** (mm-banner) landed later the same day (33,583 / 1974113573) and its API was read in Studio:
  `:Join(queueId) -> boolean` (false = not sent: unknown / non-queueable playlist, match server, within 0.6 s of the
  last join; true when that search already runs), `:Leave() -> boolean`, `:GetState()` -> `MatchmakingModel.public` =
  `{ State, QueueId, StartedAt, Reason }` (StartedAt = server time), `StateChanged = Signal.new()` at module level.
  States: Idle, Requesting, Searching, AddingBots, Starting, Found, Teleporting, Cancelled. The two were never run
  together (no playtest): the queue → banner hand-off is unverified.
- Nothing was seen in a running game: the quick Back after a queue, the banner landing over the lobby (the banner
  lands `LandAfterMenu` 0.17 s after the menu hides, G5; the request goes out at the press, the Back 0.25 s later as in
  mm-lobby's videos), the 4 Hz chip refresh, gamepad A on the 1v1 default.
- The chip touches the "1v1" / "3v3" / "4v4" titles' top-left a little and the lime flag's finial on CTF (G6's (10, 11)
  spot, as designed).
- The drops are InkSplat's plain lime dots (the mock-up's had a dark rim + highlight); G6's 0.2 px letter spacing isn't
  possible in Roblox.
- The splash also plays when Join is refused or matchmaking is missing (it is press feedback).
- Phone / 11-size checks: no new section; the chip and art are card-relative scale (not re-checked at 11 sizes).

## 7. Rollback

- **Switch:** `StarterGui.UI.GamemodesScreen` attribute `Matchmaking = false` → the queue cards say "Soon!" again
  (Ranked unchanged). A card with `Playable = true` then deploys (`Spawn({ Direct = true })`; no strip).
- **Full revert:** swap `Drafts.GamemodesScreen_PreMatchmaking` back in as `GamemodesScreen` **and** push the `before/`
  scripts (the new binder needs `CaptureTheFlagCard`).
- **Figma:** version history of `6bTQxv11dp3IMSu63qjgwm` (the card was edited in place).
