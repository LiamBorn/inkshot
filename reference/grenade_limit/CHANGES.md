# Grenade range + 2 grenades per life (2026-10-10) — LIMIT REVERTED the same day

> The 2-per-life limit and its HUD notice were removed at the user's request the same evening; the longer
> range stayed and the ink cost became 50. See ../grenade_ink_cost/CHANGES.md.

User request: "increase the throwing range of the grenade, and make it so that the user is only able to throw 2
grenades before death ... if a user tries to throw a grenade after they hit the limit ... they wouldn't even be able
to get the outline ... a notification where the grenade button is ... 'Out of grenades'".

Place: WIP (116196356143708). Exact before/after sources: `code/before`, `code/after` (file name = instance path).
`mirror/` is a read-only snapshot of all 1170 place scripts taken before the change.

## What changed

**Range** (`ReplicatedStorage.Shared.Config.SubWeaponConfig`, Subs.InkGrenade)
- `Throw.Speed` 54 -> 72. A level aim's first contact goes from 32 to 47.5 studs, and the longest throw from 40 to
  65 studs (measured with BombSim on a flat floor). Everything else in the throw formula is unchanged.
- `Visual.ArcMaxBeads` 44 -> 50, so the aim arc reaches the ground on the steepest throw (1.54 s of flight).
- `Bots.MinRange / MaxRange` 20 / 56 -> 24 / 80 (BombAim.SolveBomb: explosions within 1 stud from 24 to ~58, within
  ~2.4 to 76).

**2 per life** (server-authoritative)
- `SubWeaponConfig ... InkGrenade.PerLife = 2` (nil = no limit).
- `Types.Keys.CombatantAttributes.GrenadesLeft`: record attribute written by BombService.
- `BombService`: refills on every `CharacterService.CharacterSpawned` (each life), counts a throw after the ink is
  paid, rejects `NoGrenades` (no security report: an honest client can race its last throw), checked after the
  Rate / Origin checks and before ink, so a refused throw costs no ink. Counted and enforced only while a match is
  live (`MatchPhases.IsLive`), like the special lock. New API `:GetGrenadesLeft(id)`, spec hook
  `:_SetLimitEnforced(on?)`.
- `BotService.refreshSelf`: a bot with 0 left gets `BombRules = nil` (stops trying until it respawns).

**No outline + notice** (client)
- `SubSpecialController`: `grenadesLeft()` = GrenadesLeft minus a throw the server hasn't counted yet. With none
  left the aim never starts (no arc, no wind-up), `throwBomb` refuses, and a real press of G (or Fire with the grenade
  slot in hand) fires the new `GrenadeRefused` signal once per press. DevBridge: State.GrenadesLeft, "Refuse".
- `UIController`: depends on SubSpecialController, passes `Sub = SubSpecialController` to MatchHud.
- `MatchHud`: `screens.Grenades = GrenadeNotice.new(root)`, stepped every frame (`Empty` = local GrenadesLeft == 0),
  `_hookGrenades` (GrenadeRefused -> `:Refused(now)` + the error cue, live + deployed only), Inspect().Grenades.
- `MatchHud.Store`: `GrenadesLeft` field.
- NEW `MatchHud.Screens.GrenadeNotice`: on the KeyBar's "Grenade [G]" shortcut. None left: the label and key cap turn
  grey (colours only, never transparencies, because screen fades restore those). Refused: "OUT OF GRENADES" (a copy of
  the shortcut's own label: Fredoka, strokes, NO INK red) pops up right above the shortcut (scale 0 -> 1.18 -> 1,
  holds until 1.6 s, shrinks away by 1.76 s) while the shortcut shakes for 0.35 s. Reduced motion: no pop, no shake.
- Touch: `MobileController` (+ dependency on SubSpecialController) passes `SubEmpty` / `SubNotice` (GrenadeNotice
  .popScale) in the render state; `TouchView` draws BOMB disabled when empty (touches still count) and
  "OUT OF / GRENADES" above it.

## Specs
- Updated: Bombs/ThrowAndBlast (Speed 72, PerLife 2), Bombs/BombSim (47.5 / 57.5 / 64.5 studs), Bots/BombAim (sample
  distances inside the new reach), Bots/UtilityAI (90 = too far).
- New: Hud/GrenadeNotice.spec (Edit: timing, the key on a HUD copy incl. "no transparency written", Store, touch
  BOMB), Bombs/Integration/GrenadeLimitLive.spec (playtest via DevBridge RunTests: 2 throws -> 0, NoGrenades with
  no ink spent, refill on a new life, nothing counted with the limit off).

## Rollback
- Range: `Throw.Speed = 54`, `ArcMaxBeads = 44`, `Bots` 20 / 56 (and the four specs' old numbers in code/before).
- Limit: `PerLife = nil` turns it off everywhere (no attribute, no gating, no notice).

## Verification (2026-10-10)
- Full Edit suite: 4365 passed / 8 failed / 93 skipped. None of the failures are in grenade code: 6 were the Settings
  session's in-progress specs (fixed by it right after), TestingMap validation was already failing, and
  LobbySpawnShine is a timing flake (passes alone). Hud 224/0, Bots 114/0, Bombs 23/0 (+2 live skipped).
- Playtest (CTF bot round on TestingMap, deployed): both throws drew the aim arc and the server counted 2 -> 1 -> 0
  (the client predicted each at once). With 0 left, holding aim gave no arc and no throw. A real G press fired
  GrenadeRefused once, and the live HUD showed "OUT OF GRENADES" with the key greyed (live_out_of_grenades.jpg).
  After a splat + respawn: GrenadesLeft 2 again, the arc is back, the key is no longer grey. One bot had already hit 0.
- Live specs via the Server DevBridge `RunTests { Filter = "Bombs/Integration" }`: 12 passed (BombLive + the new
  GrenadeLimitLive).
- Not checked live: the touch BOMB look on a real touch device (covered by Hud/GrenadeNotice.spec on a TouchView).
- The playtests wrote to the Studio test profile (DataStore InkwaveProfiles_Studio) only.
