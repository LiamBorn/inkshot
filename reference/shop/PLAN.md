# Shop in Roblox: look, motion and scaling plan

2026-11-05 · **BUILT + LIVE in WIP** (swapped 12:51 UTC): `StarterGui.UI.WeaponShopScreen` is the Final Shop (Version
"ShopFinal"); the Group 364 shop is parked as `Drafts.WeaponShopScreen_Group364`, rollback `build/lead/rollback.lua`.
Full suite 7661 / 2 (both known before the build) / 94; Shop/ 155 / 0. The live playtest passed on PC + gamepad: open,
click rule, Studio test buy / cancel, OWNED, gems fly, Inspect → room / Test Range → back, "+" → packs, BACK. Two
live bugs were fixed the same day: the gem counter double count (ShopController + binder), and the touch row drawn
1.64× too tall. Touch was re-checked live and passed; Shop 200 / 0. The gem landing animation hasn't been seen drawn yet
(the screen locked); its fix is proved by the binder's state. Product ids are still 0, so prices read SOON on live servers; Studio uses its test
prompt. Build record: `build/lead/CHANGES.md`; contract: `build/CONTRACT.md`.
(2026-11-04: BUILD IN PROGRESS, PAUSED at ≈ 23:50 UTC; resumed 11-05 03:50 UTC.) Before the plan, your Figma frame **FinalShop** got the Missions
texturing (§5c, §5d): the green Map Voting splats round the deals, the halftone and splat on FEATURED, and the
halftone + splat on every price button's selected state.
**2026-11-04, later: your reworked FinalShop is now the design.** It has layered cards, every price in its selected look
with your yellow splat, and "500 Gems". It is taken exactly as you made it, every video is re-rendered from it, and the new
layers got motion of their own (see "FinalShop reworked" below).
**2026-11-04, then: the selected look only appears on a click.** Prices rest flat in Figma and in the videos (see "SelectedBuy only on
a click" below).
**2026-11-04, last: the struck 3,600 sits on the R$ 2,500's top-right corner, turned 8°**, in Figma and in every video (see "The 3,600
on the price's corner" below).

**Plan page:** https://claude.ai/artifact/E13pEas9nVRPUPDfdckT5y (private; the videos and stills are published with it).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- **FinalShop** `1598:738` (your layer name), the design this plan reads. It is a 1920 × 1080 group with no Screen
  Mask, and its board is the `Base Color` rect `1598:739`. During this round the group moved from (−6652, 12506) to
  (−8672, 11310), where the old Challenges frame was.
- A **second "FinalShop"** `1606:1144` appeared at (−6587, 11300) during this round. It holds only DAILY DEALS and
  CURRENCY PACKS, moved left, with no Featured card. Another Claude session is splitting its six cards into editable
  layers at your request. This plan doesn't read or touch it. **Decided 2026-11-04 (you: "Keep this one"): the plan stays
  on `1598:738`** (D24).
- The original Mamba recreation, `Mamba Store` `1460:257`, is untouched. Your purple Store copy `1572:2445` and
  Challenges `1572:2115` were deleted from the page during this round (not by this plan).

**What you asked (2026-11-04):** "Use the Skill you created for the Settings Plan to create me a Detailed Plan for the
Shop including Videos … its labeled as 'FinalShop' 1. Make sure to include Animations, Tweens and Effects 2. Before
creating the plan make sure to use the textures you used for the 'Missions' before creating the Plan 3. If im missing
anything else that you included for the 'Missions' & 'Settings' please do it for the Shop Plan".

**Motion reference:** no new recording came with this ask. The Shop is the same Mamba menu family as Settings and
Missions, so this plan reuses your Mamba recording (`source/motion_reference.mov`) and its measured card stagger
(`source/frames/rank_cards_4.8-5.8s.jpg`) and open (`open_*.jpg`), exactly as Missions did.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the real Figma art, its panel shapes and
FredokaOne + Montserrat Black, the fonts Fredoka and Montserrat become in Roblox):

| Video | What it shows |
|---|---|
| `tour.mp4` (13.2 s) | Lobby → SHOP tab → your SPAWN wipe → the shop drops in → hover deals and packs (SelectedBuy) → the Featured price → BACK closes |
| `tour_halfspeed.mp4` (26.4 s) | The same tour at half speed, to study the motion |
| `buy.mp4` (19.6 s) | Buy 500 SHARDS (Roblox's prompt → gems fly to the counter, +500) · buy CACTUS GUN (→ ✓ OWNED) · cancel the Featured · the timers roll · the daily refresh flips the deals · "+" points at CURRENCY PACKS |
| `console.mp4` (11.8 s) | TV safe area (92 %), A on SHOP, the focus ring on the Featured price, D-pad across the cards, A buys, B closes |
| `phone.mp4` (16.4 s) | The phone touch layout: tap SHOP, tap a price (cancel), swipe the row, buy a pack, BACK |
| `scaling.mp4` (15.2 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The videos show the ★ choices of §8, with your frame's own copy
(CHRONOS, the R$ 2,500 prices, SHARDS): §3 lists what the build should change, as decisions.

## The 3,600 on the price's corner (2026-11-04, the user: "Put the "3600" on the right corner of the R$ 2500 and have the rotation be turned a little")

**Figma** (FinalShop `1598:738`): the old price `Old Price` `1598:1005` and its `Strike` `1598:1006` are now one group,
**`Old Price Tag` `1649:38`**, inside `Price` `1598:1004`. It sits above `Buy` / `SelectedBuy` (it overlaps the corner) and under the
`Discount Tag`. Nothing was deleted, and the text keeps its font (Montserrat Black 20.6, #8A8A8A) and its 62.4 × 2.9 strike.
- **Where:** centred at (869, 792) on the board, i.e. 8 px right of and 13 px above the R$ 2,500 button's top-right corner (860.7, 804.7).
  Its lowest digit sits just above the yellow edge, and its right end hangs about 40 px past the button, inside the card's border.
- **Turned +8°** (anticlockwise), the same way as the −30 % sticker's +2° and your SelectedBuy's +2°. So now the −30 % sticker is on
  the price's top-left corner and the 3,600 on its top-right corner.
- I tried 8° the other way (clockwise) too: it read as the tag sliding off the corner. Flat looked unchanged from a plain label. The
  angle is a single number (D29).

**Motion (E13):** on open the tag drops in with the price block as before (+0.28, Y −10 → 0, 0.15 Cubic Out + fade), and it **tips
onto the corner**: Rotation 0 → −8 (Roblox's sign), 0.22 Back Out. The strike still draws across at +0.33 (E4), now along the turned
text. The tag stays still on hover, click, the prompt and ✓ OWNED: the button turns and grows under it, and it is drawn above.

**In Roblox:** a Frame `OldPrice` (AnchorPoint 0.5, 0.5, **Rotation −8**) holding the TextLabel and the strike Frame. Children turn
with their parent, so the strike stays on the text. Its ZIndex is above the Buy button and under the −30 % sticker.

**Phone and tablet:** the tag sits on the touch price's top-right corner (centre (340, 283) in the Featured card, ×1.3 on a tablet).
The −30 % sticker moves to the price's top-left corner, as in your frame (it sat above the price's middle). The green splat on the
card's border moves 40 px up the border, so it doesn't cover the tag.

**Kept from before:** `videos/v3_old_price_left/`, `page/stills_v3_old_price_left/`, `preview/shop_v3_old_price_left.js` (+ demos):
the 3,600 left of the price.

## SelectedBuy only on a click (2026-11-04, the user: "Hide the "SelectedBuy" buttons unless the user clicks on the button then it'll appear")

**Figma** (FinalShop `1598:738`): the seven `SelectedBuy` groups are **hidden** and their flat `Buy` groups are **shown**. Nothing was deleted,
so each price keeps both states for the build. The changes:
- the Featured: `SelectedBuy` `1598:1010` off, `Buy` `1598:1007` on;
- the deals: `1639:2311` / `2334` / `2353` off, `1639:2308` / `2331` / `2350` on;
- the packs: `1639:2397` / `2414` / `2438` off, `1639:2394` / `2411` / `2435` on.

The −30 % sticker's group is also named "SelectedBuy" (`1598:1014`). It was hidden by the same pass and then **put back** at once.

**How a price behaves now:**
- **At rest:** flat (no turn, no halftone, no splat), as in your frame.
- **Hover / pad focus (M2):** the card still lifts off its plate and its item rises; the flat price grows 6 %. No splat, because it isn't clicked.
- **Click / tap / A (M3 + M4):** the face presses into its plate and the price squashes and bursts yellow from its left end. Then it **turns into your
  SelectedBuy look**: Rotation 0 → −2.15° (the Featured −2°), 0.14 s Back Out; the halftone fades in; its yellow splat stamps with 3 droplets (I14).
  Roblox's prompt opens 0.12 s after the click.
- **While Roblox's prompt is open:** the price stays selected, its label dimmed to 45 %.
- **Cancel:** back to flat (0.10 s Quad Out), the splat dries (×0.85 + fade, 0.20 s Quad In).
- **Bought:** a deal or the Featured turns flat and dark with ✓ OWNED, and its splat dries. A pack goes back to flat as its gems fly (it can be bought again).
- **On open and after the daily refresh:** prices pop in flat (I12 and the open stamp are off: `ShopMotion.RestSelected = false`).

**Kept from before:** `videos/v2_all_selected/`, `page/stills_v2_all_selected/`, `preview/shop_v2_all_selected.js` (+ demos) (all prices selected at
rest); the first round is still in `v1_first_round`.

## FinalShop reworked (2026-11-04, the user: "Look at the file again and redesign the plan with the new UI please tween, animate, and add effects")

Your frame was **not edited** this round; it was only read and exported. The preview now draws it part for part (`page/stills/figma_vs_preview.jpg`).
The second "FinalShop" (`1606:1144`) is gone from the page, so `1598:738` is the only one. It is still at (−8672, 11310).

**What changed** (measured from the `Base Color` corner, compared with the first round):

| Part | First round | Now (your rework) |
|---|---|---|
| Cards | one picture each (the reference game's art, text painted out) | **layered**: a darker **plate** (258.4 × 345.1, its top-right and bottom-left corners clipped), a coloured **face** on it (250.7 × 336.9, offset 3.8 / 4.1, 2 px shadow), a **shade** fading to #151515 (2 % → 87 % down) and the **item art** (141.5 × 149.3) |
| Card colours | from the art | **green, blue, purple** left to right in both rows: plates #44BE5A / #4467BE / #7844BE, faces #01F511 / #0192F5 / #BC01F5 |
| Card positions | 1014–1858 × 156–913 | deals' plates at x 1017.6 / 1311.6 / 1605.6, y 153; packs' at x 1013.6 / 1307.6 / 1601.6, y 578 |
| Item art | Cactus Gun, Sandino Beanie, Bub. Gum Bob, three crystals | **the Sandino Beanie in all six** (a placeholder) |
| Copy | CACTUS GUN / SANDINO BEANIE / BUB. GUM BOB; 500 / 1,200 / 3,000 SHARDS | **CACTUS GUN · WEAPON SKIN** ×3; **500 Gems · Currency** ×3 (you took ★ D4: gems) |
| Prices at rest | only the Featured price in its selected look | **all seven** in your SelectedBuy look: turned 2.15° on the cards, 2° on the Featured; the packs' prices are **yellow** now (they were white) |
| Price splat | green, CLAIM-sized (59.9 × 57.1) | **your yellow #FFC25A**, bigger and centred on the price's left edge, over the price, under its label: cards 70 × 73 turned 33.6°; the Featured 97.8 × 95.7 turned 41.4° (it now covers the last "0" of 3,600) |
| Price halftone | the tile at the button's height × 1.39 | cards 66.4 × 72 at 25 %; the Featured unchanged (97.2 × 97.9) |
| FEATURED tag | splat behind its left end + halftone on its right end | **both removed by you**: off, not to be added back (`ShopMotion.TagTexture = false`) |
| Tags | EPIC, NEW, POPULAR, BEST VALUE | the same four, now at (19.1, 12), (13.1, 12), (14.4, 11) and (12.1, 11) from their card's corner; BEST VALUE is 121 wide |

**Unchanged:** the background, the Featured card (CHRONOS, LEGENDARY, ENDS IN, 3,600, −30 %), the headers, REFRESH IN, the
coins and gems, BACK, and the corner splats (`Splats Behind`, `Splats On Border`).

**Motion for the new parts** (§5 and §5a are updated; the videos show it):
- **Open (M1):** each card drops in as before, then its **face settles onto its plate** (−4, −4 → 0, 0.16 s Cubic Out, +0.04 s). Its **item pops**
  (UIScale 0.8 → 1, 0.20 s Back Out, +0.08 s). The price pops (+0.12 s), then **turns into its selected look as its yellow splat stamps**
  (+0.16 s, Stamp + 3 droplets, I12). The Featured price does the same at +0.36 s.
- **Hover / pad focus (M2, ★ D25):** the card's **face lifts off its plate** (−3, −3 px) so the plate's edge shows the depth. Its **item rises 6 px
  and grows 4 %**. The price grows 6 %, its halftone goes 25 → 40 % and its **yellow splat stamps again** (I13). All 0.12 s Quad Out, back on leave.
- **Press (M3, ★ D26):** the **face presses into the plate** (+3, +3; 0.06 s Quad In, back 0.14 s Back Out), the item squashes, and the price
  squashes and bursts **yellow** from its left end.
- **Bought (M4):** the item pops (0.26 s). A deal's price goes flat and dark (✓ OWNED) while its yellow splat dries. A pack's gems fly out of the item art.
- **Daily refresh (M7):** after each card flips, its item pops and its price turns and stamps its splat again.

**Kept from before this round:** `videos/v1_first_round/`, `page/stills_v1_first_round/` and `preview/shop_v1_first_round.js` (+ demos).

---

## 1. What the reference recording does (measured frame by frame)

Mamba menu, 2936 × 1834 at 60 fps, 11.25 s (the same recording as FinalSettings and Missions).

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards (Settings → Rank, 4.87 s) | The old screen's content goes in 1–2 frames; the background colour switches in the same frame | ≈ 33 ms |
| | The cards fade in one by one, with a small rise | 33–66 ms apart, ≈ 150 ms each |
| | The list rows come in top to bottom | ≈ 33 ms apart, ≈ 130 ms each; all in by ≈ 0.45 s |
| Settings opens | Tabs slide in; the panel fades up; the rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | It grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close the menu (5.37 s) | The menu fades out | ≈ 100–150 ms |

It never uses bounces on whole panels, loops or idle motion. **Pace rule:** every control tween ≤ 300 ms; the whole open
≈ 0.65 s after the SPAWN wipe. Ink runs at its own quarter speed (§5a).

## 2. Your earlier picks this plan keeps

- **10-13:** opening a menu plays the SPAWN splat wipe (`UiScreens.OpenWipe`, already on for WeaponShop); closing has no wipe.
- **10-15 (Settings):** opening is "a list dropdown": the cards drop in from above.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **10-08 (weapon showroom):** Robux bundles go through the one `StoreService` (`ProcessReceipt`, `PromptProductPurchase`);
  the bundle card, the gift button and the Inspect room (opening in the Front view) stay as they are.
- **11-02 (FinalSettings) → 11-03 / 11-04 (Missions), "the same texturing":**
  - ink splats (`InkFx`) at **Size 0.6**, ink at TimeScale 4 while controls stay fast;
  - only the **bold halftone** on selected things; **no panel halftone** (you removed it from Missions' Reward Panel
    on 11-04, D22), no stripes, no grunge;
  - the green Map Voting **corner splats**, framing the cards (as you moved them in FinalChallanges);
  - your **CLAIM splat** (a splat on top of the main button's left end) → every price button's selected state;
  - **click splats start at a button's left end** (Missions D23, 11-04);
  - **a selected button wears its splat** (Missions, 11-04: "Have the Splat UI show when a button is selected");
  - **no gooey / animated border** (tried and undone on Settings).
- **11-02 (LobbyHUDNewPolished):** the lobby tab bar (SHOP with its red badge), the coin and gem bars. Their "+" showed
  "Soon!" **until a coin / gem store exists** (Missions D16): this is that store, so "+" now points at CURRENCY PACKS
  (★ D11). That's the follow-on D16 described, not a reversal.
- **10-30 (Lobby Minimal):** SHOP opens the minimal "The Shop is on its way" frame today (`soonRoute`). D1 sends SHOP
  here instead. That is the one change to something live, and the minimal frame stays as the rollback.

## 3. How it will look in Roblox

The look is your Figma frame, drawn the way the importer draws it:
- **Text:** FredokaOne. Roblox's TextSize is **1.155 × the Figma size**. The old price "3,600" is Montserrat Black
  (`Font.fromName("Montserrat", Bold/Black)`).
- **Shapes:** the rough-edged tags, headers, price buttons, the −30 % sticker and BACK are uploaded pictures, 9-slice where
  they stretch (the preview draws your exact vector paths). Each keeps its Figma drop shadow baked into the picture
  (0, 4, r 6, 35 %).
- **Card art:** each card is one picture (art + mask + dark base, as exported). The Featured card is one picture
  (white border + art + its 17 px shadow).
- **SelectedBuy (your selected state):** the same button with **Rotation = −2** (Roblox turns clockwise for plus values;
  Figma's +2° is anticlockwise). A second picture of the yellow button with the halftone baked in cross-fades in, and
  the splat is an ImageLabel child of the button, so it turns and scales with it.
- **Splats:** ImageLabels reusing MapVotingScreen's splat image, tinted with ImageColor3 #49F365.

**Screen tree** (one `ShopScreen`, built from FinalShop with `--board`):

```
ShopScreen (ScreenGui, Menu layer DisplayOrder 43 = WeaponShopScreen's slot, IgnoreGuiInset, ScreenInsets = DeviceSafeInsets)
├ Background            Base Color #C05CFF + Pattern, fills the whole screen (also outside the board on 21:9 / 4:3)
├ SplatsBehind          three corner splats (§5d)
└ Board                 1920 × 1080, centred, scaled (§6), AnchorPoint 0.5, 0.5
  ├ Featured            card art, SplatsOnBorder, FeaturedTag (splat, shape, halftone, label), Title, Subtitle,
  │                     RarityTag, Includes, Timer (pill, clock, label), Price (Buy[Selected], OldPrice [old, strike] Rotation −8, Discount)
  ├ DailyDeals          header, Refresh, 3 × Card (Plate, Face [Face, Shade, Item], Tag, Name, Sub,
  │                     Buy[Selected: halftone + yellow splat, Owned])        (the layered cards, 11-04)
  ├ CurrencyPacks       header (+ its "+" splat), 3 × Card (the same layers, yellow Buy since 11-04)
  ├ Left (pinned left)  Back
  ├ Right (pinned right) Coins, Gems (icon, holder, number, +, +N)
  ├ FlyLayer            gems in flight, ink droplets
  └ FocusRing           gamepad only
```

**Copy fixes for the build** (your frame keeps the reference game's copy; the videos show it as you made it):

| In your frame | Becomes | Why |
|---|---|---|
| CHRONOS · DARK EVO. SKIN + the Chronos render | The live Featured bundle (today's TEST BUNDLE: Koi Ink AK + Ink Pistol) and a render of it (★ D2) | Chronos is the reference game's character and art; bundles hold gun + skin pairs |
| INCLUDES SKIN • TRAIL • EMOTE | What the bundle really grants, e.g. "INCLUDES 2 WEAPON SKINS" | Trails don't exist; emotes aren't items (D2) |
| CACTUS GUN · WEAPON SKIN on all three deals (11-04), the Sandino Beanie art on all six cards | Three of the 50 skins / bundles, drawn by the day, each with its own render (★ D3, D28) | The beanie is a placeholder; hats are never drawn in this game |
| 500 Gems · Currency on all three packs (11-04; first round: SHARDS) | 500 / 1,200 / 3,000 Gems, each with its bonus line (★ D4: you already chose Gems) | Three packs at one size don't need three cards |
| R$ 2,500 on all seven | Each product's own Robux price (★ D6) | Product ids are still 0, so the real prices are yours to set |
| ENDS IN 2D 14H · REFRESH IN 5H 12M | Live countdowns (M6) | — |
| 999,999 / 999,999 | Your coins / gems (143,879 / 0 in the videos, as the lobby) | Live counters |

## 4. The screen, element by element

✅ live today · 🆕 small client work · 🔧 needs a new system (read-only code map of the newest local mirrors, 10-29 to
11-03; Studio was closed)

| Element | Game field / system | Default / range | Status |
|---|---|---|---|
| SHOP tab → this screen | `LobbyController.soonRoute` sends Shop to `PassScreen.Minimal` ("The Shop is on its way"); `LobbyFlow.ScreenNames.Shop` = WeaponShopScreen (the old Group 364 coin shop, reachable only with LobbyStyle "Current") | — | 🆕 route Shop here (D1); new **ShopController** (LobbyController is at 194 / 200 locals) |
| Opening | `UiScreens:Show` + ScreenPolicy `OpenWipe` (WeaponShop already on) | wipe Hold 0.35 s | ✅ |
| DisplayOrder | Menu layer: 38–46 all taken (43 = WeaponShopScreen) | — | 🆕 take 43 by replacing WeaponShopScreen (★, §7); screen count stays 25 |
| SHOP badge | `SetBadge("Shop", n)`: bundles on sale, NEW for 7 days, not owned; `minimalSoon()` forces 0 | 0.. | 🆕 count new deals since your last visit (D18) |
| Featured card | `BundleCatalog`: only TestBundle (Koi AK + Pistol, Limited, ends 100 days after 10-08); no price / old-price / % / tags / includes fields | — | 🔧 Featured fields (D2) |
| Price buttons | `StoreService` (the game's one `ProcessReceipt`, `PromptProductPurchase`, `PriceInRobux` read every 600 s, gifts); remote `RequestStorePurchase {Kind, BundleId, RecipientUserId?}`; `StoreButtons` read "1,200" + the Robux icon, **SOON** without a product, **OWNED ✓** when owned | product ids **0** → NoProduct | ✅ flow; 🔧 real products (D6) |
| Grant | one `GrantCopiesAsync` (gun + skins, serials) + the receipt saved before it's granted; a replayed purchase grants nothing | — | ✅ bundles; 🔧 packs need their own grant (D4) |
| DAILY DEALS + REFRESH IN | No deal rotation; `QuestWeek.timeLeftText` "6D 23H 59M"; `BundleCatalog.formatCountdown` "100D 00H 43M 23S" | 00:00 UTC | 🔧 daily rotation (D3); 🆕 short "5H 12M" / "2D 14H" formatter |
| Sellable items today | 50 skins (2 premium Koi Legendary + 48 crate skins), 4 crates, 2× XP / 2× Coin boosts, Quest Reroll, 24 titles (coin prices "not sold yet") | — | ✅ data; 🔧 buy paths for crates / boosts / titles |
| Rarity tags | `Shared.Config.Rarity` (Common … Legendary 232,96,104); guns use `ItemRarity` (Epic 196,40,255, Legendary 255,176,0) | — | ✅ (D: the tag colours follow your frame) |
| Owned | `ProfileAdapter.owns / .exists / .serial`; bundles' `Owned` from StoreCatalog | — | ✅ |
| CURRENCY PACKS | No gems field (the counter is always 0); no "Shards" | — | 🔧 gems (profile v13) + 3 pack products (D4) |
| Coins counter | profile `Currency` (0–1e9); `HudPolished.SetCurrency(coins, gems?)` 0.6 s count-up with "+N"; `ShopModel.formatCoins` "143,879" | — | ✅ |
| Gems counter | placeholder 0 | — | 🔧 (D4) |
| "+" buttons | HudPolished shake + "Soon!" bubble | — | 🆕 point at CURRENCY PACKS (D11) |
| Inspect | `Showroom.tryOutBundle(itemId, skinId?)`; leaving a bundle room re-opens the bundle card | — | 🆕 a public entry + return to the Shop (D8) |
| BACK / B / Backspace | `InputRouting` Back (Shop already allowed, CAS 3050) → `LobbyController:Back()` | — | ✅ (keep the LobbyFlow id "Shop") |
| Pad / touch | Modal `SelectionGroup`, `LobbyController.Defaults`, MinimalKit focus ring, phone layout under 500 pt, ≥ 44 touch | — | 🆕 the Shop's graph and touch layout |
| New remotes | Remotes entry, RequestSchemas validator (14 → 15), Contracts.spec, RemoteFuzz, a NoClientDamage-safe name | — | only if a new remote is added (packs can reuse `RequestStorePurchase` with `Kind = "Pack"`) |

## 5. Motion: every tween

Pace: every control ≤ 300 ms; cards 35 ms apart; the open is done by ≈ 0.65 s after the wipe. Times are from the start of
the moment; "+0.10" is a delay.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | Featured card | X −70 → 0, 0.22 Cubic Out; fade 0.16 Quad Out |
| | | FEATURED tag | +0.10: Y −10 → 0, 0.15 Cubic Out; UIScale 0.8 → 1, 0.18 Back Out; fade 0.12 |
| | | CHRONOS, subtitle, includes, timer, old price | +0.13 / +0.16 / +0.22 / +0.25 / +0.28: Y −10 → 0, 0.15 Cubic Out + fade 0.15 |
| | | LEGENDARY tag | +0.19: like the FEATURED tag |
| | | the 3,600 tag (E13, 11-04) | +0.28: tips onto the price's top-right corner, Rotation 0 → −8, 0.22 Back Out |
| | | the strike on 3,600 (E4) | +0.33: ScaleX 0 → 1 from the left, 0.18 Cubic Out |
| | | Featured price | +0.30: UIScale 0.8 → 1, 0.22 Back Out + fade 0.12; its splat lands at +0.50 (I7, ★ D7) |
| | | −30 % sticker | +0.38: UIScale 0.6 → 1, 0.22 Back Out + fade 0.10; a pink stamp at +0.44 (I9) |
| | | DAILY DEALS / CURRENCY PACKS headers | +0.08 / +0.20: X −30 → 0, 0.15 Cubic Out + fade |
| | | REFRESH IN | +0.20: fade 0.15 |
| | | cards | deals +0.12 + 0.035·i, packs +0.24 + 0.035·i: Y −14 → 0, 0.15 Cubic Out + fade 0.15 |
| | | each card's face (11-04 layers) | +0.04 after its card: settles onto its plate, offset (−4, −4) → 0, 0.16 Cubic Out |
| | | each card's item | +0.08 after its card: UIScale 0.8 → 1, 0.20 Back Out + fade 0.12 |
| | | card tags, price buttons | +0.10 / +0.12 after their card: UIScale 0.8 → 1, 0.18 Back Out |
| | | each price's selected look (★ D7, your frame) | +0.16 after its card (the Featured at +0.36): Rotation 0 → −2.15 (−2), 0.14 Back Out; the halftone fades in; the yellow splat stamps (I12) |
| | | coins, gems | +0.10 / +0.15: Y −18 → 0, 0.16 Cubic Out + fade |
| | | BACK | +0.30: X −46 → 0, 0.15 Cubic Out + fade |
| **M2** | **Hover / pad focus** (prices rest flat since your click rule, D7) | the card's face | lifts off its plate: offset (−3, −3), 0.12 Quad Out (★ D25) |
| | | the card's item | Y −6 px, UIScale 1.04, 0.12 Quad Out |
| | | the price | UIScale +6 %, 0.10 Quad Out (a selected price would also go halftone 25 → 40 % and re-stamp, I13) |
| | | leave | everything back, 0.12 Quad Out |
| | | the Featured price | the price part only (+6 %, halftone, re-stamp) |
| | | ~~first round~~ | ~~the price turned 2° on hover and its green splat landed~~: replaced on 11-04 by your frame (all prices rest turned) |
| **M3** | **Press** (every button) | the button | UIScale 1 → 0.94, 0.06 Quad In; back 0.14 Back Out |
| | | a card's face (★ D26) | presses into its plate: offset +3, +3, 0.06 Quad In, back 0.14 Back Out; the item squashes the same way |
| | | its click splat | bursts from the button's **left end** (12 % of its height in, ≈ 1.7 × its height): yellow on the prices, red on BACK (I3) |
| | | a clicked price (D7, your click rule) | turns into its SelectedBuy look: Rotation 0 → −2.15 (−2), 0.14 Back Out; the halftone fades in; its yellow splat stamps (I14). Back to flat on cancel: 0.10 Quad Out, splat dries 0.20 Quad In |
| **M4** | **Buy** | the price label | dims to 45 % while Roblox's prompt is open, 0.12 Quad Out |
| | | Roblox's purchase prompt | Roblox's own (fade ≈ 0.15 s + scale 0.95 → 1); we don't style it (E11) |
| | | granted | I5 burst (×1.8, 10 drops) + a dot at the button |
| | | a pack (E6, E7) | 5 gems fly from the card's art to the gem counter on a curve, 40 ms apart, 0.52 s InOut Cubic, ×1.35 mid-flight; each adds a fifth (0.16 Quad Out); icon ×1.18 / number ×1.08 bump, 0.16; "+500" rises 22 px and fades over 0.9 s; a blue dot on the icon (I6) |
| | | an item (deal, Featured) | +0.08: → **✓ OWNED** (dark #1B1B1B + #8F8F8F label, 0.14 Quad Out); the turn goes back (0.12); its splat dries (0.30 Quad In) (★ D9) |
| | | cancel | the label comes back (0.15); nothing else |
| **M5** | **SOON** (a product without an id, ★ D10) | the price button | reads SOON in grey; a press shakes it ±7 px, 3 swings, 0.25 s, with a grey flick (E5). Not in the videos: their products exist |
| **M6** | **Timer roll** | REFRESH IN (each minute), ENDS IN (each hour) | old text Y → −26 px + fade, new from +26 px, 0.18 Cubic Out |
| **M7** | **Daily refresh** (REFRESH IN reaches 0) | each deal card | ScaleX 1 → 0, 0.09 Quad In; the new item; 0 → 1, 0.16 Back Out; 60 ms apart; a green dot on each name (I8); its tag pops 0.20 |
| **M8** | **"+" points at CURRENCY PACKS** (★ D11) | "+" | M3 press + its burst |
| | | CURRENCY PACKS header | pops (UIScale bump 0.24) and its splat lands at its left end (Stamp + 6 drops, I10), stays 2.2 s, dries 0.30 |
| | | the three pack prices | UIScale bump 0.24, 50 ms apart; touch: the row scrolls to the packs (0.52 Cubic Out) |
| **M9** | **Close** (BACK, B, Backspace) | cards | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart, the Featured card last |
| | | everything | then fade + UIScale 1 → 0.985, 0.20 Cubic In; the background 0.22; the ink dries with it (≈ 0.40 s in all) |
| **M10** | **Touch** | — | no hover; the press (M3) and the selected look start on touch-down; a tap on a price opens Roblox's prompt |
| **M11** | **Scroll** (phone, tablet) | the row | momentum ease, 0.52–0.70 Cubic Out; soft ends (E8); a thin bar under the row |
| **M12** | **Focus ring** (gamepad) | the ring | glides 0.12 s Cubic Out; the focused card's price is selected (M2) |

**Roblox shape:** one `ShopMotion` module holds this table as data, copying `SettingsMotion` / `MissionsMotion`
(`T.<Moment>.<Part> = Spec{Time, Style, Dir, Delay, Stagger, From, To, Peak}` plus `tween` / `at` / `bump`). Cards fade
with the same `fadeTree` helper (each descendant's transparency, no CanvasGroups, so text stays crisp).

```lua
-- ShopMotion.T.Select.Turn = { Time = 0.14, Style = "Back", Dir = "Out", To = -2 }   -- Rotation of the price Frame
-- ShopMotion.T.Open.Cards  = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.12, Stagger = 0.035, From = -14 }
local function tween(obj, spec, goal, delay)
	local info = TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

### 5a. Ink splat effects (as Settings and Missions: `InkFx`, Size 0.6, ink at TimeScale 4)

The game's `Client.UI.InkSplat` language through the same Press / Land / Spray / Flick / Dot / Close calls. Green #49F365;
yellow #FFC25A on yellow buttons; red #FF3D5E on BACK; pink for the −30 % sticker; blue / gold for gems / coins.

| # | When | The splat | Kit |
|---|---|---|---|
| I1 | Open | Two splats land behind the Featured card 0.05 s apart (darker green, then green), fitted 1.07 × its width and 1.06 × its height, and peek out of its edges | `OpenFlash` (Panel) |
| I2 | Open, +0.12 | The FEATURED tag's splat lands behind its left end with 6 droplets and stays | Land (Stamp) |
| I3 | Any press | A burst from the button's left end, 6–8 droplets | `Press` |
| I4 | Select (hover, pad focus) | The price's splat lands on its left end with 3 droplets, dries when the selection moves on; BACK and "+" wear theirs too ("+" centred) | Land (Stamp) / Dry |
| I5 | Purchase granted | A big burst (×1.8, 10 droplets) and a dot on the button | `Press` + `Dot` |
| I6 | Gems land | A blue dot behind the gem icon, 3 droplets | `Dot` |
| I7 | The Featured price pops in | Its splat lands (4 droplets) and stays: it rests selected (★ D7) | Land (Stamp) |
| I8 | Daily refresh | A dot on each new deal's name, 3 droplets | `Dot` |
| I9 | The −30 % sticker | A pink stamp with 5 droplets | Land (Stamp) |
| I10 | "+" points at CURRENCY PACKS | The header's splat lands at its left end, 6 droplets; dries after 2.2 s | Land (Stamp) / Dry |
| I11 | Close | The ink fades and dries with the screen | `Close` / Dry |
| I12 | Open (11-04) | Each price's **yellow** splat stamps as the price turns into its selected look (cards +0.16 s after their card, the Featured +0.36 s), 3 droplets | Land (Stamp), yellow #FFC25A |
| I13 | Hover / pad focus (11-04) | The hovered price's yellow splat stamps again, 3 droplets. **Moot since the click rule (11-04): flat prices have no splat to re-stamp** | Land (Stamp) |
| I14 | Click / tap / A (11-04, your click rule) | The clicked price's yellow splat stamps as it turns into its SelectedBuy look, 3 droplets; it dries on cancel or when bought | Land (Stamp) / Dry |

Since 11-04 the price splats are **your yellow** (#FFC25A, the price's own colour) and I2 is off: the FEATURED tag has no
splat any more. I4 and I7 now mean I13 and I12.

Droplets follow the kit's budget: 10 on High, 6 on Medium, none on Low.

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (kept, 10-13) | opening from the lobby | `UiScreens.OpenWipe`; M1 starts at `OnReveal` |
| E2 | **The turn** (your SelectedBuy) | price buttons | `Rotation` tween on the button Frame |
| E3 | **Pop and squash** | tags, prices, sticker, every press | UIScale tweens (sine bump) |
| E4 | **The strike draws across** | 3,600 on open | a Frame with AnchorPoint (0, 0.5) and Size.X 0 → 1 |
| E5 | **Deny** | a SOON price | ±7 px shake + a grey flick |
| E6 | **Gems fly** | pack bought → gem counter | pooled ImageLabels on a quadratic curve (FlyLayer) |
| E7 | **Counter count-up, bump and "+N"** | coins, gems | today's HudPolished `SetCurrency` style |
| E8 | **Soft row ends** | phone / tablet | UIGradient transparency on the ScrollingFrame + a thin scroll bar |
| E9 | **Focus ring** | gamepad | white 4 px ring + green glow, glides 0.12 s |
| E10 | **UI sounds** (D19) | hover, click, purchase, gems landing, flip, deny | UI bus, short cues |
| E11 | **Roblox's purchase prompt** | every buy | `MarketplaceService:PromptProductPurchase`; our button waits, dimmed |
| E12 | **✓ OWNED** | bought items | the dark button picture + grey label, as Missions' CLAIMED |
| E13 | **The old price tips onto the corner** (11-04) | the 3,600 tag on open | `Rotation` tween on the `OldPrice` Frame, 0 → −8 |

Left out on purpose: idle loops (no pulsing prices, no spinning Featured art, no moving background), bounces on whole
panels, drips, and any border animation (your 11-02 "undo" on Settings).

### 5c. Textures on the frame (added 2026-11-04, the user: "use the textures you used for the 'Missions'")

Missions' final set, mapped onto the Shop. The bold halftone (amz, ui-resources.com) is white on clear at 25 %. As on
Missions' selected tabs, it sits on the right end, top-aligned, its 143 × 144 tile scaled to the element's height
(× 1.39). Credits are as in `reference/final_settings/textures/SOURCES.md`; the site states no licence.

| Texture | Where | Size | Figma |
|---|---|---|---|
| ~~Bold halftone, 25 %~~ | ~~Right end of the FEATURED tag~~ | — | **removed by you (11-04)** with its splat; don't add back unless you ask |
| Bold halftone, 25 % | Right end of every **SelectedBuy** (the selected state, all seven since 11-04) | Featured 97.2 × 97.9; cards 66.4 × 72 | `Buy Texture` `1613:60` (Featured) and each card's own `Buy Texture` (your rework rebuilt them) |
| ~~—~~ | ~~The white CURRENCY PACKS prices~~ | — | moot since 11-04: the packs' prices are yellow too |
| — | The fine halftone in a panel corner | none: you removed it from Missions' Reward Panel (D22) | — |

No stripes, no grunge. In Roblox the halftone is baked into a second "selected" picture of the yellow button, which
cross-fades in with the turn (`ShopMotion.Textures = false` keeps the flat picture).

### 5d. Corner splats and selection splats (added 2026-11-04, as Missions §5d)

The white voter splat from Map Voting (`c0c1118a…`), tinted the settings green #49F365. Each is a group of a
`Splat Shape` alpha mask over an `Ink` rect, so recolouring means changing the Ink fill.

| Splat | Centre (board px) | Size | Turn | Layer (Figma) |
|---|---|---|---|---|
| Top left | 1006, 141 | 190 | −18° | `Splat Top Left` `1613:40` in `Splats Behind` `1613:47`: behind DAILY DEALS' left end, peeking between the Featured card and the deals |
| Top right | 1866, 200 | 104 | 0° | `Splat Top Right` `1613:43`: behind BUB. GUM BOB's top-right corner |
| Bottom right | 1828, 912 | 159 × 150 | 10° | `Splat Bottom Right` `1613:46`: behind 3,000 SHARDS' bottom-right corner |
| Bottom left, on the border | 925, 700 | 120 | −40° | `Splat Bottom Left` `1613:50` in `Splats On Border` `1613:51` (inside the Featured Card, over its art, under its text): on the card's right border |
| ~~FEATURED tag~~ | ~~121, 158~~ | ~~64~~ | ~~9°~~ | **removed by you (11-04)** |
| Every SelectedBuy (since 11-04, your yellow) | centred on the price's left edge, at mid-height (cards −6.9 / 25.1 px; the Featured −3.9 / 36.5 px) | cards 70 × 73; the Featured 97.8 × 95.7 | cards 33.6°, the Featured 41.4°, plus the price's own turn | `Splat Buy` in each price: **Ink #FFC25A**, over the price, under its label (first round: green, 59.9 × 57.1) |

All stay inside the 1920 × 1080 board, and the group is still exactly 1920 × 1080. Your frame shows SelectedBuy on the
Featured, CACTUS GUN and 500 SHARDS, so those three wear their splats in Figma. In the game only the selected one does
(D7). In Roblox: one ImageLabel per splat (the price splat is a child of the button, so its turn and UIScale carry it).
`ShopMotion.CornerSplats = false` removes them.

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, scale = min(W / 1920, H / 1080). The background fills
the whole screen.

| Device | Layout | What changes |
|---|---|---|
| **PC 16:9** | the board at 100 % | nothing: your frame exactly (`page/stills/figma_vs_preview.jpg`) |
| **Ultrawide 21:9** (★ D13) | edge pins | the shop stays centred; BACK sticks to the left edge, coins / gems to the top right |
| **Console / TV** | ×0.92 for the title-safe area | the focus ring; a B glyph on BACK; A / B in Roblox's prompt |
| **Tablet** (touch, ≥ 500 pt tall) | touch layout ×1.3, 1067 × 800 canvas | one row that scrolls sideways; cards 286 × 390; names 25 px ≈ 24 pt; prices 218 × 75 px |
| **Phone** (touch, < 500 pt tall; 844 × 390 pt) (★ D12) | touch layout, 1097 × 507 canvas shown ×1.75 | one row that scrolls sideways (Featured 392 × 366, then DAILY DEALS, then CURRENCY PACKS; 743 px to scroll); cards 220 × 300; text ≥ 18.2 px ≈ 14 pt; prices 168 × 58 ≈ 129 × 45 pt; BACK 176 × 58; Roblox's top bar keeps the top-left 56 px |

The plain scaled board on a phone would leave the card names at about 7 pt, so phones and tablets get the touch layout.
On touch the −30 % sticker and the 3,600 tag sit on the price's top corners, as on the board (11-04).

**Gamepad graph** (★ D14):
- On open the ring sits on the **Featured price** (it rests selected anyway).
- ▶ from the Featured card goes to the first card of DAILY DEALS; ◀ ▶ move along a row; ▲ ▼ swap between DAILY DEALS and
  CURRENCY PACKS in the same column; ◀ from a first card goes back to the Featured price; ▲ from DAILY DEALS goes to the
  gem "+".
- **A** buys (Roblox's prompt takes the pad: A = Buy, B = Cancel). **Y** inspects the Featured card or a skin (★ D8).
  **B** = BACK from anywhere.
- Reuse the Settings / Missions console pattern (pad CAS priority 3101, Modal SelectionGroup, `LobbyController.Defaults`).

**Keyboard:** the SHOP tab, Backspace closes, the mouse does the rest. No new key; Q / E stay unused (no tabs) (D20).

**Touch:** no hover; a press starts on touch-down (M10); the "+" tiles get invisible 44 pt touch areas; the row scrolls
with momentum (M11).

## 7. Building it (when you say go)

1. **Import** FinalShop `1598:738` with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts`, taking the board
   from its `Base Color` rect (D21), then the runtime template `UI.ShopScreen`. Take **WeaponShopScreen's slot**
   (DisplayOrder 43, LobbyFlow id "Shop"), so Back, Tabs and Skin routing keep working and the screen count stays 25. The
   old Group 364 coin shop is parked as the rollback. Base Color + Pattern become the Background.
2. **Route** the SHOP tab here (D1): flip `soonRoute` for Shop; `PassScreen.Minimal` ("The Shop is on its way") stays
   as the rollback.
3. **`ShopController`** (its own module) + **`ShopMotion`** (§5 as data; switches `InkFx`, `Textures`, `CornerSplats`,
   `ClickSplatSide`, `SelectSplat`, `RestSelected`, `OldPriceTilt` = 8) + the binder for the Featured card, cards, prices and counters.
4. **🆕 client work:** the SelectedBuy select / focus / rest logic, the buy flow on `StoreService`'s remote (SOON while a
   product id is 0), OWNED from the inventory, the short countdown formatter, the badge rule, the gamepad graph, the
   touch row, "+" → CURRENCY PACKS, Inspect through `Showroom.tryOutBundle` with a return to the Shop.
5. **🔧 systems** (each behind its decision), one by one: gems (profile v13) + three pack products with an idempotent
   grant in the one `ProcessReceipt` · Featured fields in `BundleCatalog` (old price, %, tags, includes) · the daily-deal
   rotation (a UTC seed + a deal list + one product per price) · real product ids and prices (yours) · PolicyService
   before selling anything random. The screen can ship first on today's TEST BUNDLE with the rest showing SOON.
6. **Go live** with `roblox-ui-go-live` (dispatcher, rollback, swap, specs, playtest, CHANGES.md).
7. **Checks:** the importer's 11 sizes; Studio's device emulator (phone, tablet) and a gamepad; your own Player (Reduce
   Motion on must change nothing); `StoreSimulate` / `StoreReset` for purchases while ids are 0; specs for ShopMotion's
   numbers, the screen count, the receipt handler (packs) and RemoteFuzz if a remote is added.

## 8. Decisions (★ = recommended; the videos show the ★ choices)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | Where the Shop opens | **The lobby's SHOP tab** (it shows "The Shop is on its way" today) | a coin / gem "+" only · a J key |
| **D2** | The Featured card | **The live bundle** (today's TEST BUNDLE, Koi AK + Pistol, Robux), with new fields: old price, % off, tags, "includes" from what it really grants; a render of it replaces Chronos before release | keep Chronos as a placeholder · a skin of the week instead of a bundle |
| **D3** | DAILY DEALS | **3 a day** from the 50 skins and the bundles, the same for everyone (UTC seed), new at 00:00 UTC; renders of the game's items replace the reference art | 3 a week · a hand-picked list you edit |
| **D4** | SHARDS | **GEMS**, the counter on your frame and Missions' currency (Missions D8); profile v13 field | coins packs · keep a separate "shards" |
| **D5** | What gems buy | **Crates and future gem-priced deals**; every price on this frame stays Robux, as you designed it | daily deals priced in gems (a gem icon on the yellow buttons) |
| **D6** | Prices | **Yours to set** (dev products); a starting ladder: 500 GEMS R$ 99, 1,200 R$ 219, 3,000 R$ 479; skins R$ 149–449; the Featured bundle R$ 799 (struck from 1,149) | keep R$ 2,500 everywhere |
| **D7** | What SelectedBuy means | **Decided 2026-11-04 (you: "Hide the SelectedBuy buttons unless the user clicks on the button then it'll appear"): prices rest flat; the selected look appears on a click and stays while Roblox's prompt is open.** Earlier: every price rested selected (your rework), and before that only the Featured did (my first-round ★) | stays selected until another price is clicked |
| **D8** | Clicking a card's art | **Inspect** (the live showroom: `Showroom.tryOutBundle`), returning to the Shop; Y on a pad | the art does nothing (only the price buys) |
| **D9** | Bought items | **✓ OWNED** on a dark button, the card stays (as Missions' CLAIMED, and the live StoreButtons' "OWNED ✓") | hide owned deals · show the next offer in their place |
| **D10** | Products without an id | **SOON** in grey, the price shakes when pressed (today's StoreButtons rule) | hide those cards |
| **D11** | The "+" buttons | **Point at CURRENCY PACKS** (header pop + splat, prices pulse, the touch row scrolls there); from the lobby or Missions they open the Shop at the packs | keep "Soon!" |
| **D12** | Phones and tablets | **The touch layout**: one row that scrolls sideways (§6) | the plain scaled board (≈ 7 pt text on a phone) · two rows that scroll down |
| **D13** | Wide screens | **Edge pins** (BACK left, coins / gems right, the shop centred), as Missions | the whole board centred |
| **D14** | Gamepad focus on open | **The Featured price** | the first daily deal |
| **D15** | Ink splats | **On, as Settings and Missions**: `InkFx` true, Size 0.6, TimeScale 4 | Size 1 / 0.4 · off |
| **D16** | Textures | **On**: the halftone on FEATURED and the selected yellow prices | stronger (×1.5) · off |
| **D17** | Splat colour | **The settings green** #49F365 (as Missions), even on purple | the price yellow · the FEATURED pink · the player's ink |
| **D18** | SHOP badge | **A red count of new deals** since your last visit (the capture already shows "1") | today's rule (new bundles) · none |
| **D19** | Sounds | **UI bus cues** (hover, click, purchase, gems landing, flip, deny) from your SFX plan once they exist | silent for now |
| **D20** | Keyboard | **No new key**: the SHOP tab, Backspace closes | a key that opens the Shop |
| **D21** | The board for the import | **Take it from `Base Color`** (1920 × 1080 at the board's corner): your frame stays exactly as it is | put a Screen Mask back as the first layer |
| **D22** | The fine panel halftone | **Off**: you removed it from Missions' panel on 11-04 | on, in the Featured card's top-right corner at 10 % |
| **D23** | Click splats | **From the left end** (Missions D23, 11-04) | from the middle |
| **D24** | Which FinalShop | **`1598:738`** (with the Featured card, the one you pointed at). **Decided 2026-11-04, you: "Keep this one".** The second `1606:1144` (deals and packs only) is untouched | ~~"reimport" `1606:1144` as the plan's frame~~ (not chosen) |
| **D25** | Hovering a layered card (11-04) | **The face lifts off its plate** (−3, −3), the item rises 6 px and grows 4 %, the price boosts | only the price boosts · the whole card grows 3 % |
| **D26** | Pressing a card's price (11-04) | **The face presses into its plate** (+3, +3) with the price's squash | only the price squashes |
| **D27** | The yellow price splats (11-04) | **Stamp when the price is clicked** (Stamp preset, 3 droplets); dry on cancel or when bought. (Before D7 was decided: on open and on hover) | stay still while selected |
| **D28** | The item art (11-04) | **One render per item** before release; your Sandino Beanie placeholder stays in all six until then | — |
| **D29** | The 3,600 tag (11-04) | **Your ask: on the price's top-right corner, turned 8° the same way as the −30 % sticker** (`ShopMotion.OldPriceTilt` = 8, Figma +8°) | 8° clockwise (it reads as sliding off) · 4° · flat |

## 9. Files

| Path | What |
|---|---|
| `source/motion_reference.mov`, `source/frames/` | the Mamba recording (copied from missions) and its sheets (rank cards, open, hover, close) |
| `source/figma/` | the raw exports: `tmp_bg.png` (Base Color + Pattern), `tmp_cards.png` (the Featured card + six cards on the board) |
| `preview/shop.js` | the engine: `SH.build` (BOARD + `touchGeom`), the Figma panel paths (`SHAPES`), `buyBtn` (SelectedBuy, OWNED, WAIT), motions M1–M12, `makeFx` (ink), `halftone()`, Roblox's prompt, `SH.wipe`, `SH.device`; switches `SH.INK.on`, `SH.TEX.on`, `SH.SPLATS.on`, `SH.CLICK.left`, `SH.SELECT.on`, `SH.REST`, `SH.CLICKSEL`, `SH.OLDTAG.tilt` |
| `preview/demos.js` | tour, buy, console, phone, scaling + still demos (`rest_*`, `select_all`, `press_all`, `owned`, `prompt`) |
| `preview/art/` | `bg_shop.jpg`, `featured_card.png`, `item_beanie.png` (your placeholder item art, 11-04); `deal_*.png`, `pack_*.png` (the first round's card pictures); `icon_*`, `plus_*`, `rw_*` (from Missions); `ink/` (the game's splats), `tex/` (halftones + the Map Voting splat), `lobby/` |
| `source/figma/finalshop_v2.png` | your reworked frame (11-04), for the comparison still |
| `source/figma/finalshop_v4_oldtag.png`, `source/figma/round5/` | the frame with the 3,600 on the price's corner; before / after screenshots of this round |
| `kit/`, `tools/` | the preview kit + Swift tools; `tools/render_videos.sh` re-renders every video |
| `videos/` | the six videos + posters (the 3,600 on the price's corner); earlier rounds: `v1_first_round/`, `v2_all_selected/`, `v3_old_price_left/` |
| `page/index.html`, `page/stills/` | the plan page; `page/stills_v1_first_round/`, `_v2_all_selected/`, `_v3_old_price_left/` = earlier rounds' stills |
| `preview/shop_v1_first_round.js`, `preview/demos_v1_first_round.js` | the first round's engine, kept for going back (and `_v2_all_selected`, `_v3_old_price_left`) |
| **Ports** | 9349 (videos) / 9350 (stills, page checks) |
