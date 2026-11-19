# Special ready when its 5 s countdown ends (WIP place, 2026-10-08)

User bug report: "when a user's ability first charges up when they respawn or anytime it doesn't allow them to use
it. It's also faded out after it's supposed to allow the user to use it."

## Cause (reproduced in a playtest)

The ability slot 1 (the special) counts down `SpecialConfig.Lock.Seconds` (5 s) after every spawn and every use. When
the countdown ended, the special still needed a full ink gauge, charged only by painting, and that gauge is empty
after a use and halved by a splat. So the slot went straight from the countdown to "charging": greyed out and
unusable, often for a minute or more.

The original rule (the AbilityBar request, 2026-10-07) was: "the only way to unlock them is by waiting for the 5 seconds
to be counted down".

## Fix: `ServerScriptService.Server.Services.SpecialService` 1504749294 → **831388735**

- **The new rule:** in `stepOnce`, while the lock is enforced (a live match), a **player's** gauge fills the moment
  their lock ends. So the special is ready right when the countdown hits 0.
- **Once per lock:** `Record.LockFilled` remembers which lock already filled the gauge.
- **Skipped:** while a special is running, or while the player is dead.
- **Bots** still charge with paint. Otherwise they would fire a special every 5 s.
- **Unchanged:** the server's checks (the lock, and the ready gauge) and the HUD code. The slot simply reads the
  gauge as full.

## Verified

- **Tests:** Special filter 29 passed, 0 failed (the live integration spec uses bots, which keep the gauge). Hud
  filter 187 passed, 0 failed.
- **Playtest** (the client's real `useSpecial` path, through the SubSpecialController DevBridge):
  - Spawn: locked 5 → 0, then ready and white. Use → the special ran (state 12).
  - Locked again for 5 s, then ready and white. Use → it ran again.
- **How the charge was forced while reproducing:** a temporary, non-Archivable server `Script` created during play.
  Runtime scripts share the live module instances (a plugin `require` does not), so it could call
  `SpecialService:SetCharge(id, 1)`.

## Bots use the 5 s countdown too (user request, same day)

- **`SpecialService`** 831388735 → **4226599771**. The players-only check is gone: every combatant's gauge (players
  and bots) fills when its lock ends during a live match.
- **Tests:**
  - Special filter 29 passed, 0 failed. Bot filter 128 passed, 0 failed.
  - Possible flake: the live integration spec's "refused until the gauge is full" sets a bot's charge to 0.5. If
    that bot's spawn lock ends during the test, the gauge could fill under it. It's run only by hand in a playtest.
- **Playtest** (25 s of a live round): 8 of 9 bots became ready, and 8 used a special. Expect specials far more often
  now: each bot can use one every ~5 s plus the special's own length.
