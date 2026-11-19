# Target weapons and abilities: build plan (2026-11-14). NOT BUILT

This is a plan for the "Target weapons and abilities" section of the co-owner's code audit
(https://claude.ai/artifact/QymFTnFzm5DzCx7NKFpuvr, sections "Weapons" and "Target weapons and abilities").
On 11-13 at 03:50Z the user set this section aside ("just skip it, we'll do it later on"). This plan lets
the team pick before anything changes.

- **Nothing changed.** The WIP place (116196356143708) was only read: scripts, the model folders and the
  six new models. No lock was taken, no playtest was run, nothing was published.
- **Where the numbers come from:**
  - live WeaponConfig, SubWeaponConfig, SpecialConfig, ItemCatalog, InputConfig, SlideConfig and MeleeConfig;
  - the HUD (GameplayHUDNew), the Loadout and Weapons screen models, SpecialService and its behaviour
    interface, MovementValidator, Arsenal and SkinLook, all read on 11-13 / 11-14;
  - BalanceConfig, whose plan values have been live since 11-04 (reference/weapon_balance).
- **The Balance Editor** (artifact 2QuYUXDvoKBDHCpo9HVFWR) has no saved sheet: its db has no `sheets`
  documents. So BalanceConfig's plan values are the baseline, and every new gun is tuned against them.
- **The duel model:** the new guns were run through the same model the editor uses
  (reference/weapon_balance/model). The script and its output are in `model/` here (§4.2).

Decisions are in §6. Each one has a ★ pick. Nothing is built until the team answers.

---

## 1. Today vs the target

| Slot | Target | In the game today | Model in Studio | Work |
|---|---|---|---|---|
| Primary | Assault Rifle (AK) | Ink AK (starter) | Ivory model (WeaponModels.InkAK); no new-style model | keep, new art later |
| Primary | SMG | none | **new-style model ready** (Workspace › PBR Textured Guns › Weapons.SMG) | NEW gun |
| Primary | Shotgun | Ink Shotgun | Ivory model; **new-style model ready** (Weapons.Shotgun) | art swap |
| Primary | Sniper | Ink Sniper | Ivory model; **new-style model ready** (Weapons.Sniper) | art swap |
| Primary | Minigun | none (Gyre Splatling retired) | **new-style model ready** (Weapons.Minigun) | NEW gun + spin-up rule |
| Secondary | Pistol | Ink Pistol (starter) | Ivory model; **new-style model ready** (Weapons.Pistol) | art swap |
| Secondary | Revolver | none | none: **placeholder block** | NEW gun |
| Secondary | Shorty | none | none: **placeholder block** | NEW gun |
| Utility | Rocket Launcher | Ink RPG | Ivory model; **new-style model ready** (Weapons.Launcher) | art swap |
| Utility | Grenade Launcher | none | **built in Blender, not in Studio** (blender/grenade_launcher) | NEW gun + bounce rule; import model |
| Utility | Grenade | Ink Grenade (starter) | Ivory model; no new-style model | keep, new art later |
| Utility | Sticky Bomb | none | none: **placeholder block** | NEW throwable + stick / detonate |
| Ability | Dash, Updraft, Grapple, Speed Boost, Healing Splash, Energy Shield, Instant Reload, Scanner Pulse | none (2 specials) | – | NEW (8) |
| (not in target) | – | Ink Burst Rifle, quick melee (F), Tidal Slam, Ink Tempest, Rain Cloud (SOON) | – | decisions D1–D5 |

**Corrections to the audit page** (found while reading the place):
- **The Grenade Launcher model exists.** It was built in Blender on 11-10: `blender/grenade_launcher/export/GrenadeLauncher.fbx`, 9,582 triangles, 2.85 studs, four 1024 maps. It needs an import, not a placeholder block.
- **The six Studio models are 1.74 times their built size.** Each is one MeshPart named `default` with a
  SurfaceAppearance and no attachments.
  - Pistol 3.31 studs long, built 1.90 (the Ivory pistol is 1.90).
  - Shotgun 4.35, built 2.50.
  - Sniper 5.92, built 3.40.
  - Launcher 5.73, built 3.29 (the Ivory RPG is 3.30).
  - SMG 4.53, built 2.60.
  - Minigun 6.29, built 3.61.

  Every built length matches today's hand-held weapons, so the game's holds, inspect poses, first-person
  offsets and HUD card renders are tuned to the built sizes (D12).
- **The audit's "Unlock: Level N" column is the legacy level unlock.** Since wave H, guns are bought with
  coins (`ItemCatalog` ARSENAL prices: Burst Rifle 1,500, Shotgun 2,000, Sniper 3,000, RPG 3,500).
  Specials are owned by player level (`Arsenal.ownsSpecial`; both are level 1).
- **The ability slots already exist.**
  - HUD: `GameplayHUDNew` draws three ability cards, X (the Special), G (grenade / RPG) and Z ("Ability 2",
    hard-coded to the SOON "Rain Cloud").
  - Loadout and Weapons screens: `LoadoutModel.AbilityKeys` = Ability1 (the loadout's `Special`) plus two
    SOON placeholders, `Soon1` "Rain Cloud" and `Soon2` "Splash".
- **Rain Cloud is a placeholder only.** It has no config. The Update List's sample cards include
  "RAIN CLOUD — A new special: call down a cloud…" (UpdateLog, Update 3). The file says these cards are
  placeholder copy, but players would see that one as a promise.
- **A stale key label.** `LoadoutModel.AbilityKey` still says "Q / 4" (the 10-14 key). The Special has
  been on X since 10-16, and a ctx override usually hides the old label. Fix it during the build.

---

## 2. How a new item plugs into today's code

### 2.1 A new gun (Primary, Secondary or a gun utility like the RPG)

The weapon id is the key everywhere. A new gun needs entries in these places. Every file below is live
in WIP and was read on 11-13 / 11-14.

| Where | What to add |
|---|---|
| `Shared.Config.WeaponConfig.Weapons.<Id>` | Id, DisplayName, Archetype, Reticle, Slot, Sound, Range, FireInterval, Damage, Magazine {Size, ReloadTime, InkPerRound}, MoveSpeedFiring, Recoil, Projectile, Spread, Paint, **Zoom** (the Zoom spec requires it on every non-retired gun), and the archetype options (`Burst`, `Pellets`, `SemiAuto`, `Falloff`, `Zones`, `Blaster`, `Cooldown`). Keep the legacy `SpecialId` / `SpecialPoints` fields: the gauge and the spec still read them. |
| `Shared.Config.ItemCatalog` | a `weapon(id, name, archetype, special, unlockLevel, sortOrder)` row, an `ARSENAL` entry {Price, Starter, ShopOrder}, a `RARITY` tier (and `FALLBACK_SLOTS` for safety) |
| `Shared.Config.BalanceConfig` (+ `Paths`, `Apply`) | the gun's block of knobs, so the Balance Editor and the one balance file cover it. Regenerate Paths (`node model/export.cjs plan paths`) and add the gun to `reference/weapon_balance/model/sheet.cjs` ITEMS and `balance.cjs` GUNS |
| `Shared.Config.PassiveConfig` | three passives (tiers at 10 / 50 / 150 kills, two equipped), proposed in §4 |
| Feel / look tables (per weapon id) | `RecoilConfig`, `InspectConfig` (Preset), `CrosshairConfig` (class), `CameraConfig` (zoom look class), `ShotVfxConfig` (muzzle offset of the visible barrel), `CharacterVisualConfig` (hold points / two-hand fold), `FXController.FeedbackMap` (feedback archetype + shot sound set) |
| UI tables (per weapon id) | `LobbyController.WeaponsModel.Classes` (the class line), `LoadoutRules` (slot + order), `ShopModel` (tab), `Showroom.Character` (hold offset), `UIController.Catalog` WEAPONS (name, kill-feed pictogram; unknown ids fall back to their archetype's icon), `SplattedScreenV2` (death-screen gun picture + offset), `Showroom.Range.Kit` (TEST range) |
| Server lists | `BotConfig.Fill.Weapons` (bot primaries), `QueueConfig.FallbackWeaponIds`, `Modes.Accolades` class map; custom rooms cap weapon restrictions at `MaxWeaponRestrictions = 16` (14 weapon ids after this plan: fine, but close) |
| Model | `ReplicatedStorage.WeaponModels.<Id>`: Model, PrimaryPart `Grip` at the palm, barrel along −Z, attachment `Grip.Muzzle` (plus SupportGrip / SightLine where used); §3 |

No data migration is needed for a new gun. Inventory copies, `WeaponKills`, `SkinByGun` and passives are
all keyed by id. Loadouts already hold Primary / Secondary / Utility / Special.

**Proposed guard spec, `Weapons/LineupChecklist`:** it fails when an arsenal id is missing from any table
above. Adding a gun touches about 25 tables, and it is easy to miss one. The spec turns a missing entry
into a test failure.

### 2.2 Utilities

There are two kinds of utility today:
- **Thrown (G).** `SubWeaponConfig.Subs.<Id>`, simulated by `BombService` with `Shared.Weapons.Subs.BombSim`.
  It is paid from the ink tank (Ink Grenade: 50 ink) and followed by `SubWeaponConfig.GrenadeCooldown` (10 s).
  The cooldown is replicated as `GrenadeLockedUntil`, and the HUD's G card counts it down.
- **A gun in slot 3** (Ink RPG). A `WeaponConfig` Blaster with a `Cooldown` (8 s, BalanceConfig). G picks
  slot 3, and WeaponService writes `GrenadeLockedUntil`, so the same G card shows it.

The Grenade Launcher goes in as a slot-3 gun (D10). The Sticky Bomb goes in as a thrown sub (D11).

### 2.3 Abilities = the Special slot, with new kinds

The cheapest correct path is to make each ability a **Special item with its own Kind**:
- `SpecialConfig.Specials.<Id>` = { Id, DisplayName, Kind, Cooldown, … }.
- `ItemCatalog` `gear(id, "Special", name, sortOrder)` with an `UnlockLevel`.
- A server behaviour registered in `SpecialService` BEHAVIOURS (today `{ Slam = TidalSlam, Storm = InkTempest }`),
  using the existing `SpecialTypes.Behaviour` interface (Start / Step / Action / Cancel / StepWorld / ClearWorld).

What already works without new plumbing:

| Piece | Today, in code | For abilities |
|---|---|---|
| Loadout field | `Special` in every loadout; `Arsenal.validateSlots` checks Kind "Special" and `ownsSpecial` (level) | unchanged; no schema bump (with D6 = A) |
| Use request | `RequestUseSpecial` → SpecialService pipeline: schema, Seq, equipped, clock skew (`SpecialConfig.Framework.MaxFutureSkew` 0.25 s), match phase, `SpecialsEnabled` switch, already running, CanUseSpecial state, lock | unchanged; each ability adds its own checks in `Start` |
| Cooldown | `SpecialLockedUntil`; the spawn lock is `Lock.Seconds` = 5 s (the user's 10-07 rule); after a use, the special's own `Cooldown` (BalanceConfig, 11-04) | each ability gets its own Cooldown |
| HUD | the X card counts down from the special's own `Cooldown` (GameplayHUDNew `stepAbilities`). Its icon comes from the template attribute `Icon_<Id>`, else `IconDefault` | an icon per ability; no binder change |
| Tools a behaviour gets (`SpecialTypes.Context`) | AddModifier / RemoveModifier (`Armored`, `Invulnerable`, …), ApplyDamage, Paint, HostileTargets, IsBlocked, GrantGrace, SpeedEnvelope, FireEvent (clients + late-join replay) | enough for Shield, Heal (through `DamageService:Heal`, which exists), Scan; movement uses MovementValidator grants |
| Movement checks | `MovementValidator.GrantSlide` (speed envelope), `GrantLaunch` (rise + push + no flight check), `GrantGrace` | Dash → GrantSlide; Updraft, Grapple → GrantLaunch; Speed Boost needs a small new grant (×speed for N s) |
| Lists on the screens | `WeaponsModel.items("Abilities")` lists every non-Hidden Kind "Special" item, then the SOON pair; `LoadoutModel` card rows: EFFECT / DAMAGE / AREA / LASTS / LOCK AFTER USE / KEY; `LoadoutModel.Effects` per Kind | add an EFFECT text and rows per Kind; drop the SOON pair (D5) |

**What is new for abilities:**
- the eight behaviours (server) and their client sims;
- each ability's icon and simple effect (placeholder rule: the rule and cooldown first, the final VFX later);
- the player-facing word "SPECIAL" → "ABILITY" on the touch button and in the remaining texts;
- bot use rules.

---

## 3. Models and the placeholder rule

### 3.1 What exists

| Model | Where | Size built → in Studio | Triangles | Attachments (studs from the palm, built size) |
|---|---|---|---|---|
| Pistol | Studio (PBR folder); source `~/Downloads/pistoldone.blend` (the user's) | 1.90 → 3.31 | 7,040 | none recorded: measure in Studio (the Ivory pistol's Grip.Muzzle is a guide) |
| SMG | Studio + `blender/smg/export/SMG.fbx` | 2.60 → 4.53 | 8,426 | Muzzle (0, 0.419, −1.728), SupportGrip (0, 0.223, −1.107), SightLine (0, 0.771, −1.413) |
| Shotgun | Studio + `blender/shotgun/export` | 2.50 → 4.35 | 8,406 | Muzzle (0, 0.237, −1.961), SupportGrip (0, −0.031, −1.178), SightLine (0, 0.455, −1.689) |
| Sniper | Studio + `blender/sniper/export` | 3.40 → 5.92 | 8,254 | Muzzle (0, 0.425, −2.663), SupportGrip (0, 0.156, −1.282), SightLine (0, 0.758, 0.043) |
| Rocket Launcher | Studio ("Launcher") + `blender/launcher/export` | 3.29 → 5.73 | 10,316 | Muzzle (0, 0.444, −2.134), SupportGrip (0, −0.093, −0.928), SightLine (0, 1.153, −0.331), Backblast (0, 0.444, 1.193) |
| Minigun | Studio + `blender/minigun/export` (2048 maps; a 1024 set in `export/roblox_1024`) | 3.61 → 6.29 | 13,454 | Muzzle (0, −0.429, −3.490), SupportGrip (0, 0.215, −1.492), SightLine (0, 0.011, −1.057) |
| Grenade Launcher | **Blender only**: `blender/grenade_launcher/export` | 2.85 (not imported) | 9,582 | Muzzle (0, 0.244, −2.191), SupportGrip (0, −0.187, −1.442), SightLine (0, 0.880, −1.036) |
| Ink AK, Burst Rifle, Grenade | Ivory models in `ReplicatedStorage.WeaponModels` | 2.70 / 2.50 / 0.94 | – | Grip.Muzzle |
| Revolver, Shorty, Sticky Bomb | nothing | – | – | **placeholder blocks** |

The attachment numbers come from each export's `manifest.json` (`attachments_studs`; pivot "palm on the
grip", 3.5 studs per metre, barrel along −Z). That is the game's WeaponModels convention, so the Grip /
Muzzle / SupportGrip / SightLine points can be placed exactly, not by eye.

### 3.2 Placeholder blocks (the audit's rule, made concrete)

Each placeholder is a Model under `ReplicatedStorage.WeaponModels.<Id>`:
- `Grip`: an invisible, non-colliding 0.2-stud Part at the palm. It is the PrimaryPart.
- `Body`: one flat-coloured Part named after the weapon (Material SmoothPlastic, a loud placeholder colour,
  such as magenta #FF2BD6, so nobody mistakes it for final art). The barrel runs along −Z.
- Attachments `Grip.Muzzle`, `Grip.SupportGrip` and `Grip.SightLine`, at the same kind of points as a
  real model.

| Placeholder | Body size (w × h × l, studs) | Muzzle |
|---|---|---|
| InkRevolver | 0.35 × 0.9 × 2.1 | (0, 0.30, −1.75) |
| InkShorty | 0.40 × 0.75 × 1.9 | (0, 0.20, −1.55) |
| InkStickyBomb (thrown; `Visual.Model`) | a 0.9-stud puck (Cylinder 0.35 × 0.9 × 0.9) | n/a |

Swap later: replace the Model under the **same name** with the same points.
- 45 scripts name `WeaponModels`. That includes the live screens and the parked rollback versions
  (EquipViewV1–V5, InventoryScreenV1/V2/Min/Pages, Showroom, WeaponPreview, Puppet, ViewGun, FpsViewModel,
  WeaponIcon, Cards, SplattedScreenV2, BombVisuals…).
- The ones that draw guns find the folder `ReplicatedStorage.WeaponModels`, either directly or through the
  `LobbyController.WeaponModels` helper, and take the child named after the weapon id.
- So the folder plus the id already is the "one place". A same-name swap needs no script change, and
  refactoring 45 scripts into a new lookup module isn't worth the risk.
- The guard spec (§2.1) also checks that every arsenal id has a model with `Grip` and `Grip.Muzzle`.

### 3.3 Wiring a new-style model (per gun)

1. Move the MeshPart out of `Workspace.PBR Textured Guns`. Today it sits in the world in every match and
   is sent to every player. Put it in a staging folder in ServerStorage until it goes live.
2. Scale it back to the built size (D12): ÷1.74, which equals today's gun lengths.
3. Rename it `Body`. Add `Grip` (PrimaryPart at the manifest's palm pivot) and the manifest's attachments.
   Set Anchored = false and CanCollide = false, like the Ivory models.
4. For a gun that is already in the game (Pistol, Shotgun, Sniper, RPG): keep the Ivory model as
   `WeaponModels.<Id>_Ivory` for the skin fallback (D14). Then put the new Model in as `WeaponModels.<Id>`.
5. Re-tune that gun's feel / look tables: `ShotVfxConfig` muzzle (the muzzle shot rides the visible
   barrel), `CharacterVisualConfig` hold points, `InspectConfig`, the first-person view offsets, and the
   HUD card pose (`GunSquare` / `GunHeld` attributes).
6. Use 1024 maps in game (the minigun has a 1024 set ready). Check that the texture size holds in Studio.

### 3.4 Skins on new-style models

Today a skin look (`ReplicatedStorage.WeaponSkins.<SkinId>`) recolours the two halves of an Ivory gun.
It holds one Configuration per part ("Ivory", "Dark") with Color / Material / TextureID, plus optional
`Decor` parts posed from the Grip. A new-style gun is one textured MeshPart, so those looks draw nothing
on it.

These skins are affected when their guns change models:

| Gun | Skins | Includes |
|---|---|---|
| Pistol | 10 | the **Koi** skin, sold in the KOI SKIN BUNDLE (real product id since 11-13) |
| Shotgun | 8 | |
| Sniper | 8 | |
| RPG | 4 | |

That is 30 skins in all. AK (13) and Burst Rifle (7) are untouched until those guns get new models.

`SkinLook` can already clone a `SurfaceAppearance` onto a part by name. So a new-model skin is a
Configuration named `Body` holding a SurfaceAppearance whose ColorMap was re-baked in Blender with the
skin's two colours. The kit's colour map is flat colours × shading, so a palette swap is a re-bake, not
repainting. That takes one upload per skin (plus roughness / metalness only for material skins such as
Chrome), and each `Decor` set must be re-posed. D14 covers the order.

---

## 4. Per item: stats, keys, server checks, specs

**Baseline:** BalanceConfig plan values (live since 11-04): 200 HP, head ×1.75, limb ×0.8, switch 0.3 s,
auto reload 0.2 s, top-up 0.5 s.

**Yardstick (as in the balance plan):** the AK at 34 damage every 0.1 s, six body hits = 0.50 s.

Every number below is a ★ proposal, and every one becomes a BalanceConfig knob the user can change.

### 4.1 Guns: proposed numbers

| | Ink SMG | Ink Minigun | Ink Revolver | Ink Shorty |
|---|---|---|---|---|
| Id / slot | `InkSMG` / Primary | `InkMinigun` / Primary | `InkRevolver` / Secondary | `InkShorty` / Secondary |
| Archetype | Shooter + `Falloff` | Shooter + **new `SpinUp`** (D9) | Shooter + `SemiAuto` | Shooter + `Pellets` + `Falloff` |
| Damage (body / head / limb) | 29 / 51 / 23 | 19 / 33 / 15 | 70 / 123 / 56 | 18 / 22 / 14 per pellet × 6 (head ×1.2, as the shotgun) |
| Fire interval | 0.067 s (~900 a minute) | 0.055 s (~1,090 a minute) after a **0.45 s spin-up** | 0.42 s (one shot per click) | 0.45 s |
| Falloff | full to 18 studs, ×0.6 at 44 | – | – | full to 7, ×0.3 at 20 |
| Magazine / reload / ink per round | 32 / 1.5 s / 0.8 (26 ink) | 100 / 3.4 s / 0.4 (40 ink) | 6 / 2.0 s / 3 (18 ink) | 2 / 1.7 s / 6 (12 ink) |
| Range / round speed | 44 / 150 | 60 / 170 | 72 / 220 | 20 / 160 (pellets fade by ~28) |
| Spread ground / air, first shot, bloom per shot, recovery | 6.5° / 10°, 0.5, 0.22, 0.25 s | 4.5° / 9°, 0.7, 0.08, 0.5 s | 1.0° / 4°, 0.3, 0.9, 0.45 s | 1° / 3° pattern aim, cone 9° |
| Move while firing | 21 (AK 18.4) | 11, also while spinning | 19 | 21.6 |
| Zoom {FovKick, Boom, SpreadScale, InTime, MoveSpeed} | −14, −6, 0.55, 0.15, 17 | −12, −5, 0.6, 0.3, 9 (zoom keeps the barrels spinning) | −18, −7, 0.4, 0.18, 15 | −8, −4, 0.6 (pellets 0.8), 0.12, 18 |
| Passives (I / II / III) | Quick Mag (reload ×0.85), Steady Grip (spread ×0.75), Extended Mag (+8) | Fast Spin (spin-up ×0.7), Belt Feed (+25), Steady Barrels (spread ×0.8) | Speed Loader (reload ×0.75), Hair Trigger (interval ×0.9), Long Barrel (range +8) | Choke (cone ×0.85), Quick Shells (reload ×0.85), Slug Reach (falloff +3) |
| Price / tier (D15) | 1,200 / Uncommon | 4,000 / Legendary | 1,800 / Uncommon | 1,500 / Uncommon |
| Model | new-style SMG | new-style Minigun (barrels fused: no spin animation) | placeholder block | placeholder block |

**Utilities:**
- **Ink Grenade:** numbers unchanged (50 ink, 10 s cooldown, throw 72, fuse 0.95 s, 140 → 40 over 12 studs).
- **Ink RPG:** numbers unchanged (140 direct + blast 80 → 25 over 10 studs, 8 s cooldown); its model
  becomes the new Launcher.

| | Ink Grenade Launcher (D10) | Ink Sticky Bomb (D11) |
|---|---|---|
| Id / kind | `InkGrenadeLauncher` / gun in slot 3 (like the RPG) | `InkStickyBomb` / thrown sub (G) |
| How it works | Blaster + gravity + **new bounce**: a shell arcs (speed 95, gravity 96), bounces like the grenade (restitution 1.35, floor damping 0.45) and bursts 0.6 s after its first floor contact, or at once on a body hit | thrown like the grenade (speed 64). Sticks to the first surface it touches (players: no, in v1). Arms 0.5 s after sticking. A second G (pad B, touch BOMB) bursts it; it bursts by itself 8 s after sticking. One out per player |
| Blast | radius 8, full damage within 1.5 studs, 75 → 20 (the grenade's k² curve); a direct hit adds 45 | radius 10, full within 2, 150 → 35 |
| What it takes to splat | two direct hits (≈ 2 × 102); or three shells within ~3 studs (≈ 157) plus one gun hit | a stuck bomb within 2 studs deals 150: plus any hit |
| Limits | 3-shell drum, 0.55 s between shells, reload 2.4 s (12 ink a shell), **8 s cooldown once the drum is spent** (new per-drum cooldown) | 50 ink a throw; the 10 s G cooldown starts at the throw. The detonation press never waits for the cooldown |
| Passives | Hot Drum (cooldown ×0.85), Bouncy Shells (+1 bounce before the fuse), Big Splash (radius ×1.1) | Quick Arm (arm ×0.6), Long Throw (speed ×1.12), Big Splash (radius ×1.1) |
| Price / tier | 3,000 / Epic | 2,000 / Rare |
| Model | the Blender grenade launcher (import) | placeholder puck |

### 4.2 What the duel model says (aim error 0.75°, zoomed, chest aim)

Median time to splat, in seconds. The model is `reference/weapon_balance/model/balance.cjs` with the new
guns added by `model/lineup.cjs`. Full tables for 0°, 0.75° and 1.5° aim error are in `model/run_w*.txt`.

| Gun | 5 | 10 | 15 | 20 | 25 | 30 | 40 | 50 | 60 | 70 | 80 | 100 | 120 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| AK | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 | 0.50 | 0.60 | 0.60 | 0.80 | 1.60 | – |
| Burst Rifle | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.58 | 0.95 | 1.83 |
| Shotgun | 0.45 | 0.45 | 0.45 | 0.45 | 0.45 | 0.90 | 1.80 | – | – | – | – | – | – |
| **SMG** | **0.40** | **0.40** | **0.40** | 0.47 | 0.47 | 0.54 | 0.74 | 0.94 | 1.14 | 1.61 | 4.65 | – | – |
| **Minigun (spun)** | 0.55 | 0.55 | 0.55 | 0.55 | 0.55 | 0.55 | 0.55 | 0.55 | 0.61 | 0.72 | 0.88 | 2.14 | – |
| Sniper | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 | 1.65 |
| Pistol | 0.75 | 0.75 | 0.75 | 0.75 | 0.75 | 0.75 | 0.75 | 0.75 | 0.75 | 0.75 | 0.90 | 4.45 | – |
| **Revolver** | 0.84 | 0.84 | 0.84 | 0.84 | 0.84 | 0.84 | 0.84 | 0.84 | 0.84 | 0.84 | 1.26 | 1.26 | 2.10 |
| **Shorty** | 0.45 | 2.35 | 2.80 | – | – | – | – | – | – | – | – | – | – |

**Winner by distance (zoomed):** 5–15 SMG · 20–25 Shotgun · 30–50 AK · 60–100 Burst Rifle · 120 Sniper.
Every primary owns a band; with perfect aim the AK takes 60 and the Burst Rifle 70–120.

**Per gun:**
- **SMG:** fastest inside 15 studs. It falls behind the AK past 25.
- **Shotgun:** still wins point-blank headshots (one pump splats) and the 20–25 band.
- **Minigun:** never the fastest. Its job is the belt: 9.5 splats per 100-round belt, where the AK's
  30-round magazine gives 5.1. Its hip fire is the steadiest at 30 studs, at walking speed 11. From a cold
  start, add the 0.45 s spin-up.
- **Revolver:** two headshots in 0.42 s; 0.84 s with body shots, out to 70 studs.
- **Shorty:** a point-blank finisher. It splats with both shells inside about 7 studs; past 10 it needs a reload.

**Without the Burst Rifle,** the AK takes 60–100 studs and nothing else lives there (D1).

The model leaves out movement, strafing, latency, aim assist and the spin-up, as the balance plan's
model always has. B5-style playtests must confirm the numbers.

### 4.3 Abilities: proposed numbers

All abilities keep the 5 s spawn lock. Each has its own Cooldown (BalanceConfig `Specials.<Id>.Cooldown`).
In v1 all of them need kid form, the same CanUseSpecial rule the specials use.

| Ability (Id, Kind) | Type | Effect (v1) | Cooldown | Unlock (D7) | Tier | Server side | Simple first effect |
|---|---|---|---|---|---|---|---|
| Dash (`Dash`, "Dash") | Movement | 16 studs in 0.2 s along the move input (forward with none); on the ground or one in the air | 6 s | level 1 (starter, D8) | Common | Start checks state + ground / air-dash flag → `GrantSlide(85, 0.2 + window + 0.3)`; client moves (MovementController, like the slide) | the slide's speed-line burst + ink kick |
| Updraft (`Updraft`, "Updraft") | Movement | straight up to ~24 studs, 0.25 s hang at the top, keeps 30 % of the horizontal speed | 10 s | level 6 | Uncommon | `GrantLaunch(rise, push, ~1.4 s)`; **reuses Tidal Slam's Rise / Hang** (TidalSlamSim) without the fall and blast | the jump-pad launch splash |
| Grapple (`Grapple`, "Grapple") | Movement | hook a surface on the crosshair up to 60 studs; reel in at 90 studs/s for at most 0.9 s; a jump lets go | 12 s | level 10 | Epic | the **server ray** decides the hook point (range, line of sight, not a player, inside the map) → `GrantLaunch(90, 90, reel + 0.3)`; refused points refund the use | a straight Beam rope |
| Speed Boost (`SpeedBoost`, "Boost") | Movement | +30 % run and swim speed for 4 s | 14 s | level 1 | Common | **new `GrantBoost(multiplier, seconds)`** in MovementValidator (GrantSlide only raises a flat speed) | speed lines + an ink trail at the feet |
| Healing Splash (`HealingSplash`, "Heal") | Support | +70 HP to you and to teammates within 10 studs that you can see; no overheal | 18 s | level 4 | Rare | `DamageService:Heal` for each target; LOS through `ctx.IsBlocked` | a team-ink ring splash + a short HP-bar pulse |
| Energy Shield (`EnergyShield`, "Shield") | Defense | damage taken ×0.35 for 2.5 s; you can still shoot | 16 s | level 8 | Rare | `ctx.AddModifier(id, "Armored", 2.5, 0.35)` (the modifier the Slam uses) | the FFA spawn force-field bubble, tinted |
| Instant Reload (`InstantReload`, "Reload") | Combat | the gun in hand refills at once (it still pays the reload's ink; a low tank refills partly, as a reload does). The RPG / launcher cooldown is untouched | 12 s | level 2 | Uncommon | Arsenal finishes the held slot's reload on the server; `ArsenalPredictor` mirrors it | the HUD card's reload-fill pop |
| Scanner Pulse (`ScannerPulse`, "Scan") | Tactical | enemies within 40 studs of you at the press are outlined through walls for your team for 3 s, and shown on the minimap | 20 s | level 12 | Epic | the server picks the targets and writes `RevealedUntil` / `RevealedByTeam` on their records; clients of that team draw the outline (TeamOutline) and pins | an expanding ring |

Ability passives: none in v1.

### 4.4 Server checks and specs per item

| Item | Server checks (beyond today's pipeline) | Specs |
|---|---|---|
| SMG | falloff applied server-side by distance flown (as the shotgun's) | Weapons/ShooterVariants (+SMG falloff), Weapons/WeaponConfig + Data/ItemCatalog (arsenal 7 → 13 with all six new items), Data/ItemRarity, Weapons/Zoom (automatic), Combat/Arsenal (TTK), Lobby/WeaponsModel + WeaponsFinalModel + LoadoutModel lists |
| Minigun | **spin clock on the server**: `BeginPrimary` starts it; shots earlier than SpinUp − 0.05 s are refused (as the sniper's charge clock is checked); zoom keeps it spun (`ZoomSince`); the 0.25 s future-time clamp applies | new Weapons/SpinUp (client rule = server rule, refusal, zoom spin, release keep 0.3 s), ShooterVariants, Integration/ArsenalLive |
| Revolver | SemiAuto press tracking (`Framework.SemiAuto`, as the pistol); bots' `SemiAutoClick` | ShooterVariants (+one shot per press), Bots/Combat |
| Shorty | pellet count + cone come from the server's seeded spread, never from the client | ShooterVariants (+6 pellets, falloff), Damage/HitZoneFeedback |
| Grenade Launcher | **bounce simulated by the server** (ProjectileService; BombSim's bounce maths shared), fuse after the first floor contact, a direct body hit bursts it, per-drum cooldown in Arsenal (`GrenadeLockedUntil` for the HUD) | new Weapons/Archetypes/BlasterBounce, Combat/Arsenal (+drum cooldown), Hud/GameplayHUDNew (G card total), Bots/UtilityAI |
| Sticky Bomb | the stick point comes from the server's own BombSim contact (the client never names it); **one new c2s action**: `RequestThrowBomb` gets `Action = "Detonate"` (owner, armed ≥ 0.5 s, the bomb exists), or a new `RequestDetonateBomb` owned by BombService. Either way: RequestSchemas validator, RemoteFuzz TEMPLATES entry, UIKit/Contracts count, and NoClientDamage (no result words in the name) | new Bombs/StickyBomb (stick, arm, detonate, auto-burst, one per owner), Bombs/ThrowAndBlast, QA/RemoteFuzz, Damage/NoClientDamage, Hud (G card states) |
| Dash, Updraft, Speed Boost | movement grants sized from the config; a use while launching / sliding / in squid form is refused (`CannotUse`) | new Specials/Abilities/Movement (grant sizes, refusals), Movement/Validator (+GrantBoost) |
| Grapple | server ray: hit point ≤ 60 studs, LOS from the chest, not a character, inside the map bounds; reel ends on arrival, timeout or jump; a `Cancel` on death | Specials/Abilities/Grapple (bad points refused + refunded) |
| Healing Splash | teammates only (TeamService), alive, LOS, ≤ 10 studs; never over max HP | Specials/Abilities/Heal |
| Energy Shield | the Armored value is replaced by the latest add (CombatantStore rule): with the Slam retired, nothing else sets it | Specials/Abilities/Shield (×0.35 for 2.5 s, cleared on death) |
| Instant Reload | the server's magazine is the truth; it pays ink like a reload; refused on a full magazine (no refund trick) | Specials/Abilities/Reload, Combat/Arsenal |
| Scanner Pulse | the server picks the targets once at the press; reveals go to one team only | Specials/Abilities/Scan, Hud (outline + pins) |
| Every ability | the existing pipeline (Seq, clock skew, phase, SpecialsEnabled, lock) | Specials/SpecialTimelines + SpecialLive (Play), Weapons/BalanceConfig (new knobs), Lobby/WeaponsModel (Abilities tab = 8 + retired hidden), Data/EquipLoadout (retired-special repair) |

---

## 5. Keys and slots (★ layout)

| Action | PC | Gamepad | Touch | Change |
|---|---|---|---|---|
| Pick Primary / Secondary / slot-3 gun | 1 / 2 / 3, mouse wheel | D-pad ← ↑ →, RB cycles | slot cards | none |
| Fire | LMB | RT | FIRE | none |
| Zoom (and keep the minigun spinning) | hold RMB | L3 toggles | ZOOM | the minigun spin rides on it |
| Reload | R | X | RELOAD | none |
| Throw the utility / pick the slot-3 gun / **detonate a Sticky Bomb** | G | B | BOMB | detonation is new |
| **Ability** | X | Y | ABILITY (was SPECIAL) | same key, new name |
| Quick melee | F | R3 | MELEE | none (D2) |
| Slide | C / Left Ctrl | LB | SLIDE | none |
| Inspect / emote | V / B | D-pad ↓ tap / hold | INSPECT / EMOTE | none |
| Z | unbound | – | – | the "Ability 2 SOON" card hides (D5, D6) |

**What a loadout holds:** Primary + Secondary + Utility + **Ability**. The Utility is either a gun (RPG,
Grenade Launcher) held in slot 3, or a throwable (Grenade, Sticky Bomb) thrown with G. The loadout data
keeps its four fields (the 4th is still called `Special`), so stored loadouts stay valid.

**Starters (new profiles):** Ink AK, Ink Pistol, Ink Grenade and **Dash**. Dash replaces Tidal Slam if D3
retires it (D8).

---

## 6. Decisions

### 6.1 The five the audit says the team owes

**D1 Ink Burst Rifle**
- ★ **A. Stay, as a sixth primary.**
  - It owns 60–100 studs, which nothing in the target list covers. The AK alone would take that band.
  - It is balanced (11-04 D1: 36 damage).
  - 7 crate skins and 1,500-coin purchases depend on it.
  - A new-style model joins the modelling queue.
- B. Retire. Hide it like the old INKWAVE guns, keep owners' copies, and refund 1,500 coins or leave them.
  Its 7 crate skins become unwearable.
- C. Change it into a mode of the AK, such as a burst toggle. That is new code and loses a shop item.

**D2 The melee hit (F)**
- ★ **A. Stay as it is.** It stays a move, not a slot: 70 damage, 2.6 studs, 0.9 s cooldown, 0.25 s
  wind-up. This is the user's 10-14 pick (GameplayNew D7 ★ A).
- B. Retire it. That reverses the 10-14 pick.
- C. Make it a slot weapon (a knife slot with melee skins). That is a new system, so it would be a plan
  of its own.

**D3 Tidal Slam**
- ★ **C. Change.** Its leap code (TidalSlamSim Rise / Hang, already server-driven and tested) becomes
  Updraft. The slam itself retires from loadouts behind a switch: it joins ItemCatalog `HIDDEN`, and
  `Arsenal.validateSlots` learns to refuse hidden specials. Saved loadouts that hold it are repaired to
  the starter ability.
  - Why: it is the only ability that kills, and a free splat every 20 s inside 8 studs would out-pick
    utility abilities.
  - It is also close to a Splatoon special (the IP plan advises distance).
  - Its code stays for Gun Game, the specs and a rollback.
- A. Keep it as a ninth ability on X.
- B. Retire it with no reuse.

**D4 Ink Tempest**
- ★ **B. Retire it from loadouts behind the same switch**, code kept. Its throw-and-zone code
  (InkTempestSim) stays available, for example for a later healing-zone version of Healing Splash.
  - Why: the same reasons as the slam. It is a damage zone among utility abilities, and it is close to
    Splatoon's Ink Storm.
- A. Keep it as a tenth ability on X.

**D5 Rain Cloud (SOON)**
- ★ **B. Retire the placeholder.** Remove:
  - the `Soon1` "Rain Cloud" and `Soon2` "Splash" entries (WeaponsModel / LoadoutModel / LoadoutStage /
    EquipView);
  - the HUD's Z card (hidden);
  - the sample Update List card "RAIN CLOUD", replaced before any publish.

  Why: the eight abilities fill the ability list, and a third rain cloud would sit next to Ink Tempest.
- A. Build it as a ninth ability.

### 6.2 Build decisions

**D6 How many abilities a loadout carries**
- ★ **A. One, on X.** It uses the existing `Special` field and the X card: no schema bump, no new key.
  The Z card hides. This reverses the 10-16 GameplayHUDNew D8 placeholder ("Z = Ability 2, SOON"); the
  template keeps the Z card, hidden, to bring it back.
- B. Two, on X and Z. That needs a schema bump (an `Ability2` field), RequestSchemas and Contracts updates,
  a pad button (none is free, so it would share LB or Y as a long press) and a touch button.

**D7 How abilities unlock**
- ★ **A. By player level** (the specials' rule, already checked server-side):
  - Dash and Speed Boost at level 1;
  - Instant Reload at 2;
  - Healing Splash at 4;
  - Updraft at 6;
  - Energy Shield at 8;
  - Grapple at 10;
  - Scanner Pulse at 12.
- B. Bought with coins on the Weapons screen. Abilities would need Arsenal entries; today `ArsenalInfo.Slot`
  allows only Primary / Secondary / Utility.

**D8 The starter ability**
- ★ **A. Dash.**
- B. Speed Boost.

**D9 Minigun firing**
- ★ **A. Shooter + a new `SpinUp` rule.** Hold fire: 0.45 s of spin, then it fires while held. RMB keeps
  it spun without firing. A 0.3 s grace after release. The server checks the spin clock.
- B. Revive the retired Splatling archetype. It is built and tested, but it charges and then fires a fixed
  stream on release. That doesn't feel like a minigun, and it is Splatoon's Splatling mechanic.

**D10 Grenade Launcher**
- ★ **A. A slot-3 gun like the RPG:** Blaster + gravity + bounce, a 3-shell drum, an 8 s cooldown once
  the drum is spent.
- B. A G-thrown sub that launches farther. Simpler, but it is not a launcher in the hand.

**D11 Sticky Bomb**
- ★ **A. Thrown with G.** It sticks to surfaces only, a second G bursts it after a 0.5 s arm, and it
  bursts by itself 8 s after sticking.
- B. It also sticks to players. Stronger, and attaching to a moving character needs more network work.
- C. A fuse only, with no remote burst.

**D12 New-style model size**
- ★ **A. Scale the six Studio models back to their built sizes** (÷1.74, equal to today's weapon lengths)
  when wiring them in. This undoes the 11-12 import's 1.74× scale; the audit itself says to confirm it.
- B. Keep 1.74×. Every hold, inspect, first-person and HUD card pose would need retuning.

**D13 Guns with Ivory art and no new-style model (AK, Burst Rifle, Grenade)**
- ★ **A. Keep the Ivory models until each new-style model is built.** They are wired, posed and skinned,
  and 20 AK / Burst skins draw on them. Placeholder blocks only where no model exists (Revolver, Shorty,
  Sticky Bomb). The audit page's line (AK and Grenade on blocks) differs: its reason is IP, because the
  Ivory licence is undocumented. The fix for that is new models, not blocks.
- B. Placeholder blocks now. Ugly in every match, and 20 skins' looks break.

**D14 Skins when a gun gets its new model**
- ★ **A. Each skin look names the model it was made for.** While a player wears a skin not yet re-made,
  that gun keeps drawing its Ivory model (`<Id>_Ivory`). Re-make skins in batches (palette-swapped colour
  maps baked by the Blender kit), starting with the Koi Pistol (a paid bundle). The default look shows the
  new model straight away.
- B. Swap a gun only after all its skins are re-made (30 skins: Pistol 10, Shotgun 8, Sniper 8, RPG 4).
- C. Swap now; old skins show the default look until re-made. Paid looks would vanish.

**D15 Prices and tiers** (`ItemRarity` price tiers)
- ★ **A.**

  | Item | Price (coins) | Tier |
  |---|---|---|
  | SMG | 1,200 | Uncommon |
  | Shorty | 1,500 | Uncommon |
  | Revolver | 1,800 | Uncommon |
  | Sticky Bomb | 2,000 | Rare |
  | Grenade Launcher | 3,000 | Epic |
  | Minigun | 4,000 | Legendary |

  Ability tiers (looks only):

  | Tier | Abilities |
  |---|---|
  | Common | Dash, Speed Boost |
  | Uncommon | Instant Reload, Updraft |
  | Rare | Healing Splash, Energy Shield |
  | Epic | Grapple, Scanner Pulse |

- B. Everything free for the first playtest weeks.

**D16 Bots**
- ★ **A.** Bots also pick the SMG and the Minigun (`BotConfig.Fill.Weapons`) and keep Pistol + Grenade.
  Each bot rolls one of five abilities and uses it by simple rules:
  - Dash when hit;
  - Speed Boost when far from the fight;
  - Healing Splash below 50 % HP;
  - Energy Shield when hit hard;
  - Instant Reload with a low magazine in a fight.

  Updraft, Grapple and Scanner Pulse come later (they need navigation rules).
- B. Keep today's bot kit. It conflicts with retiring the Slam and the Tempest.

**D17 Names**
- ★ **A. House style "Ink …" for guns:**
  - Ink SMG, Ink Minigun, Ink Revolver;
  - Ink Shorty, Ink Grenade Launcher, Ink Sticky Bomb.

  Plain names for abilities. Ids `InkAK` / `InkRPG` and their display names stay, so no data migration.
  The class line already says "Assault Rifle" / "Launcher".
- B. Rename the display names to "Ink Assault Rifle" / "Ink Rocket Launcher".

### 6.3 Owner picks: kept and reversed (checked against the project notes)

**Kept:**
- the 5 s spawn lock (10-07);
- each special's own cooldown, now each ability's (11-04);
- unlimited grenades paid with ink, 50 ink (10-10);
- the 10 s grenade cooldown (10-16 D10);
- RMB zoom and G grenade (10-07);
- F melee and C slide (10-14);
- X for the special / ability (10-16 D8);
- straight shots (10-12);
- the refill rule (10-12);
- passives, two per weapon (10-13);
- BalanceConfig as the one balance file (11-04);
- the Final HUD's removed ability-ready banner stays off (10-22, "just remove it").

**Reversed if the ★ picks are taken.** Each one is stated plainly and sits behind a switch:
- **D3 / D4:** Tidal Slam and Ink Tempest leave loadouts. The switch is ItemCatalog `HIDDEN` (remove them
  from it to bring them back). Their 20 s / 16 s cooldowns stay in BalanceConfig.
- **D5 / D6:** the SOON "Rain Cloud" / "Splash" placeholders and the HUD's Z card go. The template keeps Z,
  hidden.
- **D12:** the models' 1.74× import scale is undone.
- **D13:** this differs from the audit page's placeholder line for the AK and the Grenade. That line is the
  co-owner's plan, not a user pick.

---

## 7. Build order (when the team says build)

Studio is shared: take the lock queue, check checksums before every push, run specs in `task.spawn`, and
never publish.

| Phase | What | Size | Rollback switch |
|---|---|---|---|
| P0 | Answers to D1–D17. The guard spec `Weapons/LineupChecklist`. Import and scale the models into a ServerStorage staging folder (none live yet); clear `Workspace.PBR Textured Guns` once staged | S | nothing live |
| P1 | **SMG, Revolver, Shorty:** config-only guns on today's Shooter options. SMG on its new model, the other two on placeholder blocks. All the tables in §2.1, passives, BalanceConfig knobs + Paths + the editor's sheet. Specs | M | add the id to `HIDDEN` |
| P2 | **Minigun:** the `SpinUp` rule (ShooterRules client + server clock + bots + a spin sound / crosshair cue) on its new model | M | `HIDDEN` |
| P3 | **Grenade Launcher** (Blaster bounce, per-drum cooldown, import) and **Sticky Bomb** (stick, arm, detonate action, HUD G states, placeholder puck) | L | `HIDDEN`; the sub's entry |
| P4 | **Abilities, wave A:** the ability layer (SPECIAL → ABILITY words, EFFECT rows per Kind, icons, the starter ability, the loadout repair) + Dash, Speed Boost (`GrantBoost`), Instant Reload, Energy Shield; bot rules | L | each ability's `HIDDEN` entry; a SpecialConfig `Abilities` switch |
| P5 | **Abilities, wave B:** Healing Splash, Scanner Pulse (team-only reveal) | M | `HIDDEN` |
| P6 | **Abilities, wave C:** Updraft (the Slam's rise code), Grapple (hook, reel, server ray, rope) | L | `HIDDEN` |
| P7 | **Retirements:** Tidal Slam and Ink Tempest hidden; SOON entries and the Z card out; the Update List sample card; bot kits | S | remove from `HIDDEN`; the Z card's attribute |
| P8 | **Art swap:** Pistol, Shotgun, Sniper, RPG to new models with the skin fallback (D14); skin re-bakes in batches, Koi first | M per gun | swap back `<Id>_Ivory` |
| P9 | **Balance and playtests:** rerun the duel model with the final numbers, then playtests: Duels with each new gun, ability countdowns on the HUD, Sticky detonation, a 10v10 bot round, phone / pad / touch layouts. Update the Balance Editor page | M | BalanceConfig `Enabled` |

About 25 specs pin balance numbers today (listed in `reference/weapon_balance/build/CHANGES.md`); every
phase that adds knobs updates them and runs the full suite.

---

## 8. Risks and open checks

- **Paid skins:** the Koi Pistol is in a real Robux bundle. D14's fallback keeps it visible through the
  art swap.
- **Speed:** keep the movement abilities' grants tight. Each grant opens the server's speed checks for a
  moment (GrantSlide / GrantLaunch); grants sized from the config plus a small lag slack keep the
  anti-cheat strict.
- **Bots** need the new rules (D16). Otherwise they would carry abilities they never press, or retired
  specials.
- **Custom rooms:** `MaxWeaponRestrictions` 16 allows the 14 weapon ids. Add the new ids to
  `QueueConfig.FallbackWeaponIds`.
- **Memory:** PBR maps cost memory on phones. Use 1024 maps (the minigun's 2048 set is only for renders).
- **Not modelled:** movement and spin-up in the duel model, the abilities' effect on time to splat, and
  team fights.
- **Studio state:** the read for this plan found Studio in Edit mode and shared with the audit chats. One
  read-only scan timed out ("Target is not reachable") while the place was busy.

## Files

- `PLAN.md`: this plan.
- `model/lineup.cjs`: adds the four new guns to the balance duel model and prints the tables.
  Run: `node model/lineup.cjs` from this folder (it finds `../weapon_balance/model` by itself);
  `WOBBLE=0|0.75|1.5` sets the aim error; it writes no files.
- `model/run_w0.txt`, `run_w0.75.txt`, `run_w1.5.txt`: its output on 11-14.
- `page/index.html`: the private plan page, https://claude.ai/artifact/D63Vn4umufjZmcTEBFgPma. It shows
  the decisions as pickable cards with a "Copy my picks" button. Republish the same file path to keep the
  URL.
