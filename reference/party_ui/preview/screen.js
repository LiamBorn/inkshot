// The PartyUI screen (Figma 1761:1812) and the OpenWipe in front of it. PU.build(parent, { kind, W, H, tab, party, role })
// returns the ui whose methods are PLAN §5's motions: open (M1), tabTo (M2), type / clear (M3), hover / focus (M4),
// invite (M5), answer (M6), addMember (M7), removeMember (M8), options (M9), passCrown (M10), leave button (M11),
// scroll (M12), back / close (M13).
(() => {
  const { N, T, TB, shape, avatar, C, P } = PU;
  const FS = 1.155;

  // ---------- board geometry: the Figma frame exactly (board px) ----------
  const BOARD = {
    header: { x: 40, y: 122, w: 462, h: 50 }, title: { x: 53.1, y: 132.2, size: 21.5 },
    count: { x: 355, y: 132, w: 128, h: 30, size: 20 },
    member: { x: 40, y: 179.3, w: 461.7, h: 100.6, pitch: 107.9, av: [11.8, 11.1, 73.8, 73.8], crown: [103.2, 35.6, 19.6, 13.1], name: [129.6, 30.2, 18.3], nameNC: 100.8, user: [100.8, 55.5, 11.8] },
    back: { x: 40, y: 883, w: 265.3, h: 83.5, size: 40 },
    leave: { w: 236, h: 58, size: 24 },
    label: { x: 629, y: 129, w: 220, h: 35, size: 25 },
    tabs: [{ x: 1197, y: 114, w: 115, h: 50 }, { x: 1328, y: 114, w: 115, h: 50 }], tabSize: 25,
    search: { x: 1458, y: 114, w: 400, h: 50, icon: [19.9, 18.1, 13.7], text: [56.2, 14.4], size: 18.2 },
    grid: { x: 629.1, y: 172.8, w: 1230, h: 793.5, cols: 3, cw: 400.3, ch: 111, px: 414.65, py: 136.5,
      av: [10.4, 2.6, 75.8, 73.1], name: [98, 13.1, 20.9], user: [98.7, 40, 15.2], tag: [0, 84.9, 197.23, 26.12], tagText: [10.1, 5.4, 9.2] },
    scroll: { x: 1869.9, w: 10.4 },
    opts: { w1: 128, w2: 92, h: 32, size: 13.5 },
  };
  // ---------- touch geometry (PLAN §6): points x k px/pt; font sizes in Figma units (x1.155 = px) ----------
  const touchGeom = (W, H, kind) => {
    const k = kind === "phone" ? 1.3 : 1.042, pt = (v) => v * k, fz = (v) => (v * k) / FS;
    const ix = pt(kind === "phone" ? 48 : 24), top = pt(kind === "phone" ? 50 : 64), bot = pt(12), lw = pt(kind === "phone" ? 196 : 250), gap = pt(10);
    const hh = pt(34), mh = pt(kind === "phone" ? 50 : 56), g = { k };
    g.header = { x: ix, y: top, w: lw, h: hh }; g.title = { x: ix + pt(9), y: top + pt(8), size: fz(16) };
    g.count = { x: ix + lw - pt(68), y: top + pt(6), w: pt(60), h: pt(22), size: fz(15) };
    const ms = mh / 56;
    g.member = { x: ix, y: top + hh + pt(6), w: lw, h: mh, pitch: mh + pt(5), av: [pt(6 * ms), pt(6 * ms), pt(44 * ms), pt(44 * ms)], crown: [pt(58 * ms), pt(13 * ms), pt(14), pt(9.4)], name: [pt(76 * ms), pt(9 * ms), fz(15)], nameNC: pt(58 * ms), user: [pt(58 * ms), pt(30 * ms), fz(12)] };
    g.back = { x: ix, y: H - bot - pt(46), w: pt(kind === "phone" ? 96 : 130), h: pt(46), size: fz(24) };
    g.leave = kind === "phone" ? { x: ix + pt(102), y: H - bot - pt(46), w: pt(94), h: pt(46), size: fz(13.5) } : { w: pt(150), h: pt(42), size: fz(16) };
    const rx = ix + lw + gap, rw = W - ix - rx, th = pt(44);
    g.label = kind === "tablet" ? { x: rx, y: top + pt(6), w: pt(150), h: pt(30), size: fz(18) } : null;
    const tx = rx + (g.label ? pt(160) : 0);
    g.tabs = [{ x: tx, y: top, w: pt(84), h: th }, { x: tx + pt(90), y: top, w: pt(84), h: th }]; g.tabSize = fz(17);
    const sx = tx + pt(180);
    g.search = { x: sx, y: top, w: rx + rw - sx, h: th, icon: [pt(14), pt(15), pt(12)], text: [pt(38), pt(12)], size: fz(15) };
    const gy = top + th + pt(10), gh = H - bot - gy;
    const cols = Math.max(1, Math.floor((rw + gap) / (pt(250) + gap))), cw = (rw - (cols - 1) * gap) / cols, ch = pt(82);
    g.grid = { x: rx, y: gy, w: rw, h: gh, cols, cw, ch, px: cw + gap, py: ch + pt(8), av: [pt(6), pt(4), pt(52), pt(52)], name: [pt(66), pt(8), fz(18)], user: [pt(66), pt(31), fz(13.5)],
      tag: [0, ch - pt(24), Math.min(cw * 0.7, pt(176)), pt(24)], tagText: [pt(9), pt(4.5), fz(14.5)] };
    g.scroll = { x: rx + rw + pt(3), w: pt(4) };
    g.opts = { w1: pt(98), w2: pt(72), h: pt(26), size: fz(12) };
    return g;
  };

  // ---------- the OpenWipe (UiScreens.OpenWipe -> SplatWipe at Speed 3 / Hold 0.1, 11-06): cover, hold, splat hole ----------
  PU.wipe = (parent, t, W, H, color = C.lime) => {
    const n = N(parent, 0, 0, W, H, { a: 0 }); n.e.style.background = color; n.e.style.zIndex = 50;
    const m = "url(art/ink/splat1.webp)", full = "linear-gradient(#000,#000)";
    const cov = K.val(0.05), hole = K.val(0);
    let phase = 0;
    K.onRender(() => {
      if (phase === 1) { const s = (cov.v * Math.max(W, H) * 1.0).toFixed(1); n.e.style.webkitMaskImage = m; n.e.style.webkitMaskSize = `${s}px ${s}px`; n.e.style.webkitMaskPosition = "center"; n.e.style.webkitMaskRepeat = "no-repeat"; n.e.style.webkitMaskComposite = ""; }
      if (phase === 2) { const s = (hole.v * Math.max(W, H)).toFixed(1); n.e.style.webkitMaskImage = `${m}, ${full}`; n.e.style.webkitMaskSize = `${s}px ${s}px, 100% 100%`; n.e.style.webkitMaskPosition = "center, 0 0"; n.e.style.webkitMaskRepeat = "no-repeat, no-repeat"; n.e.style.webkitMaskComposite = "xor"; n.e.style.maskComposite = "exclude"; }
    });
    K.at(t, () => { phase = 1; n.a.set(1); cov.to(3.4, 280, "outCubic"); });
    K.at(t + 0.38, () => { phase = 2; hole.set(0.02); hole.to(3.6, 400, "outCubic"); n.a.to(0, 120, "linear", 300); });
    return t + 0.38; // OnReveal: the screen is up under the cover, its own entrance starts here
  };

  PU.build = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || 1920, H = o.H || 1080;
    const touch = kind === "phone" || kind === "tablet", tv = kind === "tv";
    const G = touch ? touchGeom(W, H, kind) : BOARD;
    const ui = { kind, G };
    const root = N(parent, 0, 0, W, H, { a: 0 }); root.e.style.zIndex = 20;
    const scrim = N(root.e, 0, 0, W, H); scrim.e.style.background = "rgba(0,0,0,.8)";
    const boardEl = K.h("div", "pu-abs", root.e);
    let bs = 1;
    if (!touch) { bs = Math.min(W / 1920, H / 1080) * (tv ? 0.92 : 1); K.box(boardEl, (W - 1920 * bs) / 2, (H - 1080 * bs) / 2, 1920, 1080); boardEl.style.transformOrigin = "0 0"; boardEl.style.transform = `scale(${bs})`; }
    else K.box(boardEl, 0, 0, W, H);
    const B = boardEl;
    ui.root = root; ui.board = B; ui.bs = bs;
    const role = o.role || "leader";
    let party = (o.party || [{ ...PU.ME, leader: true }]).map((p) => ({ ...p }));

    // ---------- left: PARTY header + count, member cards, LEAVE, BACK ----------
    const left = N(B, 0, 0, 0, 0);
    const hdr = N(left.e, 0, 0, 0, 0, { a: 0, dx: -24 });
    shape(hdr.e, "header", G.header.x, G.header.y, G.header.w, G.header.h, C.panel);
    T(hdr.e, "PARTY", G.title.x, G.title.y, G.title.size, "#fff");
    const cnt = N(hdr.e, G.count.x, G.count.y, G.count.w, G.count.h, { origin: "50% 50%" });
    shape(cnt.e, "count", 0, 0, G.count.w, G.count.h, "#ffffff");
    const cntT = TB(cnt.e, `${party.length}/4`, 0, 0, G.count.w, G.count.h, G.count.size, "#000");
    const M = G.member;
    const memberY = (i) => M.y + i * M.pitch;
    const members = [];
    const makeMember = (p, i) => {
      const g = N(left.e, M.x, memberY(i), M.w, M.h, { origin: "0 50%" });
      const bg = N(g.e, 0, 0, M.w, M.h); bg.e.style.background = C.card;
      avatar(g.e, p.av, ...M.av, { sw: 2.6 * M.av[2] / 73.8 });
      const crown = N(g.e, M.crown[0], M.crown[1], M.crown[2], M.crown[3], { origin: "50% 100%", a: p.leader ? 1 : 0, s: p.leader ? 1 : 0 });
      crown.e.innerHTML = `<svg viewBox="0 0 19.6 13.07" width="100%" height="100%" preserveAspectRatio="none"><path d="${P.crown.d}" fill="${C.crown}" stroke="${C.crown}" stroke-width="1.2"/></svg>`;
      const nm = T(g.e, p.name, p.leader ? M.name[0] : M.nameNC, M.name[1], M.name[2], "#fff", { shadow: "0 1.96px 0 rgba(0,0,0,.85)" });
      T(g.e, "@" + p.user, M.user[0], M.user[1], M.user[2], C.grey);
      const m = { p, g, crown, nm, i };
      return m;
    };
    party.forEach((p, i) => members.push(makeMember(p, i)));
    members.forEach((m) => { m.g.a.set(0); m.g.dx.set(-24); });
    const bk = G.back;
    const back = N(left.e, bk.x, bk.y, bk.w, bk.h, { a: 0, dy: 16, origin: "50% 50%" });
    const backShape = shape(back.e, "back", 0, 0, bk.w, bk.h, C.red);
    TB(back.e, "BACK", 0, 0, bk.w, bk.h, bk.size, "#fff");
    if (tv) glyph(back.e, "B", bk.w - 14, -10, "#ff5a5f");
    // LEAVE PARTY: only when you're in someone else's party (hidden until usable, M11)
    const lv = G.leave;
    const leaveXY = () => lv.x != null ? [lv.x, lv.y] : [M.x, memberY(party.length) + 14];
    const [lx, ly] = leaveXY();
    const leave = N(left.e, lx, ly, lv.w, lv.h, { a: 0, s: 0, origin: "0 50%" });
    shape(leave.e, "back", 0, 0, lv.w, lv.h, C.red);
    TB(leave.e, "LEAVE PARTY", 0, 0, lv.w, lv.h, lv.size, "#fff");
    ui.leaveBtn = leave;
    function glyph(parent, ch, x, y, col) { const g = N(parent, x, y, 30, 30); g.e.className = "pu-abs pu-glyph"; Object.assign(g.e.style, { fontSize: "17px", background: "rgba(20,20,24,.92)", color: col, boxShadow: "0 0 0 2px rgba(255,255,255,.85)" }); g.e.textContent = ch; return g; }

    // ---------- right: label, tabs, search, the grid ----------
    const right = N(B, 0, 0, 0, 0);
    let label = null;
    if (G.label) {
      label = N(right.e, 0, 0, 0, 0, { a: 0, dy: -10 });
      shape(label.e, "label", G.label.x, G.label.y, G.label.w, G.label.h, "#ffffff");
      TB(label.e, "INVITE PLAYERS", G.label.x, G.label.y, G.label.w, G.label.h, G.label.size, "#000");
    }
    const tabNames = ["all", "friends"], tabText = ["ALL", "FRIENDS"];
    let tab = o.tab || "friends";
    const tabs = G.tabs.map((r, i) => {
      const n = N(right.e, r.x, r.y, r.w, r.h, { a: 0, dy: -10, origin: "50% 50%" });
      const sh = shape(n.e, "tab", 0, 0, r.w, r.h, C.tabOff);
      const tl = TB(n.e, tabText[i], 0, 0, r.w, r.h, G.tabSize, C.tabOffText);
      const sel = K.val(tabNames[i] === tab ? 1 : 0);
      K.onRender(() => { const v = sel.v; sh.path.setAttribute("fill", K.mix("#000000", "#0a0a0a", v)); sh.path.setAttribute("fill-opacity", (0.35 + 0.6 * v).toFixed(3)); tl.e.style.color = K.mix("#5b5b5b", "#ffffff", v); });
      return { n, sh, tl, sel, r };
    });
    if (tv) { glyph(tabs[0].n.e, "LB", -14, -16, "#e9ebf0").e.style.fontSize = "12px"; glyph(tabs[1].n.e, "RB", G.tabs[1].w - 16, -16, "#e9ebf0").e.style.fontSize = "12px"; }
    const sr = G.search;
    const search = N(right.e, sr.x, sr.y, sr.w, sr.h, { a: 0, dy: -10 });
    shape(search.e, "search", 0, 0, sr.w, sr.h, C.panel);
    const ic = N(search.e, sr.icon[0], sr.icon[1], sr.icon[2] * 1.4, sr.icon[2] * 1.4);
    ic.e.innerHTML = `<svg viewBox="0 0 19.2 19.2" width="100%" height="100%"><circle cx="6.86" cy="6.86" r="6.86" fill="none" stroke="${C.search}" stroke-width="2.94"/><path d="M12.2 12.3 L17.1 17.2" stroke="${C.search}" stroke-width="3.33" stroke-linecap="round"/></svg>`;
    const ph = T(search.e, "Search for a player", sr.text[0], sr.text[1], sr.size, C.search);
    const typed = T(search.e, "", sr.text[0], sr.text[1], sr.size, "#ffffff");
    const caret = N(search.e, sr.text[0], sr.h * 0.24, 2.5, sr.h * 0.52, { a: 0 }); caret.e.style.background = "#fff";
    const clr = N(search.e, sr.w - sr.h * 0.8, sr.h * 0.2, sr.h * 0.6, sr.h * 0.6, { a: 0, s: 0, origin: "50% 50%" });
    clr.e.innerHTML = `<svg viewBox="0 0 20 20" width="100%" height="100%"><circle cx="10" cy="10" r="9" fill="#2b2d33"/><path d="M6.5 6.5 L13.5 13.5 M13.5 6.5 L6.5 13.5" stroke="#cfd2d8" stroke-width="2.4" stroke-linecap="round"/></svg>`;
    if (tv) glyph(search.e, "Y", sr.w - 16, -12, "#ffd21f");
    let focusSearch = false;
    // the caret blinks 0.53 s while the box has focus; it sits after the typed text (state set in the events, so stills are exact)
    let caretX = 0;
    K.onRender((t) => { caret.e.style.opacity = focusSearch && Math.floor(t / 0.53) % 2 === 0 ? "1" : "0"; caret.e.style.display = focusSearch ? "" : "none"; const tw = typed.e.offsetWidth; caret.e.style.transform = `translateX(${tw ? tw + 2 : caretX}px)`; });

    // the grid: a clipped viewport (margins so a tag's left-end splat isn't cut) + scrolled content
    const gd = G.grid, MX = 34, MB = 14;
    const vp = N(right.e, gd.x - MX, gd.y, gd.w + 2 * MX, gd.h + MB); vp.e.className = "pu-abs pu-clip";
    if (touch) { vp.e.style.webkitMaskImage = `linear-gradient(180deg, transparent 0, #000 ${gd.py * 0.18}px, #000 calc(100% - ${gd.py * 0.3}px), transparent 100%)`; }
    const content = N(vp.e, MX, 0, gd.w, 10);
    const scroll = K.val(0);
    K.onRender(() => { content.e.style.transform = `translateY(${(-scroll.v).toFixed(2)}px)`; });
    const thumb = N(right.e, G.scroll.x, gd.y, G.scroll.w, 60, { a: 0 }); thumb.e.style.cssText += `border-radius:${G.scroll.w / 2}px;background:rgba(10,10,10,.8);`;
    const emptyT = T(right.e, "", gd.x + 4, gd.y + 20, (touch ? G.grid.name[2] : 20), "rgba(255,255,255,.75)", { a: 0 });
    const slotXY = (i) => [(i % gd.cols) * gd.px, Math.floor(i / gd.cols) * gd.py];
    let cards = [], query = "";
    const tagCopy = (p) => {
      if (p.where === "match") return { txt: "IN A MATCH", col: C.greyTag, txtCol: "#d9dbe0", action: false };
      if (p.where === "roblox") return { txt: tv ? "INVITE TO GAME" : touch ? "Tap to invite to InkShot" : "Click to invite them to the game", col: C.tag, txtCol: "#fff", action: true };
      return { txt: tv ? "INVITE" : touch ? "Tap to invite" : "Click to invite to your party", col: C.tag, txtCol: "#fff", action: true };
    };
    const makeCard = (p, slot) => {
      const [x, y] = slotXY(slot);
      const n = N(content.e, x, y, gd.cw, gd.ch, { a: 0, dy: 14, s: 0.97, origin: "50% 50%" });
      const bg = N(n.e, 0, 0, gd.cw, gd.ch); bg.e.style.background = C.card;
      const av = avatar(n.e, p.av, ...gd.av, { sw: 2.6 * gd.av[2] / 75.8 });
      T(n.e, p.name, gd.name[0], gd.name[1], gd.name[2], "#fff", { shadow: "0 1.96px 0 rgba(0,0,0,.85)" });
      T(n.e, "@" + p.user, gd.user[0], gd.user[1], gd.user[2], C.user);
      const [tx, ty, tw, th] = gd.tag;
      const copy = tagCopy(p);
      const tg = N(n.e, tx, ty, tw, th, { origin: "0 50%" });
      tg.e.innerHTML = `<svg width="100%" height="100%" viewBox="0 0 ${tw} ${th}" preserveAspectRatio="none" style="overflow:visible"><polygon points="0,0 ${tw - th * 0.5},0 ${tw},${th} 0,${th}" fill="${copy.col}"/></svg>`;
      const poly = tg.e.querySelector("polygon");
      const tt = T(tg.e, copy.txt, gd.tagText[0] + (tv ? 26 : 0), gd.tagText[1], gd.tagText[2] * (tv ? 1.25 : 1), copy.txtCol);
      if (tv) { const gl = N(tg.e, 5, (th - 20) / 2, 20, 20); gl.e.className = "pu-abs pu-glyph"; Object.assign(gl.e.style, { fontSize: "12px", background: "#f2f2f2", color: "#2b8a3e" }); gl.e.textContent = "A"; }
      const line = N(tg.e, 0, th - 3, tw - 1.5, 3, { a: 0 }); line.e.style.background = "rgba(20,20,24,.55)";
      const lvv = K.val(1);
      K.onRender(() => { line.e.style.transformOrigin = "0 50%"; line.e.style.transform = `scaleX(${lvv.v.toFixed(4)})`; });
      const c = { p, n, slot, tg, poly, tt, line, lvv, av, copy, state: "idle" };
      return c;
    };
    const contentHeight = () => { const rows = Math.ceil(cards.filter((c) => c.vis !== false).length / gd.cols); return rows ? rows * gd.py - (gd.py - gd.ch) : 0; };
    const maxScroll = () => Math.max(0, contentHeight() - gd.h);
    K.onRender(() => {
      const ch = contentHeight();
      if (ch <= gd.h + 1) { thumb.e.style.visibility = "hidden"; return; }
      thumb.e.style.visibility = "";
      const len = Math.max(40, (gd.h * gd.h) / ch), y = gd.y + (gd.h - len) * (scroll.v / maxScroll());
      thumb.e.style.height = len.toFixed(1) + "px"; thumb.e.style.top = y.toFixed(1) + "px";
    });
    const inParty = () => party.map((p) => p.id);
    const buildCards = (t, rowStagger = 30, colStagger = 15, dur = 200, delay0 = 150) => {
      const list = PU.list(tab, inParty());
      cards = list.map((p, i) => makeCard(p, i));
      K.at(t, () => cards.forEach((c, i) => {
        const r = Math.floor(i / gd.cols), col = i % gd.cols, d = delay0 + r * rowStagger + col * colStagger;
        c.n.a.to(1, dur * 0.7, "linear", d + 1); c.n.dy.to(0, dur, "outCubic", d + 1); c.n.s.to(1, dur, "outCubic", d + 1);
        // thumbnails stream in after their card (measured: over ~0.4 s in the reference)
        c.av.a.set(0); c.av.a.to(1, 120, "linear", d + 180 + ((i * 37) % 240));
      }));
    };
    cards = PU.list(tab, inParty()).map((p, i) => makeCard(p, i)); // built hidden, shown by open()

    // ---------- motions ----------
    // M1 open (at OnReveal, after the OpenWipe): left column from the left, right column from above, cards cascade by rows
    ui.open = (t) => {
      K.at(t, () => {
        root.a.to(1, 1, "linear");
        hdr.a.to(1, 160, "linear"); hdr.dx.to(0, 220, "outCubic");
        members.forEach((m, i) => { m.g.a.to(1, 160, "linear", 40 + 40 * i); m.g.dx.to(0, 220, "outCubic", 40 + 40 * i); });
        back.a.to(1, 160, "linear", 100); back.dy.to(0, 220, "outCubic", 100);
        if (role === "member") { leave.a.to(1, 120, "linear", 200); leave.s.to(1, 280, "outBack", 200); }
        if (label) { label.a.to(1, 150, "linear", 40); label.dy.to(0, 200, "outCubic", 40); }
        tabs.forEach((tb, i) => { tb.n.a.to(1, 150, "linear", 70 + 30 * i); tb.n.dy.to(0, 200, "outCubic", 70 + 30 * i); });
        search.a.to(1, 150, "linear", 130); search.dy.to(0, 200, "outCubic", 130);
        thumb.a.to(1, 150, "linear", 300);
        cards.forEach((c, i) => {
          const r = Math.floor(i / gd.cols), col = i % gd.cols, d = 150 + r * 30 + col * 15;
          c.n.a.to(1, 140, "linear", d); c.n.dy.to(0, 200, "outCubic", d); c.n.s.to(1, 200, "outCubic", d);
          c.av.a.set(0); c.av.a.to(1, 120, "linear", d + 180 + ((i * 37) % 240));
        });
      });
    };
    // instant rest state (stills / starting mid-screen)
    ui.rest = () => { root.a.set(1); hdr.a.set(1); hdr.dx.set(0); members.forEach((m) => { m.g.a.set(1); m.g.dx.set(0); }); back.a.set(1); back.dy.set(0); if (role === "member") { leave.a.set(1); leave.s.set(1); } if (label) { label.a.set(1); label.dy.set(0); } tabs.forEach((tb) => { tb.n.a.set(1); tb.n.dy.set(0); }); search.a.set(1); search.dy.set(0); thumb.a.set(1); cards.forEach((c) => { c.n.a.set(1); c.n.dy.set(0); c.n.s.set(1); c.av.a.set(1); }); };
    // M13 close: everything fades out 0.16 s Cubic In, columns drift outward 12-16 px (no wipe on Back, your 10-13 rule)
    ui.close = (t) => K.at(t, () => { root.a.to(0, 160, "inCubic"); left.dx.to(-16, 160, "inCubic"); right.dy.to(8, 160, "inCubic"); });
    ui.back = (t) => { // press + the red splat at BACK's left end (I2), then close 90 ms later
      K.at(t, () => { back.s.to(0.93, 60, "outQuad"); back.s.to(1, 140, "outBack", 60); PU.inkLeft(left.e, back.e, bk.x, bk.y, bk.h, C.red); });
      ui.close(t + 0.09);
      return t + 0.25;
    };
    ui.backEl = back; ui.searchEl = search; ui.tabEl = (i) => tabs[i].n;
    // M2 tab switch: colours swap 0.1 s, the old cards go in 90 ms, the new list cascades (rows 25 ms apart, 0.18 s each)
    ui.tabTo = (t, name) => {
      K.at(t, () => {
        if (name === tab) return;
        const i = tabNames.indexOf(name), old = cards;
        tabs.forEach((tb, j) => tb.sel.to(j === i ? 1 : 0, 100, "linear"));
        tabs[i].n.s.set(0.94); tabs[i].n.s.to(1, 160, "outBack");
        old.forEach((c) => { c.n.a.to(0, 90, "inQuad"); c.n.s.to(0.98, 90, "inQuad"); });
        K.after(100, () => old.forEach((c) => c.n.e.remove()));
        tab = name; scroll.to(0, 150, "outQuad");
        const list = PU.list(tab, inParty()).filter((p) => !query || match(p, query));
        cards = list.map((p, k) => makeCard(p, k));
        cards.forEach((c, k) => { const r = Math.floor(k / gd.cols), col = k % gd.cols, d = 60 + r * 25 + col * 12; c.n.a.to(1, 130, "linear", d); c.n.dy.to(0, 180, "outCubic", d); c.n.s.to(1, 180, "outCubic", d); c.av.a.set(0); c.av.a.to(1, 100, "linear", d + 120); });
      });
    };
    // M3 search: each keystroke filters; leavers fade + shrink 0.1 s, the rest glide to their new slots 0.18 s
    const match = (p, q) => p.name.toLowerCase().includes(q) || p.user.toLowerCase().includes(q);
    const applyFilter = (q) => {
      query = q.toLowerCase();
      let k = 0;
      for (const c of cards) {
        const on = !query || match(c.p, query);
        if (on) {
          const [x, y] = slotXY(k);
          if (c.vis === false) { c.n.move(x, y); c.n.dx.set(0); c.n.dy.set(0); c.n.a.to(1, 150, "linear"); c.n.s.set(0.96); c.n.s.to(1, 150, "outCubic"); }
          else if (c.slot !== k) { c.n.dx.set(c.n.x - x + c.n.dx.v); c.n.dy.set(c.n.y - y + c.n.dy.v); c.n.move(x, y); c.n.dx.to(0, 180, "outCubic"); c.n.dy.to(0, 180, "outCubic"); }
          c.slot = k++; c.vis = true;
        } else if (c.vis !== false) { c.vis = false; c.n.a.to(0, 100, "inQuad"); c.n.s.to(0.96, 100, "inQuad"); }
      }
      const none = query && k === 0;
      emptyT.e.textContent = none ? `No players match “${q}”` : ""; emptyT.a.to(none ? 1 : 0, 150, "linear");
      scroll.to(0, 150, "outQuad");
    };
    ui.focusSearch = (t, on = true) => K.at(t, () => { focusSearch = on; });
    ui.type = (t, str, ms = 120) => {
      ui.focusSearch(t);
      [...str].forEach((ch, i) => K.at(t + 0.15 + (i * ms) / 1000, () => { typed.e.textContent += ch; ph.a.set(0); caretX = typed.e.offsetWidth + 2; applyFilter(typed.e.textContent); if (clr.a.b < 1) { clr.a.to(1, 100, "linear"); clr.s.to(1, 160, "outBack"); } }));
      return t + 0.15 + (str.length * ms) / 1000;
    };
    ui.clear = (t) => K.at(t, () => { typed.e.textContent = ""; ph.a.set(1); caretX = 0; applyFilter(""); clr.a.to(0, 100, "linear"); clr.s.to(0, 120, "inQuad"); focusSearch = false; });
    ui.clearEl = clr;
    // M4 hover / pad focus: the card lifts 3 px and grows 2 % (0.12 s Quad Out), its tag nudges 4 px; colours never change
    const card = (id) => cards.find((c) => c.p.id === id);
    ui.card = card; ui.cardEl = (id) => () => K.centre(card(id).n.e); ui.tagEl = (id) => () => K.centre(card(id).tg.e);
    ui.hover = (t, id, on = true) => K.at(t, () => { const c = card(id); if (!c) return; c.n.s.to(on ? 1.02 : 1, on ? 120 : 100, "outQuad"); c.n.dy.to(on ? -3 : 0, on ? 120 : 100, "outQuad"); c.tg.dx.to(on ? 4 : 0, 120, "outQuad"); });
    // M5 invite: press 0.97 -> 1, green splat at the tag's left end (I1), the tag turns green "INVITE SENT", its 30 s line drains
    ui.invite = (t, id) => K.at(t, () => {
      const c = card(id); if (!c) return;
      c.n.s.to(0.97, 60, "outQuad"); c.n.s.to(1.02, 140, "outBack", 60);
      const [tx, ty, , th] = gd.tag;
      PU.inkLeft(c.n.e, c.tg.e, tx, ty, th, C.green);
      setTag(c, C.green, "INVITE SENT", "#141418");
      c.line.a.to(1, 100, "linear", 100); c.lvv.set(1); c.lvv.to(0, 60000, "linear", 100); // InviteTtl 60 s
      c.state = "sent";
    });
    const setTag = (c, col, txt, txtCol) => {
      c.poly.setAttribute("fill", col);
      c.tt.a.to(0, 60, "linear"); K.after(60, () => { c.tt.e.textContent = txt; c.tt.e.style.color = txtCol; c.tt.a.to(1, 100, "linear"); });
    };
    // M6 the answer: accepted -> the card leaves the grid and lands in the PARTY column; declined / no answer -> red / grey for 1.4 s
    ui.answer = (t, id, kind2) => K.at(t, () => {
      const c = card(id); if (!c) return;
      c.line.a.to(0, 100, "linear"); c.lvv.set(c.lvv.v);
      if (kind2 === "accept") {
        setTag(c, C.green, "JOINED!", "#141418");
        K.after(250, () => {
          c.n.a.to(0, 200, "inQuad"); c.n.dx.to(-160, 220, "inCubic"); c.n.s.to(0.9, 220, "inCubic");
          cards = cards.filter((x) => x !== c);
          let k = 0; for (const x of cards) { if (x.vis === false) continue; const [nx, ny] = slotXY(k); if (x.slot !== k) { x.n.dx.set(x.n.x - nx + x.n.dx.v); x.n.dy.set(x.n.y - ny + x.n.dy.v); x.n.move(nx, ny); x.n.dx.to(0, 220, "outCubic", 80); x.n.dy.to(0, 220, "outCubic", 80); } x.slot = k++; }
          ui.addMember(K.t + 0.08, c.p, true);
        });
      } else {
        const red = kind2 === "decline";
        setTag(c, red ? C.red : C.greyTag, red ? "DECLINED" : "NO ANSWER", "#fff");
        K.after(1400, () => { setTag(c, c.copy.col, c.copy.txt, c.copy.txtCol); c.state = "idle"; });
      }
    });
    const bumpCount = () => { cntT.e.textContent = `${party.length}/4`; cnt.s.set(1.15); cnt.s.to(1, 220, "outBack"); };
    // M7 a member arrives: slides in from the right 60 px (0.26 s Cubic Out) into the next slot; the count stamps 1.15 -> 1
    ui.addMember = (t, p, fromGrid = false) => K.at(t, () => {
      const q = { ...p, leader: false }; party.push(q);
      const m = makeMember(q, party.length - 1); members.push(m);
      m.g.a.set(0); m.g.dx.set(fromGrid ? 60 : -24); m.g.a.to(1, 140, "linear"); m.g.dx.to(0, 260, "outCubic");
      bumpCount();
      if (lv.x == null) leave.move(M.x, memberY(party.length) + 14);
      if (party.length >= 4) cards.forEach((c) => { c.tg.a.to(0, 150, "linear"); }); // full: the invite tags hide (hide-until-usable)
    });
    // M8 a member leaves / is removed: out to the left 0.2 s Cubic In, the cards below move up 0.22 s
    ui.removeMember = (t, id) => K.at(t, () => {
      const i = members.findIndex((m) => m.p.id === id); if (i < 0) return;
      const m = members.splice(i, 1)[0]; party.splice(i, 1);
      m.g.dx.to(-30, 200, "inCubic"); m.g.a.to(0, 200, "inQuad");
      members.forEach((mm, j) => { if (j >= i) { mm.g.dy.set(M.pitch + mm.g.dy.v); mm.g.move(M.x, memberY(j)); mm.g.dy.to(0, 220, "outCubic", 120); } });
      K.after(120, bumpCount);
      if (party.length < 4) cards.forEach((c) => c.tg.a.to(1, 150, "linear"));
    });
    // M9 options on a member card (leader only): MAKE LEADER + REMOVE slide out of the card's right end (0.16 s, 30 ms apart)
    ui.options = (t, id, open = true) => K.at(t, () => {
      const m = members.find((mm) => mm.p.id === id); if (!m) return;
      if (!m.opts) {
        const O = G.opts, y = (M.h - O.h) / 2;
        const a = N(m.g.e, M.w - 12 - O.w2 - 8 - O.w1, y, O.w1, O.h, { a: 0, dx: 10, origin: "50% 50%" });
        shape(a.e, "label", 0, 0, O.w1, O.h, "#ffffff"); TB(a.e, "MAKE LEADER", 0, 0, O.w1, O.h, O.size, "#000");
        const r = N(m.g.e, M.w - 12 - O.w2, y, O.w2, O.h, { a: 0, dx: 10, origin: "50% 50%" });
        shape(r.e, "back", 0, 0, O.w2, O.h, C.red); TB(r.e, "REMOVE", 0, 0, O.w2, O.h, O.size, "#fff");
        m.opts = [a, r];
      }
      m.opts.forEach((b, i) => { b.a.to(open ? 1 : 0, open ? 140 : 100, "linear", open ? 30 * i + 1 : 0); b.dx.to(open ? 0 : 10, open ? 160 : 100, "outCubic", open ? 30 * i + 1 : 0); });
    });
    ui.optEl = (id, i) => () => K.centre(members.find((mm) => mm.p.id === id).opts[i].e);
    ui.optPress = (t, id, i) => K.at(t, () => { const m = members.find((mm) => mm.p.id === id); const b = m.opts[i]; b.s.to(0.93, 60, "outQuad"); b.s.to(1, 140, "outBack", 60); PU.inkLeft(m.g.e, b.e, b.e.offsetLeft, b.e.offsetTop, G.opts.h, i ? C.red : "#ffffff"); });
    // M10 the crown moves to the new leader: out 0.15 s, in 0.25 s Back Out; the names make room 0.16 s
    ui.passCrown = (t, id) => K.at(t, () => {
      members.forEach((m) => {
        const now = m.p.id === id, was = m.p.leader;
        if (was && !now) { m.crown.s.to(0, 150, "inQuad"); m.crown.a.to(0, 150, "linear"); m.nm.dx.to(M.nameNC - M.name[0], 160, "outCubic", 120); }
        if (now && !was) { m.crown.a.to(1, 80, "linear", 150); m.crown.s.set(0); m.crown.s.to(1, 250, "outBack", 150); m.nm.dx.to(M.name[0] - M.nameNC, 160, "outCubic", 100); }
        m.p.leader = now;
      });
    });
    ui.memberEl = (id) => () => K.centre(members.find((mm) => mm.p.id === id).g.e);
    // M11 LEAVE PARTY pops in when you're in someone else's party (UIScale 0 -> 1, 0.28 s Back Out)
    ui.showLeave = (t, on = true) => K.at(t, () => { leave.a.to(on ? 1 : 0, 120, "linear"); leave.s.to(on ? 1 : 0, on ? 280 : 160, on ? "outBack" : "inCubic"); });
    ui.leavePress = (t) => K.at(t, () => { leave.s.to(0.93, 60, "outQuad"); leave.s.to(1, 140, "outBack", 60); PU.inkLeft(left.e, leave.e, leave.x, leave.y, lv.h, C.red); });
    // M12 scroll: one wheel tick = one row, 0.15 s Quad Out; the thumb follows
    ui.scrollBy = (t, rows) => K.at(t, () => scroll.to(Math.max(0, Math.min(maxScroll(), scroll.b + rows * gd.py)), 150, "outQuad"));
    ui.scrollTo = (t, y, ms = 180) => K.at(t, () => scroll.to(Math.max(0, Math.min(maxScroll(), y)), ms, "outQuad"));
    // console focus ring: glides 0.12 s Quad Out between targets (rects in board px)
    const ring = N(B, 0, 0, 10, 10, { a: 0 }); ring.e.className = "pu-abs pu-ring"; ring.e.style.zIndex = 30;
    const rx = K.val(0), ry = K.val(0), rw = K.val(10), rh = K.val(10);
    K.onRender(() => { ring.e.style.left = (rx.v - 7) + "px"; ring.e.style.top = (ry.v - 7) + "px"; ring.e.style.width = (rw.v + 14) + "px"; ring.e.style.height = (rh.v + 14) + "px"; });
    const rectOf = (what) => {
      if (what.card) { const c = card(what.card); const [x, y] = slotXY(c.slot); return [gd.x + x, gd.y + y - scroll.b, gd.cw, gd.ch]; }
      if (what.tab != null) { const r = G.tabs[what.tab]; return [r.x, r.y, r.w, r.h]; }
      if (what.search) return [sr.x, sr.y, sr.w, sr.h];
      if (what.back) return [bk.x, bk.y, bk.w, bk.h];
      if (what.member) { const i = members.findIndex((m) => m.p.id === what.member); return [M.x, memberY(i), M.w, M.h]; }
      return what.rect;
    };
    ui.focus = (t, what, first = false) => K.at(t, () => { const [x, y, w, h] = rectOf(what); if (first || ring.a.v < 0.05) { rx.set(x); ry.set(y); rw.set(w); rh.set(h); ring.a.to(1, 120, "linear"); } else { rx.to(x, 120, "outQuad"); ry.to(y, 120, "outQuad"); rw.to(w, 120, "outQuad"); rh.to(h, 120, "outQuad"); } });
    ui.focusOff = (t) => K.at(t, () => ring.a.to(0, 100, "linear"));
    ui.party = () => party; ui.cards = () => cards;
    return ui;
  };
})();
