// Demos for PLAN.md -> videos/*.mp4 (roblox-ui-motion-plan, 2026-11-18). Each demo builds its scene fresh and schedules
// every motion with K.at, so frame N is a pure function of time. Captions name the motion (PLAN.md §5 / §6).
(() => {
  // ---------- stills: each board at rest ----------
  // figma_<tab>: the board's own window spot + spacing (the Figma comparison); still_<tab>: the ★ layout (one centred spot)
  SN.TABKEYS.forEach((k, i) => {
    K.demo("figma_" + k, 1, (S) => { SN.build(S.stage, { kind: "pc", tab: i, figma: true, atRest: true }); });
    K.demo("still_" + k, 1, (S) => { SN.build(S.stage, { kind: "pc", tab: i, atRest: true }); });
  });

  // ---------- helpers ----------
  // drag a slider: hover its fill end, press, follow the fill end while the value moves through pts [[sec, fraction] ...], release
  const drag = (S, ui, ri, t, pts) => {
    S.cursor.move(t - 0.45, ui.rowPt(ri, "track"), 400);
    S.cursor.down(t);
    S.cursor.follow(t, ui.rowPt(ri, "track"));
    let prev = [t, null];
    pts.forEach(([at, f]) => {
      const [t0, f0] = prev;
      if (f0 == null) { ui.setFrac(at, ri, f); prev = [at, f]; return; }
      const n = Math.max(1, Math.round((at - t0) * 30));
      for (let i = 1; i <= n; i++) ui.setFrac(t0 + ((at - t0) * i) / n, ri, f0 + ((f - f0) * K.ease.inOutCubic(i / n)));
      prev = [at, f];
    });
    const end = prev[0] + 0.08;
    S.cursor.unfollow(end); S.cursor.up(end); ui.release(end, ri);
    return end;
  };
  const tapTab = (S, ui, t, i, hoverFirst = true) => {
    if (hoverFirst) { S.hover(t - 0.25, ui.tabCentre(i), null, 380); ui.hoverTab(t - 0.25, i, true); }
    S.tap(t, ui.tabCentre(i), null, hoverFirst ? 150 : 450);
    ui.hoverTab(t + 0.02, i, false);
    ui.tabTo(t + 0.02, i);
  };

  // ---------- 1. tour (PC): lobby → gear → wipe → open → hover → toggle → drag → tabs → dropdown → scroll → − / + → RESET → X ----------
  K.demo("tour", 17.6, (S) => {
    const L = PU.lobby(S.stage, { kind: "pc" });
    const ui = SN.build(S.stage, { kind: "pc", noWorld: true });
    S.cursor.show(0.2, 1240, 620);
    S.caption(0.25, "Today's lobby", "the gear (top right) or K opens Settings", 1.05);
    S.tap(1.25, L.gear.e, null, 600);
    ui.openWipe(1.3, L);
    S.caption(1.72, "M1 · Your SPAWN wipe (menu speed), then it opens", "the lobby blurs · the squares fade in · the tabs drop in left → right, 50 ms apart · the panels settle (0.97 → 1) · the rows drop in, 40 ms apart · the X pops · ≈ 0.7 s (your live Settings' numbers)", 2.5);
    // M3 hover
    S.hover(2.75, ui.rowPt(0, "title"), null, 450); ui.hoverRow(2.75, 0);
    S.hover(3.3, ui.rowPt(3, "title"), null, 380); ui.hoverRow(3.3, 3);
    S.caption(2.8, "M3 · Hover a row", "your frame's white outline fades in (0.12 s) · the info panel swaps to that setting (0.09 s out, 0.17 s in) · no recolour", 1.4);
    // M6 toggle
    S.tap(3.95, ui.rowPt(3, "ctrl"), null, 330); ui.toggle(3.95, 3);
    S.caption(4.0, "M6 · Toggle", "the knob slides across (0.24 s Cubic Out) and stretches mid-way · green ↔ pink cross · saved at once (auto-save)", 1.1);
    // M7 drag
    ui.hoverRow(4.75, 0);
    const end = drag(S, ui, 0, 4.95, [[4.95, 0.3], [5.75, 0.7]]);
    S.caption(5.0, "M7 · Drag a slider", "the fill follows your pointer · the value prints live in degrees (82 → 89) · release pops the value 1.12 (0.16 s)", 1.3);
    // M4 + M2 tabs
    tapTab(S, ui, 6.55, 1);
    S.caption(6.4, "M4 + M2 · Tabs", "hover grows a tab 5 % (0.12 s) · a click swaps white ↔ dark (0.23 s) and pops it 1.05 · the old rows leave (0.09 s), the new ones rise 35 ms apart", 1.6);
    // M9 dropdown
    S.tap(7.45, ui.rowPt(3, "ctrl"), null, 450); ui.hoverRow(7.2, 3); ui.dropdown(7.45, 3);
    S.tap(8.1, ui.ddItemPt(1), null, 350); ui.pick(8.1, 1);
    S.caption(7.5, "M9 · Dropdown", "the list grows from the box (0.23 s Cubic Out) · ▼ turns · options fade in 35 ms apart · a pick folds it and pops the value", 1.3);
    // M11 scroll on KEYBINDS
    tapTab(S, ui, 8.95, 2);
    S.cursor.move(9.4, ui.rowPt(4, "title"), 300);
    [9.8, 10.05, 10.3].forEach((t) => ui.scrollBy(t, 1));
    ui.scrollTo(11.0, 0, 240);
    S.caption(9.8, "M11 · Scroll", "90 px per wheel notch (0.42 s Cubic Out, the live scroll) · the bar shows only on lists longer than the panel", 1.6);
    // CROSSHAIR + AUDIO
    tapTab(S, ui, 11.55, 3);
    tapTab(S, ui, 12.25, 4);
    // M7 − / + and RESET TAB
    S.tap(12.95, ui.rowPt(1, "minus"), null, 420); ui.hoverRow(12.7, 1); ui.step(12.95, 1, -1);
    S.tap(13.25, ui.rowPt(1, "minus"), null, 120); ui.step(13.25, 1, -1);
    S.caption(13.0, "M7 · − / +  then  RESET TAB", "the button presses 0.94 (Back Out) · the fill eases 0.16 s · RESET TAB pops in once AUDIO differs from its defaults (your 10-15 RESET)", 1.9);
    S.tap(14.15, () => ui.resetPt(), null, 450); ui.pressReset(14.15);
    S.tap(14.75, () => ui.resetPt(), null, 150); ui.pressReset(14.75);
    S.caption(14.2, "SURE?", "a second press resets the tab · the controls glide back 40 ms apart (sliders 0.38 s) · RESET TAB leaves", 1.0);
    // M5 + M12 close
    S.hover(15.55, () => ui.closeCentre(), null, 450); ui.hoverClose(15.55, true);
    S.tap(15.9, () => ui.closeCentre(), null, 150); ui.pressClose(15.9); ui.closeScreen(15.98, L);
    S.caption(15.6, "M5 + M12 · The X closes it", "hover grows the X 5 % · press 0.94 · the rows fold bottom-first, then the window fades + shrinks to 0.985 (0.17 s Cubic In) · no wipe on the way out (your 10-13 rule)", 1.7);
    S.cursor.move(16.55, [1240, 640], 500);
  });

  // ---------- 2. controls (PC, over your frame's baseplate) ----------
  K.demo("controls", 17.2, (S) => {
    const ui = SN.build(S.stage, { kind: "pc", atRest: true });
    S.cursor.show(0.15, 1500, 760);
    // − / + hold to repeat (FIELD OF VIEW)
    ui.hoverRow(0.5, 0);
    S.tap(0.8, ui.rowPt(0, "plus"), null, 550); S.cursor.down(0.8);
    ui.step(0.8, 0, 1); [1.2, 1.28, 1.36, 1.44, 1.52, 1.6].forEach((t) => ui.step(t, 0, 1));
    S.cursor.up(1.62);
    S.caption(0.85, "M7 · Hold + to repeat", "one step on the press · after 0.4 s it repeats every 0.08 s (the live numbers) · the value pops 1.12 on each step", 1.6);
    // drag the deadzone
    ui.hoverRow(1.9, 2);
    drag(S, ui, 2, 2.3, [[2.3, 0.2], [2.9, 0.5], [3.2, 0.4]]);
    // toggles
    S.tap(3.9, ui.rowPt(3, "ctrl"), null, 450); ui.hoverRow(3.7, 3); ui.toggle(3.9, 3);
    S.tap(4.4, ui.rowPt(3, "ctrl"), null, 150); ui.toggle(4.4, 3);
    S.caption(3.95, "M6 · Toggle off, then on", "0.24 s each way · the pill presses 0.94 → 1", 1.1);
    // PARTY INVITES (the last row, a kept live row): its list opens upward
    ui.scrollTo(4.75, 5000);
    ui.hoverRow(5.2, 13);
    S.tap(5.45, ui.rowPt(13, "ctrl"), null, 400); ui.dropdown(5.45, 13);
    S.tap(6.05, ui.ddItemPt(1), null, 350); ui.pick(6.05, 1);
    S.caption(5.35, "M9 · The last row's list opens upward", "PARTY INVITES: EVERYONE / FRIENDS / NOBODY · a kept live row at the bottom of GENERAL (SAFE AREA stays hidden until its system exists, D14)", 1.5);
    // VISUALS: a toggle + the last dropdown
    tapTab(S, ui, 7.1, 1);
    S.tap(7.85, ui.rowPt(1, "ctrl"), null, 450); ui.hoverRow(7.6, 1); ui.toggle(7.85, 1);
    S.tap(8.55, ui.rowPt(5, "ctrl"), null, 450); ui.hoverRow(8.3, 5); ui.dropdown(8.55, 5);
    S.tap(9.15, ui.ddItemPt(1), null, 300); ui.pick(9.15, 1);
    S.caption(7.9, "VISUALS", "REDUCED VIGNETTES on · DAMAGE MARKER TYPE → STATIC (one running total)", 1.6);
    // CROSSHAIR: the colour palette + the preview
    tapTab(S, ui, 10.0, 3);
    S.tap(10.75, ui.rowPt(0, "ctrl"), null, 450); ui.hoverRow(10.5, 0); ui.palette(10.75, 0);
    S.tap(11.45, ui.chipPt(1), null, 400); ui.pickColour(11.45, 1);
    S.tap(12.25, ui.rowPt(1, "ctrl"), null, 450); ui.hoverRow(12.0, 1); ui.toggle(12.25, 1);
    S.caption(10.8, "M13 · COLOR", "a palette pops out (0.9 → 1, 0.28 s Back Out) · a pick recolours the swatch and the preview crosshair", 1.6);
    S.caption(12.4, "OVERRIDE SPECIAL", "on: every class uses this default crosshair (the preview shows it)", 1.2);
    // AUDIO: drag MASTER VOLUME
    tapTab(S, ui, 13.75, 4);
    ui.hoverRow(14.3, 0);
    drag(S, ui, 0, 14.75, [[14.75, 1.0], [15.55, 0.6]]);
    S.caption(14.8, "AUDIO", "MASTER VOLUME → 60 % · RESET TAB pops in", 1.6);
  });

  // ---------- 3. key binds ----------
  K.demo("keybinds", 13.4, (S) => {
    const ui = SN.build(S.stage, { kind: "pc", tab: 2, atRest: true });
    S.cursor.show(0.15, 1500, 760);
    ui.hoverRow(0.55, 3);
    S.tap(0.85, ui.rowPt(3, "key0"), null, 600); ui.rebind(0.85, 3, 0);
    S.key(1.95, ["F"], "pressed");
    ui.bindKey(1.95, 3, 0, "F");
    S.caption(0.9, "M10 · Rebind INSPECT ITEM", "the key sinks and rises · PRESS A KEY pulses 1.4 times a second (the live 5 s window) · the new key pops 1.15 (0.26 s)", 1.9);
    // conflict: F moves from INSPECT ITEM to RELOAD
    ui.hoverRow(2.9, 4);
    S.tap(3.2, ui.rowPt(4, "key0"), null, 450); ui.rebind(3.2, 4, 0);
    S.key(4.1, ["F"], "pressed");
    ui.bindKey(4.1, 4, 0, "F"); ui.moveAway(4.1, 3, 0, "V");
    S.caption(3.25, "A key another action uses moves (your D8 clash rule)", "RELOAD takes F · INSPECT ITEM shakes (7 px, 3 swings, 0.3 s) and gets its default V back, since V is free again", 2.2);
    // trash = unbind
    ui.hoverRow(5.3, 5);
    S.tap(5.6, ui.rowPt(5, "trash"), null, 450); ui.unbind(5.6, 5);
    S.caption(5.65, "The trash button unbinds (🆕)", "SLIDE shows — · today the main key can't be cleared (KeyBinds \"MainRequired\"), only the spare", 1.5);
    // scroll to the live actions the frame doesn't show
    S.cursor.move(7.0, ui.rowPt(6, "title"), 350);
    [7.4, 7.65, 7.9, 8.15].forEach((t) => ui.scrollBy(t, 1));
    S.caption(7.45, "The 10 live binds your frame doesn't show", "SLOT 3 · GRENADE · MELEE · SQUID FORM · SPECIAL · EMOTE · MAP · MATCH INFO · LOBBY · FREE CURSOR", 1.7);
    ui.scrollTo(9.2, 0, 240);
    // Esc cancels a capture
    ui.hoverRow(9.6, 1);
    S.tap(9.85, ui.rowPt(1, "key0"), null, 400); ui.rebind(9.85, 1, 0);
    S.key(10.7, ["Esc"], "cancels"); ui.cancelRebind(10.7);
    // RESET TAB brings the defaults back
    S.tap(11.55, () => ui.resetPt(), null, 450); ui.pressReset(11.55);
    S.tap(12.15, () => ui.resetPt(), null, 150); ui.pressReset(12.15);
    S.caption(11.6, "RESET TAB → SURE?", "the keys come back: RELOAD R · SLIDE C + LCTRL (40 ms apart, each pops)", 1.5);
  });

  // ---------- 4. console / gamepad (TV, title-safe ×0.92) ----------
  K.demo("console", 15.0, (S) => {
    const L = PU.lobby(S.stage, { kind: "tv" });
    const ui = SN.build(S.stage, { kind: "console", noWorld: true });
    S.tag(0.1, "Gamepad · TV");
    S.key(0.7, ["≡"], "Menu: Settings", true);
    const w = ui.openWipe(0.75, L);
    ui.focus(1.3, 0);
    S.caption(1.15, "Console: the board at ×0.92 (title-safe)", "pad glyphs on the tab bar's ends (LB / RB) and under the panels · the first row is focused with your frame's white outline", 1.9);
    S.key(2.4, ["▼"], "", true); ui.focus(2.4, 1);
    S.key(2.85, ["▶"], "", true); ui.step(2.85, 1, 1);
    S.key(3.15, ["▶"], "", true); ui.step(3.15, 1, 1);
    S.caption(2.45, "▲▼ moves the focus · ◀▶ steps a slider", "the info panel follows the focus", 1.3);
    S.key(3.7, ["▼"], "", true); ui.focus(3.7, 2);
    S.key(4.0, ["▼"], "", true); ui.focus(4.0, 3);
    S.key(4.4, ["A"], "", true); ui.toggle(4.4, 3);
    S.caption(4.45, "A changes the focused setting", "toggles flip · dropdowns open · key binds listen", 1.1);
    S.key(5.3, ["RB"], "", true); ui.tabTo(5.3, 1); ui.focus(5.45, 0);
    S.key(5.9, ["▼"], "", true); ui.focus(5.9, 1);
    S.key(6.2, ["▼"], "", true); ui.focus(6.2, 2);
    S.key(6.5, ["▼"], "", true); ui.focus(6.5, 3);
    S.key(6.85, ["A"], "", true); ui.dropdown(6.85, 3);
    S.key(7.35, ["▼"], "", true);
    S.key(7.75, ["A"], "", true); ui.pick(7.75, 1);
    S.caption(5.35, "RB / LB switch tabs", "the focus lands on the new tab's first row", 1.3);
    S.caption(6.9, "A opens the list · ▼ · A picks", "B closes the list without a change", 1.2);
    S.key(8.6, ["RB"], "", true); ui.tabTo(8.6, 2);
    S.caption(8.65, "KEYBINDS shows your pad's buttons", "fixed on a controller, as today: the rows can't take the focus · RB moves on", 1.6);
    S.key(9.9, ["RB"], "", true); ui.tabTo(9.9, 3); ui.focus(10.05, 0);
    S.key(10.5, ["A"], "", true); ui.palette(10.5, 0);
    S.key(10.95, ["▶"], "", true); S.key(11.25, ["A"], "", true); ui.pickColour(11.25, 1);
    S.caption(10.55, "A on COLOR opens the palette · ◀▶ · A picks", "the preview crosshair turns green · X = RESET TAB joins the hint line (X is RESET today)", 1.9);
    S.key(12.7, ["B"], "", true); ui.closeScreen(12.75, L);
    S.caption(12.75, "B closes Settings", "a dropdown or a key capture first, then the screen · no wipe on the way out", 1.6);
  });

  // ---------- 5. phone (19.5:9, 844 x 390 pt, touch): shown ×1.75 inside the video ----------
  const phoneStage = (S) => {
    const bg = K.box(K.h("div", "sn-abs", S.stage), 0, 0, 1920, 1080); bg.style.background = "#121317";
    const wrap = K.h("div", "sn-abs", S.stage); K.box(wrap, 0, 96.5, 1097, 507); wrap.style.transformOrigin = "0 0"; wrap.style.transform = "scale(1.75)"; wrap.style.overflow = "hidden";
    const map = ([x, y]) => [x * 1.75, 96.5 + y * 1.75];
    return { wrap, map };
  };
  K.demo("phone", 13.6, (S) => {
    const P = phoneStage(S);
    const L = PU.lobby(P.wrap, { kind: "phone", W: 1097, H: 507 });
    const ui = SN.build(P.wrap, { kind: "phone", W: 1097, H: 507, noWorld: true, map: P.map });
    S.cursor.touch(true);
    S.tag(0.1, "Phone · 844 × 390 pt · touch");
    S.cursor.show(0.2, 1300, 700);
    S.tap(1.0, L.gear.e, null, 600);
    ui.openWipe(1.05, L);
    S.caption(1.5, "Phone: the same window at ×0.95", "the X sits beside the tabs · the panels fit the screen height and scroll · captions hide (the info panel says it) · no KEYBINDS (no binds on touch, as today) · no status line", 2.3);
    S.tap(3.1, ui.rowPt(3, "ctrl"), null, 500); ui.hoverRow(3.1, 3); ui.toggle(3.12, 3);
    S.caption(3.15, "Tap a row", "it takes the outline and fills the info panel · tap the control to change it", 1.3);
    ui.hoverRow(4.0, 0); drag(S, ui, 0, 4.4, [[4.4, 0.49], [5.1, 0.8]]);
    S.caption(4.45, "Drag the fill", "− / + get 44 pt touch areas around the small buttons", 1.2);
    // swipe up = scroll: the list follows the finger, then settles (0.42 s Cubic Out)
    S.cursor.move(5.7, ui.rowPt(4, "title"), 350);
    S.cursor.down(6.1); S.cursor.move(6.1, () => { const p = ui.rowPt(4, "title")(); return [p[0], p[1] - 360]; }, 450); ui.scrollTo(6.1, 300, 450); S.cursor.up(6.6); ui.scrollTo(6.62, 360, 420);
    S.caption(6.15, "Swipe to scroll", "the list follows your finger, then settles (0.42 s Cubic Out)", 1.4);
    S.tap(7.7, ui.tabCentre(1), null, 450); ui.tabTo(7.72, 1);
    S.tap(8.5, ui.rowPt(3, "ctrl"), null, 450); ui.hoverRow(8.5, 3); ui.dropdown(8.52, 3);
    S.tap(9.2, ui.ddItemPt(1), null, 400); ui.pick(9.2, 1);
    S.tap(10.0, ui.tabCentre(4), null, 450); ui.tabTo(10.02, 4);
    S.tap(10.7, ui.rowPt(1, "minus"), null, 400); ui.hoverRow(10.7, 1); ui.step(10.72, 1, -1);
    S.tap(11.6, () => ui.closeCentre(), null, 500); ui.pressClose(11.6); ui.closeScreen(11.68, L);
    S.caption(11.65, "Tap the X", "the same close as PC · no wipe", 1.2);
  });

  // ---------- 6. scaling: the same screen on five screens ----------
  K.demo("scaling", 11.0, (S) => {
    const bg = K.box(K.h("div", "sn-abs", S.stage), 0, 0, 1920, 1080); bg.style.background = "#121317";
    const devs = [
      { x: 60, y: 60, w: 600, W: 1920, H: 1080, kind: "pc", label: "PC 16:9", sub: "1920 × 1080 · the board at 100 %, centred" },
      { x: 720, y: 60, w: 760, W: 2520, H: 1080, kind: "pc", label: "Ultrawide 21:9", sub: "the window stays centred · the squares fill the screen" },
      { x: 1545, y: 60, w: 330, W: 1440, H: 1080, kind: "tablet", label: "Tablet 4:3 (touch)", sub: "window ×1.2 · 44 pt touch areas · no KEYBINDS" },
      { x: 60, y: 565, w: 600, W: 1920, H: 1080, kind: "console", label: "Console / TV", sub: "×0.92 title-safe · pad glyphs · focus outline" },
      { x: 720, y: 580, w: 720, W: 1097, H: 507, kind: "phone", label: "Phone 19.5:9 (touch)", sub: "×0.95 · the X beside the tabs · captions hidden" },
    ];
    K.at(0, () => { const c = document.getElementById("caption"); c.style.left = "auto"; c.style.right = "40px"; c.style.maxWidth = "380px"; });
    const uis = devs.map((d) => {
      const dv = SN.device(S.stage, d.x, d.y, d.w, d.W, d.H, d.label, d.sub);
      const ui = SN.build(dv.inner, { kind: d.kind, W: d.W, H: d.H, atRest: true });
      if (d.kind === "console") ui.focus(0.3, 0);
      return ui;
    });
    S.caption(0.4, "One screen, five devices", "AnchorPoint 0.5 / 0.5 · scale = min(W / 1920, H / 1080) · touch and pad layouts per PLAN §6", 2.6);
    [[3.2, 1], [5.4, 2], [7.6, 3], [9.4, 4]].forEach(([t, i]) => uis.forEach((u) => u.tabTo(t, i)));
    S.caption(3.25, "M2 on every device", "VISUALS · KEYBINDS · CROSSHAIR · AUDIO", 6.8);
  });
})();
// checks (not rendered as videos): the open mid-way, a long tab scrolled, the phone and console layouts at rest
(() => {
  K.demo("chk_open", 2.0, (S) => { const L = PU.lobby(S.stage, { kind: "pc" }); const ui = SN.build(S.stage, { kind: "pc", noWorld: true }); ui.openWipe(0.2, L); });
  K.demo("chk_scrolled", 1.5, (S) => { const ui = SN.build(S.stage, { kind: "pc", tab: 0, atRest: true }); ui.scrollTo(0.1, 2000, 300); ui.setMatch(0.1, true); ui.step(0.2, 0, 1); });
  K.demo("chk_keys", 1.5, (S) => { const ui = SN.build(S.stage, { kind: "pc", tab: 2, atRest: true }); ui.scrollTo(0.1, 2000, 300); });
  K.demo("chk_phone", 1.0, (S) => { const ui = SN.build(S.stage, { kind: "phone", W: K.W, H: K.H, atRest: true }); });
  K.demo("chk_console", 1.0, (S) => { const ui = SN.build(S.stage, { kind: "console", tab: 2, atRest: true }); });
})();
(() => {
  K.demo("chk_dbg", 1.5, (S) => {
    const ui = SN.build(S.stage, { kind: "pc", tab: 0, atRest: true });
    ui.setMatch(0.1, true); ui.step(0.2, 0, 1);
    K.at(1.0, () => {
      const d = K.h("div", "", S.stage); d.style.cssText = "position:absolute;left:10px;top:10px;color:#f0f;font:24px monospace;z-index:999;background:#000;white-space:pre";
      const P = ui.reset, Q = ui.lobby;
      d.textContent = JSON.stringify({ rShown: P.shown, rA: P.g.a.v, rOs: P.os.v, rDisp: P.g.e.style.display, rTf: P.g.e.style.transform, lShown: Q.shown, lA: Q.g.a.v, lOs: Q.os.v, lDisp: Q.g.e.style.display, dirty: ui.isDirty(0), box: P.box, html: P.g.e.innerHTML.slice(0, 200) }, null, 1);
    });
  });
})();
// page stills: each tab in the planned layout, and scrolled to the live rows it keeps (FinalSettings D12)
(() => {
  SN.TABKEYS.forEach((k, i) => {
    K.demo("rows_" + k, 1.2, (S) => { const ui = SN.build(S.stage, { kind: "pc", tab: i, atRest: true }); ui.scrollTo(0.05, 5000, 300); });
  });
  K.demo("match_foot", 1.2, (S) => { const ui = SN.build(S.stage, { kind: "pc", tab: 4, atRest: true }); ui.setMatch(0.05, true); ui.step(0.1, 1, -1); ui.step(0.2, 1, -1); ui.pressLobby(0.6); });
})();
