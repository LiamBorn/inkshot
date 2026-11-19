// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so a frame
// is a pure function of time. Values are the plan's data (PLAN.md §4); captions name the motion (PLAN.md §5 / §6).
(() => {
  const ART = "art/";
  const at = (t, fn) => K.at(t, fn);
  const pic = (parent, file, W, H) => { const im = K.h("img", "ms-img", parent); im.src = ART + file; K.box(im, 0, 0, W, H); im.style.objectFit = "cover"; return im; };
  const inDevice = (stage, kind, label, o = {}) => { const d = MS.device(stage, kind, label); return MS.build(d.el, Object.assign({ mode: kind === "ultrawide" ? "pc" : kind, W: d.W, H: d.H }, o)); };
  const PASS_PC = [1196, 985];   // the lobby's PASS tab (LobbyHUDNewPolished)
  // ★ D18: PASS gets the lobby's red count badge (1 challenge + 2 tiers to claim), where the other tabs carry theirs
  const badge = (parent, x, y, d, n) => { const b = K.h("div", "ms-badge", parent); K.box(b, x - d / 2, y - d / 2, d, d); b.style.fontSize = d * 0.68 + "px"; b.textContent = n; return b; };

  // ---------- 1. PC tour: open from the lobby's PASS tab, hover, REWARDS / CHALLENGES, close ----------
  K.demo("tour", 12.6, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    badge(S.stage, 1250, 961, 30, "3");
    const ui = MS.build(S.stage, { mode: "pc", page: 1, closed: true });
    S.caption(0.2, "Opening Missions from the lobby's PASS tab (★ D1)", "PASS wears a red count of what you can claim (★ D18); your SPAWN wipe plays first, as since 10-13", 2.1);
    S.cursor.show(0.3, 960, 640);
    S.tap(1.15, PASS_PC, null, 650);
    const w = MS.wipe(ui.scr, 1920, 1080, 1.25);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.3);
    S.caption(2.4, "M1 · The screen drops in (≈ 0.75 s)", "the panel slides in, the ring sweeps to 18/19, the rows drop in 35 ms apart, the bars fill", 2.3);
    S.cursor.show(4.1, 1300, 760);
    S.caption(4.7, "M4 · Hover", "rows lighten; buttons grow 5 % and their glow brightens (0.1 s). No ink on hover: a splat only comes with a click", 2.3);
    S.hover(4.7, () => ui.row(4).el, () => ui.hover.row(4, true), 450); at(5.05, () => ui.hover.row(4, false));
    S.hover(5.1, () => ui.row(5).el, () => ui.hover.row(5, true), 300); at(5.45, () => ui.hover.row(5, false));
    S.hover(5.75, () => ui.row(2).claim.el, () => { ui.hover.row(2, true); ui.hover.claim(2, true); }, 450);
    at(6.45, () => { ui.hover.row(2, false); ui.hover.claim(2, false); });
    S.caption(7.0, "M2 · REWARDS ⇄ CHALLENGES", "the content swaps at once, the new rows drop in, and the tab's splat lands on the new tab", 2.6);
    S.hover(7.05, () => ui.el.sub(0), () => ui.hover.sub(0, true), 500);
    S.tap(7.45, () => ui.el.sub(0), () => { ui.press.sub(0); ui.hover.sub(0, false); }, 100); ui.subTo(7.47, 0);
    S.tap(8.75, () => ui.el.sub(1), () => ui.press.sub(1), 450); ui.subTo(8.77, 1);
    S.caption(9.7, "M9 · Closing: BACK, B or Backspace", "the list folds up from the bottom, then the screen fades out (no wipe on close)", 2.4);
    S.hover(10.1, () => ui.el.back, () => ui.hover.back(true), 650);
    S.cursor.click(10.55); at(10.55, () => { ui.press.back(); ui.hover.back(false); }); ui.close(10.6);
    S.cursor.move(11.4, [960, 640], 700);
  });

  // ---------- 2. Claim, RESET, timers, a REWARDS tier ----------
  K.demo("claim", 16.8, (S) => {
    const ui = MS.build(S.stage, { mode: "pc", page: 1 });
    S.cursor.show(0.2, 1400, 800);
    S.caption(0.3, "M6 · Claiming a finished challenge (★ D3)", "CLAIM squashes and its green splat lands again, the rewards fly to your gems and coins, and the counters count up", 3.1);
    S.hover(1.0, () => ui.row(2).claim.el, () => { ui.hover.row(2, true); ui.hover.claim(2, true); }, 600);
    S.cursor.click(1.5); ui.claim(1.5, 2); at(1.7, () => ui.hover.row(2, false));
    S.caption(3.5, "Your track moves", "the ring fills to 19/19, the pill counts up, 3 Rewards Claimable! — and SPECIAL counts the claim (1/3)", 1.35);
    S.caption(4.95, "M11 · A mission is done: its CLAIM pops up (D25)", "CLAIMs stay hidden until a mission is done; then the chips make room and CLAIM pops up (its splat waits for a click)", 1.5);
    ui.complete(5.0, 4);
    S.hover(5.75, () => ui.row(4).claim.el, () => { ui.hover.row(4, true); ui.hover.claim(4, true); }, 380);
    at(6.25, () => { ui.hover.row(4, false); ui.hover.claim(4, false); });
    S.caption(6.5, "RESET (★ D4): one free redraw a day", "the first press turns it red, SURE? (2 s), and its splat is red too; the second flips your unfinished challenges", 3.3);
    S.hover(6.7, () => ui.el.reset, () => ui.hover.reset(true), 450);
    S.cursor.click(7.0); ui.resetArm(7.0);
    S.cursor.click(7.8); ui.resetGo(7.8); at(8.0, () => ui.hover.reset(false));
    S.caption(8.9, "E5 · Used for today", "a third press shakes RESET (±7 px) and splats in its own dark; it wakes up at the daily reset", 1.1);
    S.cursor.click(9.2); ui.resetDeny(9.2);
    S.caption(10.0, "M7 · The timers roll each minute", "the old time slides up and out, the new one slides in", 1.6);
    ui.tick(10.2, "daily", "19H 13M"); ui.tick(10.25, "reset", "19H 13M");
    S.caption(11.8, "REWARDS: claiming a tier (★ D6)", "a stand-in drawn in the challenge row style until you design this tab in Figma", 2.9);
    S.tap(11.7, () => ui.el.sub(0), () => ui.press.sub(0), 650); ui.subTo(11.72, 0);
    S.hover(12.8, () => ui.row(4, 0).claim.el, () => ui.hover.claim(4, true, 0), 500);
    S.cursor.click(13.2); ui.claim(13.2, 4, 0, { track: true });
    S.caption(14.7, "The \"+\" tiles (★ D16)", "today's \"Soon!\" bubble until a coin and gem store exists", 1.9);
    S.hover(15.0, () => ui.el.coinPlus, () => ui.hover.plus("coin", true), 600);
    S.cursor.click(15.3); ui.soon(15.3, "coin"); at(15.6, () => ui.hover.plus("coin", false));
  });

  // ---------- 3. Console / TV: safe area, focus ring, D-pad, A, LB / RB, X, B ----------
  K.demo("console", 13.8, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    badge(S.stage, 1250, 961, 30, "3");
    const ui = MS.build(S.stage, { mode: "console", page: 1, closed: true, safeScale: 0.92 });
    const safe = K.h("div", "ms-safe", S.stage); K.box(safe, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    const sa = K.val(0); K.onRender(() => (safe.style.opacity = sa.v));
    S.tag(0.1, "Gamepad");
    S.caption(0.2, "Console / TV", "PASS with the D-pad + A; the board scales to 92 % so it sits inside the TV-safe area (dashed)", 2.6);
    S.key(0.6, ["A"], "PASS", true);
    const w = MS.wipe(ui.scr, 1920, 1080, 0.8);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    at(w.revealAt + 0.1, () => sa.to(1, 200)); at(w.revealAt + 2.4, () => sa.to(0, 300));
    const tF = w.revealAt + 0.9;
    ui.focus(tF, () => ui.row(2).claim.el);
    S.caption(tF, "E9 · The focus ring starts on the first CLAIM (★ D12)", "the D-pad moves it (it glides in 0.12 s), A presses, and glyphs show the shortcuts", 3.0);
    S.key(tF + 1.0, ["▼"], "", true, 0.45); ui.focus(tF + 1.0, () => ui.row(3).el);
    S.key(tF + 1.45, ["▼"], "", true, 0.45); ui.focus(tF + 1.45, () => ui.row(4).el);
    S.key(tF + 1.9, ["▲"], "", true, 0.45); ui.focus(tF + 1.9, () => ui.row(3).el);
    S.key(tF + 2.35, ["▲"], "", true, 0.45); ui.focus(tF + 2.35, () => ui.row(2).claim.el);
    S.key(tF + 2.9, ["A"], "CLAIM", true); ui.claim(tF + 2.9, 2);
    S.caption(tF + 4.4, "LB / RB switch REWARDS ⇄ CHALLENGES", "the ring jumps to the first thing on the new tab", 2.2);
    S.key(tF + 4.6, ["LB"], "REWARDS", true); ui.subTo(tF + 4.6, 0); ui.focus(tF + 4.95, () => ui.row(4, 0).claim.el);
    S.key(tF + 5.9, ["RB"], "CHALLENGES", true); ui.subTo(tF + 5.9, 1); ui.focus(tF + 6.25, () => ui.row(3).el);
    S.caption(tF + 6.8, "X = RESET, B = BACK", "X twice redraws (SURE? first); B closes from anywhere", 2.5);
    S.key(tF + 7.1, ["X"], "RESET", true); ui.focus(tF + 7.1, () => ui.el.reset); ui.resetArm(tF + 7.1);
    S.key(tF + 7.8, ["X"], "SURE?", true); ui.resetGo(tF + 7.8);
    S.key(tF + 9.3, ["B"], "BACK", true); at(tF + 9.3, () => ui.press.back()); ui.focus(tF + 9.3, () => ui.el.back, false); ui.close(tF + 9.35);
  });

  // ---------- 4. Phone: the touch layout ----------
  // captions go to the top where a device frame's label sits at the bottom
  const capTop = () => { const c = document.getElementById("caption"); if (c) { c.style.top = "18px"; c.style.bottom = "auto"; } };
  K.demo("phone", 15.6, (S) => {
    capTop();
    const d = MS.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9)");
    pic(d.el, "lobby/lobby_polished_phone.jpg", d.W, d.H);
    badge(d.el, 753, 395, 25, "3");
    const ui = MS.build(d.el, { mode: "phone", W: d.W, H: d.H, page: 1, closed: true });
    const P = (x, y) => [d.x + x * d.zoom, d.y + y * (800 / 507)];
    S.cursor.touch(true);
    S.caption(0.2, "Phone (844 × 390 pt): the touch layout (★ D10)", "the same art re-flowed: rows ≈ 63 pt tall, text ≥ 14 pt, every button ≥ 44 pt", 3.0);
    S.cursor.show(0.4, 1300, 700);
    S.tap(1.0, P(713, 412), null, 550);
    const w = MS.wipe(ui.scr, d.W, d.H, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.caption(3.3, "Tap CLAIM", "a tap is the press (no hover on touch): squash, its green splat lands again, the rewards fly up to your counters", 2.6);
    S.cursor.show(3.0, ...P(820, 380));
    S.tap(3.6, () => ui.row(2).claim.el, null, 450); ui.claim(3.6, 2);
    S.caption(6.2, "Swipe to scroll", "it eases out like momentum; the top and bottom edges fade so you know there's more", 2.4);
    S.cursor.down(6.3); S.cursor.move(6.35, P(780, 160), 420); ui.scrollTo(6.35, 9999, 700); S.cursor.up(6.8);
    S.cursor.move(7.3, P(780, 200), 300); S.cursor.down(7.6); S.cursor.move(7.65, P(780, 460), 420); ui.scrollTo(7.65, 0, 700); S.cursor.up(8.1);
    S.caption(8.8, "Tabs and RESET", "each tap pops and lands the button's splat in the button's colour; a tab's lands on the new tab", 2.7);
    S.tap(9.2, () => ui.el.sub(0), () => ui.press.sub(0), 500); ui.subTo(9.22, 0);
    S.tap(10.2, () => ui.el.sub(1), () => ui.press.sub(1), 450); ui.subTo(10.22, 1);
    S.tap(11.2, () => ui.el.reset, null, 500); ui.resetArm(11.2);
    S.tap(11.9, () => ui.el.reset, null, 150); ui.resetGo(11.9);
    S.caption(13.2, "BACK closes", "the list folds up, the screen fades and its ink dries, back to the lobby", 2.2);
    S.tap(13.6, () => ui.el.back, () => ui.press.back(), 550); ui.close(13.65);
  });

  // ---------- 5. Scaling: the same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV ----------
  K.demo("scaling", 15.2, (S) => {
    capTop();
    const segs = [["pc", "PC · 16:9 · 1920 × 1080: your Figma frame exactly", 0, 3.0], ["ultrawide", "Ultrawide 21:9", 3.0, 6.0],
      ["tablet", "Tablet 4:3 (touch)", 6.0, 9.0], ["phone", "Phone 19.5:9 (touch)", 9.0, 12.0], ["console", "TV / console: 92 % for the safe area", 12.0, 15.2]];
    const caps = {
      pc: ["PC", "the board is 1920 × 1080 at 100 %, centred; scale = min(W / 1920, H / 1080)"],
      ultrawide: ["Ultrawide (★ D11)", "the left panel sticks to the left edge, the coins to the top right; the list stays centred"],
      tablet: ["Tablet", "the touch layout: wider panel, 92 px rows, ≥ 44 pt buttons"],
      phone: ["Phone", "the touch layout: the list scrolls, text ≥ 14 pt"],
      console: ["TV", "×0.92 inside the title-safe area; glyphs on LB / RB / X / B; the panel still reaches the screen edge"],
    };
    for (const [kind, label, t0, t1] of segs) {
      const wrap = K.h("div", "ms-abs", S.stage); K.box(wrap, 0, 0, 1920, 1080);
      let ui;
      if (kind === "pc") ui = MS.build(wrap, { mode: "pc", page: 1, closed: true });
      else if (kind === "console") { ui = MS.build(wrap, { mode: "console", page: 1, closed: true, safeScale: 0.92 }); const s = K.h("div", "ms-safe", wrap); K.box(s, 77, 43, 1766, 994); }
      else ui = inDevice(wrap, kind, label, { page: 1, closed: true });
      at(t0, () => ui.A.bg.set(1));
      ui.open(t0 + 0.15);
      K.onRender((t) => { wrap.style.display = t >= t0 && t < t1 ? "block" : "none"; });
      S.caption(t0 + 0.1, caps[kind][0], caps[kind][1], t1 - t0 - 0.3);
    }
  });

  // ---------- stills for the page ----------
  // every bar button clicked at once, 0.12 s later: the click splats at the left ends (the user's 11-04 ask), and the
  // same moment with MS.CLICK.left = false (the centred splats it replaced)
  const pressAll = (S, left) => { const keep = MS.CLICK.left; MS.CLICK.left = left; const ui = MS.build(S.stage, { mode: "pc", page: 1 });
    at(0.2, () => { ui.press.sub(0); ui.press.daily(); ui.press.reset(); ui.press.back(); ui.press.claim(2); }); at(0.25, () => { MS.CLICK.left = keep; }); };
  K.demo("press_all", 1.2, (S) => pressAll(S, true));
  // every button selected at once (mouse over / pad focus), 0.9 s later: each wears its splat at the left end ("+" centred)
  K.demo("select_all", 1.4, (S) => { const ui = MS.build(S.stage, { mode: "pc", page: 1 });
    at(0.2, () => { ui.hover.sub(0, true); ui.hover.reset(true); ui.hover.back(true); ui.hover.claim(2, true); ui.hover.plus("coin", true); ui.hover.plus("gem", true); }); });
  // the latest look (the user, 11-04): every button hovered at once shows no ink (grow + glow only), 0.9 s later ...
  K.demo("hover_all", 1.4, (S) => { const ui = MS.build(S.stage, { mode: "pc", page: 1 });
    at(0.2, () => { ui.hover.sub(0, true); ui.hover.reset(true); ui.hover.back(true); ui.hover.daily(true); ui.hover.claim(2, true); ui.hover.plus("coin", true); ui.hover.plus("gem", true); }); });
  // ... and every button clicked at once, 0.3 s later: each splat in its own button's colour (RESET's first press = red SURE?)
  K.demo("click_all", 1.2, (S) => { const ui = MS.build(S.stage, { mode: "pc", page: 1 });
    at(0.2, () => { ui.press.sub(1); ui.press.daily(); ui.press.back(); ui.press.claim(2); ui.press.plus("coin"); ui.press.plus("gem"); }); ui.resetArm(0.2); });
  // RESET's own dark splat on its own (a used RESET, no SURE? drops around it), for the colour close-ups
  K.demo("reset_dark", 1.0, (S) => { const ui = MS.build(S.stage, { mode: "pc", page: 1 }); ui.resetGo(0.2); });
  K.demo("select_tv", 1.6, (S) => { const ui = MS.build(S.stage, { mode: "console", page: 1, safeScale: 0.92 }); ui.focus(0.1, () => ui.el.reset); ui.focus(0.5, () => ui.row(2).claim.el); });
  K.demo("press_all_centre", 1.2, (S) => pressAll(S, false));
  K.demo("rest_pc", 1.5, (S) => { MS.build(S.stage, { mode: "pc", page: 1 }); });
  K.demo("rest_rewards", 1.5, (S) => { MS.build(S.stage, { mode: "pc", page: 0 }); });
  K.demo("rest_phone", 1.5, (S) => { MS.build(S.stage, { mode: "phone", W: K.W, H: K.H, page: 1 }); });
  K.demo("rest_tablet", 1.5, (S) => { inDevice(S.stage, "tablet", "Tablet 4:3 (touch)", { page: 1 }); });
  K.demo("rest_ultra", 1.5, (S) => { inDevice(S.stage, "ultrawide", "Ultrawide 21:9", { page: 1 }); });
  K.demo("rest_tv", 1.5, (S) => {
    const ui = MS.build(S.stage, { mode: "console", page: 1, safeScale: 0.92 });
    const s = K.h("div", "ms-safe", S.stage); K.box(s, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    ui.focus(0.2, () => ui.row(2).claim.el);
  });
  K.demo("rest_noink", 1.5, (S) => { const a = [MS.TEX.on, MS.SPLATS.on]; MS.TEX.on = MS.SPLATS.on = false; MS.build(S.stage, { mode: "pc", page: 1 }); MS.TEX.on = a[0]; MS.SPLATS.on = a[1]; });
})();
