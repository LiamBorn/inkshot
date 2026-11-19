# PARTY / INVITE (your new party screen) in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-17, not published):** `StarterGui.UI.PartyScreen` = this frame (Version "PartyInvite"), PartyUI
parked as `Drafts.PartyScreen_PartyUI`; PC / Console / Mobile device icons for every member. Record: `build/CHANGES.md`.

2026-11-17 · plan (written before the build). **★ picks applied 2026-11-17** (your words: "Add the ★ picks"): every ★ is now the choice and your Figma frame holds them (below).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → NewInkShot `2214:918`):
- **`2292:3354`**, your restyled copy (the group is named "LobbyHUDNewPolished1" in Figma): the blue-sky lobby window, the server
  status line (Los Angeles · 62ms · 60 FPS · Version 0.41), the square overlay, YOUR PARTY, your card + three empty slots,
  SEARCH, ALL / FRIENDS, the red X, and 15 player cards with blue INVITE buttons. You took the dot textures and the scroll bar
  out of this copy; the plan keeps them out.
- `2286:31` "Party Invite" is the board it was copied from (built 2026-11-17 from the other game's screenshot).
- Your message said "Weapons Frame" with a picture of this screen. The WEAPONS frame already got its plan this morning
  (`reference/weapon_loadout_plan/`), so this plan is for the screen in your picture. Say if you meant WEAPONS.

**Motion reference:** none sent, so the controls keep the measured menu pace of your FinalSettings run (every control
≤ 0.3 s, a whole open ≈ 0.7 s after the SPAWN wipe), as the WEAPONS and SELECT A MODE plans did today.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your Figma geometry and art, in Luckiest Guy and
Montserrat, Roblox's own fonts):

| Video | What it shows |
|---|---|
| `tour.mp4` (21.5 s) | Today's lobby → the + next to PLAY → the SPAWN wipe → the open → hover cards → INVITE → SENT → the friend accepts and flies into your party → ALL → scroll → SEARCH "ma" → an empty slot → the X → back in the lobby with your new member in the row |
| `tour_halfspeed.mp4` (43 s) | The same at half speed |
| `invite.mp4` (16 s) | Every INVITE state up close (×1.3): hover + sheen, SENT with the 60 s line, DECLINED (shake), NO ANSWER, accepted (JOINED! + flight), friends IN A MATCH and ON ROBLOX |
| `party.mp4` (17 s) | Your party column: hover, member options (MAKE LEADER / REMOVE), a removal, three friends joining, a full party (every INVITE hides), the crown hopping to a new leader |
| `console.mp4` (17 s) | TV: A on the lobby's +, pad focus on the cards, A invites, RB tabs, Y search (on-screen keyboard), ◀ into your party, B closes |
| `phone.mp4` (15 s) | Phone (844 × 390 pt) touch layout: tap +, tap INVITE, swipe to scroll, tap ALL, tap SEARCH, tap the X |
| `scaling.mp4` (13 s) | The same screen on PC 16:9, ultrawide 21:9, console / TV (title-safe area marked), tablet 4:3 and phone 19.5:9 |

Every number in this plan is the value the videos use. The preview matches your Figma frame at **1.86 / 255** mean difference
(`checks/figma_vs_still.png`, demo `still_figma`).

---

## ★ picks applied (2026-11-17, your words: "Add the ★ picks")

Every ★ in §8 is now the choice. Most of them are behaviour (what the binder does), so your frame changed only where a pick
has a look. Your frame `2292:3354` is still exactly 1920 × 1080; nothing of yours was moved, renamed or deleted.

| Pick | In your Figma frame | Id |
|---|---|---|
| D20 the lobby blurred behind | `World (preview only · D20: the lobby, blurred)`: the lobby capture blurred, radius 50, #BFBFBF 10 px inside (like your Background), right above your untouched Background | `2320:2` |
| D5 / D7 status words | Region "Los Angeles" → **"United States"** (a sample of the live country fallback), "Version 0.41" → **"Version 1345"** (a sample place version); right edges kept | `2292:3402`, `2292:3409` |
| D8 crown from 2 players | hidden `Crown (leader · shows from 2 players · D8)` on your card (tilted −18°, #FFD21F) | `2320:5` |
| D9 device icons | hidden `Device Icons (other devices · D9)`: Console and Phone beside your PC icon | `2320:17` |
| D11 / M9 empty slots | hidden `Slot Hover + (M9)`: the "+" for each empty slot | `2320:21` |
| M2 hover | hidden `Hover Outline` on the Dar card (the card template) | `2320:22` |
| D13 button words | hidden `Invite States (D13)` on the Dar card: SENT (+ the 60 s timer line), JOINED!, DECLINED, NO ANSWER | `2320:40` |
| D12 friends elsewhere | hidden `Where Lines (D12)`: IN A MATCH, ON ROBLOX · not in this server | `2320:43` |
| D19 console | hidden `Pad A` on the Dar card's INVITE and `Pad Glyphs` (LB, RB, Y, B) in the top row | `2320:46`, `2320:76` |
| M6 SEARCH | hidden `Search Focus`: white outline, caret, clear ✕ | `2320:53` |
| D14 member options | hidden `Member Options (M11 · D14)`: MAKE LEADER / REMOVE beside slot 2, LEAVE PARTY beside your card | `2320:63` |
| empty lists | hidden `Empty List` ("NONE OF YOUR FRIENDS ARE ONLINE") | `2320:77` |

Behaviour-only picks (nothing to draw): D1 Version switch, D2 no ink, D3 wipe, D4 status on PC / console, D6 FRIENDS first
(your frame already holds both tab looks), D10 you on top, D15 no count pill, D16 no scroll bar, D17 the toast's spot, D18 touch
layouts, D21 headshots, D22 the X everywhere.

**The videos already show every ★**, so they were not re-rendered (`videos/` is still the first set). One small difference: their
status line keeps your frame's sample words ("Los Angeles", "Version 0.41"); in the game the line shows live data either way.

**Check:** your frame with the picks vs the preview in the same state (`still_figma_picks`): 3.89 / 255 mean difference, most of
it in the blurred lobby (`page/stills/figma_picks_vs_preview.jpg`).

## 1. The pace (no recording this time)

| Rule | Value |
|---|---|
| Any control (hover, press, tab, toggle) | ≤ 0.30 s, Quad / Cubic Out; presses squash 0.92 → 1.06 → 1 in 0.26 s |
| The open | the SPAWN wipe at menu speed (≈ 0.8 s, your 11-06 3× speed), then everything is in ≈ 0.7 s after the reveal |
| Lists (tabs, search) | content first: the old cards go in 0.10–0.12 s, the new ones rise in 25 ms apart |
| Pop-ins (X, tabs, faces, crown, ✕) | Roblox Back Out, ≤ 0.25 s |
| What never happens | no idle loops, no bouncing panels, no ink, no wipe on close; only the search caret blinks while you type |

---

## 2. Your earlier picks this plan keeps

- **10-13 (ui-frame-open-wipe):** menus open with the SPAWN splat wipe; **no wipe on close.** 11-06: the wipe runs 3× faster for menus.
- **11-17 (WEAPONS, "Remove the ink splats within the plan"; SELECT A MODE D8):** **no ink** on this screen. The live PartyUI
  has `InkFx = true` (left-end splats on its tags); this look turns it off (D2). The SPAWN wipe is a wipe, not a splat, so it stays.
- **11-17, your copy of this frame:** the dot textures (ui-resources Halftone by Niki) and the scroll bar are gone. The plan
  doesn't add them back (D16).
- **11-04 (hide-until-usable):** buttons you can't use are hidden, not greyed: INVITE hides when the party is full, while a
  match search runs, and on friends who are in a match.
- **11-08 PartyUI picks (live in WIP):** a party of 4; FRIENDS opens first (D22); anyone in the party may invite
  (`MembersCanInvite` true); the invite lives 60 s (`InviteTtl`); friends not in InkShot get Roblox's game invite (D19); the
  privacy setting (D18); the crown marks the leader; the row next to PLAY shows every head (D15, `RowStyle "Heads"`); the
  invite notification shows over menus (`ToastOverMenus`); P opens and closes; LB / RB (Q / E) switch tabs; Y focuses search;
  B / Backspace closes the options, then the search, then the screen.
- **11-16 (SELECT A MODE D7):** the red X shows on every device. Here the X *is* BACK, so it must.
- **10-05:** your party plays on one team (live MatchFormer).
- **Live Reduce Motion:** your Reduce Motion is on and ignored game-wide; nothing here changes that.

**Reversals of your picks in this plan:** none. Two live behaviours change because your frame draws them differently, both
behind the new look's Version switch (D1): the opening tab stays FRIENDS (live) although your frame shows ALL (D6), and empty
slots show (your frame) where live hides them (D11).

---

## 3. How it will look in Roblox

- **Text:** Luckiest Guy (`Enum.Font.LuckiestGuy`) for the title, names, labels and the X; Montserrat ExtraBold for usernames
  and the status line. The importer keeps your Figma sizes (Luckiest Guy needs its own size factor in the binder's refit;
  live uses FredokaOne's 1.155).
- **Shapes:** every plate is a slanted quad (cards, slots, tabs, SEARCH, the X, INVITE's rim and face). Each is an uploaded
  white picture tinted with `ImageColor3`, so a state change is a colour tween, not a new picture. Card drop shadows are baked
  into a shadow picture under the plate (Roblox has no drop shadow).
- **The square overlay:** a tiled ImageLabel of your ui-resources grid (rotated 11.01°, tile 0.44523) under a UIGradient for the
  measured fade (0 % top-right → 33 % bottom-left, 11 stops).
- **The rounded #BFBFBF window** is your preview frame, not UI: in game the live lobby sits behind, blurred.

### Screen tree

```
StarterGui.UI.PartyScreen   (Version "PartyInvite"; the PartyUI gui parked in Drafts = the rollback)
  DisplayOrder 37 (Menu layer, Order −3), IgnoreGuiInset, ScreenInsets DeviceSafeInsets, ZIndexBehavior Sibling
  Squares        tiled ImageLabel + UIGradient (full screen, outside the board so wide screens fill)
  ServerStatus   Region, Pin, Ping, FPS, Version (the match HUD's ServerStatus module, D4)   [hidden on touch]
  Board          16:9, AnchorPoint 0.5 / 0.5, Position 0.5 / 0.5
    PartyColumn  Title "YOUR PARTY" · Dashes (9) · You { Shadow, Plate, Outline, Avatar, Name, Device, Username, Crown }
                 Slot2..4 { Shadow, Plate (30 % empty → 100 % filled), Outline, Plus, Flash, Member { Avatar, Name, Device, Username, Crown } }
                 Options { MakeLeader, Remove | LeaveParty }
    TopRow       Search { Plate, Outline, Placeholder, Box (TextBox), Caret, Clear } · Tabs { All, Friends, Selector (white) } · Close { Rim, Face, X }
    Grid         ScrollingFrame (clips at the screen's bottom edge) › CardTemplate { Shadow, Plate, Outline, Avatar, Name, Username, Where,
                 Invite { Rim, Face, Sheen, Label, Timer, PadA } }
    Empty        "No players match “ma”" / "None of your friends are online" / "Nobody else is in this lobby yet"
```

### Copy fixes (your frame's placeholders)

| Placeholder | Becomes | Why |
|---|---|---|
| "night" / "@nightycode", the PC icon | your DisplayName / @Name, your device | live data (your frame's names came from the other game) |
| The 15 names, usernames and pictures | the people in this lobby server (ALL) or your online friends (FRIENDS); `AvatarHeadShot` 150 | live data |
| "Los Angeles" | your country until a server-city service exists (D7) | live `ServerRegion` is never written |
| "62ms", "60 FPS" | live ping and FPS, coloured by level (green ≥ 50 FPS, yellow 30–49, red < 30) | the live status helpers |
| "Version 0.41" | "Version <place version>" (D5) | automatic, as your lobby |
| INVITE only | INVITE · SENT · JOINED! · DECLINED · NO ANSWER (D13) | the live card states, in short words that fit the button |

---

## 4. Every element, mapped to the game

✅ live, restyle only · 🆕 small client work · 🔧 a new system. Full map with line numbers: `code_map/CODE_MAP.md`.

| Element | Live code / field | Status |
|---|---|---|
| Lobby behind + blur | `Lighting.PartyBlur` 0 → 12 in 0.15 s (PartyController) | ✅ |
| Square overlay | none on any lobby screen | 🆕 picture + UIGradient |
| Server status line | lobby `HudCorner` (hidden under menus); `GameplayHUDNew.ServerStatus` module reusable | 🆕 (a Root + `ServerStatus.new`) |
| "Los Angeles" | `ServerRegion` read, never written; falls back to your country | 🔧 (D7: keep the country) |
| YOUR PARTY + dashes | `PartyColumn.Header.Title` "PARTY"; dashes new | ✅ text · 🆕 dashes |
| Your card: avatar, name, @username | `Members.Member1` (headshot, DisplayName, "@" .. Name) | ✅ |
| Device icon: yours | `PartyController device()` → PC / Touch / Pad | 🆕 |
| Device icon: other members | nothing replicates another player's device | 🔧 small self-report (D9) |
| Crown | `Member.Crown`, pops 0.25 s Back Out | ✅ (D8: from 2+) |
| Three empty slots | `Member2..4` exist but hide when empty | 🆕 empty look (D11) |
| SEARCH | `Search.Box` TextBox, filters on every keystroke, `ClearBtn` | ✅ (placeholder "SEARCH", plate) |
| ALL / FRIENDS | `Tabs.AllTab` / `FriendsTab`, Q / E / LB / RB | ✅ (white selected plate is new) |
| The X | = `PartyColumn.BackBtn` → `actions.Back`; B / Backspace / P | ✅ (moved + new art) |
| 3-column grid | `InviteColumn.Grid` ScrollingFrame, 3 columns (new card size 275 × 153, pitch 290.88 × 166.56) | ✅ (geometry) |
| Card avatar / name / @username | `CardTemplate` | ✅ |
| Blue INVITE + states | `CardTemplate.Tag` + `PartyModel.tag` (Invite, GameInvite, sent, joined, declined, no answer) | 🆕 look + words (`PartyModel.spec` pins the old words) |
| IN A MATCH / ON ROBLOX | `Where` = InGame / Elsewhere; `ShowInMatch` false today | 🆕 (D12) |
| Member options, LEAVE PARTY | `Options { MakeLeaderBtn, RemoveBtn }`, `LeaveBtn` | ✅ (moved, D14) |
| Count pill "n/4" | `Header.Count` | dropped (D15) |
| Scroll bar | `InviteColumn.Scrollbar` | dropped (D16, your copy) |
| A second look + rollback | no Version dispatcher yet (GamemodesController's `binderModule` is the pattern) | 🆕 |
| Touch layouts | `PartyLayout.touch` rects are PartyUI's | 🆕 |

Counts: ✅ 14 · 🆕 10 · 🔧 2 (the city, other players' devices).

---

## 5. Motion: every tween

The pace rule: every control ≤ 0.30 s; the whole open ≈ 0.7 s after the wipe's reveal. Times are seconds after the moment.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| M1 | Open (after the SPAWN wipe reveals, +0.05) | E2 squares sweep in | 0.36 s Cubic Out |
| | | YOUR PARTY drops in (Y −14 → 0) + fade | 0.15 s Cubic Out, +0.05 |
| | | the 9 dashes draw left → right (X-scale 0 → 1) | 0.10 s Quad Out each, from +0.09, 18 ms apart |
| | | your card slides in (X −40 → 0) + fade 0.12 s; its face pops 0.85 → 1 | 0.24 s Cubic Out, +0.08; face 0.22 s Back Out, +0.18 |
| | | the slots rise (Y +16 → 0) + fade 0.16 s | 0.22 s Cubic Out, +0.15, 50 ms apart |
| | | SEARCH drops (Y −16 → 0) + fade 0.14 s | 0.20 s Cubic Out, +0.06 |
| | | the tabs pop (UIScale 0.8 → 1) + fade 0.12 s | 0.20 s Back Out, +0.10, 40 ms apart |
| | | the X pops (UIScale 0.6 → 1) + fade 0.12 s | 0.18 s Back Out, +0.12 |
| | | the cards rise (Y +30 → 0) + fade 0.14 s; faces pop 0.85 → 1; INVITE slides in (X +18 → 0) | 0.24 s Cubic Out from +0.14 + 45 ms per row + 30 ms per column; face 0.20 s Back Out +0.08; INVITE 0.20 s Cubic Out +0.10 |
| M2 | Hover / pad focus on a card | lifts 4 px, grows 3 %, your white outline (3 px, 4 px out) fades in and settles 0.96 → 1; the face grows 6 % | 0.12 s Quad Out; outline 0.10 s fade + 0.16 s Back Out; face 0.14 s. Leave: 0.10 s |
| M3 | Hover / focus INVITE | grows 6 %, the label lifts 2 px; E3 sheen crosses once | 0.10 s Quad Out; sheen 0.32 s Quad Out |
| M4 | Press INVITE | squash 0.92 → 1.06 → 1; at +0.09 the label folds (Y-scale 1 → 0, 0.08 s Quad In), turns SENT (green), unfolds (0.14 s Back Out); the timer line fades in and drains for 60 s | press 0.06 + 0.10 + 0.10 s Quad Out; line 0.12 s fade, 60 s Linear |
| M4a | The answer: declined | E5: DECLINED in red with a shake (±5 px, 3 swings); after 1.4 s INVITE again (same fold) | shake 0.24 s; fold 0.07 + 0.14 s |
| M4b | The answer: no answer (60 s) | NO ANSWER in grey for 1.4 s, then INVITE | as M4a, no shake |
| M4c | The answer: accepted | E6 (below) | |
| M5 | Tabs | hover grows 5 % + the white outline on the idle tab; press squash; the white plate slides to the other tab and changes width; the labels swap colour (navy ↔ white); the old cards fade; the list scrolls to the top; the new cards rise in (Y +18 → 0, fade 0.12 s, 25 ms apart, ≤ 9 staggered), faces pop 0.9 → 1 | hover 0.10 s; plate 0.18 s Cubic Out; old cards 0.10 s Quad In; new cards from +0.11, 0.18 s Cubic Out; faces 0.18 s Back Out |
| M6 | SEARCH | hover grows 2 % + outline; click: outline stays, the placeholder dims to 40 %, a caret blinks (0.5 s); each keystroke filters: misses shrink to 0.9 and fade, the rest slide to their new places, newcomers fade in; ✕ pops in; ✕ clears | 0.10 s; misses 0.12 s Quad In; slides 0.22 s Cubic Out, 25 ms apart; newcomers 0.14 s fade + 0.18 s Cubic Out from +0.06; ✕ 0.20 s Back Out |
| M7 | Scroll | wheel: one card row per tick; pad: moving focus past the edge scrolls a row; touch: the list follows the finger and settles on the nearest row | 0.18 s Quad Out; touch settle 0.18–0.42 s Cubic Out |
| M8 | The X | hover grows 8 %, the rim brightens (#F21B52 → #FF4F7A), outline; press squash, then M10 | 0.10 s Quad Out |
| M9 | Party slots | hover grows 3 % + outline; an empty slot shows a "+" (UIScale 0.7 → 1) and its plate goes 30 % → 42 %; a click on an empty slot opens FRIENDS with SEARCH focused | 0.10 s; "+" 0.20 s Back Out |
| M10 | Close (X, B, Backspace, P) | the cards drop (Y +24) and fade, last first; your party slides left (X −30) and fades; the header and top row fade; the squares fade; the blur lifts (live 0.15 s); no wipe | cards 0.14 s Quad In, 12 ms apart; party 0.16 s Quad In, 30 ms apart; header 0.14 s (+0.04); squares 0.18 s (+0.12); gone at 0.38 s |
| M11 | Member options | a click on a member's slot (leader only) slides MAKE LEADER (white) and REMOVE (red) out beside it; REMOVE empties the slot and the player's card comes back to the grid; MAKE LEADER hops the crown; your own card's click shows LEAVE PARTY (in a party of 2+) | bars 0.20 s Cubic Out + 0.10 s fade, 40 ms apart; close 0.12 s Quad In; slot empties 0.16–0.18 s; crown hop 0.30 s Cubic In-Out (70 px arc), lands 0.25 s Back Out |
| M12 | Pad focus | the focused thing wears its hover look (M2 / M3 / M5 / M6 / M8 / M9); an A glyph pops on the focused card's INVITE | glyph 0.18 s Back Out + 0.10 s fade |

## 5a. Effects

| # | Effect | Where / Roblox |
|---|---|---|
| E1 | The lobby blurs behind the screen | live `Lighting.PartyBlur` 12 (0.15 s Quad) |
| E2 | The squares sweep in from the bottom-left on open | a UIGradient offset tween on the Squares ImageLabel, 0.36 s Cubic Out |
| E3 | A sheen crosses INVITE on hover / focus | a white gradient frame clipped by the face (CanvasGroup-free: a ClipsDescendants frame), X −60 → 140, 0.32 s Quad Out |
| E4 | SENT: the label folds and unfolds, green, the 60 s line | `ImageColor3` tweens on rim / face, the label's UIScale Y |
| E5 | DECLINED: a short shake | Position offset ±5 px, 3 swings, 0.24 s |
| E6 | Joined: JOINED! on the button; the face flies into your first free slot along a 60 px arc; the card shrinks away; the grid closes the gap; the slot fills (plate 30 % → 100 %, 0.18 s), flashes a white outline (0.25 s), the face pops, the name stamps 1.15 → 1, the username and device fade in; your crown pops on with the first member | flight 0.34 s Cubic In-Out from +0.26; card out 0.16 s Quad In at +0.38; reflow 0.22 s Cubic Out at +0.55; slot at +0.60; crown 0.25 s Back Out at +0.64. The flying face is a clone in a top-level frame |
| E7 | A full party: every INVITE pops away; a free slot brings them back | UIScale → 0 + fade 0.16 s, 15 ms apart; back 0.6 → 1, 0.24 s Back Out |

## 5b. Left out on purpose

Ink of any kind (your 11-17 rule), idle shimmer on cards, bouncing panels, a scroll bar (your copy removed it), the count
pill (the slots show the count), dot textures (your copy removed them).

## 5c. The Luau shape

One `PartyInviteMotion` module holds §5 as data (`Open = { title = { 0.15, "Cubic", "Out", 0.05 }, … }`) beside the binder,
with the switches `Squares`, `Sheen`, `Status`, `Devices`, `Crown`. A `tween(obj, ms, style, dir, goal, delayMs)` helper runs
every row; delays are `task.delay` on the same clock; fades walk each descendant's transparency (no CanvasGroups, so text stays
crisp).

---

## 6. Scaling: PC, console, tablet and phone

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | your board 1:1, `scale = min(W / 1920, H / 1080)`, centred | nothing |
| Ultrawide 21:9 / 4:3 PC | the board centred | the lobby, the blur and the squares fill the whole screen (no bars) |
| Console / TV | the board ×0.92 inside the title-safe area | pad glyphs: LB / RB above the tabs, Y on SEARCH, B on the X, A on the focused INVITE; the status line stays |
| Tablet (touch, ≥ 500 pt tall) | party column on the left at ×0.95; two columns of cards at ×1.18; SEARCH (narrower), the tabs and the X across the top | no status line; tap targets ≥ 44 pt |
| Phone (touch, < 500 pt tall; 844 × 390 pt) | party column at ×0.78 (fills the height) in the left safe area; two columns at ×1.2; the top row at ×1.15, the X at ×0.75 | no status line; usernames on cards 11 pt (your own in the party column 9 pt); INVITE's hit area is the card's whole bottom-right quarter (≥ 44 pt); tabs padded to 44 pt |

### Gamepad graph

- **Open:** from the lobby, D-pad to your party's + and A (live), or P on a keyboard.
- **First focus:** the first card; if the list is empty, SEARCH; else the X.
- **▲▼◀▶** move through the grid (`UiFx.LinkGrid`). ▲ from the top row → the tabs / SEARCH; ◀ from the first column → your
  party column (your card, then the slots); ▶ from your party → the grid.
- **A** invites (on a card), opens options (on a member, leader only), focuses SEARCH (on SEARCH).
- **LB / RB** switch tabs (focus goes to the first card). **Y** focuses SEARCH (Roblox's on-screen keyboard).
- **B** closes the options, then the search, then the screen. **X** is free (unused here).

### Touch

Press on touch-down; drag scrolls; the keyboard opens for SEARCH; no hover look (the outline only shows on a long press).

---

## 7. Building it (when you say go)

1. **Figma:** your copy `2292:3354` is 1920 × 1080 and import-ready (its overlay is inside the Board Clip). The states the
   importer needs as separate art: the white selector tab, the INVITE rim / face (white, tinted per state), a filled slot.
2. **Import** with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts.PartyScreen_PartyInvite`.
3. **A Version dispatcher** in `PartyController.bindScreen` (GamemodesController's `binderModule` pattern): gui `Version
   "PartyInvite"` → a new `PartyInviteScreen` binder with the **same contract** as `PartyScreen` (`bind(gui, actions)`,
   `SetView`, `GetTab`, `GetQuery`, `SetShown`, `PlayIntro`, `Step`, `CycleTab`, `FocusSearch`, `HandleBack`, `Inspect`,
   `Destroy`); `"PartyUI"` → today's binder (the rollback).
4. **The motion module** `PartyInviteMotion` (§5 as data) + `PartyInviteLayout` (§6: board / TV / tablet / phone rects).
5. **🆕 small pieces:** the squares picture + gradient; `ServerStatus.new` on the screen's own Root (D4, D5); your device icon;
   the empty-slot look (D11); the button words + colours in `PartyModel` behind the Version (D13); IN A MATCH / ON ROBLOX
   (D12, `ShowInMatch` true for this look); `InkFx = false` (D2); the toast's anchor while this screen is open (D17).
6. **🔧:** device icons for other members (D9): the client sends its device once (`RequestPartyAction { Action = "Device",
   Kind = "PC" | "Console" | "Phone" }` or a small remote); the server validates the three values and sets a Player attribute
   `Device`; cosmetic only. The city (D7) stays out.
7. **Go live** with `roblox-ui-go-live`: swap the template (PartyUI parked in Drafts), specs pointed at the parked copy where
   they pin the old tree (`Audit/Lobby/PartyCards`, `Social/PartyModel` words, `Social/PartyLayout`, `UIKit/OpenWipe`).
8. **Checks:** the importer's 11 sizes; Studio device emulation (phone, tablet, TV ten-foot) and a gamepad; your Player
   (Reduce Motion on must change nothing); a published two-account test (invite, accept, decline, no answer, full party,
   MAKE LEADER, REMOVE, LEAVE).

---

## 8. Decisions (all ★ chosen 2026-11-17, your words: "Add the ★ picks"; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | How does the new look go in? | ★ A Version switch on `UI.PartyScreen` ("PartyInvite"); PartyUI stays as the one-value rollback | replace PartyUI outright |
| D2 | Ink? | ★ none (your 11-17 rule); `InkFx = false` for this look | PartyUI's left-end splats |
| D3 | Open / close | ★ your SPAWN wipe on open, no wipe on close (10-13) | fade only |
| D4 | The server status line | ★ on this screen on PC and console, as drawn (the match HUD's `ServerStatus` module); hidden on touch | phone too (ping + FPS only) · none |
| D5 | "Version 0.41" | ★ automatic "Version <place version>" (your lobby's D12) | a fixed version string attribute |
| D6 | Which tab opens first? | ★ FRIENDS (your 11-08 D22, live), the last tab kept for the session | ALL, as your frame shows |
| D7 | "Los Angeles" | ★ your country (live fallback) until you approve a server-city service | build it (HTTP + a geo-IP service) |
| D8 | The crown | ★ on the leader once the party has 2+ (as the lobby row); solo shows none, as drawn | always (live) · never |
| D9 | Device icons | ★ for everyone (a small cosmetic self-report) | your own only · none |
| D10 | Card order in YOUR PARTY | ★ you on top (it's your party); the crown shows who leads | live: the leader always in slot 1 |
| D11 | Empty slots | ★ shown faded, as drawn; hover "+", click → FRIENDS + SEARCH | hidden (live) |
| D12 | Friends not in this server | ★ IN A MATCH (orange, small, no button); ON ROBLOX (grey line, INVITE = Roblox's game invite) | hide in-a-match friends (live) |
| D13 | Button words | ★ INVITE · SENT · JOINED! · DECLINED · NO ANSWER (short, they fit) | live long copy ("Click to invite to your party") |
| D14 | Member options | ★ MAKE LEADER / REMOVE slide out beside the slot; LEAVE PARTY on your own card | a LEAVE PARTY bar under the slots |
| D15 | Count pill "n/4" | ★ dropped (the four slots show it) | next to the title |
| D16 | Scroll bar | ★ none (you removed it); the cut bottom row shows there's more | a thin bar while scrolling only |
| D17 | An invite to you while this screen is open | ★ the notification lands in the free strip right of the grid, under the X | under the leaderboard (it would cover the X and status) |
| D18 | Phone / tablet | ★ party column + two big columns of cards (§6) | the board scaled down (usernames ≈ 4 pt on phones) |
| D19 | Console focus | ★ the hover look + pad glyphs, first focus the first card | a separate focus ring |
| D20 | Behind the screen | ★ the lobby blurred (Blur 12, live) + your squares, no dark scrim | also the live 20 % black scrim |
| D21 | Avatars | ★ square `AvatarHeadShot` 150 in your avatar box (no circle) | the live circle crop |
| D22 | The X | ★ on every device (it is BACK here; your SELECT A MODE D7) | touch only |

---

## 9. Files

- `source/figma_frame.png`: your frame `2292:3354` exported before the picks; `source/figma_frame_picks.png` after them (the check targets).
- `work/before_picks/`: PLAN.md and the page before the picks.
- `code_map/CODE_MAP.md`: the read-only survey of the live party code (2026-11-14 dump), with line numbers.
- `preview/`: `partyinvite.js` (the screen: geometry, motions M1–M12, effects E1–E7, layouts), `partyinvite.css`,
  `demos.js` (the videos and stills), `pu.js` / `pu_lobby.js` / `pu.css` (today's lobby, from the PartyUI and SELECT A MODE
  plans; heads may be pictures now), `record.html`; art in `preview/art/` (`frame/background.png` and `frame/overlay.png`
  exported from your frame, `avatars/` = the board's placeholder crops, `lobby/` = today's lobby captures).
- `kit/` (recorder, mp4 tools, fonts: Luckiest Guy, Montserrat, Builder Sans, FredokaOne), `tools/render_videos.sh`.
- `videos/` (the seven videos + posters), `checks/` (Figma vs preview, frame sheets), `page/` (the plan page).
- **Ports:** 9225 (videos) / 9226 (stills, frames, page checks); listed in memory `headless-chrome-ports`.
