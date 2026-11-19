# FinalWeapons — code map (read-only research, 2026-11-04)

Every element of the Figma **FinalWeapons** lobby screen mapped to the live InkShot (WIP) code. Nothing was edited and
Studio was not touched: this reads local mirrors only.

Status marks: ✅ live (exists and works today) · 🆕 small client work (the data exists, it needs UI wiring) ·
🔧 needs a new system (new data, server or remote work).

## 0. Sources used (newest copy of each module)

| Set | Path (under `reference/`) | Date | Used for |
|---|---|---|---|
| **S1** balance build "after" | `weapon_balance/build/after/` | 11-03 21:21 (pushed 11-04) | ItemCatalog, WeaponConfig, SubWeaponConfig, SpecialConfig, MeleeConfig, PassiveConfig, PlayerConfig, SlideConfig, Arsenal, **BalanceConfig** (+Paths, Apply), WeaponService, SpecialService |
| **S2** full client + shared dump | `mobile_gameplay/live/src/` | 11-03 20:18 | every other ReplicatedStorage.Shared module and every client controller (630 files; no ServerScriptService) |
| **S3** W3 server code | `lobby_minimal/build/weapons/w3/code/` | 10-30 07:50 | ProfileSchema (SkinByGun), InventoryService, SkinWear, RequestSchemas |
| **S4** full server dump | `final_gameplay_hud/build/cleanup/dump/view2330/src/` | 10-29 19:42 | MatchMachine, ProgressionService, other server services |
| **S5** newest specs | `lobby_hud_polished/build/lead/code/UiScreens.spec.lua`, `lobby_hud_polished/build/matchbar/pull/Contracts.spec.lua` | 11-02 | screen / validator counts |

Checks made: S2's eight configs are byte-identical to `weapon_balance/build/before/` (so S1 "after" is the live
version of those); S2's LobbyController already carries the 10-30 W3 `WearSkin` action, so S2 is newer than the
lobby_minimal pulls. **Effective balance numbers = `BalanceConfig.lua` values**, which `BalanceConfig.Apply` writes
into each config on load (`WeaponConfig` literals are the pre-rebalance numbers and only apply if BalanceConfig's
`Enabled` attribute is false).

Short names below: `IC` = S1 `ReplicatedStorage.Shared.Config.ItemCatalog.lua`; `BC` = S1
`ReplicatedStorage.Shared.Config.BalanceConfig.lua`; `WC` = S1 `...WeaponConfig.lua`; `LC` = S2
`StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyController.lua`; `LCdir` = the `LobbyController/` folder
beside it.

---

## 1. Weapons per slot

**Catalog:** `IC` (ItemCatalog) is the one list of what a loadout may hold. Prices: `IC` `ARSENAL` L147-155, overridden
by `BC` `Shop` L274-279 (same numbers today). Rarity: `IC` `RARITY` L167-177. Display names, archetypes and legacy
unlock levels: `IC` `items` L333-357. Slots: `WC` `Weapons.<id>.Slot` / SubWeaponConfig `Slot`, fallback `IC`
`FALLBACK_SLOTS` L131-139. Starter items (owned from the first load): `IC` `ARSENAL.Starter`, `StarterItems` L463.
Balance numbers: `BC` (one block per item).

**What the live loadout's slots are called** (profile v4+, `S3 ProfileSchema.lua` L13; `IC` `StarterLoadout` L431-436;
`RequestSchemas` `RequestSaveLoadout` / `RequestEquipLoadout`): `{ Primary, Secondary, Utility, Special, Skins = { [slot]
= SkinId }, Random? }`. **"Special" is the ABILITY** (key **X**, S2 `Shared/Input/KeyBinds.lua` L8-10). 4 loadouts
(`IC` `LoadoutCount = 4`). The live Weapons screen's tabs are already `{ "Primary", "Secondary", "Utility", "Ability" }`
(`LCdir/WeaponsMinModel.lua` L41; labels "Abilities"), mapping "Ability" → loadout `Special`.

| Slot (tab) | Id | Display name | Archetype / class | Price | Rarity | Owned from start | Legacy UnlockLevel* |
|---|---|---|---|---|---|---|---|
| Primary | `InkAK` | Ink AK | Shooter / "Assault Rifle" | 0 (starter) | Common | ✅ yes | 1 |
| Primary | `InkBurstRifle` | Ink Burst Rifle | Shooter + `Burst` / "Burst Rifle" | 1,500 coins | Uncommon | no | 3 |
| Primary | `InkShotgun` | Ink Shotgun | Shooter + `Pellets` / "Shotgun" | 2,000 coins | Rare | no | 4 |
| Primary | `InkSniper` | Ink Sniper | Charger / "Sniper" | 3,000 coins | Epic | no | 7 |
| Secondary | `InkPistol` | Ink Pistol | Shooter + `SemiAuto` / "Pistol" | 0 (starter) | Common | ✅ yes | 1 |
| Utility | `InkGrenade` | Ink Grenade | SubWeapon `Bomb` / "Grenade" | 0 (starter) | Common | ✅ yes | 1 |
| Utility | `InkRPG` | Ink RPG | Blaster + `Rocket` / "Launcher" | 3,500 coins | Legendary | no | 8 |
| Ability (`Special`) | `TidalSlam` | Tidal Slam | Special `Slam` | free (owned by level 1) | Rare | ✅ yes | 1 |
| Ability (`Special`) | `InkTempest` | Ink Tempest | Special `Storm` | free (owned by level 1) | Epic | ✅ yes | 1 |
| Ability 2-3 | `Soon1` / `Soon2` | "Rain Cloud" / "Splash" | placeholders (`LCdir/LoadoutModel.lua` L120-121, `WeaponsModel.lua` L32) | — | — | SOON | — |

Classes: `LCdir/WeaponsModel.lua` L37-47. Currency is **coins only** (no gems price anywhere).
\* Legacy `UnlockLevel` (`IC` L334-342) is NOT read for arsenal weapons (wave H buys them with coins, `IC` header
L40-43); only specials/cosmetics use level ownership. Specials are never stored (`IC` L26, `WeaponsModel.owns` L100-108).

Not selectable:
- **Melee**: one fixed "Quick Melee" on **F** (S1 `MeleeConfig.lua` L1-20; `BC` `Melee` L206-212: 70 dmg, 2.6 studs,
  0.9 s). No slot, no choice. ✅ (fixed) — a FinalWeapons melee tab would be 🔧.
- **Hidden legacy INKWAVE weapons**: `SwellRoller`, `TidebucketSlosher`, `GyreSplatling` (`IC` `HIDDEN` L217-221,
  `WC` `Retired = true`): code kept, never in loadouts or the shop.

Per-tab counts today: **Primary 4, Secondary 1, Utility 2, Ability 2 (+2 SOON)**. A 3×3 grid (9 cards) never fills
from guns alone in any tab (see §10).

---

## 2. Rarity

**Two rarity tables exist.**

1. **Item rarity (weapons + abilities)** — `IC` `RARITY` L167-177 (the user edits tiers there), read by S2
   `Shared/Config/ItemRarity.lua`:
   - `Order` L42: Common, Uncommon, Rare, Epic, Legendary (5; **no Mythic**). `rank()` L91.
   - `PriceTiers` L45-50 (fallback for an arsenal item without a Rarity): free Common, <2,000 Uncommon, <3,000 Rare,
     <3,500 Epic, else Legendary.
   - `Gradient` L62-68 (the user's Figma "Rarities", name text: left/mid/right): Common FFFFFF/9C9C9C/E0E0E0,
     Uncommon 70FF91/00BC2C/70FF91, Rare 6EFFF3/0095FF/6EFFF3, Epic FF00EE/9900FF/FF00EE, Legendary FFEA00/FF8000/FFEA00.
   - `BarGradient` L71-77; `Color` L79-85 (one ink per tier): Common (222,226,234), Uncommon (62,232,102), Rare
     (44,170,255), Epic (196,40,255), **Legendary (255,176,0) orange**.
   - The FinalWeapons plates (grey, green, blue, purple, orange) match this table exactly.
2. **Skin rarity** — S2 `Shared/Config/Rarity.lua` L27-35: same 5 ids, 1-5 stars, colours Common (180,186,196),
   Uncommon (112,214,120), Rare (90,160,255), Epic (184,110,255), **Legendary (232,96,104) coral red**. Used by the
   showroom HUD (stars) and `WeaponsModel.skins` ordering.
3. **Mythic**: only `S2 Config/CrateConfig.lua` L54 (`Tiers` has a 6th "Mythic"); no skin is Mythic, so nothing can
   roll it (user decision 2026-10-12, L8). Rarity.lua / ItemRarity have no Mythic.
4. **Lobby (minimal) colours**: `S2 Config/MinimalStyle.lua` L48-56 + `rarity()` L83: ItemRarity.Color except
   Common = (154,160,174) grey. The live screen paints a row's edge stripe, the meta dot and **skin cards too** with it
   (`LCdir/Screens/WeaponsScreenMin.lua` L560, 563, 784, 868) — so skins on the live screen use the item colours,
   not Rarity.lua's coral Legendary.

**Do weapons have a rarity?** Yes ✅ — every arsenal weapon and both specials (table above). Skins have their own
(✅). Rarities a player can pick from per tab: Primary = Common, Uncommon, Rare, Epic (no Legendary primary);
Secondary = Common only; Utility = Common + Legendary; Ability = Rare + Epic. All 5 tiers exist across the arsenal.

**Skins (catalog = `IC` `Skins`, built L192-215 from 2 bundle skins + `CrateConfig.Skins`): 50 skins.**
- Bundle (premium, Robux only, `S2 Config/BundleCatalog.lua` L51-66 "TEST BUNDLE", ProductId 0 → not buyable):
  `InkAK_Koi`, `InkPistol_Koi` (both Legendary).
- Crates (`CrateConfig` DEFS L99-178, 4 crates × 12 = 48, only source = crates; Value 1,500 / 3,000 / 6,000 / 5,000;
  odds L103/122/141/162; duplicate refund 50 %, L55).

| Gun | Common | Uncommon | Rare | Epic | Legendary | Total (+ Default) |
|---|---|---|---|---|---|---|
| InkAK | 4 | 2 | 2 | 0 | 4 + Koi = 5 | 13 (14) |
| InkPistol | 4 | 3 | 1 | 1 | 0 + Koi = 1 | 10 (11) |
| InkBurstRifle | 1 | 3 | 0 | 1 | 2 | 7 (8) |
| InkShotgun | 4 | 0 | 4 | 0 | 0 | 8 (9) |
| InkSniper | 1 | 3 | 0 | 2 | 2 | 8 (9) |
| InkRPG | 2 | 1 | 1 | 0 | 0 | 4 (5) |
| InkGrenade | 0 | 0 | 0 | 0 | 0 | 0 (Default only) |
| Abilities | — | — | — | — | — | no skins |
| **All** | 16 | 12 | 8 | 4 | 10 | **50** |

**How the live Weapons screen shows rarity ✅:** list rows = tab items, owned first then shop order
(`WeaponsModel.items` L123-163); each row's edge + meta dot in the tier colour; meta line "Epic · Sniper · 38 kills"
(`WeaponsMinModel.meta` L205-220). Skins tray order = **Default first, then owned (rarest first), then locked (rarest
first)**, ties by SortOrder (`WeaponsModel.skins` L519-548; `WeaponsMinModel.skins` L357-382 keeps that order and
returns nothing when only Default exists, "No skins for the … yet").

---

## 3. Skins per gun

- **Worn per gun** ✅ (since 2026-10-30, W3): profile `SkinByGun = { [ItemId]: SkinId }` (S3 `ProfileSchema.lua` L70-74,
  L215; additive at v12, only non-Default entries stored). Client `actions.WearSkin` → `fire("RequestWearSkin", {ItemId,
  SkinId})` (`LC` L2631-2637); validator S2 `Shared/Networking/RequestSchemas.lua` L141; server
  `InventoryService:WearSkin` (S3 `InventoryService.lua` L178-182, L336-349) → `SkinWear.apply` writes SkinByGun **and
  every saved loadout slot holding that gun** (S3 `SkinWear.lua` L1-20); `SkinWear.dress` makes every spawn wear it.
  Reasons: NotLoaded | Malformed | UnknownItem | NotOwned | UnknownSkin | WrongSkin | SkinNotOwned | UpdateFailed.
  Answer: Notify "WearSkinResult" (`LC` L1182).
- **What a player can select today:** Default + the skins they own (copies in `Inventory.Items`, from crates or the
  bundle). On the live screen a press on an owned skin card wears it (`WeaponsScreenMin.lua` L1096-1131); a locked skin
  shows its source line ("drops from the Koi Crate" / "comes with the TEST BUNDLE", `WeaponsMinModel` L424-433).
  Which skin shows as worn: `WeaponsMinModel.wornSkin` L340-353 (SkinByGun, else the loadout slot's skin, else Default).
- **What a skin looks like:** `S2 Shared/Weapons/SkinLook.lua` L1-31 recolours the gun's two MeshParts (`Ivory`,
  `Dark`) from `ReplicatedStorage.WeaponSkins.<SkinId>` Configurations (Color / Material / MaterialVariant /
  Reflectance / TextureID, optional SurfaceAppearance and `Decor` parts). Every crate skin is a **PLACEHOLDER** two-colour
  look (`CrateConfig` L24-25, `look(ivory, dark, material…)` per row); per-skin models/VFX are "later" (D10). Drawn in the
  lobby by `LCdir/WeaponModels.lua` L1-14 (`clone`, `icon`) and in matches by `CharacterVisualController/Puppet.lua`
  L637-662.
- Status: worn skins ✅; skin picker on the new screen 🆕; real skin art 🔧 (art pipeline, per-skin model swap).

---

## 4. "Lvl: 40" and "Total Kills"

| Thing | Exists? | Where | Status |
|---|---|---|---|
| Per-weapon kill counter | yes: profile `WeaponKills = { [itemId]: count }` (v5), all-time, any skin; weapons, the grenade **and specials** (D11) count; melee does not ("Melee" isn't a catalog id) | counted per match in S4 `MatchService/MatchMachine.lua` L2962-3001 (`killWeaponOf`), sanitized S4 `ProgressionService/Rewards.lua` L86-108 (max 16 kinds), added to the profile at match end (`Progression.lua` L19-20, L276-284); client `ProfileAdapter` L63, `WeaponsModel.kills` L165-169 | ✅ → the "Total Kills: 50" pill is 🆕 wiring (`LoadoutModel.card` `.Kills` / `.ShowKills` L750-751; minimal meta "38 kills") |
| Per-weapon level / XP | **none** | — | 🔧 (new profile field + earn rules) |
| Kill mastery (closest thing) | passive tiers I/II/III unlock at **10 / 50 / 150 kills** with that weapon (`BC` `Passives.Unlock1-3` L267-269; S1 `PassiveConfig.lua` L47) | `WeaponsModel.mastery` L281-302 → `{ Fraction, Text "38 / 50 kills" / "MAXED", Nodes ×3 }` | 🆕 if "Lvl" may be a mastery tier (0-3) or a kills-derived number |
| Player level | yes: profile `Level` 1..100, XP to next = 800 + 350 × L (S2 `Config/ProgressionConfig.lua` L7, L52-55); in lobby data `ProfileAdapter` L62 | ✅ (not per weapon) |
| Unlock level per gun | only the legacy `UnlockLevel` (AK 1, Pistol 1, Burst 3, Shotgun 4, Sniper 7, RPG 8; `IC` L334-342); **not used** by wave H (coins buy guns); specials UnlockLevel 1 | — | ✅ data, unused |

---

## 5. Stats ("DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE")

**Where they come from ✅:** the exact labels already exist: `LCdir/LoadoutModel.lua` `RowLabels.Gun` L180-185 =
"DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE", "RANGE", "FIRE MODE" (minimal screen shortens them to
"DPS", "Damage", "Headshot", …, `WeaponsMinModel.Labels` L48-54). Numbers are computed live from WeaponConfig by:
- `LCdir/WeaponStats.lua` L1-15, L67-84 (`fireRate`), L116-173 (`rows`): DPS = damage × pellets × rounds/s (bursts:
  shots / ((shots-1) × gap + FireInterval); chargers: 1 / (ChargeTime + FireInterval)); Head = floor(damage × (gun's
  `Zones.Head` or the shared 1.75) + 0.5); rockets (Blaster) ignore hit zones.
- `LCdir/WeaponsModel.lua` `stats` L376-456 (same maths + passive mods + bar fractions vs the arsenal's best).
- `LoadoutModel.card` / `rowsOf` L634-760 (6 rows, ▲/▼ arrows vs the loadout's gun); `WeaponsMinModel.stats` L271-326
  (bars, tick of the loadout gun, delta "▲ 13", caption "Compared with your Ink AK").
- The head multiplier the lobby uses: `LC` L317-343 (`headMultiplier()` reads `WC` `Framework.HitZones.Multipliers.Head`).
- `UIController/Menus/Model/LoadoutModel.lua` `FALLBACK_STATS` L87-97 = hand-set 0..1 bars of the OLD INKWAVE menu,
  **not** the live screen.

**Real numbers today (BalanceConfig values; base, no passives)** — what the live card shows:

| Gun | Damage (body) | DPS | Headshot damage | Fire rate | Range | Source lines (`BC`) |
|---|---|---|---|---|---|---|
| Ink AK | 34 | **340** | **60** (×1.75) | 600 RPM | 64 studs | L38-56 |
| Ink Burst Rifle | 36 (3-round burst, 0.07 s gap, 0.3 s) | **245.5** | **63** | 409 RPM | 77 | L59-79 |
| Ink Shotgun | 21 ×8 pellets | **373.3** (all 8 pellets at full damage; falloff 13→36 studs to ×0.4) | **25 ×8** (own ×1.2) | 133 RPM | 36 | L82-106 |
| Ink Sniper | 120 full charge (taps 30-75) | **120** (0.65 s charge + 0.35 s bolt) | **210** | 60 RPM | 138 (RangeMax) | L109-124 |
| Ink Pistol | 35 | **233.3** | **61** | 400 RPM | 59 | L127-145 |
| Ink RPG | 140 direct (blast 80→25, r 10) | **100** (ignores its new **8 s cooldown**; ~17.5 sustained) | **140** (no hit zones) | 43 RPM | 98.4 | L148-162 |

Shared: HP 200, head ×1.75, limb ×0.8 (`BC` L19-21). Literal WeaponConfig numbers (rollback only) differ: Burst 40 /
DPS 272.7 / head 70, Shotgun 16×8 / 213.3 / 24×8, Sniper DPS 133.3, Pistol 32 / 213.3 / 56, RPG 150.

**Utility card** (`LoadoutModel.RowLabels.Utility` L182; values from SubWeaponConfig / `BC` L165-174) — Ink Grenade:
DAMAGE "140 → 40", BLAST RADIUS 12 studs (full inside 2), INK COST 50, THROW SPEED 72, FUSE 0.95 s, TYPE Throw;
cooldown 10 s (not on the card). The RPG sits in Utility but gets the GUN rows (it is a WeaponConfig weapon).

**Ability card** (`RowLabels.Ability` L183; `WeaponsModel.abilityRows` L459-486; `BC` L177-203):

| Row | Tidal Slam | Ink Tempest |
|---|---|---|
| EFFECT | LEAP + SLAM | STORM CLOUD |
| DAMAGE | 220 → 60 (kill radius 8, ring to 16) | 76 /s |
| AREA | 16 studs | 13.6 studs |
| LASTS | INSTANT | 6.5 s |
| LOCK AFTER USE | shows **"10 s"** (hard-coded `WeaponsMinModel.AbilityLock` L55) — real: **20 s** (`BC` L184) | shows "10 s" — real: **16 s** (`BC` L197) |
| KEY | shows **"Q / 4"** (`LoadoutModel.AbilityKey` L198; ctx never overrides) — real: **X** | same |
Other: Slam armour ×0.5 while leaping, 0.15 s invulnerable; Tempest drift 4.4, throw 64; spawn lock 5 s.
→ Two stale texts on today's card (lock, key) — 🆕 fix when the new card reads `SpecialConfig.Specials.<Id>.Cooldown`
and KeyBinds.

"Two stat panels": the data for a second panel exists two ways — the loadout gun's numbers (`WeaponsMinModel.stats`
`Base` / `Tick` / `Delta`) or the gun with its equipped passives vs base (`WeaponsModel.stats(id, ctx, passiveIds)`
`Delta`). 🆕 either way. The "500" in the Figma is placeholder text.

---

## 6. TEST / try-out area

**What exists ✅ — PREVIEW (try-out) in the weapon showroom room:**
- Entry: the live screen's **Preview** button (`WeaponsScreenMin.lua` L1082-1085) → `actions.Preview(itemId, skinId)`
  (`LC` L2640-2650) → `Showroom.tryOutBundle` (`LCdir/Showroom.lua` L206-226; pseudo-bundle id "TryOut", L167) →
  `openRoom` (`LC` L1476+) → TV-on transition (`Showroom/Transition.lua`, own ScreenGui DisplayOrder 71) → HUD
  `GunPreviewScreen` in try-out mode (`Screens/GunPreviewScreen.lua` L32-41: banner "PREVIEW · TRY IT BEFORE YOU BUY"
  / "· YOU OWN THIS", a gold buy button TryBuyBtn, key bar, notes).
- The room: `ReplicatedStorage.Showroom.Room` cloned client-side at `Scene.Origin = CFrame.new(0, 3000, 0)`
  (`Showroom/Scene.lua` L29), its own lighting preset + grey StudioSky, undone on close. Size **40 × 24 × 60 studs**
  inner, back wall 38 studs in front of the character (`reference/weapon_showroom/code/D/RoomBuilder.lua` L44-50).
- Views: Front (opens here), Shoulder (test fire), Item Only (turntable) — V / D-pad up (`Showroom.lua` L13-15, 166).
- **Test fire** (`Showroom/TestFire.lua` L1-20): client-only, the weapon's real WeaponConfig numbers (`Showroom.Gun`),
  the match's projectile / beam / rocket visuals, muzzle splash, sounds, recoil, ink splats on the back wall
  (`Splats`). **No remote, no damage, no ink tank, no targets.** Only in Shoulder view.
- What a try-out can do per kind (`Showroom.tryOutInfo` / `viewsFor` L172-204): guns incl. the RPG = all 3 views +
  fire; **grenade = Front + Item Only, no throw**; **specials = Front only, empty-handed, no fire**.
- Keys (`Showroom/Input.lua` L33-42): Fire RT/click, Reload R/X, Inspect F/Y, View V/D-pad up, Items Q/E LB/RB,
  **Exit Esc / Backspace / B**. Exit → `closeRoom` (`LC` L1581+) → back to the Weapons screen as it was, no open wipe.
- The player cannot move in the room (a display puppet stands at CharacterPoint).

**Firing in the lobby:** not possible ✅ (by design). The lobby avatar is a LobbyPlateService walker driving a display
puppet, unarmed by default (`LCdir/LobbyWalk.lua` L1-40, `GunAttribute "LobbyGun"` L115); real firing
(WeaponController → RequestWeaponFire → WeaponService) needs a spawned combatant in a match.

**Test maps:** `TestingMap` is in the rotation (S2 `Config/RotationConfig.lua` L94, 10v10 bots); quick-play skips
IsTestMap maps. `SpecArena` exists only for spec runs (memory test-arena-removed). Studio-only dev queues
(`QueueConfig.lua` L241-326: DevSolo duel vs a bot, DevDummy, DevTurfWar; `StudioOnly = true`). `Match.NoRewards`
flag exists (`Types/Match.lua` L63). The old INKWAVE menu's "PRACTICE" just closes the menu
(`UIController/Menus/Screens/Home.lua` L37). The FPS template's respawning `Target` dummies script
(`reference/fps_template/source/ServerScriptService/Targets.Script.lua`) was **not** ported.

**What a separate "test range" needs (🔧):**
1. Space: a range model long enough for the Sniper (≥ 140 studs; today's room is 60), lanes/targets at e.g. 10 / 25 / 50
   / 100 studs; client-side far away like `Scene.Origin`, or server-side.
2. Movement: today's room has none. Either a client-only local walker (new) or a real combatant (server).
3. Targets: dummies with hurtboxes using `Shared/Weapons/HitZones` (head/body/limb) + floating damage numbers (the
   match's HitInk / CombatText look exists in MatchHud).
4. Grenade throw / abilities: client sims exist (`Shared/Weapons/Subs/BombSim`, `ThrowMath`, `Specials/TidalSlamSim`,
   `InkTempestSim`, `SubSpecialController` visuals) but the room never uses them.
5. Two routes: **(A) client-only range** = grow the Showroom (new Scene model + a local walker + client dummies + sims):
   no remote, no profile, no anti-cheat; feel ≈ match via TestFire. **(B) real practice** = a reserved-server "Practice"
   queue (MatchmakingService, mode Dummy/Duel, `NoRewards`, idle bot targets) or a lobby-server range zone where the
   player becomes a combatant — the second touches CharacterService / WeaponService / MatchPhases assumptions (large).
   A new HUD screen for (B) would also be a 26th registered screen and new requests (§9).

---

## 7. The live Weapons screen today

- **ScreenGui:** `StarterGui.UI.WeaponsScreen` (gui attribute `Version = "LoadoutV2"`), with two frames: `Screen`
  (InkShot Loadout V2) and `Minimal` (root attribute `Version = "WeaponsMinimal"`, 238 GuiObjects,
  `reference/lobby_minimal/build/weapons/CHANGES.md` L1-20).
- **Dispatcher:** `LCdir/Screens/WeaponsScreen.lua` L1-79: `MinimalStyle.isMinimal()` (attribute `LobbyStyle` ~=
  "Current", S2 `Config/MinimalStyle.lua` L6-9, L135-137) and a `Minimal` child → **`WeaponsScreenMin`** binds (LIVE);
  else V2 (`Version == "LoadoutV2"`) else V1. A failed minimal bind falls back.
- **Binder:** `LCdir/Screens/WeaponsScreenMin.lua` (1,836 lines; header L1-19; template refs L101-150). Model:
  `WeaponsMinModel` (reuses `LoadoutModel` + `WeaponsModel`). 3D gun: `LoadoutStage` (`Calm` option).
- **Controller:** LobbyController `binders[WeaponsScreen]` (`LC` L2553-2655): ctx = ItemCatalog, Skins, WeaponConfig,
  STATS, WeaponStats, PassiveConfig, Rarity, CrateConfig, BundleCatalog, SpecialConfig; actions Equip, Buy,
  SelectLoadout, SetPassives, MarkSeen, Bundle, Soon, WearSkin, Preview, Back.
- **DisplayOrder 41** (Menu 40 + Order 1, `UiScreens/ScreenPolicy.lua` L97; Transition "Pop", OpenWipe true) — but a
  minimal frame opens with **no splat wipe and no transition** (`UiScreens.lua` L76-90 `showsMinimal`, L437, L504).
- **How it opens:** lobby hotbar "Loadout" tab (`Screens/LobbyScreen/HudPolished.lua` L1378-1381 →
  `actions.Open("Loadouts")`) → `LobbyFlow.ScreenNames.Loadouts = "WeaponsScreen"` (`LobbyFlow.lua` L99-110, L304-314).
- **What it has:** Back (top-left; Backspace / B), title "Weapons", tabs Primary / Secondary / Utility / Abilities,
  coin + gem pills (amounts only, **no "+"**), search (/ key), the tab's list (status chips: In loadout / Owned / 🔒
  price / Soon), details: name, meta (tier · class · kills), 3D stage, **Stats · Skins · Passives** switch, action row
  **Preview** · **Gem** (says "soon") · **Buy** (two presses: price → Confirm → Buying…), key hints (L1426-1434).
  Buttons: `Action.Preview / Gem / Buy` L128; handlers Buy L1075, Preview L1082-1085, Gem L1088-1091, Back L1092-1094,
  wear L1096-1131, passives L1168.
- **Loadout rule ✅:** NO Equip anywhere (user 2026-10-29). Rows/lines say "In your loadout · change it when you join a
  match" / "Owned · pick it when you join a match" (`WeaponsMinModel.actions` L435-460). The loadout is picked at match
  join on `EquipScreen` (Popup 46 + 7 = DisplayOrder 53; `EquipController.EquipViewV4`, `RequestEquipLoadout`).

---

## 8. Currency

| Item | Today | Status |
|---|---|---|
| Coins | profile `Currency` (= coins), view `Coins` (`ProfileAdapter` L59); cap `ProgressionConfig.CurrencyMax` 1,000,000,000 (L95). Screens get `SetCurrency(data.Coins, nil)` (`LC` L522, 529, 617, 621) | ✅ |
| Gems | **no field anywhere**. `SetCurrency(coins, nil)` → the gem counter shows **0** (`LC` L20 "gems show 0, the game has none"; `HudPolished.lua` L2413-2414; `WeaponsScreenMin` L1539) | 🔧 |
| Buy a gun | client `buy(entry)` (`LC` L952-985; ShopModel two-press; 1 s spacing L141) → `RequestPurchaseItem { ItemId, SkinId? }` (`RequestSchemas` L109) → `InventoryService:Purchase` (S3 L161-166, L351-361). Price = `IC` Arsenal.Price (via `BC` Shop). Reasons: NotLoaded, Busy, UnknownItem, UnknownSkin, NotForSale, AlreadyOwned, ItemNotOwned, InsufficientFunds, PriceChanged, UpdateFailed. Answer Notify "PurchaseResult" | ✅ |
| "+" buttons | lobby HUD: both "+" show a "Soon!" bubble (`HudPolished.lua` L77-83 SoonText Coins "Buying coins", Gems "Gems"; L1406-1416). No coin dev products; StoreService sells only Robux skin bundles and their ProductIds are 0 (`BundleCatalog` L60-61) | 🆕 to copy the Soon bubble; real top-up 🔧 |
| "$" prices | nothing is priced in "$"; the largest price is 3,500 coins | — |

---

## 9. Limits

- **LobbyController top-level locals: 194 / 200** (counted: 194 lines start with `local ` in `LC`; its own comments
  L166, L243, L2505, L2926, L2936 say "194 / 200" and "new state belongs in a table or inside a function").
- **Menu DisplayOrders in use** (`ScreenPolicy.lua` L71-82, L89-132): 38 CrateOpen, 39 Pass, 40 Lobby, **41 Weapons**,
  42 Inventory, 43 WeaponShop, 44 GunPreview, 45 Gamemodes; 46 is Popup (MonetizationPack), 47-52 Results, 53 Equip,
  54 Matchmaking, 55 QuestCompleted, 57 Settings, 70 InkSplatter; showroom TV transition 71. **Free in the Menu layer:
  only Order ≤ -3 (37 and below).** FinalWeapons can reuse `WeaponsScreen` (41) as a new frame / Version: no new
  DisplayOrder needed.
- **Registered screens: 25** (`Keys.UiScreens` S2 `Types/Keys.lua` L257-295); pinned by `UiScreens.spec` (S5 L32-41
  "25 screens") and `Contracts.spec` (S5 L299 `toBe(25)`) and UiTemplatesLive. A separate TEST-range HUD = 26 → those
  specs change.
- **RequestSchemas validators: 14** (`RequestSchemas.lua` L85-142: Deploy, MapVote, SwitchSlot, Reload, SaveLoadout,
  SelectLoadout, EquipLoadout, PurchaseItem, StorePurchase, SetPassives, MarkSeen, OpenCrate, UseItem, WearSkin);
  pinned by `Contracts.spec` L72 `toBe(14)`; new requests also need the RemoteFuzz template.

---

## 10. On the screen with no backing system (plainly)

1. **"Lvl: 40"** — no per-weapon level or weapon XP exists. 🔧 (or 🆕 if it may show kill mastery / kills).
2. **Gems 999,999 and both "+" buttons** — no gems currency, no coin/gem purchase products. 🔧
3. **"$1,500,000"** — no "$" currency and no item near that price (max 3,500 coins). Placeholder.
4. **TEST "separate area to play around with the gun"** — only the static showroom try-out exists (no movement,
   no targets, grenade/abilities can't be tried). 🔧
5. **3×3 grid of 9 cards** — no tab has 9 items (Primary 4, Secondary 1, Utility 2, Ability 2 + 2 SOON). Either the grid
   shows fewer cards, or it shows skins (AK has 14 looks incl. Default), or more weapons are needed (🔧 content).
6. **"INK BLASTER"** — no weapon has that name ("Blaster" is the RPG's archetype). Use DisplayName.
7. **"InkSniper" name tag** — that's the id; the display name is "Ink Sniper" (short name "Sniper",
   `LoadoutModel.shortName` L327-329).
8. **HEADSHOT DAMAGE "500"** — placeholder; real values in §5.
9. **No Buy, Skins or Passives controls in the Figma** — the live screen has Buy (coins), a Skins tray (50 skins,
   worn per gun) and Passives (3 per gun, 2 equipped, unlocked by kills). The plan must place them or drop them.
10. **Ability card texts already stale on the live screen** — "10 s" lock (real 20 / 16 s) and key "Q / 4" (real X).
11. **RPG DPS 100** ignores its 8 s cooldown (balance build 11-04) — the stat card overstates it.

## Paths read (absolute)

- /Users/liamsantos/Roblox Splatoon/reference/weapon_balance/build/after/ReplicatedStorage.Shared.Config.ItemCatalog.lua
- /Users/liamsantos/Roblox Splatoon/reference/weapon_balance/build/after/ReplicatedStorage.Shared.Config.BalanceConfig.lua (+ .Paths.lua)
- /Users/liamsantos/Roblox Splatoon/reference/weapon_balance/build/after/ReplicatedStorage.Shared.Config.WeaponConfig.lua, …PassiveConfig.lua, …MeleeConfig.lua, …SubWeaponConfig.lua, …SpecialConfig.lua
- /Users/liamsantos/Roblox Splatoon/reference/weapon_balance/build/CHANGES.md
- /Users/liamsantos/Roblox Splatoon/reference/mobile_gameplay/live/src/ReplicatedStorage/Shared/Config/{Rarity,ItemRarity,CrateConfig,BundleCatalog,MinimalStyle,ProgressionConfig,RotationConfig,QueueConfig}.lua
- /Users/liamsantos/Roblox Splatoon/reference/mobile_gameplay/live/src/ReplicatedStorage/Shared/{Weapons/SkinLook.lua,Weapons/WeaponSlots.lua,Networking/RequestSchemas.lua,Input/KeyBinds.lua,Types/Keys.lua,Types/Match.lua}
- /Users/liamsantos/Roblox Splatoon/reference/mobile_gameplay/live/src/StarterPlayer/StarterPlayerScripts/Client/Controllers/LobbyController.lua
- …/LobbyController/{WeaponStats,WeaponsModel,WeaponsMinModel,LoadoutModel,LoadoutStage,WeaponModels,ProfileAdapter,LobbyFlow,LobbyWalk,Showroom}.lua
- …/LobbyController/Showroom/{Scene,TestFire,Input}.lua; …/LobbyController/Screens/{WeaponsScreen,WeaponsScreenMin,GunPreviewScreen}.lua; …/Screens/LobbyScreen/HudPolished.lua
- …/Controllers/UiScreens.lua, …/UiScreens/ScreenPolicy.lua, …/UIController/Menus/Model/LoadoutModel.lua
- /Users/liamsantos/Roblox Splatoon/reference/lobby_minimal/build/weapons/w3/code/{ProfileSchema,InventoryService,SkinWear}.lua; /Users/liamsantos/Roblox Splatoon/reference/lobby_minimal/build/weapons/CHANGES.md
- /Users/liamsantos/Roblox Splatoon/reference/final_gameplay_hud/build/cleanup/dump/view2330/src/ServerScriptService/Server/Services/{MatchService/MatchMachine.lua,ProgressionService/Rewards.lua,ProgressionService/Progression.lua}
- /Users/liamsantos/Roblox Splatoon/reference/lobby_hud_polished/build/lead/code/UiScreens.spec.lua; /Users/liamsantos/Roblox Splatoon/reference/lobby_hud_polished/build/matchbar/pull/Contracts.spec.lua
- /Users/liamsantos/Roblox Splatoon/reference/weapon_showroom/code/D/RoomBuilder.lua; /Users/liamsantos/Roblox Splatoon/reference/fps_template/source/ServerScriptService/Targets.Script.lua
