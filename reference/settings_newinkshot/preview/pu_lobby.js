// (copied from reference/party_invite_plan/preview/pu_lobby.js on 2026-11-18 for today's lobby + helpers; unchanged below)
// (copied from reference/party_ui/preview/lobby.js on 2026-11-11; only change: the gear / status / list handles are exposed)
// (copied again into party_invite_plan on 2026-11-17; change: party-row heads can be pictures, p.img)
// Today's live lobby (LobbyScreen HudPolished + HudCorner, 2026-11-06 PLAY version, live size attributes) drawn at rest,
// with the parts this plan adds or drives: the party row next to PLAY (M14), the party-invite notification under the
// leaderboard (M15), the party news line (M16), the Matching Bar for a party (M17) and the member's PLAY bubble (M18).
// PC numbers are measured from the 11-06 Studio preview of the PLAY build (1920 x 983 viewport, re-anchored to 1080).
(() => {
  const { N, T, TB, shape, avatar, C } = PU;
  const ART = "art/lobby/";
  const img = (parent, src, x, y, w, h, o = {}) => { const n = N(parent, x, y, w, h, { ...o, tag: "img" }); n.e.className = "pu-abs pu-img"; n.e.src = ART + src; return n; };

  // anchored placement: PC px -> this canvas, per group scale f (tr = top-right, bc = bottom-centre, bl = bottom-left)
  const anchor = (L, a, x, y, f) => a === "tr" ? [L.W - (1920 - x) * f, y * f] : a === "bc" ? [L.W / 2 + (x - 960) * f, L.H - (1080 - y) * f]
    : a === "bl" ? [x * f, L.H - (1080 - y) * f] : [x * f, y * f];

  PU.lobby = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || 1920, H = o.H || 1080;
    const base = H / 1080;
    // group factors relative to PC (phone keeps its bigger touch factors: PLAN §6, lobby plan D13 + the 11-03 max rule)
    const G = kind === "phone" ? { bar: 1.2, play: 1, party: 1.2, list: 1.538, status: 1.2, coins: 1.75 }
      : { bar: 1, play: 1, party: 1, list: 1, status: 1, coins: 1 };
    const tv = kind === "tv" ? 0.9 : 1; // TV: everything inside the 90 % title-safe area
    const L = { W, H, kind };
    const root = N(parent, 0, 0, W, H);
    root.e.style.overflow = "hidden";
    // world
    const world = img(root.e, "lobby_fixed.jpg", 0, 0, W, H); world.e.style.objectFit = "cover";
    const blur = K.val(0);
    K.onRender(() => { world.e.style.filter = blur.v > 0.05 ? `blur(${blur.v.toFixed(2)}px)` : ""; });
    const hud = N(root.e, 0, 0, W, H);
    if (tv < 1) { hud.e.style.transformOrigin = "50% 50%"; hud.s.set(tv); }
    const H2 = hud.e;

    // ---- status line + gear (top right) ----
    const fs = base * G.status;
    const [gx, gy] = anchor(L, "tr", 1787, 80, fs);
    const gear = N(H2, gx - 27.5 * fs, gy - 27.5 * fs, 55 * fs, 55 * fs); gear.e.style.cssText += `border-radius:50%;background:${C.lb};`;
    img(gear.e, "tb_settings@4x.png", 11 * fs, 11 * fs, 33 * fs, 33 * fs);
    const st = N(H2, gx - 46 * fs - 600, gy - 12 * fs, 600, 24 * fs);
    st.e.innerHTML = `<div style="position:absolute;right:0;top:0;display:flex;gap:${12 * fs}px;align-items:center;font-family:MontserratX;font-weight:800;font-size:${20 * fs}px;line-height:1;white-space:nowrap">` +
      `<span style="color:rgba(201,203,207,.55)">Los Angeles</span><img src="${ART}pin.png" style="width:${13 * fs}px;height:${18 * fs}px;opacity:.55">` +
      `<span style="color:rgba(201,203,207,.75)">48ms</span><span style="color:rgba(69,214,90,.75)">60 FPS</span><span style="color:rgba(201,203,207,.55)">Version 1345</span></div>`;

    // ---- leaderboard (players list, top 4 + you; PlayersSize 1.3, PlayersTextSize 1.2) ----
    const lf = base * G.list; // scale relative to PC
    const ls = 1.3 * lf;      // Figma px -> this canvas
    const lb = N(H2, 0, 0, W, H);
    const tucked = kind === "phone";
    const lbRight = anchor(L, "tr", 1817, 0, lf)[0], youRight = anchor(L, "tr", 1876, 0, lf)[0], top0 = 124 * lf;
    const rowsDef = [["lbHead", 256, 0], ["lbRow", 256, 54.6], ["lbRow", 261, 110.5], ["lbYou", 334, 165.1], ["lbRow", 261, 222.3], ["lbRow", 259, 275.6]];
    const names = [["PLAYERS [21 / 50]", ""], ["InkDasher", "14"], ["SquidKid_7", "12"], ["Liam", "10"], ["TurfLord", "9"], ["Inkling42", "9"]];
    const list = N(lb.e, 0, 0, W, H);
    const nameX = lbRight - 318.5 * lf, winsR = lbRight - 32 * lf;
    rowsDef.forEach(([k, w, dy], i) => {
      const you = k === "lbYou", h = (you ? 36 : 34) * ls, right = you ? youRight : lbRight, y = top0 + dy * lf;
      shape(list.e, k, right - w * ls, y, w * ls, h, you ? "#ffffff" : C.lb, { shadow: "drop-shadow(0 2px 3px rgba(0,0,0,.35))" });
      const col = you ? "#141418" : "#ffffff";
      TB(list.e, names[i][0], nameX, y, 300 * lf, h, 15 * 1.2 * ls, col, { raw: true, left: true });
      if (i === 0) img(list.e, "lb_trophy.png", lbRight - (1841 - 1784.1) * ls + 0 * lf, y, 34 * ls, 34 * ls);
      else TB(list.e, names[i][1], winsR - 60 * lf, y, 60 * lf, h, 15 * 1.2 * ls, col, { raw: true, right: true });
    });
    const arrow = img(lb.e, "lb_arrow.png", lbRight - (1841 - 1546) * ls - 6.7 * ls, top0 - 3.3 * ls, 35 * ls, 42 * ls);
    if (tucked) { list.dx.set(W); arrow.move(W - 62 - 35 * ls, 46); arrow.r.set(180); }
    L.listBottom = tucked ? 46 + 42 * ls : top0 + (275.6 + 44.2) * lf; // the last row's bottom
    L.lbRight = tucked ? W - 62 : lbRight; L.youRight = tucked ? W - 62 + 0 : youRight; L.ls = ls; L.lf = lf;

    // ---- coins / gems (bottom left) ----
    const cf = base * G.coins;
    [["coin", "151,009", 952], ["gem", "5,570", 1012]].forEach(([k, val, y0]) => {
      const [x, y] = anchor(L, "bl", 40, y0, cf);
      img(H2, k + "_holder.png", x, y, 186 * cf, 41.6 * cf);
      img(H2, k + "_icon.png", x - 22 * cf, y - 2 * cf, 46 * cf, 46 * cf);
      T(H2, val, x + 28 * cf, y + 6 * cf, 30 * cf, "#fff", { raw: true });
      img(H2, k + "_add.png", x + 152 * cf, y + 5 * cf, 32 * cf, 32 * cf);
    });

    // ---- bottom bar (11-05 gradient strip, even tabs, HotbarSize 1.25, BottomDrop 18) ----
    const bf = base * G.bar;
    const [sx, sy] = anchor(L, "bc", 550, 948, bf);
    const strip = N(H2, sx, sy, 820 * bf, 121 * bf); strip.e.style.cssText += `border-radius:${19 * bf}px;background:linear-gradient(180deg, rgba(23,27,45,0) 0%, rgba(23,27,45,.86) 42%, rgba(16,19,31,.97) 100%);`;
    const tabs = ["loadout", "inventory", "shop", "gamemodes", "pass"];
    tabs.forEach((k, i) => {
      const [cx, cy] = anchor(L, "bc", 650 + 155 * i, 944, bf);
      img(H2, "icon_" + k + ".png", cx - 64 * bf, cy, 128 * bf, 87 * bf);
      TB(H2, k.toUpperCase(), cx - 80 * bf, cy + 88 * bf, 160 * bf, 26 * bf, 22 * bf, "#fff", { raw: true, shadow: `0 ${2 * bf}px 0 rgba(0,0,0,.45)` });
    });
    const barTop = sy;

    // ---- PLAY (Figma 1727:38 at SpawnSize 1.55) + party row (M14) ----
    const pf = base * G.play;
    let [px, py] = anchor(L, "bc", 802, 800, pf);
    if (kind === "phone") py = barTop - 12 * 1.3 - 130.2 * pf + 15 * pf; // stands on the bar (12 pt gap)
    const play = N(H2, px, py, 316.2 * pf, 130.2 * pf, { origin: "50% 60%" });
    img(play.e, "play_border.png", 0, 0, 316.2 * pf, 130.2 * pf);
    const fill = N(play.e, 15.3 * pf, 18.5 * pf, 285.2 * pf, 85.1 * pf); fill.e.style.background = "#141418";
    const playLabel = TB(play.e, "PLAY", 15.3 * pf, 18.5 * pf, 285.2 * pf, 85.1 * pf, 46 * pf, "#fff", { raw: true });
    L.play = play; L.playLabel = playLabel;
    // party row: you + members (heads) then "+"; squares 62.5 px (PartySize 1.25), 8.8 px apart
    const qf = base * G.party;
    const sq = 62.5 * qf, gap = 8.8 * qf;
    const rowX = px + (1133.6 - 802) * pf * (kind === "phone" ? 1 : 1), rowY = py + (829 - 800) * pf;
    const party = { heads: [], plus: null, x0: kind === "phone" ? px + 316.2 * pf + 6 * qf : rowX, y0: kind === "phone" ? py + (130.2 * pf - sq) / 2 + 6 * pf : rowY };
    const square = (x, y) => { const n = N(H2, x, y, sq, sq, { origin: "50% 50%" }); n.e.style.cssText += `border-radius:${6 * qf}px;background:#1d1f25;box-shadow:inset 0 0 0 ${2 * qf}px #3c3f47, 0 ${3 * qf}px ${6 * qf}px rgba(0,0,0,.45);`; return n; };
    const headSq = (p, i) => {
      const n = square(party.x0 + i * (sq + gap), party.y0);
      if (p.img) { const im = N(n.e, 3 * qf, 3 * qf, sq - 6 * qf, sq - 6 * qf, { tag: "img" }); im.e.className = "pu-abs pu-img"; im.e.src = p.img; im.e.style.objectFit = "contain"; } // (party_invite_plan: picture heads)
      else avatar(n.e, p.av, 5 * qf, 5 * qf, sq - 10 * qf, sq - 10 * qf, { sw: 1.2 * qf, radius: 4 * qf + "px" });
      const cr = N(n.e, sq - 17 * qf, -9 * qf, 20 * qf, 14 * qf, { origin: "50% 100%", a: p.leader ? 1 : 0, s: p.leader ? 1 : 0 });
      cr.e.innerHTML = `<svg viewBox="0 0 19.6 13.07" width="100%" height="100%"><path d="${PU.P.crown.d}" fill="${C.crown}" stroke="#141418" stroke-width="1.6" paint-order="stroke"/></svg>`;
      n.p = p; n.cr = cr; return n;
    };
    party.plus = square(party.x0 + sq + gap, party.y0);
    TB(party.plus.e, "+", 0, 0, sq, sq, 34 * qf, "rgba(255,255,255,.75)", { raw: true });
    party.slot = (i) => party.x0 + i * (sq + gap);
    party.set = (members) => { // build at rest (members: people with .leader)
      for (const h of party.heads) h.e.remove();
      party.heads = members.map((p, i) => headSq(p, i));
      party.plus.move(party.slot(members.length), party.y0);
      party.plus.a.set(members.length >= 4 ? 0 : 1);
    };
    party.set(o.party || [{ ...PU.ME }]);
    // M14: a head pops into the row (UIScale 0 -> 1, 0.28 s Back Out); "+" glides right (0.2 s Cubic Out); full -> "+" hides
    party.add = (t, p) => K.at(t, () => {
      const i = party.heads.length; const n = headSq(p, i); n.s.set(0); n.s.to(1, 280, "outBack"); party.heads.push(n);
      party.plus.dx.set(party.plus.dx.v - (sq + gap)); party.plus.move(party.slot(i + 1), party.y0); party.plus.dx.to(0, 200, "outCubic");
      if (party.heads.length >= 4) { party.plus.s.to(0, 160, "inCubic"); party.plus.a.to(0, 160, "linear"); }
    });
    party.remove = (t, id) => K.at(t, () => {
      const i = party.heads.findIndex((h) => h.p.id === id); if (i < 0) return;
      const h = party.heads.splice(i, 1)[0]; h.s.to(0, 160, "inCubic"); h.a.to(0, 160, "linear", 0);
      party.heads.forEach((n, j) => { if (j >= i) { n.dx.set(n.dx.v + (sq + gap)); n.move(party.slot(j), party.y0); n.dx.to(0, 200, "outCubic", 120); } });
      party.plus.dx.set(party.plus.dx.v + (sq + gap)); party.plus.move(party.slot(party.heads.length), party.y0); party.plus.dx.to(0, 200, "outCubic", 120);
      if (party.heads.length < 4) { party.plus.a.to(1, 120, "linear", 120); party.plus.s.to(1, 280, "outBack", 120); }
    });
    // the crown marks the leader once the party has 2+ players (pops 0 -> 1, 0.25 s Back Out)
    party.crown = (t, id) => K.at(t, () => { party.heads.forEach((h) => { const on = h.p.id === id && party.heads.length > 1; h.p.leader = on; h.cr.a.to(on ? 1 : 0, on ? 80 : 120, "linear"); h.cr.s.to(on ? 1 : 0, on ? 250 : 150, on ? "outBack" : "inQuad"); }); });
    L.party = party;

    // ---- M18: a member presses PLAY -> the leader starts matches (SoonBubble look) ----
    L.playBubble = (t, text = "Your party leader starts the match") => {
      const bw = 470 * pf, bh = 50 * pf;
      const b = N(H2, px + 158 * pf - bw / 2, py - bh - 14 * pf, bw, bh, { a: 0, s: 0.8, origin: "50% 100%" });
      b.e.style.cssText += `border-radius:${bh / 2}px;background:rgba(20,20,24,.95);box-shadow:0 ${4 * pf}px ${10 * pf}px rgba(0,0,0,.4);`;
      TB(b.e, text, 0, 0, bw, bh, 22 * pf, "#fff", { raw: true });
      K.at(t, () => { play.s.to(0.93, 60, "outQuad"); play.s.to(1.06, 100, "outQuad", 60); play.s.to(1, 100, "outQuad", 160); b.a.to(1, 120, "linear"); b.s.to(1, 180, "outBack"); });
      K.at(t + 1.9, () => { b.a.to(0, 150, "linear"); b.s.to(0.9, 150, "inQuad"); });
      return b;
    };

    // ---- M15: the party-invite notification under the leaderboard (the leaderboard's own bars) ----
    const toasts = N(root.e, 0, 0, W, H); // above the HUD
    if (tv < 1) { toasts.e.style.transformOrigin = "50% 50%"; toasts.s.set(tv); }
    L.toastTop = () => L.listBottom + 16 * lf;
    L.toast = (t, inv, opt = {}) => {
      const k = ls, top = opt.top != null ? opt.top : L.toastTop();
      const hr = L.lbRight, yr = L.youRight, hint = opt.hint || (kind === "tv" ? "pad" : kind === "phone" || kind === "tablet" ? "touch" : "pc");
      const g = N(toasts.e, 0, 0, W, H, { origin: `${yr}px ${top}px` });
      const bars = [];
      // header: PARTY INVITE + people icon + countdown
      const hd = N(g.e, 0, 0, W, H, { dx: 440 * lf, a: 0 });
      shape(hd.e, "lbHead", hr - 256 * k, top, 256 * k, 34 * k, C.lb, { shadow: "drop-shadow(0 2px 3px rgba(0,0,0,.35))" });
      TB(hd.e, "PARTY INVITE", hr - 243 * k, top, 180 * k, 34 * k, 15 * 1.2 * k, "#fff", { raw: true, left: true });
      const ppl = N(hd.e, hr - 74 * k, top + 8 * k, 22 * k, 18 * k);
      ppl.e.innerHTML = `<svg viewBox="0 0 22 18" width="100%" height="100%"><circle cx="8" cy="5" r="4" fill="#fff"/><path d="M0.5 17 C0.5 11 3.5 9.5 8 9.5 C12.5 9.5 15.5 11 15.5 17 Z" fill="#fff"/><circle cx="16" cy="6" r="3.2" fill="#fff" opacity=".7"/><path d="M14.5 10.4 C19 10.2 21.5 12 21.5 16.5 L17 16.5 C17 13.6 16.2 11.6 14.5 10.4 Z" fill="#fff" opacity=".7"/></svg>`;
      const cd = TB(hd.e, String(opt.timeout || 60), hr - 50 * k, top, 30 * k, 34 * k, 15 * 1.2 * k, "#fff", { raw: true, right: true });
      bars.push(hd);
      // body: the you-row's white bar, headshot, "InkDasher invited you", the 30 s timer line
      const by = top + 42 * k;
      const bd = N(g.e, 0, 0, W, H, { dx: 440 * lf, a: 0 });
      shape(bd.e, "lbYou", yr - 334 * k, by, 334 * k, 36 * k, "#ffffff", { shadow: "drop-shadow(0 2px 3px rgba(0,0,0,.35))" });
      avatar(bd.e, inv.from.av, yr - 318 * k, by + 4 * k, 28 * k, 28 * k, { sw: 1.4 * k });
      const nm = N(bd.e, yr - 284 * k, by, 280 * k, 36 * k);
      nm.e.className = "pu-abs pu-t"; Object.assign(nm.e.style, { display: "flex", alignItems: "center", fontSize: 15 * 1.2 * k + "px", color: "#141418", paddingTop: 1.1 * k + "px" });
      nm.e.innerHTML = `${inv.from.name}<span style="opacity:.6;margin-left:${6 * k}px">invited you!</span>`;
      const line = N(bd.e, yr - 326 * k, by + 32 * k, 316 * k, 2.6 * k, { origin: "0 50%" }); line.e.style.background = "rgba(20,20,24,.35)";
      bars.push(bd);
      // buttons: ACCEPT (green) + DECLINE (red), the leaderboard row shape, right-aligned with the list
      const btY = by + 44 * k;
      const bt = N(g.e, 0, 0, W, H, { dx: 440 * lf, a: 0 });
      const mk = (label, color, txt, x, w, key, glyph) => {
        const b = N(bt.e, x, btY, w, 34 * k, { origin: "50% 50%" });
        const sh = shape(b.e, "lbRow", 0, 0, w, 34 * k, color, { shadow: "drop-shadow(0 2px 3px rgba(0,0,0,.35))" });
        TB(b.e, label, 16 * k, 0, w - 16 * k, 34 * k, 15 * 1.2 * k, txt, { raw: true, left: hint !== "touch", pad: 0, reserve: hint === "pc" || (hint === "pad" && glyph) ? 34 * k : 8 * k });
        if (hint === "pc") { const kc = N(b.e, w - 30 * k, 7 * k, 20 * k, 20 * k); kc.e.className = "pu-abs pu-key"; Object.assign(kc.e.style, { fontSize: 13 * k + "px", background: "rgba(20,20,24,.85)", color: "#fff" }); kc.e.textContent = key; }
        if (hint === "pad" && glyph) { const kc = N(b.e, w - 31 * k, 6 * k, 22 * k, 22 * k); kc.e.className = "pu-abs pu-glyph"; Object.assign(kc.e.style, { fontSize: 13 * k + "px", background: "rgba(20,20,24,.9)", color: glyph === "Y" ? "#ffd21f" : "#5aa9ff" }); kc.e.textContent = glyph; }
        b.sh = sh; b.x0 = x; b.w0 = w;
        return b;
      };
      const dw = 118 * k, aw = 130 * k; // ACCEPT + 8 + DECLINE = the header's 256
      const decline = mk("DECLINE", C.red, "#fff", hr - dw, dw, PU.KEYS.decline, null); // pad: X is Deploy in the lobby, so DECLINE is reached with the D-pad
      const accept = mk("ACCEPT", C.green, "#141418", hr - dw - 8 * k - aw, aw, PU.KEYS.accept, PU.KEYS.padAccept);
      bars.push(bt);
      const api = { g, bars, accept, decline, top, bottom: btY + 34 * k, line, cd };
      // in: bars slide from the right edge 40 ms apart (0.26 s Cubic Out), then a small punch (1.04 -> 1, 0.12 s)
      K.at(t, () => {
        bars.forEach((b, i) => { b.a.to(1, 120, "linear", 40 * i + 1); b.dx.to(0, 260, "outCubic", 40 * i + 1); });
        g.s.to(1.04, 90, "outQuad", 300); g.s.to(1, 120, "outQuad", 390);
        // timer: the line drains over 30 s; the number counts down each second
        const ttl = opt.timeout || 60, dur = ttl * 1000; // QueueConfig.Party.InviteTtl = 60 s (live)
        line.s.set(1); line.e.style.transformOrigin = "0 50%";
        const lv = K.val(1); lv.to(0, dur, "linear", 1);
        K.onRender(() => { line.e.style.transform = `scaleX(${lv.v.toFixed(4)})`; });
        for (let s = 1; s <= ttl; s++) K.after(s * 1000, () => { if (!api.done) { cd.e.textContent = String(ttl - s); if (ttl - s <= 5) { cd.e.style.color = C.red; cd.s.set(1.18); cd.s.to(1, 160, "outQuad"); } } });
        api.lv = lv;
      });
      api.hover = (t2, which, on = true) => K.at(t2, () => { const b = which === "accept" ? accept : decline; b.s.to(on ? 1.04 : 1, 120, "outQuad"); b.dy.to(on ? -2 : 0, 120, "outQuad"); });
      // press -> the splat at the bar's LEFT end in the button's own colour, a stamp, then the notification leaves
      api.press = (t2, which) => K.at(t2, () => {
        api.done = true; if (api.lv) api.lv.set(api.lv.v);
        const b = which === "accept" ? accept : decline, col = which === "accept" ? C.green : C.red;
        PU.inkLeft(bt.e, b.e, b.x0, btY, 34 * k, col);
        b.s.to(0.93, 60, "outQuad"); b.s.to(1.06, 100, "outQuad", 60); b.s.to(1, 100, "outQuad", 160);
        K.after(380, () => api.leave(K.t));
      });
      api.leave = (t2, fade = false) => K.at(t2, () => {
        api.done = true;
        [...bars].reverse().forEach((b, i) => { if (fade) { b.a.to(0, 250, "inCubic"); b.dx.to(60 * lf, 250, "inCubic"); } else { b.dx.to(440 * lf, 200, "inCubic", 30 * i + 1); b.a.to(0, 200, "inQuad", 30 * i + 1); } });
      });
      api.expire = (t2) => api.leave(t2, true);
      return api;
    };

    // ---- M16: a party news line in the same style (3 s) ----
    L.news = (t, text, opt = {}) => {
      const k = ls, top = opt.top != null ? opt.top : L.toastTop();
      const w = 300 * k;
      const n = N(toasts.e, 0, 0, W, H, { dx: 440 * lf, a: 0 });
      shape(n.e, "lbRow", L.lbRight - w, top, w, 34 * k, C.lb, { shadow: "drop-shadow(0 2px 3px rgba(0,0,0,.35))" });
      const tx = N(n.e, L.lbRight - w + 16 * k, top, w - 22 * k, 34 * k); tx.e.className = "pu-abs pu-t";
      Object.assign(tx.e.style, { display: "flex", alignItems: "center", fontSize: 15 * 1.1 * k + "px", color: "#fff", paddingTop: 1.1 * k + "px" });
      tx.e.innerHTML = text;
      K.at(t, () => { n.a.to(1, 100, "linear"); n.dx.to(0, 220, "outCubic"); });
      K.at(t + (opt.hold || 3) + 0.22, () => { n.dx.to(440 * lf, 200, "inCubic"); n.a.to(0, 200, "inQuad"); });
      return n;
    };

    // ---- M17: the Matching Bar for the whole party (docked x0.8 at the top centre; the leader keeps the ✖) ----
    L.matchBar = (opt = {}) => {
      const mf = 0.8 * base * (kind === "phone" ? 1.25 / 0.8 * 0.8 : 1); // phone: banner x1.25 (lobby plan D13)
      const bw = 591.3 * mf, x0 = W / 2 - bw / 2, y0 = (kind === "phone" ? 10 : 26) * (kind === "phone" ? 1 : base);
      const g = N(root.e, x0, y0, bw, 175.3 * mf, { a: 0, dy: -40 * mf });
      const im = img(g.e, "mb_base.png", -20 * mf, -20 * mf, 632 * mf, 216 * mf);
      // grey card + the leader's bust (live D26: no bean art) + mode words in the 1v1 style
      const card = N(g.e, 14 * mf, 16 * mf, 196 * mf, 126 * mf); card.e.style.cssText += `border-radius:${18 * mf}px;background:linear-gradient(160deg,#a7abb2,#6f737b);transform-origin:0 0;box-shadow:inset 0 0 0 ${4 * mf}px rgba(255,255,255,.9);`;
      avatar(card.e, (opt.leader || PU.ME).av, 10 * mf, 14 * mf, 64 * mf, 64 * mf, { sw: 2 * mf });
      const mode = T(card.e, opt.mode || "TDM", 74 * mf, 40 * mf, 50 * mf, "#2e2e2e", { raw: true, stroke: `${9 * mf}px #ffffff` });
      const status = T(g.e, "Matching...", 267 * mf, 53.6 * mf, 30 * mf, "#fff");
      const clock = T(g.e, "0:00", 290 * mf, 91.6 * mf, 40 * mf, "#fff");
      const sub = T(g.e, opt.sub || "", 214 * mf, 152 * mf, 18 * mf * 1.155, "rgba(255,255,255,.85)", { raw: true });
      sub.e.style.textShadow = `0 ${2 * mf}px 0 rgba(0,0,0,.6)`;
      const cancel = img(g.e, "mb_cancel.png", -20 * mf, -20 * mf, 632 * mf, 216 * mf, { origin: `${(20 + 502.5) * mf}px ${(20 + 91) * mf}px` });
      if (!opt.cancel) cancel.a.set(0);
      const ok = N(g.e, (502.5 - 62) * mf, (91 - 62) * mf, 124 * mf, 124 * mf, { s: 0, a: 0 });
      ok.e.style.cssText += `border-radius:50%;background:${C.lime};box-shadow:0 0 0 ${8 * mf}px #023846;`;
      ok.e.innerHTML = `<svg viewBox="0 0 24 24" width="100%" height="100%"><path d="M6 12.5 L10.2 16.5 L18 8" fill="none" stroke="#141418" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
      let t0 = null;
      K.onRender((tt) => { if (t0 != null && !g.found) { const s = Math.max(0, Math.floor(tt - t0)); clock.e.textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`; } });
      return {
        g, show: (t) => K.at(t, () => { t0 = opt.startedAt != null ? opt.startedAt : t; g.a.to(1, 160, "linear"); g.dy.to(0, 260, "outCubic"); }), // (gamemode_selector: clock from the search start)
        found: (t) => K.at(t, () => { g.found = true; status.e.textContent = "Match found!"; clock.a.to(0, 120, "linear"); cancel.r.to(180, 220, "inCubic"); cancel.s.to(0, 220, "inCubic"); ok.a.to(1, 80, "linear", 120); ok.s.to(1, 260, "outBack", 120); }),
        hide: (t) => K.at(t, () => { g.a.to(0, 200, "inQuad"); g.dy.to(-30 * mf, 200, "inCubic"); }),
      };
    };

    L.gear = gear; L.st = st; L.lb = lb; L.gx = gx; L.gy = gy; L.fs = fs; L.H2 = H2; // exposed for the Update List plan's top bar
    L.root = root; L.hud = hud; L.world = world; L.blur = blur;
    // the lobby HUD hides while a full-screen menu is open (and the world blurs: E1)
    L.dim = (t, on, ms = 150) => K.at(t, () => { hud.a.to(on ? 0 : 1, ms, "linear"); if (PU.FX.blur) blur.to(on ? (PU.FX.blurPx || 6) * base : 0, PU.FX.blurMs || ms, "outQuad"); });
    return L;
  };
})();
