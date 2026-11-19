// Inventory (lm-inventory): the minimal two-pane Inventory on the kit. Left: the tab's items (owned only, 3 columns);
// right: the selected item's panel (odds by rarity + Open ×1 / ×5 / ×N for crates; what it does, status and Use for
// consumables). Demos: inventory_tour (main video, ends on the Open ×5 press = lm-crates' first frame),
// inventory_pad, inventory_states, plus still-only demos (hand-off PNGs, phone, empty).
(() => {
  const { h, val, onRender } = K;
  const C = UI.C, RC = UI.RARITY;
  const TIERS = ["Legendary", "Epic", "Rare", "Uncommon", "Common"]; // best first
  const GUN = { InkAK: "Ink AK", InkBurstRifle: "Ink Burst Rifle", InkShotgun: "Ink Shotgun", InkSniper: "Ink Sniper", InkPistol: "Ink Pistol", InkRPG: "Ink RPG" };

  // ---------------------------------------------------------------- data (live CrateConfig / ConsumableConfig)
  const crate = (name, value, odds, art, skins) => ({
    kind: "Crate", name, short: name === "Koi Crate" ? name : name.replace(" Crate", ""), value, art, odds: { Common: odds[0], Uncommon: odds[1], Rare: odds[2], Epic: odds[3], Legendary: odds[4] },
    skins: skins.map(([gun, n, tier]) => ({ gun, name: n, tier })),
  });
  const CRATES = {
    KoiCrate: crate("Koi Crate", 5000, [35, 30, 18, 11, 6], "crate_KoiCrate.webp", [
      ["InkPistol", "River Stone", "Common"], ["InkShotgun", "Bamboo", "Common"], ["InkAK", "Rice Paper", "Common"], ["InkRPG", "Ink Wash", "Common"],
      ["InkBurstRifle", "Cherry Blossom", "Uncommon"], ["InkSniper", "Tide", "Uncommon"], ["InkPistol", "Paper Lantern", "Uncommon"],
      ["InkAK", "Tide Pool", "Rare"], ["InkShotgun", "Lotus", "Rare"], ["InkSniper", "Golden Carp", "Epic"],
      ["InkAK", "Koi Pond", "Legendary"], ["InkBurstRifle", "Dragon Gate", "Legendary"]]),
    CosmicVault: crate("Cosmic Vault Crate", 6000, [35, 30, 18, 11, 6], "crate_CosmicVault.webp", [
      ["InkPistol", "Moon Dust", "Common"], ["InkShotgun", "Night Sky", "Common"], ["InkAK", "Comet Grey", "Common"], ["InkRPG", "Satellite", "Common"],
      ["InkBurstRifle", "Starfield", "Uncommon"], ["InkSniper", "Orbit Rings", "Uncommon"], ["InkPistol", "Aurora", "Uncommon"],
      ["InkAK", "Meteorite", "Rare"], ["InkShotgun", "Gilded Comet", "Rare"], ["InkPistol", "Supernova", "Epic"],
      ["InkSniper", "Nebula", "Legendary"], ["InkAK", "Event Horizon", "Legendary"]]),
    NeonArcade: crate("Neon Arcade Crate", 3000, [45, 28, 15, 8, 4], "crate_NeonArcade.webp", [
      ["InkPistol", "Cabinet Black", "Common"], ["InkAK", "Button Blue", "Common"], ["InkShotgun", "Joystick Red", "Common"], ["InkSniper", "Token Gold", "Common"],
      ["InkBurstRifle", "Scanline", "Uncommon"], ["InkAK", "Pixel Camo", "Uncommon"], ["InkRPG", "Grid Runner", "Uncommon"],
      ["InkShotgun", "Neon Tube", "Rare"], ["InkPistol", "Holo Chip", "Rare"], ["InkSniper", "Synthwave", "Epic"],
      ["InkAK", "Hi-Score", "Legendary"], ["InkBurstRifle", "Overclock", "Legendary"]]),
    StreetPaint: crate("Street Paint Crate", 1500, [52, 27, 13, 6, 2], "crate_StreetPaint.webp", [
      ["InkPistol", "Primer Grey", "Common"], ["InkShotgun", "Traffic Cone", "Common"], ["InkBurstRifle", "Brick Red", "Common"], ["InkAK", "Chalk", "Common"],
      ["InkAK", "Drip Stripes", "Uncommon"], ["InkSniper", "Checker Tag", "Uncommon"], ["InkPistol", "Stencil", "Uncommon"],
      ["InkShotgun", "Bubble Letters", "Rare"], ["InkRPG", "Hazard Tape", "Rare"], ["InkBurstRifle", "Throw-Up", "Epic"],
      ["InkAK", "Wildstyle", "Legendary"], ["InkSniper", "Masterpiece", "Legendary"]]),
  };
  const CONS = {
    XpBoost: { kind: "Boost", boost: "Xp", name: "2× XP Boost", art: "XpBoost.png", meta: "Boost · 30 min", effect: "2× XP from every match",
      desc: "Double XP from every match you play for 30 minutes. Using another adds 30 more minutes." },
    CoinBoost: { kind: "Boost", boost: "Coins", name: "2× Coin Boost", art: "CoinBoost.png", meta: "Boost · 30 min", effect: "2× coins from every match",
      desc: "Double coins from every match (and every splat bonus) for 30 minutes." },
    QuestReroll: { kind: "QuestReroll", name: "Quest Reroll", art: "QuestReroll.png", meta: "Quest item",
      desc: "Swap one of this week's quests for a brand new one. Your progress on that quest resets." },
  };
  const ORDER = [["KoiCrate", "CosmicVault", "NeonArcade", "StreetPaint"], ["XpBoost", "CoinBoost", "QuestReroll"]]; // NEW first, then value
  const QUESTS = [["Splat 25 opponents", "25 / 25", true], ["Win 3 TDM matches", "1 / 3", false], ["Ink 5,000 points of turf", "2,140 / 5,000", false]];
  const itemOf = (id) => CRATES[id] || CONS[id];
  // the user's rule (10-14): ×1, ×5, ×10; under 10 owned the last button is your max; ×5 only while it isn't your max
  function useCounts(id, have) {
    if (have < 1) return [];
    if (!CRATES[id]) return [1];
    const max = Math.min(have, 10), list = [1];
    if (have >= 5 && max !== 5) list.push(5);
    if (max > 1) list.push(max);
    return list;
  }
  const pct = (p) => `${Math.round(p * 100) / 100}%`;
  const clock = (s) => { s = Math.max(0, Math.ceil(s - 1e-6)); const m = Math.floor(s / 60); return `${m}:${String(s % 60).padStart(2, "0")}`; };
  const css = (el, s) => { el.style.cssText += s; return el; };
  const abs = (el, x, y, w, hh) => { el.style.position = "absolute"; return K.box(el, x, y, w, hh); };
  const img = (parent, src, x, y, w, hh) => { const i = abs(h("img", "", parent), x, y, w, hh); i.src = "art/" + src; i.style.objectFit = "contain"; return i; };
  const fade = (el, a0 = 1, x0 = 0) => { const a = val(a0), x = val(x0); onRender(() => { el.style.opacity = a.v; el.style.transform = `translateX(${x.v}px)`; el.style.visibility = a.v < 0.001 ? "hidden" : "visible"; }); return { a, x }; };

  // ---------------------------------------------------------------- layout (desktop 1920 × 1080; phone 1097 × 507)
  const LD = {
    grid: { w: 1112, cols: 3, cw: 360, ch: 328, g: 16 },
    card: { pic: [24, 24, 312, 200], nw: [16, 16], name: 244, meta: 280, pad: 24, nameCls: "lm-h3", metaPx: 15 },
    panel: { x: 1144, w: 648, h: 832, pad: 24 },
    p: { pic: [24, 24, 600, 220], name: 260, meta: 300, div: 336, label: 356, rows: 392, rh: 44, fine: 628, where: 716, btn: 752,
      desc: 388, status: 476, stack: 576, list: [24, 144, 600, 556], listTitle: 72, quests: 152 },
  };
  const LP = {
    grid: { w: 524, cols: 2, cw: 256, ch: 196, g: 12 },
    card: { pic: [16, 12, 224, 104], nw: [10, 10], name: 124, meta: 158, pad: 16, nameCls: "lm-h3", metaPx: 18 },
    panel: { x: 540, w: 443, h: 411, pad: 20 },
    p: { pic: null, name: 16, meta: 54, div: 88, label: 102, rows: 136, rh: 34, fine: null, where: null, btn: 335,
      desc: 132, status: 222, stack: null, list: [20, 92, 403, 228], listTitle: 52, quests: 132 },
  };

  // ---------------------------------------------------------------- the screen
  function inventory(S, o = {}) {
    const L = K.phone ? LP : LD, pad = L.panel.pad, IW = L.panel.w - 2 * pad;
    const st = {
      crates: { KoiCrate: 7, CosmicVault: 1, NeonArcade: 3, StreetPaint: 12 },
      cons: { XpBoost: 3, CoinBoost: 2, QuestReroll: 1 },
      fresh: { KoiCrate: true, XpBoost: true }, // NEW (cleared once the item has been shown and left)
      owned: { "KoiCrate:Bamboo": true, "KoiCrate:Rice Paper": true, "StreetPaint:Chalk": true, "StreetPaint:Primer Grey": true, "NeonArcade:Button Blue": true },
      coins: 133711, sel: ["KoiCrate", "XpBoost"], tab: 0, pad: false,
      ...(o.state || {}),
    };
    const countOf = (id) => (CRATES[id] ? st.crates[id] : st.cons[id]) || 0;
    const cnt = {}; Object.keys({ ...CRATES, ...CONS }).forEach((id) => (cnt[id] = val(countOf(id))));
    const boost = { Xp: null, Coins: null }; // { left0, t0 }
    const left = (b) => (boost[b] ? Math.max(0, boost[b].left0 - (K.t - boost[b].t0)) : 0);
    const visible = (tab) => ORDER[tab].filter((id) => countOf(id) > 0);
    const total = (tab) => ORDER[tab].reduce((n, id) => n + countOf(id), 0);
    const anyNew = (tab) => ORDER[tab].some((id) => st.fresh[id] && countOf(id) > 0);
    const tabHtml = (tab) => `${tab ? "Consumables" : "Crates"}<span class="lm-num" style="margin-left:8px;color:${C.t3}">${total(tab)}</span>` +
      (anyNew(tab) ? `<span style="display:inline-block;width:8px;height:8px;border-radius:50%;background:${C.accent};margin-left:8px"></span>` : "");

    const lobby = UI.lobby(S.stage);
    const hintsKb = [["Backspace", "Back"], [["Q", "E"], "Tabs"], ["Enter", "Select"]];
    const hintsPad = [["B", "Back"], [["LB", "RB"], "Tabs"], ["X", "All skins"], ["A", "Select"]];
    const sh = UI.shell(S.stage, { title: "Inventory", tabs: [tabHtml(0), tabHtml(1)], coins: st.coins, hints: st.pad ? hintsPad : hintsKb, onTab: (i, dir) => switchTab(i, dir) });
    if (st.pad) sh.hint.set(hintsPad, true);
    const refreshTabs = () => sh.tabs.items.forEach((it, i) => (it.innerHTML = tabHtml(i)));
    const toast = UI.toast(S.stage);

    // ---- grid layers (one per tab) ----
    const layers = [0, 1].map((tab) => {
      const el = abs(h("div", "", sh.content), 0, 0, L.grid.w, L.panel.h);
      const f = fade(el, tab === st.tab ? 1 : 0);
      const cards = {};
      visible(tab).forEach((id, i) => {
        const it = itemOf(id), c = L.card, col = i % L.grid.cols, row = Math.floor(i / L.grid.cols);
        const wrap = abs(h("div", "", el), col * (L.grid.cw + L.grid.g), row * (L.grid.ch + L.grid.g), 0, 0);
        const card = UI.card(wrap, { x: 0, y: 0, w: L.grid.cw, h: L.grid.ch });
        img(card.el, it.art, ...c.pic);
        const nm = abs(h("div", c.nameCls, card.el, it.short || it.name), c.pad, c.name, L.grid.cw - 2 * c.pad - 60);
        css(nm, "white-space:nowrap;overflow:hidden;text-overflow:ellipsis;");
        const num = abs(h("div", "lm-num", card.el), 0, c.name, null); css(num, `right:${c.pad}px;left:auto;font-size:22px;`);
        const meta = abs(h("div", "lm-small", card.el), c.pad, c.meta, L.grid.cw - 2 * c.pad); meta.style.fontSize = c.metaPx + "px";
        const nw = h("div", "lm-chip", card.el, "New"); abs(nw, c.nw[0], c.nw[1]); css(nw, `background:${C.accent};color:${C.onAccent};`);
        const nwA = val(st.fresh[id] ? 1 : 0);
        onRender(() => {
          num.textContent = "×" + Math.round(cnt[id].v);
          nw.style.opacity = nwA.v;
          if (it.kind === "Boost" && left(it.boost) > 0) { meta.textContent = "Active · " + clock(left(it.boost)); meta.style.color = C.accent; }
          else { meta.textContent = CRATES[id] ? `${it.skins.length} skins` : it.meta; meta.style.color = ""; }
        });
        cards[id] = { wrap, card, nwA, gone: fade(wrap) };
        if (tab === st.tab) sh.stagger(wrap);
      });
      // empty state: one line + one action
      let empty = null;
      if (!visible(tab).length) {
        empty = abs(h("div", "", el), 0, K.phone ? 120 : 300, K.phone ? 983 : 1792);
        css(empty, "display:flex;flex-direction:column;align-items:center;gap:24px;text-align:center;");
        h("div", "lm-body t2", empty, tab ? "No consumables yet. Weekly quests pay one each." : "No crates yet. They'll be sold in the Shop when it opens.");
        const other = visible(1 - tab).length;
        const act = UI.button(empty, { label: other ? `See ${tab ? "crates" : "consumables"} (${total(1 - tab)})` : "Back to lobby", kind: "secondary", iconRight: other ? "arrow" : null });
        if (tab === st.tab) sh.stagger(empty);
        empty.act = act;
      }
      return { el, f, cards, empty };
    });

    // ---- detail panel ----
    const panel = h("div", "lm-panel", sh.content); K.box(panel, L.panel.x, 0, L.panel.w, L.panel.h);
    const P = { panel, btns: [], main: null, list: null, picker: null, listOpen: false, pickOpen: false, id: null, busy: false };
    const body = abs(h("div", "", panel), 0, 0, L.panel.w, L.panel.h);
    const bodyF = fade(body);

    function fill(id) {
      body.innerHTML = ""; P.id = id; P.btns = []; P.listOpen = false; P.pickOpen = false; P.link = P.listBack = P.scroll = P.status = null;
      const it = itemOf(id), p = L.p, isCrate = !!CRATES[id];
      const main = abs(h("div", "", body), 0, 0, L.panel.w, L.panel.h); P.main = fade(main);
      // picture, name, count, meta
      if (p.pic) img(main, it.art, ...p.pic);
      const nm = abs(h("div", "lm-h2", main, it.name), pad, p.name, IW - 80);
      const num = abs(h("div", "lm-num", main), 0, p.name, null); css(num, `right:${pad}px;left:auto;font-size:28px;`);
      onRender(() => (num.textContent = "×" + Math.round(cnt[id].v)));
      const meta = abs(h("div", "lm-small", main), pad, p.meta, IW);
      meta.textContent = isCrate ? (K.phone ? `12 skins · duplicates pay ${K.fmt(it.value / 2)}` : `${it.skins.length} skins · duplicates pay ${K.fmt(it.value / 2)} coins`) : it.kind === "Boost" ? "Boost · works in every mode" : "Quest item";
      if (K.phone) meta.style.fontSize = "18px";
      abs(h("div", "", main), pad, p.div, IW, 1).style.background = "rgba(255,255,255,.08)";
      const lab = abs(h("div", "lm-label", main, isCrate ? "Your odds" : "What it does"), pad, p.label);
      if (K.phone) lab.style.fontSize = "18px";
      // bottom: where it opens + the buttons (stay while the odds list is open)
      const foot = abs(h("div", "", body), 0, 0, L.panel.w, L.panel.h); P.foot = fade(foot);
      if (p.where != null) {
        const wh = abs(h("div", "lm-small", foot), pad, p.where, IW); css(wh, "text-align:center;display:flex;justify-content:center;align-items:center;gap:8px;");
        P.whereText = isCrate ? "Opens on the lobby plate — everyone nearby sees it" : it.kind === "Boost" ? "The timer runs in real time, even while you're offline" : "Pick which quest to swap — finished quests can't be rerolled";
        P.where = wh; wh.innerHTML = (isCrate ? UI.icon("crate", 18, C.t2) : UI.icon(it.kind === "Boost" ? "clock" : "refresh", 18, C.t2)) + `<span>${P.whereText}</span>`;
      }
      const counts = useCounts(id, countOf(id));
      const n = counts.length, gap = K.phone ? 10 : 12, bw = (IW - gap * (n - 1)) / n;
      counts.forEach((c, i) => {
        const label = isCrate ? `Open ×${c}` : it.kind === "Boost" ? (left(it.boost) > 0 ? "Add 30 min" : "Use") : "Choose a quest";
        const b = UI.button(foot, { label, kind: P.busy ? "disabled" : "primary", w: bw, x: pad + i * (bw + gap), y: p.btn });
        b.count = c; P.btns.push(b);
      });
      if (isCrate) {
        // odds by rarity (always visible)
        const lk = UI.button(main, { label: K.phone ? "All skins" : `See all ${it.skins.length} skins`, kind: "ghost", small: true, iconRight: "arrow" });
        css(lk.el, `position:absolute;right:${pad - 12}px;top:${p.label - 10}px;`); P.link = lk;
        TIERS.forEach((t, i) => {
          const row = abs(h("div", "", main), pad, p.rows + i * p.rh, IW, p.rh); css(row, "display:flex;align-items:center;gap:12px;");
          const k = it.skins.filter((s) => s.tier === t).length;
          row.innerHTML = `<span style="width:8px;height:8px;border-radius:50%;background:${RC[t]};flex:none"></span>` +
            `<span class="lm-body" style="width:${K.phone ? 150 : 150}px">${t}</span>` +
            (K.phone ? "" : `<span class="lm-small">${k} skin${k > 1 ? "s" : ""}</span>`) +
            `<span style="flex:1"></span><span class="lm-num" style="font-size:18px">${pct(it.odds[t])}</span>`;
        });
        if (p.fine != null) abs(h("div", "lm-small t3", main, "Each crate rolls a rarity first, then one skin of that rarity at even odds. Odds are the same for everyone."), pad, p.fine, IW);
        // every skin (the "See all" view)
        const list = abs(h("div", "", body), 0, 0, L.panel.w, L.panel.h); P.list = fade(list, 0);
        const lb = UI.button(list, { label: "Odds", kind: "ghost", small: true, icon: "back" }); css(lb.el, `position:absolute;left:${pad - 12}px;top:${K.phone ? 12 : 20}px;`); P.listBack = lb;
        if (!K.phone) {
          abs(h("div", "lm-h3", list, `${it.name} · every skin`), pad, p.listTitle);
          abs(h("div", "lm-small", list, "The chance of each skin, per crate"), pad, p.listTitle + 32);
        }
        const [lx, ly, lw, lh] = p.list;
        const box = abs(h("div", "", list), lx, ly, lw, lh); box.style.overflow = "hidden";
        const inner = abs(h("div", "", box), 0, 0, lw - 12);
        const RH = 56;
        const skins = TIERS.flatMap((t) => it.skins.filter((s) => s.tier === t));
        skins.forEach((s, i) => {
          const r = abs(h("div", "", inner), 0, i * RH, lw - 12, RH);
          css(r, "display:flex;align-items:center;gap:14px;" + (i ? "border-top:1px solid rgba(255,255,255,.08);" : ""));
          const per = it.odds[s.tier] / it.skins.filter((x) => x.tier === s.tier).length;
          const own = st.owned[id + ":" + s.name];
          r.innerHTML = `<span style="width:3px;height:36px;border-radius:2px;background:${RC[s.tier]};flex:none"></span>` +
            `<img src="art/skins/${s.gun}_${s.name.replace(/[^A-Za-z]/g, "")}.webp" style="width:80px;height:44px;object-fit:contain;flex:none">` +
            `<span style="flex:1;min-width:0"><div class="lm-body" style="line-height:1.15;white-space:nowrap">${s.name}</div>` +
            `<div class="lm-small" style="white-space:nowrap">${GUN[s.gun]} · <span style="color:${RC[s.tier]}">${s.tier}</span></div></span>` +
            (own ? `<span class="lm-chip">Owned</span>` : "") +
            `<span class="lm-num" style="font-size:18px;width:64px;text-align:right">${pct(per)}</span>`;
        });
        const fp = abs(h("div", "lm-small t3", inner, `Duplicates pay ${K.fmt(it.value / 2)} coins. A crate rolls a rarity first, then one skin of that rarity at even odds.`), 0, skins.length * RH + 12, lw - 24);
        const fullH = skins.length * RH + 76;
        const sc = val(0), thumbH = lh * lh / fullH;
        const bar = abs(h("div", "", box), lw - 4, 0, 4, thumbH); css(bar, `background:${C.s3};border-radius:2px;`);
        onRender(() => { inner.style.transform = `translateY(${-sc.v}px)`; bar.style.top = (sc.v / (fullH - lh)) * (lh - thumbH) + "px"; });
        P.scroll = { v: sc, max: fullH - lh, box };
      } else if (it.kind === "Boost") {
        abs(h("div", "lm-body t2", main, it.desc), pad, p.desc, IW);
        const sb = abs(h("div", "", main), pad, p.status, IW, K.phone ? 76 : 84); css(sb, `background:${C.s2};border-radius:10px;overflow:hidden;`);
        const sl = abs(h("div", "lm-label", sb), 20, K.phone ? 12 : 16), sline = abs(h("div", "lm-small", sb), 20, K.phone ? 40 : 44);
        const sn = abs(h("div", "lm-num", sb), 0, K.phone ? 18 : 20); css(sn, "right:20px;left:auto;font-size:30px;");
        const bar = abs(h("div", "", sb), 0, (K.phone ? 76 : 84) - 4, 0, 4); bar.style.background = C.accent;
        if (K.phone) { sl.style.fontSize = "18px"; sline.style.fontSize = "18px"; }
        onRender(() => {
          const l = left(it.boost), on = l > 0;
          sl.textContent = on ? "Active" : "Not active"; sl.style.color = on ? C.accent : C.t3;
          sline.textContent = on ? it.effect : "Lasts 30:00 once you use it";
          sn.textContent = on ? clock(l) : "30:00"; sn.style.color = on ? C.t1 : C.t3;
          bar.style.width = on ? (IW * Math.min(1, l / Math.max(1800, boost[it.boost].left0))) + "px" : "0px";
        });
        if (p.stack != null) abs(h("div", "lm-small t3", main, "Using another adds 30 min, up to 10 h."), pad, p.stack, IW);
      } else {
        abs(h("div", "lm-body t2", main, it.desc), pad, p.desc, IW);
        // the quest picker (I6): replaces the body; the button becomes "Reroll" once a quest is picked
        const pk = abs(h("div", "", body), 0, 0, L.panel.w, L.panel.h); P.picker = fade(pk, 0);
        const pb = UI.button(pk, { label: "Cancel", kind: "ghost", small: true, icon: "back" }); css(pb.el, `position:absolute;left:${pad - 12}px;top:${K.phone ? 12 : 20}px;`);
        abs(h("div", "lm-h3", pk, "Reroll which quest?"), pad, p.listTitle);
        abs(h("div", "lm-small", pk, "Pick one. It's swapped for a new quest and its progress resets."), pad, p.listTitle + 32);
        P.quests = QUESTS.map(([q, prog, done], i) => {
          const c = UI.card(pk, { x: pad, y: p.quests + i * 84, w: IW, h: 72 });
          const r = abs(h("div", "", c.el), 20, 0, IW - 40, 72); css(r, "display:flex;align-items:center;gap:14px;");
          r.innerHTML = UI.icon(done ? "check" : "target", 22, done ? C.t3 : C.t2) + `<span class="lm-body" style="flex:1;color:${done ? C.t3 : C.t1}">${q}</span>` +
            `<span class="lm-num t2" style="font-size:16px">${done ? "Done" : prog}</span>`;
          return c;
        });
      }
    }

    // ---- selection, tabs, views ----
    const cardOf = (id) => { for (const l of layers) if (l.cards[id]) return l.cards[id]; return null; };
    function select(id, animate = true) {
      const prev = P.id;
      if (prev === id) return;
      if (prev && cardOf(prev)) {
        cardOf(prev).card.select(false);
        if (st.fresh[prev]) { st.fresh[prev] = false; cardOf(prev).nwA.to(0, 120, "outQuad"); refreshTabs(); }
      }
      if (cardOf(id)) cardOf(id).card.select(true);
      st.sel[CRATES[id] ? 0 : 1] = id;
      if (!animate || !prev) { fill(id); return; }
      bodyF.a.to(0, 60, "inQuad");
      K.after(60, () => { fill(id); bodyF.a.set(0); bodyF.a.to(1, 90, "outCubic"); });
    }
    function switchTab(i, dir) {
      const from = layers[1 - i], to = layers[i];
      from.f.a.to(0, 150, "outCubic"); from.f.x.to(-12 * dir, 150, "outCubic");
      to.f.x.set(12 * dir); to.f.a.set(0); to.f.a.to(1, 150, "outCubic"); to.f.x.to(0, 150, "outCubic");
      st.tab = i;
      const id = visible(i).includes(st.sel[i]) ? st.sel[i] : visible(i)[0];
      if (id) select(id); else { bodyF.a.to(0, 150); }
      panel.style.display = id ? "" : "none";
    }
    function showList(on) {
      if (!P.list || P.listOpen === on) return;
      P.listOpen = on; const d = on ? 1 : -1;
      P.main.a.to(on ? 0 : 1, 150, "outCubic"); P.main.x.to(on ? -12 : 0, 150, "outCubic");
      if (on) { P.list.x.set(12); } P.list.a.to(on ? 1 : 0, 150, "outCubic"); P.list.x.to(on ? 0 : 12 * d * -1, 150, "outCubic");
    }
    function showPicker(on) {
      if (!P.picker || P.pickOpen === on) return;
      P.pickOpen = on;
      P.main.a.to(on ? 0 : 1, 150, "outCubic"); P.main.x.to(on ? -12 : 0, 150, "outCubic");
      if (on) P.picker.x.set(12);
      P.picker.a.to(on ? 1 : 0, 150, "outCubic"); P.picker.x.to(on ? 0 : 12, 150, "outCubic");
      P.btns[0].label(on ? "Reroll" : "Choose a quest").kind(on ? "disabled" : "primary");
    }
    function use(id) {
      const it = CONS[id];
      st.cons[id] -= 1; cnt[id].to(st.cons[id], 400, "outCubic"); refreshTabs();
      if (it.kind === "Boost") {
        const l = left(it.boost); boost[it.boost] = { left0: l + 1800, t0: K.t };
        P.btns[0].label("Add 30 min");
        toast.show(`${it.name} on · ${clock(l + 1800)} left`, { icon: "bolt" });
      }
    }
    function setBusy(on) {
      P.busy = on;
      P.btns.forEach((b) => b.kind(on ? "disabled" : "primary"));
      if (P.where) {
        P.where.style.color = "";
        P.where.innerHTML = on ? `<span style="display:inline-flex"></span><span>Your crates are opening on the plate…</span>` : UI.icon("crate", 18, C.t2) + `<span>${P.whereText}</span>`;
        if (on) P.where.firstChild.appendChild(UI.spinner(h("span"), 18));
      }
    }
    function sending(b, on) {
      if (on) { b._lbl = b.el.querySelector("span").textContent; b.el.querySelector("span").textContent = ""; const sp = UI.spinner(b.el, 22, C.onAccent); sp.classList.add("inv-spin"); P.btns.forEach((x) => x !== b && x.kind("disabled")); }
      else { const sp = b.el.querySelector(".inv-spin"); if (sp) sp.remove(); b.el.querySelector("span").textContent = b._lbl; P.btns.forEach((x) => x.kind("primary")); }
    }
    function refuse(b, text) {
      const shake = UI.deny(b.el);
      shake();
      if (P.where) { P.where.innerHTML = UI.icon("info", 18, C.danger) + `<span>${text}</span>`; P.where.style.color = C.danger; }
    }
    function remove(id) { // used up: the card leaves, the next item is selected
      const c = cardOf(id); c.gone.a.to(0, 150, "outCubic");
      const tab = CRATES[id] ? 0 : 1, next = visible(tab)[0];
      if (next) select(next);
    }

    // open state at build: the selected item of the tab
    const first = visible(st.tab).includes(st.sel[st.tab]) ? st.sel[st.tab] : visible(st.tab)[0];
    if (first) select(first, false); else panel.style.display = "none";
    if (st.tab !== 0) { sh.tabs.set(st.tab); layers[0].f.a.set(0); layers[st.tab].f.a.set(1); layers[st.tab].f.x.set(0); }
    sh.stagger(panel);
    return { lobby, sh, st, P, layers, cnt, toast, select, switchTab, showList, showPicker, use, setBusy, sending, refuse, remove, cardOf,
      card: (id) => () => cardOf(id).card.el, btn: (i) => () => P.btns[i].el, open: () => sh.open(lobby), close: () => sh.close(lobby), countOf };
  }

  // ---------------------------------------------------------------- main video: lobby → Inventory → … → Open ×5 pressed
  const END = 629 / 30; // the last frame of a 21 s, 30 fps recording
  const CLICK = END - 0.08; // the last frame = the bottom of the K5 press (80 ms)
  K.demo("inventory_tour", 21, (S) => {
    const v = inventory(S);
    S.cursor.show(0.15, 960, 700);
    S.tag(0.6, "Mouse");
    S.tap(1.0, v.lobby.hotbar.Inventory, () => v.open());
    S.caption(1.3, "Inventory", "Opens on Crates with the first crate already selected: its odds and buttons are on the right", 2.8);
    S.hover(2.7, v.card("StreetPaint"), () => v.cardOf("StreetPaint").card.hover(true));
    S.tap(3.1, v.card("StreetPaint"), () => { v.cardOf("StreetPaint").card.hover(false); v.cardOf("StreetPaint").card.press(); v.select("StreetPaint"); }, 1);
    S.caption(4.2, "Open ×1 · ×5 · ×10, or your max", "Street Paint ×12 → ×10 · Neon Arcade ×3 → ×3. No locked or doubled buttons", 2.3);
    S.tap(4.9, v.card("NeonArcade"), () => { v.cardOf("NeonArcade").card.press(); v.select("NeonArcade"); }, 500);
    S.tap(6.2, v.card("KoiCrate"), () => { v.cardOf("KoiCrate").card.press(); v.select("KoiCrate"); }, 500);
    S.caption(6.6, "Your odds, by rarity", "Always on screen (Koi Crate: Legendary 6 %); every skin is one click away", 2.4);
    K.at(8.25, () => v.P.link.hover(true));
    S.tap(8.7, () => v.P.link.el, () => { v.P.link.press(); v.showList(true); }, 450);
    S.caption(9.1, "Every skin, with its own chance", "Skins you own are marked; a duplicate pays 2,500 coins", 2.8);
    S.cursor.move(9.3, [1530, 640], 450);
    K.at(9.9, () => v.P.scroll.v.to(110, 250, "outCubic"));
    K.at(10.4, () => v.P.scroll.v.to(v.P.scroll.max, 250, "outCubic"));
    K.at(11.4, () => v.P.listBack.hover(true));
    S.tap(11.8, () => v.P.listBack.el, () => { v.P.listBack.press(); v.showList(false); }, 450);
    S.tap(12.6, () => v.sh.tabs.items[1], () => v.sh.tabs.set(1), 500);
    S.caption(12.9, "Consumables", "Their own tab: what it does, and whether it's running", 2.0);
    K.at(14.15, () => v.P.btns[0].hover(true));
    S.tap(14.6, v.btn(0), () => { v.P.btns[0].press(); v.use("XpBoost"); }, 500);
    S.caption(15.0, "Use, and the timer starts right here", "On the card and in the panel; the button now adds 30 min", 2.9);
    S.cursor.move(15.2, [1300, 600], 600);
    S.tap(18.4, () => v.sh.tabs.items[0], () => v.sh.tabs.set(0), 500);
    S.caption(18.7, "Open ×5", "Koi Crate stays selected · the crates open on the lobby plate", 3);
    K.at(CLICK - 0.55, () => v.P.btns[1].hover(true));
    S.tap(CLICK, v.btn(1), () => v.P.btns[1].press(), 500);
  });

  // ---------------------------------------------------------------- gamepad
  K.demo("inventory_pad", 14, (S) => {
    const v = inventory(S, { state: { pad: true } });
    const pad = (t, k, label, fn) => { S.key(t, [k], label, !/^[LR]B$|^D-pad/.test(k) && k.length <= 2); if (fn) K.at(t, fn); };
    const focusCard = (id) => v.select(id);
    S.tag(0.2, "Gamepad");
    K.at(0.3, () => v.open());
    S.caption(0.5, "Gamepad: the first crate has focus", "Selection follows focus — moving onto a card shows it on the right", 2.6);
    pad(1.5, "D-pad →", "", () => focusCard("CosmicVault"));
    pad(2.3, "D-pad ↓", "", () => focusCard("StreetPaint"));
    pad(3.4, "A", "Into the panel", () => { const c = v.cardOf("StreetPaint").card; c.select(false); c.hover(true); v.P.btns[0].focus(true); });
    S.caption(3.6, "A → the Open buttons", "D-pad left / right along them; B goes back to the card", 2.8);
    pad(4.4, "D-pad →", "", () => { v.P.btns[0].focus(false); v.P.btns[1].focus(true); });
    pad(5.1, "D-pad →", "", () => { v.P.btns[1].focus(false); v.P.btns[2].focus(true); });
    pad(6.3, "X", "All skins", () => v.showList(true));
    S.caption(6.5, "X → every skin", "Right stick scrolls; X again closes it", 2.4);
    K.at(7.2, () => v.P.scroll.v.to(v.P.scroll.max, 400, "outCubic"));
    pad(8.3, "X", "Odds", () => v.showList(false));
    pad(9.2, "B", "Back to the card", () => { v.P.btns.forEach((b) => b.focus(false)); const c = v.cardOf("StreetPaint").card; c.hover(false); c.select(true); });
    pad(10.2, "RB", "Consumables", () => v.sh.tabs.set(1));
    S.caption(10.4, "LB / RB switch tabs", "B from the grid closes the Inventory", 2.6);
    pad(11.4, "LB", "Crates", () => v.sh.tabs.set(0));
    pad(12.4, "B", "Back", () => { v.sh.back.press(); v.close(); });
  });

  // ---------------------------------------------------------------- states: busy, refused, quest reroll
  K.demo("inventory_states", 17, (S) => {
    const v = inventory(S);
    K.at(0.1, () => { v.open(); v.setBusy(true); });
    S.cursor.show(0.2, 1300, 600);
    S.caption(0.4, "Busy: your crates are still opening", "You came back mid-show — the buttons wait and say why", 3.0);
    K.at(1.8, () => v.P.btns[0].hover(true));
    S.tap(2.2, v.btn(0), () => v.refuse(v.P.btns[0], "Wait for your crates to finish."), 500);
    K.at(4.0, () => v.setBusy(false));
    S.caption(4.2, "Refused? The reason, in words", "e.g. no answer from the server in 4 s", 3.2);
    K.at(4.9, () => v.P.btns[1].hover(true));
    S.tap(5.3, v.btn(1), () => { v.P.btns[1].press(); v.sending(v.P.btns[1], true); }, 500);
    K.at(6.4, () => { v.sending(v.P.btns[1], false); v.refuse(v.P.btns[1], "Couldn't reach the server — try again."); });
    S.tap(8.4, () => v.sh.tabs.items[1], () => v.sh.tabs.set(1), 600);
    S.tap(9.3, v.card("QuestReroll"), () => { v.cardOf("QuestReroll").card.press(); v.select("QuestReroll"); }, 500);
    S.caption(9.6, "Quest Reroll: you pick the quest", "Today it swaps the first unfinished one for you", 3.4);
    S.tap(10.6, v.btn(0), () => { v.P.btns[0].press(); v.showPicker(true); }, 500);
    S.tap(11.9, () => v.P.quests[1].el, () => { v.P.quests[1].press(); v.P.quests[1].select(true); v.P.btns[0].kind("primary"); }, 600);
    K.at(13.0, () => v.P.btns[0].hover(true));
    S.tap(13.4, v.btn(0), () => { v.P.btns[0].press(); v.use("QuestReroll"); v.toast.show("Quest swapped: Splat 10 opponents with the Ink Sniper", { icon: "refresh" }); }, 400);
    K.at(14.0, () => v.remove("QuestReroll"));
    S.cursor.move(14.2, [1100, 760], 600);
  });

  // ---------------------------------------------------------------- stills (no cursor, no captions)
  // the hand-off PNGs for lm-crates: the main video's last frame, and the Inventory after the openings
  const stillAt = 1.0;
  function pressStill(S, state, sel, btn) {
    const v = inventory(S, { state: { fresh: {}, sel: [sel, "XpBoost"], ...state } });
    K.at(0.05, () => { v.open(); });
    K.at(0.3, () => v.P.btns[btn].hover(true));
    if (btn != null) K.at(stillAt - 0.08, () => v.P.btns[btn].press());
    return v;
  }
  K.demo("hand_koi5", 1.5, (S) => pressStill(S, { cons: { XpBoost: 2, CoinBoost: 2, QuestReroll: 1 } }, "KoiCrate", 1));
  K.demo("after_koi5", 1.5, (S) => { const v = inventory(S, { state: { fresh: {}, coins: 136211, crates: { KoiCrate: 2, CosmicVault: 1, NeonArcade: 3, StreetPaint: 12 }, cons: { XpBoost: 2, CoinBoost: 2, QuestReroll: 1 } } }); K.at(0.05, () => v.open()); });
  K.demo("hand_sp1", 1.5, (S) => pressStill(S, {}, "StreetPaint", 0));
  K.demo("after_sp1", 1.5, (S) => { const v = inventory(S, { state: { fresh: {}, sel: ["StreetPaint", "XpBoost"], crates: { KoiCrate: 7, CosmicVault: 1, NeonArcade: 3, StreetPaint: 11 } } }); K.at(0.05, () => v.open()); });
  // other stills
  K.demo("inv_phone", 1.5, (S) => { const v = inventory(S); K.at(0.05, () => v.open()); });
  K.demo("inv_phone_cons", 1.5, (S) => { const v = inventory(S, { state: { tab: 1 } }); K.at(0.05, () => v.open()); });
  K.demo("inv_empty", 1.5, (S) => { const v = inventory(S, { state: { crates: {}, fresh: {} } }); K.at(0.05, () => v.open()); });
  K.demo("inv_list", 1.5, (S) => { const v = inventory(S, { state: { fresh: {} } }); K.at(0.05, () => { v.open(); v.showList(true); }); });
})();
