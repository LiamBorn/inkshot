// Gamemode Selector demos (videos + stills). Every time below is the plan's (PLAN.md §5); captions name the motion.
(() => {
  const setFx = (o) => {
    Object.assign(GS.FX, { backdrop: "purple", edge: false, copy: "fixed", closeX: "touch", hoverStyle: "Outline", focusRing: false, innerHover: true, shine: true, openShine: true, raysSpin: true, ink: true, fly: true, searchChip: true, backdropInk: true }, o || {});
    PU.FX.blur = GS.FX.backdrop === "dim";
  };
  const at = (el) => () => K.centre(el.e || el);
  // PLAY's own press (LobbyScreen Motion.Play, live since 11-06): 0.93 → 1.06 → 1
  const playPress = (L, t) => K.at(t, () => { L.play.s.to(0.93, 60, "outQuad"); L.play.s.to(1.06, 100, "outQuad", 60); L.play.s.to(1, 100, "outQuad", 160); });
  const hoverSeq = (S, ui, list) => { let prev = null; list.forEach(([t, i]) => { if (prev != null) ui.hoverCard(t - 0.32, prev, false); S.hover(t, at(ui.cards[i].g), () => ui.hoverCard(K.t, i, true), 420); prev = i; }); return prev; };

  // ---------- 1. tour (PC): lobby → PLAY → wipe → open → hover every card + the party → Esc → PLAY → TDM → Matching Bar ----------
  K.demo("tour", 18, (S) => {
    setFx();
    const { L, ui } = GS.scene(S.stage, "pc");
    S.caption(0.2, "Today's lobby", "PLAY opens the Gamemode Selector (as it opens the Gamemodes screen today)", 1.5);
    S.cursor.show(0.3, 1240, 720);
    S.tap(1.45, at(L.play), () => playPress(L, K.t), 650);
    ui.openWipe(1.5);
    S.caption(1.95, "M1 · Your SPAWN wipe (menu speed), then it opens", "header lines draw out, stars spin in, cards rise 60 ms apart (0.26 s), their art settles, chips pop, party squares last · whole open 0.62 s", 2.3);
    let last = hoverSeq(S, ui, [[3.35, 0], [4.45, 1], [5.55, 2]]);
    S.caption(3.4, "M2 · Hover: your white outline pops over the card", "it leans into the Selected look of your Inventory, GameLoadout and weapon swap: UIScale 0.85 → 1, 0.22 s Back Out; the card grows 4 %", 3.0);
    ui.hoverCard(6.35, last, false);
    S.hover(6.7, ui.tileAt(1), () => ui.hoverTile(K.t, 1, true), 420);
    S.caption(6.7, "M5 · The party squares (your lobby's: you + \"+\")", "the same white outline pops up · the + turns a quarter · the + opens your Party screen", 1.6);
    ui.hoverTile(7.55, 1, false);
    S.cursor.move(7.55, [1500, 820], 400);
    S.key(8.1, ["Backspace"], "Back");
    ui.close(8.15);
    S.caption(8.15, "M7 · Close: Backspace · pad B · a mouse click on the empty backdrop", "cards drop away 30 ms apart (0.14 s), then the backdrop (0.18 s) · no wipe on the way out (your 10-13 rule) · Esc stays Roblox's menu", 1.9);
    S.tap(9.45, at(L.play), () => playPress(L, K.t), 650);
    ui.openWipe(9.5);
    S.hover(10.9, at(ui.cards[1].g), () => ui.hoverCard(K.t, 1, true), 420);
    S.cursor.click(11.45);
    ui.pick(11.45, 1);
    S.caption(11.5, "M3 + M4 · Pick Team Deathmatch: the search starts on the card", "press pop 0.96 → 1.05 → 1 + a splat at its LEFT end in its own colour · SEARCHING with the clock, a lime ring · the screen stays open (your 10-29 G4)", 2.3);
    ui.hoverCard(12.3, 1, false);
    S.cursor.move(12.3, [1290, 800], 500);
    ui.found(13.9);
    S.caption(13.9, "M6 · Match found: the chip turns MATCH FOUND!", "1.2 s later (your G5) the screen closes and E7 flies the card into the Matching Bar (0.30 s Cubic In)", 2.6);
    S.caption(16.0, "The live Matching Bar takes it from there", "Match found ✓, then the teleport and loading screen you have today", 1.8);
    S.cursor.hide(15.6);
  });

  // ---------- 2. cards up close (×1.45): every card's hover + press, then SEARCHING ----------
  K.demo("cards", 13.5, (S) => {
    setFx();
    const wrap = K.h("div", "pu-abs", S.stage);
    Object.assign(wrap.style, { width: "1920px", height: "1080px", transformOrigin: "960px 600px", transform: "scale(1.45)" });
    const { ui } = GS.scene(wrap, "pc");
    ui.openNow();
    S.tag(0.1, "Shown ×1.45 so the details read", 0.75);
    S.cursor.show(0.2, 960, 980);
    const seq = [[0.9, 0, "your Selected look pops over the card: it leans into a white outline (UIScale 0.85 → 1, 0.22 s Back Out, 0.08 s fade); the card grows 4 %"],
      [3.6, 1, "the same look on every card (one picture per card in Roblox); the title and chip stay upright and crisp on top"],
      [6.3, 2, "leave: it fades 0.10 s as it shrinks to 0.95, and the flat card comes back"]];
    seq.forEach(([t, i, sub], k) => {
      if (k > 0) ui.hoverCard(t - 0.3, seq[k - 1][1], false);
      S.hover(t, at(ui.cards[i].g), () => ui.hoverCard(K.t, i, true), 420);
      S.caption(t, `M2 · Hover · ${GS.MODES[i].title}`, sub, 1.25);
      S.cursor.click(t + 1.45);
      ui.pressCard(t + 1.45, i);
      S.caption(t + 1.45, "M3 · Press (shown here without starting a search)", `UIScale 0.96 → 1.05 → 1 (0.26 s) · E6 a splat at the card's LEFT end in its own colour (${GS.MODES[i].ink}), behind it`, 1.15);
    });
    ui.hoverCard(8.9, 2, false);
    S.cursor.move(9.0, [960, 980], 400);
    ui.setSearching(9.4, 1, 9.4 - 12);
    S.caption(9.4, "D13 · Opened while you are already searching", "the searched card wears SEARCHING with its clock and a lime ring; press it again (or C / pad X) to stop, press another to switch", 2.6);
    S.cursor.move(11.2, at(ui.cards[1].g), 420);
    S.cursor.click(11.7);
    ui.pressCard(11.7, 1);
    ui.setSearching(11.8, null);
    S.caption(11.8, "Pressed again: the search stops", "the chip turns back to ARCADE (0.12 s out, 0.20 s Back Out in) and the ring fades", 1.6);
  });

  // ---------- 3. party squares: + → your Party screen; members pop into the row; full at 4 ----------
  K.demo("party", 9, (S) => {
    setFx();
    const { ui } = GS.scene(S.stage, "pc");
    ui.openNow();
    S.cursor.show(0.1, 1300, 760);
    S.hover(0.8, ui.tileAt(1), () => ui.hoverTile(K.t, 1, true), 450);
    S.cursor.click(1.5); ui.pressTile(1.5, 1);
    S.caption(0.8, "M5 · \"+\" opens your Party screen", "hover: the white outline pops up · the same screen the lobby's + opens (PartyUI, built 11-08; not drawn here) · press pops 0.92 → 1.05 → 1 with a centred splat", 2.0);
    ui.hoverTile(2.2, 1, false);
    S.cursor.move(2.2, [1420, 800], 400);
    ui.partyAdd(3.0, { ...PU.person("ink") }); ui.crown(3.3, "me");
    S.caption(3.0, "M10 · A friend joins: their square pops in", "UIScale 0 → 1 (0.28 s Back Out), the row re-centres (0.20 s Cubic Out), your crown pops on (0.25 s Back Out)", 2.4);
    ui.partyAdd(5.0, { ...PU.person("sq") });
    ui.partyAdd(6.3, { ...PU.person("sp") });
    S.caption(6.3, "Party of 4: the + hides", "the row mirrors the lobby's party row (heads + \"+\" while there is room)", 2.4);
  });

  // ---------- 4. console / TV: 90 % title-safe ×1.12, focus ring, D-pad, A / B; no glyphs (your lobby D14) ----------
  K.demo("console", 16, (S) => {
    setFx();
    const { L, ui } = GS.scene(S.stage, "tv");
    S.tag(0.1, "Console / TV · 90 % title-safe, content ×1.12, subtitles a step bigger");
    S.key(0.9, ["A"], "PLAY", true); playPress(L, 0.95);
    ui.openWipe(1.0, { focus: 1 });
    S.caption(1.5, "M9 · Your white outline marks the focus", "it starts on your search, else the last mode you queued, else Team Deathmatch (your G7)", 2.0);
    S.key(3.6, ["◀"], "", true); ui.focus(3.65, { card: 0 });
    S.key(4.5, ["▶"], "", true); ui.focus(4.55, { card: 1 });
    S.key(5.2, ["▶"], "", true); ui.focus(5.25, { card: 2 });
    S.caption(3.6, "D-pad ◀ ▶ moves between the cards", "the outline leaves one card (0.10 s) and pops up on the next (0.22 s Back Out); ▼ goes to the party squares", 2.2);
    S.key(6.1, ["▼"], "", true); ui.focus(6.15, { tile: 1 });
    S.key(6.9, ["◀"], "", true); ui.focus(6.95, { tile: 0 });
    S.key(7.7, ["▲"], "", true); ui.focus(7.75, { card: 1 });
    S.key(8.6, ["B"], "Back", true); ui.close(8.65);
    S.caption(8.6, "B closes it (no wipe)", "A on PLAY opens it again with the ring where you left it", 1.6);
    S.key(9.9, ["A"], "PLAY", true); playPress(L, 9.95);
    ui.openWipe(10.0, { focus: 0 });
    S.key(11.6, ["A"], "Play", true);
    ui.pick(11.65, 0);
    S.caption(11.65, "A on a card starts the search; X stops it", "the same press, splat and SEARCHING as a click", 1.8);
    ui.found(13.0);
    S.caption(13.0, "Match found: 1.2 s later it closes into the Matching Bar", "E7: the card flies into the bar's card", 2.4);
  });

  // ---------- 5. phone (19.5:9, 844 × 390 pt): touch layout, ✕, press on touch-down ----------
  K.demo("phone", 12.8, (S) => {
    setFx();
    const { L, ui } = GS.scene(S.stage, "phone", { label: "Phone 19.5:9 · 844 × 390 pt" });
    S.cursor.touch(true);
    S.cursor.show(0.2, 1200, 640);
    S.tap(1.1, at(L.play), () => playPress(L, K.t), 600);
    ui.openWipe(1.15);
    S.caption(1.6, "Phone: the cards fill the safe width", "content ×1.63 of the board scale: titles 17 pt, squares 56 pt, header 14 pt, subtitles hidden (phone rule) · ✕ in its own row, 46 pt", 2.6);
    S.tap(4.5, () => K.centre(ui.closeBtn.e), () => ui.close(K.t, "x"), 600);
    S.caption(4.5, "M7 · ✕ closes it (touch has no Esc or B)", "it pops 0.9 → 1, then the M7 close", 1.6);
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
    const list = [["pc", "PC 16:9 · board at 100 %, centred (AnchorPoint 0.5, 0.5)"], ["ultrawide", "Ultrawide 21:9 · board centred, the backdrop fills the sides"],
      ["tablet", "Tablet 4:3 (touch) · content ×1.43 of the board scale, subtitles ×1.25, ✕"], ["phone", "Phone 19.5:9 · content ×1.63, subtitles hidden, ✕ in its own row"],
      ["tv", "Console / TV · 90 % title-safe ×1.12, the white outline marks the focus"]];
    list.forEach(([kind, cap], j) => {
      const g = GS.node(S.stage, 0, 0, 1920, 1080, { a: j === 0 ? 1 : 0 });
      const sc = GS.scene(g.e, kind, { label: kind === "pc" || kind === "tv" ? null : cap.split(" · ")[0] });
      const t0 = j * 3;
      sc.ui.openWipe(t0 + 0.05, kind === "tv" ? { focus: 1 } : {});
      if (j > 0) K.at(t0, () => g.a.to(1, 160, "linear"));
      if (j < list.length - 1) K.at(t0 + 3, () => g.a.to(0, 160, "linear", 120));
      S.caption(t0 + 0.2, cap.split(" · ")[0], cap.split(" · ").slice(1).join(" · "), 2.6);
    });
  });

  // ---------- stills ----------
  const still = (name, fx, o = {}) => K.demo(name, 2, (S) => {
    setFx(fx);
    const sc = GS.scene(S.stage, o.kind || "pc", o);
    if (o.party) sc.ui.crown(0, "me");
    if (o.searching != null) sc.ui.searchingNow(o.searching);
    sc.ui.openNow({ focus: o.focus });
    if (o.hover != null) sc.ui.hoverCard(0.01, o.hover, true);
    if (o.hoverTile != null) sc.ui.hoverTile(0.01, o.hoverTile, true);
  });
  still("still_rest", {});
  still("still_figma", { backdrop: "figma", edge: true, copy: "figma" });
  still("still_figma_noedge", { backdrop: "figma" });
  still("still_dim", { backdrop: "dim" });
  still("still_hover_ctf", {}, { hover: 0 });
  still("still_hover_tdm", {}, { hover: 1 });
  still("still_hover_ffa", {}, { hover: 2 });
  still("still_searching", {}, { searching: 1 });
  still("still_party4", {}, { party: [{ ...PU.ME, leader: true }, { ...PU.person("ink") }, { ...PU.person("sq") }, { ...PU.person("sp") }] });
  still("still_tv", {}, { kind: "tv", focus: 1 });
  still("still_phone", {}, { kind: "phone", label: "Phone 19.5:9 · 844 × 390 pt" });
  still("still_tablet", {}, { kind: "tablet", label: "Tablet 4:3 · touch" });
  still("still_ultrawide", {}, { kind: "ultrawide", label: "Ultrawide 21:9" });
  still("still_hover_tile", {}, { hoverTile: 1 });
  still("still_hover_lift", { hoverStyle: "Lift", focusRing: true }, { hover: 1 });
})();
