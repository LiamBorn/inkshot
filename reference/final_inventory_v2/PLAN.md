# FinalInventory with pages in Roblox: look, motion and scaling plan

2026-11-11/12 · **BUILT and LIVE in WIP** (your call, 11-11: "Build this plan within Studio under WIP place"; lead + 3
sessions, `build/CONTRACT.md`, records in `build/*/CHANGES.md`, captures in `build/captures/`). Swapped in 2026-11-12
~02:52Z: the live `StarterGui.UI.InventoryScreen` has the `Pages` look with `Look = "Pages"`; **rollback = `build/lead/rollback.lua`
(`Look = "Final"`, the 11-05 look), no code change.** Filtered suites green (Inventory 429/0, UIKit 145/0, Titles 94/0, Crates
165/0, Lobby 1050/0, contracts, WearSkin, Passives); live playtest passed (pages, wrap, Q / E, crate opening and return,
EQUIP skin + title, INSPECT, "+" → Shop); the mouse wheel over a card failed live and was fixed 11-12 03:50Z. Not
published; a real gamepad check and a live wheel re-check are owed.

**Plan page:** https://claude.ai/artifact/8vmr2LDc9N2ahyA3UFDAQ6 (private; the videos and stills are published with it).

## ★ picks applied (2026-11-11, the user: "Add the Recommended picks and then show me what it looks like in Claude")

All 28 ★ of §8 are now the plan. The videos already showed every ★ choice, so they are unchanged; the empty-state still and the
Figma comparisons were redone. What changed:

**Figma, FInalInventory `1606:1144`** (edited in place; your layer names kept; nothing deleted; the group is still exactly 1920 × 1080):
- **D2 / D3 / D4 / D5, page 1 of your things:** eight skin cards fill the free slots, newest first after the boosts, each on its own
  rarity card (no count splat at first; since the next round each has one, x1): Legendary **Dragon Gate** `2001:38` and **Wildstyle** `2001:73` (Equipped), Epic **Throw-Up**
  `2001:108` (Equipped) in `Item Cards · Row 2`; Rare **Tide Pool**, **Bubble Letters**, **Hazard Tape**, Uncommon **Cherry Blossom**,
  **Tide** in the new group **`Item Cards · Row 3`** `2001:318`. Each `Item (skin picture)` holds that gun in its skin (uploaded, FIT);
  subtitles read "Ink X skin" or "Equipped" (#49F365). Your two hidden spare Koi cards stay hidden under them.
- **D7:** the Page Count reads **1/3** (`1972:101`).
- **D20:** `Empty Slots` `1987:46` now has a well under all 15 slots (`Empty Slot 1–7` `2001:319–325` added).
- **D6:** your hidden **Selected · Legendary · Koi Crate** `1967:323` now sits on the Koi Crate's slot, named "(hover / pop-up open
  state)": the look the Koi card takes when you point at it or its pop-up is open.
- **D21:** the hidden `Empty (state)` reads "Open crates and play Missions to fill it" + SHOP (centred where yours was). Its
  "Nothing here yet" title, added here, was removed later the same day at your request (below).
- **D17:** a hidden **`Skin / Title (state)`** `2001:340` in CrateOpening: the gun in its skin (308 × 106), "Legendary · Ink Burst
  Rifle" in the rarity's colour, **INSPECT** (blue) where CONTENTS is and **EQUIP** (green) where the amounts are, plus hidden
  **PREVIEW** (titles) and **EQUIPPED** (#2E2E2E) states. `page/stills/figma_pop_skin.jpg` shows it switched on.
- **D24:** a hidden **`Pager Click Splats (on click only)`** `2001:349` behind the Pager: your Map Voting splat in the arrows' pink
  #F4B4B4, 108 px, ±14°, centred on ‹ and ›.
- Unchanged: the 999,999 bars (the widest value), the Koi picture (your peach sample; the game keeps its koi-pattern art), the pop-up's
  crate state, the 35 % pager.

**Preview:** the empty state's copy (D21) and its centre (x 983, as in your frame). `figma_compare` now shows page 1 of the 33-thing
profile; your frame with the picks vs the preview: mean difference 3.2 / 255 (`page/stills/figma_vs_preview.jpg`). Before / after:
`page/stills/figma_picks.jpg`.

**Removed at your request (2026-11-11, the user: "Remove the "Nothing here yet""):** the empty state's title is gone from the plan.
- **Figma:** the `Title` text (Fredoka Bold 46, white, at board y 424) in the hidden `Empty (state)` `1643:49` was deleted. The line
  `Subtitle` `1643:45` and the `Shop Button` `1643:48` moved up 33.75 px, so they stay centred where the group was (y 457.75 and 510.25).
  The frame is still 1920 × 1080.
- **Preview:** the empty state is that one line and SHOP; the still `page/stills/empty.jpg` was re-rendered. No video shows the empty
  state, so none changed. Kept for going back: `page/stills_before_no_title/`.
- Don't add the title back unless you ask for it.

**CONTENTS removed from a crate's pop-up (2026-11-11, the user: "Remove this pop up frame where it shows what consists within a
crate", with a screenshot of the CONTENTS odds list):** a crate's pop-up no longer shows what's inside. The CONTENTS button went with
its list, since opening that list was all it did. The pop-up is now the crate, its count and the amounts you can open (x1 / x5 / x10),
centred. Boosts keep their description where CONTENTS was, and skins and titles keep INSPECT / PREVIEW and EQUIP.
- **This reverses the 11-04 pick D9 (CONTENTS → your odds, live in WIP today) at your request.** The switch `InventoryMotion.Contents
  = true` brings it back; the new look ships with it off.
- **Figma:** your CONTENTS button (`USE` `1633:1821`) and its turned selected state (`SelectedBuy` `1633:1824`) are parked, hidden, in
  `Removed at your request (11-11) · CONTENTS + its selected state (kept hidden)` `2004:38` (nothing deleted). x1 / x5 / x7 and their
  selected states moved 111.5 px left, so the row is centred on the Box (x 823.5, 922.5, 1021.5). `page/stills/figma_no_contents.jpg`.
- **Preview:** `FI.CONTENTS.on = false`; the tour, pop-up and console demos no longer press CONTENTS (the pad's X is for INSPECT /
  PREVIEW only). Re-rendered: tour, half-speed tour, pop-up, opening, console, phone. Kept: `videos/v3_with_contents/`,
  `page/stills_before_no_contents/`.
- **One thing to keep in mind (D29):** if crates are ever sold for Robux, or for gems bought with Robux, Roblox's paid-random-items rules
  want each item's odds shown before purchase. That belongs on the Shop's crate offer, not the Inventory.

**The Selected outline pops up on hover (2026-11-11, the user: "Have Selected outline pops up over a Frame when a user is hovering over
the frame"):** when you point at a card (or the pad focuses it), your Selected look (the leaning card with its white outline) now pops up
over it instead of fading in: UIScale 0.85 → 1 in 0.22 s Back Out with Roblox's overshoot, fading in over the first 0.08 s
(`page/stills/selected_pop.jpg` shows it step by step). Leaving fades it in 0.10 s as it shrinks to 0.95. The card's 4 % grow and the item's
8 px lift stay. The card whose pop-up is open pops it once and keeps it. Switch `InventoryMotion.SelectPop = false` = the 0.10 s cross-fade.
- **Figma:** no change (it's motion; your hidden Selected state on the Koi slot is the look it pops to).
- **Videos:** the six that hover or open a card were re-rendered (tour, half-speed tour, pop-up, opening, console, phone); pages and
  scaling never hover a card. Kept for going back: `videos/v2_selected_fade/`.

**Count splats on every card (2026-11-11, the user: "Add the Splat UI to all the different frames showing off how many items these
things have"):** every card now wears your green count splat, so every card shows how many you own: crates and boosts their count, skins
and titles **x1** (you own one of each). This changes D5, a ★ applied earlier today (it kept the splat on stacks only); the switch
`InventoryMotion.CountOnAll = false` brings that back.
- **Figma:** the `Count Splat` on the eight skin cards is shown, each reading "x1" and centred on its splat (`Count` `2001:72`, `2001:107`,
  `2001:142`, `2001:177`, `2001:212`, `2001:247`, `2001:282`, `2001:317`). The Koi's hidden Selected state now reads **x7** at the cards'
  count size (21.6), like the Koi card. Still 1920 × 1080. Your frame vs the preview: 3.4 / 255.
- **Preview:** `FI.COUNTS.all` (on); the splat stamps in on every card at open (M1 / I2) and on titles too (page 3).
- **Videos and stills:** all 8 videos and every still with a skin or title re-rendered. Kept for going back: `videos/v1_count_on_stacks_only/`,
  `page/stills_before_counts/`, `preview/art/figma/frame_full_picks.png` (your frame with the picks, before the counts).

**Kept from before the picks:** `page/stills_before_picks/` (the first comparison and empty-state stills),
`preview/art/figma/frame_full_v1_before_picks.png` (your frame this morning) and the demo `figma_compare_v1`. To undo the Figma
changes: delete `2001:38`–`2001:349` (the eight cards, Row 3, the seven wells, the two hidden states), set the page count back to
"30/50", the empty copy back, and move `1967:323` back to row 2, column 5.

**What you asked (2026-11-11):** "Create me a detailed plan including Videos of the 'FinalInventory' Frame. This inventory frame will
include everything that a player has within there Inventory. 1. Tween, Animate, and add Effects to the UI 2. Make sure to include
Inventory Frame when a player opens the Inventory Button, If a player clicks on a button it'll show the pop up frame, and crate opening
animation 3. Make sure to have the player/user to be able to turn pages depending on if the player uses up all of the entire page, also
make it so that a player is able to scroll through the different pages" (with a screenshot of the frame).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot), read only; the art was exported from temporary off-canvas copies, deleted by id:
- **FInalInventory** `1606:1144` (your layer name), a 1920 × 1080 group at (−6587, 11300), board = `Base Color` `1606:1145` (#FF5C5C) + Pattern:
  - **Item Cards · Row 1** `1620:1499` and **Row 2** `1620:1565`: your rarity cards (sunburst, checker, corner accent, sparkles) at
    194.4 × 241.2, on a centred 5 × 3 grid (x 439.4 + 211.68·column, y 148 + 274.32·row). Seven show: Epic Cosmic Vault Crate x12,
    Legendary Koi Crate x7, Uncommon Neon Arcade Crate x3, Common Street Paint Crate x1, Rare 2× XP Boost x2, 2× Coin Boost x5,
    Quest Reroll x1. Hidden: two spare Koi cards and **Selected · Legendary · Koi Crate** `1967:323` (your selected look: the card
    leans, a white 4.86 px outline).
  - **Empty Slots** `1987:46`: eight card silhouettes, black at 16 %, on the free slots.
  - **Pager** `1972:98` at (785, 972), the whole group at **35 %**: ‹ (a ">" turned 180°), the **Page Count** pill "30/50", ›
    (#F4B4B4 boxes, #7A3A3A Fredoka Bold 40).
  - **CrateOpening** `1633:1803` (hidden): the pop-up, as of 11-04 (Box, red X, title, picture, x7, CONTENTS (parked, hidden, since 11-11), x1 x5 x7, the
    turned SelectedBuy / BuySelected states with their halftone and splats, the hidden consumable Description).
  - **Empty (state)** `1643:49` (hidden), BACK (`Mechanic's Shack`), the coin and gem bars, `Roblox Topbar (Core UI)`.
  - Gone since the 11-04 plan (removed by you): the corner splats (`Splats Behind`), the pop-up's border splat, the halftone on the
    Selected card. They stay off (§2).
- Not changed and not part of this plan: **CrateOpeningUI** `1969:38` (the crate opening's own plan, `reference/crate_opening`).

**Motion reference:** no new recording came with this ask. This is the same Mamba menu family as FinalSettings, Missions, Shop and the
11-04 Inventory, so the pace is that recording's, measured on 11-02 (§1). The crate opening is the 11-11 crate plan's, measured from the
Rivals video. Nothing in either recording turns pages, so the page turn follows the pace rule (every control ≤ 300 ms).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, drawn from your exported card art and shapes, in FredokaOne, the face Fredoka becomes in Roblox):

| Video | What it shows |
|---|---|
| `tour.mp4` (17.6 s) | Lobby → the bar's INVENTORY button → your SPAWN wipe (menu speed) → page 1 drops in → hover (your Selected outline pops up) → › → the wheel → page 3 → the wrap back to page 1 → the Koi Crate's pop-up → SelectedBuy on CONTENTS / x1 / x5 / x7 → X → BACK |
| `tour_halfspeed.mp4` (35.2 s) | The same at half speed, to study each tween |
| `pages.mp4` (14.2 s) | The pager in detail: its 35 % rest look, hover, ‹ and ›, Q / E, the wheel's one-page-per-notch gate, turning again mid-slide, page 3's wells |
| `popup.mp4` (17.4 s) | Every kind of pop-up: a crate (only the usable amounts, centred), a boost (its description, a 6th arrives and x6 pops up), a skin (INSPECT, EQUIP → EQUIPPED), Backspace, a title on page 2 (PREVIEW, EQUIP) |
| `open.mp4` (19.4 s) | One full page (13 things, 1/1, no arrows) → the Koi Crate → x5 → **the 11-11 crate opening** (the real Koi chests on the ground, cards over them, pulled into INVENTORY, Bamboo's +2,500) → back on the pop-up (x7 → x2) → page 1 is full, so **page 2 opens** (1/1 → 1/2, the arrows pop in) → the new skins shine → page 2 → BACK |
| `console.mp4` (14.6 s) | TV: A on INVENTORY, 92 % safe area, the ring, ▶ past the last column turns the page, RB / LB, A → pop-up with the ring on x1, ▶ between the amounts, B, B |
| `phone.mp4` (15.4 s) | Phone: one row of 5 per page, swipe (the page follows your finger), a short drag that settles back, ‹ ›, tap a card, tap outside, BACK |
| `scaling.mp4` (15.4 s) | The same screen turning a page on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The counts and owned things are demo profiles (33 things = 3 PC pages; 13 things
for the opening); in the game they are live. Your frame vs the preview (PC, same items): mean difference 2.0 / 255 before the picks,
3.2 / 255 with them (`page/stills/figma_vs_preview.jpg`).

---

## 1. What the reference recording does (measured frame by frame)

The Mamba menu, 2936 × 1834 at 60 fps, 11.25 s (`source/motion_reference.mov`, the recording FinalSettings, Missions, Shop and the 11-04
Inventory used; `source/frames/overview.jpg`).

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards (Settings → Rank) | The old content goes in 1–2 frames; the background switches in the same frame | ≈ 33 ms |
| | The cards fade in one by one with a small rise | 33–66 ms apart, ≈ 150 ms each |
| | List rows come in top to bottom | ≈ 33 ms apart, ≈ 130 ms each, all in by ≈ 0.45 s |
| Settings opens | Tabs slide in, the panel fades up, rows drop in, buttons last | ≈ 0.6 s in all |
| Hover a button | It grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close | The menu fades out | ≈ 100–150 ms |
| Page turn | **Not in the recording** (nor in the Rivals video) | the pace rule below |

It never bounces whole panels, loops or idles. **Pace rule (kept):** every control tween ≤ 300 ms; page 1 is in ≈ 0.74 s after the
wipe (15 cards, 35 ms apart); a pop-up is in by ≈ 0.45 s; a page turns in 0.30 s. Ink runs at its own quarter speed (§5a).

## 2. Your earlier picks this plan keeps

- **11-04 / 11-05, the first FinalInventory plan (built, live in WIP):** the pop-up grows out of the clicked card (D6) and shrinks back
  (M8); SelectedBuy (turned 2°, halftone) on hover / pad focus, its splat only on a click (D7); only the usable amounts (D8, today's
  `useCounts`); after an opening you are back on the pop-up (D11); a stack that runs out leaves
  and the rest move back (D12); consumables in the same grid with their description where CONTENTS is (D3); the gamepad ring, B closes the
  pop-up first (D17); no dim behind the pop-up (D28); a tap outside closes it (D32); the board from `Base Color` (D24).
- **11-05:** the pop-up's count sits under its picture (`OWNED_DROP`, per-picture `ART_BOTTOM`). Unchanged.
- **11-04 D4 (your five colours per item):** kept and now named as rarities on your new cards: Cosmic Vault Epic (purple), Koi
  Legendary (orange), Neon Arcade Uncommon (green), Street Paint Common (grey), the boosts Rare (blue). The same colours as before.
- **11-08:** Legendary cards carry the CardShine band (0.8 s pass every 2 s). Kept, on Legendary cards only.
- **10-13 + 11-06:** opening a menu plays your SPAWN splat wipe, at the menu speed (Speed 3, Hold 0.1, ≈ 0.8 s). Back has no wipe.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **11-04 (Missions), your button-ink rules:** a bar's splat lands at its left end, only on a click, in the button's own colour; hover and
  focus only grow a button. Small squares (the pager's arrows) take their splat centred.
- **11-04 (Missions), hide what can't be used yet:** a new amount pops in (M12); the pager's arrows wait until a second page exists (D9).
- **11-05 + 11-11 (crate plan round 5): no badges or counts on the lobby bar.** The INVENTORY button keeps its badge off
  (`Badges = false`); nothing counts new items there. New things shine once in the Inventory instead (D16).
- **11-11, your own frame changes:** your rarity cards replaced the old card art; 0.72 × onto a 5 × 3 grid; your Pager and Empty Slots;
  you removed the corner splats, the border splat and the card halftone. **They stay removed** (D25).
- **11-11, the crate opening plan (all ★ applied, not built):** the real 3-D crates appear on the ground, open one by one, each card over
  its crate, pulled into INVENTORY, back on the pop-up 0.5 s after the last card. This plan shows it as it is and adds nothing to it.
- **11-04 Shop D11:** the "+" buttons open the Shop at CURRENCY PACKS once the Shop exists. The Shop is live now
  (`ShopController:OpenAtPacks()`), so this plan applies that pick (D22).
- **Changed at your request (11-11, later):** D5, applied with the picks earlier today, kept the count splat on stacks only; you asked for
  it on every card, so skins and titles show x1 too (`CountOnAll = false` = the earlier way).
- **Reversal at your request (11-11):** the 11-04 pick **D9** (CONTENTS toggles a crate's odds list, live today) is removed: a crate's
  pop-up shows only the amounts (`Contents = true` brings it back).
- **Reversal at your request (11-11):** the 11-04 pick **D14** ("past 10 stacks the grid scrolls by rows") is replaced by **pages**, which
  your frame and your message ask for. The row scroll stays one switch away (`InventoryMotion.Pages = false`).

## 3. How it will look in Roblox

The look is your frame, drawn the way the importer draws it:
- **Text:** FredokaOne, TextSize = **1.155 × the Figma size** (card names 14.83 → 17.1, subtitles 10.87 → 12.6, counts 21.6 → 24.9,
  the page count and BACK 40 → 46.2). Long names shrink to fit their card (`TextScaled` inside the name box) on PC.
- **Cards:** one **body picture per rarity** (plate, face, Shade, sunburst, checker, corner accent and sparkles flattened, 5 pictures,
  exported at 2×) and one **Selected picture per rarity** (your leaning card with its white outline, 5 pictures) on top of it, popping up
  on hover. Ten pictures serve every card. On top: the item, the name, the subtitle and your green count splat on every card (stacks show their count, skins and titles x1; the Map
  Voting splat, tinted).
  - **The item:** crates and boosts use today's uploaded pictures (`CrateIcons`, `ConsumableConfig.Icon`). **Skins** use today's live
    ViewportFrame of the gun in its skin (`WeaponModels.icon`; no skin pictures are uploaded anywhere), only on the page you see (D23).
    **Titles** use today's `TitleRender` (Surface "Preview"), the look they wear over your head.
- **Wells:** your Empty Slot silhouette, one ImageLabel at 16 % (ImageTransparency 0.84), under every slot (D20).
- **Pager:** three parts at 35 %, as in your frame, each part with its own transparency (that is what the importer does with a group's
  opacity; it reads the same as your group).
- **Pop-up:** today's live one without CONTENTS (removed at your request, 11-11): a crate shows only its amounts, centred. A boost keeps
  its description where CONTENTS was; skins and titles get INSPECT or PREVIEW there and EQUIP where the amounts are (D17). Its ink lands
  in the clicked card's rarity colours.
- **Roblox's top bar** is Roblox's own; the board keeps its top-left 240 × 64 clear.

**Screen tree** (a fourth look inside today's `InventoryScreen`, so the ScreenGui, DisplayOrder 42, the LobbyFlow id and the specs stay):

```
InventoryScreen (ScreenGui, Menu layer DisplayOrder 42, IgnoreGuiInset, ScreenInsets = DeviceSafeInsets)
├ Minimal / Screen / Final     today's looks (Final is live; Look = "Final" is the rollback)
└ Pages                        this plan (Look = "Pages")
  ├ Background                 Base Color #FF5C5C + Pattern, fills the screen (also outside the board on 21:9 / 4:3)
  └ Board                      1920 × 1080, centred, scaled (§6), AnchorPoint 0.5, 0.5
    ├ Band                     x 395–1525, y 100–960, ClipsDescendants (a hard stop behind the soft edge fades)
    │ └ Page_1 … Page_N        each Position.X = rel(page) × 1200 (wraps, §5 M16); Slot_1 … Slot_15:
    │                          Well, Card (Body, Selected, Shine, Item, Name, Subtitle, Count (Splat + LabelA/B))
    ├ Pager                    Prev (Box, Label, Splat), Count (Pill, LabelA, LabelB), Next; LB / RB glyphs on console
    ├ Left (pinned left)       Back
    ├ Right (pinned right)     Coins, Gems (icon, holder, number, +, +N)
    ├ Popup                    today's (Box, X, Title, Art, Owned, Open1-3, Desc) + Inspect + Equip; no List / Contents (removed 11-11)
    ├ FlyLayer                 ink droplets
    └ FocusRing                gamepad only
```

**Copy fixes for the build** (your frame keeps its placeholder copy):

| In your frame | Becomes | Why |
|---|---|---|
| "30/50" | **"page / pages"**, e.g. "1/3" (★ D7) | the arrows beside it turn pages; a full profile is 80 things = 6 pages, so "30/50" can't happen |
| 999,999 / 999,999 | your coins / gems | live (gems are real since 11-04) |
| The seven cards | everything you own, one card each (D2), in order (D3) | live |
| "No crates yet" / "They'll be in the Shop when it opens" | one line, "Open crates and play Missions to fill it" (★ D21; no title since 11-11, your call) | it lists more than crates, and the Shop is open |
| "Koi Crate" / "x7" in the pop-up | the clicked thing's name and count, or for a skin / title its rarity and gun | live |
| The Koi picture (your peach sample) | each crate's own picture; the Koi Crate's koi-pattern art is live since 11-05 | open since 11-05: keep the game's art, or upload yours |

## 4. The screen, element by element

✅ live today · 🆕 small client work · 🔧 needs a new system. Read-only code map of the newest WIP autosave (2026-11-11 07:00), checked
against the 11-05 build mirrors: `source/CODEMAP.md`.

| Element | Game field / system | Default / range | Status |
|---|---|---|---|
| INVENTORY → this screen | LobbyScreen bar `InventoryBtn` → `actions.Open("Inventory")` → LobbyFlow `Inventory` → `InventoryScreen`; the dispatcher `designOf` binds by `Look` | tab 2 of 5 | ✅ route; 🆕 a fourth look `Pages` (§7) |
| Opening wipe | ScreenPolicy `OpenWipe = true`; OpenWipe `Speed = 3`, `Hold = 0.1` | ≈ 0.8 s | ✅ |
| DisplayOrder | Menu 40 + 2 = **42** (Exclusive, FreeCursor, Modal) | — | ✅ keep |
| Grid | today: a ScrollingFrame, 5 per row, 2 rows in view, rows scroll past 10; **no pages** | ≤ 7 cards today | 🆕 15 per page (10 tablet, 5 phone), the page strip, wells |
| What it lists | `InventoryModel.items`: crates + consumables only. Skins (`Inventory.Items` SkinId, 50, one copy each) and titles (`OwnedCosmetics`, 23 + Developer) are owned and in the view, but not listed | 0–80 cards (6 PC pages) | 🆕 skins + titles (D2) |
| Order | crates NEW first, then by Value (6,000 / 5,000 / 3,000 / 1,500), then consumables | — | ✅ + 🆕 skins / titles newest first (D3) |
| Card rarity / colour | `FinalColors` (your five) picked per item id; skins have Rarity; titles Common–Mythic + Developer | 5 colours | 🆕 by rarity (D4) |
| Card art | the 11-05 card pictures | — | 🆕 your rarity bodies + Selected pictures (10 uploads) |
| Item picture | `CrateIcons` (4), `ConsumableConfig.Icon` (3); skins: live ViewportFrame; titles: `TitleRender` "Preview" | — | ✅ / 🆕 |
| Count | "xN" on the splat (`finalCountText`) | crates 1–999, boosts 0–999, skins and titles always 1 | ✅; 🆕 the splat on skin and title cards, x1 (D5, 11-11) |
| Pager | none today | — | 🆕 page / pages, arrows (D7–D9) |
| Q / E, LB / RB | already routed to the Inventory: `InputRouting` → `LobbyController` → `InventoryController:CycleTab` → the binder's empty `CycleTab` | — | 🆕 a page turn (D13) |
| Mouse wheel | Roblox's ScrollingFrame scroll; SettingsFinal has a custom wheel handler | — | 🆕 one page per notch (D12) |
| Touch | taps (M4), Roblox's drag scroll | — | 🆕 swipe between pages (M18) |
| Card → pop-up | `_popOpen`: grows from the card, 0.24 s | — | ✅ |
| Pop-up: crate | x1 / x5 / x10 (`useCounts`), the X; today's CONTENTS toggle (`finalTiers`) is left out (removed at your request, 11-11) | — | ✅; 🆕 the amounts centred |
| Pop-up: consumable | `Desc` + USE amounts (`finalAmounts`), RequestUseItem | — | ✅ |
| Pop-up: skin | EQUIP = `RequestWearSkin {ItemId, SkinId}` (live); INSPECT = `LobbyController:OpenShowroom {ItemId, SkinId, Name}` (live try-out room); worn = `SkinByGun` | — | 🆕 the state + the calls (D17) |
| Pop-up: title | `TitleService:Equip` exists on the server; **no remote** (only the admin `title` command) | — | 🔧 RequestEquipTitle (+ RequestSchemas, RemoteFuzz template, spec) |
| Opening | `RequestOpenCrate {CrateId, Count}`; today's hand-off is the Lobby Minimal 2-D crate frame (`CrateHandoff` Auto → Frame); Done → `_startReturn` re-opens the pop-up | ×1–×10 | ✅; 🔧 the 11-11 Burst (its own plan, D18) |
| A stack runs out | `_runOut` / `_leave` | — | ✅ + 🆕 across pages (M11) |
| New things | NEW is a session-only tracker; Seen keys `Skin:<SkinId>` exist (Weapons screen) | Seen ≤ 256 | 🆕 the one-time shine (D16), no schema change |
| Coins / gems | `Inventory.Coins`, `Gems` (live since 11-04) | 0–1e9 | ✅ |
| "+" and SHOP | `_soon` ("Soon!"), pinned by a spec | — | 🆕 `ShopController:OpenAtPacks()` (live) (D22) |
| INVENTORY badge | computed, hidden by `Badges = false` | — | ✅ keep off |
| Weapons | 3–7 owned guns, managed on WEAPONS with loadouts | — | not listed (D2) |
| Emotes, passives, placeholder cosmetics | not real inventory items | — | not listed |
| Specs | Tests.Inventory (16), Tests.Crates (13), UIKit (screens, OpenWipe, DisplayOrders), LobbyFlow, RemoteFuzz, ProfileSchema, WearSkin, Titles | last 11-05: Inventory 351 / 0, Crates 165 / 0 | must stay green; InventoryLayout, InventoryFinal, InventoryPad specs change with paging |

## 5. Motion: every tween

Pace: every control ≤ 300 ms; cards 35 ms apart; page 1 in ≈ 0.74 s after the wipe; a pop-up in ≈ 0.45 s; a page turn 0.30 s.
Times are from the start of the moment; "+0.10" is a delay. M1–M13 and M15 keep the 11-04 numbers (the live InventoryMotion), so the
build reuses them.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's reveal + 0.05 s) | this page's cards, in slot order | +0.10 + 0.035·slot: Y −14 → 0, 0.15 Cubic Out; fade 0.15 Quad Out (the 15th is in at ≈ 0.74 s) |
| | | each count splat (every card) | +0.08 after its card: lands like a stamp (UIScale 1.6 → 0.96 → 1 at the ink's pace, I2) |
| | | its "xN" | +0.10 after its card: UIScale 0.6 → 1, 0.18 Back Out + fade 0.10 |
| | | coins, gems | +0.10 / +0.15: Y −18 → 0, 0.16 Cubic Out + fade |
| | | BACK | +0.30: X −46 → 0, 0.15 Cubic Out + fade |
| | | the pager | +0.30: Y +18 → 0, 0.15 Cubic Out + fade (to its 35 %) |
| | | the wells, Roblox's top bar | still: they come with the background |
| **M2** | **Hover / pad focus on a card** | the card | UIScale 1 → 1.04, 0.10 Quad Out |
| | | the item | Y 0 → −8, 0.12 Cubic Out |
| | | your Selected outline | **pops up over the card** (your call, 11-11): UIScale 0.85 → 1, **0.22 s Back Out** (Roblox's overshoot, ≈ 1.5 % past at +0.12 s), ImageTransparency 1 → 0 in 0.08 s Quad Out |
| | | leave | everything back, 0.10 Quad Out; the Selected look fades (0.10 Quad Out) as it shrinks to 0.95 (0.10 Quad In). No ink |
| **M3** | **Press** (every button) | the button | UIScale 1 → 0.94, 0.06 Quad In; back 0.14 Back Out (cards 0.96) |
| | | its splat | at its **left end** in its **own colour**, holds 0.35 s, dries 0.20 Quad In (I3); small squares centred |
| **M4** | **Touch** | — | no hover; the press starts on touch-down; a tap on a card opens its pop-up; a tap outside closes it |
| **M5** | **A card is clicked: its pop-up** | the card | M3 (0.96); its Selected outline pops up (M2) and stays while its pop-up is open |
| | | the pop-up | from the card's centre, UIScale 0.4 → 1: **0.24 Cubic Out**; fade-in 0.10 Quad Out |
| | | title, count line | +0.10 / +0.16: Y −10 → 0, 0.15 Cubic Out + fade |
| | | the picture | +0.13: UIScale 0.9 → 1, 0.20 Back Out + fade 0.12 |
| | | the buttons it has | +0.20 + 0.035·j: UIScale 0.8 → 1, 0.18 Back Out + fade 0.12 |
| | | the ink | +0.02: two splats in the card's rarity colours (plate, then face) under the Box (I1); +0.12 the X stamps in (I5) |
| **M6** | **Select a pop-up button** (hover / focus) = your SelectedBuy | the button | Rotation 0 → −2 (Figma +2°), 0.14 Back Out; halftone in 0.10; UIScale +5 %, 0.10 Quad Out. No ink |
| M7 | (CONTENTS) | — | moot since 11-11: removed at your request (`Contents = true` brings back the 11-04 toggle) |
| **M8** | **Close the pop-up** (X, B, Backspace, a tap outside) | the X, the pop-up | the X squashes and its red splat re-lands; +0.06 back into the card, UIScale 1 → 0.4 + fade, **0.18 Cubic In**; ink dries 0.20 |
| **M9** | **Open ×N** | the button, the screen | M3 + its green splat with **10 drops**, held through the hand-off (I6); today's spinner +0.06; at the server's OK the Inventory fades 0.20 Cubic In (UIScale 0.985), then **the crate opening** (D18) |
| **M10** | **Back from the opening** | the screen | no wipe: fade-in 0.20 Quad Out, UIScale 0.985 → 1, 0.22 Cubic Out, **the pop-up still on that crate** |
| | | counts, row, coins | +0.25: the counts roll (0.18 Cubic Out); the amounts re-lay (M12); a refund counts up (0.60 Cubic Out, "+N", the icon bumps) |
| | | the grid | the new skins are already in place (newest first, D3), so the grid never shuffles in front of you |
| | | the pager | +0.40: if a page was added, M20 |
| **M11** | **A stack runs out** | the pop-up, the card | +0.75 the pop-up closes (M8, no X ink); +0.98 the card: UIScale 1 → 0.85 + fade, 0.18 Cubic In; its splat dries 0.30 Quad In |
| | | everything after it | +0.12: one slot back, 0.22 Cubic Out, 30 ms apart; **the next page's first card slides in from the grid's right edge** to the last slot |
| | | the pager | +0.30: M20 if a page empties (you're moved to the new last page if you were on it) |
| **M12** | **Things arrive while it's open** (a quest reward, a purchase) | a stack's count | rolls (0.18 Cubic Out), the splat bumps, a green dot (I7); an open pop-up re-lays: labels roll, an unusable amount shrinks out (0.16 Cubic In), the row slides (0.22 Cubic Out), a new one pops in (UIScale 0 → 1, **0.28 Back Out**) |
| | | a new skin / title | its card slides in at the front of the skins, everything after it moves one slot (0.22 Cubic Out); M20 if a page opens; M21 |
| **M13** | **Close the screen** (BACK, B, Backspace) | this page's cards | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | everything | then fade + UIScale 1 → 0.985, 0.20 Cubic In; background 0.22; the ink dries with it (≈ 0.55 s for a full page) |
| M14 | (the 11-04 row scroll) | — | moot since 11-11: replaced by pages (M16–M18), at your request |
| **M15** | **Focus ring** (gamepad) | the ring | glides 0.12 s Cubic Out; **0.30 s when it rides a page turn**; a focused card wears M2, a focused button M6 |
| **M16** | **Turn a page** (‹ ›, Q / E, LB / RB, ▶ past the last column) | the page strip | one page (1200 px on PC) in **0.30 s Cubic Out**; cards fade in the grid's edge zones (card centre x 360 → 470 and 1450 → 1560 on PC), so nothing is cut hard |
| | | the count | rolls (0.18 Cubic Out): up for next, down for previous ("1/3" → "2/3") |
| | | the arrow | a click: M3 + its pink splat centred (I11); a key, bumper or wheel: that arrow lights to full for 0.22 s (0.08 s up, 0.16 s down) |
| | | again mid-slide | the strip retargets from where it is (no queue, no jump) |
| **M17** | **Mouse wheel** | the page strip | one notch = one page (down = next), M16; at most one page per **0.18 s**; ignored while a pop-up is open |
| **M18** | **Touch swipe** | the page strip | follows the finger 1 : 1; let go past **18 %** of a page or flick → turns, **0.26 s Cubic Out** from where it is; less → back, **0.22 s Cubic Out** |
| **M19** | **EQUIP** (skins, titles) | the button | M3 + its green splat at its left end; the label rolls to EQUIPPED (0.18 Cubic Out) while it darkens to #2E2E2E (0.18 Quad Out, +0.12) |
| | | the cards | its subtitle reads "Equipped" (green); the one it replaces (same gun, or the old title) goes back to its gun name / "Title" |
| **M20** | **The page count changes** | the label, the pill | rolls (0.18 Cubic Out); the pill bumps (+10 %, 0.20 Quad Out) |
| | | the arrows | page 2 opens: they pop in, UIScale 0 → 1, **0.28 Back Out**, 40 ms apart; one page left: they shrink out (0.6 + fade, 0.16 Cubic In) |
| **M21** | **A new thing shines once** | its card | the CardShine band crosses it once (0.8 s linear, 20°, 90 % white), 80 ms apart, the first time it's in view with no pop-up over it |
| **M22** | **Legendary shine** (live since 11-08) | Legendary cards | the same band every 2 s |

**The pop-up's buttons** keep your gaps, the row centred on Box x 304: a crate, only the amounts, 24 px apart (CONTENTS removed 11-11);
a boost, its description where CONTENTS was, then the amounts 64 px after it; skins and titles, INSPECT / PREVIEW (159) and EQUIP (159),
64 px apart.

**Roblox shape:** `InventoryMotion` gains a `Pages` section holding this table as data (the live module's `Spec{Time, Style, Dir, Delay,
Stagger, From, To}` + `tween` / `at` / `bump`). Cards fade with the live `fadeTree` helper (each descendant's transparency, no
CanvasGroups, so text stays crisp); the edge fade sets each sliding card's fade from its `AbsolutePosition` every frame while the strip
moves (RenderStepped, only during a slide).

```lua
-- InventoryMotion.Pages.Turn   = { Time = 0.30, Style = "Cubic", Dir = "Out", Pitch = 1200, Wrap = true }
-- InventoryMotion.Pages.Fade   = { L0 = 360, L1 = 470, R1 = 1450, R0 = 1560 }   -- card-centre x on the board, PC
-- InventoryMotion.Pages.SelectPop = { Time = 0.22, Style = "Back", Dir = "Out", From = 0.85, Fade = 0.08 }   -- your 11-11 call
-- InventoryMotion.Pages.Wheel  = { Gap = 0.18 }      Pages.Swipe = { Threshold = 0.18, Time = 0.26, Back = 0.22 }
local function relPage(p, pos, n)  -- where page p sits, in pages from the one shown; wraps when there are 2+ pages
	local r = p - pos
	if n > 1 then r = r % n; if r >= n / 2 then r -= n end end
	return r
end
```

### 5a. Ink splat effects (as the 11-04 Inventory: `InkFx`, Size 0.6, ink at TimeScale 4)

| # | When | The splat | Kit |
|---|---|---|---|
| I1 | A pop-up opens | two splats under the Box in the card's rarity colours (plate, then face), 1.36 × 1.48 the Box, lobes peeking out; hold 0.25, fade 0.40 | `OpenFlash` (Panel) |
| I2 | The screen opens | the green count splats stamp in as their cards land (every card) | Land (Stamp) |
| I3 | Any press | the button's splat at its left end in its own colour: INSPECT / PREVIEW #5AB2FF, amounts and EQUIP #49F365, BACK #FF3D5E; 6 droplets; holds 0.35, dries 0.20 | Land / Dry |
| I4 | Hover, pad focus | no ink (your 11-04 rule) | — |
| I5 | The X | its red #F34949 splat stamps in on open and lands again with 6 droplets on a click | Land (Stamp) |
| I6 | Open ×N | the amount's green splat with 10 droplets, held through the hand-off | Land (Stamp) |
| I7 | A stack grows | a green dot behind the count, 3 droplets | `Dot` |
| I8 | A stack runs out | its count splat dries (×0.85 + fade, 0.30 Quad In) | Dry |
| I9 | A refund lands | a gold dot behind the coin icon, 3 droplets | `Dot` |
| I10 | Close, hand-off | the ink fades with the screen | `Close` / Dry |
| I11 | **New:** a pager arrow is clicked | a splat **centred** on the square in its own pink #F4B4B4 (108 px, ±14°), 6 droplets; holds 0.35, dries 0.20 | Land (Stamp) / Dry |

Droplets follow the kit's budget: 10 on High, 6 on Medium, none on Low. The crate opening has its own ink (its plan's §5).

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | SPAWN splat wipe (kept, 10-13 / 11-06 speed) | opening from the lobby; not on the return from the opening | `UiScreens.OpenWipe`; M1 at `OnReveal` |
| E2 | The turn (your SelectedBuy) | the pop-up's buttons | `Rotation` on the button Frame |
| E3 | Pop and squash | counts, pictures, buttons, every press | UIScale tweens |
| E4 | The pop-up grows out of its card | card → pop-up, and back | Position + UIScale from the card's AbsolutePosition |
| E5 | Deny | a refused opening (Busy, NotEnough, NotInLobby) | ±7 px shake + grey flick + today's message line |
| E6 | Number roll | counts, the amounts, **the page count** | two TextLabels in a clipping Frame |
| E7 | Coin count-up, bump and "+N" | refunds | today's `SetCurrency` style |
| E9 | Focus ring | gamepad | white 4 px ring + green glow |
| E10 | UI sounds | hover, click, pop-up, page turn, count, refund | the UI bus, from your SFX plan once it exists |
| E11 | Today's spinner | the pressed amount while the server answers | the live binder's |
| E12 | **The crate opening** | after every opening | the 11-11 crate plan (D18) |
| E13 | **New: the page strip** | page turns, the wheel, swipes | Position tweens on the pages + each card's edge fade |
| E14 | **New: card shine** | new things (once), Legendary cards (every 2 s) | `UI.CardShine` (live since 11-08) |
| E15 | **New: your Selected outline pops up** | hover, focus, the card whose pop-up is open | a UIScale (0.85 → 1, Back Out) + ImageTransparency on the Selected picture |

E8 (the 11-04 soft row ends) is moot: there's no row scroll any more. Left out on purpose: idle loops besides the Legendary shine you
asked for (11-08), bounces on whole panels, drips, any border animation, a dim behind the pop-up, NEW badges and counts on the lobby bar.

### 5c. Textures and splats on the frame

- **The bold halftone (25 %)** stays on the pop-up's turned buttons (your `Buy Texture`; CONTENTS' SelectedBuy is parked with CONTENTS since 11-11), shown with the turn (M6).
- **Your cards** carry their own textures (sunburst 12 %, checker 13 %); they are baked into the body pictures.
- **The corner splats, the border splat and the card halftone** of the 11-04 plan: removed by you from the frame (11-11). Off; not added back.

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, scale = min(W / 1920, H / 1080). The background fills the whole screen.
**A page holds what fits the screen** (D15), so the number of pages depends on the device; the order is the same everywhere.

| Device | Layout | Per page | What changes |
|---|---|---|---|
| **PC 16:9** | the board at 100 % | **15** (your 5 × 3) | nothing: your frame (`page/stills/figma_vs_preview.jpg`, mean difference 2.0 / 255) |
| **Ultrawide 21:9** | edge pins | 15 | BACK and the top bar stick to the left edge, coins / gems to the right; the grid and the pager stay centred |
| **Console / TV** | × 0.92 for the title-safe area | 15 | the ring; LB / RB glyphs beside ‹ ›; B on BACK; X on INSPECT / PREVIEW while a skin or title pop-up shows |
| **Tablet** (touch, ≥ 500 pt tall) | 1067 × 800 canvas | **10** (5 × 2 at 0.9) | cards 175 × 217; names 15.4 px ≈ 14.8 pt, two lines when long; **no subtitles**; the pager × 0.85 (arrows 64 × 65 px ≈ 62 pt); the pop-up × 1.1; BACK 229 × 75 |
| **Phone** (touch, < 500 pt tall; 844 × 390 pt) | 1097 × 507 canvas shown × 1.75 | **5** (one row at 0.95) | cards 185 × 229; names 18.4 px ≈ 14.2 pt (two lines); counts 20.5 px ≈ 15.8 pt; no subtitles; the pager × 0.78 (arrows 58.5 × 59 px ≈ 45 pt); the pop-up × 1.14 at y 110; BACK 176 × 58 |

On a phone the plain scaled board would leave names at ≈ 6 pt, so phones and tablets get touch layouts. A full profile (80 things) is
6 pages on PC / console, 8 on a tablet and 16 on a phone.

**Gamepad graph** (★ D27):
- On open the ring sits on **page 1's first card**.
- ◀ ▶ ▲ ▼ move inside the page; **▶ from the last column turns to the next page** (the ring lands on the same row's first column and rides
  the slide, 0.30 s); ◀ from the first column turns back; ▲ from the top row goes to the gem "+"; ▼ from the bottom row to BACK.
- **LB / RB** turn pages; the ring keeps its slot (or the last card, if the slot is empty).
- **A** opens the focused card's pop-up with the ring on **x1** (crates, boosts) or **EQUIP** (skins, titles); X = INSPECT / PREVIEW;
  **B** closes the pop-up first, then the screen.
- The pad graph is rebuilt per page (`InventoryPad.Grid` already takes the card list after every re-lay).

**Keyboard and mouse:** **Q / E** turn pages (today's TabPrev / TabNext, already routed here); the **wheel** turns one page per notch
(M17); Backspace closes the pop-up, then the screen; Esc stays Roblox's. Clicks on ‹ ›.

**Touch:** no hover; a press starts on touch-down; a tap on a card opens its pop-up, a tap outside closes it; **swipe** sideways to turn
(M18); the arrows are ≥ 44 pt; the "+" tiles get invisible 44 pt touch areas.

## 7. Building it (when you say go)

1. **Import** FInalInventory `1606:1144` with `figma-roblox-ui-import --board` (the board from `Base Color`), as a **fourth look `Pages`**
   inside today's `UI.InventoryScreen`. Upload the 10 card pictures (5 bodies + 5 Selected) and the well; the pager's three parts come
   in as Frames.
2. **Dispatch:** `InventoryScreen.designOf` picks `Pages` when `Look = "Pages"`. **Rollback:** `Look = "Final"` (today's live look),
   no code change.
3. **`InventoryScreenPages`**, the same binder API as `InventoryScreenFinal` (bind, SetState, PlayEntrance, OpenCard / CloseCard,
   IsCardOpen, PunchCount, `CycleTab` → a page turn, HandleBack, SetDevice) + **`InventoryMotion.Pages`** (§5 as data) + switches
   `Pages`, `Wrap`, `PagerArrows`, `NewShine`, `InkFx`, `Textures`.
4. **🆕 client work:**
   - `Flow.readView` also reads OwnedCosmetics, EquippedTitle, SkinByGun and the skin copies (already in the view; no schema change);
     `InventoryModel.items` lists skins and titles with their rarity and order (D2–D4), and the binder never sends RequestUseItem for them;
   - the paged grid: pages of 15 / 10 / 5, wells, the strip with its wrap and edge fades, the pager (count roll, arrows that pop in);
   - input: Q / E and LB / RB through `CycleTab`, the wheel (a handler like SettingsFinal's, 0.18 s gate), the swipe, ▶ / ◀ past the
     edge in `InventoryPad`;
   - a crate's pop-up without CONTENTS (`Contents = false`: the amounts centred, no X binding for crates);
   - the skin pop-up: INSPECT → `LobbyController:OpenShowroom`, EQUIP → `RequestWearSkin`, EQUIPPED from `SkinByGun`;
   - skins as live ViewportFrames only on the shown page and its neighbour while sliding (D23);
   - the new-thing shine from the Seen keys (`Skin:<SkinId>`, `Title:<Id>`);
   - "+" and SHOP → `ShopController:OpenAtPacks()`; the empty-state copy;
   - the re-flow across pages (M11 / M12) and the page count changes (M20);
   - the touch layouts.
5. **🔧 systems:** **RequestEquipTitle** (`TitleService:Equip` exists; a new remote + RequestSchemas + a RemoteFuzz template + a spec).
   **The crate opening** is its own plan's build (`reference/crate_opening` §7); until it's built the opening uses today's crate frame
   and still comes back to the pop-up.
6. **Go live** with `roblox-ui-go-live` (dispatcher, swap.lua / rollback.lua, specs, playtest, CHANGES.md).
7. **Checks:** the importer's 11 sizes; Studio's device emulator (phone, tablet) and a gamepad; your own Player (Reduce Motion on must
   change nothing); a full profile through admin `crate`, `give` and `title` (80 things = 6 pages, then 81 for a developer); an opening
   that fills a page; a stack that runs out on a page boundary; specs: update InventoryLayout, InventoryFinal and InventoryPad, and add
   paging (page sizes per device, the wrap, the wheel gate, the swipe threshold, the count roll, arrows on one page), order, EQUIP.

## 8. Decisions (★ = chosen: all applied 2026-11-11; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | Where it opens | **The lobby bar's INVENTORY button**, with your SPAWN wipe at the menu speed (live today) | no wipe (the Lobby Minimal rule) |
| **D2** | What it lists | **Everything you own that has no other screen: crates, consumables, weapon skins and titles** (80 at most = 6 PC pages). Weapons stay on WEAPONS with their loadouts | + the 7 weapons (88 = 6 pages) · crates and consumables only (today, 1 page) |
| **D3** | Order | **Crates by value, consumables, then skins and titles newest first**: what you just got sits on page 1 right after the boosts | skins by rarity, best first · a sort button (not in your frame) |
| **D4** | Card colours | **By rarity on your cards**: skins and titles their own; crates and boosts as 11-04 (Cosmic Vault Epic, Koi Legendary, Neon Arcade Uncommon, Street Paint Common, boosts Rare); Mythic and Developer titles use the Legendary card until you design a sixth | design a Mythic card now |
| **D5** | Counts | **Your green count splat on every card** (your call, 11-11): stacks show their count, skins and titles x1 | only on stacks (this plan's first ★, `CountOnAll = false`) |
| **D6** | Hover / focus look | **Your Selected card** (leaning, white outline) on hover / focus and on the card whose pop-up is open; it **pops up over the card** (0.22 s Back Out from 0.85, your 11-11 call); grow 4 %, the item lifts 8 px | a 0.10 s cross-fade (`SelectPop = false`, this plan's first version) · the outline without the lean |
| **D7** | The count's text | **"page / pages"** ("1/3") | things / most you can own ("33/80") |
| **D8** | The pager at rest | **As you drew it, 35 %**; an arrow lights to full and grows 6 % on hover and on press | always 100 % |
| **D9** | Only one page | **"1/1" alone; the arrows pop in when page 2 opens** (your 11-04 "hide until usable" rule), and shrink out if it empties | the arrows always show, at 35 % (as drawn) |
| **D10** | How a page turns | **The page strip slides, 0.30 s Cubic Out; cards fade in the grid's edges** | cards fade out and in column by column (≈ 0.42 s) · a cut |
| **D11** | Past the last page | **Wraps to page 1** (‹ on page 1 goes to the last) | stops at the ends (that arrow dims) |
| **D12** | Scrolling through pages | **The wheel turns one page per notch** (at most one per 0.18 s); **a swipe follows your finger** and turns past 18 % or a flick | one long grid scrolling up and down, the count following the rows |
| **D13** | Keys and pad | **Q / E and LB / RB** (already routed to this screen) and **▶ / ◀ past the grid's edge** | LB / RB only |
| **D14** | Which page it opens on | **Page 1 every time** | the page you left |
| **D15** | Phones and tablets | **Touch layouts: phone one row of 5 per page, tablet 5 × 2**; names ≥ 14 pt on up to two lines; no subtitles on touch (the pop-up has the full line) | the plain scaled board (names ≈ 6 pt on a phone) · 2 rows of 4 on phones with names cut |
| **D16** | New things | **They shine once** (the CardShine band) the first time you see them; no NEW badge | a NEW tag on the card · nothing |
| **D17** | Skin and title pop-up | **Your pop-up's layout**: INSPECT (skins: today's try-out room) or PREVIEW (titles) where CONTENTS is, EQUIP where the amounts are, EQUIPPED as a dark state; design it in Figma before the build | a skin opens the Weapons screen on its gun |
| **D18** | The crate opening | **The 11-11 crate opening (Burst) once it's built**; until then today's crate frame. Either way you come back on the pop-up, the new skins are already first in the grid, and the count rolls if a page opened | back on the grid with the pop-up closed |
| **D19** | A stack that runs out | **Its card leaves; everything after moves back a slot**, the next page's first card sliding in from the edge; an empty last page closes | it stays at x0, dimmed, until you leave |
| **D20** | Wells | **Under every slot** (your Empty Slots silhouette, black 16 %), so a leaving card shows an empty slot and the last page shows what's free | only on the free slots, as drawn |
| **D21** | Nothing owned | **Your Empty (state), one line + SHOP**: "Open crates and play Missions to fill it". The "Nothing here yet" title was removed at your request (11-11) | your frame's copy as is |
| **D22** | "+" buttons and SHOP | **Open the Shop at CURRENCY PACKS** (live; your 11-04 Shop D11) | "Soon!" as today |
| **D23** | Skin pictures | **Live ViewportFrames only on the page you see** (and its neighbour while it slides) | upload a picture per skin (50) · every page live |
| **D24** | Ink | **On, as before** (InkFx Size 0.6, TimeScale 4); the pager's arrows get a centred click splat in their own pink | no splat on the arrows |
| **D25** | Corner / border splats, card halftone | **Off: you removed them from the frame** (11-11) | back on, as 11-04 |
| **D26** | The pop-up's look | **Unchanged** (your CrateOpening group, live since 11-05) | restyle it in the rarity look (sunburst inside the Box) |
| **D27** | Gamepad | **The ring starts on page 1's first card; in a pop-up on x1 (EQUIP for skins / titles)**; B closes the pop-up first | start on the newest thing |
| **D28** | The board for the import | **Take it from `Base Color`** (the group is exactly 1920 × 1080) | put a Screen Mask back |
| **D29** | What's inside a crate | **Not shown in the Inventory**: CONTENTS and its odds list are removed (your call, 11-11). If crates are ever sold for Robux, or for gems bought with Robux, show each item's odds on the Shop's crate offer before purchase (Roblox's paid-random-items rules) | the 11-04 CONTENTS toggle (`Contents = true`, live today) |

## 9. Files

| Path | What |
|---|---|
| `source/motion_reference.mov`, `source/frames/overview.jpg` | the Mamba recording (copied from the 11-04 plan) and its overview sheet |
| `source/CODEMAP.md` | the read-only code map (newest autosave, 2026-11-11 07:00) |
| `preview/finalinventory.js`, `.css` | the engine: `FI.build` (BOARD + `touchGeom`), cards from `art/inv`, the page strip (`relOf`, `fadeX`, `turn`, `wheel`, `drag` / `release`), the pager, wells, the pop-up (crate / boost / skin / title), motions M1–M22, ink, `FI.wipe` (menu speed), `FI.device`; switches `FI.PAGE`, `FI.SHINE`, `FI.ARROWS`, `FI.INK`, `FI.TEX`, `FI.SPLATS`, `FI.HIDE`, `FI.POP`, `FI.DIM`; profiles `FI.PROFILE.big / small / frame` |
| `preview/demos.js` | tour, pages, popup, open, console, phone, scaling + still demos (`figma_compare`, `pop_compare`, `rest_p1-3`, `rest_small`, `hover_sel`, `pop_skin / use / title`, `phone_rest`, `tablet_rest`, `console_rest`, `empty`) |
| `preview/co/`, `preview/pu/` | copies of the crate-opening engine (`reference/crate_opening/preview`, only the top bar path changed) and of today's lobby (PartyUI's), so `open.mp4` is the crate plan's own show |
| `preview/art/` | `inv/` (your card bodies and Selected looks, 2× from the frame; `inv/1x/` 1×), `figma/` (the frame as drawn this morning `frame_full_v1_before_picks.png`, with the picks `frame_full_picks.png`, the pop-up's skin state `frame_pop_skin_state.png`, the pop-up, the Selected card), the 11-04 art (background, crate and boost pictures, bars, top bar, `ink/`, `tex/`), `skins/` + `guns/` + `cards/` (the crate plan's) |
| `tools/render_videos.sh` | re-renders every video (`VIDEO_PORT=9383`) |
| `kit/`, `tools/` | the preview kit and the Swift tools |
| `videos/` | the 8 videos + posters |
| `page/stills_before_picks/` | the first round's comparison and empty-state stills |
| `videos/v3_with_contents/`, `page/stills_before_no_contents/` | the videos and stills before CONTENTS was removed (11-11) |
| `videos/v2_selected_fade/` | the six videos before the Selected outline popped up (it faded in), 11-11 |
| `videos/v1_count_on_stacks_only/`, `page/stills_before_counts/` | the videos and stills before the count splats went on every card (11-11) |
| `page/stills_before_no_title/` | the empty-state still with its "Nothing here yet" title (removed at your request, 11-11) |
| `page/index.html`, `page/stills/` | the plan page, https://claude.ai/artifact/8vmr2LDc9N2ahyA3UFDAQ6 (republish the same file path each round; the videos went up in two publishes, 64 MB per publish) |
| **Ports** | 9383 (videos) / 9384 (stills, page checks) |
