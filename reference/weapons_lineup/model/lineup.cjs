// Scratch: run the InkShot balance duel model (reference/weapon_balance/model) with the proposed new guns.
// Nothing is written to the project. Usage: node model/lineup.cjs [modelDir] (default: ../weapon_balance/model)
const path = require("path");
const fs = require("fs");
const dir = path.resolve(process.argv[2] || path.join(__dirname, "..", "..", "weapon_balance", "model"));
const M = require(path.join(dir, "balance.cjs"));
const S = require(path.join(dir, "sheet.cjs"));
const current = JSON.parse(fs.readFileSync(path.join(dir, "..", "audit", "current.json"), "utf8"));
const cfg = S.apply(current, S.values("Recommended", current)); // = the live BalanceConfig plan values
const W = cfg.WeaponConfig.Weapons;
const proj = (range, speed, life, radius) => ({ Speed: speed, StraightTime: range / speed, Gravity: 100, Drag: 0.5, Lifetime: life, Radius: radius || 0.6, BallisticSolve: true });
const paint = W.InkAK.Paint;
W.InkSMG = {
  Id: "InkSMG", DisplayName: "Ink SMG", Archetype: "Shooter", Slot: "Primary",
  Range: 44, FireInterval: 0.067, Damage: 29, InkCost: 0.8,
  Falloff: { Start: 18, End: 44, MinScale: 0.6 },
  Magazine: { Size: 32, ReloadTime: 1.5, InkPerRound: 0.8 },
  MoveSpeedFiring: 21, Recoil: 0, Projectile: proj(44, 150, 0.6),
  Spread: { Ground: 6.5, Air: 10, FirstShotScale: 0.5, BloomPerShot: 0.22, BloomRecoveryTime: 0.25 },
  Paint: paint, Zoom: { FovKick: -14, Boom: -6, SpreadScale: 0.55, InTime: 0.15, MoveSpeed: 17 },
};
W.InkMinigun = { // spin-up not modelled: these are TTKs once spun (add SpinUp 0.45 s for a cold start)
  Id: "InkMinigun", DisplayName: "Ink Minigun", Archetype: "Shooter", Slot: "Primary",
  Range: 60, FireInterval: 0.055, Damage: 19, InkCost: 0.4,
  Magazine: { Size: 100, ReloadTime: 3.4, InkPerRound: 0.4 },
  MoveSpeedFiring: 11, Recoil: 0, Projectile: proj(60, 170, 0.75),
  Spread: { Ground: 4.5, Air: 9, FirstShotScale: 0.7, BloomPerShot: 0.08, BloomRecoveryTime: 0.5 },
  Paint: paint, Zoom: { FovKick: -12, Boom: -5, SpreadScale: 0.6, InTime: 0.3, MoveSpeed: 9 },
};
W.InkRevolver = {
  Id: "InkRevolver", DisplayName: "Ink Revolver", Archetype: "Shooter", Slot: "Secondary", SemiAuto: true,
  Range: 72, FireInterval: 0.42, Damage: 70, InkCost: 3,
  Magazine: { Size: 6, ReloadTime: 2.0, InkPerRound: 3 },
  MoveSpeedFiring: 19, Recoil: 0, Projectile: proj(72, 220, 0.7),
  Spread: { Ground: 1.0, Air: 4, FirstShotScale: 0.3, BloomPerShot: 0.9, BloomRecoveryTime: 0.45 },
  Paint: paint, Zoom: { FovKick: -18, Boom: -7, SpreadScale: 0.4, InTime: 0.18, MoveSpeed: 15 },
};
W.InkShorty = {
  Id: "InkShorty", DisplayName: "Ink Shorty", Archetype: "Shooter", Slot: "Secondary",
  Range: 20, FireInterval: 0.45, Damage: 18, InkCost: 6, Zones: { Head: 1.2 },
  Falloff: { Start: 7, End: 20, MinScale: 0.3 },
  Magazine: { Size: 2, ReloadTime: 1.7, InkPerRound: 6 },
  MoveSpeedFiring: 21.6, Recoil: 0.014,
  Projectile: { Speed: 160, StraightTime: 0.125, Gravity: 100, Drag: 2.2, Lifetime: 0.18, Radius: 0.5, BallisticSolve: false },
  Spread: { Ground: 1, Air: 3, FirstShotScale: 1, BloomPerShot: 0, BloomRecoveryTime: 0.28 },
  Pellets: { Count: 6, Cone: 9, VerticalScale: 0.7 },
  Paint: paint, Zoom: { FovKick: -8, Boom: -4, SpreadScale: 0.6, PelletScale: 0.8, InTime: 0.12, MoveSpeed: 18 },
};
for (const id of ["InkSMG", "InkMinigun"]) { M.GUNS.push(id); M.PRIMARIES.push(id); }
for (const id of ["InkRevolver", "InkShorty"]) M.GUNS.push(id);
Object.assign(M.SHORT, { InkSMG: "SMG", InkMinigun: "Minigun", InkRevolver: "Revolver", InkShorty: "Shorty" });
const wob = Number(process.env.WOBBLE || 0.75);
const r = M.report(cfg, { trials: Number(process.env.TRIALS || 1500), seed: 1, wobble: wob });
const f = (v, d = 2) => (v == null ? "-" : typeof v === "number" ? v.toFixed(d) : String(v));
const p = (s, n) => { s = String(s); return s.length >= n ? s : s + " ".repeat(n - s.length); };
console.log(`aim error ${wob} deg, ${r.World.HP} HP`);
console.log(p("gun", 10), p("b/h/l dmg", 12), p("STK b/h", 8), p("TTK b", 7), p("TTK h", 7), p("DPS", 5), p("mag kills", 9), p("move", 5));
for (const id of M.GUNS) { const g = r.Guns[id]; if (!g) continue; const z = g.Zones;
  console.log(p(M.SHORT[id], 10), p(`${z.Body}/${z.Head}/${z.Limb}`, 12), p(`${g.Body.Shots}/${g.Head.Shots}`, 8), p(f(g.Body.TTK), 7), p(f(g.Head.TTK), 7), p(f(g.BurstDPS, 0), 5), p(f(g.MagKills, 1), 9), g.MoveSpeedFiring); }
console.log("\nzoomed, chest aim: median TTK (s) by distance (- = no kill in 6 s)");
console.log(p("gun", 10), M.DISTANCES.map((d) => p(d, 6)).join(""));
for (const id of M.GUNS) { const g = r.Guns[id]; if (!g) continue; console.log(p(M.SHORT[id], 10), g.Ads.map((s) => p(f(s.Median), 6)).join("")); }
console.log("\nhip fire, chest aim: median TTK (s)");
for (const id of M.GUNS) { const g = r.Guns[id]; if (!g) continue; console.log(p(M.SHORT[id], 10), g.Hip.map((s) => p(f(s.Median), 6)).join("")); }
console.log("\nwinner by distance (zoomed):", r.Winners.map((w) => `${w.d}:${M.SHORT[w.best] || "-"}`).join("  "));
console.log("winner by distance (hip):   ", r.WinnersHip.map((w) => `${w.d}:${M.SHORT[w.best] || "-"}`).join("  "));
// (tables only; no file output)
