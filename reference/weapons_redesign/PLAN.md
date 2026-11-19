# WEAPONS: the screen that replaces InkShot's Loadout frames

*Plan for review, 2026-10-13. Nothing in the game has been changed.*

| What | Where |
|---|---|
| Interactive preview (private page) | https://claude.ai/artifact/6xVbmeQk4R7c11sUSCKxtP (source `preview/`; serve it with `python3 -m http.server 8872` from `preview/`, since modules don't load from file://) |
| Reference video (the user's, 34 s, RIVALS weapons screen) | `video/reference.mov`; frames + sheets in `frames/` |
| Fresh copy of every WIP script (1,325, 2026-10-13 17:40) | `code/mirror/` (Studio bridge `code/server.py`, port 8871) |
| Gun meshes + palette textures exported from Studio | `mesh/` (`mesh/data_dump.json` = skins, crates, rarity, specials, grenade) |
| Preview screenshots | `shots/` |

---

## 0. In one minute

One new screen, **WEAPONS**, replaces both Loadout frames (`LoadoutScreen` = the 4 loadout cards, `LoadoutEditScreen` = the per-loadout editor). The lobby hotbar's **Loadout** button becomes **Weapons** (same blue jelly, same gun icon).

![opening](shots/v1_open.jpg)

- **Four category tabs: PRIMARY · SECONDARY · UTILITY · ABILITIES.** Each tab shows the item you have equipped in that slot, an owned/total count, and a red "!" when something in it is new or affordable.
- **Left, the arsenal list.**
  - Every weapon of the category, with its real 3-D render, class, fire mode and kills.
  - States: ✓ EQUIPPED, owned, or for sale (a gold coin price chip and a padlock, dark silhouette render).
  - On top, **LOADOUT 1 2 3 4** pips. The 4 saved loadouts stay, and the pips replace the old loadout-cards page.
- **Centre, the stage.**
  - The real gun model, big, on a team-ink puddle, with a slow sway and drag to spin.
  - Picking another gun makes the old one **dive into the ink** and the new one **surface with a spin and a splash**.
  - A locked gun is a dark ink silhouette behind a glossy **bubble padlock** with a hanging price tag.
- **Right, the info card** (the shop's StatsCard, grown):
  - name, class chip and a **KILLS** chip with your all-time kills with that gun;
  - a **MASTERY** bar toward the gun's next passive;
  - **the five stats you asked for: Damage Per Second, Damage, Head Damage, Fire Rate, Fire Mode**, with comparison bars and a small extras line (magazine, reload, range);
  - **PASSIVE ABILITIES**, 3 per gun;
  - one action button: EQUIP / EQUIPPED / BUY / CONFIRM / NEED.
- **Bottom, the skins tray.**
  - Every skin of the gun: Default, owned ones, then locked ones by rarity.
  - Each tile shows rarity stars and colour, a padlock or a check, and a NEW badge.
  - Clicking **any** skin paints it onto the gun (a skin-coloured splat wipes over it) so you can see it before you own it. An owned skin equips; a locked one says where it comes from (which crate, or the Robux bundle).
- **Buying happens right here**, with the shop's existing two-press confirm (BUY → CONFIRM, 3 s window). It ends in an unlock celebration: coins fly to the gun, the bubble pops, the silhouette floods with colour, and the gun hops under an **UNLOCKED!** stamp.
- **It moves like the rest of InkShot.**
  - The SPAWN splat wipe opens it, then sections land with the InkSplat presets (Splat / Panel / Stamp / Dot at TimeScale 4).
  - Feedback is full speed: UiFx hover 1.04 / press 0.95 and the lobby's 0.93→1.06→1 press.
  - Ink bursts and droplets on every confirm; count-ups on coins, kills and stats.
- **New system: passive abilities.** Each gun has 3 small perks (e.g. Ink AK: Quick Mag, Steady Grip, Deep Mag). They unlock with kills on that gun (10 / 50 / 150), and you equip 2 per gun. This is the only new data the screen needs. Everything else already exists in the game.

---

## 1. The reference video, and what we take from it

The clip shows **RIVALS'** weapons screen (34 s, 54 fps; frames in `frames/`):

| In the clip | Seen at | What InkShot does instead |
|---|---|---|
| Left list grouped by category (Primary / Secondary / Melee…), locked names with padlocks, rarity-styled names, red "1" badges | 0–15 s | Category **tabs** plus a list of big rows with real renders, price chips and kills. InkShot has 7 guns + 2 specials, so tabs keep each list short and every gun visible without scrolling. |
| The big weapon model swings in from the lower left on every switch | 2.1–2.4 s, 4.3–4.6 s | The gun **dives into / surfaces from the team-ink puddle** (squid-style), with droplets and a ripple. |
| Locked weapon: gold chains + a padlock over a black silhouette | 2.5–4.1 s | Ink **silhouette + bubble padlock + price tag**, with ink drips oozing off the bubble. |
| Right column: name + bullet description, a weapon **level bar** ("Level up now! 8 keys", "Reward at Level 50"), Contracts / Overview / Statistics | 0–24 s | **KILLS chip + MASTERY bar** (kills → passives), the **5 stats** always visible (no toggles), the description lives in a tooltip. Contracts and Statistics are "later" items (D15). |
| "Unlock now! 15 keys", "Free Trial (play 1 duel)", "Try out for free!" | 3 s | **BUY ⦿ price** → CONFIRM, plus an optional **TEST FIRE** button that opens the existing showroom room with that gun (D10). |
| Bottom bar Leave · Skin · Wrap · Charm · Finisher; the skin row with None / Random / NEW / locked tiles | 25–28 s | One **skins tray**, always visible. InkShot skins are recolours (`SkinLook`), so there is one row, not four. |
| Lobby "Weapons" button with "Unlock your new weapon now!" | 30 s | The hotbar **Weapons** blob keeps its count badge, and gets a red **!** when a gun becomes affordable. |

---

## 2. What exists today (the parts this plan builds on)

From the mirror (`code/mirror`) and three code audits (2026-10-13):

- **Screens:**
  - `StarterGui.UI.LoadoutScreen` (Figma Group 357) and `LoadoutEditScreen` (Group 362). Their binders are `LobbyController.Screens.LoadoutScreen` / `LoadoutEditScreen`.
  - `WeaponShopScreen` (Group 364: tabs, OWNED / FOR SALE grid, StatsCard, BUY / CONFIRM).
  - `GunPreviewScreen` + `LobbyController.Showroom` (the bundle inspect room with test fire).
  - Flow: `LobbyController.LobbyFlow` screen ids `Lobby`, `Loadouts`, `LoadoutEdit`, `Shop` (the Picker mode opens only from the editor). `ScreenPolicy`: Menu layer, Pop, `OpenWipe = true`.
  - The lobby hotbar (`Screens.LobbyScreen.Hud`) opens `Loadouts` and `Shop`.
- **Data** (profile schema **v8**):
  - `Loadouts[1..4] = {Primary, Secondary, Utility, Special, Skins{slot}}` and `SelectedLoadout`. Requests are `RequestSaveLoadout` / `RequestSelectLoadout`, answered with Notify `LoadoutResult`.
  - `Inventory.Items` holds owned guns and skins (one copy each). `Currency` is the coins. **Gems don't exist** (the UI shows 0, "+" is "soon").
  - **`WeaponKills = {[itemId] = n}`** has been saved since v5, at match end. It counts weapon and grenade kills, never specials. The client reads it with `ProfileAdapter.kills(data, id)`. Its only consumer today is the showroom HUD's chip.
  - Player `Level` / `Xp`. **No per-weapon level exists.** Levels unlock no guns today: guns are bought with coins, and both specials are level 1.
- **Buying:**
  - `RequestPurchaseItem {ItemId, SkinId?}` → `Inventory:Purchase` (`Arsenal.purchasePlan`: UnknownItem, NotForSale, AlreadyOwned, InsufficientFunds, …) → Notify `PurchaseResult`.
  - The client side is `ShopModel.press` (Confirm window 3 s, Pending timeout 8 s, 1 s throttle).
  - Prices: Burst Rifle 1,500 · Shotgun 2,000 · Sniper 3,000 · RPG 3,500. The AK, Pistol and Grenade are free starters.
- **Skins:**
  - Recolours of each gun's two halves (`Ivory`, `Dark`: Color, Material, Reflectance), plus optional `Decor` parts, drawn by `Shared.Weapons.SkinLook`.
  - There are 50 skins: 48 from crates (Street Paint, Neon Arcade, Cosmic Vault, Koi) and the 2 Koi bundle skins (Robux, product id still 0).
  - Per gun: AK 13, Pistol 10, Shotgun 8, Sniper 8, Burst Rifle 7, RPG 4, **Grenade 0**.
  - No skin is sold for coins. Rarity tiers: Common (180,186,196), Uncommon (112,214,120), Rare (90,160,255), Epic (184,110,255), Legendary (232,96,104).
- **Abilities:**
  - The loadout's `Special` is Ink Tempest (storm cloud, 68 dmg/s for 6.5 s, radius 13.6) or Tidal Slam (leap + slam, 360 → 110, ×0.25 damage taken).
  - `SpecialService` puts a 5 s lock after each spawn and use.
  - The HUD's AbilityBar slots 2–3 are **placeholders** ("abilities the game doesn't have yet").
- **Passives:** **nothing exists** beyond the editor's two "soon" buttons (`Passives.Passive1/2Btn`, "PASSIVE ABILITIES!" in Group 362).
- **Stats:**
  - `LobbyController.WeaponStats` already computes the card's numbers (DPS = damage × pellets × rate; head = ×1.75 rounded, shotgun ×1.5, rockets ignore zones; burst / charger rate formulas).
  - The preview uses the same formulas. The numbers match the live card: AK 340 / 34 / 60 / 10 per s / Auto.
- **Motion kit:** `Client.UI.InkSplat` (presets, TimeScale 4), `UiFx` (buttons, drips, Ooze, Shine), `SplatWipe` / `UiScreens.OpenWipe`, `HudMotion`, the lobby's `Hud.Motion`, and `StatsCard`'s count-ups (§6).

---

## 3. Layout

Design canvas 1920×1080, every GuiObject anchored at 0.5,0.5 (the standing rule), the whole content below Roblox's top bar (`Common.fitScreenTopbar(gui, {})`, root mode).

| Part (template name) | Design box (x, y, w, h) | Notes |
|---|---|---|
| `Screen.Heading` (splash art + `Title` "WEAPONS") | 40, 46, 520, 201 | The LOADOUTS splash art (357's R59), with FredokaOne 88 rotated −5°. **Never name it "Header"** (LobbyLayout rule). |
| `Screen.Tabs.PrimaryBtn / SecondaryBtn / UtilityBtn / AbilitiesBtn` | from 604, 72; each 214×64, 18 px apart | The shop tab face. Selected = the lime look read from the template. Children: `Icon` (equipped item render), `Title`, `Count` chip, `Badge`. |
| `Screen.Currency.Gems / Coins` | 1560, 30 / 108; 326×66 | Same parts as every lobby screen. |
| `Screen.Arsenal` (jelly art + `Panel`) | 34, 176, 486, 790; panel 398×702 | The shop's left jelly frame. Inside: `Loadouts.Pip1–4`, a `Heading` line ("PRIMARY 2/4"), and `List` with `Row1–N` (110 px rows, 122 apart): `Render`, `WeaponName`, `Sub`, `Chip` (EQUIPPED / price / kills), `Lock`, `Check`, `Badge`. |
| `Screen.Stage` | 520, 150, 880, 790 | The `WeaponPreview` ViewportFrame plus overlays: `Lock` (bubble + padlock + price `Tag` + `Drip1-3`), `Emblem` (abilities), `Ribbon` (skin name and stars), `Hint` ("Drag to spin"), `TestFireBtn`. |
| `Screen.Card` (jelly art + `Panel`) | 1376, 160, 528, 790; panel 436×700 | The shop's StatsCard art grown. Contents in §4.4. |
| `Screen.Skins` (tray) | 540, 948, 828, 118 | `Label` ("SKINS 4/14"), `Strip` (a ScrollingFrame: `Skin1–N` tiles 88×76 + name), and `PrevBtn` / `NextBtn`. |
| `Screen.BackBtn` | 33, 970, 300, 83 | The red jelly BACK. |
| `Screen.Notice` | centred at 960, 875 | `Common.notice`. |

Phone check: the same proportional scaling as every lobby screen (11-size probe like `group364_export/probe.lua`). The smallest texts (13–16 px in the design) come out at 5–6 pt on a 667×375 phone, as in the shop today. On touch, the extras line hides and the passive descriptions move into a tap tooltip.

---

## 4. Behaviour

### 4.1 Opening, closing, flow

- **Entrances:**
  - The hotbar **Weapons** button and every old route into `Loadouts` / `LoadoutEdit` (the hotbar's `Open("Loadouts")`, DevBridge `Open`, the editor's routes) open **Weapons**.
  - It opens with the SPAWN splat wipe (`ScreenPolicy.OpenWipe = true`, the same as the screens it replaces), then plays its own entrance (§6).
- **Default selection:** the Primary tab, on the selected loadout's primary. If it was opened from a "new gun affordable" badge, it opens on that gun.
- **Back** (button, Backspace, gamepad B) returns to the lobby, with no wipe (`ShownDepth`) and the sections drying away. There is no stack below Weapons: the Picker mode of the shop is no longer used (D4).
- **Gamepad / keys:**
  - LB / RB or Q / E cycle the tabs.
  - The D-pad moves through the list, the skins tray and the card.
  - A selects, X equips or buys, Y cycles the loadout, and the right stick spins the gun.
  - It uses `UiFx.LinkGrid`, as the editor does today.

### 4.2 The arsenal list

- **Order:** owned first (starters), then for-sale guns by price. Abilities: Ink Tempest, Tidal Slam, then two **SOON** rows ("???", potion icon) for AbilityBar slots 2–3.
- **Row states:**

| State | Render | Chip | Badge |
|---|---|---|---|
| Equipped in this loadout | full colour, equipped skin | lime ✓ EQUIPPED | check |
| Owned | full colour, the gun's skin in this loadout or Default | cyan skull + kills | – |
| For sale, affordable | dark silhouette | gold ⦿ price | padlock + red **!** |
| For sale, not affordable | dark silhouette | grey ⦿ price | padlock |
| Ability soon | dimmed potion | SOON | – |

- **Loadout pips 1–4:**
  - They pick which loadout you edit **and** which one you spawn with. This is the same as today's loadout card: `RequestSelectLoadout`.
  - Switching re-checks the rows, punches every tab icon and shows the notice "Loadout 2 selected: Ink Burst Rifle · Ink Pistol · Ink Grenade · Tidal Slam".

### 4.3 The stage

- **Model:** `WeaponPreview` (the existing ViewportFrame + `SpinMath`), drawn through `WeaponModels.clone` + `SkinLook.apply`.
- **Idle:** after 2 s untouched it eases into a **±31° sway** around the −28° three-quarter pose (period ~7 s) instead of a full spin. A full spin shows the gun end-on half the time. This is a new `SpinMath` mode (`IdleSway`); the shop and editor keep the spin.
- **Swap:**
  - The old gun dives into the puddle: 0.22 s ease-in, sinking 1.5 units, squashing to 0.55 tall.
  - The new gun surfaces: 0.62 s back-out, a full spin, a 1.14 / 0.93 stretch, 8 + 14 droplets and a ripple.
  - Full speed, because it is feedback.
- **Locked guns:** the same model with `ViewportFrame.ImageColor3` set to the ink silhouette (33, 28, 61). It is still lit by the rim light. Over it sit the bubble padlock and the price tag, with three drips oozing off the bubble (UiFx "Ooze" timing: run 1.3 s, hang 0.4, pull 0.8, rest 1.4).
- **Abilities:** no model. The **Emblem** (a jelly bubble with the ability art) lands with the Splat preset and an ink burst.
- **Pedestal:** a team-ink puddle (lobby ink when not in a team) with a contact shadow and a slow ripple every 2.6 s. In Roblox it is a flat ImageLabel splat under the ViewportFrame, plus a small `Ripple` image tweened out.
- **Backdrop:** the lobby view behind, with a dark navy spotlight behind the stage (one full-screen ImageLabel). It gives the white-and-charcoal guns contrast; today they wash out against the pale sky (D13). Three faint team-ink splats sit on the backdrop (`InkSplat.Art.Splats`).

### 4.4 The info card

| Row | Content | Source |
|---|---|---|
| Title | weapon / ability name (FredokaOne 50, 42 when long) | ItemCatalog / SpecialConfig |
| Chips | class ("ASSAULT RIFLE") · **☠ 128 KILLS** (cyan KillsChip) | UIController.Catalog class; **`WeaponKills[id]`** (specials: D11) |
| Mastery | bar in 3 segments (0–10, 10–50, 50–150) with nodes I II III; "128 / 150 kills", "MAXED", or "Buy to start" | `WeaponKills` + `PassiveConfig.Unlocks` |
| Stats (bars = share of the best gun in the arsenal) | **Damage Per Second, Damage, Head Damage, Fire Rate (/s), Fire Mode** (chip) | `WeaponStats` (unchanged formulas) + passives |
| Extras line | "Mag 30 \| 100 · Reload 1.36 s · Range 64 studs" (lime when a passive changed it) | WeaponConfig |
| Passives | 3 tiles (I cyan, II purple, III gold) + a description line | `PassiveConfig`, profile `Passives` |
| Action | the button in §4.5 | |

Abilities show a description, then Damage / Area / Lasts / Cooldown / Fire Mode, then "IN YOUR LOADOUTS 1 2 3 4" chips, and EQUIP / EQUIPPED.

Per-weapon numbers the card will show (live configs, no passives):

| Gun | DPS | Damage | Head | Fire Rate | Mode | Extras |
|---|---|---|---|---|---|---|
| Ink AK | 340 | 34 | 60 | 10 /s | AUTO | Mag 30 \| 100 · 1.6 s · 64 |
| Ink Burst Rifle | 272.7 | 40 | 70 | 6.8 /s | BURST | 24 \| 80 · 1.8 s · 77 |
| Ink Shotgun | 213.3 | 16 ×8 | 24 ×8 | 1.7 /s | PUMP | 6 \| 20 · 2.2 s · 36 |
| Ink Sniper | 133.3 | 120 | 210 | 1.1 /s | CHARGE | 5 \| 16 · 2.4 s · 138 |
| Ink Pistol | 213.3 | 32 | 56 | 6.7 /s | SEMI | 12 \| 66 · 1.1 s · 59 |
| Ink RPG | 107.1 | 150 | 150 | 0.7 /s | SINGLE | 1 \| 4 · 2 s · 98 |
| Ink Grenade | — ("blasts deal burst damage") | 140 → 40 | — ("blasts ignore headshots") | 2 / tank | THROW | Fuse 0.95 s · blast 12 · 50 ink |

The grenade deviates from today's card on purpose: it shows "140 → 40" and "—" instead of 140 / 140, which read as a headshot. The fix to the stale "costs over half your ink" text in `UIController.Catalog` (InkCost is 50, not 70) ships with it.

### 4.5 The action button

| Situation | Label | Look | Press |
|---|---|---|---|
| Gun or ability equipped, skin shown = equipped skin | EQUIPPED | dark green face, lime text (today's) | small punch, notice "Already in Loadout N" |
| Owned, not equipped | EQUIP | lime jelly | `RequestSaveLoadout`; stamp "EQUIPPED" + ink burst + droplets; the row's check pops; the tab icon punches and shines |
| Equipped gun, previewing another **owned** skin | EQUIP SKIN | lime jelly | the same request with `Skins[slot]` |
| Previewing a **crate** skin you don't own | FROM STREET PAINT CRATE | grey | wobble, notice "Wildstyle (Legendary) drops from the Street Paint Crate" |
| Previewing a **bundle** skin you don't own | GET IT IN THE TEST BUNDLE | cyan | opens the bundle card (`MonetizationPackScreen`) |
| Gun not owned, enough coins | BUY ⦿ 2,000 | gold jelly | → CONFIRM |
| Second press inside 3 s | CONFIRM ⦿ 2,000? | orange, glowing; a timer bar drains along the bottom | `RequestPurchaseItem` → BUYING… → the celebration (§6) |
| Gun not owned, short | NEED ⦿ 550 MORE | grey, pink text | wobble; the coin "+" punches and shines; notice "win matches and finish quests" |
| Ability "soon" | SOON | grey | wobble |

These labels replace `ShopModel.button`'s set for this screen. Two changes from today:
- NEED shows the coins **missing**, not the price.
- The EQUIPPED and CONFIRM looks are reused as they are.

### 4.6 Skins tray

- **Tiles:** Default first, then owned skins (rarest first), then locked ones (rarest first).
  - Each tile shows the gun render in that skin (`WeaponModels.icon(container, item, skin)`), a rarity gradient and stars, its name, and a padlock (not owned), check (equipped) or NEW badge.
  - NEW is set when a crate or bundle grants the skin and cleared on first click. Its data is D16.
- **Count:** "SKINS 4/14" = owned (Default included) / all.
- **Click any tile:**
  - a skin-coloured ink burst covers the gun;
  - 0.12 s later the look swaps (`SkinLook.apply` on the preview clone) with a splash;
  - the ribbon stamps "PREVIEW · KOI POND ★★★★★" (without PREVIEW when owned);
  - the action button updates.
  - Previewing never changes the loadout.
- **Empty states:** the Grenade has no skins yet ("No skins for the Ink Grenade yet: they'll show up here."). Abilities say "Abilities don't have skins. Kill effects and icons come later."

### 4.7 Notices and badges

- **Notice texts:** "Equipped in Loadout 1" · "Loadout 2 selected: …" · "Ink Shotgun unlocked! Equip it, then get 10 kills for its first passive" · "Need 550 more coins: win matches and finish quests" · "Only 2 passives per gun: take one off first" · "12 more kills with the Ink Burst Rifle unlock Tight Group" · "Quick Mag on: Reload 1.6 s → 1.36 s".
- **Badges:**
  - Hotbar **Weapons**: the existing count badge plus a red **!** while a for-sale gun is affordable or a new passive or skin is unseen.
  - The same rule applies per tab and per row.

---

## 5. Passive abilities (the new system)

### 5.1 Rules

- **Per gun:** each of the 7 guns has **3 passives** (tiers I, II, III).
- **Unlocking:** they unlock with **kills with that gun: 10 / 50 / 150** (from `WeaponKills`, so they unlock at match end, when kills are saved).
  - No coins: mastery means something.
  - Unlocks are *derived*, never stored, so they can't be granted by a bad request.
- **Equipping:** up to **2 passives equipped per gun**, matching the user's own Group 362 design (two slots). They are stored **per gun**, not per loadout: a gun keeps its passives in every loadout. The in-match equip-frame plan (another session) relies on this.
- **Tuning:** every effect is small (5–20 %). They are side-grades of feel (reload, spread, zoom, charge, fuse), never raw damage. The one exception is fire-cadence perks; there are two of them and both are ≤ 10 %.
- **Abilities:** no passives.

### 5.2 The 21 passives (names are original; none uses a Splatoon ability name)

| Gun | I · 10 kills | II · 50 kills | III · 150 kills |
|---|---|---|---|
| Ink AK | **Quick Mag**: reload 15 % faster (1.6 → 1.36 s) `Magazine.ReloadTime ×0.85` | **Steady Grip**: bloom per shot −25 % `Spread.BloomPerShot ×0.75` | **Deep Mag**: +6 rounds (30 → 36) `Magazine.Size +6` |
| Ink Burst Rifle | **Snap Burst**: 10 % less time between bursts (0.3 → 0.27 s; DPS 272.7 → 292.7) `FireInterval ×0.9` | **Tight Group**: spread −25 % `Spread.Ground ×0.75` (Air too) | **Quick Scope**: zooms in 40 % faster (0.22 → 0.13 s) `Zoom.InTime ×0.6` |
| Ink Shotgun | **Choke**: pellet cone 7° → 6° `Pellets.Cone ×0.85` | **Slug Reach**: full damage 4 studs further (falloff 13 → 17) `Falloff.Start +4` | **Fast Pump**: reload 2.2 → 1.87 s `Magazine.ReloadTime ×0.85` |
| Ink Sniper | **Hair Trigger**: charges 10 % faster (0.55 → 0.5 s) `Charger.ChargeTime ×0.9` | **Fast Scope**: zoom 0.25 → 0.15 s `Zoom.InTime ×0.6` | **Bolt Oil**: reload 2.4 → 2.04 s `Magazine.ReloadTime ×0.85` |
| Ink Pistol | **Quick Draw**: pulls out twice as fast (switch 0.3 → 0.15 s) `SwitchTime ×0.5` (new per-weapon field) | **Extended Clip**: +4 rounds (12 → 16) `Magazine.Size +4` | **Steady Aim**: spread 2° → 1.4° `Spread.Ground ×0.7` (Air too) |
| Ink Grenade | **Long Throw**: throw speed 72 → 81 `Throw.Speed ×1.12` | **Short Fuse**: fuse 0.95 → 0.71 s `Fuse ×0.75` | **Big Splash**: blast radius 12 → 13.2 `Blast.Radius ×1.1` |
| Ink RPG | **Big Bang**: splash radius 10 → 11.2 `Blaster.SplashRadius ×1.12` | **Hot Loader**: reload 2.0 → 1.7 s `Magazine.ReloadTime ×0.85` | **Long Flight**: rockets fly 20 % further (98 → 118 studs) `Projectile.Lifetime ×1.2`, `Range ×1.2` |

Move-speed perks were left out on purpose: `MovementValidator` scores speed for anti-cheat ("Movement.Speed" watch), and a per-player speed change touches the movement driver, bots and the validator together.

### 5.3 Data and server

- **Config:** `ReplicatedStorage.Shared.Config.PassiveConfig` = `{ Unlocks = {10, 50, 150}, Slots = 2, Weapons = { [itemId] = { {Id, Name, Text, Detail, Icon, Mods = { {Path, Op, Value} } } ×3 } } }`.
  - A spec checks that every arsenal gun has 3 entries, that every Path exists in its WeaponConfig / SubWeaponConfig block, and that the multipliers stay within [0.5, 1.5].
- **Profile v9** (`Migrations` step 8 → 9): `Passives = { [itemId] = { PassiveId, … } }`, empty by default.
  - The view adds `Passives`. The client sees the equipped ids and works out unlocks from `WeaponKills`.
  - Max 16 entries, ≤ 2 ids each, sanitised like `WeaponKills`.
  - The equip-frame session puts any field it needs **after** v9, or in the same bump.
- **Request:** `RequestSetPassives { ItemId, Passives = {id, id?} }`.
  - Validation (in `InventoryService`): owned gun; ids belong to that gun; each one unlocked (`WeaponKills[item] >= Unlocks[tier]`); ≤ `Slots`; no duplicates.
  - Reply: Notify `PassiveResult {ItemId, Ok, Reason?}`. Reasons: NotLoaded, Malformed, UnknownItem, NotOwned, UnknownPassive, Locked, TooMany, UpdateFailed.
  - Rate-limited like `RequestSaveLoadout`.
  - It needs entries in RequestSchemas (validator count 8 → 9), a RemoteFuzz template and the UIKit Contracts count. It is not a damage remote, so NoClientDamage is unaffected.
- **Live combat:** at deploy and respawn, `WeaponService` / `InventoryService` copies each slot's passives onto the combatant record as attributes, like the Skin* ones: `Passives_Primary = "QuickMag,SteadyGrip"`. The server, the owning client and the HUD then read the same set. Changes made in the lobby during Results apply on the next spawn, the same rule as loadout edits.

### 5.4 Gameplay effects (the WeaponTuning layer)

`Shared/Weapons/WeaponData` is already "the only way framework code reads" WeaponConfig (`WeaponData.Get(id)`). The plan adds:

- `Shared/Weapons/WeaponTuning.lua`: `WeaponTuning.resolve(weaponId, passiveIds) -> WeaponDefinition`. It returns a **memoised, frozen derived definition** (7 combinations per gun at most). Mods are applied with `PassiveConfig`'s paths and nothing else.
- `WeaponData.GetFor(weaponId, combatant)` reads the record's `Passives_<Slot>` and calls `resolve`. Every consumer that has a combatant switches from `Get(id)` to `GetFor(id, record)`.
  - Shared: `Arsenal` (magazine size, reload, switch), `Magazine`, `Spread` / `ShooterRules` (bloom, ground / air spread, pellet cone), `ChargerRules` (charge time), `Zoom` (InTime), `BombSim` (throw speed, fuse, blast radius).
  - Server: `WeaponService`, the `Shooter` / `Charger` / `Blaster` archetypes, `BombService`, `ProjectileService` (lifetime / range).
  - Client: `WeaponController.ArsenalPredictor`, `WeaponClient`, `SubSpecialController.BombVisuals`.
  - The HUD ammo text (`GameplayScreen` magazine size).
- **Bots:** they keep the plain definition (no passives).
- **Validation stays consistent:** the server's checks (fire interval, burst budget, charge clock, throw interval, magazine) read the same derived definition as the shooter's client.
- **Phasing:** effects ship behind `PassiveConfig.EffectsEnabled`. With it off, the passives can be unlocked and equipped and the card shows them, but combat uses plain numbers (D6).

### 5.5 Balance notes

- AK with Quick Mag + Deep Mag: 36 rounds and a 1.36 s reload. TTK is unchanged (6 body hits); it sustains longer.
- Burst Rifle with Snap Burst: DPS 292.7, still below the AK's 340, and its range advantage stays.
- Shotgun with Choke + Slug Reach: lethal a little further out (17 studs full damage). Watch close-range lanes in playtests.
- Sniper with Hair Trigger: 0.9 → 0.845 s between full shots.
- Grenade with Short Fuse: harder to escape. A fair counter is that the danger ring still shows (Telegraph).
- Defaults are data: tune in `PassiveConfig` without code changes.

---

## 6. Motion and effects (InkShot's own kit, with exact numbers)

Rules taken from the code: entrances are **ink splats, not jelly** (InkSplat: "hits fast, overshoots once, throws droplets, then sits still"; `TimeScale = 4`); feedback runs at **full speed**; one UIScale per object; no CanvasGroups; never change transparency during a UiScreens transition (create FX parts at bind time).

| Moment | Motion | Kit |
|---|---|---|
| Open | SPAWN splat wipe (5 cover splats, 0.35 s covered, hole blasts open). Then: Heading **Splat** 0; Title **Stamp** 0.12; tabs **Dot** 0.15 + 0.05 from the middle out; Arsenal **Panel** (from 0.15, sign −1) 0.2; Card **Panel** (+1) 0.28; BACK **Dot** 0.3; gun **surfaces** 0.36 with an ink burst under the stage; rows **Dot** 0.4 + 0.05 each; card rows fade 0.2 s, 0.05 apart; numbers count up 0.35 s cubic; bars grow 0.3 s back-out from +0.12, 0.04 apart; passive tiles **Dot** 0.06 apart; Skins tray **Panel** 0.6, tiles **Dot** 0.03 apart; Gems / Coins **Panel** 0.56 / 0.66, coins count up 0.6 s Quad Out; action **Stamp** (from 1.25) | `OpenWipe`, `InkSplat.land`, `StatsCard` intro timings, lobby `Hud.Motion` currency |
| Hover | UiFx 1.04 in 0.16 s (rows 1.03, tiles 1.06, hotbar blob 1.1 with wobble) | `UiFx.Button` |
| Press | 0.93 → 1.06 → 1 (0.26 s) | `Hud.Motion` press |
| Tab change | ink **burst** behind the tab + 6 droplets; rows dry out (0.16 kit s, 0.02 apart) and Dot in; gun swaps | `InkSplat.burst`, `Spray` |
| Gun change | dive (0.22 s) / surface (0.62 s back-out, spin, droplets, ripple); title Stamp; kills count up 0.6 s + punch 1.12; stats tween 0.3 s; passive tiles Dot | WeaponPreview + new `Stage.Motion` |
| Skin preview | skin-coloured **burst** over the gun, 10 droplets, look swaps at 0.12 s, ribbon Stamp | `InkSplat.burst` + `SkinLook.apply` |
| Equip | button Stamp "EQUIPPED" + lime burst + 8 droplets; row check pops 1.4 → 1 (0.22 s back-out); tab icon punch 1.3 + one Shine pass; puddle ripple + splash; notice | `InkSplat.punch`, `HudMotion.Shine`, `Common.notice` |
| Buy | BUY → CONFIRM: punch 1.08 and a draining timer bar (3 s). Confirm → BUYING… → 9 coins fly coin bar → gun (0.55–0.75 s arcs), counter rolls down 0.6 s, bar punch 1.06 → bubble pops (×1.4, fade 0.25 s) → big lime burst + 14 + 8 droplets → silhouette floods to colour over 0.7 s → gun hops (0.85 s, full spin, squash, ripple) → **UNLOCKED!** Stamp from 1.8, held 0.9 s, dries → row padlock off + Shine → button EQUIP punch + Shine | coin flip / droplets from lobby `Hud.Motion`, `InkSplat` |
| Can't afford | button wobble (7, −6, 4, −2, 0°, 0.06 s each); coin "+" punch 1.25 + Shine | `Common.wobble` |
| Passive on | tile burst in its tier colour + 7 droplets, punch 1.18, delta chips Dot in, notice with the exact change | `InkSplat` |
| Passive locked / full | wobble + notice with kills to go | `Common.wobble` |
| Loadout pip | press + cyan droplets; every tab icon punches; notice with the 4 items | |
| Idle | gun sway (±31°, ~7 s), puddle ripple every 2.6 s, bubble drips ooze (3.9 s cycle), badges nudge every 6 s | `UiFx` Ooze, lobby badge nudge |
| Back | sections dry (0.64 s, 0.03 apart), no wipe | `InkSplat.dry` |

---

## 7. Build plan (Studio, WIP place)

### 7.1 The template

**D1 decides the route:**
- **(A, recommended) Studio-native.** A builder (`build_weapons.lua`, refuses to overwrite) composes `StarterGui.UI.Drafts.WeaponsScreen`:
  - It reuses already-uploaded art: the 364 left and right jelly frames, panel halftone / splatter / shine, tab shine / splatter, check, padlock, BACK jelly, the 357 heading splash, the bubble orb, coin, gem and plus.
  - Native frames use the tokens below.
  - Only new uploads: the passive glyphs (9), the skull and the spotlight backdrop.
- **(B) Figma first.** I build the frame on the Gameplay HUD page, then it goes through the usual `planner.js` / `builder.lua` import. Slower, but you can edit it in Figma.
- **Tokens (from the 364 plan):**
  - Panel: gradient (42,34,70) → (21,16,41), stroke (10,7,18) 4 px, corner 26, shadow 0,8 @0.4.
  - Slot: (11,8,22) → (25,20,48), stroke 3, corner 18.
  - Lime: (200,251,74) → (174,238,34) → (111,191,10) + glow 14 @0.55.
  - Cyan chip: (125,243,255) → (47,212,245) → (15,155,208), lip (4,63,87).
  - Gold: (255,232,119) → (255,210,58) → (240,165,22), lip (106,66,0).
  - EQUIPPED face: (43,82,0). Lavender text (182,174,214).
  - Text stroke (10,7,18) ≈ size/10 + a 1–4 px drop. FredokaOne everywhere.

### 7.2 Code (new modules, names final at build time)

- `LobbyController.Screens.WeaponsScreen`: the binder (`Refresh`, `Select`, `SetCategory`, `SetLoadout`, `PreviewSkin`, `SetCurrency`, `Step`, `Notice`, `Inspect`, `GetDefault`), with actions `{Category, Select, Equip, Buy, PreviewSkin, TogglePassive, SelectLoadout, TestFire, Back}`.
- `LobbyController.Screens.WeaponsScreen.Motion`: the timelines above, on the InkSplat kit.
- `LobbyController.WeaponsModel`: pure logic for list order, row and button states, skin order and source labels, mastery fraction, passive unlocks and stat deltas. Specs test it without UI.
- **Changes to existing modules:**
  - `StatsCard`: extra rows, delta chips, the abilities layout. Shared with the shop and showroom, so behind options.
  - `WeaponPreview` / `SpinMath`: `IdleSway`, dive / surface, silhouette tint, puddle.
  - `ShopModel.button`: NEED-missing label.
- **LobbyController:**
  - Screen id `Weapons`. `Loadouts` and `LoadoutEdit` alias to it.
  - Swap the per-screen branches the audit listed: `soon`, `refreshScreens`, `defaultFor`, `ownsPreview`, `showScreen`, `apply`, `profileReady`, `loadoutNotice`, `onNotify`, `skinsItem`, `runAction`, `step`, `devCommand`.
  - **Mind the 199/200 locals limit:** new state goes into a table.
- **Lobby hotbar:** `Hud.Motion.Buttons` keeps the internal name `Loadout`. Only its `Title` reads "Weapons", so the badge logic stays. Plus the new "!" rule.
- **Server:** `PassiveConfig`, schema v9 + migration, `RequestSetPassives` (InventoryService), combatant `Passives_*` attributes, and later `WeaponTuning` (§5.4). Optional: count special kills in `WeaponKills` (D11).

### 7.3 Specs to add or update

- **New:**
  - `Lobby/WeaponsScreen` (parts, states, routing, gamepad, never leaves anything)
  - `Lobby/WeaponsModel` (pure)
  - `Data/Passives` (validation, migration, sanitising)
  - `Weapons/WeaponTuning` (every mod path, memoising, consumers read derived numbers)
  - `Security/RemoteFuzz` template
- **Update:**
  - `UIKit/UiScreens` and `UIKit/Contracts` (screen count: 20 → 19 if the two Loadout screens go to Drafts, or 21 if they stay registered)
  - `UIKit/Integration/UiTemplatesLive`
  - `UIKit/OpenWipe` (Weapons replaces Loadout / LoadoutEdit)
  - `Lobby/LobbyScreens`: the 357 / 362 tests move to rollback tests on the Drafts copies, like 326 / 332 today
  - `Lobby/LobbyLayout`, `Lobby/LateScreens` (`WAITED` list), `Lobby/LobbyFlow`, `Lobby/PreviewInput`, `Lobby/LobbyHud` (the hotbar opens `Weapons`)
  - `Data/Migrations` and `ProfileSchema` (v9)

### 7.4 Order of work (parallel agents, the workflow that worked for crates and showroom)

1. **Lead:** the contracts first.
   - `PassiveConfig` (data only).
   - `WeaponsModel` API.
   - Screen id / ScreenPolicy entry.
   - A `CONTRACT.md`.
2. **Stream A, template:** builder + art uploads → `Drafts.WeaponsScreen`. Probe at 11 sizes.
3. **Stream B, binder + motion:** `WeaponsScreen` + `Motion` + `WeaponsModel`.
   - Tested on `ScreenCloner` copies with the FreshRequire injection trick (zero risk to the place).
4. **Stream C, server:** schema v9, `RequestSetPassives`, combatant attributes, specs.
5. **Lead, integration:** LobbyController + LobbyFlow + hotbar wiring, spec counts, the template swap (`make_live.lua`, old screens to Drafts), full suite, then a lobby playtest (open, buy with the Studio test profile, equip, passives, loadout switch, gamepad).
6. **Stream D, later:** `WeaponTuning` gameplay effects + balance playtest. Then **TEST FIRE** (showroom with any item: `Showroom:Open({Items = {{ItemId, SkinId}}})` already accepts any list).

Shared-Studio etiquette: SendMessage before touching shared files, checksum-guarded pushes, ask before playtests.

### 7.5 Rollback

- `WeaponsScreen` is gated by an attribute on `LobbyController` (`WeaponsScreen = true`).
- Rollback = set it false and run `rollback.lua`, which moves `LoadoutScreen` / `LoadoutEditScreen` back from Drafts. The binders stay in code (feature-detected), as for every earlier swap.
- Schema v9 is additive: a rollback leaves `Passives` unused.
- Passive effects have their own `EffectsEnabled` switch.

---

## 8. Risks and open points

- **LobbyController size:** it is at the locals limit, and 13 branches touch the old screens. Keep the new logic in the binder and model modules.
- **Two sessions:** the in-match equip frame (`reference/equip_frame/PLAN.md`) shares the loadout data, the look tokens and the passives-per-gun rule (agreed 2026-10-13). Its schema needs go after v9.
- **Gameplay effects of passives:** they touch 10+ modules on client, server and bots. This is why they are a separate stream with a switch, after the screen.
- **Phones:** the card is dense. On touch, the passive descriptions move into a tap-to-show tooltip and the extras line can hide (checked with the probe).
- **The shop overlaps on buying guns:** D4.

---

## 9. Decisions (recommendations first)

| # | Question | Options |
|---|---|---|
| D1 | How do we build the template? | **(A) Studio-native from the existing uploaded art (faster, 1:1 with the preview)** · (B) build it in Figma first, then import |
| D2 | Multiple loadouts? | **Keep the 4 loadouts as pips 1–4 (the same data and select-to-spawn as today)** · one loadout only |
| D3 | The old Loadout and Loadout Edit screens | **Move both to Drafts after the swap (rollback.lua brings them back)** · keep them registered too |
| D4 | The Weapon Shop | **Keep it as is for now; later it becomes the crates & bundles shop** · remove gun buying from it now · drop it |
| D5 | Passive rules | **3 per gun, unlocked at 10 / 50 / 150 kills with that gun, 2 equipped per gun** · equip 1 · all unlocked always on · also buyable with coins |
| D6 | Passive gameplay effects | **Real effects, shipped in a later stream behind a switch (equip and UI first)** · display only for now · ship effects with the screen |
| D7 | The 21 passives | **As in §5.2** · I'll send changes |
| D8 | Locked guns | **Show full stats, skins and passives before buying** · hide skins until owned |
| D9 | Buy confirm | **Two presses, BUY → CONFIRM (3 s), as in the shop** · a confirm popup · one press |
| D10 | TEST FIRE button (opens the showroom room with the gun) | **Yes, as a later step** · no |
| D11 | Kills for Abilities | **Count special kills too (small server change), shown on the ability card** · weapons only |
| D12 | Hotbar button | **Rename "Loadout" to "Weapons" (same jelly and icon) + red "!" for affordable / new** · keep "Loadout" |
| D13 | Backdrop | **Dark spotlight behind the stage, for contrast** · keep the bright lobby as is |
| D14 | Gun idle on the stage | **Gentle sway around the three-quarter pose** · full spin like the shop |
| D15 | RIVALS extras: Contracts, Statistics page, Favorites | **Not now (the KILLS chip and Mastery cover the core)** · add a Statistics page later · add Contracts later |
| D16 | NEW badges on skins and passives | **Yes (a small "Seen" list in the profile, v9)** · no badges |
