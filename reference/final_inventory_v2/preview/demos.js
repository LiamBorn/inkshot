// Demos for PLAN.md -> videos/*.mp4 and page/stills. Each demo builds its scene fresh and schedules every motion with K.at,
// so a frame is a pure function of time. Captions name the motion (PLAN.md §5 / §6). The grid holds everything you own (★ D2):
// crates by value, consumables, then skins and titles newest first; 15 per page on PC (your 5 x 3).
(() => {
  const at = (t, fn) => K.at(t, fn);
  const inDevice = (stage, kind, label, o = {}) => { const d = FI.device(stage, kind, label); return Object.assign(FI.build(d.el, Object.assign({ mode: kind === "ultrawide" ? "pc" : kind, W: d.W, H: d.H }, o)), { dev: d }); };
  const KOI = 1;               // the Koi Crate (x7): the crate your frame's pop-up shows
  const NEW4 = () => ["Koi Pond", "Golden Carp", "Lotus", "Tide"].map((n) => Object.assign({}, FI.SKINS[n]));   // Koi x5, newest (best) first
  // the lobby you open it from (today's LobbyHUDNewPolished bar, PLAY version, from reference/party_ui via crate_opening)
  const lobby = (parent, kind = "pc", W = 1920, H = 1080) => PU.lobby(parent, { kind, W, H });
  const punch = (L, t) => at(t, () => { const ic = L.tabs.inventory.icon; ic.s.set(0.9); ic.s.to(1.12, 90, "outQuad"); ic.s.to(1, 160, "outBack", 90); });

  // ---------- stills for the page and the checks ----------
  K.demo("figma_compare", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "big", frame: true }); });   // your frame with the ★ picks (11-11): page 1 of 3
  K.demo("figma_compare_v1", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "frame", frame: true, pagerText: "30/50" }); });   // your frame before the picks
  K.demo("sel_pop", 1.0, (S) => { const ui = FI.build(S.stage, { mode: "pc", profile: "big" }); ui.hoverCard(0.1, 8); });   // Wildstyle: the Selected pop
  K.demo("pop_koi", 1.4, (S) => { const ui = FI.build(S.stage, { mode: "pc", profile: "big" }); ui.popOpen(0.1, KOI); });
  K.demo("pop_compare", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "frame", frame: true, pagerText: "30/50", popup: KOI }); });
  K.demo("rest_p1", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "big" }); });
  K.demo("rest_p2", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "big", page: 1 }); });
  K.demo("rest_p3", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "big", page: 2 }); });
  K.demo("rest_small", 1, (S) => { FI.build(S.stage, { mode: "pc", profile: "small" }); });
  K.demo("hover_sel", 1.2, (S) => { const ui = FI.build(S.stage, { mode: "pc", profile: "big" }); ui.hoverCard(0.1, 8); });
  K.demo("pop_skin", 1.4, (S) => { const ui = FI.build(S.stage, { mode: "pc", profile: "big" }); ui.popOpen(0.1, 7); });
  K.demo("pop_use", 1.4, (S) => { const ui = FI.build(S.stage, { mode: "pc", profile: "big" }); ui.popOpen(0.1, 5); });
  K.demo("pop_title", 1.4, (S) => { const ui = FI.build(S.stage, { mode: "pc", profile: "big", page: 1 }); ui.popOpen(0.1, ui.find("Inferno")); });
  K.demo("phone_rest", 1, (S) => { inDevice(S.stage, "phone", "Phone · 19.5:9 · 844 × 390 pt", { profile: "big" }); });
  K.demo("tablet_rest", 1, (S) => { inDevice(S.stage, "tablet", "Tablet · 4:3 · 1024 × 768 pt", { profile: "big" }); });
  K.demo("console_rest", 1, (S) => { FI.build(S.stage, { mode: "console", profile: "big", safeScale: 0.92 }); });
  K.demo("empty", 1, (S) => { FI.build(S.stage, { mode: "pc", empty: true }); });

  // ---------- 1. PC tour: INVENTORY → wipe → page 1 drops in → hover → turn pages (›, wheel, wrap) → a crate's pop-up → X → BACK ----------
  K.demo("tour", 17.6, (S) => {
    const L = lobby(S.stage), inv = L.tabs.inventory;
    const ui = FI.build(S.stage, { mode: "pc", profile: "big", closed: true });
    S.caption(0.2, "Open the Inventory from the lobby bar's INVENTORY button (★ D1)", "your SPAWN splat wipe at the 11-06 menu speed (≈ 0.8 s), then page 1 drops in", 2.0);
    S.cursor.show(0.15, 1060, 640);
    S.tap(1.0, [inv.cx, inv.cy], null, 600); punch(L, 1.0);
    const w = FI.wipe(ui.scr, 1920, 1080, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.2);
    S.caption(2.2, "M1 · Page 1 drops in (≈ 0.6 s)", "row by row, 35 ms apart; every card's green count splat stamps in; the pager rises with BACK", 2.0);
    S.cursor.show(2.9, 1250, 1000);
    S.caption(3.5, "M2 · Hover a card: your Selected look", "your slanted, white-outlined Selected card pops up over it (0.22 s Back Out); the card grows 4 %, the item lifts 8 px (no ink)", 2.3);
    S.hover(3.6, () => ui.el.card(1), null, 550); ui.hoverCard(3.6, 1);
    S.hover(4.1, () => ui.el.card(2), null, 300); ui.hoverCard(4.1, 2);
    S.hover(4.6, () => ui.el.card(7), null, 350); ui.hoverCard(4.6, 7);
    S.hover(5.1, () => ui.el.card(8), null, 300); ui.hoverCard(5.1, 8);
    S.caption(6.0, "M16 · Turn the page: ›", "the page strip slides 0.30 s; cards fade at the grid's edges; the count rolls 1/3 → 2/3", 2.2);
    S.hover(6.15, () => ui.el.next, () => { ui.hoverCard(6.15, null); ui.hover.arrow(1, true); }, 600);
    S.cursor.click(6.5); ui.turn(6.5, 1, "click");
    at(7.1, () => ui.hover.arrow(1, false));
    S.cursor.move(7.3, [1180, 760], 500);
    S.caption(8.3, "M17 · Or the mouse wheel: one notch = one page", "page 3 holds the rest, the free slots show their wells; past the last page it wraps to page 1 (★ D11)", 2.6);
    S.key(8.45, ["Wheel ↓"], "Next page"); ui.wheel(8.5, 1);
    S.key(9.75, ["Wheel ↓"], "Next page"); ui.wheel(9.8, 1);
    S.caption(11.05, "M5 · Click a crate: its pop-up grows out of it", "0.24 s on ink in the crate's rarity colours; 7 Koi Crates = x1, x5 and x7", 2.0);
    S.hover(10.75, () => ui.el.card(KOI), null, 600); ui.hoverCard(10.75, KOI);
    S.cursor.click(11.15); ui.popOpen(11.15, KOI); ui.hoverCard(11.2, null);
    S.caption(13.1, "M6 · Hover a button = your SelectedBuy", "it turns 2° and its halftone fades in; its splat waits for a click (your 11-04 rule)", 1.8);
    S.hover(12.6, () => ui.el.btn("b0"), null, 550); ui.selectBtn(12.6, "b0");
    S.hover(13.15, () => ui.el.btn("b1"), null, 350); ui.selectBtn(13.15, "b1");
    S.hover(13.7, () => ui.el.btn("b2"), null, 350); ui.selectBtn(13.7, "b2");
    S.hover(14.55, () => ui.el.x, () => { ui.selectBtn(14.55, null); ui.hover.x(true); }, 550);
    S.cursor.click(14.85); ui.popClose(14.85); at(14.9, () => ui.hover.x(false));
    S.caption(15.1, "M8 · X closes it into its crate · M13 · BACK closes the screen", "BACK's red splat lands at its left end; the page folds up, then everything fades", 2.2);
    S.hover(15.85, () => ui.el.back, () => ui.hover.back(true), 650);
    S.cursor.click(16.2); at(16.2, () => { ui.press.back(); ui.hover.back(false); }); ui.close(16.25);
    S.cursor.move(16.8, [1000, 640], 500);
  });

  // ---------- 2. Pages in detail: the pager's states, ‹ ›, Q / E, the wheel's pace, turning mid-slide, the last page's wells ----------
  K.demo("pages", 14.2, (S) => {
    const ui = FI.build(S.stage, { mode: "pc", profile: "big" });
    S.cursor.show(0.1, 1250, 900);
    S.caption(0.2, "Your pager at rest: ‹ 1/3 › at 35 %, as you drew it", "\"page / pages\" (★ D7); 33 things here = 3 pages of 15 (a full profile is 80 = 6 pages)", 2.4);
    S.caption(2.7, "Hover lights an arrow to full and grows it 6 %; a click lands its pink splat", "the strip slides 0.30 s Cubic Out; the count rolls up for ›, down for ‹", 2.6);
    S.hover(2.8, () => ui.el.next, () => ui.hover.arrow(1, true), 600);
    S.cursor.click(3.2); ui.turn(3.2, 1, "click");
    S.hover(4.2, () => ui.el.prev, () => { ui.hover.arrow(1, false); ui.hover.arrow(-1, true); }, 500);
    S.cursor.click(4.6); ui.turn(4.6, -1, "click");
    at(5.2, () => ui.hover.arrow(-1, false)); S.cursor.move(5.3, [1300, 520], 400);
    S.caption(5.6, "Q / E (PC) and LB / RB (gamepad) turn pages too", "they already reach this screen today (an empty CycleTab hook); the arrow on that side lights for a moment", 2.6);
    S.key(5.75, ["E"], "Next page"); ui.turn(5.8, 1, "key");
    S.key(6.55, ["E"], "Next page"); ui.turn(6.6, 1, "key");
    S.key(7.35, ["E"], "Next page"); ui.turn(7.4, 1, "key");
    S.caption(8.4, "M17 · The wheel: one page per notch, at most one per 0.18 s", "a fast spin still moves page by page; the 2nd notch here comes too soon and is ignored", 2.4);
    S.key(8.55, ["Wheel ↓"], "×2 quickly"); ui.wheel(8.6, 1); ui.wheel(8.7, 1);
    S.key(9.55, ["Wheel ↑"], "Back"); ui.wheel(9.6, -1);
    S.caption(10.9, "Turning again while it slides just retargets the strip", "two quick clicks on ›: 1/3 → 2/3 → 3/3, no queue, no jump; page 3's free slots show their wells", 2.6);
    S.hover(10.9, () => ui.el.next, () => ui.hover.arrow(1, true), 550);
    S.cursor.click(11.2); ui.turn(11.2, 1, "click"); S.cursor.click(11.38); ui.turn(11.38, 1, "click");
    at(12.0, () => ui.hover.arrow(1, false)); S.cursor.move(12.3, [1380, 560], 500);
  });

  // ---------- 3. Every kind of pop-up: a crate (CONTENTS), a boost (USE, one arrives), a skin (INSPECT / EQUIP), a title ----------
  K.demo("popup", 17.4, (S) => {
    const ui = FI.build(S.stage, { mode: "pc", profile: "big" });
    S.cursor.show(0.1, 700, 1000);
    S.caption(0.2, "A crate: only the amounts you can open (11-04 D8)", "3 Neon Arcade Crates = x1 and x3; x5 waits until you own 5", 1.9);
    S.hover(0.7, () => ui.el.card(2), null, 450); ui.hoverCard(0.7, 2);
    S.cursor.click(1.1); ui.popOpen(1.1, 2); ui.hoverCard(1.15, null);
    S.caption(2.35, "Just the amounts, centred in the pop-up", "CONTENTS and its odds list are removed at your request (11-11); hover = your SelectedBuy", 2.3);
    S.hover(2.6, () => ui.el.btn("b0"), null, 450); ui.selectBtn(2.6, "b0");
    S.hover(3.4, () => ui.el.btn("b1"), null, 400); ui.selectBtn(3.4, "b1");
    S.hover(5.0, () => ui.el.x, () => { ui.selectBtn(5.0, null); ui.hover.x(true); }, 450);
    S.cursor.click(5.25); ui.popClose(5.25); at(5.3, () => ui.hover.x(false));
    S.caption(5.75, "A boost: its description where CONTENTS is, then USE x1 / x5", "M12 · a 6th Coin Boost arrives (a weekly quest): the count rolls, the row slides, x6 pops up", 2.6);
    S.hover(5.7, () => ui.el.card(5), null, 400); ui.hoverCard(5.7, 5);
    S.cursor.click(6.0); ui.popOpen(6.0, 5); ui.hoverCard(6.05, null);
    ui.gain(7.1, 5, 6);
    S.hover(8.35, () => ui.el.x, () => ui.hover.x(true), 450);
    S.cursor.click(8.6); ui.popClose(8.6); at(8.65, () => ui.hover.x(false));
    S.caption(9.1, "A skin (★ D17): INSPECT and EQUIP", "INSPECT opens today's try-out room; EQUIP wears it on its gun: the label rolls to EQUIPPED, the card says so", 2.7);
    S.hover(9.05, () => ui.el.card(7), null, 450); ui.hoverCard(9.05, 7);
    S.cursor.click(9.4); ui.popOpen(9.4, 7); ui.hoverCard(9.45, null);
    S.hover(10.4, () => ui.el.btn("contents"), null, 450); ui.selectBtn(10.4, "contents");
    S.hover(10.95, () => ui.el.btn("equip"), null, 400); ui.selectBtn(10.95, "equip");
    S.cursor.click(11.3); ui.equip(11.3);
    S.caption(12.3, "Backspace / B closes the pop-up first, then the screen", "", 1.1);
    S.key(12.4, ["Backspace"], "Close"); ui.popClose(12.45, false);
    S.caption(13.55, "A title (page 2): PREVIEW and EQUIP", "titles get their first menu here (today only the admin command equips one)", 2.4);
    S.hover(13.3, () => ui.el.next, () => ui.hover.arrow(1, true), 500);
    S.cursor.click(13.55); ui.turn(13.55, 1, "click"); at(13.9, () => ui.hover.arrow(1, false));
    const inf = ui.find("Inferno");
    S.hover(14.5, () => ui.el.card(inf), null, 500); ui.hoverCard(14.5, inf);
    S.cursor.click(14.8); ui.popOpen(14.8, inf); ui.hoverCard(14.85, null);
    S.hover(16.0, () => ui.el.btn("equip"), null, 450); ui.selectBtn(16.0, "equip");
    S.cursor.click(16.35); ui.equip(16.35);
  });

  // ---------- 4. Opening: Koi x5 → the crate opening (your 11-11 crate plan) → back on the pop-up → page 2 opens ----------
  // (a 13-thing profile, one page, "1/1"; the four new skins fill page 1 and push two cards onto a new page 2)
  K.demo("open", 19.4, (S) => {
    const sc = CO.scene(S.stage, { kind: "pc", W: 1920, H: 1080, hudHidden: true });
    const ui = FI.build(S.stage, { mode: "pc", profile: "small", coins: 151009 });
    S.cursor.show(0.1, 900, 1000);
    S.caption(0.2, "One page: 13 things, the pager says 1/1 and its arrows wait (★ D9)", "click your Koi Crate (x7)", 1.8);
    S.hover(0.9, () => ui.el.card(KOI), null, 600); ui.hoverCard(0.9, KOI);
    S.cursor.click(1.3); ui.popOpen(1.3, KOI); ui.hoverCard(1.35, null);
    const press = 2.75;
    S.caption(2.2, "M9 · Open x5", "the button's green splat lands with 10 drops; at the server's OK the Inventory fades and the crate opening starts", 2.0);
    S.hover(2.35, () => ui.el.btn("b1"), null, 450); ui.selectBtn(2.35, "b1");
    S.cursor.click(press); ui.openCrates(press, "b1", CO.T.ok);
    S.cursor.hide(press + 0.35);
    const t0 = press + CO.T.ok + CO.T.lead;
    const show = CO.burst(sc, t0, CO.KOI5, { crate: CO.KOI });
    CO.hint(sc, t0 + 0.2, show.times.holdEnd);
    const tt = show.times;
    S.caption(t0 + 0.3, "Your 11-11 crate opening (its own plan)", "the real 3-D Koi chests appear on the ground, open one by one, each card over its crate", Math.min(3.2, tt.holdEnd - t0 - 0.6));
    S.caption(tt.holdEnd + 0.05, "Pulled into INVENTORY", "the bar comes back; each card dives into the INVENTORY button; Bamboo was a duplicate: +2,500", 1.6);
    const back = tt.end;
    ui.returnFrom(back, KOI, 2, 2500, NEW4());
    S.caption(back + 0.1, "M10 · Back on the pop-up: x7 → x2", "the row closes up to x1 x2; the refund counts up; page 1 filled up, so page 2 opens: 1/1 → 1/2 and the arrows pop in (★ D9)", 2.9);
    S.cursor.show(back + 0.6, 1150, 900);
    S.hover(back + 2.0, () => ui.el.x, () => ui.hover.x(true), 600);
    S.cursor.click(back + 2.3); ui.popClose(back + 2.3); at(back + 2.35, () => ui.hover.x(false));
    S.caption(back + 2.55, "The new skins sit first, right after the boosts (★ D18), and shine once (★ D16)", "no NEW badge; Koi Pond, Golden Carp, Lotus, Tide", 2.2);
    S.hover(back + 4.4, () => ui.el.next, () => ui.hover.arrow(1, true), 650);
    S.cursor.click(back + 4.75); ui.turn(back + 4.75, 1, "click"); at(back + 5.3, () => ui.hover.arrow(1, false));
    S.caption(back + 4.85, "Page 2: the two cards that moved over, then wells", "", 1.5);
    S.hover(back + 6.05, () => ui.el.back, () => ui.hover.back(true), 700);
    S.cursor.click(back + 6.4); at(back + 6.4, () => { ui.press.back(); ui.hover.back(false); }); ui.close(back + 6.45);
  });

  // ---------- 5. Console / TV: 92 % safe area, the ring, ▶ past the edge turns the page, RB / LB, A → pop-up (ring on x1), X, B, B ----------
  K.demo("console", 14.6, (S) => {
    const L = lobby(S.stage, "tv"), inv = L.tabs.inventory;
    const ui = FI.build(S.stage, { mode: "console", profile: "big", closed: true, safeScale: 0.92 });
    const safe = K.h("div", "fi-safe", S.stage); K.box(safe, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    const sa = K.val(0); K.onRender(() => (safe.style.opacity = sa.v));
    S.tag(0.1, "Gamepad");
    S.caption(0.2, "Console / TV", "A on INVENTORY; the board is 92 % so it sits inside the TV-safe area (dashed)", 1.9);
    S.key(0.8, ["A"], "Inventory", true); punch(L, 0.85);
    const w = FI.wipe(ui.scr, 1920, 1080, 0.9);
    at(w.coverAt, () => { ui.A.bg.set(1); sa.to(1, 200); });
    ui.open(w.revealAt + 0.05);
    ui.focusCard(w.revealAt + 0.55, 0);
    S.caption(2.2, "M15 · The ring starts on the first card", "◀ ▶ ▲ ▼ move it; ▶ from a row's last card turns the page and lands on the next page's first column", 2.4);
    [1, 2, 3, 4].forEach((c, j) => { S.key(2.6 + 0.4 * j, ["▶"], "", true, 0.35); ui.focusCard(2.65 + 0.4 * j, c); });
    S.key(4.25, ["▶"], "Next page", true, 0.6); ui.turn(4.3, 1, "pad"); ui.focusCard(4.31, 15, 300);
    S.caption(4.9, "RB / LB turn pages; the ring keeps its place on the page", "page 3 → back to page 1 with LB, LB", 2.2);
    S.key(5.3, ["RB"], "Next page", true); ui.turn(5.35, 1, "pad"); ui.focusCard(5.36, 30, 300);
    S.key(6.2, ["LB"], "Previous", true); ui.turn(6.25, -1, "pad"); ui.focusCard(6.26, 15, 300);
    S.key(7.0, ["LB"], "Previous", true); ui.turn(7.05, -1, "pad"); ui.focusCard(7.06, 0, 300);
    S.key(7.8, ["▶"], "", true, 0.35); ui.focusCard(7.85, KOI);
    S.caption(8.3, "A opens the pop-up with the ring on x1 (11-04 D17)", "◀ ▶ move between the amounts; B closes the pop-up first, then the screen", 2.6);
    S.key(8.6, ["A"], "Open", true); ui.popOpen(8.65, KOI); ui.focus(8.95, () => ui.btnXY("b0"), { btn: "b0" });
    S.key(9.7, ["▶"], "", true, 0.35); ui.focus(9.75, () => ui.btnXY("b1"), { btn: "b1" });
    S.key(10.4, ["▶"], "", true, 0.35); ui.focus(10.45, () => ui.btnXY("b2"), { btn: "b2" });
    S.key(11.6, ["B"], "Close", true); ui.popClose(11.65, false); ui.focusCard(11.9, KOI);
    S.key(12.8, ["B"], "Back", true); at(12.85, () => { ui.press.back(); sa.to(0, 300, "inQuad", 300); }); ui.ring(12.85, false); ui.close(12.9);
  });

  // ---------- 6. Phone: tap INVENTORY, one row of 5 per page, swipe (the strip follows your finger), tap a card, tap outside, BACK ----------
  K.demo("phone", 15.4, (S) => {
    const d = FI.device(S.stage, "phone", "Phone · 19.5:9 · 844 × 390 pt");
    const L = lobby(d.el, "phone", d.W, d.H), inv = L.tabs.inventory;
    const ui = FI.build(d.el, { mode: "phone", W: d.W, H: d.H, profile: "big", closed: true });
    const P = (x, y) => [d.x + x * d.zoom, d.y + y * d.zoom];
    S.cursor.touch(true);
    S.caption(0.2, "Phone: one row of 5 per page (★ D15)", "names ≥ 14 pt (two lines when long), no subtitles; the pager's arrows are 46 pt taps", 2.3);
    S.cursor.show(0.15, ...P(700, 300));
    S.tap(1.0, P(inv.cx, inv.cy), null, 600); punch(L, 1.0);
    const w = FI.wipe(ui.scr, d.W, d.H, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.caption(2.6, "M18 · Swipe: the page follows your finger, then turns", "let go past 18 % of a page (or flick) and it turns in 0.26 s; less and it settles back", 2.6);
    // swipe 1: drag left 420 px in 0.35 s, flick → page 2
    S.cursor.move(2.75, P(820, 220), 400); S.cursor.down(3.2);
    ui.drag(3.2, -420, 350); S.cursor.move(3.2, P(400, 228), 350); S.cursor.up(3.58); ui.release(3.58, 1);
    // swipe 2: a short one (120 px) that settles back
    S.cursor.move(4.2, P(780, 230), 350); S.cursor.down(4.6);
    ui.drag(4.6, -120, 260); S.cursor.move(4.6, P(660, 232), 260); S.cursor.up(4.9); ui.release(4.9, 0);
    S.caption(5.15, "A short drag settles back", "", 1.0);
    // swipe 3: → page 3
    S.cursor.move(5.6, P(820, 226), 350); S.cursor.down(6.0);
    ui.drag(6.0, -460, 330); S.cursor.move(6.0, P(360, 232), 330); S.cursor.up(6.36); ui.release(6.36, 1);
    S.caption(7.0, "Or tap ‹ ›", "", 1.0);
    S.tap(7.4, () => ui.el.prev, () => ui.turn(7.4, -1, "click"), 500);
    S.tap(8.5, () => ui.el.prev, () => ui.turn(8.5, -1, "click"), 450);
    S.caption(9.2, "Tap a card: its pop-up (× 1.14, buttons ≥ 44 pt)", "a tap outside closes it (11-04 D32)", 2.4);
    S.tap(9.6, () => ui.el.card(KOI), () => ui.popOpen(9.6, KOI), 600);
    S.tap(11.6, P(80, 300), () => ui.popClose(11.6, false), 600);
    S.tap(13.2, () => ui.el.back, () => { ui.press.back(); ui.close(13.25); }, 650);
  });

  // ---------- 7. Scaling: the same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV ----------
  K.demo("scaling", 15.4, (S) => {
    const seg = (t0, t1, kind, label, o = {}) => {
      const hold = K.h("div", "fi-abs", S.stage); K.box(hold, 0, 0, 1920, 1080);
      const a = K.val(t0 === 0 ? 1 : 0); K.onRender(() => { hold.style.opacity = a.v; hold.style.visibility = a.v > 0.003 ? "visible" : "hidden"; });
      if (t0 > 0) at(t0, () => a.to(1, 220, "outQuad"));
      at(t1 - 0.22, () => a.to(0, 220, "inQuad"));
      let ui;
      if (kind === "pc" || kind === "console") { ui = FI.build(hold, Object.assign({ mode: kind, profile: "big" }, kind === "console" ? { safeScale: 0.92 } : {}));
        const l = K.h("div", "fi-devlabel", hold); l.textContent = label; K.box(l, 0, 1046, 1920, 30); l.style.textAlign = "center"; l.style.color = "#fff"; l.style.textShadow = "0 2px 6px #000"; }
      else ui = inDevice(hold, kind, label, { profile: "big" });
      ui.turn(t0 + 1.0, 1, o.key || "click"); ui.turn(t0 + 2.0, -1, o.key || "click");
      return ui;
    };
    seg(0, 3.1, "pc", "PC · 16:9 · 1920 × 1080 · your frame at 100 %");
    seg(3.0, 6.1, "ultrawide", "Ultrawide · 21:9 · BACK and the top bar pinned left, the coins right (11-04 D16)");
    seg(6.0, 9.1, "tablet", "Tablet · 4:3 · 5 × 2 per page (★ D15)");
    seg(9.0, 12.1, "phone", "Phone · 19.5:9 · one row of 5 per page (★ D15)");
    seg(12.0, 15.4, "console", "TV · board × 0.92 for the safe area · LB / RB beside the pager", { key: "pad" });
  });
})();
