// InkShot Minimal components. Each returns plain objects with an `el` and methods that start the contract's motions
// (K1-K10). Build them inside a demo's build function (K.demo) so their render callbacks belong to that demo.
(() => {
  const { h, val, onRender, mix } = K;
  const UI = (window.UI = {});
  const C = {
    s1: "#15161C", s2: "#1D1F27", s3: "#272A35", t1: "#F2F3F5", t2: "#A3A8B5", t3: "#6B7080",
    accent: "#C5F23A", onAccent: "#14160C", coin: "#FFC83D", gem: "#59C8FF", danger: "#FF5A5F",
  };
  UI.C = C;
  UI.RARITY = { Common: "#9AA0AE", Uncommon: "#5BD77E", Rare: "#4EA8FF", Epic: "#C77DFF", Legendary: "#FFB938", Mythic: "#FF5C8A" };

  // ---------- icons (2 px line icons, 24 x 24 grid) ----------
  const P = {
    back: '<path d="M15 5l-7 7 7 7"/>',
    close: '<path d="M6 6l12 12M18 6L6 18"/>',
    lock: '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>',
    star: '<path d="M12 3.5l2.6 5.4 5.9.8-4.3 4.1 1 5.8L12 16.8 6.8 19.6l1-5.8L3.5 9.7l5.9-.8z"/>',
    crate: '<path d="M3.5 8L12 4l8.5 4v8L12 20l-8.5-4z"/><path d="M3.5 8L12 12l8.5-4M12 12v8"/>',
    bolt: '<path d="M13 3L5 13.5h6L10 21l8-10.5h-6z"/>',
    clock: '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',
    users: '<circle cx="9" cy="8.5" r="3.5"/><path d="M2.5 20c.6-3.6 3.2-5.5 6.5-5.5s5.9 1.9 6.5 5.5"/><path d="M16 5.2a3.5 3.5 0 0 1 0 6.6M18 14.8c2 .7 3.2 2.4 3.5 5.2"/>',
    user: '<circle cx="12" cy="8" r="4"/><path d="M4.5 20.5c.8-4 3.7-6 7.5-6s6.7 2 7.5 6"/>',
    play: '<path d="M8 5.5v13l10.5-6.5z"/>',
    eye: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3"/>',
    cart: '<path d="M3 4h2.5l2.2 11h10.6l2-8H6.6"/><circle cx="9.5" cy="19.5" r="1.5"/><circle cx="17" cy="19.5" r="1.5"/>',
    ticket: '<path d="M3.5 7.5h17v3a2 2 0 0 0 0 3v3h-17v-3a2 2 0 0 0 0-3z"/><path d="M14.5 7.5v9" stroke-dasharray="2 2.2"/>',
    gamepad: '<path d="M7 7.5h10a4.5 4.5 0 0 1 4.4 5.4l-.9 4.3a2.4 2.4 0 0 1-4.2 1L14.5 16h-5l-1.8 2.2a2.4 2.4 0 0 1-4.2-1l-.9-4.3A4.5 4.5 0 0 1 7 7.5z"/><path d="M8 10.5v3M6.5 12h3"/><circle cx="15.5" cy="11" r=".6"/><circle cx="17.5" cy="13" r=".6"/>',
    swords: '<path d="M4 4l9.5 9.5M4 4v3.5M4 4h3.5M20 4l-9.5 9.5M20 4v3.5M20 4h-3.5"/><path d="M6.5 15.5l2 2M15.5 17.5l2-2M5 19l3-3M19 19l-3-3"/>',
    flag: '<path d="M5.5 21V4M5.5 4.5h11l-2 4 2 4h-11"/>',
    target: '<circle cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="4.5"/><circle cx="12" cy="12" r="1"/>',
    trophy: '<path d="M8 4h8v5a4 4 0 0 1-8 0z"/><path d="M8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 13v4M8.5 20.5h7M10 17h4"/>',
    sparkle: '<path d="M12 3.5l1.8 5.2 5.2 1.8-5.2 1.8L12 17.5l-1.8-5.2L5 10.5l5.2-1.8z"/><path d="M18.5 16l.7 2 2 .7-2 .7-.7 2-.7-2-2-.7 2-.7z"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
    refresh: '<path d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3M19.5 4.5v4.5H15"/>',
    gift: '<rect x="4" y="9" width="16" height="11" rx="1.5"/><path d="M3 9h18M12 9v11M12 9c-2.5 0-4.5-1-4.5-2.6S9.6 4 12 9c2.4-5 4.5-4.2 4.5-2.6S14.5 9 12 9z"/>',
    gun: '<path d="M3 8.5h15.5l2 2v2H13l-1 2.5H9.5l.5-2.5H7.5L6 19H3l1.5-6.5H3z"/>',
  };
  UI.icon = (name, size = 24, color = "currentColor", stroke = 2) =>
    `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="${color}" stroke-width="${stroke}" stroke-linecap="round" stroke-linejoin="round">${P[name] || ""}</svg>`;
  UI.ICONS = Object.keys(P);
  UI.coinImg = (size = 26) => `<img src="${UI.base}art/coin.png" width="${size}" height="${size}" style="display:block">`;
  UI.gemImg = (size = 26) => `<img src="${UI.base}art/gem.png" width="${size}" height="${size}" style="display:block">`;
  // pages live in screens/<name>/, the kit in kit/: work out the kit's URL from this script's src
  UI.base = (document.currentScript && document.currentScript.src.replace(/ui\.js.*$/, "")) || "../../kit/";

  // ---------- reveal helper: fade + rise (K1) on any element ----------
  UI.reveal = (el, { dy = 16, ms = 220, delay = 0, from = 0 } = {}) => {
    const a = val(from), y = val(from ? 0 : dy);
    const o = { el, a, y, show: (d = delay) => { a.to(1, ms, "outCubic", d); y.to(0, ms, "outCubic", d); return o; },
      hide: (d = 0, ms2 = 140, dy2 = 8) => { a.to(0, ms2, "inCubic", d); y.to(dy2, ms2, "inCubic", d); return o; },
      set: (on) => { a.set(on ? 1 : 0); y.set(on ? 0 : dy); return o; } };
    onRender(() => { el.style.opacity = a.v; el.style.transform = `translateY(${y.v}px)`; el.style.visibility = a.v <= 0.001 ? "hidden" : "visible"; });
    return o;
  };

  // ---------- lobby background: HUD screenshot -> blurred clean lobby + scrim ----------
  UI.lobby = (stage) => {
    const clean = h("img", "lm-bg", stage); clean.src = UI.base + "art/lobby_clean.jpg";
    const hud = h("img", "lm-bg", stage); hud.src = UI.base + "art/lobby_hud.jpg";
    const scrim = h("div", "lm-scrim", stage);
    const p = val(0); // 0 = lobby with HUD, 1 = frame open (HUD gone, blur 12, scrim .78)
    onRender(() => {
      hud.style.opacity = 1 - K.clamp(p.v * 1.6);
      clean.style.filter = `blur(${12 * p.v}px)`;
      clean.style.transform = `scale(${1 + 0.02 * p.v})`;
      scrim.style.opacity = 0.78 * p.v;
    });
    return { p, open: (ms = 180) => p.to(1, ms, "outCubic"), close: (ms = 160) => p.to(0, ms, "inCubic"), set: (x) => p.set(x),
      hud, clean, scrim,
      // the live hotbar's buttons in the lobby_hud.jpg picture (canvas px)
      hotbar: { Loadout: [638, 985], Inventory: [797, 985], Shop: [957, 985], Gamemodes: [1117, 985], Pass: [1278, 985], Spawn: [952, 850] } };
  };

  // ---------- button (K4 hover, K5 press, K6 focus ring) ----------
  UI.button = (parent, { label = "", kind = "secondary", icon = null, iconRight = null, small = false, w = null, x = null, y = null } = {}) => {
    const el = h("div", `lm-btn ${kind}${small ? " small" : ""}`, parent);
    const set = (lbl) => { el.innerHTML = (icon ? UI.icon(icon, small ? 18 : 22) : "") + (lbl != null ? `<span>${lbl}</span>` : "") + (iconRight ? UI.icon(iconRight, small ? 18 : 22) : ""); el.appendChild(ring); };
    const ring = h("div", "lm-ring");
    set(label);
    if (w) el.style.width = w + "px";
    if (x != null) { el.style.position = "absolute"; K.box(el, x, y); }
    const hov = val(0), prs = val(0), foc = val(0), dis = val(kind === "disabled" ? 1 : 0);
    const base = kind === "primary" ? C.accent : kind === "ghost" ? null : C.s2;
    onRender(() => {
      el.style.transform = `translateY(${-2 * hov.v}px) scale(${1 - 0.03 * prs.v})`;
      if (kind === "secondary") el.style.background = mix(C.s2, C.s3, hov.v);
      if (kind === "primary") el.style.filter = `brightness(${1 + 0.06 * hov.v})`;
      if (kind === "ghost") el.style.color = mix(C.t2, C.t1, hov.v);
      ring.style.opacity = foc.v;
    });
    const b = {
      el, hov, prs, foc,
      hover: (on = true) => (hov.to(on ? 1 : 0, 120, "outQuad"), b),
      press: () => { prs.to(1, 80, "outQuad"); prs.to(0, 120, "outQuad", 80); return b; },
      focus: (on = true) => (foc.to(on ? 1 : 0, 120, "outQuad"), b),
      label: (l) => (set(l), b),
      kind: (k) => { el.className = `lm-btn ${k}${small ? " small" : ""}`; kind = k; el.style.background = ""; el.style.filter = ""; el.style.color = ""; return b; },
    };
    return b;
  };

  // ---------- tabs (K3) ----------
  UI.tabs = (parent, labels, { onChange } = {}) => {
    const el = h("div", "lm-tabs", parent);
    const items = labels.map((l) => h("div", "lm-tab", el, l));
    const bar = h("div", "lm-tabbar", el);
    const bx = val(0), bw = val(0), cols = items.map((_, i) => val(i === 0 ? 1 : 0));
    let cur = 0, measured = false;
    const measure = () => { const r = items[cur]; bx.set(r.offsetLeft + 16); bw.set(r.offsetWidth - 32); measured = true; };
    onRender(() => {
      if (!measured) measure();
      bar.style.left = bx.v + "px"; bar.style.width = bw.v + "px";
      items.forEach((it, i) => (it.style.color = mix(C.t2, C.t1, cols[i].v)));
    });
    const t = {
      el, items, get index() { return cur; },
      set(i) {
        if (i === cur) return t; const dir = Math.sign(i - cur); cols[cur].to(0, 150); cols[i].to(1, 150); cur = i;
        if (!measured) measure();
        const r = items[i]; bx.to(r.offsetLeft + 16, 200, "outCubic"); bw.to(r.offsetWidth - 32, 200, "outCubic");
        if (onChange) onChange(i, dir); return t;
      },
    };
    return t;
  };

  // ---------- chips, currency, prices, key hints ----------
  UI.chip = (parent, text, color = null) => h("div", "lm-chip", parent, (color ? `<span class="dot" style="background:${color}"></span>` : "") + text);
  UI.rarityChip = (parent, rarity) => { const c = UI.chip(parent, rarity, UI.RARITY[rarity]); c.style.color = UI.RARITY[rarity]; return c; };
  UI.currency = (parent, { coins = 0, gems = 0 } = {}) => {
    const wrap = h("div", "", parent); wrap.style.display = "flex"; wrap.style.gap = "12px";
    const c = h("div", "lm-cur", wrap, UI.coinImg(26) + `<span class="lm-num">${K.fmt(coins)}</span>`);
    const g = h("div", "lm-cur", wrap, UI.gemImg(26) + `<span class="lm-num">${K.fmt(gems)}</span>`);
    const cv = val(coins), gv = val(gems), cn = c.querySelector("span"), gn = g.querySelector("span");
    onRender(() => { cn.textContent = K.fmt(cv.v); gn.textContent = K.fmt(gv.v); });
    return { el: wrap, coins: cv, gems: gv, coinEl: c, gemEl: g,
      setCoins: (n) => cv.to(n, 400, "outCubic"), setGems: (n) => gv.to(n, 400, "outCubic") }; // K8
  };
  UI.price = (parent, amount, kind = "coin", size = 18) => {
    const el = h("span", "", parent, (kind === "coin" ? UI.coinImg(size + 4) : UI.gemImg(size + 4)) + `<span class="lm-num" style="font-size:${size}px">${typeof amount === "number" ? K.fmt(amount) : amount}</span>`);
    el.style.cssText += "display:inline-flex;align-items:center;gap:6px;";
    return el;
  };
  // hints: [["Esc","Back"], [["Q","E"],"Tabs"], …]; pad mode uses round glyphs
  UI.hints = (parent, list, pad = false) => {
    const el = h("div", "", parent); el.style.display = "flex"; el.style.gap = "24px";
    const draw = (l, isPad) => {
      el.innerHTML = l.map(([k, lab]) => `<span class="lm-hint">${[].concat(k).map((x) => `<span class="lm-key${isPad && x.length <= 2 && !/^[LR]B$/.test(x) ? " pad" : ""}">${x}</span>`).join("")}${lab}</span>`).join("");
    };
    draw(list, pad);
    return { el, set: draw };
  };

  // ---------- shell: Back + title (+ tabs) + currency + footer hints (K1 open / K2 close) ----------
  UI.shell = (stage, { title, tabs = null, coins = 133711, gems = 0, hints = [["Backspace", "Back"]], onTab = null, titleIcon = null } = {}) => {
    const root = h("div", "lm-shell", stage);
    const top = h("div", "lm-top", root);
    const back = UI.button(top, { label: "Back", icon: "back", kind: "secondary" });
    back.el.classList.add("lm-back");
    const tt = h("div", "lm-title", top, (titleIcon ? "" : "") + title);
    let tb = null;
    if (tabs) { const tw = h("div", "", top); tw.style.marginLeft = "24px"; tb = UI.tabs(tw, tabs, { onChange: onTab }); }
    h("div", "spacer", top);
    const cur = UI.currency(top, { coins, gems });
    const div = h("div", "lm-divider", root);
    const content = h("div", "lm-content", root);
    const foot = h("div", "lm-foot", root);
    const hint = UI.hints(foot, hints);
    const top_r = UI.reveal(top, { dy: -8 }), div_r = UI.reveal(div, { dy: 0 }), foot_r = UI.reveal(foot, { dy: 8 });
    const stag = []; // content groups revealed with a 30 ms stagger
    if (K.phone) { // phone: 57 px safe sides, a 72 px top bar, no key hints (touch), smaller title
      [top, content, div].forEach((e) => { e.style.left = "57px"; e.style.right = "57px"; });
      top.style.height = "72px"; top.style.gap = "16px"; div.style.top = "72px";
      content.style.top = "84px"; content.style.height = K.H - 84 - 12 + "px";
      tt.style.fontSize = "28px"; foot.style.display = "none";
    }
    const s = {
      root, top, content, foot, back, title: tt, tabs: tb, cur, hint,
      // content box in canvas px (desktop 64,136,1792,832; phone 57,84,983,411)
      box: K.phone ? { x: 57, y: 84, w: K.W - 114, h: K.H - 96 } : { x: 64, y: 136, w: 1792, h: 832 },
      // mark content children for the open stagger (in order); returns the reveal handle
      stagger(el, dy = 16) { const r = UI.reveal(el, { dy }); stag.push(r); return r; },
      open(lobby) {
        if (lobby) lobby.open();
        top_r.show(40); div_r.show(60); foot_r.show(120);
        stag.forEach((r, i) => r.show(60 + 30 * Math.min(i, 5)));
        return s;
      },
      close(lobby) {
        top_r.hide(); div_r.hide(); foot_r.hide(); stag.forEach((r) => r.hide());
        if (lobby) K.after(60, () => lobby.close());
        return s;
      },
      set(on) { [top_r, div_r, foot_r, ...stag].forEach((r) => r.set(on)); return s; },
    };
    s.set(false);
    return s;
  };

  // ---------- card with an optional rarity edge (K4 hover, K6 select) ----------
  UI.card = (parent, { x, y, w, h: hh, rarity = null, edge = true } = {}) => {
    const el = h("div", "lm-card", parent); K.box(el, x, y, w, hh);
    if (rarity && edge) { const e = h("div", "edge", el); e.style.background = UI.RARITY[rarity] || rarity; }
    const ring = h("div", "lm-ring", el); ring.style.inset = "0"; ring.style.borderRadius = "12px";
    const hov = val(0), sel = val(0), prs = val(0);
    onRender(() => {
      el.style.background = mix(mix8(hov.v), C.s3, sel.v);
      ring.style.opacity = sel.v;
      el.style.transform = `scale(${1 - 0.015 * prs.v})`;
    });
    function mix8(p) { const a = [21, 22, 28], b = [29, 31, 39]; return "#" + a.map((v, i) => Math.round(v + (b[i] - v) * p).toString(16).padStart(2, "0")).join(""); }
    const c = {
      el, hov, sel,
      hover: (on = true) => (hov.to(on ? 1 : 0, 120, "outQuad"), c),
      select: (on = true) => (sel.to(on ? 1 : 0, 120, "outQuad"), c),
      press: () => { prs.to(1, 80, "outQuad"); prs.to(0, 120, "outQuad", 80); return c; },
    };
    return c;
  };

  // ---------- toast (K7) ----------
  UI.toast = (stage, { bottom = 112 } = {}) => {
    const el = h("div", "lm-toast", stage); el.style.bottom = bottom + "px";
    const a = val(0), y = val(24);
    onRender(() => { el.style.opacity = a.v; el.style.transform = `translate(-50%, ${y.v}px)`; el.style.visibility = a.v < 0.001 ? "hidden" : "visible"; });
    return {
      el,
      show(text, { kind = "ok", icon = null, hold = 2400 } = {}) {
        const ic = icon || (kind === "error" ? "info" : "check");
        const col = kind === "error" ? C.danger : C.accent;
        el.innerHTML = UI.icon(ic, 22, col, 2.4) + `<span>${text}</span>`;
        a.set(0); y.set(24); a.to(1, 200); y.to(0, 200);
        a.to(0, 200, "inCubic", 200 + hold); y.to(8, 200, "inCubic", 200 + hold);
      },
    };
  };

  // ---------- deny (K9): shake an element's x, optionally flash a text red ----------
  UI.deny = (el, textEl = null) => {
    const x = val(0);
    onRender(() => { el.style.translate = `${x.v}px 0`; });
    return () => {
      x.play((p) => 6 * Math.sin(p * Math.PI * 6) * (1 - p), 240);
      if (textEl) { const c0 = textEl.style.color; textEl.style.color = C.danger; K.after(1200, () => (textEl.style.color = c0)); }
    };
  };

  // ---------- popover / dialog (K10) ----------
  // modal: true adds a dim layer behind it (pass the stage as parent so it covers the screen)
  UI.popover = (parent, { x, y, w, h: hh, modal = true } = {}) => {
    const dim = modal ? h("div", "abs", parent) : null;
    if (dim) { dim.style.cssText = `position:absolute;left:0;top:0;width:${K.W}px;height:${K.H}px;background:rgba(11,12,16,.55);`; }
    const el = h("div", "lm-pop", parent); K.box(el, x, y, w, hh);
    const a = val(0), s = val(0.98);
    onRender(() => { el.style.opacity = a.v; el.style.transform = `scale(${s.v})`; el.style.visibility = a.v < 0.001 ? "hidden" : "visible";
      if (dim) { dim.style.opacity = a.v; dim.style.visibility = el.style.visibility; } });
    return { el, open: () => (a.to(1, 160), s.to(1, 160)), close: () => (a.to(0, 120, "inCubic"), s.to(0.98, 120, "inCubic")), set: (on) => (a.set(on ? 1 : 0), s.set(on ? 1 : 0.98)) };
  };

  // ---------- coming soon block ----------
  UI.comingSoon = (parent, { icon = "sparkle", title = "Coming soon", line = "", bullets = [], x = 0, y = 0, w = 720 } = {}) => {
    const el = h("div", "lm-soon", parent); K.box(el, x, y, w);
    const badge = h("div", "badge", el, UI.icon(icon, 44, C.t1, 1.8));
    const lab = h("div", "lm-label", el, "Coming soon"); lab.style.marginTop = "28px"; lab.style.color = C.accent;
    const tt = h("div", "lm-title", el, title); tt.style.marginTop = "10px";
    const ln = h("div", "lm-body t2", el, line); ln.style.marginTop = "12px"; ln.style.maxWidth = "560px";
    let list = null;
    if (bullets.length) {
      list = h("div", "", el); list.style.cssText = "margin-top:32px;display:flex;flex-direction:column;gap:12px;align-items:stretch;width:460px;";
      bullets.forEach(([ic, txt]) => h("div", "", list, `${UI.icon(ic, 22, C.t2)}<span>${txt}</span>`).style.cssText =
        "display:flex;align-items:center;gap:14px;height:56px;padding:0 18px;border-radius:12px;background:#15161C;border:1px solid rgba(255,255,255,.08);color:#A3A8B5;font-weight:500;font-size:18px;text-align:left;");
    }
    return { el, badge, label: lab, title: tt, line: ln, list };
  };

  // ---------- spinner (the one allowed loop) ----------
  UI.spinner = (parent, size = 22, color = C.t2) => {
    const el = h("span", "", parent, `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="${color}" stroke-width="2.6" stroke-linecap="round"><path d="M12 3a9 9 0 1 1-9 9" /></svg>`);
    el.style.display = "inline-flex";
    onRender((t) => { el.firstChild.style.transform = `rotate(${(t * 360) % 360}deg)`; });
    return el;
  };
})();
