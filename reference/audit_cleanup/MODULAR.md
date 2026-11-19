# Audit plan, next section: "Modular, fast, tested" (2026-11-13)

The user: "Keep looking at the plan and go on to the next section and work on it". The bug-fix batch (Fix first,
Decide, Remove, every finding) is done; this is the plan's next section. Its rule: anything that repeats is written once
and reused; one owner for every number; configs hold data only; no new tables / searches per frame; a test for what
can break. Long files are fine: do NOT split files for size. Same CONTRACT.md rules (ownership, locks, checksums,
records, no look changes, no new UI), same Studio queue. Records: add a "Modular" section to your CHANGES.md.

## Already done by the batch (don't redo)
- Clean-up: one shared helper = `Shared.Utilities.Maid` (+ named slots); leaks fixed. Cached map queries: MapQuery.
- MapPaint now follows SurfaceMapping (shared#15). Server-only numbers out of Shared (D4; shared #3 lands in window 3).
- Per-frame waste in the HUD, lobby, meta screens and gameplay (the "Make it fast" findings that code can fix).

## Kept on purpose (the user's picks or open decisions; do NOT do)
- Old screen versions + Drafts stay (user, 11-12 12:30Z) → "one live version per screen" waits for the user.
- BalanceConfig.Apply stays as is (the Balance Editor depends on it; shared#5 = an open decision).
- Reduce Motion stays ignored (10-12 pick). Header-style notes (server_meta#54, client_gameplay#70) and "split long
  files" (client_gameplay#71) are not in scope.

## Work, by owner (each item: dedupe without changing behaviour; spec where behaviour could drift)

**audit-hud-ui**
- client_ui_hud#61: SplattedScreenV2 holds ~375 lines copied from SplattedScreenV1 → move the shared part into one
  module both require (V1 is the parked rollback binder: it must keep working; pin both with a spec).
- client_ui_hud#36: two client copies of the server's RequestLeaveMatch rate budget (LobbyLeave, QuitModel) → one source:
  read the budget from the shared Remotes / RequestSchemas declaration (audit-gameplay owns Shared.Networking: ask it
  for a read accessor if none exists).
- A shared "pending request with timeout" helper in the UI kit (`Client.UI.PendingRequest`, Maid-based): build it only if
  2+ screens in the kit / HUD carry the same pattern; offer it to audit-lobby-ui for Inventory / Equip / Crate / Shop.

**audit-lobby-ui**
- client_ui_lobby#46: hard-coded copies of config values (ability lock "10 s" vs SpecialConfig.Lock.Seconds, passive
  limit 2, ability key "X", level rule 5 kills / max 50, map names, team sizes, Ranked level 100, PromptTimeout 60) →
  read each from its config (skip a text the user wrote in Figma; list it instead).
- client_ui_meta#34: per-item pictures, sizes, rarity fallbacks, crate icons (3 copies), card colours (2 copies), old
  fallback price tables in UI modules → one copy each in ItemCatalog / CrateConfig / ConsumableConfig (configs: ask their
  owners: CrateConfig = audit-server, ItemCatalog / ConsumableConfig = audit-gameplay).
- client_ui_meta#35: server rate / size limits copied into client code (InventoryScreenPages, Flow, EquipSender buckets,
  AdminDashboardController) → read from the shared Remotes declarations (same accessor as hud #36).
- client_ui_lobby#37: the unused Price / Owned fields on the buy entry → drop them only if no consumer reads them.
- Adopt audit-hud-ui's PendingRequest helper where your screens repeat the pattern (meta#4 #11 style), if it lands.

**audit-gameplay**
- shared#25: Archetypes.Shooter keeps its own copy of Common.AutoFire and Common.Rounds → use the Common ones (the
  server runs archetypes too: tell audit-server; Weapons/ specs both sides).
- shared#29: "ActiveMap" hard-coded twice (read Types.Keys); splatReach copies TurfGrid.prepare's reach formula (export
  and call the one formula); MapConventions copies PaintConfig thresholds (read PaintConfig).
- shared#46: three admin attribute names duplicated (AdminProtocol vs Types.Keys), the `Form` type declared four times,
  a maximum copied from SettingsConfig (UpdateLogModel) → read from the one owner.
- client_gameplay#62 / #65: the hard-coded "Combatants" name; a PaintRenderer config value hard-coded three times.
- The plan's "map code has the same helper two or three times" and "view-gun feel code exists in two files": find them
  (MapController / MapView / MinimapView / TurfRaster / MapCursor; FpsViewModel vs ViewFeel / ViewMotion) and move each
  into one place. ViewFeel / FpsViewModel are first-person polish's and weapon inspect's files: their usual OK first.
- Expose a read accessor for the Remotes / RequestSchemas rate + size limits if the UI sessions need one.
- If the codebase holds 3+ copies of the same number / time formatter, a `Shared.Utilities.Format` with exactly the
  existing outputs (spec each format against today's output); the UI sessions adopt it in their own files.

**audit-server**
- server_match#35: MatchMachine's unrewarded-sources list is a hand copy of ProgressionService's → one owner.
- The plan's "three constant lists exist twice on the server": find them (your area notes) and keep one owner each.
- server_match#39: "CombatantId" hard-coded → Types.Keys.
- shared#47: the user-id allow-list (AvatarConfig), DataStore names and two developer user ids (RankedConfig,
  LoadingScreen.V2) sit in replicated code → keep them on the server and replicate only a yes / no (LoadingScreen.V2 is
  audit-gameplay's: agree the client side with it).
- server_match#54: test-only hooks in production modules (BombService, SpecialService, BotService, WeaponService
  `_SetAmmo` / `SetLatencyOverride`, ProjectileService `_SetDamageSink`) → error outside Studio.

**lead** ("Make it tested")
- Full suite green before publish: run it, then fix or remove the specs that point at things that no longer exist
  (the audit counted 20 specs / 26 broken paths) and the stale Data/ItemRarity gradient spec (live look = the user's
  11-07 / 11-09 cards); re-run the real-time UiFx specs with Studio in front. Final playtest: after-numbers.

## Order
Prepare hunks offline now. Studio windows AFTER the lead's final playtest of the bug-fix batch, in the usual
one-at-a-time queue the lead announces. Report per item: done / not found / skipped (why), checksums.
