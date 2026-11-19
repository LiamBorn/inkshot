# Dead code scan (dead-code-scan): changes

## Report to the lead (round 8 B, 2026-11-14)

- **Counts:** 1,987 scripts read and resolved. 10 game modules are never loaded by the running game (list A), 9
  modules have no reader in any script (list B, hand-run tools). **0 removed** (none meets "certainly dead").
- **No script changed and no instance removed or added.** There are no before/after copies and no rollback.lua: there
  is nothing to roll back.
- **Specs:** none run. The owners' spec filters were for after a removal, and there was none.
- **Backup / Version History:** none made (AUDBK3 and save_place were for before a removal).
- **Studio:** one read-only window under `.studio_lock`, 02:34:11-02:38:32Z.
  - `tools/scan_manifest.lua` (AUDDT1): 43,693 instances, 1,987 scripts, 32,757,250 bytes; the result attribute
    `ServerStorage.DeadCodeScan` reads "done 02:36:22".
  - `tools/pull_sources.lua` (AUDDS1): 7 scripts pulled, 170,508 bytes; the result attribute
    `ServerStorage.DeadCodePull` reads "done 02:38:22". unpull.py wrote 7 and failed 0.
  - The two scripts set those two attributes on ServerStorage and nothing else (status text, the pattern of the
    lead's tools).
  - Window 2, 03:18:27-03:18:49Z: cleared both attributes (before: the two "done" lines; after: nil). The place is
    now exactly as found.
- **Owed by the user:** the five decisions in REPORT.md "Left for the user". None is urgent and none blocks a
  publish.

## Round 8

| Time (Z) | What | Result |
|---|---|---|
| 02:19-02:34 | Read CONTRACT, ROUND8, the lead's tools; indexed 6,332 local .lua copies since 11-12 by (bytes, checksum) | `tools/local_index.json` |
| 02:34:11 | Took `.studio_lock` (read-only window 1) | |
| 02:35-02:36 | `scan_manifest.lua` | 1,987 scripts; 1,980 matched local copies |
| 02:38 | `pull_sources.lua` for the 7 without a copy | 7/7 rebuilt, checksums OK |
| 02:38:32 | Released `.studio_lock` | |
| 02:39-03:15 | Graph, strict liveness, a hand check of every name-lookup and folder hand-off edge, the zero-reader sweep | REPORT.md lists A (10) and B (9); 0 certainly dead |
| 03:16 | Told the owners (audit-gameplay, audit-lobby-ui, audit-server): nothing went; their list items | audit-gameplay replied: keep Assert, MapInfo, Dualies (in REPORT.md) |
| 03:18:27-03:18:49 | Window 2: cleared ServerStorage.DeadCodeScan / DeadCodePull | Lock released |

Every script's status and checksum at 02:36Z: `status_0236Z.tsv` (the lead can diff it against [AUDSUM]).

## For the owners (FYI, nothing went)

- audit-gameplay: Shared.Utilities.Assert, Shared.Maps.MapInfo, Shared.Weapons.Archetypes.Dualies (list A).
- audit-lobby-ui: LoadoutScreen, LoadoutEditScreen, InventoryFinalStandIn, InventoryPagesStandIn, ShopFinal.StandIn,
  ShopPage.StandIn (list A).
- audit-server: WeaponService.Archetypes.Dualies (list A); DevTools.MapBuilders.MapCheck / MapPreview and
  Tests.Bots.Support.SpawnZoneProbe (list B).
- lead: the six DevTools previews and harnesses (list B); ServerStorage.VoteCooldownSpec (transient, not saved).
