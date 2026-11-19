# Shop v2 — Figma import + page template (shop2-import, 2026-11-11 / 12)

The Shop v2 build ("Build it", 2026-11-11) needed the reworked two-screen FinalShop from Figma in Studio. This folder
holds that import. The full log, with every pushed script's bytes + checksum and every uploaded asset id, is
[CHANGES.md](CHANGES.md). The contract it follows is [../CONTRACT.md](../CONTRACT.md) (§3 the template, §4.4 ShopLayout).

## What is in the WIP place (Edit; nothing live changed)

| where | what | sums / counts |
|---|---|---|
| `StarterGui.UI.Drafts.WeaponShopScreen_Page` | **the runtime template** the binder (shop2-page) codes against: Screen > Background, Board (16:9 window) > Page (vertical ScrollingFrame) > Content (1920 x 2160: SplatsBehind, Featured, DailyDeals, CratesBoosts, GemPacks, CoinPacks), Left (BACK), Right (coins, gems), ScrollBar, FlyLayer, Pop (GemConfirm, GiftPicker, Toast, Bubble), FocusRing; Templates (Card, CardWide, Rarities, Tags, Piles, Items, Gem, Coin, OddsRow, PlayerRow) | 289 GuiObjects (286 from Figma); 11 sizes clean; 0.00 px vs Figma |
| `StarterGui.UI.Drafts.ShopScreen_PageImport` | the raw import of Figma FinalShop 1598:738 (board 1920 x 2160), the hidden states (2037:160) and the Scroll Bar (2037:163) | 581 parts; 11 sizes clean; 0.00 px vs Figma |
| `LobbyController.Screens.ShopPage.ShopLayout` | ShopLayout v2: Board / Wide / Console (the page scrolls: wheel, bar drag, ScrollTo / Follow) and Phone / Tablet (the D42 row with five sections); Adopt / Release for the binder's cards | 85,466 / 202144911 |
| `ServerStorage.Tests.Shop["ShopPageLayout.spec"]` | its spec (`Shop/ShopPageLayout`) | 29,311 / 4273278697; 17 / 17 alone, 44 / 44 with `Shop/ShopPage` |

Rollback: the drafts are disabled ScreenGuis in Drafts (delete them to undo); v1's layout lives on unchanged as
`Screens.ShopFinal.ShopLayout`, and the live `UI.WeaponShopScreen` was never touched.

## How it was made

Figma planner (with picture dedupe) → plan → 2x export → fixed plan → `prepare.py` → 83 uploads + 23 reused
pictures → builds staged into Studio without HTTP (non-Archivable StringValues, checksum-checked, removed after) →
11-size checks + Edit captures (`check/studio_screen1.jpg`, `check/studio_screen2.jpg`).
