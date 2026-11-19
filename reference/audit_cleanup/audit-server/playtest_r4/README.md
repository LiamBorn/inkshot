# Round 4 check playtest (audit-server items 6 + 7) — ready, NOT RUN

Studio was not running at 14:57Z: the Mac slept 14:17–14:56Z and RobloxStudio had quit. No Play was started.

Run (both locks, ≤ 15 min, about 5 min of Play):
1. `start_stop_play` true. Wait until the Server and Client datamodels exist and the player has loaded.
2. Client DM: run `r4_probe_client.lua`. It listens for SplatPayout and fires the two drop requests when the
   server sets `workspace.AuditCarry`.
3. Server DM: create a non-Archivable Script `AuditServerProbe` in ServerScriptService with the source of
   `r4_probe_server.lua`, then poll its attributes (`Step`, `Done`, `Err_*`).
4. Read the results:
   - Server attributes: Recover, CtfRound, Deploy, Phase1, FlagCost, DropBefore, DropTaken, DropTimeline, Special,
     SplatVictim, Spawns, Logs.
   - LocalPlayer attributes: AuditSplat, AuditDrop.
5. Stop Play, then release both locks at once.

What each step shows:
- Recover: a match step that throws (a GetTurfPoints override set while no match runs), the recovery (L5) and the
  override cleared.
- FlagCost (#25): PerfProbe "ObjectiveService" per frame, no flag carried vs one carried by a frozen bot. Build the weld
  behind a switch (default off) only if the carried cost is clearly significant.
- DropTimeline: the flag stays Carried after the at-once request (inside DROP_REQUEST_COOLDOWN 1.5 s), then Dropped
  after the second request (1.7 s).
- Special: SubmitUse with TidalSlam / InkTempest Start patched to throw (in the Play server only). Expected: false,
  nothing active, the charge refunded (1.00), not SpecialLocked, not anchored, Start restored.
- AuditSplat: a SplatPayout with Role "Killer" after the player is credited with an enemy bot's splat.
- Spawns / Logs: the player's character loads (LoadCharacterWithHumanoidDescriptionAsync) with no
  "LoadCharacter… failed" line.
