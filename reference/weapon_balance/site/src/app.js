/* InkShot Weapon Balance: the page logic. The model (BalanceModel) and the sheet (BalanceSheet) are inlined above. */
(function () {
  "use strict";
  const M = window.BalanceModel, S = window.BalanceSheet, CURRENT = window.__BALANCE_CURRENT__;
  const KNOBS = S.knobs(CURRENT);
  const KNOB = {};
  KNOBS.forEach((k) => { KNOB[k.id] = k; });
  const TODAY = S.values("Current", CURRENT);
  const PLAN = S.values("Recommended", CURRENT);
  const ITEMS = S.ITEMS;

  // series order = colour slot order (short range -> long), so neighbours in the strip are neighbours in the palette
  const SERIES = ["InkShotgun", "InkAK", "InkBurstRifle", "InkSniper", "InkPistol", "InkRPG"];
  const PRIMARY = ["InkShotgun", "InkAK", "InkBurstRifle", "InkSniper"];
  const LINES = ["InkShotgun", "InkAK", "InkBurstRifle", "InkSniper", "InkPistol"];
  const SLOT = { InkShotgun: 1, InkAK: 2, InkBurstRifle: 3, InkSniper: 4, InkPistol: 5, InkRPG: 6 };
  const NAME = M.SHORT;
  const colorOf = (id) => `var(--s${SLOT[id]})`;
  const onColorOf = (id) => `var(--on-s${SLOT[id]})`;
  const DIST = [];
  for (let d = 5; d <= 140; d += 5) DIST.push(d);
  const TRIALS = 300;
  const XMAX = 140, YMAX = 2;

  const state = {
    tab: "plan",
    item: "InkAK",
    yours: Object.assign({}, PLAN),
    from: "Plan",
    touched: false,
    picks: {},
    settings: { aim: "Chest", zoom: true, wobble: 0.75 },
    luaSource: "yours",
    canWrite: null,
    db: null,
    downloads: null,
    loaded: false,
  };

  // ------------------------------------------------------------------ helpers
  const $ = (sel, root) => (root || document).querySelector(sel);
  function el(tag, attrs, children) {
    const node = document.createElement(tag);
    if (attrs) for (const k of Object.keys(attrs)) {
      const v = attrs[k];
      if (v == null || v === false) continue;
      if (k === "text") node.textContent = v;
      else if (k === "html") node.innerHTML = v;
      else if (k.startsWith("on")) node.addEventListener(k.slice(2), v);
      else node.setAttribute(k, v === true ? "" : v);
    }
    (children || []).forEach((c) => { if (c != null) node.append(c); });
    return node;
  }
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
  function num(v, digits) {
    if (v == null || (typeof v === "number" && !isFinite(v))) return "–";
    if (typeof v !== "number") return String(v);
    const d = digits == null ? 2 : digits;
    return String(+v.toFixed(d));
  }
  const sec = (v) => (v == null ? "–" : `${v.toFixed(2)} s`);
  const same = (a, b) => (a == null && b == null) || (typeof a === "number" && typeof b === "number" && Math.abs(a - b) < 1e-9) || a === b;
  function fromTo(a, b, fmt) {
    fmt = fmt || ((v) => num(v));
    if (same(a, b)) return `<span class="same">${esc(fmt(a))}</span>`;
    return `${esc(fmt(a))} → <span class="chg">${esc(fmt(b))}</span>`;
  }
  const swatch = (id) => `<span class="swatch" style="background:${colorOf(id)}"></span>`;
  function hhmm(d) { return d.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }); }

  // ------------------------------------------------------------------ the model runs
  const cache = new Map();
  function valuesOf(name) { return name === "today" ? TODAY : name === "plan" ? PLAN : state.yours; }
  function compute(name) {
    const vals = valuesOf(name);
    const key = `${name}|${JSON.stringify(state.settings)}|${name === "yours" ? JSON.stringify(vals) : ""}`;
    if (cache.has(key)) return cache.get(key);
    const cfg = name === "today" ? CURRENT : S.apply(CURRENT, vals);
    const W = M.world(cfg);
    const defs = cfg.WeaponConfig.Weapons;
    const guns = {};
    SERIES.forEach((id) => { guns[id] = M.gunSummary(W, defs[id], { curves: false }); });
    const curves = {};
    LINES.forEach((id) => {
      curves[id] = DIST.map((d) => M.simulate(W, defs[id], d, { aim: state.settings.aim, zoom: state.settings.zoom, trials: TRIALS, seed: 1, wobble: state.settings.wobble }));
    });
    LINES.forEach((id) => {
      const g = guns[id];
      const limit = Math.max(g.Body.TTK * 1.5, g.Body.TTK + 0.25);
      let eff = 0;
      curves[id].forEach((s) => { if (s.Median != null && s.Median <= limit + 1e-9) eff = s.Distance; });
      g.EffectiveRange = eff;
    });
    const winners = DIST.map((d, i) => {
      let best = null, second = null;
      PRIMARY.forEach((id) => {
        const m = curves[id][i].Median;
        if (m == null) return;
        if (!best || m < best.ttk - 1e-9) { second = best; best = { id, ttk: m }; }
        else if (!second || m < second.ttk) second = { id, ttk: m };
      });
      return { d, best, second };
    });
    const r = { cfg, W, guns, curves, winners, abilities: M.abilities(W, cfg), combos: M.combos(W, cfg, defs) };
    if (name === "yours") for (const k of Array.from(cache.keys())) if (k.startsWith("yours|")) cache.delete(k);
    cache.set(key, r);
    return r;
  }

  // ------------------------------------------------------------------ charts
  const tip = el("div", { class: "tip", hidden: true });
  function showTip(host, html, x, y) {
    if (tip.parentNode !== host) host.append(tip);
    tip.innerHTML = html;
    tip.hidden = false;
    const w = tip.offsetWidth, hostW = host.clientWidth;
    let left = x + 14;
    if (left + w > hostW) left = Math.max(0, x - w - 14);
    tip.style.left = `${left}px`;
    tip.style.top = `${Math.max(0, y - 10)}px`;
  }
  function hideTip() { tip.hidden = true; }
  const SVGNS = "http://www.w3.org/2000/svg";
  function svgEl(tag, attrs, text) {
    const n = document.createElementNS(SVGNS, tag);
    for (const k of Object.keys(attrs || {})) n.setAttribute(k, attrs[k]);
    if (text != null) n.textContent = text;
    return n;
  }

  function legend(host, ids) {
    host.innerHTML = ids.map((id) => `<span><i style="background:${colorOf(id)}"></i>${esc(NAME[id])}</span>`).join("")
      + (host.dataset.noreach ? "" : `<span><i style="background:var(--surface-2);outline:1px solid var(--line)"></i>No primary reaches</span>`);
  }

  // who wins at each distance: one tall segmented bar per row
  function stripChart(host, rows) {
    const width = Math.max(300, host.clientWidth || 640);
    const left = width < 480 ? 50 : 64, right = 6, top = 4, rowH = 28, gap = 10, axisH = 24;
    const plotW = width - left - right;
    const height = top + rows.length * (rowH + gap) - gap + axisH;
    const x = (d) => left + (d / XMAX) * plotW;
    const svg = svgEl("svg", { viewBox: `0 0 ${width} ${height}`, role: "img", "aria-label": "Which primary splats quickest at each distance" });
    const edges = DIST.map((d, i) => [i === 0 ? 0 : (DIST[i - 1] + d) / 2, i === DIST.length - 1 ? XMAX : (d + DIST[i + 1]) / 2]);
    rows.forEach((row, r) => {
      const y = top + r * (rowH + gap);
      svg.append(svgEl("text", { x: left - 8, y: y + rowH / 2 + 4, "text-anchor": "end", class: "lbl" }, row.label));
      // merge runs of the same winner
      const runs = [];
      row.winners.forEach((w, i) => {
        const id = w.best ? w.best.id : null;
        const last = runs[runs.length - 1];
        if (last && last.id === id) last.to = edges[i][1];
        else runs.push({ id, from: edges[i][0], to: edges[i][1] });
      });
      runs.forEach((run) => {
        const x0 = x(run.from) + 1, x1 = x(run.to) - 1;
        const w = Math.max(0, x1 - x0);
        svg.append(svgEl("rect", { x: x0, y, width: w, height: rowH, rx: 4, fill: run.id ? colorOf(run.id) : "var(--surface-2)", stroke: run.id ? "none" : "var(--line)" }));
        const name = run.id ? NAME[run.id] : "";
        if (name && w >= name.length * 7 + 14) {
          svg.append(svgEl("text", { x: x0 + 7, y: y + rowH / 2 + 4, class: "seglbl", style: `fill:${onColorOf(run.id)}` }, name));
        }
      });
    });
    const axisY = top + rows.length * (rowH + gap) - gap + 4;
    svg.append(svgEl("line", { x1: left, x2: width - right, y1: axisY, y2: axisY, stroke: "var(--axis)", "stroke-width": 1 }));
    for (let d = 0; d <= XMAX; d += 20) {
      svg.append(svgEl("line", { x1: x(d), x2: x(d), y1: axisY, y2: axisY + 4, stroke: "var(--axis)" }));
      svg.append(svgEl("text", { x: x(d), y: axisY + 16, "text-anchor": d === 0 ? "start" : d === XMAX ? "end" : "middle" }, d === XMAX ? `${d} studs` : String(d)));
    }
    const hit = svgEl("rect", { x: left, y: 0, width: plotW, height: axisY, fill: "transparent" });
    svg.append(hit);
    hit.addEventListener("mousemove", (ev) => {
      const box = svg.getBoundingClientRect();
      const sx = (ev.clientX - box.left) * (width / box.width), sy = (ev.clientY - box.top) * (height / box.height);
      const r = Math.min(rows.length - 1, Math.max(0, Math.floor((sy - top) / (rowH + gap))));
      const d = ((sx - left) / plotW) * XMAX;
      let i = 0;
      DIST.forEach((v, k) => { if (Math.abs(v - d) < Math.abs(DIST[i] - d)) i = k; });
      const w = rows[r].winners[i];
      const html = `<div><b>${esc(rows[r].label)}</b> · ${DIST[i]} studs</div>`
        + (w.best ? `<div class="row"><span class="k">${swatch(w.best.id)}${esc(NAME[w.best.id])}</span><span>${sec(w.best.ttk)}</span></div>` : `<div>No primary reaches this far</div>`)
        + (w.second ? `<div class="row muted"><span class="k">${swatch(w.second.id)}next: ${esc(NAME[w.second.id])}</span><span>${sec(w.second.ttk)}</span></div>` : "");
      showTip(host, html, (ev.clientX - box.left), (ev.clientY - box.top));
    });
    hit.addEventListener("mouseleave", hideTip);
    host.replaceChildren(svg);
  }

  // time to splat by distance: one line per gun; `ghost` = a faint comparison set
  function ttkChart(host, main, ghost) {
    const width = Math.max(300, host.clientWidth || 560);
    const height = width < 480 ? 220 : 250;
    const left = 40, right = 78, top = 10, bottom = 28;
    const plotW = width - left - right, plotH = height - top - bottom;
    const x = (d) => left + (d / XMAX) * plotW;
    const y = (t) => top + (1 - Math.min(t, YMAX) / YMAX) * plotH;
    const svg = svgEl("svg", { viewBox: `0 0 ${width} ${height}`, role: "img", "aria-label": "Median time to splat by distance for each gun" });
    for (let t = 0; t <= YMAX + 1e-9; t += 0.5) {
      svg.append(svgEl("line", { x1: left, x2: left + plotW, y1: y(t), y2: y(t), stroke: t === 0 ? "var(--axis)" : "var(--grid)", "stroke-width": 1 }));
      svg.append(svgEl("text", { x: left - 6, y: y(t) + 4, "text-anchor": "end" }, t === 0 ? "0 s" : num(t, 1)));
    }
    for (let d = 0; d <= XMAX; d += 20) {
      svg.append(svgEl("text", { x: x(d), y: height - 8, "text-anchor": d === 0 ? "start" : d === XMAX ? "end" : "middle" }, d === XMAX ? `${d} studs` : String(d)));
    }
    function path(curve) {
      let dstr = "", pen = false;
      curve.forEach((s, i) => {
        const m = s.Median;
        if (m == null || m > YMAX) { pen = false; return; }
        dstr += `${pen ? "L" : "M"}${x(DIST[i]).toFixed(1)},${y(m).toFixed(1)}`;
        pen = true;
      });
      return dstr;
    }
    if (ghost) LINES.forEach((id) => {
      const d = path(ghost.curves[id]);
      if (d) svg.append(svgEl("path", { d, fill: "none", stroke: colorOf(id), "stroke-width": 1.5, "stroke-opacity": 0.28, "stroke-linejoin": "round", "stroke-linecap": "round" }));
    });
    const ends = [];
    LINES.forEach((id) => {
      const d = path(main.curves[id]);
      if (d) svg.append(svgEl("path", { d, fill: "none", stroke: colorOf(id), "stroke-width": 2, "stroke-linejoin": "round", "stroke-linecap": "round" }));
      let last = -1;
      main.curves[id].forEach((s, i) => { if (s.Median != null && s.Median <= YMAX) last = i; });
      if (last >= 0) ends.push({ id, px: x(DIST[last]), py: y(main.curves[id][last].Median) });
    });
    // end dots + selective labels (skip a label that would collide with one already placed)
    const placed = [];
    ends.sort((a, b) => a.py - b.py).forEach((e) => {
      svg.append(svgEl("circle", { cx: e.px, cy: e.py, r: 4, fill: colorOf(e.id), stroke: "var(--surface)", "stroke-width": 2 }));
      const lx = e.px + 8, ly = e.py + 4;
      const clash = placed.some((p) => Math.abs(p.y - ly) < 13 && Math.abs(p.x - lx) < 70);
      if (!clash && lx + 64 <= width) {
        svg.append(svgEl("text", { x: lx, y: ly, class: "lbl" }, NAME[e.id]));
        placed.push({ x: lx, y: ly });
      }
    });
    const cross = svgEl("line", { x1: 0, x2: 0, y1: top, y2: top + plotH, stroke: "var(--axis)", "stroke-width": 1, visibility: "hidden" });
    svg.append(cross);
    const hit = svgEl("rect", { x: left, y: top, width: plotW, height: plotH, fill: "transparent" });
    svg.append(hit);
    hit.addEventListener("mousemove", (ev) => {
      const box = svg.getBoundingClientRect();
      const sx = (ev.clientX - box.left) * (width / box.width);
      const d = ((sx - left) / plotW) * XMAX;
      let i = 0;
      DIST.forEach((v, k) => { if (Math.abs(v - d) < Math.abs(DIST[i] - d)) i = k; });
      cross.setAttribute("x1", x(DIST[i]));
      cross.setAttribute("x2", x(DIST[i]));
      cross.setAttribute("visibility", "visible");
      let html = `<div><b>${DIST[i]} studs</b>${ghost ? ` <span class="muted">(today)</span>` : ""}</div>`;
      LINES.forEach((id) => {
        const m = main.curves[id][i].Median;
        const g = ghost ? ghost.curves[id][i].Median : undefined;
        html += `<div class="row"><span class="k">${swatch(id)}${esc(NAME[id])}</span><span>${m == null ? "out of reach" : sec(m)}${ghost ? ` <span class="muted">(${g == null ? "–" : g.toFixed(2)})</span>` : ""}</span></div>`;
      });
      showTip(host, html, ev.clientX - box.left, ev.clientY - box.top);
    });
    hit.addEventListener("mouseleave", () => { hideTip(); cross.setAttribute("visibility", "hidden"); });
    host.replaceChildren(svg);
  }

  // ------------------------------------------------------------------ plan tab
  function gunTable(today, plan) {
    const rows = SERIES.map((id) => {
      const a = today.guns[id], b = plan.guns[id];
      const pellets = (g) => Math.round(g.PerShotBody / Math.max(1, g.Zones.Body));
      const dmg = (g) => (id === "InkShotgun" ? `${g.Zones.Body}×${pellets(g)} / ${g.Zones.Head}×${pellets(g)}` : id === "InkRPG" ? `${g.PerShotBody} direct` : `${g.Zones.Body} / ${g.Zones.Head}`);
      const hits = (g) => `${g.Body.Shots} / ${g.Head.Shots}`;
      const t = (g) => `${g.Body.TTK.toFixed(2)} / ${g.Head.TTK.toFixed(2)}`;
      return `<tr><td class="gun">${swatch(id)}${esc(NAME[id])}</td>
        <td class="n">${fromTo(dmg(a), dmg(b), (v) => v)}</td>
        <td class="n">${fromTo(hits(a), hits(b), (v) => v)}</td>
        <td class="n">${fromTo(t(a), t(b), (v) => v)}</td>
        <td class="n">${id === "InkRPG" ? `<span class="same">one direct hit</span>` : fromTo(a.EffectiveRange, b.EffectiveRange, (v) => `${v} studs`)}</td>
        <td class="n">${fromTo(a.Range, b.Range)}</td>
        <td class="n">${fromTo(a.BurstDPS, b.BurstDPS, (v) => num(v, 0))}</td>
        <td class="n">${fromTo(a.MoveSpeedFiring, b.MoveSpeedFiring)}</td></tr>`;
    }).join("");
    return `<table><thead><tr><th>Gun</th><th class="n">Damage body / head</th><th class="n">Hits to splat body / head</th><th class="n">Splat time body / head (s)</th><th class="n">Keeps its pace to</th><th class="n">Straight range</th><th class="n">Damage a second</th><th class="n">Move while firing</th></tr></thead><tbody>${rows}</tbody></table>`;
  }

  function changesTable() {
    const rows = KNOBS.filter((k) => k.rec !== undefined || k.note).map((k) => {
      const itm = ITEMS.find((i) => i.id === k.item);
      const chips = `${k.code ? '<span class="chip code">new setting</span>' : ""}${k.owner ? '<span class="chip owner">your earlier pick</span>' : ""}`;
      const today = TODAY[k.id], plan = PLAN[k.id];
      return `<tr><td class="gun">${SLOT[k.item] ? swatch(k.item) : ""}${esc(itm ? itm.name : k.item)}</td><td>${esc(k.label)}<div>${chips}</div></td>
        <td class="n">${today == null ? "none" : esc(num(today, 3))}${k.unit && k.unit !== "x" ? " " + esc(k.unit) : k.unit === "x" ? "×" : ""}</td>
        <td class="n"><span class="chg">${esc(num(plan, 3))}${k.unit && k.unit !== "x" ? " " + esc(k.unit) : k.unit === "x" ? "×" : ""}</span></td>
        <td><div class="why">${esc(k.why || k.note || "")}</div></td></tr>`;
    }).join("");
    const extra = `<tr><td class="gun">${swatch("InkRPG")}Passives</td><td>RPG: Hot Loader<div><span class="chip code">new setting</span></div></td><td class="n">reload ×0.85</td><td class="n"><span class="chg">cooldown ×0.85</span></td><td><div class="why">With the new RPG cooldown, a faster reload alone barely matters. Hot Loader shortens the cooldown instead (8 s → 6.8 s).</div></td></tr>`;
    return `<table><thead><tr><th>Item</th><th>Setting</th><th class="n">Today</th><th class="n">Plan</th><th>Why</th></tr></thead><tbody>${rows}${extra}</tbody></table>`;
  }

  function abilityTable(a, b) {
    const A = a.abilities, B = b.abilities;
    const rpgA = a.guns.InkRPG, rpgB = b.guns.InkRPG;
    const rows = [
      ["InkGrenade", "Ink Grenade", fromTo(A.Grenade.Cooldown, B.Grenade.Cooldown, (v) => `${v} s`), fromTo(A.Grenade.PerMinute, B.Grenade.PerMinute, (v) => num(v, 1)),
        `${fromTo(A.Grenade.Max, B.Grenade.Max)} at the centre, ${fromTo(A.Grenade.Min, B.Grenade.Min)} at ${num(B.Grenade.Radius)} studs`, "Never splats alone; 50 ink a throw"],
      ["InkRPG", "Ink RPG", fromTo(rpgA.RocketCycle, rpgB.RocketCycle, (v) => `${num(v, 1)} s`), fromTo(rpgA.RocketsPerMinute, rpgB.RocketsPerMinute, (v) => num(v, 1)),
        `direct hit ${fromTo(rpgA.PerShotBody, rpgB.PerShotBody)}, blast ${fromTo(rpgA.Splash.Near, rpgB.Splash.Near)} → ${num(rpgB.Splash.Far)} over ${num(rpgB.Splash.Radius)} studs`, "A direct hit still splats"],
      ["TidalSlam", "Tidal Slam", fromTo(A.TidalSlam.Cooldown, B.TidalSlam.Cooldown, (v) => `${v} s`), fromTo(A.TidalSlam.UsesPerMinute, B.TidalSlam.UsesPerMinute, (v) => num(v, 1)),
        `${fromTo(A.TidalSlam.Max, B.TidalSlam.Max)} inside ${fromTo(A.TidalSlam.KillRadius, B.TidalSlam.KillRadius)} studs, ring ${fromTo(A.TidalSlam.EdgeOfKill, B.TidalSlam.EdgeOfKill)} → ${fromTo(A.TidalSlam.Min, B.TidalSlam.Min)} out to ${fromTo(A.TidalSlam.Radius, B.TidalSlam.Radius)}`,
        `Kill zone ${fromTo(A.TidalSlam.LethalArea, B.TidalSlam.LethalArea, (v) => `${num(v, 0)} studs²`)}; damage taken mid-air ×${fromTo(A.TidalSlam.Armor, B.TidalSlam.Armor)}`],
      ["InkTempest", "Ink Tempest", fromTo(A.InkTempest.Cooldown, B.InkTempest.Cooldown, (v) => `${v} s`), fromTo(A.InkTempest.UsesPerMinute, B.InkTempest.UsesPerMinute, (v) => num(v, 1)),
        `${fromTo(A.InkTempest.DPS, B.InkTempest.DPS)} a second for ${num(B.InkTempest.Duration, 1)} s; splats in ${fromTo(A.InkTempest.TTKUnder, B.InkTempest.TTKUnder, (v) => `${num(v, 1)} s`)}`,
        `Raining ${fromTo(A.InkTempest.Uptime * 100, B.InkTempest.Uptime * 100, (v) => `${num(v, 0)}%`)} of the time; walking out costs ${fromTo(A.InkTempest.EscapeDamage, B.InkTempest.EscapeDamage)}`],
      ["Melee", "Quick Melee", fromTo(A.Melee.Cooldown, B.Melee.Cooldown, (v) => `${v} s`), fromTo(60 / A.Melee.Cooldown, 60 / B.Melee.Cooldown, (v) => num(v, 0)),
        `${fromTo(A.Melee.Damage, B.Melee.Damage)} a swing; ${B.Melee.Hits} swings splat`, "Unchanged; now finishes a Shotgun pump"],
      ["Slide", "Slide", fromTo(A.Slide.Cooldown, B.Slide.Cooldown, (v) => `${v} s`), fromTo(60 / A.Slide.Cooldown, 60 / B.Slide.Cooldown, (v) => num(v, 0)),
        `${num(B.Slide.Duration)} s at up to ${num(B.Slide.Peak)}× run speed`, `About ${num(B.Slide.ExtraDistance, 1)} studs further than running`],
    ];
    return `<table><thead><tr><th>Ability</th><th class="n">Wait between uses</th><th class="n">Uses a minute</th><th>Damage</th><th>Notes</th></tr></thead><tbody>${rows.map((r) => `<tr><td class="gun">${SLOT[r[0]] ? swatch(r[0]) : ""}${esc(r[1])}</td><td class="n">${r[2]}</td><td class="n">${r[3]}</td><td>${r[4]}</td><td class="why">${r[5]}</td></tr>`).join("")}</tbody></table>`;
  }

  function comboTable(a, b) {
    const fins = ["AK", "Burst Rifle", "Pistol", "Melee"];
    const rows = a.combos.map((ca, i) => {
      const cb = b.combos[i];
      return `<tr><td>${esc(cb.Name)}</td><td class="n">${fromTo(ca.Damage, cb.Damage)}</td>${fins.map((f) => `<td class="n">${fromTo(ca.Finish[f], cb.Finish[f], (v) => (v === 0 ? "splat" : String(v)))}</td>`).join("")}</tr>`;
    }).join("");
    return `<table><thead><tr><th>After this hit…</th><th class="n">Damage</th><th class="n">AK hits</th><th class="n">Burst Rifle hits</th><th class="n">Pistol hits</th><th class="n">Melee swings</th></tr></thead><tbody>${rows}</tbody></table>`;
  }

  // ------------------------------------------------------------------ decisions
  const DECISIONS = [
    { id: "D1", title: "Burst Rifle", opts: [["A", "Damage 36: no one-burst headshot splat, body splat 0.58 s", true], ["B", "Keep 40, rifle headshots ×1.5 only (body still ties the AK)"], ["C", "Keep today"]] },
    { id: "D2", title: "Shotgun style", opts: [["A", "Fast two-pump: 21 a pellet, 0.45 s pump, headshot ×1.2", true], ["B", "One pump splats at point blank: 26 a pellet, 0.6 s pump"], ["C", "Keep today"]] },
    { id: "D3", title: "Sniper charge time", opts: [["A", "0.65 s", true], ["B", "Keep 0.55 s"], ["C", "0.8 s"]] },
    { id: "D4", title: "Pistol", opts: [["A", "35 damage: six clicks, 0.75 s", true], ["B", "Keep 32"]] },
    { id: "D5", title: "RPG limit", opts: [["A", "8 s cooldown on the G slot, direct 140, blast 80 (small code change)", true], ["B", "No code: 50 ink a rocket and a 4 s reload"], ["C", "Keep today"]] },
    { id: "D6", title: "Special cooldowns (changes your 10 s pick)", opts: [["A", "Each its own: Slam 20 s, Tempest 16 s", true], ["B", "Keep 10 s for both, weaken the Slam more (kill radius 6)"], ["C", "One shared 15 s"]] },
    { id: "D7", title: "Tidal Slam damage", opts: [["A", "Kill radius 8, 220 inside, ring 140 → 60 out to 16, armour ×0.5", true], ["B", "Lighter: kill radius 10, armour ×0.4"], ["C", "Keep today"]] },
    { id: "D8", title: "Ink Tempest", opts: [["A", "76 damage a second", true], ["B", "Keep 68"]] },
    { id: "D9", title: "Where you edit the balance", opts: [["A", "This page + one Balance file in Studio", true], ["B", "The Studio file only"], ["C", "Also a live Balance page in the admin dashboard (bigger build)"]] },
    { id: "D10", title: "Passive descriptions", opts: [["A", "Written from the numbers, never stale", true], ["B", "Keep hand-written"]] },
    { id: "D11", title: "RPG passive Hot Loader", opts: [["A", "Shortens the new cooldown", true], ["B", "Keeps shortening the reload"]] },
    { id: "D12", title: "Shop prices", opts: [["A", "Keep (every gun is a side-grade now)", true], ["B", "Re-price to the rarity tiers"]] },
  ];
  function renderDecisions() {
    const host = $("#decisions");
    host.replaceChildren(...DECISIONS.map((d) => {
      const picked = state.picks[d.id];
      const box = el("div", { class: "dec" }, [
        el("div", { class: "dtitle" }, [el("span", { class: "did", text: d.id }), el("h3", { text: d.title }),
          el("span", { class: "picked", text: picked ? `You picked ${picked}` : "Not picked yet (★ is the plan)" })]),
        el("div", { class: "opts" }, d.opts.map(([key, label, star]) => el("button", {
          class: `opt${star ? " star" : ""}`, "aria-pressed": picked === key ? "true" : "false",
          html: `<span class="ok">${star ? "★ " : ""}${key}</span>${esc(label)}`,
          onclick: () => { state.picks[d.id] = picked === key ? undefined : key; if (!state.picks[d.id]) delete state.picks[d.id]; renderDecisions(); savePicks(); },
        }))),
      ]);
      return box;
    }));
  }

  function renderPlan() {
    const today = compute("today"), plan = compute("plan"), yours = compute("yours");
    const rows = [{ label: "Today", winners: today.winners }, { label: "Plan", winners: plan.winners }];
    if (state.touched || !sameValues(state.yours, PLAN)) rows.push({ label: "Yours", winners: yours.winners });
    stripChart($("#strip-plan"), rows);
    legend($("#legend-strip"), PRIMARY);
    ttkChart($("#ttk-today"), today, null);
    ttkChart($("#ttk-plan"), plan, null);
    const lg = $("#legend-ttk");
    lg.dataset.noreach = "1";
    legend(lg, LINES);
    $("#gun-table").innerHTML = gunTable(today, plan);
    $("#changes-table").innerHTML = changesTable();
    $("#ability-table").innerHTML = abilityTable(today, plan);
    $("#combo-table").innerHTML = comboTable(today, plan);
    renderDecisions();
  }

  // ------------------------------------------------------------------ editor tab
  function sameValues(a, b) { return KNOBS.every((k) => same(a[k.id], b[k.id])); }
  function changedCount(item) { return KNOBS.filter((k) => k.item === item && !same(state.yours[k.id], TODAY[k.id])).length; }

  function renderNav() {
    const nav = $("#item-nav");
    const parts = [];
    let section = null;
    ITEMS.forEach((it) => {
      if (it.section !== section) { section = it.section; parts.push(el("div", { class: "sec", text: section })); }
      const n = changedCount(it.id);
      parts.push(el("button", { "aria-current": state.item === it.id ? "true" : "false", onclick: () => { state.item = it.id; renderEditor(); } }, [
        SLOT[it.id] ? el("span", { class: "swatch", style: `background:${colorOf(it.id)}` }) : null,
        document.createTextNode(it.name),
        n ? el("span", { class: "mark", text: String(n), title: `${n} changed from today` }) : null,
      ]));
    });
    nav.replaceChildren(...parts);
  }

  function tile(k, yv, tv, pv, fmt) {
    fmt = fmt || ((v) => num(v));
    const changed = !same(yv, tv);
    return `<div class="tile"><span class="k">${esc(k)}</span><span class="v${changed ? "" : " same"}">${esc(fmt(yv))}</span><span class="cmp">today ${esc(fmt(tv))} · plan ${esc(fmt(pv))}</span></div>`;
  }

  function itemTiles(id, Y, T, P) {
    if (SLOT[id]) {
      const y = Y.guns[id], t = T.guns[id], p = P.guns[id];
      if (id === "InkRPG") {
        return [
          tile("Direct hit (with blast)", y.PerShotBody, t.PerShotBody, p.PerShotBody),
          tile("Blast at the centre", y.Splash.Near, t.Splash.Near, p.Splash.Near),
          tile("Rockets a minute", y.RocketsPerMinute, t.RocketsPerMinute, p.RocketsPerMinute, (v) => num(v, 1)),
          tile("Wait between rockets", y.RocketCycle, t.RocketCycle, p.RocketCycle, (v) => `${num(v, 1)} s`),
          tile("Blasts to splat (centre)", y.SplashOnlyHits, t.SplashOnlyHits, p.SplashOnlyHits),
          tile("Reach", y.Reach, t.Reach, p.Reach, (v) => `${v} studs`),
        ].join("");
      }
      return [
        tile("Body splat", y.Body.TTK, t.Body.TTK, p.Body.TTK, sec),
        tile("Headshot splat", y.Head.TTK, t.Head.TTK, p.Head.TTK, sec),
        tile("Hits to splat (body / head)", `${y.Body.Shots} / ${y.Head.Shots}`, `${t.Body.Shots} / ${t.Head.Shots}`, `${p.Body.Shots} / ${p.Head.Shots}`, (v) => v),
        tile("Damage a second", y.BurstDPS, t.BurstDPS, p.BurstDPS, (v) => num(v, 0)),
        tile("Splats a magazine", y.MagKills, t.MagKills, p.MagKills, (v) => num(v, 1)),
        tile("Ink a splat", y.InkPerBodyKill, t.InkPerBodyKill, p.InkPerBodyKill, (v) => num(v, 1)),
        tile("Keeps its pace to", y.EffectiveRange, t.EffectiveRange, p.EffectiveRange, (v) => `${v} studs`),
      ].join("");
    }
    const a = Y.abilities, b = T.abilities, c = P.abilities;
    switch (id) {
      case "InkGrenade": return [
        tile("Damage at the centre", a.Grenade.Max, b.Grenade.Max, c.Grenade.Max),
        tile("100+ damage within", a.Grenade.R100, b.Grenade.R100, c.Grenade.R100, (v) => `${v} studs`),
        tile("Throws a minute", a.Grenade.PerMinute, b.Grenade.PerMinute, c.Grenade.PerMinute, (v) => num(v, 1)),
        tile("AK hits after a centre hit", Y.combos[0].Finish.AK, T.combos[0].Finish.AK, P.combos[0].Finish.AK),
      ].join("");
      case "TidalSlam": return [
        tile("Splats everyone within", a.TidalSlam.Lethal, b.TidalSlam.Lethal, c.TidalSlam.Lethal, (v) => `${v} studs`),
        tile("Uses a minute", a.TidalSlam.UsesPerMinute, b.TidalSlam.UsesPerMinute, c.TidalSlam.UsesPerMinute, (v) => num(v, 1)),
        tile("Kill zone", a.TidalSlam.LethalArea, b.TidalSlam.LethalArea, c.TidalSlam.LethalArea, (v) => `${num(v, 0)} studs²`),
        tile("Damage taken mid-air", a.TidalSlam.Armor, b.TidalSlam.Armor, c.TidalSlam.Armor, (v) => `×${num(v)}`),
      ].join("");
      case "InkTempest": return [
        tile("Splat standing under it", a.InkTempest.TTKUnder, b.InkTempest.TTKUnder, c.InkTempest.TTKUnder, (v) => `${num(v, 1)} s`),
        tile("Walking out costs", a.InkTempest.EscapeDamage, b.InkTempest.EscapeDamage, c.InkTempest.EscapeDamage, (v) => `${v} HP`),
        tile("Raining", a.InkTempest.Uptime * 100, b.InkTempest.Uptime * 100, c.InkTempest.Uptime * 100, (v) => `${num(v, 0)}% of the time`),
        tile("Uses a minute", a.InkTempest.UsesPerMinute, b.InkTempest.UsesPerMinute, c.InkTempest.UsesPerMinute, (v) => num(v, 1)),
      ].join("");
      case "Melee": return [
        tile("Swings to splat", a.Melee.Hits, b.Melee.Hits, c.Melee.Hits),
        tile("Splat after the first hit", a.Melee.FromFirstHit, b.Melee.FromFirstHit, c.Melee.FromFirstHit, sec),
        tile("Shotgun pump + swing", Y.combos[4].Finish.Melee <= 1 ? "splat" : "no splat", T.combos[4].Finish.Melee <= 1 ? "splat" : "no splat", P.combos[4].Finish.Melee <= 1 ? "splat" : "no splat", (v) => v),
      ].join("");
      case "Slide": return [
        tile("Extra distance", a.Slide.ExtraDistance, b.Slide.ExtraDistance, c.Slide.ExtraDistance, (v) => `${v} studs`),
        tile("Slides a minute", 60 / a.Slide.Cooldown, 60 / b.Slide.Cooldown, 60 / c.Slide.Cooldown, (v) => num(v, 0)),
      ].join("");
      case "Specials": return [
        tile("Slam uses a minute", a.TidalSlam.UsesPerMinute, b.TidalSlam.UsesPerMinute, c.TidalSlam.UsesPerMinute, (v) => num(v, 1)),
        tile("Tempest raining", a.InkTempest.Uptime * 100, b.InkTempest.Uptime * 100, c.InkTempest.Uptime * 100, (v) => `${num(v, 0)}%`),
      ].join("");
      case "Rules": return [
        tile("AK body splat", Y.guns.InkAK.Body.TTK, T.guns.InkAK.Body.TTK, P.guns.InkAK.Body.TTK, sec),
        tile("Full regen from 1 HP", (state.yours["Rules.HP"] - 1) / state.yours["Rules.RegenRate"] + state.yours["Rules.RegenDelay"], (TODAY["Rules.HP"] - 1) / TODAY["Rules.RegenRate"] + TODAY["Rules.RegenDelay"], (PLAN["Rules.HP"] - 1) / PLAN["Rules.RegenRate"] + PLAN["Rules.RegenDelay"], (v) => `${num(v, 1)} s`),
        tile("AK reloads a full tank", state.yours["Rules.InkMax"] / (state.yours["InkAK.MagSize"] * state.yours["InkAK.InkPerRound"]), TODAY["Rules.InkMax"] / (TODAY["InkAK.MagSize"] * TODAY["InkAK.InkPerRound"]), PLAN["Rules.InkMax"] / (PLAN["InkAK.MagSize"] * PLAN["InkAK.InkPerRound"]), (v) => num(v, 1)),
      ].join("");
      default: return "";
    }
  }

  // the passive's effect line, worked out from your numbers (what the build's generated text will say)
  function passiveLine(k) {
    const p = k.passive;
    const base = S.apply(CURRENT, state.yours);
    const def = p.weapon === "InkGrenade" ? base.SubWeaponConfig.Subs.InkGrenade : base.WeaponConfig.Weapons[p.weapon];
    const v0 = p.path === "SwitchTime" ? base.WeaponConfig.Framework.Slots.SwitchTime : M.get(def, p.path);
    const m = state.yours[k.id];
    if (typeof v0 !== "number" || typeof m !== "number") return "";
    const v1 = p.op === "*" ? v0 * m : v0 + m;
    return `${p.path.split(".").pop()} ${num(v0, 3)} → ${num(v1, 3)}`;
  }

  function knobRow(k) {
    const yv = state.yours[k.id], tv = TODAY[k.id], pv = PLAN[k.id];
    const input = el("input", {
      type: "number", id: `k-${k.id}`, step: k.step, min: k.min, max: k.max, inputmode: "decimal",
      value: yv == null ? "" : String(yv), placeholder: k.optional ? "shared" : "",
      class: same(yv, tv) ? "" : "changed", "aria-label": k.label,
    });
    input.addEventListener("input", () => {
      const raw = input.value.trim();
      let v = raw === "" ? (k.optional ? null : tv) : Number(raw);
      if (raw !== "" && !isFinite(v)) return;
      state.yours[k.id] = v;
      state.touched = true;
      input.classList.toggle("changed", !same(v, tv));
      onValuesChanged();
    });
    const chips = el("div", null, [
      k.code ? el("span", { class: "chip code", text: "new setting" }) : null,
      k.owner ? el("span", { class: "chip owner", text: "your earlier pick", title: k.owner }) : null,
    ]);
    const passive = k.passive ? el("div", { class: "help", text: passiveLine(k) }) : null;
    return el("tr", null, [
      el("td", null, [el("div", { class: "label", text: k.label }), k.help ? el("div", { class: "help", text: k.help }) : null, passive,
        k.why && !same(pv, tv) ? el("div", { class: "help", text: `Plan: ${k.why}` }) : null, k.owner ? el("div", { class: "help", text: k.owner }) : null, chips]),
      el("td", { class: "n" }, [document.createTextNode(tv == null ? "shared" : num(tv, 3))]),
      el("td", { class: `n plancell${same(pv, tv) ? "" : " diff"}` }, [document.createTextNode(pv == null ? "shared" : num(pv, 3))]),
      el("td", { class: "n" }, [input, el("span", { class: "unit", text: k.unit || "" })]),
      el("td", { class: "n" }, [
        el("button", { class: "btn ghost", title: "Use today's number", "aria-label": `Use today's ${k.label}`, text: "↺", onclick: () => setKnob(k, tv) }),
        same(pv, tv) ? null : el("button", { class: "btn ghost", title: "Use the plan's number", "aria-label": `Use the plan's ${k.label}`, text: "★", onclick: () => setKnob(k, pv) }),
      ]),
    ]);
  }
  function setKnob(k, v) {
    state.yours[k.id] = v;
    state.touched = true;
    onValuesChanged(true);
  }

  function renderPanel() {
    const it = ITEMS.find((i) => i.id === state.item);
    const Y = compute("yours"), T = compute("today"), P = compute("plan");
    const rows = KNOBS.filter((k) => k.item === it.id);
    const panel = $("#item-panel");
    const header = el("div", { class: "toolbar" }, [
      el("div", { style: "display:grid;gap:2px;min-width:0" }, [el("h2", { text: it.name }), el("p", { class: "muted", text: it.blurb })]),
      el("span", { style: "margin-left:auto" }),
      el("button", { class: "btn", text: "Reset item to today", onclick: () => { rows.forEach((k) => { state.yours[k.id] = TODAY[k.id]; }); state.touched = true; onValuesChanged(true); } }),
      rows.some((k) => !same(PLAN[k.id], TODAY[k.id])) ? el("button", { class: "btn", text: "Use the plan for this item", onclick: () => { rows.forEach((k) => { state.yours[k.id] = PLAN[k.id]; }); state.touched = true; onValuesChanged(true); } }) : null,
    ]);
    const tiles = el("div", { class: "tiles", html: itemTiles(it.id, Y, T, P) });
    const table = el("table", { class: "knobs" }, [
      el("thead", null, [el("tr", null, [el("th", { text: "Setting" }), el("th", { class: "n", text: "Today" }), el("th", { class: "n", text: "Plan" }), el("th", { class: "n", text: "Yours" }), el("th", { class: "n", text: "" })])]),
      el("tbody", null, rows.map(knobRow)),
    ]);
    panel.replaceChildren(header, tiles, el("div", { class: "tablebox" }, [table]));
  }

  function checks() {
    const v = state.yours, out = [];
    const cfg = S.apply(CURRENT, v);
    const w = cfg.WeaponConfig.Weapons;
    const order = [["InkShotgun", w.InkShotgun.Range], ["InkPistol", w.InkPistol.Range], ["InkAK", w.InkAK.Range], ["InkBurstRifle", w.InkBurstRifle.Range], ["InkSniper", w.InkSniper.Charger.RangeMax]];
    const ordered = order.every((e, i) => i === 0 || order[i - 1][1] < e[1]);
    out.push([ordered, `Range order Shotgun < Pistol < AK < Burst Rifle < Sniper (${order.map((e) => e[1]).join(" < ")})`]);
    const sky = ["InkAK", "InkPistol", "InkBurstRifle"].map((id) => [id, Math.round(M.maxReach(w[id]))]);
    out.push([sky.every((s) => s[1] < w.InkSniper.Charger.RangeMax), `Shots into the sky end before the Sniper's ${w.InkSniper.Charger.RangeMax} studs (${sky.map((s) => `${NAME[s[0]]} ${s[1]}`).join(", ")})`]);
    const g = cfg.SubWeaponConfig.Subs.InkGrenade;
    out.push([g.InkCost <= v["Rules.InkMax"], `A grenade (${g.InkCost} ink) fits in the tank (${v["Rules.InkMax"]})`]);
    out.push([g.Blast.FullDamageRadius < g.Blast.Radius, "Grenade full-damage circle sits inside its blast"]);
    const slam = cfg.SpecialConfig.Specials.TidalSlam.Blast;
    out.push([slam.KillRadius <= slam.Radius, "Tidal Slam kill radius sits inside its shockwave"]);
    out.push([slam.DamageMax >= v["Rules.HP"], `Tidal Slam's inner damage (${slam.DamageMax}) still splats (${v["Rules.HP"]} HP)`]);
    const f = w.InkShotgun.Falloff;
    out.push([f.Start < f.End, "Shotgun falloff starts before it ends"]);
    const Y = compute("yours");
    out.push([Y.guns.InkRPG.PerShotBody >= v["Rules.HP"], `A direct RPG hit splats (${Y.guns.InkRPG.PerShotBody} with its blast)`]);
    out.push([Y.combos[4].Finish.Melee <= 1, `A Shotgun pump + one melee swing splats (${Y.combos[4].Damage} + ${v["Melee.Damage"]})`]);
    const outOfRange = KNOBS.filter((k) => typeof v[k.id] === "number" && (v[k.id] < k.min || v[k.id] > k.max));
    out.push([outOfRange.length === 0, outOfRange.length ? `Outside the sensible range: ${outOfRange.map((k) => k.label).join(", ")}` : "Every number is inside its sensible range"]);
    $("#checks").replaceChildren(...out.map(([ok, text]) => el("div", { class: `check${ok ? "" : " bad"}`, text })));
  }

  function renderEditor() {
    renderNav();
    renderPanel();
    const T = compute("today"), P = compute("plan"), Y = compute("yours");
    stripChart($("#strip-editor"), [{ label: "Today", winners: T.winners }, { label: "Plan", winners: P.winners }, { label: "Yours", winners: Y.winners }]);
    legend($("#legend-strip-2"), PRIMARY);
    ttkChart($("#ttk-yours"), Y, T);
    const lg = $("#legend-ttk-2");
    lg.dataset.noreach = "1";
    legend(lg, LINES);
    checks();
  }

  // ------------------------------------------------------------------ build tab
  function luaText() {
    const which = state.luaSource;
    const vals = which === "today" ? TODAY : which === "plan" ? PLAN : state.yours;
    const stamp = new Date().toISOString().slice(0, 10);
    return S.toLua(CURRENT, vals, { source: which === "today" ? "Today" : which === "plan" ? "Plan" : "Yours", stamp });
  }
  function renderBuild() {
    $("#lua-preview").textContent = luaText();
    document.querySelectorAll("#lua-source button").forEach((b) => b.setAttribute("aria-pressed", b.dataset.v === state.luaSource ? "true" : "false"));
    $("#dl-lua").hidden = !state.downloads;
  }

  // ------------------------------------------------------------------ tabs and redraws
  function render() {
    document.querySelectorAll(".tab").forEach((t) => t.setAttribute("aria-selected", t.dataset.tab === state.tab ? "true" : "false"));
    ["plan", "editor", "build"].forEach((v) => { $(`#view-${v}`).hidden = state.tab !== v; });
    document.querySelectorAll(".aimerr").forEach((n) => { n.textContent = `${num(state.settings.wobble)}°`; });
    if (state.tab === "plan") renderPlan();
    if (state.tab === "editor") renderEditor();
    if (state.tab === "build") renderBuild();
  }
  let redrawTimer = null;
  function onValuesChanged(full) {
    clearTimeout(redrawTimer);
    redrawTimer = setTimeout(() => {
      if (state.tab === "editor") {
        renderNav();
        if (full) renderPanel();
        else {
          const Y = compute("yours"), T = compute("today"), P = compute("plan");
          const tiles = $("#item-panel .tiles");
          if (tiles) tiles.innerHTML = itemTiles(state.item, Y, T, P);
        }
        const T = compute("today"), P = compute("plan"), Y = compute("yours");
        stripChart($("#strip-editor"), [{ label: "Today", winners: T.winners }, { label: "Plan", winners: P.winners }, { label: "Yours", winners: Y.winners }]);
        ttkChart($("#ttk-yours"), Y, T);
        checks();
      } else render();
    }, full ? 0 : 220);
    scheduleSave();
  }

  function setTab(tab, push) {
    state.tab = ["plan", "editor", "build"].includes(tab) ? tab : "plan";
    if (push && location.hash !== `#${state.tab}`) history.replaceState(null, "", `#${state.tab}`);
    render();
  }

  // ------------------------------------------------------------------ saving (db) and the browser fallback
  const LOCAL_KEY = "inkshot-balance-yours-v1";
  function setStatus(kind, text) {
    $("#save-dot").className = `dot${kind ? " " + kind : ""}`;
    $("#save-text").textContent = text;
  }
  function cleanValues(vals) {
    const out = {};
    KNOBS.forEach((k) => { const v = vals[k.id]; out[k.id] = typeof v === "number" && isFinite(v) ? v : null; });
    return out;
  }
  let saveTimer = null, saving = false, again = false, savePending = false;
  function scheduleSave() {
    clearTimeout(saveTimer);
    savePending = true;
    setStatus("busy", "Saving…");
    saveTimer = setTimeout(save, 900);
  }
  async function save() {
    savePending = false;
    const body = { values: cleanValues(state.yours), from: state.from, updatedAt: new Date().toISOString(), knobs: KNOBS.length, version: 1 };
    try { localStorage.setItem(LOCAL_KEY, JSON.stringify(body)); } catch (e) { /* private window: fine */ }
    if (!state.db || state.canWrite === false) {
      setStatus("", state.db ? "Not saved: view only" : "Saved in this browser only");
      return;
    }
    if (saving) { again = true; return; }
    saving = true;
    try {
      await state.db.doc("sheets/yours").set(body);
      setStatus("ok", `Your numbers saved ${hhmm(new Date())}`);
    } catch (e) {
      if (e && e.code === "invalid_argument") { state.canWrite = false; $("#readonly-banner").hidden = false; setStatus("", "Not saved: view only"); }
      else if (e && e.code === "unavailable") { setTimeout(save, 1500 + Math.random() * 1000); }
      else setStatus("", "Not saved. Your numbers stay in this tab.");
    } finally {
      saving = false;
      if (again) { again = false; save(); }
    }
  }
  let pickTimer = null;
  function savePicks() {
    clearTimeout(pickTimer);
    pickTimer = setTimeout(async () => {
      if (!state.db || state.canWrite === false) return;
      try { await state.db.doc("sheets/decisions").set({ picks: Object.assign({}, state.picks), updatedAt: new Date().toISOString() }); }
      catch (e) { if (e && e.code === "invalid_argument") { state.canWrite = false; $("#readonly-banner").hidden = false; } }
    }, 500);
  }

  function adoptSaved(data, source) {
    if (!data || typeof data.values !== "object") return false;
    const vals = Object.assign({}, TODAY);
    KNOBS.forEach((k) => { if (k.id in data.values) vals[k.id] = data.values[k.id] == null ? (k.optional ? null : TODAY[k.id]) : data.values[k.id]; });
    state.yours = vals;
    state.from = data.from || "Plan";
    state.touched = true;
    if (data.updatedAt) setStatus("ok", `Your numbers (${source}) from ${hhmm(new Date(data.updatedAt))}`);
    return true;
  }

  async function connect() {
    // a draft from this browser first (if the page cannot reach its store)
    try {
      const raw = localStorage.getItem(LOCAL_KEY);
      if (raw) { adoptSaved(JSON.parse(raw), "this browser"); render(); }
    } catch (e) { /* none */ }
    const claude = window.claude;
    if (!claude || typeof claude.use !== "function") { setStatus("", "Saved in this browser only"); return; }
    const [db, user, downloads] = await Promise.all([claude.use("db"), claude.use("user"), claude.use("downloads")]);
    state.downloads = downloads;
    if (state.tab === "build") renderBuild();
    if (!db) { setStatus("", "Saved in this browser only"); return; }
    state.db = db;
    if (user) {
      try { state.canWrite = await user.canEdit(); } catch (e) { state.canWrite = null; }
      if (state.canWrite === false) { $("#readonly-banner").hidden = false; setStatus("", "View only"); }
    }
    let first = true;
    const timer = setTimeout(() => { if (first) setStatus("", "Saved numbers can't be reached yet"); }, 10000);
    db.doc("sheets/yours").onSnapshot((snap) => {
      if (snap.metadata && snap.metadata.hasPendingWrites) return;
      if (first && !snap.metadata.fromCache) { first = false; clearTimeout(timer); }
      if (snap.exists) {
        const data = snap.data();
        const mine = JSON.stringify(cleanValues(state.yours)) === JSON.stringify(data.values);
        if (!mine && !saving && !savePending) { adoptSaved(data, "saved"); render(); }
        else if (mine) setStatus("ok", `Your numbers saved ${data.updatedAt ? hhmm(new Date(data.updatedAt)) : ""}`);
      } else if (!state.touched) {
        setStatus("", "Your numbers: a copy of the plan");
      }
    }, () => { clearTimeout(timer); setStatus("", "Saving is unavailable right now"); });
    db.doc("sheets/decisions").onSnapshot((snap) => {
      if (snap.metadata && snap.metadata.hasPendingWrites) return;
      if (snap.exists && snap.data().picks) {
        state.picks = Object.assign({}, snap.data().picks);
        if (state.tab === "plan") renderDecisions();
      }
    }, () => {});
  }

  // ------------------------------------------------------------------ wiring
  document.querySelectorAll(".tab").forEach((t) => t.addEventListener("click", () => setTab(t.dataset.tab, true)));
  window.addEventListener("hashchange", () => setTab(location.hash.slice(1), false));
  function segWire(id, onPick) {
    $(id).querySelectorAll("button").forEach((b) => b.addEventListener("click", () => {
      $(id).querySelectorAll("button").forEach((x) => x.setAttribute("aria-pressed", x === b ? "true" : "false"));
      onPick(b.dataset.v);
    }));
  }
  segWire("#aim-seg", (v) => { state.settings.aim = v; render(); });
  segWire("#zoom-seg", (v) => { state.settings.zoom = v === "zoom"; render(); });
  segWire("#lua-source", (v) => { state.luaSource = v; renderBuild(); });
  let wobbleTimer = null;
  $("#wobble").addEventListener("input", (e) => {
    state.settings.wobble = Number(e.target.value);
    $("#wobble-v").textContent = `${num(state.settings.wobble)}°`;
    clearTimeout(wobbleTimer);
    wobbleTimer = setTimeout(render, 250);
  });
  function askReplace(label, vals, from) {
    const slot = $("#confirm-slot");
    slot.replaceChildren(el("span", { class: "inline-confirm" }, [
      document.createTextNode(`Replace your numbers with ${label}?`),
      el("button", { class: "btn", text: "Replace", onclick: () => { state.yours = Object.assign({}, vals); state.from = from; state.touched = true; slot.replaceChildren(); onValuesChanged(true); } }),
      el("button", { class: "btn ghost", text: "Cancel", onclick: () => slot.replaceChildren() }),
    ]));
  }
  $("#from-today").addEventListener("click", () => askReplace("today's", TODAY, "Today"));
  $("#from-plan").addEventListener("click", () => askReplace("the plan's", PLAN, "Plan"));
  $("#copy-lua").addEventListener("click", () => {
    const text = luaText();
    const msg = $("#copy-msg");
    const fallback = () => {
      const range = document.createRange();
      range.selectNodeContents($("#lua-preview"));
      const sel = window.getSelection();
      sel.removeAllRanges();
      sel.addRange(range);
      msg.textContent = "Selected: press Ctrl+C / Cmd+C to copy.";
    };
    try {
      navigator.clipboard.writeText(text).then(() => { msg.textContent = "Copied. Paste it into ReplicatedStorage.Shared.Config.BalanceConfig."; }, fallback);
    } catch (e) { fallback(); }
  });
  $("#dl-lua").addEventListener("click", async () => {
    const msg = $("#copy-msg");
    if (!state.downloads) return;
    try { await state.downloads.save({ filename: "BalanceConfig.lua.txt", data: luaText() }); msg.textContent = "Saved."; }
    catch (e) { msg.textContent = e && e.code === "declined" ? "Download cancelled." : "Download isn't available here; use Copy."; }
  });
  let resizeTimer = null;
  window.addEventListener("resize", () => { clearTimeout(resizeTimer); resizeTimer = setTimeout(render, 200); });

  setTab(location.hash.slice(1) || "plan", false);
  connect();
})();
