# Update List in Roblox: look, motion and scaling plan

2026-11-11 · plan; **all 23 ★ picks applied the same day** (your Figma frame edited in place, see below).
**BUILT + LIVE in WIP (2026-11-11/12), not published.** Build record: `build/lead/CHANGES.md` (contract `build/CONTRACT.md`,
device previews `build/lead/captures/`). Rollback: `UpdateListController.Enabled = false`.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- `UpdateList` GROUP `1701:101` (1920 × 1080): `Background` 1701:102, `What's New Popup` 1701:263 (Title 1701:296 + News Cards
  1701:264 = four `News 1 (STORY MODE)` groups 1993:42 / :48 / :56 / :64, each Art + `Mechanic's Shack` › Panel + Headline + Body +
  the vertical "UPDATE N"), `Pager` 1993:72 (35 %: ‹ box, Page Count pill "1/3", › box).
- Added with the picks: `Close Button` 2033:38 (D7), hidden `Opened Card (state)` 2034:38 (D8), and outside the board the
  `Update Picture Template` frame 2033:41 (D18). The TopBar's `News` group 1522:1816 keeps its layer name; its name pill reads
  "Update List" (D1).
- Exports: `source/figma/updatelist_board.png` (with the picks), `updatelist_board_v1_before_picks.png`, `updatelist_opened_state.png`,
  `update_picture_template.png`; the card art and the panel are in `preview/art/`.

## ★ picks applied (2026-11-11, the user: "Build the recommended picks within Claude and then show me what the plan looks like within claude")

Read as the skill's "add the recommended picks" round: every ★ in §8 is now the plan and is in your Figma frame where it has a look.
It is not a Studio build. The videos already showed every ★, so they were not re-rendered.

**Changed in your frame (in place, layer names kept, still exactly 1920 × 1080):**
- **D17 / D18:** the four card pictures are now the game's own renders (the preview's page 1: WEAPON INSPECT, PARTIES ARE HERE!,
  SNIPER REBUILT, THIRD PERSON), uploaded onto the existing `Art` rects. **Your original four pictures are still on each rect as a
  hidden fill under the new one** (turn the fill's eye back on to see them).
- **Copy:** each card's Headline / Body / tag now hold that update's Name, Description and "UPDATE 5" (§3 copy fixes); the pager stays
  "1/3" (10 sample cards = 3 pages).
- **D4:** each Headline grows with its text (Auto height, 225 px wide) and its Body starts 7 px under it, cut with "…" (truncation on,
  3 lines under a two-line name, 4 under a one-line name). In Figma's Fredoka all four names fit on one line; Roblox's FredokaOne wraps
  two of them, which the same rule handles (D5).
- **Copy fixes:** the 4th card moved 4 px left (even 400 px steps), cards 1–2's pictures are 350 × 336 at their card's edge, card 1's
  tag moved up 7 px to the others' height.
- **D7:** `Close Button` 2033:38, a clone of the pager's › box with "X", 35 %, at (1662, 120), 75 × 76.
- **D8:** `Opened Card (state)` 2034:38, hidden: card 2 grown × 1.3 to the middle (733, 251, 455 × 631), its panel the same torn
  path opened to the whole description, plus a `Date` line "Update 5 · 10 Nov 2026".
- **D19:** the Background's grey border is hidden (the stroke is kept, its eye off) and its corners are square (radius 50 → 0).
- **D1:** the TopBar's News name pill reads "Update List" (its Tile 100 → 110 px wide, same centre).
- **D18:** a new frame below the board, `Update Picture Template` 2033:41 (1560 × 930 at the board's x, 120 px under it): the
  700 × 672 guide (the 106 px pop-out zone, the safe area, the 58 px hidden under the panel), the WEAPON INSPECT example and how to
  export and upload it.

**No look to add in Figma:** D2, D3 (the sample order is already newest first), D5, D6, D9 (3 pages show both arrows), D10 (the touch
layouts and the phone's sideways card are laid out in code from the same parts, as on every screen), D11–D16, D20–D23 (motion, data
and logic).

**To undo any of it:** the four original pictures are hidden fills on the same rects; the border stroke is hidden, not deleted (radius
was 50); the old placeholder copy was "STORY MODE: CHAPTER 5 IS OUT!" / "The Chaos Core is on the brink of activation, threatening to
plunge the city into total mayhem. Can you stop it in time?" / "UPDATE 1"; the News pill read "Settings" at 100 px; the new nodes
(2033:38, 2034:38, 2033:41) can be deleted. Archived: `page/stills_before_picks/`, `source/figma/updatelist_board_v1_before_picks.png`.

**Motion reference:** you attached no recording this time. The plan keeps the pace measured from your Mamba menu recording, the one
FinalSettings, Missions, Shop and both Inventory plans used (copied to `source/motion_reference.mov`, sheet in `source/frames/`).
That recording shows Mamba's home with a WHAT'S NEW button but never opens it, so this screen's motion follows the measured pace and
the game's own rules (§1).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your Figma art, Roblox's FredokaOne and the live lobby):

| Video | What it shows |
|---|---|
| `tour.mp4` (17.4 s) | Lobby → the top bar's gear → **Update List** (your News slot) → your SPAWN wipe → page 1 drops in, the pictures pop out of their cards, new cards shine → hover → › → the wheel → page 3 (two cards, centred) → the wrap to page 1 → a card opens into the whole update → ✕ → Backspace closes |
| `tour_halfspeed.mp4` (34.8 s) | The same at half speed |
| `pages.mp4` (14.6 s) | The pager: its 35 % rest look, hover, ‹ ›, the wraps, Q / E, the wheel's one-page-per-notch gate, a second click mid-slide, "1/1" with no arrows, the arrows popping in at page 2 |
| `new_update.mp4` (17.6 s) | **Your item 2:** one block typed into `UpdateLog` → publish → a player joins → it opens by itself, the new card first with **UPDATE 6** on the white panel (**your item 5**), shining once → the rest moved back a place → closing saves LastSeenUpdate |
| `console.mp4` (15.2 s) | TV: the pad on the top bar, A on Update List, the ring on the newest card, ▶ past the last card turns the page, RB / LB, A opens a card, B, B |
| `phone.mp4` (15.6 s) | Phone: tap the gear and Update List, 3 cards a page with names only, swipe (the page follows the finger), a short drag that settles back, tap a card (the whole update, sideways), ✕, ✕ |
| `scaling.mp4` (12.6 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The page stills are in `page/stills/` (your frame vs the preview, every device,
the hover, the detail card, the top bar, page 3, a new card shining).

## Your five asks, and where they are

| You asked | The plan |
|---|---|
| 1. Tween, animate and add effects | §5: M1–M14 (open, page turns, hover, the card opening, close, the ring…), E1–E10, ink I1–I5 |
| 2. A script so a new update shows by itself (name, description, image) | §4b: `ReplicatedStorage.Shared.Config.UpdateLog`, one block per card; the screen builds its cards and pages from it; it opens by itself once per new update (D14). `new_update.mp4` |
| 3. Turn pages when a page is full, and scroll through pages | 4 cards a page (3 on touch), the pager, the mouse wheel, Q / E, LB / RB, swipe, ▶ past the edge (M3–M5, D9–D11, D13). `pages.mp4` |
| 4. An Update List button in the top bar with Settings, Daily Rewards, Codes… | Your top bar already has a **News** button that only says "Soon!" today; it becomes **Update List** (D1). `tour.mp4` |
| 5. The update number on the right of the white panel | Your vertical "UPDATE N", filled from each block's `Update` number (§4, copy fixes). `new_update.mp4` at 9.6 s |

**What your message didn't cover, added as decisions (★ = recommended):** how to close it (D7), what a click on a card does (D8),
the order (D3), long names and descriptions (D4, D5), one page / a short last page (D9), the wrap (D11), phones and tablets (D10),
opening by itself only once (D14) and where that "seen" mark is kept (D15), new-update marking without badges (D16), the update
picture's size and how to make one (D18), the four pictures in your frame (D17), what's behind the screen (D19), an empty log (D23),
sounds (E10), and where the screen sits among the menus (D22).

## 1. The pace (no new recording)

From the Mamba menu recording (2936 × 1834, 60 fps, 11.25 s), measured for FinalSettings and reused since:

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards | The old content goes in 1–2 frames | ≈ 33 ms |
| | The cards fade in one by one with a small move | 33–66 ms apart, ≈ 150 ms each |
| Hover a button | It grows and brightens | ≈ 5 %, ≈ 100 ms |
| Close | The menu fades out | ≈ 100–150 ms |
| Page turn | Not in the recording | the Inventory pages plan's 0.30 s (applied 11-11) |

It never bounces whole panels, loops or idles. **Pace rule:** every control tween ≤ 300 ms; the cards are in ≈ 0.55 s after the
wipe's reveal; a card opens in ≈ 0.40 s; a page turns in 0.30 s.

## 2. Your earlier picks this plan keeps

- **10-13 + 11-06:** opening a menu plays your SPAWN splat wipe at the menu speed (Speed 3, Hold 0.1, ≈ 0.8 s). Closing has no wipe.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **11-02 / 11-03 / 11-05, the live top bar:** the gear alone at rest, a click opens the whole bar, a name pill under the hovered
  button, the players list moving down while it shows; TopBarSize 1.75, TopBarAlign Leaderboard. This plan changes only the News
  button's name and what it opens.
- **11-04 (Missions), your button-ink rules:** a splat only on a click, in the button's own colour, at a bar's left end; small
  squares take it centred; hover and pad focus only grow a button.
- **11-04, hide what can't be used yet:** the pager's arrows only show once there is a page 2.
- **11-05 + 11-11: no badges or counts on the lobby bars** (`Badges = false`). Nothing counts new updates on the top bar; a new
  update shines once inside the screen instead (D16).
- **11-06 (PLAY):** your Figma colours stay in hover states; hover adds motion and light, not new colours.
- **11-11, the Inventory pages plan (all ★ applied today):** the same pager rules so both screens page alike: 35 % at rest and an
  arrow lights on hover (its D8), "1/1" alone (D9), the strip slide with edge fades (D10), the wrap (D11), one page per wheel notch
  with a 0.18 s gate and the 1 : 1 swipe (D12), Q / E + LB / RB + ▶ past the edge (D13), page 1 on open (D14), new things shine once
  (D16).

No earlier pick is reversed.

## 3. How it will look in Roblox

- **Text:** Fredoka → Roblox's FredokaOne at 1.155 × the Figma size (the importer's rule). FredokaOne is wider than Fredoka
  SemiBold, so your 3-line description holds ≈ 105 characters instead of ≈ 130 at the same width (D5), and the title is a little
  wider (545 px vs 449 px). `page/stills/figma_vs_preview.jpg` shows both side by side.
- **The torn white panel** is one picture drawn as a 9-slice (SliceCenter 20, 30, 330, 132) so the opened card's panel can grow
  without stretching its torn edges or the notch.
- **Card pictures** are ImageLabels (one uploaded picture per update, D18). Their top ~53 px is the pop-out above the dark square, as
  in your four pictures.
- **"UPDATE N"** is a TextLabel with Rotation −90 (your Figma rotation 90), anchored at its bottom so a longer number grows upward.
- **The title's shadow** (Figma drop shadow 7.68 / 50 %) is a second TextLabel 4 px lower at 50 % black (Roblox has no text shadow).
- **The pager** is drawn as you made it: each part at 35 % (Figma's group opacity becomes per-element transparency, as in the
  Inventory). Its pill is your ticket shape as a picture.
- **Your frame's rounded grey border** is the board's edge, not part of the screen (D19).

**Screen tree** (new ScreenGui `UpdateListScreen`, IgnoreGuiInset = true, `ScreenInsets = DeviceSafeInsets`, ZIndexBehavior Sibling):

```
UpdateListScreen                    ScreenPolicy: Menu −4 (DisplayOrder 36), OpenWipe = true, FreeCursor
├ Scrim                             full screen, black, BackgroundTransparency 0.2 (your 80 %); a click closes (M8)
└ Board                             1920 × 1080 design, AnchorPoint 0.5 / 0.5, UIScale = min(W/1920, H/1080) (× 0.92 on TV)
  ├ Title                           "WHAT'S NEW" + Shadow
  ├ Close                           ✕ box (D7)
  ├ Strip (clips nothing)           pages side by side, Position.X = rel(page) × 1600 (D11 wraps)
  │ └ Card_1 … Card_N               Art (ImageLabel), Panel (9-slice), Name, Description, Tag ("UPDATE N"), Shine
  ├ Pager                           Prev (Box, Label, Splat), Count (Pill, LabelA, LabelB: the roll), Next; LB / RB glyphs on TV
  ├ Ring                            the gamepad focus ring
  └ Detail                          the opened card (M7)
```

**Copy fixes** (your frame's placeholders):

| In the frame | Becomes | Why |
|---|---|---|
| "STORY MODE: CHAPTER 5 IS OUT!" × 4 | each block's `Name` | the data fills it (item 2) |
| "The Chaos Core is on the brink…" × 4 | each block's `Description` | the data fills it |
| "UPDATE 1" × 4 | "UPDATE " .. `Update` | item 5 |
| "1/3" | page / pages | |
| Card 1's tag sits 7 px lower (y 730 vs 723) | all at 723 | one card template |
| The 4th card is 4 px further right (1387 vs 1383) and cards 1–2's pictures are 3 px smaller | even 400 px steps, every picture 350 × 336 | one template, a seamless strip (1600 px a page) |
| The four pictures | the update's own picture | they come from another game (D17) |

## 4. The screen, element by element

Code facts are from a read-only survey of the newest mirrors (`source/CODEMAP.md`; Studio was closed).

| Element | Today in the game | Status |
|---|---|---|
| Top bar News button | `HudCorner` (TopBarSize 1.75): shakes, name pill reads "Soon!" for 1.35 s, Error sound, no route | 🆕 a branch in `pressTop` → `actions.Open("UpdateList")`, label "Update List", "Soon!" kept as the fallback (D1) |
| A 7th top bar button | the bar's code is hard-coded for six buttons (`xi(5)`, `for slot = 0, 4`) | 🔧 only if you pick D1's other option |
| The screen | none (no update log, changelog or "what's new" anywhere in the code) | 🆕 `UpdateListScreen` + `UpdateListController`, copied from the 11-08 PartyScreen pattern |
| The update data | none | 🆕 `ReplicatedStorage.Shared.Config.UpdateLog` (§4b) |
| Opening by itself on join | the bundle card's once-per-join gate (`popDecision`: after the lobby intro, nothing busy, not after a match) | 🆕 the same gate, before the bundle card (D14) |
| "Seen" mark | `SettingsConfig` Hidden settings (e.g. `OnboardingDone`) save through RequestSaveSettings | 🆕 `LastSeenUpdate` Hidden setting (D15) |
| Q / E, LB / RB | InputRouting TabPrev / TabNext → the shown screen's `CycleTab` | 🆕 `CycleTab` turns the page |
| Back (Backspace / B) | InputRouting → the screen's `HandleBack` (Esc stays Roblox's menu) | 🆕 closes the card first, then the screen |
| Mouse wheel paging | none (the wheel only zooms the weapon preview) | 🆕 M4 |
| Swipe paging | none (the Shop only tells a tap from a drag) | 🆕 M5 |
| Picture preload | `UiPreload` (ids wrapped in throwaway ImageLabels) | ✅ reuse: page 1 + its neighbours |
| CardShine | `UI.CardShine` (live since 11-08) | ✅ reuse (D16) |
| SPAWN wipe | `UiScreens.OpenWipe` | ✅ reuse (D2) |
| Version line | the status row shows `"Version " .. game.PlaceVersion` | ✅ untouched |

### 4b. Item 2: how an update gets in (the script)

One ModuleScript the screen reads, `ReplicatedStorage.Shared.Config.UpdateLog`. You add a block for each news card and publish; the
screen does the rest: newest Update first, 4 cards a page (3 on touch), the page count, the arrows, the "UPDATE N" tag, the shine on
what this player hasn't seen, and opening by itself once.

```lua
-- ReplicatedStorage.Shared.Config.UpdateLog
-- One block per news card. The newest Update shows first; Update is the number on the card's white panel.
-- Image: a 700 x 672 picture (2x the card's 350 x 336 art box; keep the top ~106 px for the pop-out), uploaded in the Asset Manager.
return {
	{ Update = 5, Name = "WEAPON INSPECT",
	  Description = "Press V to pull out your gun and spin it around. Check every skin you own up close, then jump straight back into the fight.",
	  Image = "rbxassetid://(your upload)", Date = "2026-11-10" },
	-- ... one block per card ...
	{ Update = 6, Name = "TIDE POOL SKIN",
	  Description = "A new skin for the Ink AK, only in the Koi Crate this week. Will you be the first to pull it?",
	  Image = "rbxassetid://(your upload)", Date = "2026-11-11" },
}
```

- **Rules the module's spec checks:** every block has Update (a whole number ≥ 1), Name (≤ 40 characters), Description
  (≤ 300), Image (an rbxassetid) and Date ("YYYY-MM-DD"); a broken block is skipped with a warning, never a broken screen.
- **Order:** by Update, highest first; blocks of the same Update in the order written (D3).
- **Who sees it:** every server started after the publish (Roblox keeps old servers on old code until they close). Posting without a
  publish is D12's other option.
- **The videos' cards are samples** made from the game's own renders (`tools/make_sample_art.py`, `preview/art/sample/`); their
  text describes things already in WIP and is placeholder copy for you to replace.

## 5. Motion: every tween

Times are from the start of the moment; "+0.10" is a delay. Easing names are Roblox's.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's reveal + 0.05 s) | the title | Y −14 → 0, 0.15 Cubic Out; fade 0.15 Quad Out |
| | | this page's cards, left to right | +0.10 + 0.05·slot: Y −14 → 0, 0.18 Cubic Out; fade 0.15 Quad Out |
| | | each card's picture | +0.06 after its card: UIScale 0.9 → 1 from its bottom centre, 0.22 Back Out (the object pops out of the card) |
| | | each "UPDATE N" | +0.12 after its card: fade 0.12 Quad Out |
| | | the pager, the ✕ | +0.30: pager Y +18 → 0, ✕ X +20 → 0, 0.15 Cubic Out; fade to 35 % |
| | | new cards | +0.45: the shine (M12), 80 ms apart. The whole open is ≈ 0.55 s after the reveal |
| **M2** | **The top bar's Update List** (live bar) | hover | its grey circle 0.08 s; the name pill "Update List" drops in 0.12 s; the players list moves down to clear it |
| | | press | UIScale 0.88 → 1 (0.06 Quad In, 0.14 Back Out); +0.06 the SPAWN wipe (land 0.15 s, hold 0.10 s, hole 0.22 s); the lobby HUD hides at the cover |
| **M3** | **Turn a page** (‹ ›, Q / E, LB / RB, the wheel, ▶ past the last card, swipe) | the strip | one page (1600 px on PC) in **0.30 s Cubic Out**; cards fade in the edge zones (card centre within 210 px outside the first / last slot), so nothing is cut hard |
| | | the count | rolls 0.18 Cubic Out: up for next, down for back ("1/3" → "2/3"); a second turn mid-roll restarts it |
| | | the box | a click: UIScale 0.94 (0.06 Quad In) → 1 (0.14 Back Out) + its white splat (I1); a key, bumper, wheel or pad: that box lights to full for 0.24 s (0.08 up, 0.16 down) |
| | | again mid-slide | the strip retargets from where it is (no queue, no jump) |
| **M4** | **Mouse wheel** | the strip | one notch = one page (down = next), M3; at most one page per **0.18 s**; ignored while a card is open |
| **M5** | **Touch swipe** | the strip | follows the finger 1 : 1; let go past **18 %** of a page or flick → turns, **0.26 s Cubic Out** from where it is; less → back, **0.22 s Cubic Out** |
| **M6** | **Hover / pad focus on a card** | the card | UIScale 1 → 1.04, 0.10 Quad Out; its picture Y 0 → −8 (the pop-out lifts); leave 0.10 Quad Out; no ink |
| **M7** | **Open a card** (click, tap, A) | the card | UIScale 0.96 (0.06 Quad In) → 1 (0.14 Back Out) |
| | | the opened card | +0.09 it grows from its slot to the middle: Position + UIScale (× 1.3 on PC), **0.24 Cubic Out**; its panel opens to the whole description (9-slice Size Y 152 → fit, 0.24 Cubic Out, +0.06); the description and "Update N · date" fade in 0.16 Quad Out (+0.14) |
| | | everything else | the other cards dim to 30 % (0.15 Quad Out, D21); the pager fades 0.12 |
| | | ink | +0.29 after the click, as the card arrives: its white splat lands behind the panel's left end (I2) |
| | | close it (✕, Backspace, B, a click outside) | text 0.08 out; panel 0.16 Cubic In; back into its slot 0.18 Cubic In (+0.04); the others and the pager back 0.15 |
| **M8** | **Close the screen** (✕, Backspace, B, a click on the dark space) | this page's cards | fold up right to left: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | title, pager, ✕, board | +0.06 after the last card: fade 0.20 Cubic In; Board UIScale 1 → 0.985 |
| | | the dark, the lobby | the scrim 0.22 Quad In; the lobby HUD back 0.15 s (+0.12). No wipe on the way out |
| **M9** | **Gamepad focus ring** | the ring | starts on the newest card; glides 0.12 Cubic Out (**0.30 s** when it rides a page turn); hides while a card is open and comes back on it |
| **M10** | **A page appears** (only while it's open with D12's live option; otherwise on the next open) | count, pill, arrows | the count rolls (0.18 Cubic Out), the pill bumps (+10 %, 0.20 Quad Out); the arrows pop in, UIScale 0 → 1, **0.28 Back Out**, 40 ms apart; page 1 re-drops 35 ms apart |
| **M11** | **Hover / press the pager boxes and ✕** | the box | lights 35 % → 100 % and grows 6 %, 0.10 Quad Out (leave 0.12); a press squashes as M3 and lights it too (0.08 up, back down 0.16 after 0.30 s), so a tapped box stays readable over its white splat |
| **M12** | **A new update shines once** | its card | the CardShine band crosses it once (0.8 s linear, 20°, 90 % white), 80 ms apart, the first time it's in view |
| **M13** | **Touch** | — | no hover; the press starts on touch-down; a tap on a card opens it, a tap outside closes it; boxes ≥ 44 pt |
| **M14** | **It opens by itself on join** (D14) | the screen | after the loading screen: no wipe; the scrim fades in 0.20 Quad Out while the lobby HUD hides; +0.12 M1 |

**Roblox shape:** `UpdateListMotion` holds this table as data (the live motion modules' `Spec{Time, Style, Dir, Delay, Stagger, From,
To}` + `tween` / `at` / `bump`). Cards fade with the `fadeTree` helper (each descendant's transparency; no CanvasGroups, so text stays
crisp). While the strip moves, each card's edge fade is set from its `AbsolutePosition` every frame (RenderStepped, only during a slide).

```lua
-- UpdateListMotion.Turn  = { Time = 0.30, Style = "Cubic", Dir = "Out", Pitch = 1600, Wrap = true }
-- UpdateListMotion.Wheel = { Gap = 0.18 }      Swipe = { Threshold = 0.18, Time = 0.26, Back = 0.22 }
-- UpdateListMotion.Open  = { Title = 0.15, CardDelay = 0.10, Stagger = 0.05, Card = 0.18, ArtPop = { From = 0.9, Time = 0.22 } }
local function relPage(p, pos, n)  -- where page p sits, in pages from the one shown; wraps when there are 2+ pages
	local r = p - pos
	if n > 1 then r = r % n; if r > n / 2 then r -= n end end
	return r
end
```

### 5a. Ink (InkFx, as the other menus: the game's splat pictures, land / hold 0.35 s / dry)

| # | When | The splat |
|---|---|---|
| I1 | A pager box is clicked | white (the box's own colour), centred, 108 px, ±14° |
| I2 | A card opens | white (the panel's colour), behind the opened card's panel at its left end, 1.45 × the panel's height, lobes peeking out |
| I3 | The ✕ is clicked | white, centred |
| I4 | Hover, pad focus | none (your 11-04 rule) |
| I5 | Close | the ink fades with the screen |

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | Your SPAWN splat wipe | opening from the top bar (not on the join pop, not on close) | `UiScreens.OpenWipe`; M1 at `OnReveal` |
| E2 | The dark | the whole screen, your 80 % | `Scrim` Frame |
| E3 | The lobby blurs behind it | while open | Lighting `BlurEffect` Size 6, 0.15 s (switch `Blur`) |
| E4 | The picture pops out of its card | the open, hover | UIScale on the picture from its bottom centre |
| E5 | The page strip | turns, wheel, swipe | Position tweens + each card's edge fade |
| E6 | Number roll | the page count | two TextLabels in a clipping Frame |
| E7 | Card shine | new updates, once | `UI.CardShine` |
| E8 | Focus ring | gamepad | white 4 px ring + green glow |
| E9 | A card grows into the whole update | M7 | Position + UIScale from the card's AbsolutePosition; the panel's 9-slice Size |
| E10 | UI sounds | open, page turn, card open / close, close | the UI bus, from your SFX plan once it exists |

Left out on purpose: idle loops, bounces on whole panels, drips, a NEW badge, a dot or count on the top bar, a dim pager that
changes colour.

## 6. Scaling: PC, console, tablet and phone

| Device | Layout | Per page | What changes |
|---|---|---|---|
| PC 16:9 | your board, 1920 × 1080 at UIScale min(W/1920, H/1080), centred | 4 | — |
| Ultrawide 21:9, 4:3 PC | the board centred; the dark fills the sides | 4 | — |
| Console / TV | the board × 0.92 for the title-safe area | 4 | the ring; LB / RB glyphs beside ‹ ›; B on the ✕; A on the focused card |
| Tablet (touch, ≥ 500 pt tall) | touch layout: cards × 0.9 | 3 | the description stays (≈ 14 pt); boxes 64 px (≈ 61 pt); the detail × 1.12 |
| Phone (touch, < 500 pt tall) | touch layout: cards × 0.74 | 3 | names only, 25 % bigger (≥ 17 pt); boxes 58 px (44 pt); the opened card lies sideways (picture left, panel right) with the description at 22 px (≈ 17 pt) |

**Gamepad:** the screen opens with the ring on page 1's first card (the newest). ◀ ▶ move between cards; ▶ past the last card turns
to the next page (ring on its first card), ◀ past the first to the previous page (ring on its last). LB / RB turn pages. A opens the
focused card; B closes it, a second B closes the screen. The keys are bound at CAS 3102 only while the screen is shown (Party's
pattern).

**Keyboard and mouse:** Q / E turn pages (today's TabPrev / TabNext); the wheel turns one page per notch; Backspace goes back. Esc
stays Roblox's menu.

**Touch:** no hover; presses start on touch-down; swipe sideways to turn (M5); tap a card to open it, tap outside or ✕ to close;
the top bar keeps its live touch sizes.

## 7. Building it (when you say go)

1. **Figma first: done 2026-11-11** with the ★ picks round (the ✕ box, the hidden opened-card state, the `Update Picture Template`
   frame; see "★ picks applied"). The phone's sideways card is laid out in code from the same parts.
2. **Import** with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts.UpdateListScreen`: one card as a template (Art, the
   9-slice Panel, Name, Description, Tag, Shine), the pager, the ✕, the title + shadow.
3. **Data:** `Shared.Config.UpdateLog` (§4b) + an accessor that validates and sorts, + preload holders for page 1 and its neighbours.
4. **Seen mark:** the `LastSeenUpdate` Hidden setting in `SettingsConfig`, `Types.Player`, and its spec.
5. **Client:** `UpdateListController` (open / close, the join pop gate before the bundle card, CAS 3102 keys, `CycleTab`,
   `HandleBack`, the wheel, the swipe) + the screen binder + `UpdateListMotion` (§5 as data; switches `Enabled`, `Blur`, `InkFx`,
   `Shine`, `Wrap`, `AutoOpen`, `DetailCard`).
6. **Top bar:** HudCorner's `pressTop` routes News to `actions.Open("UpdateList")` with "Soon!" as the fallback (and when the log is
   empty, D23); `Labels.News = "Update List"`; `LobbyFlow.ScreenNames.UpdateList`; the `Lobby/LobbyHudCorner` spec's News case.
7. **Go live** with `roblox-ui-go-live`: ScreenPolicy Menu −4 + OpenWipe, swap / rollback (`Enabled = false` brings back "Soon!").
8. **Checks:** the importer's 11 sizes; Studio's device and gamepad emulation; a live playtest on your Player (Reduce Motion on must
   change nothing); specs for the order, page sizes per device, the wrap, the wheel gate, the swipe threshold, the count roll,
   LastSeenUpdate and the join pop, the top bar route, a broken UpdateLog block.

Nothing here needs a profile schema bump or a new remote (D15).

## 8. Decisions (★ = chosen: all applied 2026-11-11; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | Where the button goes | **Your top bar's News button becomes "Update List"**: the same slot (between Settings and Daily Rewards), icon and look; its name pill reads "Update List" instead of "Soon!" | a 7th button with its own icon (🔧: Figma + re-import; the bar's code is built for six) · keep the name "News" or "What's New" |
| **D2** | Opening it | **Your SPAWN wipe at the menu speed** (10-13 / 11-06), then M1 | no wipe |
| **D3** | Order | **Newest Update first**; blocks of one update in the order written | by date |
| **D4** | Name and description spacing | **The description starts right under the name**: 3 lines under a two-line name, 4 under a one-line name; longer text ends with "…" and is whole on the opened card; a name longer than two lines shrinks (to 70 % at most) | your fixed spots (the description always at y 83, 3 lines) |
| **D5** | Text size | **The importer's rule** (FredokaOne × 1.155, as on every other screen): the description holds ≈ 105 characters on the card | 13 px so your frame's line breaks fit (smaller than every other screen's text) |
| **D6** | The pager at rest | **As drawn, 35 %**; a box lights to full and grows 6 % on hover, press, and when a key or the wheel turns the page (the Inventory's D8) | always 100 % |
| **D7** | Closing (not in your frame) | **A ✕ box in your pager's style** (white, 35 %, 75 × 76) at the top right in line with the title, + Backspace / B / a click on the dark space | no visible close (phones would have only "tap outside") · the red BACK bar of the other menus |
| **D8** | Clicking a card | **It grows into the whole update**: full description + "Update N · date"; sideways on phones | cards don't open (long text is cut with "…") |
| **D9** | One page, a short last page | **"1/1" alone, the arrows only from page 2** (your 11-04 rule; the Inventory's D9); **a short last page is centred** | arrows always shown at 35 % · the last page left-aligned |
| **D10** | Phones and tablets | **Touch layouts, 3 cards a page**: phones show names only (≥ 17 pt) and the whole update on a tap; tablets keep the description (≈ 14 pt) | the plain scaled board (descriptions ≈ 5 pt on a phone) · 2 cards a page on phones with the description |
| **D11** | Past the last page | **Wraps to page 1** (‹ on page 1 goes to the last; the Inventory's D11) | stops at the ends |
| **D12** | How an update gets in (item 2) | **The `UpdateLog` ModuleScript**: one block per card, shipped with the publish that has the update | an "Updates" page in the admin dashboard that posts without a publish (🔧: a DataStore record, a cross-server broadcast, text filtering; the dashboard has none of that today) |
| **D13** | Keys and pad | **Q / E and LB / RB** (already routed to the shown screen), **◀ ▶ past the edge**, the wheel, swipe | LB / RB only |
| **D14** | Opening by itself | **Once per new update**: after the loading screen, when the newest Update is above your LastSeenUpdate; it waits like the bundle card (nothing busy, not on a trip back from a match) and goes before it; closing saves the mark | never (the top bar only) · on every join |
| **D15** | Where the mark is kept | **A Hidden setting `LastSeenUpdate`** (like `OnboardingDone`): no schema bump, no new remote | a profile field (schema v14 + migration) · a `Seen` key |
| **D16** | Marking new updates | **They shine once** (CardShine) the first time you see them; no NEW badge; nothing on the top bar (your 11-05 no-badges pick) | a NEW tag on the card · a dot on the top bar button |
| **D17** | The four pictures in your frame | **Replace them**: they're the art from the Mamba What's New recreation (another game's pictures). The videos use sample InkShot pictures | — |
| **D18** | Each update's picture | **One finished picture per card, 700 × 672** (2 × the 350 × 336 box), the top ≈ 106 px left for the pop-out, made from a Figma template frame | a cut-out object + a colour, the game draws the dark square and splats (less work per update, less freedom) |
| **D19** | Behind it | **Your black 80 % over the live lobby**, the lobby HUD hidden, the world blurred (Blur 6); your frame's rounded grey border is the board's edge, not drawn | no blur · keep the grey border inside the screen |
| **D20** | The page it opens on | **Page 1 (the newest) every time** | the page you left |
| **D21** | While a card is open | **The other cards dim to 30 %** | no dim (as your Inventory pop-up, 11-04 D28) |
| **D22** | Where it sits among the menus | **A Menu screen like Party** (exclusive, Menu −4 = DisplayOrder 36, OpenWipe) | a modal Popup like the bundle card |
| **D23** | An empty log | **The button keeps today's "Soon!"** until the first block exists (never an empty screen) | an empty screen with a line of text |

## 9. Files

| Path | What |
|---|---|
| `PLAN.md` | this plan |
| `source/figma/updatelist_board.png` | your frame with the picks, exported (`updatelist_board_v1_before_picks.png` = before; `updatelist_opened_state.png`, `update_picture_template.png`) |
| `page/stills_before_picks/` | the first round's Figma comparison stills |
| `source/motion_reference.mov`, `source/frames/` | the Mamba recording (the pace) and its sheet |
| `source/CODEMAP.md` | the read-only code survey (§4) |
| `preview/updatelist.js`, `.css` | the engine: `UL.build` (geometry per device, the strip with wrap and edge fades, the pager + count roll, the ✕, the ring, the opened card with the panel path that grows, M1–M14), `UL.topbar` (the live top bar with Update List), `UL.wipe`, `UL.scene`; switches `UL.FX` |
| `preview/pu.js`, `pu_lobby.js`, `pu.css` | today's lobby + helpers, copied from the PartyUI plan (2026-11-11) |
| `preview/demos.js`, `record.html` | the videos and stills |
| `preview/art/` | `art1–4.png` (your frame's pictures), `panel.png`, `sample/` (sample update pictures), `lobby/`, `ink/` |
| `tools/make_sample_art.py` | builds the sample pictures from the game's renders |
| `tools/render_videos.sh` | `VIDEO_PORT=9389 tools/render_videos.sh` renders every video |
| `videos/` | the videos + posters |
| `page/index.html`, `page/stills/` | the plan page = https://claude.ai/artifact/1s8A81sFp7NdnVsw6ecv8C (private; videos and stills published with it) |

**Ports:** 9389 (videos) and 9390 (stills, page checks), recorded in the memory note `headless-chrome-ports`.
