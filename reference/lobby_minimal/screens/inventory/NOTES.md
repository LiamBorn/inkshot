# Inventory — InkShot Minimal (temp) plan (lm-inventory, 2026-10-29)

Status: **plan + videos only.** Nothing has changed in Studio or Figma. Preview source: `record.html` + `inventory.js` (kit demos `inventory_tour`, `inventory_pad`, `inventory_states` + still demos); render with `kit/render.sh screens/inventory 9305 <demo>`. Decisions are `I1…` (§9); ★ = recommended,
and it gets built if the user doesn't answer.

## 1. Today

**Live (WIP, since 2026-10-14):** the user's Figma Inventory 797:159 (`reference/inventory_v2/build/CHANGES.md`).

| Part | What it is (paths in WIP) |
|---|---|
| Template | `StarterGui.UI.InventoryScreen` (gui attr `Version = "InventoryV2"`): `Screen > Backdrop, Board > Backpack { Heading, CloseBtn, Grid }, SideBar (hidden), PopupDim, Popup > Card > Clip > CardView / OddsView / DetailsView`. The rollback is parked as `Drafts.InventoryScreen_Temp`. |
| Dispatcher | `InventoryController.InventoryScreen.designOf(gui)`: **"V2" when `Screen.Board.Popup` exists**, else "V1". `bind` requires `InventoryScreen<design>`. It doesn't read the `Version` attribute yet. |
| Binder | `InventoryController.InventoryScreenV2` (59 KB). API (shared with V1; the controller depends on it): `bind(gui, {Back, Open(id,n), Use(id,slot?), Seen(id)})`, `SetState`, `PlayEntrance`, `Step`, `OpenCard / CloseCard / IsCardOpen / CardItem`, `Throw`, `Feedback("OpenRefused"/"UseRefused"/"Used")`, `PunchCount`, `SetTab / CycleTab` (no-ops), `Reset`, `GetDefault`, `Inspect`, `Destroy`. |
| Model | `InventoryController.InventoryModel` (pure): `items(state)` (NEW first, then crates by Value, then consumables), `useCounts(item, have)` (×1 / ×5 / ×10, or your max), `odds`, `oddsList` (per-skin % = tier % ÷ skins in the tier), `contents`, `boostStatus`, `clock`, `CrateIcons` (Koi = Figma art; the other three are preview renders). |
| Controller | `Client.Controllers.InventoryController` (+ `Flow`), unchanged since 10-13. `RequestOpenCrate {CrateId, Count 1..10}` → `Notify CrateResult`. On Ok: `binder:Throw`, then **the SPAWN splat wipe (`UiScreens.OpenWipe`, cover ≈ 1.2 s)**, the Inventory hides under the cover, the lobby flow goes Back (`WalkDuringShow`), and the lobby HUD hides (`HideLobbyHud`). The show plays on the lobby plate. **Return by itself** at showEnd − coverTime (`ReturnBlockers`: Equip / Settings / bundle card). The count is held until the return. Use → `RequestUseItem {ItemId, Slot?}` → `UseItemResult`; **Quest Reroll with no slot = the first unfinished quest** (`Flow.rerollSlot`). |
| Server | `CrateService:Open` (lobby only, 1..10, own enough, not busy; `StartAt = now + CrateConfig.MenuLead 1.6`). `ConsumableService:Use` (boost = `max(now, until) + 30 min`, cap 600 min; Reroll needs `Slot` 1..3). Schema v10: `Crates`, `Consumables`, `Boosts`. **No change needed for this plan.** |
| Data | Crates (`CrateConfig`): Street Paint 1,500 (52/27/13/6/2), Neon Arcade 3,000 (45/28/15/8/4), Cosmic Vault 6,000 (35/30/18/11/6), Koi Crate 5,000 (35/30/18/11/6). 12 skins each (4 C, 3 U, 2 R, 1 E, 2 L); a duplicate refunds half the Value. Consumables (`ConsumableConfig`): 2× XP Boost, 2× Coin Boost (30 min each, they stack), Quest Reroll. |
| Policy | `ScreenPolicy` InventoryScreen = Menu, Order 2 (DisplayOrder 42), OpenWipe on. The lobby hotbar `InventoryBtn` → `actions.Open("Inventory")`; the badge comes from `InventoryController.BadgeChanged`. |

**UX problems seen** (from the records, the v2 videos and the code):

| # | Problem | Where |
|---|---|---|
| P1 | Two clicks to reach the odds: click a slot, a pop-up card covers the grid, then Contents / VIEW **replaces** the card. You can't see the odds and the Use buttons together, or compare two crates. | V2 D1 pop-up |
| P2 | The odds show **per skin only** (Koi Legendary = 3 % + 3 %). "What are my chances of a Legendary?" needs adding up. | `oddsList` |
| P3 | Crates and consumables share one grid. Boosts sit after four crates, and 12 empty wells pad the grid even when you own two things. | V2 D4, `wellCount` |
| P4 | Getting in is slow: the splat wipe (≈ 2.5 s click → content) plus a ¼-speed entrance (slots in a Dot wave, about 1 s). | `UiScreens.OpenWipe`, `Motion` |
| P5 | Busy: every Use turns grey **with no words**. A player who comes back mid-show doesn't know why. | V2 `_applyUses` |
| P6 | Quest Reroll picks a quest for you (the first unfinished one). You can't choose which quest to swap. | `Flow.rerollSlot` |
| P7 | The boost timer is a tiny chip on the slot, or behind Details / VIEW. There's no "Use again adds 30 min" hint at the button. | V2 slot `Timer`, `DetailsView` |
| P8 | No coins on screen, so the duplicate refund (+2,500) can't be seen landing. | V2 D5 |
| P9 | The heading text is the Figma copy "…to be redeem" (typo kept as designed). | `Board.Backpack.Heading` |
| P10 | Heavy look: jelly faces, baked Glow / Inner / Shine per rarity (~21 uploads), ink bursts, droplets, a dry-out on close. It doesn't fit the minimal style. | `InventoryModel.Faces`, `Motion` |

## 2. What changes

**Goals**
1. Everything on one screen: pick an item on the left and its details, odds and buttons are always on the right
   (no pop-up, no view that replaces another).
2. Odds you can read: the chance per rarity is always visible; per-skin odds are one click away.
3. Two tabs, **Crates** and **Consumables**, with counts. Only owned items are shown, so there are no empty wells.
4. Fast: no splat wipe; K1 open in 220 ms; nothing moves unless the player acts.
5. Every state says why in words: busy, refused, empty, boost active.
6. Same controller, server and data. The work is a new template + binder behind the existing dispatcher.

| Kept (owner picks + live behaviour) | Dropped / changed (why) |
|---|---|
| Crates open ×1 / ×5 / ×10; fewer than 10 owned → the third button is your max (10-14). Same `useCounts`: no locked or doubled buttons. | Pop-up card + view swaps (P1) → two-pane screen (I1). Reverses the 10-14 D1 pick. |
| Your Odds with per-skin %, OWNED chips and the fine print (10-14 D10). | Per-skin-only odds (P2) → a per-rarity summary is always shown; the per-skin list sits behind "See all 12 skins" (I3). |
| Consumables: Use, the active-boost timer, boosts stacking +30 min. | One mixed grid (P3) → tabs (I2). Reverses 10-14 D4. |
| The party bar stays hidden (10-14 D9). The minimal template has no SideBar at all; the parked V2 keeps it. | Empty wells (P3) → owned items only; an empty tab gets one line + one action (I10). |
| Crates open only in the lobby, on the shared plate, all together (what the opener sees during the show is lm-crates' plan). | Splat wipe + ¼-speed entrance (P4) → K1 (D2, lead). Jelly faces, bursts, drips, dry-outs (P10) → flat kit parts. |
| NEW stickers, the hotbar badge, the count held until the return. | Silent grey busy buttons (P5) → disabled buttons + a spinner line "Your crates are opening on the plate…"; refusals say why (I5). |
| Order: NEW first, then crates by value, then consumables (`InventoryModel.items`). | Auto-pick reroll (P6) → you pick the quest (I6). The server already takes `Slot`. |
| The server, remotes, schema v10, ConsumableConfig, CrateConfig. | No currency (P8) → the shell's read-only coin / gem chips (I8). Reverses 10-14 D5. |
| | Labels: "Use ×N" → **"Open ×N"** on crates; "Use" stays on consumables (I4). |
| | After the show: lm-crates ends the opening on a summary whose **Done** returns to the Inventory, replacing the automatic return. That is their C decision behind `InventoryController.CrateHandoff = "Frame" \| "Wipe"`; it reverses 10-14 D3 (see I9). |

## 3. Layout (1920 × 1080; boxes are x, y, w, h in canvas px; as drawn in the videos)

Shell (kit `UI.shell`, same on every lobby frame):

| Part | Box | Notes |
|---|---|---|
| ‹ Back | 64, 34, 96, 44 | then the Title "Inventory" (40 Bold) |
| Tabs | right of the title, y 32, h 48 | **Crates 23** · **Consumables 6**. The number is the total owned (`--t3`). An accent dot marks a tab with NEW items; a 3 px accent bar sits under the active tab. |
| Currency chips | right edge 1856, y 34, h 44 | coins 133,711 · gems 0, read-only (the + top-ups stay on the lobby HUD) |
| Key hints | footer, bottom-right | `Backspace` Back · `Q` `E` Tabs · `Enter` Select (gamepad: B Back · LB RB Tabs · X All skins · A Select) |

Content (shell box 64, 136, 1792 × 832), Crates tab:

```
 x 64 ─────────────── grid 1112 ─────────────── 1176  1208 ────────── detail panel 648 ────────── 1856
 ┌──────────────┐ ┌──────────────┐ ┌──────────────┐  ┌─────────────────────────────────────────────┐ y 136
 │ NEW          │ │              │ │              │  │                [ crate picture ]            │
 │  [Koi art]   │ │ [Cosmic art] │ │ [Neon art]   │  │                                             │
 │ Koi Crate  ×7│ │ Cosmic V.  ×1│ │ Neon Arc.  ×3│  │ Koi Crate                                ×7 │ y 396
 │ 12 skins     │ │ 12 skins     │ │ 12 skins     │  │ 12 skins · duplicates pay 2,500 coins       │
 └──────────────┘ └──────────────┘ └──────────────┘  │ ─────────────────────────────────────────── │ y 472
 ┌──────────────┐                                    │ YOUR ODDS                 See all 12 skins →│ y 492
 │ [Street art] │                                    │ ● Legendary   2 skins                    6% │
 │ Street Pa. ×12│                                   │ ● Epic        1 skin                    11% │
 │ 12 skins     │                                    │ ● Rare        2 skins                   18% │
 └──────────────┘                                    │ ● Uncommon    3 skins                   30% │
                                                     │ ● Common      4 skins                   35% │
                                                     │ Each crate rolls a rarity first, then …     │ y 764
                                                     │   ⬡ Opens on the lobby plate — everyone…    │ y 852
                                                     │ [ Open ×1 ]   [ Open ×5 ]   [ Open ×7 ]     │ y 888
                                                     └─────────────────────────────────────────────┘ y 968
```

| Part | Box (canvas) | Content / type |
|---|---|---|
| Grid | 64, 136, 1112, 832 | owned items only, 3 columns. Card 360 × 328, gap 16: x 64 / 440 / 816; rows y 136 / 480 / 824… It scrolls past 2 rows (the third row peeks). |
| Card | 360 × 328 | `--s1`, 1 px line, r 12. Picture +24, +24, 312 × 200 (contain). NEW chip +16, +16 (accent fill, `--on-accent` text). Name H3 22 at +24, +244; count Number 22 right-aligned at +24 from the right. Meta Small 15 `--t2` at +24, +280 ("12 skins"; boosts "Boost · 30 min", or "Active · 29:55" in `--accent`). Selected: `--s3` + 2 px accent ring (K6); hover `--s2`. |
| Detail panel | 1208, 136, 648, 832 | `--s1`, r 16, padding 24 (inner x 1232–1832, w 600) |
| Picture | 1232, 160, 600, 220 | contain, no backdrop |
| Name + count | 1232, 396, 600, 34 | H2 28 + Number 28 right ("×7") |
| Meta | 1232, 436, 600, 20 | Small 15 `--t2`: "12 skins · duplicates pay 2,500 coins" |
| Divider | 1232, 472, 600, 1 | `--line` |
| "YOUR ODDS" + link | 1232, 492 · ghost link right-aligned at 1832, y 482 | Label 13; ghost small "See all 12 skins →" |
| Rarity rows | 1232, 528 + 44 i, 600, 44 (×5, best first) | 8 px rarity dot · tier Body 18 · "2 skins" Small `--t2` at x 1406 · % Number 18 right |
| Fine print | 1232, 764, 600, 40 | Small 15 `--t3`, 2 lines |
| Where it opens | 1232, 852, 600, 20 | Small 15 `--t2`, centred, crate icon; it turns into the busy / refusal line (§5) |
| Open buttons | **1232 / 1436 / 1640, 888, 192 × 56** | primary, "Open ×1 · ×5 · ×N" per `useCounts`. 2 buttons: 294 wide each; 1 button: 600. |

**Every skin ("See all 12 skins"; the panel body swaps, and the where-line + buttons stay):**

| Part | Box (canvas) | Content |
|---|---|---|
| ‹ Odds | 1220, 156, ghost small | back to the summary |
| Title | 1232, 208 | H3 "Koi Crate · every skin" + Small `--t2` "The chance of each skin, per crate" (y 240) |
| List | 1232, 280, 600, 556 | rows 56 tall, best first: 3 px rarity bar · skinned-gun picture 80 × 44 · skin name Body 18 · "Ink AK · *Legendary*" Small (tier in its rarity colour) · OWNED chip · % Number 18 right. 1 px dividers; a 4 px `--s3` scroll thumb; the fine print is the last row. |

**Consumables tab (same grid; the panel for a consumable):**

| Part | Box (canvas) | Content |
|---|---|---|
| Picture / name / meta | as for crates | "2× XP Boost ×3" · "Boost · works in every mode" |
| "WHAT IT DOES" | 1232, 492 | Label; Body 18 `--t2` text at 1232, 524, 600 (2–3 lines) |
| Status box | 1232, 612, 600, 84 | `--s2`, r 10. Off: "NOT ACTIVE" (Label `--t3`), "Lasts 30:00 once you use it", "30:00" (`--t3`). On: "ACTIVE" (`--accent`), "2× XP from every match", "29:59" (Number 30, `--t1`), and a 4 px accent bar along the bottom (time left ÷ 30 min, or ÷ the stacked total). |
| Stack hint | 1232, 712 | Small `--t3` "Using another adds 30 min, up to 10 h." |
| Where line | 1232, 852 | "The timer runs in real time, even while you're offline" (boost `until` is unix time) |
| Use button | 1232, 888, 600, 56 | primary "Use"; while that boost runs: **"Add 30 min"** (I7); at the 10 h cap: disabled "Maxed (10 h)". Quest Reroll: **"Choose a quest"** (I6). |
| Quest picker (body swap) | Cancel 1220, 156 · title 1232, 208 · rows 1232, 288 + 84 i, 600 × 72 | "Reroll which quest?" + "Pick one. It's swapped for a new quest and its progress resets." 3 quest cards (icon, text, progress); a finished quest is greyed with "Done" and can't be picked. Picking one (K6) enables **Reroll**. |

**Phone** (kit phone mode: a 1097 × 507 layout canvas shown ×1.75; shell box 57, 84, 983 × 411; 18 px ≈ 14 pt):
- The two panes stay. Grid: 2 columns of 256 × 196 (x 57 / 325, rows y 84 / 292), so the four crates fit as 2 × 2. Picture 224 × 104; name 22; meta 18.
- Panel: 597, 84, 443 × 411. No big picture (the card has it). Name H2, meta 18, "YOUR ODDS" 18, five rows 34 tall (no skin counts), buttons at the bottom (y 419, 56 tall, ≈ 43 pt).
- The fine print and the where-line move into "All skins". No key hints.
- No text under 18 px (≈ 14 pt). "All skins" is a small ghost link whose tap area is 56 px tall.
- See `stills/phone.jpg` and `stills/phone_consumables.jpg`.

## 4. Walkthrough (main video `videos/inventory_tour.mp4`, 21.0 s)

| # | t (s) | What the video shows | Caption |
|---|---|---|---|
| 1 | 0–1.0 | The plain lobby (`lobby_hud.jpg`); the cursor goes to the hotbar **Inventory** (797, 985) | — |
| 2 | 1.0–1.4 | Click → K1: scrim, then top bar, cards and panel. **Crates** tab, **Koi Crate (NEW) already selected**; the panel shows ×7, odds by rarity, and Open ×1 · ×5 · ×7 | Inventory |
| 3 | 2.7–6.2 | Street Paint ×12 → Open ×1 · ×5 · **×10**; Neon Arcade ×3 → Open ×1 · **×3**; back to Koi (Koi's NEW chip has cleared) | Open ×1 · ×5 · ×10, or your max |
| 4 | 6.6–8.7 | The odds by rarity, then "See all 12 skins →" | Your odds, by rarity |
| 5 | 8.7–11.8 | Every skin with its own % (Koi Pond 3 %, … Ink Wash 8.75 %), OWNED on Bamboo + Rice Paper, scroll to the fine print, then "‹ Odds" | Every skin, with its own chance |
| 6 | 12.6 | **Consumables** tab (K3): 2× XP Boost selected, NOT ACTIVE · 30:00 | Consumables |
| 7 | 14.6–18.2 | **Use** → ×3 → ×2 (K8), ACTIVE · 30:00 → 29:59 → …, card meta "Active · 29:5x", the button is now **Add 30 min**, toast "2× XP Boost on · 30:00 left" | Use, and the timer starts right here |
| 8 | 18.4 | **Crates** tab: Koi Crate still selected | Open ×5 |
| 9 | 20.3–20.97 | Hover **Open ×5**, then click. **The last frame (20.967 s) is the bottom of the K5 press** = `stills/handoff_last.png` = the first frame of lm-crates' `crates_open5.mp4` | (Open ×5) |

The tour continues in lm-crates' `crates_open5.mp4`: the opening frame, the summary, Done, this Inventory again
(`stills/after_koi5.png`: Koi ×2, Open ×1 · ×2, coins 136,211), then ‹ Back → lobby. The last 0.5 s on the plain
lobby is in their video.

## 5. States

| State | What the screen shows | Where |
|---|---|---|
| Loading (profile not synced yet) | Grid: 3 skeleton cards (`--s1`, no shimmer). Panel: spinner + "Loading your items…". No buttons. | — |
| Empty: Crates | One line `--t2`, "No crates yet. They'll be sold in the Shop when it opens.", plus one action: **"See consumables (6) →"** when that tab has items, else **"Back to lobby"**. No panel. | `stills/empty.png` |
| Empty: Consumables | "No consumables yet. Weekly quests pay one each." + **"See crates (N) →"** or **"Back to lobby"** | — |
| NEW | Accent "NEW" chip on the card + an accent dot on its tab. It clears when you **leave** the item after it was shown (select another, switch tab, close), so the item selected on open still shows its chip once (I11). | tour 1.4–3.1 s |
| ×N rule | 12 → ×1 · ×5 · ×10; 7 → ×1 · ×5 · ×7; 5 → ×1 · ×5; 3 → ×1 · ×3; 2 → ×1 · ×2; 1 → ×1 (`useCounts`, unchanged) | tour 2.7–6.2 s |
| Sending (press → CrateResult / UseItemResult) | A spinner replaces the pressed button's label; the other buttons are disabled. After 4 s (`SendTimeout`) it counts as refused. | states 5.3 s |
| Busy (reopened while your crates are still opening) | Every Open button is disabled (`--s1` / `--t3`), labels kept. The where-line becomes spinner + **"Your crates are opening on the plate…"**. Pressing one shakes it (K9) and says "Wait for your crates to finish." | `stills/busy.png`, states 0–4 s |
| Refused | K9 on the pressed button; the where-line turns `--danger` with the reason: NotInLobby "Crates open in the lobby only." · NotEnough "You don't have that many." · Busy "Wait for your crates to finish." · Error / timeout "Couldn't reach the server — try again." Use: Capped "Boost is already at 10 h." · NoSlot "Pick one of your quests." · QuestDone "That quest is already done." · NoQuests "No new quest to swap in right now." | states 6.4 s |
| Boost active | Card meta "Active · 29:55" in `--accent`; the status box shows ACTIVE, the time left and the bar; the button reads "Add 30 min" | tour 14.6 s |
| Boost at the cap (600 min) | The button is disabled: "Maxed (10 h)" | — |
| Boost ends while open | The status flips to NOT ACTIVE at 0:00; the button goes back to "Use"; the card meta to "Boost · 30 min" | — |
| Used up (count → 0) | The card fades out (150 ms) and the next item of the tab is selected; the last one → the empty state | states 14.0 s (Quest Reroll) |
| After an opening (lm-crates' Done) | The Inventory opens (K1) on the same crate, its count already at the new value (K8 from the held count in the build); the coin chip ticks the duplicate refund | `stills/after_koi5.png` |
| Hidden party bar | Not in this template at all (the V2 template keeps its hidden SideBar for the rollback) | — |

## 6. Input

| | Mouse | Touch | Keyboard | Gamepad |
|---|---|---|---|---|
| On open | the tab's remembered item is selected (Koi Crate) | same | same, with the focus ring on it | **focus on that card** (ring) |
| Move | hover (K4) | — | arrows | D-pad / left stick |
| Select an item | click a card | tap a card | arrows: **selection follows focus** | **selection follows focus**: moving onto a card fills the panel |
| Into the panel | — | — | Enter on a card → the first Open button | **A** on a card (or → from the last column) → the first Open / Use button. The card keeps its `--s2` fill; the ring moves to the button. |
| Along the buttons | — | — | ← → | D-pad ← → |
| Tabs | click | tap | **Q / E** | **LB / RB** |
| Every skin / quest picker | click the link / button | tap | Enter on it | **X** toggles "All skins" from anywhere on a crate |
| Scroll a list or the grid | wheel | drag | — | right stick |
| Open / Use | click | tap | Enter | **A** |
| Back | ‹ Back | ‹ Back | **Backspace** (Esc stays Roblox's menu) | **B**: list / picker → summary; panel → its card; grid → close (lobby) |

D-pad graph: grid cells, row-major, no wrap. → from the last column (or from a short row's end) goes to the panel's first
button. Panel: ← → along the buttons; ↑ goes to "See all 12 skins"; ← from the first button goes back to the
selected card. LB / RB work from anywhere. The live `LobbyController` already routes Back (CloseCard first) and
TabPrev / TabNext → `InventoryCall("CycleTab")` for the Inventory (`reference/inventory/build/coordinator/CHANGES.md`),
so no input-routing change is needed. See `videos/inventory_pad.mp4` and `stills/gamepad_focus.png`.

## 7. Motion (kit vocabulary only)

| Id | Trigger | What moves | ms | Easing | Kit |
|---|---|---|---|---|---|
| M1 | Open (hotbar, or back from the crate frame) | scrim + blur 12 in; top bar, cards (≤ 5 groups) and panel fade + rise 16 px, 30 ms apart | 180 / 220 | out-cubic | K1 |
| M2 | Back (‹ Back, Backspace, B from the grid) | content fades + drops 8 px; scrim out | 140 | in-cubic | K2 |
| M3 | Tab (click, Q / E, LB / RB) | accent bar slides; the grid cross-fades with a 12 px shift in the tab's direction; the panel cross-fades to that tab's remembered item | 200 / 150 | out-cubic | K3 |
| M4 | Hover (mouse) | card fill → `--s2`; buttons lift −2 px | 120 | out-quad | K4 |
| M5 | Press | buttons 1 → 0.97 → 1; cards 1 → 0.985 → 1 | 80 + 120 | out-quad | K5 |
| M6 | Select a card (click, tap, focus) | ring + `--s3` on the card; the panel's content cross-fades (60 out, 90 in) | 120 / 150 | out-quad / out-cubic | K6 + K3 fade |
| M7 | "See all N skins" ↔ "‹ Odds", "Choose a quest" ↔ "Cancel" | panel body cross-fade + 12 px shift (forward comes in from the right) | 150 | out-cubic | K3 |
| M8 | Use (consumable) | count ticks 3 → 2; the status flips; the bar appears; toast "2× XP Boost on · 30:00 left" | 400 · 200 + 2.4 s hold | out-cubic | K8 + K7 |
| M9 | Refused, or pressed while busy | the pressed button shakes ±6 px (3 swings); the where-line turns `--danger` | 240 | linear | K9 |
| M10 | Sending | a spinner in the pressed button | ≤ 4 s | linear | spinner |
| M11 | Back from the crate frame | M1, then the crate's count ticks from the held value (7 → 2) and the coin chip ticks (+2,500) | 220 · 400 | out-cubic | K1 + K8 |
| M12 | Used up | the card fades out; the next item is selected (M6) | 150 | out-cubic | K3 fade |
| M13 | NEW cleared | the chip fades | 120 | out-quad | K6 |
| — | Boost timer | the text changes once a second (no motion) | — | — | — |

Nothing idles: no bobbing pictures, no shine, no NEW wobble (today's V2 has all three). Sounds: UiOpen / UiClose,
UiHover, UiClick (select, tabs), UiConfirm (Open / Use accepted), UiError (refused), UiBack.

## 8. Build outline

**Shape:** a new template + binder behind the existing dispatcher. The controller, server, remotes, schema and
`InventoryModel`'s existing functions stay. The Figma V2 is parked as the rollback.

| Step | What | Where (WIP) |
|---|---|---|
| B1 | Template `StarterGui.UI.Drafts.InventoryScreen_Min`, gui attr **`Version = "InventoryMinimal"`**, built by `template_min.lua` from the lead's shared minimal shell + tokens (the kit's Luau token module, lead PLAN.md): `Screen > Scrim, Shell { Top { BackBtn, Title, Tabs { Crates, Consumables, Bar }, Currency }, Divider, Foot { Hints } }, Content { Grid (ScrollingFrame + UIGridLayout 360×328 / 16), Empty { Line, ActionBtn }, Panel { Main { Picture, Name, Count, Meta, Divider, Label, AllSkinsBtn, Rows ×5, Fine, Desc, Status { Label, Line, Time, Bar }, Stack }, List { BackBtn, Title, Sub, Scroll }, Picker { CancelBtn, Title, Sub, Quests }, Foot { Where, Btn1, Btn2, Btn3 } } }, Toast, Templates { Card, SkinRow, QuestRow }`. All native: Frames, UICorner, UIStroke 1 px, TextLabels in Builder Sans; anchors 0.5 / 0.5; the shell's Scaler; a phone layout switch at < 500 pt tall (§3). | Studio, Drafts only |
| B2 | Pictures: **no uploads.** Crates use `InventoryModel.CrateIcons`, consumables `ConsumableConfig.Items[id].Icon`, skins the live `WeaponModels.icon` ViewportFrames (as V2 does). | — |
| B3 | Dispatcher: `InventoryScreen.designOf(gui)` checks `gui:GetAttribute("Version") == "InventoryMinimal"` first → `"Min"`, then today's rule (`Board.Popup` → V2, else V1). | `InventoryController.InventoryScreen` |
| B4 | Binder **`InventoryController.InventoryScreenMin`**, same API as V1 / V2. `OpenCard(id)` = select; `CloseCard()` closes All skins / the quest picker → true, else false (so Back closes the screen); `IsCardOpen()` = list or picker open; `CardItem()` = the selected id; `SetTab` / `CycleTab` = the real tabs; `Throw(id)` returns 0 (no throw animation; under lm-crates' `CrateHandoff = "Frame"` the frame takes over); `Feedback("OpenRefused" / "UseRefused", id, text)` = M9 + reason line; `Feedback("Used", id)` = M8; `PunchCount(id)` = K8 tick; `GetDefault()` = the selected card; `Reset` / `Inspect` / `Destroy` as V2. Motion = the kit table in a small `MinimalMotion` (K1–K10 constants, shared with the other lobby frames; lead). | new ModuleScript |
| B5 | Model: append pure helpers, nothing above them changes: `tierRows(crateId)` (best-first {Tier, Pct, Skins}), `buttonLabel(item, have, boosts, now)` ("Open ×N" / "Use" / "Add 30 min" / "Maxed (10 h)" / "Choose a quest"), `refusalText(kind, reason, serverText)`, `MinLayout` (the §3 boxes, desktop + phone). `useCounts`, `oddsList`, `boostStatus`, `clock` are reused. | `InventoryController.InventoryModel` |
| B6 | Controller: **one line** — put `Quests = synced.Quests` into the State it hands the binder, for the quest picker. `RequestUse(id, slot)` already sends `Slot`, and the server already validates it (`ConsumableCore._useReroll`). With no slot (V1 / V2) it still falls back to `Flow.rerollSlot`. The crate hand-off switch `InventoryController.CrateHandoff = "Frame" \| "Wipe"` is lm-crates' plan (Wipe = today's path, the rollback). | `InventoryController` |
| B7 | Policy: `ScreenPolicy` InventoryScreen `OpenWipe = false` under the lead's D2 (switch back = true). Name, Menu layer, order and Keys.UiScreens are unchanged (21 screens). | `UiScreens.ScreenPolicy` |
| B8 | Swap: V2 → `Drafts.InventoryScreen_V2`; Min → `StarterGui.UI.InventoryScreen` (`swap.lua`). **Rollback** = `rollback.lua` (V2 back, Min to Drafts). The dispatcher then binds V2; no code edits. | Studio |
| B9 | Specs: NEW `Tests.Inventory.InventoryScreenMin.spec`, about 16 cases: dispatcher picks Min by Version; tabs + totals + NEW dots; select → panel; ×1 / ×5 / ×N on real buttons for 12 / 7 / 5 / 3 / 2 / 1; odds rows best first summing to 100; every-skin % + OWNED; Busy / Sending / Refused text; boost Use → "Add 30 min" + timer; picker → `Use(id, slot)`, done quest disabled; used-up → next selected; empty states; CloseCard order; phone layout; template untouched + anchors. `InventoryScreenV2.spec` retargets to `Drafts.InventoryScreen_V2` (as V1's did on 10-14). `InventoryModel.spec` + the new helpers. Then the Inventory / UIKit / Lobby filters and a live playtest (open, tabs, odds, every skin, Use, reroll pick, Open ×N hand-off, phone emulator, gamepad). | ServerStorage.Tests.Inventory |

**No server work.** Rollback in one line: run `rollback.lua` (V2 is back, and the dispatcher binds it).

## 9. Decisions

| # | Question | ★ Recommended | Alternative(s) | Reverses |
|---|---|---|---|---|
| I1 | Where an item's details live | ★ **Two panes**: grid left, a detail panel always on the right (select = show) | Keep the centred pop-up card, restyled minimal | the 10-14 D1 pick (pop-up, accepted with "all the recommendations"); rollback = V2 |
| I2 | Tabs | ★ **Crates / Consumables**, each with its total and a NEW dot | One mixed grid (today) | the 10-14 D4 pick (no tabs) |
| I3 | How odds show | ★ **Per-rarity odds always on screen**; per-skin odds (OWNED, fine print) behind "See all 12 skins", in the same panel | Per-skin list only, behind a button (today) | the 10-14 layout (your Figma OddsCard) |
| I4 | Crate button label + weight | ★ **"Open ×N"**, three equal primary buttons pinned at the bottom of the panel | (a) keep "Use ×N" (10-14 Figma copy); (b) an amount picker + one Open button (one more click) | copy only |
| I5 | Busy / refused | ★ **Disabled + "Your crates are opening on the plate…"**; refusals shake and say the reason | Grey buttons without words (today) | — |
| I6 | Quest Reroll | ★ **"Choose a quest"**: you pick one of your 3 (finished ones greyed), then Reroll → `RequestUseItem {Slot}` | Keep the automatic first-unfinished pick | the 10-13 C1 v1 rule (`Flow.rerollSlot`); it stays the fallback |
| I7 | Using a boost that's already running | ★ The button says **"Add 30 min"** (and "Maxed (10 h)" at the cap) | Always "Use" | — |
| I8 | Coins / gems on this screen | ★ **Shown** (the shell rule; read-only; coins tick when duplicates pay) | None (today) | the 10-14 D5 pick (no currency); global, lead D-section |
| I9 | After the crate show | ★ **lm-crates' C decision**: their frame's **Done** returns to the Inventory (`InventoryController.CrateHandoff = "Frame"`), same crate selected, new count | Today's automatic return after the wipe (`"Wipe"`, the rollback) | the 10-14 D3 pick (automatic return) = lm-crates' **C3**; their **C4** covers the 10-13 WalkDuringShow / HideLobbyHud picks. One switch, owned by lm-crates; "Wipe" is the rollback |
| I10 | Empty wells | ★ **Owned items only**; an empty tab says so in one line, with one action | RIVALS-style empty wells (today) | the 10-14 look |
| I11 | When NEW clears | ★ When you **leave** the item after it was shown (select another, switch tab, close) | On select (today's `Seen`), which hides the chip of the item selected on open at once | small behaviour change |
| I12 | Crate pictures | ★ **Reuse the live `CrateIcons`** (sticker renders with a white outline; no uploads) | Re-render 4 flat, outline-free icons to fit the minimal look (4 uploads) | — |
| I13 | Phone | ★ **Two panes kept** at 1097 × 507: 2-column grid, the panel without its big picture | Stacked: the grid full width, the panel as a full-screen sheet on tap | replaces V2's 10-14 D7 phone scales (1.3 / 1.8), which stay with the rollback |

## 10. Videos and stills

| File | Length | What it shows |
|---|---|---|
| `videos/inventory_tour.mp4` (+ `.jpg`) | 21.0 s | **Main.** Lobby → hotbar Inventory → Crates (Koi selected) → ×N rule on Street Paint / Neon Arcade → odds by rarity → every skin + OWNED + scroll → Consumables → Use 2× XP Boost (timer, "Add 30 min", toast) → Crates → **Open ×5 pressed** (last frame = the hand-off) |
| `videos/inventory_pad.mp4` (+ `.jpg`) | 14.0 s | Gamepad: focus = selection, D-pad over cards, A into the panel, along the buttons, X every skin + scroll, B back, RB / LB tabs, B closes |
| `videos/inventory_states.mp4` (+ `.jpg`) | 17.0 s | Busy (reopened mid-show) + pressing anyway; Sending → refused (timeout); Quest Reroll: choose a quest (done one greyed) → Reroll → toast → the card leaves |
| `stills/handoff_last.png` | — | = the tour's last frame without cursor / caption: Koi ×7, Open ×5 at the bottom of its press (lm-crates' first frame) |
| `stills/after_koi5.png` | — | after the ×5 opening: Koi ×2 selected, Open ×1 · ×2, Crates 18, coins 136,211 (lm-crates' Done → here) |
| `stills/handoff_sp1.png`, `stills/after_sp1.png` | — | the ×1 pair for lm-crates' `crates_open1.mp4`: Street Paint ×12 with Open ×1 pressed → Street Paint ×11 |
| `stills/phone.jpg`, `stills/phone_consumables.jpg` | — | phone layout (1097 × 507 shown ×1.75): Crates (Koi) and Consumables (2× XP Boost) |
| `stills/gamepad_focus.png` | — | gamepad focus on Open ×5 in the panel (Street Paint), pad hints |
| `stills/all_skins.png`, `stills/reroll_pick.png`, `stills/busy.png`, `stills/empty.png` | — | every skin; quest picker; busy; empty Crates tab |

## Open questions — answered by the lead (2026-10-29)

| # | Question | Answer |
|---|---|---|
| Q1 | Rarity colours: kit Legendary gold vs `Shared.Config.Rarity` Legendary red (Mythic gold in the game, pink in the kit) | **Global D10 ★:** lobby frames use the game's `ItemRarity` colours (what the weapon cards use: Legendary gold, Epic purple). The kit's values are close stand-ins, so no re-render. The crate show's older `Shared.Config.Rarity` (Legendary red, Mythic gold) is a known mismatch to fix later. Alternative: `Shared.Config.Rarity` everywhere. The build reads rarity colours from `ItemRarity`. |
| Q2 | Empty-state copy "They'll be sold in the Shop when it opens." | Fits the Shop copy ("crates will be sold here"). Kept. |
| Q3 | A lobby boost-timer chip | Out of scope (the lobby HUD is unchanged, D1). The lead lists it as a later idea. |
