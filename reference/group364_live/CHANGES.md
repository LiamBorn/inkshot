# Group 364 is the live weapon shop (WIP place, 2026-10-05)

User request: "Make Group 364 the live weapon shop".

## The user's choices

Asked before the work started:
- **Tabs**: the game has no SMG.
  - The Ink Pistol goes in **MISC**, with the Ink RPG and the Ink Grenade.
  - The **SMGS** tab keeps its label, is greyed out, and a click says "SMGs - coming soon".
  - The other tabs: RIFLES = Ink AK + Ink Burst Rifle, SHOTGUNS = Ink Shotgun, SNIPERS = Ink Sniper.
- **NORMAL CHEST**: the game has no chests or premium items, so it shows as **coming soon**: the header and
  the two designer slots, empty and locked. A click says "Chests - coming soon".

## What changed in Studio

| Where | Change |
|---|---|
| `StarterGui.UI.WeaponShopScreen` | Now Figma Group 364 (all anchors 0.5, 0.5), moved up from `Drafts.WeaponShopScreen_Group364`. |
| `StarterGui.UI.Drafts.WeaponShopScreen_Group317` | The previous live shop (Group 317), kept as a backup. |
| `StarterGui.UI.LobbyScreen.Screen.LobbySettingsBtn` | New designer part: the lobby's settings button (see below). |
| `LobbyController/Screens/WeaponShopScreen` | Rewritten for Group 364 (it binds only Group 364; see "Roll back"). |
| `LobbyController/ShopModel` | The new tabs; `ShopModel.offered`; `RowSize` replaces `GroupSize`. |
| `LobbyController` | Comments and the SKINS button's path. |
| `Tests/Lobby/LobbyScreens.spec`, `LobbyLayout.spec`, `ShopModel.spec` | Updated and new tests. |

The screen keeps its registered name, so `Keys.UiScreens`, `ScreenPolicy`, UiScreens and the 12-screen specs
are unchanged.

### Template changes (`make_live.lua`, one undo step)

1. The live Group 317 shop → `Drafts.WeaponShopScreen_Group317`.
2. `Drafts.WeaponShopScreen_Group364` → `StarterGui.UI.WeaponShopScreen`.
3. `LobbyScreen.Screen.LobbySettingsBtn` is added.
   - Before: the lobby's settings button was a runtime copy of a close button, first the loadout screen's
     (Group 326) and later the shop's (Group 317).
   - Groups 357 and 364 have BACK buttons instead, so the lobby template now carries the button itself:
     Group 317's CloseBtn art without its X, plus the gear (all anchors 0.5, 0.5).
   - `Screens/LobbyScreen` uses an existing `LobbySettingsBtn` as it is. It only adds the "K" key hint.
   - The button is now visible and editable in Studio.

Nothing else in the 364 template changed. The binder adapts to it at runtime, in the PlayerGui copy only.

## What the screen does now

- **Tabs**: RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC. Q / E or LB / RB cycle them and skip SMGS.
  - The open tab takes the design's **selected look**, read from the template: the authored SMGS tab's lime
    face, glow and splatter.
  - The other tabs take the normal look (the authored RIFLES tab).
  - SMGS: greyed out and "soon".
  - Picker mode: tabs without an owned item for the slot are disabled.
- **Weapon list**: OWNED / FOR SALE / NORMAL CHEST, laid out from the open tab's items.
  - Each group sits under its header, in rows of three, with each row centred. The measures are read from
    the designer's grid.
  - Empty OWNED / FOR SALE groups are left out. If a group needs more slots than the design has, copies of
    the designer's slot are added (e.g. MISC can have 3 owned).
  - Every slot shows its weapon's 3D render in the designer's tilted Render frame; the designer's pictures
    and the dice go.
  - For-sale renders are dimmed to 75 %, as designed, and carry the lock badge.
  - The equipped item wears the check badge.
  - The selected slot takes the design's selected look: Owned2Btn's lime outline and glow.
  - Picker mode: only the slot's owned items, under the slot's name (e.g. UTILITY).
- **Stats card**:
  - **Title**: the item's name; the box widens to fit it.
  - **Chip**: the exists count / serial, else OWNED / FOR SALE, as before. The chip grows with its text.
  - **Stat1-6**: WeaponStats, as before.
  - **Spread Per Shot**: each bar's height follows the weapon's spread (a full bar = 8°), with its number above.
  - **EquipBtn**: EQUIPPED / EQUIP / BUY → CONFIRM → BUYING… / NEED / LEVEL / SOON.
    - EQUIPPED keeps the design's bright look; a click does nothing.
    - The other states that can't be pressed are dimmed.
- **Render**: the big spinnable 3D preview of the selected item replaces the designer's picture. It is
  centred on the Render and 1.5 × 1.23 its size, with no splat. The lobby avatar steps out as before.
- **Bottom buttons**: SKINS cycles skins (only the default exists, so "soon"). FAVORITE / CONTRACTS /
  CHARMS / KILL FX are "soon".
- **Currency**: the profile's coins (counting up / down while the shop is shown) and gems 0. The + buttons
  are "soon".
- **BACK** returns.
- **Top bar**: the tabs and coin rows sit under Roblox's top bar in Figma, so the whole content moves below it
  (`Common.fitScreenTopbar(gui, {})`).
- **Dropped**: Group 317's NET WORTH / WEAPONS COLLECTED counters. Group 364 has no place for them.

## Code edits

All edits are exact-text replacements that can be re-applied after an InkSync / Rojo overwrite:
- `code/patch_shopmodel.py`, `code/patch_controller.py`, `code/patch_specs.py`;
- `code/WeaponShopScreen.lua` replaces its file whole.

`*.before.lua` are the Studio sources before the change, and `*.patch` the unified diffs. Checksums are
`(h*31+byte) mod 2^32`. `code/push.lua` pushes all six scripts, and only if each is still at its "before"
checksum.

| Script | Before | After |
|---|---|---|
| `LobbyController/Screens/WeaponShopScreen` | 3870776429 | **1509289126** |
| `LobbyController/ShopModel` | 2088198578 | **2973656652** |
| `LobbyController` | 1473944239 | **2280050180** |
| `Tests/Lobby/LobbyScreens.spec` | 3111405070 | **267507484** |
| `Tests/Lobby/LobbyLayout.spec` | 1732205967 | **1678073607** |
| `Tests/Lobby/ShopModel.spec` | 2212699721 | **1206135939** |

## Verified

- **Before the swap**: `code/smoke.lua` ran the new ShopModel and binder, injected into a FreshRequire loader, on
  detached copies of the draft. Every flow behaved as planned and nothing was left in the template.
  (`code/preview.lua` is the same setup as a viewport preview.)
- **Tests after the swap**:
  - Lobby: 133 passed (LobbyScreens 10/10, including the three new shop tests and both rollback tests).
  - UIKit: 93 passed.
  - **Full suite: 3216 passed, 0 failed, 88 skipped.**
- **Playtest** (Studio, 1920×1080, the Studio test profile):
  - **The shop opens** from the lobby on RIFLES (loadout 4's primary): the Ink AK and Ink Burst Rifle owned, the AK
    equipped and selected, NORMAL CHEST as two locked slots, coins 3,318 and gems 0 (`playtest_rifles.jpg`).
  - The 3D renders show inside the tilted slot frames, and the big preview spins in the centre.
  - The whole content sits below the top bar.
  - **Tabs**:
    - SHOTGUNS: EQUIP.
    - SNIPERS: OWNED left out; BUY 3,000 → CONFIRM 3,000? → BUY again after 3 s (nothing was bought).
    - MISC: grenade and pistol owned and checked; the RPG dimmed and locked, NEED 3,500 (`playtest_misc.jpg`).
  - **Notices**: SMGS says "SMGs - coming soon", a chest slot "Chests - coming soon".
  - **BACK** returns to the lobby. The lobby's settings button (now the template's) shows the gear and its "K"
    hint (`playtest_lobby.jpg`).
  - **Picker**: the loadout editor's Secondary pick opens the picker with SECONDARY over the pistol (EQUIPPED);
    RIFLES / SHOTGUNS / SNIPERS are disabled and SMGS stays "soon" (`playtest_picker.jpg`).
  - No errors in the output.
  - The test profile ended as it started: loadout 4, Ink AK primary, 3,318 coins. Nothing was bought or equipped.

## Roll back

1. Swap the screens back: `WeaponShopScreen` → `Drafts.WeaponShopScreen_Group364`, then
   `Drafts.WeaponShopScreen_Group317` → `StarterGui.UI.WeaponShopScreen`.
2. Restore `code/WeaponShopScreen.before.lua` and `code/ShopModel.before.lua`, and the specs' `.before.lua` files.
   Unlike the 357 loadout binder, this binder only handles Group 364.
3. `LobbySettingsBtn` can stay; the lobby uses it either way.
