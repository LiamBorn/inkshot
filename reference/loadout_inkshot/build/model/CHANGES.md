# Model session: LoadoutModel + spec (InkShot Loadout build, 2026-10-15)

## Pushed (WIP place, Studio 535378d6-…, Edit mode)

| Studio path | Kind | Checksum `(h*31+byte) % 2^32` | Bytes | Local copy |
|---|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LoadoutModel` | NEW ModuleScript, `--!strict`, pure | **1743828195** | 36,199 | `LoadoutModel.lua` |
| `ServerStorage.Tests.Lobby.LoadoutModel.spec` | NEW ModuleScript (created as `LoadoutModelSpec` with multi_edit, renamed) | **3569812866** | 53,817 | `LoadoutModel.spec.lua` |

- Push recipe: a placeholder made with multi_edit, then `ScriptEditorService:UpdateSourceAsync` of the local file served on
  `127.0.0.1:8894` (before = my placeholder 144777207, download checksum checked, after checksum checked). The module
  was pushed twice (2436023301, then 1743828195 after renaming a `number` parameter that shadowed the type name).
- **Nothing that already existed was edited.** No playtest. Only filtered specs were run.

## Specs

| Filter | Result |
|---|---|
| `Lobby/LoadoutModel` | **61 passed, 0 failed, 0 skipped** (~2.0 s) |
| `Lobby/WeaponsModel` | **50 passed, 0 failed, 0 skipped** (unchanged, still green) |

The spec runs against the real configs (ItemCatalog, WeaponConfig, SubWeaponConfig, SpecialConfig, PassiveConfig, Rarity,
CrateConfig, BundleCatalog), the way `Tests.Lobby.WeaponsModel.spec` does, with fake Data / Loadout / Purchase tables and
no instances. One case requires `EquipController.EquipViewV2` and checks that `LoadoutModel.Tiers` still equals
`EquipViewV2.Tiers`, so the copy can't drift.

## Live sources read (pulled 2026-10-15, checksums at pull time)

WeaponsModel 2756377520 · WeaponStats 1223190851 · ItemCatalog 3858489924 · EquipViewV2 3589925455 (Tiers at `:89-97`) ·
WeaponsModel.spec 3415055618 · ShopModel 2973656652 · ProfileAdapter 2893615475 · LoadoutRules 3631138867 ·
AdminController.PanelModel (matchTier / rank / isWordStart copied) · LobbyController (PURCHASE_REASONS, weapons ctx).

## API (as delivered; contract names unchanged)

```lua
LoadoutModel.Slots, .AbilityKeys, .Tiers            -- as the contract; Tiers = copy of EquipViewV2.Tiers (source named)
LoadoutModel.tierOf(id, ctx) : string               -- Tiers, then by price (PriceTiers: <1 Common, <2000 Uncommon,
                                                    --   <3000 Rare, <3500 Epic, else Legendary); SOON = Common
LoadoutModel.slotItem(slotKey, loadout, ctx) : string?
LoadoutModel.categoryOf(id, ctx) : string?          -- nil for ids that are not Loadout items (hidden guns, cosmetics)
LoadoutModel.list(slotKey, query, data, ctx, loadout?) : { Entry }
LoadoutModel.skinList(itemId, query, data, loadout, ctx) : { SkinEntry }
LoadoutModel.card(id, skinId?, data, loadout, ctx) : Card
LoadoutModel.buttons(id, skinId?, view, ctx) : { Button }
LoadoutModel.toast(kind, info) : (string, "Gold"|"Green"|"Red"|"White")
LoadoutModel.version(placeVersion, country, pingMs) : string
-- extra helpers (additive)
LoadoutModel.name(id, ctx)            -- SOON slots read "Rain Cloud" / "Splash" (WeaponsModel.name says "???")
LoadoutModel.shortName(name)          -- "Ink AK" -> "AK" (only a leading "Ink ")
LoadoutModel.categoryOfSlot(slotKey)  -- "Ability1".."3" -> "Ability"
LoadoutModel.slotKeyOf(id, ctx)       -- the page a search pick from another slot moves to ("Ability" -> "Ability1")
LoadoutModel.kindOf(id, ctx)          -- "Gun" | "Utility" | "Ability" | "Soon" (unknown ids: "Soon"); use it for stage:Show's state.Kind
LoadoutModel.matchTier(label, query)  -- 0 exact | 1 prefix | 2 word start | 3 substring | nil (for "N found" etc.)
-- constants: Categories, Roles, DefaultSkin, None ("—"), SoonOf, SoonNames, PriceTiers, SlotLabels, RowLabels, Better,
--            Effects, AbilityKey ("Q / 4"), PurchaseReasons, Countries
```

Real outputs (Studio probe, AK equipped, 2,500 coins):
- `Ink AK [Common/Gun]`: 340 · 34 · 60 · 600 RPM · 64 STUDS · AUTO
- `Ink Sniper [Epic/Gun, kills hidden]`: 133.3 ▼ · 120 ▲ · 210 ▲ · 67 RPM ▼ · 138 STUDS ▲ · CHARGE
- `Ink Grenade [Common/Utility]`: 140 → 40 · 12 STUDS · 50 INK · 72 · 0.95 s · THROW
- `Ink Tempest [Epic/Ability]` (Tidal Slam equipped): STORM CLOUD · 68 /s · 13.6 STUDS ▼ · 6.5 s · 5 s · Q / 4
- `Rain Cloud [Soon]`: — ×6
- Buttons AK: `EQUIPPED (grey, off) · PREVIEW · SKINS`; Sniper: `3,000 (gold, Kind Need) · PREVIEW`
- `list("Ability1", "r")`: Rain Cloud#1, Burst Rifle@Primary#2, RPG@Utility#2, AK@Primary#2 (by its class "Assault Rifle"), Sniper@Primary#3, Grenade@Utility#3
- `version(12544, "US", 34)` = `v12544 (BETA) • United States • 34ms`

## Additions and deviations from CONTRACT.md (and why)

1. **`list` has an optional 5th argument `loadout`.** `Entry.Equipped` needs a loadout, and the contract signature has none.
   It defaults to `data.Loadouts[data.Selected]`. Pass the binder's loadout when it holds unsaved edits.
2. **A query filters this slot's items too.** They keep their order, and the other slots' matches follow, ranked. This is
   what the preview does (`matches()`) and what PLAN §5.3 says ("this slot's matches stay in place").
3. **Search aliases.** An item also matches on its class line (`WeaponsModel.Classes`: "Launcher", "Assault Rifle",
   "Special"…). A name match beats an alias match of the same tier, as in `PanelModel.rank`. So "launcher" finds the RPG
   and "special" finds both abilities.
4. **Extra fields** (additive):
   - `Entry.Match` (the search tier).
   - `SkinEntry.New` and `SkinEntry.Match`.
   - `Card`: `Id`, `SkinId`, `Name`, `Category`, `Owned`, `Locked`, `Soon`, `Passives` (`WeaponsModel.passives` tiles for D9's badges; `{}` for abilities and SOON).
   - `Row.Delta`: the equipped passives' change, e.g. `"+19.6"` on the RPG's RANGE with Long Flight, `"-0.24"` on FUSE with Short Fuse.
   - `Button`: `Armed` and `Need` on Buy; `Source` on a locked skin.
5. **`ShowKills = not Soon and not Locked`, and `Locked` includes an unowned previewed skin.** This follows the preview,
   where a locked skin gets the padlock and hides the kills.
6. **A locked skin's button** is `Role "Equip"`, Face Grey, Text "IN CRATES" / "IN BUNDLE" ("LOCKED" when there is no
   source), `Enabled = true`, `Kind "Source"` / `"Bundle"` (WeaponsModel's kinds). It sits in EquipBtn. The binder's press
   is `toast("Source", { Source = button.Source })`.
7. **SOON button** = `Role "Buy"`, Grey, "SOON", **`Enabled = false`** (as the contract says), `Kind "Soon"`. PLAN §5.2
   also wants the toast "More abilities are on the way" on a press. The binder must still catch a press of this disabled
   button (`toast("Soon")`), or treat `Kind "Soon"` as pressable.
8. **Not enough coins.** `Kind "Need"` (WeaponsModel). The text stays the price with a coin, and reads "SURE?" while
   armed. `Need` = the coins missing. Suggested binder press:
   - `Kind == "Need" and Armed` → `toast("Poor", { Need = b.Need })` + shake, and no server round trip.
   - otherwise → `actions.Buy(entry)`, which arms or sends.
   - `Kind "Pending"` = "BUYING..." (off).
   - `Kind "Soon"` (Grey, off) = not for sale (price 0). This never happens for the arsenal.
9. **Equip text is always "EQUIP" / "EQUIPPED".** WeaponsModel's "EQUIP SKIN" doesn't fit the Figma's 175 px button. Kind
   stays `"Equip"`. In items mode a gun counts as EQUIPPED whatever skin it wears. (WeaponsModel.button with no Skin would
   say "EQUIP SKIN" for a gun that wears a skin.)
10. **Kinds of the extra buttons:** Preview = `"Preview"`, SKINS = `"Skins"`, WEAPONS = `"Weapons"`. These are not
    WeaponsModel kinds.
11. **Card values.**
    - DPS keeps WeaponsModel's one decimal ("133.3", "272.7"), and pellets read " x8" (WeaponsModel's text).
    - FIRE RATE = round(rate × 60) RPM. RANGE = the (passive-modded) `Range`.
    - Ability DAMAGE / LASTS / LOCK AFTER USE are `WeaponsModel.abilityRows`' values ("68 /s", "6.5 s", "5 s"). Tidal Slam's LASTS = "INSTANT".
    - AREA = the outer radius (Tidal Slam `Blast.Radius` 20.8, Ink Tempest `Cloud.Radius` 13.6).
    - KEY = `LoadoutModel.AbilityKey` "Q / 4" (InputConfig's Special keys with GameplayNew), or `ctx.AbilityKey` when set (e.g. a gamepad glyph).
12. **Arrows** compare against the item in the same category of the given loadout (Ability = `loadout.Special`), only for
    the same card kind. They use one-decimal rounding and RPM as whole numbers.
    - Which rows: guns get all five number rows. The grenade gets DAMAGE ▲, BLAST RADIUS ▲, INK COST ▼, THROW SPEED ▲,
      FUSE ▼. Abilities get AREA only (their DAMAGE rows aren't comparable).
    - The arrows are always computed. The binder shows them only on Select / items mode, if it wants the preview's rule.
13. **Toasts.**
    - "Bought" reads "<Name> unlocked!" (PLAN §5.5), not LobbyController's longer "…Get 10 kills…".
    - Extra kinds: `Crate` / `Bundle` (from a name), `NotSaved` ("Loadout not saved (Reason)"), `SoonSlot` (the Home Ability 2/3 tiles).
    - `Refused` with `Reason = "InsufficientFunds"` plus a `Need` reads like `Poor`.
    - The bundle text with the live bundle reads "Comes with the TEST BUNDLE (Shop)", because the bundle's DisplayName is "TEST BUNDLE".
14. **`version`** maps a 2-letter country code (what `LocalizationService:GetCountryRegionForPlayerAsync` returns) to a
    name for 43 common codes; any other text is shown as given. A missing or negative ping, or an empty country, drops
    that part. Studio's `game.PlaceVersion` is 0, so it shows "v0 (BETA)" there.

## For the lead to wire

- `ctx` = the existing `weaponsUi.Ctx`; add `AbilityKey` only if you want a device glyph.
- Search hit from another slot: `slotKey = LoadoutModel.slotKeyOf(entry.Id, ctx)` before showing it, so EQUIP lands in
  the right slot. `entry.InSlot == false` → show the chip `LoadoutModel.SlotLabels[entry.Category]`.
- Equip toasts: `toast("Equipped", { Slot = slotKey })`, `toast("SkinEquipped", { SkinName, Name })`.
- On PurchaseResult in the V2 binder: `toast("Bought", { Name })` / `toast("Refused", { Reason, Need })`.
- Stage: `stage:Show(id, skinId, { Locked = card.Locked, Soon = card.Soon, Kind = card.Kind }, …)`.
