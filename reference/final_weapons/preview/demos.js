// Demos for PLAN.md -> videos/*.mp4 (see the second part of this file for the videos). Still demos first: the frame as drawn
// (frame: true, your copy) and the game's data (★ copy fixes) at rest, used for the Figma comparison and the page's stills.
(() => {
  const ART = "art/";
  const pic = (parent, file, W, H, blur) => { const im = K.h("img", "fw-img", parent); im.src = ART + file; K.box(im, 0, 0, W, H); im.style.objectFit = "cover";
    if (blur) { im.style.filter = "blur(12px) brightness(.72)"; im.style.transform = "scale(1.04)"; } return im; };
  FW.pic = pic;
  K.demo("still_frame", 1, (S) => { FW.build(S.stage, { mode: "pc", frame: true }); });
  K.demo("still_rest", 1, (S) => { FW.build(S.stage, { mode: "pc" }); });
  K.demo("still_sniper", 1, (S) => { FW.build(S.stage, { mode: "pc", sel: 3 }); });
  K.demo("still_util", 1, (S) => { FW.build(S.stage, { mode: "pc", tab: 2, sel: 1 }); });
  K.demo("still_ability", 1, (S) => { FW.build(S.stage, { mode: "pc", tab: 3 }); });
  K.demo("still_skins", 2, (S) => { const ui = FW.build(S.stage, { mode: "pc" }); ui.skins(0.1, true); });
  K.demo("still_phone", 1, (S) => { FW.build(S.stage, { mode: "phone", W: K.W, H: K.H }); });
  K.demo("still_tablet", 1, (S) => { const d = FW.device(S.stage, "tablet", "Tablet 4:3"); FW.build(d.el, { mode: "tablet", W: d.W, H: d.H }); });
})();
(() => {
  K.demo("still_range", 6, (S) => {
    const r = RG.build(S.stage, { item: FW.DATA.tabs[0].items[3] });
    RG.intro(0, 10); RG.hud(0.05);
    RG.aimAt(0.1, RG.dummies.mid, false, 100);
    RG.snipe(0.4, RG.dummies.mid, false, 120);
    RG.aimAt(1.3, RG.dummies.far, true, 300); RG.zoom(1.3, true);
    RG.snipe(1.8, RG.dummies.far, true, 210);
    RG.grenade(3.2, RG.dummies.near);
  });
})();

// ---------- the videos ----------
(() => {
  const at = (t, fn) => K.at(t, fn);
  const pic = FW.pic;
  const LOADOUT = [725, 1000];   // the lobby's LOADOUT tab (LobbyHUDNewPolished capture)
  const LOBBY_COINS = 143879;    // the capture's coins, so the cut matches
  const capUp = (y = 96) => at(0, () => { const c = document.getElementById("caption"); if (c) { c.style.top = "auto"; c.style.bottom = y + "px"; c.style.left = "330px"; c.style.right = "auto"; c.style.maxWidth = "1000px"; } });
  const capTop = () => at(0, () => { const c = document.getElementById("caption"); if (c) { c.style.top = "18px"; c.style.bottom = "auto"; c.style.left = "420px"; c.style.right = "auto"; c.style.maxWidth = "1080px"; } });
  const inDevice = (stage, kind, label, o = {}) => { const d = FW.device(stage, kind, label); return Object.assign(FW.build(d.el, Object.assign({ mode: kind === "ultrawide" ? "pc" : kind, W: d.W, H: d.H }, o)), { dev: d }); };

  // ---------- 1. PC tour: LOADOUT -> wipe -> open -> hover -> select -> a locked gun (BUY) -> TEST selected -> tabs -> Legendary -> BACK ----------
  K.demo("tour", 15.0, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = FW.build(S.stage, { mode: "pc", closed: true, coins: LOBBY_COINS });
    S.caption(0.2, "Opening Weapons from the lobby's LOADOUT tab (★ D1)", "your SPAWN wipe plays first, as on every final-look menu since 10-13 (today's minimal screen skips it)", 2.1);
    S.cursor.show(0.3, 960, 640);
    S.tap(1.15, LOADOUT, null, 650);
    const w = FW.wipe(ui.scr, 1920, 1080, 1.25);
    at(w.coverAt, () => ui.A.bg.set(1));
    ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.3);
    S.caption(2.4, "M1 · It opens (≈ 0.65 s)", "title, tabs 50 ms apart, cards 35 ms apart; your Ink AK takes the Selected look; the stats count up", 2.3);
    S.cursor.show(3.7, 700, 700);
    S.caption(4.0, "M3 · Hover a card", "it grows 4 %, the gun lifts 8 px, the shadow deepens; no ink on hover", 1.6);
    S.hover(4.0, () => ui.el.card(1), null, 400); ui.hoverCard(4.0, 1);
    S.hover(4.45, () => ui.el.card(2), null, 300); ui.hoverCard(4.45, 2);
    S.hover(4.95, () => ui.el.card(1), null, 300); ui.hoverCard(4.95, 1);
    S.cursor.click(5.3); ui.select(5.3, 1);
    S.caption(5.6, "M5 · Click: the Ink Burst Rifle (Uncommon) takes your Selected look", "the name tag pops, the picture swaps (0.24 s Back Out), the numbers count to its real stats", 2.1);
    S.hover(7.0, () => ui.el.card(3), null, 450); ui.hoverCard(7.0, 3);
    S.cursor.click(7.35); ui.select(7.35, 3); ui.hoverCard(7.4, null);
    S.caption(7.75, "M6 · A locked gun: BUY pops in right of TEST", "hidden until it can be used (your 11-04 rule); Ink Sniper, Epic, 3,000 coins", 2.0);
    S.hover(8.9, () => ui.el.test, () => ui.hover.test(true), 550);
    S.caption(9.2, "TEST, the main action, wears its white splat while selected", "CLAIM's rule (11-04); other buttons only splat on a click (TEST in the Test Range video)", 1.9);
    S.hover(10.1, () => ui.el.tab(2), () => ui.hover.test(false), 450);
    S.cursor.click(10.4); ui.tabTo(10.4, 2);
    S.caption(10.7, "M2 · Tabs: your white splat moves to the open tab", "the cards fold out (15 ms apart) and the tab's own rise (35 ms apart)", 1.8);
    S.hover(11.5, () => ui.el.card(1), null, 450); ui.hoverCard(11.5, 1);
    S.cursor.click(11.85); ui.select(11.85, 1); ui.hoverCard(11.9, null);
    S.caption(12.15, "Legendary: one sheen sweep on select (E6)", "Ink RPG, 3,500 coins; Epic gets it too; no idle loops", 1.5);
    S.hover(13.55, () => ui.el.back, () => ui.hover.back(true), 550);
    S.cursor.click(13.9); at(13.9, () => { ui.press.back(); ui.hover.back(false); }); ui.close(13.95);
    S.cursor.move(14.4, [960, 640], 400);
  });

  // ---------- 2. Every rarity you can pick, the skins (rarities too), BUY you can't afford, SOON, PASSIVES ----------
  K.demo("rarities", 19.0, (S) => {
    const ui = FW.build(S.stage, { mode: "pc", coins: 1240 });
    S.cursor.show(0.1, 760, 720);
    S.caption(0.2, "Every rarity a player can pick: your five card colours are the game's tiers", "Primary: Common Ink AK · Uncommon Burst Rifle · Rare Shotgun · Epic Sniper (a newer player: 1,240 coins)", 2.6);
    S.hover(0.7, () => ui.el.card(1), null, 450); S.cursor.click(1.0); ui.select(1.0, 1);
    S.hover(1.6, () => ui.el.card(2), null, 400); S.cursor.click(1.9); ui.select(1.9, 2);
    S.hover(2.9, () => ui.el.side("buy"), null, 550); S.cursor.click(3.25); ui.buy(3.25);
    S.caption(3.2, "Can't afford it: BUY shakes, \"Not enough coins\", the coins' \"+\" bumps (E5)", "the \"+\" says Soon! until coins can be bought (your Shop plan)", 1.9);
    S.hover(4.6, () => ui.el.card(3), null, 550); S.cursor.click(4.95); ui.select(4.95, 3);
    S.caption(5.2, "Epic: Ink Sniper", "Epic and Legendary cards sweep a sheen once when selected", 1.2);
    S.hover(6.2, () => ui.el.tab(2), null, 450); S.cursor.click(6.5); ui.tabTo(6.5, 2);
    S.hover(7.3, () => ui.el.card(1), null, 450); S.cursor.click(7.6); ui.select(7.6, 1);
    S.caption(7.3, "Utility: Common Ink Grenade · Legendary Ink RPG", "the RPG's stats show its cooldown (8 s) and its real sustained DPS (★ D21)", 1.8);
    S.hover(8.9, () => ui.el.tab(3), null, 450); S.cursor.click(9.2); ui.tabTo(9.2, 3);
    S.hover(9.95, () => ui.el.card(1), null, 400); S.cursor.click(10.25); ui.select(10.25, 1);
    S.hover(10.75, () => ui.el.card(2), null, 350); S.cursor.click(11.0); ui.select(11.0, 2);
    S.caption(9.6, "Ability: Rare Tidal Slam · Epic Ink Tempest · two SOON", "a SOON card shakes and says so; ability stats show the real cooldowns (20 s / 16 s) and key X (★ D21)", 2.3);
    S.hover(12.0, () => ui.el.tab(0), null, 500); S.cursor.click(12.3); ui.tabTo(12.3, 0);
    S.hover(13.1, () => ui.el.side("skins"), null, 450); S.cursor.click(13.4); ui.skins(13.4, true);
    S.caption(13.6, "M9 · SKINS: the Ink AK's 14 looks, each in its rarity colour (★ D9)", "Default, yours (rarest first, stars on the tag), then the ones you can still get and where they drop", 2.6);
    S.hover(14.5, () => ui.el.card(2), null, 450); S.cursor.click(14.8); ui.select(14.8, 2);
    S.caption(15.0, "Click one of yours: you wear it (per gun, today's RequestWearSkin)", "the gun recolours: today's placeholder two-colour looks", 1.6);
    S.cursor.down(16.0); S.cursor.move(16.05, [380, 520], 420); ui.scrollTo(16.05, 1.2); S.cursor.up(16.5);
    S.hover(16.75, () => ui.el.card(6), null, 400); S.cursor.click(17.05); ui.select(17.05, 6);
    S.caption(16.9, "A locked look: preview it, and its tag says where it drops", "Hi-Score: Neon Arcade Crate", 1.6);
    S.hover(18.1, () => ui.el.side("skins"), null, 450); S.cursor.click(18.45); ui.skins(18.45, false);
  });

  // ---------- 3. PASSIVES (the stand-in pop-up, ★ D10 / D11) ----------
  K.demo("passives", 7.0, (S) => {
    const ui = FW.build(S.stage, { mode: "pc" });
    S.cursor.show(0.1, 1100, 760);
    S.caption(0.2, "M8 · PASSIVES: today's 3 per gun, 2 on, unlocked by kills (10 / 50 / 150)", "a stand-in in your frame's style; design it in Figma first (★ D11)", 2.6);
    S.hover(0.7, () => ui.el.side("passives"), null, 450); S.cursor.click(1.0); ui.passives(1.0, true);
    S.hover(2.0, () => ui.el.passive(2), null, 450); S.cursor.click(2.3); ui.togglePassive(2.3, 2, false);
    S.hover(2.9, () => ui.el.passive(1), null, 350); S.cursor.click(3.2); ui.togglePassive(3.2, 1, true);
    S.caption(3.1, "A press turns one on or off (two at a time)", "it stays your gun's set for every loadout (today's SetPassives)", 1.9);
    S.hover(4.6, () => ui.el.side("passives"), null, 500); S.cursor.click(4.95); ui.passives(4.95, false);
    S.caption(5.0, "PASSIVES again (or B) closes it", "it shrinks back into its button (0.16 s Cubic In)", 1.6);
  });

  // ---------- 4. TEST -> the Test Range -> EXIT -> back -> BUY ----------
  K.demo("test", 20.0, (S) => {
    capUp(150);
    const sn = FW.DATA.tabs[0].items[3];
    const ui = FW.build(S.stage, { mode: "pc", sel: 3, coins: LOBBY_COINS });
    const rg = K.h("div", "fw-abs", S.stage); K.box(rg, 0, 0, 1920, 1080);
    const r = RG.build(rg, { item: sn, landing: true });
    const rA = K.val(0); K.onRender(() => { rg.style.opacity = rA.v; rg.style.display = rA.v > 0.001 ? "block" : "none"; });
    S.cursor.show(0.2, 1250, 700);
    S.caption(0.2, "M11 · TEST: try any gun, even one you don't own (★ D17)", "TEST wears its splat while selected; the click lands it with 10 drops, then a wipe in the gun's rarity colour", 2.6);
    S.hover(0.9, () => ui.el.test, () => ui.hover.test(true), 550);
    S.cursor.click(1.5); ui.test(1.5);
    const w = FW.wipe(S.stage, 1920, 1080, 1.65, FW.RANK[sn.rank].face);
    S.cursor.hide(1.7);
    at(w.coverAt, () => { ui.A.all.set(0); ui.A.bg.set(0); rA.set(1); });
    RG.landing(w.revealAt + 0.3); RG.intro(w.revealAt + 0.15, 1100); RG.hud(w.revealAt + 0.9);
    S.caption(3.3, "The Test Range: your own private area (★ D19, client-only)", "you Super Jump in; dummies at 12 / 25 / 50 studs and one strafing; the gun's real numbers; nothing reaches the server", 2.8);
    const D = RG.dummies;
    RG.aimAt(3.6, D.mid, false, 380);
    RG.snipe(4.1, D.mid, false, 120);
    S.key(4.1, ["LMB"], "Fire");
    RG.aimAt(5.0, D.mid, true, 260);
    RG.snipe(5.3, D.mid, true, 210);
    S.caption(5.0, "Charge, fire: red Ink hit numbers (the match's), headshots bigger", "120 body, then a 210 headshot: the dummy splats in a goo burst and comes back on reset", 2.0);
    S.key(6.5, ["RMB"], "Zoom");
    RG.aimAt(6.5, D.far, true, 380); RG.zoom(6.6, true);
    RG.snipe(7.05, D.far, true, 210);
    S.caption(7.1, "RMB zoom: the scope view", "the 50-stud dummy, one headshot", 1.4);
    RG.zoom(8.15, false);
    RG.aimAt(8.3, D.mover, false, 300, 0.95);
    RG.snipe(8.65, D.mover, false, 120);
    S.caption(8.6, "The strafing dummy (tracking practice)", "", 1.2);
    RG.aimAt(9.7, D.near, false, 300);
    S.key(10.0, ["G"], "Grenade");
    RG.grenade(10.0, D.near);
    S.caption(10.0, "G throws your grenade, X fires your ability", "their own client sims (BombSim, TidalSlamSim, InkTempestSim); 140 → 40 by distance", 1.8);
    S.key(11.9, ["T"], "Reset");
    RG.reset(11.9);
    S.caption(11.9, "T resets the dummies and the ink", "the DPS meter starts over", 1.4);
    S.cursor.show(13.0, 1500, 800);
    S.hover(13.4, () => RG.el.buy, () => RG.buyHover(13.4, true), 500);
    S.caption(13.3, "Locked? BUY it right here, or EXIT", "EXIT / B / Backspace: the wipe takes you back to Weapons as you left it", 1.6);
    S.hover(14.3, () => RG.el.exit, () => { RG.buyHover(14.3, false); RG.exitHover(14.3, true); }, 600);
    S.cursor.click(14.7); RG.exitPress(14.7);
    const w2 = FW.wipe(S.stage, 1920, 1080, 14.8, FW.RANK[sn.rank].face);
    at(w2.coverAt, () => { rA.set(0); ui.returnTo(w2.coverAt + 0.01); });
    S.caption(15.9, "Back where you were: Ink Sniper still selected", "", 1.2);
    S.hover(16.6, () => ui.el.side("buy"), null, 600);
    S.cursor.click(17.0); ui.buy(17.0);
    S.caption(17.2, "M7 · BUY: −3,000 coins, the lock pops off, BUY leaves (★ D8)", "a toast: pick it in your loadout when you join a match (your no-Equip rule, 10-29)", 2.6);
  });

  // ---------- 5. Console / TV ----------
  K.demo("console", 14.0, (S) => {
    pic(S.stage, "lobby/lobby_polished.jpg", 1920, 1080);
    const ui = FW.build(S.stage, { mode: "console", closed: true, safeScale: 0.92, coins: LOBBY_COINS });
    const safe = K.h("div", "fw-safe", S.stage); K.box(safe, 1920 * 0.04, 1080 * 0.04, 1920 * 0.92, 1080 * 0.92);
    const sa = K.val(0); K.onRender(() => (safe.style.opacity = sa.v));
    S.tag(0.1, "Gamepad");
    S.caption(0.2, "Console / TV", "LOADOUT with the D-pad + A; the board scales to 92 % so it sits inside the TV-safe area (dashed)", 2.4);
    S.key(0.6, ["A"], "LOADOUT", true);
    const w = FW.wipe(ui.scr, 1920, 1080, 0.8);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    at(w.revealAt + 0.1, () => sa.to(1, 200)); at(w.revealAt + 2.4, () => sa.to(0, 300));
    const tF = w.revealAt + 0.8;
    ui.focus(tF, () => ui.el.card(0)); ui.hoverCard(tF, 0);
    S.caption(tF, "E9 · The ring starts on your selected card (★ D14)", "the D-pad moves it (0.12 s glide); the focused card wears the hover look; A selects", 2.6);
    [[1, "▶"], [2, "▶"], [3, "▼"]].forEach(([i, k2], j) => { const tt = tF + 0.55 + 0.5 * j; S.key(tt, [k2], "", true, 0.4); ui.focus(tt, () => ui.el.card(i)); ui.hoverCard(tt, i); });
    const tA = tF + 2.3;
    S.key(tA, ["A"], "Select", true); ui.select(tA, 3);
    S.key(tA + 1.0, ["RB"], "Next tab", true); ui.tabTo(tA + 1.0, 1); ui.focus(tA + 1.5, () => ui.el.card(0)); ui.hoverCard(tA + 1.5, 0);
    S.caption(tA + 1.0, "LB / RB switch tabs", "the ring jumps to the tab's selected card", 1.6);
    S.key(tA + 2.4, ["LB"], "", true); ui.tabTo(tA + 2.4, 0); ui.focus(tA + 2.9, () => ui.el.card(0)); ui.hoverCard(tA + 2.9, 0);
    S.caption(tA + 3.3, "X = SKINS · Y = TEST · B = back", "the glyphs sit on the buttons; B leaves SKINS first, then closes", 2.4);
    S.key(tA + 3.4, ["X"], "SKINS", true); ui.skins(tA + 3.4, true); ui.focus(tA + 3.9, () => ui.el.card(1)); ui.hoverCard(tA + 3.9, 1);
    S.key(tA + 5.0, ["B"], "Guns", true); ui.skins(tA + 5.0, false); ui.focus(tA + 5.5, () => ui.el.card(0)); ui.hoverCard(tA + 5.5, 0);
    S.key(tA + 6.2, ["B"], "BACK", true); at(tA + 6.2, () => ui.press.back()); ui.focus(tA + 6.2, () => ui.el.back, false); ui.close(tA + 6.25);
  });

  // ---------- 6. Phone: the touch layout ----------
  K.demo("phone", 14.0, (S) => {
    capTop();
    const d = FW.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9)");
    pic(d.el, "lobby/lobby_polished_phone.jpg", d.W, d.H);
    const ui = FW.build(d.el, { mode: "phone", W: d.W, H: d.H, closed: true, coins: LOBBY_COINS });
    const P = (x, y) => [d.x + x * d.zoom, d.y + y * (800 / 507)];
    S.cursor.touch(true);
    S.caption(0.2, "Phone (844 × 390 pt): the touch layout (★ D15)", "three columns: cards (they scroll), the gun + TEST, the stats with short labels; text ≥ 14 pt, buttons ≥ 44 pt", 2.8);
    S.cursor.show(0.3, 1300, 700);
    S.tap(1.0, P(392, 470), null, 550);
    const w = FW.wipe(ui.scr, d.W, d.H, 1.05);
    at(w.coverAt, () => ui.A.bg.set(1)); ui.open(w.revealAt + 0.05);
    S.cursor.hide(1.15);
    S.cursor.show(3.0, ...P(500, 300));
    S.tap(3.5, () => ui.el.card(1), null, 450); ui.select(3.52, 1);
    S.caption(3.6, "Tap a card: it's selected", "no hover on touch; the press starts on touch-down", 1.6);
    S.tap(5.0, () => ui.el.card(3), null, 450); ui.select(5.02, 3);
    S.tap(6.3, () => ui.el.tab(2), null, 450); ui.tabTo(6.32, 2);
    S.tap(7.6, () => ui.el.tab(0), null, 500); ui.tabTo(7.62, 0);
    S.tap(8.8, () => ui.el.side("skins"), null, 550); ui.skins(8.82, true);
    S.caption(8.9, "SKINS: swipe to scroll", "it eases out like momentum; the edges fade so you know there's more", 2.4);
    S.cursor.down(10.3); S.cursor.move(10.35, P(150, 170), 420); ui.scrollTo(10.35, 2); S.cursor.up(10.8);
    S.cursor.down(11.2); S.cursor.move(11.25, P(150, 330), 420); ui.scrollTo(11.25, 0); S.cursor.up(11.7);
    S.tap(12.4, () => ui.el.back, () => ui.press.back(), 550); ui.skins(12.42, false);
    S.tap(13.3, () => ui.el.back, () => ui.press.back(), 450); ui.close(13.32);
  });

  // ---------- 7. Scaling: PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9, TV ----------
  K.demo("scaling", 15.2, (S) => {
    capTop();
    const segs = [["pc", "PC · 16:9 · 1920 × 1080: your Figma frame exactly", 0, 3.0], ["ultrawide", "Ultrawide 21:9", 3.0, 6.0],
      ["tablet", "Tablet 4:3 (touch)", 6.0, 9.0], ["phone", "Phone 19.5:9 (touch)", 9.0, 12.0], ["console", "TV / console: 92 % for the safe area", 12.0, 15.2]];
    const caps = {
      pc: ["PC", "the board is 1920 × 1080 at 100 %, centred; scale = min(W / 1920, H / 1080)"],
      ultrawide: ["Ultrawide (★ D16)", "the board stays centred; BACK and Roblox's top bar stick to the left edge, the coins and gems to the right"],
      tablet: ["Tablet", "three columns: cards ×0.72 (3 rows), the gun, the stats ×0.6 with short labels"],
      phone: ["Phone", "the same three columns at phone size; no CUSTOMIZATION title; cards ×0.6 that scroll"],
      console: ["TV", "×0.92 inside the title-safe area; the focus ring, LB / RB on the tabs, Y on TEST, X on SKINS, B on BACK"],
    };
    for (const [kind, label, t0, t1] of segs) {
      const wrap = K.h("div", "fw-abs", S.stage); K.box(wrap, 0, 0, 1920, 1080);
      let ui;
      if (kind === "pc") ui = FW.build(wrap, { mode: "pc", closed: true });
      else if (kind === "console") { ui = FW.build(wrap, { mode: "console", closed: true, safeScale: 0.92 }); const s = K.h("div", "fw-safe", wrap); K.box(s, 77, 43, 1766, 994); }
      else ui = inDevice(wrap, kind, label, { closed: true });
      at(t0, () => ui.A.bg.set(1));
      ui.open(t0 + 0.15);
      ui.select(t0 + 1.4, 3);
      K.onRender((t) => { wrap.style.display = t >= t0 && t < t1 ? "block" : "none"; });
      S.caption(t0 + 0.1, caps[kind][0], caps[kind][1], t1 - t0 - 0.3);
    }
  });

  // ---------- stills for the page ----------
  K.demo("figma_compare", 1.2, (S) => { FW.build(S.stage, { mode: "pc", frame: true }); });
  K.demo("rest_pc", 1.2, (S) => { FW.build(S.stage, { mode: "pc" }); });
  // your frame after the ★ picks (999,999 on the bars, as your frame keeps them): the Figma comparison
  K.demo("figma_picks", 1.2, (S) => { FW.build(S.stage, { mode: "pc", wide: true }); });
  K.demo("rest_secondary", 1.2, (S) => { FW.build(S.stage, { mode: "pc", tab: 1 }); });
  K.demo("rest_locked", 1.2, (S) => { FW.build(S.stage, { mode: "pc", sel: 3 }); });
  K.demo("rest_utility", 1.2, (S) => { FW.build(S.stage, { mode: "pc", tab: 2, sel: 1 }); });
  K.demo("rest_ability", 1.2, (S) => { FW.build(S.stage, { mode: "pc", tab: 3, sel: 1 }); });
  K.demo("rest_skins", 2.0, (S) => { const ui = FW.build(S.stage, { mode: "pc" }); ui.skins(0.05, true); });
  K.demo("rest_passives", 1.4, (S) => { const ui = FW.build(S.stage, { mode: "pc" }); ui.passives(0.1, true); });
  K.demo("hover_test", 1.4, (S) => { const ui = FW.build(S.stage, { mode: "pc", sel: 3 }); at(0.1, () => ui.hover.test(true)); });
  K.demo("rest_phone", 1.2, (S) => { FW.build(S.stage, { mode: "phone", W: K.W, H: K.H }); });
  K.demo("rest_tablet", 1.2, (S) => { inDevice(S.stage, "tablet", "Tablet 4:3 (touch)", {}); });
  K.demo("rest_tv", 1.2, (S) => { FW.build(S.stage, { mode: "console", safeScale: 0.92 }); const s = K.h("div", "fw-safe", S.stage); K.box(s, 77, 43, 1766, 994); });
  K.demo("rest_ultra", 1.2, (S) => { inDevice(S.stage, "ultrawide", "Ultrawide 21:9", {}); });
  // every rarity side by side: one card of each tier, at rest and selected (the page's rarity strip)
  K.demo("rarity_strip", 1.5, (S) => {
    const base = K.h("img", "fw-img", S.stage); base.src = "art/bg_weapons.jpg"; K.box(base, 0, 0, 1920, 1080); base.style.objectFit = "cover";
    const T = FW.DATA.tabs, all = [T[0].items[0], T[0].items[1], T[0].items[2], T[0].items[3], T[2].items[1]];
    all.forEach((it0, i) => {
      const it = Object.assign({}, it0, { locked: false }), x = 150 + i * 340;
      const lbl = FW.lib.txt(S.stage, FW.RANK[it.rank].label, [x - 60, 236, 330, 50], 40, "#fff", "c"); lbl.style.textShadow = "0 4px 0 rgba(0,0,0,.2)";
      const holder = FW.lib.div(S.stage, "fw-abs", x, 320, 0, 0); holder.style.transform = "scale(1.3)"; holder.style.transformOrigin = "0 0";
      const cd = FW.card(holder, it, 1); cd.select(true, true); cd.el.style.zIndex = 5;
      K.at(0.2 + 0.1 * i, () => { if (it.rank >= 3) { cd.sheen.set(0); cd.sheen.to(1, 450, "linear"); } });
    });
    const note = FW.lib.txt(S.stage, "Your five card colours = the game's item rarities (ItemRarity): Common · Uncommon · Rare · Epic · Legendary", [0, 760, 1920, 40], 30, "#fff", "c"); note.style.textShadow = "0 3px 0 rgba(0,0,0,.25)";
  });
})();
