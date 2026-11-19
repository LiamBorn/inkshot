// Missions Panel demos (2026-11-12, PLAN.md §14): missions (PC tour), missions_top3 (which 3 show), missions_devices
// (every screen). Rendered by tools/render_missions.sh through record_missions.html.
(() => {
  const demo = (name, dur, fn) => K.demo(name, dur, fn);
  const { E, el, css, f2, clamp } = MP;

  // ---------------------------------------------------------------- Figma check: the panel at MissionsSize 1 on Figma's world
  demo("mcheck", 1, (S) => {
    const data = {
      daily: [
        { id: "a", text: "SLIDE 100 TIMES", done: 1, goal: 1 },
        { id: "b", text: "RUN 1,000 METERS", done: 43, goal: 100 },
        { id: "c", text: "100 DOUBLE JUMPS", done: 30, goal: 100 },
      ],
      weekly: [
        { id: "d", text: "DEFEAT THE CHRONOS BOSS AND UNLOCK CHAPTER 2", done: 1, goal: 1 },
        { id: "e", text: "COLLECT 500 SHARDS IN AN ENDLESS ROUND", done: 30, goal: 100 },
        { id: "f", text: "LOG IN 7 TIMES IN A ROW", done: 2, goal: 7 },
      ],
    };
    new MP.Lobby(S.stage, { size: 1, bg: "art/missions/world.jpg", data });
  });

  // ---------------------------------------------------------------- 1. the PC tour
  demo("missions", 30.0, (S) => {
    const L = new MP.Lobby(S.stage, { open: false });
    const P = L.panel;
    const view = () => K.centre(P.viewBar);
    const play = () => K.centre(L.sec.play.inner.firstChild);
    const arrow = () => K.centre(P.arrowSvg);
    L.open(0.3);
    S.caption(0.4, "M18 · The Missions panel opens with the lobby", "slides in from the left · DAILY / WEEKLY stamp · rows drop in 35 ms apart · rings fill", 3.6);
    S.caption(4.3, "The 3 most complete of each (★ D28)", "DAILY: 3 of 7 · WEEKLY: 3 of 4 · a finished one stays on top with its check", 3.0);
    S.caption(7.5, "M21 · Progress since your last look", "back from a match, each ring fills from what you saw to now", 2.6);
    K.at(7.7, () => { P.setProgress("daily", "pad", 7, 7.7); P.setProgress("weekly", "wturf", 1440, 7.7); });
    S.caption(10.4, "M22 · A mission completes", "the ring fills, pops · the row floods with colour · stripe + check · ink", 2.8);
    K.at(10.6, () => P.setProgress("daily", "pad", 10, 10.6));
    S.caption(13.3, "M23 · A closer mission takes a top-3 spot", "GET 20 ASSISTS (45 %) passes COMPLETE ALL 3 WEEKLY QUESTS (33 %)", 2.9);
    K.at(13.5, () => P.setProgress("weekly", "assist", 9, 13.5));
    // M26: your arrow (11-12, later)
    S.cursor.show(16.0, 760, 720);
    S.caption(16.3, "M26 · Your arrow tucks the panel away", "◀: it slides off the left edge in 0.42 s, the arrow rides to the edge and turns into ▶", 2.6);
    S.hover(16.9, arrow, () => P.arrowHover(true), 500);
    S.tap(17.5, arrow, null, 150);
    L.toggleMissions(17.5, false);
    K.at(17.6, () => P.arrowHover(false));
    S.caption(18.9, "▶ brings it back", "0.42 s Cubic Out, the rows as they were; the choice is remembered (★ D42)", 2.2);
    S.cursor.move(18.7, arrow, 450);
    K.at(19.25, () => P.arrowHover(true));
    S.cursor.click(19.4);
    L.toggleMissions(19.4, true);
    K.at(19.5, () => P.arrowHover(false));
    // M25: VIEW ALL MISSIONS
    S.caption(20.1, "M25 · VIEW ALL MISSIONS", "hover: it lifts 2 px and grows 4 %, one shine passes · Figma's pink stays", 2.0);
    S.hover(20.6, view, () => P.hover(true, 20.6), 600);
    S.tap(22.0, view, null, 200);
    K.at(22.0, () => { P.hover(false, 22.0); L.openPage(22.0); });
    S.caption(22.2, "Click: a pop, a splat at its left end, the menu wipe", "→ the full Missions page (the same screen PASS opens), CHALLENGES tab", 2.9);
    S.cursor.move(24.2, [520, 900], 500);
    S.tap(25.2, [150, 1012], () => L.closePage(25.2), 600);
    S.caption(25.5, "M19 · Back in the lobby", "the HUD and the panel pop back (x0.15 → 1, 0.26 s)", 2.1);
    S.tap(28.1, play, () => L.exit(28.1), 700);
    S.caption(27.9, "M20 · It leaves with the HUD", "PLAY, a menu tab or a match: slides out left in 0.22 s", 2.0);
    S.cursor.hide(29.2);
  });

  // ---------------------------------------------------------------- 2. which 3 show: every candidate ranked
  class Cands {
    constructor(parent, panel, x, y, w) {
      this.panel = panel; this.box = el("div", "mp-card", parent);
      this.x = x; this.y = y; this.w = w;
      this.sections = {};
      let yy = 70;
      for (const sec of ["daily", "weekly"]) {
        const h = el("h3", "", this.box, sec === "daily" ? "DAILY<small>6 dailies + the special</small>" : "WEEKLY<small>3 weekly quests + the special</small>");
        h.style.top = yy - 52 + "px";
        const n = this.panel.data[sec].length;
        const top = yy;
        const cut = el("div", "mp-cut", this.box); cut.innerHTML = "<span>↑ in the lobby</span>";
        css(cut, { left: "50px", right: "24px", top: top + 3 * 52 - 5 + "px" });
        this.sections[sec] = { top, rows: new Map(), cut };
        this.build(sec, -100);
        yy = top + n * 52 + 84;
      }
      css(this.box, { left: x + "px", top: y + "px", width: w + "px", height: yy - 40 + "px" });
      K.onRender((t) => this.render(t));
    }
    build(sec, t) {
      const S = this.sections[sec], list = this.panel.data[sec], order = MP.top(list, list.length);
      for (const r of S.rows.values()) r.e.remove();
      S.rows = new Map();
      order.forEach((m, i) => {
        const e = el("div", "mp-cand", this.box);
        const r = { m, e, idx: K.val(i), p: K.val(MP.pct(m)), at: t };
        el("div", "rk", e, i + 1); r.rk = e.firstChild;
        r.nm = el("div", "nm", e, m.text); r.pc = el("div", "pc", e, "");
        const b = el("div", "bar", e); r.bar = el("i", "", b); r.bar.style.background = MP.C[sec].fill;
        e.style.left = "60px"; e.style.width = this.w - 220 + "px";
        S.rows.set(m.id, r);
      });
    }
    update(sec, t) {
      const S = this.sections[sec], list = this.panel.data[sec], order = MP.top(list, list.length);
      order.forEach((m, i) => { const r = S.rows.get(m.id); if (!r) return; if (Math.abs(r.idx.b - i) > 1e-6) r.idx.to(i, MP.M.reorder.glide * 1000, "outCubic"); r.p.to(MP.pct(m), 450, "outCubic"); });
    }
    render(t) {
      for (const sec of ["daily", "weekly"]) {
        const S = this.sections[sec];
        for (const r of S.rows.values()) {
          const i = r.idx.v, y = S.top + i * 52, shown = i < 2.5;
          const a = clamp((t - r.at) / 0.2);
          css(r.e, { top: f2(y) + "px", opacity: a.toFixed(3), background: shown ? "rgba(178,240,44,.13)" : "rgba(255,255,255,.05)", boxShadow: shown ? "inset 0 0 0 2px rgba(178,240,44,.55)" : "none" });
          r.rk.textContent = Math.round(i) + 1;
          const p = r.p.v;
          r.pc.textContent = p >= 0.999 ? "✓ DONE" : Math.floor(p * 100 + 1e-6) + " %";
          r.pc.style.color = p >= 0.999 ? MP.C[sec].fill : "#fff";
          r.bar.style.width = f2(p * 100) + "%";
        }
      }
    }
  }
  demo("missions_top3", 16.2, (S) => {
    const L = new MP.Lobby(S.stage, { open: true });
    const P = L.panel;
    const back = el("div", "", S.stage); css(back, { position: "absolute", left: "560px", top: 0, width: "1360px", height: "1080px", background: "linear-gradient(90deg, rgba(8,9,14,0), rgba(8,9,14,.82) 14%, rgba(8,9,14,.9))" });
    const cards = new Cands(S.stage, P, 860, 150, 1000);
    S.caption(0.3, "Which 3 show (★ D28)", "every mission is ranked by how complete it is · the top 3 of each section show", 3.4);
    S.caption(4.0, "DEAL 2,500 DAMAGE jumps to 92 %", "it takes a top-3 spot (M23) · BOUNCE OFF A JUMP PAD steps out", 3.2);
    K.at(4.3, () => { P.setProgress("daily", "dmg", 2300, 4.3); cards.update("daily", 4.3); });
    S.caption(7.6, "GET 5 HEAD-HIT SPLATS finishes", "finished missions stay on top with their check (M22) · the special counts it", 3.2);
    K.at(7.9, () => { P.setProgress("daily", "head", 5, 7.9); cards.update("daily", 7.9); });
    K.at(8.0, () => { P.data.daily.find((m) => m.id === "d3").done = 2; cards.update("daily", 8.0); });
    K.at(9.2, () => cards.update("daily", 9.2));
    S.caption(11.2, "M24 · The daily reset", "the rows dry, the new dailies drop in at 0 (ties: the fewest left first)", 4.6);
    K.at(11.5, () => P.reset("daily", MP.newDailies(), 11.5));
    K.at(11.5 + MP.M.reset.newAt + 0.01, () => cards.build("daily", 11.5 + MP.M.reset.newAt));
  });

  // ---------------------------------------------------------------- 3. every screen
  demo("missions_devices", 23.6, (S) => {
    const back = el("div", "mp-backdrop", S.stage);
    const label = (x, y, a, b) => { const e = el("div", "mp-devlabel", S.stage, `${a}<small>${b}</small>`); css(e, { left: x + "px", top: y + "px" }); return e; };
    const grid = [
      { x: 60, y: 60, W: 800, H: 450, device: "pc", a: "PC 16:9", b: "MissionsSize 1.25, left-centre" },
      { x: 900, y: 75, W: 960, H: 411, device: "pc", a: "Ultrawide 21:9", b: "the corners spread, the panel keeps its size" },
      { x: 60, y: 600, W: 460, H: 345, device: "tablet", pt: 345 / 768, a: "Tablet 4:3 · touch", b: "inline, VIEW ALL touch area ≥ 44 pt" },
      { x: 560, y: 600, W: 760, H: 351, device: "phone", pt: 760 / 844, a: "Phone 19.5:9 · touch", b: "tucked away: your ▶ arrow opens it (★ D37)" },
      { x: 1360, y: 600, W: 500, H: 281, device: "tv", a: "Console / TV", b: "x1.12 inside the TV-safe area" },
    ];
    const minis = grid.map((g) => {
      const fr = el("div", "mp-device", S.stage); css(fr, { left: g.x + "px", top: g.y + "px", width: g.W + "px", height: g.H + "px" });
      const L = new MP.Lobby(fr, { W: g.W, H: g.H, device: g.device, pt: g.pt || 1 });
      const lb = label(g.x, g.y + g.H + 14, g.a, g.b);
      return { L, fr, lb };
    });
    const full = [
      { W: 1920, H: 1080, device: "pc", tag: "PC 16:9 · 1920 × 1080 · the panel 375 × 560 px, 129 px above the coins", d: 2.6 },
      { W: 1920, H: 823, device: "pc", tag: "Ultrawide 21:9 · 2520 × 1080 · same size (scale = height ÷ 1080)", d: 2.4 },
      { W: 1440, H: 1080, device: "tablet", pt: 1080 / 768, tag: "Tablet 4:3 · 1024 × 768 pt · VIEW ALL's touch area ≥ 44 pt", d: 2.8, hits: true },
      { W: 1920, H: 887, device: "phone", pt: 1920 / 844, tag: "Phone 19.5:9 · 844 × 390 pt · starts tucked away · tap your ▶ arrow: the drawer slides out x1.75", d: 5.6, phone: true },
      { W: 1920, H: 1080, device: "tv", tag: "Console / TV · x1.12 in the safe area · D-pad ◀ from PLAY reaches VIEW ALL, ▲ the arrow", d: 6.6, tv: true },
    ];
    const T0 = 3.8;
    let t = T0;
    const views = full.map((f) => {
      const wrap = el("div", "", S.stage); css(wrap, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", background: "#000", display: "none" });
      const L = new MP.Lobby(wrap, { x: (1920 - f.W) / 2, y: (1080 - f.H) / 2, W: f.W, H: f.H, device: f.device, pt: f.pt || 1 });
      L.visible = false;
      const v = { wrap, L, f, at: t };
      t += f.d;
      return v;
    });
    K.at(T0, () => minis.forEach((m) => { m.L.visible = false; m.fr.style.display = "none"; m.lb.style.display = "none"; back.style.display = "none"; }));
    S.caption(0.4, "The Missions panel on every screen", "anchored to the left edge, centred on the safe area, never within 24 px of the coins", 3.2);
    views.forEach((v) => {
      K.at(v.at, () => { views.forEach((w) => { w.wrap.style.display = "none"; w.L.visible = false; }); v.wrap.style.display = "block"; v.L.visible = true; });
      S.tag(v.at, v.f.tag, v.f.d - 0.05);
      const L = v.L, a = v.at;
      if (v.f.hits) L.showHits(true, a + 0.6);
      if (v.f.phone) {
        K.at(a, () => S.cursor.touch(true));
        S.cursor.show(a + 0.2, 1100, 600);
        S.tap(a + 1.0, () => K.centre(L.panel.arrowSvg), null, 500);
        L.toggleDrawer(a + 1.0, true);
        L.showHits(true, a + 2.0);
        S.tap(a + 4.0, [1350, 450], null, 600);
        L.toggleDrawer(a + 4.0, false);
        L.showHits(false, a + 4.0);
        S.cursor.hide(a + 4.6);
      }
      if (v.f.tv) {
        K.at(a, () => S.cursor.touch(false));
        L.showSafe(true, a + 0.3);
        L.focus("play", a + 0.7);
        S.key(a + 1.6, ["◀"], "D-pad left", true, 0.9);
        L.focus("view", a + 1.7);
        S.key(a + 2.7, ["A"], "", true, 0.7);
        K.at(a + 2.7, () => L.panel.press(a + 2.7));
        S.key(a + 3.7, ["▲"], "D-pad up", true, 0.8);
        L.focus("arrow", a + 3.8);
        S.key(a + 4.6, ["A"], "", true, 0.7);
        L.toggleMissions(a + 4.6, false);
        S.key(a + 5.6, ["A"], "", true, 0.7);
        L.toggleMissions(a + 5.6, true);
      }
    });
  });
})();
