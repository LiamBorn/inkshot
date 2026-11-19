# InkShot Inventory v2: your Figma design, live (plan + videos, 2026-10-14)

Status: **BUILT + LIVE in WIP (2026-10-14)**, with every decision on its recommendation. See `build/CHANGES.md` for
what changed, the checksums and the rollback (`build/rollback.lua`). The plan below is kept as written.

## The request

> Now create a detailed plan including videos of how the Inventory will work. (See Video of what to include)
> 1. Opening Crates 1,5,10 — Make sure users have the option of opening 1,5, and 10 crates. (If a user doesn't have
>    10 crates replace it with whatever is the users max crate)
> 2. Stand-by with making the party system live (I know I included it, but it'll be revisited later on down the line)
>
> Make sure to look how the previous inventory and take inspiration on how it looks, and try to build the new one
> around that. (Or see Video reference)

How I read it:
- **The new look** is your Figma frame "Inventory" (797:159), already imported as
  `StarterGui.UI.Drafts.InventoryScreen_Import` (see `../inventory_figma_export/README.md`).
- **The behaviour** comes from the previous (temp) Inventory, which is live in WIP today, and from your new RIVALS
  clip. Everything the temp frame does keeps working: crates and consumables, the wipe into the lobby-plate show,
  walking during the show, the lobby buttons hiding, the count held until the reveal, coming back by itself, boosts
  with timers, NEW stickers, the hotbar badge, and the odds list.
- **Party (the left column of three "+" wells and your avatar):** kept in the template but hidden and not wired.

## Files

| What | Where |
|---|---|
| **Videos** (1080p, 30 fps) | `media/inv2_open.mp4`, `inv2_card.mp4`, `inv2_max.mp4`, `inv2_use7.mp4`, `inv2_consumable.mp4`, `inv2_phone.mp4`; 720p copies in `media/web/` |
| Stills | `media/stills/` (20 PNGs) |
| Your reference | `reference_video/inventory_ref.mov` (copied from the Desktop) + `frames/`, `frames_hi/` |
| Preview source | `preview/src/` (v1 engine + `inventory2.js` = this screen, `scenes2.js` = the scenes); `python3 preview/build.py` |
| 3D crate shows | `tools/crate3d/` (+ the new `koi7` scene, Koi Crate ×7 on the lobby plate), frames in `media/frames3d/` |
| Render | `tools/render_all.sh [scene…]` (serve `reference/` on 8894) |

## 0. Your clip (RIVALS Backpack, 19.3 s, measured frame by frame)

| Time | What happens |
|---|---|
| 0 – 2.4 s | **Backpack**: a dark title plate (icon, "Backpack", one grey line), a red ✖ beside it, and a 6 × 2 grid of dark wells over the blurred lobby. Owned items show a capsule with a big **×2 / ×1** in the corner. Party "+" wells sit bottom-left. |
| 2.4 → 2.5 | A click on the capsule makes it shrink. The **card pops** with a small overshoot that settles by ~2.7 s. The Backpack dims behind it. |
| | The card holds the title "Charm Capsule", a red ✖, the item with ×2, a blue **Contents / VIEW** button and a green **Use / ×1** button. The item bobs a little. |
| 4.6 | VIEW: **"Your Odds" replaces the card** in the same spot. The list has a collapsible header (▼ Charm Capsule · Lootbox for Assault Rifle). Each row has an icon, the name in its rarity colour, "Rare Charm for Assault Rifle", and **2.50 %**. There is a white scrollbar, and fine print at the end of the list. |
| 5 – 8 | Scrolling, then ✖, which **goes back to the card**. |
| 9.5 → 9.6 | **Use ×1**: the whole menu closes in a frame and the lobby HUD fades back (~0.3 s). |
| 10 – 14 | The capsule opens **in the world, next to the player, while they keep walking**. |
| 14.5 – 19 | The reward card ("Fedora Stack") pops above it, stays, then flips away. |

## 1. What the game has today (the temp Inventory, live since 2026-10-13)

Records: `../inventory/build/` (CONTRACT.md, coordinator / S / C1 / C2 CHANGES.md).

- **Server**
  - `RequestOpenCrate {CrateId, Count 1..10}` → `CrateService:Open` checks you're in the lobby, own enough, and
    aren't busy. It then rolls, grants everything, and broadcasts the CrateShow at `StartAt = now + MenuLead 1.6 s`.
    It answers with `Notify CrateResult {Ok, StartAt, End}`.
  - **Any count from 1 to 10 is already accepted**, so "Use ×7" needs no server change.
  - `RequestUseItem` → ConsumableService (2× XP, 2× Coins, Quest Reroll; boosts stack +30 min) → `UseItemResult`.
  - Schema v10: Crates, Consumables, Boosts.
- **Client**
  - `Controllers.InventoryController` (+ Flow) uses three modules: the binder `InventoryScreen`, the pure
    `InventoryModel`, and `Motion`.
  - The controller holds the shown count until the reveal. On an open it does the away wipe, then
    `LobbyController:Back()` so you can **walk during the show** (`WalkDuringShow`). It hides the lobby buttons
    (`HideLobbyHud`) and **comes back to the Inventory by itself** at the end (not over pop-ups, deploys or a
    mid-show reopen).
- **Screen**
  - `StarterGui.UI.InventoryScreen` (ScreenPolicy Menu, Order 2 = DisplayOrder 42, OpenWipe).
  - The temp look: INVENTORY splat, three tabs (All / Crates / Consumables), a jelly panel of 206 × 232 tiles, a card
    with drop-odds bars and OPEN ×1 / ×5 / ×10, a locked ×10 that reads "NEED 3 MORE", a contents list, and
    BACK / ✖ buttons.
- **Binder API**, which the controller depends on and v2 keeps:
  `bind(gui, actions)`, `SetState`, `PlayEntrance`, `Step`, `OpenCard / CloseCard / IsCardOpen / CardItem`,
  `Throw`, `Feedback`, `PunchCount`, `Reset`, `GetDefault`, `Inspect`, `Destroy`, `SetTab / CycleTab`.

**The plan: keep the server, the controller and the hand-off as they are. Replace the template, the binder and part
of the model.** That is the smallest change, and every live behaviour above carries over.

## 2. The screen (your Figma geometry, 1920 × 1080 Board, every part anchored 0.5, 0.5)

```
 ┌──────────────────────────────────────────────────────────────────────────────────────────────┐
 │                [crate] Inventory                              [ ✖ ]   ← CloseBtn = BACK      │
 │                        Extra cases, consumables, …                    Heading 610,118 696×155│
 │                [x7 ][x1 ][x3 ][x12][x3 ][x2 ]                         Grid 610,288 · 6 cols  │
 │                [Koi][Cos][Neo][Str][2XP][2C ]   ← slots 111×112, pitch 117 × 127             │
 │                [x1 ][   ][   ][   ][   ][   ]   ← empty wells fill the 2 rows; more scroll   │
 │  (party bar:                                                                                  │
 │   hidden)      ┌──── the pop-up (Figma CrateCard 600×400, centred 960,540) ────┐              │
 │                │ Koi Crate                                   [ ✖ ]             │              │
 │                │            [crate]  x7                                         │              │
 │                │ [Contents View] [Use x1] [Use x5] [Use x7]                     │              │
 │                └────────────────────────────────────────────────────────────────┘              │
 └──────────────────────────────────────────────────────────────────────────────────────────────┘
```

- **Grid:** the Figma slot (Card, Icon, ItemName, Count) is the template, cloned once per item. NEW items come first,
  then crates by value, then consumables, which is the live InventoryModel order. Empty wells fill the two rows,
  as in RIVALS. With more than 12 items the grid scrolls (a ScrollingFrame of the same box; the third row peeks).
- **Slot extras:**
  - a **NEW** sticker in the card's top-left, until you open the item's card;
  - a running boost's **timer chip** in the same spot;
  - a crate used down to 0 **dries out**, and the slots after it slide left.
- **The pop-up** is your CrateCard, centred under the heading (D1), with a full-screen dim under it. **Your Odds**
  (the OddsCard) and **What it does** (consumables) appear in the same spot and swap with a spring.
- **Your Odds rows** are your Figma row:
  - the thumb is the small button face in the skin's **rarity colour**, holding the skinned gun;
  - the name has a black outline and the rarity gradient, with the soft glow behind it;
  - the second line reads "Legendary Skin for Ink AK";
  - the right column shows the skin's own %;
  - skins you own get an **OWNED** chip.
- **Odds:** the rows run best first. Each skin's % is its tier % ÷ the skins in that tier, so Koi Crate is 3 % / 11 % /
  9 % / 10 % / 8.75 %. The list scrolls with your white pill as the scrollbar, and the **fine print** sits at the end
  (Roblox odds disclosure).
- **Buttons:** your Base face, split as imported: Glow, OuterLine, a native Main gradient, and the baked InnerLine +
  Shine.
  - Busy (an opening is running): every Use turns **grey**.
  - Rarity thumbs and grey faces need their own baked InnerLine / Shine / Glow: 5 rarities + grey, made with the import
    skill's overlay bake (~18 uploads).
- **Party bar:** stays in the template as `Board.SideBar`, with `Visible = false` and the attribute
  `PartyEnabled = false`. Nothing reads it, so turning it on later is a template change plus a party feature.

## 3. Use ×1 / ×5 / ×10, or your max (your point 1)

The rule for crates (InventoryModel `useCounts`):

| You own | Buttons |
|---|---|
| 10 or more | **Use ×1 · Use ×5 · Use ×10** |
| 6 – 9 | Use ×1 · Use ×5 · **Use ×N** (your max, e.g. ×7) |
| 5 | Use ×1 · Use ×5 |
| 2 – 4 | Use ×1 · **Use ×N** (e.g. ×3) |
| 1 | Use ×1 |

- **No button is ever locked or doubled** (D2). The temp frame's grey "NEED 3 MORE" ×10 goes away.
- The row stays centred: the template keeps Use1Btn / Use5Btn / Use10Btn. The binder shows the ones it needs,
  rewrites `Label` ("x7"), and re-centres them, 136 px apart, as in your Figma.
- The server already accepts 1–10 and checks you own them. A press sends `RequestOpenCrate {CrateId, Count = N}`.
- Consumables show **Use ×1** only (D6).

## 4. Flows (each one is a video)

| Video | What it shows |
|---|---|
| `inv2_open` (11 s) | Hotbar Inventory → the SPAWN splat wipe (as today) → the heading settles, the crate splats in, the title and line stamp, the ✖ stamps, and the slots land in a wave with their counts and NEW stickers. Hovering a slot lifts it, adds the yellow ring and bobs the item. The big ✖ goes back to the lobby with no wipe, and the lobby HUD pops back. |
| `inv2_card` (14.5 s) | Koi Crate → the card grows out of the slot to the middle and the grid dims. Contents / VIEW → **Your Odds** (rows pop in, best first). The list scrolls with the white pill, the fine print sits at the end, and owned skins say OWNED. ✖ goes back to the card, and ✖ again closes it. |
| `inv2_max` (16.5 s) | **Your point 1.** Street Paint ×12 → ×1 · ×5 · ×10. Koi ×7 → ×1 · ×5 · **×7**. Neon ×3 → ×1 · **×3**. Cosmic ×1 → ×1. |
| `inv2_use7` (22 s) | Use ×7 → lime burst, the crate leaps out, the card dries, the splat wipe covers → **all 7 Koi Crates drop on the lobby plate** (new 3D clip): LEGENDARY!, then "UNBOXED ×7" with duplicate coins. The Inventory comes back by itself: Koi ×7 → 0, its slot dries out, and the rest close up. |
| `inv2_consumable` (12 s) | 2× XP Boost → the same card with **Details / VIEW** + Use ×1. Details shows what it does and "LASTS 30:00 · NOT ACTIVE". ✖ goes back. Use → **ACTIVE!** stamps, ×3 → ×2, the card closes itself, and the slot gets the live timer chip. |
| `inv2_phone` (12 s) | The same screen in an 852 × 393 phone, at true size, with phone mode on (§6): tap a slot, the card opens big, Your Odds swipes, and ✖ / ✖. |

**Motion** reuses the live kit. The entrance runs at the ¼-speed InkSplat kit, like every screen. Feedback runs at
full speed, and the pop-up at 2×:

| Moment | Motion |
|---|---|
| Heading | Panel land; the crate icon Splat 0.08 s; Title / line Stamp 0.16 / 0.24 s; ✖ Stamp 0.2 s |
| Slots | Dot wave 0.14 + 0.035 × (col + row) s; counts Stamp +0.16 s; NEW Dot +0.12 s, wobble every 3 s |
| Hover | Lift 6 px, ×1.06, yellow ring, item bob ±4 px / tilt ±4° |
| Press | 0.93 → 1.06 → 1 (0.26 s) + an ink burst and 6 droplets in the item's colour |
| Pop-up | Grows from the slot to the centre (outCubic 0.3 s, Panel land at 2×); dim 0 → 55 % in 0.2 s; title / item / count / buttons stamp left to right, 0.06 s apart |
| VIEW / ✖ back | Card ↔ Your Odds slide on the live kill-feed spring (14 / s); rows pop in 0.04 s apart |
| Close | Card dries at ×1.8 (0.36 s), dim out 0.2 s |
| Use (crate) | Burst; the crate squashes (0.12 s) and leaps 360 px; the card dries; the wipe starts 0.3 s after the press (unchanged hand-off) |
| Return | The wipe opens back on the Inventory; it lands again; the count punches (×1.35); a 0-count slot dries and the others slide left (0.35 s) |
| Use (consumable) | ACTIVE! Stamp (−10°), count punch, the card closes after 1.6 s, timer chip Stamp |

## 5. Template work (on the imported draft, in Drafts, then swapped in)

| Step | What |
|---|---|
| T1 | `Board.Popup` holds three views at one spot, centred 960, 540: `CardView` (from CrateCard), `OddsView` (from OddsCard), and `DetailsView` (OddsCard's plate, title and ✖, plus a `Body` text and a native `Status` bar). `Screen.PopupDim` is a full-screen black at 45 % transparency, under the Popup. Views clip through a rounded CanvasGroup (Roblox clipping ignores UICorner). |
| T2 | `Grid` becomes a ScrollingFrame with the same box; `Slot1` moves to `Board.Templates` (Visible false) as the slot template. Each slot gets native `New` (pill + "NEW") and `Timer` (lime pill + label) parts. |
| T3 | `OddsView.List` becomes a ScrollingFrame; `Row1` goes to Templates. The native scrollbar is hidden and your `ScrollBar` becomes the thumb. `Fineprint` (a TextLabel) is added. |
| T4 | Faces: rarity Thumb faces (Common/Uncommon/Rare/Epic/Legendary) and a grey Use face: Main gradients plus baked Glow / InnerLine / Shine (skill overlay bake, ~18 uploads). The binder swaps the image ids per state. |
| T5 | `CardView.Stamp` ("ACTIVE!", lime pill, −10°) added; `Count` gets room for "x999". |
| T6 | `Board.SideBar.Visible = false`, `PartyEnabled = false` (party on stand-by). |
| T7 | Phone mode (§6): `Board.Backpack` (a new frame holding Heading, CloseBtn and Grid) gets a `UIScale "Phone"`, and `Popup` gets another. |
| T8 | Crate icons as images (D8): Koi is your Figma art (uploaded); the other three crates are rendered like the preview's icons (3 uploads). Consumables keep their live icon ids. |

## 6. Devices

- **PC / console / tablet:** the Board (16:9, aspect-locked) scales with the screen. The import's probe passed at 11
  sizes (iPhone SE … 4K).
- **Phone** (screens under 500 px tall): phone mode puts a `UIScale 1.3` on Backpack and 1.8 on the Popup.
  - On an 852 × 393 phone, slots are ~52 px and card buttons ~79 × 39 px. Without it, slots are 40 px and buttons
    44 × 22 px.
  - The Board still fits, and the card stays inside the screen. See `inv2_phone`.
- **Gamepad:**
  - `UiFx.LinkGrid` over the slots, with the yellow ring as the selection;
  - A opens a card; in the card the D-pad moves along the buttons;
  - B goes back (Odds → card → closed → lobby), and the shoulder buttons scroll Your Odds.
  - The live controller's Esc / B order (`CloseCard` first, then Back) already does this.
- **Touch:** a tap is a click; there's no hover, so the press look shows on touch.

## 7. Build steps (after your answers)

| Step | What | Where |
|---|---|---|
| B1 | Template T1–T8 on a copy of the draft (`Drafts.InventoryScreen_V2`), checked with the import skill's probe (11 sizes) and inner check | Studio, Drafts only |
| B2 | Bake + upload the rarity / grey faces and the 3 crate icons | figma-roblox-ui-import skill (prepare.py overlay bake) |
| B3 | InventoryModel: `useCounts` (§3), no tabs (D4) (SetTab / CycleTab stay as no-ops), the Figma slot order, flat odds rows + description text, details text | `InventoryController.InventoryModel` + spec (useCounts: 12 → 1/5/10, 7 → 1/5/7, 5 → 1/5, 3 → 1/3, 1 → 1, 0 → none) |
| B4 | Binder v2, same API; Motion reused (+ the view spring, the slot dry / slide) | `InventoryController.InventoryScreen` + spec on a clone of the v2 template; the v1 binder stays as `InventoryScreen_V1` for rollback |
| B5 | Swap: the temp template → `Drafts.InventoryScreen_Temp`; v2 → `StarterGui.UI.InventoryScreen` (same name, so Keys / ScreenPolicy / count specs stay valid) | Studio + Inventory / UIKit filters |
| B6 | Controller: no change expected. Check Busy → grey Uses, the held count, the return, the badge | Tests.Inventory filters |
| B7 | Live playtest with Studio in front: open, card, odds scroll, Use ×1 / ×5 / ×max, return, consumable, close; phone emulator; gamepad | Playtest (after checking no other session is in one) |

Rollback: swap the templates back. The binder feature-detects the design (`Screen.Board.Popup` → v2, else v1).

## 8. Roblox rules (crates bought with Robux, now or later)

- The odds must show before purchase: Your Odds plus the fine print cover it.
- Check `PolicyService ArePaidRandomItemsRestricted` before selling crates in the Shop (earned crates still open).
- No trading until `IsPaidItemTradingAllowed` is checked.

## 9. Decisions for you

| # | Question | Recommendation (built if unanswered) |
|---|---|---|
| D1 | Where the card opens | **Centred pop-up over the dimmed Inventory, with Your Odds replacing it in place** (your clip + the temp frame). Alternative: keep the Figma spots (card bottom-left, odds bottom-right, both visible under the grid) |
| D2 | ×5 when you own fewer than 5 (or exactly 5) | **Hide it** (no locked or duplicate buttons; §3). Alternative: show it grey with "NEED k MORE" |
| D3 | After a crate show | **Come back to the Inventory by itself** (live today). Alternative: stay in the lobby like RIVALS |
| D4 | Tabs | **None**: one grid, crates first, as your Figma has. Alternative: bring back All / Crates / Consumables pills |
| D5 | Coins / gems on this screen | **None** (Figma has none; the lobby shows them). Alternative: add the currency bars |
| D6 | Consumables | **Same card: Details / VIEW + Use ×1**. Alternative: also ×5 |
| D7 | Phone mode | **Yes**: Backpack ×1.3, Popup ×1.8 on screens under 500 px tall |
| D8 | Crate icons | **Images** (Koi = your Figma art; render the other three). Alternative: the live ViewportFrames with the real models |
| D9 | Party bar | **Hidden, not wired, kept in the template** (your point 2) |
| D10 | Odds extras | **OWNED chip + fine print** on Your Odds |

## 10. Risks

- **ClipsDescendants ignores UICorner.** The sliding views need a CanvasGroup (UICorner) clip.
- **Baked faces are per colour.** A recoloured Main needs its own Glow / InnerLine / Shine pictures (T4), or the
  shine keeps the old hue.
- **Small text on phones** without phone mode (20 px design text → ~7 px). D7 covers it.
- **ScrollingFrame CanvasSize** scale is relative to the parent (LeaderboardScreen note).
- **Peers in the same Studio** (Equip, Weapons) edit Keys / ScreenPolicy / LobbyController. This plan touches none of
  them; the swap keeps the screen's name.
- **Studio must be drawing** for tween-timing specs.
