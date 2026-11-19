# Inventory in Roblox: look, motion and scaling plan

**Status: BUILT + LIVE in WIP (2026-11-05).** `StarterGui.UI.InventoryScreen` shows the `Final` look (Look = "Final").
- Build record: `build/lead/CHANGES.md` (plus each session's `build/*/CHANGES.md`, contract `build/CONTRACT.md`).
- Rollback: `build/lead/rollback.lua` brings back the Lobby Minimal Inventory, with no code change.
- Tests: Inventory 350 / 0, Lobby 951 / 0, Crates 165 / 0.
- **Live playtest PASSED 2026-11-05** (PC; gamepad and touch emulated), after two fixes it found: B / Backspace now play
  the M13 fold, and the pad's x1 focus holds after a stack runs out. Captures: `build/captures/`.
- 2026-11-05, the user's "Yes, move it": the pop-up's xN now sits under its picture. The count moved 13 px down and
  each picture is sized to end above it (the Koi keeps its size); see CHANGES.md. Inventory specs: 351 / 0.

2026-11-04 · plan only (the text below is the plan as approved, before the build). Before the plan, your Figma frame **FInalInventory** got the
Missions texturing (§5c, §5d): green Map Voting splats round the crate grid, one on the crate pop-up's border, the bold
halftone on your "Selected" card and on the turned x1 / x5 / x10 states.
**2026-11-04, later: all ★ picks of §8 are applied** to your Figma frame, the preview and every video (see "★ picks
applied" below). The grid now holds the game's own seven items, and the pop-up shows your Koi Crate at x7.

**Plan page:** https://claude.ai/artifact/QW8thPeq64EQuzPtTSuN6C (private; the videos and stills are published with it).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- **FInalInventory** `1606:1144` (your layer name), the design this plan reads, at (−6587, 11300). It is a 1920 × 1080
  group with no Screen Mask; its board is the `Base Color` rect `1606:1145` (#FF5C5C) + Pattern. It is the copy that showed
  up as a second "FinalShop" during the Shop round, which you have since turned into the Inventory:
  - **10 crate cards** in two rows of five (`Group 539` / `Group 540`). Each is a plate (`Rectangle 10894`) and a face
    (`Rectangle 10895`) in one of your five colours, a Shade, the Koi Crate picture, "Koi Crate" / "Weapon Skin Crate" and
    your green "x1" splat on the top-left corner. The last card is named **Selected** `1620:1606`.
  - **CrateOpening** `1633:1803`, the pop-up a player sees when they want to open a crate (the image you attached): the
    dark Box, your red X splat, "Koi Crate", the crate, "x1", **CONTENTS** (with your SelectedBuy: turned 2°, halftone, a
    blue splat) and **x1 / x5 / x10** (each with a BuySelected: turned, a green splat on its left end; x1 shows it).
  - BACK ("Mechanic's Shack"), the coin and gem bars, and Roblox's top bar.
- Untouched: the earlier Inventory designs `Mamba Inventory` `1462:181`, your split copy `1481:819`, and the live Figma
  Inventory `797:159` (v2, 10-14).

**What you asked (2026-11-04):** "Use the Skill you created for the Settings Plan to create me a Detailed Plan for the
Inventory including Videos to access the file its labeled as 'FinalInventory' 1. Make sure to include Animations, Tweens
and Effects 2. Before creating the plan make sure to use the textures you used for the 'Missions' before creating the Plan
3. If im missing anything else that you included for the 'Missions' & 'Settings' please do it for the Inventory Plan.
Also include this to the plan when a player wants to open a crate frame" (with a screenshot of the CrateOpening pop-up).

**Motion reference:** no new recording came with this ask. The Inventory is the same Mamba menu family as Settings,
Missions and Shop, so this plan reuses your Mamba recording (`source/motion_reference.mov`) and its measured card stagger
(`source/frames/rank_cards_4.8-5.8s.jpg`) and open (`open_*.jpg`), exactly as Missions and Shop did.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your Figma shapes, colours and pictures and
FredokaOne, the font Fredoka becomes in Roblox):

| Video | What it shows |
|---|---|
| `tour.mp4` (13.2 s) | Lobby → INVENTORY tab → your SPAWN wipe → the items drop in → hover a few → click the Koi Crate → its pop-up grows out of it → hover CONTENTS / x1 / x5 / x7 (your SelectedBuy) → X closes it back into the crate → BACK |
| `tour_halfspeed.mp4` (26.4 s) | The same tour at half speed, to study the motion |
| `popup.mp4` (17.0 s) | Only what you can open: 3 Neon Arcade Crates → x1 x3 · CONTENTS (that crate's odds) and back · a consumable, 5 Coin Boosts → its description + x1 x5 · a 6th arrives from a weekly quest → x6 pops up · 12 Cosmic Vault Crates → x1 x5 x10 · Backspace closes the pop-up first |
| `open.mp4` (21.1 s) | Open ×5 of your 7 Koi Crates (splat, spinner) → **today's crate frame** (spliced from your Lobby Minimal round, unchanged) → Done → back on the pop-up at x2 (the row closes up to x1 x2) with the +2,500 refund (coins 133,711 → 136,211, the frame's own numbers) → your last Street Paint Crate → none left: the card leaves and the consumables slide back → BACK |
| `console.mp4` (13.4 s) | TV safe area (92 %), A on INVENTORY, the focus ring through the grid (▶ ▶ ▼ ▲), A opens the Koi Crate's pop-up with the ring on x1, X = CONTENTS, B closes the pop-up, B closes the screen |
| `phone.mp4` (15.0 s) | The phone touch layout: tap INVENTORY, the row that scrolls sideways (the consumables come after the crates), tap the Koi Crate, the bigger pop-up, CONTENTS, X, BACK |
| `scaling.mp4` (15.2 s) | The same screen and its pop-up on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The videos show the ★ choices of §8, applied. The counts are a demo
profile (x12, x7, x3, x1, x2, x5, x1), because the count is a live value. The first round's videos (ten Koi Crate cards, your
frame as it was) are kept in `videos/v1_before_picks/`.

## ★ picks applied (2026-11-04, the user: "Build with recommended picks within the plan first then show me what the plan looks like in claude")

All 33 ★ of §8 are now the plan. What changed:

**Figma, FInalInventory `1606:1144`** (edited in place; your layer names kept; the group is still exactly 1920 × 1080):
- **D2 / D3: one card per item type, crates by value, then consumables.** The first seven cards are now Cosmic Vault Crate,
  Koi Crate, Neon Arcade Crate, Street Paint Crate, 2× XP Boost, 2× Coin Boost and Quest Reroll. Each picture is the game's own
  icon (the three crate renders and three consumable icons the game already uploads; the Koi keeps your picture), uploaded
  onto each card's `Item` rect. Cards 8–10 (`Group 536`, `Group 537`, `Selected` in Group 540) are **hidden, not deleted**:
  today there are only seven item types.
- **D4: each item in one of your five colours.** Cosmic Vault purple, Koi orange, Neon Arcade green, Street Paint grey, the
  three consumables blue (the plate and face fills of each card).
- **Subtitles:** crates keep "Weapon Skin Crate"; the consumables read "Doubles XP for 30 min", "Doubles coins for 30 min",
  "Swaps a weekly quest". Every name and subtitle stays centred on its card.
- **D5: counts.** x12, x7, x3, x1, x2, x5, x1 (the demo profile), centred on your green splats. The coin and gem bars stay
  999,999, the widest value.
- **D27: your Selected look is on the Koi Crate**, the crate whose pop-up is open: a `Card Texture` `1643:38` on its face. The
  original one stays inside the hidden tenth card.
- **The pop-up (D7, D8):** the Koi Crate's count is **x7**, so the amounts are **x1 x5 x7**: the third button reads x7 (and
  its hidden BuySelected too). **x1 rests plain**: its flat `Buy` is shown and its `BuySelected` hidden, kept in the file as the
  hover / click state. The hidden plain x1's "X1" now reads "x1".
- **New hidden states** (as Missions' CLAIMED / SURE?):
  - `Description (consumable state)` `1643:43` in CrateOpening, on CONTENTS' spot: a dark #2E2E2E panel reading "Doubles
    coins / 30 min each use" (D3: a consumable's pop-up shows its description where CONTENTS is);
  - `Empty (state)` `1643:49` over the grid: "No crates yet", "They'll be in the Shop when it opens" and a green SHOP button (D13).
- **D31: the bottom-right corner splat follows the grid**: `Splat Bottom Right` in Splats Behind moved to (820, 913), behind the
  last card (Quest Reroll). The other two already sat on the new corner cards.
- **Not drawn, yours to design:** the contents list (D10), the consumables' own card art (D3) and the crate frame's final look (D30).

**Preview and videos:** the same seven items, colours and counts; the pop-up per item (crates: CONTENTS with **that crate's**
odds: Neon Arcade 45 / 28 / 15 / 8 / 4, Street Paint 52 / 27 / 13 / 6 / 2, Cosmic Vault and Koi 35 / 30 / 18 / 11 / 6;
consumables: their description and USE amounts); the corner splats follow the cards; the phone row is as long as your items.
All seven videos were re-rendered: the tour opens the Koi Crate, the pop-up video walks Neon Arcade (x3), a Coin Boost (a 6th
arrives from a weekly quest and x6 pops up) and Cosmic Vault (x12), and the open video ends with your last Street Paint Crate
leaving and the consumables sliding back.

**Kept from before the picks:** `videos/v1_before_picks/` (the first round's seven videos and posters) and
`page/stills_before_picks/`. The before / after picture is `page/stills/figma_picks.jpg`.

---

## 1. What the reference recording does (measured frame by frame)

Mamba menu, 2936 × 1834 at 60 fps, 11.25 s (the same recording as FinalSettings, Missions and Shop).

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards (Settings → Rank, 4.87 s) | The old screen's content goes in 1–2 frames; the background colour switches in the same frame | ≈ 33 ms |
| | The cards fade in one by one, with a small rise | 33–66 ms apart, ≈ 150 ms each |
| | The list rows come in top to bottom | ≈ 33 ms apart, ≈ 130 ms each; all in by ≈ 0.45 s |
| Settings opens | Tabs slide in; the panel fades up; the rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | It grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close the menu (5.37 s) | The menu fades out | ≈ 100–150 ms |

It never uses bounces on whole panels, loops or idle motion. **Pace rule:** every control tween ≤ 300 ms; the whole open
≈ 0.6 s after the SPAWN wipe; the crate pop-up is in by ≈ 0.45 s. Ink runs at its own quarter speed (§5a).

## 2. Your earlier picks this plan keeps

- **10-13:** opening a menu plays the SPAWN splat wipe (`UiScreens.OpenWipe`; `OpenWipe = true` is pinned for the
  Inventory in the specs); closing has no wipe. Since 10-30 the *minimal* inventory skips it (Lobby Minimal D2,
  `UiScreens.showsMinimal`, a rule for the temporary minimal frames). This is a final-look menu like FinalSettings, Missions
  and Shop, so the wipe plays for it; the minimal frame keeps its own rule as the rollback.
- **10-14 (Inventory v2):** crates open **x1 / x5 / x10**, and with fewer than 10 owned **the last button is your max**
  (today's `InventoryModel.useCounts`). The party bar stays on stand-by (not in this frame).
- **10-12 (skin crates):** crates open only in the lobby; all crates in one opening open together; no Mythic yet; no
  pity; a duplicate refunds half the crate's value (Koi +2,500); the room sees the 3D show on the lobby plate.
- **10-29 / 10-30 (Lobby Minimal, the crate frame's C picks):** after an opening the opener sees the plain 2-D **crate
  frame** (a 1 s build-up, the cards turn lowest rarity first, a summary with **Open ×N** again and **Done**); no wipe away
  and back, no automatic return, no walking while the results show; the plate show for everyone else is unchanged. This
  plan keeps that frame exactly as it is (D11, D30) and starts after it, on Done.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **11-02 (FinalSettings) → 11-03 / 11-04 (Missions) → 11-04 (Shop), "the same texturing":**
  - ink splats (`InkFx`) at **Size 0.6**, ink at TimeScale 4 while controls stay fast;
  - only the **bold halftone**, on what is selected; **no panel halftone** (you removed it from Missions' Reward Panel on
    11-04, D25), no stripes, no grunge;
  - the green Map Voting **corner splats** framing the cards, and one **on the panel's border**;
  - **no gooey / animated border** (tried and undone on Settings).
- **11-04 (Missions, newest): a button's splat lands at its left end, only when it's clicked, in the button's own
  colour.** Hover and pad focus only grow a button and light its glow. The Shop plan (earlier the same day) still put the
  splat on hover; this plan uses the newer rule (D7, D26).
- **11-04 (Missions): hide what can't be used yet, and pop it in when it can be** (the M11 pattern). Today's code already
  hides x5 / x10 until you own enough; here a new amount pops up (M12, D8).
- **11-04 (Shop D7):** SelectedBuy (turned 2°, its halftone) is the hover / pad-focus look, now without its splat (above).
- **11-04 (Shop D11):** the "+" buttons point at CURRENCY PACKS in the Shop once it exists; until then "Soon!".
- **11-02 (LobbyHUDNewPolished):** the lobby tab bar (INVENTORY with its red badge "2" in the capture), the coin and gem bars.
- **No reversals of your picks.** The one change to something live is that the INVENTORY tab opens this screen instead of
  the minimal inventory (D1); the minimal frame stays as the rollback.

## 3. How it will look in Roblox

The look is your Figma frame, drawn the way the importer draws it:
- **Text:** FredokaOne. Roblox's TextSize is **1.155 × the Figma size**.
- **Cards:** the plate and the face are two white pictures of your notched shapes (the cut top-right and bottom-left
  corners), tinted with ImageColor3, so one pair serves all five colours. The Shade is a #151515 copy of the face with a
  UIGradient (transparent at the top, solid from 87 % down, your stops). The face keeps its drop shadow (0, 2, r 6, 35 %)
  baked into the picture.
- **The pop-up's Box:** one picture (your notched panel with its 35 % shadow). **Buttons:** your rough-edged CONTENTS
  (159 × 50) and amount (75 × 50) shapes as white pictures tinted blue #5AB2FF / green #49F365, each with its 0, 4, r 6 shadow.
- **SelectedBuy:** the same button with **Rotation = −2** (Roblox turns clockwise for plus values; Figma's +2° is
  anticlockwise). Its halftone is its own white picture, already cut to the button's right end, at ImageTransparency 0.75
  (25 %), faded in with the turn. The splat is an ImageLabel child of the button, hidden until a click.
- **The Selected look on a card:** the same idea, one white halftone picture cut to the face's top-right corner (cut
  corner included), shared by every card.
- **Splats:** ImageLabels reusing MapVotingScreen's splat image with ImageColor3: green counts and corners, your red X
  #F34949, and each button's own colour when it's clicked.
- **Roblox's top bar** is drawn by Roblox; the board keeps its top-left 240 × 64 px clear.

**Screen tree** (the template is a third look inside today's `InventoryScreen`, beside `Screen` (v2) and `Minimal`):

```
InventoryScreen (ScreenGui, Menu layer DisplayOrder 42 as today, IgnoreGuiInset, ScreenInsets = DeviceSafeInsets)
├ Minimal / Screen         today's looks, kept as the rollbacks
└ Final
  ├ Background             Base Color #FF5C5C + Pattern, fills the whole screen (also outside the board on 21:9 / 4:3)
  └ Board                  1920 × 1080, centred, scaled (§6), AnchorPoint 0.5, 0.5
    ├ SplatsBehind         three corner splats, placed from the grid's corner cards (§5d, D31)
    ├ Grid                 (ScrollingFrame past 10 stacks) Card × N: Plate, Face, Shade, SelectedTexture, Crate, Name,
    │                      Subtitle, Count (Splat + Label)
    ├ Left (pinned left)   Back
    ├ Right (pinned right) Coins, Gems (icon, holder, number, +, +N)
    ├ Popup                Flash (2 ink pictures), Box, BorderSplat, Close (X splat + X), Title, Art, Owned,
    │                      List (5 rows: bar, tier, skins · owned, track + fill, %), Contents, Open1, Open2, Open3
    │                      (each: Art, SelectedTexture, Splat, Label, Spinner)
    ├ FlyLayer             ink droplets
    └ FocusRing            gamepad only
```

**Copy fixes for the build** (your frame keeps its placeholder copy; the videos show it as you made it):

| In your frame | Becomes | Why |
|---|---|---|
| "Koi Crate" on all ten cards | One card per item type you own, each with its own name and picture: today 4 crates (Street Paint, Neon Arcade, Cosmic Vault, Koi) + 3 consumables (2× XP Boost, 2× Coin Boost, Quest Reroll) | That's at most 7 cards today; 10 is your grid's size (D2, D3) |
| "Weapon Skin Crate" | Stays on the crates; consumables get their own line ("30 min boost", "Swap a quest") | A new copy field; today's meta line says "12 skins" |
| "x1" on every card | Each stack's count ("x12" on the crate the videos open) | Live |
| The five card colours | Each item's own colour from your five (★ D4) | Crates have no tier or card colour today |
| 999,999 / 999,999 | Your coins / gems (143,879 / 0 in the videos, as the lobby) | Live counters (gems are a 0 placeholder until the Shop's gems exist) |
| "Koi Crate" / "x1" in the pop-up | The clicked item's name and count | Live |
| The crate picture (your Koi art) | Each crate's own icon (today's `CrateIcons`: Koi = your art, the other three are preview renders) | ✅ already uploaded |
| "X1" in the hidden plain x1 | "x1", like the rest | Your BuySelected says "x1" |

## 4. The screen, element by element

✅ live today · 🆕 small client work · 🔧 needs a new system (read-only code map of the newest local copies: the
2026-11-03 client dump in `reference/mobile_gameplay/live/src/`, byte-identical for these modules to the 10-29 / 10-30
Lobby Minimal pushes; Studio was not connected)

| Element | Game field / system | Default / range | Status |
|---|---|---|---|
| INVENTORY tab → this screen | Hotbar tab 2 → `actions.Open("Inventory")` → LobbyFlow id `Inventory` → ScreenGui `InventoryScreen`; the dispatcher `InventoryScreen.designOf` binds Min (LobbyStyle "Minimal"), else V2, else V1 | — | ✅ route; 🆕 a third look + binder (§7) |
| Opening wipe | ScreenPolicy `OpenWipe = true` (pinned in specs); `UiScreens.showsMinimal` skips it for minimal frames | Hold 0.35 s | 🆕 plays for this look (D1, §2) |
| DisplayOrder | Menu 40 + Order 2 = **42** (exclusive, FreeCursor, Modal); Menu 38–45 all taken | — | ✅ keep |
| INVENTORY badge | `Flow.badge` = unopened crates + 1 per NEW consumable; `setBadge` hides it at 0, "9+" above 9 | 0.. | ✅ (D21) |
| The grid | Min: 3 columns of 360 × 328 (6 visible, scrolls); V2: 6 × 2 slots + empty wells; one card per owned type | ≤ 4 crate types + 3 consumables | 🆕 your 2 × 5 grid, scrolling past 10 (D14) |
| Card order | Owned crates first (NEW first, then by Value: Cosmic Vault 6,000, Koi 5,000, Neon Arcade 3,000, Street Paint 1,500), then consumables with a count or a running boost | — | ✅ (D2) |
| Card colour | Crates have no tier; `CrateConfig.Accent / Accent2`, `InventoryModel.Looks` | — | 🆕 a `CardColor` field (D4) |
| Name + subtitle | `DisplayName` / `ShortName`; the meta line reads "12 skins" | — | 🆕 the subtitle copy |
| Crate picture | `InventoryModel.CrateIcons` (4 uploaded ids) | — | ✅ |
| Count "xN" | Min "×N" with a 0.4 s tick; V2 "xN" | 1–999 per type | ✅ data; 🆕 your splat badge (D5) |
| Card → pop-up | Min has none (a right-hand panel); the parked V2 has one (grows from the slot over a dim, ✖ closes) | — | 🆕 from V2's `OpenCard` (D6) |
| Pop-up title / picture / owned | `item.Name`, `CrateIcons`, "×N" | — | ✅ |
| CONTENTS | Min: YOUR ODDS rows (dot, tier, N skins, %) and "See all 12 skins" (gun viewport, skin, gun, own %, OWNED); data = `CrateConfig` + `OwnedSkins` (from `Inventory.Items[].SkinId`) | Koi: Legendary 6 % (2 skins, 3 % each), Epic 11 % (1), Rare 18 % (2), Uncommon 30 % (3), Common 35 % (4) | ✅ data; 🆕 the view (D9, D10) |
| x1 / x5 / x10 | `InventoryModel.useCounts`: 1 → [1], 3 → [1, 3], 5 → [1, 5], 7 → [1, 5, 7], 10 or more → [1, 5, 10]; never a locked x10; all disabled while Busy | 1–10 per request | ✅ (D8) |
| Opening | `RequestOpenCrate { CrateId, Count }` (rate limit: burst 2, 0.67 / s); one `GrantCopiesAsync` write; `CrateShow` at now + **MenuLead 1.6 s**, then `CrateResult` | lobby only, ≤ 10 per request, 999 owned per type | ✅ |
| Spinner / refusals | The pressed button's spinner (4 s timeout); the client refuses Busy / NotInLobby / NotEnough itself | — | ✅ (E11, E5) |
| The hand-off | `CrateHandoff = "Auto"` → Frame: `CrateOpenScreen` (DisplayOrder 38) over the blurred lobby; `Done` brings the Inventory back with no wipe; the opener's plate show resumes part-way | ×1 summary at 1.54 s, ×5 2.58 s, ×10 2.98 s | ✅ (D11) |
| Back on the pop-up after Done | Min re-selects the crate in its right-hand panel | — | 🆕 re-open the pop-up on that crate (D11) |
| A stack runs out | — | — | 🆕 the card leaves, the rest slide back (D12) |
| X close | Min: the shell Back; V2: ✖ | — | 🆕 your red X |
| BACK / B / Backspace | `InputRouting` Back (CAS 3050) → `CloseCard` first (crate frame, skin list, quest picker), then `LobbyController:Back()`; Esc is never bound | — | ✅ (keep "the card first", D17, D23) |
| Coins | `Inventory.Coins` / `Currency`; held during an opening; refunds tick in on return | 0–1e9 | ✅ |
| Gems | `view.Gems` is always 0: no profile field | — | 🔧 (the Shop plan's D4, profile v13) |
| "+" buttons | None in the Inventory; the lobby's "+" shakes and says "Soon!" | — | 🆕 "Soon!" until the Shop exists, then the Shop at CURRENCY PACKS (Shop D11) |
| Consumables | Today on tab 2: 2× XP Boost, 2× Coin Boost (30 min per use, capped at 10 h, real time), Quest Reroll (`RequestUseItem`) | — | ✅ data; 🆕 their cards (D3) |
| Crate sources | Only the admin `crate` command gives crates | — | 🔧 (the Shop plan: gems buy crates, D5) |
| Gamepad / touch | Modal SelectionGroup, NextSelection links, the lime K6 ring (MinimalKit v5's SelectionImageObject fix); phone mode under 500 pt (1097 × 507 design), 56 px taps, text ≥ 17 px | — | 🆕 the new graph and layouts (§6) |
| Rarity colours | Min and the crate frame use `ItemRarity` (Legendary gold); V2 and the plate show use `Rarity.lua` (Legendary coral) | — | 🆕 the list uses your five (D20) |
| Specs to keep green | 25 screens, unique DisplayOrders, DesignWidth / Height, `OpenWipe = true`, the free cursor, `Inventory → InventoryScreen`; Inventory 192 / 0, Crates 165 / 0; RequestSchemas 14 → 15 only if a remote is added (none is) | — | must stay green |

## 5. Motion: every tween

Pace: every control ≤ 300 ms; cards 35 ms apart; the open is done by ≈ 0.6 s after the wipe; the pop-up by ≈ 0.45 s.
Times are from the start of the moment; "+0.10" is a delay.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | the cards, row by row, left to right | +0.10 + 0.035·i: Y −14 → 0, 0.15 Cubic Out; fade 0.15 Quad Out (the last card is in at ≈ 0.57 s) |
| | | each count splat | +0.08 after its card: lands like a stamp (UIScale 1.6 → 0.96 → 1 at the ink's pace, I2) |
| | | its "xN" | +0.10 after its card: UIScale 0.6 → 1, 0.18 Back Out + fade 0.10 |
| | | coins, gems | +0.10 / +0.15: Y −18 → 0, 0.16 Cubic Out + fade |
| | | BACK | +0.30: X −46 → 0, 0.15 Cubic Out + fade |
| | | corner splats, Roblox's top bar | still: they arrive with the background |
| **M2** | **Hover / pad focus on a crate** | the card | UIScale 1 → 1.04, 0.10 Quad Out; its shadow deepens (0, 8, r 12, 50 %) |
| | | the crate picture | Y 0 → −8, 0.12 Cubic Out |
| | | your Selected look | the halftone fades in (ImageTransparency 1 → 0.75), 0.10 Quad Out |
| | | leave | everything back, 0.10 Quad Out. No ink |
| **M3** | **Press** (every button) | the button | UIScale 1 → 0.94, 0.06 Quad In; back 0.14 Back Out (cards 0.96) |
| | | its splat | lands at its **left end** in the **button's own colour**, holds 0.35 s, dries 0.20 Quad In (I3) |
| **M4** | **Touch** | — | no hover; the press starts on touch-down; a tap on a crate opens its pop-up; a tap outside the pop-up closes it (D32) |
| **M5** | **A crate is clicked: its pop-up** (★ D6) | the card | M3 (0.96) and it keeps the Selected look while its pop-up is open |
| | | the pop-up | from the card's centre to its place, UIScale 0.4 → 1: **0.24 Cubic Out**; fade-in 0.10 Quad Out (no bounce: it's a whole panel) |
| | | title, owned count | +0.10 / +0.16: Y −10 → 0, 0.15 Cubic Out + fade |
| | | the crate | +0.13: UIScale 0.9 → 1, 0.20 Back Out + fade 0.12 |
| | | the buttons you can use | +0.20 + 0.035·j: UIScale 0.8 → 1, 0.18 Back Out + fade 0.12 |
| | | the ink under it | +0.02: lands on two splats in the crate's colours (I1); +0.12: the X stamps in (I5) |
| **M6** | **Select a pop-up button** (hover / pad focus) = your SelectedBuy | the button | Rotation 0 → −2 (Figma +2°), 0.14 Back Out; the halftone fades in 0.10; UIScale +5 %, 0.10 Quad Out; leave 0.10 Quad Out. No ink: its splat waits for a click |
| **M7** | **CONTENTS** (★ D9, a toggle) | CONTENTS | M3 + its blue splat (I3); it stays selected (turned, textured) while the list shows |
| | | the crate + count | fade out 0.08 Linear |
| | | the 5 rows | +0.06 + 0.035·j: Y −14 → 0, 0.15 Cubic Out + fade; each bar fills (Size.X 0 → its share) 0.30 Cubic Out at +0.14 + 0.035·j |
| | | again | the rows fade 0.08 Linear; the crate comes back at +0.06 (fade 0.12, UIScale 0.9 → 1, 0.20 Back Out) |
| **M8** | **Close the pop-up** (X, B, Backspace, a tap outside) | the X | M3 squash and its red splat lands again (Stamp + 6 drops, I5) |
| | | the pop-up | +0.06: back to the card's centre, UIScale 1 → 0.4 + fade, **0.18 Cubic In**; its ink dries 0.20 |
| | | the card | its Selected look fades 0.10 (unless the pointer is on it) |
| **M9** | **Open ×N** | the button | M3 + its green splat lands with **10 drops** and holds through the hand-off (I6) |
| | | today's spinner | +0.06: the label fades, a ring spins (0.12 Quad Out) |
| | | the hand-off | at `CrateResult` Ok (≈ 0.1–0.3 s): the Inventory fades (0.20 Cubic In, UIScale 0.985; background 0.22), then **today's crate frame** opens over the blurred lobby (its own motion, unchanged, D11 / D30) |
| | | refused | (Busy, NotEnough, NotInLobby) ±7 px shake, 3 swings, 0.25 s, a grey flick + today's message line (E5) |
| **M10** | **Back from the crate frame** (Done) | the screen | no wipe (as today): fade-in 0.20 Quad Out, UIScale 0.985 → 1, 0.22 Cubic Out, **with the pop-up still on that crate** (★ D11) |
| | | the counts | +0.25: on the pop-up and the card, the old number slides up and out, the new one in (0.18 Cubic Out); the card's splat bumps ×1.15 (0.20) |
| | | the buttons | re-lay by M12's rules (x1 x5 x7 → x1 x2 when 2 are left: x5's label rolls to x2, x7 shrinks out, the row re-centres) |
| | | a refund | the coins count up (0.60 Cubic Out), "+2,500" rises 22 px over 0.9 s, the icon bumps ×1.18 twice, a gold dot (I9) |
| **M11** | **A stack runs out** (★ D12) | the pop-up | +0.75: closes into the card (M8, without the X's ink) |
| | | the card | +0.98: UIScale 1 → 0.85 + fade, 0.18 Cubic In; its splat dries (×0.85 + fade, 0.30 Quad In, I8) |
| | | the cards after it | +0.12: each slides one place back, 0.22 Cubic Out, 30 ms apart (the first of a row moves up to the end of the row above) |
| | | corner splats | follow the grid's new corner cards, 0.22 Cubic Out (D31) |
| **M12** | **Crates arrive** (a reward, a purchase) and **the buttons re-lay** | the count | rolls up (0.18 Cubic Out), the splat bumps, a green dot (I7) |
| | | an open pop-up | a label that changes rolls (x10 → x7, 0.18 Cubic Out); a button you can no longer use shrinks out (UIScale 0.6 + fade, 0.16 Cubic In); the row slides to its new centre (0.22 Cubic Out); a new one **pops up** at +0.16: UIScale 0 → 1, **0.28 Back Out** + fade 0.12 (Missions' M11 pattern) |
| **M13** | **Close the screen** (BACK, B, Backspace) | the cards | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | everything | then fade + UIScale 1 → 0.985, 0.20 Cubic In; the background 0.22; the ink dries with it (≈ 0.45 s in all) |
| **M14** | **Scroll** (phone; any device past 10 stacks) | the grid | momentum ease, 0.45–0.75 Cubic Out; soft ends (E8); a thin bar under the row |
| **M15** | **Focus ring** (gamepad) | the ring | glides 0.12 s Cubic Out; the focused crate wears M2, a focused pop-up button M6 |

**The pop-up's buttons** keep your spots and gaps: CONTENTS, then the amounts, **64 px** after CONTENTS and **24 px**
between amounts, the row centred where you centred it (board x 960). With all four it is exactly your frame; with fewer
the row re-centres.

**Roblox shape:** one `InventoryMotion` module holds this table as data, copying `SettingsMotion` / `MissionsMotion` /
`ShopMotion` (`T.<Moment>.<Part> = Spec{Time, Style, Dir, Delay, Stagger, From, To, Peak}` plus `tween` / `at` / `bump`).
Cards and the pop-up fade with the same `fadeTree` helper (each descendant's transparency, no CanvasGroups, so text stays
crisp). The pop-up's grow reads the card's `AbsolutePosition` / `AbsoluteSize` at the moment of the click.

```lua
-- InventoryMotion.T.Popup.Grow  = { Time = 0.24, Style = "Cubic", Dir = "Out", From = 0.4 }   -- UIScale + Position from the card
-- InventoryMotion.T.Select.Turn = { Time = 0.14, Style = "Back",  Dir = "Out", To = -2 }      -- Rotation of the button Frame
-- InventoryMotion.T.Open.Cards  = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.10, Stagger = 0.035, From = -14 }
local function tween(obj, spec, goal, delay)
	local info = TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

### 5a. Ink splat effects (as Settings, Missions and Shop: `InkFx`, Size 0.6, ink at TimeScale 4)

The game's `Client.UI.InkSplat` language through the same Press / Land / Spray / Flick / Dot / Close calls. A button's
own colour on a click (your 11-04 rule): CONTENTS #5AB2FF, the amounts #49F365, BACK #FF3D5E, the X #F34949, "+" gold / blue.

| # | When | The splat | Kit |
|---|---|---|---|
| I1 | The pop-up opens | Two splats land under the Box (the crate's plate colour, then its face colour 0.05 s later at the ink's pace), 1.36 × 1.48 the Box (1 + 0.6 × Size, 1 + 0.8 × Size), so their lobes peek out of its edges; they hold 0.25 and fade 0.40 | `OpenFlash` (Panel) |
| I2 | The screen opens | Your green count splats stamp in as their cards land (no droplets) | Land (Stamp) |
| I3 | Any press | **The button's splat lands at its left end, in its own colour** (your drawn spots on CONTENTS and the amounts; 1.43 × the height, 7.5 % in, 9° on BACK), 6 droplets of the same colour; it holds 0.35 s and dries 0.20. "+" squares wear theirs centred | Land (Stamp) / Dry |
| I4 | Hover, pad focus | **No ink** (your 11-04 rule) | — |
| I5 | The X | Its red splat stamps in on open; on a click it lands again with 6 red droplets | Land (Stamp) |
| I6 | Open ×N | The amount's green splat lands with 10 droplets and holds through the hand-off | Land (Stamp) |
| I7 | Crates arrive | A green dot behind the count, 3 droplets | `Dot` |
| I8 | A stack runs out | Its count splat dries (×0.85 + fade, 0.30 Quad In) | Dry |
| I9 | A refund lands | A gold dot behind the coin icon, 3 droplets | `Dot` |
| I10 | Close, hand-off | The ink fades and dries with the screen | `Close` / Dry |

Droplets follow the kit's budget: 10 on High, 6 on Medium, none on Low.

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (kept, 10-13) | opening from the lobby; not on the return from the crate frame (as today) | `UiScreens.OpenWipe`; M1 starts at `OnReveal` |
| E2 | **The turn** (your SelectedBuy) | the pop-up's buttons | `Rotation` tween on the button Frame |
| E3 | **Pop and squash** | counts, the crate, the buttons, every press | UIScale tweens (sine bump) |
| E4 | **The pop-up grows out of its crate** | card → pop-up, and back | Position + UIScale tweens from the card's AbsolutePosition |
| E5 | **Deny** | a refused opening | ±7 px shake + a grey flick + today's message line |
| E6 | **Number roll** | counts, the amounts' labels | two TextLabels in a clipping Frame, Position + TextTransparency |
| E7 | **Coin count-up, bump and "+N"** | refunds | today's HudPolished `SetCurrency` style |
| E8 | **Soft row ends** | phone (the row scrolls) | UIGradient transparency on the ScrollingFrame + a thin bar |
| E9 | **Focus ring** | gamepad | white 4 px ring + green glow, glides 0.12 s |
| E10 | **UI sounds** (D22) | hover, click, pop-up, CONTENTS, open, count, refund | UI bus, short cues |
| E11 | **Today's spinner** | the pressed amount while the server answers | the live binder's spinner, restyled white on the button |
| E12 | **Today's crate frame** | after every opening | `CrateOpenScreen`, unchanged (D11, D30) |

Left out on purpose: idle loops (no bobbing crates, no pulsing counts, no moving background), bounces on whole panels (the
pop-up grows with Cubic, not Back), drips, any border animation (your 11-02 "undo" on Settings), and a dim behind the pop-up
(your frame has none, D28).

### 5c. Textures on the frame (added 2026-11-04, the user: "use the textures you used for the 'Missions'")

Missions' final set, mapped onto the Inventory. The bold halftone (amz, ui-resources.com) is white on clear at 25 %. As on
Missions' open tabs and the Shop's selected prices, it sits on what is **selected**: the right end, top-aligned. Credits as
in `reference/final_settings/textures/SOURCES.md`; the site states no licence.

| Texture | Where | Size | Figma |
|---|---|---|---|
| Bold halftone, 25 % | The top-right corner of the selected card's face (Missions' open-tab look), the tile at 1 : 1 | 143 × 144.5 | `Card Texture` `1637:54` on your Selected card (hidden with it since the picks), and `1643:38` on the Koi Crate, whose pop-up is open (D27) |
| Bold halftone, 25 % | The right end of the **x1 / x5 / x10 BuySelected** states, as your CONTENTS SelectedBuy | 55.39 × 69.9 | `Buy Texture` `1637:57` (x1), `1637:60` (x5), `1637:63` (x10) |
| (yours) | CONTENTS's SelectedBuy already had it | 55.39 × 69.9 | `Buy Texture` `1633:1826` (unchanged) |
| — | The fine halftone in a panel corner | none: you removed it from Missions' Reward Panel (D25) | — |

No stripes, no grunge. In the game the halftones show with the selection: the crate you point at or whose pop-up is open
(D27), the button you point at (M6). `InventoryMotion.Textures = false` leaves them out.

### 5d. Corner splats and your splats (added 2026-11-04, as Missions / Shop §5d)

The white voter splat from Map Voting (`c0c1118a…`), tinted the settings green #49F365. Each is a group of a `Splat
Shape` alpha mask over an `Ink` rect, so recolouring means changing the Ink fill.

| Splat | Centre (board px) | Size | Turn | Layer (Figma) |
|---|---|---|---|---|
| Top right | 1700, 213 | 120 | 12° | `Splat Top Right` in `Splats Behind` `1637:47` (above Pattern, under everything else): behind the first row's last card |
| Bottom right | 820, 913 (was 1702, 913 before the picks) | 159 × 150 | 10° | `Splat Bottom Right` in `Splats Behind`: behind the last card's bottom-right corner (Quest Reroll since the picks; your Selected card's before, D31) |
| Bottom left | 262, 896 | 130 | −18° | `Splat Bottom Left` in `Splats Behind`: behind the second row's first card, clear of BACK |
| On the border | 664, 690 | 104 | −40° | `Splat Bottom Left` in `Splats On Border` `1637:51` (in CrateOpening, above the Box, under the text and buttons): on the pop-up's bottom-left corner |
| (yours) the counts | each card's top-left corner | 87.2 × 85.5 | 10.4° | the `Splat Bottom Right` group in every card, with its "x1": the grid's fourth corner already wears one |
| (yours) the X | the Box's top-right corner | 117.7 × 115.4 | 10.4° | in CrateOpening, Ink #F34949 |
| (yours) selected states | x1 / x5 / x10: 8.7 px left of the button, mid-height; CONTENTS: 5.3 px in, 62 % down | 81.3 × 79.7 / 60.3 × 57.2 | 32.5° / 31° | in each BuySelected / SelectedBuy (shown only on a click in the game, I3) |

All of it stays inside the 1920 × 1080 board, and the group is still exactly 1920 × 1080. In the game the three corner
splats follow the grid (D31): they keep these offsets from the corner cards, so with today's 4–7 cards they sit round the
cards you have and slide when a card leaves. `InventoryMotion.CornerSplats = false` removes them.

## 6. Scaling: PC, console, tablet and phone

The board is your frame at 1920 × 1080, AnchorPoint 0.5 / 0.5, scale = min(W / 1920, H / 1080). The background fills
the whole screen.

| Device | Layout | What changes |
|---|---|---|
| **PC 16:9** | the board at 100 % | nothing: your frame exactly (`page/stills/figma_vs_preview.jpg`; mean difference 2.9 / 255, the font) |
| **Ultrawide 21:9** (★ D16) | edge pins | the grid stays centred; BACK and Roblox's top bar stick to the left edge, the coins / gems to the top right |
| **Console / TV** | ×0.92 for the title-safe area | the focus ring; a B glyph on BACK |
| **Tablet** (touch, ≥ 500 pt tall) (★ D15) | your 2 × 5 grid at ×0.7 on a 1067 × 800 canvas | cards 189 × 235; names 15 px ≈ 14 pt, subtitles 14.6 px ≈ 14 pt; the pop-up ×1.1 (buttons 55 px ≈ 53 pt); no scroll for 10 |
| **Phone** (touch, < 500 pt tall; 844 × 390 pt) (★ D15) | one row that scrolls sideways, 1097 × 507 canvas shown ×1.75 | cards 243 × 302 (×0.9); names 20 px ≈ 15 pt, subtitles 18.2 px ≈ 14 pt; 1,587 px to scroll for 10 cards; the pop-up ×1.14, centred (buttons 57 px ≈ 44 pt; its list 18–23 px); BACK 176 × 58 |

The plain scaled board on a phone would leave the crate names at about 8.6 pt, so phones and tablets get touch layouts.

**Gamepad graph** (★ D17):
- On open the ring sits on the **first crate**.
- ◀ ▶ ▲ ▼ move through the grid (▶ at a row's end goes on to the next row); ▲ from the first row goes to the gem "+",
  ▼ from the last row to BACK.
- **A** opens the focused crate's pop-up and the ring moves to **x1** (your frame shows x1 selected).
- In the pop-up: ◀ ▶ between CONTENTS and the amounts you can use; **A** presses; **X** = CONTENTS (the toggle);
  **B** closes the pop-up and the ring goes back to its crate.
- **B** in the grid = BACK.
- Reuse the Settings / Missions / Shop console pattern (pad CAS priority 3101, Modal SelectionGroup,
  `LobbyController.Defaults`, MinimalKit v5's SelectionImageObject so Roblox's blue box never draws).

**Keyboard** (★ D23): the INVENTORY tab, Backspace closes the pop-up, then the screen; Enter presses the focused button.
No new key (Esc stays Roblox's).

**Touch:** no hover; a press starts on touch-down (M4); a tap on a crate opens its pop-up; a tap outside the pop-up closes
it (D32); the row scrolls with momentum (M14); the "+" tiles get invisible 44 pt touch areas.

## 7. Building it (when you say go)

1. **Import** FInalInventory `1606:1144` with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts`, taking the board
   from its `Base Color` rect (D24). The runtime template becomes a third look, **`Final`**, inside today's
   `UI.InventoryScreen` (beside `Screen` and `Minimal`), so the ScreenGui name, DisplayOrder 42, the LobbyFlow id, the
   badge and every spec stay. Base Color + Pattern become the Background.
2. **Dispatch:** `InventoryScreen.designOf` picks the Final look when the gui has a `Final` frame (a new Version attribute);
   `UiScreens.showsMinimal` returns false for it, so the SPAWN wipe plays. Setting the Version back is the rollback (the
   minimal inventory, as today).
3. **`InventoryScreenV3`** (the same binder API: `bind(gui, {Back, Open, Use, Seen})` → SetState, PlayEntrance, Step,
   OpenCard, CloseCard, IsCardOpen, PunchCount, …) + **`InventoryMotion`** (§5 as data; switches `InkFx`, `Textures`,
   `CornerSplats`, `ClickSplatSide`, `SelectSplat`, `PopFrom`, `HideUnusable`, `PopupDim`). Their own modules: LobbyController
   is at 194 / 200 top-level locals.
4. **🆕 client work:** the 2 × 5 grid (scrolling past 10), the cards' tinted pictures, the pop-up (from V2's `OpenCard`),
   CONTENTS on today's `minTiers` / `oddsList`, the amounts on `useCounts`, the return to the pop-up after Done (in
   InventoryController's frame return), the card leaving + reflow, the corner splats following the grid, the gamepad graph,
   the touch layouts, "+" → "Soon!" (then the Shop).
5. **🔧 data, each behind its decision:** a `CardColor` per item (D4), the subtitle copy, the consumables' card art (D3);
   gems and crate sources come with the Shop plan. None of these blocks the screen: it can go live on today's data
   (crates + consumables, gems 0).
6. **Go live** with `roblox-ui-go-live` (dispatcher, rollback.lua, swap, specs, playtest, CHANGES.md).
7. **Checks:** the importer's 11 sizes; Studio's device emulator (phone, tablet) and a gamepad; your own Player (Reduce
   Motion on must change nothing); admin `crate` to give Koi Crates for each button state (1, 3, 5, 7, 12) and an opening
   through today's crate frame and back; specs: Inventory 192 / 0 and Crates 165 / 0, the screen count, `OpenWipe` for the
   Final look, InventoryMotion's numbers.

## 8. Decisions (★ = chosen: all applied 2026-11-04; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| **D1** | Where it opens | **The lobby's INVENTORY tab**, as today (it opens the minimal inventory now; that frame stays the rollback) | an I key · a button on the lobby plate |
| **D2** | What the grid shows | **One card per item type you own** (a stack with its count), crates first (NEW first, then by value, today's order), then consumables | one card per crate · crates only |
| **D3** | Consumables (XP Boost, Coin Boost, Quest Reroll) | **The same grid, after the crates**; their pop-up has the same layout with USE ×1 / ×5 / max and a one-line description where CONTENTS is; design their card art in Figma first | a second tab, as today · not in this screen |
| **D4** | Card colours | **A `CardColor` per item from your five**: Street Paint grey, Neon Arcade green, Cosmic Vault purple, Koi orange (your Selected card, the crate your pop-up shows), the consumables blue | the crates' existing accent colours · by the crate's value |
| **D5** | The count | **Your green splat with "xN"** (live, up to x999) | a plain number on the card |
| **D6** | The pop-up | **Grows out of the crate you clicked** (0.24 s Cubic Out) and shrinks back into it (0.18 s Cubic In), as V2's pop-up grew from its slot | drops in at the centre (0.22 s, `PopFrom = "Centre"`) |
| **D7** | Your SelectedBuy in the pop-up | **Hover / pad focus turns the button 2° with its halftone** (as the Shop's D7); **its splat lands only when it's clicked**, in its own colour (your 11-04 rule) | the whole SelectedBuy only on click · x1 rests selected, as drawn · the splat on hover too (`SelectSplat = "Hover"`) |
| **D8** | Which amounts show | **Only the ones you can open** (your 11-04 rule, already today's `useCounts`): 1 → x1 · 3 → x1 x3 · 5 → x1 x5 · 7 → x1 x5 x7 · 10+ → x1 x5 x10; a new amount pops up (M12) | always x1 x5 x10, the unusable ones dark (`HideUnusable = false`, `page/stills/pop_dark.jpg`) |
| **D9** | CONTENTS | **A toggle**: the crate gives way to YOUR ODDS (5 tiers, best first: tier, skins, how many you own, the chance, a bar); a second press brings the crate back; the amounts stay | a separate pop-up · today's "Your Odds" panel + "See all 12 skins" |
| **D10** | The contents design | **Design it in Figma before the build**; the videos use a stand-in in your pop-up's style | build the stand-in as is |
| **D11** | After an opening | **Today's crate frame shows what you got** (your 10-29 pick, kept as it is); **Done brings you back with the pop-up still on that crate**, counts ticked down | back to the grid with the pop-up closed · the 3D plate show behind a wipe (the 10-13 path, `CrateHandoff = "Wipe"`) |
| **D12** | A stack that runs out | **The card leaves** and the rest slide back one place | it stays at x0, dimmed, until you leave the screen |
| **D13** | No crates at all | **"No crates yet" / "They'll be in the Shop when it opens"** (today's copy) + a green SHOP button (`page/stills/empty.jpg`) | the text only |
| **D14** | More than 10 stacks | **The grid scrolls by rows** (wheel, swipe, D-pad), with soft edges | pages with arrows |
| **D15** | Phones and tablets | **Touch layouts**: phone, one row that scrolls sideways; tablet, your 2 × 5 grid at ×0.7 | the plain scaled board (≈ 8.6 pt names on a phone) · two rows on phones too |
| **D16** | Wide screens | **Edge pins** (BACK + top bar left, coins / gems right, the grid centred), as Missions / Shop | the whole board centred |
| **D17** | Gamepad | **The ring starts on the first crate; in the pop-up on x1** (your frame's selected button); X = CONTENTS; **B closes the pop-up first**, then the screen | the ring starts on the newest crate |
| **D18** | Ink splats | **On, as Settings, Missions and Shop**: `InkFx` true, Size 0.6, TimeScale 4 | Size 1 / 0.4 · off |
| **D19** | Textures | **On**: the halftone on the selected crate and the selected buttons | stronger (×1.5) · off |
| **D20** | Splat colours | **The settings green** for the corner and border splats; the pop-up lands on ink in **the crate's own colours**; clicks in each **button's own colour**; the contents list in your five colours | all green · the list in the game's rarity colours |
| **D21** | INVENTORY badge | **Today's red count** (unopened crates + new consumables, "9+"); the lobby capture shows "2" | none |
| **D22** | Sounds | **UI bus cues** (hover, click, pop-up, CONTENTS, open, count, refund) from your SFX plan once they exist | silent for now |
| **D23** | Keyboard | **No new key**: the INVENTORY tab; Backspace closes the pop-up, then the screen | I opens the Inventory |
| **D24** | The board for the import | **Take it from `Base Color`** (1920 × 1080 at the board's corner): your frame stays exactly as it is | put a Screen Mask back as the first layer |
| **D25** | The fine panel halftone | **Off**: you removed it from Missions' panel on 11-04 | on, in the Box's top-right corner at 10 % |
| **D26** | Click splats | **At the left end, in the button's colour, only on a click** (Missions D23 / D24 / D26) | from the middle · also on hover |
| **D27** | The Selected look on a crate | **Your Selected card's halftone shows on the crate you point at** (hover, focus) **and on the crate whose pop-up is open** | always on one card, as drawn · no card look |
| **D28** | A dim behind the pop-up | **None**, as your frame | 35 % black (`PopupDim`) |
| **D29** | Your hidden selected copies | CONTENTS's SelectedBuy sits 48 px and x5's BuySelected 35 px right of their buttons, and x5's / x10's aren't turned (x1's is). **The build turns each button in place by 2°**, so those spots don't matter; your x1 is the model | line them up in Figma |
| **D30** | The crate frame's look | **Keep today's minimal crate frame** until you design its final look in Figma (it's the one screen of the flow still in the temporary style) | restyle it now in the pop-up's style (dark box, your five colours, the same buttons) |
| **D31** | Corner splats when the grid isn't full | **They follow the grid**: same offsets from the corner cards (top-right of the first row's last, bottom-right of the last, bottom-left of the last row's first); today's 4–7 cards are framed too | stay where you drew them |
| **D32** | A tap or click outside the pop-up | **Closes it**, like X | does nothing |
| **D33** | Which frame | **FInalInventory `1606:1144`** (your layer name) | another copy, with the reimport recipe |

## 9. Files

| Path | What |
|---|---|
| `source/motion_reference.mov`, `source/frames/` | the Mamba recording (copied from missions / shop) and its sheets (rank cards, open, hover, close) |
| `source/figma/` | `finalinventory_before.png` (your frame before the texturing), `finalinventory_textured.png` (after), `finalinventory_picks.png` (with the ★ picks), `tmp_bg.png` (Base Color + Pattern) |
| `preview/finalinventory.js` | the engine: `FI.build` (BOARD + `touchGeom`), your Figma shapes as SVG (`SHAPES`: plate, face, Box, CONTENTS, amount, BACK), `buildCard`, `popBtn`, `buildPop`, motions M1–M15, `makeFx` (ink), `halftone()`, `FI.wipe`, `FI.device`; switches `FI.INK.on`, `FI.TEX.on`, `FI.SPLATS.on`, `FI.CLICK.left`, `FI.SELECT.mode`, `FI.POP.from`, `FI.HIDE.on`, `FI.DIM.on`; `FI.useCounts` = today's rule |
| `preview/demos.js` | tour, popup, open_a + open_b, console, phone, scaling + still demos (`figma_compare`, `rest_*`, `pop_1/3/7/12`, `pop_dark`, `select_all`, `click_all`, `hover_card`, `contents`, `empty`) |
| `preview/art/` | `bg_inv.jpg`, `crate_koi.png` (your crate at its native 154 × 151), `item_cosmic/neon/street.png` (the game's crate renders, `reference/inventory_v2/build/art/final/`) and `item_xp/coin/reroll.png` (the game's consumable icons, `reference/inventory/build/art/`), fitted to the card's 147.84 × 144.96 slot at 2×, `topbar.png`, `figma_final_board.png` (your frame, for the comparison); `icon_*`, `plus_*` (as Missions / Shop); `ink/` (the game's splats), `tex/` (halftones + the Map Voting splat), `lobby/` |
| `tools/render_videos.sh` | re-renders every video (`VIDEO_PORT=9355`) |
| `tools/splice_open.sh`, `tools/burn_caption.py` | `open.mp4` = `open_a` + today's crate frame (`reference/lobby_minimal/screens/crates/videos/crates_open5.mp4`, 0.40–6.40 s, this plan's captions burned over its own) + `open_b`; the parts are kept in `videos/_parts/` |
| `kit/`, `tools/` | the preview kit + Swift tools |
| `videos/` | the seven videos + posters (with the ★ picks); `v1_before_picks/` = the first round (ten Koi Crate cards) |
| `page/index.html`, `page/stills/` | the plan page (`page/stills_before_picks/` = the first round's stills) |
| **Ports** | 9355 (videos) / 9356 (stills, page checks) |
