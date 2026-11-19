// node model/run.cjs [current|recommended|both] -> prints the tables and writes plan/metrics_<name>.json
const fs = require("fs");
const path = require("path");
const M = require("./balance.cjs");

const ROOT = path.join(__dirname, "..");
const current = JSON.parse(fs.readFileSync(path.join(ROOT, "audit", "current.json"), "utf8"));

function fmt(v, d = 2) {
  if (v == null) return "-";
  if (typeof v === "number") return v.toFixed(d);
  return String(v);
}
function pad(s, n) { s = String(s); return s.length >= n ? s : s + " ".repeat(n - s.length); }

function print(name, cfg) {
  const r = M.report(cfg, { trials: Number(process.env.TRIALS || 2000), seed: 1, wobble: Number(process.env.WOBBLE || 0) });
  console.log(`\n================ ${name.toUpperCase()} ================`);
  console.log(pad("gun", 12), pad("body/head/limb", 15), pad("STK b/h", 8), pad("TTK body", 9), pad("TTK head", 9), pad("DPS", 6), pad("sustain", 8), pad("mag kills", 9), pad("ink/kill", 8), pad("range", 6), pad("eff", 5), "move");
  for (const id of M.GUNS) {
    const g = r.Guns[id];
    if (!g) continue;
    const z = g.Zones;
    const zs = g.Id === "InkShotgun" ? `${z.Body}x8/${z.Head}x8` : `${z.Body}/${z.Head}/${z.Limb}`;
    console.log(pad(g.Name, 12), pad(zs, 15), pad(`${g.Body.Shots}/${g.Head.Shots}`, 8), pad(fmt(g.Body.TTK), 9), pad(fmt(g.Head.TTK), 9), pad(fmt(g.BurstDPS, 0), 6), pad(fmt(g.SustainDPS, 0), 8), pad(fmt(g.MagKills, 1), 9), pad(fmt(g.InkPerBodyKill, 1), 8), pad(g.Range, 6), pad(g.EffectiveRange, 5), g.MoveSpeedFiring);
  }
  console.log("\nzoomed, chest aim: median TTK (s) by distance");
  console.log(pad("gun", 12), M.DISTANCES.map((d) => pad(d, 6)).join(""));
  for (const id of M.GUNS) {
    const g = r.Guns[id];
    if (!g) continue;
    console.log(pad(g.Name, 12), g.Ads.map((s) => pad(fmt(s.Median), 6)).join(""));
  }
  console.log("\nhip fire, chest aim: median TTK (s) by distance");
  for (const id of M.GUNS) {
    const g = r.Guns[id];
    if (!g) continue;
    console.log(pad(g.Name, 12), g.Hip.map((s) => pad(fmt(s.Median), 6)).join(""));
  }
  console.log("\nzoomed, head aim: median TTK (s) by distance");
  for (const id of M.GUNS) {
    const g = r.Guns[id];
    if (!g) continue;
    console.log(pad(g.Name, 12), g.AdsHead.map((s) => pad(fmt(s.Median), 6)).join(""));
  }
  console.log("\nzoomed chest aim: hit rate per round by distance");
  for (const id of M.GUNS) {
    const g = r.Guns[id];
    if (!g) continue;
    console.log(pad(g.Name, 12), g.Ads.map((s) => pad(fmt(s.HitRate * 100, 0), 6)).join(""));
  }
  console.log("\nwinner by distance (zoomed):", r.Winners.map((w) => `${w.d}:${M.SHORT[w.best] || "-"}`).join("  "));
  console.log("winner by distance (hip):   ", r.WinnersHip.map((w) => `${w.d}:${M.SHORT[w.best] || "-"}`).join("  "));
  console.log("\nabilities:", JSON.stringify(r.Abilities, (k, v) => (typeof v === "number" ? Math.round(v * 100) / 100 : v)));
  console.log("\ncombos:");
  for (const c of r.Combos) console.log(" ", pad(c.Name, 28), pad(c.Damage, 5), "left", pad(c.Left, 4), JSON.stringify(c.Finish));
  const out = path.join(ROOT, "plan", `metrics_${name}${process.env.WOBBLE ? "_w" + process.env.WOBBLE : ""}.json`);
  fs.writeFileSync(out, JSON.stringify(r, null, 1));
  return r;
}

const which = process.argv[2] || "current";
if (which === "current" || which === "both") print("current", current);
if (which === "recommended" || which === "both") {
  const S = require("./sheet.cjs");
  const rec = S.apply(current, S.values("Recommended", current));
  print("recommended", rec);
}
