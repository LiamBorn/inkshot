# LoadoutSelect build: contract for the parallel sessions (2026-10-17)

The user (2026-10-17): "Now make this plan live in WIP place owned by Night X Liam. 1. Open up multiple chats/worktrees to
speed up the process 2. Go with all your recommended picks 3. Import what I created from figma into roblox".

- Plan: `reference/loadout_select/PLAN.md` (C1-C12, §5 flow, §6 rarity, M1-M16, D1-D20). **Every ★ pick is built.** Two
  decisions are the user's own: **D13 no Random tile**, and **the SPAWN button is the user's Figma `Spawn` group
  (1015:579)** (C7). Mock-up + videos: https://claude.ai/artifact/16BkKwapq3yigtAee8hjDk (source `preview/src/ls.js`
  is the motion reference: timings, curves, slime look).
- Live code map: `reference/loadout_select/code_map/MAP.md` (Studio read 2026-10-17). Pulled sources at
  `reference/loadout_select/build/before/` (checksums in the table below; re-pull before you edit, other sessions
  change things).
- Studio: place **WIP**, studio_id `9708c834-f01f-40b7-b11e-6da3fd6e0874` (re-check with `list_roblox_studios`).
- Skills: `~/.claude/skills/roblox-ui-go-live` (pull / push / dispatcher / spec / preview scripts, `references/gotchas.md`,
  `references/binder-patterns.md`) and `~/.claude/skills/figma-roblox-ui-import` (the lead uses it).

## Sessions and ownership (Studio scripts and instances; nobody edits another's)

| Session | Owns (may edit / create) | Record |
|---|---|---|
| **lead** (this coordinator) | the Figma import `StarterGui.UI.Drafts.EquipScreen_LoadoutSelectImport`; the swap (`StarterGui.UI.EquipScreen` ↔ `Drafts.EquipScreen_V2`); swap.lua / rollback.lua; the full suite; every playtest | `build/lead/CHANGES.md` |
| **ls-binder** | NEW `EquipController.EquipViewV3`; `EquipController.EquipView` (dispatcher); `EquipController.EquipMotion` (add-only section at the end); NEW `StarterGui.UI.Drafts.EquipScreen_V3` (the runtime template it builds from the import); NEW `Tests.Equip.EquipViewV3.spec`; `Tests.Equip.EquipViewV2.spec` only if it must be retargeted | `build/binder/CHANGES.md` |
| **ls-flow** | `EquipController` (the main module); `EquipController.EquipModel`; `EquipController.EquipSender`; `Tests.Equip.EquipDraft.spec`; `Tests.Equip.EquipCore.spec` | `build/flow/CHANGES.md` |
| **ls-rarity** | NEW `ReplicatedStorage.Shared.Config.ItemRarity`; `ReplicatedStorage.Shared.Config.ItemCatalog` (the `Rarity` field only); the `Tiers` / `tierOf` lines of `EquipController.EquipViewV2`, `LobbyController.LoadoutModel` and `UIController.MatchHud.Screens.GameplayHUDNew`; `Tests.Lobby.LoadoutModel.spec`; NEW `Tests.Data.ItemRarity.spec` | `build/rarity/CHANGES.md` |

Nobody touches the live `StarterGui.UI.EquipScreen` except the lead's swap. EquipViewV1 / EquipViewV2 stay as they are
(rollback binders; ls-rarity's Tiers edit in V2 is the one exception).

## Rules for everyone (one shared Studio, no git)

1. **Pull before you edit; checksum every push.** Use the go-live skill's `gen_pull.py` / `gen_push.py` (`expect`
   = your pulled copy) or `multi_edit` with exact strings for small edits. Never overwrite a script that changed since
   your pull: re-pull and merge. Keep `before/` and `after/` copies + `name bytes checksum` lines in your CHANGES.md.
2. **Never start or stop a playtest.** Only the lead playtests. If Studio is in Play mode, only read
   (`script_read` / `script_grep`) and wait.
3. **Specs:** run only filtered specs for your area (`Filter = "Equip"`, `"Data"`, `"Lobby/LoadoutModel"`, `"Hud"` …)
   through `~/.claude/skills/roblox-ui-go-live/scripts/studio/run_tests.lua`, never the full suite (the lead runs it).
   A failure in someone else's area: tell the lead (SendMessage), don't fix their file.
4. **ChangeHistory:** pair every `TryBeginRecording` with `FinishRecording` inside pcall (one stuck recording blocks
   every MCP session).
5. **Local file servers:** your own port only. lead 8951 / 8952, ls-binder 8953, ls-flow 8954, ls-rarity 8955. Refuse a
   port that answers; stop yours when done.
6. **Headless Chrome (if you render anything):** ports 9927-9929 for ls-binder only; refuse a port that answers.
7. **Load code in Edit mode through FreshRequire** (`loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(m)`);
   a plain require returns stale modules.
8. Don't write memory files (the lead does). Don't edit PLAN.md (tell the lead).
9. When you finish, end with a short report: what changed (script, bytes, checksum), specs run (pass / fail), what the
   lead must do or check live. Questions or blockers: SendMessage to the lead session.

## Interfaces

### Steps and categories (unchanged data)
- `EquipModel.Keys = { "Primary", "Secondary", "Utility", "Special" }`: step 1-3 = **Weapons** (category 1), step 4 =
  **Abilities** (category 2, Ability 1, key X). The data has one ability; **Abilities 2 and 3 ("Rain Cloud", "Splash")
  are view-only SOON slots** (no step, no data).
- Tiles of a step = `EquipModel.dChoices(state, step)`; `k` is the index in that list.

### ls-flow adds to EquipModel (additive; existing functions keep their behaviour when the flags are off)
- `state.NoRandom: boolean` (draft state). When true, `dChoices` never lists `"Random"`, `dPick` refuses `"Random"`,
  and `state.Random` is empty (payloads carry no Random).
- `EquipModel.Categories = { { 1, 2, 3 }, { 4 } }`, `EquipModel.categoryOf(step) -> 1 | 2`,
  `EquipModel.firstChoiceIn(state, category) -> step?` (first step of that category with 2+ owned items).

### Controller ↔ view (ls-flow ↔ ls-binder)
- Same API as EquipViewV2 (see `before/EquipViewV2.lua` and how `before/EquipController.lua` calls it):
  `EquipView.new(screen, { Ink, OnPick(k), OnSlot(step), OnQuick(i), OnSave(), OnSpawn(), OnBack(), OnCategory(cat) })`
  and `:Open(state, { Mode = "Join" | "Respawn", Header }, t)`, `:Close(t)`, `:Refresh(state, t)`,
  `:Picked(state, step, k, result, t)`, `:Went(state, from, t)`, `:Quick(...)`, `:Save(...)`, `:Saved(...)` (V3: no-ops
  are fine), `:Refused(t)`, `:Step(t, dt)`, `:Inspect()`, `:FirstSelectable()`, `:Destroy()`.
- **New in V3:** `view.Design = "V3"`; `OnCategory(cat)` option (an arrow clicked); `view:Category(state, cat, t)` (show a
  category whose slots have no choice: no stroke, its slots and SOON tags only).
- **Controller rules when `view.Design == "V3"`** (ls-flow): draft mode on (as V2); `state.NoRandom = true`;
  - **D11 auto-save:** after each successful `dPick`, `EquipModel.dSave(state)` and `sender:Save(state.Selected,
    EquipModel.dSavePayload(state), t)` (debounced). If the selected card still holds Random flags when the screen opens,
    the lock also sends a save without them.
  - **D4 auto-deploy (Join only):** a pick that leaves `Phase == "Ready"` schedules `lock("Spawn")`; a slot click, a
    category switch or Back cancels it. **Timing (agreed with ls-flow, 2026-10-17):** `view:Picked(...)` RETURNS the
    `os.clock()` time of the view's All-set beat (M10) when the pick leaves the state Ready (else nil); the controller
    deploys at that time + `AutoDeployDelay` (module attribute, default 0.6 s), or pick + 0.6 when nil (V2).
  - **D15 keys:** 1-9 and 0 pick tile 1-10 of the current step (`onPick(n)`); 1-4 no longer load quick loadouts in V3. S /
    pad Y are not bound in V3 (no Save button).
  - **Q / E, pad LB / RB:** switch category: `firstChoiceIn(state, otherCat)` → `onSlot(step)`, or `view:Category(state,
    otherCat, t)` when it has none.
  - Header `mapHeader()` ("Map: <name>"), blur, timing, hide / lock rules: unchanged. `Inspect().Design = "V3"`.
- **The view's job (ls-binder):** everything visible: the two category rows (weapons / abilities, the turn between them),
  the stroke, the list, names in the rarity looks, locked / check / SOON / pass tags, the SPAWN button (join only), Back
  (join only), the hint (join only), arrows, all motion M1-M16 incl. the three slime moments, phone layout (Touch*
  attributes as V2), the respawn fit (D9: a 2-row list scales the Board x0.86 above the killer card).

### Rarity (ls-rarity → everyone)
- `ReplicatedStorage.Shared.Config.ItemRarity`: `ItemRarity.Order`, `ItemRarity.of(itemId: string?) -> "Common" |
  "Uncommon" | "Rare" | "Epic" | "Legendary"` (ItemCatalog `Rarity` field → the price rule → "Common"),
  `ItemRarity.Gradient[tier]` (ColorSequence, the Figma name gradient, left → middle → right) and
  `ItemRarity.BarGradient[tier]`.
- Starting tiers (today's): AK, Pistol, Grenade Common · Burst Rifle Uncommon · Shotgun, Tidal Slam Rare · Sniper, Ink
  Tempest Epic · RPG Legendary.
- ls-binder requires it with a pcall and falls back to a local copy of those tiers until it exists.

### Template (ls-binder builds it; the lead swaps it in)
- Source: the lead's import `StarterGui.UI.Drafts.EquipScreen_LoadoutSelectImport` (Figma group 1014:147, the user's
  design incl. their SPAWN button). The lead messages ls-binder when it is built.
- ls-binder restructures it (a `template_v3.lua` builder, as in the go-live skill step 3) into
  `StarterGui.UI.Drafts.EquipScreen_V3`: gui attribute **`Version = "LoadoutSelect"`**, `Enabled = false`, the ScreenGui
  settings of the live EquipScreen, every anchor 0.5, the parts the binder needs (native extras: stroke, check, padlock +
  price, SOON tag, arrows + Q / E caps, hint, Back, pass tag, fx layer, hidden Templates). Document the tree in
  `build/binder/CHANGES.md` ("Template contract").
- The lead's swap renames it `EquipScreen` under `StarterGui.UI` and parks the live v2 as `Drafts.EquipScreen_V2`
  (EquipViewV2.spec already looks there). The dispatcher picks **V3 when `Version == "LoadoutSelect"`**, else V2 / V1 as today.

## Pulled sources (2026-10-17, before any change)

| Script | Bytes | Checksum |
|---|---|---|
| EquipController | 39069 | 2608633030 |
| EquipModel | 22595 | 460953035 |
| EquipSender | 5881 | 1911824439 |
| EquipMotion | 6109 | 1786106525 |
| EquipView | 1860 | 3625805449 |
| EquipViewV1 | 46320 | 4159698196 |
| EquipViewV2 | 55639 | 3589925455 |
| LobbyController.LoadoutModel | 36199 | 1743828195 |
| LobbyController.LoadoutRules | 9644 | 3631138867 |
| MatchHud.Screens.GameplayHUDNew | 79448 | 2862440136 |
| Shared.Config.ItemCatalog | 22475 | 3858489924 |
| Shared.Config.Rarity | 1497 | 391595829 |
| InventoryService.Inventory | 38370 | 3308081842 |
| InventoryService.Arsenal | 21928 | 4145338034 |
| Tests.Equip.EquipCore.spec | 8422 | 235405721 |
| Tests.Equip.EquipView.spec | 20787 | 4043673910 |
| Tests.Equip.EquipDraft.spec | 25742 | 1138265751 |
| Tests.Equip.EquipViewV2.spec | 23262 | 1054328068 |
| Tests.Data.EquipLoadout.spec | 11654 | 2954252980 |
| Tests.Lobby.LoadoutModel.spec | 53817 | 3569812866 |
| Tests.Menus.LoadoutModel.spec | 11196 | 1481079989 |

Server facts checked: `Inventory.SaveLoadout` writes `.Random = nil` when the payload has none, and
`Arsenal.sameLoadout` compares Random flags, so a save without Random clears old flags (no server change needed).
