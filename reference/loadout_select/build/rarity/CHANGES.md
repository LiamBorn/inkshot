# LoadoutSelect: item rarity (ls-rarity) — LIVE in WIP (2026-10-17)

The request: the LoadoutSelect plan with every recommended pick (`../../PLAN.md` §6, **D5 A**: one `Rarity` per
weapon and ability, starting from today's tiers; **D6 A**: the user's Figma name gradients, gold Legendary, for weapons
and abilities; skins keep theirs). Session ls-rarity of the 4-session build (`../CONTRACT.md`, "Rarity").

## What is live

- **`ReplicatedStorage.Shared.Config.ItemRarity`** (NEW, pure data): where a weapon's or ability's tier comes from, and
  its looks. API (the contract's four + helpers):

  | Field | What |
  |---|---|
  | `Order` | `{ "Common", "Uncommon", "Rare", "Epic", "Legendary" }` (frozen) |
  | `of(id?) -> Tier` | the item's ItemCatalog `Rarity` field (a catalog skin id: the skin's own `Rarity`), else the price rule for an arsenal item, else `"Common"` (nil, `""`, unknown, `Random`, `Soon1/2`, `RainCloud` → Common) |
  | `ofItem(item?) -> Tier` | the same for a catalog item record (a misspelt field falls back to the price) |
  | `Tiers[itemId]` | `of(id)` for every arsenal weapon, every special and any item with a field (frozen); what the three readers build from |
  | `PriceTiers`, `byPrice(coins)` | the old fallback rule: free Common, < 2,000 Uncommon, < 3,000 Rare, < 3,500 Epic, else Legendary |
  | `isTier(v)`, `rank(tier?)` | one of Order? / 1..5 (unknown 1) |
  | `Gradient[tier]` | ColorSequence, keypoints 0 / 0.5 / 1 (UIGradient Rotation 0): Common #FFFFFF→#9C9C9C→#E0E0E0, Uncommon #70FF91→#00BC2C→#70FF91, Rare #6EFFF3→#0095FF→#6EFFF3, Epic #FF00EE→#9900FF→#FF00EE, Legendary #FFEA00→#FF8000→#FFEA00 |
  | `BarGradient[tier]` | the same, except Common's ends are white (#FFFFFF→#9C9C9C→#FFFFFF) |
  | `Color[tier]` | one Color3 per tier, the mock-up's splat / drip ink (PLAN D8 A): Common 222,226,234 · Uncommon 62,232,102 · Rare 44,170,255 · Epic 196,40,255 · Legendary 255,176,0 |

  Gradient values checked against the live HUD template (`GameplayHUDScreen.Screen.GunSlots.WeaponName.<Tier>.Text.Text`
  UIGradients: identical). The HUD's bars are baked pictures, not gradients; the Common bar export
  (`reference/gameplay_hud_new_figma_export/final/R136.png`) runs white → grey → white, which confirms Common's white bar ends.
- **`ItemCatalog`**: `export type ItemTier`, an optional `Rarity: ItemTier?` on `CatalogItem`, and a **`RARITY` table**
  (right after the `ARSENAL` prices) that sets it on every arsenal weapon and both specials with **today's tiers**:
  AK, Pistol, Grenade Common · Burst Rifle Uncommon · Shotgun, Tidal Slam Rare · Sniper, Ink Tempest Epic · RPG
  Legendary. An unknown id in RARITY only `warn`s (a typo never stops the catalog loading). Nothing else in the place read
  a `.Rarity` on catalog *items* (every existing read is on skins / crate results: checked with a source scan).
- **Nothing looks different in game:** `ItemRarity.Tiers` equals the three old maps exactly (checked live), so tile faces,
  the lobby Weapons tiles and the HUD names keep their tiers.

### What reads ItemRarity now

| Reader | How | Fallback (ItemRarity missing) |
|---|---|---|
| `EquipController.EquipViewV2.Tiers` (live Equip v2 tile faces until the lead's swap; then the rollback binder) | `{ Random = "Common" }` + `ItemRarity.Tiers`, built once at require | the old map (shop-price tiers) + Random |
| `LobbyController.LoadoutModel.Tiers` + `PriceTiers` (`tierOf` reads both: the lobby Weapons screen's tiles and cards) | `{ Random = "Common" }` + `ItemRarity.Tiers`; `PriceTiers = ItemRarity.PriceTiers` | the old map + Random; the old 4 steps |
| `UIController.MatchHud.Screens.GameplayHUDNew.tierOf` (the held gun's name, the ability names) | `ItemRarity.Tiers[id]` first, then LoadoutModel.Tiers, then its own copy (keeps `RainCloud = "Uncommon"`), then LoadoutModel.tierOf, then Common | LoadoutModel / its copy, as before |
| `EquipController.EquipViewV3` (ls-binder, coming) | `ItemRarity.of`, `Gradient`, `BarGradient`, `Color` | its own pcall + local copy |

Each reader finds the module with `FindFirstChild` + `pcall(require)` once at require time; the client Bootstrap waits for
`game:IsLoaded()` before it loads controllers, so the module is there. Proved both paths in a sandbox (loadstring of
the live sources with a swapped `require`): **without** ItemRarity all three give today's tiers (+ Random, RainCloud);
with a **fake** ItemRarity (`InkAK = "Legendary"`, `TidalSlam = "Common"`, a new gun `Epic`) all three follow it.

## How the user changes an item's rarity

1. Studio → `ReplicatedStorage › Shared › Config › ItemCatalog`, find `local RARITY` (just below the `ARSENAL` prices).
2. Change the tier string: `"Common"`, `"Uncommon"`, `"Rare"`, `"Epic"` or `"Legendary"` (exact spelling). A new gun or
   ability: add a line for it (without one, an arsenal gun gets its coin-price tier, an ability Common).
3. Every screen follows on the next play: the LoadoutSelect / Equip names and tile faces, the lobby Weapons tiles and
   cards, the match HUD's gun and ability names. Run the `Data/ItemRarity` specs: a misspelt tier is named there (in game
   ItemRarity ignores it and uses the price tier).
4. Heads-up: `Tests.Hud.GameplayHUDNew.spec` (not this session's) pins today's tiers in its "pure helpers" case
   (`tierOf("InkAK") == "Common"` … `InkTempest == "Epic"`) and its RPG case (`Slots.Tier == "Legendary"`,
   `WeaponName.Legendary.Visible`). Changing those items' tiers fails that spec until it compares with `ItemRarity.of`
   (flagged in the report to the lead). My own specs never pin an item to a tier.

## Code (checksum = (h*31+byte) % 2^32; copies in `before/` and `after/`)

| Script | Before (bytes / checksum) | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.ItemRarity` | — | 6192 / 3791178021 | NEW |
| `ReplicatedStorage.Shared.Config.ItemCatalog` | 22475 / 3858489924 | 24253 / 229821537 | header paragraph, `ItemTier`, `Rarity` field, `RARITY` table + the loop that sets it |
| `EquipController.EquipViewV2` | 55639 / 3589925455 | 56275 / 765171399 | the `Tiers` block only |
| `LobbyController.LoadoutModel` | 36199 / 1743828195 | 37260 / 2839124231 | header line 12-13, `ItemRarity` lookup, `Tiers`, `PriceTiers` |
| `UIController.MatchHud.Screens.GameplayHUDNew` | 79448 / 2862440136 | 79886 / 1314432439 | header line 26, the `Tiers` comment, `local ItemRarity = config("ItemRarity")`, 3 lines at the top of `tierOf` |

The before checksums equal the lead's pull (`../CONTRACT.md` table): nobody had changed these scripts. Re-pulled
right before editing (`pull/`), pushed with checksum-guarded `gen_push.py` manifests (`push_a.json`: ItemCatalog then
ItemRarity, so ItemRarity never saw an item without its field; `push_b.json`: the three readers; `push_c.json`: specs);
every push answered "match, compiles". Exact edits: `edits.py` (`python3 edits.py apply <Script> in out` re-applies them
to a fresh pull; `json` prints them for `multi_edit`).

## Specs

| Spec | Before | After | Change |
|---|---|---|---|
| `Tests.Data.ItemRarity.spec` | — | 10432 / 3395916459 | NEW, 12 cases: every arsenal weapon + special has a valid Rarity; Order (= skins' Rarity.Order); of() = the field; of() fallbacks (nil / "" / unknown / Random / Soon / RainCloud / non-string → Common); skin ids → the skin's own; ofItem (field, price steps, misspelt → price, Common); byPrice + PriceTiers; Tiers (complete, nothing extra, frozen); isTier / rank; gradients 3 keypoints at 0 / 0.5 / 1 with the Figma values, Common bar white ends, Color per tier; the live HUD WeaponName gradients equal (when that HUD is live); the three readers give `ItemRarity.of` for every item + keep Random |
| `Tests.Lobby.LoadoutModel.spec` | 53817 / 3569812866 | 54873 / 2150835863 | "Tiers is a copy of the live EquipViewV2.Tiers" → "LoadoutModel.Tiers and the live EquipViewV2.Tiers both read ItemRarity (+ the Random tile)" (+ `PriceTiers` equals ItemRarity's); the price-fallback case checks ItemRarity's rule at every arsenal price instead of "prices and tiers stay in step"; the cases that pinned an item to today's tier (starters Common, Tidal Slam, AK entry, Sniper, RPG, the card table) now expect `ItemRarity.of(item)` (D5 A: the user sets tiers) |

Results (Edit mode, filtered, Studio drawing):

| Filter | Before | After |
|---|---|---|
| `Data` | 422 / 0 / 2 | **434 / 0 / 2** (+12 Data/ItemRarity) |
| `Data/ItemRarity` | — | **12 / 0 / 0** |
| `Lobby/LoadoutModel` | 61 / 0 / 0 | **61 / 0 / 0** |
| `Equip/EquipViewV2` | 12 / 0 / 0 | **12 / 0 / 0** |
| `Hud/GameplayHUDNew` (the HUD spec that covers the weapon-name tiers) | 10 / 0 / 0 | **10 / 0 / 0** |

Full suite and playtests: not run here (the lead's job).

## Rollback

- Quick: rename `ReplicatedStorage.Shared.Config.ItemRarity` (e.g. `ItemRarity_Off`): the three readers fall back to
  their copies of today's tiers (proved in the sandbox). `Data/ItemRarity` and the Lobby spec's first Tiers case then
  fail, as they should.
- Full: `rollback.lua` (5886 / 3962952152, from `rollback.json`; serve this folder on 8955 first) writes the `before/`
  copies of GameplayHUDNew, EquipViewV2, LoadoutModel, the Lobby spec and ItemCatalog, each only if it still equals its
  `after/` copy; then delete `ItemRarity` and `Tests.Data.ItemRarity.spec` by hand.

## Not done / open

- The lead: the full suite and the live check (in the swap playtest, the HUD's held-gun name and the Equip / LoadoutSelect
  names should look exactly as before).
- Follow-up suggestion: let `Tests.Hud.GameplayHUDNew.spec` compare with `ItemRarity.of` instead of literal tiers, so the
  user can re-tier an item without a red spec.
