# FinalShop: options swapped for specific items (2026-11-11)

The user asked: "Within "FinalShop" change out all the options to have player buy specific items with the new item designs".
This changed the Figma group **FinalShop** `1598:738` on the InkShot page (x −8672, y 11310). Nothing in Studio changed: the live
WIP Shop (Version ShopFinal) still shows the old copy.

## What each slot sells now

| Slot | Item | Rarity | Price | Tag |
|---|---|---|---|---|
| Featured | **KOI** · SKIN BUNDLE (the Koi AK + Koi Pistol skins, the live `TestBundle`) | Legendary | R$ 799 (was 1,149, −30 %) | FEATURED, LEGENDARY |
| Daily Deals 1 | Golden Carp · Ink Sniper skin | Epic | R$ 349 | EPIC |
| Daily Deals 2 | Lotus · Ink Shotgun skin | Rare | R$ 279 | — |
| Daily Deals 3 | Stencil · Ink Pistol skin | Uncommon | R$ 199 | NEW |
| Crates & Boosts 1 | Neon Arcade Crate · Weapon Skin Crate | Uncommon | 300 gems | — |
| Crates & Boosts 2 | Cosmic Vault Crate · Weapon Skin Crate | Epic | 600 gems | POPULAR |
| Crates & Boosts 3 | Quest Reroll ×5 · Swaps a weekly quest | Rare | 250 gems | BEST VALUE |

- The Robux prices are the live `ShopCatalog` ladder (skins Common 149 / Uncommon 199 / Rare 279 / Epic 349 / Legendary 449;
  Featured 799 struck from 1,149).
- The gem prices are placeholders: each crate costs a tenth of its coin Value (3,000 / 6,000), and the reroll pack costs 250.
  Gems pay for crates because of the Shop plan's D5 pick ("gems buy crates").
- The **CURRENCY PACKS** row became **CRATES & BOOSTS** (section group renamed `Crates & Boosts`, header group `CratesBoosts`).
  The gem packs are no longer in this frame. The gem "+" pointed at them (Shop plan D11).

## How the cards were changed (in place, ids kept)

Each card keeps its slot, its `Buy` / `SelectedBuy` (still hidden until a click), its tag, Name and Subtitle. Inside each card:

- `RaritiesBackground` / `RaritiesMain`: the old plate and face plus four clones, one per rarity (Common … Legendary), with only
  the item's rarity shown. Colours are the rarity row 1898:162's.
- `Card Texture` (new): a face-shaped Art Mask over the Sunburst (12 %) and Checker (13 %) textures, a Corner Accent (band at
  55 % + triangle in the rarity's light tint, at the face's bottom-right) and 4 Sparkles. The proportions are the Inventory
  card's scaled by face width (×1.364).
- The old halftone `Card Texture` was resized to the new design's top-right patch.
- The `Item` picture: skins are 238 px wide at most and crates or boosts 150 × 147, centred 128 px below the face top. The
  Sandino Beanie placeholders were deleted.
- Mixed-case Name / Subtitle (Inventory style), subtitle #CFCFCF.
- Gem prices: a `Gem Icon` (the top bar's gem fill, CROP) sits left of the number, and the pair is centred along the label's
  own axis (the SelectedBuy label is turned 2.15°).
- Quest Reroll has a `Count Splat` "x5" (a clone of the Inventory's), centred on the plate's top-left corner. Its BEST VALUE
  tag moved right to clear it.

**Featured:** the Chronos picture was deleted. `Featured Art` now holds:

- the Art Mask;
- `Dark Base` #151515;
- `Rarity Panel · Legendary`: the card's diagonal (x = 518 − 0.2746·(y − 110)) as a mask over `RaritiesMain` (five panels,
  Legendary shown), a `Shade` that keeps the guns bright and darkens the bottom 30 %, Sunburst, a Checker TILE ×2, a Halftone,
  a Corner Accent at 1.1× the card size (it clears the 1,149 tag) and 6 Sparkles;
- `Item (Koi AK skin)` (480 px, +8°) and `Item (Koi Pistol skin)` (300 px, −4°).

The texts now read KOI / SKIN BUNDLE / INCLUDES INK AK • INK PISTOL SKINS / R$ 799 / 1,149. The strike was resized to the new
text.

## Art

- `art/` holds trimmed pictures: Golden Carp and Lotus (from `final_inventory_v2/preview/art/skins`), and the Koi AK and Koi
  Pistol (from `weapons_inkshot/preview/art/skins`). The Koi pictures are only 445 / 305 px wide, so the AK shows at about
  1.08×.
- These pictures reuse fills already in the file:
  - Stencil (6bee522d, Crate Rewards);
  - Neon Arcade (9bb6fe21), Cosmic Vault (304a46f9) and Quest Reroll (8648c807), all from the FInalInventory cards;
  - the gem icon (bce7b4e2);
  - the ui-resources sunburst (c266ed83), checker (5035b5cb) and halftone (3983a07f).
- Uploads went through `scripts/upl.sh` (upload_assets with nodeIds, then a multipart POST).

## Checks

- `work/before.png` → `work/shot4.png`. The frame is still 1920 × 1080 with 0 frames, 110 groups, 45 live texts and 134 vectors.
- The Quest Reroll clicked state was shown for one render (`work/selected_check.png`: tilted price, splat, gem icon), then
  hidden again.
- Not done: the hidden Common variants lack the Inventory's "light top" texture shades, so add them if a card is ever switched
  to Common.

# Round 2 (2026-11-11): Gem Packs + Coin Packs under the Featured and Crates & Boosts

The user asked: "Add Gem & coin packs underneath the "Featured" & "Crate & Boosts" (Make it so that they have their own
section, see image reference) … imagine the "Speed" is the gems (Please keep it to the same style as what the frame currently
looks like tho)". The reference was a simulator shop with a section per currency: small packs plus a double-width "Best Value"
card.

**The board is now a two-screen scroll page, 1920 × 2160:**

- The first 1080 px are unchanged. `Base Color` is 2160 tall and `Pattern (lower half)` is the Pattern moved +1080.
- The second screen repeats the first screen's rows: headers at y 1181 / 1603 (= 101 / 523 + 1080) and cards at y 1233 / 1658.
- BACK and the coin / gem counters stay where they were, as the fixed UI over the scrolling page. When the page is scrolled to
  the end, BACK sits below the coin row.

**Sections** (in `Store Menu`, after `Crates & Boosts`):

- **`Gem Packs`** = `GemPacks` header (a DAILY DEALS clone, "GEM PACKS") + `Cards`.
- **`Coin Packs`** = `CoinPacks` header + `Cards`.
- Splats: 3 lower-half clones in `Splats Behind`.

**Grid:** 6 columns on the right column's 294 px pitch, plate x 135.6 / 429.6 / 723.6 / 1017.6 / 1311.6 / 1605.6, so they line
up with the Daily Deals cards. Each row has 4 packs + 1 wide Best Value card over columns 5–6 (552.4 × 345.1).

| Card | Gems (Rare blue) | Coins (Legendary gold) | Price | Sub | Tag |
|---|---|---|---|---|---|
| 1 | 500 Gems | 5,000 Coins | R$ 99 | Gem / Coin Pack | — |
| 2 | 1,200 Gems | 12,000 Coins | R$ 219 | +8% Bonus | — |
| 3 | 3,000 Gems | 30,000 Coins | R$ 479 | +24% Bonus | POPULAR |
| 4 | 6,500 Gems | 65,000 Coins | R$ 899 | +43% Bonus | — |
| Best Value (wide) | 15,000 Gems | 150,000 Coins | R$ 1,799 | +65% Bonus (yellow) | BEST VALUE |

- Prices 99 / 219 / 479 are the live ShopCatalog gem packs. 899 / 1,799 and every coin amount are placeholders.
- Coins = gems × 10, the same ratio as the crate gem prices. The bonuses are measured against 500 gems for R$ 99.

**How the cards were made:**

- Each card is a clone of the Lotus card (the same new design), with the rarity variant switched (Rare for gems, Legendary for
  coins) and the Corner Accent recoloured.
- The art is an editable pile: `Item (gem pile ×N)` / `Item (coin pile ×N)` holds 1 / 3 / 6 / 10 / 21 rectangles with the top
  bar's gem / coin fill. Each has a 30 % drop shadow, rows 0.62·S apart sideways and 0.36·S apart vertically, back rows first,
  and leans ±7° per step from the centre.
- **The wide card** was stretched by 294 px to the right: every plate / face / Shade / Art Mask / halftone-mask path point
  right of the middle moved, so the chamfers keep their size.
  - The Checker is TILE at the small cards' scale (×1.404), and the Sunburst is re-centred on the pile.
  - The halftone, Corner Accent, Buy and SelectedBuy moved +294.
  - The pile sits on the left. The name (34 px) and the bonus (22 px, #FFC25A) are centred over the price on the right.
- The POPULAR / BEST VALUE tags are clones at the same offset from the plate as on the Cosmic Vault card.
- **Trap:** `card.clone()` of a card nested in groups landed with a +7662 / −11463 offset. Moving it by the delta from the
  original's position put all ten cards off the board, so the group grew to 9528 × 12390. Fixed by moving each card from its own
  plate's absoluteBoundingBox. Always place clones from their own bounds after the clone.
- **Checks:** `work/shot5_full.png` (both screens) and `work/shot5_lower.png`. The wide card's clicked state was shown once
  (`work/selected_check_wide.png`) and hidden again. Final: 1920 × 2160, 0 frames, 91 live texts, no SelectedBuy shown.

# Round 3 (2026-11-11): gift buttons on the packs

The user asked "Add gift buttons" (the reference had a gift button beside each price).

**What each of the 10 pack cards has now:** a `Gift` group (`Panel` + `Gift Icon`), placed just above `SelectedBuy`.

- **Panel:** a copy of the card's own Buy brush panel, squeezed to 51.5 × 51.5 and filled #BC01F5 (the Epic purple), so it has
  the same rough edge as the price.
- **Gift Icon:** the file's existing gift icon (from Kart Store Currency 1350:377), 30 px wide, white, with its ribbon recoloured
  to the panel purple so the ribbon reads as a gap.

**Layout:**

- Price + gift = one pair: Buy 163.2 wide (was 191.4), an 8 px gap, then the 51.5 gift.
- Small cards: the pair is centred on the face (Buy face-local x 14, gift x 185.2).
- Wide cards: the pair is centred on x 420, and the name and bonus are re-centred over it.
- The gift is on the price's RIGHT. This keeps the click splat on the price's left end, the user's rule in
  memory/ui-splat-left-side.md. The reference had the gift on the left.
- SelectedBuy got the same change along its own 2.15° axis: moved, narrowed by 0.8527, halftone pulled in, label re-centred.

**Checks:**

- `work/shot6_lower.png` and `work/gift_zoom.png`.
- One clicked state was shown and hidden again (`work/selected_check_gift.png`): the splat is on the left and the gift on the
  right. No SelectedBuy is left showing.
- The shop is still 1920 × 2160. Items, deals and the Featured card have no gift button.

# Round 4 (2026-11-11): gift buttons on every other card

The user asked: "Add gift buttons to the other cards too".

**Daily Deals and Crates & Boosts (6 cards):**

- Same layout as the packs: Buy narrowed to 163.2 and the price + gift pair centred on the face.
- The `Gift` is a clone of a pack's gift (2023:46), placed after SelectedBuy.
- The gem-priced crates keep their gem icon + number centred in the narrower panel, in both the flat and the clicked price.

**Featured:**

- The big R$ 799 price (255 × 70) keeps its size. The whole `Price` group slid 77.7 px left (the −30 % and 1,149 stickers came
  with it).
- A 70 × 70 `Gift` (the pack gift ×1.36) sits at its old right end (screen x 823–893), inside `Price`, above SelectedBuy and
  under the stickers.
- The 40 px gap leaves the 1,149 sticker on the price's top-right corner without covering the gift.

**Checks:**

- `work/shot7_upper.png` and `work/shot7_featured_price.png`.
- The clicked states of Cosmic Vault and the Featured card were shown once (`work/selected_check_round4.png`), then hidden again.
- 17 gift buttons in all, 0 frames, still 1920 × 2160, no SelectedBuy showing.
