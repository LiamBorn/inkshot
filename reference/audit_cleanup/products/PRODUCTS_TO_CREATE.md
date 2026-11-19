# Developer Products to create (75)

LaunchCheck counts 124 product-id errors, but only **75 real Developer Products** are needed:
- every deal skin's gift button uses its rarity tier's ONE gift product (5 tiers, not 48), and
- the Shop's Featured card reuses the Koi bundle's gift product.

Read from the live configs on 2026-11-13 (ShopCatalog `DEAL_PRODUCT_IDS`, `DEAL_GIFT_PRODUCT_IDS`, `PACK_PRODUCT_IDS`,
`PACK_GIFT_PRODUCT_IDS`; BundleCatalog `Bundles.TestBundle`). Prices are the in-game prices the Shop already shows; the
product's Robux price in the dashboard must match, or the Shop shows one price and the prompt another.

| Group | How many | Price (Robux) |
|---|---|---|
| Deal skins (one per skin) | 48 | Common 149 · Uncommon 199 · Rare 279 · Epic 349 · Legendary 449 |
| Deal gift products (one per rarity tier) | 5 | 149 · 199 · 279 · 349 · 449 |
| Gem / coin packs | 10 | 99 · 219 · 479 · 899 · 1,799 (gems and coins alike) |
| Pack gift products (one per pack, same price) | 10 | same as the pack |
| Koi Skin Bundle + its gift product | 2 | 799 each |

The full list with each product's name, price and the exact config field is in `products.tsv` (75 rows, last column
empty for the new id). Two ways to fill it:
1. **By hand:** Creator Dashboard > your experience > Monetization > Developer Products > Create, one per row; paste
   each new id into the last column, then tell Claude "the product ids are in products.tsv" and it fills the configs
   (checksummed, with a spec and LaunchCheck run).
2. **Claude creates them** through Roblox Open Cloud (`POST /developer-products/v2/universes/10768615314/developer-products`,
   scope `developer-product:write`, which you may need to allow in Studio's Assistant MCP permissions). Only on your
   explicit OK, since they are real products on the experience; nothing is sold until the place is published.
