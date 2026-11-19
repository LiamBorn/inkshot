// Gamemodes, InkShot Minimal (temp) — lm-gamemodes, 2026-10-29. One list of modes grouped by what they are (Arcade /
// Duels / Ranked), a detail panel with the rules in words, one primary action (Play) and the in-queue state in place.
// Demos: gamemodes_tour (main video), gamemodes_handoff (banner hand-off + switch), gamemodes_gamepad,
// gamemodes_states (sheet), gamemodes_pad (gamepad-focus still), gamemodes_phone (phone still).
(() => {
  const { h, val, onRender } = K;
  const C = UI.C;

  // ---------- data (QueueIds = reference/matchmaking/build/CONTRACT.md "Playlists") ----------
  const ARCADE_STEPS = [["Find a match", "a few seconds"], ["Teleport", "to the match server"], ["Play, then vote", "the next map, or leave"]];
  const DUEL_STEPS = [["Find a match", "starts at once"], ["Teleport", "to the match server"], ["First to 3 rounds", "then back to the lobby"]];
  const arcadeFacts = (teams, players) => [
    ["Teams", teams, teams],
    ["Players", players, players],
    ["Joining", "Drops you into a match in progress, or starts one", "Drops in, or starts one"],
    ["Map", "Tidewater · vote the next map at the end", "Tidewater"],
  ];
  const duelFacts = (n) => [
    ["Teams", `${n} v ${n}`, `${n} v ${n}`],
    ["Players", n === 1 ? "You vs a bot, for now" : "Bots fill every other seat, for now", n === 1 ? "You vs a bot (for now)" : "Bots fill the rest (for now)"],
    ["Rounds", "One life per round · first to 3 round wins", "One life · first to 3"],
    ["Map", `Starter Arena ${n}v${n}`, `Starter Arena ${n}v${n}`],
  ];
  const MODES = [
    { id: "ctf", sec: 0, name: "Capture the Flag", short: "CTF", icon: "flag", size: "4v4", row: "Steal the enemy flag to score",
      rule: "Steal the enemy flag and carry it home to score. The team with the most captures wins.", queue: "QuickCaptureTheFlag",
      facts: arcadeFacts("4 v 4", "Up to 4 players · bots fill the rest"), steps: ARCADE_STEPS },
    { id: "tdm", sec: 0, name: "Team Deathmatch", short: "TDM", icon: "users", size: "4v4", row: "The team with the most points wins",
      rule: "Splat the other team. The team with the most points when time runs out wins.", queue: "QuickTeamDeathmatch",
      facts: arcadeFacts("4 v 4", "Up to 4 players · bots fill the rest"), steps: ARCADE_STEPS },
    { id: "ffa", sec: 0, name: "Free For All", short: "FFA", icon: "target", size: "8 players", row: "Every player for themselves",
      rule: "No teams: every player for themselves. The player with the most points wins.", queue: "QuickFreeForAll",
      facts: arcadeFacts("No teams · 8 players", "Up to 4 players · bots fill the rest · no parties"), steps: ARCADE_STEPS },
    { id: "1v1", sec: 1, name: "1v1", short: "1V1", icon: "user", size: "1v1", row: "Face one rival", queue: "Duels1v1",
      rule: "One life per round. The first side to win 3 rounds wins the duel.", facts: duelFacts(1), steps: DUEL_STEPS },
    { id: "2v2", sec: 1, name: "2v2", short: "2V2", icon: "swords", size: "2v2", row: "Two a side", queue: "Duels2v2",
      rule: "One life per round. The first side to win 3 rounds wins the duel.", facts: duelFacts(2), steps: DUEL_STEPS },
    { id: "3v3", sec: 1, name: "3v3", short: "3V3", icon: "swords", size: "3v3", row: "Three a side", queue: "Duels3v3",
      rule: "One life per round. The first side to win 3 rounds wins the duel.", facts: duelFacts(3), steps: DUEL_STEPS },
    { id: "4v4", sec: 1, name: "4v4", short: "4V4", icon: "swords", size: "4v4", row: "Four a side", queue: "Duels4v4",
      rule: "One life per round. The first side to win 3 rounds wins the duel.", facts: duelFacts(4), steps: DUEL_STEPS },
    { id: "ranked", sec: 2, name: "Ranked", short: "RANKED", icon: "trophy", size: "", row: "Reach level 100 to unlock", locked: true,
      rule: "Season 1. Locked until you reach level 100." },
  ];
  const SECTIONS = [
    { label: "Arcade", sub: "Drop in · bots fill the empty seats" },
    { label: "Duels", sub: "Rounds · one life each · vs bots for now" },
    { label: "Ranked", sub: "Season 1" },
  ];
  const byId = Object.fromEntries(MODES.map((m) => [m.id, m]));
  const LEVEL = 23; // sample level for the videos (the build reads the player's real level)
  const clock = (s) => { s = Math.max(0, Math.floor(s + 1e-6)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`; };

  const HINTS = {
    kb: [["↑ ↓", "Choose"], ["Enter", "Play"], ["Backspace", "Back"]],
    kbSearch: [["↑ ↓", "Choose"], ["Enter", "Play"], ["C", "Cancel search"], ["Backspace", "Back"]],
    pad: [["A", "Play"], [["LB", "RB"], "Section"], ["B", "Back"]],
    padSearch: [["A", "Play"], ["X", "Cancel search"], [["LB", "RB"], "Section"], ["B", "Back"]],
  };

  // ---------- the action area (Play / in-queue / switch / found / locked / off / refused / failed) ----------
  // spec: { k, mode, other, clockFn, reason }; returns { el, primary?, cancel?, note }
  function actionArea(parent, spec, w, y) {
    const phone = K.phone, wrap = h("div", "", parent);
    wrap.style.cssText = `position:absolute;left:0;top:${y}px;width:${w}px;height:${phone ? 56 : 104}px;`;
    const out = { el: wrap, primary: null, cancel: null, note: null, clocks: [] };
    const noteY = 0, actY = phone ? 0 : 48;
    const note = (html, cls = "lm-small t3") => {
      if (phone) return null;
      const n = h("div", `gm-note ${cls}`, wrap, html); n.style.top = noteY + "px"; n.style.height = "24px"; out.note = n; return n;
    };
    const live = (fn) => { const s = h("span", "lm-num", null); out.clocks.push([s, fn]); return s; };
    const m = spec.mode;
    if (spec.k === "play" || spec.k === "refused") {
      if (spec.k === "refused") note(`${UI.icon("info", 18, C.danger)}<span>${spec.reason}</span>`, "lm-small danger");
      else note("Takes a few seconds. You can walk around the lobby while it searches.");
      out.primary = UI.button(wrap, { label: "Play", kind: "primary", icon: "play", w, x: 0, y: actY });
    } else if (spec.k === "switch") {
      const n = note(`<span class="gm-status"><span class="dot"></span></span><span>Searching ${spec.other.name} · </span>`, "lm-small t2");
      if (n) n.appendChild(live(spec.clockFn));
      out.primary = UI.button(wrap, { label: `Switch to ${m.name}`, kind: "primary", icon: "refresh", w, x: 0, y: actY });
    } else if (spec.k === "searching" || spec.k === "failed") {
      note(spec.k === "failed" ? "Couldn't join the match server. Searching again with your time kept."
        : "Keeps searching if you close this screen. The lobby banner shows it.");
      const b = h("div", "gm-block", wrap); b.style.top = actY + "px"; b.style.height = "56px";
      UI.spinner(b, 22, C.t2);
      const tx = h("div", "", b); tx.style.cssText = "flex:1;display:flex;align-items:baseline;gap:10px;";
      h("span", "lm-h3", tx, phone ? "Searching" : `Searching ${m.name}`);
      const c = live(spec.clockFn); c.style.cssText = "font-size:22px;color:#F2F3F5"; tx.appendChild(c);
      out.cancel = UI.button(b, { label: "Cancel", kind: "secondary", icon: phone ? null : "close" });
    } else if (spec.k === "found") {
      note("Teleporting to the match server…");
      const b = h("div", "gm-block", wrap); b.style.top = actY + "px"; b.style.height = "56px"; b.style.borderColor = C.accent;
      h("span", "", b, UI.icon("check", 24, C.accent, 2.6)).style.display = "inline-flex";
      const tx = h("div", "", b); tx.style.cssText = "flex:1;display:flex;align-items:baseline;gap:12px;";
      h("span", "lm-h3 accent", tx, "Match found");
      if (!phone) h("span", "lm-small t2", tx, m.sec === 1 ? `Starter Arena ${m.name}` : "Tidewater");
    } else if (spec.k === "locked") {
      note("Level up by playing any mode.");
      out.primary = UI.button(wrap, { label: "Locked · level 100", kind: "disabled", icon: "lock", w, x: 0, y: actY });
    } else if (spec.k === "off") {
      note("Matchmaking is off right now. Try again later.", "lm-small t2");
      out.primary = UI.button(wrap, { label: "Play", kind: "disabled", icon: "play", w, x: 0, y: actY });
    } else if (spec.k === "busy") {
      note(`Match found for ${spec.other.name}. Teleporting…`, "lm-small t2");
      out.primary = UI.button(wrap, { label: "Play", kind: "disabled", icon: "play", w, x: 0, y: actY });
    }
    if (out.primary && (spec.k === "play" || spec.k === "switch" || spec.k === "refused")) out.primary.el.style.justifyContent = "center";
    if (out.primary && (spec.k === "locked" || spec.k === "off" || spec.k === "busy")) { out.primary.el.style.border = "1px solid rgba(255,255,255,.14)"; out.primary.el.style.height = "56px"; } // disabled on the s1 panel, primary height
    onRender((t) => { for (const [s, fn] of out.clocks) s.textContent = fn(t); });
    return out;
  }

  // ---------- the screen ----------
  function build(S, o = {}) {
    const phone = K.phone, pad = !!o.pad;
    const lobby = UI.lobby(S.stage);
    let banner = null;
    if (o.banner) banner = makeBanner(S.stage);
    const sh = UI.shell(S.stage, { title: "Gamemodes", hints: pad ? HINTS.pad : HINTS.kb });
    const toast = UI.toast(S.stage, { bottom: 44 });
    const box = sh.box;
    const G = { lobby, sh, toast, banner, rows: {}, sel: null, search: null, act: null, key: null, pad, shown: false };
    const searchClock = (t) => (G.search ? clock(t - G.search.t0) : "0:00");

    // ----- list -----
    const LW = phone ? 400 : 760, RH = phone ? 60 : 76;
    const list = h("div", "", sh.content); list.style.cssText = `position:absolute;left:0;top:0;width:${LW}px;height:${box.h}px;`;
    let tabs = null, phoneSec = 0;
    const secY = [0, 300, 684], rowY = { ctf: 32, tdm: 116, ffa: 200, "1v1": 332, "2v2": 416, "3v3": 500, "4v4": 584, ranked: 716 };
    const secEls = [];
    if (phone) {
      const tw = h("div", "", list); tw.style.cssText = "position:absolute;left:0;top:0;";
      tabs = UI.tabs(tw, SECTIONS.map((s) => s.label), { onChange: (i) => showPhoneSection(i) });
    } else {
      SECTIONS.forEach((s, i) => {
        const el = h("div", "gm-sec", list, `<span class="lm-label">${s.label}</span><span class="lm-small t3">${s.sub}</span>`);
        el.style.top = secY[i] + "px"; secEls.push(el);
      });
    }
    MODES.forEach((m) => {
      const idx = MODES.filter((x) => x.sec === m.sec).indexOf(m);
      const y = phone ? 60 + idx * 68 : rowY[m.id];
      const card = UI.card(list, { x: 0, y, w: LW, h: RH });
      const ic = h("div", "", card.el, UI.icon(m.locked ? "lock" : m.icon, 24, m.locked ? C.t3 : C.t2));
      ic.style.cssText = `position:absolute;left:${phone ? 16 : 24}px;top:${(RH - 24) / 2}px;display:flex;`;
      const nm = h("div", "gm-row-name lm-h3", card.el, m.name);
      nm.style.left = (phone ? 52 : 64) + "px"; nm.style.top = (phone ? 17 : 13) + "px";
      if (m.locked) nm.style.color = C.t2;
      if (!phone) { const r = h("div", "gm-row-rule lm-small", card.el, m.row); r.style.left = "64px"; r.style.top = "44px"; if (m.locked) r.style.color = C.t3; }
      const right = h("div", "gm-row-right", card.el);
      const status = h("span", "gm-status", right); status.style.display = "none";
      if (m.size && m.sec !== 1) UI.chip(right, m.size); // a Duel's name already is its size
      else if (m.locked && !phone) h("span", "lm-small t3", right, "Level 100");
      const row = { m, card, status, y, statusKey: "" };
      G.rows[m.id] = row;
      if (!phone) sh.stagger(card.el, 12);
    });
    if (!phone) secEls.forEach((el) => sh.stagger(el, 8));
    function showPhoneSection(i) {
      phoneSec = i;
      MODES.forEach((m) => (G.rows[m.id].card.el.style.display = m.sec === i ? "" : "none"));
    }
    if (phone) { showPhoneSection(0); sh.stagger(list, 12); }

    // row status (searching clock / found) — every frame
    onRender((t) => {
      for (const id in G.rows) {
        const r = G.rows[id], s = G.search;
        let key = "";
        if (s && s.id === id) key = s.found ? "found" : "search";
        if (key !== r.statusKey) {
          r.statusKey = key;
          r.status.style.display = key ? "inline-flex" : "none";
          r.status.innerHTML = key === "found" ? `${UI.icon("check", 18, C.accent, 2.6)}<span class="accent">Found</span>`
            : key === "search" ? `<span class="dot"></span><span class="lm-num"></span>` : "";
        }
        if (key === "search") r.status.lastChild.textContent = clock(t - s.t0);
      }
    });

    // ----- detail panel -----
    const PX = phone ? 416 : 792, PW = phone ? box.w - 416 : 1000, PH = box.h, pp = phone ? 24 : 48, IW = PW - 2 * pp;
    const panel = h("div", "lm-panel", sh.content); K.box(panel, PX, 0, PW, PH);
    const body = h("div", "", panel); body.style.cssText = `position:absolute;left:${pp}px;top:0;width:${IW}px;height:${PH}px;`;
    const bodyA = val(1), bodyY = val(0);
    onRender(() => { body.style.opacity = bodyA.v; body.style.transform = `translateY(${bodyY.v}px)`; });
    const actWrap = h("div", "", panel);
    const actY = phone ? PH - 24 - 56 : PH - 48 - 104;
    actWrap.style.cssText = `position:absolute;left:${pp}px;top:0;width:${IW}px;height:${PH}px;`;
    const actA = val(1);
    onRender(() => { actWrap.style.opacity = actA.v; });
    sh.stagger(panel, 16);

    function fillBody(m) {
      body.innerHTML = "";
      const lab = h("div", "lm-label", body, SECTIONS[m.sec].label + (m.sec === 2 ? " · Season 1" : ""));
      K.box(lab, 0, phone ? 22 : 48); lab.style.position = "absolute";
      const nm = h("div", phone ? "lm-h2" : "lm-title", body, m.name); nm.style.position = "absolute"; K.box(nm, 0, phone ? 42 : 72);
      const ru = h("div", "lm-body t2", body, m.rule); ru.style.position = "absolute"; K.box(ru, 0, phone ? 82 : 132, phone ? IW : 820);
      if (m.locked) {
        const lk = h("div", "", body); lk.style.cssText = `position:absolute;left:0;top:${phone ? 146 : 222}px;width:${IW}px;display:flex;gap:${phone ? 16 : 24}px;align-items:center;`;
        const badge = h("div", "", lk, UI.icon("lock", phone ? 26 : 32, C.t2, 2));
        badge.style.cssText = `flex:none;width:${phone ? 56 : 72}px;height:${phone ? 56 : 72}px;border-radius:16px;background:#1D1F27;display:flex;align-items:center;justify-content:center;`;
        const tx = h("div", "", lk); tx.style.cssText = "flex:1;";
        h("div", "lm-h3", tx, "Reach level 100 to unlock Ranked.");
        const sub = h("div", "lm-small", tx, `You're level ${LEVEL} · ${100 - LEVEL} levels to go`); sub.style.marginTop = "6px";
        const bar = h("div", "gm-bar", tx, `<i style="width:${LEVEL}%"></i>`); bar.style.marginTop = "14px"; bar.style.width = (phone ? 380 : 600) + "px";
        G.lockText = tx.firstChild;
        return;
      }
      const fy = phone ? 146 : 222, fh = phone ? 40 : 60;
      m.facts.slice(0, phone ? 3 : 4).forEach(([k, v, short], i) => {
        const f = h("div", "gm-fact", body, `<span class="k lm-small" style="width:${phone ? 110 : 180}px">${k}</span><span class="v lm-body">${phone ? short : v}</span>`);
        f.style.top = fy + i * fh + "px"; f.style.height = fh + "px";
        if (i === (phone ? 2 : 3)) f.style.borderBottom = "1px solid rgba(255,255,255,.08)";
      });
      if (!phone && m.steps) {
        const sl = h("div", "lm-label", body, "When you press Play"); sl.style.position = "absolute"; K.box(sl, 0, 512);
        const st = h("div", "gm-steps", body); st.style.top = "548px";
        m.steps.forEach(([a, b], i) => h("div", "gm-step", st, `<span class="n">${i + 1}</span><div><div style="font-weight:700;font-size:18px">${a}</div><div class="lm-small" style="margin-top:2px">${b}</div></div>`));
      }
    }

    function stateSpec() {
      const m = G.sel, s = G.search;
      if (o.off && !m.locked) return { k: "off", mode: m };
      if (m.locked) return { k: "locked", mode: m };
      if (G.refused) return { k: "refused", mode: m, reason: G.refused };
      if (s && s.found) return s.id === m.id ? { k: "found", mode: m } : { k: "busy", mode: m, other: byId[s.id] };
      if (s) return s.id === m.id ? { k: s.failed ? "failed" : "searching", mode: m, clockFn: searchClock } : { k: "switch", mode: m, other: byId[s.id], clockFn: searchClock };
      return { k: "play", mode: m };
    }
    function refresh(fade = true) {
      const spec = stateSpec();
      const key = spec.k + ":" + spec.mode.id + ":" + (G.search ? G.search.id : "") + (G.refused || "");
      if (key === G.key) return;
      G.key = key;
      actWrap.innerHTML = "";
      G.act = actionArea(actWrap, spec, IW, actY);
      if (fade) { actA.set(0); actA.to(1, 120, "outQuad"); }
      const searching = !!G.search && !G.search.found;
      sh.hint.set(pad ? (searching ? HINTS.padSearch : HINTS.pad) : (searching ? HINTS.kbSearch : HINTS.kb), pad);
    }

    // ----- API -----
    G.select = (id, { fade = true } = {}) => {
      const m = byId[id], prev = G.sel;
      if (prev === m) return G;
      if (prev) G.rows[prev.id].card.select(false);
      G.rows[id].card.select(true);
      if (phone && tabs && m.sec !== phoneSec) tabs.set(m.sec);
      G.sel = m; G.refused = null;
      fillBody(m);
      if (fade && prev) {
        const dir = Math.sign(MODES.indexOf(m) - MODES.indexOf(prev)) || 1;
        bodyA.set(0); bodyY.set(12 * dir); bodyA.to(1, 150); bodyY.to(0, 150);
      }
      refresh(fade && !!prev);
      return G;
    };
    G.hover = (id, on = true) => { G.rows[id].card.hover(on); return G; };
    G.row = (id) => () => G.rows[id].card.el;
    G.primaryEl = () => () => G.act && G.act.primary && G.act.primary.el;
    G.cancelEl = () => () => G.act && G.act.cancel && G.act.cancel.el;
    G.play = () => { // Play (or Switch): MatchmakingController:Join(queueId)
      if (G.act && G.act.primary) G.act.primary.press();
      const id = G.sel.id;
      K.after(140, () => { G.search = { id, t0: K.t, found: false }; refresh(); });
      return G;
    };
    G.cancel = () => { // MatchmakingController:Leave()
      if (G.act && G.act.cancel) G.act.cancel.press();
      K.after(120, () => { G.search = null; refresh(); toast.show("Search cancelled", { icon: "close" }); });
      return G;
    };
    G.found = () => { if (G.search) { G.search.found = true; refresh(); } return G; };
    G.denyLocked = () => {
      const el = G.act && G.act.primary ? G.act.primary.el : null;
      if (el) UI.deny(el, G.act.note)();
      return G;
    };
    G.open = () => {
      sh.open(lobby); G.shown = true;
      if (banner) banner.hide();
      return G;
    };
    G.close = () => {
      sh.close(lobby); G.shown = false;
      if (banner && G.search && !G.search.found) K.after(170 + 140, () => banner.land(G.search)); // the banner lands 0.17 s after the menu hides
      return G;
    };
    G.setSearch = (id, secondsAgo = 0, extra = {}) => { G.search = Object.assign({ id, t0: K.t - secondsAgo, found: false }, extra); refresh(false); return G; };
    G.refresh = refresh;
    G.searchClock = searchClock;
    G.select(o.sel || "tdm", { fade: false });
    return G;
  }

  // ---------- stand-in: today's matchmaking banner (unchanged; mode + clock drawn over a masked crop) ----------
  function makeBanner(stage) {
    const el = h("div", "gm-banner", stage); K.box(el, 658, 60, 605, 111);
    el.innerHTML = `<img src="art/banner_standin.png" width="605" height="111" style="display:block">`;
    const mode = h("span", "", el); mode.style.cssText += "left:127px;top:14px;font-size:34px;";
    const tm = h("span", "", el); tm.style.cssText += "left:392px;top:32px;font-size:42px;";
    const tag = h("div", "lm-label", el, "Stand-in: today's banner, unchanged");
    tag.style.cssText = "position:absolute;left:0;top:118px;width:605px;text-align:center;color:#fff;opacity:.8;";
    const a = val(0), s = val(0.92);
    let search = null;
    onRender((t) => {
      el.style.opacity = a.v; el.style.transform = `scale(${s.v})`; el.style.visibility = a.v < 0.001 ? "hidden" : "visible";
      if (search) { mode.textContent = search.label; tm.textContent = clock(t - search.t0); }
    });
    return {
      el,
      land(s0) { search = { label: (byId[s0.id] || {}).short || "", t0: s0.t0 }; a.set(0); s.set(0.92); a.to(1, 180); s.to(1, 220, "outBack"); },
      hide() { a.to(0, 140, "inCubic"); s.to(0.96, 140, "inCubic"); },
    };
  }

  window.GM = { MODES, SECTIONS, build, actionArea };

  // =====================================================================================================
  // Main video: lobby -> Gamemodes -> browse Arcade / Duels -> Ranked locked -> Play TDM -> switch hint ->
  // Cancel -> Play 2v2 -> match found -> the screen closes -> lobby. First / last 0.5 s = the plain lobby.
  // =====================================================================================================
  K.demo("gamemodes_tour", 26.8, (S) => {
    const G = build(S, {});
    S.cursor.show(0.5, 960, 700);
    S.tag(1.15, "Mouse", 23.7);
    S.tap(1.1, G.lobby.hotbar.Gamemodes, () => G.open());
    S.caption(1.3, "Gamemodes: one list, grouped by what the modes are", "Arcade drops you in with bots · Duels are rounds · Ranked is locked", 3.0);
    S.hover(2.35, G.row("ctf"), () => G.hover("ctf"));
    S.tap(2.75, G.row("ctf"), () => { G.select("ctf"); });
    K.at(3.4, () => G.hover("ctf", false));
    S.hover(3.7, G.row("ffa"), () => G.hover("ffa"));
    S.tap(4.0, G.row("ffa"), () => G.select("ffa"));
    K.at(4.6, () => G.hover("ffa", false));
    S.caption(4.5, "Duels: rounds, one life each, vs bots for now", "Every mode: teams, players, rules and map in words", 2.9);
    S.hover(5.0, G.row("1v1"), () => G.hover("1v1"));
    S.tap(5.35, G.row("1v1"), () => G.select("1v1"));
    K.at(5.9, () => G.hover("1v1", false));
    S.hover(6.3, G.row("2v2"), () => G.hover("2v2"));
    S.tap(6.6, G.row("2v2"), () => G.select("2v2"));
    K.at(7.2, () => G.hover("2v2", false));
    S.hover(7.5, G.row("ranked"), () => G.hover("ranked"));
    S.tap(7.85, G.row("ranked"), () => G.select("ranked"));
    K.at(8.4, () => G.hover("ranked", false));
    S.caption(7.95, "Ranked: locked, the condition in words", "Your level and how far to go; no Play button", 2.6);
    S.tap(9.3, G.primaryEl(), () => G.denyLocked());
    S.hover(10.3, G.row("tdm"), () => G.hover("tdm"));
    S.tap(10.65, G.row("tdm"), () => G.select("tdm"));
    K.at(11.2, () => G.hover("tdm", false));
    S.hover(11.55, G.primaryEl(), () => G.act.primary.hover(true));
    S.tap(11.95, G.primaryEl(), () => G.play());
    S.caption(12.15, "Play queues; the screen stays and shows the search", "Clock + Cancel here and on the row; it keeps going if you close the screen", 3.0);
    S.hover(14.25, G.row("2v2"), () => G.hover("2v2"));
    S.tap(14.6, G.row("2v2"), () => G.select("2v2"));
    K.at(15.1, () => G.hover("2v2", false));
    S.caption(15.3, "Another mode while searching says Switch, before you press", "", 2.2);
    S.hover(16.0, G.primaryEl(), () => G.act.primary.hover(true));
    K.at(16.5, () => G.act.primary && G.act.primary.hover(false));
    S.tap(17.0, G.row("tdm"), () => G.select("tdm"));
    S.hover(17.65, G.cancelEl(), () => G.act.cancel.hover(true));
    S.tap(18.0, G.cancelEl(), () => G.cancel());
    S.caption(18.2, "Cancel: back to Play, with a short toast", "", 2.0);
    S.hover(19.4, G.row("2v2"), () => G.hover("2v2"));
    S.tap(19.75, G.row("2v2"), () => G.select("2v2"));
    K.at(20.2, () => G.hover("2v2", false));
    S.hover(20.5, G.primaryEl(), () => G.act.primary.hover(true));
    S.tap(20.9, G.primaryEl(), () => G.play());
    K.at(23.2, () => G.found());
    S.caption(23.3, "Match found: Cancel goes, the screen closes 1.2 s later", "Then today's banner, wipe and teleport screen (unchanged)", 2.6);
    K.at(24.4, () => G.close());
    S.cursor.move(24.6, [960, 760], 500);
    S.cursor.hide(25.6);
  });

  // =====================================================================================================
  // Hand-off: Play 2v2 -> Back while searching -> today's banner takes over with the same clock -> reopen ->
  // the row + panel show that clock (the banner steps aside) -> Switch to 3v3 -> clock restarts -> Back.
  // =====================================================================================================
  K.demo("gamemodes_handoff", 19.6, (S) => {
    const G = build(S, { banner: true });
    S.cursor.show(0.4, 960, 700);
    S.tag(0.9, "Mouse");
    S.tap(1.0, G.lobby.hotbar.Gamemodes, () => G.open());
    S.tap(2.2, G.row("2v2"), () => G.select("2v2"));
    S.hover(2.9, G.primaryEl(), () => G.act.primary.hover(true));
    S.tap(3.3, G.primaryEl(), () => G.play());
    S.caption(3.5, "Play 2v2, then close the screen", "The search keeps running", 2.0);
    S.hover(5.2, () => G.sh.back.el, () => G.sh.back.hover(true));
    S.tap(5.6, () => G.sh.back.el, () => { G.sh.back.press(); G.close(); });
    S.caption(6.0, "Closed: today's banner takes over with the same clock", "Its look, ✖ and dock stay as they are", 3.0);
    S.cursor.move(6.4, [1300, 640], 900);
    S.cursor.move(7.6, [700, 600], 900);
    S.tap(9.4, G.lobby.hotbar.Gamemodes, () => { G.sh.back.hover(false); G.open(); });
    S.caption(9.6, "Reopened: the banner steps aside", "The searched mode is selected; row and panel show the same clock", 2.8);
    S.hover(12.2, G.row("3v3"), () => G.hover("3v3"));
    S.tap(12.6, G.row("3v3"), () => G.select("3v3"));
    K.at(13.1, () => G.hover("3v3", false));
    S.hover(13.5, G.primaryEl(), () => G.act.primary.hover(true));
    S.tap(13.9, G.primaryEl(), () => G.play());
    S.caption(12.8, "Switch to 3v3: one press, the clock restarts", "", 3.0);
    S.hover(16.0, () => G.sh.back.el, () => G.sh.back.hover(true));
    S.tap(16.4, () => G.sh.back.el, () => { G.sh.back.press(); G.close(); });
    S.caption(16.8, "Back on the lobby: the banner reads 3V3", "", 2.4);
    S.cursor.move(16.8, [1250, 700], 700);
    // reopening while searching selects the searched mode
    K.at(9.4, () => G.select("2v2", { fade: false }));
  });

  // =====================================================================================================
  // Gamepad: SPAWN (X) opens Gamemodes -> focus = selection -> D-pad / LB RB -> A plays -> X cancels -> B back
  // =====================================================================================================
  K.demo("gamemodes_gamepad", 12.6, (S) => {
    const G = build(S, { pad: true });
    S.tag(0.5, "Gamepad");
    S.key(0.7, ["X"], "SPAWN", true);
    K.at(0.8, () => G.open());
    S.caption(1.2, "Gamepad: focus is the selection", "First open: Team Deathmatch; after that, the last mode you played", 2.6);
    S.key(2.3, ["↓"], "D-pad", true); K.at(2.3, () => G.select("ffa"));
    S.key(3.1, ["↓"], "D-pad", true); K.at(3.1, () => G.select("1v1"));
    S.key(3.9, ["RB"], "Next section"); K.at(3.9, () => G.select("ranked"));
    S.caption(4.0, "LB / RB jump between sections", "", 2.0);
    S.key(4.9, ["LB"], "Previous section"); K.at(4.9, () => G.select("1v1"));
    S.key(5.7, ["↓"], "D-pad", true); K.at(5.7, () => G.select("2v2"));
    S.key(6.5, ["A"], "Play", true); K.at(6.5, () => G.play());
    S.caption(6.7, "A plays the focused mode · X cancels the search", "", 3.0);
    S.key(9.0, ["X"], "Cancel search", true); K.at(9.0, () => G.cancel());
    S.key(10.6, ["B"], "Back", true); K.at(10.6, () => { G.sh.back.press(); G.close(); });
  });

  // =====================================================================================================
  // Stills
  // =====================================================================================================
  // gamepad focus: searching TDM, focus on 2v2 -> "Switch to 2v2", pad hints with X Cancel
  K.demo("gamemodes_pad", 2, (S) => {
    const G = build(S, { pad: true });
    S.tag(0, "Gamepad");
    K.at(0.05, () => { G.open(); G.setSearch("tdm", 9); G.select("2v2", { fade: false }); });
  });
  // phone: Duels section, 2v2 searching 0:07
  K.demo("gamemodes_phone", 2, (S) => {
    const G = build(S, {});
    K.at(0.05, () => { G.open(); G.select("2v2", { fade: false }); G.setSearch("2v2", 7); });
  });
  K.demo("gamemodes_phone_ranked", 2, (S) => {
    const G = build(S, {});
    K.at(0.05, () => { G.open(); G.select("ranked", { fade: false }); });
  });
  // ranked locked (desktop)
  K.demo("gamemodes_ranked", 2, (S) => {
    const G = build(S, {});
    K.at(0.05, () => { G.open(); G.select("ranked", { fade: false }); });
  });

  // states sheet: the panel's action area in every state
  K.demo("gamemodes_states", 2, (S) => {
    const st = S.stage; st.style.background = "#0E0F13";
    const t = h("div", "lm-title", st, "Gamemodes · the action area in every state"); K.box(t, 64, 40); t.style.position = "absolute";
    const sub = h("div", "lm-small", st, "Bottom of the detail panel (904 × 104 at 1080p). The selected mode's row shows the same clock / Found."); K.box(sub, 64, 98); sub.style.position = "absolute";
    const tdm = byId.tdm, d2 = byId["2v2"];
    const cells = [
      ["Browse · Play", { k: "play", mode: tdm }],
      ["Searching this mode", { k: "searching", mode: tdm, clockFn: () => "0:12" }],
      ["Another mode selected while searching", { k: "switch", mode: d2, other: tdm, clockFn: () => "0:12" }],
      ["Match found (no Cancel)", { k: "found", mode: d2 }],
      ["Refused (reason in words)", { k: "refused", mode: tdm, reason: "Wait a moment, then try again." }],
      ["Teleport failed → searching again", { k: "failed", mode: d2, clockFn: () => "0:31" }],
      ["Ranked locked", { k: "locked", mode: byId.ranked }],
      ["Matchmaking off (switch / no controller)", { k: "off", mode: tdm }],
    ];
    cells.forEach(([label, spec], i) => {
      const x = 64 + (i % 2) * 920, y = 150 + Math.floor(i / 2) * 222;
      const cell = h("div", "lm-panel", st); K.box(cell, x, y, 872, 204);
      const l = h("div", "lm-label", cell, label); l.style.position = "absolute"; K.box(l, 32, 24); l.style.color = C.accent;
      const inner = h("div", "", cell); inner.style.cssText = "position:absolute;left:32px;top:0;width:808px;height:204px;";
      actionArea(inner, spec, 808, 72);
    });
  });
})();
