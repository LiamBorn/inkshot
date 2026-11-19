// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so a frame is a
// pure function of time. Captions name the motion (PLAN.md §5 / §6). Since the ★ picks (11-04) the grid holds the game's own
// items (D2-D5): 4 crates by value, then 3 consumables, each in one of your five colours, with a demo profile's counts.
(() => {
  const ART = "art/";
  const at = (t, fn) => K.at(t, fn);
  const pic = (parent, file, W, H, blur) => { const im = K.h("img", "fi-img", parent); im.src = ART + file; K.box(im, 0, 0, W, H); im.style.objectFit = "cover";
    if (blur) { im.style.filter = "blur(12px) brightness(.72)"; im.style.transform = "scale(1.04)"; } return im; };
  const inDevice = (stage, kind, label, o = {}) => { const d = FI.device(stage, kind, label); return Object.assign(FI.build(d.el, Object.assign({ mode: kind === "ultrawide" ? "pc" : kind, W: d.W, H: d.H }, o)), { dev: d }); };
  const INV_PC = [850, 990];   // the lobby's INVENTORY tab (LobbyHUDNewPolished); its red "2" badge is in the capture (★ D21)
  const SEL = 1;               // the Koi Crate (x7): the crate your frame's pop-up shows, wearing your Selected look (D27)

  // ---------- 1. PC tour: open from the INVENTORY tab, hover the crates, a crate's pop-up, its buttons, close ----------
  K.demo("tour", 13.2, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = FI.build(S.stage, { mode: "pc", closed: true });
    S.caption(0.2, "Opening the Inventory from the lobby's INVENTORY tab (★ D1)", "your SPAWN wipe plays first, as on every final-look menu since 10-13 (today's minimal inventory skips it)", 2.1);
    S.cursor.show(0.3, 960, 640);
    S.tap(1.15, INV_PC, null, 650);
    const w = FI.wipe(ui.scr, 1920, 1080, 1.25);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.3);
    S.caption(2.4, "M1 · The crates drop in (≈ 0.6 s)", "row by row, 35 ms apart; each green count splat stamps in as its card lands", 2.2);
    S.cursor.show(3.6, 1000, 760);
    S.caption(4.0, "M2 · Hover a crate", "it grows 4 %, the crate lifts 8 px and your Selected look (the halftone) fades in; no ink on hover", 2.6);
    S.hover(4.1, () => ui.el.card(4), null, 450); ui.hoverCard(4.1, 4);
    S.hover(4.6, () => ui.el.card(3), null, 300); ui.hoverCard(4.6, 3);
    S.hover(5.1, () => ui.el.card(2), null, 300); ui.hoverCard(5.1, 2);
    S.hover(5.9, () => ui.el.card(SEL), null, 450); ui.hoverCard(5.9, SEL);
    S.caption(6.75, "M5 · Click a crate: its pop-up grows out of it (★ D6)", "0.24 s, landing on ink in the crate's own colours; 7 Koi Crates = x1, x5 and x7 (your max)", 2.7);
    S.cursor.click(6.7); ui.popOpen(6.7, SEL); ui.hoverCard(6.75, null);
    S.caption(9.55, "M6 · Hover a button = your SelectedBuy", "it turns 2° and its halftone fades in; its splat waits for a click (your 11-04 rule)", 2.2);
    S.hover(7.9, () => ui.el.btn("contents"), null, 600); ui.selectBtn(7.9, "contents");
    S.hover(8.45, () => ui.el.btn("b0"), null, 350); ui.selectBtn(8.45, "b0");
    S.hover(8.95, () => ui.el.btn("b1"), null, 300); ui.selectBtn(8.95, "b1");
    S.hover(9.45, () => ui.el.btn("b2"), null, 300); ui.selectBtn(9.45, "b2");
    S.hover(10.35, () => ui.el.x, () => { ui.selectBtn(10.35, null); ui.hover.x(true); }, 550);
    S.cursor.click(10.7); ui.popClose(10.7); at(10.75, () => ui.hover.x(false));
    S.caption(11.0, "M8 · X closes it back into its crate · M13 · BACK closes the screen", "the X's red splat re-lands, the pop-up shrinks into the card; BACK's red splat lands at its left end", 2.1);
    S.hover(11.75, () => ui.el.back, () => ui.hover.back(true), 650);
    S.cursor.click(12.1); at(12.1, () => { ui.press.back(); ui.hover.back(false); }); ui.close(12.15);
    S.cursor.move(12.6, [960, 640], 500);
  });

  // ---------- 2. The pop-up in detail: only what you can open, CONTENTS, a crate arriving, 10+, Backspace ----------
  K.demo("popup", 17.0, (S) => {
    const ui = FI.build(S.stage, { mode: "pc" });
    S.cursor.show(0.1, 700, 760);
    S.caption(0.2, "The pop-up shows only what you can open (★ D8)", "your 11-04 \"hide until usable\" rule, and today's code: the last button is your max under 10", 2.6);
    S.hover(0.7, () => ui.el.card(2), null, 450); ui.hoverCard(0.7, 2);
    S.cursor.click(1.15); ui.popOpen(1.15, 2); ui.hoverCard(1.2, null);
    S.caption(2.9, "3 Neon Arcade Crates: x1 and x3", "x5 stays hidden until you own 5", 1.8);
    S.hover(3.0, () => ui.el.btn("b1"), null, 550); ui.selectBtn(3.0, "b1");
    S.caption(4.8, "M7 · CONTENTS: what's inside (★ D9)", "each crate's own odds, best first: tier, skins, how many you own, the chance; the bars fill", 2.6);
    S.hover(4.6, () => ui.el.btn("contents"), null, 500); ui.selectBtn(4.6, "contents");
    S.cursor.click(5.0); ui.contents(5.0);
    S.caption(7.5, "CONTENTS again brings the crate back", "a toggle: it stays turned while the list shows", 1.6);
    S.cursor.click(7.6); ui.contents(7.6);
    S.hover(8.7, () => ui.el.x, () => { ui.selectBtn(8.7, null); ui.hover.x(true); }, 500);
    S.cursor.click(9.0); ui.popClose(9.0); at(9.05, () => ui.hover.x(false));
    S.hover(9.7, () => ui.el.card(5), null, 550); ui.hoverCard(9.7, 5);
    S.cursor.click(10.1); ui.popOpen(10.1, 5); ui.hoverCard(10.15, null);
    S.caption(10.4, "A consumable (★ D3): its description where CONTENTS is", "5 Coin Boosts: x1 and x5", 1.4);
    S.caption(11.9, "M12 · A 6th Coin Boost arrives (a weekly quest's reward)", "the count rolls, the row slides over and x6 pops up (UIScale 0 → 1, 0.28 s Back Out)", 2.3);
    ui.gain(12.0, 5, 6);
    S.cursor.click(14.25); ui.popClose(14.25);
    S.hover(14.1, () => ui.el.x, null, 450);
    S.caption(14.4, "12 Cosmic Vault Crates: x1, x5 and x10", "Backspace / B closes the pop-up first, then the screen (★ D17)", 2.4);
    S.hover(14.8, () => ui.el.card(0), null, 500); ui.hoverCard(14.8, 0);
    S.cursor.click(15.2); ui.popOpen(15.2, 0); ui.hoverCard(15.25, null);
    S.key(16.3, ["Backspace"], "Close"); ui.popClose(16.35, false);
  });

  // ---------- 3. Opening: x5 -> today's crate frame (spliced from lobby_minimal) -> back, x7 left -> x1 -> the card leaves ----------
  // open_a + videos/_seg_frame.mp4 (tools/splice_open.sh) + open_b = videos/open.mp4
  // the numbers match the spliced crate frame: 7 Koi Crates, open 5, 2 left; coins 133,711 -> 136,211 (one duplicate +2,500)
  const OPEN = () => { const c = FI.DATA.demo.slice(); c[SEL] = 7; return c; };
  K.demo("open_a", 2.7, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080, true);
    const ui = FI.build(S.stage, { mode: "pc", popup: SEL, counts: OPEN(), coins: 133711 });
    S.cursor.show(0.05, 1090, 800);
    S.caption(0.1, "M9 · Open ×5", "the button squashes, its green splat lands at its left end with 10 drops, and today's spinner shows until the server answers", 2.5);
    S.hover(0.6, () => ui.el.btn("b1"), null, 500); ui.selectBtn(0.6, "b1");
    S.cursor.click(1.3); ui.openCrates(1.3, "b1", 0.3);
    S.cursor.hide(1.9);
  });
  K.demo("open_b", 12.4, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080, true);
    const ui = FI.build(S.stage, { mode: "pc", popup: SEL, counts: OPEN(), coins: 133711, hidden: true });
    ui.returnFrom(0.05, SEL, 2, 2500);
    S.caption(0.2, "M10 · Done: back to the Inventory, the pop-up still on your Koi Crate (★ D11)", "x7 → x2: the row closes up to x1 x2 (x2 is your max now) and the duplicate's +2,500 counts up (no wipe, as today)", 3.0);
    S.cursor.show(1.6, 1100, 760);
    S.hover(3.3, () => ui.el.x, () => ui.hover.x(true), 600);
    S.cursor.click(3.6); ui.popClose(3.6); at(3.65, () => ui.hover.x(false));
    S.hover(4.35, () => ui.el.card(3), null, 550); ui.hoverCard(4.35, 3);
    S.cursor.click(4.75); ui.popOpen(4.75, 3); ui.hoverCard(4.8, null);
    S.caption(4.9, "Your last Street Paint Crate: x1", "", 1.6);
    S.hover(5.9, () => ui.el.btn("b0"), null, 450); ui.selectBtn(5.9, "b0");
    S.cursor.click(6.3); ui.openCrates(6.3, "b0", 0.3);
    S.cursor.hide(6.6);
    // the crate frame plays again (shown above), cut short here
    const cut = K.h("div", "fi-cut", S.stage); K.box(cut, 0, 0, 1920, 1080); cut.style.fontSize = "30px"; cut.textContent = "· today's crate frame plays, as above ·";
    const cA = K.val(0); K.onRender(() => { cut.style.opacity = cA.v; cut.style.display = cA.v > 0.001 ? "flex" : "none"; });
    at(6.75, () => cA.to(1, 150, "outQuad")); at(7.75, () => cA.to(0, 150, "inQuad"));
    ui.returnFrom(7.8, 3, 0, 0);
    S.caption(8.15, "M11 · None left: the pop-up closes and the card leaves (★ D12)", "the card shrinks and fades, its splat dries, and the crates after it slide back one place", 2.6);
    S.cursor.show(10.6, 900, 640);
    S.hover(11.3, () => ui.el.back, () => ui.hover.back(true), 600);
    S.cursor.click(11.65); at(11.65, () => { ui.press.back(); ui.hover.back(false); }); ui.close(11.7);
  });

  // ---------- 4. Console / TV: safe area, focus ring, D-pad, A opens the pop-up (ring on x1), X = CONTENTS, B, B ----------
  K.demo("console", 13.4, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = FI.build(S.stage, { mode: "console", closed: true, safeScale: 0.92 });
    const safe = K.h("div", "fi-safe", S.stage); K.box(safe, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    const sa = K.val(0); K.onRender(() => (safe.style.opacity = sa.v));
    S.tag(0.1, "Gamepad");
    S.caption(0.2, "Console / TV", "INVENTORY with the D-pad + A; the board scales to 92 % so it sits inside the TV-safe area (dashed)", 2.4);
    S.key(0.6, ["A"], "INVENTORY", true);
    const w = FI.wipe(ui.scr, 1920, 1080, 0.8);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    at(w.revealAt + 0.1, () => sa.to(1, 200)); at(w.revealAt + 2.4, () => sa.to(0, 300));
    const tF = w.revealAt + 0.8;
    ui.focus(tF, () => ui.el.card(0), { card: 0 });
    S.caption(tF, "E9 · The ring starts on the first crate (★ D17)", "the D-pad moves it (it glides in 0.12 s); the focused crate wears the hover look", 2.6);
    [[1, "▶"], [2, "▶"], [6, "▼"], [1, "▲"]].forEach(([i, k2], j) => { const tt = tF + 0.55 + 0.5 * j; S.key(tt, [k2], "", true, 0.4); ui.focus(tt, () => ui.el.card(i), { card: i }); });
    const tA = tF + 3.0;
    S.key(tA, ["A"], "Open", true); ui.popOpen(tA, SEL); ui.hoverCard(tA + 0.02, null);
    ui.focus(tA + 0.3, () => ui.el.btn("b0"), { btn: "b0" });
    S.caption(tA + 0.3, "A opens the pop-up; the ring starts on x1", "as your frame shows x1 selected (your SelectedBuy: turned 2°, the halftone)", 2.4);
    S.key(tA + 1.2, ["▶"], "", true, 0.4); ui.focus(tA + 1.2, () => ui.el.btn("b1"), { btn: "b1" });
    S.key(tA + 1.65, ["▶"], "", true, 0.4); ui.focus(tA + 1.65, () => ui.el.btn("b2"), { btn: "b2" });
    S.caption(tA + 2.8, "X = CONTENTS", "the odds list flips in; X again brings the crate back", 2.0);
    S.key(tA + 2.8, ["X"], "CONTENTS", true); ui.contents(tA + 2.8);
    S.key(tA + 4.4, ["X"], "", true, 0.5); ui.contents(tA + 4.4);
    S.caption(tA + 5.2, "B closes the pop-up, then the screen", "the ring goes back to the crate", 2.2);
    S.key(tA + 5.3, ["B"], "Close", true); ui.popClose(tA + 5.3, false); ui.focus(tA + 5.5, () => ui.el.card(SEL), { card: SEL, btn: null });
    S.key(tA + 6.4, ["B"], "BACK", true); at(tA + 6.4, () => ui.press.back()); ui.focus(tA + 6.4, () => ui.el.back, null, false); ui.close(tA + 6.45);
  });

  // ---------- 5. Phone: the touch layout ----------
  const capTop = () => { const c = document.getElementById("caption"); if (c) { c.style.top = "18px"; c.style.bottom = "auto"; } };
  K.demo("phone", 15.0, (S) => {
    capTop();
    const d = FI.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9)");
    pic(d.el, "lobby/lobby_polished_phone.jpg", d.W, d.H);
    const ui = FI.build(d.el, { mode: "phone", W: d.W, H: d.H, closed: true });
    const P = (x, y) => [d.x + x * d.zoom, d.y + y * (800 / 507)];
    S.cursor.touch(true);
    S.caption(0.2, "Phone (844 × 390 pt): the touch layout (★ D15)", "one row of crates that scrolls sideways; names ≥ 14 pt, buttons ≥ 44 pt", 2.8);
    S.cursor.show(0.3, 1300, 700);         // before the tap's move starts (0.4 s), or the show would cancel it
    S.tap(1.0, P(474, 416), null, 550);   // the lobby's INVENTORY tab on the phone capture
    const w = FI.wipe(ui.scr, d.W, d.H, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.caption(3.2, "Swipe to scroll", "it eases out like momentum; the ends fade so you know there's more (your consumables come after the crates)", 2.4);
    S.cursor.show(3.0, ...P(820, 260));
    S.cursor.down(3.5); S.cursor.move(3.55, P(260, 260), 450); ui.scrollTo(3.55, 9999, 750); S.cursor.up(4.05);
    S.cursor.down(4.6); S.cursor.move(4.65, P(860, 260), 420); ui.scrollTo(4.65, 0, 700); S.cursor.up(5.1);
    S.caption(5.6, "Tap a crate: its pop-up, a size up", "no hover on touch; the tap is the press, the pop-up grows out of the crate (×1.14, 44 pt buttons)", 2.6);
    S.tap(5.9, () => ui.el.card(SEL), null, 500); ui.popOpen(5.92, SEL);
    S.tap(8.2, () => ui.el.btn("contents"), null, 500); ui.contents(8.22);
    S.caption(8.3, "CONTENTS", "the odds list at phone size: 16–20 px text", 1.9);
    S.tap(10.0, () => ui.el.btn("contents"), null, 450); ui.contents(10.02);
    S.tap(11.0, () => ui.el.x, null, 500); ui.popClose(11.02);
    S.cursor.down(11.7); S.cursor.move(11.75, P(300, 260), 420); ui.scrollTo(11.75, 9999, 700); S.cursor.up(12.2);
    S.caption(12.6, "BACK closes", "the cards fold up, the screen fades and its ink dries, back to the lobby", 2.0);
    S.tap(13.3, () => ui.el.back, () => ui.press.back(), 550); ui.close(13.35);
  });

  // ---------- 6. Scaling: the same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV ----------
  K.demo("scaling", 15.2, (S) => {
    capTop();
    const segs = [["pc", "PC · 16:9 · 1920 × 1080: your Figma frame exactly", 0, 3.0], ["ultrawide", "Ultrawide 21:9", 3.0, 6.0],
      ["tablet", "Tablet 4:3 (touch)", 6.0, 9.0], ["phone", "Phone 19.5:9 (touch)", 9.0, 12.0], ["console", "TV / console: 92 % for the safe area", 12.0, 15.2]];
    const caps = {
      pc: ["PC", "the board is 1920 × 1080 at 100 %, centred; scale = min(W / 1920, H / 1080)"],
      ultrawide: ["Ultrawide (★ D16)", "the grid stays centred; BACK and Roblox's top bar stick to the left edge, the coins and gems to the right"],
      tablet: ["Tablet", "your 2 × 5 grid at ×0.7 (names 15 px ≈ 14 pt), the pop-up ×1.1"],
      phone: ["Phone", "one row that scrolls sideways (names 20 px ≈ 15 pt), the pop-up ×1.14"],
      console: ["TV", "×0.92 inside the title-safe area; the focus ring and a B glyph on BACK"],
    };
    for (const [kind, label, t0, t1] of segs) {
      const wrap = K.h("div", "fi-abs", S.stage); K.box(wrap, 0, 0, 1920, 1080);
      let ui;
      if (kind === "pc") ui = FI.build(wrap, { mode: "pc", closed: true });
      else if (kind === "console") { ui = FI.build(wrap, { mode: "console", closed: true, safeScale: 0.92 }); const s = K.h("div", "fi-safe", wrap); K.box(s, 77, 43, 1766, 994); }
      else ui = inDevice(wrap, kind, label, { closed: true });
      at(t0, () => ui.A.bg.set(1));
      ui.open(t0 + 0.15);
      ui.popOpen(t0 + 1.3, SEL);
      K.onRender((t) => { wrap.style.display = t >= t0 && t < t1 ? "block" : "none"; });
      S.caption(t0 + 0.1, caps[kind][0], caps[kind][1], t1 - t0 - 0.3);
    }
  });

  // ---------- stills for the page ----------
  // your frame as drawn (x1 on every card, 999,999, the pop-up on the Selected card with x1 in its SelectedBuy): the comparison
  K.demo("figma_compare", 1.2, (S) => { FI.build(S.stage, { mode: "pc", frame: true, popup: SEL }); });
  K.demo("rest_pc", 1.2, (S) => { FI.build(S.stage, { mode: "pc" }); });
  K.demo("rest_noink", 1.2, (S) => { const k = [FI.SPLATS.on, FI.TEX.on]; FI.SPLATS.on = false; FI.TEX.on = false; FI.build(S.stage, { mode: "pc", frame: true, popup: SEL }); FI.SPLATS.on = k[0]; FI.TEX.on = k[1]; });
  // the pop-up at each count (1, 3, 7, 12): only what you can open
  [1, 3, 7, 12].forEach((n) => K.demo("pop_" + n, 1.2, (S) => { const c = FI.DATA.demo.slice(); c[SEL] = n; FI.build(S.stage, { mode: "pc", counts: c, popup: SEL }); }));
  K.demo("pop_dark", 1.2, (S) => { const k = FI.HIDE.on; FI.HIDE.on = false; const c = FI.DATA.demo.slice(); c[SEL] = 3; FI.build(S.stage, { mode: "pc", counts: c, popup: SEL }); FI.HIDE.on = k; });
  // hover and click looks: every button selected / every button clicked (0.15 s after the click)
  K.demo("select_all", 1.4, (S) => { const ui = FI.build(S.stage, { mode: "pc", popup: SEL }); at(0.2, () => Object.values(ui.pop.btns).forEach((b) => b.select(true))); });
  K.demo("click_all", 1.4, (S) => { const ui = FI.build(S.stage, { mode: "pc", popup: SEL }); at(0.2, () => { ["contents", "b0", "b1", "b2"].forEach((k2) => ui.press.btn(k2)); ui.press.back(); }); });
  K.demo("hover_card", 1.2, (S) => { const ui = FI.build(S.stage, { mode: "pc" }); ui.hoverCard(0.1, 3); });
  K.demo("contents", 1.6, (S) => { const ui = FI.build(S.stage, { mode: "pc", popup: SEL }); ui.contents(0.1); });
  K.demo("popopen_mid", 1.2, (S) => { const ui = FI.build(S.stage, { mode: "pc" }); ui.popOpen(0.2, SEL); });
  K.demo("empty", 1.2, (S) => { FI.build(S.stage, { mode: "pc", empty: true }); });
  K.demo("pop_use", 1.2, (S) => { FI.build(S.stage, { mode: "pc", popup: 5 }); });
  K.demo("contents_neon", 1.6, (S) => { const ui = FI.build(S.stage, { mode: "pc", popup: 2 }); ui.contents(0.1); });
  K.demo("rest_phone", 1.2, (S) => { FI.build(S.stage, { mode: "phone", W: K.W, H: K.H }); });
  K.demo("rest_phone_pop", 1.2, (S) => { const ui = FI.build(S.stage, { mode: "phone", W: K.W, H: K.H }); ui.popOpen(0.2, SEL); });
  K.demo("rest_tablet", 1.2, (S) => { inDevice(S.stage, "tablet", "Tablet 4:3 (touch)", {}); });
  K.demo("rest_tablet_pop", 1.2, (S) => { const ui = inDevice(S.stage, "tablet", "Tablet 4:3 (touch)", {}); ui.popOpen(0.1, SEL); });
  K.demo("rest_tv", 1.2, (S) => { FI.build(S.stage, { mode: "console", safeScale: 0.92 }); const s = K.h("div", "fi-safe", S.stage); K.box(s, 77, 43, 1766, 994); });
  K.demo("rest_ultra", 1.2, (S) => { inDevice(S.stage, "ultrawide", "Ultrawide 21:9", {}); });
})();
