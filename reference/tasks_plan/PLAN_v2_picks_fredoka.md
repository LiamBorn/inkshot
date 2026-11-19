# TASKS in Roblox: look, motion and scaling plan

2026-11-17 · plan only, nothing in the game or in Studio has changed; **every ★ is chosen and drawn in your Figma frame** (see
"★ picks applied"), and TASKS keeps your own Luckiest Guy (D23). · Page: https://claude.ai/artifact/1PZLJEd6iRhLfGQXve1wAW
("First plan" → "★ picks applied")

**The ask (2026-11-17):** "Now look at the Weapons Frame and Create a detailed plan using the plan Skill, make sure to include
videos of how it'll look within game · 1. Make sure everything is scaled Correctly for Mobile, Console, and PC · 2. Make sure
all the buttons are tweened, animated, and added effects", with a picture of the **TASKS** frame. The words are the same as
the WEAPONS ask of this morning (that plan exists: `reference/weapon_loadout_plan`), so the picture decides: this plan is for
TASKS. Say so if you meant WEAPONS.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → NewInkShot `2214:918`):
- GROUP "Teleporting" **`2226:2698`** = your TASKS frame on the baseplate template (Background `2226:2699`, 1920 × 1080 at
  group + (387, 493)): Square Overlay `2226:2792`, Tasks Panel `2226:2795`, Weekly Card (selected task details) `2226:3017`,
  Close Button `2226:3040`. Since the ★ picks (11-17) the Board Clip `2291:198` clips the square overlay, so the group
  measures exactly 1920 × 1080; the ★ additions are listed under "★ picks applied".
- `2214:1324` "Tasks Screen" is a plain copy of the 11-16 board (lobby background); not used.

**Motion reference:** none came with this ask (the frame came from a still of another game's video). The pace is
FinalSettings' measured Mamba menu pace, as in the WEAPONS, SELECT A MODE, INVENTORY and PICK A MAP plans of today (§1).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the frame's own shapes, colours and textures,
FredokaOne, the font Roblox will draw, and your Luckiest Guy TASKS; re-rendered with the ★ picks on 11-17, the first round's
kept in `videos/v1_before_picks/`):

| Video | What it shows |
|---|---|
| `tour.mp4` (17.6 s) | Lobby → PASS → the SPAWN wipe → the open → point at a task → select it → scroll → a daily finishes, CLAIM pops up → CLAIM (coins and gems fly into the counters, XP to PASS) → Refresh (SURE?, the dailies redraw) → SKIP TASK (SURE?, a Quest Reroll draws a new quest) → close back to the lobby |
| `tour_halfspeed.mp4` (35.2 s) | The same at half speed |
| `controls.mp4` (15.6 s) | Every button's hover and press, SURE? letting go after 2 s, the timer turning orange under an hour, a weekly quest finishing while open (paid at once), a SPECIAL challenge selected |
| `pass.mp4` (15.2 s) | The PASS panel (your season track kept): VIEW ALL → the 19 tiers → CLAIM two tiers → back to TASKS → a daily's 50 XP filling the PASS bar |
| `console.mp4` (14.0 s) | Pad: focus moves through the tasks, A selects, ▶ to the task card, Y skips, RB / LB jump sections, X refreshes, B closes; glyphs; the 92 % title-safe board |
| `phone.mp4` (13.4 s) | A phone in its frame: lobby → PASS → the phone layout, taps, a swipe, CLAIM, close |
| `scaling.mp4` (13.0 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and a TV |

Every number in this plan is the value the videos use. Stills: `page/stills/` (rest, daily, special, rewards, console,
phone, `figma_picks.jpg`: your frame with the picks, and `figma_vs_preview.jpg`: your frame and the preview of the same state
side by side, mean difference 6.0 / 255 inside the board (7.6 with your template's rounded edge), almost all of it text edges:
Figma draws Fredoka Bold, the preview Roblox's FredokaOne). The first round's stills: `page/stills_before_picks/`.

## ★ picks applied (2026-11-17, you: "Add the ★ picks")

Every ★ in §8 is now chosen and drawn in your frame `2226:2698` (NewInkShot), as plain groups with live text. Nothing in the
game or in Studio changed. Your own edit, **TASKS in Luckiest Guy** (`2226:3016`, 73.8, letter spacing −4.43), is kept as you
made it (D23); every other text is Fredoka Bold, Figma's FredokaOne (D2).

| Pick | In the frame |
|---|---|
| Board Clip (§7 step 1, D16) | `2291:198` (mask `2291:197`) clips the Square Overlay `2226:2792`: the group is 1920 × 1080 |
| D15 the lobby behind | World (preview only) `2291:196`: the blurred lobby `2291:194` + a 22 % scrim `2291:195` |
| D3 · D22 three weekly quests, sentence case | Weekly (selected) `2226:2823`, Weekly 2 `2290:29`, Weekly 3 `2290:71` under the week timer `2226:2805`; each with a hidden Complete ✓ (paid at once) |
| D6 reward tiles | weeklies coins + the slot item (2× XP Boost, 2× Coin Boost, Quest Reroll); dailies coins + gems; the game's own pictures (below) |
| D7 CLAIM | a hidden Claim (+ Claimed) on every daily and special card, e.g. Daily Task 1 `2291:49` / `2291:54` |
| D8 hover / select | the yellow outline on Weekly (selected); the white hover outline on Daily Task 1 `2226:2872` (your frame's look) |
| D9 SKIP TASK | Reroll Badge ×2 `2291:68` + the hidden SURE? state `2291:74` on Skip Task `2226:3029` |
| D10 Refresh | Refresh Button `2226:2868` + its hidden SURE? state `2291:71` |
| D11 SPECIAL | Special Header `2290:199` + the cards Daily3 `2290:113` and Weekly3 `2290:155` after DAILY |
| D5 the pays line | Weekly Card `2226:3017` › Task: "+250 coins · +2× XP Boost" |
| D12 PASS | `2291:182`: banner `2291:157` (the WEEKLY banner's twin, 297 px higher), Koi Crate portrait `2291:168`, next reward, XP bar `2291:174`, "2 TO CLAIM" `2291:177`, VIEW ALL `2291:181`; the hidden REWARDS view `2291:125` with a tier card `2291:75` (tier 3, 2× XP Boost, claimable) |
| D14 counters | `2291:193`: Coins `2291:187`, Gems `2291:192`, each with its "+" (→ Shop packs) |
| D13 ink | none drawn |

**The game's pictures** (uploaded 11-17 from `work/figma_up/`, FIT unless said): the coin and the gem (every tile and both
counters), the 2× XP Boost potion, 2× Coin Boost, Quest Reroll dice, the two "+" buttons, the Koi Crate portrait (FILL) and the
blurred lobby (FILL). The other game's crystal / XP book stay in the frame, hidden, as placeholders.

**The preview follows the frame:** TASKS / REWARDS are drawn at your node's own box in Luckiest Guy 73.8 with your −4.43
spacing; the PASS banner is the WEEKLY banner's twin, as in Figma. Your frame vs the preview: `page/stills/figma_vs_preview.jpg`
(demo `figma_picks`: the picks in, the first daily under the pointer, as your frame).

---

## 1. The pace (no recording with this ask)

| Moment | Rule (FinalSettings' measured Mamba recording, 2026-11-02, and today's sibling plans) | This plan |
|---|---|---|
| A control reacts (hover, press, focus) | ≤ 0.3 s, nothing bounces but small buttons | hover 0.12 s Quad Out, press 0.06 in + 0.14 s Back Out |
| A whole open | ≈ 0.7 s after the SPAWN wipe reveals | ≈ 0.6 s (the last row lands at 0.60 s; the bars finish filling and the shine ends at 0.90 s) |
| Rows in a list | 33–40 ms apart, ~0.2 s each (Missions reused the Mamba rank-card stagger) | 40 ms apart, 0.22 s Cubic Out |
| Content swaps | out ≈ 0.12 s, in ≈ 0.18 s | the task card: 0.12 s out, 0.18 s in |
| At rest | nothing moves (no idle loops, no pulsing) | only the countdowns tick, once a second |

The other game's screen came as a still (1:17 of a 2:08 video), so nothing about its motion is copied.

## 2. Your earlier picks this plan keeps (and the reversals, each said and switchable)

Kept:
- **10-13:** menus open behind the SPAWN splat wipe (`UiScreens.OpenWipe`, Speed 3 since 11-06's faster wipe). TASKS keeps it (E1).
- **11-03 Missions D1 + 11-12:** the lobby **PASS** tab opens the page; so does the Missions panel's VIEW ALL MISSIONS. TASKS takes that place (D1).
- **11-03 D2:** 6 daily challenges a UTC day at Easy targets. **D3:** a CLAIM step: dailies, specials and track tiers pay only when claimed (D7).
- **11-03 D4:** RESET redraws the unfinished dailies once a day after a SURE? press (2 s window). It becomes your **Refresh** button (D10).
- **11-03 D5:** SPECIAL = complete 3 dailies, and complete all 3 weekly quests (D11). **D7:** the 19-tier season track (D12). **D8:** gems stay.
- **11-04:** CLAIM is **hidden until a task is done, then pops up** (M8). **Hide-until-usable:** buttons you can't use yet are hidden, not greyed (Refresh after use, SKIP TASK with no rerolls).
- **11-05:** the track's portrait stays the **Koi Crate** (D12). Daily "Quest Completed" banners stay hidden while the page is open.
- **10-10 weekly quests:** 3 a week (Easy / Medium / Hard), paid the moment they finish; the **Quest Reroll** consumable swaps one (SKIP TASK, D9).
- **Missions D16:** the coins / gems "+" opens the Shop's packs (D14).
- **11-17 (WEAPONS):** no ink on new menus. Applied here (D13).
- **11-17 (this frame):** your TASKS title in **Luckiest Guy** 73.8 with −4.43 letter spacing, set by you in the frame. Kept as
  you made it, in Figma and in the videos (D23); the other texts stay Fredoka / FredokaOne (D2).

Reversals (your frame asks for them; each has a switch or the rollback):
- **BACK bottom-left → the red X top-right** (your frame; D17). Same Back path, B / Backspace unchanged.
- **The opaque yellow background → the blurred lobby** behind translucent panels (your frame's look; D15).
- **REWARDS / CHALLENGES tabs → one scrolling list + the PASS panel's VIEW ALL** (D11, D12). Q / E and LB / RB now jump sections.
- **The coin chip on every row → two reward tiles per card** (D6).
- **The Missions ink set** (left-end click splats in the button's colour, CLAIM's selected splat, corner splats) **→ none** (D13; switch `InkFx`).
- **RESET dims after use → Refresh hides until 00:00 UTC** (hide-until-usable; D10).
- Whole-page rollback: today's look is parked as `Drafts.PassScreen_Missions` and comes back with `rollback.lua` (§7).

## 3. How it will look in Roblox

**How the importer draws it**
- **Text:** FredokaOne (Roblox has no Titan One; the importer would fall back to Builder Sans). The preview sizes each text so
  its ink fills your frame's text box; the Roblox sizes are below (D2). **TASKS / REWARDS** are your Luckiest Guy (D23):
  Roblox has the same font (`Enum.Font.LuckiestGuy`, ×1.0) but a TextLabel can't tighten letters, so the ★ keeps your −4.43
  spacing as one picture per word (uploaded at 2×, the navy outline and the hard shadow baked in). Outlines = UIStroke (the frame's strokes: TASKS /
  WEEKLY / PASS navy 3.5, DAILY black 4 + a hard shadow copy, Refresh grey 2.5, SKIP TASK / CLAIM dark green 2.5, amounts 2.2).
- **Slanted shapes** (card frames, card bodies, banners, buttons, the X): uploaded pictures, one per shape and state, 9-sliced
  where they stretch (the card body stretches sideways only). The yellow (selected) and white (hover / focus) outlines are their
  own pictures with the glow baked in, faded by ImageTransparency.
- **Progress bars:** a slanted track picture + a fill picture inside a ClipsDescendants frame whose width tweens.
- **Textures** (your ui-resources set, credited in `reference/tasks_screen/NOTES.md`): the square overlay = a tiled ImageLabel
  (ScaleType Tile, 40 px tiles) rotated 11° inside a full-screen clip, with a UIGradient on its transparency for the fade; the
  banner stripes = one ImageLabel per banner, rotated, clipped to the banner; the grain = a tiled ImageLabel at 96 %
  transparency on each panel.
- **Icons:** the stopwatch and the XP book are your frame's art (uploaded); coins, gems, 2× XP Boost, 2× Coin Boost, Quest
  Reroll, crates and the Koi Crate portrait are the game's own asset ids (ConsumableConfig icons, the lobby's coin / gem).
- **Glows and shadows** are pictures (Roblox has no drop shadows).

**Screen tree** (the live `PassScreen`; the root frame keeps the name `Missions` because PassController, the lobby's routing
and the banner rule look for it by name)

```
PassScreen (ScreenGui · Version "Tasks" · DisplayOrder 39 · IgnoreGuiInset · ScreenInsets None · ResetOnSpawn false)
└─ Missions (Frame, 1 × 1)
   ├─ Scrim (Frame, #06061A, BackgroundTransparency 0.78)          + Lighting.BlurEffect "TasksBlur" Size 0 → 12
   ├─ Overlay (Frame, ClipsDescendants)  └─ Squares (ImageLabel, Tile 40 px, Rotation 11, UIGradient fade)
   └─ Board (Frame 1920 × 1080, AnchorPoint 0.5 / 0.5, Position 0.5 / 0.5, UIScale = Fit)
      ├─ List (Tasks Panel): Panel, Grain, Clip (ScrollingFrame, scroll bar 6 px) { Tasks { WeeklyTimer, Card ×3,
      │     Divider, DailyHeader { DAILY, Refresh }, DailyRow ×6 { Timer, Card }, Divider, SpecialHeader, Card ×2 },
      │     Tiers { Card ×19 } }, Banner { Shape, Stripes, Title }
      ├─ Detail (Weekly Card): Panel, Grain, Banner { Shape, Stripes, Kind, Time }, Body { Title, Divider, Pays, Count,
      │     Bar { Track, Fill } }, Action { SKIP TASK | CLAIM, RerollBadge }
      ├─ Pass: Banner { PASS, Tier }, Panel, Portrait (Koi Crate), Next, XpBar, ClaimTag, ViewAll
      ├─ Counters { Coins, Gems } (each: Pill, Icon, Amount, Plus)
      ├─ Close (X)
      └─ FlyLayer (flying coins / gems, floaters)
   Card = { Frame, Selected (yellow), Hover (white), Body, Icon (stopwatch | tier ring), Task, Count, Bar { Track, Fill },
            Reward1 { Tile, Icon, Amount }, Reward2 { … }, Claim (hidden until done), Claimed (hidden), Shine }
```

**Roblox text sizes** (board px at 1080 p; TextSize ≈ 1.21 × the CSS size for FredokaOne)

| Text | Frame string | TextSize | | Text | Frame string | TextSize |
|---|---|---|---|---|---|---|
| Title | TASKS / REWARDS | a picture each: Luckiest Guy 73.8, −4.43 (D23; live text = LuckiestGuy 74) | | Detail kind | WEEKLY / DAILY / SPECIAL / PASS | 66 |
| Week left | 5 DAYS 8 HOURS | 44 | | Detail time | 128:22:46 | 53 |
| Task | Get 8 assists | 36 (shrinks to fit 335 px) | | Detail title | the task | 70 (shrinks to fit 515 px) |
| Count | 3/8 | 22 (phone ×1.35, tablet ×1.2, TV ×1.15) | | Pays line | +250 coins · +2× XP Boost | 35 |
| DAILY / SPECIAL | DAILY | 50 | | Detail count | 3/8 | 25 |
| Refresh | Refresh | 31 | | SKIP TASK / CLAIM | SKIP TASK | 35 |
| Day timer | 8:22:47 | 51 | | X | X | 80 |
| Amount | x250 (the x at 72 %) | 30 | | | | |

**Copy fixes** (the frame's words are the other game's)

| Frame | Becomes | Why |
|---|---|---|
| "Get 15 wins 1/15", "Get 3 wins 0/3", "Get 30 kills 0/30" | the game's quest texts and counts: weekly "Get 8 assists 3/8", "Splat 40 enemies 22/40", "Ink 6,000p of turf 3,100/6,000"; daily "Win a round 0/1", "Splat 15 enemies 0/15" … | QuestCatalog templates at the slot's tier (D22) |
| "Win 15 Rounds" (big title) | the task's own text | there is one text per task (D5) |
| "Get 15 wins" (under the divider) | what it pays: "+500 coins · +2× Coin Boost" | the reward is the useful second line (D5) |
| gems x60 / XP x100, gems x8 / XP x50 | dailies: coins x250 + gems x10; weeklies: coins x250 / x500 / x1,000 + the slot's item x1 | the live rewards (D6) |
| "Weekly" | WEEKLY | caps like TASKS / DAILY (as the 11-16 board) |
| the cut row under the banner (two bars) | gone: the list opens at the top | it was the other game's scrolled-out row |
| "128:22:46", "5 DAYS 8 HOURS", "8:22:47" | kept, counting to the real resets (Monday / 00:00 UTC) | your formats |

## 4. Every element → the game

Status: ✅ live · 🆕 small client work · 🔧 a new system. Field names from `code_map/CODE_MAP.md` (dump of 11-14).

| Element | Game field / system | Default · range | Status |
|---|---|---|---|
| The screen | `UI.PassScreen`, frame `Missions`, Version "Tasks" (today "Missions"); PassController binds by frame name | DisplayOrder 39 | ✅ (a Version branch 🆕) |
| Ways in | lobby PASS tab; Missions panel VIEW ALL MISSIONS; `LobbyController:OpenScreen("Pass")` | always on TASKS, at the top | ✅ |
| Weekly timer "5 DAYS 8 HOURS" / "128:22:46" | `Quests.ResetsAt` (Monday 00:00 UTC), `GetServerTimeNow()` | — | ✅ (formats 🆕) |
| Weekly cards ×3 | `QuestController:GetQuests().Slots` { Text, Target, Progress, Reward, Done } | Easy / Medium / Hard | 🆕 (today's page lists none) |
| Weekly rewards | coins 250 / 500 / 1,000 by tier + slot item (1 XpBoost, 2 CoinBoost, 3 QuestReroll), paid at completion | — | ✅ (item per slot from ConsumableConfig.QuestRewards 🆕 to show) |
| Daily cards ×6 | `MissionsController:GetView().Daily` { Title, Progress, Target, Coins, Gems, Done, Claimed } | 6 a UTC day | ✅ (sentence-case Text 🆕) |
| Daily rewards | 250 coins + 10 gems + 50 PASS XP (`MissionsConfig.Xp.Daily`) | — | ✅ |
| Day timers "8:22:47" | `view.ResetsAt` (00:00 UTC), one for all dailies | — | ✅ (H:MM:SS 🆕) |
| CLAIM | `RequestClaimMission { Kind = Daily / Special / Tier, Slot }` → MissionClaimResult | idempotent | ✅ |
| Refresh | RESET: `RequestMissionsReset { Day }`, once a UTC day, unfinished + unclaimed dailies | 1 a day | ✅ (restyle 🆕) |
| SKIP TASK | Quest Reroll: `RequestUseItem { ItemId = "QuestReroll", Slot }` (unfinished weekly only) | 1 reroll | ✅ server, per-quest slot 🆕 (today's UI always picks the first) |
| Reroll count ×N | `ProfileView.Consumables.QuestReroll` | 0–999 | ✅ |
| Selecting a task + the task card | none today (cards take hover / focus only) | — | 🆕 |
| SPECIAL ×2 | `view.Special` Daily3 (500 coins, +100 XP), Weekly3 (1,000 coins + 25 gems, +100 XP) | — | ✅ |
| PASS panel + 19 tiers | `view.Track` { Tier, Tiers, Xp, TierXp, Claimable, Next, Rows } | 19 × 200 XP | ✅ (new look 🆕) |
| Counters + "+" | `GetBalances()`; "+" → `ShopController:OpenAtPacks` | — | ✅ |
| The X | the Back path (`actions.Back` → `LobbyController:Back`) | — | ✅ (X 🆕) |
| Banner while open | daily "Quest Completed" banners skipped while `Missions` shows | — | ✅ |

Nothing on the ★ path needs a new server system. 🔧 only if you pick an alternative: a daily SKIP, own timers per task, gems / XP
on weekly quests, a name per template, or auto-pay instead of CLAIM.

## 5. Motion: every tween

**Pace rule:** every control ≤ 0.3 s; a whole open ≈ 0.6 s after the wipe reveals (bars and the shine by 0.9 s); rows 40 ms apart; nothing moves at rest
except the countdowns. Times are TweenInfo seconds (time, EasingStyle, EasingDirection, delay from the moment).

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (the wipe's reveal + 0.05 s) | blur 0 → 12 + scrim | 0.22 Quad Out |
| | | the square overlay fades in and slides (−24, +14) px → 0 (E3) | fade 0.30 Quad Out, slide 0.40 Cubic Out |
| | | the TASKS panel: fade + slides in from the left 60 px; the banner stripes slide 60 px → 0 | 0.20 Quad Out + 0.28 Cubic Out; stripes 0.42 Cubic Out |
| | | each visible row (timer, card, header, divider): fade + 24 px from the right | 0.22 Cubic Out, 0.10 + 40 ms × n |
| | | each visible bar fills 0 → its value | 0.40 Cubic Out, 0.22 + 40 ms × n |
| | | PASS (0.03), then the task card (0.06): fade + 60 px from the right; its words rise 10 px (0.18) | 0.20 Quad Out + 0.28 Cubic Out; words 0.22 Cubic Out |
| | | the action button (SKIP TASK / CLAIM) pops UIScale 0.6 → 1 | 0.24 Back Out at 0.24 (fade 0.12) |
| | | the X pops UIScale 0.6 → 1; the counters drop in 16 px, 40 ms apart | 0.24 Back Out at 0.12; 0.22 Cubic Out at 0.14 |
| | | the selected card's shine crosses once (E5) | 0.45 InOut Cubic at 0.45 |
| **M2** | Point at a task / pad focus | the white outline fades in, the card grows 1.5 % (UIScale) | 0.12 Quad Out (both ways) |
| **M3** | Select a task (click, tap, A) | the old yellow outline fades; the new one fades in and the card pops 2 %; the shine crosses | outline 0.15 Quad Out, pop 0.22, shine 0.45 InOut Cubic at 0.06 |
| | | the task card: words fade out + rise 12 px; new words come up 12 px; the bar refills from 0; its banner pops 4 % when the kind changes; the action button pops back if the task has one | out 0.12 Quad In, in 0.18 Cubic Out at 0.13; bar 0.30 Cubic Out; button 0.24 Back Out |
| **M4** | Press any button | UIScale 1 → 0.94 → 1 | 0.06 Quad In, 0.14 Back Out |
| **M5** | Point at a button / pad focus | grows 5 % (the X 6 %) | 0.12 Quad Out |
| **M6** | Refresh | 1st press: the face turns orange, "SURE?" (2 s, then it lets go); 2nd press: every unfinished daily folds (UIScale Y 1 → 0) and unfolds as a new one, 40 ms apart; Refresh shrinks away and stays hidden until 00:00 UTC | colour 0.15 Quad Out; fold 0.16 Quad In, unfold 0.20 Back Out; hide 0.16 Quad In |
| **M7** | SKIP TASK | 1st press: orange, "SURE?" (2 s); 2nd press: the selected weekly folds and unfolds as a new quest of the same tier, its bar refills, the shine crosses, the ×N badge pops one lower; hidden when none are left | as M6; badge pop 0.20 |
| **M8** | A task finishes while open | the count pops 18 %, the bar fills; a daily / special: CLAIM pops up over the bar (your 11-04 rule); a weekly: paid at once, COMPLETE ✓ + the payout (M9) | count 0.18; bar 0.30 Cubic Out; CLAIM UIScale 0 → 1 0.28 Back Out at 0.38 (fade 0.12) |
| **M9** | CLAIM (card or task card) | press; coins and gems fly from their tiles into the counters (4 icons each, 70 ms apart, curved) and the counter pops and counts up; items float up as words; +XP floats and fills the PASS bar; CLAIM shrinks away; CLAIMED ✓ pops in; the card greys | fly 0.55 InOut Cubic; count 0.45 Cubic Out; XP bar 0.40 Cubic Out at 0.5; CLAIMED 0.24 Back Out |
| **M10** | Scroll (wheel step, drag, right stick) | the list moves; its edges fade 28 px while there is more; a 6 px bar shows while it moves | 0.30 Cubic Out; bar in 0.12, out 0.40 after 0.7 s |
| **M11** | Countdowns | the digits change once a second; a daily timer under one hour turns orange (E7) | — |
| **M12** | Close (X, B, Backspace, Esc) | press; both columns slide out 40 px and fade; the X shrinks; blur, scrim and overlay fade; the lobby HUD returns; **no wipe on close** | 0.20 Cubic In; X 0.16; blur 0.22 Quad Out |
| **M13** | VIEW ALL / back (PASS) | visible rows fold away (fade + 20 px left, 20 ms apart); the title becomes REWARDS (pops 8 %); the tiers rise 30 ms apart; the button reads TASKS | out 0.12 Quad In; in 0.20 Cubic Out; title 0.20 |

**The Luau shape.** One `TasksMotion` module holds this table as data, plus the switches. Rows fade with the Missions
`fadeTree` helper on each descendant's transparency (no CanvasGroups, so text stays crisp):

```lua
-- TasksMotion.lua (data; the binder plays it)
TasksMotion.Open = { Blur = { 0.22, "Quad", "Out" }, RowStagger = 0.04, Row = { 0.22, "Cubic", "Out", Offset = 24 }, ... }
local function tween(obj, t, style, dir, goal, delay)
	local info = TweenInfo.new(t, Enum.EasingStyle[style], Enum.EasingDirection[dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

**Left out on purpose:** idle motion (pulsing CLAIMs, drifting stripes, a ticking stopwatch hand), bounces on whole panels,
confetti, ink (D13). Reduce Motion is on in your own Player and changes nothing here (as every menu since 11-06).

### 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | SPAWN splat wipe on open (your 10-13 pick) | lobby → TASKS | `UiScreens.OpenWipe` (Speed 3, Hold 0.1); M1 starts at its reveal |
| E2 | The lobby behind | while open | `Lighting.BlurEffect` Size 0 → 12 + a 22 % scrim (as WEAPONS) |
| E3 | Squares sweep in | open | the overlay's ImageLabel offset + transparency tween |
| E4 | Stripes slide in | open (both banners and PASS) | each stripe ImageLabel's Position tween |
| E5 | Card shine | open, select, skip | `UI.CardShine` (your Legendary card shine), once, 0.45 s |
| E6 | Coins / gems fly into the counters, the counter counts up | CLAIM, a weekly finishing, a tier claim | the live Missions E6 / E7 (FlyLayer) |
| E7 | Under one hour | day timers | TextColor3 → #FFB23F |
| E8 | Faded list edges + a thin scroll bar | while there is more to scroll | two gradient frames in the panel colour; ScrollBarImageTransparency tween |
| E9 | Hover / focus outline | cards | the white outline picture (your frame's hover look) |
| E10 | SURE? | Refresh, SKIP TASK | face picture swap to orange #FFC04A → #F2901E, label "SURE?", 2 s |

## 6. Scaling: PC, console, tablet and phone

**Board rule:** the 1920 × 1080 board, AnchorPoint 0.5 / 0.5, UIScale = min(W / 1920, H / 1080) (× 0.92 on a TV); the blurred
lobby and the square overlay always fill the whole screen.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | the board at 100 % | — |
| Ultrawide 21:9 / 32:9 | the board centred at full height | the lobby + overlay fill the sides; no bars |
| Console / TV | the board × 0.92 (title-safe) | pad glyphs (B on the X, X on Refresh, Y on SKIP TASK, LB / RB on the banner, RT on VIEW ALL); counts ×1.15; the white outline is the focus ring on cards, a white 4 px ring on buttons |
| Tablet 4:3 (touch, ≥ 500 pt tall) | the board at 56 % | counts ×1.2, amounts ×1.15; invisible 44 pt touch areas on Refresh, SKIP TASK, CLAIM and VIEW ALL |
| Phone 19.5:9 (touch, < 500 pt tall; 1097 × 507 canvas = 844 × 390 pt) | the list on the left at 60 % (full height), the task card on the right at 80 %, PASS as a strip under it at 62 %, the counters + X top-right | cards 63 px = 48 pt tall, task text 18 px ≈ 14 pt, counts ×1.35, amounts ×1.3; Refresh / SKIP / CLAIM / VIEW ALL keep their art size and get 44 pt touch areas; the list scrolls by swipe with faded edges |

**Gamepad graph:** focus starts on the first live CLAIM, else the selected task (the live rule). ▲ ▼ move through the cards in
list order (weekly → daily → special; the list scrolls to keep the focused card in view); A selects a card or presses the
focused button; ▶ from a card goes to the task card's button (SKIP TASK / CLAIM), ◀ comes back to the card; X = Refresh (twice
for SURE?), Y = SKIP TASK (twice), LB / RB (and Q / E) jump to the previous / next section, RT toggles the PASS tiers, B closes.
Pad X is the live RESET binding (`MissionsPadReset`, CAS 3101); B / Backspace / Q / E / LB / RB are the lobby's own (CAS 3050).

**Touch:** a tap presses on touch-down (M4) and selects on release; no hover; the list follows the finger and settles in 0.3 s.

## 7. Building it (when you say go)

1. **Figma first:** ✅ done 11-17 ("★ picks applied": the Board Clip, Fredoka, the ★ additions, the game's pictures). Left
   for the build: a hidden copy of Title reading REWARDS in your TASKS style, so the importer can upload both title pictures (D23).
2. **Import** with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts`, then build the runtime template under
   `PassScreen` with the root frame named `Missions` and gui Version "Tasks".
3. **Binder** `PassController.Tasks` beside `PassController.Missions`, same actions and methods (`SetData`, `ClaimResult`,
   `ResetResult`, `Shown`, `Hidden`, `Step`, `GetDefault`, `CycleTab` → sections, `HandleBack`, `Press`, `Inspect`); PassController
   picks the child module by Version (one branch). New feeds: `QuestController:GetQuests()` (weekly rows), `UseItemResult`
   (SKIP TASK). No LobbyController edit (195 / 200 locals).
4. **Motion:** `TasksMotion` (§5 as data) with the switches `InkFx = false`, `Shine`, `Overlay`, `Grain`, `TimerWarn`,
   `EdgeFade`, `CounterFly`.
5. **🆕 small client work:** the per-quest reroll slot (`InventoryController:RequestUse("QuestReroll", slot)` already takes it);
   the sentence-case daily Text in MissionsView; the H:MM:SS / days formats; the weekly slot items from
   ConsumableConfig.QuestRewards; the PASS panel from `view.Track`.
6. **🔧 systems:** none for the ★ path.
7. **Go live** with `roblox-ui-go-live`: park today's look as `Drafts.PassScreen_Missions` (the Missions specs look for that name
   first), keep `Drafts.PassScreen_QuestsPass`; a TASKS swap.lua / rollback.lua of its own (the 11-04 rollback refuses after a swap).
8. **Checks:** the importer's 11 sizes; Studio device emulation (phone needs the binder's `SetDevice`); gamepad emulation; your
   own Player (Reduce Motion on: nothing changes); specs: a `Lobby/TasksScreen` spec (layouts PC / ultrawide / TV ×0.92 + glyphs /
   phone / tablet, pad graph, M1–M13), MissionsRouting and PassScreen still green, Contracts unchanged (no new remote: still 19),
   UiScreens still 27 screens.

## 8. Decisions (★ = chosen 11-17, "Add the ★ picks"; your frame and the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | What is TASKS? | ★ the new look of the live **Missions page** (PassScreen Version "Tasks"; today's look parked = the rollback); PASS and VIEW ALL MISSIONS open it | a separate 28th screen (breaks the 27-screen pin; two pages for the same missions) · weekly quests only |
| D2 | The font | ★ **FredokaOne** at the frame's sizes (§3): Roblox has no Titan One, and FredokaOne is your menus' face (Figma: Fredoka Bold); TASKS is your Luckiest Guy (D23) | Luckiest Guy for DAILY / WEEKLY / PASS too · upload a Titan One font asset (untested) |
| D3 | How many weekly cards? | ★ all **3** weekly quests under the one week timer; the first is selected on open | only the selected one (your frame shows one) |
| D4 | Daily timers | ★ a timer above **every** daily card, as drawn; they all count to 00:00 UTC | one timer beside DAILY (70 px less per row) · own timers per task (🔧) |
| D5 | The task card's words | ★ big title = the task; the line under the divider = **what it pays** (+coins · +gems / item · +PASS XP) | a name per quest template ("Flag Runner", 🔧 QuestCatalog field) · repeat the task |
| D6 | Reward tiles | ★ dailies: **coins** (new orange tile, the game's coin) + **gems** (your pink tile, the game's gem); weeklies: coins + the slot's **item** (purple tile); PASS XP = your cyan XP-book tile where there are no gems (Daily3) | your gems + XP tiles only (hides coins, the biggest reward) · three tiles (shrinks the task line) |
| D7 | CLAIM | ★ **keep** CLAIM: hidden until done, then it pops up over the bar (your 11-04 rule); also on the task card | auto-pay at completion (🔧 server rule; today an unclaimed daily is lost at 00:00 UTC) |
| D8 | Selecting | ★ click / tap / A **selects** (yellow outline + shine), the right card shows it; hover / focus = the white outline | no selection: the right card always shows the first weekly |
| D9 | SKIP TASK | ★ weekly quests: spends **one Quest Reroll on that quest** after SURE? (2 s); a ×N badge; hidden with none left (hide-until-usable) | with none left it reads GET REROLLS → the Shop's Quest Reroll ×5 (250 gems) · a daily skip too (🔧) |
| D10 | Refresh | ★ = **today's RESET** (SURE? 2 s, redraws the unfinished dailies once a UTC day), then **hidden** until 00:00 UTC | dimmed with a deny shake (today's look) |
| D11 | SPECIAL | ★ its own section after DAILY, the same cards + CLAIM | drop it from the page (claim-only rewards need a home) |
| D12 | The season track | ★ a **PASS panel** in your frame's empty space above the task card: tier, XP bar, next reward, your **Koi Crate** portrait, "N TO CLAIM", VIEW ALL → the 19 tiers in the same cards | keep a REWARDS tab above the banner · drop it here (tiers pay only when claimed) |
| D13 | Ink | ★ **none** (your 11-17 WEAPONS removal, as on every new menu since); the SPAWN wipe stays | the Missions ink set (left-end click splats in the button's colour, CLAIM's selected splat) |
| D14 | Coins / gems | ★ keep the two **counters** top-right beside the X ("+" → Shop packs); rewards fly into them | no counters on this page |
| D15 | Behind the screen | ★ the **lobby blurred** (Size 12) + a 22 % scrim, as WEAPONS / SELECT A MODE; your baseplate sky is preview-only | today's opaque yellow background |
| D16 | The square overlay | ★ keep it: full screen, fading from the bottom-left, it sweeps in on open and stays still; Board Clip in Figma first | drop it |
| D17 | Close | ★ the red **X** on every device (+ B, Backspace, Esc); no wipe on close | BACK bottom-left (today) |
| D18 | Phone | ★ list left (60 %), task card right (80 %), PASS strip under it, counters + X top-right; small texts a step bigger; 44 pt touch areas | one column, the task card as a sheet on tap |
| D19 | Console | ★ the §6 pad graph: A / X / Y / B, LB / RB sections, RT PASS, ▶ to the task card; focus on the first CLAIM, else the selected task | — |
| D20 | Shine | ★ the **CardShine** sweep once over the selected card (open, select, skip) | none |
| D21 | Timer warning | ★ a daily timer under one hour turns **orange** | always white |
| D22 | Task words | ★ **sentence case** from QuestCatalog ("Splat 15 enemies"), as your frame; dailies need the plain Text in MissionsView (🆕) | today's UPPER daily titles |
| D23 | 🆕 11-17 · your Luckiest Guy TASKS | ★ keep it **exactly as you made it**: Luckiest Guy 73.8 with −4.43 spacing; Roblox text can't tighten letters, so TASKS and REWARDS are a picture each (2×, outline and shadow baked in) | live text `Enum.Font.LuckiestGuy` TextSize 74: the word comes out about 18 px wider (the banner has 500+ px free) |

## 9. Files

| Path | What |
|---|---|
| `PLAN.md` | this plan |
| `code_map/CODE_MAP.md` | the read-only map of the live Missions page, quests and rerolls (dump of 11-14 + the round-7 binder) |
| `source/figma_board.png` | your frame exported at 1920 × 1080 before the picks (temporary clipped export frame, deleted) |
| `source/figma_board_picks.png` | your frame with the ★ picks, exported 11-17 (the group itself, 1920 × 1080 since the Board Clip) |
| `work/figma_up/` | the game's pictures uploaded into the frame on 11-17 (coin, gem, boosts, Quest Reroll, "+", Koi Crate, the blurred lobby) |
| `preview/tasksscreen.js`, `.css` | the engine: `TS.build(parent, { mode, figma, closed, sel, scroll, data })`, motions M1–M13, switches `TS.INK` (off), `TS.SHINE`, `TS.OVERLAY`, `TS.GRAIN`, `TS.WARN`, `TS.EDGES` |
| `preview/demos.js` | tour, controls, pass, console, phone, scaling + still demos (`figma_check` = the frame before the picks, `figma_picks` = the frame with them, `rest*`) |
| `preview/art/` | `bg_window.png` + `overlay.png` (Figma exports), the banner stripes / grain (ui-resources, `reference/tasks_screen/art`), `lobby/` (the WEAPONS plan's lobby captures), `items/` (the game's coin, gem, boosts, Quest Reroll, Street Paint crate, Koi Crate portrait) |
| `kit/`, `tools/render_videos.sh` | the preview kit and the renderer (`VIDEO_PORT=9215 tools/render_videos.sh`) |
| `videos/` | the seven videos + posters (with the ★ picks, 11-17); the first round's in `videos/v1_before_picks/` |
| `page/` | the plan page (`head.html` + this file via `tools/plan2html.py`) + `stills/` (first round: `stills_before_picks/`); published at https://claude.ai/artifact/1PZLJEd6iRhLfGQXve1wAW (labels "First plan", "★ picks applied") |
| Ports | **9215** (videos) / **9216** (stills, frames, page checks); listed in memory `headless-chrome-ports` |
