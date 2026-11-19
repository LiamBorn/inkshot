// UpdateList preview engine (roblox-ui-motion-plan, 2026-11-11). Draws the user's Figma "UpdateList" (Splatoon UI › InkShot,
// GROUP 1701:101: WHAT'S NEW, four news cards with the torn white panel and the vertical "UPDATE N", the 35 % pager) from its exported
// art (art/panel.png, the card art) in Roblox's FredokaOne, over today's live lobby (PartyUI's PU.lobby + the TopBar with News turned
// into "Update List"). Every motion of PLAN.md §5 (M#) is a call on the returned ui that schedules itself with K.at; the numbers are the
// plan's numbers. Switches: UL.FX (one per Roblox switch in PLAN.md).
(() => {
  const UL = (window.UL = {});
  const { N } = PU;
  const FSK = 1.155; // Figma Fredoka -> Roblox FredokaOne (the importer's factor)
  const f2 = (v) => Math.round(v * 100) / 100;
  const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
  const mod = (a, n) => ((a % n) + n) % n;
  // Roblox's Back Out (overshoot 1.70158); the kit's outBack is milder
  const backOut = (UL.backOut = (p) => { const c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(p - 1, 3) + c1 * Math.pow(p - 1, 2); });
  const C = (UL.C = { head: "#151515", body: "#3a3a3a", tag: "rgba(58,58,58,.4)", ink: "#141418", wipe: "#9be22d", ring: "#ffffff", glow: "#49f365", white: "#ffffff" });
  // switches (PLAN §5 / §8): wrap D11, shine D16, dim D19, close button D7, art pop E3, the detail card D8, body text size D5
  UL.FX = { ink: true, wrap: true, shine: true, dim: true, closeBtn: true, artPop: true, detail: true, bodyK: 1.0, headK: FSK };

  // ---------- the data: what UpdateLog would hold (sample InkShot updates; PLAN §4b). Listed oldest first, like the module ----------
  const ART = (k) => "art/sample/" + k + ".png";
  UL.LOG = [
    { u: 3, date: "28 Oct 2026", key: "arsenal", name: "ROCKET LAUNCHER", desc: "The rocket launcher joins the arsenal. A big splash, a slow reload and a lot of fun. Find it on the Weapons screen." },
    { u: 3, date: "28 Oct 2026", key: "skins", name: "36 NEW SKINS", desc: "Open crates to collect weapon skins, then wear a different one on every gun." },
    { u: 3, date: "28 Oct 2026", key: "raincloud", name: "RAIN CLOUD", desc: "A new special: call down a cloud that rains your ink across the enemy's turf." },
    { u: 4, date: "4 Nov 2026", key: "ffa", name: "FREE FOR ALL", desc: "Everyone for themselves on the Testing Map: 24 spawn points and a 3 second shield every time you drop in." },
    { u: 4, date: "4 Nov 2026", key: "specials", name: "SPLASH SPECIAL", desc: "Fill your special meter, then hit Q to burst a wave of ink all around you." },
    { u: 4, date: "4 Nov 2026", key: "grenade", name: "INK GRENADES", desc: "Press G to throw an ink grenade. It bursts into a big puddle of your team's colour." },
    { u: 5, date: "10 Nov 2026", key: "inspect", name: "WEAPON INSPECT", desc: "Press V to pull out your gun and spin it around. Check every skin you own up close, then jump straight back into the fight." },
    { u: 5, date: "10 Nov 2026", key: "parties", name: "PARTIES ARE HERE!", desc: "Team up with up to 3 friends. Invite them from the lobby, pick a mode together and queue as one team. Your party leader starts every match, and you stay together between matches." },
    { u: 5, date: "10 Nov 2026", key: "sniper", name: "SNIPER REBUILT", desc: "A brand new model, a longer laser and a cleaner charge shot. Line up those long shots!" },
    { u: 5, date: "10 Nov 2026", key: "thirdp", name: "THIRD PERSON", desc: "Pick 1st or 3rd person in Settings, under Controls. Your shots still land right on the crosshair." },
  ];
  UL.NEW = { u: 6, date: "11 Nov 2026", key: "tidepool", name: "TIDE POOL SKIN", desc: "A new skin for the Ink AK, only in the Koi Crate this week. Will you be the first to pull it?" };
  // the four cards exactly as drawn in the frame (their art + copy; for the Figma comparison still only)
  UL.FIGMA = [1, 2, 3, 4].map((i) => ({ u: 1, key: "f" + i, art: `art/art${i}.png`, artBox: [[2, 0, 347, 325], [1, 0, 347, 332], [0, 0, 350, 336], [0, 0, 350, 336]][i - 1],
    name: "STORY MODE:\nCHAPTER 5 IS OUT!", desc: "The Chaos Core is on the brink of activation,\nthreatening to plunge the city into total\nmayhem. Can you stop it in time?" }));
  // newest first: by Update number (high first), then in the order written within an update (PLAN D3)
  UL.order = (log) => log.map((e, i) => ({ ...e, i, art: e.art || ART(e.key) })).sort((a, b) => b.u - a.u || a.i - b.i);

  // ---------- geometry: the Figma board for pc / tv / ultrawide; touch layouts for tablet / phone (PLAN §6) ----------
  // card (design px, Figma): 350 x 459; art 350 x 336 at the top (its top ~53 px is the pop-out); panel 350 x 152 at y 307
  const CARD = { w: 350, h: 459, artH: 336, panelY: 307, panelH: 152,
    head: { x: 23, y: 25, w: 225, fs: 21.9, lh: 24.96 }, body: { x: 24, y: 83, w: 273, fs: 13.7, lh: 13.92 }, tag: { x: 322, y: 106, fs: 13.7, lh: 13.92 } };
  UL.CARD = CARD;
  // the torn white panel (Figma "Panel" 1993:45, SVG path read 2026-11-11). Points below y 76 move down when the panel grows (the detail
  // card), which is what a Roblox 9-slice of the panel picture does (SliceCenter 20, 30, 330, 132)
  const PANEL_D = "M1.19999 0L11.3477 1.41139L21.4953 0.754744L31.643 2.16613L41.7906 1.50949L62.086 0.196206L82.3813 3.01898L103.356 0.537794L124.331 0.831135L145.307 3.1412L166.282 1.82116L187.257 4.51013L208.24 2.7623L229.215 2.81119L250.19 3.32454L271.165 3.21454L299.526 1.03401V4.65306L298.522 5.97789L299.526 7.62585V10.9218L299.024 13.9592L299.526 17.5136L300.028 20.6803L299.526 24.1054V27.4014L306.048 21.1973L310.062 18.0952L312.571 14.9932L315.393 12.9015L316.208 10.8098L319.845 8.69441L322.668 7.11972L323.483 5.54502L324.298 3.97032L327.12 2.39563H332.138L337.656 1.03401L343.175 2.39563H348.069L349.762 33.5877L349.211 64.7797L348.34 95.9717L350 127.176L347.808 149.189L326.833 149.25L305.858 151.096L284.883 151.303L263.908 150.484L242.925 152L221.95 150.154L200.974 151.597L179.999 147.942L159.024 149.103L138.049 147.685L117.074 148.553L96.0907 148.737L75.1156 148.761L56.9984 149.064L38.8811 148.332L20.7638 148.635L2.64654 149.971L10.2808 134.375L1.91505 118.779L1.40546 87.5748L1.5493 71.9788L1.69313 56.3828L0 25.1907L1.19999 0Z";
  const PANEL_PTS = (() => { const pts = []; let x = 0, y = 0; for (const m of PANEL_D.matchAll(/([MLHVZ])([^MLHVZ]*)/g)) { const n = m[2].trim().split(/[ ,]+/).filter(Boolean).map(Number);
    if (m[1] === "M" || m[1] === "L") for (let i = 0; i < n.length; i += 2) { x = n[i]; y = n[i + 1]; pts.push([x, y]); } else if (m[1] === "H") { x = n[0]; pts.push([x, y]); } else if (m[1] === "V") { y = n[0]; pts.push([x, y]); } } return pts; })();
  UL.panelPath = (h, w = 350) => "M" + PANEL_PTS.map(([x, y]) => `${f2(x > 175 ? x + w - 350 : x)} ${f2(y > 76 ? y + h - 152 : y)}`).join("L") + "Z";
  UL.geom = (kind, W, H) => {
    if (kind === "phone") return { kind, W, H, k: 0.74, per: 3, step: 293, slot0: 126, cardY: 76, title: { cx: W / 2, y: 6, fs: 50 },
      pager: { x: (W - 350 * 0.763) / 2, y: 438, f: 0.763 }, close: { x: W - 18 - 75 * 0.763, y: 8, f: 0.763 }, body: false, headBump: 1.25,
      detail: { k: 1.0, cy: 276, bodyFs: 21.9, bodyLh: 25, side: { px: 330, py: 22, pw: 430 } }, touch: true };
    if (kind === "tablet") return { kind, W, H, k: 0.9, per: 3, step: 351, slot0: 25, cardY: 168, title: { cx: W / 2, y: 42, fs: 72 },
      pager: { x: (W - 350 * 0.842) / 2, y: 650, f: 0.842 }, close: { x: W - 25 - 75 * 0.842, y: 48, f: 0.842 }, body: true, headBump: 1,
      detail: { k: 1.12, cy: 420, bodyFs: 17.5, bodyLh: 20.5, panelTop: 307 }, touch: true };
    const s = Math.min(W / 1920, H / 1080) * (kind === "tv" ? 0.92 : 1);
    const ox = (W - 1920 * s) / 2, oy = (H - 1080 * s) / 2;
    return { kind, W, H, s, ox, oy, k: s, per: 4, step: 400 * s, slot0: ox + 183 * s, cardY: oy + 310 * s,
      title: { cx: ox + 960.5 * s, y: oy + 113 * s, fs: 75 * FSK * s }, pager: { x: ox + 785 * s, y: oy + 893 * s, f: s },
      close: { x: ox + 1662 * s, y: oy + 120 * s, f: s }, body: true, headBump: 1,
      detail: { k: 1.3 * s, cy: oy + 566 * s, bodyFs: 17.5, bodyLh: 20.5, panelTop: 307 }, touch: false };
  };

  // ---------- one news card (built at design px inside a wrap scaled by k) ----------
  const buildCard = (layer, ent, o = {}) => {
    const wrap = K.h("div", "ul-abs ul-wrap", layer); K.box(wrap, 0, 0, CARD.w, CARD.h);
    const inner = K.h("div", "ul-abs", wrap); K.box(inner, 0, 0, CARD.w, CARD.h); inner.style.transformOrigin = "50% 55%";
    const artG = K.h("div", "ul-abs", inner); K.box(artG, 0, 0, CARD.w, CARD.artH); artG.style.transformOrigin = "50% 100%";
    const art = K.h("img", "ul-img", artG); art.src = ent.art; const ab = ent.artBox || [0, 0, 350, 336]; K.box(art, ...ab);
    const pTop = o.panelTop || CARD.panelY;
    const panel = K.h("div", "ul-abs ul-panel", inner); K.box(panel, 0, pTop, CARD.w, o.panelH || CARD.panelH);
    panel.innerHTML = `<svg width="100%" height="100%" viewBox="0 0 350 152" preserveAspectRatio="none"><path fill="#fff" d="${UL.panelPath(152)}"/></svg>`;
    const psvg = panel.firstChild, ppath = psvg.firstChild; let curH = 152, curW = 350;
    const setPanelH = (h, w = 350) => { if (Math.abs(h - curH) < 0.05 && Math.abs(w - curW) < 0.05) return; curH = h; curW = w; psvg.setAttribute("viewBox", `0 0 ${f2(w)} ${f2(h)}`); ppath.setAttribute("d", UL.panelPath(h, w)); };
    const pc = K.h("div", "ul-abs", inner); K.box(pc, 0, pTop, CARD.w, o.panelH || CARD.panelH);
    // headline: FredokaOne at 1.155 x, up to 2 lines in the 225 px box; a longer name shrinks to fit (Roblox: TextScaled + a max size)
    const hk = UL.FX.headK * (o.headBump || 1);
    const head = K.h("div", "ul-t ul-head", pc); K.box(head, CARD.head.x, CARD.head.y, o.headW || CARD.head.w);
    const hfs = CARD.head.fs * hk, hlh = CARD.head.lh * hk;
    Object.assign(head.style, { fontSize: f2(hfs) + "px", lineHeight: f2(hlh) + "px", color: C.head });
    head.textContent = ent.name;
    // body: 3 lines, cut with "…" (Roblox: TextTruncate AtEnd); the detail card shows all of it
    const bk = UL.FX.bodyK * FSK;
    const body = K.h("div", "ul-t ul-body", pc); K.box(body, CARD.body.x, CARD.body.y, CARD.body.w, CARD.body.lh * bk * 3 + 1);
    Object.assign(body.style, { fontSize: f2(CARD.body.fs * bk) + "px", lineHeight: f2(CARD.body.lh * bk) + "px", color: C.body });
    body.textContent = ent.desc;
    if (o.noBody) body.style.display = "none";
    // the update number, read bottom to top on the panel's right (Figma rotation 90 -> Roblox Rotation -90)
    const tag = K.h("div", "ul-t ul-tag", pc); K.box(tag, CARD.tag.x, CARD.tag.y);
    Object.assign(tag.style, { fontSize: f2(CARD.tag.fs * FSK) + "px", lineHeight: f2(CARD.tag.lh * FSK) + "px", color: C.tag });
    tag.textContent = "UPDATE " + ent.u;
    // the CardShine band (live since 11-08), once for a new update (D16)
    const sh = K.h("div", "ul-abs ul-shine", inner); K.box(sh, 0, 50, CARD.w, CARD.h - 50); const band = K.h("div", "", sh);
    let fitted = false;
    const fit = () => { // shrink the headline until it fits 2 lines (min 70 %)
      // measure only once the card is laid out (a hidden card has no height yet)
      if (fitted || document.fonts.status !== "loaded" || head.scrollHeight === 0) return; fitted = true;
      let fs = hfs, lh = hlh; for (let i = 0; i < 12 && head.scrollHeight > hlh * 2 + 2; i++) { fs *= 0.96; lh *= 0.96; head.style.fontSize = f2(fs) + "px"; head.style.lineHeight = f2(lh) + "px"; }
      // the description starts right under the name (UIListLayout): 3 lines under a 2-line name, 4 under a 1-line name (D4)
      const lines = Math.max(1, Math.round(head.scrollHeight / lh)), bt = CARD.head.y + lines * lh + 0.4, blh = CARD.body.lh * bk;
      const max = Math.max(1, Math.floor((CARD.panelH - 10 - bt) / blh));
      body.style.top = f2(bt) + "px"; body.style.webkitLineClamp = max; body.style.height = f2(max * blh + 1) + "px";
      v.bodyTop = bt;
    };
    const v = { wrap, inner, artG, art, panel, pc, head, body, tag, sh, band, fit, ent, setPanelH, bodyTop: CARD.body.y };
    return v;
  };
  UL.buildCard = buildCard;
  // stage px of a point inside an element (fx, fy = 0..1 of its box, transforms included)
  UL.pt = (el, fx = 0.5, fy = 0.5) => { const s = K.stage.getBoundingClientRect(), r = el.getBoundingClientRect(), kx = s.width / K.W, ky = s.height / K.H; return [(r.left - s.left + r.width * fx) / kx, (r.top - s.top + r.height * fy) / ky]; };

  // ---------- the screen ----------
  UL.build = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || 1920, H = o.H || 1080, G = UL.geom(kind, W, H), L = o.L;
    const k = G.k, per = G.per;
    let list = UL.order(o.log || UL.LOG);
    const lastSeen = o.lastSeen == null ? 99 : o.lastSeen;
    const root = N(parent, 0, 0, W, H, { a: 0 }); root.e.style.overflow = "hidden"; root.e.style.zIndex = 40;
    const scrim = N(root.e, 0, 0, W, H); scrim.e.style.background = "rgba(0,0,0,.8)"; // Figma's Background: black 80 % (over the live lobby)
    // title
    const title = N(root.e, G.title.cx - 400, G.title.y, 800, null, { a: 0 }); title.e.className = "pu-abs ul-t ul-title";
    Object.assign(title.e.style, { fontSize: f2(G.title.fs) + "px", textShadow: `0 ${f2(3.84 * (G.s || 0.6))}px ${f2(7.68 * (G.s || 0.6))}px rgba(0,0,0,.5)` });
    title.e.textContent = "WHAT’S NEW";
    // the strip of cards
    const strip = K.h("div", "ul-abs", root.e); K.box(strip, 0, 0, W, H);
    const inkL = K.h("div", "ul-abs", root.e); K.box(inkL, 0, 0, W, H);
    const pos = K.val(0), drag = K.val(0);
    let cards = [];
    const layout = () => {
      const n = Math.max(1, Math.ceil(list.length / per));
      cards.forEach((c, gi) => { c.gi = gi; c.pg = Math.floor(gi / per); c.j = gi % per; c.m = Math.min(per, list.length - c.pg * per); });
      return n;
    };
    let nPages = 1;
    const pageX = (c) => {
      if (c.m === per) return G.slot0 + c.j * G.step;
      const span = (c.m - 1) * G.step + CARD.w * k; return W / 2 - span / 2 + c.j * G.step; // a short last page is centred (D9)
    };
    const pitch = per * G.step;
    const rel = (p, ps) => { let r = p - ps; if (UL.FX.wrap && nPages > 1) { r = mod(r, nPages); if (r > nPages / 2) r -= nPages; } return r; };
    const c0 = G.slot0 + (CARD.w * k) / 2, cN = G.slot0 + (per - 1) * G.step + (CARD.w * k) / 2, zw = 0.6 * CARD.w * k;
    const edge = (cx) => clamp((cx - (c0 - zw)) / zw) * clamp((cN + zw - cx) / zw);
    const makeCard = (ent) => {
      const v = buildCard(strip, ent, { noBody: !G.body, headBump: G.headBump, headW: G.body ? CARD.head.w : 290 });
      const c = { ...v, a: K.val(0), dy: K.val(0), hov: K.val(0), ps: K.val(1), artS: K.val(1), tagA: K.val(1), dimA: K.val(1), hide: K.val(1), shineAt: -1e9, isNew: ent.u > lastSeen, x: 0, y: 0 };
      K.onRender((t) => {
        const ps = pos.v + drag.v, r = rel(c.pg, ps);
        const x = pageX(c) + r * pitch, y = G.cardY + c.dy.v * k;
        c.x = x; c.y = y;
        const al = c.a.v * edge(x + (CARD.w * k) / 2) * c.dimA.v * c.hide.v;
        if (al < 0.003) { c.wrap.style.display = "none"; return; }
        c.wrap.style.display = ""; c.wrap.style.opacity = al > 0.999 ? "1" : al.toFixed(3);
        c.fit();
        c.wrap.style.transform = `translate(${f2(x)}px,${f2(y)}px) scale(${k})`;
        c.inner.style.transform = `scale(${((1 + 0.04 * c.hov.v) * c.ps.v).toFixed(4)})`;
        c.artG.style.transform = `translateY(${f2(-8 * c.hov.v)}px) scale(${c.artS.v.toFixed(4)})`;
        c.tag.style.opacity = c.tagA.v.toFixed(3);
        const once = t - c.shineAt, p = once >= 0 && once < 0.8 ? once / 0.8 : -1;
        c.band.style.left = p < 0 ? "-400px" : f2((-0.45 + 1.6 * p) * CARD.w) + "px";
      });
      return c;
    };
    cards = list.map(makeCard); nPages = layout();
    const page = () => mod(Math.round(pos.b), nPages);
    const onPage = (p) => cards.filter((c) => c.pg === p);

    // ---------- pager (Figma Pager 1993:72: ‹ box, ticket pill "1/3", › box; the group at 35 %) ----------
    const f = G.pager.f;
    const pager = N(root.e, G.pager.x, G.pager.y, 350 * f, 76 * f, { a: 0 });
    const glyph = (parent, text, x, y, size, pad) => { const g = K.h("div", "ul-glyph" + (pad ? " pad" : ""), parent); K.box(g, x, y, size, size); g.style.fontSize = f2(size * 0.44) + "px"; g.textContent = text; return g; };
    const box = (x, label, rot) => {
      const e = K.h("div", "ul-abs", pager.e); K.box(e, x * f, 0, 75 * f, 76 * f); e.style.background = "#fff"; e.style.transformOrigin = "50% 50%";
      const t = K.h("div", "ul-t ul-center", e); K.box(t, 0, 0, 75 * f, 76 * f); t.style.fontSize = f2(40 * FSK * f) + "px"; t.style.color = "#000"; t.textContent = label;
      if (rot) t.style.transform = "rotate(180deg)";
      const b = { e, x: x * f, y: 0, hv: K.val(0), lit: K.val(0), pop: K.val(1), ps: K.val(1) };
      K.onRender(() => { const L = Math.max(b.hv.v, b.lit.v), a = (0.35 + 0.65 * L) * b.pop.v; e.style.opacity = a.toFixed(3); e.style.display = a < 0.003 ? "none" : "";
        e.style.transform = `scale(${((1 + 0.06 * L) * (0.4 + 0.6 * b.pop.v) * b.ps.v).toFixed(4)})`; });
      return b;
    };
    const prev = box(0, ">", true), next = box(275, ">", false);
    const pill = N(pager.e, 81 * f, 0, 187 * f, 76 * f, { a: 0.35, origin: "50% 50%" });
    pill.e.innerHTML = `<svg viewBox="0 0 187 77" width="100%" height="100%" preserveAspectRatio="none" style="position:absolute;left:0;top:0"><path d="M0 0H186.944L177.018 38.9274L186.944 76.1624H0L10.3858 38.0812L0 0Z" fill="#fff"/></svg>`;
    const clip = K.h("div", "ul-abs", pill.e); K.box(clip, 0, 0, 187 * f, 76 * f); clip.style.overflow = "hidden";
    const mkLab = () => { const t = K.h("div", "ul-t ul-center", clip); K.box(t, 0, 0, 187 * f, 76 * f); t.style.fontSize = f2(40 * FSK * f) + "px"; t.style.color = "#000"; return t; };
    const labA = mkLab(), labB = mkLab(); const roll = K.val(0); let rollDir = 1, shown = `1/${nPages}`, rid = 0;
    labA.textContent = `1/${nPages}`; labB.style.opacity = 0;
    K.onRender(() => { const r = roll.v, hh = 30 * f; labA.style.transform = `translateY(${f2(-r * hh * rollDir)}px)`; labA.style.opacity = (1 - r).toFixed(3); labB.style.transform = `translateY(${f2((1 - r) * hh * rollDir)}px)`; labB.style.opacity = r.toFixed(3); });
    const setCount = (p, n, dir) => { // M3 / M10 roll (0.18 Cubic Out): up for next, down for previous; a second turn mid-roll restarts it
      const txt = `${p}/${n}`; if (txt === shown) return;
      if (roll.v > 0) labA.textContent = shown; // the roll in flight jumps to its end first
      shown = txt; rollDir = dir >= 0 ? 1 : -1; labB.textContent = txt; roll.set(0); roll.to(1, 180, "outCubic");
      const id = ++rid; K.after(190, () => { if (id !== rid) return; labA.textContent = txt; roll.set(0); });
    };
    const arrowsShow = (on, ms = 0) => { [prev, next].forEach((b, i) => { if (ms) { if (on) { b.pop.set(0); b.pop.to(1, 280, backOut, 40 * i + 1); } else b.pop.to(0, 160, "inCubic"); } else b.pop.set(on ? 1 : 0); }); };
    arrowsShow(nPages > 1);
    // console glyphs (LB / RB beside the arrows, B on the close box)
    const pad = kind === "tv";
    if (pad) { glyph(pager.e, "LB", -46 * f, 20 * f, 36 * f, true); glyph(pager.e, "RB", 360 * f, 20 * f, 36 * f, true); }

    // ---------- close box (★ D7: not in the frame; the pager's box style, 35 %, top right in line with the title) ----------
    const cf = G.close.f;
    const close = N(root.e, G.close.x, G.close.y, 75 * cf, 76 * cf, { a: 0, origin: "50% 50%" });
    const closeS = K.h("div", "ul-abs", close.e); K.box(closeS, 0, 0, 75 * cf, 76 * cf); closeS.style.transformOrigin = "50% 50%";
    const closeBox = K.h("div", "ul-abs", closeS); K.box(closeBox, 0, 0, 75 * cf, 76 * cf); closeBox.style.background = "#fff";
    const cx = K.h("div", "ul-t ul-center", closeBox); K.box(cx, 0, 0, 75 * cf, 76 * cf); cx.style.fontSize = f2(40 * FSK * cf) + "px"; cx.style.color = "#000"; cx.textContent = "X";
    close.hv = K.val(0); close.ps = K.val(1); close.on = K.val(0);
    K.onRender(() => { closeBox.style.opacity = (0.35 + 0.65 * close.hv.v).toFixed(3); closeS.style.transform = `scale(${((1 + 0.06 * close.hv.v) * close.ps.v).toFixed(4)})`; });
    if (pad) glyph(close.e, "B", -44 * cf, 20 * cf, 36 * cf, true);
    if (!UL.FX.closeBtn) close.e.style.display = "none";

    // ---------- gamepad focus ring (white 4 px + green glow) ----------
    const ring = K.h("div", "ul-ring", root.e); const R = { x: K.val(0), y: K.val(0), w: K.val(10), h: K.val(10), a: K.val(0) };
    K.onRender(() => { ring.style.opacity = R.a.v.toFixed(3); K.box(ring, f2(R.x.v), f2(R.y.v), f2(R.w.v), f2(R.h.v)); });
    const aHint = pad ? glyph(root.e, "A", 0, 0, 40 * k, true) : null;
    if (aHint) { aHint.style.opacity = 0; K.onRenderLate(() => { aHint.style.opacity = R.a.v.toFixed(3); K.box(aHint, f2(R.x.v + R.w.v - 26 * k), f2(R.y.v + R.h.v - 26 * k), 40 * k, 40 * k); }); }

    const ui = { root, G, pos, drag, cards, title, pager, prev, next, pill, close, list: () => list, pages: () => nPages, page };
    const robloxBump = (b) => { b.ps.to(0.94, 60, "inQuad"); b.ps.to(1, 140, backOut, 60); };
    const splatAt = (parentEl, before, cxp, cyp, size, color, rot) => PU.ink(parentEl, before, cxp, cyp, size, color, { rot: rot || 0 });
    const shineNew = (p, delay) => { if (!UL.FX.shine) return; let j = 0; onPage(p).filter((c) => c.isNew).forEach((c) => { c.isNew = false; K.after(delay + 80 * j++, () => { c.shineAt = K.t; }); }); };

    // ---------- M1 open: at the SPAWN wipe's reveal (or straight away when it pops on join, M14) ----------
    ui.present = (t) => K.at(t, () => { root.a.set(1); scrim.a.set(1); });
    ui.reveal = (t, o2 = {}) => K.at(t, () => {
      root.a.set(1);
      const p = page();
      title.a.set(0); title.dy.set(-14); title.a.to(1, 150, "outQuad", 1); title.dy.to(0, 150, "outCubic", 1);
      cards.forEach((c) => { if (c.pg !== p) { c.a.set(1); c.dy.set(0); c.artS.set(1); c.tagA.set(1); } });
      onPage(p).forEach((c) => {
        const d = 100 + 50 * c.j;
        c.a.set(0); c.dy.set(-14); c.a.to(1, 150, "outQuad", d); c.dy.to(0, 180, "outCubic", d);
        if (UL.FX.artPop) { c.artS.set(0.9); c.artS.to(1, 220, backOut, d + 60); }
        c.tagA.set(0); c.tagA.to(1, 120, "outQuad", d + 120);
      });
      pager.a.set(0); pager.dy.set(18 * f); pager.a.to(1, 150, "outQuad", 300); pager.dy.to(0, 150, "outCubic", 300);
      close.a.set(0); close.dx.set(20 * cf); close.a.to(1, 150, "outQuad", 300); close.dx.to(0, 150, "outCubic", 300);
      shineNew(p, 450);
      if (o2.focus) ui.focus(K.t + 0.45, 0);
    });
    // open with the wipe (D1: News -> Update List in the top bar; your 10-13 / 11-06 SPAWN wipe at menu speed)
    ui.openWipe = (t, o2 = {}) => {
      const w = UL.wipe(parent, W, H, t, C.wipe);
      ui.present(w.coverAt); if (L) L.dim(w.coverAt, true, 1);
      ui.reveal(w.revealAt + 0.05, o2);
      return w;
    };
    // M14 on join: no wipe, the scrim fades in 0.20 s, then M1
    ui.openJoin = (t, o2 = {}) => {
      K.at(t, () => { root.a.set(1); scrim.a.set(0); scrim.a.to(1, 200, "outQuad"); title.a.set(0); cards.forEach((c) => c.a.set(0)); pager.a.set(0); close.a.set(0); });
      if (L) L.dim(t, true, 200);
      ui.reveal(t + 0.12, o2);
    };
    // straight to rest (stills)
    ui.openNow = () => { root.a.set(1); scrim.a.set(1); title.a.set(1); cards.forEach((c) => { c.a.set(1); }); pager.a.set(1); close.a.set(1);
      if (L) { L.hud.a.set(0); if (PU.FX.blur) L.blur.set(6 * (H / 1080)); } }; // the lobby HUD hidden from the first frame

    // ---------- M8 close (✕, Backspace, B, a click on the dark space): cards fold up, then everything fades; no wipe ----------
    ui.close = (t) => K.at(t, () => {
      if (ui.det) { ui.detailClose(K.t); K.after(200, () => ui.close(K.t)); return; }
      const p = page(); const pcs = onPage(p).slice().reverse();
      pcs.forEach((c, i) => { c.a.to(0, 90, "inQuad", 20 * i + 1); c.dy.to(-10, 90, "inQuad", 20 * i + 1); });
      const d = 20 * pcs.length + 60;
      [title, pager, close].forEach((n) => { n.a.to(0, 200, "inCubic", d); });
      root.s.to(0.985, 200, "inCubic", d); scrim.a.to(0, 220, "inQuad", d);
      R.a.to(0, 120, "linear");
      if (L) L.dim(K.t + (d + 120) / 1000, false, 150);
      K.after(d + 240, () => { root.a.set(0); root.s.set(1); });
    });

    // ---------- M3 turn a page (‹ ›, Q / E, LB / RB, the wheel, ▶ past the last card): the strip slides 0.30 s Cubic Out ----------
    ui.turn = (t, dir, via = "click") => K.at(t, () => {
      if (ui.det) return;
      const b = dir > 0 ? next : prev;
      if (via === "click") { robloxBump(b); if (UL.FX.ink) splatAt(pager.e, b.e, b.x + 37.5 * f, 38 * f, 108 * f, C.white, dir > 0 ? 14 : -14); }
      b.lit.set(0); b.lit.to(1, 80, "outQuad"); b.lit.to(0, 160, "outQuad", via === "click" ? 300 : 80); // a press lights the box too (touch has no hover)
      if (nPages < 2) return;
      let target = Math.round(pos.b) + dir;
      if (!UL.FX.wrap && (target < 0 || target > nPages - 1)) { drag.to(-0.04 * dir, 90, "outQuad"); drag.to(0, 160, "outQuad", 90); return; }
      pos.to(target, 300, "outCubic");
      const p = mod(target, nPages); setCount(p + 1, nPages, dir);
      shineNew(p, 340);
      if (ui.focused != null) ui.focus(K.t, ui.focused, 300);
    });
    let lastWheel = -1;
    ui.wheel = (t, dir) => K.at(t, () => { if (K.t - lastWheel < 0.18) return; lastWheel = K.t; ui.turn(K.t, dir, "wheel"); }); // M4: one page per notch, 0.18 s gate
    // M5 swipe: the strip follows the finger 1:1; past 18 % of a page or a flick turns (0.26 s), less settles back (0.22 s)
    ui.dragTo = (t, px, ms) => K.at(t, () => drag.to(px / pitch, ms, "linear")); // px > 0: the finger moves left (towards the next page)
    ui.release = (t, flick = false) => K.at(t, () => {
      const d = drag.v; const from = pos.v + d; pos.set(from); drag.set(0);
      const base = Math.round(pos.b - d);
      let target = base;
      if (Math.abs(d) > 0.18 || flick) target = base + Math.sign(d);
      pos.to(target, target === base ? 220 : 260, "outCubic");
      if (target !== base) { const p = mod(target, nPages); setCount(p + 1, nPages, Math.sign(d)); shineNew(p, 300); }
    });

    // ---------- M6 hover / pad focus on a card: grow 4 %, the art lifts 8 px; no ink ----------
    const cardOn = (j) => onPage(page())[j];
    ui.hoverCard = (t, j, on = true) => K.at(t, () => { const tgt = on ? cardOn(j) : null; cards.forEach((c) => { const want = c === tgt ? 1 : 0; if (c.hov.b !== want) c.hov.to(want, 100, "outQuad"); }); });
    ui.cardPt = (j, fx = 0.5, fy = 0.5) => () => UL.pt(cardOn(j).inner, fx, fy);
    ui.boxPt = (b) => () => K.centre(b.e);
    // hover on the pager / close boxes: the box lights to full and grows 6 % (D6)
    ui.hoverBox = (t, b, on = true) => K.at(t, () => b.hv.to(on ? 1 : 0, on ? 100 : 120, "outQuad"));

    // ---------- M7 the detail card (★ D8): the clicked card grows to the middle and its panel opens to the whole description ----------
    const D = G.detail;
    ui.detail = (t, j) => K.at(t, () => {
      if (!UL.FX.detail) return;
      const c = cardOn(j); if (!c || ui.det) return;
      // press: the card squashes (0.96); its white splat lands behind the opened card's panel, at its left end (I2: your 11-04 rule,
      // the button's own colour, on a click only), as the card arrives
      c.ps.to(0.96, 60, "inQuad"); c.ps.to(1, 140, backOut, 60);
      K.after(90, () => {
        const layer = K.h("div", "ul-abs", root.e); K.box(layer, 0, 0, W, H); layer.style.zIndex = 5;
        const v = buildCard(layer, c.ent, { headBump: G.headBump, headW: G.body ? CARD.head.w : 290 });
        v.body.style.display = "none"; v.tag.style.opacity = 1;
        // the whole description + the date line
        const SD = D.side, pw = SD ? SD.pw : CARD.w;
        if (SD) { v.head.style.width = pw - CARD.head.x - 52 + "px"; }
        v.fit(); const top0 = v.bodyTop + 2;
        const full = K.h("div", "ul-t ul-full", v.pc); K.box(full, CARD.body.x, top0, (SD ? pw - CARD.body.x - 52 : CARD.body.w + 6));
        Object.assign(full.style, { fontSize: D.bodyFs + "px", lineHeight: D.bodyLh + "px", color: C.body, whiteSpace: "normal" }); full.textContent = c.ent.desc;
        const date = K.h("div", "ul-t", v.pc); Object.assign(date.style, { fontSize: f2(13.7 * FSK) + "px", color: "rgba(58,58,58,.6)" });
        date.textContent = `Update ${c.ent.u} · ${c.ent.date || ""}`;
        const fullH = full.offsetHeight;
        const pH0 = Math.max(CARD.panelH, top0 + fullH + 46);
        const pX = SD ? SD.px : 0, pT = SD ? SD.py : D.panelTop, pH = SD ? Math.max(CARD.artH - SD.py, pH0) : pH0;
        const dH = Math.max(CARD.artH, pT + pH), dW = Math.max(CARD.w, pX + pw);
        K.box(date, CARD.body.x, top0 + fullH + 12);
        const u = K.val(0), pv = K.val(0), fa = K.val(0);
        const from = { x: c.x, y: c.y, k }, to = { x: W / 2 - (dW * D.k) / 2, y: D.cy - (dH * D.k) / 2, k: D.k };
        K.onRender(() => {
          v.fit();
          const e = u.v, x = from.x + (to.x - from.x) * e, y = from.y + (to.y - from.y) * e, kk = from.k + (to.k - from.k) * e;
          v.wrap.style.transform = `translate(${f2(x)}px,${f2(y)}px) scale(${kk.toFixed(4)})`;
          const q = pv.v, ph = CARD.panelH + (pH - CARD.panelH) * q, pt = CARD.panelY + (pT - CARD.panelY) * q, px = pX * q, pww = CARD.w + (pw - CARD.w) * q;
          K.box(v.panel, px, pt, pww, ph); K.box(v.pc, px, pt, pww, ph); v.setPanelH(ph, pww);
          v.tag.style.left = f2(pww - (CARD.w - CARD.tag.x)) + "px";
          full.style.opacity = fa.v.toFixed(3); date.style.opacity = fa.v.toFixed(3);
          v.wrap.style.opacity = c.a.v > 0 ? "1" : "0";
        });
        c.hide.set(0); c.hov.set(0);
        u.to(1, 240, "outCubic"); pv.to(1, 240, "outCubic", 60); fa.to(1, 160, "outQuad", 140);
        if (UL.FX.ink) K.after(200, () => PU.inkLeft(layer, v.wrap, to.x + pX * D.k, to.y + pT * D.k, CARD.panelH * D.k, C.white));
        if (UL.FX.dim) cards.forEach((o3) => { if (o3 !== c) o3.dimA.to(0.3, 150, "outQuad"); });
        pager.a.to(0, 120, "inQuad");
        ui.det = { c, layer, u, pv, fa, j };
        if (R.a.b > 0) { R.a.to(0, 100, "linear"); }
      });
    });
    ui.detailClose = (t) => K.at(t, () => {
      const d = ui.det; if (!d) return; ui.det = null;
      d.fa.to(0, 80, "inQuad"); d.pv.to(0, 160, "inCubic"); d.u.to(0, 180, "inCubic", 40);
      if (UL.FX.dim) cards.forEach((o3) => { if (o3 !== d.c) o3.dimA.to(1, 150, "outQuad", 80); });
      pager.a.to(1, 150, "outQuad", 120);
      K.after(225, () => { d.c.hide.set(1); d.layer.remove(); if (ui.focused != null) { R.a.to(1, 120, "linear"); ui.focus(K.t, ui.focused); } });
    });
    ui.detailCard = () => ui.det;

    // ---------- M9 gamepad focus ring: glides 0.12 s Cubic Out (0.30 s when it rides a page turn) ----------
    ui.focus = (t, j, ms = 120) => K.at(t, () => {
      ui.focused = j;
      const p = page(), c = onPage(p)[Math.min(j, onPage(p).length - 1)]; if (!c) return;
      const x = pageX(c), pad2 = 10 * k, gw = CARD.w * k * 1.04, gh = (CARD.h - 50) * k * 1.04;
      const tx = x + (CARD.w * k - gw) / 2 - pad2, ty = G.cardY + 50 * k + ((CARD.h - 50) * k - gh) / 2 - pad2 - 0.02 * CARD.h * k;
      if (R.a.b < 0.5) { R.x.set(tx); R.y.set(ty); R.w.set(gw + 2 * pad2); R.h.set(gh + 2 * pad2); R.a.to(1, 120, "linear"); }
      else { R.x.to(tx, ms, "outCubic"); R.y.to(ty, ms, "outCubic"); R.w.to(gw + 2 * pad2, ms, "outCubic"); R.h.to(gh + 2 * pad2, ms, "outCubic"); }
      cards.forEach((o3) => { o3.hov.to(o3 === c ? 1 : 0, 100, "outQuad"); });
    });
    // D-pad ▶ / ◀: next card; past the page's edge it turns the page (D13)
    ui.padMove = (t, dir) => K.at(t, () => {
      const p = page(), m = onPage(p).length, j = (ui.focused || 0) + dir;
      if (j >= m) { ui.focused = 0; ui.turn(K.t, 1, "pad"); }
      else if (j < 0) { const np = mod(p - 1, nPages); ui.focused = onPage(np).length - 1; ui.turn(K.t, -1, "pad"); }
      else ui.focus(K.t, j);
    });
    ui.closeBox = close;
    ui.pressBox = (t, b, run) => K.at(t, () => { b.ps.to(0.94, 60, "inQuad"); b.ps.to(1, 140, backOut, 60); if (b.hv.b < 0.5) { b.hv.to(1, 80, "outQuad"); b.hv.to(0, 160, "outQuad", 300); } if (UL.FX.ink) splatAt(b === close ? root.e : pager.e, b.e, b.x + 37.5 * (b === close ? cf : f), b.y + 38 * (b === close ? cf : f), 108 * (b === close ? cf : f), C.white, -10); if (run) run(); });

    // ---------- an update is added while the lobby is up: rebuild the list (the new card goes first), the count / arrows follow ----------
    ui.setLog = (log, animate = false) => {
      const before = nPages; list = UL.order(log); cards.forEach((c) => c.wrap.remove()); cards = list.map(makeCard); nPages = layout(); ui.cards = cards;
      if (!animate) { cards.forEach((c) => c.a.set(root.a.v > 0 ? 1 : 0)); shown = labA.textContent = `${page() + 1}/${nPages}`; arrowsShow(nPages > 1); return; }
      // M10 an update arrives while it's open: page 1 re-drops (35 ms apart), the count rolls, the arrows pop in at page 2 (M20)
      const p = page();
      cards.forEach((c) => { c.a.set(c.pg === p ? 0 : 1); });
      onPage(p).forEach((c) => { const d = 35 * c.j + 1; c.dy.set(-14); c.a.to(1, 150, "outQuad", d); c.dy.to(0, 180, "outCubic", d); });
      if (nPages !== before) { setCount(p + 1, nPages, 1); pill.s.to(1.1, 100, "outQuad"); pill.s.to(1, 100, "outQuad", 100); }
      if (before < 2 && nPages > 1) arrowsShow(true, 1);
      shineNew(p, 300);
    };
    ui.cardAt = (gi) => cards[gi];
    return ui;
  };

  // ---------- the lobby's TopBar (Figma 1522:1791, live HudCorner at TopBarSize 1.75): News becomes "Update List" (D1) ----------
  const TBK = [
    { k: "close", label: "See less" },
    { k: "settings", label: "Settings", icon: "tb_settings@4x", size: 30 },
    { k: "updates", label: "Update List", icon: "tb_news@4x", size: 30 },
    { k: "daily", label: "Daily Rewards", icon: "tb_daily@4x", size: 30 },
    { k: "codes", label: "Codes", icon: "tb_codes@4x", size: 24 },
    { k: "playtime", label: "Playtime Rewards", icon: "tb_playtime@4x", size: 28 },
  ];
  UL.topbar = (L, kind) => {
    const b = kind === "phone" ? 1.8 : kind === "tablet" ? 1.75 * 1.22 * (L.H / 1080) : 1.75 * L.fs;
    const step = 32 * b, gx = L.gx, gy = L.gy, Hd = L.H2;
    L.gear.a.set(0);
    const prog = K.val(0);
    const pill = K.h("div", "ul-abs", Hd); Object.assign(pill.style, { background: "rgba(18,20,24,.95)", borderRadius: f2(17 * b) + "px", boxShadow: "0 2px 4px rgba(0,0,0,.4)" });
    const slots = TBK.map((d, i) => {
      const c = K.h("div", "ul-abs", Hd); c.style.width = "0px"; c.style.height = "0px";
      const hov = K.h("div", "ul-abs", c); K.box(hov, -15 * b, -15 * b, 30 * b, 30 * b); Object.assign(hov.style, { borderRadius: "50%", background: "rgba(201,201,201,.75)", opacity: 0 });
      let icon;
      if (d.icon) { icon = K.h("img", "ul-img", c); icon.src = "art/lobby/" + d.icon + ".png"; K.box(icon, (-d.size / 2) * b, (-d.size / 2) * b, d.size * b, d.size * b); }
      else { icon = K.h("div", "ul-t ul-center", c); K.box(icon, -15 * b, -15 * b, 30 * b, 30 * b); icon.style.fontSize = f2(20 * b) + "px"; icon.textContent = "X"; }
      return { d, i, c, hov, icon, hv: K.val(0), ps: K.val(1) };
    });
    const byKey = Object.fromEntries(slots.map((s) => [s.d.k, s]));
    // the name pill under the hovered button: white, radius 12, 24 tall, a pointer up (Fredoka Bold 15 -> FredokaOne)
    const tip = K.h("div", "ul-abs ul-tip", Hd); const tipP = K.h("i", "", tip); const tipL = K.h("b", "", tip);
    tipL.style.fontSize = f2(15 * FSK * b) + "px"; tipL.style.height = f2(24 * b) + "px"; tipL.style.lineHeight = f2(24 * b) + "px"; tipL.style.borderRadius = f2(12 * b) + "px"; tipL.style.padding = `0 ${f2(10 * b)}px`;
    Object.assign(tipP.style, { borderLeft: `${f2(6 * b)}px solid transparent`, borderRight: `${f2(6 * b)}px solid transparent`, borderBottom: `${f2(6 * b)}px solid #fff`, top: f2(-6 * b) + "px", left: f2(-6 * b) + "px" });
    const tipA = K.val(0), tipX = K.val(gx); let tipKey = null;
    const xOf = (key, p) => { const s = byKey[key]; if (key === "settings") return gx - p * step; return gx - s.i * step; };
    const drop = K.val(0), listTop = 124 * (L.H / 1080); // the players header's top (PU.lobby top0)
    K.onRender(() => {
      const p = prog.v;
      const left = gx - 17 * b - p * 5 * step, right = gx + 17 * b;
      K.box(pill, f2(left), f2(gy - 17 * b), f2(right - left), f2(34 * b));
      slots.forEach((s) => {
        const x = xOf(s.d.k, p);
        let a = 1;
        if (s.d.k === "close") a = clamp(p * 3 - 1.2);
        else if (s.d.k !== "settings") a = clamp((p * 5 - (s.i - 1)) * 2.5);
        s.c.style.left = f2(x) + "px"; s.c.style.top = f2(gy) + "px"; s.c.style.opacity = a.toFixed(3); s.c.style.transform = `scale(${s.ps.v.toFixed(3)})`;
        s.hov.style.opacity = s.hv.v.toFixed(3);
      });
      if (tipKey) { const tx = xOf(tipKey, p); if (Math.abs(tipX.b - tx) > 0.5) tipX.to(tx, 90, "outCubic"); }
      tip.style.left = f2(tipX.v) + "px"; tip.style.top = f2(gy + 17 * b + 6 * b - 6 * (1 - tipA.v)) + "px"; tip.style.opacity = tipA.v.toFixed(3);
    });
    K.onRenderLate(() => { // after PU's own renders, so a still is never a frame behind
      const p = prog.v; L.st.dx.set(-p * 5 * step); L.st.e.style.transform = `translate(${f2(-p * 5 * step)}px,0px)`;
      L.lb.dy.set(drop.v); L.lb.e.style.transform = `translate(0px,${f2(drop.v)}px)`;
    });
    const tb = { prog, b, step, slots, byKey };
    tb.pt = (key) => () => { const s = byKey[key]; return K.centre(s.icon); };
    tb.open = (t) => K.at(t, () => prog.to(1, 160, "outCubic"));
    tb.close = (t) => K.at(t, () => prog.to(0, 140, "inOutCubic", 40));
    tb.hover = (t, key) => K.at(t, () => {
      slots.forEach((s) => s.hv.to(s.d.k === key ? 1 : 0, s.d.k === key ? 80 : 100, "outCubic"));
      tipKey = key;
      if (key) {
        tipL.textContent = key === "settings" && prog.b < 0.5 ? "See more" : byKey[key].d.label;
        if (tipA.b < 0.5) tipX.set(xOf(key, prog.v)); tipA.to(1, 120, "outCubic");
        drop.to(kind === "phone" ? 0 : Math.max(0, gy + 17 * b + 6 * b + 24 * b + 8 - listTop), 160, "outCubic");
      } else { tipA.to(0, 100, "inCubic"); drop.to(0, 180, "outCubic", 80); }
    });
    tb.press = (t, key) => K.at(t, () => { const s = byKey[key]; s.ps.to(0.88, 60, "inQuad"); s.ps.to(1, 140, backOut, 60); });
    tb.label = (t, key, text) => K.at(t, () => { tipL.textContent = text; });
    return tb;
  };

  // ---------- SPAWN splat wipe (UiScreens.OpenWipe, approximated), at the 11-06 menu speed (Speed 3, Hold 0.1: ≈ 0.8 s) ----------
  let uid = 0;
  function splatD(n, seed) {
    let s = seed; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const p = [];
    for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; let rr = 0.8 + 0.16 * r(); if (i % 2 === 0) rr += 0.16 + 0.14 * r(); p.push([Math.cos(a) * rr, Math.sin(a) * rr]); }
    const m = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${m(p[n - 1], p[0]).map((v) => v.toFixed(4)).join(" ")}`;
    for (let i = 0; i < n; i++) { const q = p[i], nx = m(q, p[(i + 1) % n]); d += ` Q${q[0].toFixed(4)} ${q[1].toFixed(4)} ${nx[0].toFixed(4)} ${nx[1].toFixed(4)}`; }
    return d + " Z";
  }
  UL.wipe = (parent, W, H, t0, color = "#9be22d", opts = {}) => {
    const NS = "http://www.w3.org/2000/svg", id = "ulwipe" + uid++;
    const sp = opts.speed || 3, hold = opts.hold != null ? opts.hold : 0.1, landMs = 450 / sp, holeMs = 650 / sp;
    const svg = document.createElementNS(NS, "svg");
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.style.position = "absolute"; svg.style.left = "0"; svg.style.top = "0"; svg.style.zIndex = 60; svg.style.opacity = 0;
    const Dd = splatD(26, 11), drops = [[0.62, -0.5, 0.09], [-0.7, 0.4, 0.07], [0.75, 0.45, 0.06], [-0.4, -0.72, 0.05], [0.1, 0.85, 0.06]];
    svg.innerHTML = `<defs><mask id="${id}"><rect width="${W}" height="${H}" fill="#fff"/><g id="${id}h"><path d="${Dd}" fill="#000"/></g></mask></defs>
      <g id="${id}l" fill="${color}"><path d="${Dd}"/>${drops.map((d) => `<circle cx="${d[0]}" cy="${d[1]}" r="${d[2]}"/>`).join("")}</g>
      <rect id="${id}r" width="${W}" height="${H}" fill="${color}" mask="url(#${id})"/>`;
    parent.appendChild(svg);
    const land = svg.querySelector(`#${id}l`), hole = svg.querySelector(`#${id}h`), rect = svg.querySelector(`#${id}r`);
    const cx = opts.cx != null ? opts.cx : W / 2, cy = opts.cy != null ? opts.cy : H / 2, R = Math.hypot(W, H) * 0.62;
    const Lv = K.val(0), Hh = K.val(0), on = K.val(0);
    K.onRender(() => {
      svg.style.opacity = on.v;
      land.setAttribute("transform", `translate(${cx} ${cy}) scale(${R * Lv.v}) rotate(${-14 + 14 * Lv.v})`);
      land.style.opacity = Hh.v > 0 ? 0 : 1; rect.style.opacity = Hh.v > 0 ? 1 : 0;
      hole.setAttribute("transform", `translate(${W / 2} ${H / 2}) scale(${R * 1.15 * Hh.v}) rotate(${20 * Hh.v})`);
    });
    K.at(t0, () => { on.set(1); Lv.set(0); Lv.to(1, landMs, "outCubic"); });
    K.at(t0 + landMs / 1000 + hold, () => { Hh.set(0.001); Hh.to(1, holeMs, "inCubic"); });
    K.at(t0 + landMs / 1000 + hold + holeMs / 1000, () => on.set(0));
    return { coverAt: t0 + landMs / 1000, revealAt: t0 + landMs / 1000 + hold };
  };

  // ---------- a whole scene: device frame (touch / ultrawide), today's lobby, its top bar, the Update List (closed) ----------
  UL.scene = (stage, kind, o = {}) => {
    let parent = stage, W = 1920, H = 1080, dev = null;
    if (kind === "phone" || kind === "tablet" || kind === "ultrawide") { dev = PU.device(stage, kind, o.label); parent = dev.el; W = dev.W; H = dev.H; }
    const L = PU.lobby(parent, { kind: kind === "tv" ? "tv" : kind === "ultrawide" ? "pc" : kind, W, H });
    const tb = UL.topbar(L, kind);
    const ui = UL.build(parent, { kind, W, H, L, log: o.log, lastSeen: o.lastSeen });
    return { L, tb, ui, dev, W, H, parent };
  };
})();
