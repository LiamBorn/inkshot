// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so frame N is a
// pure function of time. Captions name the motion (PLAN.md §5 M#, E#; §6). The demo profile (TS.DATA): 3 weekly quests
// (the first selected, as the frame), 6 dailies (one finished, one claimed), 2 SPECIAL challenges, 5 Quest Rerolls.
(() => {
  const capAt = (o) => { const c = document.getElementById("caption"); Object.assign(c.style, o); };
  const W = (ui, sec, i) => ui.card(sec, i);
  // content y (board px) that puts the DAILY header at the top of the list
  const DAILY_TOP = 472;

  // ---------- still demos (checks + page stills) ----------
  K.demo("figma_check", 1, (S) => { TS.build(S.stage, { mode: "pc", figma: true }); });
  K.demo("rest", 1, (S) => { TS.build(S.stage, { mode: "pc" }); });
  // ★ 11-17: the state your Figma frame now shows (the picks in, the first daily under the pointer: its white outline)
  K.demo("figma_picks", 1, (S) => { const ui = TS.build(S.stage, { mode: "pc" }); ui.hoverCard(0, ui.card("daily", 0), true); });
  K.demo("rest_phone", 1, (S) => { TS.build(S.stage, { mode: "phone" }); });
  K.demo("rest_console", 1, (S) => { TS.build(S.stage, { mode: "console" }); });
  K.demo("rest_daily", 1, (S) => { TS.build(S.stage, { mode: "pc", sel: ["daily", 3], scroll: DAILY_TOP + 200 }); });
  K.demo("rest_special", 1, (S) => { TS.build(S.stage, { mode: "pc", sel: ["special", 0], scroll: 99999 }); });
  K.demo("rest_rewards", 1.5, (S) => { const ui = TS.build(S.stage, { mode: "pc" }); ui.viewTrack(0.05, true); });

  // ---------- tour: lobby → PASS → open → point, select → scroll → finish + CLAIM → Refresh → SKIP TASK → close ----------
  K.demo("tour", 17.6, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "28px" });
    const lob = TS.lobby(S.stage, K.W, K.H);
    const ui = TS.build(S.stage, { mode: "pc", closed: true });
    S.cursor.show(0.2, 1180, 640);
    S.caption(0.3, "Lobby → PASS", "TASKS opens behind the SPAWN splat wipe (your 10-13 pick, at its 11-06 speed)", 1.4);
    S.hover(0.95, lob.btn, () => lob.glowV.to(1, 100), 600);
    S.cursor.click(1.15);
    const w = TS.wipe(S.stage, K.W, K.H, 1.2);
    K.at(w.coverAt, () => { lob.n.a.set(0); lob.glowV.set(0); });
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "M1 · Open", "the list slides in from the left, rows 40 ms apart, bars fill; the task card from the right; ≈ 0.7 s", 1.8);
    // M2 point, M3 select a second weekly quest
    const c1 = W(ui, "weekly", 1);
    S.hover(3.2, ui.cardEl(c1), null, 600); ui.hoverCard(3.2, c1, true);
    S.caption(3.25, "M2 · Point at a task", "the white outline (your frame's hover look) + 1.5 % grow, 0.12 s", 0.9);
    S.cursor.click(3.75); ui.press(3.75, c1.cn); ui.select(3.75, c1); ui.hoverCard(3.9, c1, false);
    S.caption(3.8, "M3 · Select", "the yellow outline moves, a shine crosses the card, the task card swaps its words in 0.3 s", 1.3);
    // M10 scroll to DAILY
    S.hover(5.2, [520, 640], null, 400);
    ui.scrollTo(5.3, DAILY_TOP, 320);
    S.caption(5.3, "M10 · Scroll (wheel, drag, right stick)", "0.3 s Cubic Out; the edges fade while there is more; a thin bar shows while it moves", 1.3);
    // M8 a daily finishes while open → CLAIM pops; M9 claim it
    const d2 = W(ui, "daily", 2);
    ui.progress(6.7, d2, 5);
    S.caption(6.75, "M8 · Finished while open", "the count pops, the bar fills, then CLAIM pops up (hidden until done: your 11-04 rule)", 1.4);
    S.hover(8.15, ui.btnEl(d2.clHit), () => d2.clN.hov.to(1, 120), 500);
    S.cursor.click(8.45); ui.claim(8.45, d2); K.at(8.6, () => d2.clN.hov.to(0, 100));
    S.caption(8.5, "M9 · CLAIM", "coins and gems fly into the counters and count up, the XP goes to PASS, CLAIMED ✓ takes CLAIM's place", 1.4);
    // M6 Refresh (SURE?, then the unfinished dailies redraw), then Refresh hides until tomorrow
    S.hover(10.0, ui.btnEl(ui.refresh.hit), () => ui.refresh.n.hov.to(1, 120), 500);
    S.cursor.click(10.2); ui.refreshGo(10.2, ui.D.refreshTo);
    S.caption(10.25, "M6 · Refresh = today's RESET", "the first press asks SURE? for 2 s (your RESET rule) …", 0.8);
    S.cursor.click(10.9); ui.refreshGo(10.9, ui.D.refreshTo); K.at(10.95, () => ui.refresh.n.hov.to(0, 100));
    S.caption(11.05, "M6 · … the unfinished dailies redraw", "they fold and unfold 40 ms apart; Refresh hides until tomorrow (hide-until-usable)", 1.3);
    // back up, M7 SKIP TASK on the selected weekly quest
    ui.scrollTo(12.5, 0, 320);
    S.hover(13.1, ui.btnEl(ui.detail.btn.hit), () => ui.hoverBtn(13.1, ui.detail.btn.n, true), 600);
    S.cursor.click(13.35); ui.skip(13.35, ui.D.rerollTo);
    S.caption(13.4, "M7 · SKIP TASK", "SURE? first; the second press spends one Quest Reroll: the card folds into a new quest of the same tier, ×2 → ×1", 1.5);
    S.cursor.click(13.95); ui.skip(13.95, ui.D.rerollTo); ui.hoverBtn(14.1, ui.detail.btn.n, false);
    // M12 close
    S.hover(15.2, ui.btnEl(ui.close.hit), () => ui.hoverBtn(15.2, ui.close.n, true), 600);
    S.cursor.click(15.45); ui.press(15.45, ui.close.n); ui.close.go(15.5);
    S.caption(15.5, "M12 · Close (X, B, Esc, Backspace)", "everything slides out and fades in 0.2 s; no wipe on the way out", 1.6);
    K.at(15.75, () => { lob.n.a.set(0); lob.n.a.to(1, 240, "outQuad"); });
    S.cursor.hide(16.9);
  });

  // ---------- controls: hover + press on every button, a weekly quest finishing, SURE? timing out, the timer warning ----------
  K.demo("controls", 15.6, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "28px" });
    const D = TS.DATA(); D.dayLeft = 3604;                        // E7: the daily timers cross one hour during the demo
    const ui = TS.build(S.stage, { mode: "pc", data: D });
    S.cursor.show(0.1, 1000, 640);
    S.caption(0.2, "M5 · Point at a button", "every button grows 5 % in 0.12 s Quad Out; nothing moves at rest", 2.4);
    S.hover(0.7, ui.btnEl(ui.refresh.hit), null, 450); ui.hoverBtn(0.7, ui.refresh.n, true); ui.hoverBtn(1.15, ui.refresh.n, false);
    S.hover(1.65, ui.btnEl(ui.detail.btn.hit), null, 450); ui.hoverBtn(1.65, ui.detail.btn.n, true); ui.hoverBtn(2.1, ui.detail.btn.n, false);
    S.hover(2.6, ui.btnEl(ui.close.hit), null, 450); ui.hoverBtn(2.6, ui.close.n, true); ui.hoverBtn(3.05, ui.close.n, false);
    S.caption(3.2, "E7 · Under one hour", "the daily timers turn orange at 0:59:59", 1.6);
    // M7 SURE? that times out
    S.hover(4.6, ui.btnEl(ui.detail.btn.hit), null, 500); ui.hoverBtn(4.6, ui.detail.btn.n, true);
    S.cursor.click(4.8); ui.skip(4.8, D.rerollTo); ui.hoverBtn(5.0, ui.detail.btn.n, false);
    S.caption(4.85, "M4 · Press + SURE?", "a squash (0.94 in 0.06 s, back in 0.14 s Back Out); SURE? turns the button orange for 2 s …", 1.4);
    S.hover(5.6, [1000, 700], null, 500);
    S.caption(6.85, "… and lets go after 2 s", "nothing is spent unless you press again", 1.2);
    // M8 weekly: a weekly quest finishes while open (paid at once: no CLAIM)
    const w1 = ui.card("weekly", 1);
    S.hover(8.0, ui.cardEl(w1), null, 500); ui.hoverCard(8.0, w1, true);
    S.cursor.click(8.25); ui.select(8.25, w1); ui.hoverCard(8.4, w1, false);
    ui.progress(9.2, w1, 40);
    S.caption(9.25, "M8 · A weekly quest finishes", "weekly quests pay the moment they finish: coins fly in, its 2× Coin Boost floats up, COMPLETE ✓", 1.6);
    // M3 SPECIAL at the bottom of the list
    ui.scrollTo(11.2, 99999, 420);
    S.caption(11.2, "SPECIAL (D11)", "your live SPECIAL challenges stay: their own section after DAILY, the same cards", 1.6);
    const s0 = ui.card("special", 1);
    S.hover(12.3, ui.cardEl(s0), null, 500); ui.hoverCard(12.3, s0, true);
    S.cursor.click(12.55); ui.select(12.55, s0); ui.hoverCard(12.7, s0, false);
    S.caption(12.6, "M3 · A SPECIAL challenge", "the task card's banner reads SPECIAL; no button until it is done", 1.4);
    S.cursor.hide(14.9);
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
    S.key(6.5, ["RB"], "Next section: DAILY", true); ui.hoverCard(6.5, wc(1), false); ui.scrollTo(6.5, DAILY_TOP, 320); ui.hoverCard(6.6, dc(0), true);
    S.key(7.3, ["▼"], "Next task", true); ui.hoverCard(7.3, dc(0), false); ui.hoverCard(7.3, dc(1), true);
    S.key(7.9, ["▼"], "Next task", true); ui.hoverCard(7.9, dc(1), false); ui.hoverCard(7.9, dc(2), true);
    S.key(8.5, ["A"], "Select", true); ui.press(8.5, dc(2).cn); ui.select(8.5, dc(2));
    S.key(9.5, ["X"], "Refresh", true); ui.refreshGo(9.5, ui.D.refreshTo);
    S.key(10.1, ["X"], "Sure", true); ui.refreshGo(10.1, ui.D.refreshTo);
    S.key(11.6, ["LB"], "Back to WEEKLY", true); ui.hoverCard(11.6, dc(2), false); ui.scrollTo(11.6, 0, 320); ui.hoverCard(11.7, wc(1), true);
    S.key(12.6, ["B"], "Close", true); ui.hoverCard(12.6, wc(1), false); ui.press(12.6, ui.close.n); ui.close.go(12.65);
    K.at(12.9, () => lob.n.a.to(1, 240, "outQuad"));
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
    ui.scrollTo(5.1, DAILY_TOP + 120, 520); S.cursor.up(5.5);
    S.caption(5.15, "Swipe to scroll", "the list follows the finger and settles in 0.3 s; the edges fade", 1.3);
    const d3 = ui.card("daily", 3);
    S.tap(7.0, ui.cardEl(d3), null, 550); ui.press(7.0, d3.cn); ui.select(7.0, d3);
    S.tap(8.2, ui.btnEl(d3.clHit), null, 500); ui.claim(8.2, d3);
    S.caption(8.25, "CLAIM on a phone", "CLAIM on the card and on the task card do the same", 1.3);
    S.tap(10.1, ui.btnEl(ui.close.hit), null, 600); ui.press(10.1, ui.close.n); ui.close.go(10.15);
    K.at(10.45, () => { lob.n.a.set(0); lob.n.a.to(1, 240, "outQuad"); });
    S.cursor.hide(11.6);
  });

  // ---------- PASS: the season track kept from your Missions page (D12): VIEW ALL, tier CLAIMs, XP from a daily ----------
  K.demo("pass", 15.2, (S) => {
    capAt({ left: "auto", right: "40px", bottom: "28px" });
    const ui = TS.build(S.stage, { mode: "pc" });
    S.cursor.show(0.1, 1000, 700);
    S.caption(0.2, "PASS (D12)", "your season track stays: tier, XP to the next tier, the next reward, your Koi Crate portrait (11-05)", 2.2);
    const pv = ui.pass.view;
    S.hover(2.5, ui.btnEl(pv.hit), () => ui.hoverBtn(2.5, pv.n, true), 600);
    S.cursor.click(2.75); ui.viewTrack(2.75, true); ui.hoverBtn(2.9, pv.n, false);
    S.caption(2.8, "M13 · VIEW ALL", "the tasks fold away 20 ms apart, the title becomes REWARDS, the 19 tiers rise 30 ms apart", 1.6);
    const t3 = ui.trackCards[2], t4 = ui.trackCards[3];
    S.hover(4.9, ui.btnEl(t3.clHit), () => t3.clN.hov.to(1, 120), 550);
    S.cursor.click(5.15); ui.claim(5.15, t3); K.at(5.3, () => t3.clN.hov.to(0, 100));
    S.caption(5.2, "M9 · CLAIM a tier", "tier 3's 2× XP Boost floats up; the PASS count goes 2 → 1", 1.3);
    S.hover(6.7, ui.btnEl(t4.clHit), () => t4.clN.hov.to(1, 120), 450);
    S.cursor.click(6.95); ui.claim(6.95, t4); K.at(7.1, () => t4.clN.hov.to(0, 100));
    S.caption(7.0, "M9 · CLAIM a tier", "tier 4's 150 coins fly into the counter; nothing left to claim, so the tag pops away", 1.4);
    ui.scrollTo(8.6, 330, 420);
    S.caption(8.6, "Tier 5 and on", "the current tier shows its XP bar; later tiers wait, greyed", 1.3);
    S.hover(10.2, ui.btnEl(pv.hit), () => ui.hoverBtn(10.2, pv.n, true), 600);
    S.cursor.click(10.45); ui.viewTrack(10.45, false); ui.hoverBtn(10.6, pv.n, false);
    S.caption(10.5, "Back to TASKS", "the same button, now TASKS (or RT / B on a pad)", 1.1);
    ui.scrollTo(11.4, 600, 320);                                   // the finished daily (row 4) fully in view
    const d3 = ui.card("daily", 3);
    S.hover(12.4, ui.btnEl(d3.clHit), () => d3.clN.hov.to(1, 120), 600);
    S.cursor.click(12.65); ui.claim(12.65, d3); K.at(12.8, () => d3.clN.hov.to(0, 100));
    S.caption(12.7, "A daily's 50 PASS XP", "coins and gems fly into the counters; +50 XP fills the PASS bar (120 → 170 / 200)", 1.8);
    S.cursor.hide(14.8);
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
