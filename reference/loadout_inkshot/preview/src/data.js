// Preview data: the game's items as the Loadout shows them (code_map/MAP.md §B: ItemCatalog, WeaponConfig worked out
// with WeaponStats / WeaponsModel, SubWeaponConfig, SpecialConfig, CrateConfig). Tile colours = Equip v2's price tiers
// (EquipViewV2.Tiers), drawn with the Figma tile art (D5). Kill counts are made-up examples. Edit, then build.py.
export const RARITY = {
  common: { label: "COMMON" }, uncommon: { label: "UNCOMMON" }, rare: { label: "RARE" }, epic: { label: "EPIC" }, legendary: { label: "LEGENDARY" },
};
export const SLOTS = {
  Primary: { label: "PRIMARY", art: "c_slot_primary.png" },
  Secondary: { label: "SECONDARY", art: "c_slot_secondary.png" },
  Utility: { label: "UTILITY", art: "c_slot_utility.png" },
  Ability: { label: "ABILITY" },
};
// the 6 card rows per kind of item (Figma rows; the duplicate FIRE MODE row becomes RANGE, C4)
export const ROWS = {
  gun: ["DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE", "RANGE", "FIRE MODE"],
  utility: ["DAMAGE", "BLAST RADIUS", "INK COST", "THROW SPEED", "FUSE", "TYPE"],
  ability: ["EFFECT", "DAMAGE", "AREA", "LASTS", "LOCK AFTER USE", "KEY"],
};
export const UNITS = { gun: ["", "", "", " RPM", " STUDS", ""], utility: ["", " STUDS", "", "", "", ""], ability: ["", "", " STUDS", "", "", ""] };
// higher-is-better per row (green / red arrows against the equipped item); null = no arrow
export const BETTER = { gun: [1, 1, 1, 1, 1, null], utility: [null, 1, -1, 1, -1, null], ability: [null, null, 1, null, null, null] };
const I = (id, name, slot, kind, rar, img, price, owned, kills, st, extra = {}) => ({ id, name, slot, kind, rar, img, price, owned, kills, st, ...extra });
export const ITEMS = [
  I("InkAK", "Ink AK", "Primary", "gun", "common", "InkAK.png", 0, true, 1243, [340, 34, 60, 600, 64, "AUTO"]),
  I("InkBurstRifle", "Ink Burst Rifle", "Primary", "gun", "uncommon", "InkBurstRifle.png", 1500, true, 312, [273, 40, 70, 409, 77, "BURST"]),
  I("InkShotgun", "Ink Shotgun", "Primary", "gun", "rare", "InkShotgun.png", 2000, true, 88, [213, "16 ×8", "24 ×8", 100, 36, "PUMP"]),
  I("InkSniper", "Ink Sniper", "Primary", "gun", "epic", "InkSniper.png", 3000, false, 0, [133, 120, 210, 67, 138, "CHARGE"]),
  I("InkPistol", "Ink Pistol", "Secondary", "gun", "common", "InkPistol.png", 0, true, 406, [213, 32, 56, 400, 59, "SEMI"]),
  I("InkGrenade", "Ink Grenade", "Utility", "utility", "common", "InkGrenade.png", 0, true, 57, ["140 → 40", 12, "50 INK", 72, "0.95 s", "THROW"]),
  I("InkRPG", "Ink RPG", "Utility", "gun", "legendary", "InkRPG.png", 3500, false, 0, [107, 150, 150, 43, 98, "SINGLE"]),
  I("TidalSlam", "Tidal Slam", "Ability", "ability", "rare", "ability_tidalslam.png", 0, true, 74, ["LEAP + SLAM", "360 → 110", 20.8, "INSTANT", "5 s", "Q / 4"]),
  I("InkTempest", "Ink Tempest", "Ability", "ability", "epic", "ability_inktempest.png", 0, true, 31, ["STORM CLOUD", "68 / s", 13.6, "6.5 s", "5 s", "Q / 4"]),
  I("RainCloud", "Rain Cloud", "Ability", "ability", "common", "rain_cloud.png", 0, false, 0, ["—", "—", "—", "—", "—", "—"], { soon: true }),
  I("Splash", "Splash", "Ability", "ability", "common", "splash.png", 0, false, 0, ["—", "—", "—", "—", "—", "—"], { soon: true }),
];
// skins per gun (SKINS button): Default + the catalog's skins for it (Koi bundle + crate skins; there are no coin skins)
const K = (id, name, rar, owned, get, look) => ({ id, name, rar, owned, get, look });
export const SKINS = {
  InkAK: [
    K("InkAK", "Default", "common", true, null, ""),
    K("InkAK_RicePaper", "Rice Paper", "common", true, null, "sepia(.55) saturate(1.4) brightness(1.08)"),
    K("InkAK_Chalk", "Chalk", "common", true, null, "grayscale(1) brightness(1.25)"),
    K("InkAK_DripStripes", "Drip Stripes", "uncommon", false, "STREET PAINT", "sepia(1) hue-rotate(40deg) saturate(3)"),
    K("InkAK_TidePool", "Tide Pool", "rare", false, "KOI CRATE", "sepia(1) hue-rotate(150deg) saturate(3.2)"),
    K("InkAK_KoiPond", "Koi Pond", "legendary", false, "KOI CRATE", "sepia(1) hue-rotate(-20deg) saturate(4) brightness(1.05)"),
    K("InkAK_Wildstyle", "Wildstyle", "legendary", false, "STREET PAINT", "sepia(1) hue-rotate(250deg) saturate(3.5)"),
    K("InkAK_Koi", "Koi", "legendary", false, "BUNDLE", "sepia(1) hue-rotate(-35deg) saturate(5)"),
  ],
};
// Ability1 = the loadout's Special (as today); Ability2-3 have no abilities yet (the HUD shows your icons there)
export const DEFAULT_EQUIP = { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Ability1: "TidalSlam", Ability2: "RainCloud", Ability3: "Splash" };
