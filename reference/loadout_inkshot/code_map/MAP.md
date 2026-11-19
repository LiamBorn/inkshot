# InkShot Loadout (Home / Select / Locked): live code map (WIP place, mapped 2026-10-15)

A read-only map for planning the 3-screen Figma Loadout (`../figma/loadout_{home,select,locked}.png`, trees
`tree_*.xml`). Nothing in Studio or on disk was changed apart from this file.

**Studio was not connected.** Every fact below comes from local copies, not from the live place. Each fact names the
copy it came from. Later sessions (Inventory, Equip on 10-13; Equip v2, Admin Dashboard, GameplayNew on 10-14) changed
some of these files after the copy was taken, so **pull and checksum every file before editing it**.

| Tag | Local source (newest copy found) | Taken |
|---|---|---|
| **M** | `reference/weapons_redesign/code/mirror/` (full mirror, 1,345 scripts, `Path.To.Module.lua`) | 2026-10-13 18:40 (fx__ files 20:24) |
| **WN** | `reference/weapons_redesign/code/new/` (`WeaponsScreen`, `WeaponsModel`, `LobbyController`, `LobbyFlow`, `Hud`, `InputRouting`, `PassiveConfig`, `WeaponPreview`, specs) | 2026-10-13 18:59–20:29 |
| **EQ** | `reference/equip_frame_v2/build/code/` (`EquipController`, `EquipView`, `EquipViewV2`), `code/server/` (`Arsenal`, `Inventory`, `InventoryService`, `ProfileSchema`, `Migrations`, `TypesPlayer`, `RequestSchemas`), `code/client/ProfileAdapter`, `helperA/code/` (`EquipModel`, `EquipSender`) | 2026-10-14 16:51–17:19 |
| **GN** | `reference/gameplay_new/code_map/{src,specs}/` (`ScreenPolicy`, `UiScreens`, `UiFx`, `InkSplat`, `SpecialConfig`; `UiScreens/Contracts/UiTemplatesLive` specs) | 2026-10-14 17:02–17:09 |
| **GL** | `reference/gameplay_new_live/slide/after/Remotes.lua`, `gameplay_new_live/code/GameplayScreen.lua` | 2026-10-14 19:10–19:24 |
| **AD** | `reference/admin_dashboard/build/`: `agents/weapons/pull/WeaponConfig.lua` (byte-identical to M), `agents/commands/after/Keys.lua`, `after/review_fixes/DashView.lua`, `live/match/after/MatchService.MatchMachine.lua` | 2026-10-14 17:03–20:xx |
| Records | `weapons_redesign/build/CHANGES.md`, `equip_frame_v2/build/CHANGES.md`, `inventory_v2/build/CHANGES.md`, `inventory/build/coordinator/CHANGES.md`, `ui_frame_open/CHANGES.md` | 10-13 / 10-14 |

**Stale copies.** These are older than live:
- `LobbyController` (WN = 2015198720). Live had 3091513811 after the Inventory session, then 2870256802 after the Equip deploy hook.
- `LobbyScreen.Hud` (WN; the Inventory session made it 2193237845).
- `LobbyFlow` and `InputRouting` (the Inventory session added the "Inventory" screen id and keys).

Short names: `LC.` = `StarterPlayerScripts.Client.Controllers.LobbyController.`, `C.` = `…Client.Controllers.`,
`Sh.` = `ReplicatedStorage.Shared.`, `Inv.` = `ServerScriptService.Server.Services.InventoryService.`. `File:12` is a line in that tag's copy.

---

## A. Today's screens that do this job

### A1. The screens

| Screen (`StarterGui.UI.*`) | Binder | Opened by | ScreenPolicy (GN `ScreenPolicy.lua`) | State |
|---|---|---|---|---|
| `WeaponsScreen` (temp native frame, built by WN `build_weapons.lua`) | `LC.Screens.WeaponsScreen` (WN, 1,987 lines) + pure `LC.WeaponsModel` (WN, 659 lines) | Lobby hotbar `LoadoutBtn` (title text "Weapons") → `actions.Open("Loadouts")` (WN `Hud.lua:657-661`); DevBridge `"Weapons"` (WN `LobbyController:2311`) | Menu, Order 1 = **DisplayOrder 41**, Pop, **OpenWipe** (`:94`) | LIVE since 10-13. It replaced LoadoutScreen (357) + LoadoutEditScreen (362), which are parked in Drafts |
| `WeaponShopScreen` (Figma 364) | `LC.Screens.WeaponShopScreen` (M, 1,356 lines) + `LC.ShopModel`, `LC.StatsCard`, `LC.WeaponStats` | Hotbar `ShopBtn` → `actions.Open("Shop")` (WN `Hud.lua:662-665`) | Menu, Order 3 = 43, Pop, OpenWipe (`:97`) | LIVE. Picker mode is unreachable: it needs a `"LoadoutEdit"` top of stack (WN `LobbyFlow:245-250`), and the records say "no shop picker" |
| `EquipScreen` (Figma 840:146, `Version="EquipV2"`) | `C.EquipController` → dispatcher `EquipView` (EQ `:17-46`) → `EquipViewV2` (V1 = rollback) | On respawn about 0.55 s after a splat, and at the lobby SPAWN (`EquipController:OpenJoin`) | Popup, Order 7 = 53, no wipe (`:114`) | LIVE 10-14. Picks **PRIMARY / SECONDARY / UTILITY / ABILITY** (`EquipModel.Labels`, EQ helperA `:25-26`) |
| `InventoryScreen` (Figma 797:159, `Version="InventoryV2"`) | `C.InventoryController` → dispatcher `InventoryScreen` → `InventoryScreenV2` | Hotbar `InventoryBtn` → `InventoryController:Open()` → `LobbyController:OpenScreen("Inventory")` (records; not in the WN copy) | Menu, Order 2 = 42, OpenWipe (`:96`) | LIVE 10-14. Crates and consumables only, no guns |
| `GunPreviewScreen` (Figma 591:646) | `LC.Screens.GunPreviewScreen` (M) | Bundle card → Inspect → `openRoom` (WN `LobbyController:1397`) | Menu, Order 4 = 44, None (`:98`) | The showroom HUD (section D) |
| `MonetizationPackScreen` | `LC.Screens.MonetizationPackScreen` | Join pop-up, chest / SKINS buttons | Popup 0 = 46, OpenWipe (`:99`) | Robux bundle card |

### A2. How a lobby screen opens (WN `LobbyController`)

1. A button calls `actions.Open(id)`, which dispatches `{ Kind = "Open", Screen = id }`.
2. `LobbyFlow.open` (WN `:225-261`) pushes the id. `LobbyFlow.ScreenNames` (`:90-95`) maps the id to a screen:
   - `Lobby` → `LobbyScreen`
   - `Loadouts` / `LoadoutEdit` / `Weapons` → `WeaponsScreen`
   - `Shop` → `WeaponShopScreen`
   - live also has `Inventory` → `InventoryScreen` (records)
3. `showScreen` (`:574`) fills the screen first (`weaponsUi.Refresh()` and `SetCurrency`, `:605-608`). It then calls `UiScreens:Show(screen, { Select, Wipe = false on Back, OnPresent = placeAvatar, OnReveal = PlayIntro })` (`:616-628`).
4. The binder is made in `binders[Keys.UiScreens.WeaponsScreen]` (`:2383-2466`) inside a `pcall`. If it fails, the lobby carries on without it.
5. Every call goes through `weaponsUi.Call` / `weaponsUi.Refresh` (`:499-512`), which log a failing method once.
6. The lobby branches on the screen name in many places: `defaultFor :558`, `ownsPreview :570`, `soon :427`, `overlayNotice :1236`, `loadoutNotice :1053`, `onNotify :1064`. **A new screen needs its own branch in each one.**

### A3. `WeaponsScreen` binder API and template contract (WN `WeaponsScreen.lua`)

- **Actions** (`:38-47`): `Equip(itemId, skinId?)`, `Buy(entry)`, `SelectLoadout(i)`, `SetPassives(itemId, list)`, `MarkSeen(keys)`, `Bundle(itemId)`, `Soon(button, what)`, `Back()`.
- **Binder** (`:55-71`):
  - `Gui`, `Preview`, `Refresh(view{Data, Loadout, Purchase})`, `PlayIntro()`;
  - `SetCategory(name)`, `CycleTab(dir)`, `Select(itemId, skinId?)`, `GetSelection()`;
  - `SetCurrency(coins, gems?)`, `Step(dt)`, `Notice(text, kind)`, `SetInkColor(c)`;
  - `GetDefault()`, `Inspect()`, `Destroy()`.
- **Template parts** (header `:7-18`):
  - `Screen.Tabs.{Primary,Secondary,Utility,Abilities}Btn` (`:76`);
  - `Screen.Arsenal.Content.Loadouts.Pip1-4` and `List.Row1` (a prototype that gets cloned);
  - `Screen.Stage` (WeaponPreview, `Lock`, `Emblem`, `Ribbon`);
  - `Screen.Card.Panel` {`Title`, `ClassChip`, `KillsChip`, `Mastery`, `Stats.Stat1-5`, `Extra`, `Passives.Passive1-3`, `EquipBtn`};
  - `Screen.Skins` (6 per page, `:77`, with Prev/Next);
  - `Screen.Currency.{Gems,Coins}.{Counter,AddBtn}`, `Screen.BackBtn`.
- **The look of a locked gun:**
  - the viewport is tinted `SILHOUETTE` (40,32,74) (`:83`, `:829`);
  - `paintLock` (`:816`) shows the bubble, padlock and price tag.
- **The card button** (`:1572-1625`):
  - EQUIP (`:1581`);
  - BUY → CONFIRM (two presses, 3 s window) → `actions.Buy` (`:1592`);
  - NEED: wobble, error sound, a punch on the coin row, and "Need N more coins: win matches and finish quests" (`:1594-1601`);
  - a skin that comes from a crate or bundle gets a notice.
- **The + buttons** call `actions.Soon(add, "Gems" | "Buying coins")` (`:1627-1635`).
- **Motion:** InkSplat at TimeScale 4. A new gun dives into the ink and surfaces. A bought gun's padlock pops, the colour floods in, and an UNLOCKED! stamp shows (header `:19-21`).

### A4. `WeaponsModel` (WN, pure; reuse this for the new screens)

| Function | Line | Gives |
|---|---|---|
| `Categories` | 31 | `{Primary, Secondary, Utility, Abilities}`; `SoonAbilities {Soon1, Soon2}` :32 |
| `items(category, data, ctx)` | 123 | Owned items first, then by ShopOrder. Abilities = the specials, then the 2 "soon" slots |
| `row(id, data, loadout, ctx)` | 184 | `{Kind, Name, Sub ("Assault Rifle · 44 kills"), Chip {Equipped/Kills/Price/Poor/Soon}, Owned, Locked, Affordable, Badge}` |
| `button(id, view, ctx)` | 226 | `{Kind = Equip / Equipped / Buy / Confirm / Pending / Need / Source / Bundle / Soon, Text, Coin, Enabled}` |
| `stats(id, ctx, passiveIds?)` | 376 | 5 rows (DPS, Damage, Head Damage, Fire Rate, Fire Mode) with Fraction / Delta, plus `Extra` "Mag 30 \| 100 · Reload 1.6 s · Range 64 studs" |
| `abilityRows(id, ctx)` | 459 | The rows of the special's card (section B4) |
| `skins(id, data, ctx)` / `skinSource` | 519 / 488 | The skins tray: Default first, then owned (rarest first), then locked. The source is Crate / Bundle / Coins |
| `mastery(kills, owned, unlocks)` | 281 | The 10 / 50 / 150 kill bar |
| `kills(data, id)`, `price`, `owns`, `slotOf` | 165 / 82 / 95 / 110 | `owns` = `Owned[id].Default` (the gun's own copy); specials are always owned |

### A5. The registry and the specs that pin it

- `Keys.UiScreens` has **21 screens** (AD `Keys.lua:235-264`).
- The count is pinned by:
  - `UIKit/UiScreens.spec` (GN `:32-38`: "21 screens with unique display orders"; `:259`);
  - `UIKit/Contracts.spec` (GN `:258`: `toBe(21)`);
  - `UIKit/Integration/UiTemplatesLive` (GN `:62`: `>= 21`).
- `UIKit/OpenWipe.spec` lists the screens that wipe.
- **Free Menu orders:** 40-44 are taken. Order 5 = 45 is `CrateOverlay` (M `CrateOverlay:59`), and 46 is the bundle card. A new Menu screen has no clean free DisplayOrder unless it takes over `WeaponsScreen`'s.
- Equip v2 and Inventory v2 kept their screen name, rule and count. They swapped the template behind a V1/V2 dispatcher, so no count spec changed.

---

## B. Catalog data

### B1. Items (M `Sh.Config.ItemCatalog`: `ARSENAL :137-145`, `items :301-325`, `FALLBACK_SLOTS :121`)

| Id | Display name | Slot (loadout key) | Kind | Price (coins) | Starter | Shop order | Equip v2 tier face (EQ `EquipViewV2:89-98`) | Class (WN `WeaponsModel:37`) |
|---|---|---|---|---|---|---|---|---|
| `InkAK` | Ink AK | Primary | Weapon | 0 | yes | 1 | Common | Assault Rifle |
| `InkBurstRifle` | Ink Burst Rifle | Primary | Weapon | **1,500** | – | 2 | Uncommon | Burst Rifle |
| `InkShotgun` | Ink Shotgun | Primary | Weapon | **2,000** | – | 3 | Rare | Shotgun |
| `InkSniper` | Ink Sniper | Primary | Weapon | **3,000** | – | 4 | Epic | Sniper |
| `InkPistol` | Ink Pistol | Secondary | Weapon | 0 | yes | 5 | Common | Pistol |
| `InkGrenade` | Ink Grenade | Utility | SubWeapon | 0 | yes | 6 | Common | Grenade |
| `InkRPG` | Ink RPG | Utility | Weapon | **3,500** | – | 7 | Legendary | Launcher |
| `TidalSlam` | Tidal Slam | Special ("ABILITY") | Special | free (UnlockLevel 1) | – | – | Rare | Special |
| `InkTempest` | Ink Tempest | Special | Special | free (UnlockLevel 1) | – | – | Epic | Special |

- **Hidden** (never offered; old INKWAVE weapons): `SwellRoller`, `TidebucketSlosher`, `GyreSplatling` (`:185-189`).
- **Starter loadout:** AK / Pistol / Grenade / TidalSlam (`:389-394`). There are 4 loadouts (`LoadoutCount`).
- **Currency** is coins only. `Arsenal.Price` is coins, and `Value` = Price (no RAP yet).
- **Items have no rarity field.** Rarity exists only on skins. The Equip v2 tile colours are a client table of price tiers (EQ `EquipViewV2.Tiers`).
- **Helpers:**
  - `ShopKeys()` :500 lists arsenal items, then their coin skins. It leaves out premium and crate skins.
  - `CatalogKeys()` :515 lists every key.
  - `IsPremium` :527, `IsCrateSkin` :533, `SkinsOf` :462, `SlotOf` :446, `ValueOf` :435.

### B2. Rarity (M `Sh.Config.Rarity:29-35`)

| Tier | Stars | Colour |
|---|---|---|
| Common | 1 | 180,186,196 |
| Uncommon | 2 | 112,214,120 |
| Rare | 3 | 90,160,255 |
| Epic | 4 | 184,110,255 |
| Legendary | 5 | **232,96,104 (coral red)** |

`Rarity.get(id)` falls back to Common. Mythic exists in `CrateConfig.Tiers` only; no skin uses it.

The Figma Select tiles use gold, purple, teal, grey and green. Gold for Legendary does **not** match `Rarity.Legendary`.

### B3. Stat rows per gun

The numbers come from WeaponConfig (AD = M; lines `InkAK :198`, `InkPistol :253`, `InkSniper :386`, `InkShotgun :451`, `InkBurstRifle :512`, `InkRPG :570`), worked out with the game's own formulas:
- `LC.WeaponStats.rows` (M `:116`) for the shop card;
- `WeaponsModel.stats` (WN `:376`) for the Weapons card.

The formulas:
- **DPS** = damage × pellets × rounds per second.
- **Rounds per second:**
  - normal guns: 1 / FireInterval;
  - a burst: Shots / ((Shots-1)·ShotInterval + FireInterval);
  - a charger: 1 / (ChargeTime + FireInterval).
- **Head** = floor(damage × 1.75 + 0.5); the shotgun uses `Zones.Head = 1.5`; the RPG (Blaster) ignores zones.
- **Reserve** = floor(100 / InkPerRound).

| Gun | DPS | Damage | Headshot | Fire rate /s (RPM) | Fire mode | Mag \| reserve | Reload s | Range studs | Walk while firing (`MoveSpeedFiring`) |
|---|---|---|---|---|---|---|---|---|---|
| Ink AK | 340 | 34 | 60 | 10 (600) | Auto | 30 \| 100 | 1.6 | 64 | 18.4 (:211) |
| Ink Burst Rifle | 272.7 | 40 | 70 | 6.8 (409) | Burst (3 × 0.07 s) | 24 \| 80 | 1.8 | 77 | 18 (:526) |
| Ink Shotgun | 213.3 | 16 ×8 | 24 ×8 | 1.7 (100) | Pump (8 pellets, 7°, falloff 13→36 studs to 40 %) | 6 \| 20 | 2.2 | 36 | 17.6 (:467) |
| Ink Sniper | 133.3 | 120 (partial charge 30-75) | 210 | 1.1 (67) | Charge (0.55 s) | 5 \| 16 | 2.4 | 138 | 7.2 (:399) |
| Ink Pistol | 213.3 | 32 | 56 | 6.7 (400) | Semi | 12 \| 66 | 1.1 | 59 | 21.6 (:267) |
| Ink RPG | 107.1 | 150 direct + blast 90→25 (radius 10) | 150 | 0.7 (43) | Single | 1 \| 4 | 2.0 | 98 | 12 (:584) |

- The **hit zones** are Head ×1.75, Body ×1, Limb ×0.8 (`Framework.HitZones :150-155`). There are 200-HP combatants.
- These are the plain numbers. **Equipped passives change some of them** (`PassiveConfig.EffectsEnabled = true` + `Sh.Weapons.WeaponTuning`).
  - `WeaponsModel.stats` shows the change as a `Delta`.
- The Figma labels match the game's rows:
  - Home and Select show DPS / DAMAGE / HEADSHOT DAMAGE / FIRE RATE / FIRE MODE / FIRE MODE (a duplicate); the shop's 6th row is **Ammo**.
  - The Figma layer names are different: Body Damage / Headshot Damage / RPM / Range / Walk Speed / Skin.

### B4. Utility and specials

- **Ink Grenade** (M `Sh.Config.SubWeaponConfig:58-90`):
  - InkCost **50** (half the 100 tank; unlimited throws);
  - Throw Speed 72;
  - Fuse 0.95 s;
  - Blast radius 12, full damage inside 2: 140 → 40.
  - The card rows (WN `WeaponsModel.stats` sub branch) are: DPS "—", Damage "140 → 40", Head "—", Fire Rate "2 / tank", THROW, and Extra "Fuse 0.95 s · Blast 12 studs · 50 ink a throw".
- **Specials** (GN `Sh.Config.SpecialConfig`; same as M). Both are locked **5 s** after each spawn and each use (`Lock.Seconds :30-31`). The gauge cost per gun is `SpecialPoints` (170–200).
  - **Tidal Slam** (`:38`): a leap and slam. Blast 360 inside 12.8 studs, 110 at 20.8. You take ×0.25 damage while slamming (`:60-69`).
  - **Ink Tempest** (`:91`): a thrown storm cloud. 6.5 s, radius 13.6, **68 dmg/s** (`:114-130`).
  - Card rows come from `WeaponsModel.abilityRows` (WN `:459`): Damage, Area, Lasts/Armor, Cooldown "5 s", Fire Mode SLAM / THROW.

### B5. What the game calls "abilities" today (three different things)

1. **The loadout's `Special` slot = the "ABILITY".**
   - There is **one per loadout** (TidalSlam or InkTempest). It is saved in `Loadouts[i].Special`.
   - Equip v2 labels it ABILITY (EQ `EquipModel:26`).
   - The Weapons screen has an **Abilities** tab: the 2 specials plus 2 "SOON" placeholders (WN `WeaponsModel:32-33`).
2. **The HUD `AbilityBar`** has slots **Ability1-3** (M `…MatchHud.Screens.AbilityBar:1-25`).
   - Slot 1 = the loadout's Special (key Q / 4).
   - Slots 2-3 are "abilities the game doesn't have yet": a countdown only, with no key.
   - **This matches the Figma Ability1-3 one-to-one.**
3. **Passives** (WN `Sh.Config.PassiveConfig`): **3 per gun** (tiers I-III), unlocked at **10 / 50 / 150** kills with that gun.
   - **2 can be equipped per gun** (`Slots = 2`). They are kept in every loadout and saved in profile `Passives[itemId]`.
   - `EffectsEnabled = true` (`:49-53`).
   - Example (`:55-90`): AK has QuickMag (reload ×0.85), SteadyGrip (bloom ×0.75) and DeepMag (+6 rounds). The grenade and RPG have their own.
   - The Weapons card shows them as `Passives.Passive1-3`.

---

## C. Ownership, buying, currencies

### C1. Profile (EQ `TypesPlayer` / `ProfileSchema`; `Migrations.CurrentVersion = 11` at `:68`)

| Field | What | Line |
|---|---|---|
| `Currency` | coins; ProgressionConfig `CurrencyMax = 1,000,000,000` (M `:95`) | TypesPlayer `:121`, schema `:172` |
| **Gems** | **do not exist.** Every lobby counter shows 0 and the + buttons are "coming soon" (WN `Hud.lua:20`, `WeaponsScreen:1627-1635`, M `LobbyScreen:68-69`) | – |
| `Inventory.Items` | owned copies `{ItemId, SkinId?, Serial}`. A gun is owned when it has a copy with **no** SkinId | `InventoryView :86` |
| `Inventory.Loadouts[1..4]` | `{Primary, Secondary, Utility, Special, Skins{slot→SkinId}, Random?{slot→true}}` (v11) | `LoadoutSlots :68` |
| `WeaponKills` | all-time splats per item id (guns, the grenade, and since 10-13 specials) | `:131`, schema `:189`, cap `MaxWeaponKillKinds = 32` `:231` |
| `Passives` / `Seen` | v9: the equipped passives per gun, and the NEW-badge keys | `:144-145` |
| `Crates`, `Consumables`, `Boosts` | v8 / v10 (Inventory) | `:139` |
| `Stats` | Matches / Wins / **Kills (all weapons)** / Deaths / TurfInked | `ProfileStats :42` |

- **Client view:** `ProfileAdapter.fromView` gives `LobbyData` (EQ client `:49-65`): `Owned[itemId][skinId]`, `Coins`, `Loadouts`, `Selected`, `WeaponKills`, `Passives`, `Seen`, `Exists`, `Serials`, `Level`.
- **Who owns what:**
  - `ProfileAdapter.owns(data, id)` = `Owned[id].Default == true` (`:402`).
  - On the server, `Inv.Arsenal.ownsItem` (EQ `Arsenal:104`) applies the same rule. **A crate skin does not own its gun.**
  - Specials are owned by level (`ownsSpecial :118`). `grantByLevel` gives the grenade and specials to the client (`:110`).
  - Note: `Sh.Weapons.Arsenal` is a different module (combat magazines and slots).

### C2. Buying a gun or skin with coins

1. **Client.** WN `LobbyController.buy` (`:897-930`):
   - `ShopModel.press` handles the two-press confirm (`ConfirmWindow 3 s`, M `ShopModel:80`).
   - `PURCHASE_SPACING` is 1 s (`:141`).
   - It fires `RequestPurchaseItem { ItemId, SkinId? }`.
2. **Remote.** `RequestPurchaseItem`:
   - c2s, InventoryService, burst 3 / 1 per s (GL `Remotes:98`);
   - validator `{ ItemId = id, SkinId = optional id }` (EQ `RequestSchemas:91`);
   - handled in its own thread (EQ `InventoryService:158-164`).
3. **Server.** `Inventory.Purchase` (EQ `:739`):
   - `Arsenal.purchasePlan` (EQ `:481`) checks, in order: UnknownItem, NotForSale (hidden, a starter at price 0, the Default skin, premium, crate), AlreadyOwned, ItemNotOwned (a skin needs its gun), **InsufficientFunds**.
   - In one profile update: re-checks (else "PriceChanged"), `Currency -= Price`, adds the copy with a serial.
   - Returns `"Busy"` while a buy runs.
   - **There is no refund path** for coin purchases. Only crate duplicates refund half the crate Value (M `CrateConfig:9`, `:53`).
4. **Answer.** `Notify { Kind = "PurchaseResult", Data = {ItemId, SkinId, Ok, Reason, InstanceId, Serial, Price, Coins} }` (EQ `Inventory:835-860`). PlayerDataSync follows.
5. **What the player sees** (WN `onNotify :1076-1101`):
   - **OK:** the Confirm sound and "<name> unlocked! Get 10 kills with it for its first passive", plus the UNLOCKED! motion.
   - **Refused:** `PURCHASE_REASONS` (`:1044-1051`): "Not enough coins", "You already own it", "Not for sale", "Please wait a moment", "The price changed - try again", "Your profile is still loading".
   - The shop shows "Purchased!".
6. **How prices show:**
   - Weapons rows use the chip `Price`/`Poor` with "1,500".
   - The card button reads BUY 1,500 / CONFIRM 1,500? / NEED 500 MORE / BUYING....
   - The shop reads BUY / CONFIRM / NEED / LEVEL / SOON.
   - Equip v2 shows a locked tile with the coin price.

### C3. Robux

- `RequestStorePurchase` (GL `Remotes:109`) → `StoreService` (M):
  - the game's one `ProcessReceipt` (`:183-186`);
  - `PromptProductPurchase` (`:150`).
- It is for **skin bundles only.** `BundleCatalog.TestBundle` (Koi AK + Koi Pistol) has `ProductId = 0` and `GiftProductId = 0`, meaning the products are not created yet (M `BundleCatalog:51-62`).
- There is **no Robux or gem path for guns.**

---

## D. Preview / test before buying

- **`LC.Showroom`** (M, 1,140 lines; header `:1-52`):
  - `Open(OpenArgs{BundleId, Items{ItemId,SkinId}, Index, InkColor, OnCovered, OnOpened, ItemArea})` (`:90-98`, `:870`);
  - `Close`, `SetItem(i)`, `SetView("Front"|"Shoulder"|"Item")`, `CycleView`, `SetFiring`, `Reload`, `Inspect`, `Celebrate`;
  - signals `Changed` and `ExitRequested`. It opens in Front (`OpenView :142`).
  - Children:
    - `Transition`: a TV-on/off overlay at DisplayOrder 71;
    - `Scene`: `ReplicatedStorage.Showroom.Room`, far above the map;
    - `Camera`;
    - `Character`: the player's puppet holds the gun;
    - **`TestFire`**: client-only shots with the gun's real WeaponConfig numbers and the match visuals. It has **no remote and no damage** (`TestFire:1-20`).
    - `Turntable`: the Item view.
  - It does **not** check ownership.
- **How it is used today** (WN `openRoom :1397-1440`):
  - only from the bundle card;
  - it needs a `BundleId` (typed as required, used for state and debug only);
  - it shows `GunPreviewScreen` (stats card with rarity stars, kills chip, **Price / Gift buttons for bundles**, view tile, item tiles, BACK, touch FIRE/RELOAD/INSPECT).
- **What a "PREVIEW" for an unowned gun could reuse:**
  - `Showroom:Open` with a one-item list `{ {ItemId = id, SkinId = "Default"} }`;
  - a "test only" version of the HUD (no Offer row).
  - **unverified:** whether an empty or fake BundleId is safe in `GunPreviewScreen.Open` and `Preload`.
- **In-screen renders:**
  - `LC.WeaponModels.clone(itemId, skinId?)` (M `:45`) and `.icon(container, itemId, skinId, tilt)` (`:127`, a static ViewportFrame);
  - `LC.WeaponPreview.new(parent, layout)` (WN `:60`): drag/stick spin, wheel/pinch zoom, `Layout.Sway` idle; `SetItem` `:132`.
  - The Weapons screen uses it with `Sway = 14°` (WN `WeaponsScreen:441-447`).
- **Equip v2 pictures** are uploaded Figma renders (EQ `EquipViewV2.Images :74-86`), or a 3D render for a skinned gun.
- **Admin only:** `weapon <player> <id> [spawn|changed]` gives a gun for one life (AD `commands/after/weapon.lua:1-14`). It is a test path, not a player feature.

## E. Skins

- **Catalog:**
  - 2 premium Koi skins (AK, Pistol; Legendary; TestBundle) (M `ItemCatalog:160-171`);
  - **48 crate skins** made from `CrateConfig` (`:174-183`).
- **The 48 crate skins:** 4 crates × 12 skins, from `CrateConfig DEFS :88-170`: StreetPaint 1,500, NeonArcade 3,000, CosmicVault 6,000, KoiCrate 5,000 ("Koi Garden").
  - By gun: AK 12, Pistol 9, Shotgun 8, Sniper 8, Burst Rifle 7, RPG 4. The grenade and specials have none.
  - By tier: Common 16, Uncommon 12, Rare 8, Epic 4, Legendary 8.
  - The skin id is `"<ItemId>_<Name without spaces>"`, e.g. `InkAK_KoiPond`.
  - **No coin-priced skins exist.**
- **Look:** `Sh.Weapons.SkinLook.apply(model, skinId)` (M `:177`) reads `ReplicatedStorage.WeaponSkins.<SkinId>` (Ivory/Dark part looks + Decor). The crate looks are placeholders.
- **Equip:** a skin is part of the loadout: `Loadouts[i].Skins[slot]`.
  - The Weapons card shows "EQUIP SKIN".
  - `actions.Equip(id, skin)` → `editLoadout` → `RequestSaveLoadout` (section F).
  - The server checks `canUseSkin` / `SkinNotOwned` (EQ `Arsenal:146`, `:159-262`).
- **The skins tray in the Weapons screen:**
  - `Screen.Skins` shows 6 per page;
  - a click previews the skin on the gun (the `Ribbon` shows its name in the rarity colour, `:845`);
  - an unowned skin's button reads "FROM <CRATE>" or "GET IT IN THE <BUNDLE>";
  - previews are dropped on close.
  - The shop's SKINS button opens the bundle card.

## F. Loadout saving

| Remote (GL `Remotes`) | Limit | Payload / server |
|---|---|---|
| `RequestSaveLoadout` :93 | 4, 1/s | `LoadoutRules.payload(index, loadout)` → `Inventory.HandleSaveLoadoutRequest` (EQ `:363`) → `Arsenal.validateSlots` (EQ `:159`) |
| `RequestSelectLoadout` :94 | 5, 2/s | `{Index}`: equip loadout 1-4 for the next spawn (`:376`) |
| `RequestEquipLoadout` :97 | 4, 1/s | Equip v2: the slots for the next spawn in this match, not saved (`EquipNextSpawn :963`, `GetSpawnLoadout :998`) |
| `RequestSetPassives` :101 / `RequestMarkSeen` :102 | 4, 1/s | `{ItemId, Passives}` → Notify `PassiveResult`; Seen keys |
| `RequestSetLoadout` :67 | 5, 2/s | legacy (old menus) |

- **Server rules** (`validateSlots`):
  - every slot holds an item of that slot (`ItemCatalog.SlotOf`), not hidden, owned (`ownsItem`);
  - Special is a Special owned by level;
  - skins are the Default or an owned skin of that slot's gun;
  - Random is `{slot|"Special" → true}`, and the server rolls among owned items at each spawn (`Arsenal.rolled :573`).
  - Refusal reasons: Malformed / UnknownItem / WrongSlot / Hidden / NotOwned / UnknownSkin / WrongSkin / SkinNotOwned. They are answered on Notify `LoadoutResult {Action, Index, Ok, Reason}`, shown as "Loadout not saved (…)".
- **Client** (WN `LobbyController`):
  - `editLoadout :852` overlays the change locally;
  - `SAVE_DELAY` coalesces edits, and `flushSaves :863` sends at most 1/s;
  - `selectLoadout :825`;
  - the Weapons screen `Equip` → `edit` (`:2407-2423`) writes `LoadoutRules.withItem` / `withSpecial` into the **selected** loadout.
  - Equip v2 sends through `EquipSender` (EQ helperA `:30-34`, the same limits).
- **Quick loadouts 1-4** = the 4 saved loadouts (Weapons pips; Equip v2 cards / keys 1-4). There are no other "Random" flags.

## G. Kills per gun ("Total Kills: N")

- **Counting:**
  - During a match, `MatchMachine` counts `WeaponKills[combatant][itemId]` (AD `live/match/after/MatchService.MatchMachine.lua:37-38`, `:260`, `:855`). Special splats count under the special id.
  - At match end, `ProgressionService.Progression` adds them to `profile.WeaponKills` (M `:240-255`).
  - So **the number only changes after a match**, not live.
- **Replication:** `PlayerDataSync` `ProfileView.WeaponKills` → `ProfileAdapter.readKills` (EQ client `:189`) → `LobbyData.WeaponKills` (nil when the view has none).
- **Readers:**
  - `WeaponsModel.kills(data, id)` (WN `:165`): the row sub, the KillsChip and the passive unlocks;
  - `ProfileAdapter.kills` (`:392`);
  - the showroom kills chip (`GunPreviewScreen.SetKills`);
  - `WeaponTuning.unlocked` on the server (GL melee `WeaponService:965`).
- **Totals:** `Stats.Kills` is the all-weapon total.

## H. Version line ("v12544 (BETA) • United States • 34ms")

- **No live screen shows the place version, region or ping.**
  - No local copy reads `game.PlaceVersion` or `LocalizationService` (searched M).
- **Ping:**
  - `C.DiagnosticsController` reads `LocalPlayer:GetNetworkPing()` × 1000 ms every interval (M `:56-68`), but only sends it to analytics (`ReportClientDiagnostics`).
  - The server reads ping for lag compensation (M `WeaponService:380-387`) and for admin (`AdminService.Actions:145-153`).
- **FPS:** the `ShowFps` setting exists (M `Menus.Model.SettingsLayout:150`), but no FPS label was found in the client copies.
- **Region:** nothing in the code finds the server's region (**unverified** which Roblox API would give it).

## I. Search / text input

- **The lobby screens have no TextBox today.**
- **Code to reuse:**
  - `DashView:_bindText` (AD `after/review_fixes/DashView.lua:680-720`): it swaps a Figma `Placeholder` label for a runtime `TextBox` (same font, `ClearTextOnFocus = false`, `PlaceholderText`, `FocusLost`).
  - `AdminController.PanelModel.matchTier(label, query)` (M `:151`: 0 exact / 1 prefix / 2 word start / 3 substring) and `.rank(rows, query)` (`:176`): pure ranking.
- **Key safety:**
  - LobbyController's CAS handler already passes keys while a TextBox has focus (WN `:2020`; card `:1277`).
  - The admin dashboard does the same (AD `AdminDashboardController:361`).
  - **Unverified:** LobbyWalk WASD/jump and the EquipController CAS (3100) while typing.

## J. Motion and message helpers

| Helper | Where | Use |
|---|---|---|
| `UiFx.Button(btn, opts)` | GN `UiFx:1178` | hover / press / sounds / gamepad ring. DripStyle "Ooze" (attribute or option) = authored drips that ooze on hover (`:18-19`) |
| `UiFx.Shine`, `Drips`, `Tween`, `PlaySound`, `Sounds`, `LinkSelection`, `LinkGrid`, `Gradient` | `:1485`, `:477`, `:238`, `:191`, `:161`, `:844`, `:863`, `:1422` | – |
| `InkSplat` | GN `:31` (TimeScale 4), `land :83`, `dry :108`, `punch :126`, `burst :144`, `drops :198`, `layer :303`, `Spray :444` | the ¼-speed ink look every new screen uses |
| `UiScreens:Show(name, {Wipe, OnPresent, OnReveal, Select, Transition})` | GN `UiScreens:85-87`, `:435-515` | the OpenWipe rule from `ScreenPolicy.OpenWipe`; switches `Enabled` / `Style` / `Hold` on `C.UiScreens.OpenWipe` (`ui_frame_open/CHANGES.md`) |
| `Transitions` gotcha | M `UiScreens.Transitions:11-13` | authored transparencies are recorded at the fade start and **written back at its end**. Set placeholder transparencies at build time or use `Visible`, never in the first Step |
| `Common.fitScreenTopbar(gui, paths)` / `fitTopbar` | M `LC.Common:84` / `:29` | keeps a full-screen lobby screen clear of Roblox's top bar |
| `Common.notice(parent, pos, size)` → `:Show(text, "Error" \| "Good" \| nil, seconds?)` | M `:306` | the per-screen notice line (2.6 s, red / lime / white). The tool for messages like "Not enough coins" or "Legendary weapons cannot be added" (no such rule exists today) |
| `Common.wobble`, `itemName`, `LobbyInk` | `:268`, `:164`, `:104` | – |
| Springs | `Sh.Utilities.Spring` (M; `stepDamped`), `GameplayScreen.feedSpring` (GL `:2658`) | – |
| Server messages | `Notify` s2c "Callouts, toasts and banners" (GL `Remotes:133`) | the quest banner is `QuestController.QuestToast` (Toast layer 55). There is no general lobby toast module |

---

## K. Risks

1. **LobbyController is at the local limit.**
   - It is at Luau's 200-local top-level limit: the records say 194 after the Weapons build, and the comments say "199/200" (WN `:237-238`).
   - New state must go in a table (like `weaponsUi`) or a child module.
   - A local copy is stale (see Sources).
2. **Shared files with many owners:**
   - `Keys.UiScreens`, `ScreenPolicy`, `LobbyFlow`, `InputRouting`, `LobbyScreen.Hud`, `ProfileAdapter`, and the UIKit / Lobby specs.
   - Since 10-13 they were edited by the Weapons, Inventory, Equip, Equip v2 and Admin Dashboard sessions, in that order.
   - Today `settings_inkshot` (plan) and `lobby_hud_v3` (reference video only) may touch the lobby / Keys next (**unverified**).
3. **A new screen name costs specs.**
   - It means 21 → 22 in `UiScreens.spec`, `Contracts.spec` and `UiTemplatesLive`.
   - Plus `OpenWipe.spec`, `LateScreens.spec` (the lobby waits for Lobby / Weapons / Shop), `LobbyLayout`, `LobbyScreens`, `LobbyFlow`, `PreviewInput`, and `Lobby/WeaponsScreen` (9) / `WeaponsModel` (50) if those are retired.
   - There is no clean Menu DisplayOrder left (A5).
   - The dispatcher pattern (keep the name `WeaponsScreen`, V2 binder, V1 rollback) avoids all of this.
4. **Design vs data gaps:**
   - **Gems do not exist.**
   - **Items have no rarity** (only skins do; Legendary colour mismatch).
   - **Ability2/3 have no content.**
   - The Figma price "$1,500,000" vs real prices of 1,500–3,500 coins.
   - Utility holds the grenade **and** the RPG.
   - Fire Mode is listed twice in the Figma.
5. **Preview** reuses a room built for bundles. `BundleId`, the Offer buttons and the gift picker assume a bundle. A gun with no skins and an unowned gun were never opened there (**unverified**).
6. **Purchases:** two-press confirm, 1 s client spacing, server `Busy`, no refunds. Test with admin `give <p> coins n`.
7. **Specs fail when Studio isn't drawing:** the tween-timing ones (UiFx ×2, UiFxOoze, LobbyDrips, LobbySpawnShine ×2). Known: TidewaterPlaza TestingMap.
8. **A new remote** (for example a Gems buy) needs Remotes, Types.Net, RequestSchemas, RemoteFuzz TEMPLATES and `UIKit/Contracts` (13 requests, GN `:70`).

---

## Facts the plan relies on

- 21 registered screens. A new name must update 3 count specs (AD `Keys:235-264`; GN `UiScreens.spec:38`, `Contracts.spec:258`, `UiTemplatesLive:62`).
- `WeaponsScreen` is the LIVE gun / loadout screen: Menu Order 1, DisplayOrder 41, Pop, OpenWipe. It opens from the hotbar "Weapons" button (id `Loadouts`) (GN `ScreenPolicy:94`; WN `LobbyFlow:90-95`, `Hud:657-661`).
- Its binder API is Refresh / PlayIntro / SetCategory / CycleTab / Select / GetSelection / SetCurrency / Step / Notice / SetInkColor / GetDefault / Inspect / Destroy (WN `WeaponsScreen:55-71`).
- `WeaponsModel` already computes rows, buttons, stats, skins, passives and kills, purely (WN `WeaponsModel:1-25`).
- Primary guns: AK (free), Burst Rifle 1,500, Shotgun 2,000, Sniper 3,000. Secondary: Pistol (free). Utility: Grenade (free), RPG 3,500. All prices are coins (M `ItemCatalog:137-145`).
- The Special slot ("ABILITY"): Tidal Slam, Ink Tempest. Both are free at level 1, one per loadout (M `ItemCatalog:313-314`, `:240-250`; EQ `EquipModel:25-26`).
- The HUD's Ability1-3: slot 1 = Special, slots 2-3 = placeholders (M `AbilityBar:1-20`).
- Passives: 3 per gun, unlocked at 10/50/150 kills, 2 equipped, effects on (WN `PassiveConfig:49-90`).
- A DPS formula exists. The 6 shop rows are DPS / Damage / Head Damage / Fire Rate (RPS) / Ammo / Fire Mode (M `WeaponStats:28-35`, `:116-175`).
- The only currency is coins (`profile.Currency`). Gems are always 0 and "coming soon" (EQ `TypesPlayer:121`; WN `Hud:20`).
- Profile schema v11 (EQ `Migrations:68`).
- A gun is owned only through its own copy (`Owned[id].Default` / `Arsenal.ownsItem`). Crate skins don't count (EQ `ProfileAdapter:402`, `Arsenal:104`).
- Buying uses `RequestPurchaseItem {ItemId, SkinId?}` (3 burst, 1/s). The server prices and validates it and answers with Notify `PurchaseResult` (GL `Remotes:98`; EQ `Inventory:739-860`).
- Refusal texts already exist, e.g. "Not enough coins" (WN `LobbyController:1044-1051`).
- Robux covers only skin bundles, and their product ids are 0 (M `BundleCatalog:60-61`).
- The showroom test-fires any gun client-side with real numbers, no remote and no ownership check, but it opens only from a bundle (M `Showroom:1-52`, `TestFire:1-20`; WN `LobbyController:1397-1440`).
- 3D gun renders: `WeaponModels.icon` / `.clone` and `WeaponPreview` (M `WeaponModels:45`, `:127`; WN `WeaponPreview:60`).
- 48 crate skins + 2 premium Koi skins. No coin skins. Skins equip through the loadout's `Skins[slot]` (M `CrateConfig:88-170`, `ItemCatalog:160-183`).
- Loadouts save with `RequestSaveLoadout` (1/s) and select with `RequestSelectLoadout`. The server validates slot, ownership and skin (EQ `Arsenal:159-262`).
- Per-gun kills = `profile.WeaponKills[itemId]`, added at match end and replicated in PlayerDataSync (M `Progression:240-255`; EQ `ProfileAdapter:189`).
- Nothing shows the place version, region or ping today. Client ping is read only for analytics (M `DiagnosticsController:56-68`).
- The TextBox pattern and search ranking to reuse are admin `DashView:_bindText` and `PanelModel.matchTier` / `rank`. Lobby keys pass while a box has focus (AD `DashView:680-720`; M `PanelModel:151-176`; WN `LobbyController:2020`).
- Transitions write back the transparencies recorded at a fade's start (M `Transitions:11-13`).
- LobbyController's top level is at the 200-local limit (WN `:237-238`; records).
- Equip v2 and Inventory v2 went live by swapping the template behind a V1/V2 dispatcher, with no count change (EQ `EquipView:1-46`; `inventory_v2/build/CHANGES.md`).
