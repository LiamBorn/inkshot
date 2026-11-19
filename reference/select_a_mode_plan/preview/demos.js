// SELECT A MODE demos (videos + stills). Every time below is the plan's (PLAN.md §5); captions name the motion.
(() => {
  const setFx = (o) => {
    Object.assign(SM.FX, { backdrop: "blur", sweep: true, labels: "modes", art: "maps", selected: "hover", avatar: "you", ink: false, fly: true, searchChip: true, closeX: "all", openShine: true }, o || {});
    PU.FX.blur = SM.FX.backdrop === "blur"; PU.FX.blurPx = 8; PU.FX.blurMs = 220; PU.FX.ink = false;
  };
  const at = (el) => () => K.centre(el.e || el);
  // PLAY's own press (LobbyScreen Motion.Play, live since 11-06): 0.93 → 1.06 → 1
  const playPress = (L, t) => K.at(t, () => { L.play.s.to(0.93, 60, "outQuad"); L.play.s.to(1.06, 100, "outQuad", 60); L.play.s.to(1, 100, "outQuad", 160); });
  SM.demoKit = { setFx, at, playPress };

  const hoverSeq = (S, ui, list) => { let prev = null; list.forEach(([t, i]) => { if (prev != null) ui.hoverCard(t - 0.32, prev, false); S.hover(t, at(ui.cards[i].g), () => ui.hoverCard(K.t, i, true), 420); prev = i; }); return prev; };

  // ---------- 1. tour (PC): lobby → PLAY → wipe → open → hover every card + the party + the X → close → PLAY → TDM → Matching Bar ----------
  K.demo("tour", 18, (S) => {
    setFx();
    const { L, ui } = SM.scene(S.stage, "pc");
    S.caption(0.2, "Today's lobby", "PLAY opens SELECT A MODE (your new look for the mode picker)", 1.5);
    S.cursor.show(0.3, 1240, 720);
    S.tap(1.45, at(L.play), () => playPress(L, K.t), 650);
    ui.openWipe(1.5);
    S.caption(1.95, "M1 · Your SPAWN wipe (menu speed), then it opens", "the lobby blurs and your squares sweep in from the bottom-left · the title drops in, the underline grows, the X pops · cards rise 60 ms apart, pictures settle, names stamp · whole open 0.62 s", 2.4);
    const last = hoverSeq(S, ui, [[3.45, 0], [4.55, 1], [5.65, 2]]);
    S.caption(3.5, "M2 · Hover: your Selected plate pops over the card", "it tilts into your white outline (your map vote's Selected · Legendary): UIScale 0.85 → 1, 0.22 s Back Out · the card grows 4 % · the name stays upright", 3.0);
    ui.hoverCard(6.45, last, false);
    S.hover(6.8, ui.tileAt(1), () => ui.hoverTile(K.t, 1, true), 420);
    S.caption(6.8, "M9 · Your party: + above you", "the same white outline pops up · the + turns a quarter · it opens your Party screen", 1.5);
    ui.hoverTile(7.6, 1, false);
    S.hover(8.05, ui.closeAt, () => ui.hoverClose(K.t, true), 450);
    S.caption(8.05, "M8 · Your red X", "hover grows it 8 % (0.10 s) · a click squashes it 0.9 → 1 and closes", 1.2);
    S.cursor.click(8.6); ui.close(8.6, "x");
    S.caption(8.75, "M7 · Close: X · Backspace · pad B · a click on the empty backdrop", "cards drop away right to left (0.14 s, 30 ms apart), then the squares and the blur (0.18 s) · no wipe on the way out (your 10-13 rule)", 1.9);
    S.tap(9.95, at(L.play), () => playPress(L, K.t), 650);
    ui.openWipe(10.0);
    S.hover(11.35, at(ui.cards[1].g), () => ui.hoverCard(K.t, 1, true), 420);
    S.cursor.click(11.9);
    ui.pick(11.9, 1);
    S.caption(11.95, "M3 + M6 · Pick Team Deathmatch: the search starts on the card", "press 0.96 → 1.05 → 1 (no ink: your 11-17 rule) · SEARCHING with the clock and a lime ring · the screen stays open (your 10-29 G4)", 2.2);
    ui.hoverCard(12.75, 1, false);
    S.cursor.move(12.75, [1290, 930], 500);
    ui.found(14.3);
    S.caption(14.3, "M5 · Match found: MATCH FOUND! on the card", "1.2 s later (your G5) the screen closes and E7 flies the card into the Matching Bar (0.30 s Cubic In)", 2.0);
    S.caption(16.3, "The live Matching Bar takes it from there", "Match found ✓, then the teleport and loading screen you have today", 1.6);
    S.cursor.hide(15.8);
  });

  // ---------- 2. cards up close (×1.35): every card's Selected plate, a press, then a running search: stop and switch ----------
  K.demo("cards", 14, (S) => {
    setFx();
    const wrap = K.h("div", "pu-abs", S.stage);
    Object.assign(wrap.style, { width: "1920px", height: "1080px", transformOrigin: "960px 520px", transform: "scale(1.35)" });
    const { ui } = SM.scene(wrap, "pc");
    ui.openNow();
    S.tag(0.1, "Shown ×1.35 so the details read", 0.75);
    S.cursor.show(0.2, 960, 1010);
    const seq = [[0.9, 0, "the card tilts into your white outline (your Selected · Legendary plate): UIScale 0.85 → 1, 0.22 s Roblox Back Out, 0.08 s fade · the card grows 4 %"],
      [3.5, 1, "the same plate on every card (one picture per card in Roblox) · the picture and checker follow the tilt · the name stays upright and crisp"],
      [6.1, 2, "leave: the plate fades 0.10 s as it shrinks to 0.95 and your regular plate comes back"]];
    seq.forEach(([t, i, sub], k) => {
      if (k > 0) ui.hoverCard(t - 0.3, seq[k - 1][1], false);
      S.hover(t, at(ui.cards[i].g), () => ui.hoverCard(K.t, i, true), 420);
      S.caption(t, `M2 · Hover · ${SM.MODES[i].lines.join(" ")}`, sub, 1.3);
      S.cursor.click(t + 1.5);
      ui.pressCard(t + 1.5, i);
      S.caption(t + 1.5, "M3 · Press (shown here without starting a search)", "UIScale 0.96 → 1.05 → 1 (0.26 s) · no ink (your 11-17 rule)", 1.0);
    });
    ui.hoverCard(8.65, 2, false);
    S.cursor.move(8.75, [960, 1010], 400);
    ui.setSearching(9.2, 1, 9.2 - 12);
    S.caption(9.2, "M6 · Opened while you are already searching", "the searched card wears SEARCHING with its clock and a still lime ring · press it again (or C / pad X) to stop, another card to switch", 2.4);
    S.cursor.move(11.0, at(ui.cards[1].g), 420);
    S.cursor.click(11.5); ui.pressCard(11.5, 1); ui.setSearching(11.6, null);
    S.caption(11.6, "Pressed again: the search stops", "SEARCHING pops out (0.12 s) and the ring fades", 1.1);
    S.cursor.move(12.4, at(ui.cards[0].g), 420);
    S.cursor.click(12.9); ui.pick(12.9, 0);
    S.caption(12.95, "Another card: the search moves there", "the server re-queues; the pill and ring move with it", 1.0);
  });

  // ---------- 3. the party column: + → your Party screen; friends stack in; the + hides at 4 ----------
  K.demo("party", 9, (S) => {
    setFx();
    const { ui } = SM.scene(S.stage, "pc");
    ui.openNow();
    S.cursor.show(0.1, 700, 900);
    S.hover(0.8, ui.tileAt(1), () => ui.hoverTile(K.t, 1, true), 450);
    S.cursor.click(1.5); ui.pressTile(1.5, 1);
    S.caption(0.8, "M9 · + opens your Party screen", "hover: the white outline pops up and the + turns a quarter · press 0.92 → 1.05 → 1 · the same Party screen the lobby's + opens (not drawn here)", 2.0);
    ui.hoverTile(2.2, 1, false);
    S.cursor.move(2.2, [520, 960], 400);
    ui.partyAdd(3.0, { ...PU.person("ink") });
    S.caption(3.0, "M10 · A friend joins: their square pops in where + was", "UIScale 0 → 1 (0.28 s Back Out) · + moves up a slot (0.20 s Cubic Out) · your crown pops on (0.25 s Back Out): you lead", 2.4);
    ui.partyAdd(5.0, { ...PU.person("sq") });
    ui.partyAdd(6.3, { ...PU.person("sp") });
    S.caption(6.3, "Party of 4: the + hides", "your column follows the lobby's party rule: you + friends + \"+\" while there's room", 2.4);
  });

  // ---------- 4. console / TV: 90 % title-safe, content ×1.12, the white outline marks the focus; A / B / X; no glyphs ----------
  K.demo("console", 16.5, (S) => {
    setFx();
    const { L, ui } = SM.scene(S.stage, "tv");
    S.tag(0.1, "Console / TV · 90 % title-safe, content ×1.12 (your lobby D14)");
    S.key(0.9, ["A"], "PLAY", true); playPress(L, 0.95);
    ui.openWipe(1.0, { focus: 1 });
    S.caption(1.5, "M11 · Your white outline marks the focus", "it starts on your search, else the last mode you queued, else Team Deathmatch (your G7) · no separate ring", 2.0);
    S.key(3.6, ["◀"], "", true); ui.focus(3.65, { card: 0 });
    S.key(4.4, ["▶"], "", true); ui.focus(4.45, { card: 1 });
    S.key(5.1, ["▶"], "", true); ui.focus(5.15, { card: 2 });
    S.caption(3.6, "D-pad ◀ ▶ moves between the cards", "the plate leaves one card (0.10 s) and pops up on the next (0.22 s Back Out)", 2.1);
    S.key(5.9, ["▲"], "", true); ui.focus(5.95, { x: true });
    S.caption(5.9, "▲ from the cards reaches your X; ▼ the party column", "B closes from anywhere", 1.9);
    S.key(6.6, ["▼"], "", true); ui.focus(6.65, { card: 2 });
    S.key(7.2, ["◀"], "", true); ui.focus(7.25, { card: 1 });
    S.key(7.8, ["◀"], "", true); ui.focus(7.85, { card: 0 });
    S.key(8.4, ["◀"], "", true); ui.focus(8.45, { tile: 1 });
    S.key(9.0, ["▼"], "", true); ui.focus(9.05, { tile: 0 });
    S.caption(8.4, "◀ from the first card goes to the party column (▲ ▼ inside it)", "A on + opens your Party screen", 1.6);
    S.key(10.0, ["B"], "Back", true); ui.close(10.05);
    S.key(10.9, ["A"], "PLAY", true); playPress(L, 10.95);
    ui.openWipe(11.0, { focus: 2 });
    S.key(12.6, ["A"], "Play", true);
    ui.pick(12.65, 2);
    S.caption(12.65, "A starts the search on the card · pad X stops it · B closes", "the same press and SEARCHING as a click", 1.6);
    ui.found(14.0);
    S.caption(14.0, "Match found: 1.2 s later it closes into the Matching Bar", "E7: the card flies into the bar's card", 2.3);
  });

  // ---------- 5. phone (19.5:9, 844 × 390 pt): your party column on the left, the cards beside it, the X ----------
  K.demo("phone", 12.8, (S) => {
    setFx();
    const { L, ui } = SM.scene(S.stage, "phone", { label: "Phone 19.5:9 · 844 × 390 pt" });
    S.cursor.touch(true);
    S.cursor.show(0.2, 1200, 640);
    S.tap(1.1, at(L.play), () => playPress(L, K.t), 600);
    ui.openWipe(1.15);
    S.caption(1.6, "Phone: the cards fill the screen beside your party column", "content ×1.5 of the board scale: names 30 pt, cards 213 × 290 pt, X 54 pt, squares 64 / 44 pt · your column in the left safe area", 2.6);
    S.tap(4.5, ui.closeAt, () => ui.close(K.t, "x"), 600);
    S.caption(4.5, "M7 · The X closes it (touch has no Backspace or B)", "it squashes 0.9 → 1, then the M7 close", 1.6);
    S.tap(6.1, at(L.play), () => playPress(L, K.t), 600);
    ui.openWipe(6.15);
    S.tap(8.2, at(ui.cards[2].g), null, 600);
    ui.pick(8.2, 2);
    S.caption(8.2, "Touch: the press starts on touch-down", "no hover on touch; the search starts on the card, as with a click", 1.6);
    ui.found(9.6);
    S.caption(9.9, "Match found → it closes into the Matching Bar", "the phone bar is ×1.25 (your lobby D13)", 2.2);
  });

  // ---------- 6. scaling: PC 16:9 → ultrawide 21:9 → tablet 4:3 → phone 19.5:9 → TV ----------
  K.demo("scaling", 15, (S) => {
    setFx();
    const list = [["pc", "PC 16:9 · your board at 100 %, centred (AnchorPoint 0.5, 0.5)"], ["ultrawide", "Ultrawide 21:9 · the board centred; the blurred lobby and your squares fill the sides"],
      ["tablet", "Tablet 4:3 (touch) · content ×1.40 of the board scale, your party column under it"], ["phone", "Phone 19.5:9 · content ×1.5 beside your party column, names 30 pt"],
      ["tv", "Console / TV · 90 % title-safe, content ×1.12, the white outline marks the focus"]];
    list.forEach(([kind, cap], j) => {
      const g = SM.node(S.stage, 0, 0, 1920, 1080, { a: j === 0 ? 1 : 0 });
      const sc = SM.scene(g.e, kind, { label: kind === "pc" || kind === "tv" ? null : cap.split(" · ")[0] });
      const t0 = j * 3;
      sc.ui.openWipe(t0 + 0.05, kind === "tv" ? { focus: 1 } : {});
      if (j > 0) K.at(t0, () => g.a.to(1, 160, "linear"));
      if (j < list.length - 1) K.at(t0 + 3, () => g.a.to(0, 160, "linear", 120));
      S.caption(t0 + 0.2, cap.split(" · ")[0], cap.split(" · ").slice(1).join(" · "), 2.6);
    });
  });

  // ---------- stills (checks + the page) ----------
  const still = (name, fx, o = {}) => K.demo(name, 2, (S) => {
    setFx(fx);
    if (o.plain) { const bg = K.box(K.h("div", "pu-abs", S.stage), 0, 0, 1920, 1080); bg.style.background = o.plain; }
    let ui;
    if (o.noLobby) { ui = SM.build(S.stage, { kind: "pc" }); }
    else ui = SM.scene(S.stage, o.kind || "pc", o).ui;
    if (o.searching != null) ui.searchingNow(o.searching);
    ui.openNow({ focus: o.focus });
    if (o.party) o.party.forEach((p, k) => ui.partyAdd(0.001 + 0.0001 * k, p));
    if (o.hover != null) ui.hoverCard(0.01, o.hover, true);
    if (o.hoverTile != null) ui.hoverTile(0.01, o.hoverTile, true);
  });
  // the Figma check: your frame's own copy, art and selected card, on a plain grey (compared with the frame exported without its background)
  still("check_figma", { backdrop: "none", labels: "figma", art: "figma", selected: "frame", avatar: "sample" }, { noLobby: true, plain: "#808080" });
  still("still_rest", {});
  still("still_hover_ctf", {}, { hover: 0 });
  still("still_hover_tdm", {}, { hover: 1 });
  still("still_hover_ffa", {}, { hover: 2 });
  still("still_searching", {}, { searching: 1 });
  still("still_figma_copy", { labels: "figma", art: "figma", selected: "frame", avatar: "sample" });
  still("still_short", { labels: "short" });
  still("still_purple", { backdrop: "purple" });
  still("still_party4", {}, { party: [{ ...PU.person("ink") }, { ...PU.person("sq") }, { ...PU.person("sp") }] });
  still("still_tv", {}, { kind: "tv", focus: 1 });
  still("still_phone", {}, { kind: "phone", label: "Phone 19.5:9 · 844 × 390 pt" });
  still("still_tablet", {}, { kind: "tablet", label: "Tablet 4:3 · touch" });
  still("still_ultrawide", {}, { kind: "ultrawide", label: "Ultrawide 21:9" });
  still("still_hover_tile", {}, { hoverTile: 1 });
  // the ★ picks as they now stand in your Figma frame (2242:3129, 11-17): your 4v4 drawn selected, the sample square picture
  still("still_figma_picks", { selected: "frame", avatar: "sample" });
})();
