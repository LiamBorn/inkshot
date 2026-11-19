# InkShot Loadout: your 3 Figma frames as the in-game Loadout (plan, 2026-10-15)

**Request (user, 2026-10-15, with 3 screenshots and a 15.8 s screen recording):** a detailed plan, with videos, for the
Loadout look in Figma (Splatoon UI → page **InkShot** → groups **InkShotLoadout**, **InkShotLoadoutSelect** and
**InkShotLoadoutLocked**). Players use it to pick, preview and buy guns and abilities.
1. Animate, tween and add effects, with **no slime effects**. When someone opens it, it should drop down like a list,
   showing all the information. ("Settings" and "Equipping Frame" in your message read as copies from the Settings and
   Equip requests; this plan treats them as the Loadout.)
2. Make sure every button works.
3. Home (InkShotLoadout): Primary, Secondary, Utility, Currency (**left alone until you give the word**) and Abilities.
4. Select (InkShotLoadoutSelect): Stats, Search (any weapon or ability), List (all weapons and abilities).
5. Locked (InkShotLoadoutLocked): Stats, Buying, Preview (test the weapon or ability before buying).
6. "If I'm missing any information, make sure it happens": the missing pieces are in §3 (fixes) and §8 (decisions).

**Status (2026-10-15): BUILT + LIVE in WIP** — the hotbar Weapons screen (`StarterGui.UI.WeaponsScreen`, Version
"LoadoutV2") is this Loadout, D1–D18 on their ★ except D14 (phone layout, not built). Record + rollback:
`build/CHANGES.md`; Figma import: `../loadout_inkshot_figma_export/README.md`. (Original plan status: plan + preview +
5 videos; the Figma file was only read while planning.)

**Where things are** (`reference/loadout_inkshot/`)
- Private artifact (page + live preview + the 5 MP4s): https://claude.ai/artifact/2PqL7LZ6nF4owMuNve5W9R
- `PLAN.md`: this file. `code_map/MAP.md`: read-only map of the live weapons, shop, buying, preview and skins code.
- `figma/`: Figma's renders of the 3 groups (`loadout_{home,select,locked}.png`), your screenshots (`../1-3.webp`), the
  page's layer dump (`inkshot_meta.xml`), one tree per group (`tree_*.xml`) and `assets/` (the white art exported per node).
- `frames/`: contact sheets of your recording (`overview.jpg` + one per moment); the video is `design_reference.mov`.
- `preview/`: the preview (`src/loadout.js` engine, `src/data.js` the game's items, `stage.css`); `python3
  preview/bake_art.py && python3 preview/build.py` writes the page.
- `videos/loadout_{open,select,locked,preview,abilities}.mp4`: 1920×1080, 30 fps. `tools/render_videos.sh` re-renders.
- `tools/record.mjs`: headless Chrome on port **9395** (`tools/shot.mjs` 9396; both refuse a port that already answers).

---

## 1. Summary

- **Your three frames become one screen with two pages.** Home (cards + abilities) and Select (the list). "Locked" is
  the Select page showing something you don't own (dim gun, padlock, gold price button, PREVIEW), not a third screen.
- **It replaces today's temporary Weapons screen** (the hotbar **Weapons** button), keeping its name `WeaponsScreen`,
  its layer and its open routes, behind a V1/V2 dispatcher (the Equip v2 and Inventory v2 way). So the 21-screen count
  and its specs don't change, and the temp frame stays in Drafts as the one-step rollback (D1).
- **Opening is a list dropdown** (§6 M1): the title drops, the kills pill unrolls, the stats card unrolls downward and
  its six rows drop in one after another, the gun rises in, the ability tiles pop and the three slot cards rise, about
  0.85 s in all. No ink, no drips, no goo.
- **The page change copies your recording** (R1–R4 below): the cards slide out to the right while the list slides in
  from the left (about 0.2 s), and back the other way. On top of that, picks swap the gun with a slide and a spin, the
  card picture flips to the new colour, and the stat numbers count to the new values with ▲ / ▼ against what you have.
- **Every button works** (§5): slot cards, ability tiles, list tiles, EQUIP, PREVIEW, SKINS / WEAPONS, the gold price
  button (two clicks: SURE?), Search, BACK and the + buttons (still "coming soon", as you asked), by mouse, keyboard,
  gamepad and touch. A "no dead buttons" spec checks the template.
- **Almost everything it needs already exists** (`code_map/MAP.md`): the stat formulas, the two-click buy with server
  pricing (`RequestPurchaseItem`), loadout saving (`RequestSaveLoadout`), per-gun kills, skins, and a showroom that can
  test-fire any gun. The one new path is opening that showroom for a single gun from PREVIEW (D13). No new remote.
- **A few things in the frames need fixing first** (§3, C1–C16): no EQUIP button, the "$1,500,000" price (guns cost
  1,500–3,500 coins), FIRE MODE listed twice, duplicate layer names the importer would trip on, names too long for the
  tiles, gems (they don't exist), Ability 2–3 (nothing behind them yet), and a phone layout.

## 2. Your frames (page InkShot 863:146; each group 1920×1080)

| Group | At | What it holds |
|---|---|---|
| **InkShotLoadout** `880:601` (frame "Loadout" `880:146`) | (2180, 147) | Title "Drum Shotgun", **Total Kills: 1243** pill, coins 2,229,879 + gold "+", gems 21,966 + blue "+", **Weapon Card** (picture + 6 stat rows), big **Render** (368×347), **Ability1-3** tiles (120 px), **PRIMARY / Secondary / Utility** cards (392×150), red **BACK**, version line |
| **InkShotLoadoutSelect** `880:602` (frame "Loadout Weapon Select" `880:396`) | (4200, 147) | Same title, kills, currency, card; bigger Render (451×426); **PREVIEW** (purple) + **SKINS** (blue) buttons; **Search...** field (1108×41); **Weapon List** (1110×160) with 6 tiles of 115 px: LegendarySelected (white outline), Legendary, Epic, **Rare + padlock + "$1,500,000"**, Common, Uncommon, all "Koi Ink" |
| **InkShotLoadoutLocked** `921:2118` (frame `921:2119`) | (4200, −1111) | No title or kills pill; the Render dimmed with a big padlock; gold **$1,500,000** button with a white ring + **PREVIEW**; same list (the first tile is still the outlined one) |

Shared look (sampled from the Figma renders): text is **Fredoka** (FredokaOne in Roblox, as in every import so far) with a
dark outline; the card panel `#171717` with a `#0b0b0b` rim; stat rows `#4a4a4a → #2c2c2c` with a `#535353` edge; the
list panel `#181818`; the search bar `#2e201a`. **The coloured art is white art over a colour layer in Figma** (the tile,
card, slot-card and button "Main Mask" exports come out white), which is ideal for Roblox: one white image per shape,
tinted per tier with `ImageColor3` over a dark frame. The preview bakes those tints (`preview/bake_art.py`).

**Your recording** (`frames/`), a RIVALS-style loadout, measured frame by frame:
- **R1 Home → list:** the clicked slot's card, stats and bench gun switch at once; the bottom cards and the side
  ability column slide out to the **right** while the action buttons, search and list slide in from the **left**,
  about 0.2 s, ease-out. List icons fill in a frame later.
- **R2 Picking a tile:** an instant swap of the gun, the card colour and the stats; the picked tile gets a white outline;
  the button reads EQUIPPED (dark) or EQUIP (bright green). No motion of its own.
- **R3 Back:** the list slides out left, the cards slide in from the right, ~0.15 s, with a small settle.
- **R4 Refused action:** "Legendary weapons cannot be added to your loadout!" pops at the top centre from small to full
  in ~0.1 s; each new one stacks on top and pushes the others down; the oldest shrinks away after ~3 s (6 at most).

## 3. Fixes to draw in a Build copy first (C1–C16)

Your 3 groups stay untouched. M0 (§9) copies them into one **"InkShotLoadout · Build"** frame and draws these.

| # | What | Why |
|---|---|---|
| C1 | **An EQUIP button** on Select for things you own: EQUIP / EQUIPPED (green / grey), PREVIEW, SKINS, centred at x 666 / 872 / 1078 (175×50 each, same style). Utilities and abilities have no skins, so they get EQUIP + PREVIEW at your two spots (765 / 975) (D10) | Your Select frame has PREVIEW and SKINS only, so there's no way to put a gun in your loadout. |
| C2 | **The price button shows coins, not dollars:** coin icon + the real price ("3,000"), the white ring kept; the locked tile shows the same under its padlock | "$1,500,000" reads as real money. Guns cost 1,500–3,500 **coins** (Burst Rifle 1,500, Shotgun 2,000, Sniper 3,000, RPG 3,500). |
| C3 | **Layer names the importer and code can find** (no duplicates): the two buttons both called "Rare" → `EquipBtn` / `PreviewBtn` / `SkinsBtn` / `BuyBtn`; `Counter`/`Icon`/`AddBtn` ×2 → `CoinCounter`, `CoinIcon`, `CoinAdd`, `GemCounter`, `GemIcon`, `GemAdd`; "Group 464 / Energy Drink" → `KillsPill`; the 2 stacked "Title" layers → one `Title`; "UtilityEpic" inside the card → `Picture`; "PrimaryEpic / SecondaryLegendary / UtilityEpic" → `PrimaryCard` / `SecondaryCard` / `UtilityCard` | The import names parts after layers, code finds parts by name, and a child named like a property breaks (the 10-14 lesson). |
| C4 | **Everything inside one frame.** Render, Weapon Card, Title, kills pill and the currency sit *beside* the inner frame in the Select and Locked groups; move them inside | The import builds one ScreenGui from one frame. |
| C5 | **One Tile prototype** instead of six rarity-named frames: white tile art (`Main Mask`) + a `Tint` layer + `Icon` + `Name` + hidden `Selected` (white ring), `Locked` (dark + padlock + price), `Equipped` (green check), `Soon` and `SlotChip` layers | The code clones one tile per item and tints it; hidden layers are how the importer carries states (the Equip v2 way). |
| C6 | **Stat rows that match:** the 6th row FIRE MODE is listed twice; the 5th becomes **RANGE** (your layer is already "Range Row"). Layer names (Skin / Walk Speed / RPM / Body Damage…) are renamed after their text (`Dps`, `Damage`, `Headshot`, `FireRate`, `Range`, `FireMode`); values right-aligned with room for a ▲ / ▼ | The second FIRE MODE shows "14"; names must match for the code. Utilities and abilities use other labels on the same rows (§5.2). |
| C7 | **The Locked frame's outline sits on the locked tile** (it is on the first, gold tile today), and the locked tile keeps its price under the padlock in both frames | The outline marks what you're looking at. |
| C8 | **Locked keeps the title** (the gun's name), only the kills pill hides (you have 0 kills with it) (D11) | Your Locked frame drops both, so you can't see what you are about to buy. |
| C9 | **Tile names that fit:** real names are long ("Ink Burst Rifle"); tiles drop "Ink " (as Equip v2 does) and shrink the text to fit 105 px | "Koi Ink" fits; "Burst Rifle" at the same size doesn't. |
| C10 | **All-caps slot labels:** PRIMARY / SECONDARY / UTILITY | "PRIMARY" is caps, the other two aren't. |
| C11 | **Tile and card colours by tier** (D5/D6): Common grey, Uncommon green, Rare teal, Epic purple, Legendary gold, from your tile art. Guns have no rarity in the game, so the tier is Equip v2's price tier (AK / Pistol / Grenade Common, Burst Rifle Uncommon, Shotgun Rare, Sniper Epic, RPG Legendary; Tidal Slam Rare, Ink Tempest Epic) | The card picture must follow the item; your card is always purple. |
| C12 | **Ability 2 and 3:** a SOON look (your Rain Cloud and Splash icons dimmed, "SOON" under them) (D8) | The game has one ability slot (the Special). The HUD's slots 2–3 are placeholders with your icons. |
| C13 | **Gems:** the gem row shows the real value, 0 (gems don't exist yet), and its + stays "coming soon" (D3, D4) | 21,966 gems is mock data. |
| C14 | **A States board** next to the Build frame: tile hover / selected / equipped / locked / soon / search chip; buttons EQUIP, EQUIPPED, SURE?, IN CRATES / IN BUNDLE, SOON; search focused / typing / "Nothing matches"; a toast line (white / green / gold / red); the try-out banner and its BUY | The import reads states from hidden layers. |
| C15 | **A passives strip** on the Select card (D9): three small round badges (I, II, III) along the picture's bottom edge, locked ones showing "10 / 50 / 150 kills" | Passives are live (2 equipped per gun) and the Weapons screen they live on today is being replaced. |
| C16 | **A phone version** (D14): list 2 rows high and full width, the card as a slide-up sheet, slot cards 3 across at 0.8× | 1920-wide rows don't fit a phone's 16:9 safe area with Roblox's top bar. |

## 4. What the live game has today (`code_map/MAP.md`)

- **Screen:** `StarterGui.UI.WeaponsScreen` (temp native frame since 10-13) with binder `LobbyController.Screens.WeaponsScreen`
  and the pure `WeaponsModel` (rows, buttons, stats with ▲▼ deltas, skins, passives, kills). Opened by the lobby
  hotbar **Weapons** button (`actions.Open("Loadouts")`). Menu layer, DisplayOrder 41, the SPAWN splat **OpenWipe**.
- **What can be bought** (all coins; ItemCatalog):

| Slot | Items (price) |
|---|---|
| Primary | Ink AK (free starter), Ink Burst Rifle **1,500**, Ink Shotgun **2,000**, Ink Sniper **3,000** |
| Secondary | Ink Pistol (free starter) |
| Utility | Ink Grenade (free starter), **Ink RPG 3,500** (the RPG is a Utility) |
| Ability (the Special) | Tidal Slam, Ink Tempest (both free from level 1) |

- **Stats** (WeaponConfig, the game's own formulas): AK 340 DPS / 34 / 60 / 600 RPM / 64 studs / AUTO; Burst Rifle 273 /
  40 / 70 / 409 / 77 / BURST; Shotgun 213 / 16×8 / 24×8 / 100 / 36 / PUMP; Sniper 133 / 120 / 210 / 67 / 138 / CHARGE;
  Pistol 213 / 32 / 56 / 400 / 59 / SEMI; RPG 107 / 150 / 150 / 43 / 98 / SINGLE. Grenade: 140 → 40 damage, 12-stud
  blast, 50 ink, fuse 0.95 s. Tidal Slam: leap + slam 360 → 110, 20.8 studs. Ink Tempest: storm cloud 68 / s, 13.6
  studs, 6.5 s. Both Specials lock 5 s after each use.
- **Buying:** `RequestPurchaseItem {ItemId, SkinId?}`; the server sets the price, re-checks inside the profile update,
  answers `Notify PurchaseResult`; refusals have texts ("Not enough coins", "You already own it"...). Two presses today.
- **Owning:** a gun is owned only by its own copy (a crate skin doesn't own its gun). Specials are owned by level.
- **Skins:** 48 crate skins + 2 Koi bundle skins; **no coin skins**. Skins equip into the loadout (`Skins[slot]`).
- **Kills:** `profile.WeaponKills[itemId]`, added at match end (not live).
- **Preview:** `LobbyController.Showroom` test-fires any gun on the client with its real numbers (no remote, no ownership
  check) but opens only from the bundle card, with bundle buttons on its HUD.
- **Gems don't exist** (every counter shows 0). Nothing shows the version, region or ping today.

## 5. Every button, and what makes it work

### 5.1 Home (InkShotLoadout)

| Button | Mouse / touch | Keyboard | Gamepad | Does |
|---|---|---|---|---|
| PRIMARY / SECONDARY / UTILITY card | hover = the card, title, kills and big render show that slot's item; click / tap = open its list | ← / → between cards, Enter | d-pad, A | goes to Select (M2) |
| Ability 1 tile | same | same | same | opens the abilities list (the Special) |
| Ability 2 / 3 tiles | click / tap | Enter | A | toast "Ability slots 2 and 3 open when new abilities arrive" (D8) |
| Coin + / Gem + | click / tap | – | – | unchanged: "coming soon" (your instruction; a currency frame comes later) |
| BACK | click / tap | Esc, Backspace | B | closes the Loadout, back to the lobby (M12) |

### 5.2 Select (InkShotLoadoutSelect) and Locked (InkShotLoadoutLocked)

| Button | Mouse / touch | Keyboard | Gamepad | Does |
|---|---|---|---|---|
| A list tile | click / tap | ← / → | d-pad ← / → | shows that item (M4): title, kills, card picture, stats with ▲ / ▼ against your equipped one, the big render |
| EQUIP | click / tap | Enter | A | puts it in this slot of your **selected loadout** (`RequestSaveLoadout` through the existing `editLoadout` / 1 per second); EQUIPPED after (M7) |
| PREVIEW | click / tap | – | X | the try-out room (§5.4) |
| SKINS / WEAPONS | click / tap | – | Y | the list becomes this gun's skins / back to the guns (M8) (K stays Settings) |
| Gold price button (Locked) | click twice: price → **SURE?** (2.5 s) → buy | Enter twice | A twice | `RequestPurchaseItem`; bought → padlock bursts, coins count down, EQUIP (M6); refused → shake + red toast with the server's reason |
| IN CRATES / IN BUNDLE (a locked skin) | click | Enter | A | toast where it comes from ("Drops from the Koi Crate", "Comes with the Koi bundle (Shop)") |
| SOON (Rain Cloud / Splash) | click | Enter | A | toast "More abilities are on the way" |
| Search field | click / tap | `/` focuses, type, Esc clears | d-pad ↑ to the field, A opens the on-screen keyboard | filters as you type (§5.3) |
| List (scroll) | wheel, drag on touch | ← / → follow the pick | d-pad | slides when there are more than 8 tiles |
| BACK | click / tap | Esc, Backspace | B | back to Home (M3); from skins it first returns to the guns |

**Card rows per kind** (6 rows, your style):
- guns: DAMAGE PER SECOND, DAMAGE, HEADSHOT DAMAGE, FIRE RATE, RANGE, FIRE MODE (the RPG in Utility uses these too);
- the grenade: DAMAGE, BLAST RADIUS, INK COST, THROW SPEED, FUSE, TYPE;
- abilities: EFFECT, DAMAGE, AREA, LASTS, LOCK AFTER USE, KEY.

▲ / ▼ only where higher (or lower) is clearly better (DPS, damage, fire rate, range; ink cost and fuse the other way).
The numbers come from `WeaponsModel.stats` / `WeaponStats.rows` (passives that change them show their delta, as today).

### 5.3 Search ("search any weapons or abilities")

- Searches **every** weapon and ability, not only the open slot (D7): this slot's matches stay in place, matches from
  other slots slide in at the end with a small slot chip (SECONDARY, UTILITY, ABILITY). Picking one moves the screen to
  that slot, so EQUIP puts it where it belongs. "N found" sits at the right of the field; no hits shows
  "Nothing matches "xyz"".
- In skins mode it searches the skins.
- Built from the admin dashboard's pieces: `DashView:_bindText` (a runtime TextBox over the Figma placeholder,
  `ClearTextOnFocus = false`) and `PanelModel.matchTier` / `rank` (exact, prefix, word start, substring). The lobby's
  key handler already ignores keys while a TextBox has focus (WASD and the Equip CAS are re-checked, MAP §I).

### 5.4 PREVIEW: try it before you buy

- Opens the **existing showroom** (`LobbyController.Showroom`) with a one-item list `{ItemId, SkinId}`: your character
  holds the gun in the room above the map, **test fire** (client only, the gun's real numbers, no damage), **V** cycles
  Front / Shoulder / Item, the Item view spins and drags. Works for owned and unowned guns.
- A **try-out mode** of its HUD (`GunPreviewScreen`): the banner "PREVIEW · TRY IT BEFORE YOU BUY" (or "YOU OWN THIS"),
  the key bar, and the gold **price button** (two clicks, same buy) instead of the bundle's price and gift buttons.
  BACK / Backspace returns to the same page of the Loadout.
- Abilities: PREVIEW plays the Special in the room (Tidal Slam's slam, Ink Tempest's cloud) on a dummy target (D13).
- Needs: `openRoom` without a `BundleId` (typed required today, used only for state and debug: checked live first).

### 5.5 Messages (toasts at the top centre, your recording's stack)

| When | Text | Colour |
|---|---|---|
| bought | "Ink Shotgun unlocked!" | gold |
| equipped | "Equipped to PRIMARY" / "Equipped to ABILITY 1 (your Special)" / "Rice Paper skin on Ink AK" | green |
| not enough coins | "Not enough coins · you need 400 more" | red |
| other refusals | the server's reason (the existing `PURCHASE_REASONS` texts) | red |
| locked skin | "Drops from the Koi Crate" / "Comes with the Koi bundle (Shop)" | gold |
| + buttons, SOON | "Coin & gem store: coming soon", "More abilities are on the way" | white |

## 6. Motion and effects (all in the preview and videos; none use ink or slime)

Rule from the live code: screen fades restore the transparencies they recorded, so in Roblox the motion uses **Size,
Position, UIScale, Rotation, ClipsDescendants reveals and colour**, never a transparency set during the first Step.

| # | Moment | Motion (times from the preview) | In Roblox |
|---|---|---|---|
| M1 | **Open = list dropdown** | backdrop fades in (0.22 s); title drops 70 px with an overshoot (0.36 s); the kills pill unrolls from the middle (0.26 s); coins and gems slide in from the right 70 ms apart; **the stats card unrolls downward (0.32 s), its picture pops (0.82 → 1), then the 6 rows drop in one by one, 50 ms apart (0.22 s each)**; the gun rises 40 px and grows (0.8 → 1); the ability tiles pop left to right (60 ms apart); the slot cards rise 120 px with a bounce (70 ms apart); BACK slides in from the left; the version line fades in. About 0.85 s | clipping frames whose `Size` grows (rows, card), `Position` / `UIScale` tweens, started from the open wipe's `OnReveal` (D15) |
| M2 | **Home → Select** (R1) | the cards and abilities slide out to the right (1300 px, 0.22 s, ease-in); 60 ms later the buttons, search and list slide in from the left (0.32 s, slight overshoot); the big gun grows from 368×347 to 451×426 (0.3 s); the tiles pop in 30 ms apart | `Position` tweens on two holder frames; render `Size` |
| M3 | **Select → Home** (R3) | the reverse; a slot whose item changed **flips** (0.3 s) with a white flash | `Size.X` flip (UIScale is uniform), flash frame |
| M4 | **Pick a tile** | the tile squashes and pops; the white outline moves to it and breathes; the old gun slides out 60 px left and fades, the new one slides in from the right with an 8° tilt and a pop (0.3 s); the card picture flips to the new colour (0.24 s); the title pops; stat numbers count to the new values (0.32 s, 30 ms apart) and rows that change flash; ▲ / ▼ fade in; the kills number counts | ViewportFrame model swap (two frames cross over), `NumberValue` tweens for numbers |
| M5 | **Locked item** | the gun greys and darkens (0.22 s); the padlock drops onto it with a bounce (0.36 s); the kills pill closes; the gold button has a white ring and a shine sweep every 2.2 s | ViewportFrame `ImageColor3` + `Ambient`; padlock ImageLabel; the existing `UiFx.Shine` |
| M6 | **Buying** | 1st click: SURE? and a pulse for 2.5 s. Not enough coins: the button shakes (0.36 s), the coin number flashes red, the coin + pulses, red toast. Bought: coins count down (0.7 s) with a red "−2,000" floating up, the padlock bursts (×1.5, a spin, 8 white shards), the gun flashes white and gets its colour back, the tile's padlock pops off, the button becomes EQUIP, gold toast | button `Position` shake; shards are small frames; numbers via `NumberValue` |
| M7 | **Equip** | the button squashes and turns EQUIPPED (grey); a green check pops onto the tile; green toast; on Home that slot card flips | – |
| M8 | **Skins** | the tiles turn edge-on and back (30 ms apart) into the skins; the button becomes WEAPONS; the title reads "Ink AK · Rice Paper"; the gun and the picture take the skin's look | `Size.X` flip per tile; `SkinLook.apply` on the ViewportFrame model |
| M9 | **Search** | the field gets a white ring and a blinking caret; tiles that stop matching shrink away (0.14 s), the rest slide over to close the gaps (0.22 s), hits from other slots slide in with their slot chip | `UIScale` + `Position` per tile |
| M10 | **Toasts** (R4) | top centre under the kills pill; each pops from 30 % (0.16 s), newer ones push older ones down 46 px, each lasts 2.6 s then shrinks and fades (0.3 s); 4 at most | a small toast stack (no lobby toast module exists; `Common.notice` is single-line) |
| M11 | **Hover / select** | tiles lift 5 px, ×1.06, a sheen; slot cards lift 10 px, ×1.035, white outline, and the left card shows that slot; ability tiles lift 6 px; buttons ×1.05; the + turns 90°; BACK ×1.05 | `UiFx.Button` (HoverScale / PressScale) + a white outline frame |
| M12 | **Close** (BACK on Home) | everything folds in reverse order, about 0.45 s: rows roll up, cards drop away, the title lifts | reverse of M1 |
| M13 | **Idle** | the gun bobs 6 px (3.2 s) and sways 1.6° (4.4 s); the selected outline breathes; the price / EQUIP shine every 2.2 s | `WeaponPreview` `Layout.Sway` |
| M14 | **PREVIEW** | the Loadout sinks 60 px and fades (0.3 s), the room fades in with a slight zoom, the banner drops (0.34 s), the gun rises; test fire = kick, muzzle flash, crosshair bloom, hit marker; V moves between views (0.35 s) | in the game this is the showroom's own TV-on transition and its TestFire |
| M15 | **Sounds** | the lobby's existing cues: hover tick, click, page swoosh, equip, buy (the Confirm sound), refused (error), toast pop | `UiFx.PlaySound` / `Sounds` |

## 7. Devices and places

- **Lobby only** (guns can't be bought mid-match; the Equip frame handles picking at respawn).
- **PC 16:9 / 16:10 / ultrawide:** authored at 1920×1080, `UIAspectRatioConstraint`, centred; checked at 11 sizes on import.
- **Console:** the gamepad column of §5; the focused tile / card has the white ring; LB / RB switch slot from the list.
- **Phones** (C16, D14): list two rows high, the card as a slide-up sheet (tap the title), slot cards at 0.8×; the
  search opens the phone keyboard.

## 8. Decisions (★ = recommended; the preview and videos show the ★ choices)

| # | Question | Options |
|---|---|---|
| D1 | Which screen does it replace? | **★ A** today's temp **WeaponsScreen** (hotbar Weapons), same name, V1/V2 dispatcher, temp frame parked as rollback · B a new screen beside it (22 screens: count specs change, and no free Menu DisplayOrder is left) |
| D2 | The Shop (WeaponShopScreen) | **★ A** stays for bundles and crates; guns are bought in the Loadout · B retire its gun pages too |
| D3 | Gems (they don't exist) | **★ A** show the real 0 with the + "coming soon", as the lobby does today · B hide the gem row until gems exist |
| D4 | The + buttons | **★ A** unchanged ("coming soon") until you give the word for a currency frame · B open the bundle card |
| D5 | Tile colours (guns have no rarity) | **★ A** Equip v2's price tiers with your tile art · B add a rarity to each gun in ItemCatalog · C one colour per slot (blue / yellow / purple like the slot cards) |
| D6 | Legendary colour | **★ A** your gold on these tiles; the game's Rarity (coral red Legendary, used by skins and crates) stays · B change Rarity's Legendary to gold everywhere |
| D7 | Search scope | **★ A** every weapon and ability, other slots marked with a chip (your text) · B only the open slot (like the recording) |
| D8 | Ability 1-3 | **★ A** Ability 1 = the Special (Tidal Slam / Ink Tempest, as today); 2-3 show SOON with your Rain Cloud / Splash icons · B design 2 more abilities now (gameplay work, keys, HUD) · C put passives in 2-3 |
| D9 | Passives (live: 3 per gun, 2 equipped) | **★ A** three small badges on the Select card (C15) · B leave them out (they keep working with what's saved, but can't be changed) |
| D10 | Equipping | **★ A** the EQUIP button (C1) · B clicking a tile equips at once |
| D11 | Locked page | **★ A** keep the title, hide the kills pill · B exactly as your Locked frame (no title, no kills) |
| D12 | Buy confirm | **★ A** two clicks (SURE?), as the game does today · B a confirm pop-up · C one click |
| D13 | PREVIEW | **★ A** the existing showroom with one item and a try-out HUD (test fire, views, buy from there; abilities play on a dummy) · B a turntable inside the Loadout only (no firing) |
| D14 | Phones | **★ A** C16 layout · B the PC layout scaled down |
| D15 | The SPAWN splat wipe on open (live on WeaponsScreen since 10-13) | **★ A** keep it, as you asked then; the dropdown starts as the hole opens · B no wipe (strictly no ink) · C the short "Reveal" wipe |
| D16 | The big gun | **★ A** the real 3D model in a ViewportFrame (`WeaponModels.clone` + `WeaponPreview`: drag to spin, skins applied) · B your 2D renders as images (like Equip v2) |
| D17 | Version line | **★ A** live: "v<place version> (BETA) • <your country> • <ping> ms" (Roblox can't tell the server's region, so it's your country) · B hide it |
| D18 | Loadouts 1-4 | **★ A** the Loadout edits your selected loadout; switching 1-4 stays on the Equip frame · B add 4 pips under the title |

## 9. How it gets built (only when you say so)

**M0 Figma.** Copy the 3 groups into **"InkShotLoadout · Build"** (one 1920×1080 frame: Home and Select as two layer
groups over the shared header, card and render) and draw C1–C16 plus the States board. Your groups stay as they are.

**M1 Import.** `figma-roblox-ui-import` skill → `StarterGui.UI.Drafts.WeaponsScreen_InkShot`: white art + tint layers,
the Tile / Row / Button prototypes, the card, the header, the render area (a ViewportFrame slot), the search field,
the toast line; the mock background kept as the screen's backdrop, the Roblox top bar skipped. Checked at 11 sizes.

**M2 Model.** `LobbyController.LoadoutModel` (pure, beside `WeaponsModel`, which it reuses for rows, buttons, stats,
skins, passives and kills): pages, the list order with search (`matchTier` / `rank`), tiers, the ▲ / ▼ arrows, the
button for each state, toast texts. Specs first.

**M3 Binder.** `LobbyController.Screens.WeaponsScreenV2` (+ `LoadoutMotion` for §6) behind a dispatcher
`Screens.WeaponsScreen` (V2 when the template has `Screen.Home`, else today's binder as V1). It keeps the binder API
(`Refresh`, `PlayIntro`, `SetCategory`, `CycleTab`, `Select`, `GetSelection`, `SetCurrency`, `Step`, `Notice`,
`SetInkColor`, `GetDefault`, `Inspect`, `Destroy`) and the `weaponsUi.Call` containment, so LobbyController (at its
200-local limit) needs no new top-level locals. DevBridge verbs `Page / Pick / Press / Search / State` for playtests.

**M4 Preview path.** `openRoom` takes a one-item list without a bundle; `GunPreviewScreen` gets a try-out mode (banner,
price button, no gift / offer); BACK returns to the same Loadout page. Specials play on a dummy.

**M5 Go live.** `roblox-ui-go-live` skill: today's temp template → `Drafts.WeaponsScreen_Temp2`, the new one becomes
`StarterGui.UI.WeaponsScreen` (screen count stays 21), `swap.lua` / `rollback.lua`, CHANGES.md.

**M6 Specs.** New: `Lobby/LoadoutModel` (pages, search, tiers, buttons, arrows), `Lobby/WeaponsScreenV2` (template
contract + **no dead buttons**: every GuiButton has a handler), `Lobby/ShowroomTryOut`. Updated: `Lobby/WeaponsScreen`
(runs on the parked V1), `LobbyScreens`, `LateScreens`, `OpenWipe`, `UiTemplatesLive`. Suites through the async runner.

**M7 Playtest.** Lobby: Weapons opens with the dropdown; every card, tile, button, search, skins; buy with the Studio
profile (admin `give <p> coins n`), refused buy, PREVIEW test fire + buy inside, equip and respawn with it in a DEV
match; gamepad and touch through the device overrides; rejoin keeps the loadout. Then CHANGES.md.

**Risks**
- LobbyController is at Luau's 200-local limit and branches on screen names in ~6 places: the dispatcher keeps the name
  so none of those change.
- The shared lobby files were edited by five sessions since 10-13 (Weapons, Inventory, Equip, Equip v2, Admin): pull
  with checksums before every push; the local copies of LobbyController / Hud / LobbyFlow / InputRouting are stale.
- The showroom was built for bundles: a gun with no skins or an unowned gun was never opened there (checked first in M4).
- Tween-timing specs fail while Studio isn't drawing (known; not code).

## 10. Videos (`videos/`)

| File | Length | What it shows |
|---|---|---|
| `loadout_open.mp4` | 17.5 s | the lobby's WEAPONS button opens it (the list dropdown), hovering the slot cards and abilities, SOON slot, the + buttons, BACK folds it away |
| `loadout_select.mp4` | 27 s | PRIMARY → the list slides in; picking guns (swap, flip, counting stats, ▲ / ▼), arrow keys, searching "pis" finds the Pistol from another slot, SKINS, equipping Rice Paper, a crate-only skin, back |
| `loadout_locked.mp4` | 21.5 s | a new player with 2,600 coins: Sniper 3,000 → SURE? → refused (shake, red toast); Shotgun 2,000 → SURE? → bought (padlock bursts, coins count down) → EQUIP → PRIMARY flips |
| `loadout_preview.mp4` | 20 s | PREVIEW on the locked Sniper: the try-out room, test fire, V views, buying from inside, back, EQUIP |
| `loadout_abilities.mp4` | 16 s | Ability 1's list, Ink Tempest's rows, EQUIP, the SOON abilities, back: ABILITY 1 flips, slots 2-3 say SOON |

The videos start in the lobby or on the open screen; the open wipe (D15) is left out so the dropdown is easy to see. The
lobby picture, the Roblox top bar and the try-out room picture are mock-ups for context; the guns are renders of the
game's own models (from the Equip plan), and the skin looks are colour stand-ins for the placeholder crate looks.
