// WEAPONS screen preview: the game screen (1920x1080 design canvas) and everything it does.
import { Stage, thumb } from "./stage.js";
import * as M from "./motion.js";
import { WEAPONS, ORDER, CATEGORIES, ABILITIES, ABILITY_ORDER, PASSIVES, PASSIVE_UNLOCKS, PASSIVE_SLOTS, sampleProfile, stats, MAX, fmt } from "./data.js";
import { SKINS, RARITY, RARITY_ORDER, CRATES } from "./gamedata.js";

const $ = (id) => document.getElementById(id);
const h = (tag, cls, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; return e; };
const screen = $("screen"), frame = $("frame");
function fit() { screen.style.transform = `scale(${frame.clientWidth / 1920})`; }
new ResizeObserver(fit).observe(frame); fit();
M.fxLayer($("fx"));

const INK = "#b2f02c";
const ink = (rgb) => `rgb(${rgb[0]},${rgb[1]},${rgb[2]})`;
const coinsFmt = (n) => Math.round(n).toLocaleString("en-US");
const ABILITY_ART = { wind: "art/ability_wind.webp", tornado: "art/ability_tornado.webp", potion: "art/ability_potion.webp" };
const SKULL = `<svg viewBox="0 0 24 24"><path d="M12 2C6.5 2 3 5.6 3 10.2c0 2.6 1.2 4.4 3 5.5V19a1.5 1.5 0 0 0 1.5 1.5H9V18h2v2.5h2V18h2v2.5h1.5A1.5 1.5 0 0 0 18 19v-3.3c1.8-1.1 3-2.9 3-5.5C21 5.6 17.5 2 12 2z" fill="#fff" stroke="#0a0712" stroke-width="2"/><circle cx="8.6" cy="10.6" r="2.4" fill="#0a0712"/><circle cx="15.4" cy="10.6" r="2.4" fill="#0a0712"/></svg>`;
const GLYPH = {
  reload: `<path d="M12 4a8 8 0 1 0 7.6 5.5" fill="none" stroke="#fff" stroke-width="3.4" stroke-linecap="round"/><path d="M14.5 2.5l6 2.6-3.6 5z" fill="#fff"/>`,
  grip: `<circle cx="12" cy="12" r="7" fill="none" stroke="#fff" stroke-width="3"/><path d="M12 1.5v6M12 16.5v6M1.5 12h6M16.5 12h6" stroke="#fff" stroke-width="3" stroke-linecap="round"/><circle cx="12" cy="12" r="2" fill="#fff"/>`,
  ammo: `<path d="M5 9c0-3 1.5-5 2.5-5S10 6 10 9v11H5z M10.5 9c0-3 1.5-5 2.5-5s2.5 2 2.5 5v11h-5z M16 9c0-3 1.5-5 2.5-5S21 6 21 9v11h-5z" fill="#fff"/>`,
  bolt: `<path d="M13.5 1.5L4 13.5h6.5L9 22.5l11-13h-7z" fill="#fff"/>`,
  scope: `<circle cx="12" cy="12" r="8.5" fill="none" stroke="#fff" stroke-width="3"/><path d="M12 6v12M6 12h12" stroke="#fff" stroke-width="2.4"/>`,
  cone: `<path d="M2 6l9 4.5v3L2 18z" fill="#fff"/><path d="M13 12h9" stroke="#fff" stroke-width="3" stroke-linecap="round"/><path d="M18 8l4 4-4 4" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>`,
  reach: `<path d="M2 12h15" stroke="#fff" stroke-width="3.4" stroke-linecap="round" stroke-dasharray="3 3.2"/><path d="M14 5l8 7-8 7z" fill="#fff"/>`,
  timer: `<circle cx="12" cy="13.5" r="8" fill="none" stroke="#fff" stroke-width="3"/><path d="M12 13.5V9M9 2.5h6" stroke="#fff" stroke-width="3" stroke-linecap="round"/>`,
  blast: `<path d="M12 1l2.4 6.3L21 5l-3.6 5.8L23 14l-6.6.7 1 6.8-5.4-4.3-5.4 4.3 1-6.8L1 14l5.6-3.2L3 5l6.6 2.3z" fill="#fff"/>`,
};
const TIER_COLORS = [["#7df3ff", "#2fd4f5", "#0f9bd0"], ["#e2b6ff", "#b86eff", "#7a2fd0"], ["#ffe877", "#ffd23a", "#f0a516"]];
const ROMAN = ["I", "II", "III"];

// ---- state ------------------------------------------------------------------------------------------------
let P = sampleProfile();
const S = { cat: "Primary", sel: { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Abilities: "InkTempest" }, preview: {}, confirm: null, confirmJob: null, focus: null, view: "weapons", busy: false };
const stage = new Stage($("gl"));
stage.onGrab = () => { const hint = $("hint"); if (hint.style.opacity !== "0") M.tween(0.4, (e) => (hint.style.opacity = 1 - e)); };

const loadout = () => P.loadouts[P.selected - 1];
const isAbilities = () => S.cat === "Abilities";
const itemsOf = (cat) => (cat === "Abilities" ? ABILITY_ORDER : ORDER.filter((id) => WEAPONS[id].slot === cat));
const owns = (id) => (ABILITIES[id] ? !ABILITIES[id].soon : !!P.owned[id]);
const slotOf = (id) => (ABILITIES[id] ? "Special" : WEAPONS[id].slot);
const isEquipped = (id) => loadout()[slotOf(id)] === id;
const equippedSkin = (id) => (isEquipped(id) && !ABILITIES[id] ? loadout().Skins[slotOf(id)] || "Default" : "Default");
const skinsOf = (gun) => {
  const list = SKINS.filter((s) => s.item === gun);
  const rank = (s) => RARITY_ORDER.indexOf(s.rarity);
  return list.sort((a, b) => (!!P.skins[b.id] - !!P.skins[a.id]) || (rank(b) - rank(a)) || a.order - b.order);
};
const skinById = (id) => SKINS.find((s) => s.id === id);
const previewSkin = (id) => S.preview[id] ?? equippedSkin(id);
const passivesOn = (id) => (P.passives[id] || []).map((pid) => PASSIVES[id].find((p) => p.id === pid)).filter(Boolean);
const unlockedTier = (id) => PASSIVE_UNLOCKS.filter((k) => (P.kills[id] || 0) >= k).length;
const kills = (id) => P.kills[id] || 0;

// ---- tabs ------------------------------------------------------------------------------------------------------
const tabEls = {};
function buildTabs() {
  const box = $("tabs");
  CATEGORIES.forEach((c, i) => {
    const t = h("div", "tab abs");
    t.style.left = 604 + i * 232 + "px";
    t.innerHTML = `<div class="face"><div class="gloss"></div><div class="bub"></div></div><img class="ico" alt=""><div class="lbl t-stroke">${c.label}</div><div class="count t-stroke"></div>`;
    t.addEventListener("click", () => selectCategory(c.id));
    M.hoverable(t);
    box.appendChild(t);
    tabEls[c.id] = t;
  });
}
function paintTabs() {
  for (const c of CATEGORIES) {
    const t = tabEls[c.id];
    t.classList.toggle("sel", S.cat === c.id);
    const eq = loadout()[c.id === "Abilities" ? "Special" : c.id];
    const ico = t.querySelector(".ico");
    ico.src = c.id === "Abilities" ? ABILITY_ART[ABILITIES[eq].icon] : thumb(eq, loadout().Skins[c.id] || null, { w: 124, h: 80 });
    const ids = itemsOf(c.id).filter((id) => !(ABILITIES[id] && ABILITIES[id].soon));
    t.querySelector(".count").textContent = `${ids.filter(owns).length}/${ids.length}`;
    t.querySelector(".dot-badge")?.remove();
    const alert = c.id !== "Abilities" && ids.some((id) => !owns(id) && P.coins >= WEAPONS[id].price);
    const fresh = c.id !== "Abilities" && ids.some((id) => skinsOf(id).some((s) => P.newSkins[s.id]));
    if (alert || fresh) { const b = h("div", "dot-badge t-stroke", "!"); t.appendChild(b); }
  }
}

// ---- loadout pips -------------------------------------------------------------------------------------------
function buildPips() {
  const box = $("pips");
  for (let i = 1; i <= 4; i++) {
    const p = h("div", "pip t-stroke", String(i));
    p.addEventListener("click", () => selectLoadout(i));
    M.hoverable(p, { scale: 1.08 });
    box.appendChild(p);
  }
}
function paintPips() { [...$("pips").querySelectorAll(".pip")].forEach((p, i) => p.classList.toggle("sel", P.selected === i + 1)); }
function selectLoadout(i) {
  if (P.selected === i) return;
  P.selected = i;
  const pip = $("pips").querySelectorAll(".pip")[i - 1];
  M.press(pip); M.burst(0, 0, 0, INK); paintPips();
  const r = pip.getBoundingClientRect(), sr = screen.getBoundingClientRect(), k = sr.width / 1920;
  M.spray((r.left + r.width / 2 - sr.left) / k, (r.top + r.height / 2 - sr.top) / k, "#2fd4f5", { count: 6, radius: 50, size: [8, 14] });
  // jump to what this loadout has equipped in the open category
  const eq = loadout()[isAbilities() ? "Special" : S.cat];
  S.preview = {};
  paintTabs();
  for (const c of CATEGORIES) M.punch(tabEls[c.id].querySelector(".ico"), 1.18, { scale: 3 });
  select(eq, { mode: eq === S.sel[S.cat] ? "none" : "swap", keepRows: false });
  notice(`Loadout ${i} selected: ${loadoutSummary()}`);
}
const loadoutSummary = () => { const l = loadout(); return [WEAPONS[l.Primary].name, WEAPONS[l.Secondary].name, WEAPONS[l.Utility].name, ABILITIES[l.Special].name].join(" · "); };

// ---- list rows ------------------------------------------------------------------------------------------------
function rowFor(id) {
  const r = h("div", "row");
  r.dataset.id = id;
  const ab = ABILITIES[id];
  if (ab) {
    r.innerHTML = `<img class="thumb" style="left:30px;width:100px;object-fit:contain;${ab.soon ? "filter:brightness(.45) grayscale(.6)" : ""}" src="${ABILITY_ART[ab.icon]}" alt=""><div class="name t-stroke">${ab.soon ? "???" : ab.name}</div><div class="sub">${ab.soon ? "New ability" : `${ab.cls} · ${kills(id)} kills`}</div>`;
    const chip = ab.soon ? h("div", "chip soon t-stroke", "SOON") : isEquipped(id) ? h("div", "chip eq t-stroke", "✓ EQUIPPED") : null;
    if (chip) r.appendChild(chip);
    if (ab.soon) r.classList.add("locked");
    return r;
  }
  const w = WEAPONS[id], own = owns(id);
  const img = h("img", "thumb"); img.alt = "";
  img.src = thumb(id, own ? equippedSkin(id) : null, { silhouette: !own, w: 300, h: 170 });
  r.appendChild(img);
  r.appendChild(h("div", "name t-stroke", w.name));
  r.appendChild(h("div", "sub", `${w.cls} · ${own ? kills(id) + " kills" : stats(id).rows[4].value.toLowerCase()}`));
  if (!own) {
    r.classList.add("locked");
    const can = P.coins >= w.price;
    r.appendChild(h("div", `chip price t-stroke${can ? "" : " cant"}`, `<img src="art/coin.webp" alt="">${coinsFmt(w.price)}`));
    const lock = h("img", "lock"); lock.src = "art/padlock.webp"; r.appendChild(lock);
    if (can) r.appendChild(h("div", "dot-badge t-stroke", "!"));
  } else if (isEquipped(id)) {
    r.appendChild(h("div", "chip eq t-stroke", "✓ EQUIPPED"));
    const ck = h("img", "check"); ck.src = "art/check.webp"; r.appendChild(ck);
  } else {
    r.appendChild(h("div", "chip kills t-stroke", `${SKULL.replace("<svg", '<svg width="18" height="18"')} ${kills(id)}`));
  }
  return r;
}
function renderRows({ animate = false } = {}) {
  const box = $("rows");
  const old = [...box.children];
  old.forEach((o, i) => M.dry(o, { delay: i * 0.02, scale: 2.5 }).then(() => o.remove()));
  const ids = itemsOf(S.cat);
  ids.forEach((id, i) => {
    const r = rowFor(id);
    r.style.top = i * 122 + "px";
    r.classList.toggle("sel", S.sel[S.cat] === id);
    r.addEventListener("click", () => { if (S.busy) return; M.press(r); if (S.sel[S.cat] !== id) select(id); });
    r.addEventListener("pointerenter", () => { if (!r.classList.contains("sel")) M.set(r, { s: 1.03 }); });
    r.addEventListener("pointerleave", () => M.set(r, { s: 1 }));
    box.appendChild(r);
    if (animate || old.length) { r.style.visibility = "hidden"; M.land(r, "Dot", { delay: (old.length ? 0.12 : 0) + i * 0.05, scale: animate ? 1 : 1.6 }); }
  });
  const ownedN = ids.filter((id) => owns(id) && !(ABILITIES[id] && ABILITIES[id].soon)).length;
  const total = ids.filter((id) => !(ABILITIES[id] && ABILITIES[id].soon)).length;
  $("listHead").textContent = `${CATEGORIES.find((c) => c.id === S.cat).label}  ${ownedN}/${total}`;
}
function refreshRow(id) {
  const old = $("rows").querySelector(`.row[data-id="${id}"]`);
  if (!old) return;
  const r = rowFor(id);
  r.style.top = old.style.top; r.className = old.className.replace(/locked/, "").trim(); if (!owns(id) && !ABILITIES[id]) r.classList.add("locked");
  r.classList.toggle("sel", S.sel[S.cat] === id);
  r.addEventListener("click", () => { if (S.busy) return; M.press(r); if (S.sel[S.cat] !== id) select(id); });
  old.replaceWith(r);
  return r;
}

// ---- selection ------------------------------------------------------------------------------------------------
function selectCategory(cat) {
  if (S.busy || cat === S.cat) return;
  const t = tabEls[cat];
  M.press(t);
  const { x, y } = centerOf(t);
  M.burst(x, y, 150, INK, { alpha: 0.75 });
  M.spray(x, y, INK, { count: 6, radius: 80, size: [10, 18] });
  S.cat = cat; S.confirm = null;
  paintTabs(); renderRows();
  select(S.sel[cat] || itemsOf(cat)[0]);
}
function select(id, { mode = "swap" } = {}) {
  S.sel[S.cat] = id; S.focus = null; cancelConfirm();
  for (const r of $("rows").children) r.classList.toggle("sel", r.dataset.id === id);
  const ab = ABILITIES[id];
  if (ab) {
    stage.show(null, null, { mode: "none" });
    showEmblem(ab);
  } else {
    hideEmblem();
    stage.show(id, previewSkin(id) === "Default" ? null : previewSkin(id), { locked: !owns(id), mode });
  }
  paintLock(id, mode !== "none");
  paintRibbon(id);
  renderCard(id, { animate: true });
  renderSkins(id, { animate: mode !== "none" });
}
function centerOf(el) {
  const r = el.getBoundingClientRect(), sr = screen.getBoundingClientRect(), k = sr.width / 1920;
  return { x: (r.left + r.width / 2 - sr.left) / k, y: (r.top + r.height / 2 - sr.top) / k, w: r.width / k, h: r.height / k };
}

// ---- stage overlays ------------------------------------------------------------------------------------------
function paintLock(id, animate) {
  const lock = $("lock");
  const locked = !ABILITIES[id] && !owns(id);
  if (!locked) { if (lock.style.visibility === "visible") M.dry(lock, { scale: 2 }); return; }
  lock.querySelector(".tag span").textContent = coinsFmt(WEAPONS[id].price);
  lock.style.visibility = "visible";
  if (animate) M.land(lock, "Splat", { delay: 0.45, scale: 1.5 }); else M.set(lock, { s: 1, o: 1, r: 0 });
}
let dripJob;
function oozeDrips() { // UiFx "Ooze": run 1.3 s to long, hang 0.4, pull 0.8 to short, rest 1.4 (3.9 s cycle)
  dripJob?.cancel?.();
  const drips = [...$("lock").querySelectorAll(".drip")];
  const delays = [0, 0.35, 0.2];
  dripJob = M.run((t) => {
    drips.forEach((d, i) => {
      const c = ((t - delays[i]) % 3.9 + 3.9) % 3.9;
      let k;
      if (c < 1.3) k = 1 + 0.55 * Math.sin((c / 1.3) * Math.PI / 2);
      else if (c < 1.7) k = 1.55;
      else if (c < 2.5) k = 1.55 - 0.85 * (1 - Math.cos(((c - 1.7) / 0.8) * Math.PI / 2));
      else k = 0.7 + 0.3 * Math.min(1, (c - 2.5) / 1.4);
      d.style.transform = `scaleY(${k})`;
    });
  });
}
oozeDrips();
function showEmblem(ab) {
  const e = $("emblem");
  e.querySelector(".art").src = ABILITY_ART[ab.icon];
  e.querySelector(".art").style.filter = ab.soon ? "brightness(.35) grayscale(.6) drop-shadow(0 6px 0 rgba(10,7,18,.6))" : "";
  e.querySelector(".q").style.display = ab.soon ? "block" : "none";
  e.style.visibility = "visible";
  M.land(e, "Splat", { scale: 1.6 });
  const { x, y } = { x: 520 + 440, y: 150 + 790 * 0.42 };
  M.burst(x, y + 40, 420, INK, { alpha: 0.35 });
  M.spray(x, y + 160, INK, { count: 10, radius: 160, up: true, gravity: 900 });
}
function hideEmblem() { const e = $("emblem"); if (e.style.visibility === "visible") e.style.visibility = "hidden"; }
function paintRibbon(id) {
  const rb = $("ribbon");
  const sk = !ABILITIES[id] && previewSkin(id) !== "Default" ? skinById(previewSkin(id)) : null;
  if (!sk) { if (rb.style.visibility === "visible") M.dry(rb, { scale: 3 }); return; }
  const rar = RARITY[sk.rarity];
  const ownedSkin = !!P.skins[sk.id];
  rb.style.background = `linear-gradient(180deg, ${ink(rar.color.map((c) => Math.min(255, c + 50)))}, ${ink(rar.color)})`;
  rb.innerHTML = `${ownedSkin ? "" : "PREVIEW · "}${sk.name.toUpperCase()} <span style="font-size:17px">${"★".repeat(rar.stars)}</span>`;
  rb.style.visibility = "visible";
  M.land(rb, "Stamp", { scale: 2, from: 1.4 });
}

// ---- info card ------------------------------------------------------------------------------------------------
function renderCard(id, { animate = false } = {}) {
  const ab = ABILITIES[id];
  const name = $("cName");
  name.textContent = ab ? (ab.soon ? "Coming soon" : ab.name.toUpperCase()) : WEAPONS[id].name.toUpperCase();
  name.style.fontSize = name.textContent.length > 13 ? "42px" : "50px";
  if (animate) M.land(name, "Stamp", { from: 1.3, scale: 2.2 });
  // chips
  const chips = $("cChips"); chips.innerHTML = "";
  chips.appendChild(h("div", "chip cls t-stroke", (ab ? ab.cls : WEAPONS[id].cls).toUpperCase()));
  if (!(ab && ab.soon)) {
    const kc = h("div", "chip kills skull t-stroke", `${SKULL}<span>0</span>&nbsp;KILLS`);
    chips.appendChild(kc);
    const k = kills(id);
    if (animate && k > 0) M.count(kc.querySelector("span"), 0, k, 0.6).then(() => M.punch(kc, 1.12, { scale: 3 }));
    else kc.querySelector("span").textContent = coinsFmt(k);
    if (animate) M.land(kc, "Dot", { delay: 0.08, scale: 2 });
  }
  const show = (el, on) => { el.style.display = on ? "" : "none"; };
  show($("mastery"), !ab); show($("passives"), !ab); show($("extra"), !ab); show($("cDesc"), !!ab); show($("usedin"), !!ab && !ab.soon);
  if (ab && !ab.soon) {
    const used = P.loadouts.map((l, i) => (l.Special === id ? i + 1 : 0));
    $("usedin").innerHTML = `<div class="t">IN YOUR LOADOUTS</div><div class="pills">${[1, 2, 3, 4].map((i) => `<div class="p t-stroke ${used.includes(i) ? "on" : ""}">${i}</div>`).join("")}</div>`;
  }
  if (ab) {
    $("cDesc").textContent = ab.desc;
    renderAbilityStats(ab, animate);
  } else {
    renderMastery(id, animate);
    renderStats(id, animate);
    renderPassives(id, animate);
  }
  paintAction(id, animate);
}
function renderMastery(id, animate) {
  const m = $("mastery");
  const k = kills(id), own = owns(id);
  const T = PASSIVE_UNLOCKS;
  let frac = 1;
  for (let i = 0; i < T.length; i++) if (k < T[i]) { const prev = i ? T[i - 1] : 0; frac = (i + (k - prev) / (T[i] - prev)) / T.length; break; }
  const next = T.find((t) => k < t);
  m.innerHTML = `<div class="lbl">MASTERY</div><div class="val t-stroke" style="--sw:4px;--sd:1px">${!own ? "Buy to start" : next ? `${k} / ${next} kills` : "MAXED"}</div><div class="track"><div class="fill"></div></div>` +
    T.map((t, i) => `<div class="node t-stroke ${own && k >= t ? "on" : ""}" style="left:${((i + 1) / T.length) * 100}%">${ROMAN[i]}</div>`).join("");
  const fill = m.querySelector(".fill");
  const target = own ? frac * 100 : 0;
  if (animate) M.tween(0.7, (e) => (fill.style.width = target * e + "%"), { delay: 0.25, ease: M.ease.outCubic }); else fill.style.width = target + "%";
}
function statRow(i, label, valueHtml, n, extraHtml = "") {
  const r = h("div", "stat" + (i % 2 === 0 ? " band" : ""));
  r.innerHTML = `<div class="l t-stroke">${label}</div>${valueHtml}${extraHtml}`;
  return r;
}
function renderStats(id, animate) {
  const box = $("stats"); box.innerHTML = "";
  const base = stats(id), cur = stats(id, passivesOn(id));
  cur.rows.forEach((row, i) => {
    let el;
    if (row.mode) {
      el = statRow(i, row.label, `<div class="mode t-stroke">${row.value}</div>`);
    } else {
      const b = base.rows[i];
      const delta = row.n && b.n && Math.abs(row.n - b.n) > 0.05 ? `<span class="delta t-stroke">+${fmt(row.n - b.n)}</span>` : "";
      el = statRow(i, row.label, `<div class="v t-stroke">${delta}<span class="num">${row.value}</span></div>`, row.n, row.note ? `<div class="note">${row.note}</div>` : `<div class="track"><i></i></div>`);
      const bar = el.querySelector(".track i");
      const pct = row.n ? Math.min(100, (row.n / MAX[row.key]) * 100) : 0;
      if (bar) {
        if (animate) M.tween(0.3, (e) => (bar.style.width = pct * e + "%"), { delay: 0.12 + i * 0.04 + 0.3, ease: M.ease.outBack(1.70158) });
        else bar.style.width = pct + "%";
      }
      const num = el.querySelector(".num");
      const v = parseFloat(row.value);
      if (animate && !isNaN(v) && /^[\d.]+/.test(row.value)) {
        const suffix = row.value.replace(/^[\d.]+/, "");
        const dec = /\./.test(row.value.split(" ")[0]) ? 1 : 0;
        M.count(num, 0, v, 0.35, (x) => (dec ? x.toFixed(1) : Math.round(x)) + suffix, M.ease.outCubic);
      }
    }
    box.appendChild(el);
    if (animate) { el.style.opacity = 0; M.tween(0.2, (e) => (el.style.opacity = e), { delay: 0.25 + i * 0.05 }); }
  });
  const extra = $("extra");
  extra.textContent = cur.extra;
  extra.style.color = cur.extra !== base.extra ? "#d6ff7a" : "";
}
function renderAbilityStats(ab, animate) {
  const box = $("stats"); box.innerHTML = "";
  box.style.top = "236px";
  if (ab.soon) { box.appendChild(statRow(0, "Slot", `<div class="v t-stroke">Ability ${ab === ABILITIES.Soon1 ? 2 : 3}</div>`)); return; }
  ab.rows.forEach(([l, v], i) => {
    const el = statRow(i, l, l === "Fire Mode" ? `<div class="mode t-stroke">${v.toUpperCase()}</div>` : `<div class="v t-stroke">${v}</div>`);
    box.appendChild(el);
    if (animate) { el.style.opacity = 0; M.tween(0.2, (e) => (el.style.opacity = e), { delay: 0.25 + i * 0.05 }); }
  });
}
function renderPassives(id, animate) {
  $("stats").style.top = "";
  const box = $("passives"); box.innerHTML = "";
  const list = PASSIVES[id], own = owns(id), tier = own ? unlockedTier(id) : 0, on = P.passives[id] || [];
  box.appendChild(h("div", "head t-stroke", `PASSIVE ABILITIES <span class="slots">${on.length}/${PASSIVE_SLOTS} equipped</span>`));
  const tiles = h("div", "ptiles");
  list.forEach((p, i) => {
    const t = h("div", "ptile");
    const unlocked = i < tier, equipped = on.includes(p.id);
    const [c1, c2, c3] = TIER_COLORS[i];
    t.innerHTML = `<div class="ring"></div><div class="orb" style="background:radial-gradient(circle at 35% 28%, ${c1}, ${c2} 55%, ${c3})"><svg viewBox="0 0 24 24">${GLYPH[p.icon]}</svg></div><div class="tier t-stroke">${ROMAN[i]}</div>`;
    if (!unlocked) {
      t.classList.add("locked");
      const need = PASSIVE_UNLOCKS[i], have = own ? Math.min(kills(id), need) : 0;
      t.querySelector(".ring").style.background = `conic-gradient(var(--lime2) ${(have / need) * 360}deg, rgba(10,7,18,.85) 0)`;
      t.querySelector(".ring").style.mask = t.querySelector(".ring").style.webkitMask = "radial-gradient(circle, transparent 46px, #000 47px)";
      const l = h("img", "lock"); l.src = "art/padlock.webp"; t.appendChild(l);
    }
    if (equipped) { t.classList.add("on"); const c = h("img", "check"); c.src = "art/check.webp"; t.appendChild(c); }
    t.addEventListener("pointerenter", () => focusPassive(id, i));
    t.addEventListener("click", () => togglePassive(id, i, t));
    tiles.appendChild(t);
    if (animate) { t.style.visibility = "hidden"; M.land(t, "Dot", { delay: 0.35 + i * 0.06, scale: 1.6 }); }
  });
  box.appendChild(tiles);
  box.appendChild(h("div", "pdesc", ""));
  focusPassive(id, S.focus ?? (on.length ? list.findIndex((p) => p.id === on[0]) : 0), false);
}
function focusPassive(id, i, mark = true) {
  if (mark) S.focus = i;
  const p = PASSIVES[id][i], own = owns(id), need = PASSIVE_UNLOCKS[i], k = kills(id);
  const tiles = [...$("passives").querySelectorAll(".ptile")];
  tiles.forEach((t, j) => t.classList.toggle("focus", j === i));
  const d = $("passives").querySelector(".pdesc");
  if (!own) d.innerHTML = `<b>${p.name.toUpperCase()}</b> — ${p.text}<br><span>Buy the gun, then get ${need} kills with it</span>`;
  else if (k < need) d.innerHTML = `<b>${p.name.toUpperCase()}</b> — ${p.text}<br><span>Unlocks at ${need} kills · ${need - k} to go</span>`;
  else d.innerHTML = `<b>${p.name.toUpperCase()}</b> — ${p.text}<br><span>${p.detail}</span>`;
}
function togglePassive(id, i, tile) {
  const p = PASSIVES[id][i];
  focusPassive(id, i);
  if (!owns(id) || i >= unlockedTier(id)) { M.wobble(tile); notice(!owns(id) ? "Buy the gun to start unlocking its passives" : `${PASSIVE_UNLOCKS[i] - kills(id)} more kills with the ${WEAPONS[id].name} unlock ${p.name}`); return; }
  const on = (P.passives[id] = P.passives[id] || []);
  const { x, y } = centerOf(tile);
  if (on.includes(p.id)) {
    on.splice(on.indexOf(p.id), 1);
    M.press(tile);
  } else {
    if (on.length >= PASSIVE_SLOTS) { M.wobble(tile); notice(`Only ${PASSIVE_SLOTS} passives per gun: take one off first`); return; }
    on.push(p.id);
    M.burst(x, y, 150, TIER_COLORS[i][1], { alpha: 0.8 });
    M.spray(x, y, TIER_COLORS[i][1], { count: 7, radius: 70, size: [9, 16] });
    notice(`${p.name} on: ${p.detail}`);
  }
  const keepFocus = S.focus;
  renderStats(id, false); renderPassives(id, false); S.focus = keepFocus; focusPassive(id, i);
  const t2 = $("passives").querySelectorAll(".ptile")[i];
  M.punch(t2, 1.18, { scale: 3 });
  for (const n of $("stats").querySelectorAll(".delta")) M.land(n, "Dot", { scale: 2 });
}

// ---- action button ----------------------------------------------------------------------------------------------
function actionState(id) {
  const ab = ABILITIES[id];
  if (ab) return ab.soon ? { kind: "soon", html: "SOON" } : isEquipped(id) ? { kind: "equipped", html: "EQUIPPED" } : { kind: "equip", html: "EQUIP" };
  const w = WEAPONS[id];
  const coin = `<img class="coin" src="art/coin.webp" alt="">`;
  if (!owns(id)) {
    if (S.confirm === id) return { kind: "confirm", html: `CONFIRM ${coin}${coinsFmt(w.price)}?` };
    if (P.coins >= w.price) return { kind: "buy", html: `BUY ${coin}${coinsFmt(w.price)}` };
    return { kind: "need", html: `NEED ${coin}${coinsFmt(w.price - P.coins)} MORE` };
  }
  const sk = previewSkin(id), eq = equippedSkin(id);
  if (sk !== "Default" && !P.skins[sk]) {
    const s = skinById(sk);
    return s.premium ? { kind: "robux", html: "GET IT IN THE TEST BUNDLE" } : { kind: "source", html: `FROM ${CRATES[s.crate].short.toUpperCase()} CRATE` };
  }
  if (isEquipped(id) && sk === eq) return { kind: "equipped", html: "EQUIPPED" };
  if (isEquipped(id)) return { kind: "equip", html: "EQUIP SKIN" };
  return { kind: "equip", html: "EQUIP" };
}
function paintAction(id, animate) {
  const a = $("action"), st = actionState(id);
  a.className = "action " + st.kind;
  a.querySelector(".txt").innerHTML = st.html;
  a.querySelector(".txt").style.display = "contents";
  if (animate) M.land(a, "Stamp", { delay: 0.3, from: 1.25, scale: 2 });
}
async function onAction() {
  const id = S.sel[S.cat]; if (S.busy) return;
  const a = $("action"), st = actionState(id);
  M.press(a);
  if (st.kind === "buy") {
    S.confirm = id; paintAction(id); M.punch(a, 1.08, { scale: 3 });
    const bar = a.querySelector(".timer i");
    S.confirmJob = M.tween(3, (e) => (bar.style.width = (1 - e) * 100 + "%"), { ease: M.ease.linear });
    S.confirmJob.then(() => { if (S.confirm === id) { S.confirm = null; paintAction(id); } });
    return;
  }
  if (st.kind === "confirm") return buy(id);
  if (st.kind === "need") {
    M.wobble(a);
    const plus = $("coins").querySelector(".add"); M.punch(plus, 1.25, { scale: 3 }); M.shine(plus, { strength: 0.9 });
    notice(`Need ${coinsFmt(WEAPONS[id].price - P.coins)} more coins: win matches and finish quests`);
    return;
  }
  if (st.kind === "equip") return equip(id);
  if (st.kind === "equipped") { M.punch(a, 1.05, { scale: 3 }); notice(`Already in Loadout ${P.selected}`); return; }
  if (st.kind === "source") { M.wobble(a); const s = skinById(previewSkin(id)); notice(`${s.name} (${s.rarity}) drops from the ${CRATES[s.crate].name}`); return; }
  if (st.kind === "robux") { M.punch(a, 1.06, { scale: 3 }); notice("Opens the TEST BUNDLE card (Robux)"); return; }
  if (st.kind === "soon") { M.wobble(a); notice("More abilities are coming: the Abilities bar keeps two slots for them"); }
}
function cancelConfirm() { S.confirm = null; S.confirmJob?.cancel?.(); }

async function buy(id) {
  S.busy = true; cancelConfirm();
  const a = $("action"), w = WEAPONS[id];
  a.className = "action buy"; a.querySelector(".txt").innerHTML = "BUYING...";
  await M.wait(0.45);
  // coins fly from the counter to the gun, the counter rolls down
  const from = centerOf($("coins").querySelector(".icon"));
  const to = { x: 520 + 440, y: 150 + 790 * 0.44 };
  const before = P.coins;
  P.coins -= w.price; P.owned[id] = true; P.kills[id] = P.kills[id] || 0; P.passives[id] = P.passives[id] || [];
  M.count($("coins").querySelector(".num"), before, P.coins, 0.6);
  M.punch($("coins"), 1.06, { scale: 3 });
  await M.coinFlight(from.x, from.y, to.x, to.y, { count: 9 });
  // the lock bubble pops, ink bursts, the silhouette floods with colour, the gun hops
  const lock = $("lock");
  M.tween(0.25, (e) => M.set(lock, { s: 1 + 0.4 * e, o: 1 - e }), { ease: M.ease.outQuad }).then(() => (lock.style.visibility = "hidden"));
  M.burst(to.x, to.y, 520, INK, { alpha: 0.85 });
  M.spray(to.x, to.y, INK, { count: 14, radius: 260, size: [16, 32] });
  M.spray(to.x, to.y, "#7df3ff", { count: 8, radius: 200, size: [10, 18] });
  stage.setLocked(false, { flood: true });
  stage.hop();
  M.stampWord("UNLOCKED!", to.x, 238, { size: 110, hold: 0.9 });
  await M.wait(0.35);
  const row = refreshRow(id);
  if (row) { M.punch(row, 1.08, { scale: 2 }); M.shine(row); }
  paintTabs();
  renderRows();
  renderCard(id, { animate: false });
  const act = $("action"); M.punch(act, 1.12, { scale: 2 }); M.shine(act.querySelector(".face"), { strength: 0.8 });
  notice(`${w.name} unlocked! Equip it, then get 10 kills for its first passive`);
  await M.wait(0.6);
  S.busy = false;
}
function equip(id) {
  const ab = ABILITIES[id], slot = slotOf(id), l = loadout();
  l[slot] = id;
  if (!ab) { const sk = previewSkin(id); l.Skins[slot] = sk === "Default" ? undefined : sk; }
  const a = $("action"); const c = centerOf(a);
  M.burst(c.x, c.y, 300, INK, { alpha: 0.8 });
  M.spray(c.x, c.y, INK, { count: 8, radius: 120 });
  paintAction(id); M.land(a, "Stamp", { from: 1.35, scale: 2.5 });
  renderRows();
  paintTabs();
  const tab = tabEls[ab ? "Abilities" : slot];
  M.punch(tab.querySelector(".ico"), 1.3, { scale: 2.5 }); M.shine(tab.querySelector(".face"));
  renderSkins(id, { animate: false });
  stage.ripple(); stage.splash(10, 0.8);
  notice(`Equipped in Loadout ${P.selected}`);
}

// ---- skins tray -------------------------------------------------------------------------------------------------
let stripOffset = 0;
function renderSkins(id, { animate = false } = {}) {
  const inner = $("stripInner"); inner.innerHTML = ""; stripOffset = 0; inner.style.transform = "translateX(0)";
  const empty = $("skinEmpty"); empty.textContent = "";
  const ab = ABILITIES[id];
  const list = ab ? [] : skinsOf(id);
  $("skinCount").textContent = ab ? "" : `${list.filter((s) => P.skins[s.id]).length + 1}/${list.length + 1}`;
  if (ab) { empty.textContent = "Abilities don't have skins. Kill effects and icons come later."; $("stripNext").style.display = $("stripPrev").style.display = "none"; return; }
  if (!list.length) { empty.textContent = `No skins for the ${WEAPONS[id].name} yet: they'll show up here.`; $("stripNext").style.display = $("stripPrev").style.display = "none"; return; }
  const all = [{ id: "Default", name: "Default", rarity: null }, ...list];
  all.forEach((s, i) => {
    const el = h("div", "skin");
    const rar = s.rarity ? RARITY[s.rarity] : null;
    const c = rar ? rar.color : [70, 60, 120];
    el.style.setProperty("--rc1", ink(c.map((v) => Math.round(v * 0.55))));
    el.style.setProperty("--rc2", ink(c));
    const ownedSkin = s.id === "Default" || !!P.skins[s.id];
    el.innerHTML = `<div class="tile"><img alt="" src="${thumb(id, s.id === "Default" ? null : s.id, { w: 160, h: 120 })}"></div>${rar ? `<div class="stars t-stroke">${"★".repeat(rar.stars)}</div>` : ""}<div class="nm t-stroke">${s.name}</div>`;
    if (!ownedSkin) { el.classList.add("locked"); const l = h("img", "lock"); l.src = "art/padlock.webp"; el.appendChild(l); }
    else if (equippedSkin(id) === s.id && isEquipped(id)) { const ck = h("img", "check"); ck.src = "art/check.webp"; el.appendChild(ck); }
    if (P.newSkins[s.id]) el.appendChild(h("div", "new t-stroke", "NEW"));
    if (previewSkin(id) === s.id) el.classList.add("sel");
    el.addEventListener("click", () => pickSkin(id, s.id, el));
    M.hoverable(el, { scale: 1.06 });
    inner.appendChild(el);
    if (animate) { el.style.visibility = "hidden"; M.land(el, "Dot", { delay: 0.3 + i * 0.03, scale: 2 }); }
  });
  const max = Math.max(0, all.length * 98 - 664);
  $("stripPrev").style.display = "none"; $("stripNext").style.display = max > 0 ? "flex" : "none";
  $("stripNext").onclick = () => { stripOffset = Math.min(max, stripOffset + 392); inner.style.transform = `translateX(${-stripOffset}px)`; $("stripPrev").style.display = "flex"; if (stripOffset >= max) $("stripNext").style.display = "none"; };
  $("stripPrev").onclick = () => { stripOffset = Math.max(0, stripOffset - 392); inner.style.transform = `translateX(${-stripOffset}px)`; $("stripNext").style.display = "flex"; if (stripOffset <= 0) $("stripPrev").style.display = "none"; };
}
function pickSkin(id, skinId, el) {
  if (S.busy) return;
  M.press(el);
  for (const n of $("stripInner").children) n.classList.toggle("sel", n === el);
  if (P.newSkins[skinId]) { delete P.newSkins[skinId]; el.querySelector(".new")?.remove(); paintTabs(); }
  if (previewSkin(id) === skinId) return;
  S.preview[id] = skinId;
  // the paint change: a skin-coloured splat lands over the gun, the look swaps under it
  const sk = skinById(skinId);
  const color = sk ? ink(sk.look.Ivory?.color || sk.look.Dark.color) : "#e9e5ff";
  const cx = 520 + 440, cy = 150 + 790 * 0.44;
  M.burst(cx, cy, 460, color, { alpha: 0.9 });
  M.spray(cx, cy, color, { count: 10, radius: 220, size: [14, 26] });
  M.wait(0.12).then(() => { stage.reskin(skinId === "Default" ? null : skinId); stage.setLocked(!owns(id)); });
  paintRibbon(id);
  paintAction(id, false); M.punch($("action"), 1.06, { scale: 3 });
}

// ---- notice line (Common.notice: in 0.15 s, hold 2.6 s, out 0.35 s) ----------------------------------------------------
let noticeJob;
function notice(text) {
  const n = $("notice");
  n.textContent = text;
  noticeJob?.cancel?.();
  const o0 = parseFloat(n.style.opacity || 0);
  noticeJob = M.run((t) => {
    n.style.opacity = t < 0.15 ? o0 + (1 - o0) * (t / 0.15) : t < 2.75 ? 1 : Math.max(0, 1 - (t - 2.75) / 0.35);
    return t >= 3.1;
  });
}

// ---- opening (OpenWipe + entrance) and the mini lobby ------------------------------------------------------------------
const SECTIONS = ["title", "tabs", "gems", "coins", "arsenal", "info", "skins", "back", "stageUi", "gl"];
async function playEntrance() {
  S.busy = true;
  for (const id of SECTIONS) $(id).style.visibility = "hidden";
  $("lock").style.visibility = "hidden"; hideEmblem();
  stage.show(null, null, { mode: "none" });
  await M.wait(0.05);
  for (const id of SECTIONS) { $(id).style.visibility = ""; M.set($(id), { s: 1, o: 1, r: 0, x: 0, y: 0 }); }
  const vis = (el) => { el.style.visibility = "hidden"; return el; };
  M.land(vis($("title")), "Splat", { sign: -1 });
  M.land(vis($("title").querySelector(".word")), "Stamp", { delay: 0.12 });
  Object.values(tabEls).forEach((t, i) => M.land(vis(t), "Dot", { delay: 0.15 + Math.abs(i - 1.5) * 0.05 }));
  M.land(vis($("arsenal")), "Panel", { delay: 0.2, from: 0.15, sign: -1 });
  M.land(vis($("info")), "Panel", { delay: 0.28, from: 0.15, sign: 1 });
  M.land(vis($("gems")), "Panel", { delay: 0.56, from: 0.15 });
  M.land(vis($("coins")), "Panel", { delay: 0.66, from: 0.15 });
  M.land(vis($("skins")), "Panel", { delay: 0.6, from: 0.15 });
  M.land(vis($("back")), "Dot", { delay: 0.3 });
  const coinsNum = $("coins").querySelector(".num");
  M.wait(0.9).then(() => M.count(coinsNum, 0, P.coins, 0.6));
  $("gems").querySelector(".num").textContent = "0";
  renderRows({ animate: false });
  [...$("rows").children].forEach((r, i) => { r.style.visibility = "hidden"; M.land(r, "Dot", { delay: 0.4 + i * 0.05 }); });
  await M.wait(0.36);
  const id = S.sel[S.cat];
  if (ABILITIES[id]) { showEmblem(ABILITIES[id]); } else stage.show(id, previewSkin(id) === "Default" ? null : previewSkin(id), { locked: !owns(id), mode: "surface" });
  M.burst(960, 150 + 790 * 0.82, 520, INK, { alpha: 0.6 });
  paintLock(id, true); paintRibbon(id);
  renderCard(id, { animate: true });
  renderSkins(id, { animate: true });
  $("hint").style.opacity = 1;
  await M.wait(1.2);
  S.busy = false;
}
// SplatWipe (the SPAWN wipe every menu opens with): five splats land, 0.35 s covered, a hole blasts open.
async function openWipe(then) {
  const w = h("div", "");
  Object.assign(w.style, { position: "absolute", inset: "0", zIndex: 60, pointerEvents: "none" });
  screen.appendChild(w);
  const spots = [[480, 300, 1100], [1440, 320, 1100], [960, 560, 1300], [420, 860, 1000], [1500, 860, 1000]];
  const splats = spots.map(([x, y, s], i) => {
    const el = h("div", "fx-burst", `<svg viewBox="0 0 100 100"><path d="M50 8c9 0 10 14 18 13s12-9 17-2-4 15 2 21 16 3 15 13-14 7-15 15 9 15 1 20-14-6-20 1-6 15-17 15-9-12-17-13-13 9-19 3 3-14-3-19-17-3-17-13 13-10 13-17-13-11-6-18 15 1 18-6-1-14 5-17 9 6 13 0 3-15 11-15z" fill="${INK}" stroke="#0a0712" stroke-width="1.2"/></svg>`);
    Object.assign(el.style, { left: x - s / 2 + "px", top: y - s / 2 + "px", width: s + "px", height: s + "px", visibility: "hidden" });
    w.appendChild(el);
    M.land(el, "Wipe", { delay: i * 0.045 * 4, sign: i % 2 ? 1 : -1 });
    return el;
  });
  M.spray(960, 540, INK, { count: 6, size: [24, 52], radius: 600, delay: 0.08 });
  const seal = h("div", ""); Object.assign(seal.style, { position: "absolute", inset: "0", background: INK, opacity: 0 }); w.appendChild(seal);
  await M.tween(0.15, (e) => (seal.style.opacity = e), { delay: 0.95 });
  splats.forEach((s) => s.remove());
  then?.();
  await M.wait(0.35);
  // the hole: a splat-shaped mask grows from the centre (cubic out), white rim flash
  const R0 = 110, R1 = 1300;
  await M.tween(0.88, (e) => { const r = R0 + (R1 - R0) * e; seal.style.mask = seal.style.webkitMask = `radial-gradient(circle at 50% 50%, transparent ${r}px, #000 ${r + 2}px)`; seal.style.boxShadow = `inset 0 0 0 ${8 * (1 - e)}px rgba(255,255,255,${0.95 * (1 - e)})`; }, { ease: M.ease.outCubic });
  w.remove();
}
// a tiny lobby (the live LobbyScreen hotbar) to show the renamed "Weapons" button
let lobbyEl;
function buildLobby() {
  lobbyEl = h("div", "");
  Object.assign(lobbyEl.style, { position: "absolute", inset: "0", zIndex: 50, display: "none" });
  const blobs = [["Weapons", "blob_blue", "hotbar_gun"], ["Inventory", "blob_red", "hb_inventory"], ["Shop", "blob_yellow", "hb_shop"], ["Gamemodes", "blob_orange", "hb_gamemodes"], ["Pass", "blob_purple", "hb_pass"]];
  lobbyEl.innerHTML = `<div style="position:absolute;inset:0;background:linear-gradient(180deg,#2f7fd8 0%,#4d98e3 25%,#8fc2ef 46%,#cfe2f4 52%,#b9c3d6 53%,#8f9ab3 75%,#6c7593 100%)"></div>
    <div style="position:absolute;left:505px;top:968px;width:910px;height:92px;border-radius:18px;background:rgba(21,16,41,.7);border:3px solid #0a0712"></div>
    <img src="art/spawn_jelly.webp" style="position:absolute;left:800px;top:765px;width:320px;height:147px" alt=""><div class="t-stroke" style="position:absolute;left:800px;top:800px;width:320px;text-align:center;font-size:62px;--sw:10px;--sd:4px">SPAWN</div>
    <div class="t-stroke" style="position:absolute;left:640px;top:560px;width:640px;text-align:center;font-size:30px;--sw:6px">The lobby's "Loadout" button is now "Weapons"</div>`;
  blobs.forEach(([name, blob, icon], i) => {
    const b = h("div", "");
    Object.assign(b.style, { position: "absolute", left: 540 + i * 176 + "px", top: 905 + "px", width: "150px", height: "150px", cursor: name === "Weapons" ? "pointer" : "default" });
    b.innerHTML = `<img src="art/${blob}.webp" style="position:absolute;left:18px;top:10px;width:114px;height:116px" alt=""><img src="art/${icon}.webp" style="position:absolute;left:10px;top:20px;width:130px;height:87px;object-fit:contain" alt=""><div class="t-stroke" style="position:absolute;left:-20px;right:-20px;top:104px;text-align:center;font-size:${name === "Gamemodes" ? 27 : 31}px;--sw:7px">${name}</div>`;
    if (name === "Weapons") {
      b.appendChild(Object.assign(h("div", "dot-badge t-stroke", "!"), { style: "right:8px;top:2px" }));
      M.hoverable(b, { scale: 1.1 });
      b.addEventListener("click", () => openFromLobby());
    }
    lobbyEl.appendChild(b);
  });
  screen.appendChild(lobbyEl);
}
async function openFromLobby() {
  if (S.busy) return;
  S.busy = true;
  await openWipe(() => { lobbyEl.style.display = "none"; S.view = "weapons"; });
  S.busy = false;
  await playEntrance();
}
async function backToLobby() {
  if (S.busy) return;
  S.busy = true;
  M.press($("back"));
  // exit: sections dry away (Back plays no wipe), the lobby pops back in
  const order = ["skins", "info", "arsenal", "tabs", "title", "gems", "coins", "back", "stageUi"];
  order.forEach((id, i) => M.dry($(id), { delay: i * 0.03, scale: 2.5 }));
  stage.show(null, null, { mode: "none" });
  await M.wait(0.45);
  lobbyEl.style.display = "block";
  for (const el of lobbyEl.children) { if (el.tagName === "DIV" && el.style.cursor !== undefined) M.land(el, "Dot", { scale: 2.5 }); }
  S.view = "lobby";
  S.busy = false;
}

// ---- boot -----------------------------------------------------------------------------------------------------------
function bind() {
  $("action").addEventListener("click", onAction);
  M.hoverable($("action"));
  $("back").addEventListener("click", backToLobby);
  M.hoverable($("back"), { scale: 1.05 });
  $("tryBtn").addEventListener("click", () => { M.press($("tryBtn")); notice("TEST FIRE opens the showroom room with this gun (Shoulder view, test shots)"); });
  M.hoverable($("tryBtn"));
  for (const id of ["gems", "coins"]) $(id).querySelector(".add").addEventListener("click", (e) => { M.wobble(e.currentTarget); notice(id === "gems" ? "Gems: soon" : "Buying coins: soon"); });
  // big faint ink splats on the backdrop (InkSplat.Art.Splats style), team ink
  const sp = $("splats");
  for (const [x, y, s, r] of [[300, 640, 520, 20], [1640, 420, 460, -30], [1180, 900, 380, 70]]) {
    sp.insertAdjacentHTML("beforeend", `<svg viewBox="0 0 100 100" style="left:${x - s / 2}px;top:${y - s / 2}px;width:${s}px;height:${s}px;transform:rotate(${r}deg)"><path d="M50 8c9 0 10 14 18 13s12-9 17-2-4 15 2 21 16 3 15 13-14 7-15 15 9 15 1 20-14-6-20 1-6 15-17 15-9-12-17-13-13 9-19 3 3-14-3-19-17-3-17-13 13-10 13-17-13-11-6-18 15 1 18-6-1-14 5-17 9 6 13 0 3-15 11-15z" fill="${INK}"/></svg>`);
  }
}
buildTabs(); buildPips(); buildLobby(); bind();
paintTabs(); paintPips();
$("coins").querySelector(".num").textContent = coinsFmt(P.coins);
// The page loads complete at rest: the entrance runs at 40x, then "Watch it open" replays the real thing.
document.fonts.ready.then(async () => { M.setSpeed(40); await playEntrance(); M.setSpeed(+(document.getElementById("spd")?.value || 1)); });

// ---- scenario API for the page controls -------------------------------------------------------------------------------
async function goto(cat, id, { skin } = {}) {
  if (S.view === "lobby") { lobbyEl.style.display = "none"; S.view = "weapons"; for (const s of SECTIONS) { $(s).style.visibility = ""; M.set($(s), { s: 1, o: 1, r: 0 }); } }
  while (S.busy) await M.wait(0.1);
  if (S.cat !== cat) { S.cat = cat; paintTabs(); renderRows(); }
  if (skin !== undefined) S.preview[id] = skin;
  select(id);
}
window.WeaponsUI = {
  replay: async () => { while (S.busy) await M.wait(0.1); if (S.view !== "lobby") { await backToLobby(); await M.wait(0.5); } openFromLobby(); },
  locked: () => goto("Primary", "InkShotgun"),
  buy: async () => { await goto("Primary", P.owned.InkShotgun ? "InkRPG" : "InkShotgun"); await M.wait(1.2); const id = S.sel[S.cat]; if (!owns(id) && P.coins >= WEAPONS[id].price) { await onAction(); await M.wait(0.8); await onAction(); } else notice("Not enough coins left in this demo: press Reset"); },
  poor: () => goto("Primary", "InkSniper"),
  skins: () => goto("Primary", "InkAK", { skin: "InkAK_KoiPond" }),
  passives: async () => { await goto("Primary", "InkBurstRifle"); await M.wait(1.0); const t = $("passives").querySelectorAll(".ptile")[0]; if (t) togglePassive("InkBurstRifle", 0, t); },
  abilities: () => goto("Abilities", "InkTempest"),
  utility: () => goto("Utility", "InkGrenade"),
  loadout2: async () => { await goto(S.cat, S.sel[S.cat]); selectLoadout(P.selected === 2 ? 1 : 2); },
  reset: async () => { P = sampleProfile(); S.preview = {}; S.cat = "Primary"; S.sel = { Primary: "InkAK", Secondary: "InkPistol", Utility: "InkGrenade", Abilities: "InkTempest" }; paintPips(); paintTabs(); $("coins").querySelector(".num").textContent = coinsFmt(P.coins); await goto("Primary", "InkAK"); renderRows(); notice("Demo profile reset"); },
  speed: (s) => M.setSpeed(s),
};
