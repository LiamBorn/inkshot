# A_tests: EquipView.spec (equip frame build, 2026-10-13)

New spec `ServerStorage.Tests.Equip["EquipView.spec"]`. The source is kept here as `EquipView.spec.lua`.
- Checksum ((h*31+byte) mod 2^32): **3402045858** (20 276 bytes).
- No existing script was edited.

Run it with the filtered runner only:
`local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Equip/" })`
- Result: `TESTS PASSED: 28 passed, 0 failed, 0 skipped` (17 EquipCore + 11 EquipView), against EquipView 2844754937.
- No `EquipViewSpec` folder was left in StarterGui afterwards.

## How it works
- `withWorld` builds the test copy:
  - It puts a non-Archivable Folder `EquipViewSpec` in StarterGui.
  - Inside it goes `ScreenCloner.CloneScreen(template)`, which is script-free and Enabled = false, then set non-Archivable.
  - It uses `StarterGui.UI.EquipScreen` if it exists, otherwise `StarterGui.UI.Drafts.EquipScreen`.
  - It binds `EquipView.new(gui, {Ink})`, runs the test body under pcall, then always Destroys the view and the folder before re-raising any failure.
- Inside the spec, modules come in through a plain `require`, like the other specs (TestRunner loads specs through FreshRequire).
- The clock is manual: `view:Open(state, {Mode, Header}, t)`, then `view:Step(t, 1/60)` for 2 s between phases.
  - Picks go through `EquipModel.pick` first, then `view:Picked(state, step, k, result, t)`, the same order as `EquipController.onPick`.
- The tests assert names, counts, visibility, phases and the template contract only. They never assert pixel sizes or positions, because the phone layout changes the layout when the gui is under 500 px tall.
- Sample data matches EquipCore.spec: the 4 loadouts and owned items `Primary 4 / Secondary 1 / Utility 2 / Special 2`.

## The 11 tests
1. Template contract: every path in CHANGES.md "Template contract" exists. Every part UiFx.Button binds is a GuiButton: the slot, tile and card Faces, SpawnBtn and BackBtn.
2. Every GuiObject in the template has AnchorPoint (0.5, 0.5). The template has the attributes DesignWidth 1920 and DesignHeight 1080.
3. `Choices.Tile` is hidden in the template and stays hidden after the bind. The view shows 5 copies named Tile1..5.
4. Tile names after Open, in order: Random, Ink AK, Ink Burst Rifle, Ink Shotgun, Ink Sniper. Each Shadow copy matches its Text.
5. Slot names match loadout 1's picks, and Slot captions match `EquipModel.Labels`. Each card's ItemName is its loadout's primary: Ink AK, Ink Burst Rifle, Ink Sniper, Ink Shotgun.
6. PRIMARY:
   - `Inspect().Tiles` and the visible tiles show 5 items. Only the current tile (Ink AK) is checked.
   - The header text comes from `info.Header`.
   - In Respawn mode SpawnBtn, BackBtn and the Backdrop are hidden. The Outline is shown.
7. Picking the Sniper:
   - The model gives Next 3 and Skipped {2}.
   - The title never reads SECONDARY, and an "ONLY ONE OWNED" tag appears.
   - Then UTILITY shows 3 tiles (Random, Ink Grenade, Ink RPG). Slot 1 and card 1 read Ink Sniper.
   - No flyers, dying tiles or timers are left.
8. ABILITY then READY:
   - ABILITY shows 3 tiles (Random, Tidal Slam, Ink Tempest).
   - After Ink Tempest the phase is Ready. The title reads "READY!" on both Text and Shadow.
   - No tiles are left in Inspect() or under Choices, and nothing is dying.
   - The Outline is hidden, all 4 slot Checks show, and the slot names are the picks.
9. Quick loadout 3:
   - Right after `:Quick`, only card 3's Check shows and slot 1 still reads Ink AK (not flipped yet).
   - After 2 s all 4 slots show loadout 3 (Ink Sniper, Ink Pistol, Ink RPG, Ink Tempest), the title reads READY! and only card 3 is checked.
10. Close, in Join mode:
    - Before the close, the header, SPAWN, BACK and the Backdrop all show.
    - `Inspect().Open` is false right away.
    - After 2 s the header, Category, Description, QuickLoadouts, Outline, SPAWN, BACK, Slot1-4, Loadout1-4 and the Backdrop are all hidden, with no tiles.
11. Destroy mid-flight (one flyer out): no EquipInk layer and no EquipFlyer, EquipRing or EquipTag is left anywhere in the gui. No tiles are left.

## Things in EquipView that look wrong (reported, NOT fixed)
These were checked with a throw-away probe on a non-Archivable copy, and the probe was removed afterwards.

1. **Closing from READY makes the hidden slot outline flash back on, for 13 frames (~0.22 s).**
   - `Close` gives `self.Outline` a new `Leave` (at now + 5 × CloseStagger, Ts 1.5).
   - The visibility rule in `Step` is `now - Outline.Leave.At < dryEnd(1)`, and the Outline's alpha is still 1 before the new Leave starts. So the outline, which had dried away at READY, reappears at its last slot while it dries again.
   - This hits the most common close: SPAWN or respawn after READY, or after a quick loadout.
2. **`Close` leaves `self.Timers` running, so a pick or quick loadout followed quickly by a close puts parts back on screen.**
   - A pick's timers fire 0.36 to 0.64 s after it. A Quick's ready timer fires 0.42 s after it, plus the slot punches.
   - Probe, close 0.1 s after a pick: after 2 s, the next row's 3 tiles, the Category (title "UTILITY") and the Outline are visible again, with `Inspect().Open = false`.
   - Probe, close 0.2 s after Quick: the Category and Description land again and stay.
   - The SplatIn and Confirm sounds also play after the close.
   - In the game, EquipController hides the screen with a Fade 0.32 s after the close. That hides most of it, but the new row or READY stamp lands while the frame fades out, for example when the respawn lock comes right after a pick.
   - A likely fix: clear `self.Timers` in `Close`, or skip timer bodies while `not self.IsOpen`.
3. **The quick-loadout flip shrinks the whole slot instead of squeezing its width.**
   - `apply()` says "UIScale is uniform: the flip squeezes the root's width instead", but it only multiplies the uniform `EquipMotion` UIScale by the flip factor.
   - The probe's minimum was 0.001 and Slot1.Size never changed. So mid-flip the slot, with its caption and name, shrinks to a dot and grows back rather than flipping like a card.
4. Small things:
   - `self.Closing` is set but never read.
   - `Open` lands the Category twice: buildTiles at +0.18, then +0.2. The second one wins, so this is harmless.
   - `Destroy` does not clear `self.Timers`.
   - Reopening after a close works: the probe showed the header, outline, 5 tiles and the new loadout's names.
