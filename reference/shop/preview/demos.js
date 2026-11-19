// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so a frame is a
// pure function of time. Captions name the motion (PLAN.md §5 / §6). Values are the frame's own copy (PLAN.md §3).
(() => {
  const ART = "art/";
  const at = (t, fn) => K.at(t, fn);
  const pic = (parent, file, W, H) => { const im = K.h("img", "sh-img", parent); im.src = ART + file; K.box(im, 0, 0, W, H); im.style.objectFit = "cover"; return im; };
  const inDevice = (stage, kind, label, o = {}) => { const d = SH.device(stage, kind, label); return SH.build(d.el, Object.assign({ mode: kind === "ultrawide" ? "pc" : kind, W: d.W, H: d.H }, o)); };
  const SHOP_PC = [958, 1000];   // the lobby's SHOP tab (LobbyHUDNewPolished); its badge "1" is in the capture (★ D18)
  // the Roblox purchase flow in one call: press -> prompt (0.12 s later) -> Buy or Cancel -> granted
  const buyFlow = (S, ui, key, t, o = {}) => {
    ui.buyPress(t, key); ui.promptOpen(t + 0.12, key);
    const tb = t + (o.wait || 1.25);
    if (o.cancel) { S.tap(tb, () => ui.promptEl.cancel, null, o.move || 450); ui.promptCancel(tb, key); return tb + 0.3; }
    S.tap(tb, () => ui.promptEl.buy, null, o.move || 450); ui.promptBuy(tb);
    ui.promptClose(tb + 0.65); ui.granted(tb + 0.75, key);
    return tb + 0.75;
  };

  // ---------- 1. PC tour: open from the lobby's SHOP tab, hover the cards and buttons, close ----------
  K.demo("tour", 13.2, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = SH.build(S.stage, { mode: "pc", closed: true });
    S.caption(0.2, "Opening the Shop from the lobby's SHOP tab (★ D1)", "today it shows \"The Shop is on its way\"; your SPAWN wipe plays first, as on every menu since 10-13", 2.1);
    S.cursor.show(0.3, 960, 640);
    S.tap(1.15, SHOP_PC, null, 650);
    const w = SH.wipe(ui.scr, 1920, 1080, 1.25);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.3);
    S.caption(2.4, "M1 · The shop drops in (≈ 0.8 s)", "the Featured card slides in, 3,600 tips onto the price's corner and is struck; each card drops in, its face settles on its plate, the item pops, the price pops in flat", 2.4);
    S.cursor.show(4.1, 1300, 700);
    S.caption(4.6, "M2 · Hover lifts the card", "the face lifts off its plate, the item rises 6 px and the price grows 6 %; prices stay flat until clicked", 3.0);
    S.hover(4.7, () => ui.el.deal(0), null, 450); ui.select(4.7, "d0");
    S.hover(5.25, () => ui.el.deal(1), null, 350); ui.select(5.25, "d1");
    S.hover(5.8, () => ui.el.deal(2), null, 350); ui.select(5.8, "d2");
    S.hover(6.45, () => ui.el.pack(2), null, 450); ui.select(6.45, "p2");
    S.hover(7.0, () => ui.el.pack(1), null, 350); ui.select(7.0, "p1");
    S.caption(7.75, "Prices rest flat (your call, 11-04)", "the SelectedBuy look (tilt, halftone, yellow splat) only appears when you click a price", 2.3);
    S.hover(8.0, () => ui.el.featBuy, null, 550); ui.select(8.0, "feat");
    S.caption(10.15, "M9 · Closing: BACK, B or Backspace", "the cards fold up from the bottom, then the screen fades out (no wipe on close)", 2.4);
    S.hover(10.25, () => ui.el.back, () => { ui.select(10.25, null); ui.hover.back(true); }, 750);
    S.cursor.click(10.75); at(10.75, () => { ui.press.back(); ui.hover.back(false); }); ui.close(10.8);
    S.cursor.move(11.7, [960, 640], 700);
  });

  // ---------- 2. Buying: a currency pack, a daily deal, a cancel, the timers, the daily refresh, the "+" ----------
  K.demo("buy", 19.6, (S) => {
    const ui = SH.build(S.stage, { mode: "pc" });
    S.cursor.show(0.2, 1400, 760);
    S.caption(0.3, "M4 · Click = your SelectedBuy", "the face presses in, the price bursts yellow and turns into your SelectedBuy (tilt, halftone, its splat stamps); Roblox's prompt opens", 2.4);
    S.hover(0.9, () => ui.el.packBuy(0), null, 500); ui.select(0.9, "p0");
    S.cursor.click(1.4);
    let t = buyFlow(S, ui, "p0", 1.4);
    S.caption(2.9, "Granted: the gems fly to your counter", "a big burst at the price, the item pops, 5 gems fly (0.52 s), the counter counts up and shows +500 (E6, E7)", 2.6);
    S.caption(5.7, "Buying a daily deal", "once Roblox confirms, the price becomes ✓ OWNED (★ D9), turns flat and its yellow splat dries", 2.6);
    S.hover(6.0, () => ui.el.dealBuy(0), null, 600); ui.select(6.0, "d0");
    S.cursor.click(6.4); t = buyFlow(S, ui, "d0", 6.4);
    S.caption(8.75, "Cancel", "closing Roblox's prompt changes nothing: the price goes back to flat and its splat dries", 2.0);
    S.hover(8.9, () => ui.el.featBuy, null, 600); ui.select(8.9, "feat");
    S.cursor.click(9.3); t = buyFlow(S, ui, "feat", 9.3, { cancel: true, wait: 1.0 });
    S.caption(11.0, "M6 · The timers roll", "REFRESH IN each minute, ENDS IN each hour: the old time slides up and out, the new one slides in", 1.9);
    ui.select(11.0, null);
    ui.tick(11.2, "refresh", "REFRESH IN 5H 11M"); ui.tick(11.5, "ends", "ENDS IN 2D 13H");
    S.caption(13.0, "M7 · New deals at the daily reset (sped up)", "the cards flip to the new day's (60 ms apart), the item pops, the price stamps its splat again; stand-in names on your placeholder art", 2.9);
    ui.tick(13.1, "refresh", "REFRESH IN 0H 00M");
    ui.refreshDeals(13.5);
    ui.tick(14.1, "refresh", "REFRESH IN 23H 59M");
    S.caption(16.1, "★ D11 · \"+\" points at CURRENCY PACKS", "the header pops and wears the green splat, and the three packs' buttons pulse (on phones the row scrolls there)", 3.2);
    S.hover(16.2, () => ui.el.gemPlus, () => ui.hover.plus("gem", true), 650);
    S.cursor.click(16.6); ui.plusPoint(16.6, "gem"); at(16.9, () => ui.hover.plus("gem", false));
    S.cursor.move(17.6, [1400, 760], 700);
  });

  // ---------- 3. Console / TV: safe area, focus ring, D-pad, A buys, B closes ----------
  K.demo("console", 11.8, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = SH.build(S.stage, { mode: "console", closed: true, safeScale: 0.92 });
    const safe = K.h("div", "sh-safe", S.stage); K.box(safe, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    const sa = K.val(0); K.onRender(() => (safe.style.opacity = sa.v));
    S.tag(0.1, "Gamepad");
    S.caption(0.2, "Console / TV", "SHOP with the D-pad + A; the board scales to 92 % so it sits inside the TV-safe area (dashed)", 2.6);
    S.key(0.6, ["A"], "SHOP", true);
    const w = SH.wipe(ui.scr, 1920, 1080, 0.8);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    at(w.revealAt + 0.1, () => sa.to(1, 200)); at(w.revealAt + 2.4, () => sa.to(0, 300));
    const tF = w.revealAt + 0.9;
    ui.focus(tF, () => ui.el.featBuy, "feat");
    S.caption(tF, "E9 · The focus ring starts on the Featured price (★ D14)", "the D-pad moves it (it glides in 0.12 s); the focused card lifts off its plate like a hover", 3.0);
    S.key(tF + 1.0, ["▶"], "", true, 0.45); ui.focus(tF + 1.0, () => ui.el.deal(0), "d0");
    S.key(tF + 1.5, ["▶"], "", true, 0.45); ui.focus(tF + 1.5, () => ui.el.deal(1), "d1");
    S.key(tF + 2.0, ["▼"], "", true, 0.45); ui.focus(tF + 2.0, () => ui.el.pack(1), "p1");
    S.key(tF + 2.5, ["◀"], "", true, 0.45); ui.focus(tF + 2.5, () => ui.el.pack(0), "p0");
    S.caption(tF + 3.2, "A = the click", "the price turns into your SelectedBuy and Roblox's prompt takes the pad (A = Buy, B = Cancel); the gems fly to the counter", 2.8);
    S.key(tF + 3.2, ["A"], "BUY", true); ui.buyPress(tF + 3.2, "p0"); ui.promptOpen(tF + 3.32, "p0");
    S.key(tF + 4.4, ["A"], "Buy", true); ui.promptBuy(tF + 4.4); ui.promptClose(tF + 5.05); ui.granted(tF + 5.15, "p0");
    S.caption(tF + 6.6, "B = BACK from anywhere", "the ring fades with the screen", 2.2);
    S.key(tF + 7.0, ["B"], "BACK", true); at(tF + 7.0, () => ui.press.back()); ui.focus(tF + 7.0, () => ui.el.back, null, false); ui.close(tF + 7.05);
  });

  // ---------- 4. Phone: the touch layout ----------
  const capTop = () => { const c = document.getElementById("caption"); if (c) { c.style.top = "18px"; c.style.bottom = "auto"; } };
  K.demo("phone", 16.4, (S) => {
    capTop();
    const d = SH.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9)");
    pic(d.el, "lobby/lobby_polished_phone.jpg", d.W, d.H);
    const ui = SH.build(d.el, { mode: "phone", W: d.W, H: d.H, closed: true });
    const P = (x, y) => [d.x + x * d.zoom, d.y + y * (800 / 507)];
    S.cursor.touch(true);
    S.caption(0.2, "Phone (844 × 390 pt): the touch layout (★ D12)", "one row that scrolls sideways: the Featured card, DAILY DEALS, CURRENCY PACKS; text ≥ 14 pt, buttons ≥ 44 pt", 3.0);
    S.cursor.show(0.4, 1300, 700);
    S.tap(1.0, P(548.6, 411.4), null, 550);
    const w = SH.wipe(ui.scr, d.W, d.H, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.caption(3.3, "Tap a price", "a tap is the click (no hover on touch): the card presses in and the price turns into your SelectedBuy, then Roblox's prompt opens", 2.7);
    S.cursor.show(3.0, ...P(700, 380));
    S.tap(3.6, () => ui.el.dealBuy(1), null, 450); ui.select(3.6, "d1");
    buyFlow(S, ui, "d1", 3.62, { cancel: true, wait: 1.1, move: 400 });
    at(5.2, () => ui.select(5.2, null));
    S.caption(6.0, "Swipe to scroll", "it eases out like momentum; the ends fade so you know there's more", 2.4);
    S.cursor.down(6.3); S.cursor.move(6.35, P(300, 260), 420); ui.scrollTo(6.35, 9999, 700); S.cursor.up(6.8);
    S.caption(8.6, "Buy a pack", "the gems fly up to your counter, which stays put while the row scrolls", 2.8);
    S.tap(9.0, () => ui.el.packBuy(0), null, 500); ui.select(9.0, "p0");
    buyFlow(S, ui, "p0", 9.02, { wait: 1.1, move: 400 });
    at(11.2, () => ui.select(11.2, null));
    S.cursor.down(11.8); S.cursor.move(11.85, P(900, 260), 420); ui.scrollTo(11.85, 0, 700); S.cursor.up(12.3);
    S.caption(13.6, "BACK closes", "the cards fold up, the screen fades and its ink dries, back to the lobby", 2.2);
    S.tap(14.0, () => ui.el.back, () => ui.press.back(), 550); ui.close(14.05);
  });

  // ---------- 5. Scaling: the same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV ----------
  K.demo("scaling", 15.2, (S) => {
    capTop();
    const segs = [["pc", "PC · 16:9 · 1920 × 1080: your Figma frame exactly", 0, 3.0], ["ultrawide", "Ultrawide 21:9", 3.0, 6.0],
      ["tablet", "Tablet 4:3 (touch)", 6.0, 9.0], ["phone", "Phone 19.5:9 (touch)", 9.0, 12.0], ["console", "TV / console: 92 % for the safe area", 12.0, 15.2]];
    const caps = {
      pc: ["PC", "the board is 1920 × 1080 at 100 %, centred; scale = min(W / 1920, H / 1080)"],
      ultrawide: ["Ultrawide (★ D13)", "the shop stays centred; BACK sticks to the left edge, the coins and gems to the top right"],
      tablet: ["Tablet", "the touch layout a step bigger (×1.3): one row that scrolls, ≥ 44 pt buttons"],
      phone: ["Phone", "the touch layout: the row scrolls sideways, text ≥ 14 pt"],
      console: ["TV", "×0.92 inside the title-safe area; the focus ring and a B glyph on BACK"],
    };
    for (const [kind, label, t0, t1] of segs) {
      const wrap = K.h("div", "sh-abs", S.stage); K.box(wrap, 0, 0, 1920, 1080);
      let ui;
      if (kind === "pc") ui = SH.build(wrap, { mode: "pc", closed: true });
      else if (kind === "console") { ui = SH.build(wrap, { mode: "console", closed: true, safeScale: 0.92 }); const s = K.h("div", "sh-safe", wrap); K.box(s, 77, 43, 1766, 994); }
      else ui = inDevice(wrap, kind, label, { closed: true });
      at(t0, () => ui.A.bg.set(1));
      ui.open(t0 + 0.15);
      if (kind === "tablet" || kind === "phone") ui.scrollTo(t0 + 1.6, kind === "phone" ? 380 : 520, 900);
      K.onRender((t) => { wrap.style.display = t >= t0 && t < t1 ? "block" : "none"; });
      S.caption(t0 + 0.1, caps[kind][0], caps[kind][1], t1 - t0 - 0.3);
    }
  });

  // ---------- stills for the page ----------
  // the clicked look (11-04, the user: SelectedBuy only appears on a click): the Featured price, a deal and a pack, clicked
  K.demo("clicked", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); at(0.2, () => { ui.all.feat.select(true); ui.all.d1.select(true); ui.all.p2.select(true); }); });
  K.demo("rest_pc", 1.5, (S) => { SH.build(S.stage, { mode: "pc" }); });
  K.demo("rest_noink", 1.5, (S) => { const k = [SH.SPLATS.on, SH.TEX.on]; SH.SPLATS.on = false; SH.TEX.on = false; SH.build(S.stage, { mode: "pc" }); SH.SPLATS.on = k[0]; SH.TEX.on = k[1]; });
  // every buy button selected at once (as if hovered / focused): the turned, textured, splatted SelectedBuy look
  K.demo("select_all", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); at(0.2, () => { ui.nodes.deals.concat(ui.nodes.packs).forEach((c) => c.hoverOn(true)); ui.all.feat.boost(true); }); });
  // every bar button clicked at once, 0.12 s later: the click splats at the left ends (Missions' 11-04 rule)
  K.demo("press_all", 1.2, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); at(0.2, () => { ui.press.back(); ["feat", "d0", "d1", "d2", "p0", "p1", "p2"].forEach((k) => ui.press.buy(k)); }); });
  K.demo("owned", 2.4, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); ui.granted(0.2, "d0"); ui.granted(0.2, "feat"); });
  K.demo("prompt", 1.4, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); ui.select(0.1, "p1"); ui.buyPress(0.2, "p1"); ui.promptOpen(0.32, "p1"); });
  K.demo("rest_phone", 1.5, (S) => { SH.build(S.stage, { mode: "phone", W: K.W, H: K.H }); });
  K.demo("rest_phone_packs", 1.5, (S) => { const ui = SH.build(S.stage, { mode: "phone", W: K.W, H: K.H }); ui.scrollTo(0.1, 9999, 10); });
  K.demo("rest_tablet", 1.5, (S) => { inDevice(S.stage, "tablet", "Tablet 4:3 (touch)", {}); });
  K.demo("rest_tv", 1.5, (S) => { SH.build(S.stage, { mode: "console", safeScale: 0.92 }); const s = K.h("div", "sh-safe", S.stage); K.box(s, 77, 43, 1766, 994); });
  K.demo("rest_ultra", 1.5, (S) => { inDevice(S.stage, "ultrawide", "Ultrawide 21:9", {}); });
})();
