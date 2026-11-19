# Crate opening VFX v2: the game's ink (2026-10-12)

**Request (user):** "Look at the current crate opening VFX, and see if you can redesign the opening VFX to make it look
even better. Look at all the VFX in the WIP place to find the best design to build it."

## What was there

The crate shows (`Client.Crates.CrateShow` for the three Default crates, `Styles.Koi` for the Koi Crate) drew their
effects with hand-made pieces from `CrateFx`:
- flat neon rings on the floor (landing, thumps, open);
- one generic ParticleEmitter burst for the landing and the open globs;
- a straight neon ribbon (beam) up from the open crate;
- sparkle and confetti emitters (Legendary / Mythic);
- extra Mythic rings and a pink ribbon.

None of it used the ink look the rest of the game has had since the VFX audit (2026-10-09). It was the last place in
WIP still drawing ink with plain neon parts.

## Which VFX in WIP the redesign takes from

Every VFX module in WIP was read to find the best fit. Each crate moment now uses the effect built for the closest
game moment:

| Crate moment | Taken from | Ink API |
|---|---|---|
| Marker while the crate comes in | Super Jump landing marker (ink column + rising teardrops + swirl ripples) | `Field "JumpMarker"`, `Spray "JumpRipple"` |
| Fall | Super Jump flight (carrier ink trail, teardrops, goo drips) | `Carry "SuperJump"`, `Spray "JumpTrail"`, `Drip "JumpGoo"` |
| Landing | Super Jump landing (pack splat, glob ring, swirl ripple) | `Splat`, `Ring`, `Spray "JumpRipple"` |
| Each thump of the charge | Squid dive ripple (pale swirl ring) in the tier the seam shows, teardrops from thump 2, a glint on the last thump for Epic+ | `Spray "DiveRipple" / "Drops" / "Glint"` |
| Koi latch unlock | Muzzle sparks + glint, gold | `Spray "Sparks" / "Glint"` |
| Open | Death goo burst turned into an upward fountain, two inks (rarity + the crate's); the pack's body burst; ink globs | new `GooBursts.CrateOpen`, `Splat(..., body)`, `Globs` |
| Hold, Rare and Epic | The landing-marker column re-tuned as a slim, faint rarity geyser (30 studs) behind the card | new `Fields.CrateGeyser` |
| Hold, Legendary+ | Tall geyser (60 studs, seen across the lobby), glob ring on the floor, two goo fireworks high above (rarity + the crate's ink), rising specks | new `Fields.CrateGeyserBig`, new `GooBursts.CrateFirework`, `Ring`, `Spray "Shimmer"` |
| Gun reaches the opener | Glint + swirl ripple at the opener | `Spray "Glint" / "JumpRipple"` |
| Melt / Koi sink | Squid dive into ink (globs falling into the floor, swirl ring, bubbles); Koi adds two widening ripples | `Globs(..., land)`, `Spray "DiveRipple" / "Bubbles" / "JumpRipple"` |

All colours go in raw: ShotVfx draws them in the measured paint look, so the crate ink matches the floor paint like
every other ink effect.

**Kept as they were:** the crates and their animations, the seam glow, the gun, the reveal card, the floor splats
(CrateFx decals), the camera shake, the slam / "UNBOXED" UI and the light. They aren't ink VFX.

**Crowd rule:** in a ×5+ opening, Commons and Uncommons skip the fountain and the geyser (body burst + globs only), so
the Rare+ crates stand out and the goo budget goes to them.

## Files

Work folder: `code/`. `before/` holds the live sources pulled before the change; `new/` holds what was pushed.
`apply_vfx_v2.py` regenerates `new/` from `before/` using anchors that must each match once. Re-run it after an
InkSync / Rojo overwrite.

| Script | Checksum before → after | Change |
|---|---|---|
| `Client.Crates.CrateInk` (new) | new → 3762618614 → 2861536714 (tuning) | The whole ink design: `CrateInk.crate(effects, spec)` (one crate's moments, stepped with the show's clock; a late start skips moments already past) and `CrateInk.fromRenderer(renderer)` |
| `Shared.Config.ShotVfxConfig` | 333721275 → 2422663148 → 2987612854 (tuning) | `GooBursts.CrateOpen`, `GooBursts.CrateFirework`, `Fields.CrateGeyser`, `Fields.CrateGeyserBig` |
| `Client.Crates.CrateShow` | 1337681688 → 4115001522 | `Options.Effects`. With effects (and not Lite), the ink draws and these are skipped: the white / open rings, the ribbon, the land / open globs, sparkles, confetti, the Mythic rings and ribbon |
| `Client.Crates.Styles.Koi` | 3411313269 → 4039289795 → 1528526633 (tuning: `Alt = GOLD`) | Same for the Koi show (ctx `Ink`, `OpenerPosition`): ripples, open ring, ribbon, globs, latch sparks, sparkles, confetti and sink sparkles go to the ink |
| `Client.Controllers.CrateController` | 1663585012 → 964358602 | `INK_FX = true` switch; `crateInk()` builds the effects from ProjectileRenderer (only in a running game) and passes them as `Effects` |
| `Tests.Crates.CrateInk.spec` (new) | new → 2123125839 → 960106797 | 13 tests with a recorded effects table |

Without `Effects` (Edit-mode previews, Lite LOD, `INK_FX = false`), the shows are exactly the old hand-made ones.

## Rollback

Set `local INK_FX = true` to `false` in `CrateController`. Every show then draws the old effects again. Nothing else
needs to change.

## Tuning after the first playtest

The first lobby playtest showed four problems. All are fixed, and the fixes were checked in a second playtest:

| Seen | Fix |
|---|---|
| The geyser's bright core ran right through the reveal card's text ("Ink AK \| Koi Pond" lost "Koi") | Geyser beams slimmer and much fainter (`CrateGeyser` 2.4 / 1.3 / 0.45 wide, `CrateGeyserBig` 3.2 / 1.7 / 0.55; core 0.5 transparent). It now reads as a light shaft behind the card |
| The Koi chest's goo came out balloon-sized: its width is 1.9× a default crate's and every size followed it | `Tuning.EffectScale = 1.15` caps splats, goo, globs and drops; rings and areas still follow the real width |
| At the open, the fountain's strings flew straight up through the rising gun | `CrateOpen`: Cone 55 → 72, Speed 24–36 → 20–30, smaller heads / beads; `OpenGooScale` 0.8 + 0.08/tier → 0.6 + 0.06/tier (Legendary 0.9, the death burst's size) |
| White second ink: firework strings drew as flat paper shards; the Koi pearl drew baby blue (the paint look lifts pale colours toward blue) | Fireworks take the crate's ink (`alt or Accent`); Koi `Alt = GOLD` (the latch sparks' gold) |

## Verification (2026-10-12)

- **Specs:** `Crates/CrateInk` 13/0. It checks:
  - every moment's call, time and colour, from a recorded effects table;
  - a late start;
  - the crowd rule;
  - the Koi latch;
  - a broken effects table;
  - the size cap;
  - CrateShow with and without `Effects`.
- **Spec folders after the tuning:** `Crates/` 130/0, `AudioFX/` 171/0/1. `Lobby/` was 202/0 before the tuning.
- **Full suite** (before the tuning): 4872 passed, 2 failed, 92 skipped. Neither failure is crate code:
  - Maps/TidewaterPlaza "TestingMap validates" is the old map-content failure;
  - Lobby/LobbyDrips is the tween-timing flake. It passed in the `Lobby/` run just before.
- **Live lobby playtests (2 rounds, Studio, single player):**
  - **Real ×1 Legendary preview (CrateController DevBridge):**
    - the marker field during the fall;
    - 3 goo bursts (the fountain and 2 fireworks) with 200 goo pieces, nothing thinned;
    - the geyser through the hold;
    - `Fallbacks` 0.
  - **Real ×10 CosmicVault preview (4 Rare+):**
    - 9 fields at the peak;
    - goo at its MaxLive of 260, with 3 bursts thinned by the budget as designed;
    - `Fallbacks` 0.
  - **Captures** (looped client shows, saved in `screens/`):
    - `after_default_landing`: Super Jump landing in the crate's ink;
    - `after_default_open`: two-ink fountain and fireworks, gun and card visible;
    - `after_default_hold`: slim geyser behind a readable card;
    - `after_koi_open`: red + gold goo at normal size, latch glint, lid swinging;
    - `after_x5` (a real ×5 opening): Legendary / Rare / Epic geysers in their colours, Common and Uncommon kept small, the UNBOXED ×5 strip.
  - **First-pass problems:** `pass1_*`.
  - **Before:** `before_*`.
  - **Log:** 0 errors and 0 warnings in both playtests, bot `Movement.Flight` lines excluded.
- **Capture note:** a `require` from the MCP console gets its own copy of ProjectileRenderer. Nothing steps that copy, so its Fields never fade. `renderer:Start()` on that copy fixes it. The real game path wasn't affected.
- **Not seen live:**
  - the Trails at full frame rate: Studio was in the background, about 14 fps, so the goo trails drew in straight segments;
  - a second player watching;
  - phone sizes;
  - the melt / sink in real time (it was only seen in the specs);
  - Mythic, since no crate has a Mythic skin yet.
