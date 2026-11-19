# Dead code scan: whole-place require graph (round 8 B, 2026-11-14)

Session "Dead code scan" (dead-code-scan), for the lead. WIP place 116196356143708, Studio f5befaa2. Snapshot of the
place: 02:36Z. Nothing in the place was changed. Nothing was published.

## Outcome

- **Removed: nothing.** No module meets ROUND8's rule for removal: no reader of any kind, not a spec or DevTools
  target, not a rollback copy, not in Drafts. Every module the running game never loads still has a reader. That
  reader is a spec, a DevTools tool, a rollback / version switch, or a person running a documented hand-run tool.
- Step 3 of the brief therefore did not run: no AUDBK3 backup, no Version History save, no spec filters. The brief
  makes all three conditional on a removal.
- Studio was used read-only, in one lock window (02:34:11-02:38:32Z, about 4 min). A 22 s second window
  (03:18:27-03:18:49Z) cleared the two status attributes the scan had left on ServerStorage.
- **The audit's "Limits" gap is closed.** All 1,987 scripts were read and resolved: 1,892 ModuleScripts, 94
  LocalScripts and 1 Script.
  - 10 game modules are never loaded by the running game (137 KB, list A). Only specs or DevTools read them.
  - 9 modules have no reader in any script (87 KB, list B). They are hand-run tools whose headers give their usage.
  - Those 19 are the user's decisions below. The rest is live code, specs, DevTools, drafts, rollback copies and
    template scripts (counts below).

## Method

1. **Every source, verified (read-only lock window 02:34:11-02:38:32Z).**
   - `tools/scan_manifest.lua` printed a manifest to the Studio log (tag AUDDT1). It lists every LuaSourceContainer
     and its ancestors (by id, so names with dots are safe): bytes, checksum (`h*31+byte` mod 2^32), Enabled,
     RunContext, every attribute of those instances, tags, and the place-wide set of identifier-like string
     attribute and StringValue values (possible dynamic names).
   - Totals: 43,693 instances, 1,987 scripts, 32,757,250 bytes. 447 distinct values. 0 ObjectValues and 0
     CollectionService tags point at a script.
   - Sources: 1,980 matched a local copy by (bytes, checksum). `tools/index_local.py` indexed 6,332 local .lua files
     written since 11-12.
   - The other 7 were pulled through the log (`tools/pull_sources.lua`, tag AUDDS1, 170,508 bytes). unpull.py
     wrote 7 and failed 0.
   - Every file in `dump/src/` is named by its checksum and was checked by bytes and checksum.
2. **Graph** (`tools/graph.py`, offline).
   - Comments are dropped and strings kept. A walker follows every chain from `script`, `game`, `workspace` or a
     local alias through `.Name`, `["Name"]`, `:FindFirstChild / :WaitForChild("Name")`,
     `:FindFirstChild("Name", true)`, `:GetService`, `:FindFirstAncestor`, `.Parent`, `:Clone()`, and the run-time
     copies (LocalPlayer.PlayerScripts / PlayerGui, ReplicatedStorage.UITemplates).
   - Alias forms understood: `a and b`, `a or b`, `if c then X else Y`, and re-assignment.
   - Loader idioms understood:
     - `optionalModule(script, {"A"})`, `try(script, {"EquipView"})`, `optional(IC, "InventoryLayout")`;
     - local lookup helpers (`local function sibling(name) ... script:FindFirstChild(name)` plus every
       `sibling("X")` call);
     - names built from a prefix (`"EquipView" .. design`);
     - folder scans (`:GetChildren()` / `:GetDescendants()`);
     - a folder handed to a function (`registry:LoadFolder(modes)`).
   - Edge kinds: req (require), ref (a path that lands on the module), dyn (scans, lookups by a computed name), plus
     name, prefix and escape in the report step.
3. **Roots and conventions.**
   - Runtime roots: every enabled Script / LocalScript outside Tests, DevTools, rollback folders and Drafts, plus the
     Loader's folders (direct ModuleScript children of Client.Controllers, Client.Rendering and Server.Services:
     Loader.Load in both Bootstraps).
   - Conventions that count as readers:
     - TestRunner: every `*.spec` under ServerStorage.Tests.
     - DevTools: loaded by the server Bootstrap only inside Studio.
     - UiScreens binders, and the Version / Look / Design dispatchers (UI.* attributes, e.g. WeaponShopScreen
       Version = ShopPage, EquipScreen = GameLoadout, InventoryScreen Look = Pages).
     - ModeRegistry:LoadFolder(Server.Modes).
     - AdminService's command folder scan.
     - ArchetypeRegistry / WeaponService archetypes by name.
     - TitleRender looks by title id, CrateShow styles by name, BalanceHook (`BalanceConfig.Apply`).
   - Runtime reach never enters DevTools or Tests. A live server never runs them.
4. **Strict liveness** (`tools/report.py`).
   - A name counts as a lookup only where the game spells it as one (a call argument, a list element or a config
     value). Attribute keys, comparisons and log text do not count.
   - Every module whose liveness rested on a name lookup or a folder hand-off (41 + 22) was checked by hand against
     the source line behind the edge (`tools/weak.py`, `tools/where.py`). All were real loaders except four, which
     moved to list A by hand:
     - the two shop StandIns: "StandIn" is also an attribute name and a phase value;
     - the Dualies pair: ArchetypeRegistry does load archetypes by name, but no weapon's Archetype value is
       "Dualies".
   - So `dump/candidates.json` (the tool's own output) holds 6 modules, and list A holds those 6 plus these 4.
5. **"No reader of any kind" sweep** over all 1,892 modules: incoming references from any script (any edge kind,
   specs excluded as the TestRunner runs them), with and without broad scans of more than 25 modules. Gives list B.

## Results (snapshot 02:36Z; per script: `status_0236Z.tsv`)

| Status | Scripts |
|---|---|
| live (loaded by the running game) | 956 |
| specs (`*.spec`, run by the TestRunner) | 794 |
| spec helpers (Tests support modules, each required by specs) | 40 |
| DevTools (required by DevTools, specs or the Studio-only Bootstrap branch) | 33 |
| drafts: LocalScripts in StarterGui.UI.Drafts (kept, the user's 11-12 pick) | 66 |
| rollback copies: ServerStorage.AuditRollback.Hud (go when the user accepts the batch) | 54 |
| template scripts: Scaler / BigTextBinder LocalScripts in StarterGui.UI (UiTemplateService strips them at run time) | 24 |
| transient: ServerStorage.VoteCooldownSpec (a non-Archivable folder Audit/Hud/VoteCooldown.spec builds while it runs; not saved) | 1 |
| **A. game modules the running game never loads** | **10** |
| **B. hand-run tools no script refers to** | **9** |
| total | 1,987 |

### A. Game modules the running game never loads (10, 137,116 bytes; all except one ship to every client)

Confidence = how sure it is that the running game does not load it today.

| Module | Owner | Bytes / lines | Checksum | Read by | Why it looks dead | Confidence | Removable now? |
|---|---|---|---|---|---|---|---|
| ReplicatedStorage.Shared.Utilities.Assert | audit-gameplay | 3,440 / 94 | 4026335903 | Tests.Foundation.Assert.spec | No game script names it; only its own spec does (CONTRACTS.md §2 still lists it as a core helper) | certain | No: spec target |
| ReplicatedStorage.Shared.Maps.MapInfo | audit-gameplay | 5,363 / 162 | 84830897 | DevTools MapBuilders.MapKit, MapValidator.Context; Tests Maps.MapInfo, Maps.StarterArenas | Only the Studio map tools read it. The game's 8 "MapInfo" mentions are table fields (`env.MapInfo`), not the module | certain | No: DevTools + spec target |
| Client.Controllers.LobbyController.Screens.LoadoutScreen | audit-lobby-ui | 18,473 / 512 | 233048917 | Tests.Lobby.LobbyScreens | Replaced on 10-13 by WeaponsScreen (Keys.UiScreens comment, LobbyController line 125); its designs are in Drafts | certain | No: spec target, old screen version (kept 11-12) |
| Client.Controllers.LobbyController.Screens.LoadoutEditScreen | audit-lobby-ui | 14,581 / 397 | 3727950313 | Tests.Lobby.LobbyScreens | Same as LoadoutScreen | certain | No: same |
| Client.Controllers.InventoryController.InventoryFinalStandIn | audit-lobby-ui | 14,132 / 264 | 1969384313 | Tests.Inventory.InventoryFinal | A code-built test template; only the spec requires it | certain | No: spec target |
| Client.Controllers.InventoryController.InventoryPagesStandIn | audit-lobby-ui | 16,997 / 300 | 2771588269 | Tests.Inventory.InventoryPages | Same | certain | No: spec target |
| Client.Controllers.LobbyController.Screens.ShopFinal.StandIn | audit-lobby-ui | 17,714 / 362 | 1069185873 | Tests.Shop.ShopFinal, ShopInk, ShopLayout | Same; ShopFinal itself only loads its ShopLayout / ShopInk siblings | certain | No: spec target |
| Client.Controllers.LobbyController.Screens.ShopPage.StandIn | audit-lobby-ui | 28,093 / 548 | 742217285 | Tests.Shop.ShopPage | Same (ShopPage loads ShopLayout / ShopInk / ShopMotion) | certain | No: spec target |
| ReplicatedStorage.Shared.Weapons.Archetypes.Dualies | audit-gameplay | 8,490 / 242 | 634141604 | ArchetypeRegistry by name; Tests Weapons.Archetypes Dualies, Presentation | No weapon in WeaponConfig / ItemCatalog has Archetype "Dualies" since 10-03 (DualiesRules' own header). ArchetypeRegistry loads it the day one does | high (depends on data) | No: spec target, and the audit's "Retired weapons" decision |
| ServerScriptService.Server.Services.WeaponService.Archetypes.Dualies | audit-server | 9,833 / 254 | 2278052252 | Tests Security.WeaponTiming, Weapons.Archetypes ArchetypeConfig + Dualies | Same (server side) | high (depends on data) | No: same |

`Shared.Weapons.Archetypes.Common.DualiesRules` stays live: Server.Bots.BotWeapon requires it.

### B. Modules no script refers to (9, 86,958 bytes): hand-run tools

Each header gives its use from execute_luau / the command bar (`FreshRequire.new():Require(...)`), so a person or a
Claude session is the reader. None ships to clients.

| Module | Owner | Bytes / lines | Checksum | What it is |
|---|---|---|---|---|
| ServerStorage.DevTools.CharacterPreview | lead (DevTools) | 24,476 / 761 | 2375783986 | Playtest harness for the character puppets (Chat 18) |
| ServerStorage.DevTools.TitlePreview | lead (DevTools) | 7,225 / 218 | 2334917405 | Edit-mode preview of title looks (titles build B1) |
| ServerStorage.DevTools.CratePreview | lead (DevTools) | 9,145 / 248 | 762909156 | Edit-mode preview of a crate show (skin crates C1) |
| ServerStorage.DevTools.CharacterBuilders.Benchmark | lead (DevTools) | 5,527 / 163 | 1765739985 | Per-frame cost of N puppets |
| ServerStorage.DevTools.CharacterBuilders.PoseSheet | lead (DevTools) | 12,546 / 311 | 3834421487 | Edit-mode pose sheet of the puppets |
| ServerStorage.DevTools.CharacterBuilders.VisualRigs | lead (DevTools) | 3,353 / 90 | 477736813 | Builds ServerStorage.Characters reference rigs |
| ServerStorage.DevTools.MapBuilders.MapCheck | audit-server (spec-arena builders) | 2,060 / 61 | 813471768 | Validates every map with MapValidator (Studio's check-maps) |
| ServerStorage.DevTools.MapBuilders.MapPreview | audit-server (spec-arena builders) | 3,585 / 113 | 2488066300 | Temporary map copies for screenshots |
| ServerStorage.Tests.Bots.Support.SpawnZoneProbe | audit-server (Tests.Bots) | 19,041 / 607 | 1319431091 | Live-round probe: bot spawn camping, stuck bots, spawn kills (the round 8 bot A/B's subject) |

### C. Reached only through a version switch (for information; kept)

The graph reaches these only through a dispatcher that picks a module by the screen's Version / Look / Design
attribute or a name prefix. They load when a rollback switch selects them.

- EquipViewV1-V4 (current V5, GameLoadout).
- InventoryScreenV1, V2, Min, Final (current Pages).
- MapVotingScreenV1 / V2 and Top5PlayersScreenV1 (current InkShotVote / Top3).
- ShopFinal with ShopLayout / ShopInk (current ShopPage).

This is the audit's existing row "Versions side by side" (about 13,000 lines). It stays by the user's 11-12 pick
(Drafts and old screen versions kept).

## Removed

Nothing. For each candidate, the rule it fails:

- List A: every module has a spec or DevTools reader. LoadoutScreen / LoadoutEditScreen are also old screen versions
  (kept 11-12). The Dualies pair is also the audit's open "Retired weapons" decision.
- List B: DevTools or test tools with documented hand use. A tool is a "DevTools target" even with no code reader.
- AuditRollback.Hud: rollback copies. Drafts: kept. Template scripts: stripped at run time by design (the audit's
  "check first" row; the UI export may re-add them).
- VoteCooldownSpec: not a module. It is non-Archivable, so it is never saved, and the spec rebuilds it on each run.

## Left for the user (decisions; nothing here is urgent)

Owner views (audit-gameplay, 11-14 ~03:2xZ): keep Assert, MapInfo and Dualies.

- Dualies: the weapon-ideas plan's first wave (★) revives exactly this code, "Dualies → Ink Akimbo (SMG)".
- MapInfo: Studio tooling for the new-map pipeline (MapKit, MapValidator), not dead code.
- Assert: tested and ready for boundary checks; the user's preference.

1. **Assert** (3.4 KB) and Tests.Foundation.Assert.spec: remove both, or keep the helper for future boundary checks
   (owner: keep).
2. **LoadoutScreen + LoadoutEditScreen** (33 KB of client code) and their Lobby/LobbyScreens cases: they go with the
   "old screen versions" decision (their designs are in Drafts).
3. **Four StandIn test templates** (77 KB) are built into the client code but only specs use them. Option: move
   them under ServerStorage.Tests and repoint the 6 specs. That is a restructure for audit-lobby-ui, not a deletion.
4. **Dualies archetype** (2 modules, 18 KB, plus their specs): part of the audit's "Retired weapons" check. Keep it
   if a Dualies weapon may come back (it loads by itself when a weapon names it). Owner: keep. The weapon-ideas
   plan's "Ink Akimbo (SMG)" reuses it.
5. **Hand-run tools** (list B): keep. Prune the Chat-18-era character harnesses only if nobody uses them any more.

## Files (reference/audit_cleanup/dead_code/)

- `REPORT.md` (this file), `CHANGES.md`, `status_0236Z.tsv` (all 1,987 scripts: path, class, bytes, checksum,
  place, status, owner).
- `tools/`:
  - `scan_manifest.lua`, `pull_sources.lua` (read-only Studio side);
  - `index_local.py`, `parse_manifest.py`, `make_pull.py` (pull);
  - `graph.py`, `report.py`, `weak.py`, `where.py` (analysis).
  - Rerun: `python3 -I tools/graph.py dump --json dump/graph.json && python3 -I tools/report.py dump`.
- `dump/`: tree.json, extras.json, src/ (the 02:36Z sources by checksum, 35 MB; safe to delete), graph.json,
  candidates.json, report.txt.

## Limits

- Static analysis. A module loaded by a name that arrives at run time from data the graph does not see (a DataStore,
  a remote, a new config value) would look dead. Mitigations:
  - every one of the 19 was checked by hand;
  - no game script spells any list-A name as a lookup;
  - the Dualies pair is marked data-dependent.
- Snapshot 02:36Z. Later edits, such as the soft-shutdown chat's SoftShutdown module (03:02Z, required by
  ShutdownChain), add live code. They are not readers of the 19.
- "Never loaded by the running game" does not mean "unused in Studio". Specs and DevTools are Studio's tools, and
  that is why nothing here was removed.
