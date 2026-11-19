# Group 367 is the live lobby screen (WIP place, 2026-10-05)

User request: "Make Group 367 the live lobby screen".

The user's choices for the parts the game has no feature for:
- **GAMEMODES and PASS**: shown as designed. A click wobbles the plate and shows "… - coming soon", as
  Inventory does. Their pills say "Soon" instead of "Press F", because F is SPAWN's key. During a map vote,
  GAMEMODES turns into the VOTE button and switches back afterwards.
- **Gems**: the bar shows 0; the game has coins only. Both + buttons say "coming soon".

## What changed in Studio

| Where | Change |
|---|---|
| `StarterGui.UI.LobbyScreen` | Now Figma Group 367: the draft `Drafts.LobbyScreen_Group367`, moved and renamed by `make_live.lua`. The plates' `PressF` labels were widened from 116 to 130 of the pill's 140 design px, so the longer prompts keep their size. |
| `StarterGui.UI.Drafts.LobbyScreen_Group315` | The previous live lobby, kept as a backup (Enabled = false). |
| `StarterGui.UI.Drafts.LobbyScreen_Group367` | Gone: it became the live screen. `../group367_export/build.lua` can rebuild it. |
| `…LobbyController.Screens.LobbyScreen` | The binder for the new design. It keeps Group 315's behaviour for a screen without titles (`code/LobbyScreen.patch`). |
| `…Controllers.LobbyController` | Feeds the coin count to the lobby (`code/LobbyController.patch`). |
| `ServerStorage.Tests.Lobby["LobbyScreens.spec"]` | The lobby tests for Group 367, plus a rollback test on `Drafts.LobbyScreen_Group315` (`code/LobbyScreens.spec.patch`). |
| `ServerStorage.Tests.UIKit["UiScreens.spec"]` | The authored-lobby contract: side buttons, plates with a Title and `Pill.PressF`, coin rows. Group 315's drips were counted here before (`code/UiScreens.spec.patch`). |

The name `LobbyScreen` and the `Keys.UiScreens` / `ScreenPolicy` entries are unchanged, so UiScreens,
LobbyFlow and the layout specs work with the new screen as they are.

## The binder (`LobbyController/Screens/LobbyScreen`)

```
LobbyScreen
  Screen
    SideButtons > LoadoutBtn, ShopBtn, InventoryBtn      Loadout / Shop / "Inventory - coming soon"
    Currency > Gems, Coins                               Counter = gems 0 / the profile's coins
      AddBtn                                             "Gems - coming soon" / "Buying coins - coming soon"
    BottomPlates
      OrangePlate   GAMEMODES, pill "Soon"               "Game modes - coming soon"; VOTE + seconds during a vote
      LimePlate     SPAWN, pill = the prompt             Press F / Press X / Tap to Spawn, Spawning..., Next round...
      PurplePlate   PASS, pill "Soon"                    "Pass - coming soon"
    LobbySettingsBtn, LobbyNotice                        runtime, as before (top right; above the plates)
```

- **Feature-detected**: a Modes / Pass plate with a designer `Title` shows as "soon"; one without (Group 315)
  hides as before.
  - SPAWN uses the designer title when there is one. Otherwise it gets the runtime label.
  - The VOTE plate is the labelled GAMEMODES plate. Otherwise it is Group 315's hidden plate, which rises in.
- **Coins**: `SetCurrency(coins, gems?)`.
  - LobbyController calls it when the screens bind, before the lobby shows, and on every profile refresh.
  - A change while the lobby is on screen counts up / down over 0.6 s. Otherwise it is written at once.
  - Numbers use the shop's format ("2,229,879").
- **Tweens**:
  - **Entrance**: the side buttons slide in, then the coin rows; the three plates rise one after another
    (Back easing).
  - **Exit** (deploy): everything slides out and drops.
  - **Return to rest**: `EnsureRest` brings everything home after a deploy that was taken back.
  - **Vote**: GAMEMODES hops as it turns into VOTE.
  - **Unchanged**: the "soon" wobble, the button hover / press scale and the notice fade.
- **Gamepad**:
  - Selection starts on SPAWN. The plates form a row: GAMEMODES ↔ SPAWN ↔ PASS.
  - The side buttons and then the two + buttons form a column.
  - Left from GAMEMODES goes to the coins +, right from the side buttons to SPAWN, and up from SPAWN / PASS
    to the settings button.
  - VOTE is the default selection while a vote runs.

## Verified

- **Tests**:
  - Lobby: 128 passed, 0 failed, 1 skipped.
  - UIKit: 83 passed, 0 failed, 1 skipped.
  - **Full suite: 3201 passed, 0 failed, 88 skipped.** That is one more than before: the rollback test.
- **Playtest** (Studio, 1920×1080; screenshot `playtest_lobby.jpg`):
  - The lobby shows the real profile: 2,828 coins and 0 gems.
  - Pills: GAMEMODES "Soon", SPAWN "Press F", PASS "Soon". The settings gear "K" is at top right.
  - The five "soon" buttons each wobble with the right message.
  - Shop → Back replays the entrance. Sampled every frame, everything is home after about 0.65 s.
  - Every SPAWN prompt fits the widened pill at full size; "Tap to Spawn" is the widest, at 127 of 130 px.
- **Not seen live**: the VOTE state. The next map vote was about 9 minutes away. It is covered by the
  "turns GAMEMODES into VOTE" test on a clone of the live screen.
- **Studio test profile**: the playtest ran in Studio, which uses its own profile (`InkwaveProfiles_Studio`);
  no live profile was touched.

## Re-apply after an InkSync / Rojo overwrite

`code/` holds the sources before and after the change.
- Re-apply a patch with `patch -o patched.lua synced.lua code/<Name>.patch`. It refuses if the synced
  source changed where the patch applies.
- Or, when the synced file matches `<Name>.before.lua`, copy `<Name>.lua`.
- Push with GetAsync + `UpdateSourceAsync` and check the checksum.

Studio checksums, using `(h*31+byte) mod 2^32`, before → after:
- LobbyScreen binder: 1413377027 (16 817 B) → **1468780772 (25 212 B)**
- LobbyController: 3775282693 (47 127 B) → **1374551418 (47 670 B)**
- LobbyScreens.spec: 1756567806 → **898457021**
- UiScreens.spec: 4173030985 → **3761933358**

## Roll back

- Move `StarterGui.UI.LobbyScreen` into `Drafts` (e.g. as `LobbyScreen_Group367`).
- Move `Drafts.LobbyScreen_Group315` back up and rename it `LobbyScreen`.
- The binder handles both designs. Restore the two specs from `code/*.spec.before.lua`; the Group 315
  checks are in them.
