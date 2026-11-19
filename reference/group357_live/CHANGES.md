# Group 357 is the live loadout screen (WIP place, 2026-10-05)

User request: "Make Group 357 the live loadout screen".

## What changed in Studio

| Where | Change |
|---|---|
| `StarterGui.UI.LoadoutScreen` | Now Figma Group 357 (the LOADOUTS screen, all anchors 0.5, 0.5), moved up from `Drafts.LoadoutScreen_Group357`. |
| `StarterGui.UI.Drafts.LoadoutScreen_Group326` | The previous live screen (Group 326), kept as a backup. The binder still handles it. |
| `LobbyController/Screens/LoadoutScreen` | Rewritten for Group 357; still binds Group 326 (rollback). |
| `LobbyController` | Small changes, below. |
| `LobbyController/Common` | `fitTopbar` handles a centre-anchored `Screen` root. |
| `Tests/Lobby/LobbyScreens.spec`, `LobbyLayout.spec` | Updated and new tests, below. |

The screen keeps its registered name, so `Keys.UiScreens`, `ScreenPolicy` (Menu layer, Pop transition),
UiScreens and the 12-screen specs are unchanged.

### Template changes (`make_live.lua`, one undo step)

- `Screen.Header` → **`Screen.Heading`**. The layout spec treats a "Header" as a small top element that
  moves alone. This screen's title moves with the whole content instead (see "Top bar").
- Every card and EDIT button has the same parts: `DropShadow`, `Glow` (Transparency 1 unless selected)
  and `Outline`. The Glow was copied from card 2 / Edit2, and Edit1's missing Outline from Edit3.

## What the screen does now

- **Cards**: `Loadouts.Loadout1Btn`–`Loadout4Btn` are the four loadouts.
  - A click equips it (`RequestSelectLoadout`, as before), and `Edit1Btn`–`Edit4Btn` open the editor.
  - Slot art comes from the loadout data:
    - `Primary.Render` / `Secondary.Render`: the real 3D weapon models.
    - `Ability1`: the utility weapon's model.
    - `Ability2`: the special's pictogram (UI/Icons).
    - `Ability3`, `Passive1`, `Passive2`: the designer's empty mark ⊘ (no data for them yet).
- **Equipped loadout**: its card and EDIT take the design's **selected look**: blue gradient, glow and
  light outline. The others take the **normal look**. Both are read from the screen as authored.
  - The selected look is card 2 / Edit2.
  - The normal look is card 1 / Edit1.
  - To restyle either look in Studio, edit those buttons.
- **Render**: shows the equipped loadout's primary. Because the screen has its own big weapon, the lobby's
  avatar and pedestal step out while it's open, as they do for the editor and the shop. There is no
  avatar turning on this screen.
- **Currency**: the profile's coins; gems show 0 (the game has none yet). The + buttons say "… - coming
  soon", like the lobby's.
- **Emote wheel**: shown as designed. The six emote buttons say "Emotes - coming soon" (the game has no
  emotes yet).
- **Page navigation**: reads "PAGE 1/1" with both arrows disabled, because all four loadouts fit one
  page. `LoadoutRules.LoadoutCount` is 4.
- **BACK** returns to the lobby (it replaces the old close button).
- **Gamepad**: rows [card, EDIT]; the selection starts on the equipped card.
- **Top bar**: in Figma the title and coin rows sit under Roblox's 58 px top bar, where the menu and
  chat buttons are. Moving just those down would cover the first card, so the **whole content** moves
  below the bar and shrinks slightly (about 6 % at 1080p).
- **Notices**: the "coming soon" line shows at the bottom centre of this screen.

## Code edits

All edits are exact-text replacements, so they can be re-applied after an InkSync/Rojo overwrite:
`code/patch_controller.py` (Common, LobbyController) and `code/patch_specs.py` (specs). The binder
`code/LoadoutScreen.lua` replaces its file whole. `*.before.lua` are the Studio sources before the
change, and `*.patch` are unified diffs.

Checksums are `(h*31+byte) mod 2^32` of the source.

> Later the same night the Group 362 session made its loadout editor live **on top of these edits**. It
> changed `LobbyController` (→ 1473944239: three `editBinder:SetCurrency` calls and a header line),
> `Screens/LoadoutEditScreen`, and `Tests/Lobby/LobbyScreens.spec` (→ 3111405070, only its
> LoadoutEditScreen test). When re-applying after a sync, apply these patches first, then theirs.

| Script | Before | After |
|---|---|---|
| `LobbyController/Screens/LoadoutScreen` | 2929245124 | **233048917** |
| `LobbyController/Common` | 4107859538 | **872305322** |
| `LobbyController` | 1374551418 | **1187334248** |
| `Tests/Lobby/LobbyScreens.spec` | 898457021 | **1397514910** |
| `Tests/Lobby/LobbyLayout.spec` | 3802070894 | **1732205967** |

- **LoadoutScreen binder**:
  - It detects Group 357 (`Loadout1Btn`) or Group 326 (`Loadout1.Panel`).
  - New API: `HasPreview` (true for 357), `Notice(text, kind)`, and an optional `Soon` action.
  - `Inspect()` gains `Design`, `Specials`, `Render`, `Currency`, `Page`, `Notice`.
  - Placeholder art under models and pictograms is hidden when the screen is built. Hiding it later
    would fail: a fade records transparencies when it starts and writes them back when it ends.
- **LobbyController**:
  - `ownsPreview()` hides the avatar and disables turning on a loadout screen with its own Render.
  - `soon()` shows its notice on the loadout screen.
  - The lobby's settings button art falls back to the shop's `CloseBtn` (identical art), because
    Group 357 has no `CloseBtn`.
  - The loadout actions get `Soon`.
- **Common.fitTopbar**: in "whole content" mode the root moves by `ceil(Root × (1 − AnchorPoint.Y))`
  (was `Root`), and its size still shrinks by `Root`. The top edge then moves down by `Root` and the
  bottom stays, for top-anchored roots (as before) and centre-anchored ones. Without this, the 0.5-anchored
  imports would spill off the bottom. The parallel session working on Group 362 found the same bug and
  agreed to this exact change.
- **Specs**:
  - LobbyScreens: a new Group 357 test, a rollback test on `Drafts.LoadoutScreen_Group326`, and the
    lobby test now takes its close art from the shop.
  - LobbyLayout: a new test that 357's whole content moves below the bar with its bottom edge
    unchanged (1080p and phone). The old "fitTopbar moves just the top element on PC, the whole
    content on a phone" test now runs on the parked Group 326 screen. The lobby test takes its close
    art from the shop.

## Verified

- Lobby 130, UIKit 83, Menus 131 passed (every new test ran: LobbyScreens 9/9, LobbyLayout 5/5).
- **Full suite: 3203 passed, 0 failed, 88 skipped.**
- Layout before going live (README in `../group357_export`): 11 screen sizes, nothing off-screen, no
  section overlap. LobbyLayout's audit passes for the live screen at every screen it checks (16:9,
  720p, 21:9, 4:3, a notched phone, narrow and small windows), clear of the top bar.
- **Playtest** (Studio, 1920×1080, `playtest_loadouts.jpg`):
  - The lobby's Loadout button opens the new screen with the real profile (loadout 1 equipped):
    3D weapon models, special pictograms, the equipped primary in the big render, coins 2,828 and
    gems 0, "PAGE 1/1".
  - The avatar and pedestal are hidden, turning is off, and the content moved down 64 px below the
    top bar.
  - Clicking card 3 equipped it through the server in 0.3 s: the selected look, glow and render
    followed. It was then restored to loadout 1, so the Studio test profile ends as it started.
  - An emote button shows "Emotes - coming soon". EDIT 2 opens the editor on loadout 2, Back returns
    here, and BACK returns to the lobby (avatar back, turning on).
  - The lobby's settings button keeps its art from the shop's close button. No console warnings.

## Roll back

Swap the two screens:
1. Move `StarterGui.UI.LoadoutScreen` into `Drafts`.
2. Move `Drafts.LoadoutScreen_Group326` up and rename it `LoadoutScreen`.

The code needs no change: the binder detects the design. Optionally restore the specs from
`code/*.before.lua`.
