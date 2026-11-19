# LoadoutSelect v2 build: specs (ls2-specs, 2026-10-27)

Brief: `../CONTRACT.md` ("Specs" and the ownership table). This session owns `ServerStorage.Tests.Equip.EquipViewV4.spec`
(new) and the retarget of `ServerStorage.Tests.Equip.EquipViewV3.spec`, nothing else. No binder, template, controller
or live-screen edits; no playtest; no full suite.

## Result

| Run (Edit, `scripts/studio/run_tests.lua`) | Passed | Failed | Skipped |
|---|---|---|---|
| `Equip/EquipViewV4` (first run) | 23 | 1 | 0 |
| `Equip/EquipViewV4` (after the spec fix) | **24** | **0** | 0 |
| `Equip/EquipViewV3` (retargeted) | **21** | **0** | 0 |
| `Equip` (whole folder, at the end) | **173** | **0** | 0 |

The one first-run failure was the spec's own tolerance: after the Incomplete shake the stroke's centre was checked to
1e-9, tighter than the float32 a UDim stores (0.40625 vs 0.40624999658). Now 1e-6. **No binder or template bug was
found**, so nothing went to the lead. `Equip` was 135 at the contract's baseline, 149 after ls2-flow's specs, 173 with
these 24.

Tested against: binder `EquipController.EquipViewV4` **45107 / 3167029938** (the lead's update: new() preloads the item
pictures; was 44571 / 316526050), dispatcher `EquipController.EquipView` **3717 / 1403906609** (ls2-flow's V4 routing,
pushed before these runs), template `StarterGui.UI.Drafts.EquipScreen_V4` (Version "LoadoutSelectNew", not swapped yet).

## Scripts

| Script | Before | After | Push |
|---|---|---|---|
| `ServerStorage.Tests.Equip.EquipViewV4.spec` | (new) | **55680 / 1537681448** | `push_specs.json` (created 55680 / 1210782827), then `push_specs_fix1.json` (expect 55680 / 1210782827) |
| `ServerStorage.Tests.Equip.EquipViewV3.spec` | 34720 / 3902908779 (`before/`, pulled fresh 18:35) | **35022 / 950985566** | `push_specs.json` (expect = `before/EquipViewV3.spec.lua`) |

Local copies: `code/EquipViewV4.spec.lua`, `code/EquipViewV3.spec.lua` (both = Studio, checksummed after the push);
`before/` and `pull/` = the V3 spec as pulled. Every push printed `match, compiles`.

## EquipViewV4.spec (24 cases)

Base: `roblox-ui-go-live/scripts/spec_template.lua` filled with `fill_template.py` (SPEC_TITLE Equip/EquipViewV4,
NAME EquipView, SCREEN EquipScreen, MARK Version = LoadoutSelectNew, DRAFT EquipScreen_V4, PARKED EquipScreen_V3), then
adapted to the Equip API (`EquipViewV4.new(gui, options)`, `Open / Step(now, dt)` instead of bind / SetState / Step(dt)).

How it drives the binder: `EquipViewV4` required directly (works before and after the dispatcher routes V4); a
`ScreenCloner.CloneScreen` copy (script-free, disabled) of the template in a non-Archivable `ServerStorage.EquipViewV4Spec`
folder; template = the live `UI.EquipScreen` when its Version is "LoadoutSelectNew" (after the swap), else
`Drafts.EquipScreen_V4`. EquipModel draft states like the controller's V4 mode (NoRandom; `Blank = true` for the join /
prematch); a pick = `dPick` → `dSave` → `view:Picked` (EquipController.onPick). Time only through `view:Step(now, dt)`
on the spec's clock (frames of 1/60 s from t = 100). Presses with `UiFx.Activate`; mouse hover / press and pad selection
through UiFx's own `handle:Feed("PointerEnter" | "PressDown" | "SelectionGained" ...)`, which fires the StateChanged the
binder listens to.

| Contract case | Spec case |
|---|---|
| template parts, buttons, gradients, mark | every path the binder reads; slots + card are GuiButtons; each graded part has its UIGradient and both title labels a UIStroke; Version, DesignWidth / Height, ResetOnSpawn false, IgnoreGuiInset, Enabled false; List empty; Templates / Toast / Sel / Lock / slot Render hidden; no Slot5, badges, hint, Back, own SPAWN, heading, arrows, Save, quick loadouts |
| every anchor 0.5 on the template | all GuiObjects AnchorPoint 0.5, 0.5 **and zero UDim offsets** (scale only, so phones / consoles / PCs scale), no runtime mark, Header / Slots / List / Toast on x 960 |
| dispatcher | VersionV4 / RuntimeAttributeV4 / DetectPathV4; V4 template → "V4" + `EquipViewV4`; V3 template → "V3"; a copy without its Version still V4 by its parts; `EquipView.new` gives Design "V4" |
| binding (template generic) | binds, Design "V4", AutoDeployDelay 0, hidden until Open; open / step / refresh / close without errors |
| Open timing | Join hidden through 0.49 s, shown at 0.5 s (AppearDelay 0.5, Header); stroke from 0.05 s popping x1.15 → 1 by 0.17 s; card pictures pop x0.85 → 1, card k from 0.1 + (k − 1) × 0.02 s (counted 0/1/2/3/4) |
| Respawn | hidden through 0.24 s, shown at 0.25 s; slots = the loadout, pictures in after the cards' beat, each slot's render = `Images[item]` in its kind's box, guns at −25° (D2) in slots and on cards; Current = Selected = the slot's item |
| blank join | four empty slots, no pictures, Render.Image "", no card selected (Body shown, Sel hidden), stroke on slot 1's centre; the prematch (Respawn mode, blank) too |
| cards + titles | Cards = dChoices without Random in order, Titles UPPERCASE ("AK, BURST RIFLE, SHOTGUN, SNIPER"; abilities "TIDAL SLAM, INK TEMPEST"; "GRENADE, RPG"), shadow label = text; 125 × 125 design px, 135 px centre to centre, centred; one card centred; a state whose model lists Random still has no Random card |
| per-tier colours | five distinct Looks; on every card of steps 1 / 3 / 4 (all five tiers today): Body, Bottom (incl. its mid stop), Pattern (colour + alpha) gradients, Lightning, title outline + shadow = `EquipViewV4.Looks[rarityOf(item)]`, on the normal card and the Selected look; Inspect().Tiers |
| tiers | `rarityOf` = `ItemRarity.of` (fallback `Tiers` when the module is missing), nil / "" → Common, shortName; Inspect().Rarity |
| locked cards | Lock + Price shown, "3,000"; owned cards unlocked; picture still under the shade; a press: no OnPick, shake ≤ 7 px back to rest by 0.33 s, toast "Sniper is locked: buy it in the Weapons screen for 3,000 coins" (wider than 460 px), gone by 2 s; the RPG "3,500" |
| price format | "500", "12,500", "1,000,000"; FirstSelectable skips locked cards; an unpriced lock shows the padlock without a price, toast "Ink Tempest is locked" |
| presses | nothing before the screen shows; card → "Pick k" (the controller's dChoices index), slot → "Slot step"; with Random in the model the index is the model's (Burst Rifle = 3) |
| Picked | at once: slot filled, the one-item slot passed filled (D8), stroke + list on the next step, old cards destroyed; slot picture pops x1.15 → 1, the passed slot's 0.04 s later; stroke pops on slot 3; nil until the last pick, then `now + 0.3` (D7), Ready, all four slots, list kept, Selected = the pick, no more presses, FirstSelectable = the slot |
| Went | stroke + list at once (Current / Selected the slot's item, stroke on slot 4's centre); a one-item list opens; ignored while idle or closed |
| Incomplete | the empty slot and its stroke shake (2-7 px) and settle by 0.33 s; toast "Pick your primary first" at the 460 px minimum, gone by 2 s; the four slots' words |
| Selected rule | HoverTile(k) → that card (Sel shown, Body hidden, ZIndex 3, x1.1, title at Sel's TitleY); HoverTile(0) → the slot's item; mouse hover → that card, press x0.9, leave → back; pad SelectionGained / Lost; blank join: none until hovered; always exactly one Sel |
| Close | before a frame: Shown / Open false, Toast nil, Content + Toast hidden; stays hidden; no presses; Picked after it returns nil; the next Open starts over (0.25 s, the state's step) |
| phone | ForcePhone true → Phone, PhoneScale 1.25, Content.Phone 1.25; false → 1; nil → follows the gui height (< 500 px) |
| Refused / no-op calls | slots punch to ≥ x0.94 and back exactly by 0.21 s; Category / Quick / Save / Saved change nothing |
| Refresh | same list keeps the card instances; an unlock rebuilds it (no lock left); a changed slot item redraws the slot, Current / Selected follow |
| Destroy | a skinned gun (Primary skin "SpecSkin") is a WeaponModels 3D render, marked EquipV4Runtime, on the slot and its card; after Destroy no EquipV4Runtime instance and no ViewportFrame left, no cards, slots back to the template's size / position, renders hidden and blank |
| refuses the V3 template | `EquipViewV4.new` on a V3 copy throws "EquipScreen (V4): missing"; an empty gui "missing Screen"; a V4 copy without Slots.Slot3.Render / Templates.Card.Lock.Price.Amount / Templates.Card.Sel.Fill / Toast.Bar / Stroke names that part |
| lifecycle (template generic) | after a full bind / pick / destroy: the template has no runtime mark, no UiFxScale / UiFxHitArea, anchors 0.5, Enabled false, Content visible, List empty; the spec folder is gone |

## EquipViewV3.spec retarget (only these hunks)

- `template()`: `Drafts.EquipScreen_V3` first (where the swap parks it), else the live `UI.EquipScreen` only while its
  Version is "LoadoutSelect".
- `withWorld` binds with `EquipViewV3.new(gui, ...)` instead of the dispatcher's `EquipView.new` (the dispatcher case in
  it is unchanged and still checks V3 routing).
- Header: the two lines describing the binding / lookup updated, plus one dated retarget line.

## For the lead

- Both specs follow the swap by themselves: after it, the V4 spec takes the live `UI.EquipScreen` (Version
  LoadoutSelectNew) and the V3 spec the parked `Drafts.EquipScreen_V3`. **Not run after the swap yet** (the swap is
  yours): include `Equip` in the post-swap suite. The V4 spec's dispatcher case needs ls2-flow's EquipView (in now).
- Seen while running: a ScreenGui in ServerStorage had AbsoluteSize 1464 × 721 (the Studio viewport), not 0 (the skill's
  gotchas say 0); the phone case allows either. Peers' spec runs made some execute_luau calls answer "Target is not
  reachable" / "Connection closed" while the code still ran (the fix push landed; no recording was left open:
  `IsRecordingInProgress` cleared and a probe recording began and cancelled).
- Server: `serve.py` on 8964 (root `build/specs/`), stopped at the end.
