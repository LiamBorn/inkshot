// Demos for PLAN.md -> videos/*.mp4 (the reworked FinalShop, 11-11). Each demo builds its scene fresh and schedules every motion
// with K.at, so a frame is a pure function of time. Captions name the motion (PLAN.md §5 / §6). Values are your frame's copy.
(() => {
  const ART = "art/";
  const at = (t, fn) => K.at(t, fn);
  const pic = (parent, file, W, H) => { const im = K.h("img", "sh-img", parent); im.src = ART + file; K.box(im, 0, 0, W, H); im.style.objectFit = "cover"; return im; };
  const inDevice = (stage, kind, label, o = {}) => { const d = SH.device(stage, kind, label); return SH.build(d.el, Object.assign({ mode: kind === "ultrawide" ? "pc" : kind, W: d.W, H: d.H }, o)); };
  const capTop = () => { const c = document.getElementById("caption"); if (c) { c.style.top = "18px"; c.style.bottom = "auto"; } };
  const SHOP_PC = [958, 1000];   // the lobby's SHOP tab (LobbyHUDNewPolished)
  // the Robux flow in one call: press -> prompt (0.12 s later) -> Buy or Cancel -> granted
  const buyFlow = (S, ui, key, t, o = {}) => {
    ui.buyPress(t, key); ui.promptOpen(t + 0.12, key, o);
    const tb = t + (o.wait || 1.25);
    if (o.cancel) { S.tap(tb, () => ui.promptEl.cancel, null, o.move || 450); ui.promptCancel(tb, key); return tb + 0.3; }
    S.tap(tb, () => ui.promptEl.buy, null, o.move || 450); ui.promptBuy(tb);
    ui.promptClose(tb + 0.65); if (!o.noGrant) ui.granted(tb + 0.75, key);
    return tb + 0.75;
  };
  // the gem flow: press -> our confirm (+ odds) -> BUY -> the gems leave the counter for the card -> a toast
  const gemFlow = (S, ui, key, t, o = {}) => {
    ui.gemPress(t, key); ui.popOpen(t + 0.12, "gems", key);
    const tb = t + (o.wait || 1.6);
    if (o.cancel) { S.tap(tb, () => ui.popEl.cancel, null, o.move || 500); ui.popPress(tb, "cancel"); ui.popClose(tb + 0.1); at(tb + 0.2, () => ui.byKey[key].buy.select(false)); return tb + 0.3; }
    S.tap(tb, () => ui.popEl.buy, null, o.move || 500); ui.popPress(tb, "buy"); ui.popClose(tb + 0.1);
    ui.gemSpend(tb + 0.15, key);
    const d = ui.byKey[key].d;
    ui.toast(tb + 0.85, { icon: d.art, text: (d.qty ? d.qty + " × " : "+1 ") + d.name, sub: "added to your Inventory", open: d.kind === "crate" ? "OPEN" : d.kind === "boost" ? "USE" : null });
    return tb + 0.85;
  };
  // the gift flow: the gift button -> our picker -> pick a player -> Roblox's prompt -> "Gift sent!"
  const giftFlow = (S, ui, key, t, row, who, o = {}) => {
    ui.giftPress(t, key); ui.popOpen(t + 0.12, "gift", key);
    const tr = t + (o.wait || 1.2);
    S.hover(tr, () => ui.popEl.row(row), null, o.move || 500); ui.popHot(tr, row);
    S.cursor.click(tr + 0.55); ui.popClose(tr + 0.6);
    ui.promptOpen(tr + 0.7, key, { gift: true });
    const tb = tr + 1.9;
    S.tap(tb, () => ui.promptEl.buy, null, 450); ui.promptBuy(tb); ui.promptClose(tb + 0.65);
    ui.giftSent(tb + 0.75, key, who);
    return tb + 0.75;
  };

  // ---------- 1. PC tour: open from SHOP, hover, scroll down to the packs (M13 + M14), back up, close ----------
  K.demo("tour", 19.0, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = SH.build(S.stage, { mode: "pc", closed: true });
    S.caption(0.2, "Opening the Shop from the lobby's SHOP tab", "your SPAWN wipe plays first (Speed 3, ≈ 0.8 s), as on every menu", 1.9);
    S.cursor.show(0.3, 960, 640);
    S.tap(1.0, SHOP_PC, null, 600);
    const w = SH.wipe(ui.scr, 1920, 1080, 1.1);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.caption(2.0, "M1 · The shop drops in (≈ 0.8 s)", "the Featured card slides in and its two Koi skins pop; the cards drop in 35 ms apart; prices and gift buttons pop last", 2.6);
    S.cursor.show(3.9, 1300, 700);
    S.caption(4.6, "M2 · Hover lifts a card", "the face lifts off its plate, the item rises 6 px, the price grows 6 %; the gift button grows 8 %", 2.6);
    S.hover(4.2, () => ui.el.card("d0"), null, 450); ui.select(4.2, "d0");
    S.hover(4.75, () => ui.el.card("d1"), null, 350); ui.select(4.75, "d1");
    S.hover(5.3, () => ui.el.gift("d1"), () => ui.hover.gift("d1", true), 300);
    at(5.85, () => ui.hover.gift("d1", false));
    S.hover(5.9, () => ui.el.card("c1"), null, 450); ui.select(5.9, "c1");
    S.hover(6.5, () => ui.el.card("c2"), null, 350); ui.select(6.5, "c2");
    S.caption(7.3, "M13 · The page scrolls down to the packs", "mouse wheel: 180 px a notch, 0.18 s Cubic Out; the scroll bar on the right shows where you are", 2.6);
    at(7.25, () => ui.select(7.25, null));
    ui.wheel(7.5, 3); ui.reveal(7.75, "gems");
    ui.wheel(8.2, 3); ui.reveal(8.35, "coins");
    S.caption(10.0, "M14 · The second screen drops in the first time you see it", "GEM PACKS and COIN PACKS: 4 packs + a Best Value card each; the orange cards wear the Legendary shine", 2.8);
    S.hover(10.1, () => ui.el.card("g2"), null, 450); ui.select(10.1, "g2");
    S.hover(10.7, () => ui.el.card("g4"), null, 400); ui.select(10.7, "g4");
    S.hover(11.3, () => ui.el.card("k4"), null, 450); ui.select(11.3, "k4");
    S.hover(11.9, () => ui.el.card("k1"), null, 450); ui.select(11.9, "k1");
    S.caption(13.1, "Back to the top", "BACK and your coins and gems stay put while the page scrolls under them", 2.2);
    at(13.0, () => ui.select(13.0, null));
    ui.wheel(13.2, -6);
    S.caption(15.6, "M9 · Closing: BACK, B or Backspace", "the cards you can see fold up from the bottom, then the screen fades (no wipe on close)", 2.4);
    S.hover(15.7, () => ui.el.back, () => ui.hover.back(true), 700);
    S.cursor.click(16.3); at(16.3, () => { ui.press.back(); ui.hover.back(false); }); ui.close(16.35);
    S.cursor.move(17.2, [960, 640], 700);
  });

  // ---------- 2. Buying: a skin for Robux, a crate for gems (odds), not enough gems, a gem pack, a coin pack ----------
  K.demo("buy", 29.0, (S) => {
    const ui = SH.build(S.stage, { mode: "pc" });
    S.cursor.show(0.2, 1400, 760);
    S.caption(0.3, "M4 · Buying a skin (Robux)", "the click turns the price into your SelectedBuy (tilt, halftone, its splat), Roblox's prompt opens; bought = ✓ OWNED", 3.2);
    S.hover(0.8, () => ui.el.buy("d1"), null, 500); ui.select(0.8, "d1");
    S.cursor.click(1.3); buyFlow(S, ui, "d1", 1.3);
    S.caption(3.9, "M16 · Buying with gems: our own confirm, with the odds", "crates are random, so the odds show before you pay (Roblox's rule for paid random items); BUY spends the gems", 3.6);
    at(3.8, () => ui.select(3.8, null));
    S.hover(4.2, () => ui.el.buy("c1"), null, 550); ui.select(4.2, "c1");
    S.cursor.click(4.75);
    gemFlow(S, ui, "c1", 4.75, { wait: 2.1 });
    S.caption(8.0, "The gems leave your counter for the card", "−600 at the counter, 5 gems fly into the crate, it pops; a toast says where it went (OPEN takes you to the crate)", 3.0);
    at(10.8, () => ui.select(10.8, null));
    S.caption(11.3, "M17 · Not enough gems", "the price shakes, a bubble says how many you're missing and the page scrolls to GEM PACKS", 2.8);
    S.hover(11.3, () => ui.el.buy("c1"), null, 450); ui.select(11.3, "c1");
    S.cursor.click(11.8); ui.notEnough(11.8, "c1");
    at(12.6, () => ui.select(12.6, null));
    S.caption(14.4, "Buying a gem pack (Robux)", "Roblox's prompt, then 5 gems fly up to your counter and it counts up (+3,000)", 2.8);
    S.hover(14.3, () => ui.el.buy("g2"), null, 600); ui.select(14.3, "g2");
    S.cursor.click(14.8); buyFlow(S, ui, "g2", 14.8);
    S.caption(18.2, "Buying a coin pack", "the same flow; coins fly to the coin counter (+12,000)", 2.6);
    at(18.0, () => ui.select(18.0, null));
    S.hover(18.3, () => ui.el.buy("k1"), null, 600); ui.select(18.3, "k1");
    S.cursor.click(18.8); buyFlow(S, ui, "k1", 18.8);
    at(21.6, () => ui.select(21.6, null));
    ui.wheel(21.7, -6);
    S.caption(22.8, "\"+\" points at the packs (your D11, kept)", "the gem \"+\" scrolls the page to GEM PACKS, the header pops and wears its splat, the prices pulse", 2.8);
    S.hover(22.9, () => ui.el.gemPlus, null, 600);
    S.cursor.click(23.5); ui.pointAt(23.5, "gems", true);
    S.caption(25.6, "The coin \"+\" points at COIN PACKS (★ D44)", "each \"+\" points at its own row; today both go to the gem packs", 2.8);
    S.hover(25.7, () => ui.el.coinPlus, null, 500);
    S.cursor.click(26.3); ui.pointAt(26.3, "coins", true);
  });

  // ---------- 3. Gifting: a skin and the Featured bundle ----------
  K.demo("gift", 17.0, (S) => {
    const ui = SH.build(S.stage, { mode: "pc" });
    S.cursor.show(0.2, 1500, 700);
    S.caption(0.3, "M15 · Gifting (your gift buttons, 11-11)", "the gift button bursts purple and our picker opens: the players in this server, or search any username (as the bundle gift works today)", 3.0);
    S.hover(0.8, () => ui.el.gift("d1"), () => ui.hover.gift("d1", true), 500);
    S.cursor.click(1.35); at(1.35, () => ui.hover.gift("d1", false));
    let t = giftFlow(S, ui, "d1", 1.35, 0, "SplatQueen");
    S.caption(3.4, "Pick a player, then Roblox's prompt", "you pay in Robux; the gift goes to them (or to their gift inbox if they're offline), and a toast confirms it", 3.0);
    S.caption(7.9, "Gifting the Featured bundle", "every card has a gift button; a player who already owns the item can't be picked (★ D41)", 3.2);
    S.hover(8.1, () => ui.el.gift("feat"), () => ui.hover.gift("feat", true), 600);
    S.cursor.click(8.75); at(8.75, () => ui.hover.gift("feat", false));
    t = giftFlow(S, ui, "feat", 8.75, 2, "Mochi");
    S.cursor.move(t + 1.4, [1300, 640], 600);
  });

  // ---------- 4. Console / TV ----------
  K.demo("console", 14.0, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = SH.build(S.stage, { mode: "console", closed: true, safeScale: 0.92 });
    const safe = K.h("div", "sh-safe", S.stage); K.box(safe, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    const sa = K.val(0); K.onRender(() => (safe.style.opacity = sa.v));
    S.tag(0.1, "Gamepad");
    S.caption(0.2, "Console / TV", "SHOP with the D-pad + A; the board scales to 92 % so it sits inside the TV-safe area (dashed)", 2.4);
    S.key(0.6, ["A"], "SHOP", true);
    const w = SH.wipe(ui.scr, 1920, 1080, 0.8);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    at(w.revealAt + 0.1, () => sa.to(1, 200)); at(w.revealAt + 2.2, () => sa.to(0, 300));
    const tF = w.revealAt + 0.9;
    ui.focus(tF, () => ui.el.buy("feat"), "feat", { inspect: true });
    S.caption(tF, "E9 · The ring starts on the Featured price (your D14)", "A buys, X gifts, Y inspects; the D-pad moves the ring (0.12 s) and the focused card lifts", 2.8);
    S.key(tF + 1.0, ["▶"], "", true, 0.45); ui.focus(tF + 1.0, () => ui.el.card("d0"), "d0", { inspect: true });
    S.key(tF + 1.5, ["▶"], "", true, 0.45); ui.focus(tF + 1.5, () => ui.el.card("d1"), "d1", { inspect: true });
    S.key(tF + 2.0, ["▼"], "", true, 0.45); ui.focus(tF + 2.0, () => ui.el.card("c1"), "c1");
    S.key(tF + 2.5, ["▶"], "", true, 0.45); ui.focus(tF + 2.5, () => ui.el.card("c2"), "c2");
    S.caption(tF + 3.1, "▼ from the last row scrolls the page (M13)", "the page follows the ring to GEM PACKS (0.32 s Cubic Out); RB / LB jump a whole section", 3.0);
    S.key(tF + 3.2, ["▼"], "", true, 0.45); ui.scrollTo(tF + 3.2, 1080, 320); ui.reveal(tF + 3.3, "gems"); ui.reveal(tF + 3.45, "coins");
    ui.focus(tF + 3.6, () => ui.el.card("g4"), "g4");
    S.key(tF + 4.4, ["RB"], "COIN PACKS", true, 0.7); ui.focus(tF + 4.4, () => ui.el.card("k0"), "k0");
    S.key(tF + 5.2, ["LB"], "GEM PACKS", true, 0.7); ui.focus(tF + 5.2, () => ui.el.card("g0"), "g0");
    S.key(tF + 5.8, ["▶"], "", true, 0.45); ui.focus(tF + 5.8, () => ui.el.card("g1"), "g1");
    S.caption(tF + 6.4, "A = the click", "the price turns into your SelectedBuy and Roblox's prompt takes the pad (A = Buy, B = Cancel)", 2.8);
    S.key(tF + 6.5, ["A"], "BUY", true); ui.buyPress(tF + 6.5, "g1"); ui.promptOpen(tF + 6.62, "g1");
    S.key(tF + 7.7, ["A"], "Buy", true); ui.promptBuy(tF + 7.7); ui.promptClose(tF + 8.35); ui.granted(tF + 8.45, "g1");
    S.caption(tF + 9.9, "B = BACK from anywhere", "the ring fades with the screen", 2.2);
    S.key(tF + 10.3, ["B"], "BACK", true); at(tF + 10.3, () => ui.press.back()); ui.focus(tF + 10.3, () => ui.el.back, null, { hide: true }); ui.close(tF + 10.35);
  });

  // ---------- 5. Phone: the touch row (your D12), extended with the new sections ----------
  K.demo("phone", 20.0, (S) => {
    capTop();
    const d = SH.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9)");
    pic(d.el, "lobby/lobby_polished_phone.jpg", d.W, d.H);
    const ui = SH.build(d.el, { mode: "phone", W: d.W, H: d.H, closed: true });
    const P = (x, y) => [d.x + x * d.zoom, d.y + y * (800 / 507)];
    S.cursor.touch(true);
    S.caption(0.2, "Phone (844 × 390 pt): one row that scrolls sideways (your D12)", "Featured, DAILY DEALS, CRATES & BOOSTS, GEM PACKS, COIN PACKS; text ≥ 14 pt, buttons ≥ 44 pt", 3.0);
    S.cursor.show(0.4, 1300, 700);
    S.tap(1.0, P(548.6, 411.4), null, 550);
    const w = SH.wipe(ui.scr, d.W, d.H, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.caption(3.3, "Tap a price", "a tap is the click: the card presses in, the price turns into your SelectedBuy, Roblox's prompt opens", 2.6);
    S.cursor.show(3.0, ...P(700, 380));
    S.tap(3.6, () => ui.el.buy("d1"), null, 450); ui.select(3.6, "d1");
    buyFlow(S, ui, "d1", 3.62, { cancel: true, wait: 1.1, move: 400 });
    at(5.2, () => ui.select(5.2, null));
    S.caption(6.0, "Swipe to CRATES & BOOSTS", "momentum ease; the ends fade so you know there's more", 2.2);
    S.cursor.down(6.2); S.cursor.move(6.25, P(250, 260), 420); ui.scrollTo(6.25, 980, 700); S.cursor.up(6.7);
    S.caption(8.3, "Buy a crate with gems", "the same confirm with the odds, sized for the phone", 2.8);
    S.tap(8.6, () => ui.el.buy("c1"), null, 450); ui.select(8.6, "c1");
    gemFlow(S, ui, "c1", 8.62, { wait: 1.7, move: 450 });
    at(11.4, () => ui.select(11.4, null));
    S.caption(12.2, "The gem \"+\" jumps to GEM PACKS", "the row scrolls there (0.56 s) and the header pops", 2.6);
    S.tap(12.5, () => ui.el.gemPlus, null, 500); ui.pointAt(12.5, "gems", true);
    S.caption(15.0, "Gift buttons on touch", "58 px (44 pt) squares beside each price", 2.4);
    S.tap(15.3, () => ui.el.gift("g1"), null, 500); ui.giftPress(15.3, "g1"); ui.popOpen(15.42, "gift", "g1");
    S.tap(16.9, () => ui.popEl.cancel, null, 450); ui.popPress(16.9, "cancel"); ui.popClose(17.0);
    S.caption(17.7, "BACK closes", "the cards fold up, the screen fades and its ink dries", 2.0);
    S.tap(18.0, () => ui.el.back, () => ui.press.back(), 500); ui.close(18.05);
  });

  // ---------- 6. Scaling ----------
  K.demo("scaling", 17.2, (S) => {
    capTop();
    const segs = [["pc", "PC · 16:9 · 1920 × 1080: your Figma frame exactly", 0, 3.4], ["ultrawide", "Ultrawide 21:9", 3.4, 6.8],
      ["tablet", "Tablet 4:3 (touch)", 6.8, 10.2], ["phone", "Phone 19.5:9 (touch)", 10.2, 13.6], ["console", "TV / console: 92 % for the safe area", 13.6, 17.2]];
    const caps = {
      pc: ["PC", "the board is 1920 × 1080 at 100 %, centred; the page scrolls down to the packs"],
      ultrawide: ["Ultrawide (your D13)", "the shop stays centred; BACK sticks to the left edge, the coins, gems and scroll bar to the right"],
      tablet: ["Tablet", "the touch row a step bigger (×1.3): ≥ 44 pt buttons"],
      phone: ["Phone", "the touch row scrolls sideways through all five sections; text ≥ 14 pt"],
      console: ["TV", "×0.92 inside the title-safe area; the focus ring and its A / X / Y glyphs"],
    };
    for (const [kind, label, t0, t1] of segs) {
      const wrap = K.h("div", "sh-abs", S.stage); K.box(wrap, 0, 0, 1920, 1080);
      let ui;
      if (kind === "pc") ui = SH.build(wrap, { mode: "pc", closed: true });
      else if (kind === "console") { ui = SH.build(wrap, { mode: "console", closed: true, safeScale: 0.92 }); const s = K.h("div", "sh-safe", wrap); K.box(s, 77, 43, 1766, 994); }
      else ui = inDevice(wrap, kind, label, { closed: true });
      at(t0, () => ui.A.bg.set(1));
      ui.open(t0 + 0.15);
      if (kind === "pc" || kind === "console" || kind === "ultrawide") { ui.scrollTo(t0 + 1.6, 1080, 700); ui.reveal(t0 + 1.8, "gems"); ui.reveal(t0 + 1.95, "coins"); }
      if (kind === "console") ui.focus(t0 + 2.6, () => ui.el.card("g2"), "g2");
      if (kind === "tablet" || kind === "phone") ui.scrollTo(t0 + 1.6, kind === "phone" ? 1500 : 1300, 1000);
      K.onRender((t) => { wrap.style.display = t >= t0 && t < t1 ? "block" : "none"; });
      S.caption(t0 + 0.1, caps[kind][0], caps[kind][1], t1 - t0 - 0.3);
    }
  });

  // ---------- stills ----------
  K.demo("rest_top", 1.5, (S) => { SH.build(S.stage, { mode: "pc" }); });
  K.demo("rest_bottom", 1.5, (S) => { SH.build(S.stage, { mode: "pc", scroll: 1080 }); });
  K.demo("hover_all", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); at(0.2, () => { ui.cards.forEach((c) => c.hoverOn(true)); }); });
  K.demo("clicked", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); at(0.2, () => { ui.nodes.feat.buy.select(true); ui.byKey.d1.buy.select(true); ui.byKey.c1.buy.select(true); ui.byKey.c2.buy.select(true); }); });
  K.demo("owned", 2.4, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); ui.granted(0.2, "d0"); ui.granted(0.2, "feat"); });
  K.demo("gem_confirm", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); ui.select(0.1, "c1"); ui.gemPress(0.2, "c1"); ui.popOpen(0.32, "gems", "c1"); });
  K.demo("gift_picker", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); ui.giftPress(0.2, "d1"); ui.popOpen(0.32, "gift", "d1"); ui.popHot(0.9, 0); });
  K.demo("toast", 1.6, (S) => { const ui = SH.build(S.stage, { mode: "pc" }); ui.toast(0.2, { icon: "items/item_cosmic.png", text: "+1 Cosmic Vault Crate", sub: "added to your Inventory", open: "OPEN" }); });
  K.demo("rest_phone", 1.5, (S) => { SH.build(S.stage, { mode: "phone", W: K.W, H: K.H }); });
  K.demo("rest_phone_crates", 1.5, (S) => { const ui = SH.build(S.stage, { mode: "phone", W: K.W, H: K.H }); ui.scrollTo(0.1, 980, 10); });
  K.demo("rest_phone_packs", 1.5, (S) => { const ui = SH.build(S.stage, { mode: "phone", W: K.W, H: K.H }); ui.scrollTo(0.1, 2400, 10); });
  K.demo("rest_tablet", 1.5, (S) => { inDevice(S.stage, "tablet", "Tablet 4:3 (touch)", {}); });
  K.demo("rest_tv", 1.5, (S) => { SH.build(S.stage, { mode: "console", safeScale: 0.92 }); const s = K.h("div", "sh-safe", S.stage); K.box(s, 77, 43, 1766, 994); });
  K.demo("rest_ultra", 1.5, (S) => { inDevice(S.stage, "ultrawide", "Ultrawide 21:9", {}); });
})();
