# LoadoutSelect v2: ls2-flow record (2026-10-27)

Session **ls2-flow** of the LoadoutSelect v2 build (brief: `../CONTRACT.md`, "Dispatcher" and "Controller"). The
controller now picks and drives the V4 view (`EquipViewV4`, the lead's binder) and every V1-V3 path is unchanged, so
putting the V3 template back as `UI.EquipScreen` is the rollback. Everything below was pushed to WIP in Edit mode,
checksum-guarded (`expect` = my pulls). No playtest was run, and nothing the lead or ls2-specs own was touched.

## Scripts

Pulled at 18:15 into `pull/` (copied to `before/`). They were identical to `../before/` (the contract's checksums).

| Script | Before (bytes / checksum) | After (bytes / checksum) | Push |
|---|---|---|---|
| `Controllers.EquipController` | 55436 / 2232824957 | **58870 / 420663865** | `push_flow.json`: match, compiles |
| `EquipController.EquipView` (dispatcher) | 2741 / 3582773125 | **3717 / 1403906609** | `push_flow.json`: match, compiles |
| `Tests.Equip.EquipView.spec` | 20787 / 4043673910 | **27227 / 1656166522** | `push_spec.json`: match, compiles |
| `Tests.Equip.EquipControllerV4.spec` (new) | none | **6091 / 3053097245** | `multi_edit` + rename: match, compiles |

`code/` holds the pushed copies and `after/` holds a re-pull of all four from Studio (byte-identical to `code/`).
Compile check before the push: both scripts compile with `loadstring`, and the controller still compiles with 60 extra
top-level locals added (it has about 108, the limit is 200).

## What changed

### Dispatcher `EquipView`
- `designOf` checks the Version attribute first: **"LoadoutSelectNew" → "V4"**, then "LoadoutSelect" → V3, then
  "EquipV2" → V2. Without a Version it checks the parts: **`Screen.Board.Content.Templates.Card.Sel` → V4**, then
  `Content.Slots.Abilities` → V3, then `QuickLoadouts.CardRing` → V2, else V1. A Version always beats the parts, so a
  versioned older template that happens to hold a newer part keeps its own design. The V3 / V2 / V1 answers are as
  before. In Studio only `Drafts.EquipScreen_V4` has the V4 path; the live V3 screen and every other Equip draft lack
  it (checked).
- New fields `VersionV4 = "LoadoutSelectNew"`, `DetectPathV4`, `RuntimeAttributeV4 = "EquipV4Runtime"`. `moduleFor`
  gives `EquipViewV4`. The header comment is updated (V3 is the rollback after the swap).

### Controller `EquipController` (dated 2026-10-27 paragraph in the header)
- `drafting()` and `loadoutSelect()` are also true for `view.Design == "V4"`, so V4 gets every LoadoutSelect rule:
  draft mode, NoRandom, every pick saved, the D4 join auto-deploy, blank join / prematch slots, SPAWN with an empty
  slot refused through `view:Incomplete`, and 1-9 / 0 picking cards.
- New `loadoutSelectNew()` (`view.Design == "V4"`) gates the two V4-only rules:
  - **D13**: in `handleAction`'s LoadoutSelect branch, Q / E / pad LB / RB call the new `stepSlot(direction)` with V4,
    and `stepCategory` with V3 as before. `stepSlot` calls `onSlot(EquipController.slotStep(state, direction))`.
    `slotStep` uses `EquipModel.next(state, from, direction)`, where `from` is `state.Step` while picking, else 0 or
    `#Keys + 1`. It does nothing at either end, and passes slots with one owned item.
  - `switchCategory` returns at once with V4, so the arrows' `OnCategory` and DevBridge "Category" do nothing.
- **D7**: `autoDeployDelay()` returns `EquipController.deployDelay(script:GetAttribute("AutoDeployDelay"), view)`.
  The module attribute wins when it is a number ≥ 0. Otherwise the view's own `AutoDeployDelay` is used when it is a
  number ≥ 0 (V4: 0). Otherwise `EquipController.AutoDeployDelay` (0.6). V3 views have no field, so V3 is unchanged.
  The existing `scheduleDeploy(s, clamp(beat, t, t + 3) + autoDeployDelay())` therefore deploys V4 **0.3 s** after
  the last pick, at the time `:Picked` returns.
- `EquipController.slotStep` and `EquipController.deployDelay` are pure public helpers (like `prematchOpens`), so the
  rules can be tested without a bound screen. No other line changed. The V1 Q / E path, quick loadouts and S / Save
  are untouched.

## Checks

- **Equip specs** (`Filter = "Equip"`, `scripts/studio/run_tests.lua`): **149 passed, 0 failed, 0 skipped** (6.8 s).
  The baseline was 135 / 0 / 0, and the +14 are mine. `Filter = "EquipControllerV4"`: 10 / 0 / 0. ls2-specs'
  `EquipViewV4.spec` was not in Studio yet when this ran.
  - `EquipView.spec`, new describe "EquipView dispatcher" (4 cases):
    - V4 by its Version, or by `Templates.Card.Sel` alone (part of that path is not enough); the fields match
      `EquipViewV4`.
    - V3 / V2 / V1 by Version or parts, and nil → V1.
    - The Version beats the parts.
    - The real templates name their own design, before and after the swap (the live screen and the Drafts V4 / V3 /
      V2; Temp → V1), and `EquipView.new` on a copy of the V4 template gives `Design "V4"` and `AutoDeployDelay 0`.
  - `EquipControllerV4.spec` (new, 10 cases):
    - `slotStep`: 1 → 3 (the one-item Secondary is passed), 3 → 4, 4 → 3, 3 → 1; nothing past either end. At Ready,
      E opens 1 and Q opens 4. It steps on from an open one-item slot. Secondary is visited when it has a choice. No
      slot with a choice → nil. A v1 state gives the same answers.
    - `deployDelay`: the attribute first; `EquipViewV4` → 0; `EquipViewV3` / nil view → 0.6; invalid values are
      ignored.
- **Smoke** (`smoke_v4.lua`, Edit mode, the served controller before the push, with Net / UiScreens / EquipView stubbed
  in FreshRequire's cache as in the 10-17 flow smoke): **55 passed, 0 failed**.
  1. A stub V4 view:
     - Q / E / pad LB / RB step 1 → 3 → 4 and back. Nothing happens at either end. OnCategory / DevBridge "Category"
       do nothing.
     - The join deploys **0.30 s** after the last pick (measured 0.299). Q / E at Ready cancels it (Q → 4, E → 1).
     - Not deployed at 0.15 s, deployed by 0.5 s with RequestEquipLoadout sent.
     - SPAWN with blank slots → `Incomplete(1)`, no deploy.
     - Respawn and prematch: Q / E step the slots, Ready never auto-deploys.
  2. V3 regression: Q / E still switch categories (step 1 ↔ 4), OnCategory still works, and the join deploys at 0.6 s.
  3. V2 regression: Random tile, S bound, Q / E step slots by the v1 path.
  4. **Integration**: my served dispatcher on a non-Archivable copy of `Drafts.EquipScreen_V4`, bound to the lead's
     real `EquipViewV4` (45107 / 3167029938, the preload version).
     - Blank join with the stroke on 1. E / Q move the real stroke 1 → 3 → 1.
     - Number keys pick to Ready: slots `InkAK, InkPistol, InkGrenade, TidalSlam`, deploy in 0.30 s.
     - It deployed by itself and the view closed.
     - After Stop, no `EquipV4Runtime` instance is left.
- Cleanup: no DevBridge, EquipBlur, smoke folder, spec host or plain-named spec left behind (checked). The live module
  has no `AutoDeployDelay` attribute, and none was written.

## For the lead (live, after the swap)

1. `EquipController.DevBridge:Invoke("State").Design == "V4"` once `UI.EquipScreen` is the V4 template.
2. Join from the lobby SPAWN: the slots open blank. `Invoke("Key", "E")` / `("Key", "Q")` (or real Q / E) move the
   stroke over the slots with a choice (a one-item Secondary is passed). A real Q / E press can be sent, but the
   number keys can't (use `Invoke("Key", "One")`).
3. Pick the last slot. `Invoke("State").Session.DeployIn` should read about 0.3 right after, and it should deploy by
   itself as the screen goes. Q / E at Ready stops the auto-deploy (a slot opens).
4. After a death: Q / E step, Ready never deploys by itself (RESPAWN NOW / the timer lock as before).
5. Pad LB / RB share the Q / E handler and were checked only through DevBridge `Key ButtonL1 / ButtonR1` (no pad
   here).
6. Rollback (`../rollback.lua`, V3 back as EquipScreen) turns every V4 rule off. The smoke shows V3 still switches
   categories and waits 0.6 s.

Other Equip specs that read templates (EquipPrematch, EquipViewV2, EquipViewV3) already fall back to the parked
`Drafts.EquipScreen_V3` / `_V2` after the swap, and EquipView.spec's new cases are written for both sides of it.

## Files here
`pull/`, `before/` (pre-change), `code/` (pushed copies, `code/specs/`), `after/` (re-pull), `pull.lua`,
`push_flow.json` / `push_flow_dry.lua` / `push_flow.lua`, `push_spec.json` / `push_spec_dry.lua` / `push_spec.lua`,
`smoke_v4.lua` (the harness, 19430 / 3187651643). The server on port 8963 is stopped.
