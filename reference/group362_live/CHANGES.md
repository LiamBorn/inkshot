# Group 362 is the live loadout editor (WIP place, 2026-10-05)

User request: "Make Group 362 the live loadout edit screen".

The user's choice for the slots: **the MELEE card becomes UTILITY.**
- The third card holds the loadout's Utility item (Ink Grenade / Ink RPG) and opens its picker. Its label
  reads UTILITY.
- The first ability button is the Special: it shows the special's name, and a click switches it.
- Abilities 2-3, both passives, Kill Effect and Kill Icon say "… - coming soon". So do the gems / coins +
  buttons, as in the lobby. Gems show 0, because the game only has coins.

Done alongside another session that made Group 357 the live LoadoutScreen at the same time. It changed
LobbyController, its LoadoutScreen binder, Common.fitTopbar, LobbyScreens.spec and LobbyLayout.spec first. These
edits were applied on top of its versions.

## What changed in Studio

| Where | Change |
|---|---|
| `StarterGui.UI.LoadoutEditScreen` | Now Figma Group 362: the draft `Drafts.LoadoutEditScreen_Group362`, moved by `make_live.lua`. **MeleeBtn → UtilityBtn, MeleeLabel → UtilityLabel "UTILITY"**, with its left edge kept in line with PRIMARY / SECONDARY. The Primary / Secondary cards' picture boxes widen from 132 × 132 to 224 × 112 for the game's 3D renders. |
| `StarterGui.UI.Drafts.LoadoutEditScreen_Group332` | The previous editor, kept as a backup (Enabled = false). |
| `…LobbyController.Screens.LoadoutEditScreen` | Rewritten for Group 362 (`code/LoadoutEditScreen.lua`). Same actions and API, plus `SetCurrency`. |
| `…Controllers.LobbyController` | The editor's coin counters follow the profile (`code/apply_edits.py controller`). |
| `ServerStorage.Tests.Lobby["LobbyScreens.spec"]` | The editor test for Group 362 (`code/apply_edits.py spec`). |

The name `LoadoutEditScreen` and the `Keys.UiScreens` / `ScreenPolicy` entries are unchanged.

## The binder

```
LoadoutEditScreen
  Screen
    Header.Title                     "LOADOUT N"
    Currency.Gems / Coins            Counter: gems 0 / the profile's coins (counts up while shown); AddBtn "soon"
    Preview                          the spinnable 3D preview of the focused card's weapon (WeaponPreview);
                                     the designer's static Render picture is hidden
      LobbyNotice                    runtime, under the preview
    Slots.PrimaryBtn / SecondaryBtn / UtilityBtn
                                     WeaponName "INK AK" (capitals, as designed), Icon = the item's 3D render;
                                     hover / selection focuses the preview, a click opens the picker
    Abilities.Ability1Btn            the Special: SpecialName label "TIDAL SLAM"; a click cycles the owned specials
    Abilities.Ability2Btn / 3Btn, Passives.Passive1Btn / 2Btn, Kill.KillEffectBtn / KillIconBtn   "soon"
    Footer.BackBtn                   back to the loadouts
```

- **Cards**: the game draws its items as 3D renders (`WeaponModels.icon`), so the designer's placeholder
  pictures are cleared in the clone. The design's turned knife icon is set straight, into the Primary card's
  box.
- **Roblox's top bar**: the title (y 12) and the coin bars (y 26) reach under it, so the whole content starts
  below it. This is `Common.fitScreenTopbar`'s root mode, which the other session's anchor fix makes correct
  for the 0.5-anchored root. If only the title moved, on small screens it would land on the first card.
- **Gamepad**:
  - Selection starts on the focused card (Primary).
  - The three cards, the special and BACK form a column. The ability / passive buttons and the kill icon form
    a row.
  - The + buttons and the kill buttons form a column on the right. Right from BACK goes to the first passive.
- **Skins**: Group 362 has no SKINS button. The skin key still works through the controller, and only the
  default skin exists.

## Verified

- **Before the swap**: the new binder was run on a detached copy of the draft through a temporary,
  unsaved module.
  - Checked: names, the special, coins, all 8 "soon" buttons, picks, BACK, the gamepad links, the cleared
    pictures and the straightened knife.
  - It was also previewed with live data (`runtime_preview.jpg`).
- **Tests**:
  - Lobby: 130 passed, 0 failed, 1 skipped.
  - UIKit: 83 passed, 0 failed, 1 skipped.
  - **Full suite: 3203 passed, 0 failed, 88 skipped.** The editor test was replaced, so the count is
    unchanged.
  - Lobby/LobbyLayout.spec's "the loadout, editor and shop screens fit every screen, clear of the top bar"
    passes with 362. Its audit also takes root mode for this screen, because the coin bars aren't a listed top
    element.
- **Playtest** (Studio, 1920×1080; `playtest_editor.jpg`):
  - Lobby → Loadout → EDIT 1 opens the editor with the Studio test profile's loadout 1: "LOADOUT 1",
    INK BURST RIFLE / INK PISTOL / INK GRENADE, the Special INK TEMPEST, 2,828 coins and 0 gems.
  - The Burst Rifle spins in the preview. The whole content sits below Roblox's top bar.
  - The Special → TIDAL SLAM was saved through the server (no pending saves after 2.5 s). It was then switched
    back to INK TEMPEST, so the profile is as it was.
  - "Abilities - coming soon" shows on a soon button.
  - The UTILITY card opens the picker (WeaponShopScreen, picker mode, slot Utility). Back returns to the editor
    with the grenade in the preview.
  - BACK returns to the loadouts (Group 357's LoadoutScreen).
  - No console warnings.

## Re-apply after an InkSync / Rojo overwrite

- **Binder**: copy `code/LoadoutEditScreen.lua`. The old one is `code/LoadoutEditScreen.before.lua`.
- **Controller / spec**: run `python3 code/apply_edits.py controller|spec <synced.lua> <out.lua>`. It
  refuses if an anchor is missing.
- **Push**: use GetAsync + `UpdateSourceAsync` and check the checksum.

`code/*.patch` are the same changes as unified diffs (`patch -o out.lua synced.lua code/<Name>.patch`).

Studio checksums, using `(h*31+byte) mod 2^32`, before → after. The "before" sources already include the
other session's Group 357 edits.
- LoadoutEditScreen binder: 2159802106 (8 890 B) → **3727950313 (14 581 B)**
- LobbyController: 1187334248 (48 883 B) → **1473944239 (49 338 B)**
- LobbyScreens.spec: 1397514910 (29 037 B) → **3111405070 (30 033 B)**

## Roll back

- Move `StarterGui.UI.LoadoutEditScreen` into `Drafts`.
- Move `Drafts.LoadoutEditScreen_Group332` back up and rename it `LoadoutEditScreen`.
- Restore the binder from `code/LoadoutEditScreen.before.lua`.
- Restore the LoadoutEditScreen test in LobbyScreens.spec from `code/LobbyScreens.spec.before.lua`.
- Remove the controller's three `editBinder:SetCurrency(...)` calls, or use `code/LobbyController.before.lua`.
  The old binder has no `SetCurrency`, so the calls would error.
