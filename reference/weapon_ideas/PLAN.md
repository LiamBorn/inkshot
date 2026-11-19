# INKWAVE: weapons, skins and cases (idea plan, 2026-10-11)

This is an ideas list only. Nothing in the game was changed. It is based on the code as of today: the
quest_toast_live mirror and the configs in ReplicatedStorage.Shared.Config.

## 0. What the game already has

| Area | Today |
|---|---|
| Loadout | 3 weapon slots (Primary / Secondary / Utility) + 1 Special, 4 loadouts, 200 HP players |
| Primary | Ink AK (starter, splats in 6 body shots), Ink Burst Rifle 1,500 (5 shots = 2 bursts), Ink Shotgun 2,000 (2 close shots, 8 pellets), Ink Sniper 3,000 (charged: 2 body / 1 head) |
| Secondary | Ink Pistol (starter, semi-auto, 7 shots) |
| Utility | Ink Grenade (starter, G, costs half the ink tank), Ink RPG 3,500 (2 direct hits) |
| Abilities | HUD slot 1 is the Special (F / Q): Tidal Slam, Ink Tempest. HUD slots 2 and 3 are **empty placeholders** that only count down after a spawn |
| Melee | **None.** The Figma loadout's MELEE card became the Utility card, and HUD 356 has an unused `QuickMeleeKey` hint (plus `SlideKey` and `EmoteKey`) |
| Shop | Tabs RIFLES / **SMGS (empty, "soon")** / SHOTGUNS / SNIPERS / MISC. SKINS, CHARMS, KILL FX and CONTRACTS buttons say "soon". The **NORMAL CHEST** slots are empty and locked. Gems currency says "soon" |
| Unused weapon code | Four archetypes work and are tested but no weapon uses them: **Dualies** (alternating two-hand fire + dodge roll + planted turret mode), **Splatling** (spin up, then a stream), **Slosher** (lobbed glob wave), **Roller** (server contact damage). Weapon options that already exist: `Burst`, `Pellets`, `SemiAuto`, `Rocket`, `Falloff`, `Zoom` |
| Skins | `SkinLook` can recolour or re-material each half of a gun (`Ivory` / `Dark`), clone a painted `SurfaceAppearance`, and add `Decor` parts. 5 rarity tiers (Common to Legendary). Premium skins come in Robux bundles (TestBundle: Koi AK + Koi Pistol). Serial numbers and net worth (`Value`) exist |

**Build cost tags used below**
- 🟢 **Config:** a new WeaponConfig / SubWeaponConfig entry plus a model; the code already exists.
- 🟡 **Small rule:** one new option inside an existing archetype or service.
- 🔴 **New system:** new code paths, specs and a remote schema.

**Naming rule:** keep the house style of "Ink" plus a real weapon (Ink AK, Ink RPG…). The 2026-10-09 IP review
flagged Splatoon terms, so no player-facing roller, brush, umbrella, bucket, "splat-", charger, splatling,
dualies, beacon, kraken, inkjet or bubble names or shapes. The archetype code names stay internal.

---

## 1. Weapon types

### 1.1 Primary guns

| # | Name | Shop tab | How it plays | Builds on | Cost | Splat in (body) | Price idea |
|---|---|---|---|---|---|---|---|
| P1 | **Ink SMG** ⭐ | SMGs | Fastest close-range splat. Big bloom, walks faster while firing, damage drops after ~25 studs | Shooter + `Falloff` | 🟢 | 8 | 1,200 |
| P2 | **Ink Akimbo** ⭐ | SMGs | Two SMGs firing from alternate hands. Jump while firing = dodge roll, then a planted "turret" burst | **Dualies archetype (revived)** | 🟢 (+ two-gun model) | 10 | 2,500 |
| P3 | Ink Vector | SMGs | Very high fire rate, 20-round mag, very fast reload | Shooter | 🟢 | 9 | 2,000 |
| P4 | Ink PDW | SMGs | 50-round mag, steadiest SMG, best at mid range | Shooter | 🟢 | 9 | 1,800 |
| P5 | Ink Carbine | Rifles | Low recoil, laser-accurate: the beginner's second gun | Shooter | 🟢 | 8 | 1,000 |
| P6 | **Ink DMR** ⭐ | Rifles | Semi-auto marksman rifle, 2 headshots splat, strong zoom | Shooter + `SemiAuto` | 🟢 | 3 (2 head) | 2,500 |
| P7 | Ink LMG | Rifles | 100-round belt, slow walk, 4 s reload; spread tightens the longer you hold | Shooter (+ tightening-spread rule) | 🟢 / 🟡 | 8 | 3,000 |
| P8 | **Ink Auto Shotgun** ⭐ | Shotguns | Full-auto pellets, 8-shell drum, weaker per shot | Shooter + `Pellets` | 🟢 | 3 close | 2,500 |
| P9 | Ink Double Barrel | Shotguns | 2 shells; holding fires both barrels at once and splats point-blank; long reload | `Pellets` + `Burst` (2 shots) | 🟢 | 1 close (both) | 3,000 |
| P10 | Ink Blunderbuss | Shotguns | Very wide cone that paints a huge fan of turf and pushes enemies back | `Pellets` + knockback | 🟢 / 🟡 | 3 | 2,000 |
| P11 | Ink Hunting Rifle | Snipers | Bolt action, no charge, quick-scope; headshot splats, body takes 2 | Shooter + `SemiAuto`, long interval | 🟢 | 2 (1 head) | 3,500 |
| P12 | Ink Railgun | Snipers | Long charge; the beam goes through every enemy in a line and paints a stripe | Charger + pierce | 🟡 | 2 | 5,000 |
| P13 | Ink Crossbow | Snipers | Silent bolt that arcs, sticks and bursts in ink 0.6 s later | Blaster + gravity + delayed burst | 🟡 | 2 | 4,000 |
| P14 | **Ink Minigun** ⭐ | Misc | Spins up for 0.85 s, then a long stream; very slow walk | **Splatling archetype (revived)** | 🟢 | 9 | 4,500 |
| P15 | Ink Pressure Washer | Misc | Short-range jet that paints the most turf of any gun; low damage, shoves enemies | Shooter (short range, fast) + knockback | 🟢 / 🟡 | 12 | 2,000 |
| P16 | Ink Grenade Launcher | Misc | 6-shell drum; shells bounce and burst on a timer | Blaster + grenade bounce (BombSim) | 🟡 | 2 direct | 4,000 |

⭐ = recommended first wave: it fills the empty SMGS tab, puts two finished archetypes (Dualies,
Splatling) back to work, and adds one gun to every other tab.

### 1.2 Secondary guns

| # | Name | How it plays | Builds on | Cost | Splat in (body) | Price idea |
|---|---|---|---|---|---|---|
| S1 | **Ink Revolver** ⭐ | 6 heavy rounds, 2 headshots splat, quick speed-loader | Shooter + `SemiAuto` | 🟢 | 3 | 1,200 |
| S2 | **Ink Machine Pistol** ⭐ | Full-auto pistol, 18 rounds, big bloom | Shooter | 🟢 | 9 | 1,000 |
| S3 | Ink Hand Cannon | 7 rounds, huge kick, best pistol zoom | Shooter + `SemiAuto` | 🟢 | 3 | 2,000 |
| S4 | Ink Sawed-Off | 2-shell pocket shotgun: the finisher | Shooter + `Pellets` | 🟢 | 2 close | 1,500 |
| S5 | Ink Burst Pistol | 3-round burst per trigger press | Shooter + `Burst` + `SemiAuto` | 🟢 | 6 | 1,200 |
| S6 | Ink Flare Gun | One shot. A hit **marks** the enemy: your team sees their outline through walls for 4 s | Blaster + "Marked" status (TeamOutline highlight) | 🟡 | 60 dmg + mark | 2,500 |
| S7 | Ink Dart Pistol | Sticky darts slow the target by 30 % for 2 s | Shooter + "Slowed" status | 🟡 | 7 | 1,800 |

### 1.3 Melee (new: needs a melee system)

**Recommendation:** all melee weapons get nearly the same damage and differ in feel (reach, speed, a special
move). Melee is then a fair "flex" item, and the rare ones can be the case jackpots without making the game
pay-to-win (the knife model of most shooters).

**System (🔴):** a new `Melee` archetype that goes through WeaponService's existing fire request (variant
"Swing"). The server sweeps a short cone against the rewound hurtboxes (the HitZones and history it already
keeps). There is no new damage remote, so the NoClientDamage rule holds. A swing paints a small ink arc.
BotBrain already has a `Melee` flag for bots.

| # | Name | How it plays | Price idea |
|---|---|---|---|
| M1 | **Ink Knife** | Starter. Fast stab, 2 hits splat; a stab in the back splats in one | free |
| M2 | Ink Machete | Wide swing that paints a wide arc | 1,500 |
| M3 | Ink Bat | Slower, 2 hits plus knockback | 1,500 |
| M4 | Ink Knuckles | Fastest 3-hit combo, short reach | 2,000 |
| M5 | Ink Katana | Heavy attack = a 12-stud lunge dash | 3,000 |
| M6 | Ink Sledgehammer | Slow overhead swing; the ground slam leaves a small ink splash | 3,000 |
| M7 | Ink Scythe | Long sweeping reach, same damage | case only (Mythic) |
| M8 | Ink Butterfly Knife | Flashy flip animation on inspect (V) | case only (Mythic) |

### 1.4 Utility

Throwables use the existing grenade path (G key, paid from the ink tank). Deployables are new.

| # | Name | What it does | Builds on | Cost | Price idea |
|---|---|---|---|---|---|
| U1 | **Ink Sticky Grenade** ⭐ | Sticks to walls and players, 1.2 s fuse | BombSim + stick | 🟡 | 1,500 |
| U2 | **Ink Smoke** ⭐ | A thick ink-fog cloud blocks sight for 6 s | Grenade + Ink Tempest's cloud, no damage | 🟡 | 1,500 |
| U3 | Ink Blinder | Bursts ink across enemy screens for ~2 s | Grenade + the existing InkSplatterScreen splats | 🟡 | 2,000 |
| U4 | Ink Cluster Grenade | Splits into 4 mini-bursts on its first bounce | BombSim | 🟡 | 2,500 |
| U5 | Ink Acid Jar | Leaves a puddle that hurts enemies for 5 s | Grenade + Ink Tempest's damage tick | 🟡 | 2,500 |
| U6 | Ink Mine | Placed on the floor; bursts when an enemy steps near | BombSim + trigger | 🟡 | 2,000 |
| U7 | Recon Dart | Sticks; reveals enemies within 30 studs through walls for 4 s | TeamOutline reveal | 🟡 | 2,000 |
| U8 | Throwing Knives | 2 knives; a headshot splats | Projectile | 🟡 | 1,500 |
| U9 | Pocket Jump Pad | Throw down a pad that launches your team 40 studs up | **The TestingMap jump pads** (JumpPadConfig + MovementValidator.GrantLaunch) | 🟡 | 2,500 |
| U10 | Pop-up Cover | A capsule that inflates into a 6-stud ink wall (300 HP) | New deployable | 🔴 | 3,000 |
| U11 | Ink Decoy | A fake you runs forward and shows up on enemy outlines and the minimap | New | 🔴 | 3,000 |
| U12 | Ink Sentry | A small turret that fires at enemies in sight for 8 s | Bot targeting code | 🔴 | 4,000 |
| (have) | Ink Grenade, Ink RPG | | | | |

### 1.5 Abilities

**Suggested structure:** HUD slot 1 stays the **Special**, charged by the gauge (F / Q). Slots 2 and 3 become
**cooldown abilities**, one movement and one tactical, on new keys (suggestion: **E** and **C**; today Q is
the Special's second key, G grenade, R reload, V inspect). They keep the existing 5 s spawn lock and then run
on their own cooldowns.

**Specials (slot 1, gauge):**

| # | Name | What it does | Cost |
|---|---|---|---|
| A1 | Tidal Slam | (have) Leap and ground-pound shockwave | ✔ |
| A2 | Ink Tempest | (have) Thrown rain cloud that damages over time | ✔ |
| A3 | **Ink Barrage** | Mark a spot; 8 ink shells rain on it 1.5 s later | 🟡 |
| A4 | **Overdrive** | 8 s of no reloads, +25 % fire rate and a refilling ink tank | 🟡 |
| A5 | Recon Pulse | All enemies show on the minimap and as outlines for 5 s | 🟡 (minimap card exists) |
| A6 | Ghost | 6 s of near-invisibility; dripping ink gives you away and your first shot ends it | 🟡 |
| A7 | Ink Wave | A wall of ink rolls 40 studs forward, paints a road and shoves enemies | 🔴 |
| A8 | Ink Drone | Fly a remote drone for 10 s that drops 3 ink bombs | 🔴 |

**Cooldown abilities (slots 2 and 3):**

| # | Name | Type | What it does | Builds on | Cost | Cooldown |
|---|---|---|---|---|---|---|
| B1 | **Ink Dash** | Movement | Burst 15 studs in the move direction | The Dualies dodge-roll movement | 🟢 / 🟡 | 10 s |
| B2 | **Power Slide** | Movement | Sprint into a long slide (HUD 356 already has a SlideKey hint) | MovementController | 🟡 | 6 s |
| B3 | Double Jump | Movement | A second jump mid-air with an ink puff | MovementController | 🟡 | 8 s |
| B4 | Blink | Movement | Short 10-stud teleport | MovementValidator | 🟡 | 14 s |
| B5 | Ink Grapple | Movement | Fire a line and reel in to a wall | New | 🔴 | 15 s |
| B6 | **Patch Up** | Tactical | Heal 80 HP over 2 s | Health | 🟢 | 20 s |
| B7 | **Quick Refill** | Tactical | Instantly refill the ink tank and the magazine | Ink / Magazine | 🟢 | 18 s |
| B8 | Adrenaline | Tactical | +20 % move and swim speed for 4 s | Movement | 🟢 | 15 s |
| B9 | Armor Plate | Tactical | +50 temporary shield HP for 6 s | Damage | 🟡 | 20 s |
| B10 | Radar Ping | Tactical | Reveal enemies within 40 studs for 2 s | TeamOutline | 🟡 | 20 s |
| B11 | Ink Trail | Tactical | Leave a strip of your ink behind you for 5 s (instant swim routes) | Paint | 🟡 | 18 s |

**Data:** the loadout already stores `Special`. Abilities need `Ability2` and `Ability3` fields: a profile
schema bump (v6 → v7), a RequestSchemas validator change and Contracts spec updates.

---

## 2. Skins

### 2.1 Skin types

| Type | What it looks like | How it's drawn | Rarity |
|---|---|---|---|
| T1 Paint Job | Solid recolours of the two halves (Matte Black, Arctic, Desert Tan, Bubblegum…) | SkinLook `Color` per half | Common |
| T2 Pattern | Colour plus a pattern texture (stripes, camo, checker) | `TextureID` per half | Uncommon |
| T3 Material | Gold, Chrome, Carbon Fibre, Marble, Wood, Ice, Glass, Neon | `Material` / `MaterialVariant` / `Reflectance` | Rare to Epic |
| T4 Painted Art | Hand-painted designs (the Koi skins are this) | `SurfaceAppearance` | Epic to Legendary |
| T5 Kit | Extra parts: fins, teeth, crowns, scope covers, tape, stickers | `Decor` folder | Legendary |
| T6 **Team Ink** | The gun repaints itself in your team's ink every match | 🟡 small SkinLook hook: the colour comes from the wearer's ink | Rare |
| T7 Animated | Pulsing glow, scrolling galaxy, dripping ink | 🔴 small client animator (texture offset, Neon pulse) | Legendary / Mythic |
| T8 Kill Counter | A little screen on the gun counts your kills with it (StatTrak-style) | 🟡 per-weapon kills are already tracked for the showroom's KILLS stat | Add-on for any skin |
| T9 Evolving | Upgrades at 100 / 500 / 1,000 kills: colour → material → animated | 🔴 | Mythic |
| T10 Shot FX | Trail style and colour of your shots (pixels, sparkles, bubbles) | ShotVfx variants | Rare to Epic |
| T11 Kill FX | A different death burst for the enemies you splat (confetti, pixels, ghost, fireworks) | GooBurst variants (the shop's KILL FX button) | Epic to Legendary |
| T12 Charms | A keychain dangling from the gun | `Decor` + spring (the shop's CHARMS button) | Common to Epic |

**Skins for each slot**
- **Primary / Secondary:** every type above.
- **Utility:** model swaps for throwables (Soda Can, Rubber Duck, Pumpkin, Snow Globe, Gumball), RPG rocket swaps
  (Shark, Firework), and burst-colour or burst-shape styles.
- **Abilities:** VFX skins.
  - Tidal Slam: Meteor Crater, Neon Ring, Ice Shatter.
  - Ink Tempest: Thunder Cloud, Candy Cloud raining sprinkles, Pixel Cloud, Snow Cloud.
  - Dash and slide trails: bubbles, petals, pixels.
- **Melee:** you didn't list it, but melee skins (and rare melee) are the classic case jackpot.

**New rarity:** add a 6th tier, **Mythic** (gold), above Legendary, for rare melee and animated or evolving skins.
`Rarity.Order` and the star art need it.

**Naming:** "Ink AK | Koi" (weapon | skin), like today's `DisplayName = "Koi"` on `ItemId = InkAK`.

### 2.2 Collections (each one is also a case)

| Collection | Theme | Primary | Secondary | Utility | Ability | Top item |
|---|---|---|---|---|---|---|
| **Street Paint** (launch) | Spray-paint graffiti, drips, tags | AK "Tagged", SMG "Throw-Up" | Pistol "Stencil" | Grenade → Spray Can | Tempest "Spray Cloud" | AK "Wildstyle" (Legendary) |
| **Koi Garden** (has Koi AK + Pistol) | Koi, lotus, paper lanterns | Sniper "Lotus" | Revolver "Koi" | Grenade → Paper Lantern | Tidal Slam "Ripple Pond" | AK "Koi" (exists) |
| **Deep Sea** | Abyss blue, glowing creatures, lure decor | Minigun "Abyss" | Pistol "Lanternfish" | RPG → Shark | Tempest "Jellyfish" (glowing rain) | Sniper "Leviathan" (animated) |
| **Toy Box** | Toy water-blaster look: bright caps, clear plastic, stickers | Shotgun "Squirt Pump" | Pistol "Bath Toy" | Grenade → Rubber Duck | Slam "Bouncy Castle" | AK "Water Blaster" |
| **Neon Arcade** | Synthwave grids, pixel shots | Vector "8-Bit" | Machine Pistol "Joystick" | Grenade → Pixel Bomb | Tempest "Pixel Rain" | AK "Hi-Score" (animated scanlines) |
| **Sugar Rush** | Pastel candy, sprinkles, gummy | Shotgun "Gumdrop" | Pistol "Lollipop" | Grenade → Gumball | Tempest "Candy Cloud" | Minigun "Taffy Twist" |
| **Toxic Lab** | Glowing green goo, hazard tape | DMR "Specimen" | Flare Gun "Hazmat" | Acid Jar → Beaker | Ghost "Radioactive" | Railgun "Reactor" (animated) |
| **Royal Vault** | Gold, marble, gems | AK "Gilded" | Revolver "Crown Jewel" | Grenade → Jewelled Egg | Slam "Golden Crater" | Ink Knife "Gold" (Mythic) |
| **Cosmic** | Galaxy, nebula, stars | Sniper "Nebula" | Hand Cannon "Supernova" | Grenade → Mini Planet | Tempest "Meteor Shower" | Katana "Starfall" (Mythic) |
| **Scrapyard** | Junk builds, duct tape, rust, bolts | LMG "Junker" | Sawed-Off "Tin Can" | RPG → Trash-Can Rocket | Dash "Exhaust Puff" | Sledgehammer "Wrecker" |
| **Ink Beasts** | Original ink monsters with eyes and teeth | Shotgun "Chomper" (teeth decor) | Pistol "Peeper" (eyeball) | Grenade → Blob | Slam "Maw" | Scythe "Reaper" (Mythic) |

- **Seasonal (limited, serial-numbered):** Haunted Ink (October), Frostbite (December), Lunar Dragon
  (Jan/Feb), Heatwave Surf (summer), Anniversary.
- **Camo Pack** (direct buy for coins, never in a case): Woodland, Urban, Arctic, Tiger, Digital, on every gun.

**Direct-buy coin prices (ideas):** Common 500, Uncommon 1,000, Rare 2,500, Epic 5,000. Legendary and Mythic
come only from cases or Robux bundles. Bundles keep the TestBundle pattern: fixed contents you can preview.

---

## 3. Cases

The shop already has a **NORMAL CHEST** group with designer slots waiting for these. Your UI calls them
"chests"; pick one word (decision D3).

| # | Case | Bought with | Contents | Odds idea (C / U / R / E / L / M) |
|---|---|---|---|---|
| C1 | **Normal Case** | 2,000 coins | The current collection's skins + charms | 55 / 25 / 13 / 5.5 / 1.5 / 0 |
| C2 | **Premium Case** | Gems | Same collection, no Commons, small chance of a Mythic melee | 0 / 40 / 33 / 18 / 7.5 / 1.5 |
| C3 | Collection Cases | coins | One themed collection each (Deep Sea Case, Toy Box Case…). They rotate; retired ones go into a "Vault" | as Normal |
| C4 | Weapon Case | coins | Skins for one gun only (e.g. "AK Case") for players' mains | as Normal |
| C5 | Slot Cases | coins | Sidearm Case (secondary skins), Utility Case (grenade / RPG swaps), Ability FX Case (special VFX + kill FX) | as Normal |
| C6 | Blade Case | Gems or a rare drop | Melee weapons and melee skins: the jackpot case | 0 / 0 / 60 / 28 / 10 / 2 |
| C7 | Event Case | coins or gems, limited time | That season's collection; every item gets a serial number | as Premium |
| C8 | **Daily Free Case** | free every 24 h (or every 3 wins) | Commons, Uncommons, coin piles, small Rare chance | 70 / 25 / 5 / 0 / 0 / 0 |
| C9 | Quest / Pass Case | weekly quests (QuestService) and the lobby PASS | A Normal Case | as Normal |
| C10 | MVP Drop | end of match: the MVP has a 10 % chance | A Normal Case (shown in the match-end show) | as Normal |
| C11 | Starter Case | first login | A Normal Case with a guaranteed Rare or better | n/a |

**How opening works**
- **Before buying:** inspect every item in the showroom room (Item Only view) and see the odds on the case's
  info button.
- **Opening:** items scroll past in a reel that slows and stops on the win. Then an ink splash in the rarity
  colour, the showroom's "UNLOCKED!" stamp and confetti. A Legendary or Mythic adds a screen-wide ink burst and a
  server-wide "X unboxed …" message. This reuses the InkSplat kit and UiFx Shine.
- **Duplicates** turn into **Ink Shards**. Shards craft a skin you choose, so bad luck still makes progress.
- **Pity:** guaranteed Epic or better every 10 opens and a Legendary every 60, counted per case type.
- **Ownership:** event and Mythic items get serial numbers ("#0042"), and every case item adds to net worth.
  Both systems already exist in InventoryService.

**Roblox rules (must-dos before any paid case)**
- A case bought with Robux, or with Gems that were bought with Robux, is a **paid random item**:
  - Show the odds of every item before the purchase.
  - Check `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted`. Where it is true,
    hide or disable those cases and offer the fixed-content bundles instead. No code uses PolicyService yet.
- If the shop's "Buying coins" (now "soon") ever ships, **coin cases become paid random items too**. The
  simplest path: keep Coins earn-only and make Gems the only premium currency.
- Before any trading, check `IsPaidItemTradingAllowed`.

---

## 4. Suggested build order

1. **Phase 1: cheap content, no Robux risk**
   - Weapons: Ink SMG, Ink Akimbo, Ink Minigun, Ink DMR, Ink Auto Shotgun, Ink Revolver, Ink Machine Pistol.
   - Utility: Sticky Grenade and Smoke.
   - Skins: paint-job and material skins for every current gun, plus the Street Paint collection.
   - Cases: Normal Case (coins) and Daily Free Case.
2. **Phase 2: new systems**
   - The melee system (Knife, Machete, Bat) and its key.
   - Ability slots 2 and 3: Ink Dash, Power Slide, Patch Up, Quick Refill.
   - Team Ink skins and grenade model swaps.
   - Gems, then the Premium Case with the PolicyService gate and the odds screen.
3. **Phase 3: the extras**
   - Animated, evolving and kill-counter skins; ability VFX skins; Kill FX; charms.
   - Event cases with serials, the Blade Case, and specials A3–A8.

## 5. Decisions for you

| # | Question | Recommendation |
|---|---|---|
| D1 | Melee: its own slot, or only a quick-melee key? | Its own slot: your Figma loadout's MELEE card goes back to Melee, and Utility gets a 4th card. Also a quick-melee key for a fast swing without switching |
| D2 | Keys for ability slots 2 and 3 | E and C (on gamepad, two free buttons) |
| D3 | "Case" or "Chest"? | Pick one; the shop already says NORMAL CHEST |
| D4 | Can Gems (bought with Robux) buy cases? | Yes, but only with the odds screen and the PolicyService gate; otherwise Gems buy fixed bundles only |
| D5 | Add a Mythic rarity tier? | Yes, for rare melee and animated skins |
| D6 | Duplicates → Ink Shards (crafting) or coins? | Ink Shards |
| D7 | First weapon wave | The ⭐ items: SMG, Akimbo, Minigun, DMR, Auto Shotgun, Revolver, Machine Pistol |
