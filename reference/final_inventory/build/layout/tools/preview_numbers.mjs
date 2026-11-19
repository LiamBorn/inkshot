// Pulls the pure geometry out of the preview engine (BOARD, touchGeom, rowLayout, the corner spots + OFF, the phone
// strip's bar) by slicing finalinventory.js's own source, and prints the numbers InventoryLayout must match (JSON).
// Usage: node preview_numbers.mjs <path to finalinventory.js>
import fs from "node:fs";
const src = fs.readFileSync(process.argv[2], "utf8");
const grab = (re, what) => { const m = src.match(re); if (!m) throw new Error("not found: " + what); return m[0]; };
const boardSrc = grab(/const BOARD = \{[\s\S]*?\n  \};/, "BOARD");
const touchSrc = grab(/function touchGeom\(W, H, kind, n = 10\) \{[\s\S]*?\n  \}\n  FI\.touchGeom/, "touchGeom").replace(/\n  FI\.touchGeom$/, "");
const rowSrc = grab(/function rowLayout\(k, amounts\) \{[\s\S]*?\n  \}/, "rowLayout");
const offSrc = grab(/const OFF = \[\[[^\n]*\];/, "OFF");
const spotsSrc = grab(/const spots = \(n\) => \{[\s\S]*?\]\]; \};/, "spots");
const barSrc = grab(/const vis = W, tot = G\.contentW, ww = [^;]*;/, "bar");
const env = new Function(`${boardSrc}\n${touchSrc}\n${rowSrc}\n${offSrc}\nreturn { BOARD, touchGeom, rowLayout, OFF };`)();
const { BOARD, touchGeom, rowLayout } = env;
const spotsFor = (G) => new Function("G", `${offSrc}\n${spotsSrc}\nreturn spots;`)(G);
const r = (v) => Math.round(v * 1000) / 1000;
const rb = (a) => a.map(r);
const out = { source: process.argv[2], bar: barSrc, modes: {} };
const geomFor = (kind, W, H, n) => (kind === "pc" ? BOARD : touchGeom(W, H, kind, n));
for (const [kind, W, H] of [["pc", 1920, 1080], ["tablet", 1067, 800], ["phone", 1097, 507], ["tablet", 1180, 820], ["phone", 932, 430]]) {
  const key = kind + "_" + W + "x" + H;
  const per = {};
  for (let n = 0; n <= 12; n++) {
    const G = geomFor(kind, W, H, n);
    const k = G.card.k;
    const slots = []; for (let i = 0; i < n; i++) slots.push(rb(G.slot(i)));
    const sp = n ? spotsFor(G)(n).map(rb) : [];
    per[n] = { slots, spots: sp, contentW: G.contentW != null ? r(G.contentW) : null, maxScroll: G.maxScroll != null ? r(G.maxScroll) : null };
  }
  const G = geomFor(kind, W, H, 7);
  out.modes[key] = {
    W, H, k: G.card.k, perRow: G.perRow, behind: G.behind, nameFs: G.nameFs, subFs: G.subFs, cntFs: G.cntFs,
    pop: { x: r(G.pop.x), y: r(G.pop.y), k: G.pop.k }, back: { box: rb(G.back.box), fs: r(G.back.fs) }, topbar: G.topbar.map(r), empty: rb(G.empty),
    cur: Object.fromEntries(Object.entries(G.cur).map(([c, v]) => [c, { hold: rb(v.hold), plus: rb(v.plus), num: rb(v.num), icon: rb(v.icon.slice(0, 4)) }])),
    stripY: G.stripY || null, per,
  };
}
out.rows = {};
for (const k of [1, 1.1, 1.14]) for (const am of [[], [1], [1, 3], [1, 5], [1, 5, 7], [1, 5, 10]]) {
  const xs = rowLayout(k, am); out.rows[k + ":" + am.join(",")] = Object.fromEntries(Object.entries(xs).map(([a, b]) => [a, r(b)]));
}
console.log(JSON.stringify(out, null, 1));
