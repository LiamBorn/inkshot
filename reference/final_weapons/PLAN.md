# Weapons (FinalWeapons) in Roblox: look, motion and scaling plan

2026-11-04 · plan only, nothing in the game has changed. Before the plan, your Figma frame **FinalWeapons** got the
Missions texturing (§5c, §5d): white Map Voting splats round the card grid, one behind the right stat panel's corner, the
bold halftone on your selected card, on the open tab (PRIMARY) and on TEST.
**2026-11-04, later: all ★ picks of §8 are applied** to your Figma frame, the preview and every video (see "★ picks
applied" below). Your grid now holds the Primary tab's four real guns in their rarity colours, with their real stats.

**Plan page:** https://claude.ai/artifact/6TFshEEVPCueXhciGcMrHg (private; `page/index.html` with the videos and stills).

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → InkShot):
- **FinalWeapons** `1639:2455` (your group) at (−7564, 13028), 1979 × 1080. Its board is the `Base Color` rect `1639:2456`
  (#2FDD78, 1920 × 1080) + Pattern; the extra 59 px on the left is your PRIMARY splat's group box (§5d). What is in it:
  - **CUSTOMIZATION** and four tabs, PRIMARY (open: white, black label, your white splat at its left end), SECONDARY,
    UTILITY, ABILITY (dark #171513).
  - **Weapon Cards** `1639:2562`: a 3 × 3 grid of 175 × 198 cards (plate + face in five colours, Shade, the Ink Blaster
    render, a "Lvl: 40" tag), one **Locked** card (dark shade, lock, "$1,500,000") and your **Selected** card (200 × 217,
    a white edge, the cyan "InkSniper" name tag with its arrow).
  - The centre: **INK BLASTER**, "Total Kills: 50", the render, **TEST** with your white splat on its left.
  - Two dark stat panels with three red ribbons each (DAMAGE PER SECOND / DAMAGE / HEADSHOT DAMAGE, "500").
  - Coins and gems (999,999) with their "+", BACK, Roblox's top bar.
- Untouched: the earlier Weapons plan's frame `1404:444` ([[weapons-inkshot-plan]]), the live InkShot Loadout groups.

**What you asked (2026-11-04):** "Use the Skill you created for the Settings Plan to create me a Detailed Plan for the
Inventory including Videos to access the file its labeled as 'FinalWeapons' 1. Make sure to include Animations, Tweens and
Effects 2. Before creating the plan make sure to use the textures you used for the 'Missions' before creating the Plan 3. If
im missing anything else that you included for the 'Missions' & 'Settings' please do it for the Weapons Plan 4. Make sure to
include all the different rarities a player can select from. Also include this to the plan when a player wants to test the
weapon and it takes them to a separate area to play around with it." (with a picture of the frame; "Inventory" in the first
line reads as this Weapons plan, as point 3 says.)

**Motion reference:** no new recording came with this ask. Weapons is the same Mamba menu family as Settings, Missions, Shop
and Inventory, so this plan reuses that recording's measured pace (§1), exactly as those plans did.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your Figma shapes, colours and pictures, the
game's own gun pictures and FredokaOne, the font Fredoka becomes in Roblox; the Test Range is drawn in 3-D with three.js):

| Video | What it shows |
|---|---|
| `tour.mp4` (15.0 s) | Lobby → LOADOUT tab → your SPAWN wipe → it opens → hover → Ink Burst Rifle → Ink Sniper (locked: BUY pops in) → TEST selected (its splat) → UTILITY → Ink RPG (Legendary sheen) → BACK |
| `tour_halfspeed.mp4` (30.0 s) | The same tour at half speed, to study the motion |
| `rarities.mp4` (19.0 s) | **Every rarity a player can pick:** Primary Common → Uncommon → Rare → Epic, BUY you can't afford, Utility Common + Legendary, Ability Rare + Epic + two SOON, then the Ink AK's **SKINS** (14 looks, every rarity): wear one, scroll, preview a locked one, back to the guns |
| `passives.mp4` (7.0 s) | PASSIVES: the stand-in pop-up (3 per gun, 2 on, unlocked by kills), turn one off and another on, close |
| `test.mp4` (20.0 s) | **TEST → the Test Range:** TEST's splat, a wipe in the gun's rarity colour, a Super Jump into your own range, the Ink Sniper on dummies at 25 / 50 studs (hit numbers, a headshot, the scope view, the goo burst), the strafing dummy, a grenade, reset, EXIT, back on Weapons, BUY |
| `console.mp4` (14.0 s) | TV safe area (92 %), the focus ring through the cards, A, LB / RB, X = SKINS, B back |
| `phone.mp4` (14.0 s) | The phone touch layout: three columns, taps, tabs, SKINS that scroll, BACK |
| `scaling.mp4` (15.2 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The videos show the ★ choices of §8. Coins are a demo profile: the
lobby's 143,879 in the tour / test (so the cut from the lobby matches) and a newer player's 1,240 in `rarities.mp4`.

## ★ picks applied (2026-11-04, the user: "Add the recommended picks to the plan then show me what it looks like")

All 29 ★ of §8 are now the plan. The videos already showed every ★ choice in the first round, so this round mostly brings
your Figma frame in line with them. What changed:

**Figma, FinalWeapons `1639:2455`** (edited in place; your layer names kept; the group is still exactly 1979 × 1080):
- **D2 / D3 / D5 / D6, the Primary tab's four guns** in your card slots, each in its rarity colour, with the game's own
  render uploaded onto the card's `Render` frame (`figma/upload/`, fitted at 2×):
  - slot 1 (your `Selected`): **Ink AK**, Common (#4D4D4D / #E9E9E9), "Lvl: 40", your cyan name tag now says "Ink AK";
  - slot 2: **Ink Burst Rifle**, Uncommon (#44BE5A / #01F511), "Lvl: 8";
  - slot 3 (your `Locked`): **Ink Shotgun**, Rare (#4467BE / #0192F5), "Lvl: 1", the price "2,000" with a coin (`Coin`
    `1666:38`) instead of "$1,500,000";
  - slot 4: **Ink Sniper**, Epic (#7844BE / #BC01F5), "Lvl: 1", locked: copies of your lock pieces (`Shade` `1666:39`,
    `Group 473` `1666:40`, the price `Title` `1666:44` "3,000", `Coin` `1666:45`);
  - slots 5–9 (`1646:2991`, `1646:2980`, `1646:3013`, `1646:3024`, `1646:3035`) are **hidden, not deleted**.
- **The centre:** "INK AK", Total Kills "196", the Ink AK's render in your `Render` `1646:3303`.
- **D7 and the real stats:** the left panel 340 / 34 / 60 (DAMAGE PER SECOND / DAMAGE / HEADSHOT DAMAGE); the right panel
  now FIRE RATE · RPM / RANGE · STUDS / FIRE MODE with 600 / 64 / AUTO. The coin and gem bars keep 999,999 (the widest value).
- **D12, new group `Side Buttons` `1666:57`** right of TEST, in your tab style: `Skins` `1666:48` and `Passives` `1666:51`
  (172 × 42, shown: the Ink AK is yours), and two hidden states: `Buy (locked state)` `1666:55` (your TEST shape in
  #49F365, 172 × 92, coin + "2,000") and `Not enough coins (state)` `1666:56`.
- **D13:** your TEST splat (`Splats On Border` `1651:3568`) is **hidden at rest** and kept as its selected / click state.
- **D31-style corner splats:** `Splat Bottom Right` moved to (250, 703) and `Splat Bottom Left` to (88, 687), so they frame the
  four cards that are left (both under the Ink Sniper card); the top-right one stays at (668, 298).
- Not drawn: the SKINS view and the PASSIVES pop-up (D11): they are yours to design; the videos keep the stand-ins.

**Preview:** every gun picture is now the tightly framed render (`preview/art/guns_fit/`, the same framing as the Figma uploads),
and the top-right corner splat sits at your spot (it was 22 px left). `page/stills/figma_picks.jpg` = your frame after the
picks next to the preview (a mean difference of 4 / 255: only the fonts' rendering and Roblox's own top bar differ).

**Kept from before:** `videos/v1_before_picks/`, `page/stills_before_picks/`, `preview/finalweapons_v1_before_picks.js`,
`preview/demos_v1_before_picks.js`; `figma/finalweapons_textured.png` is your frame before the picks.

## 1. What the reference recording does (measured frame by frame)

Mamba menu, 2936 × 1834 at 60 fps, 11.25 s (the same recording as FinalSettings, Missions, Shop and Inventory).

| Moment | What happens | Measured |
|---|---|---|
| Switch to a screen of cards (Settings → Rank, 4.87 s) | The old screen's content goes in 1–2 frames; the background colour switches in the same frame | ≈ 33 ms |
| | The cards fade in one by one, with a small rise | 33–66 ms apart, ≈ 150 ms each |
| | The list rows come in top to bottom | ≈ 33 ms apart, ≈ 130 ms each; all in by ≈ 0.45 s |
| Settings opens | Tabs slide in; the panel fades up; the rows drop in; buttons come last | 50 ms apart; 200 ms; 35–50 ms apart; ≈ 0.6 s in all |
| Hover a button | It grows and its glow brightens | ≈ 5 %, ≈ 100 ms |
| Close the menu (5.37 s) | The menu fades out | ≈ 100–150 ms |

It never uses bounces on whole panels, loops or idle motion. **Pace rule:** every control tween ≤ 300 ms; the whole open
≈ 0.7 s after the SPAWN wipe. Ink runs at its own quarter speed (§5a). The Test Range plays at game speed (§5f).

## 2. Your earlier picks this plan keeps

- **10-29 (Weapons plan v3.2): no Equip button.** "There is not going to be any Equip button"; the loadout is picked when a
  player joins a match. FinalWeapons never equips: it shows, tests, buys and dresses guns. A purchase ends on the toast
  "… IS YOURS · pick it in your loadout when you join a match".
- **10-29 / 10-30: skins are worn per gun** (a press on an owned skin wears it; built 10-30 as `SkinByGun` +
  `RequestWearSkin`). The SKINS view uses exactly that (D9).
- **10-13:** opening a menu plays the SPAWN splat wipe (`UiScreens.OpenWipe`); closing has no wipe. Since 10-30 the *minimal*
  Weapons frame skips it (Lobby Minimal D2, a rule for the temporary minimal frames). This is a final-look menu like
  FinalSettings, Missions, Shop and Inventory, so the wipe plays; the minimal frame keeps its own rule as the rollback.
- **10-12 (skin crates): no Mythic yet.** The rarities are the five tiers the game has (D4).
- **10-08 (weapon showroom): the PREVIEW try-out room** (TV-on transition, grey grid room, test fire, Backspace back). TEST
  grows it into a real range (§5f); the room itself stays for the bundle card's Inspect.
- **10-28 / 10-29: hit numbers** are red Ink, beside the enemy's shoulder, with a 2 s running total (20 / 40 / 60); the
  range's dummies use them. **10-09:** the death goo burst (dummies splat in it) and the Super Jump look (the arrival).
- **10-07:** RMB zooms every gun (the range's scope view). **11-03:** first person is live; the range follows your CAMERA
  VIEW setting (D27; the video shows third person).
- **11-04 (weapon balance):** every stat on this screen is BalanceConfig's live number (the code map §5).
- **11-02 (FinalSettings) → 11-03 / 11-04 (Missions) → Shop → Inventory, "the same texturing":**
  - ink splats (`InkFx`) at **Size 0.6**, ink at TimeScale 4 while controls stay fast;
  - only the **bold halftone**, on what is selected; **no panel halftone** (you removed it from Missions on 11-04), no
    stripes, no grunge;
  - the Map Voting **corner splats** framing the cards, and one **on a panel's border**;
  - **no gooey / animated border** (tried and undone on Settings).
- **11-04 (Missions): a button's splat lands at its left end, only when it's clicked, in the button's own colour;** hover
  and pad focus only grow a button. **The main action wears its splat while selected** (CLAIM, then here TEST, D13).
- **11-04 (Missions): hide what can't be used yet, and pop it in when it can be.** BUY shows only for a locked gun; SKINS
  and PASSIVES only for an owned gun that has them (D12).
- **11-04 (Shop D11):** the "+" buttons say "Soon!" until coins / gems can be bought.
- **10-12:** Reduce Motion is ignored game-wide; every motion here plays for everyone.
- **No reversals of your picks.** Two things the live screen has are moved, not dropped: the skins tray (now the SKINS view)
  and the passive picker (now a PASSIVES pop-up, D10). Search is dropped (D26): no tab has more than 4 items.

## 3. How it will look in Roblox

The importer (`figma-roblox-ui-import --board`, the board taken from `Base Color` like FinalChallanges, Missions D21) draws:
- text in **FredokaOne at 1.155 × the Figma size** (Fredoka Bold 50.9 → TextSize 58.8; 20 → 23.1; the ribbons' 15 → 17.3);
- the rough shapes (cards, tabs, TEST, BACK, the jagged stat panels, the ribbons, the name tag) as uploaded pictures,
  9-slice where they stretch (the name tag stretches for long names; its arrow end is a fixed slice);
- glows and drop shadows as their own pictures (Roblox has none);
- your Map Voting splats as one white picture each (`ImageColor3` tints them);
- the gun pictures as the game's own **3-D guns** in ViewportFrames (`LoadoutStage` / `WeaponModels.icon`), so a skin's look
  shows on the card and in the centre (D5); the videos use the game's renders (`art/guns`, from the live loadout).

```
StarterGui.UI.WeaponsScreen            ScreenGui · DisplayOrder 41 (kept) · IgnoreGuiInset · ScreenInsets DeviceSafeInsets
├─ Screen (V2) / Minimal (today's live frame = the rollback)
└─ Final                                Frame, root attribute Version = "Final" (★ D1)
   ├─ Background                        ImageLabel (Base Color #2FDD78 + Pattern), Size 1,0,1,0, ScaleType Crop
   ├─ Board                             Frame 1920 × 1080, AnchorPoint 0.5,0.5, Position 0.5,0,0.5,0, UIScale = min(W/1920, H/1080)
   │  ├─ Title                          TextLabel ×2 (the roll: "CUSTOMIZATION" ↔ "INK AK SKINS")
   │  ├─ Tabs  Primary / Secondary / Utility / Ability     each: Splat (ImageLabel, under all tabs), Panel, Texture, Label
   │  ├─ Grid                           ScrollingFrame (clip, UIGradient fade at the ends)
   │  │  ├─ SplatsBehind                three white splats (they follow the corner cards)
   │  │  └─ Card ×N                     Plate, Face, Shade, Texture, Stage (ViewportFrame), Tag, Lock {Shade, Icon, Price},
   │  │                                 NameTag {Shape, Label}, Sheen (UIGradient)
   │  ├─ Centre                         Name (×2, roll), Kills {Panel, Label, Count}, Stage (ViewportFrame, LoadoutStage),
   │  │                                 Test {Splat, Panel, Texture, Label}, Side {Skins, Passives, Buy, Message}
   │  ├─ Stats                          SplatOnBorder, PanelLeft, PanelRight, Row ×6 {Ribbon, Label, Value (×2, roll)}
   │  ├─ PassivesPop, Toast, FocusRing, Glyphs
   ├─ PinLeft {Back, TopBarGap}         (edge pins on 21:9, D16)
   └─ PinRight {Coins, Gems}
StarterGui.UI.GunPreviewScreen (Menu 44) → new frame Range (§5f, D20): Title, Chip, NameTag, Status, Meter {Panel, Row ×3},
   Keys, Exit, Buy, Crosshair {Ring, Ticks}, Scope;  the dummies' HP bars + hit numbers are BillboardGuis in the range model
```

**Copy fixes** (your frame's placeholders → what the game shows, D5; applied in your frame 2026-11-04, "★ picks applied"):

| Your frame | Becomes | Why |
|---|---|---|
| INK BLASTER | the item's display name (INK AK, INK SNIPER…) | no weapon has that name |
| "InkSniper" (name tag) | the display name, fitted 28 → 17 px; the tag stretches for long names | that is the item id |
| Lvl: 40 | a level from that item's kills (D6) | no weapon level exists |
| $1,500,000 | coin icon + the real price (1,500 / 2,000 / 3,000 / 3,500) | coins are the currency; the dearest gun is 3,500 |
| the Ink Blaster render on every card | the item's own 3-D gun (and its worn skin) | each card is a different item |
| 500 ×6 | the real stats; the right panel shows FIRE RATE / RANGE / FIRE MODE (D7) | your right panel repeated the left one |
| 999,999 / 999,999 | your coins; gems 0 until gems exist (the Shop plan's D4) | there is no gems field |
| 9 cards | the tab's own items (4 / 1 / 2 / 4) | no tab has 9 items |

## 4. The screen, element by element

✅ live today · 🆕 small client work · 🔧 needs a new system. Sources: `code_map/CODE_MAP.md` (read-only map of the 11-03 /
11-04 mirrors).

| Element | What it shows / does | Game field | Status |
|---|---|---|---|
| Tabs | PRIMARY · SECONDARY · UTILITY · ABILITY (= the loadout's Primary, Secondary, Utility, **Special**) | `WeaponsMinModel` tabs, loadout slots | ✅ |
| Cards | the tab's items, owned first, then by price: Primary Ink AK, Burst Rifle, Shotgun, Sniper · Secondary Ink Pistol · Utility Ink Grenade, Ink RPG · Ability Tidal Slam, Ink Tempest, Rain Cloud SOON, Splash SOON | `ItemCatalog` (+ `BalanceConfig.Shop` prices) | ✅ |
| Card colour | the item's rarity: Ink AK / Pistol / Grenade **Common**, Burst Rifle **Uncommon**, Shotgun / Tidal Slam **Rare**, Sniper / Ink Tempest **Epic**, Ink RPG **Legendary** | `ItemCatalog.RARITY` → `ItemRarity` (your five colours exactly) | ✅ |
| Picture | the item's 3-D model with its worn skin | `LoadoutStage`, `WeaponModels.icon`, `SkinLook` | ✅ |
| "Lvl" tag | Lvl = 1 + floor(kills ÷ 5), max 50 (D6) | `WeaponKills` | 🆕 |
| Lock + price | a gun you don't own: the dark shade, the lock, coin + price | `Inventory`, `ItemCatalog` price | ✅ |
| Name tag | the selected item's display name | `DisplayName` | ✅ |
| Name, Total Kills | INK SNIPER · Total Kills: 0 | `WeaponKills` (all-time, any skin; specials and the grenade count) | ✅ data, 🆕 wiring |
| Stats ×6 | guns: DPS / DAMAGE / HEADSHOT DAMAGE · FIRE RATE (RPM) / RANGE (studs) / FIRE MODE; the grenade: MAX DAMAGE / BLAST RADIUS / INK COST · THROW SPEED / FUSE / TYPE; abilities: DAMAGE / AREA / LASTS · COOLDOWN / EFFECT / KEY | `WeaponStats.rows`, `WeaponsModel.stats`, `abilityRows` | ✅ (+🆕 D21: the real 20 s / 16 s, key X, the RPG's sustained DPS) |
| TEST | the Test Range (§5f) | Showroom try-out grown into a range | 🔧 |
| BUY | a locked gun, coins; one press (D8) | `RequestPurchaseItem` → `InventoryService:Purchase` | ✅ (🆕 one press) |
| SKINS | the gun's looks in the grid (D9); a click on yours wears it | `Skins`, `SkinByGun`, `RequestWearSkin` | ✅ data, 🆕 view |
| PASSIVES | 3 per gun, 2 on, unlocked at 10 / 50 / 150 kills (D10) | `PassiveConfig`, `SetPassives` | ✅ data, 🆕 pop-up |
| Coins / gems / "+" | coins; gems 0; "+" says Soon! | profile `Currency`; no gems field | ✅ / 🔧 / 🆕 |
| BACK | Backspace / B; in SKINS it goes back to the guns first; with PASSIVES open it closes that first | `HandleBack` | ✅ |
| Toast | "INK SNIPER IS YOURS · pick it in your loadout when you join a match" | `PurchaseResult` | 🆕 |

**Every rarity a player can pick** (point 4): across the tabs the game has all five item tiers, and every gun's skins have
their own five. Primary = Common · Uncommon · Rare · Epic; Secondary = Common; Utility = Common · Legendary; Ability = Rare ·
Epic (+ 2 SOON). Skins: 50 in all (16 Common, 12 Uncommon, 8 Rare, 4 Epic, 10 Legendary); the Ink AK has 14 looks with
Default. `page/stills/rarity_strip.jpg` shows one card of each tier selected; `rarities.mp4` walks them all.

## 5. Motion: every tween

Pace: every control ≤ 300 ms; cards 35 ms apart; the open is done by ≈ 0.7 s after the wipe. Times are from the start of the
moment; "+0.10" is a delay.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| **M1** | **Open** (at the wipe's `OnReveal` + 0.05 s) | title | +0.05: Y −14 → 0, 0.15 Cubic Out + fade 0.15 Quad Out |
| | | tabs | +0.08 + 0.05·i: X −24 → 0, 0.15 Cubic Out + fade; the open tab's splat stamps at +0.12 after its tab (I2) |
| | | cards | +0.20 + 0.035·i: Y −14 → 0, 0.15 Cubic Out + fade 0.15 Quad Out |
| | | the selected card | 0.04 after the last card lands: your Selected look (M5) |
| | | name · kills | +0.15: Y −16 → 0, 0.16 Cubic Out + fade · +0.20: Y −10 → 0, 0.15; the count counts up 0.30 Quad Out |
| | | the 3-D gun | +0.18: UIScale 0.85 → 1, 0.24 Back Out + fade 0.12 |
| | | TEST | +0.30: UIScale 0.8 → 1, 0.18 Back Out + fade 0.12 |
| | | stat panels | +0.22 / +0.27: X +40 → 0, 0.18 Cubic Out + fade |
| | | ribbons, values | +0.30 + 0.035·j: UIScale 0.6 → 1, 0.18 Back Out + fade 0.12; the values count up from 0, 0.30 Quad Out at +0.32 + 0.035·j |
| | | side buttons | +0.26, then M6's pop (+0.16 + 0.035·j) |
| | | coins, gems · BACK | +0.10 / +0.15: Y −18 → 0, 0.16 Cubic Out · +0.30: X −46 → 0, 0.15 Cubic Out |
| **M2** | **Tab switch** (click, tap, LB / RB) | the tab | M4 squash; colours swap 0.12 Quad Out (panel #171513 ↔ white, label white ↔ black, the dark halftone with it) |
| | | your white splat | the old tab's dries 0.20 Quad In; the new tab's stamps with 6 white drops (I2) |
| | | cards | the old fold out (fade + Y +10, 0.09 Quad In, 15 ms apart); +0.10 the tab's own rise as M1 (35 ms apart); its first card takes the Selected look after them |
| | | centre, stats | as M5; the grid scrolls back to the top (0.20 Cubic Out) |
| **M3** | **Hover / pad focus on a card** | the card | UIScale 1 → 1.04, 0.10 Quad Out; the gun lifts 8 px (0.12 Cubic Out); the shadow deepens (0, 8, r 12, 50 %); leave 0.10 Quad Out. **No ink** |
| | **Hover a button** | the button | UIScale +5 %, 0.10 Quad Out. **TEST** also wears its white splat while selected (D13): it stamps, and dries 0.20 when you leave |
| **M4** | **Press** (every button) | the button | UIScale 1 → 0.94 (cards 0.96), 0.06 Quad In; back 0.14 Back Out |
| | | its splat | lands at its **left end** in the **button's own colour**, holds 0.35 s, dries 0.20 Quad In (I3) |
| **M5** | **Select a card** (click, tap, A) | the old one | back to rest, 0.14 Cubic Out (200 × 217 → 175 × 198, the white edge fades, the halftone out); its name tag UIScale → 0.6 + fade, 0.12 Cubic In |
| | | the new one | **your Selected look**: 0.18 Back Out to 200 × 217 with the white 3 px edge; the halftone fades in; the name tag pops at +0.06 (UIScale 0 → 1, 0.24 Back Out + fade 0.10); a click sprays 6 drops in its rarity colour (I4) |
| | | the name | the old slides up and out, the new one in (0.16 Cubic Out) |
| | | Total Kills | counts to the item's kills, 0.30 Quad Out |
| | | the 3-D gun | the old: UIScale 0.9 + fade 0.10 Quad In; the new at +0.06: from 0.85 and −6° to 1 and 0°, 0.24 Back Out + fade 0.12 |
| | | stats | 35 ms apart: numbers count (0.30 Quad Out), words roll (0.18 Cubic Out); each ribbon bumps (UIScale +6 %, 0.16) |
| | | Epic, Legendary | one sheen sweeps across the card's face, 0.45 s Linear at +0.12 (E6) |
| **M6** | **Side buttons** (hidden until usable, D12) | BUY · SKINS · PASSIVES | a button that no longer applies shrinks out (UIScale 0.6 + fade, 0.16 Cubic In); a new one **pops up** at +0.16 + 0.035·j: UIScale 0 → 1, **0.28 Back Out** + fade 0.12 (Missions' M11) |
| **M7** | **BUY** | enough coins | M4 + the green splat with **10 drops** (holds 0.7 s); the coins count down 0.60 Cubic Out, "−3,000" rises 22 px over 0.9 s, the icon bumps; +0.25: the lock pops off (UIScale 1 → 1.3, Y −20, fade, 0.22 Cubic Out), the dark shade lifts (0.24 Quad Out), 8 drops in the card's colour; BUY shrinks out and SKINS / PASSIVES pop in (M6); +0.42 the toast (in 0.18, holds 2.6 s, out 0.16) |
| | | not enough | ±7 px shake, 3 swings, 0.25 s; 3 grey drops; "Not enough coins" under it (in 0.12, holds 1.6 s); the coins' "+" bumps twice (E5) |
| **M8** | **PASSIVES** (stand-in, D11) | the pop-up | grows out of its button (UIScale 0.4 → 1, 0.22 Cubic Out + fade 0.10); its rows at +0.08 + 0.035·j (Y −10 → 0, 0.15) |
| | | a toggle | M4 squash; ON green / OFF dark; 4 drops in the new colour; again or B closes (UIScale 0.4 + fade, 0.16 Cubic In) |
| **M9** | **SKINS** (and back, ALL GUNS / B / the open tab) | the cards | shrink out (UIScale 0.9 + fade, 0.09 Quad In, 15 ms apart); the gun's looks pop in (UIScale 0.9 → 1, 0.18 Back Out + fade 0.15, 30 ms apart); the worn one takes the Selected look |
| | | the title | rolls "CUSTOMIZATION" → "INK AK SKINS" (0.18 Cubic Out); SKINS' label becomes ALL GUNS |
| | | wear (click one of yours) | M5 + the 3-D gun recolours to it (today's `RequestWearSkin`); a short toast "Ink AK now wears Koi Pond" |
| **M10** | **Scroll** (SKINS has 14; touch everywhere) | the grid | momentum ease, 0.45 Cubic Out per flick; soft ends (E8) |
| **M11** | **TEST** | TEST | M4 + its white splat with **10 drops** (holds 0.9 s) |
| | | the hand-off | +0.15: the SPAWN wipe in the item's rarity colour (D18) covers (0.45 s); under it the screen hides and the range loads; +0.35 the hole opens (0.65 Cubic In) → the Test Range (§5f, R1) |
| **M12** | **Close** (BACK, B, Backspace) | the cards | fold up bottom-first: fade + Y −10, 0.09 Quad In, 20 ms apart |
| | | everything | then fade + UIScale 1 → 0.985, 0.20 Cubic In; the background 0.22; the ink dries with it (≈ 0.40 s in all) |
| **M13** | **Focus ring** (gamepad) | the ring | glides 0.12 s Cubic Out; the focused card wears M3, a focused button its hover |

**Roblox shape:** one `WeaponsMotion` module holds this table as data, copying `SettingsMotion` / `MissionsMotion` /
`ShopMotion` / `InventoryMotion` (`T.<Moment>.<Part> = Spec{Time, Style, Dir, Delay, Stagger, From, To, Peak}` plus
`tween` / `at` / `bump`). Cards fade with the same `fadeTree` helper (each descendant's transparency, no CanvasGroups, so
text stays crisp). The Selected look tweens the card Frame's Size (175 × 198 → 200 × 217) and Position (−11, 0) with
`UIStroke.Transparency` for the white edge.

```lua
-- WeaponsMotion.T.Select.Grow  = { Time = 0.18, Style = "Back",  Dir = "Out" }                 -- the Selected look
-- WeaponsMotion.T.Select.Tag   = { Time = 0.24, Style = "Back",  Dir = "Out", Delay = 0.06, From = 0 }   -- name tag UIScale
-- WeaponsMotion.T.Side.Pop     = { Time = 0.28, Style = "Back",  Dir = "Out", Delay = 0.16, Stagger = 0.035, From = 0 }
-- WeaponsMotion.T.Open.Cards   = { Time = 0.15, Style = "Cubic", Dir = "Out", Delay = 0.20, Stagger = 0.035, From = -14 }
local function tween(obj, spec, goal, delay)
	local info = TweenInfo.new(spec.Time, Enum.EasingStyle[spec.Style], Enum.EasingDirection[spec.Dir], 0, false, delay or 0)
	local tw = TweenService:Create(obj, info, goal); tw:Play(); return tw
end
```

### 5a. Ink splat effects (as Settings, Missions, Shop and Inventory: `InkFx`, Size 0.6, ink at TimeScale 4)

The game's `Client.UI.InkSplat` language through the same Press / Land / Spray / Dot / Close calls. A button's own colour on
a click (your 11-04 rule): TEST white, BUY #49F365, SKINS / PASSIVES #171513, BACK and EXIT #FF3D5E, "+" gold / blue.

| # | When | The splat | Kit |
|---|---|---|---|
| I1 | The screen opens | Your corner splats and the panel's border splat are still: they arrive with the background | — |
| I2 | The open tab | Your white splat sits at its left end (your spot: 21 px left, mid-height, 110 px, 5.2°); it stamps on open and moves with the open tab (old dries 0.20, new stamps with 6 drops) | Land (Stamp) / Dry |
| I3 | Any press | **The button's splat lands at its left end, in its own colour** (1.43 × the height, 7.5 % in, 9°), 6 drops; holds 0.35 s, dries 0.20. "+" squares spray centred | Land (Stamp) / Dry |
| I4 | A card is clicked | 6 drops in the card's rarity colour from its centre (a card isn't a bar, so no left-end splat) | Spray |
| I5 | TEST selected / clicked | Your white splat (870, 885 · 194 px · 5.2°) stamps while TEST is selected and dries when you leave; a click lands it with 10 drops (D13) | Land (Stamp) |
| I6 | BUY | The green splat with 10 drops; on a refusal 3 grey drops | Land / Spray |
| I7 | A gun unlocks | 8 drops in the card's colour as the lock pops off | Spray |
| I8 | A passive toggles | 4 drops in its new colour | Spray |
| I9 | Hover, pad focus | **No ink** (your 11-04 rule; TEST is the one exception, I5) | — |
| I10 | Close, hand-off | The ink fades and dries with the screen | `Close` / Dry |

Droplets follow the kit's budget: 10 on High, 6 on Medium, none on Low.

### 5b. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (kept, 10-13) | opening from the lobby; into and out of the Test Range in the item's rarity colour (D18) | `UiScreens.OpenWipe` (a colour argument); M1 starts at `OnReveal` |
| E2 | **The Selected look** | your 200 × 217 card with its white edge and the cyan name tag | Size / Position tweens + `UIStroke` + the name tag's UIScale |
| E3 | **Pop and squash** | presses, the side buttons, the 3-D gun, the lock | UIScale tweens (sine bump) |
| E4 | **Number count / roll** | kills, stats, coins | two TextLabels in a clipping Frame, or a NumberValue tween for counts |
| E5 | **Deny** | BUY you can't afford, a SOON card | ±7 px shake + grey drops + a message line / toast |
| E6 | **Rarity sheen** (D25) | Epic and Legendary cards when selected: one sweep, 0.45 s | a `UIGradient` on the face, Offset −1 → 1 |
| E7 | **Coin count-down, bump and "−N"** | a purchase | today's HudPolished `SetCurrency` style |
| E8 | **Soft grid ends** | the grid scrolls (SKINS, touch) | UIGradient transparency on the ScrollingFrame |
| E9 | **Focus ring** | gamepad | white 4 px ring + a soft white glow (green would vanish on this board), glides 0.12 s |
| E10 | **UI sounds** (D29) | hover, click, select, tab, buy, deny, TEST, toast | UI bus, the existing UiHover / UiClick / UiConfirm / UiBack / UiError / UiOpen / UiClose cues |
| E11 | **The 3-D gun** | cards and the centre, with the worn skin | `LoadoutStage` ViewportFrames (still, no idle spin: no idle loops) |
| E12 | **Toast** | purchases, wearing a skin, SOON | your dark tab shape, in 0.18, out 0.16 |

Left out on purpose: idle loops (no spinning guns, no pulsing Legendary cards, no moving background), bounces on whole panels,
drips, any border animation (your 11-02 "undo"), and a dim behind the PASSIVES pop-up.

### 5c. Textures on the frame (added 2026-11-04, the user: "use the textures you used for the 'Missions'")

Missions' final set, mapped onto Weapons. The bold halftone (amz, ui-resources.com) sits on what is **selected**, at the right
end, top-aligned, as on Missions' open tabs and the Inventory's selected card. On your white PRIMARY tab and white TEST a white
halftone would vanish, so there it is the same dots in #151515 at 20 % (a dark ink rect masked by the halftone). Credits as in
`reference/final_settings/textures/SOURCES.md`; the site states no licence.

| Texture | Where | Size | Figma |
|---|---|---|---|
| Bold halftone, white, 25 % | the top-right of your Selected card's face (orange) | 143 × 144 | `Card Texture` `1655:54` in `Selected` |
| Bold halftone, #151515, 20 % | the right end of the open tab (PRIMARY), the tile × 46 / 103 | 63.9 × 64.3 | `Tab Texture` `1655:59` in PRIMARY's group |
| Bold halftone, #151515, 20 % | the right end of TEST (the main action), the tile × 81 / 103 | 112.4 × 113.2 | `Test Texture` `1655:64` in TEST's group |
| — | the fine halftone in a panel corner | none: you removed it from Missions on 11-04 | — |

No stripes, no grunge. In the game the card halftone moves with the Selected look (M5), the tab's with the open tab (M2);
TEST's is always on. `WeaponsMotion.Textures = false` leaves them out.

### 5d. Corner splats and your splats (added 2026-11-04, as Missions / Shop / Inventory §5d)

The voter splat from Map Voting (`c0c1118a…`), each a group of a `Splat Shape` alpha mask over an `Ink` rect, so recolouring
means changing the Ink fill. **White on this board (D24):** the Missions green #49F365 almost vanishes on your green #2FDD78,
and your own splats here (PRIMARY, TEST) are white.

| Splat | Centre (board px) | Size | Turn | Layer (Figma) |
|---|---|---|---|---|
| Top right | 668, 298 | 110 | 12° | `Splat Top Right` in `Splats Behind` `1655:47` (inside Weapon Cards, above your opaque Pattern Fade, under the cards): behind the first row's last card |
| Bottom right | 250, 703 (655, 921 before the picks) | 159 × 150 | 10° | `Splat Bottom Right` in `Splats Behind`: behind the last card's bottom-right corner (the Ink Sniper since the picks) |
| Bottom left | 88, 687 (88, 905 before the picks) | 130 | −18° | `Splat Bottom Left` in `Splats Behind`: behind the last row's first card (the Ink Sniper), clear of BACK |
| On the border | 1846, 668 | 104 | −40° | `Splat Top Right` in `Splats On Border` `1655:51` (behind Panel Right, peeking out of its top-right corner, clear of the "500") |
| (yours) the open tab | 50.7, 241.6 | 110 | 5.2° | `Splats On Border` `1646:3258` in PRIMARY's group (I2) |
| (yours) TEST | 870.3, 885.2 | 194 | 5.2° | `Splats On Border` `1651:3568` in TEST's group (I5) |

The new splats stay inside the board; your PRIMARY splat's group box reaches 59 px left of it (the group is 1979 wide), so the
import takes the board from `Base Color` and clips at its edge (as FinalChallanges, Missions D21). In the game the three corner
splats follow the grid's corner cards (they keep these offsets from the corner cards, as the Inventory's D31), so with 1, 2 or
4 cards they still frame what is there. `WeaponsMotion.CornerSplats = false` removes them.

### 5e. Every rarity, and how each looks (point 4)

| Tier | Plate / face (your colours) | Items you can pick | Skins (all guns) | On select |
|---|---|---|---|---|
| Common | #4D4D4D / #E9E9E9 | Ink AK, Ink Pistol, Ink Grenade | 16 | the Selected look |
| Uncommon | #44BE5A / #01F511 | Ink Burst Rifle | 12 | the Selected look |
| Rare | #4467BE / #0192F5 | Ink Shotgun, Tidal Slam | 8 | the Selected look |
| Epic | #7844BE / #BC01F5 | Ink Sniper, Ink Tempest | 4 | + one sheen sweep (E6) |
| Legendary | #C58C3C / #F58F01 | Ink RPG | 10 | + one sheen sweep (E6) |
| Mythic | — | none yet (10-12) | none | reserved: you pick its colour when the first Mythic exists (D4) |

The tier also tints the wipe into the Test Range (D18) and the range's chip. Skins show their tier as 1–5 stars on the tag
(today's `Rarity.lua` stars), in the same five card colours (the live screen does the same, not `Rarity.lua`'s coral
Legendary). SOON cards are dark (#3A3A3A / #5B5B5B) with a SOON tag (D28).

### 5f. The Test Range (added 2026-11-04, the user: "when a player wants to test the weapon and it takes them to a separate area to play around with it")

**What it is (★ D17, D19, D20):** TEST takes you to your own private range, client-only, with the item you tested in your
hands and the rest of your loadout on 1 / 2 / G / X as in a match. Any item, owned or not (try before you buy). Nothing
reaches the server: no damage, no kills (D22), no quests, no XP.

**The range** (`ReplicatedStorage.TestRange`, cloned on your screen far from the lobby like the showroom's room at y 3000):
a 64 × 170 stud hall in your green and white (the back wall says TEST RANGE), lane lines, distance marks at **12 / 25 / 50 /
100 studs**, a spawn pad, the red EXIT pad behind you, pillars and crates for scale. **Dummies** (D23): blocky figures with a
target on the chest at 12, 25 and 50 studs plus one strafing at 35 (±5 studs, 1.3 rad/s); 200 HP like a player; head ×1.75,
limbs ×0.8 (BalanceConfig's hit zones).

**The HUD** (your FinalWeapons pieces): TEST RANGE (top-left, like CUSTOMIZATION) with a chip in the item's rarity colour and
your cyan name tag; "TRY BEFORE YOU BUY" (locked) or "YOURS · range kills don't count"; the **DPS meter** (your Panel Right
with three ribbons: DAMAGE PER SECOND, TOTAL DAMAGE, HEADSHOTS) top-right; keys LMB Fire · RMB Zoom · R Reload · G Grenade ·
X Ability · T Reset · B Exit; **EXIT** (your red BACK shape) bottom-left; **BUY** bottom-right for a locked item; the class
crosshair (the sniper's charge ring); HP bars and red Ink hit numbers over the dummies.

| # | Moment | What happens | Numbers |
|---|---|---|---|
| R1 | **Arrival** | a Super Jump landing: you fall from 46 studs with an ink trail onto the pad, its marker pulses, you land in a splash; the camera blends from a wide shot to your shoulder | fall 0.55 s Quad In; splash 14 drops + a 3-stud splat; camera 1.1 s InOut Cubic |
| R2 | **HUD in** | everything fades in together | +0.6 after landing, 0.22 Quad Out |
| R3 | **Charge + fire** (the Ink Sniper) | the crosshair's charge ring fills, then the ink beam, a muzzle flash, the recoil | ring = the charge time (0.65 s); beam fades 0.22 s; flash 0.12 s; recoil 0.26 Cubic Out |
| R4 | **A hit** | the dummy flashes, its HP bar drains, a red Ink number pops beside its shoulder and rises, an ink mark stays on it | flash 0.12 s; bar 0.20 Quad Out; number ×1.35 → 1 in 0.25 s, +26 px, 2 s (the running total); headshots 64 px, bodies 48 px |
| R5 | **Splat** (0 HP) | the goo burst, the dummy sinks into its puddle | ball ×4.4 in 0.35 s + 14 drops; sink 0.30 s; 3.2-stud puddle |
| R6 | **Zoom** (RMB) | FOV 60 → 30; on the sniper the scope view (a dark ring) and your avatar hides | 0.22 Cubic Out in, 0.18 out |
| R7 | **Grenade** (G) | the arm throws, the arc, a bounce, the blast at the fuse | arc 0.5 s; the fuse 0.95 s after the throw; blast sphere to 6 studs in 0.45 s, a 5.5-stud splat, 16 drops; 140 → 40 by distance |
| R8 | **Reset** (T) | HP refills, splatted dummies rise from their puddles, the ink fades, the meter goes to 0 | 0.30 Quad Out; rise 0.45 Cubic Out; ink 0.35 s; meter 0.26 |
| R9 | **DPS meter** | live: damage since your first hit ÷ the time (at least 1 s); TOTAL DAMAGE counts; HEADSHOTS | counts 0.30 Quad Out |
| R10 | **EXIT** (EXIT, B, Backspace, or the EXIT pad) | EXIT's red splat; the wipe in the rarity colour; back on Weapons as you left it (same tab, same item, no open motion) | the screen fades in 0.20 under the wipe |
| R11 | **BUY in the range** | the same purchase as M7; the status line flips to YOURS | — |

**Building it (route A, ★ D19):** grow today's showroom try-out (`Showroom.tryOutBundle`, `TestFire`):
1. a `TestRange` model and a `Range` scene (like `Showroom.Scene`, its own lighting preset, undone on exit);
2. local movement: a client walker like `LobbyWalk` driving your display puppet (or `FpsViewModel` in first person);
3. firing through `Showroom.TestFire` (the gun's real `WeaponConfig` / `BalanceConfig` numbers and the match's visuals);
4. a new client `RangeDummies` module: hurtboxes with `Shared/Weapons/HitZones`, 200 HP, the match HUD's `HitInk` numbers,
   `GooBursts` on 0 HP, reset on T;
5. the grenade and abilities through their client sims (`BombSim`, `ThrowMath`, `TidalSlamSim`, `InkTempestSim`);
6. the HUD as a `Range` frame inside `GunPreviewScreen` (Menu 44): no 26th screen, no spec count changes (D20);
7. exits: EXIT / Esc / Backspace / B / the pad → `closeRoom` → back to Weapons as it was.
No remote, no profile write, no anti-cheat surface. Route B (a real practice server: a reserved-server "Practice" queue with
`NoRewards` and idle bots) is the alternative: real hit registration and other players, but a teleport each way and a large
change (D19).

## 6. Scaling: PC, console, tablet and phone

Board rule: the 1920 × 1080 board, AnchorPoint 0.5 / 0.5, scale = min(W / 1920, H / 1080); the background fills the screen.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | your frame exactly | `page/stills/figma_vs_preview.jpg`: your frame and the preview side by side |
| Ultrawide 21:9 | the board centred | BACK and Roblox's top bar stick to the left edge, coins and gems to the right (D16) |
| Console / TV | the board × 0.92 (title-safe) | the focus ring; glyphs LB / RB on the tabs, Y on TEST, X on SKINS, B on BACK |
| Tablet (touch, ≥ 500 pt tall, 1067 × 800) | three columns | cards × 0.72 (3 rows, they scroll), the gun 290 × 300, TEST 210 × 64, the stats × 0.6 with short labels (DPS / DAMAGE / HEADSHOT · RPM / RANGE / MODE), side buttons 145 × 56 in a row |
| Phone (touch, < 500 pt tall, 1097 × 507 shown × 1.75 = 844 × 390 pt) | three columns | no CUSTOMIZATION title (D15), tabs 98 × 44 (34 pt), cards × 0.6 (2 rows, they scroll), the gun 330 × 220, TEST 210 × 64 (49 pt), side buttons 145 × 56 (43 pt), stats × 0.6 (values 33 px ≈ 25 pt, labels 18.5 px ≈ 14 pt), BACK 176 × 58 |

**Gamepad graph** (D14): the ring starts on the selected card. ◀ ▶ ▲ ▼ move through the cards; from the last column ▶ goes to
TEST, then the side buttons; ▼ from the grid's bottom goes to BACK. A selects (on the selected card, A opens SKINS). LB / RB
switch tabs. X = SKINS (ALL GUNS in the skins view). Y = TEST. B: PASSIVES open → close it; SKINS view → back to the guns;
else close. In the range: RT fire, LT zoom, X reload, LB grenade, RB ability, Y reset, B exit (the match's own binds).

**Touch:** no hover; a press starts on touch-down; the grid drags (momentum, soft ends); TEST and the side buttons ≥ 44 pt.
In the range, the match's touch controls (stick, fire, jump, grenade) plus an EXIT button.

## 7. Building it (when you say go)

1. **Import** FinalWeapons with `figma-roblox-ui-import --board` (board = `Base Color` `1639:2456`), into
   `StarterGui.UI.Drafts`, then as the `Final` frame inside `WeaponsScreen` beside `Screen` and `Minimal`.
2. **Binder:** `WeaponsScreenFinal` behind today's dispatcher (`Version = "Final"`, the minimal frame kept as the rollback),
   reusing `WeaponsMinModel` / `WeaponsModel` / `LoadoutModel` for items, stats, skins, passives, buy, wear.
3. **Motion:** the `WeaponsMotion` module (§5 as data, switches `InkFx`, `Textures`, `CornerSplats`, `RaritySheen`,
   `TestSplat`, `ClickSplatSide = "Left"`, `SelectSplat = "Click"`).
4. **🆕 small work:** the kills pill and "Lvl" (D6), the side buttons (D12), one-press BUY (D8), the SKINS view (D9), the
   PASSIVES pop-up (D10), the toast, the stale ability texts and the RPG's DPS (D21), the "+" Soon! bubble.
5. **🔧 the Test Range** (§5f route A): `TestRange` model, scene, local walker, `RangeDummies`, sims, the `Range` HUD frame.
6. **Go live** with `roblox-ui-go-live` (swap.lua / rollback.lua, specs, CHANGES.md).
7. **Checks:** the importer's 11 sizes; Studio device emulation (phone 844 × 390, tablet, TV) and gamepad; the user's Player
   (Reduce Motion on must change nothing); specs: tabs × items, rarity colours = ItemRarity, BUY only for locked, SKINS only
   with skins, the wear request, the range never fires a remote and never writes the profile.

## 8. Decisions (★ = chosen: all applied 2026-11-04; the videos show them)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | What opens it? | ★ The lobby's LOADOUT tab (today's route), the minimal frame kept as the rollback | a new WEAPONS tab |
| D2 | What are the cards? | ★ The open tab's items, owned first then by price (today's order); the grid shows what exists | always 9 slots with empty / SOON fillers |
| D3 | Card colours? | ★ Your five = the game's item rarities exactly (`ItemRarity`); skins in the same five | skins in `Rarity.lua`'s colours (coral Legendary) |
| D4 | Mythic? | ★ None yet (your 10-12 pick); you choose its colour when the first Mythic exists | a red #FF3D5E or foil colour now |
| D5 | Copy fixes (§3) | ★ The game's names, prices, stats, coins; 3-D guns with their skins | keep your Ink Blaster art as a cartoon style for every gun (new art) |
| D6 | "Lvl"? | ★ A level from that item's kills: 1 + kills ÷ 5, max 50 (the passive tiers fall at Lvl 3 / 11 / 31) | the mastery tier (I / II / III) · a real weapon-XP system 🔧 · drop the tag |
| D7 | The right stat panel? | ★ FIRE RATE / RANGE / FIRE MODE (today's other three rows) | compare with the gun in your loadout · as drawn (a repeat) |
| D8 | BUY? | ★ One press (prices ≤ 3,500 coins, earned in play) | today's two presses (price → CONFIRM) |
| D9 | Skins? | ★ SKINS shows the gun's looks in the same grid (stars on the tag, the source on locked ones); a click on yours wears it | a separate skins pop-up |
| D10 | Passives? | ★ A PASSIVES pop-up over the stats | move passive picks to the match-join loadout screen · drop them |
| D11 | The SKINS view and PASSIVES pop-up art? | ★ Design both in Figma first; the videos show stand-ins in your frame's style | build the stand-ins as they are |
| D12 | Where do BUY / SKINS / PASSIVES go? | ★ Right of TEST, hidden until usable (your 11-04 rule): SKINS + PASSIVES stacked, or BUY | under TEST · under the kills pill |
| D13 | TEST's splat? | ★ The main action: it wears the splat while selected and lands it on a click (CLAIM's rule); hidden at rest | at rest as you drew it (`TestSplat = "Rest"`) |
| D14 | Gamepad? | ★ The ring on the selected card; LB / RB tabs; A select; X SKINS; Y TEST; B back (passives → skins → screen) | B closes at once |
| D15 | Touch? | ★ Three columns; the phone drops CUSTOMIZATION; cards scroll; short stat labels | the board scaled down (too small: 8 pt labels) |
| D16 | Ultrawide? | ★ Edge pins (BACK + top bar left, coins right), as Missions / Shop / Inventory | everything centred |
| D17 | What can TEST try? | ★ Any item, owned or locked, the grenade and abilities too | owned items only |
| D18 | The wipe into the range? | ★ In the item's rarity colour | the usual lime · your board green |
| D19 | The range: where? | ★ Client-only, grown from the showroom try-out (instant, private, no server) | a real practice server (teleport, bots, large) |
| D20 | The range HUD? | ★ A `Range` frame in `GunPreviewScreen` (no 26th screen) | a new ScreenGui (26 screens; two specs change) |
| D21 | Stale texts? | ★ Fix them: ability lock 20 s / 16 s, key X; the RPG shows sustained DPS 17.5 and COOLDOWN 8 s | keep today's |
| D22 | Range kills? | ★ Never count (kills, quests, XP) | count kills toward mastery |
| D23 | Range contents? | ★ Dummies at 12 / 25 / 50 + one strafing at 35, 200 HP, T resets, a 100-stud mark | add moving targets / a timed challenge later |
| D24 | Corner splat colour? | ★ White (green vanishes on your green board; your splats here are white) | dark #151515 · Missions green |
| D25 | Rarity effects? | ★ Epic and Legendary sweep one sheen when selected; no idle loops | none · a slow idle shimmer on Legendary |
| D26 | Search? | ★ Dropped (no tab has more than 4 items) | keep today's search (/) |
| D27 | Range camera? | ★ Your CAMERA VIEW setting (first or third person) | always third person |
| D28 | SOON abilities? | ★ Dark SOON cards; a press says they're on their way | hidden until they exist |
| D29 | Sounds? | ★ The existing UI cues (E10) | new cues from the SFX plan |

## 9. Files

| Path | What |
|---|---|
| `figma/finalweapons_original.png`, `finalweapons_textured.png`, `finalweapons_picks.png` | your frame before and after the texturing, and after the ★ picks; `figma/upload/` = the gun renders uploaded onto your Render frames |
| `code_map/CODE_MAP.md` | the read-only map of every element to the live code (11-03 / 11-04 mirrors) |
| `preview/finalweapons.js`, `.css` | the engine: `FW.build`, BOARD + `touchGeom`, the Figma paths as SVG `SHAPES`, cards, tabs, centre, stats, side buttons, SKINS, PASSIVES, BUY, switches `FW.INK/TEX/SPLATS/SHEEN/TESTSPLAT/SIDE` |
| `preview/range.js` | the Test Range in three.js (`RG.build`, `snipe`, `grenade`, `reset`, `landing`, the range HUD) |
| `preview/demos.js` | tour, rarities, passives, test, console, phone, scaling + the page's stills |
| `preview/art/` | the background, your Ink Blaster render, the game's gun pictures (`guns/`, from `reference/loadout_inkshot/preview/art`), coins / gems / top bar / lobby captures, `tex/`, `ink/` (from `reference/final_inventory`) |
| `preview/vendor/` | three.js r186 (from `reference/skin_crates`) |
| `kit/`, `tools/render_videos.sh`, `tools/render_all.sh` | the kit; `render_all.sh` renders `test` with the GPU (WebGL), the rest GPU-off |
| `videos/` | the 8 videos + posters; `videos/v1_before_picks/` (and `v0_first_render/`) = earlier renders |
| `page/index.html`, `page/stills/` | the plan page and its stills |
| Ports | 9359 (videos) / 9360 (stills, page checks) |
