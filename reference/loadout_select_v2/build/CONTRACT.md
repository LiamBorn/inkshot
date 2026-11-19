# LoadoutSelect v2 build: contract for the parallel sessions (2026-10-27)

The user (2026-10-27): "Studio is open, go with the recommendations and make it live 1. make sure to import it from
figma first into studio 2. Make sure its scaled for all devices Mobile, Console, and PC", then "open multiple
chats/worktrees to speed this up".

- Plan: `reference/loadout_select_v2/PLAN.md` (§4 motion, §5 how it works, §6 rarity, §8 D1-D15). **Every ★ pick is
  built.** The user's earlier picks stay: blank join / prematch slots, only the lobby's SPAWN deploys, no Random, every
  item shows its rarity (now as the card colour), auto-save, the same screen after every death.
- Figma import (done by the lead): `StarterGui.UI.Drafts.EquipScreen_LoadoutSelectNewImport` (Figma 1319:24, record
  `reference/loadout_select_v2_figma_export/README.md`, checks 0.00 px at 11 sizes).
- Runtime template (done by the lead): `StarterGui.UI.Drafts.EquipScreen_V4`, gui attribute **`Version =
  "LoadoutSelectNew"`**, built by `build/template_v4.lua` (read its header for the tree).
- Binder (done by the lead, pushed): `StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV4`
  (45107 bytes, checksum 3167029938 since 2026-10-27 18:30: + a background preload of the item pictures; local copy `build/code/EquipViewV4.lua`; read its header comment for the API).
- Studio: place **WIP**, studio_id `0c16ae08-fe98-4bd9-b5d8-4e91cb16b7cf` (it changes on reconnect: re-check with
  `list_roblox_studios`).
- Skill: `~/.claude/skills/roblox-ui-go-live` (gen_pull / gen_push / spec_template, `references/gotchas.md`,
  `references/binder-patterns.md`). Pulled sources (before any change) are in `build/before/`.

## Sessions and ownership (nobody edits another's scripts or instances)

| Session | Owns (may edit / create) | Record |
|---|---|---|
| **lead** (the coordinator) | `Drafts.EquipScreen_V4` (template), `EquipController.EquipViewV4` (binder), the swap (`UI.EquipScreen` ↔ `Drafts.EquipScreen_V3`), swap.lua / rollback.lua, the full suite, every playtest, PLAN.md, memory | `build/CHANGES.md` |
| **ls2-flow** | `EquipController` (the main module), `EquipController.EquipView` (dispatcher), and their specs: `Tests.Equip.EquipView.spec` (dispatcher cases), a NEW `Tests.Equip.EquipControllerV4.spec` if a spec needs the controller's V4 rules | `build/flow/CHANGES.md` |
| **ls2-specs** | NEW `Tests.Equip.EquipViewV4.spec`; `Tests.Equip.EquipViewV3.spec` (retarget only) | `build/specs/CHANGES.md` |

`EquipModel`, `EquipMotion`, `EquipSender`, `EquipViewV1-V3` and the live `StarterGui.UI.EquipScreen` are not edited by
anyone (the lead's swap moves the live screen). A bug found in the binder or the template goes to the lead (SendMessage);
don't edit it yourself.

## Rules for everyone (one shared Studio, no git)

1. **Pull before you edit; checksum every push.** gen_pull.py / gen_push.py (`expect` = your pulled copy) or `multi_edit`
   with exact strings for small edits. Never overwrite a script that changed since your pull. Keep `before/` and the
   final `code/` copies plus `name bytes checksum` lines in your CHANGES.md.
2. **Never start or stop a playtest.** Only the lead playtests. In Play mode, only read (`script_read` / `script_grep`).
3. **Specs:** run only filtered specs (`Filter = "Equip"`, or your spec's own path) through
   `~/.claude/skills/roblox-ui-go-live/scripts/studio/run_tests.lua`; never the full suite (the lead runs it).
4. **ChangeHistory:** pair every `TryBeginRecording` with `FinishRecording` inside pcall.
5. **Local file servers:** your own port only: lead 8961 / 8962, ls2-flow 8963, ls2-specs 8964. Refuse a port that
   answers; stop yours when done. Your server root is your own folder (`build/flow/`, `build/specs/`).
6. **Load code in Edit mode through FreshRequire** (`loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(m)`).
7. Specs can't be parented into `ServerStorage.Tests` from execute_luau: create the script with `multi_edit` under a
   plain name, then rename it to `X.spec` (or use gen_push.py, which handles dotted names).
8. Don't write memory files or PLAN.md (the lead does). End with a short report: what changed (script, bytes,
   checksum), specs run (pass / fail), what the lead must check live. Questions or blockers: SendMessage to the lead.

## Interfaces

### The view (lead → everyone)
- `EquipView.new(gui, options)` → the dispatcher picks the binder. EquipViewV4 has the same API as EquipViewV3:
  `:Open(state, { Mode = "Join" | "Respawn", Header }, now)`, `:Refresh(state, now)`, `:Went(state, from, now)`,
  `:Picked(state, step, k, result, now) -> number?`, `:Incomplete(state, step, now)`, `:Refused(now)`, `:Close(now)`,
  `:Step(now, dt)`, `:HoverTile(k)`, `:FirstSelectable()`, `:Inspect()`, `:Destroy()`; `:Category()`, `:Quick()`,
  `:Save()`, `:Saved()` exist and do nothing (no categories, quick loadouts or Save button in this design).
- **`view.Design == "V4"`**, **`view.AutoDeployDelay == 0`**.
- **`:Picked` returns `now + 0.3`** (the time the screen is gone, D7) when the pick left the state Ready, else nil.
- `:Inspect()` = `{ Design = "V4", Open, Mode, Shown, AppearDelay, Header, StrokeStep, Stroke, ListStep, Cards (item ids
  in order), Titles, Locked, Prices (item -> "3,500"), Tiers (item -> tier), Current, Selected, Slots (item per step,
  "" = empty), SlotPictures, Ready, Toast, Phone, PhoneScale, Rarity }`.
- Runtime cards are `List.Card_<itemId>` ImageButtons (UiFx buttons: press with `UiFx.Activate(button)` in specs);
  slots are `Slots.Slot1-4`. Every runtime instance carries the attribute `EquipV4Runtime`. `view.ForcePhone = true`
  forces the phone layout (Content.Phone UIScale 1.25). Step clock: everything moves in `:Step(now, dt)`; the screen
  shows from `OpenedAt + 0.5` (Join) / `+ 0.25` (Respawn) (`Inspect().Shown`, `AppearDelay`).

### Dispatcher (ls2-flow)
- `EquipView.designOf(gui)`: **"V4" when `gui:GetAttribute("Version") == "LoadoutSelectNew"`**, or when the gui has
  `Screen.Board.Content.Templates.Card.Sel` (DetectPathV4); then V3 / V2 / V1 exactly as today. `moduleFor` →
  `EquipViewV4`. Add `VersionV4`, `DetectPathV4`, `RuntimeAttributeV4 = "EquipV4Runtime"` fields like the V3 ones.

### Controller (ls2-flow) — V4 takes every V3 rule, plus three changes
- `drafting()` and `loadoutSelect()` are true for `view.Design == "V4"` too (draft mode, NoRandom, D11 auto-save, D4
  join auto-deploy, blank join / prematch, SPAWN refusal with `view:Incomplete`, number keys 1-0 pick cards).
- **D13 Q / E, pad LB / RB**: with V4 they step the one row of slots (the previous / next slot with a choice:
  `EquipModel.next(state, from, direction)`, `from` = `state.Step` when picking, else 0 / #Keys + 1 → `onSlot(target)`;
  nothing at either end), instead of `stepCategory`.
- **D7 deploy timing**: `autoDeployDelay()` = the module attribute `AutoDeployDelay` when set (unchanged), else
  `view.AutoDeployDelay` when the view has one (V4: 0), else `EquipController.AutoDeployDelay` (0.6). The existing
  `scheduleDeploy(s, from + autoDeployDelay())` with `from = clamp(beat, t, t + 3)` then deploys V4 0.3 s after the
  last pick.
- `switchCategory` (and DevBridge "Category") does nothing with V4.
- Keep every V1 / V2 / V3 path unchanged (rollback = the V3 template back as EquipScreen).

### Specs (ls2-specs)
- `Tests.Equip.EquipViewV4.spec`: bind EquipViewV4 (FreshRequire) to a clone of the template — the live
  `StarterGui.UI.EquipScreen` when its Version is "LoadoutSelectNew" (after the swap), else
  `StarterGui.UI.Drafts.EquipScreen_V4` (before it) — parked in ServerStorage, with a draft EquipModel state (see
  `Tests.Equip.EquipViewV3.spec` / `EquipDraft.spec` for how states are made). Cover: Open (Join: hidden until 0.5 s,
  then shown; Respawn 0.25 s), slots empty at a blank join, the stroke on the step, cards = dChoices without Random
  in order with titles UPPERCASE, card colours per tier (Body / Bottom / Pattern gradients, Lightning, outline =
  `EquipViewV4.Looks`), locked cards (Lock visible, price "3,500"-style, a press shakes + toasts + no OnPick), a press
  calls OnPick(k), a slot press calls OnSlot(step), Picked (slot filled, one-item slots filled, stroke to the next
  step, list swapped, returns now + 0.3 when Ready, nil otherwise), Went, Incomplete (toast "Pick your primary first"),
  the Selected rule (HoverTile(k) → Selected = that card; none → the slot's current item), Close (Shown false at
  once), phone (ForcePhone → PhoneScale 1.25), Destroy leaves no `EquipV4Runtime` instance, every anchor 0.5 on the
  template, and that EquipViewV4.new refuses the V3 template (missing parts error).
- `Tests.Equip.EquipViewV3.spec`: retarget so it works before AND after the swap: its `template()` takes
  `StarterGui.UI.Drafts.EquipScreen_V3` first (the parked one after the swap), else the live `UI.EquipScreen` only
  while its Version is "LoadoutSelect". Require `EquipViewV3` directly (not through the dispatcher) if it doesn't already.

## The swap (lead, after both sessions report)
`UI.EquipScreen` (Version "LoadoutSelect") → `Drafts.EquipScreen_V3`; `Drafts.EquipScreen_V4` → `UI.EquipScreen`.
Rollback = the reverse (`build/rollback.lua`); every V4 rule in the controller switches off with it (gated on
`view.Design == "V4"`).

## Pulled sources (2026-10-27, before any change; `build/before/`)

| Script | Bytes | Checksum |
|---|---|---|
| EquipController | 55436 | 2232824957 |
| EquipController.EquipModel | 29923 | 1955915906 |
| EquipController.EquipMotion | 16584 | 498704270 |
| EquipController.EquipSender | 5881 | 1911824439 |
| EquipController.EquipView | 2741 | 3582773125 |
| EquipController.EquipViewV3 | 87062 | 1043816478 |
| Tests.Equip.EquipViewV3.spec | 34720 | 3902908779 |
| Tests.Equip.EquipDraft.spec | 39150 | 1719416494 |
| Tests.Equip.EquipPrematch.spec | 6223 | 2334550175 |
| Tests.Equip.EquipView.spec | 20787 | 4043673910 |
| Tests.Equip.EquipCore.spec | 8422 | 235405721 |
| Shared.Config.ItemRarity | 6192 | 3791178021 |

Baseline before any change: `Equip` **135 passed, 0 failed, 0 skipped**.
