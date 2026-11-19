// captions.js — the plan captions over the mock-up (#cap): a lower-third panel naming each item (id chip + title + one
// line), an opening title card and a MOCK-UP badge. Same look as the earlier plan videos (fp_rework overlay.js).
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const outBack = (u, s = 1.2) => { u = clamp(u, 0, 1); return 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2); };
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
export const CAT = { SHOW: "#35d6ff", PLATE: "#ff9f1c", PLAYERS: "#b6f23a", RARITY: "#ff6fd1", MAP: "#ffcf3a", DATA: "#b48bff", CASES: "#cfd6e6", TODAY: "#8f97ad" };
const root = document.getElementById("cap");
let caps = [], els = [], title = null, titleEl = null, badgeEl = null, pos = "top";
function el(tag, cls, parent, html) { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; parent.appendChild(e); return e; }
export function reset(list, t, badge, where = "top") {
  root.innerHTML = ""; caps = list || []; title = t || null; pos = where;
  els = caps.map((c) => {
    const box = el("div", "capbox f", root); box.style.setProperty("--c", CAT[c.cat] || "#fff");
    if (c.bottom) { box.style.top = "auto"; box.style.bottom = "28px"; }
    if (c.right) { box.style.left = "auto"; box.style.right = "28px"; }
    if (c.w) box.style.width = c.w + "px";
    el("span", "chip", box, c.id || c.cat); el("span", "tt", box, c.title);
    if (c.line) el("div", "ln", box, c.line);
    return box;
  });
  if (badge !== false) {
    badgeEl = el("div", "badge f", root, `<i></i>MOCK-UP · ${badge || "TOP 3 SHOW"}`); badgeEl.style.setProperty("--c", CAT.SHOW);
  }
  if (title) {
    titleEl = el("div", "title f", root);
    const c = el("div", "cat", titleEl, title.cat || "SHOW"); titleEl.style.setProperty("--c", CAT[title.cat] || CAT.SHOW);
    el("div", "big", titleEl, title.title); if (title.sub) el("div", "sub", titleEl, title.sub);
    el("div", "foot", titleEl, "MOCK-UP for the Top 3 plan · three.js preview on Tidewater · Figma Top3 plates · stand-in avatars and names · no sound");
  } else titleEl = null;
}
export function draw(t) {
  caps.forEach((c, i) => {
    const e = els[i]; if (t < c.a - 0.01 || t > c.b + 0.35) { e.style.opacity = 0; return; }
    const inU = outBack((t - c.a) / 0.35), outU = clamp((t - c.b) / 0.3, 0, 1), al = (1 - outU) * clamp((t - c.a) / 0.15, 0, 1);
    e.style.opacity = al.toFixed(3); e.style.transform = `translateX(${((1 - inU) * (c.right ? 80 : -80)).toFixed(1)}px)`;
  });
  if (titleEl) {
    const dur = title.dur || 2.4; const a = 1 - clamp((t - dur) / 0.45, 0, 1); const inU = outCubic(t / 0.45);
    titleEl.style.opacity = a.toFixed(3); titleEl.style.transform = `translateY(${((1 - inU) * 30).toFixed(1)}px)`;
    if (badgeEl) badgeEl.style.opacity = t < dur ? 0 : 1;
  }
}
