# SELECT A MODE in Roblox: look, motion and scaling plan

2026-11-17 · **BUILT + LIVE in WIP 2026-11-17** (your words: "Import this plan into Studio … remove the current Select a Mode frame and replace it with the new one"): `StarterGui.UI.GamemodesScreen` is this frame (Version "SelectAMode"), the old picker is parked as `Drafts.GamemodesScreen_Selector`; not published. Record: `build/README.md`. **★ picks applied 2026-11-17** (your words: "Add the
★ picks"): every D1–D20 recommendation is now the choice, and your Figma frame holds the ones that change it (see "★ picks
applied" below).

Your words: "Now look at the Weapons Frame and Create a detailed plan using the plan Skill, make sure to include videos of
how it'll look within game 1. Make sure everything is scaled Correctly for Mobile, Console, and PC 2. Make sure all the
buttons are tweened, animated, and added effects", with a screenshot of **SELECT A MODE** ("See image of what this frame
looks like"). The WEAPONS frame already has its plan from this morning
(https://claude.ai/artifact/AbbWbB2NKLSGksLe4LJCKm, `reference/weapon_loadout_plan/`), and the screenshot is SELECT A MODE,
so this plan is for SELECT A MODE. Say so if you meant something else.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → page **NewInkShot** `2214:918`):
- GROUP **"Teleporting"** `2242:3129` = the SELECT A MODE screen (your copy of the 11-16 board, its cards restyled 11-16 to
  your Pick A Map card looks):
  - `Background` `2242:3130` (preview only: the baseplate picture with the frame's #BFBFBF 10 px edge, radius 50);
  - `Group 552` `2242:3131`: `Square Overlay (ui-resources)` `2242:3132`, `Mode Cards` `2242:3135` (`Card · 1v1 (regular ·
    Common)` `2242:3136`, `Card · 2v2 (regular · Rare)` `2242:3161`, `Card · 4v4 (selected · Legendary)` `2242:3186`),
    `Close Button` `2242:3198`, `AudioCategory` `2242:3218` (you) and `AudioCategory` `2242:3221` (+);
  - `Title` `2242:3215` (SELECT A MODE, Luckiest Guy 67.9) and `Title Underline` `2242:3216`.
- **Board clip added 2026-11-17** (your words: "Add the board clip"): your square overlay now sits in `Board Clip` `2255:3`
  (a 1920 × 1080 mask `2255:2` under it, inside `Group 552`), so the whole group is exactly **1920 × 1080**, as the
  importer's `--board` needs (it measured 2680 × 2127 before). Nothing visible changed (mean difference 0.002 / 255).

**What it replaces:** the live mode picker, `StarterGui.UI.GamemodesScreen` with Version "GamemodeSelector" (built from
its plan on 11-13, `reference/gamemode_selector/`). This plan keeps that screen's behaviour (search on the card, the
Matching Bar, the party, the keys) and gives it your new look. The GamemodeSelector stays as the rollback.

**Motion reference:** no recording came with this request, so the pace is the menu pace measured from your Mamba
recording (FinalSettings, 11-02), the same pace as WEAPONS this morning (§1).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your frame's own art, Roblox's Luckiest Guy and
the game's lobby; they show every ★ choice):

| Video | What it shows |
|---|---|
| `tour.mp4` (18 s) | Lobby → PLAY → your SPAWN wipe → the open → hover every card (your Selected plate) → the party + → your X → close → PLAY again → pick Team Deathmatch: SEARCHING on the card → MATCH FOUND! → it closes and the card flies into the Matching Bar |
| `tour_halfspeed.mp4` (36 s) | The same at half speed, to read every tween |
| `cards.mp4` (14 s) | Close-up (×1.35): the Selected plate on each card, presses, then a search already running: stop it, start another |
| `party.mp4` (9 s) | "+" (hover, press), then three friends stack in above you, your crown pops on, the "+" hides at 4 |
| `console.mp4` (16.5 s) | TV layout: the white outline marks the focus (Team Deathmatch first), ◀ ▶ cards, ▲ your X, ◀ the party column, B closes, A picks, Match found closes it into the bar |
| `phone.mp4` (12.8 s) | Phone 19.5:9: your party column on the left, the cards beside it, the X, press on touch-down, pick, Match found |
| `scaling.mp4` (15 s) | The same open on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use.

**Check against your frame:** the preview drawn with your frame's own copy, art and selected card (`check_figma` still)
against the frame exported from Figma without its background: the title, the three labels and the X land within 1 px;
mean difference **2.66 / 255** (`checks/figma_vs_preview_v1.jpg`).

## ★ picks applied (2026-11-17, your words: "Add the ★ picks")

Every ★ in §8 is now the choice. The videos already showed every ★, so they keep their content (not re-rendered; `videos/` is
the first and current set). What changed is your Figma frame (NewInkShot › Teleporting `2242:3129`, your layer names kept, my
placeholder layers renamed to what they now hold, the group's size unchanged):

| Part | In your frame now | Decisions | Layers |
|---|---|---|---|
| The names | CAPTURE / THE FLAG · TEAM / DEATHMATCH · FREE / FOR ALL, Luckiest Guy 56 px on two lines (61 px apart), centred on each card, your shadow kept | D2, D3 | `Mode Label` `2242:3160`, `2242:3185`, `2242:3197` |
| The pictures | each mode's map from the game: Tidewater close-up (CTF), Tidewater (TDM), Testing Map (FFA) | D4 | `Key Art (… · game capture)` `2242:3151`, `2242:3176`, `2242:3191` |
| Both looks on every card | a hidden `Selected (hover / focus · hidden)` copy of your tilted plate on Card · 1v1 and Card · 2v2 (with their own pictures), and a hidden `Regular (rest · hidden)` plate on Card · 4v4; your 4v4 still shows the Selected plate, as the sample of the hover look | D5 | `2254:12`, `2254:23` · `2254:47` |
| The search pieces | hidden on every card, with the names the binder looks for: `SearchGlow` (the lime ring, 4 px + glow, 7 px outside the plate), `SearchChip` { Pill, Label "SEARCHING", Clock "0:12" }, `FoundChip` { Pill, Label "MATCH FOUND!" } | D11 | e.g. `2254:48`, `2254:52`, `2254:55` (CTF) |
| What's behind | `World (preview only · D6: the lobby, blurred)` `2254:72` above your Background (kept, untouched): the game's lobby, blurred, under your square overlay, inside the frame's rounded #BFBFBF edge | D6 | `2254:72` |

Unchanged on purpose: your title, underline, X, party squares (the `image 2` sample stays as the headshot's placeholder; the
game draws your headshot), the square overlay, and your 4v4's visible Selected plate. Everything else in §8 is behaviour,
so it lives in the build (§7), not in the frame.

**Check:** your frame exported from Figma with the picks (`work/figma_picks.png`) against the preview's `still_figma_picks`
(the same state): the title, the three names and the X land within 1 px; mean difference **1.92 / 255** over the cards and
4.12 / 255 over the whole board (the blurred lobby is blurred a little differently). Side by side:
`page/stills/figma_picks_vs_preview.jpg`.

## 1. The pace (no recording this time: the measured menu pace)

Your Mamba recording (2936 × 1834 at 60 fps, 11.25 s), measured frame by frame for FinalSettings on 11-02 and reused by
Missions, Shop, Inventory, FinalWeapons and this morning's WEAPONS:

| Moment | What happens | Measured |
|---|---|---|
| A screen of cards arrives | content swaps in 1–2 frames; cards fade in one by one with a small rise | 33–66 ms apart, ≈ 150 ms each |
| A menu opens | tabs slide in; the panel fades up; rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | it grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close | the menu fades out | ≈ 100–150 ms |

It never bounces whole panels, never loops, never moves on its own. Your 10-15 RIVALS mode-screen recording (the one the
GamemodeSelector plan checked) says the same: nothing moves at rest. **Pace rule (D18):** every control tween ≤ 0.3 s;
the whole open takes **0.62 s** after the SPAWN wipe reveals the screen (the shine that follows is an effect); a close
takes **0.30 s** (0.42 s when the card flies into the Matching Bar). Small pops use Back Out (the X, the Selected plate,
the pills, the squares); whole cards never bounce.

## 2. Your earlier picks this plan keeps

- **10-13, sped up 11-06:** opening a menu plays your SPAWN splat wipe (`UiScreens.OpenWipe`, Speed 3, Hold 0.1, ≈ 0.8 s);
  closing never wipes.
- **10-12:** Reduce Motion is ignored game-wide, so every motion here plays in your Player too.
- **10-20 / 10-21 / 11-07 matchmaking:** Capture the Flag / Team Deathmatch / Free For All queue `QuickCaptureTheFlag` /
  `QuickTeamDeathmatch` / `QuickFreeForAll` (up to 4 humans + bots, party ≤ 4); the arcade cards don't wait.
- **10-29 Lobby Minimal (carried by the live selector):** **G4** the screen stays open after a pick and shows the search
  in place; **G5** it closes 1.2 s after Match found; **G6** the Matching Bar stays hidden under it while it's open; **G7**
  the pad starts on the mode you're searching, else the last one you queued, else Team Deathmatch; **G16** Enter / A play,
  C / pad X stop.
- **11-02 / 11-08:** the squares next to PLAY are the party only; members show as heads.
- **11-02 lobby D14:** console / TV = 90 % title-safe, ×1.12, no pad glyphs.
- **11-04:** what can't be used is hidden, not greyed (the "+" hides when the party is full).
- **11-06 PLAY:** hover keeps the frame's colours: motion, never recolours.
- **11-13, the live selector's picks kept here:** D3 Backspace / pad B / a mouse click on the empty backdrop close it;
  D4 a press starts the search on the card; D10 the searched card flies into the Matching Bar; D12 the party squares
  mirror the lobby row; D13 SEARCHING with its clock + a still lime ring; D16 where the pad starts; D19 one shine across
  the row when the open ends; D21 the SPAWN wipe; D22 Back from the Party screen returns here; **D23 your white-outline
  Selected look on hover and pad focus** (here: your tilted Selected plate).
- **11-13 D5:** Duels (1v1–4v4) and Ranked stay off the mode picker; their queues stay in the code.
- **11-13 round 3:** "It should just be 1. Capture the Flag 2. Team Deathmatch 3. Free For All. When a player clicks on
  this then they'll queue up for a match." (D2)
- **11-16 (this frame):** your cards became the Pick A Map looks, "1 selected and 2 regular", each kept at 393.6 × 536.2;
  and **"Keep them centred"** for the labels (D3).
- **11-17 (WEAPONS, the other NewInkShot screen):** "Remove the ink splats within the plan" (D8), and the lobby blurred
  behind the screen (its D19; here with your square overlay instead of a scrim, D6).

**Reversals, each behind a switch** (only where your new frame differs from the live selector):

| Live selector (11-13) | This plan | Why | Switch to go back |
|---|---|---|---|
| D1 the purple INSPECT backdrop | the lobby blurred + your white square overlay | your new frame draws the squares over the game, as the reference you recreated | `Backdrop = "Purple"` |
| D9 a splat at the card's left end on a press | no ink: the press squash carries it | your 11-17 "Remove the ink splats" on the other NewInkShot screen | `ClickSplat = true` |
| D3 a ✕ on touch screens only | your red X on every device (B / Backspace still work) | your frame draws the X | `CloseX = "Touch"` |
| D14 phone: content ×1.63 under a ✕ row, subtitles hidden | phone: your party column on the left, the content ×1.5 beside it | your frame puts the party at the bottom-left; there are no subtitles now | — (layout) |
| the ARCADE chip, subtitles, header stars | gone | your new frame has none | — |

## 3. How it will look in Roblox

- **Text.** Luckiest Guy is a Roblox font (`Enum.Font.LuckiestGuy`), so your title and labels import 1 : 1: the title at
  68 px, the mode names at 56 px on two lines (D3), the pills at 27 px. Your soft text shadows (Figma: 3 / 4 px, radius 4,
  70 %; the title 85 %) become hard Shadow labels 3 / 4 px lower (Roblox can't blur text). Text stays live, so the clock
  counts and names can change.
- **The plates are pictures.** Roblox clips only to rectangles, so each look is a picture with the card's art baked where
  the shape isn't a rectangle:
  - **regular plate:** your navy plate with its two cut corners and the dark inner plate, as a 9-slice frame (the cuts sit
    in the slice corners) drawn **over** the card's art; the art sits in a plain rectangular clip under it, so the corners
    cover the picture's corners;
  - **Selected plate:** one picture per card (the tilted plate, your 7.26 px white outline, the card's picture, shade and
    checker inside the tilt), exported from Figma at 2×; owed in Figma as "(Hover / Selected)" copies of Card · 1v1 and
    Card · 2v2 (your Card · 4v4 already is one), §7.
- **Inside the regular plate** (live parts, so a later art pass is a picture swap): the map picture (ScaleType Crop), your
  ui-resources checker (13 %, a 264 px square at the top-left and a mirrored one at the right), the shade (a black Frame
  with a UIGradient: transparency 1 at the top → 0 at 87 %, your Figma stops), the open shine (a white gradient bar).
- **The backdrop.** The lobby behind is blurred with the live selector's own `Lighting.BlurEffect` "GamemodesBlur"
  (made today by its "Dim" backdrop), Size 12, without Dim's 80 % black: it blurs the 3-D world only, never the UI. Your square overlay is one full-screen picture (exported from
  your frame: the white squares fading to the top-right), ScaleType Crop so it always fills the screen, with a UIGradient
  that sweeps it in (E3). A rotated tiled picture would need a CanvasGroup to clip (Roblox doesn't clip rotated
  children), so the baked picture is lighter.
- **The X** is your red picture (rim + face + X) as one ImageButton. **The party squares** are your two `AudioCategory`
  panels (#1A1A1A, the grey gradient edge, the soft shadow) as 9-slice pictures with live headshots.

```
StarterGui.UI.GamemodesScreen (the same ScreenGui: Keys, ScreenPolicy 45, LobbyFlow and the screen specs stay)
│   gui Version "SelectAMode", ShowsSearch true, UiScaleSelf true, IgnoreGuiInset true, ScreenInsets DeviceSafeInsets
├ Backdrop (Frame, the whole screen, never Active)           + Lighting.BlurEffect "GamemodesBlur" (E2)
│   └ Squares (ImageLabel: your overlay, ScaleType Crop, UIGradient for the sweep, E3)
├ Content (Frame 1920 × 1080 design px, AnchorPoint 0.5 / 0.5, UIScale = §6)
│   ├ Title { Shadow, Text } · Underline (ImageLabel, your white 30 % wedge)
│   ├ Cards
│   │   ├ CaptureTheFlagCard (ImageButton; ModeId "CaptureTheFlag", QueueId "QuickCaptureTheFlag")
│   │   │   ├ Body (CanvasGroup: the art) { Picture, Checker, CheckerFlip, Shade, Shine }
│   │   │   ├ Plate (ImageLabel 9-slice: your regular plate, over the art)
│   │   │   ├ Selected (ImageLabel: this card's tilted plate with the white outline, hidden at rest; M2)
│   │   │   ├ SearchGlow (ImageLabel: the lime ring, E9)
│   │   │   └ Text { Label { Shadow, Text }, SearchChip { Label, Clock }, FoundChip }  (upright, on top of either plate)
│   │   ├ TeamDeathmatchCard   (the same parts)
│   │   └ FreeForAllCard       (the same parts)
│   └ CloseX (ImageButton: your red X)
└ Party (Frame, its own UIScale, anchored bottom-left in the safe area: §6; exactly one `Party`)
    { Me { Selected, Panel, Headshot, PartyCrown }, InviteBtn { Selected, Panel, Plus } }
    + PartyRow's clones PartyMember2–4 { Selected, Panel, Headshot, PartyHit }, placed in the column by the binder
```

**Copy and art fixes** (the frame's copy and art are the other game's):

| In your frame | Becomes | Why |
|---|---|---|
| 1v1 · 2v2 · 4v4 | CAPTURE / THE FLAG · TEAM / DEATHMATCH · FREE / FOR ALL (two lines, centred) | your three modes (11-13, D2); centred as you asked on 11-16 (D3) |
| the same key art on all three cards (another game's) | each mode's map picture from the game: Tidewater close-up (CTF), Tidewater (TDM), Testing Map (FFA) | D4: the game's own pictures until an art pass; your Pick A Map board uses the same captures |
| `image 2` (a sample picture) | your headshot (`rbxthumb` AvatarHeadShot 150) | as the live selector (11-13 D6) |
| Card · 4v4 drawn selected | no card is selected at rest with a mouse; the Selected plate shows on hover and on the pad's focus | D5 (your 11-13 D23 rule) |

## 4. Every element, mapped to the game

✅ live · 🆕 small client work · 🔧 a new system. From `code_map/CODE_MAP.md` (read-only, local copies of the place).

| Element | What it uses in the game | Values | Status |
|---|---|---|---|
| Opening | PLAY (the lobby's `SpawnAction = "Matchmaking"`), F / pad X, the GAMEMODES tab → `LobbyFlow.open` → `UiScreens:Show("GamemodesScreen")`; a party member's PLAY shows "Your party leader starts the match" and nothing opens | DisplayOrder 45, Menu layer (the lobby HUD hides, the cursor frees), Pop In 0.24 / Out 0.16 s; OpenWipe Speed 3, Hold 0.1 (≈ 0.8 s) | ✅ |
| Which look | `GamemodesController`'s dispatcher: gui Version → binder (Version "GamemodeSelector" today) | — | ✅ · 🆕 one line for "SelectAMode" |
| Title + underline | static | SELECT A MODE | 🆕 new template parts |
| Capture the Flag | `QuickCaptureTheFlag` → `MatchmakingController:Join` | 4v4, 8 seats, ≤ 4 humans + bots, party ≤ 4, no wait (an open match of the mode, else a new one at once), Tidewater | ✅ queue · 🆕 card |
| Team Deathmatch | `QuickTeamDeathmatch` | the same, Tidewater | ✅ · 🆕 |
| Free For All | `QuickFreeForAll` | no teams, 8 seats, party ≤ 4, Testing Map | ✅ · 🆕 |
| Card pictures (D4) | the game's map captures (the ones your Pick A Map board uses) | 3 pictures | ✅ pictures · 🆕 on the cards |
| Selected plate (D5) | one picture per card, shown on hover / focus | — | 🆕 (Figma copies owed, §7) |
| SEARCHING / MATCH FOUND! | `GetState()` + `StateChanged` → the binder's `SetMatchmaking` (4 Hz); m:ss from the server's start time | Requesting … Teleporting | ✅ data · 🆕 the pills (the live chips, restyled) |
| Lime ring | the live `SearchGlow` (card + 6 px, 3 px #B2F02C) | — | ✅ · 🆕 its shape follows the plate |
| Stop / switch | `:Leave()` (the searched card again, C / pad X); another card re-queues | joins 0.6 s apart | ✅ |
| Close after Match found | `FoundHold` 1.2 s → `HandleBack` → the fly-in (`SelectorFly`: a copy at DisplayOrder 55; gui `Leaving` lands the bar at 0.04 s) | 1.2 s | ✅ |
| Leader-only | `PartyController:LeaderStartsMatch` → the bubble "Your party leader starts the match", no queue (the server refuses anyway) | holds 1.35 s | ✅ |
| Your square | `Party.Me` + `Headshot` (rbxthumb AvatarHeadShot 150) | 125 px here | ✅ · 🆕 size and place |
| Friends' squares | `PartyRow` clones `Me` as `PartyMember2..4` (Headshot + PartyHit) | 0–3 | ✅ API · 🆕 the column (PartyRow lays heads out in a row only, so the binder re-places them, D12) |
| "+" | `PartyController:Open()` → your Party screen; hidden at 4 / 4 | — | ✅ |
| Crown | PartyRow's `PartyCrown` on the leader once the party has 2+ | — | ✅ |
| Back from Party | `LobbyFlow.PartyOverGamemodes` (the live selector's D22) | — | ✅ |
| Your X | the live `CloseX` ImageButton, switch `CloseX` ("Touch" today / "All" / "None") | Touch | ✅ · 🆕 "All", your picture, Selectable on a pad |
| Backspace / pad B | CAS "Inkwave.Lobby" (3050) → `HandleBack` | — | ✅ |
| Backdrop click | a mouse click outside the content closes; a tap does nothing | — | ✅ |
| The blur (E2) | `Lighting.BlurEffect` "GamemodesBlur" (made today by the live `Backdrop = "Dim"`) | Size 12 | ✅ |
| Square overlay (E3) | none today ("Dim" is a fixed 80 % black) | — | 🆕 one picture + a UIGradient, `Backdrop = "Squares"` |
| Device layouts | `Layout.detect` (touch < 500 pt tall = phone, TenFoot = console), Board fit min(W / 1920, H / 1080) | — | ✅ rules · 🆕 `SelectModeLayout` (tall cards, title, party column) |
| UI Scale setting | gui `UiScaleSelf = true`; the binder applies 0.8–1.2 itself | 1 | ✅ |
| Motion | `GamemodesMotion`'s engine (Step clock, no TweenService; `Motion.T.<Moment>.<Part>`) | — | ✅ engine · 🆕 `SelectModeMotion` (this plan's table) |
| Duels (D2 B only) | `Duels1v1` / `Duels2v2` / `Duels4v4`: 2 / 4 / 8 seats, party ≤ 1 / 2 / 4, wait 12 s for a real player then bots, round-based (first to 3), the Starter maps | — | ✅ queues · 🆕 cards (no live button joins them today) |

## 5. Motion: every tween

**Pace rule (D18):** every control ≤ 0.3 s; the open 0.62 s after the wipe's reveal; the close 0.30 s (0.42 s with the
fly-in). "+0.10" is a delay from the reveal.

| # | Moment | What moves | TweenInfo (time, style, direction, delay) |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | the lobby blurs under the wipe's cover (E2) · the lobby HUD hides | GamemodesBlur Size 0 → 12, 0.22 Quad Out · at once |
| | | your squares sweep in from the bottom-left (E3) | UIGradient Offset, 0.36 Cubic Out |
| | | title: Y −14 → 0 + fade | 0.15 Cubic Out, +0.05 |
| | | underline: grows from its centre (width ×0.6 → 1) + fade | 0.18 Cubic Out, +0.08 |
| | | the X: UIScale 0.6 → 1 + fade 0.12 | 0.18 Back Out, +0.10 |
| | | cards rise: Y +40 → 0, UIScale 0.94 → 1, fade 0.16 | 0.26 Cubic Out; CTF +0.10, TDM +0.16, FFA +0.22 |
| | | each card's picture settles: UIScale 1.08 → 1 (E10) | 0.40 Cubic Out, with its card |
| | | names stamp: UIScale 1.18 → 1 + fade 0.12 | 0.18 Quad Out, +0.12 after its card |
| | | the searched card's SEARCHING pill pops (if a search runs) | 0.20 Back Out, +0.20 after its card |
| | | party squares rise: Y +24 → 0 + fade 0.15, you first | 0.22 Cubic Out, +0.34, 50 ms apart |
| | | E4: one shine across the row | 0.48 Quad Out per card, +0.56, 80 ms apart |
| **M2** | **Hover / pad focus on a card** | your Selected plate pops over the card: UIScale 0.85 → 1 + fade in; the regular plate fades under it; the card grows 4 %; the name stays upright on top | 0.22 Back Out (Roblox's) · 0.08 Quad Out · plate 0.08 (+0.04) · 0.10 Quad Out |
| | Leave | the Selected plate fades as it shrinks to 0.95; the regular plate comes back; the card returns to 1 | 0.10 Quad Out · 0.10 Quad In · 0.08 · 0.10 Quad Out |
| **M3** | **Press** (mouse down, touch down, pad A, Enter) | UIScale ×0.96 → ×1.05 → ×1; no ink (D8) | 0.06 Quad Out → 0.10 Quad Out → 0.10 Quad Out |
| **M4** | **Pick** (0.12 s after the press) | the search starts ON the card (your G4: the screen stays open): SEARCHING m:ss pops at the card's bottom + the lime ring (E9) | pill 0.20 Back Out; ring 0.16 Quad Out |
| **M5** | **Match found** | SEARCHING → MATCH FOUND!; the card bumps 1.06 → 1; 1.2 s later (G5) the close with E7 | 0.12 Quad In out · 0.22 Back Out in (+0.12) · 0.10 + 0.16 Quad Out |
| **M6** | **Stop / switch** | the searched card again (or C / pad X): the pill pops out, the ring fades · another card: the search moves there | 0.12 Quad In · 0.12 · then M4 on the new card |
| **M7** | **Close** (your X, Backspace, pad B, a mouse click on the empty backdrop, 1.2 s after Match found) | no search: cards drop 24 px + fade, right to left · title, underline, X, party fade · the squares and the blur go · lobby HUD back | 0.14 Quad In, 30 ms apart · 0.14 (+0.04) · 0.18 Quad In (+0.10) · +0.18 |
| | | with a search running or found: E7 the searched card flies into the Matching Bar's card while the bar lands (+0.04); the other cards drop 30 px + fade | 0.30 Cubic In (fades over its last 0.08 s) · 0.16 Quad In, 30 ms apart |
| **M8** | **Your X** | hover grows it 8 %; a press squashes it 0.9 → 1, then M7 | 0.10 Quad Out · 0.06 Quad Out → 0.12 Quad Out |
| **M9** | **Party squares** | hover / focus: the square's white outline (the same lean) pops up, the square grows 4 %; "+" turns a quarter | M2's numbers · 0.20 Back Out |
| | | press: 0.92 → 1.05 → 1, then your Party screen opens (Back returns here, D22) | 0.06 / 0.10 / 0.10 Quad Out |
| **M10** | **A friend joins** | their square pops in where "+" was; "+" moves up a slot (hides at 4); your crown pops on | 0.28 Back Out · 0.20 Cubic Out (0.16 Cubic In) · 0.25 Back Out |
| **M11** | **Pad focus** | no separate ring: the focused card, square or X wears its hover look (M2 / M9 / M8); moving leaves one (0.10 s) and pops the next (0.22 s) | M2's numbers |
| **M12** | **A party member presses a card** | the press, then the leader-only bubble above the card ("Your party leader starts the match", the PLAY bubble's look) | 0.18 Back Out in, holds 1.35 s, 0.15 out (not in a video) |

**The Luau shape:** a `SelectModeMotion` module holds this table as data in `GamemodesMotion`'s shape
(`Motion.T.<Moment>.<Part> = { T, S, D, Delay?, From?, To?, Stagger? }`) and reuses its engine: a Step-driven clock, no
TweenService, so specs and frozen captures are exact. "RobloxBack" is Back Out with Roblox's 1.70158 overshoot.

```lua
-- Client.Controllers.GamemodesController.SelectModeMotion (data only; numbers = PLAN §5)
local T = {}
T.Open = {
  Blur    = { T = 0.22, S = "Quad",  D = "Out", To = 12 },                        -- GamemodesBlur, under the wipe
  Squares = { T = 0.36, S = "Cubic", D = "Out" },                                 -- the overlay's UIGradient sweep
  Title   = { T = 0.15, S = "Cubic", D = "Out", Delay = 0.05, From = { Y = -14 } },
  Under   = { T = 0.18, S = "Cubic", D = "Out", Delay = 0.08, From = { WidthScale = 0.6 } },
  CloseX  = { T = 0.18, S = "Back",  D = "Out", Delay = 0.10, From = { Scale = 0.6 } },
  Card    = { T = 0.26, S = "Cubic", D = "Out", Delay = 0.10, Stagger = 0.06, From = { Y = 40, Scale = 0.94 } },
  Picture = { T = 0.40, S = "Cubic", D = "Out", From = { Scale = 1.08 } },
  Label   = { T = 0.18, S = "Quad",  D = "Out", Delay = 0.12, From = { Scale = 1.18 } },
  Square  = { T = 0.22, S = "Cubic", D = "Out", Delay = 0.34, Stagger = 0.05, From = { Y = 24 } },
  Shine   = { T = 0.48, S = "Quad",  D = "Out", Delay = 0.56, Stagger = 0.08 },
}
T.Hover  = { SelectedPop = { T = 0.22, S = "RobloxBack", D = "Out", From = 0.85 }, SelectedFade = { T = 0.08, S = "Quad", D = "Out" },
             BodyFade = { T = 0.08, Delay = 0.04 }, Grow = { T = 0.10, S = "Quad", D = "Out", To = 1.04 } }
T.Leave  = { SelectedFade = { T = 0.10, S = "Quad", D = "Out" }, SelectedShrink = { T = 0.10, S = "Quad", D = "In", To = 0.95 } }
T.Press  = { Steps = { { 0.96, 0.06 }, { 1.05, 0.10 }, { 1.00, 0.10 } }, PickAfter = 0.12 }
T.Search = { PillIn = { T = 0.20, S = "Back", D = "Out", Delay = 0.12 }, PillOut = { T = 0.12, S = "Quad", D = "In" }, Ring = { T = 0.16, S = "Quad", D = "Out" } }
T.Found  = { PillIn = { T = 0.22, S = "Back", D = "Out", Delay = 0.12 }, Bump = 1.06, CloseAfter = 1.2 }
T.Close  = { CardDrop = { T = 0.14, S = "Quad", D = "In", Stagger = 0.03, To = { Y = 24 } }, Fade = { T = 0.14, Delay = 0.04 },
             Backdrop = { T = 0.18, S = "Quad", D = "In", Delay = 0.10 }, LobbyBackAt = 0.18, Total = 0.32,
             Fly = { T = 0.30, S = "Cubic", D = "In" }, BarLandAt = 0.04, FlyTotal = 0.42 }
return T
```

Cards fade with the `fadeTree` helper the other Final screens use (each descendant's transparency; no CanvasGroup for text,
so it stays crisp). Scale moves through a UIScale per card, so the open, hover and press multiply instead of fighting.

## 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **Your SPAWN splat wipe** on open (10-13, Speed 3) | the whole screen | `UiScreens.OpenWipe`; M1 starts at `OnReveal` |
| E2 | **The lobby blurs** behind the screen (as WEAPONS) | the 3-D world | the live `Lighting.BlurEffect` "GamemodesBlur": Size 0 → 12 under the wipe (0.22 Quad Out), back to 0 with the close (0.18) |
| E3 | **Your squares sweep in** from the bottom-left | Backdrop.Squares | a UIGradient (transparency, 45°) whose Offset slides from (−1, 1) to (0, 0), 0.36 Cubic Out; fades out with the backdrop |
| E4 | **One shine** runs across the row when the open ends | Card.Art.Shine | a white gradient bar, X −170 → card width + 60, 0.48 Quad Out, 80 ms apart, +0.56 |
| E5 | **Your Selected plate** (tilt + white outline) pops over a hovered / focused card | Card.Selected | UIScale 0.85 → 1, 0.22 s Roblox Back Out (overshoot 1.70158) + 0.08 s fade |
| E6 | **Pop and squash** | presses, pills, the X, squares, the crown | UIScale tweens |
| E7 | **The searched card flies into the Matching Bar** when the screen closes during a search (or after Match found) | a clone of the card | 0.30 s Cubic In to the bar card's rect; the bar lands at +0.04 |
| E8 | **"+" turns a quarter** on hover / focus | InviteBtn.Plus | Rotation 0 → 90°, 0.20 s Back Out |
| E9 | **The lime ring** around the card you're searching (the old board's SearchGlow) | Card.Ring | 4 px #B2F02C + a soft glow; 0.16 s; still (no pulse); steps aside while the Selected plate shows |
| E10 | **The picture settles** as its card lands | Card.Art.Picture | UIScale 1.08 → 1, 0.40 Cubic Out |
| E11 | **UI sounds** | hover, click, pick, found, close | the game's UiHover / UiClick / UiConfirm / UiOpen / UiClose |

**Left out on purpose:** ink splats and droplets of any kind (your 11-17 removal on WEAPONS; `ClickSplat` keeps the 11-13
splat one switch away), anything that moves at rest (no pulse, breath or drifting squares: your recordings never move at
rest; the SEARCHING clock is the only live motion), bounces on whole cards or panels, hover recolours (your 11-06 PLAY
rule), a dim scrim (your frame has the squares instead).

## 5b. The Selected plate: your look for hover and focus

Your frame draws Card · 4v4 as **selected**: the plate tilts (its top edge rises 5.85° to the right, its sides lean 3.58°
and 1.86°), a **7.26 px white outline** runs outside it, and the picture, shade and checker follow the tilt. That is the
same idea as the live selector's white-outline Selected look (your 11-13 D23, from the weapon swap, Inventory and
GameLoadout), so it becomes this screen's hover and pad-focus look (D5):

- **at rest** (mouse): every card wears your regular plate; nothing is selected;
- **hover / pad focus:** the Selected plate pops over the card (UIScale 0.85 → 1, 0.22 s Roblox Back Out, 0.08 s fade),
  the regular plate fades under it, the card grows 4 %; leaving fades it in 0.10 s as it shrinks to 0.95;
- **the name** stays upright and crisp on top (live text);
- **searching:** the lime ring steps aside while the Selected plate shows and comes back when you leave.
- **Squares** use the live selector's square look (the same lean, a 3 px white outline).

The alternative (D5 B, `Selected = "Frame"`) keeps your frame literally: the third card always wears the plate.

## 6. Scaling: PC, console, tablet and phone

**Board rule:** the content (title, underline, cards, X) is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, centred,
`UIScale = min(W / 1920, H / 1080)`. The party column has its own Frame anchored bottom-left in the safe area, so it
never falls outside a TV's title-safe area or under a phone's notch. The backdrop (blur + squares) always fills the whole
screen. Your UI Scale setting (0.8–1.2) multiplies the result (`UiScaleSelf = true`, as the lobby does).

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board at 100 %, centred | — |
| PC 21:9 / 32:9 | the board centred at full height | the blurred lobby and your squares fill the sides |
| PC 4:3 / 5:4 | the board fits the width | everything shrinks with it (mouse) |
| Console / TV | the board ×0.9 (title-safe); the content ×1.12 on top of that (your lobby D14) | the white outline marks the focus; no pad glyphs (D14); the party column inside the safe area |
| Tablet (touch, ≥ 500 pt tall) | the content ×1.40 of the board scale (≤ 90 % of the width), centred a little above the middle; the party column ×1.25 under it, bottom-left | your X 54 pt; press on touch-down |
| Phone (touch, < 500 pt tall, the lobby's PhoneHeight 500) | your party column in the left safe area (squares 64 / 44 pt), the content beside it ×1.5 of the board scale, filling the height | cards 213 × 290 pt, names 30 pt, title 37 pt, the X 54 pt; the 27 px home-indicator inset kept free |

Text on a phone: the names are 56 × 0.704 = 39 canvas px ≈ 30 pt and the pills ≈ 14.6 pt (the smallest text, still above
the 14 pt rule). Every target is ≥ 44 pt (the "+" square exactly 44 pt).

**Gamepad graph:** your white outline opens on the mode you're searching, else the last one you queued, else Team
Deathmatch (G7). ◀ ▶ move between the cards; ▲ from any card goes to your X (▼ back to the card you left); ◀ from the
first card goes to the party column (▲ ▼ inside it: "+" above you; ▶ back to the first card). **A** = pick (card) / open
your Party screen (square) / close (X: new here; the live X showed only on touch, so it wasn't in the pad graph); **X** = stop the search; **B** = close from anywhere. No glyphs on screen (your
D14). Keys: Enter = pick the focused card, C = stop, Backspace = close; Esc stays Roblox's menu. The screen's own keys
stay in the live selector's ContextActionService action, under the lobby's priority.

**Touch:** whole cards are the hit areas; a press starts on touch-down; there is no hover; a tap on the empty backdrop
does nothing (only a mouse click closes, D7).

## 7. Building it (when you say go)

1. **Figma: ready.** The picks are in your frame since 11-17 (names, pictures, both looks on every card, the search pieces,
   the World preview), and the `Board Clip` keeps the group exactly 1920 × 1080 for `--board`. `World (preview only)` and
   `Background` are skipped by the import.
2. **Import** with `figma-roblox-ui-import --board` from NewInkShot `2242:3129` into `UI.Drafts.GamemodesScreen_SelectAMode`;
   the Background is preview only (the lobby draws behind).
3. **Binder:** a fork of the live `GamemodesSelector` (same API: `bind`, `SetHeadshot`, `SetMatchmaking`, `SetSearching`,
   `GetDefault`, `Prepare`, `PlayEntrance`, `Step`, `Press`, `HandleBack`, `Reset`, `StayOpen` …), reusing `SelectorKit` and
   `SelectorFly` as they are, picked by one dispatcher line (Version "SelectAMode"). Names the binder and PartyRow need:
   exactly one `Party { Me, InviteBtn }`, each card's `Body` a CanvasGroup (the art), `Selected` read with FindFirstChild
   (GuiButton has a boolean of that name), and no `Minimal` child (it would skip the wipe).
4. **`SelectModeMotion`** (§5 as data, in `GamemodesMotion`'s shape, so its Step clock is reused) and **`SelectModeLayout`**
   (§6). `GamemodesLayout` and `GamemodesMotion` stay as they are: they are the rollback's and their specs pin them.
5. **Small client work (🆕):** the square overlay picture and its sweep, `Backdrop = "Squares"` (the GamemodesBlur
   without the 80 % black); the party column (the binder re-places PartyRow's `PartyMember2..4` heads, D12); the X on
   every device and in the pad graph; the SEARCHING / MATCH FOUND! pills at the card's bottom; the Selected pictures.
6. **New systems (🔧):** none for the ★ plan. D12 B (a vertical option in the shared PartyRow) would touch the lobby's
   own party row and its specs. D2 B (Duels cards) is template QueueIds plus the binder's copy.
7. **Swap and specs:** park today's selector as `Drafts.GamemodesScreen_Selector` (its four specs keep running on it),
   swap the new template INTO `UI.GamemodesScreen` (the same name keeps the 27-screen pins, Keys, ScreenPolicy 45,
   LobbyFlow and TeleportScreen), and patch `GamemodesMinimal.spec` (line 80 picks the live gui whenever its Version isn't
   "GamemodeSelector": the 11-13 swap problem again). New specs for the template, layout, motion and flow. `swap.lua` /
   `rollback.lua` (rollback = the GamemodeSelector back in place). LobbyController is at 194 of its 200 locals: no hunk
   there (`GamemodesCall` is generic).
8. **Go live** with `roblox-ui-go-live`, then the checks: the importer's 11 screen sizes; Studio's device emulation
   (phone, tablet, TV) and a real pad; your Player with Reduce Motion on (must change nothing); PLAY → open → each card's
   search, stop, switch, Match found; X / Backspace / B / backdrop close; "+" → Party → Back; a 2-account party test.

## 8. Decisions (all ★ chosen 2026-11-17, your words: "Add the ★ picks"; the videos show them)

| # | Question | ★ Chosen (11-17) | Other options (one switch or edit away) |
|---|---|---|---|
| D1 | Where does this screen go? | ★ It becomes the look of the live mode picker: `UI.GamemodesScreen` with Version "SelectAMode"; PLAY opens it as today; the GamemodeSelector stays as the rollback (Version "GamemodeSelector") | a separate screen next to it (breaks the 27-screen pin) · keep the GamemodeSelector |
| D2 | What do the three cards start? | ★ Your three modes (11-13): Capture the Flag, Team Deathmatch, Free For All, each queueing at once; the frame's 1v1 / 2v2 / 4v4 are the other game's labels | B: your frame as drawn: 1v1 / 2v2 / 4v4 = the Duels queues (`Duels1v1` / `Duels2v2` / `Duels4v4` exist: 2 / 4 / 8 seats, party ≤ 1 / 2 / 4; they wait 12 s for a real player, then fill with bots, and play rounds; no button joins them today; this reverses your 11-13 D5, Duels off this screen); CTF / TDM / FFA would then need another way in (a reversal of your 11-13 round 3) |
| D3 | The labels | ★ The mode names on two lines (CAPTURE / THE FLAG …) at 56 px, centred (your 11-16 "Keep them centred"), in your Luckiest Guy and shadow (`still_rest`) | short codes CTF / TDM / FFA at your frame's 98 px (`still_short`) · 1v1 / 2v2 / 4v4 with D2 B (`still_figma_copy`) |
| D4 | The card pictures | ★ Each mode's map picture from the game (Tidewater close-up, Tidewater, Testing Map: the captures your Pick A Map board uses) | keep the other game's art until an art pass · new mode art (to draw) |
| D5 | When does a card wear your Selected plate? | ★ On hover and pad focus (your 11-13 D23 rule); none at rest with a mouse | `Selected = "Frame"`: as drawn, the third card always selected · the card you're searching keeps it |
| D6 | Behind the screen | ★ The lobby blurred (Size 12, as WEAPONS) + your white square overlay | the live selector's purple INSPECT style (`Backdrop = "Purple"`, `still_purple`) · the squares without the blur |
| D7 | Leaving | ★ Your red X on every device, plus Backspace / pad B and a mouse click on the empty backdrop | the X on touch only (`CloseX = "Touch"`) · keys only |
| D8 | Ink splats | ★ None (your 11-17 removal on WEAPONS) | the 11-13 press splat at the card's left end (`ClickSplat = true`) |
| D9 | What a press does | ★ Starts that search on the card; the screen stays open (G4); Match found closes it 1.2 s later (G5) | close straight back to the lobby where the Matching Bar shows it |
| D10 | The fly-in to the Matching Bar | ★ On (0.30 s) | off: the bar just lands |
| D11 | How a search shows | ★ A lime SEARCHING m:ss pill at the card's bottom (in the shade) + a still lime ring; MATCH FOUND! when found | the ring only · the pill only |
| D12 | The party | ★ Your column: you at the bottom (125 px), friends' 85 px squares stacking above, "+" on top while there's room (hidden at 4), your crown when you lead 2+; the binder places PartyRow's heads in the column | B: a vertical option in the shared PartyRow (🔧: it also lays out the lobby's party row) · exactly the two squares drawn |
| D13 | Where the pad starts | ★ Your search, else the last mode you queued, else Team Deathmatch (G7) | always the first card |
| D14 | Console glyphs | ★ None (your lobby D14) | glyph hints (A Play, X Stop, B Back) |
| D15 | Phones | ★ Your party column in the left safe area and the content ×1.5 beside it (cards 213 × 290 pt, names 30 pt) | the board scaled like PC (names 20 pt) |
| D16 | The open shine (E4) | ★ On, once per open (11-13 D19) | off |
| D17 | The squares' sweep (E3) | ★ On: they sweep in from the bottom-left as the lobby blurs | they just fade in |
| D18 | The pace | ★ Every control ≤ 0.3 s, the open 0.62 s after the wipe (the measured menu pace) | the ink's slower pace |
| D19 | The SPAWN wipe on open | ★ On (10-13; the live selector's D21) | off for this screen |
| D20 | Back from the Party screen | ★ Returns here (the live selector's D22, `PartyOverGamemodes`) | lands on the lobby |

## 9. Files

| Path | What |
|---|---|
| `PLAN.md` | this plan |
| `code_map/CODE_MAP.md` | every element mapped to the live code (read-only) |
| `source/figma/` | your frame exported from Figma before the picks: `frame_full.png` (as drawn) and `frame_ui_only.png` (no background, no squares) |
| `work/figma_picks.png`, `page/stills/figma_picks_vs_preview.jpg` | your frame exported after the ★ picks (11-17) and the side by side with the preview |
| `work/lobby_blurred_1920.jpg` | the lobby picture, blurred, uploaded to `World (preview only · D6)` |
| `work/PLAN_before_picks.md` | this plan as it was before the picks |
| `work/figma_board_clip.png` | your frame after the board clip (the group exported straight, 1920 × 1080) |
| `preview/selectmode.js`, `selectmode.css` | the engine: `SM.build` (layouts pc / tv / tablet / phone; the content and the party column placed separately), M1–M12, E1–E10, `SM.wipe`, switches `SM.FX` (= the Roblox switches in §7) |
| `preview/pu.js`, `pu_lobby.js`, `pu.css` | today's lobby (PLAY, the party row, the Matching Bar), copied from the GamemodeSelector plan (the blur size made a switch) |
| `preview/demos.js`, `record.html` | the seven videos and the stills (`check_figma`, `still_*`) |
| `preview/art/` | `frame/` (your overlay, checker, X, underline, panels, plus, the sample avatar and key art, all from your frame), `maps/` (the game's map captures), `lobby/`, `party/` |
| `tools/render_videos.sh`, `tools/inkbox.py` | the renderer; the text-position check against Figma |
| `videos/` | the seven videos + posters |
| `page/index.html` (built by `page/build.py` from this file), `page/stills/`, `page/img/` | the plan page: https://claude.ai/artifact/SahxQXv2yQqQbxA8P7LndL (republish the same file path every round) |
| `checks/` | `figma_vs_preview_v1.jpg`, the stills sheet, zooms, render logs |

**Ports:** videos 9209, stills and page checks 9210 (memory `headless-chrome-ports`).
