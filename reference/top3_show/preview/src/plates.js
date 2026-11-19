// plates.js — the three Figma plates of the Top3 frame (Splatoon UI > InkShot > Top3, 1217:883) as DOM, plus their motion.
// Every layer of the orange goo plate ("Group 516") is the Figma SVG export at its Figma position, so the droplets can fly
// out on their own. Text = the frame's look: Fredoka Bold (FredokaOne here, as Roblox draws it), 0.54 px spacing, 2 px outside
// outline #0A0A12, hard 1.5 px shadow at 90 %. Place words: 1st gold, 2nd silver, 3rd bronze gradients (top to bottom).
import * as K from "./kit.js";
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const outBack = (u, s = 1.7) => { u = clamp(u, 0, 1); return 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2); };
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };

// the goo plate's layers (Figma metadata, px inside the 375 x 100 group), bottom to top
const GOO = [
  ["g516_1", 47.856, 0, 21.182, 18.889, "drop"], ["g516_3", 106.695, 16.667, 14.906, 10.0, "drop"], ["g516_10", 135.722, 74.445, 13.337, 11.111, "drop"],
  ["g516_7", 269.874, 24.444, 13.337, 10.0, "drop"], ["g516_8", 360.094, 46.667, 14.906, 12.222, "drop"],
  ["g516_2", 0, 10.0, 367.155, 90.0, "outline"], ["g516_11", 2.354, 11.112, 363.232, 87.778, "body"], ["g516_5", 40.795, 24.444, 313.807, 61.111, "bar"],
  ["g516_6", 47.856, 54.445, 102.612, 5.703, "wave"], ["g516_4", 47.856 + 19.925, 54.445 + 3.25, 75.988, 2.026, "wave"],
  ["g516_9", 44.718, 33.334, 303.609, 36.667, "barline"], ["g516_12", 3.922, 13.334, 357.74, 82.223, "gloss"],
];
export const PLATE_CX = 183.6, PLATE_CY = 55; // the outline's centre (the stat lines centre on it)
// FredokaOne (what Roblox draws) runs ~7 % wider than the frame's Fredoka Bold at one size: 0.93 keeps the Figma footprint
// ("137 Splatters" 151 px wide as drawn; measured 164 px at 25 px)
export const FS = 0.93;
export const GRAD = {
  gold: "linear-gradient(180deg, #ffe100, #eda600)",
  silver: "linear-gradient(180deg, #ffffff, #7c7c7c)",
  bronze: "linear-gradient(180deg, #ffcf55, #7b5301)",
};
// weapon-name colours by tier = ItemRarity (Shared.Config.ItemRarity, the HUD's tiers): the frame's top-to-bottom look with the
// tier's light stop on top and its mid stop below (Common FFFFFF > 9C9C9C ~ the frame's FFFFFF > 999999 as drawn); glow = the
// tier's one-ink Color. Effects: Common / Uncommon colour only, Rare one shine, Epic / Legendary shine + sparkles + glow,
// again every 3 s (the WeaponSlots cards' shimmer pick).
export const TIERS = {
  Common: { g: "linear-gradient(180deg, #ffffff, #999999)", glow: null, shine: 0, sparkle: 0, color: "#dee2ea" },
  Uncommon: { g: "linear-gradient(180deg, #70ff91, #00bc2c)", glow: null, shine: 0, sparkle: 0, color: "#3ee866" },
  Rare: { g: "linear-gradient(180deg, #6efff3, #0095ff)", glow: "#2caaff", shine: 1, sparkle: 0, color: "#2caaff" },
  Epic: { g: "linear-gradient(180deg, #ff00ee, #9900ff)", glow: "#c428ff", shine: 1, sparkle: 1, color: "#c428ff" },
  Legendary: { g: "linear-gradient(180deg, #ffea00, #ff8000)", glow: "#ffb000", shine: 1, sparkle: 2, color: "#ffb000" },
};
const fmt = (n) => Math.round(n).toLocaleString("en-US");

function el(tag, cls, parent, txt) { const e = document.createElement(tag); if (cls) e.className = cls; if (txt !== undefined) e.textContent = txt; if (parent) parent.appendChild(e); return e; }
function css(e, o) { for (const k in o) e.style[k] = o[k]; return e; }
// white outlined text (inline)
function wtext(parent, size) { const s = el("span", "f", parent); css(s, { display: "inline-block", position: "relative", fontSize: size + "px", color: "#fff", WebkitTextStroke: "4px #0a0a12", paintOrder: "stroke fill", letterSpacing: "0.54px" }); return s; }
// gradient outlined text (inline): an outline copy under a clipped gradient copy, plus a shine copy for sweeps
function gtext(parent, size, grad) {
  const w = el("span", "f", parent); css(w, { display: "inline-block", position: "relative", fontSize: size + "px", letterSpacing: "0.54px" });
  const o = el("span", "", w); css(o, { color: "#0a0a12", WebkitTextStroke: "4px #0a0a12" });
  const g = el("span", "", w); css(g, { position: "absolute", left: 0, top: 0, color: "transparent", WebkitBackgroundClip: "text", backgroundClip: "text", backgroundImage: grad });
  const sh = el("span", "", w); css(sh, { position: "absolute", left: 0, top: 0, color: "transparent", WebkitBackgroundClip: "text", backgroundClip: "text",
    backgroundImage: "linear-gradient(100deg, rgba(255,255,255,0) 42%, rgba(255,255,255,0.95) 50%, rgba(255,255,255,0) 58%)", backgroundSize: "300% 100%", backgroundRepeat: "no-repeat", opacity: 0 });
  const set = (t) => { o.textContent = t; g.textContent = t; sh.textContent = t; };
  return { w, o, g, sh, set, grad: (v) => (g.style.backgroundImage = v) };
}
const SPARK = (c) => `<svg viewBox="-10 -10 20 20" width="22" height="22" style="overflow:visible"><path d="M0,-9 C1,-2 2,-1 9,0 C2,1 1,2 0,9 C-1,2 -2,1 -9,0 C-2,-1 -1,-2 0,-9Z" fill="#fff" stroke="${c}" stroke-width="1.2"/></svg>`;

export class Plate {
  constructor(parent, rank) {
    this.rank = rank;
    this.e = el("div", "plate", parent);
    this.goo = el("div", "goo", this.e);
    this.layers = GOO.map(([f, x, y, w, h, kind]) => {
      const i = el("img", "", this.goo); i.src = `art/${f}.svg`; css(i, { left: x + "px", top: y + "px", width: w + "px", height: h + "px" });
      return { i, x, y, w, h, kind, cx: x + w / 2, cy: y + h / 2 };
    });
    // a gloss glint that sweeps across the plate (masked to the outline)
    this.glint = el("div", "", this.goo);
    css(this.glint, { position: "absolute", left: "0px", top: "10px", width: "367.155px", height: "90px", WebkitMaskImage: "url(art/g516_2.svg)", WebkitMaskSize: "100% 100%", maskImage: "url(art/g516_2.svg)", maskSize: "100% 100%", opacity: 0,
      background: "linear-gradient(100deg, rgba(255,255,255,0) 38%, rgba(255,255,255,0.55) 47%, rgba(255,255,240,0.85) 50%, rgba(255,255,255,0.55) 53%, rgba(255,255,255,0) 62%)", backgroundSize: "260% 100%", backgroundRepeat: "no-repeat", mixBlendMode: "screen" });
    // a soft glow behind the 1st plate (idle)
    this.halo = el("div", "", this.e); css(this.halo, { position: "absolute", left: "-40px", top: "-30px", width: "455px", height: "160px", borderRadius: "50%", opacity: 0, zIndex: -1,
      background: "radial-gradient(closest-side, rgba(255,214,40,0.55), rgba(255,170,0,0.18) 60%, rgba(255,170,0,0))" });
    // title row: place word + name, centred on the bar
    this.row = el("div", "", this.e); css(this.row, { position: "absolute", top: "34px", height: "36px", whiteSpace: "nowrap", filter: "drop-shadow(0 1.5px 0 rgba(10,10,18,0.9))", transformOrigin: "50% 55%" });
    this.place = gtext(this.row, 30 * FS, GRAD.gold); css(this.place.w, { verticalAlign: "baseline", transformOrigin: "50% 60%" });
    this.nameWrap = el("span", "", this.row); css(this.nameWrap, { display: "inline-block", marginLeft: "10px", verticalAlign: "baseline", position: "relative" });
    this.name = wtext(this.nameWrap, 25 * FS);
    // stat lines
    const line = (top) => { const d = el("div", "", this.e); css(d, { position: "absolute", left: "0px", width: "367px", top: top + "px", height: "30px", textAlign: "center", whiteSpace: "nowrap", filter: "drop-shadow(0 1.5px 0 rgba(10,10,18,0.9))", transformOrigin: "50% 50%" }); return d; };
    this.l1 = line(96); this.splats = wtext(this.l1, 25 * FS);
    this.l2 = line(137); this.life = gtext(this.l2, 25 * FS, GRAD.gold);
    this.l3 = line(178); this.using = wtext(this.l3, 25 * FS); this.using.textContent = "Using\u00a0"; this.weapon = gtext(this.l3, 25 * FS, TIERS.Common.g);
    css(this.weapon.w, { transformOrigin: "50% 60%" });
    this.plus = el("div", "f", this.e); css(this.plus, { position: "absolute", top: "120px", fontSize: "21px", color: "#ffe100", WebkitTextStroke: "4px #0a0a12", paintOrder: "stroke fill", whiteSpace: "nowrap", opacity: 0,
      filter: "drop-shadow(0 1.5px 0 rgba(10,10,18,0.9))" });
    this.sparks = Array.from({ length: 5 }, () => { const s = el("div", "", this.e); css(s, { position: "absolute", width: "22px", height: "22px", opacity: 0 }); return s; });
    this.botTag = null;
    this.data = null; this.layout = null;
  }
  setData(d) {
    this.data = d;
    this.place.set(d.place); this.place.grad(GRAD[d.metal]);
    this.name.textContent = d.name;
    this.weapon.set(`“${d.weapon}”`); this.weapon.grad((TIERS[d.tier] || TIERS.Common).g);
    for (const s of this.sparks) s.innerHTML = SPARK((TIERS[d.tier] || TIERS.Common).glow || "#fff");
    this.plus.textContent = `+${fmt(d.splats)}`;
    this.l2.style.display = d.lifetime == null ? "none" : "block";
    this.l3Y = d.lifetime == null ? 137 : 178; this.l3.style.top = this.l3Y + "px";
    this.layout = null;
  }
  measure() {
    // centre the title row on the bar the way the frame does (place word + 10 px + name, centred at x 170);
    // long names shrink to fit the bar (max 300 px)
    const w = this.row.offsetWidth;
    const maxW = 300; const k = w > maxW ? maxW / w : 1;
    this.layout = { w, k, left: 170 - (w * k) / 2 };
  }
  // state: { at: [x, y] screen point of the feet, t: seconds since this plate's reveal (≤ 0 hidden), exitT: seconds since exit,
  //          count: true to count the numbers up, idle: seconds of idle clock, tierFx: true }
  update(st) {
    const d = this.data; const e = this.e;
    if (!d || st.t <= 0) { e.style.opacity = 0; return; }
    if (!this.layout) this.measure();
    const L = this.layout; const t = st.t; const ts = st.ts ?? 4;
    const sc = st.scale || 1;
    e.style.left = (st.at[0] - 183.6) + "px"; e.style.top = (st.at[1] - 40) + "px";
    let ex = { s: 1, a: 1 }; if (st.exitT !== undefined && st.exitT > 0) ex = K.dry(st.exitT, 2.2);
    e.style.transform = `scale(${(sc * ex.s).toFixed(4)})`; e.style.opacity = ex.a;
    // P1 the goo plate splats on (InkSplat Splat at the ink look's 1/4 speed), then jelly-breathes
    const g = K.land(t, K.Presets.Splat, ts);
    let bx = 1, by = 1;
    const idle = Math.max(0, t - 1.2);
    if (idle > 0) { const w = Math.sin(idle * Math.PI * 2 * 0.8 + this.rank * 1.3) * 0.011 * smooth(idle / 0.6); bx = 1 + w; by = 1 - w; }
    this.goo.style.transform = `scale(${(g.s * bx).toFixed(4)}, ${(g.s * by).toFixed(4)}) rotate(${g.r.toFixed(2)}deg)`;
    this.goo.style.opacity = g.a;
    // P2 the five droplets fly out from under the plate to where the frame draws them
    for (const l of this.layers) {
      if (l.kind !== "drop") continue;
      const u = clamp((t - 0.08 - (l.cx % 7) * 0.012) / 0.34, 0, 1), k = outCubic(u);
      const dx = (PLATE_CX - l.cx) * (1 - k), dy = (PLATE_CY - l.cy) * (1 - k);
      const s = u <= 0 ? 0 : u < 0.7 ? lerp(0.3, 1.25, u / 0.7) : lerp(1.25, 1, (u - 0.7) / 0.3);
      const bob = idle > 0 ? Math.sin(idle * 2.1 + l.cx) * 1.2 : 0;
      l.i.style.transform = `translate(${dx.toFixed(2)}px, ${(dy + bob).toFixed(2)}px) scale(${s.toFixed(3)})`;
      l.i.style.opacity = u > 0 ? 1 : 0;
    }
    // gloss glint every 4 s once settled
    const gl = idle > 0.4 ? ((idle - 0.4) % 4) / 0.9 : 9;
    this.glint.style.opacity = gl < 1 ? 1 : 0; this.glint.style.backgroundPosition = `${lerp(130, -30, clamp(gl, 0, 1))}% 0`;
    // 1st: a slow gold glow behind
    this.halo.style.opacity = this.rank === 1 && idle > 0 ? (0.55 + 0.25 * Math.sin(idle * 2.4)) * smooth(idle / 0.5) : 0;
    // P3 the place word stamps in, then a metal shine sweeps across it
    const pr = K.land(t - 0.16, K.Presets.Stamp, 2);
    this.place.w.style.transform = `scale(${pr.s.toFixed(4)})`; this.place.w.style.opacity = pr.a;
    const shp = (t - 0.62) / 0.5; this.place.sh.style.opacity = shp > 0 && shp < 1 ? 1 : 0; this.place.sh.style.backgroundPosition = `${lerp(110, -10, clamp(shp, 0, 1))}% 0`;
    // P4 the name slides in
    const nu = outCubic((t - 0.26) / 0.3);
    this.nameWrap.style.transform = `translateX(${lerp(-22, 0, nu).toFixed(2)}px)`; this.nameWrap.style.opacity = clamp((t - 0.26) / 0.12, 0, 1);
    this.row.style.left = L.left + "px"; this.row.style.transform = `scale(${L.k})`; this.row.style.transformOrigin = "50% 55%";
    // P5 the lines drop in under the plate, one after another, and count up
    const lineIn = (div, t0) => { const u = (t - t0) / 0.28; div.style.opacity = clamp(u * 2, 0, 1); div.style.transform = `translateY(${lerp(-12, 0, outBack(u, 2.2)).toFixed(2)}px)`; return u; };
    const u1 = lineIn(this.l1, 0.44);
    const cu = st.count === false ? 1 : outCubic((t - 0.44) / 0.85);
    this.splats.textContent = `${fmt(d.splats * clamp(cu, 0, 1))} Splatters`;
    this.l1.style.transform += ` scale(${K.punch(t - 1.3, 1.12, 1.6).toFixed(4)})`;
    if (d.lifetime != null) {
      lineIn(this.l2, 0.58);
      const lu = st.count === false ? 1 : outCubic((t - 0.7) / 0.9);
      this.life.set(`${fmt(lerp(d.lifetime - d.splats, d.lifetime, clamp(lu, 0, 1)))} Lifetime`);
      this.l2.style.transform += ` scale(${K.punch(t - 1.62, 1.1, 1.6).toFixed(4)})`;
      // "+N" floats up from the line and fades
      const pu = (t - 0.72) / 1.0;
      if (pu > 0 && pu < 1 && st.count !== false) {
        const lw = this.l2.getBoundingClientRect().width;
        this.plus.style.opacity = (pu < 0.15 ? pu / 0.15 : 1 - Math.max(0, (pu - 0.6) / 0.4)).toFixed(3);
        this.plus.style.left = (183.6 + 98) + "px"; this.plus.style.top = (lerp(136, 112, outCubic(pu))) + "px";
        this.plus.style.transform = `scale(${K.punch(pu * 1.0, 1.25, 0.6).toFixed(3)})`;
      } else this.plus.style.opacity = 0;
    } else this.plus.style.opacity = 0;
    // P6 "Using" + the weapon name in its tier colour; Rare+ shine, Epic+ sparkles (and again every 3 s)
    lineIn(this.l3, 0.72);
    const wr = K.land(t - 0.84, K.Presets.Stamp, 2);
    const tier = TIERS[d.tier] || TIERS.Common;
    this.weapon.w.style.transform = `scale(${wr.s.toFixed(4)})`; this.weapon.w.style.opacity = wr.a;
    let shw = 9;
    if (tier.shine && st.tierFx !== false) { const a = t - 1.05; shw = a < 0 ? 9 : a < 0.55 ? a / 0.55 : ((a - 0.55) % 3) < 0.55 && tier.sparkle ? ((a - 0.55) % 3) / 0.55 : 9; }
    this.weapon.sh.style.opacity = shw <= 1 ? 1 : 0; this.weapon.sh.style.backgroundPosition = `${lerp(110, -10, clamp(shw, 0, 1))}% 0`;
    this.weapon.w.style.filter = tier.glow && t > 0.9 && st.tierFx !== false ? `drop-shadow(0 0 ${(5 + 3 * Math.sin(t * 3)).toFixed(1)}px ${tier.glow})` : "none";
    // sparkles around the weapon name
    const wb = this.weapon.w; const nx = wb.offsetLeft + this.l3.offsetLeft, nw = wb.offsetWidth;
    this.sparks.forEach((s, i) => {
      if (!tier.sparkle || st.tierFx === false) { s.style.opacity = 0; return; }
      const per = 1.6 + i * 0.37, a = t - 1.0 - i * 0.21; if (a < 0) { s.style.opacity = 0; return; }
      const ph = (a % per) / per; const sx = nx + ((i * 0.23 + 0.08) % 1) * nw + 16, sy = this.l3Y + (i % 2 ? -6 : 22) + (i === 2 ? 8 : 0);
      const k = Math.sin(ph * Math.PI); s.style.opacity = (ph < 0.5 ? k : k * 0.9).toFixed(3);
      s.style.left = (sx - 11) + "px"; s.style.top = (sy - 11) + "px"; s.style.transform = `scale(${(0.4 + 0.75 * k).toFixed(3)}) rotate(${(ph * 90).toFixed(1)}deg)`;
    });
  }
}
