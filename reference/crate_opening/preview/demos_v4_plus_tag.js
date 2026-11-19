// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so frame N
// is a pure function of time. Captions name the motion (PLAN.md §5 / §6). The Inventory part is your FinalInventory
// plan's own engine (preview/fi, unchanged except its art path); the lobby + HUD is your PartyUI plan's (preview/pu).
(() => {
  const at = (t, fn) => K.at(t, fn);
  const dup = (it) => it.dup;
  const safeRect = (parent, W, H, f = 0.92) => { const s = K.h("div", "co-safe", parent); K.box(s, (W * (1 - f)) / 2, (H * (1 - f)) / 2, W * f, H * f); return s; };
  const inDevice = (S, kind, label) => { const d = CO.device(S.stage, kind, label); return { el: d.el, W: d.W, H: d.H }; };

  // ---------- 1. PC x10 from the Inventory ----------
  K.demo("burst_x10", 13.4, (S) => {
    const o = CO.opening(S, { items: CO.X10, press: 0.8 });
    const tt = o.show.times;
    S.caption(0.1, "M1 · Open ×10", "the button squashes and its green splat lands at its left end; at the server's answer the Inventory fades (0.20 s)", 1.3);
    S.caption(1.3, "M5 · On the ground (your request)", "the real Street Paint crate model, ×10, appears right on the ground around you, 35 ms apart, and rocks to rest", 1.45);
    S.caption(tt.chargeAt + 0.02, "M7 · Charge (your seam glow)", "three thumps for every crate at once; the seam climbs white → up to Rare → the real rarity", 1.45);
    S.caption(tt.openAt[9] - 0.02, "M8–M9 · Open one by one", "worst first, 90 ms apart, the best last after a 0.3 s beat; each card pops up over its own crate (0.30 s)", 2.4);
    S.caption(tt.lastArrive + 1.0, "M10 · Hold: every card over its crate", "your request: the best one on the crate nearest you, far cards float higher; the Legendary shines like PLAY", 2.2);
    S.caption(tt.holdEnd + 0.02, "M11–M14 · Pulled into INVENTORY", "the bar slides back; worst first, 80 ms apart, 0.42 s Quad In; the duplicate pays its 750 coins", 1.9);
    S.caption(tt.end + 0.05, "M16 · Back on the pop-up (your D11)", "x12 → x2, the refund counts up; Open again is one click away", 1.9);
  });

  // ---------- 2. PC x1 ----------
  K.demo("open_x1", 10.2, (S) => {
    const o = CO.opening(S, { items: [CO.IT("InkRPG", "Hazard Tape", "Rare")], press: 0.8 });
    const tt = o.show.times;
    S.caption(0.1, "Open ×1", "the same show with one crate: it lands in front-right of you, where your camera sees it", 1.4);
    S.caption(tt.chargeAt + 0.02, "M7 · Charge", "the seam climbs to Rare blue on the third thump", 1.4);
    S.caption(tt.openAt[0] + 0.05, "M9 · Over its crate", "the one card pops up over its crate, beside you; a single card is 1.3 × bigger", 2.6);
    S.caption(tt.holdEnd + 0.02, "M12 · Into INVENTORY", "then back on the pop-up: x12 → x11", 2.5);
  });

  // ---------- 3. Skip, then the collect up close (rendered at half speed) ----------
  K.demo("collect", 7.4, (S) => {
    const o = CO.opening(S, { items: CO.X10, press: 0.5, skipAt: 2.35, collectAt: 4.1 });
    const tt = o.show.times;
    S.cursor.show(1.4, 1500, 760); S.cursor.click(2.35); S.key(2.35, ["Space"], "Skip");
    S.cursor.click(4.1); S.key(4.1, ["Space"], "Collect now");
    S.cursor.hide(4.5);
    S.caption(0.1, "Skip and collect (half speed)", "a click, Space, A or a tap skips: every crate opens now (30 ms apart, best last)", 2.2);
    S.caption(2.5, "M8b · Skipped", "the cards pop up over their crates as usual; nothing is cut, only the wait", 1.5);
    S.caption(4.15, "M11–M13 · Pulled into INVENTORY", "each card rises a little, then dives in, shrinking to the icon; an ink streak in its rarity colour", 1.6);
    S.caption(5.0, "M13 · The duplicate", "Brick Red Burst Rifle pops into 6 coins that fly to your coin bar: +750", 1.2);
    S.caption(tt.lastReach - 0.05, "M14 · +9 over INVENTORY", "a green ink tag with the new skins' count; it dries after 1.2 s (no badge: your 11-05 rule)", 1.6);
  });

  // ---------- 4. Rarities: one of each, from the lobby (no Inventory) ----------
  K.demo("rarities", 11.4, (S) => {
    const items = [CO.IT("InkAK", "Wildstyle", "Legendary"), CO.IT("InkBurstRifle", "Throw-Up", "Epic"), CO.IT("InkShotgun", "Bubble Letters", "Rare"),
      CO.IT("InkSniper", "Checker Tag", "Uncommon"), CO.IT("InkAK", "Chalk", "Common")];
    const o = CO.opening(S, { items, press: 0.2, inv: false });
    const tt = o.show.times;
    S.caption(0.1, "Every rarity (×5, one of each)", "the crates appear on the ground, thump, then open worst first; the effects grow with the rarity", 1.9);
    S.caption(tt.chargeAt + 0.02, "M7 · The seam climbs", "white → up to Rare → the real one; Epic and up leak a flash on the third thump", 1.45);
    const names = ["Legendary: tall column, gold + pink goo fireworks, ink + drops, the PLAY shine, +0.8 s hold", "Epic: column, ink + drops behind the card",
      "Rare: a slim faint column, ink behind the card", "Uncommon: the open splat only", "Common: the open splat only"];
    [4, 3, 2, 1, 0].forEach((i, j) => S.caption(tt.openAt[i] + 0.02, ["Common", "Uncommon", "Rare", "Epic", "Legendary"][j], names[i], i === 0 ? 2.6 : 0.33));
    S.caption(tt.holdEnd + 0.02, "M11–M14 · Into INVENTORY", "best last; no Inventory to go back to here (opened from the lobby in this demo)", 2.0);
  });

  // ---------- 5. Console / TV: pad, 92 % title-safe, A skips ----------
  K.demo("console", 12.2, (S) => {
    S.tag(0.0, "Gamepad · TV (92 % title-safe)");
    const o = CO.opening(S, { kind: "console", items: CO.X5, press: 1.0, skipAt: 3.2 });
    safeRect(S.stage, 1920, 1080);
    const ui = o.ui;
    ui.focus(0.15, () => ui.el.btn("b1"), { btn: "b1" });
    S.key(1.0, ["A"], "Open ×5", true);
    S.key(3.2, ["A"], "Skip", true);
    ui.focus(1.15, () => ui.el.btn("b1"), { btn: null }, false);
    const tt = o.show.times;
    S.caption(0.2, "Console", "the pop-up's ring is on x5 (your D17 graph); A opens", 1.3);
    S.caption(1.9, "M5–M7 · On the ground, then the charge", "the chip and the HUD stay in the 92 % safe area; names a step bigger (1.1 ×) for the couch", 1.2);
    S.caption(3.25, "M8b · A skips", "the chip shows Ⓐ Skip (bottom centre, inside the safe area); B does the same, never cancels", 1.9);
    S.caption(tt.holdEnd + 0.02, "M11–M14 · Into INVENTORY", "the HUD's TV layout (90 %), cards pulled into its INVENTORY", 1.8);
    S.caption(tt.end + 0.05, "Back on the pop-up", "the ring returns to x1 (your D17)", 1.6);
    ui.focus(tt.end + 0.45, () => ui.el.btn("b0"), { btn: "b0" });
  });

  // ---------- 6. Phone (touch) x10 ----------
  K.demo("phone", 13.6, (S) => {
    const d = inDevice(S, "phone", "Phone 19.5:9 · 844 × 390 pt (touch)");
    S.cursor.touch(true);
    const o = CO.opening(S, { parent: d.el, kind: "phone", W: d.W, H: d.H, items: CO.X10, press: 1.0 });
    S.cursor.show(0.2, 1300, 760);
    S.tap(1.0, () => o.ui.el.btn("b2"), null, 450);
    S.cursor.hide(1.4);
    const tt = o.show.times;
    S.caption(0.1, "Phone", "tap x10; the press starts on touch-down", 1.4);
    S.caption(2.6, "Names ≥ 14 pt", "each card over its crate, at the world's size; names stay one line and at least 14 pt", 2.6);
    S.caption(tt.lastArrive + 0.6, "Tap anywhere to skip", "the whole screen is the skip button while the show runs", 1.8);
    S.caption(tt.holdEnd + 0.02, "Into INVENTORY", "your phone bar (×1.2) and its INVENTORY", 1.8);
  });

  // ---------- 7. Tablet (touch) x5 ----------
  K.demo("tablet", 11.6, (S) => {
    const d = inDevice(S, "tablet", "Tablet 4:3 · 1024 × 768 pt (touch)");
    S.cursor.touch(true);
    const o = CO.opening(S, { parent: d.el, kind: "tablet", W: d.W, H: d.H, items: CO.X5, press: 1.0 });
    S.cursor.show(0.2, 1250, 760);
    S.tap(1.0, () => o.ui.el.btn("b1"), null, 450);
    S.cursor.hide(1.4);
    const tt = o.show.times;
    S.caption(0.1, "Tablet", "each card over its crate, 1.15 ×; names ≥ 14 pt", 2.4);
    S.caption(tt.holdEnd + 0.02, "Into INVENTORY", "back on the pop-up after", 1.8);
  });

  // ---------- 8. Scaling: the hold on every screen ----------
  K.demo("scaling", 11.0, (S) => {
    const specs = [["pc", "PC 16:9 · 1920 × 1080"], ["ultrawide", "Ultrawide 21:9 · the ring stays centred"], ["tablet", "Tablet 4:3 · cards 1.15 ×, names ≥ 14 pt"],
      ["phone", "Phone 19.5:9 · names ≥ 14 pt"], ["console", "TV · 92 % title-safe, names 1.1 ×"]];
    specs.forEach(([kind, label], i) => {
      const t0 = i * 2.2, grp = K.h("div", "co-abs", S.stage); grp.style.display = "none";
      at(t0, () => { grp.style.display = ""; }); if (i < specs.length - 1) at(t0 + 2.2, () => { grp.style.display = "none"; });
      let el = grp, W = 1920, H = 1080;
      if (kind !== "pc" && kind !== "console") { const d = CO.device(grp, kind, label); el = d.el; W = d.W; H = d.H; }
      const sc = CO.scene(el, { kind, W, H });
      CO.rest(sc, CO.X10, { shineAt: t0 + 0.6 });
      if (kind === "console") safeRect(grp, 1920, 1080);
      if (kind === "pc" || kind === "console") { const l = K.h("div", "co-label", grp); l.textContent = label; K.box(l, 40, 980); }
    });
    S.caption(0.05, "Scaling", "the same x10 hold on every screen: each card over its crate, sized by the crate's distance, names never under 14 pt on touch", 10.8);
  });

  // ---------- 9. ★ D23: the Koi Crate, the same burst with your chest ----------
  K.demo("koi_x5", 12.6, (S) => {
    const o = CO.opening(S, { items: CO.KOI5, crate: CO.KOI, card: 1, owned: 7, press: 0.8 });
    const tt = o.show.times;
    S.caption(0.1, "Koi Crate ×5 (D23)", "the same opening for every crate: your Koi chest model appears on the ground around you", 1.6);
    S.caption(tt.chargeAt + 0.02, "M7 · Charge", "three thumps, the seam climbs; the lid opens on its back hinge", 1.45);
    S.caption(tt.openAt[4] + 0.02, "Koi Garden skins", "worst first; Koi Pond (Legendary) last, on the crate in front of you; each gun wears its skin", 2.4);
    S.caption(tt.lastArrive + 0.9, "A duplicate", "Bamboo already owned: its sticker says +2,500 (half the Koi Crate's 5,000)", 2.2);
    S.caption(tt.holdEnd + 0.02, "Into INVENTORY, then back on the Koi pop-up", "x7 → x2, the refund counts up", 2.6);
  });

  // ---------- 10. ★ D21: what another player sees ----------
  K.demo("watchers", 10.2, (S) => {
    S.tag(0.0, "Another player's screen");
    const X6 = [CO.IT("InkAK", "Wildstyle", "Legendary"), CO.IT("InkBurstRifle", "Throw-Up", "Epic"), CO.IT("InkRPG", "Hazard Tape", "Rare"),
      CO.IT("InkSniper", "Checker Tag", "Uncommon"), CO.IT("InkShotgun", "Traffic Cone", "Common"), CO.IT("InkAK", "Chalk", "Common")];
    const o = CO.opening(S, { items: X6, press: 0.1, watcher: true, opener: "Liam" });
    const tt = o.show.times;
    S.caption(0.1, "What other players see (D21)", "they keep their own HUD; your real crates appear on the ground around you", 1.8);
    S.caption(tt.chargeAt + 0.02, "The same charge", "every lobby player sees your seam glow climb", 1.45);
    S.caption(tt.openAt[5] - 0.02, "The same cards", "each card floats over its own crate, the same as on your screen (a BillboardGui for them)", 2.0);
    S.caption(tt.openAt[0] + 0.4, "The feed line (live)", "Legendary and up: \"Liam unboxed Wildstyle AK\"", 2.6);
    S.caption(tt.holdEnd + 0.1, "M12w · Back into you", "the cards zip into your avatar, 80 ms apart, 0.16 s each, a streak and a white sparkle (the video's collect)", 1.8);
  });

  // ---------- stills ----------
  K.demo("figma_compare", 1.2, (S) => {     // your frame's background + the preview's cards at rest (compare with art/figma/frame_full.png)
    const bg = K.h("img", "co-img", S.stage); bg.src = "art/figma/background.jpg"; K.box(bg, 0, 0, 1920, 1080);
    const g = CO.geom("pc", 1920, 1080), mk = () => { const e = K.h("div", "co-layer", S.stage); K.box(e, 0, 0, 1920, 1080); return e; };
    const sc = { g, floor: mk(), crates: mk(), cards: mk() };
    CO.rest(sc, CO.X10, { floor: false, crates: false });  // round 4: your UI frame holds the cards only; the crates are 3-D models in the game
    CO.hint({ g, W: 1920, H: 1080, kind: "pc", fx: mk() }, 0, 99);
    const tb = K.h("img", "co-img", S.stage); tb.src = "fi/art/topbar.png"; K.box(tb, 0, 0, 240, 64);
  });
  const restDemo = (name, kind, items, label, crate) => K.demo(name, 1.2, (S) => {
    let el = S.stage, W = 1920, H = 1080;
    if (kind === "phone" || kind === "tablet" || kind === "ultrawide") { const d = CO.device(S.stage, kind, label); el = d.el; W = d.W; H = d.H; }
    const sc = CO.scene(el, { kind, W, H }); CO.rest(sc, items, { shineAt: 0.4, crate });
    if (kind === "console") safeRect(S.stage, 1920, 1080);
  });
  restDemo("rest_pc", "pc", CO.X10); restDemo("rest_x8", "pc", CO.X8); restDemo("rest_x5", "pc", CO.X5); restDemo("rest_x1", "pc", [CO.IT("InkRPG", "Hazard Tape", "Rare")]);
  restDemo("rest_phone", "phone", CO.X10, "Phone 19.5:9 (touch)"); restDemo("rest_tablet", "tablet", CO.X10, "Tablet 4:3 (touch)");
  restDemo("rest_tv", "console", CO.X10); restDemo("rest_ultra", "ultrawide", CO.X10, "Ultrawide 21:9");
  restDemo("rest_koi", "pc", CO.KOI5, null, CO.KOI);
  K.demo("x10_still", 13.4, (S) => { CO.opening(S, { items: CO.X10, press: 0.8 }); });
})();
