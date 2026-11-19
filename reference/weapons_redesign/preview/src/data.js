// Weapons screen preview data. Numbers are copied from the WIP place on 2026-10-13:
// ReplicatedStorage.Shared.Config.WeaponConfig / SubWeaponConfig / SpecialConfig / ItemCatalog (prices),
// UIController.Catalog (descriptions). Stats use LobbyController.WeaponStats' formulas (stats() below).
// PASSIVES are the plan's proposal (nothing like them exists in the game yet).

export const CATEGORIES = [
  { id: "Primary", label: "PRIMARY" },
  { id: "Secondary", label: "SECONDARY" },
  { id: "Utility", label: "UTILITY" },
  { id: "Abilities", label: "ABILITIES" },
];

export const WEAPONS = {
  InkAK: {
    name: "Ink AK", slot: "Primary", cls: "Assault Rifle", price: 0, starter: true,
    desc: "Full-auto, no recoil: six body hits splat. Outrange shotguns; stay out of sniper lanes.",
    cfg: { Archetype: "Shooter", FireInterval: 0.1, Damage: 34, Range: 64,
      Magazine: { Size: 30, ReloadTime: 1.6, InkPerRound: 1 },
      Spread: { Ground: 5.5, BloomPerShot: 0.3 }, Zoom: { InTime: 0.2 } },
  },
  InkBurstRifle: {
    name: "Ink Burst Rifle", slot: "Primary", cls: "Burst Rifle", price: 1500,
    desc: "Long-reaching 3-round bursts: five hits splat. Outrange the AK; back off when shotguns close in.",
    cfg: { Archetype: "Shooter", FireInterval: 0.3, Damage: 40, Range: 77, Burst: { Shots: 3, ShotInterval: 0.07 },
      Magazine: { Size: 24, ReloadTime: 1.8, InkPerRound: 1.25 },
      Spread: { Ground: 3.2, BloomPerShot: 0.2 }, Zoom: { InTime: 0.22 } },
  },
  InkShotgun: {
    name: "Ink Shotgun", slot: "Primary", cls: "Shotgun", price: 2000,
    desc: "Eight pellets a pump: two close pumps splat. Ambush corners; never chase rifles in the open.",
    cfg: { Archetype: "Shooter", FireInterval: 0.6, Damage: 16, Range: 36, Zones: { Head: 1.5 },
      Pellets: { Count: 8, Cone: 7 }, Falloff: { Start: 13, End: 36, MinScale: 0.4 },
      Magazine: { Size: 6, ReloadTime: 2.2, InkPerRound: 5 }, Spread: { Ground: 1 }, Zoom: { InTime: 0.15 } },
  },
  InkSniper: {
    name: "Ink Sniper", slot: "Primary", cls: "Sniper", price: 3000,
    desc: "Charge and release: a charged head shot splats. Hold long lanes; pull your pistol up close.",
    cfg: { Archetype: "Charger", FireInterval: 0.35, Damage: 120, Range: 138, Charger: { ChargeTime: 0.55 },
      Magazine: { Size: 5, ReloadTime: 2.4, InkPerRound: 6 }, Zoom: { InTime: 0.25 } },
  },
  InkPistol: {
    name: "Ink Pistol", slot: "Secondary", cls: "Pistol", price: 0, starter: true,
    desc: "Semi-auto: seven body or four head hits splat. Fastest to move with; finish what your main started.",
    cfg: { Archetype: "Shooter", SemiAuto: true, FireInterval: 0.15, Damage: 32, Range: 59, SwitchTime: 0.3,
      Magazine: { Size: 12, ReloadTime: 1.1, InkPerRound: 1.5 }, Spread: { Ground: 2, BloomPerShot: 0.35 }, Zoom: { InTime: 0.15 } },
  },
  InkGrenade: {
    name: "Ink Grenade", slot: "Utility", cls: "Grenade", price: 0, starter: true, sub: true,
    desc: "Bounces, then bursts a second after landing (up to 140). Flush campers; costs half your ink.",
    cfg: { Blast: { DamageMax: 140, DamageMin: 40, Radius: 12 }, Fuse: 0.95, Throw: { Speed: 72 }, InkCost: 50 },
  },
  InkRPG: {
    name: "Ink RPG", slot: "Utility", cls: "Launcher", price: 3500,
    desc: "Slow rocket, big blast: a direct hit splats. Aim at feet and walls; reload behind cover.",
    cfg: { Archetype: "Blaster", FireInterval: 1.4, Damage: 150, Range: 98, Blaster: { SplashRadius: 10, Near: 90, Far: 25 },
      Projectile: { Lifetime: 1.2 }, Magazine: { Size: 1, ReloadTime: 2.0, InkPerRound: 25 }, Zoom: { InTime: 0.25 } },
  },
};

// Order inside a category (owned starters first, then by price, like ShopModel).
export const ORDER = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkGrenade", "InkRPG"];

// Specials (SpecialConfig) + the two ability slots the HUD already reserves (AbilityBar Ability2/3 = "soon").
export const ABILITIES = {
  InkTempest: {
    name: "Ink Tempest", cls: "Special", icon: "wind",
    desc: "Throw a storm cloud that rains ink for 6.5 s. Anyone under it takes 68 damage a second.",
    rows: [["Damage", "68 /s"], ["Area", "13.6 studs"], ["Lasts", "6.5 s"], ["Cooldown", "5 s"], ["Fire Mode", "Throw"]],
  },
  TidalSlam: {
    name: "Tidal Slam", cls: "Special", icon: "tornado",
    desc: "Leap up and slam down: 360 damage close in, 110 at the edge. You take a quarter damage while slamming.",
    rows: [["Damage", "360 → 110"], ["Area", "12.8 – 20.8 studs"], ["Armor", "×0.25 hits"], ["Cooldown", "5 s"], ["Fire Mode", "Slam"]],
  },
  Soon1: { name: "Coming soon", cls: "Ability", icon: "potion", soon: true, desc: "The Abilities bar already has two more slots. New abilities land here." },
  Soon2: { name: "Coming soon", cls: "Ability", icon: "potion", soon: true, desc: "The Abilities bar already has two more slots. New abilities land here." },
};
export const ABILITY_ORDER = ["InkTempest", "TidalSlam", "Soon1", "Soon2"];

// Proposed passives: 3 per weapon, unlocked by kills with that weapon (10 / 50 / 150), 2 equipped per weapon.
// `mods` are applied to the weapon's numbers (the plan's WeaponTuning layer) so the card can show the change.
export const PASSIVE_UNLOCKS = [10, 50, 150];
export const PASSIVE_SLOTS = 2;
export const PASSIVES = {
  InkAK: [
    { id: "QuickMag", name: "Quick Mag", icon: "reload", text: "Reloads 15% faster", detail: "Reload 1.6 s → 1.36 s", mods: [["Magazine.ReloadTime", "*", 0.85]] },
    { id: "SteadyGrip", name: "Steady Grip", icon: "grip", text: "Spray stays tighter", detail: "Bloom per shot −25%", mods: [["Spread.BloomPerShot", "*", 0.75]] },
    { id: "DeepMag", name: "Deep Mag", icon: "ammo", text: "+6 rounds per magazine", detail: "Magazine 30 → 36", mods: [["Magazine.Size", "+", 6]] },
  ],
  InkBurstRifle: [
    { id: "SnapBurst", name: "Snap Burst", icon: "bolt", text: "10% less time between bursts", detail: "Burst gap 0.3 s → 0.27 s", mods: [["FireInterval", "*", 0.9]] },
    { id: "TightGroup", name: "Tight Group", icon: "grip", text: "Bursts land closer together", detail: "Spread −25%", mods: [["Spread.Ground", "*", 0.75]] },
    { id: "QuickScope", name: "Quick Scope", icon: "scope", text: "Zooms in 40% faster", detail: "Zoom 0.22 s → 0.13 s", mods: [["Zoom.InTime", "*", 0.6]] },
  ],
  InkShotgun: [
    { id: "Choke", name: "Choke", icon: "cone", text: "Pellet cone 15% tighter", detail: "Cone 7° → 6°", mods: [["Pellets.Cone", "*", 0.85]] },
    { id: "SlugReach", name: "Slug Reach", icon: "reach", text: "Full damage 4 studs further", detail: "Falloff starts 13 → 17 studs", mods: [["Falloff.Start", "+", 4]] },
    { id: "FastPump", name: "Fast Pump", icon: "reload", text: "Reloads 15% faster", detail: "Reload 2.2 s → 1.87 s", mods: [["Magazine.ReloadTime", "*", 0.85]] },
  ],
  InkSniper: [
    { id: "HairTrigger", name: "Hair Trigger", icon: "bolt", text: "Charges 10% faster", detail: "Charge 0.55 s → 0.5 s", mods: [["Charger.ChargeTime", "*", 0.9]] },
    { id: "FastScope", name: "Fast Scope", icon: "scope", text: "Zooms in 40% faster", detail: "Zoom 0.25 s → 0.15 s", mods: [["Zoom.InTime", "*", 0.6]] },
    { id: "BoltOil", name: "Bolt Oil", icon: "reload", text: "Reloads 15% faster", detail: "Reload 2.4 s → 2.04 s", mods: [["Magazine.ReloadTime", "*", 0.85]] },
  ],
  InkPistol: [
    { id: "QuickDraw", name: "Quick Draw", icon: "bolt", text: "Pulls out twice as fast", detail: "Switch 0.3 s → 0.15 s", mods: [["SwitchTime", "*", 0.5]] },
    { id: "ExtendedClip", name: "Extended Clip", icon: "ammo", text: "+4 rounds per magazine", detail: "Magazine 12 → 16", mods: [["Magazine.Size", "+", 4]] },
    { id: "SteadyAim", name: "Steady Aim", icon: "grip", text: "Spread 30% tighter", detail: "Spread 2° → 1.4°", mods: [["Spread.Ground", "*", 0.7]] },
  ],
  InkGrenade: [
    { id: "LongThrow", name: "Long Throw", icon: "reach", text: "Throws 12% further", detail: "Throw speed 72 → 81", mods: [["Throw.Speed", "*", 1.12]] },
    { id: "ShortFuse", name: "Short Fuse", icon: "timer", text: "Bursts 25% sooner", detail: "Fuse 0.95 s → 0.71 s", mods: [["Fuse", "*", 0.75]] },
    { id: "BigSplash", name: "Big Splash", icon: "blast", text: "Blast 10% wider", detail: "Blast radius 12 → 13.2 studs", mods: [["Blast.Radius", "*", 1.1]] },
  ],
  InkRPG: [
    { id: "BigBang", name: "Big Bang", icon: "blast", text: "Blast 12% wider", detail: "Splash radius 10 → 11.2 studs", mods: [["Blaster.SplashRadius", "*", 1.12]] },
    { id: "HotLoader", name: "Hot Loader", icon: "reload", text: "Reloads 15% faster", detail: "Reload 2.0 s → 1.7 s", mods: [["Magazine.ReloadTime", "*", 0.85]] },
    { id: "LongFlight", name: "Long Flight", icon: "reach", text: "Rockets fly 20% further", detail: "Range 98 → 118 studs", mods: [["Projectile.Lifetime", "*", 1.2], ["Range", "*", 1.2]] },
  ],
};

// A sample player (the preview starts here; every action edits it).
export function sampleProfile() {
  return {
    coins: 2450, gems: 0, level: 7,
    owned: { InkAK: true, InkPistol: true, InkGrenade: true, InkBurstRifle: true },
    kills: { InkAK: 128, InkBurstRifle: 37, InkPistol: 64, InkGrenade: 21, InkShotgun: 0, InkSniper: 0, InkRPG: 0, InkTempest: 19, TidalSlam: 7 },
    skins: { InkAK_Chalk: true, InkAK_PixelCamo: true, InkAK_KoiPond: true, InkPistol_PrimerGrey: true, InkBurstRifle_BrickRed: true },
    newSkins: { InkAK_KoiPond: true },
    passives: { InkAK: ["QuickMag", "SteadyGrip"], InkPistol: ["QuickDraw"], InkBurstRifle: [], InkGrenade: ["LongThrow"] },
    selected: 1,
    loadouts: [
      { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Special: "InkTempest", Skins: { Primary: "InkAK_PixelCamo" } },
      { Primary: "InkBurstRifle", Secondary: "InkPistol", Utility: "InkGrenade", Special: "TidalSlam", Skins: { Primary: "InkBurstRifle_BrickRed" } },
      { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Special: "InkTempest", Skins: {} },
      { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Special: "TidalSlam", Skins: {} },
    ],
  };
}

// ---- stats (LobbyController.WeaponStats, plus passives through applyMods) ----
const clone = (o) => JSON.parse(JSON.stringify(o));
export function applyMods(cfg, passives) {
  const c = clone(cfg);
  for (const p of passives || []) for (const [path, op, v] of p.mods) {
    const keys = path.split("."); let o = c;
    for (let i = 0; i < keys.length - 1; i++) o = o[keys[i]] = o[keys[i]] || {};
    const k = keys[keys.length - 1];
    if (typeof o[k] !== "number") continue;
    o[k] = op === "*" ? o[k] * v : o[k] + v;
  }
  return c;
}
export const fmt = (v) => (Math.abs(v - Math.round(v)) < 0.05 ? String(Math.round(v)) : v.toFixed(1));
export const n2 = (v) => String(+v.toFixed(2));
export function fireRate(c) {
  if (!c.FireInterval) return null;
  if (c.Burst) return c.Burst.Shots / ((c.Burst.Shots - 1) * c.Burst.ShotInterval + c.FireInterval);
  if (c.Archetype === "Charger") return 1 / (c.Charger.ChargeTime + c.FireInterval);
  return 1 / c.FireInterval;
}
export function fireMode(c, sub) {
  if (sub) return "Throw";
  if (c.SemiAuto) return "Semi";
  if (c.Burst) return "Burst";
  if (c.Pellets) return "Pump";
  if (c.Archetype === "Charger") return "Charge";
  if (c.Archetype === "Blaster") return "Single";
  return "Auto";
}
// The five stats the request names + the small "extra" line. Numbers for the bars are normalised by MAX.
export function stats(id, passives) {
  const w = WEAPONS[id];
  const c = applyMods(w.cfg, passives);
  if (w.sub) {
    return {
      rows: [
        { key: "dps", label: "Damage Per Second", value: "—", n: 0, note: "Blasts deal burst damage" },
        { key: "dmg", label: "Damage", value: `${fmt(c.Blast.DamageMax)} → ${fmt(c.Blast.DamageMin)}`, n: c.Blast.DamageMax },
        { key: "head", label: "Head Damage", value: "—", n: 0, note: "Blasts ignore headshots" },
        { key: "rate", label: "Fire Rate", value: "2 / tank", n: 0 },
        { key: "mode", label: "Fire Mode", value: "THROW", mode: "Throw" },
      ],
      extra: `Fuse ${n2(c.Fuse)} s · Blast ${n2(c.Blast.Radius)} studs · ${fmt(c.InkCost)} ink a throw`,
    };
  }
  const pellets = c.Pellets ? c.Pellets.Count : 1;
  const rate = fireRate(c);
  const dps = c.Damage * pellets * rate;
  const head = c.Archetype === "Blaster" ? c.Damage : Math.max(1, Math.floor(c.Damage * ((c.Zones && c.Zones.Head) || 1.75) + 0.5));
  const mode = fireMode(c, false);
  const reserve = Math.floor(100 / c.Magazine.InkPerRound + 1e-6);
  return {
    rows: [
      { key: "dps", label: "Damage Per Second", value: fmt(dps), n: dps },
      { key: "dmg", label: "Damage", value: fmt(c.Damage) + (pellets > 1 ? ` ×${pellets}` : ""), n: c.Damage * pellets },
      { key: "head", label: "Head Damage", value: fmt(head) + (pellets > 1 ? ` ×${pellets}` : ""), n: head * pellets },
      { key: "rate", label: "Fire Rate", value: `${fmt(rate)} /s`, n: rate },
      { key: "mode", label: "Fire Mode", value: mode.toUpperCase(), mode },
    ],
    extra: `Mag ${Math.round(c.Magazine.Size)} | ${reserve} · Reload ${n2(c.Magazine.ReloadTime)} s · Range ${fmt(c.Range)} studs`,
  };
}
// Bar scale: the best value of each stat across the arsenal (computed once, defaults without passives).
export const MAX = (() => {
  const m = { dps: 0, dmg: 0, head: 0, rate: 0 };
  for (const id of ORDER) for (const r of stats(id).rows) if (r.n && m[r.key] !== undefined) m[r.key] = Math.max(m[r.key], r.n);
  return m;
})();
