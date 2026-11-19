# Shop v2 in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-12)**: swapped in at 04:29 UTC, live playtest passed 04:53 UTC after one fix; build record `build/lead/CHANGES.md`, rollback `build/lead/rollback.lua`; not published. (Plan written 2026-11-11.) **★ picks applied the same day** (you: "Show what the plan looks like with the recommended picks"): see "★ picks applied" below.

**Plan page:** https://claude.ai/artifact/RpFAyCBG59jUr4zWvinD8r (private; the videos and stills are published with it). The 11-05 build of `reference/shop/PLAN.md` (Version "ShopFinal") is parked as
Drafts.WeaponShopScreen_Final, the rollback.

**What you asked (2026-11-11):** "Create a detailed plan with videos for the Shop", after the day's FinalShop rework:
the options became specific items in the new rarity cards ("change out all the options to have player buy specific
items with the new item designs"), GEM PACKS and COIN PACKS were added underneath in their own sections ("imagine the
'Speed' is the gems … keep it to the same style"), then gift buttons on the packs and on every other card.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- **FinalShop** `1598:738` at (−8672, 11310), now a **two-screen 1920 × 2160 group**. Its board is `Base Color` `1598:739`
  (1920 × 2160 since 11-11). Store Menu `1598:981` holds Featured Card `1598:982`, Daily Deals `1598:1017`, Crates & Boosts
  `1598:1071`, Gem Packs and Coin Packs (cards `2020:38` … `2020:512`). Nothing was edited for this plan (read + temporary
  export frames, deleted by id).

**Motion reference:** no new recording came with this ask. The Shop is the same Mamba menu family as Settings,
Missions and the 11-04 Shop plan, so the pace is that recording's (`source/motion_reference.mov`, sheets in
`source/frames/`), exactly as the 11-04 Shop plan used it. Motion that already exists in the live Shop keeps its
ShopMotion numbers.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the real Figma art, FredokaOne + Montserrat
Black, the fonts Fredoka and Montserrat become in Roblox):

| Video | What it shows |
|---|---|
| `tour.mp4` (19.0 s) | Lobby → SHOP → your SPAWN wipe → the shop drops in → hover deals, a gift button, crates → the page scrolls down to GEM PACKS / COIN PACKS (they drop in the first time) → hover the packs (the orange cards shine) → back up → BACK |
| `tour_halfspeed.mp4` (38.0 s) | The same tour at half speed, to study the motion |
| `buy.mp4` (29.0 s) | A skin for Robux (→ ✓ OWNED) · Cosmic Vault Crate for gems (our confirm with the odds → gems leave the counter for the crate → "+1 … added to your Inventory · OPEN") · not enough gems (shake, bubble, the page scrolls to GEM PACKS) · a gem pack (+3,000) · a coin pack (+12,000) · the gem "+" points at GEM PACKS · the coin "+" at COIN PACKS (D44) |
| `gift.mp4` (17.0 s) | Gift a skin: the gift button → our picker (players in this server + username search) → Roblox's prompt → "Gift sent!" · gift the Featured bundle |
| `console.mp4` (14.0 s) | TV safe area, the ring on the Featured price with A / X / Y glyphs, the D-pad, ▼ scrolls the page, RB / LB jump sections, A buys a gem pack, B closes |
| `phone.mp4` (20.0 s) | Your touch row (D12) with all five sections: tap a price (cancel), swipe, buy a crate with gems, the gem "+" jumps to GEM PACKS, a gift button, BACK |
| `scaling.mp4` (17.2 s) | PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9, TV |

Every number in this plan is the value the videos use. Prices and copy are your frame's (§3 lists what the build changes).

## ★ picks applied (2026-11-11, the user: "Show what the plan looks like with the recommended picks")

Every ★ in §8 (D30–D49) is now the plan. The videos already showed nearly all of them; this round added what they didn't,
in Figma (what the build imports) and in the preview.

**Figma** (FinalShop `1598:738`, edited in place, nothing deleted, still 1920 × 2160):
- **`Scroll Bar (fixed · ★ D35)`** `2037:163`, shown: a 10 px track (#140828 at 18 %) and thumb (white at 55 %) on the right
  edge of the first screen (x 1893, y 112, track 938 tall, thumb 469 = 1080 / 2160 of it), fixed UI like BACK and the counters.
- **`Picks · States (hidden · 11-11)`** `2037:160`, every state hidden (toggle one on to see it), each built from the frame's own
  shapes (BACK's rough panel in #191919 with a 4 px shadow, the price's brush for buttons), live Fredoka text:
  - `Gem Confirm (state) · Cosmic Vault Crate` `2037:83` (★ D36): BUY WITH GEMS, the crate on its Epic tile, 600 gems,
    the five ODDS rows (dot, rarity, %, bar), CANCEL / BUY 600;
  - `Gift Picker (state) · Lotus` `2037:135` (★ D37, D41): SEND A GIFT, "Search any username", four players in this server
    (the first lit as hovered), **RexTheRoller dimmed with OWNED** (owns it, can't be picked), CANCEL;
  - `Toast · Crate Bought (state)` `2037:143` (★ D39): the crate, "+1 Cosmic Vault Crate · added to your Inventory", OPEN;
  - `Toast · Gift Sent (state)` `2037:156` (M15): the gift square, "Gift sent to SplatQueen! · if they're offline, it waits in
    their gift inbox";
  - `Not Enough Gems (state)` `2037:159` (★ D40): the bubble "Need 300 more gems" over the Cosmic Vault price.
- Renders of each state in context: `source/figma/picks/state_*.png` (`page/stills/figma_state_*.jpg`).

**Preview + videos:** the gift picker's fourth player reads OWNED and can't be picked (D41); the buy video ends with the
coin "+" pointing at COIN PACKS (D44, 29.0 s). Re-rendered: `buy`, `gift`, `phone`; the first round is kept in
`videos/v1_before_picks/` (all seven) and `page/stills_v1_before_picks/`.

---

## 1. The motion reference (measured earlier, reused)

Mamba menu, 2936 × 1834 at 60 fps, 11.25 s (the recording FinalSettings, Missions and the 11-04 Shop plan were measured from).

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards | The cards fade in one by one with a small rise | 33–66 ms apart, ≈ 150 ms each |
| A list opens | Rows drop in top to bottom | ≈ 33–50 ms apart, ≈ 130 ms each; ≈ 0.6 s in all |
| Hover a button | It grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close | The menu fades out | ≈ 100–150 ms |

It never bounces whole panels, loops, or moves on its own. **Pace rule:** every control tween ≤ 300 ms; the first
screen's open ≈ 0.65 s after the SPAWN wipe; ink at its own quarter speed (TimeScale 4). The Legendary shine (E14) is the
one repeating motion, because you asked for it on every Legendary card (11-08).

## 2. Your earlier picks this plan keeps

- **10-13:** opening a menu plays the SPAWN splat wipe; **11-06:** at Speed 3 / Hold 0.1 (≈ 0.8 s); closing has no wipe.
- **10-15:** "a list dropdown": cards drop in from above, 35 ms apart.
- **10-12:** Reduce Motion is ignored game-wide.
- **11-04 Shop plan D1–D29**, as built 11-05: SHOP opens it (D1); the Featured card is the live bundle (D2); three daily
  deals, UTC (D3); GEMS (D4); prices are yours (D6); **prices rest flat and the SelectedBuy look (tilt, halftone, yellow
  splat) appears only on a click** (D7, your 11-04 words); Inspect on the art / Y (D8); ✓ OWNED (D9); SOON without a
  product (D10); "+" points at the packs (D11); **phones and tablets use one row that scrolls sideways (D12)**; edge pins
  on wide screens (D13); the pad starts on the Featured price (D14); ink on (D15), textures on (D16); the board from
  Base Color (D21); click splats from the left end (D23); the face lifts off its plate on hover, presses in on a click
  (D25, D26); the 1,149 tag on the price's top-right corner turned 8° (D29). The FEATURED tag's splat and halftone stay
  removed.
- **11-04 (Missions):** button splats sit at a bar's LEFT end, appear ONLY on a click, in the button's own colour.
- **11-04:** hide an action until it can be used, then pop it in (no dark "disabled" copies).
- **11-08:** "For all Legendary cards have there be a shine that flows through": `Client.UI.CardShine` (0.8 s pass every
  2 s, tilted 20°, white 0.9). The Inventory applied it by colour (crates have no rarity), so here it runs on the orange
  cards: the Featured panel and the coin packs (E14, D38).
- **11-11 (this session):** the new rarity cards (rarity colour, sunburst, checker, halftone, sparkles, corner accent),
  the specific items, CRATES & BOOSTS priced in gems (your D5 "gems buy crates"), the gem/coin pack sections, the gift
  buttons beside each price (on the price's right, so the click splat keeps the left end).

**Reversals:** none. Two live behaviours change because your frame changed: the PC Shop scrolls (it was one fixed
board), and the coin "+" points at COIN PACKS (today both "+" go to the gem packs, `ShopController:884`).

## 3. How it will look in Roblox

The look is your frame, drawn the way the importer draws it:
- **Text:** FredokaOne; Roblox TextSize = **1.155 × the Figma size** (the preview draws FredokaOne at the Figma size,
  which matches it on screen). The old price "1,149" is Montserrat Black.
- **Cards:** one picture for the **plate** and one for the **face** per rarity colour (the face carries the shade,
  sunburst, checker, halftone, sparkles and corner accent), small (258.4 × 345.1) and wide (552.4 × 345.1, Best Value).
  The face is a separate layer so it can lift off / press into the plate (D25, D26). Item pictures and the gem / coin
  piles sit on the face; text, prices, gift buttons, tags and the count splat are live.
- **Rough shapes** (prices, gift squares, tags, headers, BACK, the pop-up panels) are uploaded pictures, 9-slice where
  they stretch; the price's SelectedBuy is the same button with `Rotation = −2.15` (Featured −2) plus its halftone and
  yellow splat children (as built 11-05).
- **The Featured card:** one base picture (white border, dark base, the diagonal Legendary panel with its textures and
  the splat on its border) + the two Koi skin renders as their own ImageLabels (they pop on open) + live text.
- **Legendary shine:** `CardShine.attach` on the Featured panel and on each coin pack's face (UIGradient band).

**Screen tree** (one `ShopScreen`, built from FinalShop with `--board`, D21; content height 2160):

```
ShopScreen (ScreenGui, Menu layer DisplayOrder 43, IgnoreGuiInset, ScreenInsets = DeviceSafeInsets)
├ Background            Base Color #C05CFF + Pattern, FIXED: fills the screen, does not scroll (★ D32)
└ Board                 1920 × 1080, centred, scaled (§6), AnchorPoint 0.5, 0.5
  ├ Page (ScrollingFrame, ScrollingDirection Y, CanvasSize 1920 × 2160 board px, ScrollBarThickness 10, bar white 55 %)
  │ ├ SplatsBehind      six corner splats (three per screen)
  │ ├ Featured          Base, Shine, KoiAK, KoiPistol, FeaturedTag, Title, Subtitle, RarityTag, Includes, Timer,
  │ │                   Price (Buy[Selected, Owned], OldPrice Rotation −8, Discount), Gift
  │ ├ DailyDeals        Header, Refresh, Card ×3
  │ ├ CratesBoosts      Header, Card ×3 (gem prices: GemIcon + number; Quest Reroll's CountSplat "x5")
  │ ├ GemPacks          Header, Card ×4 + Card (Wide, Best Value)
  │ └ CoinPacks         Header, Card ×4 + Card (Wide, Best Value, shine)
  │     Card = Plate, Face [FaceArt, Shine?, Item], Tag?, Name, Sub, Buy [Panel, Halftone, Splat, GemIcon?, Label, Owned], Gift, CountSplat?
  ├ Left  (pinned left)  Back
  ├ Right (pinned right) Coins, Gems (icon, holder, number, +, +N / −N)
  ├ FlyLayer            gems / coins in flight, ink droplets
  ├ Pop                 GemConfirm, GiftPicker (our own), Toast, Bubble
  └ FocusRing           gamepad only, with A / X / Y glyphs
```

**Copy fixes for the build** (your frame keeps some placeholder copy; the videos show the frame's copy):

| In your frame | Becomes | Why |
|---|---|---|
| KOI · SKIN BUNDLE | The live bundle's own fields (`ShopCatalog.Featured`: Title "TEST BUNDLE" today → rename it **KOI**) | One name in the catalog, the card and the prompt |
| INCLUDES INK AK • INK PISTOL SKINS | What the bundle grants (today's rule writes "INCLUDES 2 WEAPON SKINS") | Computed, so it stays true |
| Golden Carp / Lotus / Stencil | Today's three deals (UTC rotation, D3): on 11-11 Golden Carp, Paper Lantern, Lotus | The deals change at 00:00 UTC for everyone |
| The skin, crate and pile pictures | Skin renders (ViewportFrames until uploaded renders exist, ★ D28 of 11-04); the crates' and boosts' live icons; the piles as uploaded pictures | No skin pictures exist in code |
| ENDS IN 2D 14H · REFRESH IN 5H 12M | Live countdowns (M6) | — |
| 999,999 / 999,999 | Your coins / gems (143,879 / 900 in the videos) | Live counters |
| The prices | Each product's own Robux price (D6, D46) | Product ids are 0 today (SOON live) |

## 4. The screen, element by element

✅ live today · 🆕 small client work · 🔧 needs a new system / data. From `source/CODEMAP.md` (the 11-11 07:00 autosave,
read offline; every Shop module = its 11-05 checksum).

| Element | Game field / system | Default / range | Status |
|---|---|---|---|
| SHOP opens it | `HudPolished` tab → `soonRoute` keeps Shop while `shopFinal()`; LobbyFlow `Shop = "WeaponShopScreen"`; dispatcher Final / V1 with a pcall fallback | — | ✅ |
| Open wipe, order | ScreenPolicy: Menu 43, "Pop", OpenWipe (Speed 3, Hold 0.1); M1 at OnReveal + 0.05 | ≈ 0.8 s | ✅ |
| **The page scrolls (PC / console)** | Nothing: one fixed 1920 × 1080 board; only touch re-flows into a sideways `Row` | — | 🔧 a Y ScrollingFrame for board modes, BACK + counters outside it, `ScrollTo` for board modes, wheel, pad scroll-follow |
| Slot counts | Hard-wired 3 deals + 3 packs (`ShopFinal:75`, `:675`, `ShopView:327`, `:393`) | 7 prices | 🆕 cards cloned from a template per section (as InventoryScreenFinal), 17 prices |
| Card colours | Per column today (baked face pictures) | — | 🆕 by rarity (`WeaponsFinalModel.Colors`, the five pairs) |
| Featured (KOI bundle) | `ShopCatalog.Featured` (TestBundle: Koi AK + Pistol, R$ 799, 1,149, −30 %, ENDS IN); Art = nil | R$ 799 | ✅ (🆕 copy, 🔧 render) |
| Daily deals | 48 crate skins, 3 a day (UTC), prices by rarity 149 / 199 / 279 / 349 / 449 (= the frame) | — | ✅ (🔧 product ids) |
| Deal tags | EPIC / LEGENDARY only; **no NEW rule** | — | 🆕 NEW rule (D48) |
| **Crates & boosts for gems** | Crates: CrateConfig (Neon Arcade Value 3,000, Cosmic Vault 6,000; odds); Quest Reroll: ConsumableConfig; **nothing spends gems** (`Gems.add` takes a negative, no caller) | 300 / 600 / 250 gems | 🔧 a "buy with gems" remote (MissionsCore's one-write claim is the pattern), validator (17 → 18), RemoteFuzz |
| Odds before paying | No PolicyService anywhere; the only odds view is the Inventory pop-up's (removed in its 11-11 Figma) | — | 🔧 our confirm with the odds + `PolicyService` gate (D36) |
| Gem packs | 3 rows (500 / 1,200 / 3,000; R$ 99 / 219 / 479; bonus computed); the grant + gems flight exist | — | ✅ 3 · 🔧 2 rows (6,500 / 15,000) + products |
| **Coin packs** | Nothing exists | — | 🔧 catalog kind, products, grant into `Currency` inside the one ProcessReceipt, StoreResult field, coin flight, counter hold |
| **Gifting** | Bundles only: any Roblox user (players in this server or a username search), offline → GiftInbox; validator refuses gifts for Pack / Deal; GiftProductId 0 | — | ✅ Featured · 🔧 skins, packs, crates (gift products, inbox format, validator) |
| Gift picker | `LobbyController.GiftPicker` (headshots, @names, search, SEND, sent animation); opened by a LobbyController local | — | 🆕 a public entry + the frame's look (D37) |
| Counters | ShopController owns them while bound; gems held while a purchase is pending (11-05 fix) | — | ✅ gems · 🆕 coins hold + spend count-down |
| "+" buttons | Both point at the gem packs (`which` ignored) | — | 🆕 coin "+" → COIN PACKS (D44) |
| Count splat "x5" | The Inventory's card splat | — | 🆕 |
| Legendary shine | `UI.CardShine` (Period 2, Pass 0.8, Strength 0.9, Rotation 20) | — | 🆕 attach on orange cards |
| Gamepad | `_linkGraph` for 7 prices; LB / RB reach the Shop but `CycleTab` is a no-op | — | 🆕 the 17-card graph + section jumps (D43) |
| Touch | The sideways row (Featured, deals, packs), soft ends, `ScrollTo` | — | ✅ + 🆕 two more sections |

## 5. Motion: every tween

Pace: every control ≤ 300 ms; cards 35 ms apart; the first screen is in by ≈ 0.65 s after the wipe. "+0.10" is a delay
from the moment's start. **M1–M12 keep their 11-04 numbers** (built 11-05); M13–M17 are new.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (OnReveal + 0.05) | Featured card | X −70 → 0, 0.22 Cubic Out; fade 0.16 Quad Out |
| | | the two Koi skins | +0.12 / +0.18: UIScale 0.85 → 1, 0.26 Back Out + fade 0.14 |
| | | FEATURED, KOI, SKIN BUNDLE, LEGENDARY, includes, timer | +0.10 … +0.25, 30 ms apart: Y −10 → 0, 0.15 Cubic Out + fade (tags also UIScale 0.8 → 1, 0.18 Back Out) |
| | | 1,149 tag / its strike / −30 % | +0.28 tips to −8°, 0.22 Back Out / +0.33 strike 0.18 Cubic Out / +0.38 sticker 0.22 Back Out + pink stamp |
| | | Featured price / gift | +0.30 UIScale 0.8 → 1, 0.22 Back Out / +0.34 gift 0.6 → 1, 0.22 Back Out |
| | | DAILY DEALS, CRATES & BOOSTS headers | +0.08 / +0.20: X −30 → 0, 0.15 Cubic Out + fade; REFRESH IN fades at +0.20 |
| | | cards (first screen) | deals +0.12, crates +0.24, 35 ms apart: Y −14 → 0, 0.15 Cubic Out + fade; face (−4, −4) → 0 +0.04, 0.16 Cubic Out; item 0.8 → 1 +0.08, 0.20 Back Out; tag +0.10, 0.18 Back Out; x5 splat +0.11, 0.24 Back Out; price +0.12, 0.18 Back Out; gift +0.15, 0.20 Back Out |
| | | coins, gems / BACK | +0.10 / +0.15: Y −18 → 0, 0.16 Cubic Out / +0.30: X −46 → 0, 0.15 |
| **M2** | **Hover / pad focus** | card face / item / price / gift | face (−3, −3), item Y −6 + 4 %, price +6 %, gift +8 %; 0.12 Quad Out; leave the same |
| **M3** | **Press** | button / face | UIScale 0.94, 0.06 Quad In → 0.14 Back Out; face +3, +3; click splat from the price's **left** end, yellow (I3); gift: a purple splat, centred (I15) |
| **M4** | **Buy (Robux)** | the price | the click turns it into SelectedBuy (−2.15°, 0.14 Back Out, halftone in, yellow splat stamps, I14), label 45 % while Roblox's prompt is open; bought skin / bundle → ✓ OWNED (0.14); pack → flat again as its gems / coins fly (E6, E15) |
| M5 | SOON | a price without a product | grey SOON; a press shakes ±7 px, 0.25 s (E5) |
| M6 | Timer roll | REFRESH IN (minute), ENDS IN (hour) | old text −26 px + fade, new from +26, 0.18 Cubic Out |
| M7 | Daily refresh | each deal card | ScaleX 1 → 0, 0.09 Quad In; new item; 0 → 1, 0.16 Back Out; 60 ms apart; dot on each name |
| **M8** | **"+" points at the packs** (D11, D44) | the page / header / prices | M3 press on "+" → the page scrolls to the section (0.52 Cubic Out; touch 0.56) → the header pops (0.24) and wears its green splat 2.2 s (I10) → its prices bump 50 ms apart |
| M9 | Close | the visible cards, then everything | fold up bottom-first 0.09 Quad In, 20 ms apart; then fade + UIScale 0.985, 0.20 Cubic In; ink dries (≈ 0.4 s) |
| M10 | Touch | — | no hover; press + SelectedBuy on touch-down |
| M11 | Touch scroll | the row | momentum 0.52–0.70 Cubic Out; soft ends; thin bar under the row |
| M12 | Focus ring | the ring | glides 0.12 Cubic Out; A / X / Y glyphs beside it (A buy, X gift, Y inspect skins + bundle) |
| **M13** | **The page scrolls (PC / console, new)** | CanvasPosition | wheel: 180 px a notch, 0.18 s Cubic Out each (queued notches add up); pad ▼ from the last row / RB: to the next section top, 0.32 Cubic Out; drag the bar: 1:1; the bar thumb follows |
| **M14** | **The second screen drops in (★ D33)** | GEM PACKS / COIN PACKS | the first time a section scrolls into view: its header X −30 → 0, 0.15 Cubic Out; its cards as M1 (35 ms apart); once per open |
| **M15** | **Gift (★ D34, D37)** | the gift button → picker → prompt → sent | press: purple splat (I15); the picker pops (fade 0.14 + UIScale 0.9 → 1, 0.22 Back Out); the hovered row lights; pick → the picker closes (0.12 Quad In) → Roblox's prompt → sent: the gift pops (0.26) with a purple burst + yellow dot (I16) and a toast "Gift sent to …" (E18) |
| **M16** | **Buy with gems (★ D36)** | price → confirm → spend | the click = SelectedBuy (as M4); our BUY WITH GEMS confirm pops (as M15) with the odds for crates; BUY → it closes; the gem counter counts down over 0.4 s with "−600"; 5 gems fly from the counter into the item (40 ms apart, 0.48 s InOut Cubic, shrinking to 60 %); the item pops (0.26) + a blue dot (I17); the price goes flat; a toast "+1 … added to your Inventory" with OPEN / USE (E17, D39) |
| **M17** | **Not enough gems (★ D40)** | price / bubble / page | squash + shake ±7 px 0.25 s + grey flick (I18); a bubble "Need 300 more gems" (pop 0.20 Back Out, 1.4 s); then M8 to GEM PACKS |

**Roblox shape:** `ShopMotion` keeps §5 as data (`T.<Moment>.<Part> = Spec{Time, Style, Dir, Delay, Stagger, From, To}`)
and adds `T.Scroll.Wheel` (180, 0.18), `T.Scroll.Section` (0.32), `T.Reveal`, `T.Gift`, `T.GemSpend`, `T.Deny`, plus the
switches `PageScroll`, `RevealOnView`, `Gifts`, `GemConfirm`, `CardShine`. Cards fade with the same `fadeTree` helper (no
CanvasGroups, text stays crisp).

```lua
-- ShopMotion.T.Scroll.Wheel = { Time = 0.18, Style = "Cubic", Dir = "Out", Step = 180 }   -- board px a notch
-- ShopMotion.T.GemSpend.Fly  = { Time = 0.48, Style = "Cubic", Dir = "InOut", Stagger = 0.04, Count = 5, EndScale = 0.6 }
local function scrollTo(page, y, spec)
	local goal = { CanvasPosition = Vector2.new(0, math.clamp(y, 0, page.AbsoluteCanvasSize.Y - page.AbsoluteWindowSize.Y)) }
	TweenService:Create(page, TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir]), goal):Play()
end
```

### 5a. Ink (as Settings, Missions and the 11-04 Shop: `InkFx`, Size 0.6, TimeScale 4)

I1–I14 keep their 11-04 meaning (I1 the Featured card's landing splats, I3 click bursts from the left end, I5 the big
grant burst, I6 the blue dot at the gems, I9 the −30 % stamp, I10 the header splat for "+", I12–I14 the yellow price
splats on click). New:

| # | When | The splat | Kit |
|---|---|---|---|
| I15 | A gift button is pressed | A purple (#BC01F5, the button's own colour) burst, centred (a small square button) | `Press` |
| I16 | A gift is sent | A bigger purple burst + a yellow dot on the gift button | `Press` + `Dot` |
| I17 | The gems land in the item (M16) | A blue dot on the item, 4 droplets | `Dot` |
| I18 | Not enough gems | A grey flick from the price's left end, 3 droplets | `Spray` |

### 5b. Effects

E1–E13 keep their 11-04 meaning (wipe, the turn, pop and squash, the strike, deny, gems fly, counter count-up, soft
row ends, focus ring, sounds, Roblox's prompt, ✓ OWNED, the tag tipping onto the corner). New:

| # | Effect | Where | Roblox |
|---|---|---|---|
| E14 | **Legendary shine** (your 11-08 rule) | the Featured panel; each coin pack's face; staggered 0.12 s per card | `CardShine.attach` + `step` (Period 2, Pass 0.8, 0.9 white, 20°) |
| E15 | **Coins fly** | a coin pack bought → the coin counter | E6 with `Templates.Coin`, the coin counter's hold rule |
| E16 | **Gems spend** | gem price → the item (M16) | 5 pooled gems on a curve from the counter; the counter counts down ("−N" in pink) |
| E17 | **Toast** | after a gem purchase (and a gift) | our #191919 rough panel, bottom-centre, the item icon, a line, OPEN / USE; in 0.22 Back Out, out after 2.6 s |
| E18 | **Gift sent** | after Roblox confirms a gift | E17 with the gift icon: "Gift sent to …" / "if they're offline, it waits in their gift inbox" |
| E19 | **The scroll bar** | PC / console | the ScrollingFrame's own bar, 10 px, white 55 %, on the right edge (pinned right on wide screens) |

Left out on purpose: idle loops other than the shine (no pulsing prices, no bouncing "BEST VALUE"), bounces on whole
panels, drips, a moving background, parallax.

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 wide, scale = min(W / 1920, H / 1080); the page inside it is 2160 tall and scrolls.

| Device | Layout | What changes |
|---|---|---|
| **PC 16:9** | the board at 100 %, the page scrolls (M13) | nothing else: your frame exactly (`page/stills/figma_vs_preview_top.jpg`, `_bottom.jpg`) |
| **Ultrawide 21:9** (D13) | edge pins | the page stays centred; BACK sticks left; coins, gems and the scroll bar stick right |
| **Console / TV** | × 0.92 (title-safe) | the focus ring + A / X / Y glyphs; B on BACK; ▼ / RB / LB scroll the page |
| **Tablet** (touch, ≥ 500 pt tall) | your D12 row × 1.3 | one row that scrolls sideways through the five sections; cards 292 × 390 |
| **Phone** (touch, < 500 pt; 844 × 390 pt) (★ D42 = your D12) | one row that scrolls sideways | Featured 392 × 366, then DAILY DEALS, CRATES & BOOSTS, GEM PACKS, COIN PACKS (cards 225 × 300, the wide card 480 × 300); names 19.5 px, subs 18.2 px ≈ 14 pt; prices 58 px ≈ 44 pt with a 58 px gift square beside; the includes line wraps in 3 lines |

**Gamepad graph** (★ D43): the ring starts on the **Featured price** (D14). ◀ ▶ along a row; ▲ ▼ between rows in the same
column (the wide card catches columns 5–6); ▼ from CRATES & BOOSTS scrolls the page to GEM PACKS (M13); **RB / LB jump to
the next / previous section** (the binder's `CycleTab` hook); **A** buys, **X** gifts, **Y** inspects (skins, the
bundle); **B** = BACK. The page follows the focused card (scroll so the card's row is fully on screen, 0.32 s).

**Keyboard:** the wheel scrolls; PageDown / PageUp jump a section; Backspace closes. **Touch:** a tap is the click; the
row scrolls with momentum; gift squares are 44 pt.

## 7. Building it (when you say go)

1. **Import** FinalShop `1598:738` with `figma-roblox-ui-import --board` (board = `Base Color`, now 1920 × 2160) into
   `StarterGui.UI.Drafts`, then the runtime template: the **Page** ScrollingFrame (content 2160) with BACK and the
   counters outside it, and one **Card** template per kind (small, wide) that the binder clones per section.
2. **Binder v3** behind the same dispatcher (Version "ShopPage"; "ShopFinal" stays the rollback): sections built from
   data, 17 prices, the gift buttons, the gem prices, the count splat, the shine, M13–M17, the 17-card pad graph and
   section jumps.
3. **ShopMotion** gains §5's new rows + switches; **ShopLayout** gains the board-mode scroll (wheel, pad follow, bar) and
   two more sections in the touch row.
4. **🆕 client:** rarity colours per card, the NEW rule, coin "+" → COIN PACKS, the coin counter hold, our gem confirm,
   the GiftPicker entry in the Shop (a module field on LobbyController, which is at its 200-local limit).
5. **🔧 systems**, one by one, each behind its decision:
   - **Buy with gems** (crates, boosts): a remote (or a new `Kind` on RequestStorePurchase), one `DataService:Update`
     (`Gems.check` → `Gems.add(−n)` → `Crates` / `Consumables` += n, cap 999), validator + RemoteFuzz, Notify answer.
   - **PolicyService**: `ArePaidRandomItemsRestricted` hides the crate offers for those players (D36).
   - **Coin packs**: catalog rows, products, a grant into `Currency` in the one ProcessReceipt, StoreResult, coin flight.
   - **Two more gem packs** (6,500 / 15,000) + products.
   - **Gifting beyond bundles**: gift products per giftable item, a GiftInbox entry with Kind / Id, validator + Store.
   - Product ids and prices (yours).
   The screen can ship first with the parts that work (Featured + deals + gem packs + its gift), the rest showing SOON
   and their gift buttons hidden until they work (your hide-until-usable rule).
6. **Go live** with `roblox-ui-go-live` (dispatcher, rollback, swap, specs, playtest, CHANGES.md).
7. **Checks:** the importer's 11 sizes; Studio's device emulator and a gamepad; your Player (Reduce Motion on changes
   nothing); `StoreSimulate` / `StoreReset`; specs for ShopMotion's numbers, the page scroll, the gem spend (not enough,
   cap 999, one write), the coin grant, gifts, UIKit.Contracts (17 → 18 validators) and RemoteFuzz.

## 8. Decisions (★ = recommended; the videos show the ★ choices)

D1–D29 are the 11-04 Shop plan's (kept, §2). New ones start at D30.
**Decided 2026-11-11 (★ picks applied, you: "Show what the plan looks like with the recommended picks"): every ★ below is the plan.**

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D30** | The page | **One two-screen page that scrolls**, as your frame | two tabs (ITEMS / CURRENCY) on LB / RB · the packs on their own screen behind "+" |
| **D31** | CRATES & BOOSTS prices | **Gems, as your frame** (= CrateConfig.Value ÷ 10; your D5 "gems buy crates") | Robux · coins at Value |
| **D32** | The background while scrolling | **Stays put**; the cards and their corner splats scroll | scrolls with the page (your frame is drawn as one long board) |
| **D33** | The second screen's entrance | **Drops in the first time you see it** (M14), once per open | already in place |
| **D34** | Gift buttons | **On every card, as your frame**; each one shows once its item can be gifted (the Featured bundle first, live today; skins, packs, crates after their gift products), hidden until then (your 11-04 rule) | show them all now with SOON · bundles only |
| **D35** | Showing there's more below | **The scroll bar** on the right edge (and the wheel, ▼, PageDown) | + a "▼ GEM & COIN PACKS" chip at the bottom · snap to sections |
| **D36** | Buying with gems | **Our confirm with the odds for crates** (BUY WITH GEMS: picture, price, the five odds rows, CANCEL / BUY); crates hidden for players where paid random items are restricted (PolicyService) | one tap (no confirm) for boosts · odds on the card itself |
| **D37** | The gift picker | **The live GiftPicker** (players in this server + username search; offline → their gift inbox) in your frame's look | friends only · usernames only |
| **D38** | The Legendary shine | **On the orange cards** (the Featured panel + the coin packs), staggered 0.12 s, your 11-08 rule by colour | the Featured + the Best Value cards only · off |
| **D39** | After a gem purchase | **A toast "+1 … added to your Inventory"** with OPEN (crates → the crate opening) / USE (boosts) | toast only · nothing |
| **D40** | Not enough gems | **Shake + "Need N more gems" + the page scrolls to GEM PACKS** | a small gem-pack pop-up · disable the price (against your 11-04 rule) |
| **D41** | Gifting to someone who owns it | **Their row reads OWNED and can't be picked** (the server already refuses) | allow it and refund gems |
| **D42** | Phones and tablets | **Your D12 row**, extended to five sections | a vertical page with one sideways row per section |
| **D43** | Gamepad sections | **RB / LB jump sections**; ▼ from the last row scrolls; the page follows the ring | the D-pad only |
| **D44** | The "+" buttons | **Each points at its own row**: gems → GEM PACKS, coins → COIN PACKS | both to GEM PACKS (today) |
| **D45** | Coin packs | **Robux products, as your frame** (coins = gems × 10 at the same prices) | a gems → coins exchange |
| **D46** | Prices | **Yours to set**; the frame's: gem packs and coin packs R$ 99 / 219 / 479 / 899 / 1,799 (bonuses +8 / +24 / +43 / +65 %), crates 300 / 600 gems, rerolls ×5 for 250 gems | a different ladder |
| **D47** | Card colours | **By rarity** (your new item design), five pairs from `WeaponsFinalModel.Colors` | by column (today) |
| **D48** | The NEW tag | **A deal you haven't seen before** (its first day in your rotation); EPIC / LEGENDARY stay for those tiers | new skins for 7 days (as bundles) · no NEW |
| **D49** | Street Paint and Koi crates | **Not in the Shop for now** (your frame shows Neon Arcade + Cosmic Vault); Missions keep giving Koi crates | add them (150 / 500 gems) |

## 9. Files

| Path | What |
|---|---|
| `source/CODEMAP.md` | the read-only code map (11-11 07:00 autosave; Shop modules = their 11-05 checksums) |
| `source/motion_reference.mov`, `source/frames/` | the Mamba recording and its measured sheets (from the 11-04 Shop plan) |
| `source/figma/` | the raw exports (`tmp_bg.png`, `tmp_featured.png`, `tmp_cards.png`, `tmp_piles.png`), `finalshop_11-11_full.png` (the frame as rendered by Figma), `review_cards_piles.jpg` |
| `preview/shopv2.js`, `shopv2.css` | the engine: `SH.build` (BOARD 1920 × 2160 + `touchGeom`), `buildCard` (plate / face / item / tag / price / gift / count splat), `buildFeatured`, the scroll (M13), reveal (M14), gift (M15), gem spend (M16), not enough (M17), pop-ups and toasts, the shine; switches `SH.INK`, `SH.TEX`, `SH.SPLATS`, `SH.SHINE`, `SH.REVEAL`, `SH.GIFT` |
| `preview/demos.js` | tour, buy, gift, console, phone, scaling + stills |
| `preview/art/` | `bg_fixed.jpg`, `featured_base.png`, `plate_*.png` / `face_*.png` (Epic, Rare, Uncommon, Legendary, RareWide, LegendaryWide), `gift.png`, `items/` (skins, crates, reroll, Koi skins, piles), `ink/`, `tex/`, icons |
| `kit/`, `tools/` | the preview kit + Swift tools; `tools/render_videos.sh` re-renders every video |
| `videos/` | the seven videos + posters |
| `page/index.html`, `page/stills/` | the plan page |
| **Ports** | 9393 (videos) / 9394 (stills, page checks) |
