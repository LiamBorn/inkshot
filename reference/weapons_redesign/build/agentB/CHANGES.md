# Agent B: Lobby/WeaponsModel spec (2026-10-13)

New script: `ServerStorage.Tests.Lobby["WeaponsModel.spec"]` (ModuleScript, created with execute_luau +
`ScriptEditorService:UpdateSourceAsync`). Local copy: `WeaponsModel.spec.lua` (this folder).
Source checksum (h*31+byte mod 2^32): **4284889885** (59,015 bytes).
No product code or other script was touched.

Tested against: WeaponsModel 1846351468 and PassiveConfig 769664528 (both match `code/new/`).

Filter result: `TESTS PASSED: 49 passed, 0 failed, 1 skipped [filter: Lobby/WeaponsModel]`

## Coverage
It uses the real configs (ItemCatalog, WeaponConfig, SubWeaponConfig, SpecialConfig, PassiveConfig, Rarity,
CrateConfig, BundleCatalog, PlayerConfig.Ink) and the ctx that LobbyController builds. Data and Loadout are plain
fakes. Purchase views come from `ShopModel.idle/press`, and one case goes through `ProfileAdapter.fromView`.

- **Constants and lookups:** Categories, SoonAbilities, DefaultSkin, isSoon, name, price, slotOf, Classes, owns,
  equipped, kills (including TidalSlam / InkTempest, NaN, non-numbers), formatCoins.
- **Tabs:** every arsenal gun appears once in its slot's tab, and the specials plus Soon1/2 appear in Abilities.
  Hidden guns are left out. Owned guns come first by shop order, then guns for sale by ascending price. Also count.
- **Rows:** Equipped, Kills (`1 kill`, `1,234 kills`), Price or Poor with the badge, Ability, Soon, and the NEW
  badge.
- **Button:** Soon, Equipped, Equip, Equip Skin, Buy, Need (shows the coins missing), Confirm (only for the same
  gun), Pending (`BUYING...`), Source (`FROM <CRATE>` / `NOT OWNED`), Bundle (`GET IT IN THE <BUNDLE>`).
- **Mastery:** the 10 / 50 / 150 segments, the text, the nodes, `Buy to start`, `MAXED`.
- **Stats:** DPS, Damage, Head, Fire Rate and Fire Mode are worked out from WeaponConfig for all 6 guns and
  cross-checked with `WeaponStats.rows`. The grenade has its own rows. Bars are shares of the arsenal maxima, and the
  best gun fills each bar. Also the extras line.
- **Passive mods:** `applyMods` with `*` and `+` on a deep copy, in stacking order, ignoring bad paths. Every
  PassiveConfig mod path resolves to a number. Stats ignore passives while EffectsEnabled is false. With it forced
  true, the numbers and `+` deltas change (Snap Burst, Quick Mag + Deep Mag, grenade fuse / blast).
- **Passives:** tiles (tier, Unlocked, Have, Need, Equipped), equippedPassives, toggle (on, second one, Full,
  off, empty list, Locked at 9 / 49 / 149, another gun's id, NotOwned), and the profile is never mutated.
- **NEW badges:** the seenKey format, newKeys, agreement with passives() and skins() New, alert (affordable, new
  skin, new passive, never Abilities), and a starter profile through ProfileAdapter that has nothing new.
- **Skins:** Default first, then owned skins rarest first, then locked ones rarest first, with ties broken by
  SortOrder. Every gun's tray. skinSource for crates, bundles, coins and none.
- **Ability card:** abilityRows for Tidal Slam / Ink Tempest from SpecialConfig, and the soon slots.

## Product findings
1. **Skipped test: the Abilities order.** `WeaponsModel.lua:131-133` sorts the specials by ItemCatalog
   `SortOrder` (TidalSlam 1, InkTempest 2), so the list opens on Tidal Slam. PLAN §4.2 and the approved preview
   (`preview/src/data.js` `ABILITY_ORDER`) want Ink Tempest, Tidal Slam, SOON, SOON.
   - Fix: give the model an explicit order, e.g. `WeaponsModel.AbilityOrder = {"InkTempest", "TidalSlam"}`, with
     SortOrder as the fallback. Changing the catalog SortOrder would also move the lobby's special cycle
     (`specialsOwned`).
   - Then switch the `t.skip` to `t.it`.
2. These are minor and have no test:
   - The header doc lists `mastery(kills, owned)` and `newKeys/passives/toggle` without the extra `unlocks` / `ctx`
     parameters.
   - Stat deltas always get a `+` prefix (lines 427/433), so a lowered value would read `+-5`. No passive lowers
     DPS or rate today.
   - `stats()` ignores a definition's `HeadDamage`, which `WeaponStats.rows` honours. No gun has one today.
