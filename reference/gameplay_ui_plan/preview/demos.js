// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so frame N is a
// pure function of time. Captions name the motion (PLAN §5 M# / E#). Numbers = PLAN.md = the live game's rules.
(() => {
  K.FONTS.push('20px "MontserratBlack"');
  const C = () => GP.C;

  // the board exactly as drawn (Figma comparison still)
  K.demo("still_board", 1, (S) => { const ui = GP.build(S.stage, { board: true }); ui.boardState(); });
  // the board in the game's terms (live names, keys, weapons) at rest
  K.demo("still_game", 1, (S) => { const ui = GP.build(S.stage, { mode: "TDM" }); ui.boardState(); });

  // a Duel round from the HUD's point of view (Duels are the mode with rounds): start, shooting, getting hit + regen,
  // empty + reload, switch, the splat that ends the round, ROUND WON, MATCH POINT, then abilities, F, top-up
  K.demo("tour", 21, (S) => {
    const ui = GP.build(S.stage, { mode: "DUEL" });
    ui.hideAnnounce(0); ui.hpSet(0, 200);
    ui.points(0, "L", 1); ui.points(0, "R", 1); ui.tag(0, 18, 1);
    ui.clockRun(0, 154, 21);
    ui.wipeOpen(0.15, 0.55);
    S.caption(0.1, "Duel · round 3", "the HUD is already on as your SPAWN wipe opens: no slide-in (like the video)", 2.0);
    ui.enemy.show(0.9);
    ui.burst(1.3, 8, 0.1, 22, { hitEvery: 2 });
    S.caption(1.3, "M6 · Firing", "the crosshair bar loses a tick a shot (one tick per round) · damage numbers in Luckiest Guy", 2.0);
    S.key(1.3, ["LMB"], "Fire");
    ui.damage(2.4, 28); ui.damage(2.95, 24);
    S.caption(2.4, "M4 · Hit + E1", "the number changes at once · the lost part flashes white, then shows red · red edge flash", 1.8);
    S.caption(4.25, "M5 · Regen (live)", "1.3 s after the last hit the bar fills back at 44 HP/s and the red shrinks", 1.4);
    ui.burst(3.4, 30, 0.1, 22, { hitEvery: 10 });
    S.caption(6.3, "M7 · Empty → M8 · Reload", "the bar's ticks go dim and flash pink · 0.2 s later the bar and the card refill from the bottom", 1.6);
    ui.switchTo(7.0, 1); S.key(7.0, ["2"], "Pistol");
    S.caption(7.0, "M10 · Switch", "the name changes at once, the new card grows, the bar shows the pistol's 12 ticks · the rifle's reload is cancelled (D8)", 1.4);
    ui.burst(7.95, 2, 0.22, 24, { kill: true, killDmg: 36, killHead: true });
    ui.killRow(8.22, "LiamBorn", C().yellow, "Ottolu12", C().pink);
    ui.xpLine(8.25, "kill", 5, "Kill"); ui.xpLine(8.5, "head", 3, "Headshot"); ui.tag(8.25, 19, 2);
    ui.roundWon(8.5); ui.points(8.6, "L", 2);
    S.caption(8.5, "M16-M18 · ROUND WON", "WON slams down in 0.14 s · green edge glow (E3) · light streaks (E4) — one frame", 2.6);
    ui.wipe(11.0, 0.4, 0.4, 0.55);
    ui.announceOut(11.4, 10); ui.hpSet(11.4, 200); ui.clearKillRows(11.4);
    ui.switchTo(11.4, 0); K.at(11.42, () => { ui.setAmmo(30, 0); ui.setAmmo(12, 1); ui.slots[0].emptyA.set(0); ui.slots[0].grey.set(0); });
    ui.matchPoint(12.0, 2.4);
    S.caption(12.0, "M19 · MATCH POINT", "you have 2 of 3: the same two-line look pops x1.3 → 1 and holds", 2.4);
    ui.enemy.show(13.0);
    ui.ability(14.7, 0, 20); S.key(14.7, ["X"], "Tidal Slam");
    S.caption(14.7, "M13 · Ability (live)", "the dark liquid floods the card and drains with the cooldown", 1.6);
    ui.quick(15.6); S.key(15.6, ["F"], "Quick Melee");
    S.caption(15.6, "M11 · F pill", "punches like your key pills and refills over the 0.9 s melee cooldown", 1.4);
    ui.burst(16.4, 10, 0.1, 22, { hitEvery: 2 });
    S.caption(17.6, "M6b · Top-up (live)", "0.5 s after you stop firing the bar's ticks light back up one by one", 1.6);
    ui.damage(18.8, 40);
    S.caption(18.8, "Hit again", "white chunk → red, then regen after 1.3 s", 2.0);
  });

  // the health bar in detail (live rules) + the board's overheal (only if overheal is ever added)
  K.demo("health", 8.8, (S) => {
    const ui = GP.build(S.stage, { mode: "TDM" }); ui.hideAnnounce(0); ui.hpSet(0, 200); ui.clockRun(0, 75, 9);
    ui.damage(0.6, 12); ui.damage(1.3, 24);
    S.caption(0.5, "M4 · Damage", "number at once · the lost part white for 0.3 s, then red · red edge flash 0.43 s (E1)", 1.9);
    S.caption(2.6, "M5 · Regen", "1.3 s after the last hit: +44 HP a second, the red shrinks as the green grows", 1.4);
    ui.damage(4.0, 72); ui.damage(4.7, 30);
    S.caption(4.0, "Big hits", "the white chunk is as wide as the damage", 1.6);
    S.caption(6.0, "Regen to full", "no overheal: your game caps HP at 200 (D5)", 2.6);
  });

  // the weapon panel in detail (live AK 30 / 1.6 s, pistol 12 / 1.1 s, grenade)
  K.demo("weapon", 16.6, (S) => {
    const ui = GP.build(S.stage, { mode: "TDM" }); ui.hideAnnounce(0); ui.hpSet(0, 200); ui.clockRun(0, 60, 17);
    ui.fire(0.4, 5, 0.1); S.caption(0.3, "M6 · Firing", "the crosshair bar loses a tick a shot · the panel keeps only the name", 1.4); S.key(0.4, ["LMB"], "Fire");
    S.caption(1.3, "M6b · Top-up (live)", "0.5 s after the last shot: a tick every 0.053 s back to 30", 1.0);
    ui.fire(1.9, 30, 0.1);
    S.caption(4.8, "M7 · Empty", "every tick dim, one pink flash · dark card · grey gun · the reload starts 0.2 s later", 0.9);
    S.caption(5.0, "M8 · Reload fill → M9 done", "the bar fills solid from the bottom and the dark card recedes over 1.6 s · then 30 ticks light up", 1.8);
    ui.fire(7.0, 12, 0.1);
    ui.switchTo(8.4, 1); S.key(8.4, ["2"], "Pistol"); S.caption(8.4, "M10 · Switch", "the name at once · cards resize in 0.12 s · the bar shows the pistol's 12 ticks", 1.2);
    ui.fire(8.9, 3, 0.25);
    ui.switchTo(9.9, 0); S.key(9.9, ["1"], "Rifle");
    ui.fire(10.2, 18, 0.1);
    ui.switchTo(12.2, 1); S.key(12.2, ["2"], "Pistol");
    S.caption(12.0, "Switch during a reload", "your game cancels it: the rifle card stays dark (D8) · back in hand it reloads", 2.0);
    ui.switchTo(12.9, 0); S.key(12.9, ["1"], "Rifle");
    ui.switchTo(15.0, 2); S.key(15.0, ["3"], "Grenade");
    S.caption(15.0, "Utility slot", "no magazine: the bar shows the ink tank as one solid arc", 0.9);
    ui.quick(15.8); S.key(15.8, ["F"], "Quick Melee");
  });

  // round end in a Duel: WON (+ flash) → wipe → MATCH POINT → (another time) LOST
  K.demo("roundwon", 12, (S) => {
    const ui = GP.build(S.stage, { mode: "DUEL" }); ui.hideAnnounce(0); ui.hpSet(0, 154);
    ui.points(0, "L", 1); ui.points(0, "R", 1); ui.tag(0, 21, 3); ui.clockRun(0, 131, 11);
    K.at(0, () => ui.setAmmo(17));
    ui.enemy.show(0); ui.burst(0.3, 5, 0.1, 26, { kill: true, killDmg: 30 });
    ui.killRow(0.75, "LiamBorn", C().yellow, "Ottolu12", C().pink);
    ui.roundWon(0.9); ui.points(1.0, "L", 2);
    S.caption(0.9, "M16 · ROUND WON", "WON slams x2.4 → x1 in 0.14 s (Quad In) · ROUND fades in 0.1 s", 1.6);
    S.caption(2.5, "E3 · Edge glow · E4 streaks", "glow full 0.25 s then fades over 1.4 s · streaks gone by 0.6 s", 1.8);
    ui.wipe(4.4, 0.4, 0.4, 0.55); ui.announceOut(4.8, 10);
    S.caption(4.4, "Between rounds", "your SPAWN splat wipe (live, unchanged)", 1.3);
    ui.matchPoint(5.8, 2.2);
    S.caption(5.8, "M19 · MATCH POINT", "MATCH small + POINT big · x1.3 → 1 in 0.15 s Back Out · holds, fades 0.3 s", 2.4);
    ui.roundEnd(9.0, "lost"); ui.points(9.1, "R", 2);
    S.caption(9.0, "M17 · ROUND LOST", "the same slam in red · no flash", 2.4);
  });

  // the kill feed in Luckiest Guy, the XP feed and the kill counter
  K.demo("feeds", 9, (S) => {
    const ui = GP.build(S.stage, { mode: "TDM" }); ui.hideAnnounce(0); ui.hpSet(0, 200); ui.clockRun(0, 50, 9); ui.tag(0, 18, 1);
    ui.killRow(0.5, "Eva_cookie24", C().cyan, "Ottolu12", C().pink);
    S.caption(0.5, "M15 · Kill feed row", "the whole row slides in 40 px from the left + fades in, 0.3 s Cubic Out (the video's pill)", 2.2);
    ui.killRow(1.5, "LiamBorn", C().yellow, "bot_jeams", C().cyan);
    ui.xpLine(1.55, "kill", 5, "Kill"); ui.tag(1.55, 19, 2);
    ui.killRow(2.6, "Eva_cookie24", C().cyan, "Ottolu12", C().pink);
    ui.killRow(3.5, "LiamBorn", C().yellow, "Eva_cookie24", C().cyan);
    ui.xpLine(3.55, "kill", 5, "Kill"); ui.xpLine(3.8, "head", 3, "Headshot"); ui.tag(3.55, 20, 3);
    S.caption(2.6, "Older rows step up", "one row in 0.2 s · 4 rows at most", 2.0);
    ui.killRow(4.6, "Eva_cookie24", C().cyan, "bot_jeams", C().pink);
    S.caption(4.6, "A fifth row", "pushes the oldest out (slides 40 px left + fades 0.3 s); rows live 8 s", 2.2);
    S.caption(6.8, "XP feed + kill counter", "live motions, unchanged (x1.25 feed since 11-06)", 2.0);
  });

  // ---------- scaling: the same HUD on each device ----------
  const DEV = [
    { label: "PC · 16:9 (1920 × 1080)", W: 1920, H: 1080, kind: "pc", s: 0.86 },
    { label: "Ultrawide · 21:9 (2560 × 1080)", W: 2560, H: 1080, kind: "pc", s: 0.7 },
    { label: "Tablet · 4:3 (1440 × 1080)", W: 1440, H: 1080, kind: "pc", s: 0.8 },
    { label: "Phone · 19.5:9 (844 × 390 pt)", W: 1097, H: 507, kind: "phone", s: 1.55, touch: true },
    { label: "Console / TV · title-safe 92 %", W: 1920, H: 1080, kind: "console", s: 0.86, safe: true },
  ];
  K.demo("scaling", 14, (S) => {
    const per = 2.8;
    DEV.forEach((d, i) => {
      const fw = d.W * d.s, fh = d.H * d.s;
      const frame = K.box(K.h("div", "gp-dev", S.stage), (1920 - fw) / 2 - 10, (1080 - fh) / 2 - 10 + 20, fw + 20, fh + 20);
      const scr = K.box(K.h("div", "scr", frame), 10, 10, d.W, d.H);
      scr.style.transformOrigin = "0 0"; scr.style.transform = `scale(${d.s})`;
      const ui = GP.build(scr, { W: d.W, H: d.H, kind: d.kind, mode: "TDM" }); ui.boardState(); ui.hideAnnounce(0);
      if (d.touch) {
        const tc = (x, y, r) => K.box(K.h("div", "gp-touch", scr), x - r, y - r, r * 2, r * 2);
        tc(150, d.H - 120, 70); tc(d.W - 110, d.H - 150, 46); tc(d.W - 205, d.H - 85, 36); tc(d.W - 60, d.H - 245, 30);
      }
      if (d.safe) K.box(K.h("div", "gp-safe", scr), d.W * 0.04, d.H * 0.04, d.W * 0.92, d.H * 0.92);
      const lab = K.box(K.h("div", "gp-devlabel", S.stage, d.label), 40, 24);
      const a = K.val(0);
      K.at(i * per, () => a.to(1, 250, "outQuad")); K.at((i + 1) * per - 0.25, () => a.to(i === DEV.length - 1 ? 1 : 0, 250, "outQuad"));
      ui.fire(i * per + 0.6, 3, 0.1);
      ui.damage(i * per + 1.1, 18);
      K.onRender(() => { frame.style.opacity = a.v; lab.style.opacity = a.v; });
    });
  });

  // ---------- side by side: the user's video (left) and this plan (right), same moments, same timing ----------
  K.demo("compare", 11.6, (S) => {
    const PW = 944, PH = 531, k = PW / 1920, Y = 214;
    const cap = document.getElementById("caption"); if (cap) { cap.style.top = "790px"; cap.style.left = "40px"; cap.style.maxWidth = "1840px"; }
    const lab = (x, txt) => { const l = K.box(K.h("div", "gp-devlabel", S.stage, txt), x, Y - 48); l.style.fontSize = "26px"; return l; };
    lab(14, "Your video"); lab(966, "INKSHOT · this plan (your game's rules)");
    const refBox = K.box(K.h("div", "gp-abs", S.stage), 10, Y, PW, PH); refBox.style.overflow = "hidden"; refBox.style.background = "#000";
    const ourBox = K.box(K.h("div", "gp-abs", S.stage), 966, Y, PW, PH); ourBox.style.overflow = "hidden"; ourBox.style.background = "#000";
    const segs = [];
    const addSeg = (t0, parts, refStart, refEnd, title, sub, setup, mode = "TDM", zoom = null) => {
      const imgs = [];
      for (const [key, from, to] of parts) for (const [f, rt] of window.REF[key]) if (rt >= from - 1e-6 && rt < to - 1e-6) {
        const im = K.h("img", "gp-img", refBox); im.src = `ref/${key}/${f}`; K.box(im, 0, 0, PW, PH); im.style.objectFit = "cover"; im.style.display = "none";
        imgs.push([rt, im]);
      }
      const box = K.box(K.h("div", "gp-abs", ourBox), 0, 0, 1920, 1080); box.style.transformOrigin = "0 0"; box.style.opacity = 0;
      // zoom = [x, y, w] of our board shown across the panel (the reference frames are pre-cropped to the same view)
      box.style.transform = zoom ? `scale(${PW / zoom[2]}) translate(${-zoom[0]}px, ${-zoom[1]}px)` : `scale(${k})`;
      const ui = GP.build(box, { mode }); ui.hideAnnounce(0);
      const rt = (refTime) => t0 + (refTime - refStart);
      setup(ui, rt);
      const t1 = t0 + (refEnd - refStart);
      segs.push({ t0, t1, imgs, box });
      S.caption(t0, title, sub, t1 - t0);
    };
    addSeg(0.4, [["hit", 122.6, 123.7], ["reload", 123.7, 127.95]], 122.6, 127.93, "Getting hit · empty · reload (video 2:02.6 – 2:07.9)",
      "same hits on the right · the ammo is on the crosshair bar · your AK reloads in 1.6 s (the video ~2.8 s) · your HP regenerates after 1.3 s", (ui, rt) => {
        ui.hpSet(0, 172); K.at(0, () => ui.setAmmo(9)); ui.enemy.show(0);
        ui.fire(rt(122.85), 9, 0.1222);
        ui.dmgNumber(rt(123.30), 72, "body"); ui.dmgNumber(rt(123.483), 12, "body"); ui.dmgNumber(rt(123.717), 24, "head"); ui.dmgNumber(rt(123.950), 24, "head");
        for (const tt of [123.30, 123.483, 123.717, 123.950]) { ui.enemy.hit(rt(tt)); ui.hitMarker(rt(tt), "hit"); }
        ui.damage(rt(122.967), 12); ui.damage(rt(123.067), 12); ui.damage(rt(124.6), 24);
        ui.clock(0, "1:14", 74); ui.clock(rt(123.85), "1:13", 73);
      });
    addSeg(5.9, [["switch", 240.55, 241.65]], 240.55, 241.65, "Switch while empty (video 4:00.6)",
      "the video keeps reloading in the holster (spinner) · your game cancels it, so the card stays dark (D8)", (ui, rt) => {
        ui.hpSet(0, 114); ui.autoReload = false; ui.emptyNow(0); ui.clock(0, "1:12", 72);
        ui.switchTo(rt(240.8), 1); ui.fire(rt(241.5), 1, 0.1);
      });
    addSeg(7.4, [["won", 161.75, 164.05]], 161.75, 164.05, "ROUND WON (video 2:41.9)",
      "flash, streaks and WON land on the same frame · WON slams in over 0.14 s", (ui, rt) => {
        ui.hpSet(0, 180); K.at(0, () => ui.setAmmo(17)); ui.clock(0, "1:13", 73); ui.points(0, "L", 1); ui.points(0, "R", 0);
        ui.roundWon(rt(161.933)); ui.points(rt(162.0), "L", 2);
        ui.killRow(rt(161.95), "LiamBorn", GP.C.yellow, "Ottolu12", GP.C.pink);
      }, "DUEL");
    addSeg(10.0, [["dmg", 151.40, 152.62]], 151.40, 152.60, "Damage numbers, zoomed (video 2:31.4 – 2:32.6)",
      "headshots 48 → 72 → 96 cream, body hits 108 → 120 pink · each hit pops with a white flash, then it settles smaller · Luckiest Guy on the right", (ui, rt) => {
        ui.hpSet(0, 200); K.at(0, () => ui.setAmmo(30)); ui.enemy.show(0); ui.clock(0, "0:42", 42);
        ui.dmgNumber(rt(151.30), 48, "head");
        const hits = [[151.600, 24, "head"], [151.733, 24, "head"], [151.867, 12, "body"], [152.300, 12, "body"]];
        for (const [tt, v, kind] of hits) { ui.dmgNumber(rt(tt), v, kind); ui.enemy.hit(rt(tt)); ui.hitMarker(rt(tt), kind === "head" ? "head" : "hit"); }
        ui.fire(rt(151.45), 10, 0.1);
      }, "TDM", [700, 300, 640]);
    K.onRender((t) => {
      for (const s of segs) {
        const on = t >= s.t0 - 1e-6 && t < s.t1 + 0.25;
        s.box.style.opacity = on ? 1 : 0;
        let best = null;
        if (on) { const rt = s.imgs.length ? s.imgs[0][0] + (Math.min(t, s.t1) - s.t0) : 0; for (const [r, im] of s.imgs) if (r <= rt + 1e-6) best = im; }
        for (const [, im] of s.imgs) im.style.display = im === best ? "block" : "none";
      }
    });
  });

  // the damage numbers up close (round 3): Luckiest Guy, one running total, pink body hits, cream -> yellow headshots, the pop
  // with its white flash, the settle, the splat (pinned, stays 1.5 s), a new enemy = a new total
  const zoomBox = (S, z, cx, cy) => { const b = K.box(K.h("div", "gp-abs", S.stage), 0, 0, 1920, 1080); b.style.transformOrigin = "0 0";
    b.style.transform = `scale(${z}) translate(${-(cx - 960 / z)}px, ${-(cy - 540 / z)}px)`; return b; };
  K.demo("damage", 10, (S) => {
    const ui = GP.build(zoomBox(S, 1.7, 1000, 470), { mode: "TDM" }); ui.hideAnnounce(0); ui.hpSet(0, 200); ui.clockRun(0, 58, 10);
    ui.enemy.show(0.3);
    const hit = (t, v, kind, mark = kind === "head" ? "head" : "hit") => { ui.dmgNumber(t, v, kind); ui.enemy.hit(t); ui.hitMarker(t, mark); };
    ui.fire(0.75, 6, 0.15);
    for (let i = 0; i < 5; i++) hit(0.78 + i * 0.15, 12, "body");
    S.caption(0.75, "Body hits · pink", "one running total in Luckiest Guy: 12 → 60 · each hit pops it ×1.25 with a white flash", 1.6);
    S.caption(1.7, "It settles", "0.15 s after the last hit it shrinks to ×0.65 and the pink deepens", 0.85);
    ui.fire(2.6, 3, 0.18);
    for (let i = 0; i < 3; i++) hit(2.63 + i * 0.18, 24, "head");
    S.caption(2.6, "Headshots · cream → yellow", "the same total takes the colour of the latest hit: 60 → 132", 1.8);
    S.caption(4.45, "It fades", "1.5 s after the last hit it fades out in 0.2 s", 0.5);
    ui.fire(5.0, 3, 0.2);
    hit(5.03, 12, "body"); hit(5.23, 12, "body"); ui.dmgNumber(5.43, 24, "killHead"); ui.enemy.hit(5.43); ui.hitMarker(5.43, "splat"); ui.enemy.splat(5.48);
    S.caption(5.0, "The splat", "the total stays where the enemy fell for 1.5 s, then fades · no red: the video keeps the hit colour (here a headshot)", 2.4);
    ui.enemy.show(7.1);
    ui.fire(7.5, 4, 0.15);
    for (let i = 0; i < 4; i++) hit(7.53 + i * 0.15, 12, "body");
    S.caption(7.5, "A new enemy", "a new total starts at 12", 2.2);
  });
  // before / after stills for the page: the live Pop numbers vs round 3
  K.demo("still_dmg_before", 2, (S) => { const ui = GP.build(zoomBox(S, 1.7, 1000, 470), { mode: "TDM", dmgLook: "Pop" }); ui.hideAnnounce(0); ui.enemy.show(0);
    ui.dmgNumber(0.6, 24, "body"); ui.dmgNumber(0.9, 24, "body"); ui.dmgNumber(1.2, 36, "head"); });
  K.demo("still_dmg_after", 2, (S) => { const ui = GP.build(zoomBox(S, 1.7, 1000, 470), { mode: "TDM" }); ui.hideAnnounce(0); ui.enemy.show(0);
    ui.dmgNumber(0.3, 48, "body"); ui.dmgNumber(0.6, 36, "body"); ui.dmgNumber(1.2, 24, "body"); });
  K.demo("still_dmg_head", 2, (S) => { const ui = GP.build(zoomBox(S, 1.7, 1000, 470), { mode: "TDM" }); ui.hideAnnounce(0); ui.enemy.show(0);
    ui.dmgNumber(0.3, 84, "body"); ui.dmgNumber(0.6, 24, "head"); ui.dmgNumber(1.2, 24, "head"); });

  // stills for the page
  K.demo("still_phone", 1, (S) => { const ui = GP.build(S.stage, { W: K.W, H: K.H, kind: "phone", mode: "TDM" }); ui.boardState(); ui.hideAnnounce(0); });
})();
