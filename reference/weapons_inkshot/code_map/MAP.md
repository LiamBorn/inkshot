# Code map for the Weapons frame plan (read-only, 2026-10-28)

Source: the full place dump of 2026-10-27 22:28, `reference/final_gameplay_hud/build/cleanup/dump/stage3/src` (Studio
was not connected on 10-28). Every line number is re-checked live before any edit. Abbreviations: LC =
`StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyController`, Cfg = `ReplicatedStorage/Shared/Config`.

## What is live today

- The hotbar **Weapons** screen = the InkShot Loadout of 2026-10-15: `StarterGui.UI.WeaponsScreen` (Version
  "LoadoutV2"), dispatcher `LC/Screens/WeaponsScreen.lua` → `WeaponsScreenV2.lua` (55,654 bytes, unchanged since the
  10-15 resize) or `WeaponsScreenV1` (the 10-13 temp frame, parked `Drafts.WeaponsScreen_Temp`).
- Helpers: `LC/LoadoutModel.lua` (37,260; the only change since 10-15 is the 10-17 rarity source: `ItemRarity.Tiers`),
  `LC/LoadoutStage.lua` (31,355, 3D gun), `LC/WeaponsModel.lua`, `LC/WeaponPreview.lua` (side fit, 10-15).
- Opened by the lobby HUD (`HudNew.lua:832` `actions.Open("Loadouts")` → LobbyFlow `ScreenNames.Loadouts =
  "WeaponsScreen"`), ScreenPolicy Menu layer, Pop, OpenWipe. On show: Refresh → SetCurrency → PlayIntro (OnReveal).
  Every frame `Step(dt)`; Tab cycles (CycleTab); Esc / B → `HandleBack()` first.
- Actions the binder gets (`LobbyController.lua` 2577-2625): Equip, Buy, SelectLoadout, SetPassives, MarkSeen, Bundle,
  Soon, Preview (→ `Showroom.tryOutBundle` / `openRoom`), Back. ctx: Catalog, Skins, Weapons, Stats, WeaponStats,
  Passives, Rarity, Crates, Bundles, SpecialConfig.

## Items (Cfg/ItemCatalog.lua; nothing new since mid-October)

| id | name | slot | price | rarity (own field since 10-17) | class (`WeaponsModel.Classes`) | Difficulty 1-5 |
|---|---|---|---|---|---|---|
| InkAK | Ink AK | Primary | starter | Common | Assault Rifle | 1 |
| InkBurstRifle | Ink Burst Rifle | Primary | 1,500 | Uncommon | Burst Rifle | 3 |
| InkShotgun | Ink Shotgun | Primary | 2,000 | Rare | Shotgun | 3 |
| InkSniper | Ink Sniper | Primary | 3,000 | Epic | Sniper | 5 |
| InkPistol | Ink Pistol | Secondary | starter | Common | Pistol | 2 |
| InkGrenade | Ink Grenade | Utility | starter | Common | Grenade | 2 |
| InkRPG | Ink RPG | Utility | 3,500 | Legendary | Launcher | 4 |
| TidalSlam | Tidal Slam | Special (Ability 1) | owned by level | Rare | Special | – |
| InkTempest | Ink Tempest | Special (Ability 1) | owned by level | Epic | Special | – |

- Rarity: `Cfg/ItemRarity.lua` `ofItem` / `of` (field first, else the coin-price steps); `rank(tier)` = 1..5 (a
  "RARITY: LOWEST" sort can use it). Colours: `ItemRarity.Color` / `Gradient`; the **card looks** of this design are
  already in `EquipController/EquipViewV4.lua` `Looks` (96-110): Body / Bottom / Pattern / Lightning / Outline per tier
  (the user's five cards: grey, green, blue, pink, gold).
- Descriptions: `UIController/Catalog.lua` `WEAPONS` 41-91 / `SUBS` 97-104 (`Catalog.weapon(id).Description`,
  `.Difficulty`), wired to LobbyController as `WeaponInfo` (107, 2008), shown by the showroom HUD. Abilities:
  `WeaponsModel.abilityRows` texts (Slam 485, Tempest 476, SOON 465). Catalog.lua:100 says the grenade costs 70 ink,
  SubWeaponConfig says 50 (fix the text).
- Skins: AK 13 (12 crate + Koi bundle), Pistol 10, Shotgun 8, Sniper 8, Burst 7, RPG 4, Grenade 0; no coin skins
  (sources: Koi bundle (Robux), 4 crates). `WeaponsModel.skinSource`.

## Stats (Cfg/WeaponConfig.lua; LC/WeaponStats.lua, WeaponsModel.stats / maxima)

| gun | damage | head | rate (RPM) | DPS | range | move speed firing (run 24) | mag / reload | mode |
|---|---|---|---|---|---|---|---|---|
| AK | 34 | 60 | 600 | 340 | 64 | 18.4 | 30 / 1.6 | AUTO |
| Pistol | 32 | 56 | 400 | 213 | 59 | 21.6 | 12 / 1.1 | SEMI |
| Burst Rifle | 40 | 70 | 409 | 273 | 77 | 18 | 24 / 1.8 | BURST |
| Shotgun | 16 ×8 | 24 ×8 | 100 | 213 | 36 | 17.6 | 6 / 2.2 | PUMP |
| Sniper | 120 | 210 | 67 | 133 | 138 | 7.2 (charging) | 5 / 2.4 | CHARGE |
| RPG | 150 + splash | 150 | 43 | 107 | 98 | 12 | 1 / 2.0 | SINGLE |

Grenade: 140 → 40, radius 12, ink 50, throw 72, fuse 0.95 s. Tidal Slam 360 → 110, radius 20.8, instant. Ink Tempest
68 / s for 6.5 s, radius 13.6. Ability lock 5 s. Rows on today's card: `LoadoutModel.RowLabels` 180-185.

## Levels, XP, kills, passives

- **No per-weapon XP or level exists.** Per weapon the profile keeps only `WeaponKills = { [id]: count }` (v5),
  added from match stats (Progression.lua 274-289), sent to the client (`view.WeaponKills`).
- Passives (Cfg/PassiveConfig.lua): `Unlocks = { 10, 50, 150 }` kills, 2 equipped at a time, 3 per gun.
  `WeaponsModel.mastery(count, owned, unlocks)` already returns "N / M kills", Fraction and 3 nodes.
- Account XP exists (Level, Xp, TotalXp; `XpToNextLevel = 800 + 350 L`, max 100), but LobbyData has no Xp.
- Profile schema v12.

## Currencies and buying

- Coins = profile `Currency` (LobbyData `Coins`). **Gems do not exist** anywhere (QuestConfig: "Gems are a
  placeholder"; LobbyController always calls `SetCurrency(coins, nil)`).
- Buy: binder → `actions.Buy({ItemId, SkinId="Default", Group="ForSale", Owned=false, Price})` → LobbyController
  `buy` → `ShopModel.press` (first press arms SURE? for 3 s, second sends) → `RequestPurchaseItem {ItemId, SkinId?}`
  (1 / s) → `Inventory.HandlePurchaseRequest` (takes the coins) → Notify `PurchaseResult` → "<name> unlocked! Get 10
  kills with it for its first passive". Refusal texts: `LoadoutModel.PurchaseReasons`.
- The + buttons: `actions.Soon(button, "Buying coins" / "Gems")` → "<what> - coming soon" (stand-by by the user).
