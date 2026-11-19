// Preview data for the Weapons frame (Figma 1404:444) with the game's real items (code_map/MAP.md): rarity =
// ItemCatalog's own field (10-17), class = WeaponsModel.Classes, text = UIController/Catalog.lua descriptions,
// stats from WeaponConfig / SubWeaponConfig / SpecialConfig. Kill counts and coins are made-up examples.
// Bars (C6): segments = ceil(5 x value / the best in the arsenal); MOBILITY = move speed while firing / run speed 24;
// INK COST and LOCK: fewer is better. Edit, then python3 preview/build.py.
export const RARITY = {
  common: { label: "COMMON", tag: ["#f4f4f4", "#a9a9a9"], ink: "#d6d6d6", stroke: "#565656" },
  uncommon: { label: "UNCOMMON", tag: ["#70ff91", "#00bc2c"], ink: "#3ee866", stroke: "#0b7a22" },
  rare: { label: "RARE", tag: ["#5dddff", "#2c9bf2"], ink: "#2caaff", stroke: "#0b5bb4" },
  epic: { label: "EPIC", tag: ["#ff6ff5", "#a700ff"], ink: "#c428ff", stroke: "#8e1aa0" },
  legendary: { label: "LEGENDARY", tag: ["#ffea00", "#ff8000"], ink: "#ffb000", stroke: "#b85a08" },
};
export const RANK = { common: 1, uncommon: 2, rare: 3, epic: 4, legendary: 5 };
export const TABS = [
  { key: "Primary", label: "PRIMARY" }, { key: "Secondary", label: "SECONDARY" },
  { key: "Utility", label: "UTILITY" }, { key: "Ability", label: "ABILITIES" },
];
const ST = (k, ic, v, seg) => ({ k, ic, v, seg });
const gun = (dmg, dSeg, rpm, rSeg, rng, gSeg, mob, mSeg) => [
  ST("DAMAGE", "st_damage.svg", dmg, dSeg), ST("FIRE RATE", "st_rate.svg", rpm + " RPM", rSeg),
  ST("RANGE", "st_range.svg", rng + " STUDS", gSeg), ST("MOBILITY", "st_move.svg", mob + "%", mSeg),
];
const I = (id, name, slot, cls, rar, img, price, desc, stats, extra = {}) => ({ id, name, slot, cls, rar, img, price, desc, stats, ...extra });
export const ITEMS = [
  I("InkAK", "Ink AK", "Primary", "Assault Rifle", "common", "guns/InkAK.png", 0,
    "Full-auto, no recoil: six body hits splat. Outrange shotguns; stay out of sniper lanes.", gun("34", 2, 600, 5, 64, 3, 77, 4), { more: "MAG 30 · RELOAD 1.6 s · FULL AUTO · HEAD 60 · DPS 340", diff: 1 }),
  I("InkBurstRifle", "Ink Burst Rifle", "Primary", "Burst Rifle", "uncommon", "guns/InkBurstRifle.png", 1500,
    "Long-reaching 3-round bursts: five hits splat. Outrange the AK; back off when shotguns close in.", gun("40", 2, 409, 4, 77, 3, 75, 4), { more: "MAG 24 · RELOAD 1.8 s · 3-ROUND BURST · HEAD 70 · DPS 273", diff: 3 }),
  I("InkShotgun", "Ink Shotgun", "Primary", "Shotgun", "rare", "guns/InkShotgun.png", 2000,
    "Eight pellets a pump: two close pumps splat. Ambush corners; never chase rifles in the open.", gun("16 ×8", 5, 100, 1, 36, 2, 73, 4), { more: "MAG 6 · RELOAD 2.2 s · PUMP · 8 PELLETS · HEAD 24 ×8 · DPS 213", diff: 3 }),
  I("InkSniper", "Ink Sniper", "Primary", "Sniper", "epic", "guns/InkSniper.png", 3000,
    "Charge and release: a charged head shot splats. Hold long lanes; pull your pistol up close.", gun("120", 4, 67, 1, 138, 5, 30, 2), { more: "MAG 5 · RELOAD 2.4 s · CHARGE 0.55 s · HEAD 210 · DPS 133", diff: 5 }),
  I("InkPistol", "Ink Pistol", "Secondary", "Pistol", "common", "guns/InkPistol.png", 0,
    "Semi-auto: seven body or four head hits splat. Fastest to move with; finish what your main started.", gun("32", 2, 400, 4, 59, 3, 90, 5), { more: "MAG 12 · RELOAD 1.1 s · SEMI-AUTO · HEAD 56 · DPS 213", diff: 2 }),
  I("InkGrenade", "Ink Grenade", "Utility", "Grenade", "common", "guns/InkGrenade.png", 0,
    "Bounces, then bursts a second after landing (up to 140). Flush campers; costs half your ink.",
    [ST("DAMAGE", "st_damage.svg", "140 → 40", 5), ST("BLAST RADIUS", "st_radius.svg", "12 STUDS", 3), ST("INK COST", "st_ink.svg", "50 INK", 3), ST("THROW SPEED", "st_throw.svg", "72", 4)], { more: "FUSE 0.95 s · BOUNCES · 50 INK (HALF THE TANK) · KEY G", diff: 2 }),
  I("InkRPG", "Ink RPG", "Utility", "Launcher", "legendary", "guns/InkRPG.png", 3500,
    "Slow rocket, big blast: a direct hit splats. Aim at feet and walls; reload behind cover.", gun("150", 5, 43, 1, 98, 4, 50, 3), { more: "MAG 1 · RELOAD 2.0 s · ROCKET · SPLASH 10 STUDS · DPS 107", diff: 4 }),
  I("TidalSlam", "Tidal Slam", "Ability", "Ability · Q / 4", "rare", "ability_tidalslam.png", 0,
    "Leap up and slam down: 360 damage close in, 110 at the edge. You take less damage while slamming.",
    [ST("DAMAGE", "st_damage.svg", "360 → 110", 5), ST("AREA", "st_area.svg", "20.8 STUDS", 5), ST("DURATION", "st_time.svg", "INSTANT", 1), ST("LOCK AFTER USE", "st_lock.svg", "10 s", 2)], { ability: true, more: "KEY Q / 4 · PAD Y · LOCKED 10 s AFTER A USE, 5 s AFTER A SPAWN · OWNED FROM LEVEL 1", diff: 0 }),
  I("InkTempest", "Ink Tempest", "Ability", "Ability · Q / 4", "epic", "ability_inktempest.png", 0,
    "Throw a storm cloud that rains ink for 6.5 s. Anyone under it takes 68 damage a second.",
    [ST("DAMAGE", "st_damage.svg", "68 / s", 3), ST("AREA", "st_area.svg", "13.6 STUDS", 3), ST("DURATION", "st_time.svg", "6.5 s", 4), ST("LOCK AFTER USE", "st_lock.svg", "10 s", 2)], { ability: true, more: "KEY Q / 4 · PAD Y · LOCKED 10 s AFTER A USE, 5 s AFTER A SPAWN · OWNED FROM LEVEL 1", diff: 0 }),
  I("RainCloud", "Rain Cloud", "Ability", "Ability slot 2", "common", "rain_cloud.png", 0,
    "The Abilities bar keeps two more slots. New abilities land here.", [], { ability: true, soon: true }),
  I("Splash", "Splash", "Ability", "Ability slot 3", "common", "splash.png", 0,
    "The Abilities bar keeps two more slots. New abilities land here.", [], { ability: true, soon: true }),
];
// skins (SKINS button): Default + every gun's real skins (TEST BUNDLE Koi + the 4 crates; no coin skins; the grenade has none).
// card = the source on a locked card, btn = the source button, img = the render recoloured in the skin's Ivory / Dark colours
const K = (id, name, rar, owned, card, btn, img, mat, isNew = false) => ({ id, name, rar, owned, card, btn, img, mat, isNew });
// <skins> generated by preview/make_skins.py from CrateConfig.lua + ItemCatalog SKINS (do not edit by hand)
export const SKINS = {
  InkAK: [
    K("Default", "Default", "common", true, null, null, "guns/InkAK.png", ""),
    K("InkAK_Koi", "Koi", "legendary", false, "BUNDLE", "IN TEST BUNDLE", "skins/InkAK_Koi.webp", "Foil / SmoothPlastic"),
    K("InkAK_Chalk", "Chalk", "common", true, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkAK_Chalk.webp", "SmoothPlastic", true),
    K("InkAK_DripStripes", "Drip Stripes", "uncommon", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkAK_DripStripes.webp", "SmoothPlastic"),
    K("InkAK_Wildstyle", "Wildstyle", "legendary", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkAK_Wildstyle.webp", "Foil / Neon"),
    K("InkAK_ButtonBlue", "Button Blue", "common", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkAK_ButtonBlue.webp", "SmoothPlastic"),
    K("InkAK_PixelCamo", "Pixel Camo", "uncommon", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkAK_PixelCamo.webp", "SmoothPlastic"),
    K("InkAK_HiScore", "Hi-Score", "legendary", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkAK_HiScore.webp", "Glass / Neon"),
    K("InkAK_CometGrey", "Comet Grey", "common", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkAK_CometGrey.webp", "SmoothPlastic"),
    K("InkAK_Meteorite", "Meteorite", "rare", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkAK_Meteorite.webp", "Slate / Neon"),
    K("InkAK_EventHorizon", "Event Horizon", "legendary", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkAK_EventHorizon.webp", "Glass / Neon"),
    K("InkAK_RicePaper", "Rice Paper", "common", true, "KOI CRATE", "IN KOI CRATE", "skins/InkAK_RicePaper.webp", "Fabric / SmoothPlastic"),
    K("InkAK_TidePool", "Tide Pool", "rare", false, "KOI CRATE", "IN KOI CRATE", "skins/InkAK_TidePool.webp", "Glass / Neon"),
    K("InkAK_KoiPond", "Koi Pond", "legendary", false, "KOI CRATE", "IN KOI CRATE", "skins/InkAK_KoiPond.webp", "Glass / Neon"),
  ],
  InkBurstRifle: [
    K("Default", "Default", "common", true, null, null, "guns/InkBurstRifle.png", ""),
    K("InkBurstRifle_BrickRed", "Brick Red", "common", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkBurstRifle_BrickRed.webp", "SmoothPlastic"),
    K("InkBurstRifle_ThrowUp", "Throw-Up", "epic", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkBurstRifle_ThrowUp.webp", "SmoothPlastic / Neon"),
    K("InkBurstRifle_Scanline", "Scanline", "uncommon", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkBurstRifle_Scanline.webp", "SmoothPlastic / Neon"),
    K("InkBurstRifle_Overclock", "Overclock", "legendary", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkBurstRifle_Overclock.webp", "Glass / Neon"),
    K("InkBurstRifle_Starfield", "Starfield", "uncommon", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkBurstRifle_Starfield.webp", "SmoothPlastic / Neon"),
    K("InkBurstRifle_CherryBlossom", "Cherry Blossom", "uncommon", false, "KOI CRATE", "IN KOI CRATE", "skins/InkBurstRifle_CherryBlossom.webp", "SmoothPlastic / Neon"),
    K("InkBurstRifle_DragonGate", "Dragon Gate", "legendary", false, "KOI CRATE", "IN KOI CRATE", "skins/InkBurstRifle_DragonGate.webp", "Foil / Neon"),
  ],
  InkShotgun: [
    K("Default", "Default", "common", true, null, null, "guns/InkShotgun.png", ""),
    K("InkShotgun_TrafficCone", "Traffic Cone", "common", true, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkShotgun_TrafficCone.webp", "SmoothPlastic"),
    K("InkShotgun_BubbleLetters", "Bubble Letters", "rare", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkShotgun_BubbleLetters.webp", "SmoothPlastic / Neon"),
    K("InkShotgun_JoystickRed", "Joystick Red", "common", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkShotgun_JoystickRed.webp", "SmoothPlastic"),
    K("InkShotgun_NeonTube", "Neon Tube", "rare", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkShotgun_NeonTube.webp", "Glass / Neon"),
    K("InkShotgun_NightSky", "Night Sky", "common", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkShotgun_NightSky.webp", "SmoothPlastic"),
    K("InkShotgun_GildedComet", "Gilded Comet", "rare", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkShotgun_GildedComet.webp", "Foil / SmoothPlastic"),
    K("InkShotgun_Bamboo", "Bamboo", "common", false, "KOI CRATE", "IN KOI CRATE", "skins/InkShotgun_Bamboo.webp", "Wood / SmoothPlastic"),
    K("InkShotgun_Lotus", "Lotus", "rare", false, "KOI CRATE", "IN KOI CRATE", "skins/InkShotgun_Lotus.webp", "Foil / SmoothPlastic"),
  ],
  InkSniper: [
    K("Default", "Default", "common", true, null, null, "guns/InkSniper.png", ""),
    K("InkSniper_CheckerTag", "Checker Tag", "uncommon", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkSniper_CheckerTag.webp", "SmoothPlastic"),
    K("InkSniper_Masterpiece", "Masterpiece", "legendary", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkSniper_Masterpiece.webp", "Foil / Neon"),
    K("InkSniper_TokenGold", "Token Gold", "common", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkSniper_TokenGold.webp", "Metal"),
    K("InkSniper_Synthwave", "Synthwave", "epic", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkSniper_Synthwave.webp", "SmoothPlastic / Neon"),
    K("InkSniper_OrbitRings", "Orbit Rings", "uncommon", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkSniper_OrbitRings.webp", "SmoothPlastic / Neon"),
    K("InkSniper_Nebula", "Nebula", "legendary", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkSniper_Nebula.webp", "Glass / Neon"),
    K("InkSniper_Tide", "Tide", "uncommon", false, "KOI CRATE", "IN KOI CRATE", "skins/InkSniper_Tide.webp", "SmoothPlastic"),
    K("InkSniper_GoldenCarp", "Golden Carp", "epic", false, "KOI CRATE", "IN KOI CRATE", "skins/InkSniper_GoldenCarp.webp", "SmoothPlastic / Foil"),
  ],
  InkPistol: [
    K("Default", "Default", "common", true, null, null, "guns/InkPistol.png", ""),
    K("InkPistol_Koi", "Koi", "legendary", false, "BUNDLE", "IN TEST BUNDLE", "skins/InkPistol_Koi.webp", "Foil / SmoothPlastic"),
    K("InkPistol_PrimerGrey", "Primer Grey", "common", true, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkPistol_PrimerGrey.webp", "SmoothPlastic"),
    K("InkPistol_Stencil", "Stencil", "uncommon", true, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkPistol_Stencil.webp", "SmoothPlastic"),
    K("InkPistol_CabinetBlack", "Cabinet Black", "common", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkPistol_CabinetBlack.webp", "SmoothPlastic"),
    K("InkPistol_HoloChip", "Holo Chip", "rare", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkPistol_HoloChip.webp", "Foil"),
    K("InkPistol_MoonDust", "Moon Dust", "common", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkPistol_MoonDust.webp", "Slate / SmoothPlastic"),
    K("InkPistol_Aurora", "Aurora", "uncommon", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkPistol_Aurora.webp", "SmoothPlastic / Neon"),
    K("InkPistol_Supernova", "Supernova", "epic", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkPistol_Supernova.webp", "Foil / Neon"),
    K("InkPistol_RiverStone", "River Stone", "common", false, "KOI CRATE", "IN KOI CRATE", "skins/InkPistol_RiverStone.webp", "Slate / SmoothPlastic"),
    K("InkPistol_PaperLantern", "Paper Lantern", "uncommon", false, "KOI CRATE", "IN KOI CRATE", "skins/InkPistol_PaperLantern.webp", "SmoothPlastic / Neon"),
  ],
  InkRPG: [
    K("Default", "Default", "common", true, null, null, "guns/InkRPG.png", ""),
    K("InkRPG_HazardTape", "Hazard Tape", "rare", false, "STREET PAINT", "IN STREET PAINT CRATE", "skins/InkRPG_HazardTape.webp", "DiamondPlate / SmoothPlastic"),
    K("InkRPG_GridRunner", "Grid Runner", "uncommon", false, "NEON ARCADE", "IN NEON ARCADE CRATE", "skins/InkRPG_GridRunner.webp", "SmoothPlastic / Neon"),
    K("InkRPG_Satellite", "Satellite", "common", false, "COSMIC VAULT", "IN COSMIC VAULT CRATE", "skins/InkRPG_Satellite.webp", "Metal / SmoothPlastic"),
    K("InkRPG_InkWash", "Ink Wash", "common", false, "KOI CRATE", "IN KOI CRATE", "skins/InkRPG_InkWash.webp", "SmoothPlastic"),
  ],
};
// </skins>
// <passives> from Shared/Config/PassiveConfig.lua (Unlocks 10 / 50 / 150 kills, Slots = 2 equipped per weapon)
export const PASSIVE_SLOTS = 2;
export const PASSIVES = {
  InkAK: [
    { id: "QuickMag", name: "Quick Mag", icon: "reload", text: "Reloads 15% faster", detail: "Reload 1.6 s → 1.36 s" },
    { id: "SteadyGrip", name: "Steady Grip", icon: "grip", text: "Spray stays tighter", detail: "Bloom per shot -25%" },
    { id: "DeepMag", name: "Deep Mag", icon: "ammo", text: "+6 rounds per magazine", detail: "Magazine 30 → 36" },
  ],
  InkBurstRifle: [
    { id: "SnapBurst", name: "Snap Burst", icon: "bolt", text: "10% less time between bursts", detail: "Burst gap 0.3 s → 0.27 s" },
    { id: "TightGroup", name: "Tight Group", icon: "grip", text: "Bursts land closer together", detail: "Spread -25%" },
    { id: "QuickScope", name: "Quick Scope", icon: "scope", text: "Zooms in 40% faster", detail: "Zoom 0.22 s → 0.13 s" },
  ],
  InkShotgun: [
    { id: "Choke", name: "Choke", icon: "cone", text: "Pellet cone 15% tighter", detail: "Cone 7 → 6 degrees" },
    { id: "SlugReach", name: "Slug Reach", icon: "reach", text: "Full damage 4 studs further", detail: "Falloff starts 13 → 17 studs" },
    { id: "FastPump", name: "Fast Pump", icon: "reload", text: "Reloads 15% faster", detail: "Reload 2.2 s → 1.87 s" },
  ],
  InkSniper: [
    { id: "HairTrigger", name: "Hair Trigger", icon: "bolt", text: "Charges 10% faster", detail: "Charge 0.55 s → 0.5 s" },
    { id: "FastScope", name: "Fast Scope", icon: "scope", text: "Zooms in 40% faster", detail: "Zoom 0.25 s → 0.15 s" },
    { id: "BoltOil", name: "Bolt Oil", icon: "reload", text: "Reloads 15% faster", detail: "Reload 2.4 s → 2.04 s" },
  ],
  InkPistol: [
    { id: "QuickDraw", name: "Quick Draw", icon: "bolt", text: "Pulls out twice as fast", detail: "Switch 0.3 s → 0.15 s" },
    { id: "ExtendedClip", name: "Extended Clip", icon: "ammo", text: "+4 rounds per magazine", detail: "Magazine 12 → 16" },
    { id: "SteadyAim", name: "Steady Aim", icon: "grip", text: "Spread 30% tighter", detail: "Spread 2 → 1.4 degrees" },
  ],
  InkGrenade: [
    { id: "LongThrow", name: "Long Throw", icon: "reach", text: "Throws 12% further", detail: "Throw speed 72 → 81" },
    { id: "ShortFuse", name: "Short Fuse", icon: "timer", text: "Bursts 25% sooner", detail: "Fuse 0.95 s → 0.71 s" },
    { id: "BigSplash", name: "Big Splash", icon: "blast", text: "Blast 10% wider", detail: "Blast radius 12 → 13.2 studs" },
  ],
  InkRPG: [
    { id: "BigBang", name: "Big Bang", icon: "blast", text: "Blast 12% wider", detail: "Splash radius 10 → 11.2 studs" },
    { id: "HotLoader", name: "Hot Loader", icon: "reload", text: "Reloads 15% faster", detail: "Reload 2.0 s → 1.7 s" },
    { id: "LongFlight", name: "Long Flight", icon: "reach", text: "Rockets fly 20% further", detail: "Range 98 → 118 studs" },
  ],
};
// </passives>
// what an equipped passive changes on screen (PassiveConfig details): stat rows [value, segments] and info-line swaps
export const PASSIVE_FX = {
  "InkAK.QuickMag": { more: [["RELOAD 1.6 s", "RELOAD 1.36 s"]] },
  "InkAK.DeepMag": { more: [["MAG 30", "MAG 36"]] },
  "InkBurstRifle.SnapBurst": { stat: { "FIRE RATE": ["454 RPM", 4] } },
  "InkShotgun.FastPump": { more: [["RELOAD 2.2 s", "RELOAD 1.87 s"]] },
  "InkSniper.HairTrigger": { more: [["CHARGE 0.55 s", "CHARGE 0.5 s"]] },
  "InkSniper.BoltOil": { more: [["RELOAD 2.4 s", "RELOAD 2.04 s"]] },
  "InkPistol.ExtendedClip": { more: [["MAG 12", "MAG 16"]] },
  "InkGrenade.LongThrow": { stat: { "THROW SPEED": ["81", 5] } },
  "InkGrenade.ShortFuse": { more: [["FUSE 0.95 s", "FUSE 0.71 s"]] },
  "InkGrenade.BigSplash": { stat: { "BLAST RADIUS": ["13.2 STUDS", 3] } },
  "InkRPG.BigBang": { more: [["SPLASH 10 STUDS", "SPLASH 11.2 STUDS"]] },
  "InkRPG.HotLoader": { more: [["RELOAD 2.0 s", "RELOAD 1.7 s"]] },
  "InkRPG.LongFlight": { stat: { RANGE: ["118 STUDS", 5] } },
};
// weapon level from kills (D4 ★): Lv 1 → 2 at 10, → 3 at 50, → MAX at 150 = the passive unlocks (PassiveConfig.Unlocks)
export const LEVELS = [10, 50, 150];
export const KILLS = { InkAK: 38, InkShotgun: 12, InkPistol: 163, InkGrenade: 6 };
export const START = {
  coins: 2600,
  owned: ["InkAK", "InkShotgun", "InkPistol", "InkGrenade", "TidalSlam", "InkTempest"],
  equip: { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Ability: "TidalSlam" },
  slotSkin: { Secondary: "InkPistol_Stencil" },   // Loadout.Skins[slot]
  pasEq: { InkAK: ["QuickMag"], InkShotgun: [], InkPistol: ["QuickDraw", "ExtendedClip"] },
  newPassives: ["InkShotgun.Choke"], // just unlocked (12 kills): NEW until it is looked at
};
