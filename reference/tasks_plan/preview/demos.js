// Demos for PLAN.md -> videos/*.mp4 · round 3 (2026-11-18: your rebuilt TASKS frame in Luckiest Guy). Each demo builds its
// scene fresh and schedules every motion with K.at, so frame N is a pure function of time. Captions name the motion
// (PLAN.md §5 M#, E#; §6). The demo profile (TS.DATA): 3 weekly quests (the first selected, as your frame), 6 dailies (one
// finished, one claimed), 2 SPECIAL challenges, the 19 PASS tiers (tier 4, 120 / 200 XP, tiers 3-4 to claim), 2 Quest Rerolls.
// Round 2's demos (FredokaOne, the ★ picks) are demos_v2_picks_fredoka.js.
(() => {
  const capAt = (o) => { const c = document.getElementById("caption"); Object.assign(c.style, o); };
  const W = (ui, sec, i) => ui.card(sec, i);

  // ---------- still demos (checks + page stills) ----------
  K.demo("figma_check", 1, (S) => { TS.build(S.stage, { mode: "pc", figma: true }); });
  K.demo("rest", 1, (S) => { TS.build(S.stage, { mode: "pc" }); });
  K.demo("rest_phone", 1, (S) => { TS.build(S.stage, { mode: "phone" }); });
  K.demo("rest_console", 1, (S) => { const ui = TS.build(S.stage, { mode: "console" }); ui.hoverCard(0, ui.card("weekly", 0), true); });
  K.demo("rest_daily", 1, (S) => { const ui0 = TS.build(S.stage, { mode: "pc", closed: true }); const y = ui0.sectionScroll("daily") + 330; ui0.root.remove();
    TS.build(S.stage, { mode: "pc", sel: ["daily", 3], scroll: y }); });
  K.demo("rest_special", 1, (S) => { const ui0 = TS.build(S.stage, { mode: "pc", closed: true }); const y = ui0.sectionScroll("special"); ui0.root.remove();
    TS.build(S.stage, { mode: "pc", sel: ["special", 0], scroll: y }); });
  K.demo("rest_pass", 1, (S) => { const ui0 = TS.build(S.stage, { mode: "pc", closed: true }); const y = ui0.sectionScroll("track"); ui0.root.remove();
    TS.build(S.stage, { mode: "pc", sel: ["track", 4], scroll: y }); });

  // ---------- tour: lobby → PASS → open → point, select → DAILY → finish + CLAIM → Refresh → SKIP TASK → close ----------
  K.demo("tour", 18.2, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "28px" });
    const lob = TS.lobby(S.stage, K.W, K.H);
    const ui = TS.build(S.stage, { mode: "pc", closed: true });
    S.cursor.show(0.2, 1180, 640);
    S.caption(0.3, "Your new lobby → PASS", "TASKS opens behind the SPAWN splat wipe (your 10-13 pick, at its 11-06 speed)", 1.4);
    S.hover(0.95, lob.btn, () => lob.glowV.to(1, 100), 600);
    S.cursor.click(1.15);
    const w = TS.wipe(S.stage, K.W, K.H, 1.2);
    K.at(w.coverAt, () => { lob.n.a.set(0); lob.glowV.set(0); });
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "M1 · Open", "the list slides in from the left, rows 40 ms apart, bars fill; the task card from the right; ≈ 0.6 s", 1.8);
    // M2 point, M3 select a second weekly quest
    const c1 = W(ui, "weekly", 1);
    S.hover(3.2, ui.cardEl(c1), null, 600); ui.hoverCard(3.2, c1, true);
    S.caption(3.25, "M2 · Point at a task", "your frame's white outline + 1.5 % grow, 0.12 s", 0.9);
    S.cursor.click(3.75); ui.press(3.75, c1.cn); ui.select(3.75, c1); ui.hoverCard(3.9, c1, false);
    S.caption(3.8, "M3 · Select", "the yellow outline moves, a shine crosses the card, the task card swaps its words in 0.3 s", 1.3);
    // M10 / M14: to DAILY
    S.hover(5.2, [520, 640], null, 400);
    ui.jump(5.3, "daily", 350);
    S.caption(5.3, "M10 · Scroll (wheel, drag, right stick)", "0.35 s Cubic Out; the edges fade while there is more; a thin bar shows while it moves", 1.3);
    // M8 a daily finishes while open → CLAIM pops; M9 claim it
    const d2 = W(ui, "daily", 2);
    ui.progress(6.7, d2, 5);
    S.caption(6.75, "M8 · Finished while open", "the count pops, the bar fills, then CLAIM pops up (hidden until done: your 11-04 rule)", 1.4);
    S.hover(8.15, ui.btnEl(d2.clHit), () => d2.clN.hov.to(1, 120), 500);
    S.cursor.click(8.45); ui.claim(8.45, d2); K.at(8.6, () => d2.clN.hov.to(0, 100));
    S.caption(8.5, "M9 · CLAIM", "+250 coins and +10 gems rise from their tiles, +50 PASS XP goes to the PASS tiers, CLAIMED ✓ takes CLAIM's place", 1.5);
    // M6 Refresh (SURE?, then the unfinished dailies redraw), then Refresh hides until tomorrow
    S.hover(10.0, ui.btnEl(ui.refresh.hit), () => ui.refresh.n.hov.to(1, 120), 500);
    S.cursor.click(10.2); ui.refreshGo(10.2, ui.D.refreshTo);
    S.caption(10.25, "M6 · Refresh = today's RESET", "the first press asks SURE? for 2 s (your RESET rule) …", 0.8);
    S.cursor.click(10.9); ui.refreshGo(10.9, ui.D.refreshTo); K.at(10.95, () => ui.refresh.n.hov.to(0, 100));
    S.caption(11.05, "M6 · … the unfinished dailies redraw", "they fold and unfold 40 ms apart; Refresh hides until 00:00 UTC (hide-until-usable)", 1.3);
    // back up, M7 SKIP TASK on the selected weekly quest
    ui.jump(12.5, "weekly", 350);
    S.hover(13.1, ui.btnEl(ui.detail.btn.hit), () => ui.hoverBtn(13.1, ui.detail.btn.n, true), 600);
    S.cursor.click(13.35); ui.skip(13.35, ui.D.rerollTo);
    S.caption(13.4, "M7 · SKIP TASK", "SURE? first; the second press spends one Quest Reroll: the card folds into a new quest of the same tier", 1.5);
    S.cursor.click(13.95); ui.skip(13.95, ui.D.rerollTo); ui.hoverBtn(14.1, ui.detail.btn.n, false);
    // M12 close
    S.hover(15.5, ui.btnEl(ui.close.hit), () => ui.hoverBtn(15.5, ui.close.n, true), 600);
    S.cursor.click(15.75); ui.press(15.75, ui.close.n); ui.close.go(15.8);
    S.caption(15.8, "M12 · Close (X, B, Esc, Backspace)", "everything slides out and fades in 0.2 s; no wipe on the way out", 1.6);
    K.at(15.8, () => lob.n.a.set(1));                          // the lobby is behind all along: the blur lifts (BlurEffect 12 → 0)
    S.cursor.hide(17.5);
  });

  // ---------- controls: hover + press on every button, the timers ticking (E7), SURE? letting go, a weekly finishing ----------
  K.demo("controls", 15.6, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "28px" });
    const D = TS.DATA(); D.dayLeft = 3602;                        // E7: the day timers read 0:59:59 (orange) from 3.0 s
    const ui = TS.build(S.stage, { mode: "pc", data: D });
    ui.scrollTo(0, ui.sectionScroll("daily") - 40, 1);
    S.cursor.show(0.1, 1000, 640);
    S.caption(0.2, "M11 · The timers tick", "once a second, from the server clock; the only thing that moves at rest", 2.0);
    S.caption(2.3, "E7 · Under one hour", "the day timers turn orange at 0:59:59", 1.6);
    S.caption(4.0, "M5 · Point at a button", "every button grows 5 % in 0.12 s Quad Out (the X 6 %)", 2.0);
    S.hover(4.3, ui.btnEl(ui.refresh.hit), null, 450); ui.hoverBtn(4.3, ui.refresh.n, true); ui.hoverBtn(4.75, ui.refresh.n, false);
    S.hover(5.15, ui.btnEl(ui.detail.btn.hit), null, 450); ui.hoverBtn(5.15, ui.detail.btn.n, true); ui.hoverBtn(5.6, ui.detail.btn.n, false);
    S.hover(6.0, ui.btnEl(ui.close.hit), null, 450); ui.hoverBtn(6.0, ui.close.n, true); ui.hoverBtn(6.45, ui.close.n, false);
    // M7 SURE? that times out
    S.hover(7.0, ui.btnEl(ui.detail.btn.hit), null, 500); ui.hoverBtn(7.0, ui.detail.btn.n, true);
    S.cursor.click(7.2); ui.skip(7.2, D.rerollTo); ui.hoverBtn(7.4, ui.detail.btn.n, false);
    S.caption(7.25, "M4 · Press + SURE?", "a squash (0.94 in 0.06 s, back in 0.14 s Back Out); SURE? turns the button orange for 2 s …", 1.4);
    S.hover(8.0, [1000, 700], null, 500);
    S.caption(9.25, "… and lets go after 2 s", "nothing is spent unless you press again", 1.0);
    // M8 weekly: a weekly quest finishes while open (paid at once: no CLAIM)
    ui.jump(10.2, "weekly", 350);
    const w1 = ui.card("weekly", 1);
    S.hover(10.7, ui.cardEl(w1), null, 500); ui.hoverCard(10.7, w1, true);
    S.cursor.click(10.95); ui.select(10.95, w1); ui.hoverCard(11.1, w1, false);
    ui.progress(11.9, w1, 20);
    S.caption(11.95, "M8 · A weekly quest finishes", "weekly quests pay the moment they finish: +500 coins and the 2× Coin Boost rise from its tiles, COMPLETE ✓", 1.8);
    S.cursor.hide(14.9);
  });

  // ---------- PASS: the season's tiers as the list's last section (D12 ★ 11-18); LB / RB jump sections (M14) ----------
  K.demo("pass", 15.0, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "28px" });
    const ui = TS.build(S.stage, { mode: "pc" });
    S.cursor.show(0.1, 1000, 700);
    S.caption(0.2, "M14 · Sections", "Q / E (LB / RB on a pad) jump WEEKLY → DAILY → SPECIAL → PASS; the header pops", 1.8);
    S.key(0.7, ["E"], "Next section: DAILY"); ui.jump(0.7, "daily");
    const d3 = ui.card("daily", 3);
    S.hover(1.7, ui.btnEl(d3.clHit), () => d3.clN.hov.to(1, 120), 550);
    S.cursor.click(2.0); ui.claim(2.0, d3); K.at(2.15, () => d3.clN.hov.to(0, 100));
    S.caption(2.05, "M9 · A daily's CLAIM", "+250 coins, +10 gems and +50 PASS XP (your Missions rule: dailies pay when claimed)", 1.6);
    S.key(3.9, ["E"], "Next section: SPECIAL"); ui.jump(3.9, "special");
    S.caption(4.0, "SPECIAL (D11)", "your live SPECIAL challenges keep their own section after DAILY", 1.3);
    S.key(5.6, ["E"], "Next section: PASS"); ui.jump(5.6, "track");
    S.caption(5.7, "PASS · the season's 19 tiers (D12)", "your frame dropped the PASS panel, so the tiers are the list's last section: same cards, a ring with the tier number", 2.2);
    const t3 = ui.trackCards[2], t4 = ui.trackCards[3];
    S.hover(8.0, ui.btnEl(t3.clHit), () => t3.clN.hov.to(1, 120), 550);
    S.cursor.click(8.25); ui.claim(8.25, t3); K.at(8.4, () => t3.clN.hov.to(0, 100));
    S.caption(8.3, "M9 · CLAIM a tier", "tier 3's 2× XP Boost rises from its tile", 1.2);
    S.hover(9.6, ui.btnEl(t4.clHit), () => t4.clN.hov.to(1, 120), 450);
    S.cursor.click(9.85); ui.claim(9.85, t4); K.at(10.0, () => t4.clN.hov.to(0, 100));
    S.caption(9.9, "M9 · CLAIM a tier", "tier 4's 150 coins", 1.0);
    const t5 = ui.trackCards[4];
    S.hover(11.2, ui.cardEl(t5), null, 500); ui.hoverCard(11.2, t5, true);
    S.cursor.click(11.45); ui.select(11.45, t5); ui.hoverCard(11.6, t5, false);
    S.caption(11.5, "The next tier", "its card shows the XP bar (170 / 200 after the daily); the task card reads PASS · TIER 5/19", 1.6);
    S.key(13.3, ["Q"], "Back to WEEKLY"); ui.jump(13.3, "weekly", 450);
    S.cursor.hide(14.6);
  });

  // ---------- console: pad focus, A / X / Y / B, LB / RB ----------
  K.demo("console", 14.0, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "20px" });
    const lob = TS.lobby(S.stage, K.W, K.H); lob.n.a.set(0);
    const D = TS.DATA(); D.daily[3].state = "claimed";            // no CLAIM up at open: focus starts on the selected task (live rule: the first CLAIM, else …)
    const ui = TS.build(S.stage, { mode: "console", closed: true, data: D });
    ui.open(0.2);
    S.tag(0.3, "Gamepad · TV · the board at 92 % (title-safe)");
    S.caption(0.4, "Console", "pad glyphs on every action; focus starts on the selected task", 1.6);
    const wc = (i) => ui.card("weekly", i), dc = (i) => ui.card("daily", i);
    ui.hoverCard(1.1, wc(0), true);
    S.key(1.8, ["▼"], "Next task", true); ui.hoverCard(1.8, wc(0), false); ui.hoverCard(1.8, wc(1), true);
    S.key(2.4, ["A"], "Select", true); ui.press(2.4, wc(1).cn); ui.select(2.4, wc(1));
    S.key(3.3, ["▶"], "To the task card", true); ui.hoverCard(3.3, wc(1), false); ui.ring(3.3, ui.detail.btn.hit);
    S.key(4.0, ["Y"], "Skip task", true); ui.skip(4.0, ui.D.rerollTo);
    S.key(4.6, ["Y"], "Sure", true); ui.skip(4.6, ui.D.rerollTo);
    S.key(5.8, ["◀"], "Back to the list", true); ui.ring(5.8, null); ui.hoverCard(5.8, wc(1), true);
    S.key(6.5, ["RB"], "Next section: DAILY", true); ui.hoverCard(6.5, wc(1), false); ui.jump(6.5, "daily"); ui.hoverCard(6.6, dc(0), true);
    S.key(7.3, ["▼"], "Next task", true); ui.hoverCard(7.3, dc(0), false); ui.hoverCard(7.3, dc(1), true);
    S.key(7.9, ["▼"], "Next task", true); ui.hoverCard(7.9, dc(1), false); ui.hoverCard(7.9, dc(2), true);
    S.key(8.5, ["A"], "Select", true); ui.press(8.5, dc(2).cn); ui.select(8.5, dc(2));
    S.key(9.5, ["X"], "Refresh", true); ui.refreshGo(9.5, ui.D.refreshTo);
    S.key(10.1, ["X"], "Sure", true); ui.refreshGo(10.1, ui.D.refreshTo);
    S.key(11.6, ["LB"], "Back to WEEKLY", true); ui.hoverCard(11.6, dc(2), false); ui.jump(11.6, "weekly"); ui.hoverCard(11.7, wc(1), true);
    S.key(12.6, ["B"], "Close", true); ui.hoverCard(12.6, wc(1), false); ui.press(12.6, ui.close.n); ui.close.go(12.65);
    K.at(12.65, () => lob.n.a.set(1));
  });

  // ---------- phone (in its device frame): the lobby, PASS, taps, a swipe ----------
  K.demo("phone", 13.4, (S) => {
    capAt({ left: "380px", top: "18px", bottom: "auto", width: "1160px", maxWidth: "1160px" });
    const dev = TS.device(S.stage, "phone", "Phone 19.5:9 · 844 × 390 pt · touch");
    const lob = TS.lobby(dev.el, dev.W, dev.H, true);
    const ui = TS.build(dev.el, { mode: "phone", W: dev.W, H: dev.H, closed: true });
    S.cursor.touch(true); S.cursor.show(0.2, 1250, 520);
    S.tap(1.0, () => [dev.x + lob.btn[0] * dev.zoom, dev.y + lob.btn[1] * dev.zoom], null, 600);
    const w = TS.wipe(dev.el, dev.W, dev.H, 1.05);
    K.at(w.coverAt, () => lob.n.a.set(0));
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "Phone · list left, task card right", "the list at 60 %, the task card at 80 %; cards 63 px = 48 pt; counts a step bigger", 2.0);
    const c1 = ui.card("weekly", 1);
    S.tap(3.4, ui.cardEl(c1), null, 550); ui.press(3.4, c1.cn); ui.select(3.4, c1);
    S.caption(3.45, "A tap selects", "it presses on touch-down; no hover on touch", 1.2);
    // a swipe up the list
    S.cursor.move(4.6, ui.cardEl(ui.card("weekly", 2)), 400); S.cursor.down(5.05);
    S.cursor.move(5.1, () => { const p = ui.cardEl(ui.card("weekly", 2))(); return [p[0], p[1] - 230]; }, 380);
    ui.scrollTo(5.1, ui.sectionScroll("daily") + 560, 520); S.cursor.up(5.5);
    S.caption(5.15, "Swipe to scroll", "the list follows the finger and settles in 0.3 s; the edges fade", 1.3);
    const d3 = ui.card("daily", 3);
    S.tap(7.0, ui.cardEl(d3), null, 550); ui.press(7.0, d3.cn); ui.select(7.0, d3);
    S.tap(8.2, ui.btnEl(d3.clHit), null, 500); ui.claim(8.2, d3);
    S.caption(8.25, "CLAIM on a phone", "CLAIM on the card and on the task card do the same", 1.3);
    S.tap(10.1, ui.btnEl(ui.close.hit), null, 600); ui.press(10.1, ui.close.n); ui.close.go(10.15);
    K.at(10.15, () => lob.n.a.set(1));
    S.cursor.hide(11.6);
  });

  // ---------- scaling: the same screen on PC, ultrawide, tablet, phone and TV ----------
  K.demo("scaling", 13.0, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "auto", top: "16px" });
    const scenes = [
      { kind: "pc", mode: "pc", cap: ["PC · 16:9", "the board at 100 % (1920 × 1080); AnchorPoint 0.5 / 0.5; scale = min(W / 1920, H / 1080)"] },
      { kind: "ultrawide", mode: "ultrawide", label: "Ultrawide 21:9", cap: ["Ultrawide · 21:9", "the board stays centred at full height; the blurred lobby fills the sides"] },
      { kind: "tablet", mode: "tablet", label: "Tablet 4:3 · touch", cap: ["Tablet · 4:3", "the board at 56 %; counts and amounts a step bigger; touch"] },
      { kind: "phone", mode: "phone", label: "Phone 19.5:9 · touch", cap: ["Phone · 19.5:9", "list left (60 %), task card right (80 %), X top-right; cards 48 pt tall"] },
      { kind: "tv", mode: "console", label: "Console · TV", cap: ["Console · TV", "the board at 92 % (title-safe), pad glyphs, the focus outline"] },
    ];
    const dur = 2.55;
    scenes.forEach((sc, k) => {
      const holder = K.h("div", "ts-abs", S.stage); holder.style.width = "1920px"; holder.style.height = "1080px"; holder.style.opacity = 0;
      const dev = TS.device(holder, sc.kind, sc.label);
      const ui = TS.build(dev.el, { mode: sc.mode, W: dev.W, H: dev.H, closed: true });
      const t0 = 0.1 + k * dur;
      K.at(t0, () => (holder.style.opacity = 1));
      if (k < scenes.length - 1) K.at(t0 + dur, () => (holder.style.opacity = 0));
      ui.open(t0 + 0.1);
      S.caption(t0 + 0.2, sc.cap[0], sc.cap[1], dur - 0.45);
      ui.select(t0 + 1.4, ui.card("weekly", 1));
      if (sc.mode === "console") ui.hoverCard(t0 + 1.0, ui.card("weekly", 0), true);
    });
  });
})();
