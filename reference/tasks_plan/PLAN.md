# TASKS in Roblox: look, motion and scaling plan

2026-11-18 · **round 3: your rebuilt TASKS frame, every text in Luckiest Guy** · **BUILT + LIVE in WIP (2026-11-19, every ★;
not published)**: record `build/CHANGES.md` (on-screen check + live playtest PASSED 2026-11-19 12:31 UTC) ·
Page: https://claude.ai/artifact/1PZLJEd6iRhLfGQXve1wAW ("First plan" → "★ picks applied" → "Your Luckiest Guy frame" →
"Built + live in WIP")

**The ask (2026-11-18):** "Now create a Detailed plan for the new Missions/Tasks using the same skill for the lobby HUD",
with a screenshot of your TASKS frame on the NewInkShot page (copied to `source/round3_2026-11-18/user_screenshot.webp`).
That frame is **the same frame this plan was made for** (`2226:2698`), rebuilt by you today, so this is a new round of the
same plan on the same page, not a second plan. Yesterday's videos and stills are kept (see §9).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → NewInkShot `2214:918`): GROUP "Teleporting" **`2226:2698`**, 1920 × 1080.
- Kept from 11-17: Background `2226:2699` (the baseplate template), World `2291:196` (the blurred lobby + a 22 % scrim),
  Board Clip `2291:198` (it clips the Square Overlay `2226:2792`).
- New today (all `2408:*`): Tasks Panel `2408:1805` (Panel `2408:1806`, Task List (scroll) `2408:1810` with its List Mask
  `2408:1811`, the Scrolled-Out Row `2408:1812`, Weekly Timer `2408:1815`, Task Card · Weekly (selected) `2408:1833`, Divider
  `2408:1875`, Daily Header `2408:1876` with DAILY `2408:1877` and the Refresh Button `2408:1878`, Daily Task 1 (hover)
  `2408:1882`, Daily Task 2 `2408:1942`, Daily Task 3 (scrolled) `2408:2002`, TASKS Banner `2408:2021` with Title
  `2408:2026`), Weekly Card `2408:2027` (Task Title `2408:2032`, Task `2408:2034`, Count `2408:2035`, Progress Bar
  `2408:2036`, Skip Task Button `2408:2039`, WEEKLY Banner `2408:2043`) and the Close Button `2408:2050`.
- The 11-17 layers are **gone** (deleted, not hidden): the old panel / card / X (`2226:2795`, `2226:3017`, `2226:3040`), the
  PASS panel `2291:182` and its REWARDS view `2291:125`, the counters `2291:193`, Weekly 2 / 3 (`2290:29`, `2290:71`), the
  SPECIAL section (`2290:199`…), the hidden CLAIM / CLAIMED and SURE? states, the reroll badge `2291:68`, the game's pictures on
  the tiles and the panels' grain.
- `2214:1324` "Tasks Screen" (the plain 11-16 copy, Titan One) is still on the page and unused.

**Motion reference:** none came with this ask (your frame is a still). The pace stays FinalSettings' measured menu pace, as
in every NewInkShot plan (§1).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your frame's shapes, colours, textures and 2×
pictures, and Roblox's own Luckiest Guy file; round 2's are in `videos/v2_picks_fredoka/`):

| Video | What it shows |
|---|---|
| `tour.mp4` (18.2 s) | Your new lobby (lobby plan §15) → PASS → the SPAWN wipe → the open → point at a task → select it → jump to DAILY → a daily finishes, CLAIM pops up → CLAIM (the coins, gems and XP rise from the tiles) → Refresh (SURE?, the dailies redraw) → SKIP TASK (SURE?, a Quest Reroll draws a new quest) → close back to the lobby |
| `tour_halfspeed.mp4` (36.4 s) | The same at half speed |
| `controls.mp4` (15.6 s) | The timers ticking and turning orange under an hour, every button's hover and press, SURE? letting go after 2 s, a weekly quest finishing while open (paid at once: COMPLETE ✓) |
| `pass.mp4` (15.0 s) | Q / E (LB / RB) jumping WEEKLY → DAILY → SPECIAL → PASS, a daily's CLAIM (+50 PASS XP), the 19 PASS tiers as the list's last section, CLAIM two tiers, the next tier's XP bar, back to WEEKLY |
| `console.mp4` (14.0 s) | Pad: focus moves through the tasks, A selects, ▶ to the task card, Y skips, RB / LB jump sections, X refreshes, B closes; glyphs; the 92 % title-safe board |
| `phone.mp4` (13.4 s) | A phone in its frame: lobby → PASS → the phone layout, taps, a swipe, CLAIM, close |
| `scaling.mp4` (13.0 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and a TV |

Every number in this plan is the value the videos use. Stills: `page/stills/` (`figma_check.jpg` your frame drawn by the
preview, `figma_vs_preview.jpg` side by side, `rest.jpg`, `daily.jpg`, `special.jpg`, `pass.jpg`, `console.jpg`,
`phone.jpg`).

## Your new frame (2026-11-18)

You rebuilt the frame from your 11-16 board: **the same layout, shapes and colours** (every card, banner, tile, button and
the X sits on the pixel it had), **every text now in Luckiest Guy**, and the additions of 11-17 gone. The preview draws it
within **1.8 / 255** of your Figma export inside the board (`page/stills/figma_vs_preview.jpg`; round 2 in FredokaOne was
6.0): what is left is text edges and the X, which is Titan One in your frame (D25).

| | In your 11-18 frame | In this plan |
|---|---|---|
| **Fonts** | Luckiest Guy on 22 of 26 texts; TASKS now has no letter spacing | Luckiest Guy everywhere (D24); 4 leftovers in Titan One follow their twins (D25); TASKS is live text again (D23 moot) |
| **Text case** | your own: "Get 15 wins", "Refresh", "SKIP TASK" | each text keeps its case: Luckiest Guy draws lowercase as small capitals (the lobby round's lesson, Q-D12) |
| **Weekly cards** | one, selected (yellow), as the 11-16 board | **three**: the game has three weekly quests and you picked all three on 11-17 (D3); the frame's card look, 123 px apart |
| **Reward tiles** | the other game's crystal / XP book, named "placeholder" | the game's rewards in your tile colours: coins (orange), gems (your pink), items (purple), PASS XP (your cyan + XP book) (D6, 11-17) |
| **Words** | the other game's "Win 15 Rounds" / "Get 15 wins" | the game's quests; the line under the divider = what it pays (D5, D22, 11-17) |
| **PASS panel, counters, reroll badge** | not in the frame | **off** (your frame): the season's tiers move to the end of the list (D12), what a CLAIM pays rises from its tiles (D14), SKIP TASK has no badge (D9) |
| **SPECIAL, CLAIM, SURE?, CLAIMED** | not drawn (below the fold / hidden states) | kept from 11-17 and your Missions rules: SPECIAL after DAILY, CLAIM hidden until done, SURE? for 2 s (D7, D10, D11) |
| **The scrolled-out row** under the banner | drawn (two edge bars) | the list opens at its top, so nothing is scrolled out yet; real rows show their edges as they scroll (11-17 copy fix) |
| **The panels' grain** | gone | off (D26) |
| **Blurred lobby, square overlay, red X, timers, Refresh, SKIP TASK, outlines** | kept | kept, as drawn |

**Your pictures, exported 2× with transparency** (`preview/art/figma2x/`, read-only renders of your layers, nothing written
to Figma): the stopwatch (timer and card sizes), crystal and XP book (placeholders), the TASKS and WEEKLY banner shapes and
stripes, the card frame (plain, selected, hover), the card body, both progress bars, the gem and XP tiles, Refresh's rim and
face, SKIP TASK's rim and face, the X's rim and face. Frame-aligned at 1×: the World (`figma1x/world.png`) and the Board
Clip overlay (identical to round 1's, 0.05 / 255). The preview uses the stopwatches and the placeholder icons from these
pictures; shapes stay SVG polygons on the frame's own numbers (same pixels, and they can change colour for SURE?).

---

## 1. The pace (no recording with this ask)

| Moment | Rule (FinalSettings' measured Mamba recording, 2026-11-02, and every NewInkShot plan since) | This plan |
|---|---|---|
| A control reacts (hover, press, focus) | ≤ 0.3 s, nothing bounces but small buttons | hover 0.12 s Quad Out, press 0.06 in + 0.14 s Back Out |
| A whole open | ≈ 0.7 s after the SPAWN wipe reveals | ≈ 0.6 s (the last row lands at 0.60 s; the bars finish filling and the shine ends at 0.90 s) |
| Rows in a list | 33–40 ms apart, ~0.2 s each | 40 ms apart, 0.22 s Cubic Out |
| Content swaps | out ≈ 0.12 s, in ≈ 0.18 s | the task card: 0.12 s out, 0.18 s in |
| At rest | nothing moves (no idle loops, no pulsing) | only the countdowns tick, once a second |

## 2. Your earlier picks this plan keeps (and what your new frame changes)

Kept:
- **10-13:** menus open behind the SPAWN splat wipe (`UiScreens.OpenWipe`, Speed 3 / Hold 0.1 since 11-06). TASKS keeps it (E1).
- **11-03 Missions D1 + 11-12:** the lobby **PASS** tab opens the page; so do the Missions panel's VIEW ALL MISSIONS today and
  the new lobby's quest rows when it is built (lobby plan §15, Q-D2). TASKS takes that place (D1).
- **11-03 D2:** 6 daily challenges a UTC day at Easy targets. **D3:** a CLAIM step: dailies, specials and tiers pay only when claimed (D7).
- **11-03 D4:** RESET redraws the unfinished dailies once a day after a SURE? press (2 s). It is your **Refresh** button (D10).
- **11-03 D5:** SPECIAL = complete 3 dailies, complete all 3 weekly quests (D11). **D7:** the 19-tier season track (D12). **D8:** gems stay.
- **11-04:** CLAIM is **hidden until a task is done, then pops up** (M8). **Hide-until-usable:** Refresh after use and SKIP
  TASK with no Quest Reroll are hidden, not greyed.
- **11-05:** daily "Quest Completed" banners stay hidden while the page is open.
- **10-10 weekly quests:** 3 a week (Easy / Medium / Hard), paid the moment they finish; the **Quest Reroll** swaps one (SKIP TASK, D9).
- **11-17 (WEAPONS):** no ink on new menus (D13). **11-04 / 11-06:** hover keeps the Figma colours (motion only), a calm screen at rest.
- **11-17 "Add the ★ picks":** D1, D3–D11, D13, D15–D22 stay as you chose them (§8).

Changed by your 11-18 frame (each said here, each one value away; the 11-17 look is `videos/v2_picks_fredoka/` and
`preview/tasksscreen_v2_picks_fredoka.js`):
- **Fonts: Fredoka / FredokaOne (D2) → Luckiest Guy** for every text (D24).
- **The PASS panel (D12, 11-17) → not in your frame.** The season's 19 tiers become the list's last section (D12 ★ 11-18);
  your 11-05 "keep the Koi Crate" portrait was on that panel: the Koi Crate stays as tier 19's reward.
- **The coins / gems counters (D14, 11-17) → not in your frame.** What a CLAIM pays rises from its tiles; the lobby's own
  counters count up when you are back.
- **The ×N reroll badge on SKIP TASK (D9, 11-17) → not in your frame.**
- **The panels' 4 % grain → not in your frame** (D26).
- **TASKS as one picture (D23, 11-17) → moot:** your new TASKS has no letter spacing, so it is live text.

Reversals from the live Missions page (unchanged since 11-17; whole-page rollback = today's look parked as `Drafts.PassScreen_Missions`):
BACK bottom-left → the red X top-right (D17); the opaque yellow background → the blurred lobby (D15); REWARDS / CHALLENGES
tabs → one scrolling list with sections; the coin chip on every row → two reward tiles per card (D6); the Missions ink set → none (D13).

## 3. How it will look in Roblox

**How the importer draws it**
- **Text:** `Enum.Font.LuckiestGuy` at your sizes. Roblox's Luckiest Guy file measures the same as Figma's (its line box is
  exactly 1 em: ascent 1440, descent 608 of 2048 units), so **TextSize = your Figma size, rounded** (no 1.21 factor as with
  FredokaOne). Each text keeps its own case. TextLabels can't space letters, so your three small spacings (+1.15, +0.49,
  −1.34 px) are dropped. Outlines = UIStroke (Border, outside): TASKS / WEEKLY / the timer navy #134B7C 3.5, DAILY #111111 4,
  Refresh #8E8E8E 2.5, SKIP TASK / CLAIM #16692A 2.5, amounts #262626 2.2. Hard shadows (TASKS 0,3 navy 60 %, DAILY 3,3 black)
  = a second TextLabel offset behind; soft shadows (timers, the task title) = the same at 35 % (Roblox has no blur).
- **Slanted shapes** (card frames, card bodies, banners, buttons, the X): your 2× pictures, one per shape and state, 9-sliced
  where they stretch (the card body sideways only). The yellow (selected) and white (hover / focus) outlines with their glow
  are their own pictures, faded by ImageTransparency (`card_frame_selected.png`, `card_frame_hover.png`).
- **Progress bars:** the slanted track picture + a fill picture inside a ClipsDescendants frame whose width tweens.
- **Textures:** the square overlay = a tiled ImageLabel (ScaleType Tile, 40 px tiles) rotated 11° in a full-screen clip with
  a UIGradient fade (your Board Clip); the banner stripes = one ImageLabel per banner, rotated −67°, clipped to the banner,
  20 %. No grain (D26).
- **Icons:** the stopwatch is your picture; coins, gems, 2× XP Boost, 2× Coin Boost, Quest Reroll, crates and the Koi Crate
  are the game's own asset ids (ConsumableConfig icons, the lobby's coin / gem); PASS XP keeps your XP book on your cyan tile.

**Screen tree** (the live `PassScreen`; the root frame keeps the name `Missions` because PassController, the lobby's routing
and the banner rule look for it by name)

```
PassScreen (ScreenGui · Version "Tasks" · DisplayOrder 39 · IgnoreGuiInset · ScreenInsets None · ResetOnSpawn false)
└─ Missions (Frame, 1 × 1)
   ├─ Scrim (Frame, #06061A, BackgroundTransparency 0.78)          + Lighting.BlurEffect "TasksBlur" Size 0 → 12
   ├─ Overlay (Frame, ClipsDescendants)  └─ Squares (ImageLabel, Tile 40 px, Rotation 11, UIGradient fade)
   └─ Board (Frame 1920 × 1080, AnchorPoint 0.5 / 0.5, Position 0.5 / 0.5, UIScale = Fit)
      ├─ List (Tasks Panel): Panel (#303034, 0.4), Clip (ScrollingFrame 772.8 × 686.2, scroll bar 6 px) { Tasks {
      │     WeeklyTimer, Card ×3, Divider, Header "DAILY" { Refresh }, DailyRow ×6 { Timer, Card }, Divider,
      │     Header "SPECIAL", Card ×2, Divider, Header "PASS" { TierInfo }, TierCard ×19 } }, Banner { Shape, Stripes, Title }
      ├─ Detail (Weekly Card): Panel, Banner { Shape, Stripes, Kind, Time }, Body { Title, Divider, Pays, Count,
      │     Bar { Track, Fill } }, Action { SKIP TASK | CLAIM }
      ├─ Close (X)
      └─ FlyLayer (the rising reward words)
   Card = { Frame, Selected (yellow), Hover (white), Body, Icon (stopwatch | tier ring), Task, Count, Bar { Track, Fill },
            Reward1 { Tile, Icon, Amount }, Reward2 { … }, Claim (hidden until done), Claimed (hidden), Shine }
```

**Roblox text sizes** (Luckiest Guy; board px at 1080p; each from its node in your frame)

| Text | Your frame | TextSize | | Text | Your frame | TextSize |
|---|---|---|---|---|---|---|
| TASKS | 73.82 | 74 | | WEEKLY / DAILY / SPECIAL / PASS (task card) | 53.25 | 53 |
| 5 DAYS 8 HOURS | 38.18 | 38 | | 128:22:46 (the task card's time) | 46.01 | 46 |
| Task (a card) | 30.41 / 31.63 / 31.23 | 31 (shrinks to fit 360 px) | | Task title | 58.46 | 58 (shrinks to fit 513 px) |
| Count | 21.33 / 22.38 | 22 (phone ×1.35, tablet ×1.2, TV ×1.15) | | Pays line | 29.19 | 29 (shrinks to fit 513 px) |
| Amount | x 17.6–20.5 + digits 24.4–28.4 | 25, the x at 72 % (RichText) | | Task card count | 23.99 | 24 |
| DAILY / SPECIAL / PASS | 44.6 | 45 | | SKIP TASK / CLAIM | 30.32 | 30 |
| Refresh | 25.55 | 26 | | X | Titan One 71.74 | Luckiest Guy 70 (ink 50 px, as yours) |
| Day timer | 44.76 | 45 | | TIER 4/19 (PASS header) | (5 DAYS' style) | 38 |

**Copy fixes** (the frame's words are the other game's)

| Your frame | Becomes | Why |
|---|---|---|
| "Get 15 wins 1/15", "Get 3 wins 0/3", "Get 30 kills 0/30" | the game's quest texts and counts: weekly "Win 15 rounds 6/15", "Get 20 assists 3/20", "Ink 6,000p of turf 3,100/6,000"; daily "Splat 20 enemies 12/20", "Ink 1,000p of turf 450/1,000" … | QuestCatalog templates (D22); the demo matches your new lobby's sample rows |
| "Win 15 Rounds" (big title) | the task's own text | one text per task (D5) |
| "Get 15 wins" (under the divider) | what it pays: "+250 coins · +2× XP Boost" | the useful second line (D5) |
| gems x60 / XP x100, gems x8 / XP x50 | dailies coins x250 + gems x10; weeklies coins x250 / x500 / x1,000 + the slot's item x1; Daily3 coins x500 + XP x100 | the live rewards (D6) |
| "Weekly" | WEEKLY | caps like TASKS / DAILY |
| the scrolled-out row (two edge bars) | not drawn at rest | the list opens at its top |
| "128:22:46", "5 DAYS 8 HOURS", "8:22:47" | kept, counting to the real resets (Monday / 00:00 UTC) | your formats |

## 4. Every element → the game

Status: ✅ live · 🆕 small client work · 🔧 a new system. Field names from `code_map/CODE_MAP.md` (dump of 11-14;
**re-checked 11-18: no Missions, quest, reroll or PASS code changed since**; later builds touched only Inventory's unequip,
Weapons, Pick A Map and Party Invite).

| Element | Game field / system | Default · range | Status |
|---|---|---|---|
| The screen | `UI.PassScreen`, frame `Missions`, Version "Tasks" (today "Missions"); PassController binds by frame name | DisplayOrder 39 | ✅ (a Version branch 🆕) |
| Ways in | lobby PASS tab; Missions panel VIEW ALL MISSIONS (today); the new lobby's quest rows (lobby §15, Q-D2); `LobbyController:OpenScreen("Pass")` | at the top (D27) | ✅ |
| Weekly timer "5 DAYS 8 HOURS" / "128:22:46" | `QuestController:GetQuests().ResetsAt` (Monday 00:00 UTC), `Workspace:GetServerTimeNow()` | — | ✅ (formats 🆕) |
| Weekly cards ×3 | `QuestController:GetQuests().Slots` { Tier, Text, Target, Progress, Reward { Kind, Amount }, Done } (no Changed signal: poll while shown, as PassController does) | Easy / Medium / Hard | 🆕 (today's page lists none) |
| Weekly rewards | coins 250 / 500 / 1,000 by tier, paid at completion + slot item ×1 (1 XpBoost, 2 CoinBoost, 3 QuestReroll; ConsumableConfig.QuestRewards, not in the view) | — | ✅ (showing the item 🆕) |
| Daily cards ×6 | `MissionsController:GetView().Daily` { Slot, Id, Title (UPPER), Progress, Target, Coins, Gems, Done, Claimed } | 6 a UTC day | ✅ (sentence-case text 🆕: the view uppercases it) |
| Daily rewards | 250 coins + 10 gems + 50 PASS XP (`MissionsConfig.Xp.Daily`, client-readable) | — | ✅ |
| Day timers "8:22:47" | `view.ResetsAt` (00:00 UTC), one time for every daily; `view.Day`, `view.ResetUsed` | — | ✅ (H:MM:SS 🆕) |
| CLAIM | `RequestClaimMission { Kind = Daily / Special / Tier, Slot }` → MissionClaimResult { Coins, Gems, Xp, ItemId, Amount } | idempotent | ✅ |
| Refresh | today's RESET: `MissionsController:Reset()` → `RequestMissionsReset { Day }`, once a UTC day, unfinished + unclaimed dailies; SURE? 2 s | 1 a day, free | ✅ (restyle 🆕) |
| SKIP TASK | Quest Reroll: `RequestUseItem { ItemId = "QuestReroll", Slot }` (unfinished weekly only) → UseItemResult | 1 reroll | ✅ server; a per-quest slot 🆕 (`InventoryController:RequestUse("QuestReroll", slot)` takes it; today's UI picks the first) |
| Rerolls owned | `ProfileView.Consumables.QuestReroll`; from weekly slot 3, PASS tier 5, the Shop's Quest Reroll ×5 (250 gems: no Robux product) | 0–999 | ✅ |
| Selecting a task + the task card | none today (cards take hover / focus only) | — | 🆕 |
| SPECIAL ×2 | `view.Special` Daily3 (500 coins, +100 XP), Weekly3 (1,000 coins + 25 gems, +100 XP) | — | ✅ |
| PASS section + 19 tiers | `view.Track` { Tier, Tiers, Xp, TierXp, Claimable, Rows { Tier, Name, Kind, ItemId, Amount, Reached, Claimed } } | 19 × 200 XP | ✅ (as list rows 🆕) |
| What a CLAIM pays | MissionClaimResult's Coins / Gems / Xp / ItemId → the rising words; the lobby's counters count up when you're back | — | ✅ (words 🆕) |
| The X | the Back path (`actions.Back` → `LobbyController:Back`) | — | ✅ (X 🆕) |
| Banner while open | daily "Quest Completed" banners skipped while `Missions` shows | — | ✅ |

**Developer products / new server work:** none on the ★ path. Refresh is free once a day (live). SKIP TASK spends a Quest
Reroll (live; sold in the Shop for gems). 🔧 only if you pick an alternative: a paid extra Refresh or a Robux skip (a new
developer product + a server rule), a daily SKIP (a new remote), own timers per task, gems / XP on weekly quests, auto-pay
instead of CLAIM.

## 5. Motion: every tween

**Pace rule:** every control ≤ 0.3 s; a whole open ≈ 0.6 s after the wipe reveals (bars and the shine by 0.9 s); rows 40 ms
apart; nothing moves at rest except the countdowns. Times are TweenInfo seconds (time, EasingStyle, EasingDirection, delay
from the moment).

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (the wipe's reveal + 0.05 s) | blur 0 → 12 + scrim | 0.22 Quad Out |
| | | the square overlay fades in and slides (−24, +14) px → 0 (E3) | fade 0.30 Quad Out, slide 0.40 Cubic Out |
| | | the TASKS panel: fade + slides in from the left 60 px; the banner stripes slide 60 px → 0 | 0.20 Quad Out + 0.28 Cubic Out; stripes 0.42 Cubic Out |
| | | each visible row (timer, card, header, divider): fade + 24 px from the right | 0.22 Cubic Out, 0.10 + 40 ms × n |
| | | each visible bar fills 0 → its value | 0.40 Cubic Out, 0.22 + 40 ms × n |
| | | the task card (0.06): fade + 60 px from the right; its words rise 10 px (0.18) | 0.20 Quad Out + 0.28 Cubic Out; words 0.22 Cubic Out |
| | | the action button (SKIP TASK / CLAIM) pops UIScale 0.6 → 1 | 0.24 Back Out at 0.24 (fade 0.12) |
| | | the X pops UIScale 0.6 → 1 | 0.24 Back Out at 0.12 |
| | | the selected card's shine crosses once (E5) | 0.45 InOut Cubic at 0.45 |
| **M2** | Point at a task / pad focus | your white outline fades in, the card grows 1.5 % (UIScale) | 0.12 Quad Out (both ways) |
| **M3** | Select a task (click, tap, A) | the old yellow outline fades; the new one fades in and the card pops 2 %; the shine crosses | outline 0.15 Quad Out, pop 0.22, shine 0.45 InOut Cubic at 0.06 |
| | | the task card: words fade out + rise 12 px; new words come up 12 px; the bar refills from 0; its banner pops 4 % when the kind changes; the action button pops back if the task has one | out 0.12 Quad In, in 0.18 Cubic Out at 0.13; bar 0.30 Cubic Out; button 0.24 Back Out |
| **M4** | Press any button | UIScale 1 → 0.94 → 1 | 0.06 Quad In, 0.14 Back Out |
| **M5** | Point at a button / pad focus | grows 5 % (the X 6 %); the colours stay yours | 0.12 Quad Out |
| **M6** | Refresh | 1st press: the face turns orange, "SURE?" (2 s, then it lets go); 2nd press: every unfinished daily folds (UIScale Y 1 → 0) and unfolds as a new one, 40 ms apart; Refresh shrinks away and stays hidden until 00:00 UTC | colour 0.15 Quad Out; fold 0.16 Quad In, unfold 0.20 Back Out; hide 0.16 Quad In |
| **M7** | SKIP TASK | 1st press: orange, "SURE?" (2 s); 2nd press: the selected weekly folds and unfolds as a new quest of the same tier, its bar refills, the shine crosses; hidden when no Quest Reroll is left | as M6 |
| **M8** | A task finishes while open | the count pops 18 %, the bar fills; a daily / special / tier: CLAIM pops up over the bar (your 11-04 rule); a weekly: paid at once, COMPLETE ✓ + what it pays rises (M9) | count 0.18; bar 0.30 Cubic Out; CLAIM UIScale 0 → 1 0.28 Back Out at 0.38 (fade 0.12) |
| **M9** | CLAIM (card or task card) | press; what it pays rises from its tiles as words with their icon ("+250" with the coin, "+10" with the gem, "+2× XP Boost"), each 34 px above the last and 0.12 s later, 60 px up over 0.9 s; "+50 PASS XP" fills the next tier's bar in the PASS section; CLAIM shrinks away; CLAIMED ✓ pops in; the card greys | rise 0.9 s Cubic Out (pop-in 0.3 s Back Out, fade the last 30 %); XP bar 0.30 Cubic Out at 0.5; CLAIMED 0.24 Back Out |
| **M10** | Scroll (wheel step, drag, right stick) | the list moves; its edges fade 28 px while there is more; a 6 px bar shows while it moves | 0.30 Cubic Out; bar in 0.12, out 0.40 after 0.7 s |
| **M11** | Countdowns | the digits change once a second; a day timer turns orange as it reads 0:59:59 (E7) | — |
| **M12** | Close (X, B, Backspace, Esc) | press; both columns slide out 40 px and fade; the X shrinks; the overlay fades; the blur lifts (12 → 0) over the lobby, whose HUD returns; **no wipe on close** | 0.20 Cubic In; X 0.16; blur 0.22 Quad Out |
| **M13** | ~~VIEW ALL / back (PASS)~~ | moot since 11-18: your frame has no PASS panel; the tiers are the list's last section (M14) | — |
| **M14** | 🆕 11-18 · Jump to a section (Q / E, LB / RB) | the list scrolls so the section's header sits 36 px under the top edge (clear of the fade); the header pops 6 % | 0.35 Cubic Out; pop 0.20 at 60 % of the scroll |

**The Luau shape.** One `TasksMotion` module holds this table as data, plus the switches. Rows fade with the Missions
`fadeTree` helper on each descendant's transparency (no CanvasGroups, so text stays crisp):

```lua
-- TasksMotion.lua (data; the binder plays it)
TasksMotion.Open = { Blur = { 0.22, "Quad", "Out" }, RowStagger = 0.04, Row = { 0.22, "Cubic", "Out", Offset = 24 }, ... }
TasksMotion.Jump = { 0.35, "Cubic", "Out", HeaderGap = 36, Pop = 0.06 }
TasksMotion.Rise = { Time = 0.9, Distance = 60, Gap = 34, Stagger = 0.12 }
local function tween(obj, t, style, dir, goal, delay)
	local info = TweenInfo.new(t, Enum.EasingStyle[style], Enum.EasingDirection[dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

**Left out on purpose:** idle motion (pulsing CLAIMs, drifting stripes, a ticking stopwatch hand), bounces on whole panels,
confetti, ink (D13). Reduce Motion is on in your own Player and changes nothing here (ignored game-wide since 10-12).

### 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | SPAWN splat wipe on open (your 10-13 pick) | lobby → TASKS | `UiScreens.OpenWipe` (Speed 3, Hold 0.1); M1 starts at its reveal |
| E2 | The lobby behind | while open | `Lighting.BlurEffect` Size 0 → 12 + a 22 % scrim (your frame's World) |
| E3 | Squares sweep in | open | the overlay's ImageLabel offset + transparency tween |
| E4 | Stripes slide in | open (both banners) | each stripe ImageLabel's Position tween |
| E5 | Card shine | open, select, skip | `UI.CardShine` (your Legendary card shine), once, 0.45 s |
| E6 | What a CLAIM pays rises from its tiles (rewritten 11-18: no counters on this page) | CLAIM, a weekly finishing, a tier claim | FlyLayer TextLabels (Luckiest Guy 32, #1B1B1B outline 2.5) + the icon; the lobby's counters count up on return (lobby §15) |
| E7 | Under one hour | day timers | TextColor3 → #FFB23F as it reads 0:59:59 |
| E8 | Faded list edges + a thin scroll bar | while there is more to scroll | two gradient frames in the panel colour; ScrollBarImageTransparency tween |
| E9 | Hover / focus outline | cards | your white outline picture |
| E10 | SURE? | Refresh, SKIP TASK | face picture swap to orange #FFC04A → #F2901E, label "SURE?" (outline #8A4A06), 2 s |

## 6. Scaling: PC, console, tablet and phone

**Board rule:** the 1920 × 1080 board, AnchorPoint 0.5 / 0.5, UIScale = min(W / 1920, H / 1080) (× 0.92 on a TV); the blurred
lobby and the square overlay always fill the whole screen.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board at 100 % | — |
| Ultrawide 21:9 / 32:9 | the board centred at full height | the lobby + overlay fill the sides; no bars |
| Console / TV | the board × 0.92 (title-safe) | pad glyphs (B on the X, X on Refresh, Y on SKIP TASK, LB / RB on the banner); counts ×1.15; your white outline is the focus ring on cards, a white 4 px ring on buttons |
| Tablet 4:3 (touch, ≥ 500 pt tall) | the board at 56 % | counts ×1.2, amounts ×1.15; invisible 44 pt touch areas on Refresh, SKIP TASK and CLAIM |
| Phone 19.5:9 (touch, < 500 pt tall; 1097 × 507 canvas = 844 × 390 pt) | the list on the left at 60 % (full height), the task card on the right at 80 % (centred), the X top-right at 62 % | cards 63 px = 48 pt tall, task text 18.6 px ≈ 14 pt, counts ×1.35, amounts ×1.3; Refresh / SKIP / CLAIM get 44 pt touch areas; the list scrolls by swipe with faded edges |

**Gamepad graph:** focus starts on the first live CLAIM, else the selected task (the live rule). ▲ ▼ move through the cards in
list order (weekly → daily → special → PASS; the list scrolls to keep the focused card in view); A selects a card or presses
the focused button; ▶ from a card goes to the task card's button (SKIP TASK / CLAIM), ◀ comes back; X = Refresh (twice for
SURE?), Y = SKIP TASK (twice), LB / RB (and Q / E) jump to the previous / next section (M14), B closes. Pad X is the live RESET
binding (`MissionsPadReset`, CAS 3101); B / Backspace / Q / E / LB / RB are the lobby's own (CAS 3050).

**Touch:** a tap presses on touch-down (M4) and selects on release; no hover; the list follows the finger and settles in 0.3 s.

## 7. Building it (when you say go)

1. **Figma:** nothing to change for the build: the importer reads your 11-18 frame as it is (`--board`, Board Clip in place).
   If you want the 4 Titan One leftovers to match before the import, set them to Luckiest Guy (D25); otherwise the build does.
2. **Import** with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts` (Luckiest Guy = `Enum.Font.LuckiestGuy`,
   TextSize = Figma size), then build the runtime template under `PassScreen` with the root frame named `Missions` and gui
   Version "Tasks"; the three weekly cards, the SPECIAL and PASS sections and the hidden CLAIM / CLAIMED / SURE? states come
   from templates of your frame's card, header and buttons.
3. **Binder** `PassController.Tasks` beside `PassController.Missions`, same actions and methods (`SetData`, `ClaimResult`,
   `ResetResult`, `Shown`, `Hidden`, `Step`, `GetDefault`, `CycleTab` → sections, `HandleBack`, `Press`, `Inspect`); PassController
   picks the child module by Version (one branch). New feeds: `QuestController:GetQuests()` (weekly rows, polled while shown),
   `UseItemResult` (SKIP TASK). No LobbyController edit (195 / 200 locals).
4. **Motion:** `TasksMotion` (§5 as data) with the switches `InkFx = false`, `Shine`, `Overlay`, `TimerWarn`, `EdgeFade`,
   `PassSection = true`, and the 11-17 looks one value away: `PassPanel = false`, `Counters = false`, `RerollBadge = false`,
   `Grain = false`, `WeeklyCards = 3`.
5. **🆕 small client work:** the per-quest reroll slot; the sentence-case daily text in MissionsView (Luckiest Guy keeps the
   case); the H:MM:SS / days formats; the weekly slot items from ConsumableConfig.QuestRewards; the PASS rows from `view.Track`;
   the rising reward words from MissionClaimResult; (D28) the lobby's quest rows passing the quest to select.
6. **🔧 systems:** none for the ★ path.
7. **Go live** with `roblox-ui-go-live`: park today's look as `Drafts.PassScreen_Missions` (the Missions specs look for that name
   first), keep `Drafts.PassScreen_QuestsPass`; a TASKS swap.lua / rollback.lua of its own (the 11-04 rollback refuses after a swap).
8. **Checks:** the importer's 11 sizes; Studio device emulation (phone needs the binder's `SetDevice`); gamepad emulation; your
   own Player (Reduce Motion on: nothing changes); specs: a `Lobby/TasksScreen` spec (layouts PC / ultrawide / TV ×0.92 + glyphs /
   phone / tablet, pad graph, sections, M1–M14), MissionsRouting and PassScreen still green, Contracts unchanged (no new remote: still
   19), UiScreens still 27 screens.

## 8. Decisions (★ = recommended; the videos show the ★)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | What is TASKS? | ★ the new look of the live **Missions page** (PassScreen Version "Tasks"; today's look parked = the rollback); PASS, VIEW ALL MISSIONS and the new lobby's quest rows open it (11-17, kept) | a separate 28th screen · weekly quests only |
| D2 | The font | **moot since 11-18:** your frame is Luckiest Guy (D24) | — |
| D3 | How many weekly cards? | ★ all **3** weekly quests under the one week timer, the first selected on open (your 11-17 pick; your new frame draws one, as the 11-16 board did) | one (your frame exactly: the other two weekly quests would show nowhere on this page) |
| D4 | Daily timers | ★ a timer above **every** daily card, as drawn; all count to 00:00 UTC (kept) | one timer beside DAILY · own timers per task (🔧) |
| D5 | The task card's words | ★ big title = the task; the line under the divider = **what it pays** (kept) | a name per quest template (🔧) · repeat the task |
| D6 | Reward tiles | ★ the game's rewards in your tile colours: dailies **coins** (orange) + **gems** (your pink); weeklies coins + the slot's **item** (purple); PASS XP = your cyan XP-book tile (Daily3) (kept) | your crystal + XP tiles only (hides coins, the biggest reward) |
| D7 | CLAIM | ★ **keep** CLAIM: hidden until done, then it pops up over the bar (your 11-04 rule); also on the task card (kept) | auto-pay at completion (🔧 server rule) |
| D8 | Selecting | ★ click / tap / A **selects** (your yellow outline + shine), the task card shows it; hover / focus = your white outline (kept) | no selection |
| D9 | SKIP TASK | ★ weekly quests: spends **one Quest Reroll on that quest** after SURE? (2 s); hidden with none left; **no ×N badge** (not in your 11-18 frame) | the ×N badge back (11-17) · with none left it reads GET REROLLS → the Shop's Quest Reroll ×5 (250 gems) |
| D10 | Refresh | ★ = **today's RESET** (SURE? 2 s, redraws the unfinished dailies once a UTC day), then **hidden** until 00:00 UTC (kept) | dimmed with a deny shake |
| D11 | SPECIAL | ★ its own section after DAILY, the same cards + CLAIM (kept; below the fold in your frame) | drop it from the page (claim-only rewards need a home) |
| D12 | The season track | ★ **11-18: the 19 tiers as the list's last section** ("PASS · TIER 4/19", the same cards with a tier ring, CLAIM on reached tiers, the next tier's XP bar): your frame dropped the PASS panel | the 11-17 PASS panel back above the task card · no tiers on this page (then tier rewards can't be claimed anywhere) |
| D13 | Ink | ★ **none** (your 11-17 WEAPONS removal); the SPAWN wipe stays (kept) | the Missions ink set |
| D14 | Coins / gems | ★ **11-18: no counters on this page** (your frame): what a CLAIM pays rises from its tiles; the lobby's counters count up when you're back | the 11-17 counters top-right ("+" → Shop packs) |
| D15 | Behind the screen | ★ the **lobby blurred** (Size 12) + a 22 % scrim (your frame's World, kept) | today's opaque yellow background |
| D16 | The square overlay | ★ keep it, full screen, fading from the bottom-left; it sweeps in on open and stays still (kept) | drop it |
| D17 | Close | ★ the red **X** on every device (+ B, Backspace, Esc); no wipe on close (kept) | BACK bottom-left (today) |
| D18 | Phone | ★ list left (60 %), task card right (80 %, centred), X top-right; small texts a step bigger; 44 pt touch areas | one column, the task card as a sheet on tap |
| D19 | Console | ★ the §6 pad graph: A / X / Y / B, LB / RB sections, ▶ to the task card; focus on the first CLAIM, else the selected task | — |
| D20 | Shine | ★ the **CardShine** sweep once over the selected card (open, select, skip) (kept) | none |
| D21 | Timer warning | ★ a day timer turns **orange** as it reads 0:59:59 (kept) | always white |
| D22 | Task words | ★ the game's quest text in **its own case** (your frame's "Get 15 wins"; Luckiest Guy draws lowercase as small capitals); dailies need the plain text in MissionsView (🆕) | today's UPPER daily titles |
| D23 | TASKS as a picture | **moot since 11-18:** your new TASKS has no letter spacing → live text, LuckiestGuy 74 | — |
| D24 | 🆕 11-18 · fonts | ★ **your frame: Luckiest Guy for every text**, `Enum.Font.LuckiestGuy` at your sizes (TextSize = Figma size, rounded); no letter spacing (TextLabels can't) | — |
| D25 | 🆕 11-18 · 4 texts still in Titan One (Daily Task 2's "x8" / "x50", the third "8:22:47", the X) | ★ **Luckiest Guy** like their twins (they look missed in the font change; Roblox has no Titan One): the X at 70 with its ink as tall as yours | keep Titan One: the X as a picture, the others too |
| D26 | 🆕 11-18 · the panels' 4 % grain (gone from your frame) | ★ **stays off** | back on both panels |
| D27 | 🆕 11-18 · where PASS opens TASKS | ★ **at the top** (today's rule: every open starts at the top) | scrolled to the PASS section |
| D28 | 🆕 11-18 · the new lobby's quest rows (lobby plan §15, Q-D2) | ★ open TASKS with **that quest selected** and scrolled into view (🆕: pass the quest id) | at the top, like PASS |

## 9. Files

| Path | What |
|---|---|
| `PLAN.md` | this plan (round 3); round 2 = `PLAN_v2_picks_fredoka.md` |
| `code_map/CODE_MAP.md` | the read-only map of the live Missions page, quests and rerolls (dump of 11-14 + the round-7 binder; re-checked 11-18) |
| `source/figma_board_luckiest.png` | your 11-18 frame exported at 1920 × 1080 (`get_screenshot` of the group) |
| `source/round3_2026-11-18/user_screenshot.webp` | your screenshot of today |
| `source/figma_board.png`, `figma_board_picks.png` | the frame before the picks (11-17) and with them (11-17) |
| `preview/art/figma2x/` | your layers exported 2× with transparency on 11-18 (22 pictures, listed in "Your new frame") |
| `preview/art/figma1x/` | the World and the overlay (frame-aligned), the 1× icons |
| `preview/art/lobby/newlobby_rest.jpg` | your new lobby rendered from the lobby plan's own preview (§15, `nlrest`), the tour's start |
| `preview/tasksscreen.js`, `.css` | the engine (round 3): `TS.build(parent, { mode, figma, closed, sel, scroll, data })`, motions M1–M14, roles `TS.F` = your text nodes, switches `TS.SHINE`, `TS.OVERLAY`, `TS.WARN`, `TS.EDGES`, `TS.PASSLIST` |
| `preview/demos.js` | tour, controls, pass, console, phone, scaling + stills (`figma_check` = your frame exactly, `rest`, `rest_daily`, `rest_special`, `rest_pass`, `rest_console`, `rest_phone`) |
| `preview/tasksscreen_v2_picks_fredoka.js`, `demos_v2_picks_fredoka.js`, `record_v2_picks_fredoka.html` | round 2's engine (the 11-17 ★ picks in FredokaOne): going back is a file swap |
| `kit/`, `tools/render_videos.sh` | the preview kit and the renderer (`VIDEO_PORT=9215 tools/render_videos.sh`) |
| `videos/` | the seven videos + posters (round 3); `videos/v2_picks_fredoka/` (11-17 with the picks), `videos/v1_before_picks/` (11-17 first plan) |
| `page/` | the plan page (`head.html` + this file via `tools/plan2html.py`) + `stills/`; earlier stills in `stills_v2_picks_fredoka/`, `stills_before_picks/`; published at https://claude.ai/artifact/1PZLJEd6iRhLfGQXve1wAW |
| `work/r3/` | this round's checks (Figma vs preview strips, frame sheets) |
| Ports | **9215** (videos) / **9216** (stills, frames, page checks), this plan's own since 11-17 (memory `headless-chrome-ports`) |
