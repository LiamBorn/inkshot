// New lobby demos (2026-11-18, PLAN.md §15): nlcheck (Figma check), newlobby (PC tour), newlobby_quests (the quest
// rows up close), newlobby_devices (every screen + the pad path). Rendered by tools/render_newlobby.sh through
// record_newlobby.html.
(() => {
  const demo = (name, dur, fn) => K.demo(name, dur, fn);
  const { el, css } = NL;

  // a player part-way through the week (the tour's data)
  const mid = () => ({
    daily: [
      { id: "win15", text: "Get 15 wins", done: 9, goal: 15 },
      { id: "splat20", text: "Splat 20 enemies", done: 12, goal: 20 },
      { id: "turf", text: "Ink 1,000p of turf", done: 450, goal: 1000 },
      { id: "pad", text: "Bounce off a jump pad 10 times", done: 3, goal: 10 },
      { id: "d3", text: "Complete 3 daily challenges", done: 0, goal: 3 },
    ],
    weekly: [
      { id: "wwin", text: "Win 15 rounds", done: 6, goal: 15 },
      { id: "assist", text: "Get 20 assists", done: 3, goal: 20 },
      { id: "w3", text: "Complete all 3 weekly quests", done: 0, goal: 3 },
    ],
  });

  // ---------------------------------------------------------------- Figma check: every size 1 on Figma's own background
  demo("nlcheck", 1, (S) => {
    const data = { daily: [{ id: "a", text: "Get 15 wins", done: 1, goal: 15 }, { id: "b", text: "Get 15 wins", done: 1, goal: 15 }], weekly: [{ id: "c", text: "Get 15 wins", done: 1, goal: 15 }] };
    const L = new NL.Lobby(S.stage, { figma: true, bg: "figma_baseplate.jpg", data, coins: 10, gems: 10, party: false });
    L.banner.land(-45.5);
    K.at(0.01, () => { L.banner.fixed = true; });
    L.shineFrom = 1e9;
  });
  // the lobby at rest with the live sizes (for stills)
  demo("nlrest", 1, (S) => {
    const L = new NL.Lobby(S.stage, { data: mid() });
    L.shineFrom = 1e9;
  });

  // ---------------------------------------------------------------- 1. the PC tour
  demo("newlobby", 33.0, (S) => {
    const L = new NL.Lobby(S.stage, { open: false, data: mid(), coins: 14250, gems: 120 });
    const Q = L.quests;
    const at = (name) => () => K.centre(L.el(name));
    L.open(0.3);
    S.caption(0.4, "The new lobby opens", "the bar rises · the green PLAY stamps · coins count up · the quest rows drop in 35 ms apart and their bars fill · the gift pops", 3.4);
    S.caption(4.0, "Quest Progress: your 3 closest quests (★ Q-D1)", "the 2 dailies + the weekly nearest to done · their real text, a cyan bar and done / goal", 2.8);
    S.cursor.show(6.0, 900, 700);
    S.hover(7.0, at("slot2"), () => Q.hover(2, true, 7.0), 600);
    S.caption(7.0, "Hover: the row lifts 2 px and grows 3 %, one shine passes", "Figma's pink glow and dark body stay as they are", 2.0);
    K.at(8.3, () => Q.hover(2, false, 8.3));
    S.cursor.move(8.4, [900, 760], 400);
    S.caption(9.2, "Q4 · Progress since your last look", "Get 15 wins 9 → 12: the bar grows, the count pops", 2.0);
    Q.setProgress("win15", 12, 9.4);
    S.caption(11.4, "Q5 · A quest is done", "the bar fills · the row flashes and punches · 8 cyan drops · the gift wiggles", 2.4);
    Q.setProgress("splat20", 20, 11.6);
    S.caption(13.9, "Q6 · The closest move up", "the finished one takes the top · Ink 1,000p of turf (85 %) passes Get 15 wins (80 %)", 2.6);
    Q.setProgress("turf", 850, 14.6);
    // the green PLAY
    S.hover(17.2, at("play"), () => L.playHover(true, 17.2), 700);
    S.caption(17.2, "The green PLAY (Figma 2336:78)", "hover: up 4 px, x1.06 · a shine passes through the plate every 2 s · your colours in every state", 2.4);
    S.tap(19.4, at("play"), () => { L.playHover(false, 19.4); L.playPress(19.4); }, 200);
    const back = L.openMenu(NL.MN + "select_a_mode.jpg", 19.5, L.el("play"));
    S.caption(19.6, "Click: the press pop, a green ink ring, the menu wipe", "→ SELECT A MODE (your 11-17 screen), as PLAY does today", 2.2);
    S.tap(21.6, [960, 560], null, 500);
    K.at(21.8, () => L.closeMenu(21.8));
    L.banner.land(22.15);
    S.caption(22.3, "Searching: your Matching Bar in Luckiest Guy", "Matching + 1-3 dots · the clock counts and punches each second · the ✖ is Luckiest Guy's X", 2.9);
    S.hover(25.2, at("cancel"), null, 600);
    S.tap(25.6, at("cancel"), () => L.banner.cancelPress(25.6), 200);
    S.caption(25.7, "✖ cancels", "a dip, the shake, Cancelled, then it leaves", 1.6);
    // coins
    L.addCoins(250, 27.5);
    S.caption(27.4, "Coins: the new counters", "Luckiest Guy amounts · the coin flips · +250 rises · the + tiles shine through their own shape", 2.3);
    // a quest row opens the Missions page
    S.tap(30.0, at("slot1"), () => Q.press(1, 30.0), 600);
    L.openMenu(NL.MS + "missions_page.jpg", 30.05, L.el("slot1"));
    S.caption(30.1, "A quest row opens the Missions page (★ Q-D2)", "a pop, a pink splat at its left end (your rule), the menu wipe → CHALLENGES", 2.0);
    S.tap(32.2, [150, 1012], () => L.closeMenu(32.2), 500);
    void back;
  });

  // ---------------------------------------------------------------- 2. the quest rows up close (x1.8 on the left side)
  demo("newlobby_quests", 21.0, (S) => {
    const wrap = el("div", "", S.stage); css(wrap, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", transformOrigin: "0 0", transform: "scale(1.75) translate(-6px, -275px)" });
    const L = new NL.Lobby(wrap, { open: false, data: NL.sample(), coins: 14250, gems: 120 });
    const Q = L.quests;
    const cap = document.getElementById("caption"); if (cap) cap.style.top = "12px"; // no Matching Bar in this one
    L.open(0.2);
    S.caption(0.4, "Which 3 show (★ Q-D1)", "DAILY: the 2 of 7 closest to done · WEEKLY: the closest of 4 · a finished one stays on top until it's paid", 3.6);
    S.caption(4.2, "Splat 15 enemies is done (15/15) · Get 5 head-hit splats 4/5 · Win 2 Team Deathmatch rounds 2/2", "the counts are done / goal; big numbers shorten (12.5K/20K)", 3.0);
    S.caption(7.4, "Q4 · Progress", "Get 5 head-hit splats can't move without finishing, so: Bounce off a jump pad 4 → 9 (90 %) …", 2.6);
    Q.setProgress("pad", 9, 7.6);
    S.caption(10.2, "Q6 · … passes 4/5 (80 %) and takes its row", "the old one slides away left, the new one drops in and fills", 2.4);
    S.caption(12.8, "Q7 · A new day", "the daily rows dry up, the new dailies drop in empty; the weekly glides to its place", 2.8);
    Q.newDay(NL.newDailies(), 13.0);
    S.caption(16.0, "Long quests shrink to fit one line, then …", "Figma's 19.5 px down to 13 px", 2.2);
    K.at(16.2, () => { Q.data.daily = [{ id: "long", text: "Win a Capture the Flag round on Tidewater", done: 1, goal: 2 }, { id: "n1", text: "Win 2 rounds", done: 1, goal: 2 }]; Q.syncAt = 16.2; });
    S.cursor.show(18.0, 900, 640);
    S.tap(19.2, () => K.centre(L.el("slot1")), () => Q.press(1, 19.2), 600);
    S.caption(19.2, "Click: the pop + the pink splat at its left end", "then the Missions page opens", 1.7);
  });

  // ---------------------------------------------------------------- 3. every screen + the pad path
  demo("newlobby_devices", 26.0, (S) => {
    const back = el("div", "nl-backdrop", S.stage);
    const cap = document.getElementById("caption"); if (cap) cap.style.top = "12px"; // no Matching Bar in this one
    const label = (x, y, a, b) => { const e = el("div", "nl-devlabel", S.stage, `${a}<small>${b}</small>`); css(e, { left: x + "px", top: y + "px" }); return e; };
    const grid = [
      { x: 60, y: 60, W: 800, H: 450, device: "pc", a: "PC 16:9", b: "rows x1.25 left · PLAY on the bar · coins x0.8" },
      { x: 900, y: 75, W: 960, H: 411, device: "pc", a: "Ultrawide 21:9", b: "the corners spread, everything keeps its size" },
      { x: 60, y: 600, W: 460, H: 345, device: "tablet", pt: 345 / 768, a: "Tablet 4:3 · touch", b: "rows and buttons ≥ 44 pt" },
      { x: 560, y: 600, W: 760, H: 351, device: "phone", pt: 760 / 844, a: "Phone 19.5:9 · touch", b: "rows x1.45 (≥ 44 pt), bar x1.5, coins x1.12" },
      { x: 1360, y: 600, W: 500, H: 281, device: "tv", a: "Console / TV", b: "x1.12 inside the TV-safe area" },
    ];
    const minis = grid.map((g) => {
      const fr = el("div", "nl-device", S.stage); css(fr, { left: g.x + "px", top: g.y + "px", width: g.W + "px", height: g.H + "px" });
      const L = new NL.Lobby(fr, { W: g.W, H: g.H, device: g.device, pt: g.pt || 1, data: mid() });
      L.shineFrom = 1e9;
      const lb = label(g.x, g.y + g.H + 14, g.a, g.b);
      return { L, fr, lb };
    });
    const full = [
      { W: 1920, H: 1080, device: "pc", tag: "PC 16:9 · 1920 × 1080 · the rows 395 × 107 px each, clear of the coins", d: 2.6 },
      { W: 1920, H: 823, device: "pc", tag: "Ultrawide 21:9 · 2520 × 1080 · same sizes (scale = height ÷ 1080)", d: 2.4 },
      { W: 1440, H: 1080, device: "tablet", pt: 1080 / 768, tag: "Tablet 4:3 · 1024 × 768 pt · touch areas ≥ 44 pt (dashed)", d: 2.8, hits: true },
      { W: 1920, H: 887, device: "phone", pt: 1920 / 844, tag: "Phone 19.5:9 · 844 × 390 pt · every row and button ≥ 44 pt (dashed)", d: 3.4, hits: true, phone: true },
      { W: 1920, H: 1080, device: "tv", tag: "Console / TV · x1.12 in the safe area · D-pad: ◀ from PLAY reaches the quests, ▼ the coins' +", d: 8.4, tv: true },
    ];
    const T0 = 3.8;
    let t = T0;
    const views = full.map((f) => {
      const wrap = el("div", "", S.stage); css(wrap, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", background: "#000", display: "none" });
      const L = new NL.Lobby(wrap, { x: (1920 - f.W) / 2, y: (1080 - f.H) / 2, W: f.W, H: f.H, device: f.device, pt: f.pt || 1, data: mid() });
      L.visible = false;
      const v = { wrap, L, f, at: t };
      t += f.d;
      return v;
    });
    K.at(T0, () => minis.forEach((m) => { m.L.visible = false; m.fr.style.display = "none"; m.lb.style.display = "none"; back.style.display = "none"; }));
    S.caption(0.4, "The new lobby on every screen", "rows left-centre, PLAY on the bar, coins bottom-left, the corner top-right", 3.2);
    views.forEach((v) => {
      K.at(v.at, () => { views.forEach((w) => { w.wrap.style.display = "none"; w.L.visible = false; }); v.wrap.style.display = "block"; v.L.visible = true; });
      S.tag(v.at, v.f.tag, v.f.d - 0.05);
      const L = v.L, a = v.at;
      if (v.f.hits) L.showHits(true, a + 0.6);
      if (v.f.phone) {
        K.at(a, () => S.cursor.touch(true));
        S.cursor.show(a + 0.3, 1100, 600);
        S.tap(a + 1.4, () => K.centre(L.el("slot2")), () => L.quests.press(2, a + 1.4), 600);
        S.cursor.hide(a + 2.6);
      }
      if (v.f.tv) {
        K.at(a, () => S.cursor.touch(false));
        L.showSafe(true, a + 0.3);
        L.focus("play", a + 0.8);
        S.key(a + 1.7, ["◀"], "D-pad left", true, 0.8);
        L.focus("slot3", a + 1.8);
        K.at(a + 1.8, () => L.quests.hover(3, true, a + 1.8));
        S.key(a + 2.8, ["▲"], "D-pad up", true, 0.8);
        K.at(a + 2.9, () => { L.quests.hover(3, false, a + 2.9); L.quests.hover(2, true, a + 2.9); });
        L.focus("slot2", a + 2.9);
        S.key(a + 3.9, ["A"], "", true, 0.7);
        K.at(a + 3.9, () => L.quests.press(2, a + 3.9));
        S.key(a + 5.0, ["▼"], "D-pad down", true, 0.7);
        K.at(a + 5.1, () => { L.quests.hover(2, false, a + 5.1); L.quests.hover(3, true, a + 5.1); });
        L.focus("slot3", a + 5.1);
        S.key(a + 6.0, ["▼"], "D-pad down", true, 0.7);
        K.at(a + 6.1, () => L.quests.hover(3, false, a + 6.1));
        L.focus("coinsAdd", a + 6.1);
        S.key(a + 7.1, ["▶"], "D-pad right", true, 0.7);
        L.focus("play", a + 7.2);
        L.playHover(true, a + 7.2);
      }
    });
  });
})();
