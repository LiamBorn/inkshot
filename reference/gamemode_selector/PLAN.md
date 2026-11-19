# Gamemode Selector in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-13 23:15Z; not published).** Your words: "look at the plan and add it to studio. Open
up multiple chats/worktrees to speed up the process". `StarterGui.UI.GamemodesScreen` is now this selector (Version
"GamemodeSelector"); today's screen is parked as `StarterGui.UI.Drafts.GamemodesScreen_Minimal` (one script puts it
back: `build/lead/rollback.lua`). Build record: `build/` (CONTRACT.md, CHECKSUMS.tsv, lead/ import/ binder/ specs/
CHANGES.md). Tests: 243 passed, 0 failed on the swapped place (Lobby "Gamemode"), plus UIKit / Lobby / Party suites.
What the build changed from this plan, all small: the Figma frame's own geometry replaced the screenshot measurements
(cards 2 px higher, squares 100 px with an 8 px gap, header lines 2 px); Roblox text sizes are whole numbers (45 / 37 /
18 / 25 / 16); MATCH FOUND! sits in a 126 px chip (116 was too tight); the leader-only bubble holds 1.35 s (the game's
SoonBubble) instead of 1.9 s; a refused search shows that bubble above the card; on phones the cards fill ~89 % of the
width (the safe area) instead of the video's ~84 %. The four owed Figma edits are done (frame 1761:1111).

2026-11-13 · plan only, nothing in the game or in Studio has changed. It replaces today's Gamemodes screen
(`StarterGui.UI.GamemodesScreen`, the one PLAY opens: since 10-30 its Lobby Minimal list).

**★ picks applied (2026-11-13, your words: "Add the recommended picks to the plan"):** every ★ in §8 is now the plan
(21 picks); D20 was your question (answered in round 3). The videos already showed every ★, so they keep their content. Figma is not
edited yet (the connector needs signing in): the three picks that change the frame itself are listed below.

**Round 3 (2026-11-13, your words):** "It should just be 1. Capture the Flag 2. Team Deathmatch 3. Free For All. When a
player clicks on this then they'll queue up for a match. Also replace the current selection animation and make it have
the same selecting/hovering white outline as what it shows within the gameplay for swapping to different weapons,
inventory, and weapon & ability shop." So: the screen is those three cards, and a click queues at once (D20 closed, no
mode pages); hovering or focusing a card now shows **your white-outline Selected look** (§5b, D23), replacing the lift,
shine, turning rays and moving art. The first round's hover is archived (`videos/v1_lift_hover/`) and one switch away.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot → **GamemodeSelector**, your 12:40 version):
- `Group 547`: the "★ CLASSIC GAMEMODES ★" header and `Classic Modes` (Capture the Flag, Team Deathmatch, Free For All;
  each Title, Subtitle, Arcade Chip, Gloss, Halftone, Bottom Shade, …)
- two `AudioCategory` squares under the cards (`image 2` + Panel = you, `Plus` + Panel = invite): your lobby's party squares
- the backdrop: the Roblox baseplate picture under black 80 %, with the frame's rounded #BFBFBF 10 px edge (radius 50)

**How the frame was read this time.** The Figma connector is not signed in for this session ("needs auth"; the
claude.ai Figma connector used until 11-12 isn't in this session either), so node ids weren't read and nothing was
exported or changed in Figma. Instead:
- **positions** were measured from your 12:40 screenshot (the board is 978 px wide there; ±2 board px), copied to
  `source/figma/` with the board resampled to 1920 × 1080;
- **art** is the same layers' 10-19 export (`reference/gamemodes_figma_export`: the Arcade cards of 962:26 these cards
  were made from: rays, clouds, guns, splats, players, grain, halftone, star, plus);
- **text** is real text in Roblox's fonts, sized to match your screenshot.
- The check, side by side: `checks/figma_vs_preview_v2.jpg`. Once Figma is signed in (type `/mcp` and sign in to
  figma), a short round re-exports the art and checks it pixel for pixel.

**Motion reference:** no recording came with this request, so the pace is FinalSettings' (every tween ≤ 0.3 s, D2 of
11-02), checked against your own 10-15 RIVALS mode-screen recording (`source/motion_reference.mov`, the one the first
Gamemodes design came from; sheets in `source/frames/`).

**Code:** a read-only map of today's Gamemodes code is in `code_map/CODE_MAP.md`. Studio itself couldn't be read
(closed since 14:59Z, a firewall blocks roblox.com), so it was built from the 11-12 auto-recovery copy plus every push
recorded since, checksum-matched.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the card art and Roblox's FredokaOne and
Montserrat; they show every ★ choice):

| Video | What it shows |
|---|---|
| `tour.mp4` (18 s) | Lobby → PLAY → your SPAWN wipe → the open → hover every card (your white outline) → the party squares → Backspace closes → PLAY again → pick Team Deathmatch: SEARCHING on the card → MATCH FOUND! → it closes and the card flies into the Matching Bar |
| `tour_halfspeed.mp4` (36 s) | The same at half speed |
| `cards.mp4` (13.5 s) | Close-up (×1.45): your white outline on each card, the press and its splat, then opening while a search runs (SEARCHING 0:12) and stopping it |
| `party.mp4` (9 s) | "+" opens your Party screen; friends pop into the row, the crown, the "+" hides at 4 |
| `console.mp4` (16 s) | TV layout: your white outline marks the focus (Team Deathmatch first), D-pad around the cards and squares, B closes, A picks, Match found closes it into the bar |
| `phone.mp4` (12.8 s) | Phone 19.5:9: the touch layout, the ✕, press on touch-down, pick, Match found |
| `scaling.mp4` (15 s) | The same open on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use.

## ★ picks applied (2026-11-13)

You said "Add the recommended picks to the plan". What that settles, by part of the screen:

| Part | Chosen | Decisions |
|---|---|---|
| Backdrop | the purple INSPECT style you asked for this morning (gradient #382970 → #251A4B → #140F2D, #43253C glow, two #372F52 corner splats), edge to edge, no rounded #BFBFBF border | D1, D2 |
| Opening | your SPAWN wipe at menu speed, then the 0.62 s open; one shine across the row at the end | D21, D19 |
| Cards | Capture the Flag, Team Deathmatch, Free For All only (Duels and Ranked leave this screen; their queues stay); CTF keeps its bigger title and the Gun Game guns for now | D5, D7, D17 |
| Copy | CTF "Steal the enemy flag to score!", FFA "The player with the most points wins!", your headshot in place of the sample picture | D6 |
| Hover / focus | lift 8 px, ×1.035, one shine, each card's art moves, the rays turn only while hovered; no live counts | D8, D18, D11 |
| Press and search | splat at the card's LEFT end in its own colour; the search starts on the card (SEARCHING m:ss + lime ring), the screen stays open; MATCH FOUND! closes it 1.2 s later and the card flies into the Matching Bar | D9, D4, D13, D10 |
| Leaving | Backspace / pad B, a mouse click on the empty backdrop, a ✕ on touch screens | D3 |
| Party squares | mirror the lobby row (heads, crown, "+" until 4); Back from the Party screen returns to the selector | D12, D22 |
| Devices | phone ×1.63 under a ✕ row with subtitles hidden; TV 90 % title-safe ×1.12, focus ring, no glyphs; the ring starts on your search / last mode / Team Deathmatch | D14, D15, D16 |
| Mode pages | none: the screen is the three cards and a click queues (your round 3 answer) | D20 |
| Selection look | your white outline (round 3, your ask) | D23 |

**Owed in Figma** (once the connector is signed in: type `/mcp` and sign in to figma), on GamemodeSelector, keeping
your layer names:
1. **D1:** the backdrop becomes the purple style (the baseplate picture fill hidden, not deleted, under the new
   gradient, glow and two splats, grouped as `Backdrop Purple`);
2. **D2:** the frame's rounded #BFBFBF stroke hidden (eye off, kept) and the radius 0, as on your Update List;
3. **D6:** the two subtitles' text, and the `image 2` sample kept as the headshot placeholder (it's replaced in the game);
4. **D23 (added in round 3):** a "(Hover / Selected)" copy of each card and of the squares, leaning with your white
   outline (as GameLoadout's `Card2`), hidden at rest.

Everything else is motion and behaviour, so it lives in the build (§7), not in the frame.

## 1. What the reference recording does (measured frame by frame)

Your 10-15 recording: 2940 × 1838, 43 fps, 12.1 s, another game's mode list (`source/frames/overview.jpg`,
`scroll_down_2.6-4.6s.jpg`, `scroll_up_6.5-7.7s.jpg`).

| Moment | What happens | Measured |
|---|---|---|
| At rest | Cards sit still: no pulse, no shine, no idle motion | nothing moves in 12 s except the scroll |
| Wheel scroll | One notch jumps about a card's height in one frame, then settles | settles in ≈ 0.40 s, ease Out (2.87–3.40 s) |
| Hover | No visible change on the cards | — |
| Backdrop | A dark purple, blurred game view behind the list | #12101D – #251A2A |

It never uses bounces, loops or idle motion. The selector has only three cards, so nothing scrolls; what carries over is
the calm: things move when you open the screen, touch them or start a search, never at rest. Its dark purple backdrop
also matches the INSPECT-style background you asked for this morning (D1).

## 2. Your earlier picks this plan keeps

- **10-13, sped up 11-06:** opening a menu plays your SPAWN splat wipe (`UiScreens.OpenWipe`, Speed 3, Hold 0.1,
  ≈ 0.8 s); closing never wipes. (Today's Minimal list opens without it, your 10-29 Lobby Minimal D2; the selector is not
  a Minimal frame, so the wipe comes back: D21.)
- **10-12:** Reduce Motion is ignored game-wide (`UiFx.HonorReducedMotion = false`), so every motion here plays in your
  Player too.
- **10-20/21 matchmaking:** Gun Game became Capture the Flag; CTF / TDM / FFA queue `QuickCaptureTheFlag` /
  `QuickTeamDeathmatch` / `QuickFreeForAll` (up to 4 humans + bots, party ≤ 4). **11-07:** the arcade cards don't wait:
  an ongoing match first, else a bot match at once.
- **10-29 Lobby Minimal (today's Gamemodes list):** **G4** the screen stays open after you pick and shows the search in
  place; **G5** it closes 1.2 s after Match found; **G6** the Matching Bar stays hidden under it while it's open; **G7**
  the pad starts on the mode you're searching, else the last one you queued, else Team Deathmatch; **G16** Enter / A
  play, C / pad X stop the search. (G17, double-tap a row to play, is moot: a card plays on one press.)
- **11-02:** the squares next to PLAY are the PARTY only ("limited to 2 … this represents a party": you + "+"). **11-08
  Party round 2, D15:** members show as heads in that row (`RowStyle = "Heads"`). The selector's squares follow the same
  rule (D12).
- **11-02 lobby D14:** console / TV = 90 % title-safe, ×1.12, no pad glyphs; Party `KeyHints` off (your no-hint picks).
- **11-04:** a button's splat comes only with a click, at the LEFT end of a bar, in the button's own colour.
- **11-04:** an action that can't be used yet is hidden, not greyed.
- **11-06 PLAY:** hover keeps Figma's colours: motion (lift, pop, shine), never recolours.
- **Your white-outline Selected look** (the source of D23): the HUD's held weapon card wears a white frame and leans
  (11-07 / 11-09); GameLoadout's hovered weapon or ability leans into a white outline (11-08, its `Card2` layers); your
  Inventory's Selected outline pops up over a card on hover (11-11: UIScale 0.85 → 1, 0.22 s Back Out).
- **11-02 Matching Bar D26:** no bean art: a grey card + your avatar bust. The selector's fly-in (E7) lands on that card.
- **11-13 (this morning, another chat):** "change up the background style to match the 1st image" (the purple INSPECT
  picture). That chat couldn't reach Figma, so it isn't in your frame yet; it is drawn here as D1 ★. The full-screen
  TDM / FFA frames asked for in the same message aren't drawn (D20).

**Reversals:** none. Duels (1v1–4v4) and Ranked leave this screen only because your new frame drops them (D5); their
queues stay in the code (test recipes rely on `MatchmakingController.DevBridge` "Join" "Duels1v1").

## 3. How it will look in Roblox

- **Text.** Figma's Fredoka becomes Roblox's FredokaOne: card titles 29.5 px (Capture the Flag 36.5 px, drawn bigger in
  your frame), subtitles 14.6 px, white with a 2.7–3.2 px #0A0A14 UIStroke and a Shadow copy 3 px lower (55 % black).
  The header (21 px) and the chips (13.2 px) are Montserrat Black. Text drawn Bold in Figma comes out a touch heavier in
  Roblox.
- **Native parts.** Card faces (UIGradient, 3 keys, corner 8), gloss and bottom shade (gradients), the 3 px border as a
  top frame (Figma draws a stroke above the children; a UIStroke would sit under them), the chips (UIGradient + UIStroke
  + UICorner 4), the header lines (white with a transparency gradient), the squares (your lobby's `Party.Me` look:
  #1A1A1A, a 2 px #666 UIStroke with a gradient that fades it in from the top, a soft shadow).
- **Pictures.** The 10-19 uploads already exist for the rays, clouds, grain, halftone, guns, splats (white art tinted
  with ImageColor3), players and "+" (asset ids in `reference/gamemodes_figma_export/uploads.json`). New: the white star,
  a soft shadow (9-slice) under each card, the backdrop's glow and its two splats (your InkSplat art).
- **Clipping.** Roblox doesn't clip rotated children, and the rays turn. Each card's art therefore lives in a
  **CanvasGroup** (rounded by its UICorner), with the title, subtitle and chips in a plain Frame above it, so text stays
  crisp.

```
StarterGui.UI.GamemodesScreen (ScreenGui; the same name: Keys, ScreenPolicy 45, LobbyFlow and 27-screen specs stay)
│   gui Version "GamemodeSelector", ShowsSearch true, UiScaleSelf true; no Minimal child (or the dispatcher routes by Version)
├ Backdrop (Frame, the whole screen; never Active)        D1 ★ Purple: UIGradient #382970 → #251A4B → #140F2D
│   ├ Glow (ImageLabel, radial #43253C)                    E2
│   └ SplatBL, SplatBR (ImageLabel, InkSplat art tinted #372F52)   E1
├ Screen (the safe area: ScreenInsets DeviceSafeInsets)
│   └ Board (Frame 1920 × 1080 design px, AnchorPoint 0.5, 0.5, Position 0.5, 0.5, UIScale = §6)
│       ├ Header { LineLeft, StarLeft, Label { Shadow, Text }, StarRight, LineRight }
│       ├ ClickInk (Frame under the cards: the E6 splats)
│       ├ Cards
│       │   ├ CaptureTheFlagCard (ImageButton; ModeId "CaptureTheFlag", QueueId "QuickCaptureTheFlag")
│       │   │   ├ Shadow (9-slice)        ├ Face (UIGradient, UICorner 8)
│       │   │   ├ Art (CanvasGroup, UICorner 8) { Rays, Clouds, LongGun, Pistol, Pistol2, Grain, BottomShade, Halftone, Gloss, Shine }
│       │   │   ├ Selected (ImageLabel: the leaning card with your white outline, one picture per card; D23)
│       │   │   ├ Text { Title { Shadow, Text }, Subtitle { Shadow, Text }, ArcadeChip { Label }, SearchChip { Label, Clock }, FoundChip { Label } }
│       │   │   ├ Border (UICorner 8 + 3 px stroke frame, on top)
│       │   │   └ SearchGlow (lime ring, E9)
│       │   ├ TeamDeathmatchCard   (Art: Rays, Clouds, SplatYellow, SplatPurple, Player1–4, …)
│       │   └ FreeForAllCard       (Art: Rays, Clouds, Splat1–4, Player1–4, …)
│       └ Party { Me { Selected, Headshot, Crown }, Member1–3, InviteBtn { Selected, Plus } }   (the names PartyRow looks for)
└ CloseX (touch only, top-right in the safe area; D3)
```

**Copy fixes** (★ D6; the videos show the fixed copy, your frame's copy is one switch away):

| In the frame | Becomes | Why |
|---|---|---|
| Capture the Flag: "Race to the final weapon to win!" | "Steal the enemy flag to score!" | It's Gun Game's line; this is the game's own CTF line today |
| Free For All: "The player with the points wins" | "The player with the most points wins!" | Matches Team Deathmatch's line; "most" was lost |
| The squares' sample picture (`image 2`) | your own headshot (`rbxthumb` AvatarHeadShot 150) | It's the design's placeholder, as in the lobby row |

## 4. Every element, mapped to the game

From `code_map/CODE_MAP.md` (✅ live, 🆕 small client work, 🔧 needs a new system).

| Element | What it uses in the game | Values | Status |
|---|---|---|---|
| Opening | PLAY (LobbyScreen `SpawnAction = "Matchmaking"`), F / pad X, the GAMEMODES tab (VOTE during a lobby vote) → `LobbyController:OpenScreen("Gamemodes")` → LobbyFlow → `UiScreens:Show("GamemodesScreen")`; a party member's PLAY shows "Your party leader starts the match" | DisplayOrder 45, Menu layer (the lobby hides, the cursor frees); OpenWipe Speed 3 / Hold 0.1 (≈ 0.8 s) | ✅ |
| Header "★ CLASSIC GAMEMODES ★" | the old board's `ArcadeHeader` parts (today they read "COMPETITIVE") | static text | ✅ parts, 🆕 text and place |
| Capture the Flag | `QuickCaptureTheFlag` → `MatchmakingController:Join` | 4v4, 8 players, 4 humans max, party ≤ 4, join in progress, Tidewater | ✅ queue, 🆕 binder |
| Team Deathmatch | `QuickTeamDeathmatch` | same as CTF | ✅ queue, 🆕 binder |
| Free For All | `QuickFreeForAll` | no teams, 8 players, 4 humans max, party ≤ 4, Testing Map | ✅ queue, 🆕 binder |
| ARCADE chip | static "ARCADE" | — | ✅ |
| SEARCHING / MATCH FOUND on a card | `MatchmakingController:GetState()` { State, QueueId, StartedAt } + `StateChanged` (8 states: Searching, AddingBots, Switch, Found…) | clock m:ss from server time, refreshed every 0.25 s | ✅ data, 🆕 on the cards |
| Stop / switch a search | `MatchmakingController:Leave()` (C / pad X, or the searched card again); another card → `Join(new)` (the server re-queues) | joins 0.6 s apart at most | ✅ |
| Your square | `Party.Me` + `rbxthumb://type=AvatarHeadShot&id=<you>&w=150&h=150`; crown when you lead 2+ | 50 px in the lobby (×1.25); 96 px here | ✅ data, 🆕 square on this screen |
| Members' squares + "+" | `PartyController:GetState().Members` + `Changed`; `PartyRow.new({ Lobby, Open })`; "+" → `PartyController:Open()`; hidden at 4/4 | party 1–4 | ✅ API, 🆕 a second PartyRow |
| "+" → Party screen | `OpenScreen("Party")`: today LobbyFlow goes back to the lobby first, so Back from Party lands on the lobby | — | ✅, 🆕 back to the selector (D22) |
| A party member presses a card | the server refuses non-leaders (`NotLeader`); the client shows "Only your party leader can start a search" | — | ✅ server, 🆕 the bubble on the card (M11) |
| Closing | Backspace / pad B (CAS `Inkwave.Lobby`, priority 3050) → LobbyFlow Back; 1.2 s after Match found; Esc is never bound (Roblox's menu) | returns to the lobby's quick pop | ✅ keys, 🆕 touch ✕ + backdrop click |
| Matching Bar under the screen | `MatchmakingScreen` (54) stays down while gui `ShowsSearch = true` (`HideUnder`); lands 0.17 s after a menu closes | — | ✅ |
| Pad focus | `LobbyController.Defaults["GamemodesScreen"] = binder:GetDefault()`; your white-outline Selected look marks the focus (no UiFx ring: `SelectionImageObject` blank, as the Minimal rows do) | searched > last queued > Team Deathmatch | ✅, 🆕 navigation for 3 cards + squares |
| Phone / tablet / TV layouts | PhoneHeight 500 (the lobby's rule); TV 0.9 safe × 1.12 (lobby, Matching Bar) | — | 🆕 for this board |
| UI Scale setting (0.8–1.2) | `UiScaler` skips guis with `UiScaleSelf = true` | — | ✅, the binder folds it into §6 |
| Live "N playing" | server only (OpenMatches, `QueueService:CountHumans`) | — | 🔧 (D11) |
| Estimated wait | `QueueStatus.EstimatedWait` arrives, the client model drops it | seconds | 🆕 (not in the design) |

## 5. Motion: every tween

**Pace rule:** every tween ≤ 0.3 s (the shine 0.48 s and the rays turn are effects, not controls). After your SPAWN
wipe reveals the screen, the whole open takes **0.62 s**; a close takes **0.30 s** (0.42 s when the card flies into the
Matching Bar). Nothing moves at rest. Small pops use Back Out (stars, chips, squares, splats); cards never bounce.

| # | Moment | What moves | TweenInfo (time, style, direction, delay) |
|---|---|---|---|
| M1a | Open (at the wipe's reveal) | Backdrop glow fades up (E2) | 0.30, Quad, Out, 0 |
| M1b | | Backdrop splats land (E1): transparency 1 → 0, UIScale 0.82 → 1 | 0.09 Linear + 0.30 Back Out, 70 ms apart |
| M1c | | Header label: Y −10 → 0, transparency 1 → 0 | 0.18 Cubic Out; 0.15 Quad Out; 0 |
| M1d | | Header stars: UIScale 0 → 1, Rotation −120° → 0° | 0.26 Back Out; 0.26 Cubic Out; +0.04 |
| M1e | | Header lines draw outwards from the stars: Size X 0 → full | 0.28, Cubic, Out, +0.06 |
| M1f | | Cards rise: Y +40 → 0, UIScale 0.94 → 1, transparency 0.16 s | 0.26, Cubic, Out; CTF +0.10, TDM +0.16, FFA +0.22 |
| M1g | | Each card's art settles as it lands: rays −15° → 0; CTF long gun X −34 → 0, pistols Y +14 → 0; TDM / FFA splats UIScale 0.5 → 1; players Y +22 → 0 | rays 0.42 Cubic Out; gun 0.30 Cubic Out (+0.04); pistols 0.26 Cubic Out (+0.08 / +0.10); splats 0.26 Back Out (+0.04, 30 ms apart); players 0.22 Cubic Out (+0.08, 40 ms apart) |
| M1h | | Titles stamp: UIScale 1.18 → 1, transparency 1 → 0 | 0.18 Quad Out; 0.12; +0.12 after its card |
| M1i | | Subtitles fade in | 0.15, Quad, Out, +0.17 after its card |
| M1j | | Chips pop (ARCADE, or SEARCHING on the searched card): UIScale 0 → 1 | 0.20, Back, Out, +0.20 after its card |
| M1k | | Party squares rise: Y +24 → 0, transparency 0.15 s | 0.22, Cubic, Out, +0.34, 50 ms apart |
| M1l | | Touch ✕ slides in: X +30 → 0 | 0.20, Cubic, Out, +0.30 |
| E4 | | One shine runs across the row | 0.48 Quad Out per card, +0.56, 80 ms apart |
| M2 | Hover / pad focus on a card (**changed 11-13, D23**) | Your Selected look pops up over the card (the card leaning into a white outline, §5b): UIScale 0.85 → 1 and transparency 1 → 0; the flat card fades under it; the card grows 4 % | 0.22 Back Out (Roblox's) · 0.08 Quad Out · body 0.08 (+0.04) · 0.10 Quad Out |
| | Leave | The look fades as it shrinks to 0.95; the flat card comes back; the card returns to 1 | 0.10 Quad Out · 0.10 Quad In · 0.08 · 0.10 Quad Out |
| | (first round, replaced 11-13) | Y −8, ×1.035, a deeper shadow, E3 shine, E5 rays, D8 moving art | `HoverStyle = "Lift"` (archived in `videos/v1_lift_hover/`) |
| M3 | Press (mouse down, touch down, pad A, Enter) | UIScale ×0.96 → ×1.05 → ×1, plus the E6 splat | 0.06 Quad Out → 0.10 Quad Out → 0.10 Quad Out |
| M4 | Pick (0.12 s after the press) | The search starts ON the card (your G4: the screen stays open): ARCADE → SEARCHING m:ss (M6a) and the lime ring (E9) | ring 0.16 Quad Out |
| M6a | SEARCHING | ARCADE: UIScale → 0 + fade; SEARCHING (lime #B2F02C, the clock from the search start) pops in, growing left from the same corner | 0.12 Quad In; 0.20 Back Out (+0.12) |
| M6b | Match found | SEARCHING → MATCH FOUND!; the card bumps 1.06 → 1 | 0.12 Quad In; 0.22 Back Out (+0.12); bump 0.10 + 0.16 Quad Out |
| M6c | Stop / switch | Pressing the searched card again (or C / pad X) turns its chip back to ARCADE and the ring fades; pressing another card moves SEARCHING there | 0.12 Quad In out; 0.20 Back Out in |
| M5 | Party squares | Hover / focus: the square's Selected look (the same lean + white outline) pops up the same way, the square grows 4 %; "+" turns a quarter (Rotation 0 → 90°) | M2's numbers; 0.20 Back Out |
| | | Press: 0.92 → 1.05 → 1 with a centred splat in the square's colour (#262626), then your Party screen opens | 0.06 / 0.10 / 0.10 Quad Out |
| M7 | Close (Backspace, pad B, ✕, a mouse click on the empty backdrop, 1.2 s after Match found) | With no search: cards drop 24 px and fade, right to left · header + squares fade · ✕ fades · backdrop fades · lobby HUD back | 0.14 Quad In, 30 ms apart · 0.14 (+0.04) · 0.12 (+0.04) · 0.18 Quad In (+0.10) · +0.18 |
| | | With a search running or found: E7 the searched card (a CanvasGroup clone) flies into the Matching Bar's card while the bar lands (+0.04); the other cards drop 30 px and fade | 0.30 Cubic In (GroupTransparency → 1 over its last 0.08 s) · 0.16 Quad In, 30 ms apart |
| M8 | ✕ press (touch) | UIScale 0.9 → 1, then M7 | 0.06 Quad Out → 0.12 Quad Out |
| M9 | Pad focus (**changed 11-13**) | No separate ring: the focused card or square wears your white outline (M2 / M5); moving leaves one (0.10 s) and pops the next (0.22 s) | M2's numbers (the first round's ring: `FocusRing = true`, 0.12 Cubic Out glide) |
| M10 | A party member joins | Their square pops in (UIScale 0 → 1), the row re-centres, "+" hides at 4, the crown pops onto the leader | 0.28 Back Out · 0.20 Cubic Out · 0.16 Cubic In · 0.25 Back Out |
| M11 | A party member presses a card | The press, then the leader-only bubble above that card ("Your party leader starts the match", the PLAY bubble's look) | bubble 0.18 Back Out in, holds 1.9 s, 0.15 out (not in a video) |

**The Luau shape** (one `GamemodesMotion` module holds this table as data; the binder plays it):

```lua
-- Client.UI.GamemodesMotion (data only; numbers = PLAN §5)
return {
  Open = {
    Glow     = { T = 0.30, S = "Quad",  D = "Out" },
    Splats   = { T = 0.30, S = "Back",  D = "Out", From = { Scale = 0.82 }, Stagger = 0.07 },
    Label    = { T = 0.18, S = "Cubic", D = "Out", From = { Y = -10 } },
    Stars    = { T = 0.26, S = "Back",  D = "Out", Delay = 0.04, From = { Scale = 0, Rotation = -120 } },
    Lines    = { T = 0.28, S = "Cubic", D = "Out", Delay = 0.06, From = { SizeX = 0 } },
    Cards    = { T = 0.26, S = "Cubic", D = "Out", Delay = 0.10, Stagger = 0.06, From = { Y = 40, Scale = 0.94 } },
    Chips    = { T = 0.20, S = "Back",  D = "Out", After = 0.20, From = { Scale = 0 } },
    Squares  = { T = 0.22, S = "Cubic", D = "Out", Delay = 0.34, Stagger = 0.05, From = { Y = 24 } },
  },
  Hover  = { T = 0.14, S = "Quad", D = "Out", Lift = 8, Scale = 1.035, ShineT = 0.48, RaysDegPerSec = 10 },
  Press  = { { 0.96, 0.06 }, { 1.05, 0.10 }, { 1.00, 0.10 } },
  Search = { After = 0.12, ChipOut = 0.12, ChipIn = 0.20, Ring = 0.16 },
  Found  = { ChipIn = 0.22, Bump = 1.06, CloseAfter = 1.2 },
  Close  = { T = 0.14, S = "Quad", D = "In", Stagger = 0.03, BackdropT = 0.18, FlyT = 0.30, FlyStyle = "Cubic", FlyDir = "In" },
}

local function tween(obj, t, style, dir, goal, delay)
  local info = TweenInfo.new(t, Enum.EasingStyle[style], Enum.EasingDirection[dir], 0, false, delay or 0)
  local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

Cards fade with the `fadeTree` helper the other Final screens use (every descendant's transparency, no CanvasGroup for
text). The art's CanvasGroup fades by GroupTransparency. Scale moves through a UIScale on each card, so hover, press and
the open multiply instead of fighting. The cards use `UiFx.Button` with these numbers instead of `UiFx.BindAll`'s
default hover (×1.04) and press (×0.95).

## 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | Two lighter splats land in the backdrop's bottom corners on open (like the INSPECT picture) | Backdrop | InkSplat art (splat1, splat4) tinted #372F52; UIScale 0.82 → 1, 0.30 s Back Out |
| E2 | A warm glow comes up behind the cards | Backdrop | radial picture #43253C, ImageTransparency 1 → 0, 0.30 s |
| E3 | ~~One white shine sweeps a card when you hover / focus it~~ replaced on 11-13 by your white outline (D23); `HoverStyle = "Lift"` brings it back | Card Art | (the bar is still used by E4) |
| E4 | One shine runs across the row when the open finishes | Cards | E3, 80 ms apart, +0.56 s |
| E5 | ~~The rays turn while a card is hovered / focused~~ replaced on 11-13 (D23) | Card Art.Rays | `HoverStyle = "Lift"` |
| E6 | A press leaves a splat at the card's LEFT end, in its own colour, behind the cards | ClickInk | 1.45 × the card height, 10 % of the height in; CTF #AEB4C2, TDM #3A3AC8, FFA #2E6AD8; land 0.12 s Back Out, hold 0.35 s, dry 0.42 s; a close takes it away (0.16 s) |
| E7 | When the screen closes during a search (or after Match found), the searched card flies into the Matching Bar's card | Card clone | CanvasGroup clone, 0.30 s Cubic In to the bar card's rect; the bar lands at +0.04 (not the usual 0.17 s after) |
| E8 | "+" turns a quarter on hover | InviteBtn.Plus | Rotation 0 → 90°, 0.20 s Back Out |
| E9 | A lime ring around the card you're searching (the old board's SearchGlow) | Card.SearchGlow | 3 px #B2F02C + a soft glow; transparency 1 → 0, 0.16 s; still (no pulse) |

**Left out on purpose:** anything that moves at rest (no pulse, breath or idle rays: your recording never moves at
rest; the SEARCHING clock ticking is the only live motion while you wait); bounces on whole cards or panels; drips;
hover recolours (your 11-06 PLAY rule); ink on hover or focus (your 11-04 rule: ink only on a click).

## 5b. The selection look: your white outline (added 2026-11-13, at your request)

You asked for "the same selecting/hovering white outline as what it shows within the gameplay for swapping to different
weapons, inventory, and weapon & ability shop". Those three screens share one look: the selected card **leans** (its
top edge rises to the right, its left side tucks in) inside a **white outline**, and it **pops up** over the flat card.

- **The shape.** Measured from GameLoadout's hovered card (its `Card2` plate, 11-08) and scaled by the card's height, so
  a wide mode card leans by the same few pixels: outer corners at (−4, 17), (394, 2), (389, 212), (8, 205) on a 393 × 210
  card; a **4 px white outline**, a 2.5 px dark ring inside it (GameLoadout's plate), then the card's art. Squares use the
  same lean at 96 px with a 3 px outline.
- **The motion** (your Inventory's numbers, 11-11): the look pops up, UIScale 0.85 → 1 in 0.22 s with Roblox's Back Out,
  fading in over 0.08 s; the card grows 4 %. Leaving, it fades in 0.10 s as it shrinks to 0.95. A pad's focus wears the
  same look (no separate ring). No ink on hover (your 11-04 rule); the press keeps its left-end splat.
- **What stays upright:** the title, subtitle and chips are live text on top of the look, so they stay crisp and level
  (as GameLoadout's gun picture and name do). SEARCHING's lime ring steps aside while the outline shows.
- **In Roblox:** one **Selected picture per card** (the leaning card with its white outline, exported at 2×), like your
  Inventory's Selected pictures, plus one for the squares. Draw them in Figma as "(Hover / Selected)" copies of the three
  cards (owed with the other Figma edits), or I make them from the measured lean.
- **Replaced** (kept one switch away, `HoverStyle = "Lift"`): the first round's lift (8 px, ×1.035, a deeper shadow), the
  hover shine (E3), the turning rays (E5), the moving art (D8) and the pad ring (M9).

## 6. Scaling: PC, console, tablet and phone

**Board rule:** the Board is the 1920 × 1080 design, AnchorPoint 0.5, 0.5, centred, `UIScale = min(W / 1920, H / 1080)`.
The backdrop always fills the whole screen behind it. Touch screens scale the **content block** (header + cards +
squares: 1212 × 536 design px) instead of the whole board, so the cards fill the screen. Your UI Scale setting
(0.8–1.2) multiplies the result (`UiScaleSelf = true`, as the lobby does).

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | board at 100 %, centred | — |
| PC 21:9 / 32:9 | board centred | the backdrop fills the sides; nothing else moves |
| PC 4:3 / 5:4 | board fits the width | everything shrinks with the board (mouse) |
| Console / TV | board ×0.9 (title-safe) × 1.12 (your lobby D14) | subtitles ×1.2; your white outline marks the focus; no pad glyphs |
| Tablet (touch, ≥ 500 pt tall) | content ×1.43 of the board scale (≤ 90 % width), centred | subtitles ×1.25 (≈ 14 pt); ✕ 64 px top-right; press on touch-down |
| Phone (touch, < 500 pt tall, the lobby's PhoneHeight 500) | content ×1.63 of the board scale, under a 70 px ✕ row, 27 px above the home indicator | titles 17 pt (CTF 21 pt), header ×1.15 = 14 pt, squares 56 pt, ✕ 46 pt; subtitles hidden (the phone rule from Settings) |

**Gamepad graph:** your white outline (D23) opens on the mode you're searching, else the last one you queued, else
Team Deathmatch (G7).
◀ ▶ move between the cards; ▼ from any card goes to the squares (you first); ◀ ▶ between the squares; ▲ from the squares
returns to the card you left. **A** = pick (card) / open your Party screen (square); **X** = stop the search; **B** =
close. No glyphs on screen (your D14). Keys on a keyboard: Enter = pick the focused card, C = stop, Backspace = close.
The screen's own keys go in a CAS action at priority 3000 (as `GamemodesMinimalKeys` today), under the lobby's 3050.

**Touch:** whole cards are the hit areas (231 × 124 pt on a phone), the squares 56 pt, the ✕ 46 pt; a press starts on
touch-down; there is no hover; a tap on the empty backdrop does nothing (only a mouse click closes, D3).

## 7. Building it (when you say go)

1. **Before anything:** Studio has to be reachable again (closed since 14:59Z; a firewall blocks roblox.com), and the
   audit's round-4 batches that touch GamemodesController, GamemodesMinimal, MatchmakingController, MatchingBar,
   PartyScreen and PartyToast go first (they're checksum-gated: coordinate with that session, `reference/audit_cleanup`).
   Re-check the templates with `inspect_instance` (the map is from the 11-12 copy).
2. **Figma.** Sign in the Figma connector. Make the three frame edits under "★ picks applied" (D1 backdrop, D2 edge,
   D6 copy), then import with `figma-roblox-ui-import --board` into `Drafts.GamemodesScreen_Selector` (reusing the
   10-19 uploads where the art is the same).
3. **Binder.** Keep the ScreenGui name `GamemodesScreen` (Keys, ScreenPolicy 45, LobbyFlow, the 27-screen specs and
   TeleportScreen stay). A new `GamemodesController.GamemodesSelector` binder, picked by gui `Version =
   "GamemodeSelector"` in the controller's dispatcher, with today's binder contract (`bind(gui, actions)`, `SetSearching`,
   `PlayEntrance`, `GetDefault`, `Press`, `Step`, `Reset`, `StayOpen = true` …). Today's template (with its Minimal frame
   and the InkShot board) is parked in Drafts as the rollback.
4. **Motion.** `Client.UI.GamemodesMotion` (§5 as data) with the switches as gui attributes: `Backdrop` ("Purple" /
   "Figma" / "Dim"), `HoverStyle` ("Outline" / "Lift"), `OpenShine`, `ClickSplat`, `FlyIn`, `SearchChip`, `CloseX`
   ("Touch" / "All" / "None"), `Copy` ("Fixed" / "Figma"), `OpenWipe` (D21).
5. **Small client work (🆕):** SEARCHING / MATCH FOUND on the cards; the fly-in clone handed to the Matching Bar; a
   second `PartyRow` for this screen; the leader-only bubble on a card; navigation for 3 cards + squares; the tablet /
   phone layouts and the ✕; Party's Back returning to the selector (D22, a LobbyFlow change).
6. **New systems (🔧):** none for the ★ plan. Live "N playing" counts (D11) would need one.
7. **Go live** with `roblox-ui-go-live`: swap.lua / rollback.lua; the specs: `GamemodesScreen.spec` rewritten for Version
   "GamemodeSelector" (today it skips unless the gui says "InkShotGamemodes"), `GamemodesMinimal.spec` pointed at the
   parked Drafts copy, plus layout and motion specs; a live playtest (PLAY → open → each card's search, stop, switch,
   Match found; Backspace / B / ✕ close; "+" → Party → Back).
8. **Checks:** the importer's 11 screen sizes; Studio's device emulation (phone, tablet); gamepad through the binder's
   own SetDevice / Select (Studio's virtual pad doesn't reach the game's bindings); your Player with Reduce Motion on
   (must change nothing); a 2-account party test (owed since 11-08).

## 8. Decisions (★ = chosen on 2026-11-13 at your request; the videos show them)

| # | Question | ★ Chosen | Other options (one switch away) |
|---|---|---|---|
| D1 | Backdrop | ★ **The purple INSPECT style you asked for this morning**: #382970 → #251A4B → #140F2D, a warm #43253C glow behind the cards, two lighter #372F52 splats in the bottom corners (it also matches your RIVALS recording's dark purple) | B: your frame as drawn: black 80 % over the baseplate picture (`page/stills/figma.jpg`) · C: black 80 % over the live lobby, blurred (`dim.jpg`) |
| D2 | The frame's rounded #BFBFBF edge | ★ Off: the backdrop runs edge to edge (as your Update List's background, 11-11) | Keep it as a window border (`figma.jpg`) |
| D3 | How to leave (your frame has no BACK; Esc is Roblox's menu) | ★ Backspace / pad B (as today), a mouse click on the empty backdrop, and a ✕ on touch screens only | B: your red BACK bar from the other screens on every device · C: keys only (touch would have no way out) |
| D4 | What a card press does | ★ Starts that search on the card and stays open (your 10-29 G4); Match found closes it 1.2 s later (G5) into the Matching Bar | Close straight back to the lobby where the Matching Bar shows it (the 10-20 InkShot way, `BackAfterQueue`) · a mode page first (D20) |
| D5 | Duels 1v1–4v4 and Ranked (not in your new frame) | ★ Off this screen; their queues stay in the code (admin / DevBridge) | A second row with the Duels cards · a small "MORE MODES" link |
| D6 | Copy (§3 table) | ★ Fix both subtitles ("Steal the enemy flag to score!", "…the most points wins!"); your headshot replaces the sample picture | Keep the frame's copy (`Copy = "Figma"`) |
| D7 | Capture the Flag's title is ~25 % bigger than the other two | ★ Keep it as you drew it | Match all three to Team Deathmatch's size |
| D8 | Each card's own art moving on hover | Moot since 11-13: replaced by your white outline (D23) | `HoverStyle = "Lift"` brings it back |
| D9 | The press splat | ★ At the card's LEFT end, in its own colour, behind the cards (your 11-04 rule) | Centred · none |
| D10 | The searched card flies into the Matching Bar when the screen closes | ★ On (0.30 s); it puts the mode's picture where D26's grey card is | Off: the bar just lands |
| D11 | Live "N playing" on the cards (not in your frame) | ★ Not now: your frame has no slot for it | A small count under ARCADE (needs a per-mode count feed: 🔧) |
| D12 | The party squares | ★ Mirror the lobby row: heads + "+" while there's room, your crown when 2+, both squares open your Party screen | Exactly the two squares as drawn |
| D13 | How a search shows on the card | ★ SEARCHING with the clock (m:ss) in ARCADE's place + a still lime ring; MATCH FOUND! when found | Chip only, no ring · the clock alone |
| D14 | Phone layout | ★ Content ×1.63 under a ✕ row, subtitles hidden | Board-scaled like PC (titles 10 pt) · subtitles on two lines |
| D15 | Console | ★ 90 % title-safe ×1.12, focus ring, no glyphs (your D14) | Glyph hints (A Play, X Stop, B Back) |
| D16 | Where the pad ring starts | ★ Your search, else the last mode you queued, else Team Deathmatch (your G7) | Always Capture the Flag (the first card) |
| D17 | Capture the Flag's picture is Gun Game's guns | ★ Keep it for now (your frame); a flag picture in a later art pass | Swap it now |
| D18 | The rays | Moot since 11-13: they don't turn with the white outline (D23) | `HoverStyle = "Lift"` |
| D19 | The open shine (E4) | ★ On, once per open | Off |
| D20 | The full-screen TDM / FFA frames from this morning | **Settled 11-13 (your answer):** "It should just be 1. Capture the Flag 2. Team Deathmatch 3. Free For All. When a player clicks on this then they'll queue up for a match": no mode pages; a click queues at once (D4) | — |
| D21 | The SPAWN wipe on open | ★ On (every Final screen since 11-06 opens with it; the selector isn't a Minimal frame) | Off, like today's Minimal list (your 10-29 D2) |
| D22 | Back from the Party screen (opened with "+") | ★ Returns to the selector | Lands on the lobby, as today |
| D23 | The selection (hover / focus) look | **Your call, 11-13:** your white-outline Selected look from the weapon swap, Inventory and GameLoadout (§5b) | The first round's lift + shine + moving art (`HoverStyle = "Lift"`) |

## 9. Files

| Path | What |
|---|---|
| `source/figma/` | your 12:40 screenshot, its board resampled to 1920 × 1080, this morning's two screenshots |
| `source/motion_reference.mov`, `source/frames/` | your 10-15 RIVALS mode-screen recording and its sheets |
| `code_map/CODE_MAP.md` | the read-only map of today's Gamemodes code (sources, checksums, line numbers) |
| `preview/gamemode.js`, `gamemode.css` | the engine: `GS.build` (cards, header, squares, backdrop, M1–M11, E1–E9), `GS.layout` (§6), `GS.wipe`, `GS.scene` |
| `preview/pu.js`, `pu_lobby.js`, `pu.css` | today's lobby (PLAY, party row, Matching Bar), copied from the Update List plan (the bar's clock can start from the search start) |
| `preview/demos.js`, `record.html` | the videos and stills |
| `preview/art/` | `cards/` (the 10-19 card art), `party/`, `lobby/`, `ink/` (the game's splats), `bg/` (the baseplate) |
| `kit/`, `tools/render_videos.sh` | the preview kit and the renderer |
| `videos/` | the seven videos + posters |
| `videos/v1_lift_hover/`, `page/stills_before_outline/`, `preview/gamemode_v1_lift_hover.js` | the first round's hover (lift, shine, turning rays, moving art), archived 11-13 when your white outline replaced it |
| `page/index.html` (built by `page/build.py` from this file), `page/stills/`, `page/img/` | the plan page |
| `checks/` | Figma vs preview, frame sheets, render logs |

Recorder ports: **9203** (videos) / **9204** (stills, page checks).
