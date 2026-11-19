# Agent A: screen-binder specs (Weapons screen build, 2026-10-13)

Only these two spec scripts were edited. No product code and no StarterGui.UI template was touched.

| Script (Studio) | Checksum (h*31+byte mod 2^32) | Local copy |
|---|---|---|
| ServerStorage.Tests.Lobby.LobbyScreens.spec (changed) | 835633452 -> **660097850** (36,023 bytes) | `LobbyScreens.spec.lua` (before: `LobbyScreens.spec.before.lua`) |
| ServerStorage.Tests.Lobby.WeaponsScreen.spec (new ModuleScript) | **1420672364** (42,243 bytes) | `WeaponsScreen.spec.lua` |

Push method: the spec names contain a dot, so multi_edit/script_read can't address them. The changes were exact-string
edits applied locally (`edit_lobbyscreens.py` in the scratchpad asserted each old string occurs exactly once). Each
was pushed with a guard: the current Studio checksum must equal the known base, then GetAsync from
127.0.0.1:8917, verify the checksum, and ScriptEditorService:UpdateSourceAsync. The new spec was created with
execute_luau (Instance.new + parent into Tests.Lobby; that worked).

## LobbyScreens.spec
- New helper `drafted(name)` returns a ScreenGui parked in StarterGui.UI.Drafts, or nil.
- The `LoadoutScreen` describe's Group 357 test is now "(Group 357, rollback)". It clones
  Drafts.LoadoutScreen_Group357 and compares glows/colours against that parked copy. It registers as `t.skip` when
  the copy is missing. The Group 326 rollback test there is unchanged.
- The `LoadoutEditScreen` describe's Group 362 test is now "(Group 362, rollback)". It clones
  Drafts.LoadoutEditScreen_Group362 and is skipped the same way.
- "never leaves anything in the designer templates" now checks LobbyScreen, **WeaponsScreen** and WeaponShopScreen.
  It also checks the two parked loadout copies when they exist.

## WeaponsScreen.spec (9 tests, describe "WeaponsScreen")
- Setup:
  - Detached, script-free clone (ScreenCloner.CloneScreen) of StarterGui.UI.WeaponsScreen.
  - The ctx is built like LobbyController's `binders[Keys.UiScreens.WeaponsScreen]` (real ItemCatalog / WeaponConfig /
    SubWeaponConfig / PlayerConfig / PassiveConfig / Rarity / CrateConfig / BundleCatalog / SpecialConfig, the same
    headMultiplier reader).
  - A ProfileAdapter.fromView mock: 2,000 coins; AK at 60 kills with Quick Mag on; Pixel Camo worn; Chalk new.
  - The fake actions record each call and do what the controller does:
    - Buy runs ShopModel.press and refreshes.
    - SetPassives / MarkSeen update the data and refresh.
- Tests:
  1. Refresh: the Primary rows and order, chips, tab counts/badges, selected-tab look, row check/badge/lock/glow, the
     card (title, kills, mastery text + fill, button, ribbon), Hint, preview item/skin, and the coin counters.
  2. The four tabs' rows (Abilities in WeaponsModel.AbilityOrder: Ink Tempest, Tidal Slam, Soon1, Soon2), headings,
     tab clicks, CycleTab wrap, row clicks, the pick each tab remembers, and soon rows.
  3. Select: title, the 5 stats (equal to WeaponsModel.stats, fire mode equal to WeaponStats), kills count-up, mastery
     nodes, the mastery fill refilling on its own tween (timed only when a tween probe shows Studio is drawing), the
     dive, a skin passed to Select, ability rows/description/emblem/no Hint, and the soon slot.
  4. The action button:
     - EQUIPPED (no-op), EQUIP, an ability (no skin), EQUIP SKIN, bundle -> actions.Bundle, crate -> notice, NEED ->
       notice only.
     - BUY 1,500 -> CONFIRM 1,500? (Buy #1, nothing sent, the timer drains) -> second press sends -> BUYING... ->
       a press while pending does nothing.
     - When the profile shows the gun: the padlock goes, EQUIP, and the UNLOCKED! stamp.
     - SOON.
  5. Passive orbs: lock/shade/progress/ring/check/new at 60 kills (10/50 unlocked, 150 locked), icons from the Art
     attributes, focus, toggling on (MarkSeen + SetPassives), locked notice, 200 kills (seen, Full), toggling off,
     a gun not owned (all locked, "buy it" notice), abilities hidden.
  6. Skins strip: model order, count, tiles (check/selected/lock/new), 3 pages with Prev/Next, a new skin clicked
     (MarkSeen, preview, EQUIP SKIN -> Equip), a locked skin preview, back to default, grenade/ability empty text.
  7. Pips 1-4: selected look, SelectLoadout only for another pip, notice, the screen following Selected = 3, BACK,
     the + buttons -> Soon, GetDefault, and the gamepad links.
  8. Step: about 3.5 s of frames through PlayIntro, tab changes, a dive, an equip stamp and a coin count; then the
     intro's delayed surfacing runs.
  9. Destroy: preview frame and notice gone, no droplets left, no button reaches an action or the binder, and the
     template's descendant count is unchanged with no runtime markers.

## Results
- `Lobby/LobbyScreens`: TESTS PASSED: 10 passed, 0 failed, 0 skipped.
- `Lobby/WeaponsScreen`: TESTS PASSED: 9 passed, 0 failed, 0 skipped. These were run against WeaponsScreen
  1141240288 and WeaponsModel 1500295954, after the lead's AbilityOrder and mastery-tween push.
- `Lobby`: TESTS PASSED: 329 passed, 0 failed, 1 skipped (10485 ms).

## Notes for the lead
- The binder calls actions.Buy on both the BUY and the CONFIRM press. The two-step lives in LobbyController.buy
  (ShopModel.press), and the spec's fake reproduces it.
- A `.Selected` gotcha: on the skin tiles' "Selected" frame, `tile.Selected` is the GuiObject.Selected property (a
  boolean), not the child. The spec reads it with FindFirstChild.
