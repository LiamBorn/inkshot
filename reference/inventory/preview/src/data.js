/* Crate data — mirrors the LIVE Shared.Config.CrateConfig (2026-10-12): 12 skins per crate (4 C, 3 U, 2 R, 1 E, 2 L),
   no Mythic, odds C/U/R/E/L. Copied from reference/skin_crates/preview/src/data.js with the Mythic skin moved to Legendary. */
// Crate + skin content used by the preview (mirrors PLAN.md §3–§4).
// Rarity colours follow Shared.Config.Rarity where it exists; Mythic is the proposed 6th tier.

const RARITY = {
  Common:    { order: 1, color: "#b4bac4", dark: "#5b6472", label: "COMMON" },     // Rarity.lua (180,186,196)
  Uncommon:  { order: 2, color: "#70d678", dark: "#2a7a35", label: "UNCOMMON" },   // (112,214,120)
  Rare:      { order: 3, color: "#5aa0ff", dark: "#1d4fa8", label: "RARE" },       // (90,160,255)
  Epic:      { order: 4, color: "#b86eff", dark: "#5a1fa0", label: "EPIC" },       // (184,110,255)
  Legendary: { order: 5, color: "#e86068", dark: "#8f1f2a", label: "LEGENDARY" },  // (232,96,104)
  Mythic:    { order: 6, color: "#ffc93d", dark: "#8a5a00", label: "MYTHIC" },     // NEW 6th tier (gold + rainbow shimmer)
};
const RARITY_ORDER = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"];

const GUNS = {
  InkAK: "Ink AK", InkBurstRifle: "Ink Burst Rifle", InkShotgun: "Ink Shotgun", InkSniper: "Ink Sniper",
  InkPistol: "Ink Pistol", InkRPG: "Ink RPG",
};

// Each crate: look (used by crate.js), odds (C/U/R/E/L/M, percent), 12 skins.
const CRATES = {
  StreetPaint: {
    name: "Street Paint Crate", short: "STREET PAINT", accent: "#c6ff3d", accent2: "#ff4fa3",
    odds: [52, 27, 13, 6, 2, 0],
    skins: [
      ["InkPistol", "Primer Grey", "Common", "paint:#8d929b:#5d6169"],
      ["InkShotgun", "Traffic Cone", "Common", "stripes:#ff7a1a:#ffffff:10"],
      ["InkBurstRifle", "Brick Red", "Common", "paint:#b5452f:#6e2216"],
      ["InkAK", "Chalk", "Common", "paint:#ecebe4:#a9a79c"],
      ["InkAK", "Drip Stripes", "Uncommon", "drips:#1f2430:#c6ff3d"],
      ["InkSniper", "Checker Tag", "Uncommon", "checker:#111111:#f4f4f4"],
      ["InkPistol", "Stencil", "Uncommon", "stencil:#2a2f3a:#ff4fa3"],
      ["InkShotgun", "Bubble Letters", "Rare", "bubbles:#ff4fa3:#3df0ff"],
      ["InkRPG", "Hazard Tape", "Rare", "stripes:#ffd400:#151515:14"],
      ["InkBurstRifle", "Throw-Up", "Epic", "graffiti:#7b2cff:#c6ff3d"],
      ["InkAK", "Wildstyle", "Legendary", "graffiti_anim:#ff4fa3:#3df0ff"],
      ["InkSniper", "Masterpiece", "Legendary", "rainbow_drip"],
    ],
  },
  NeonArcade: {
    name: "Neon Arcade Crate", short: "NEON ARCADE", accent: "#2ef2ff", accent2: "#ff38d1",
    odds: [45, 28, 15, 8, 4, 0],
    skins: [
      ["InkPistol", "Cabinet Black", "Common", "paint:#24242c:#0f0f14"],
      ["InkAK", "Button Blue", "Common", "paint:#2f6dff:#16348a"],
      ["InkShotgun", "Joystick Red", "Common", "paint:#e8323c:#7d1218"],
      ["InkSniper", "Token Gold", "Common", "paint:#d6a733:#7a5a12"],
      ["InkBurstRifle", "Scanline", "Uncommon", "scan:#13131c:#2ef2ff"],
      ["InkAK", "Pixel Camo", "Uncommon", "pixelcamo"],
      ["InkRPG", "Grid Runner", "Uncommon", "grid:#0d0d1a:#ff38d1"],
      ["InkShotgun", "Neon Tube", "Rare", "neon:#0b0b12:#2ef2ff"],
      ["InkPistol", "Holo Chip", "Rare", "holo"],
      ["InkSniper", "Synthwave", "Epic", "synth"],
      ["InkAK", "Hi-Score", "Legendary", "scan_anim:#0b0b12:#ff38d1"],
      ["InkBurstRifle", "Overclock", "Legendary", "glitch_anim"],
    ],
  },
  CosmicVault: {
    name: "Cosmic Vault Crate", short: "COSMIC VAULT", accent: "#ffd166", accent2: "#8a5cff",
    odds: [35, 30, 18, 11, 6, 0],
    skins: [
      ["InkPistol", "Moon Dust", "Common", "paint:#c9c6d6:#7f7b91"],
      ["InkShotgun", "Night Sky", "Common", "paint:#1d2350:#0b0e26"],
      ["InkAK", "Comet Grey", "Common", "paint:#7d8597:#40465a"],
      ["InkRPG", "Satellite", "Common", "paint:#f2f2f2:#9aa0ad"],
      ["InkBurstRifle", "Starfield", "Uncommon", "stars:#0d1030"],
      ["InkSniper", "Orbit Rings", "Uncommon", "orbits:#151a3d:#8a5cff"],
      ["InkPistol", "Aurora", "Uncommon", "aurora"],
      ["InkAK", "Meteorite", "Rare", "rock"],
      ["InkShotgun", "Gilded Comet", "Rare", "gold"],
      ["InkPistol", "Supernova", "Epic", "nova"],
      ["InkSniper", "Nebula", "Legendary", "nebula_anim"],
      ["InkAK", "Event Horizon", "Legendary", "horizon_anim"],
    ],
  },
};

// Proposal (PLAN §14): the Koi Crate holds the Koi Garden collection. Contents, odds and price are decision K1–K3.
CRATES.KoiCrate = {
  name: "Koi Crate", short: "KOI", accent: "#ff3b3b", accent2: "#fff3e2",
  odds: [35, 30, 18, 11, 6, 0],
  skins: [
    ["InkPistol", "River Stone", "Common", "paint:#8f96a3:#4c525e"],
    ["InkShotgun", "Bamboo", "Common", "stripes:#8fbf5a:#5d8a32:12"],
    ["InkAK", "Rice Paper", "Common", "paint:#efe6d2:#b9ab8c"],
    ["InkRPG", "Ink Wash", "Common", "paint:#3a3d48:#191b22"],
    ["InkBurstRifle", "Cherry Blossom", "Uncommon", "sakura"],
    ["InkSniper", "Tide", "Uncommon", "wave:#0f3a6b:#e8f6ff"],
    ["InkPistol", "Paper Lantern", "Uncommon", "lantern"],
    ["InkAK", "Tide Pool", "Rare", "wave:#0a5c6b:#bff7ff"],
    ["InkShotgun", "Lotus", "Rare", "lotus"],
    ["InkSniper", "Golden Carp", "Epic", "goldkoi"],
    ["InkAK", "Koi Pond", "Legendary", "koi_anim"],
    ["InkBurstRifle", "Dragon Gate", "Legendary", "dragon_anim"],
  ],
};

function skinsOf(crateId) {
  return CRATES[crateId].skins.map(([gun, name, rarity, look]) => ({ crate: crateId, gun, name, rarity, look }));
}
function findSkin(crateId, name) {
  return skinsOf(crateId).find((s) => s.name === name);
}
