// Crate opening (lm-crates). The opener's 2-D frame: Inventory "Open ×N" -> a 1 s build-up (3 quiet thumps on the
// crate picture) -> one card per item, lowest rarity first, Legendary after a short beat -> summary (duplicates refund
// coins) -> Done back to the Inventory. The 3D plate show for the rest of the lobby is unchanged and not drawn here.
// Inventory frames are lm-inventory's renders (art/inv_*.png), so both videos join without a seam.
(() => {
  const { h, val, onRender } = K;
  const ART = "art/";
  const CRATES = {
    Koi: { name: "Koi Crate", pic: ART + "crate_KoiCrate.webp", ratio: 428 / 272 },
    StreetPaint: { name: "Street Paint Crate", pic: ART + "crate_StreetPaint.webp", ratio: 428 / 397 },
  };
  const it = (gun, skin, r, img, dupe = 0) => ({ gun, skin, r, img: ART + img + ".webp", dupe });
  // fixed with lm-inventory (2026-10-29): Koi ×7, Open ×5; Bamboo and Rice Paper were owned before
  const KOI5 = [
    it("Ink Pistol", "River Stone", "Common", "InkPistol_RiverStone"),
    it("Ink Shotgun", "Bamboo", "Common", "InkShotgun_Bamboo", 2500),
    it("Ink Sniper", "Tide", "Uncommon", "InkSniper_Tide"),
    it("Ink Shotgun", "Lotus", "Rare", "InkShotgun_Lotus"),
    it("Ink AK", "Koi Pond", "Legendary", "InkAK_KoiPond"),
  ];
  const KOI2 = [it("Ink AK", "Rice Paper", "Common", "InkAK_RicePaper", 2500), it("Ink Sniper", "Golden Carp", "Epic", "InkSniper_GoldenCarp")];
  const SP1 = [it("Ink RPG", "Hazard Tape", "Rare", "InkRPG_HazardTape")];
  const SP10 = [
    it("Ink Pistol", "Primer Grey", "Common", "InkPistol_PrimerGrey"),
    it("Ink Shotgun", "Traffic Cone", "Common", "InkShotgun_TrafficCone", 750),
    it("Ink Burst Rifle", "Brick Red", "Common", "InkBurstRifle_BrickRed"),
    it("Ink AK", "Chalk", "Common", "InkAK_Chalk"),
    it("Ink AK", "Drip Stripes", "Uncommon", "InkAK_DripStripes"),
    it("Ink Sniper", "Checker Tag", "Uncommon", "InkSniper_CheckerTag"),
    it("Ink Pistol", "Stencil", "Uncommon", "InkPistol_Stencil", 750),
    it("Ink Shotgun", "Bubble Letters", "Rare", "InkShotgun_BubbleLetters"),
    it("Ink RPG", "Hazard Tape", "Rare", "InkRPG_HazardTape"),
    it("Ink Burst Rifle", "Throw-Up", "Epic", "InkBurstRifle_ThrowUp"),
  ];
  // preload: record.mjs captures right after a demo is built, so fonts and pictures used for the first time could be
  // missing from the first frames. Hidden users of every weight + every picture make K.boot's ready check wait for them.
  (() => {
    const pre = document.createElement("div");
    pre.style.cssText = "position:absolute;left:-9999px;top:0;visibility:hidden;";
    const pics = [...new Set([...KOI5, ...KOI2, ...SP1, ...SP10].map((x) => x.img).concat(Object.values(CRATES).map((c) => c.pic)))];
    pre.innerHTML = [400, 500, 700, 800].map((w) => `<span style="font-family:'Builder Sans';font-weight:${w}">Aa 0123</span>`).join("") +
      pics.map((src) => `<img src="${src}">`).join("");
    document.body.appendChild(pre);
  })();
  const ORDER = { Common: 1, Uncommon: 2, Rare: 3, Epic: 4, Legendary: 5, Mythic: 6 };
  const COINS0 = 133711;

  // motion constants (ms) — every one is a kit motion (K1 / K2 / K5 / K8 / K10) placed in time
  const T = {
    thumps: [250, 500, 750], // K5 on the crate picture
    build: 1000, // build-up length, then the cards come in (K1 stagger 30 ms)
    firstFlip: 300, // after the cards start coming in
    step: 260, // between reveals (×1–5); 160 for ×6–10
    stepMany: 160,
    beat: 300, // the pause before a Legendary
    tail: 240, // last reveal -> summary
    tailLeg: 420,
    guard: 400, // summary buttons ignore presses this long (skip taps can't land on Done)
  };

  // ---------- layout: content-relative boxes (shell box = desktop 1792 × 832, phone 983 × 411) ----------
  function layout(n, B) {
    const phone = K.phone;
    let w, hh, gap, rowGap = 0, perRow, dims;
    if (n === 1) {
      perRow = 1; gap = 0;
      if (phone) { w = 300; hh = 270; dims = { pad: 18, label: 16, picTop: 40, picH: 120, name: 172, nameSize: 22, gun: 202, status: 232 }; }
      else { w = 420; hh = 520; dims = { pad: 28, label: 28, picTop: 64, picH: 260, name: 348, nameSize: 28, gun: 390, status: 450 }; }
    } else if (n <= 5) {
      perRow = n;
      if (phone) { w = 183; hh = 236; gap = 17; dims = { pad: 14, label: 14, picTop: 36, picH: 92, name: 138, nameSize: 18, gun: 164, status: 196 }; }
      else { w = 296; hh = 400; gap = 24; dims = { pad: 24, label: 24, picTop: 56, picH: 180, name: 256, nameSize: 22, gun: 290, status: 350 }; }
    } else {
      perRow = 5;
      if (phone) { w = 183; hh = 150; gap = 17; rowGap = 10; dims = { pad: 12, label: 10, picTop: 28, picH: 50, name: 84, nameSize: 16, gun: 106, status: 122 }; }
      else { w = 296; hh = 300; gap = 24; rowGap = 20; dims = { pad: 20, label: 20, picTop: 46, picH: 120, name: 182, nameSize: 22, gun: 214, status: 254 }; }
    }
    const rows = Math.ceil(n / perRow);
    const cardsH = rows * hh + (rows - 1) * rowGap;
    const gA = phone ? 14 : 44, lineH = phone ? 20 : 24, gB = phone ? 14 : 36;
    const top = Math.round((B.h - (cardsH + gA + lineH + gB + 56)) / 2);
    const cards = [];
    for (let i = 0; i < n; i++) {
      const row = Math.floor(i / perRow), inRow = Math.min(perRow, n - row * perRow), col = i - row * perRow;
      const rw = inRow * w + (inRow - 1) * gap;
      cards.push({ x: Math.round((B.w - rw) / 2) + col * (w + gap), y: top + row * (hh + rowGap), w, h: hh });
    }
    const lineY = top + cardsH + gA, rowY = lineY + lineH + gB;
    // build-up: the crate picture centred in the cards' area
    const cw = phone ? 300 : 480;
    return { cards, dims, lineY, rowY, cardsTop: top, cardsH, crateW: cw };
  }

  // ---------- one card slot: face-down (K1 in) + face-up (K10 reveal, K5 for a Legendary) ----------
  function slot(parent, box, item, dims) {
    const wrap = h("div", "abs", parent); K.box(wrap, box.x, box.y, box.w, box.h);
    const inR = UI.reveal(wrap, { dy: 16 });
    const down = UI.card(wrap, { x: 0, y: 0, w: box.w, h: box.h });
    const mark = h("div", "abs", down.el, UI.icon("crate", K.phone ? 28 : 36, UI.C.t3, 1.6));
    mark.style.cssText += "left:0;right:0;top:0;bottom:0;display:flex;align-items:center;justify-content:center;";
    const upW = h("div", "abs", wrap); K.box(upW, 0, 0, box.w, box.h);
    const up = UI.card(upW, { x: 0, y: 0, w: box.w, h: box.h, rarity: item.r });
    const col = UI.RARITY[item.r], d = dims, iw = box.w - 2 * d.pad;
    const lab = h("div", "abs lm-label", up.el, `<span style="display:inline-block;width:8px;height:8px;border-radius:50%;background:${col};margin-right:8px;vertical-align:1px"></span>${item.r}`);
    K.box(lab, d.pad, d.label, iw); lab.style.color = col; lab.style.whiteSpace = "nowrap";
    const pic = h("img", "abs", up.el); K.box(pic, d.pad, d.picTop, iw, d.picH);
    pic.src = item.img; pic.style.objectFit = "contain";
    const nm = h("div", "abs", up.el, item.skin); K.box(nm, d.pad, d.name, iw);
    nm.style.cssText += `font-size:${d.nameSize}px;font-weight:700;line-height:1.2;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;`;
    const gn = h("div", "abs lm-small", up.el, item.gun); K.box(gn, d.pad, d.gun, iw);
    const st = h("div", "abs", up.el); K.box(st, d.pad, d.status, iw);
    st.style.cssText += "display:flex;align-items:center;gap:8px;white-space:nowrap;";
    if (item.dupe) {
      st.innerHTML = `<span class="lm-small" style="color:${UI.C.t2}">${K.phone && box.w < 200 ? "Dupe" : "Duplicate"}</span>`;
      st.appendChild(UI.price(st, "+" + K.fmt(item.dupe), "coin", K.phone ? 15 : 17)).style.color = UI.C.coin;
    } else {
      const c = UI.chip(st, "New"); c.style.color = UI.C.t1;
    }
    const a = val(0), s = val(0.98), prs = val(0), downA = val(1);
    onRender(() => {
      upW.style.opacity = a.v; upW.style.visibility = a.v < 0.001 ? "hidden" : "visible";
      upW.style.transform = `scale(${s.v * (1 - 0.03 * prs.v)})`;
      down.el.style.opacity = downA.v;
    });
    let flipped = false;
    return {
      inR, item, wrap,
      get flipped() { return flipped; },
      flip(big = false) { // K10 (+ K5 for the Legendary beat)
        if (flipped) return; flipped = true;
        a.to(1, 160, "outCubic"); s.to(1, 160, "outCubic"); downA.to(0, 120, "inCubic");
        if (big) { prs.to(1, 80, "outQuad", 160); prs.to(0, 120, "outQuad", 240); }
      },
      setFlipped() { flipped = true; a.set(1); s.set(1); downA.set(0); inR.set(true); },
    };
  }

  // ---------- the crate frame ----------
  // cfg: { crate, items (any order), left (crates left after this opening), coins, pad }
  function crateFrame(S, cfg) {
    const crate = CRATES[cfg.crate];
    const items = [...cfg.items].sort((x, y) => ORDER[x.r] - ORDER[y.r]); // C6: lowest first, best last
    const n = items.length, phone = K.phone, pad = !!cfg.pad;
    const refund = items.reduce((t, x) => t + x.dupe, 0);
    const hintsShow = pad ? [["B", "Skip"], ["A", "Next"]] : [["Backspace", "Skip"], ["Space", "Next"]];
    const hintsSum = pad ? [["B", "Back"], [["◀", "▶"], "Move"], ["A", "Select"]] : [["Backspace", "Back"], ["Enter", "Done"]];
    const sh = UI.shell(S.stage, { title: n > 1 ? `${crate.name} ×${n}` : crate.name, coins: cfg.coins, gems: 0, hints: hintsShow });
    if (pad) sh.hint.set(hintsShow, true);
    const B = sh.box, L = layout(n, B), C = sh.content;

    // build-up group: the crate picture + one line
    const bg = h("div", "abs", C); K.box(bg, 0, 0, B.w, B.h);
    const ch = Math.round(L.crateW / crate.ratio);
    const crTop = Math.round(L.cardsTop + (L.cardsH - ch) / 2) - (phone ? 10 : 24);
    const crImg = h("img", "abs", bg); K.box(crImg, (B.w - L.crateW) / 2, crTop, L.crateW, ch);
    crImg.src = crate.pic; crImg.style.objectFit = "contain";
    const crLine = h("div", "abs lm-body t2", bg, `Opening ${n} ${crate.name}${n > 1 ? "s" : ""}`);
    K.box(crLine, 0, crTop + ch + (phone ? 14 : 32), B.w); crLine.style.textAlign = "center";
    const buildR = sh.stagger(bg);
    const tp = val(0);
    onRender(() => { crImg.style.transform = `scale(${1 - 0.03 * tp.v})`; });

    // the cards
    const slots = items.map((x, i) => slot(C, L.cards[i], x, L.dims));

    // summary line
    const fresh = items.filter((x) => !x.dupe).length, dupes = n - fresh;
    const best = items[n - 1];
    const line = h("div", "abs lm-body t2", C); K.box(line, 0, L.lineY, B.w); line.style.cssText += "text-align:center;white-space:nowrap;";
    const b = (s) => `<span style="color:${UI.C.t1};font-weight:700">${s}</span>`;
    const coinTxt = (v) => `<span style="display:inline-flex;align-items:center;gap:5px;vertical-align:-4px;color:${UI.C.coin};font-weight:700" class="lm-num">${UI.coinImg(phone ? 18 : 20)}+${K.fmt(v)}</span>`;
    const parts = [];
    if (n === 1) {
      parts.push(best.dupe ? `Duplicate ${coinTxt(best.dupe)}` : `${b("New skin")} for the ${best.gun}`, "pick it in Loadout");
    } else {
      parts.push(`${b(n)} opened`);
      if (fresh) parts.push(`${b(fresh)} new`);
      if (dupes) parts.push(`${b(dupes)} duplicate${dupes > 1 ? "s" : ""} ${coinTxt(refund)}`);
      if (!phone || n <= 5) parts.push(`Best: <span style="display:inline-block;width:8px;height:8px;border-radius:50%;background:${UI.RARITY[best.r]};margin:0 6px 0 2px;vertical-align:1px"></span>${b(best.skin)}`);
    }
    if (cfg.left === 0) parts.push(`No ${crate.name}s left`);
    line.innerHTML = parts.join(`<span style="color:${UI.C.t3};margin:0 10px">·</span>`);
    const lineR = UI.reveal(line, { dy: 8 });

    // action rows: Skip during the show, then Open again + Done
    const mkRow = () => { const r = h("div", "abs", C); K.box(r, 0, L.rowY, B.w, 56); r.style.cssText += "display:flex;justify-content:center;align-items:center;gap:16px;"; return r; };
    const skipRow = mkRow();
    const skip = UI.button(skipRow, { label: "Skip", kind: "ghost", iconRight: "arrow" });
    const skipR = sh.stagger(skipRow, 8);
    const sumRow = mkRow();
    const again = Math.min(n, cfg.left);
    let open = null;
    if (again > 0) {
      open = UI.button(sumRow, { label: `Open ×${again}`, kind: "secondary", w: phone ? null : 220 });
      const sub = h("span", "", open.el, `${cfg.left} left`); sub.style.cssText = `font-weight:500;font-size:15px;color:${UI.C.t3};margin-left:2px`;
      open.el.insertBefore(sub, open.el.lastChild);
    }
    const done = UI.button(sumRow, { label: "Done", kind: "primary", w: phone ? 180 : 240 });
    const sumR = UI.reveal(sumRow, { dy: 16 });

    // ---- the sequence (a generation counter cancels what a skip replaces) ----
    let gen = 0, phase = "idle";
    const later = (ms, fn) => { const g = gen; K.after(ms, () => { if (g === gen) fn(); }); };
    const step = n > 5 ? T.stepMany : T.step;
    function thump() { tp.to(1, 80, "outQuad"); tp.to(0, 120, "outQuad", 80); }
    function cardsIn(flipAfter = T.firstFlip) {
      phase = "cards"; buildR.hide();
      slots.forEach((s, i) => s.inR.show(30 * Math.min(i, 9)));
      if (flipAfter != null) later(flipAfter, () => revealFrom(0));
    }
    function revealFrom(i0) {
      phase = "reveal";
      let t = 0;
      for (let i = i0; i < n; i++) {
        const leg = ORDER[slots[i].item.r] >= ORDER.Legendary;
        if (leg && i > 0) t += T.beat; // C7: a short beat before the Legendary
        const at = t; later(at, () => slots[i].flip(leg));
        t += step;
      }
      const lastLeg = ORDER[best.r] >= ORDER.Legendary;
      later(t - step + (lastLeg ? T.tailLeg : T.tail), summary);
    }
    function flipAll() { slots.forEach((s) => s.flip(false)); }
    function summary() {
      if (phase === "summary") return; phase = "summary"; gen++;
      skipR.hide(); lineR.show(60); sumR.show(120);
      if (refund) sh.cur.setCoins(cfg.coins + refund); // K8
      sh.hint.set(hintsSum, pad);
      if (pad) K.after(160, () => done.focus(true));
    }
    const api = {
      sh, slots, skip, open, done, items,
      get phase() { return phase; },
      // the frame opens (K1) and the build-up runs
      start() {
        phase = "build"; gen++; sh.open();
        T.thumps.forEach((ms) => later(ms, thump));
        later(T.build, () => cardsIn());
      },
      // tap / Space / A: build-up -> cards now; reveals -> all at once
      next() {
        if (phase === "build") { gen++; cardsIn(); }
        else if (phase === "cards" || phase === "reveal") { gen++; slots.forEach((s) => s.inR.show()); flipAll(); later(T.tail, summary); }
      },
      // Skip / Back / B: everything at once, then the summary
      all() {
        if (phase === "summary" || phase === "idle") return;
        gen++;
        if (phase === "build") { buildR.hide(); slots.forEach((s, i) => s.inR.show(20 * Math.min(i, 9))); later(120, flipAll); later(360, summary); }
        else { flipAll(); later(T.tail, summary); }
      },
      // jump straight to the summary (stills)
      setSummary() {
        sh.set(true); buildR.set(false); slots.forEach((s) => s.setFlipped()); skipR.set(false);
        lineR.set(true); sumR.set(true); phase = "summary"; gen++;
        if (refund) sh.cur.coins.set(cfg.coins + refund);
        sh.hint.set(hintsSum, pad);
      },
      close() { gen++; phase = "closed"; sh.close(); slots.forEach((s) => s.inR.hide()); lineR.hide(); sumR.hide(); }, // K2
      // when the summary shows, from a start() at t0 with no skips (s)
      summaryAt() {
        let t = T.build + T.firstFlip;
        for (let i = 0; i < n; i++) { if (ORDER[items[i].r] >= ORDER.Legendary && i > 0) t += T.beat; t += step; }
        return (t - step + (ORDER[best.r] >= ORDER.Legendary ? T.tailLeg : T.tail)) / 1000;
      },
    };
    return api;
  }

  // ---------- an Inventory frame from lm-inventory (full-canvas picture: scrim + lobby included) ----------
  function invShot(S, file, on) {
    const img = h("img", "lm-bg", S.stage); img.src = ART + file;
    const a = val(on ? 1 : 0), y = val(0);
    onRender(() => { img.style.opacity = a.v; img.style.visibility = a.v < 0.001 ? "hidden" : "visible"; });
    return { img, a, show: () => a.to(1, 220, "outCubic"), hide: () => a.to(0, 140, "inCubic") };
  }
  // the joins: lm-inventory's last frame has its cursor on the button, so ours is there at full opacity from frame 0
  // (S.cursor.show fades in over 150 ms)
  const cursorAtStart = () => onRender((t) => { if (t < 0.16) { const c = document.getElementById("cursor"); if (c) c.style.opacity = 1; } });
  // boxes in lm-inventory's renders (canvas px); measured on their renders 2026-10-29
  const INV = { open5: [1532, 916], open1: [1328, 916], back: [112, 56] };

  // ---- main video: Koi ×5 (one duplicate, one Legendary) -> summary -> Done -> Inventory -> Back -> lobby ----
  K.demo("crates_open5", 8.8, (S) => {
    const lobby = UI.lobby(S.stage); lobby.set(1);
    const inv0 = invShot(S, "inv_handoff_last.png", true); cursorAtStart();
    const inv1 = invShot(S, "inv_after_koi5.png", false);
    const op = crateFrame(S, { crate: "Koi", items: KOI5, left: 2, coins: COINS0 });
    S.tag(0, "Mouse");
    S.cursor.show(0, INV.open5[0], INV.open5[1]);
    K.at(0.2, () => inv0.hide()); // CrateResult Ok: the Inventory closes (K2)
    K.at(0.3, () => op.start());
    const t0 = 0.3, sum = t0 + op.summaryAt();
    S.cursor.move(0.6, [1500, 860], 700);
    // captions never overlap (a caption's fade-out event would hide the next one)
    S.caption(0.35, "Open ×5: a 1 s build-up", "Three quiet thumps on the crate. Tap, Space or Skip jumps ahead", 1.35);
    S.caption(1.8, "Cards turn lowest rarity first; the Legendary gets a beat", "Rarity is a 3 px edge + label. Duplicates show their refund. No glow, no slam", 2.1);
    S.caption(sum + 0.6, "Summary: what you got, and what to do next", "Coins count up from the refund. Open the last 2, or Done", 2.1);
    S.hover(sum + 1.5, () => op.open.el, () => op.open.hover(true), 600);
    K.at(sum + 2.4, () => { op.open.hover(false); op.done.hover(true); });
    S.tap(sum + 2.85, () => op.done.el, () => { op.done.press(); }, 420);
    K.at(sum + 2.95, () => op.close());
    K.at(sum + 3.05, () => inv1.show()); // Done -> the Inventory (lm-inventory's frame: Koi ×2, coins 136,211)
    S.caption(sum + 3.0, "Done goes back to the Inventory", "Koi ×2 left. The room's 3D show keeps playing on the plate", 1.4);
    S.tap(sum + 4.5, INV.back, () => { inv1.hide(); K.after(60, () => lobby.close()); }, 550);
    S.cursor.move(sum + 4.75, [960, 700], 500);
  });

  // ---- ×1, quick: Street Paint -> one card -> Done -> Inventory -> Back -> lobby ----
  K.demo("crates_open1", 6.0, (S) => {
    const lobby = UI.lobby(S.stage); lobby.set(1);
    const inv0 = invShot(S, "inv_handoff_sp1.png", true); cursorAtStart();
    const inv1 = invShot(S, "inv_after_sp1.png", false);
    const op = crateFrame(S, { crate: "StreetPaint", items: SP1, left: 11, coins: COINS0 });
    S.tag(0, "Mouse");
    S.cursor.show(0, INV.open1[0], INV.open1[1]);
    K.at(0.2, () => inv0.hide());
    K.at(0.3, () => op.start());
    const sum = 0.3 + op.summaryAt();
    S.cursor.move(0.6, [1300, 900], 700);
    S.caption(0.35, "Open ×1: the same frame, one big card", "The first result shows 1.6 s after the press (today it takes 4.7 s)", 1.65);
    S.caption(sum + 0.3, "A new skin: it's picked in Loadout", "Open ×1 again (11 left) or Done", 2.0);
    S.tap(sum + 1.9, () => op.done.el, () => op.done.press(), 600);
    K.at(sum + 2.0, () => op.close());
    K.at(sum + 2.1, () => inv1.show());
    S.tap(sum + 3.3, INV.back, () => { inv1.hide(); K.after(60, () => lobby.close()); }, 550);
    S.cursor.move(sum + 3.55, [960, 700], 450);
  });

  // ---- skip demo: from the ×5 summary press Open ×2, tap through the build-up, Back shows all; gamepad focus ----
  K.demo("crates_skip", 8.6, (S) => {
    const lobby = UI.lobby(S.stage); lobby.set(1);
    const op1 = crateFrame(S, { crate: "Koi", items: KOI5, left: 2, coins: COINS0 });
    const op2 = crateFrame(S, { crate: "Koi", items: KOI2, left: 0, coins: COINS0 + 2500 });
    K.at(0, () => op1.setSummary());
    S.tag(0, "Mouse");
    S.cursor.show(0, 1000, 920);
    S.caption(0.2, "Open the last 2 from the summary", "No wait: the room's plate show queues behind the first one (C11)", 1.4);
    S.tap(1.0, () => op1.open.el, () => op1.open.press(), 500);
    K.at(1.1, () => op1.close());
    K.at(1.25, () => op2.start());
    S.cursor.move(1.4, [960, 520], 300);
    S.cursor.click(1.65);
    K.at(1.65, () => op2.next()); // tap anywhere: the build-up is skipped
    S.caption(1.7, "Tap anywhere: skip the build-up", "", 1.1);
    S.key(2.15, ["Backspace"], "Skip");
    K.at(2.15, () => op2.all()); // Back: everything at once, then the summary
    S.caption(2.9, "Back shows everything at once", "It never cancels: the crates were spent and saved at the press", 1.5);
    S.cursor.hide(3.0);
    S.tag(4.4, "Gamepad");
    K.at(4.4, () => { op2.sh.hint.set([["B", "Back"], ["A", "Select"]], true); op2.done.focus(true); });
    S.caption(4.6, "Gamepad: the focus starts on Done", "No crates left, so Open is gone. A = Done, B = Back", 2.6);
    S.key(6.6, ["A"], "Done", true);
    K.at(6.6, () => op2.done.press());
  });

  // ---- stills ----
  K.demo("still_x5", 2, (S) => { const l = UI.lobby(S.stage); l.set(1); const op = crateFrame(S, { crate: "Koi", items: KOI5, left: 2, coins: COINS0 }); K.at(0.05, () => op.setSummary()); });
  K.demo("still_pad", 2, (S) => {
    const l = UI.lobby(S.stage); l.set(1);
    const op = crateFrame(S, { crate: "Koi", items: KOI5, left: 2, coins: COINS0, pad: true });
    K.at(0.05, () => { op.setSummary(); op.done.focus(true); });
    S.tag(0.05, "Gamepad");
  });
  K.demo("still_x10", 2, (S) => { const l = UI.lobby(S.stage); l.set(1); const op = crateFrame(S, { crate: "StreetPaint", items: SP10, left: 2, coins: COINS0 }); K.at(0.05, () => op.setSummary()); });
  K.demo("still_build", 2, (S) => { const l = UI.lobby(S.stage); l.set(1); const op = crateFrame(S, { crate: "Koi", items: KOI5, left: 2, coins: COINS0 }); K.at(0.05, () => op.start()); });
  K.demo("still_phone", 2, (S) => { const l = UI.lobby(S.stage); l.set(1); const op = crateFrame(S, { crate: "Koi", items: KOI5, left: 2, coins: COINS0 }); K.at(0.05, () => op.setSummary()); });
  K.demo("still_x1", 2, (S) => { const l = UI.lobby(S.stage); l.set(1); const op = crateFrame(S, { crate: "StreetPaint", items: SP1, left: 11, coins: COINS0 }); K.at(0.05, () => op.setSummary()); });
  K.demo("still_phone1", 2, (S) => { const l = UI.lobby(S.stage); l.set(1); const op = crateFrame(S, { crate: "StreetPaint", items: SP1, left: 11, coins: COINS0 }); K.at(0.05, () => op.setSummary()); });
})();
