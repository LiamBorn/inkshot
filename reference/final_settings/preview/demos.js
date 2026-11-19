// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so a frame
// is a pure function of time. Values are the game's defaults (PLAN.md §4); captions name the motion (PLAN.md §5/§6).
(() => {
  const ART = "art/";
  const bump = (q) => Math.sin(Math.PI * q);
  const at = (t, fn) => K.at(t, fn);
  const pic = (parent, file, W, H) => { const im = K.h("img", "fs-img", parent); im.src = ART + file; K.box(im, 0, 0, W, H); im.style.objectFit = "cover"; return im; };
  const marker = (parent, x, y) => K.box(K.h("div", "fs-abs", parent), x - 2, y - 2, 4, 4);
  const off = (elFn, dx, dy = 0) => () => { const [x, y] = K.centre(elFn()); return [x + dx, y + dy]; };
  const row = (ui, i, p) => () => ui.row(i, p);

  // drag a slider's knob along pts [[seconds, fraction], ...]; returns the release time
  function dragSlider(S, ui, ri, t, pts, page) {
    const r = () => ui.row(ri, page);
    S.hover(t, () => r().ctl.knob, () => r().ctl.hov.to(1, 120, "outQuad"), 500);
    S.cursor.down(t + 0.18);
    at(t + 0.18, () => r().ctl.drag.to(1, 100));
    S.cursor.follow(t + 0.18, () => K.centre(r().ctl.knob));
    let tt = t + 0.24;
    for (const [d, f] of pts) { const t0 = tt; at(t0, () => r().ctl.f.to(f, d * 1000, "inOutCubic")); tt += d; }
    at(tt, () => { r().ctl.drag.to(0, 160); r().ctl.hov.to(0, 160); });
    S.cursor.unfollow(tt); S.cursor.up(tt);
    return tt;
  }
  const tapTab = (S, ui, t, i) => { S.tap(t, () => ui.tabEl(i), () => ui.press.tab(i)); ui.tabTo(t + 0.02, i); };
  const fps = (parent, x, y) => { const e = K.h("div", "fs-fps", parent); e.textContent = "60 FPS"; K.box(e, x, y); e.style.opacity = 0; const a = K.val(0); K.onRender(() => (e.style.opacity = a.v)); return a; };

  // ---------- 1. PC tour: open from the lobby, every page (4 since the Account page was dropped on 2 Nov), hover, close ----------
  K.demo("tour", 14.5, (S) => {
    pic(S.stage, "lobby/lobby_hud.jpg", 1920, 1080);
    const gear = marker(S.stage, 1835, 205);
    const ui = FS.build(S.stage, { mode: "pc", page: 0, closed: true });
    S.caption(0.2, "Opening Settings: K, the gear button or Start", "Your SPAWN splat wipe still plays first (your pick from 10-13)", 2.3);
    S.cursor.show(0.3, 980, 660);
    S.cursor.move(0.6, gear, 600); S.cursor.click(1.25);
    const w = FS.wipe(ui.scr, 1920, 1080, 1.3, "#9be22d");
    at(w.coverAt, () => { ui.A.bg.set(1); });
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.35);
    S.caption(2.4, "Then the page drops in", "tabs slide in 50 ms apart, the panel fades up and the rows drop in 40 ms apart (0.6 s)", 2.1);
    S.cursor.show(3.4, 700, 620);
    S.hover(4.0, () => ui.tabEl(1), () => ui.hover.tab(1, true), 500);
    S.caption(4.6, "Switching tabs", "the green banner grows on the new tab, the splat on its left lands there, and the rows slide in from the side you moved to", 3.4);
    tapTab(S, ui, 4.6, 1); at(4.6, () => ui.hover.tab(1, false));
    tapTab(S, ui, 5.7, 2); tapTab(S, ui, 6.8, 3); tapTab(S, ui, 7.9, 0);
    S.caption(8.5, "Hover", "rows lighten, and buttons grow 5 % and glow, like in your reference video", 2.9);
    S.hover(8.8, () => ui.row(0).el, () => ui.hover.row(0, true), 500); at(9.2, () => ui.hover.row(0, false));
    S.hover(9.2, () => ui.row(2).el, () => ui.hover.row(2, true), 350); at(9.6, () => ui.hover.row(2, false));
    S.hover(9.65, () => ui.row(4).ctl.opts[3].g, () => { ui.hover.row(4, true); ui.row(4).ctl.opts[3].hov.to(1, 120); }, 400);
    at(10.2, () => { ui.hover.row(4, false); ui.row(4).ctl.opts[3].hov.to(0, 120); });
    S.hover(10.6, () => ui.saveEl(), () => ui.hover.save(true), 450); at(11.05, () => ui.hover.save(false));
    S.hover(11.3, () => ui.resetEl(), () => ui.hover.reset(true), 300); at(11.7, () => ui.hover.reset(false));
    S.hover(12.2, () => ui.backEl(), () => ui.hover.back(true), 500);
    S.caption(12.2, "Closing with BACK, B or Backspace", "the list folds up from the bottom, then the screen fades out in 0.3 s (no wipe on close)", 2.2);
    S.cursor.click(12.65); at(12.65, () => { ui.press.back(); ui.hover.back(false); }); ui.close(12.7);
    S.cursor.move(13.2, [980, 660], 700);
  });

  // ---------- 2. PC controls: slider, toggle, picker, dropdown, save, reset ----------
  K.demo("controls", 22.6, (S) => {
    const ui = FS.build(S.stage, { mode: "pc", page: 0 });
    const fpsA = fps(ui.scr, 22, 78);
    S.cursor.show(0.3, 1100, 720);
    S.caption(0.3, "Sliders", "the knob grows on hover, the value counts as you drag, and ←/→ step it by 5", 3.2);
    dragSlider(S, ui, 0, 0.7, [[0.7, 0.9], [0.8, 0.35]]);
    S.caption(3.6, "Toggles", "the knob slides with a squash, and the pill turns green with a glow flash. SHOW FPS turns the counter on", 2.4);
    S.tap(4.1, () => ui.row(3).ctl.pill, () => { ui.row(3).ctl.flip(1); fpsA.to(1, 200, "outCubic", 120); }, 600);
    S.caption(6.1, "Pickers", "the green banner glides to your pick and the other options shrink", 2.5);
    S.tap(6.5, () => ui.row(4).ctl.opts[2].g, () => ui.row(4).ctl.select(2), 600);
    S.tap(7.5, () => ui.row(4).ctl.opts[3].g, () => ui.row(4).ctl.select(3), 450);
    tapTab(S, ui, 8.7, 2);
    S.caption(8.9, "Your crosshair settings, kept (D12)", "the preview redraws as you drag: longer lines, then less red", 4.7);
    S.cursor.move(9.3, [1200, 600], 300); ui.scrollTo(9.5, 545, 600, 2);
    dragSlider(S, ui, 10, 10.3, [[0.8, 16 / 30]], 2);
    ui.scrollTo(11.6, 640, 450, 2);
    dragSlider(S, ui, 11, 12.0, [[0.9, 0.25]], 2);
    ui.scrollTo(13.5, 0, 500, 2);
    tapTab(S, ui, 14.0, 1);
    S.caption(14.0, "Every page works the same", "AUDIO: lower the master volume, scroll, turn hit sounds off", 3.0);
    dragSlider(S, ui, 0, 14.7, [[0.7, 0.5]], 1);
    S.cursor.move(15.9, [1200, 600], 300); ui.scrollTo(16.1, 300, 500, 1);
    S.tap(17.0, () => ui.row(6, 1).ctl.pill, () => ui.row(6, 1).ctl.flip(0), 500);
    S.caption(17.6, "Save", "the button squashes and glows, then a toast rises in the footer", 2.0);
    S.hover(17.8, () => ui.saveEl(), () => ui.hover.save(true), 500);
    S.cursor.click(18.15); at(18.15, () => { ui.saveFlash(); ui.hover.save(false); }); ui.toast(18.2, "SETTINGS SAVED");
    S.caption(19.8, "Reset (your D11 from 10-15)", "the first press arms SURE?, the second puts this page back to its defaults, row by row", 2.8);
    S.hover(19.9, () => ui.resetEl(), () => ui.hover.reset(true), 500);
    S.cursor.click(20.2); ui.resetArm(20.2);
    S.cursor.click(21.1); ui.resetDo(21.1, [80, 60, 85, 100, 100, 85, 1, 0]); at(21.5, () => ui.hover.reset(false));
    S.cursor.move(21.9, [1100, 720], 600);
  });

  // ---------- 3. PC key binds (was keys_account; its Account part went with the page on 2 Nov) ----------
  K.demo("keys", 12.8, (S) => {
    const ui = FS.build(S.stage, { mode: "pc", page: 3 });
    const k4 = () => ui.row(14).ctl, k5 = () => ui.row(15).ctl;
    ui.scrollTo(0.1, 920, 700);
    S.cursor.show(0.3, 1250, 640);
    S.caption(0.3, "Rebinding a key", "click it, it pulses PRESS A KEY, then the new key pops in", 2.9);
    S.hover(0.9, () => k4().g, () => k4().hov.to(1, 120), 550);
    S.cursor.click(1.3); at(1.3, () => { k4().hov.to(0, 120); k4().listen(); });
    S.key(2.1, ["LSHIFT"], "pressed", false, 0.8); at(2.15, () => k4().bind("LSHIFT"));
    S.caption(3.3, "A key that's already used", "it moves to JUMP, and CROUCH / SLIDE falls back to its spare key (LCTRL)", 2.6);
    S.cursor.click(3.4); at(3.4, () => k4().listen());
    S.key(4.0, ["C"], "pressed", false, 0.8); at(4.05, () => { k4().bind("C"); k5().deny(); }); at(4.5, () => k5().bind("LCTRL"));
    S.caption(6.0, "Reserved keys", "Esc, K, WASD, the arrows and F9–F12 can't be bound, so the key shakes red", 2.2);
    S.tap(6.0, () => k5().g, () => k5().listen(), 450);
    S.key(6.7, ["W"], "pressed", false, 0.7); at(6.75, () => k5().deny());
    S.key(7.5, ["V"], "pressed", false, 0.7); at(7.55, () => k5().bind("V"));
    S.caption(8.3, "All 18 binds, in a scrolling list", "the edges fade where rows are hidden and the bar shows where you are", 2.4);
    S.cursor.move(8.2, [1200, 560], 400);
    ui.scrollTo(8.7, 1650, 700); ui.scrollTo(9.9, 0, 700);
    S.caption(10.7, "Aim mode", "keyboard and mouse only: a pad or touch screen already toggles", 1.8);
    S.tap(11.0, () => ui.row(3).ctl.opts[1].g, () => ui.row(3).ctl.select(1), 550);
    S.cursor.move(12.0, [1250, 640], 600);
  });

  // ---------- 4. Console (TV): safe area, gamepad focus, LB/RB, glyphs ----------
  K.demo("console", 21.4, (S) => {
    pic(S.stage, "lobby/lobby_hud.jpg", 1920, 1080);
    const ui = FS.build(S.stage, { mode: "console", page: 0, closed: true, safeScale: 0.92 });
    const safe = K.box(K.h("div", "fs-safe", S.stage), ui.bx, ui.by, 1920 * ui.bs, 1080 * ui.bs), sa = K.val(0);
    K.onRender(() => (safe.style.opacity = sa.v));
    at(0.2, () => sa.to(1, 200)); at(3.0, () => sa.to(0, 300));
    S.tag(0.2, "Gamepad · TV", 20.8);
    S.caption(0.3, "Console", "the board shrinks to 92 % so nothing falls outside a TV's safe area (dashed line)", 2.6);
    S.key(0.9, ["☰"], "Start opens Settings", true, 0.9);
    const w = FS.wipe(ui.scr, 1920, 1080, 1.0, "#9be22d");
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.caption(3.0, "The first row starts focused", "a white ring with a green glow glides between rows in 150 ms", 2.2);
    ui.focusRow(2.75, 0);
    const D = (t, g, label) => S.key(t, [g], label || "", true, 0.45);
    D(3.4, "▼"); ui.focusRow(3.42, 1); D(3.85, "▼"); ui.focusRow(3.87, 2); D(4.3, "▼"); ui.focusRow(4.32, 3);
    D(4.85, "A", "flip"); at(4.87, () => ui.row(3).ctl.flip(1));
    D(5.5, "▼"); ui.focusRow(5.52, 4);
    S.caption(5.5, "◀ ▶ change pickers and sliders", "sliders step 5 per press and repeat while held", 2.6);
    D(6.0, "▶"); at(6.02, () => ui.row(4).ctl.select(1)); D(6.45, "▶"); at(6.47, () => ui.row(4).ctl.select(2));
    D(7.0, "▲"); ui.focusRow(7.02, 3); D(7.25, "▲"); ui.focusRow(7.27, 2); D(7.5, "▲"); ui.focusRow(7.52, 1); D(7.75, "▲"); ui.focusRow(7.77, 0);
    [65, 70, 75, 80].forEach((v, i) => { D(8.2 + i * 0.22, "▶"); at(8.22 + i * 0.22, () => { ui.row(0).ctl.set(v, 160); ui.row(0).ctl.tick.play(bump, 160); }); });
    S.caption(9.4, "LB / RB switch pages", "the focus lands on the first row of the new page", 2.2);
    const pageTo = (t, i, g) => { S.key(t, [g], g === "RB" ? "next page" : "previous page", false, 0.6); ui.tabTo(t + 0.02, i); ui.focusRow(t + 0.2, 0); };
    pageTo(9.5, 1, "RB"); pageTo(10.5, 2, "RB"); pageTo(11.5, 3, "RB");
    S.caption(11.7, "Controls on a pad", "binds show the controller buttons, and Aim Assist takes Aim Mode's place (pad only, your 10-11 pick)", 3.0);
    D(12.7, "▼"); ui.focusRow(12.72, 1); D(13.0, "▼"); ui.focusRow(13.02, 2); D(13.3, "▼"); ui.focusRow(13.32, 3);
    D(13.8, "A", "flip"); at(13.82, () => ui.row(3).ctl.flip(0));
    S.caption(14.9, "Y saves · X resets · B goes back", "the glyph on each button is the button that presses it", 3.0);
    S.key(15.0, ["Y"], "save", true, 0.6); ui.focusBtn(15.02, "save"); at(15.05, () => ui.saveFlash()); ui.toast(15.1, "SETTINGS SAVED", 1.4);
    S.key(16.8, ["X"], "reset", true, 0.6); ui.focusBtn(16.82, "reset"); ui.resetArm(16.85);
    S.key(17.6, ["X"], "sure", true, 0.6); ui.resetDo(17.65, [1, 1, 0, 1, 1, 0]);
    S.key(19.0, ["B"], "back", true, 0.7); ui.focusBtn(19.02, "back"); at(19.05, () => ui.press.back()); ui.close(19.25);
  });

  // ---------- 5. Phone: touch layout, swipe scroll, steppers ----------
  K.demo("phone", 15.6, (S) => {
    const d = FS.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9)");
    pic(d.el, "lobby/lobby_hud.jpg", d.W, d.H);
    const sc = Math.max(d.W / 1920, d.H / 1080), gear = marker(d.el, (1835 - 960) * sc + d.W / 2, (205 - 540) * sc + d.H / 2);
    const ui = FS.build(d.el, { mode: "phone", W: d.W, H: d.H, page: 0, closed: true });
    S.cursor.touch(true);
    S.caption(0.2, "Phone (844 × 390 pt)", "same art: rail + panel, rows ≈ 55 pt tall, the list scrolls, and pickers become ◀ ▶ steppers", 3.0);
    S.cursor.show(0.4, 1300, 640); S.tap(1.0, gear, null, 550);
    const w = FS.wipe(ui.scr, d.W, d.H, 1.05, "#9be22d");
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.caption(3.3, "Swipe to scroll", "it eases out like momentum, and the bottom edge fades so you know there's more", 2.4);
    S.cursor.show(3.2, 1180, 760); S.cursor.down(3.45); S.cursor.move(3.5, [1180, 520], 420); ui.scrollTo(3.5, 200, 700); S.cursor.up(3.95);
    S.caption(5.0, "Steppers", "tap ◀ ▶: the label slides to the next option", 1.8);
    S.tap(5.2, off(() => ui.row(4).ctl.g, 118), () => ui.row(4).ctl.select(1), 500);
    S.tap(5.85, off(() => ui.row(4).ctl.g, 118), () => ui.row(4).ctl.select(2), 300);
    S.cursor.down(6.5); S.cursor.move(6.55, [1180, 840], 380); ui.scrollTo(6.55, 0, 650); S.cursor.up(6.95);
    tapTab(S, ui, 7.6, 1);
    S.caption(7.6, "Tabs and sliders", "the same motions as on PC, sized for thumbs", 2.6);
    dragSlider(S, ui, 0, 8.4, [[0.8, 0.45]], 1);
    S.caption(10.4, "Tap feedback", "every button squashes when you touch it and springs back when you let go", 2.6);
    S.tap(10.8, () => ui.saveEl(), () => ui.saveFlash(), 550); ui.toast(10.85, "SETTINGS SAVED", 1.4);
    S.tap(13.0, () => ui.backEl(), () => ui.press.back(), 650); ui.close(13.15);
    S.cursor.hide(13.6);
  });

  // ---------- 6. Scaling tour: PC, ultrawide, tablet, phone, TV ----------
  K.demo("scaling", 17.6, (S) => {
    const segs = [
      ["pc", "PC 16:9", "the board at 100 % (1920 × 1080 design px), centred, anchor 0.5 / 0.5"],
      ["ultrawide", "Ultrawide 21:9", "the 16:9 board stays centred and the background fills the sides"],
      ["tablet", "Tablet 4:3 (iPad)", "touch layout: all six rows fit, and pickers become ◀ ▶ steppers"],
      ["phone", "Phone 19.5:9", "touch layout: rows ≈ 55 pt and the list scrolls"],
      ["console", "TV / console", "the board at 92 % inside the safe area, with gamepad glyphs on every action"],
    ];
    const views = segs.map(([kind, title, sub], i) => {
      const box = K.h("div", "fs-abs", S.stage); K.box(box, 0, 0, 1920, 1080);
      const dv = FS.device(box, kind, kind === "pc" || kind === "console" ? null : title);
      const ui = FS.build(dv.el, { mode: kind === "ultrawide" ? "pc" : kind, W: dv.W, H: dv.H, page: 0, safeScale: kind === "console" ? 0.92 : 1 });
      if (kind === "console") ui.focusRow(0, 0);
      const t0 = i * 3.5;
      S.caption(t0 + 0.25, title, sub, 3.0);
      ui.tabTo(t0 + 1.6, 1);
      return { box, a: K.val(i === 0 ? 1 : 0), t0 };
    });
    views.forEach((v, i) => { if (i > 0) at(v.t0, () => v.a.to(1, 260, "outCubic")); if (i < views.length - 1) at(v.t0 + 3.5 + 0.26, () => v.a.set(0)); });
    K.onRender(() => views.forEach((v) => { v.box.style.opacity = v.a.v; v.box.style.display = v.a.v > 0.001 ? "block" : "none"; }));
  });

  // stills for the plan page: each page built straight onto its tab (no tab switch, so no ink), one page per second
  K.demo("still_pages", FS.PAGES.length, (S) => {
    const boxes = FS.PAGES.map((pg, i) => { const b = K.h("div", "fs-abs", S.stage); b.style.width = "1920px"; b.style.height = "1080px"; FS.build(b, { mode: "pc", page: i }); return b; });
    K.onRender((t) => boxes.forEach((b, i) => (b.style.opacity = Math.floor(t) === i ? 1 : 0)));
  });
  // stills for the plan page: a long page scrolled to its extra rows
  K.demo("scrolled_graphics", 2, (S) => { const ui = FS.build(S.stage, { mode: "pc", page: 2 }); ui.scrollTo(0, 545, 1); });
  K.demo("scrolled_controls", 2, (S) => { const ui = FS.build(S.stage, { mode: "pc", page: 3 }); ui.scrollTo(0, 820, 1); });
  // ---------- static checks (stills only) ----------
  K.demo("pages", FS.PAGES.length + 1, (S) => {
    const ui = FS.build(S.stage, { mode: "pc", page: 0 });
    for (let i = 1; i < FS.PAGES.length; i++) ui.tabTo(i, i);
  });
  K.demo("layouts", 4, (S) => {
    const kinds = ["console", "phone", "tablet", "ultrawide"];
    const views = kinds.map((k) => {
      const box = K.h("div", "fs-abs", S.stage); box.style.width = "1920px"; box.style.height = "1080px";
      const d = FS.device(box, k, k);
      const ui = FS.build(d.el, { mode: k === "ultrawide" ? "pc" : k, W: d.W, H: d.H, page: 0, safeScale: k === "console" ? 0.92 : 1 });
      return { box, ui };
    });
    K.onRender((t) => views.forEach((v, i) => (v.box.style.opacity = Math.floor(t) === i ? 1 : 0)));
  });
})();
