// Plan preview engine (roblox-ui-motion-plan skill; from reference/final_settings/kit + K.FONTS, 2026-11-02): a deterministic clock (fixed 1/120 s steps), tweened values, scripted demos, a
// demo cursor, captions and the window.__gp hooks that kit/record.mjs drives. No CSS transitions anywhere: every
// moving thing is a K.val() read by a render callback, so frame N of a recording is always the same picture.
(() => {
  const K = (window.K = {
    W: 1920, H: 1080, u: 1, zoom: 1, phone: false, captions: true,
    STEP: 1 / 120, t: 0, demos: {}, durations: {}, cur: null,
  });

  // ---------- easing + colour helpers ----------
  K.ease = {
    linear: (x) => x,
    outQuad: (x) => 1 - (1 - x) * (1 - x),
    inQuad: (x) => x * x,
    outCubic: (x) => 1 - Math.pow(1 - x, 3),
    inCubic: (x) => x * x * x,
    inOutCubic: (x) => (x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2),
    outBack: (x) => 1 + 2.2 * Math.pow(x - 1, 3) + 1.2 * Math.pow(x - 1, 2),
  };
  const hex = (c) => { c = c.replace("#", ""); return [0, 2, 4].map((i) => parseInt(c.slice(i, i + 2), 16)); };
  K.mix = (a, b, p) => { const A = hex(a), B = hex(b); return `rgb(${A.map((v, i) => Math.round(v + (B[i] - v) * p)).join(",")})`; };
  K.clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
  K.fmt = (n) => Math.round(n).toLocaleString("en-US");
  K.tok = (name) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();

  // ---------- tweened values ----------
  let active = new Set(), renders = [], lates = [], events = [];
  class Val {
    // x = tweened value, o = offset from a played shape (shake), v = x + o (what renders read)
    constructor(v) { this.x = v; this.o = 0; this.v = v; this.segs = []; this.fx = null; }
    // tween to target over ms. delay 0 replaces any queued tweens; delay > 0 queues after the ones starting earlier
    to(target, ms = 200, ease = "outCubic", delay = 0) {
      const t0 = K.t + delay / 1000;
      this.segs = delay <= 0 ? [] : this.segs.filter((s) => s.t0 < t0);
      this.segs.push({ t0, d: ms / 1000, b: target, e: typeof ease === "function" ? ease : K.ease[ease], a: null });
      active.add(this); return this;
    }
    set(x) { this.x = x; this.v = x + this.o; this.segs = []; if (!this.fx) active.delete(this); return this; }
    get b() { return this.segs.length ? this.segs[this.segs.length - 1].b : this.x; } // where it will rest
    // play a shape fn(p) (p 0..1, returns an offset) for ms, e.g. a shake; the offset ends at 0
    play(fn, ms, delay = 0) { this.fx = { fn, t0: K.t + delay / 1000, d: ms / 1000 }; active.add(this); return this; }
    get() { return this.v; }
    _step(t) {
      while (this.segs.length) {
        const s = this.segs[0];
        if (t < s.t0) break;
        if (s.a === null) s.a = this.x;
        const p = s.d <= 0 ? 1 : Math.min(1, (t - s.t0) / s.d);
        this.x = s.a + (s.b - s.a) * s.e(p);
        const nxt = this.segs[1];
        if (p >= 1 || (nxt && t >= nxt.t0)) { this.segs.shift(); continue; }
        break;
      }
      if (this.fx) {
        const f = this.fx, p = f.d <= 0 ? 1 : (t - f.t0) / f.d;
        if (p >= 1) { this.o = 0; this.fx = null; } else if (p >= 0) this.o = f.fn(p);
      }
      this.v = this.x + this.o;
      if (!this.segs.length && !this.fx) active.delete(this);
    }
  }
  K.val = (v = 0) => new Val(v);
  K.onRender = (fn) => { renders.push(fn); return fn; };
  K.onRenderLate = (fn) => { lates.push(fn); return fn; }; // after every K.onRender (overlays that read the demo's DOM)
  K.at = (t, fn) => { events.push({ t, fn, i: events.length }); };
  K.after = (ms, fn) => K.at(K.t + ms / 1000, fn); // from inside a running event

  // ---------- DOM helpers ----------
  K.h = (tag, cls, parent, html) => {
    const el = document.createElement(tag);
    if (cls) el.className = cls;
    if (html != null) el.innerHTML = html;
    if (parent) parent.appendChild(el);
    return el;
  };
  K.box = (el, x, y, w, h) => { el.style.left = x + "px"; el.style.top = y + "px"; if (w != null) el.style.width = w + "px"; if (h != null) el.style.height = h + "px"; return el; };
  // element centre in canvas px (works under the viewing scale)
  K.centre = (el) => {
    const s = K.stage.getBoundingClientRect(), r = el.getBoundingClientRect(), kx = s.width / K.W, ky = s.height / K.H;
    return [(r.left - s.left + r.width / 2) / kx, (r.top - s.top + r.height / 2) / ky];
  };

  // ---------- demo overlays: cursor, click ring, caption, key pop, tag ----------
  const CURSOR_SVG = `<svg width="34" height="40" viewBox="0 0 34 40"><path d="M3 2 L3 31 L10.5 24.5 L15.5 36 L21 33.6 L16 22.4 L26 22.4 Z" fill="#fff" stroke="#111" stroke-width="2.2" stroke-linejoin="round"/></svg>`;
  const TOUCH_SVG = `<svg width="60" height="60" viewBox="0 0 60 60"><circle cx="30" cy="30" r="24" fill="rgba(255,255,255,.38)" stroke="rgba(255,255,255,.95)" stroke-width="3"/></svg>`;
  function overlays(S) {
    const cur = K.h("div", "", K.stage, CURSOR_SVG); cur.id = "cursor";
    const ring = K.h("div", "", K.stage); ring.id = "clickring";
    const cap = K.h("div", "", K.stage); cap.id = "caption";
    const kp = K.h("div", "", K.stage); kp.id = "keypop";
    const tag = K.h("div", "", K.stage); tag.id = "tag";
    const cx = K.val(K.W / 2), cy = K.val(K.H * 0.62), cvis = K.val(0), press = K.val(0), rp = K.val(1);
    const capA = K.val(0), kpA = K.val(0), tagA = K.val(0);
    let ringAt = [0, 0], follow = null, touch = false;
    K.onRenderLate(() => {
      if (follow) { const [fx, fy] = follow(); cx.set(fx); cy.set(fy); }
      cur.style.transform = touch ? `translate(${cx.v - 30}px, ${cy.v - 30}px) scale(${1 - 0.18 * press.v})` : `translate(${cx.v - 3}px, ${cy.v - 2}px) scale(${1 - 0.12 * press.v})`;
      cur.style.opacity = cvis.v;
      ring.style.left = ringAt[0] + "px"; ring.style.top = ringAt[1] + "px";
      ring.style.opacity = rp.v < 1 ? (1 - rp.v) * 0.9 : 0;
      ring.style.transform = `scale(${0.5 + rp.v * 0.9})`;
      cap.style.opacity = K.captions ? capA.v : 0; cap.style.transform = `translateY(${(1 - capA.v) * 10}px)`;
      kp.style.opacity = kpA.v; tag.style.opacity = tagA.v;
    });
    const resolve = (target) => { if (typeof target === "function") target = target(); return Array.isArray(target) ? target : K.centre(target); };
    S.cursor = {
      show: (t, x, y) => K.at(t, () => { if (x != null) { cx.set(x); cy.set(y); } cvis.to(1, 150); }),
      hide: (t) => K.at(t, () => cvis.to(0, 150)),
      move: (t, target, ms = 450) => K.at(t, () => { const [x, y] = resolve(target); cx.to(x, ms, "inOutCubic"); cy.to(y, ms, "inOutCubic"); }),
      click: (t) => K.at(t, () => { ringAt = [cx.b, cy.b]; press.to(1, 70, "outQuad"); press.to(0, 140, "outQuad", 70); rp.set(0); rp.to(1, 380, "outCubic"); }),
      pos: () => [cx.v, cy.v],
      // stick to a moving point (fn returns stage px) from t until unfollow; the cursor keeps the last spot after
      follow: (t, fn) => K.at(t, () => { follow = fn; }),
      unfollow: (t) => K.at(t, () => { follow = null; }),
      down: (t) => K.at(t, () => press.to(1, 70, "outQuad")),
      up: (t) => K.at(t, () => press.to(0, 140, "outQuad")),
      // touch look: a translucent finger dot instead of the arrow (phones / tablets)
      touch: (on = true) => { touch = on; cur.innerHTML = on ? TOUCH_SVG : CURSOR_SVG; cur.style.width = on ? "60px" : "34px"; cur.style.height = on ? "60px" : "40px"; },
    };
    // move there (arriving at t), click at t, run fn at t
    S.tap = (t, target, fn, moveMs = 450) => {
      S.cursor.move(t - moveMs / 1000 - 0.05, target, moveMs);
      S.cursor.click(t);
      if (fn) K.at(t, fn);
    };
    // hover: move there by t, run fn at t (no click)
    S.hover = (t, target, fn, moveMs = 450) => { S.cursor.move(t - moveMs / 1000, target, moveMs); if (fn) K.at(t, fn); };
    S.caption = (t, title, sub, dur = 3) => {
      K.at(t, () => { cap.innerHTML = title + (sub ? `<small>${sub}</small>` : ""); capA.set(0); capA.to(1, 200); });
      K.at(t + dur, () => capA.to(0, 200));
    };
    // keyboard / gamepad press indicator at the top centre: keys = ["Q"] or ["LB"], pad = true for round glyphs
    S.key = (t, keys, label, pad = false, dur = 0.9) => {
      K.at(t, () => {
        kp.innerHTML = keys.map((k) => `<span class="lm-key${pad ? " pad" : ""}">${k}</span>`).join("") + (label ? `<span>${label}</span>` : "");
        kpA.set(1);
      });
      K.at(t + dur, () => kpA.to(0, 200));
    };
    S.tag = (t, text, dur = 999) => { K.at(t, () => { tag.textContent = text; tagA.to(1, 150); }); K.at(t + dur, () => tagA.to(0, 150)); };
  }

  // ---------- demos ----------
  // K.demo(name, durationSeconds, (S) => { build DOM under S.stage; schedule with K.at(t, fn) / S.tap / S.caption })
  K.demo = (name, dur, build) => { K.demos[name] = { dur, build }; K.durations[name] = dur; };

  function load(name) {
    const d = K.demos[name];
    if (!d) throw new Error("no demo " + name);
    active = new Set(); renders = []; lates = []; events = []; K.t = 0;
    K.stage.innerHTML = "";
    K.stage.style.width = K.W + "px"; K.stage.style.height = K.H + "px";
    document.documentElement.style.setProperty("--u", K.u);
    const S = { stage: K.stage, name };
    overlays(S);
    d.build(S);
    events.sort((a, b) => a.t - b.t || a.i - b.i);
    K.cur = { name, S, ev: 0 };
    fire(0);
    stepAll(0);
  }
  function fire(upto) {
    // events may schedule more events (K.after), so re-sort when the list grows
    let n = events.length;
    while (K.cur.ev < events.length && events[K.cur.ev].t <= upto + 1e-9) {
      const e = events[K.cur.ev++];
      K.t = Math.max(K.t, e.t);
      e.fn();
      if (events.length !== n) {
        const done = events.slice(0, K.cur.ev), rest = events.slice(K.cur.ev).sort((a, b) => a.t - b.t || a.i - b.i);
        events = done.concat(rest); n = events.length;
      }
    }
  }
  function stepAll(t) { for (const v of [...active]) v._step(t); }
  K.run = (t) => {
    if (!K.cur || t < K.t - 1e-9) load(K.cur ? K.cur.name : Object.keys(K.demos)[0]);
    while (K.t < t - 1e-9) {
      const nt = Math.min(t, K.t + K.STEP);
      fire(nt);
      K.t = nt;
      stepAll(nt);
    }
    fire(t);
    stepAll(t);
    for (const r of renders) r(t);
    for (const r of lates) r(t);
  };

  // ---------- recorder hooks (kit/record.mjs) ----------
  window.__gp = {
    durations: K.durations,
    // async: waits for every font face and every <img> the demo built, so the first recorded frame is complete
    async demo(name, captions = true) {
      K.captions = !!captions; load(name); K.run(0);
      await K.settle();
      return K.demos[name].dur;
    },
    run(t) { K.run(t); return true; },
    // phone mode: lay out on a 1097 x 507 canvas (same px sizes as desktop) shown x1.75 = a 19.5:9 phone (844 x 390 pt)
    phone(on = true) { K.phone = !!on; K.W = on ? 1097 : 1920; K.H = on ? 507 : 1080; K.zoom = on ? 1.75 : 1; fit(); return true; },
    list() { return Object.keys(K.demos); },
  };

  // ---------- page boot: fit the stage to the window; ?demo=name plays in real time (loops) ----------
  function fit() {
    let kx = window.innerWidth / K.W, ky = window.innerHeight / K.H, k = Math.min(kx, ky);
    if (!K.phone || Math.abs(kx - ky) > 0.01) kx = ky = k; // phone: absorb the sub-pixel 1097 x 507 vs 1920 x 887 mismatch
    K.stage.style.width = K.W + "px"; K.stage.style.height = K.H + "px";
    K.stage.style.transform = `scale(${kx}, ${ky})`;
    K.stage.style.left = (window.innerWidth - K.W * kx) / 2 + "px";
    K.stage.style.top = (window.innerHeight - K.H * ky) / 2 + "px";
  }
  // every face the previews wait for (Roblox's own font files, copied from RobloxStudio.app/Contents/Resources/content/fonts).
  // A screen that uses another face adds its @font-face in its own CSS and pushes it here before K.boot().
  K.FONTS = ['400 18px "Builder Sans"', '500 18px "Builder Sans"', '700 18px "Builder Sans"', '800 18px "Builder Sans"',
    '20px "FredokaOne"', '20px "LuckiestGuy"', '800 20px "MontserratX"'];
  K.loadFonts = () => Promise.all(K.FONTS.map((f) => document.fonts.load(f).catch(() => null)));
  // wait for fonts + images: preload the 4 Builder Sans weights, then any <img> in the stage that isn't loaded yet
  K.settle = async () => {
    await K.loadFonts();
    await document.fonts.ready;
    const imgs = [...K.stage.querySelectorAll("img")].filter((i) => !i.complete);
    await Promise.all(imgs.map((i) => new Promise((r) => { i.onload = i.onerror = r; setTimeout(r, 4000); })));
    await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
  };
  K.boot = () => {
    K.stage = document.getElementById("stage") || K.h("div", "", document.body);
    K.stage.id = "stage";
    const q = new URLSearchParams(location.search);
    if (q.get("phone")) window.__gp.phone(true);
    fit(); window.addEventListener("resize", fit);
    const name = q.get("demo");
    K.loadFonts().then(() => document.fonts.ready).then(() => {
      const imgs = [...document.images].filter((i) => !i.complete);
      Promise.all(imgs.map((i) => new Promise((r) => { i.onload = i.onerror = r; }))).then(() => { window.isReady = true; });
      if (name) {
        K.captions = q.get("captions") !== "0";
        load(name);
        let t0 = performance.now();
        const loop = () => {
          let t = (performance.now() - t0) / 1000;
          if (t > K.demos[name].dur) { t0 = performance.now(); t = 0; }
          K.run(t);
          requestAnimationFrame(loop);
        };
        requestAnimationFrame(loop);
      } else if (q.get("t") != null) {
        load(q.get("still")); K.run(+q.get("t"));
      }
    });
  };
})();
