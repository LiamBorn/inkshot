// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so frame N is a
// pure function of time. Captions name the motion (PLAN.md §5 M#, §6). Tabs: 0 ALL · 1 CRATES · 2 EFFECTS · 3 EMOTES · 4 NAME TAG.
// EMOTES (the frame's state): 0 DEFAULT DANCE (owned, equipped, selected) · 1 RATDANCE (locked) · 2 6-7 (locked) · 3–5 empty slots.
// CRATES (live order, Value high → low): 0 Cosmic x12 · 1 Koi x7 · 2 Neon x3 · 3 Street x1 · 4 2× XP x2 · 5 2× Coins x5 · 6 Reroll x1. EFFECTS: 0 GOO BURST (equipped)
// · 1 CONFETTI · 2 GRAVESTONE (locked). NAME TAG (your titles, best rarity first): 0 TOXIC OOZE · 1 FROST GLINT · 2 FRESH INK (equipped) · 3 TIDAL WAVE (locked).
(() => {
  const capAt = (top, left = 610, width = 760, fs) => { const c = document.getElementById("caption"); c.style.top = top + "px"; c.style.left = left + "px"; c.style.width = width + "px"; if (fs) c.style.fontSize = fs + "px"; };

  // ---------- checks + page stills ----------
  K.demo("figma_check", 1, (S) => { IV.build(S.stage, { mode: "pc", figma: true }); });
  K.demo("rest", 1, (S) => { IV.build(S.stage, { mode: "pc" }); });
  K.demo("rest_phone", 1, (S) => { IV.build(S.stage, { mode: "phone" }); });
  K.demo("rest_console", 1, (S) => { IV.build(S.stage, { mode: "console" }); });
  ["all", "crates", "effects", "emotes", "tags"].forEach((k, i) => K.demo("tab_" + k, 1.2, (S) => { IV.build(S.stage, { mode: "pc", tab: i }); }));
  K.demo("locked_sel", 1.2, (S) => { const ui = IV.build(S.stage, { mode: "pc" }); ui.select(0.1, 1); });

  // ---------- tour: lobby → INVENTORY → open (EMOTES) → locked → unequip / equip → CRATES → CONTENTS → OPEN → NAME TAG → EFFECTS → close ----------
  K.demo("tour", 20.4, (S) => {
    const lob = IV.lobby(S.stage, K.W, K.H);
    const ui = IV.build(S.stage, { mode: "pc", closed: true });
    S.cursor.show(0.2, 1180, 640);
    S.caption(0.3, "Lobby → INVENTORY", "the screen opens behind the SPAWN splat wipe (your 10-13 rule, at its 11-06 speed)", 1.5);
    S.hover(0.95, lob.btn, () => lob.glowV.to(1, 100), 600);
    S.cursor.click(1.15);
    const w = IV.wipe(S.stage, K.W, K.H, 1.2);
    K.at(w.coverAt, () => { lob.n.a.set(0); lob.glowV.set(0); });
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "M1 · Open", "title, tabs, then the cards 35 ms apart; the item, UNEQUIP and your coins last: ≈ 0.6 s", 1.9);
    // M3 hover pop, M5 a locked emote
    S.hover(3.0, ui.cardPt(1), null, 500); ui.hoverCard(3.0, 1, true);
    S.cursor.click(3.35); ui.select(3.35, 1); ui.hoverCard(3.8, 1, false);
    S.caption(3.05, "M3 · Hover pops your outline · M5 · select", "a locked emote: UNEQUIP hides, the line says where it comes from, your avatar previews it", 1.75);
    S.hover(4.95, ui.cardPt(0), null, 500);
    S.cursor.click(5.3); ui.select(5.3, 0);
    // M7 / M6 unequip, equip
    S.hover(5.9, ui.btnEl, null, 500); ui.hover(5.9, ui.btnN, true);
    S.cursor.click(6.3); ui.action(6.3);
    S.caption(6.35, "M7 · UNEQUIP", "the check pops off; your avatar stops the dance; the label rolls to EQUIP", 1.0);
    S.cursor.click(7.3); ui.action(7.3);
    S.caption(7.35, "M6 · EQUIP", "the check pops back on; the dance starts again", 0.9);
    ui.hover(7.7, ui.btnN, false);
    // M2 tab: CRATES; the Koi crate; M14 CONTENTS; M9 OPEN
    S.tap(8.6, ui.tabEl(1), null, 650); ui.tabTo(8.6, 1);
    S.caption(8.65, "M2 · Tab: CRATES", "the cards fold out and the crates rise; the amounts you can open pop in beside OPEN", 1.2);
    S.tap(9.75, ui.cardPt(1), null, 500); ui.select(9.75, 1);
    S.tap(10.55, ui.contentsEl, null, 550); ui.contents(10.55);
    S.caption(10.6, "M14 · CONTENTS", "the crate's odds over the stage (your 11-12 call: crates are sold for gems, so the odds stay)", 1.5);
    S.tap(12.05, ui.contentsEl, null, 300); ui.contents(12.05);
    S.hover(12.6, ui.btnEl, null, 450); ui.hover(12.6, ui.btnN, true);
    S.cursor.click(12.95); ui.action(12.95);
    S.caption(13.0, "M9 · OPEN", "hands over to your crate opening (its own plan); back here, the stack counts down", 1.1);
    ui.hover(13.4, ui.btnN, false);
    // NAME TAG: equip FROST GLINT
    S.tap(14.2, ui.tabEl(4), null, 650); ui.tabTo(14.2, 4);
    S.tap(15.2, ui.cardPt(1), null, 500); ui.select(15.2, 1);
    S.hover(15.8, ui.btnEl, null, 450); ui.hover(15.8, ui.btnN, true);
    S.cursor.click(16.15); ui.action(16.15);
    S.caption(15.25, "NAME TAG · M6 EQUIP", "your titles: your name in that look pops over your avatar's head; the check moves to it", 1.3);
    ui.hover(16.6, ui.btnN, false);
    // EFFECTS
    S.tap(17.1, ui.tabEl(2), null, 600); ui.tabTo(17.1, 2);
    S.caption(17.15, "EFFECTS", "the selected effect plays once on your avatar", 1.0);
    // M11 close
    S.tap(18.5, ui.closeEl, null, 600); ui.closePress(18.5); ui.close(18.5);
    S.caption(18.55, "M11 · Close (X, B, Backspace)", "the cards fold up bottom-first, everything fades; no wipe on the way out", 1.4);
    K.at(18.85, () => { lob.n.a.set(0); lob.n.a.to(1, 240, "outQuad"); });
    S.cursor.hide(20.0);
  });

  // ---------- controls: hover, press, locked, empty slot, amounts + USE, ALL + scroll + a skin, effects ----------
  K.demo("controls", 17.4, (S) => {
    const ui = IV.build(S.stage, { mode: "pc" });
    S.cursor.show(0.1, 960, 640);
    S.caption(0.2, "M3 · Hover / pad focus", "cards grow 5 % and your outline pops over them; tabs 6 %, buttons 5 %, X 7 %: 0.10 s Quad Out; no ink", 2.4);
    S.hover(0.6, ui.cardPt(2), null, 450); ui.hoverCard(0.6, 2, true); ui.hoverCard(0.95, 2, false);
    S.hover(1.25, ui.tabEl(2), null, 330); ui.hover(1.25, ui.tabN(2), true); ui.hover(1.6, ui.tabN(2), false);
    S.hover(1.9, ui.btnEl, null, 420); ui.hover(1.9, ui.btnN, true); ui.hover(2.25, ui.btnN, false);
    S.hover(2.55, ui.closeEl, null, 330); ui.hover(2.55, ui.closeN, true); ui.hover(2.9, ui.closeN, false);
    S.hover(3.4, ui.cardPt(4), null, 500);
    S.caption(3.45, "Empty slots don't react", "your placeholder frames: no hover, no press, no focus", 1.2);
    S.cursor.click(3.95);
    S.tap(4.9, ui.cardPt(2), null, 500); ui.select(4.9, 2);
    S.caption(4.95, "M4 · Press · M8 · locked", "every press squashes (0.94, 0.06 s; back 0.14 s Back Out); a locked item has no button", 1.4);
    // CRATES → a boost: amounts, USE
    S.tap(6.6, ui.tabEl(1), null, 600); ui.tabTo(6.6, 1);
    S.tap(7.5, ui.cardPt(4), null, 500); ui.select(7.5, 4);
    S.caption(7.55, "M15 · Amounts", "only the amounts you can use (your 11-04 rule): 2× XP has x1 and x2", 1.0);
    S.hover(8.4, ui.btnEl, null, 450); ui.hover(8.4, ui.btnN, true);
    S.cursor.click(8.75); ui.action(8.75);
    S.caption(8.8, "M10 · USE", "x2 → x1, a toast says what it does; one left, so the amounts fold away", 1.3);
    ui.hover(9.2, ui.btnN, false);
    // ALL: scroll to a skin
    S.tap(10.3, ui.tabEl(0), null, 600); ui.tabTo(10.3, 0);
    S.caption(10.35, "ALL · M13 · Scroll", "everything you own, skins too (your 11-11 pick); the wheel or a drag scrolls and the bar follows", 1.8);
    S.hover(11.1, ui.cardPt(4), null, 400);
    ui.scrollTo(11.5, 200);
    S.tap(12.4, ui.cardPt(7), null, 450); ui.select(12.4, 7);
    S.caption(12.45, "A skin: INSPECT + UNEQUIP", "INSPECT opens your try-out room; UNEQUIP puts the Default skin back on the Ink AK", 1.5);
    S.hover(13.3, ui.inspectEl, null, 450); ui.hover(13.3, ui.inspectN, true); ui.hover(13.95, ui.inspectN, false);
    ui.scrollTo(14.1, 0);
    // EFFECTS: unequip
    S.tap(14.8, ui.tabEl(2), null, 600); ui.tabTo(14.8, 2);
    S.hover(15.8, ui.btnEl, null, 500); ui.hover(15.8, ui.btnN, true);
    S.cursor.click(16.15); ui.action(16.15); ui.hover(16.6, ui.btnN, false);
    S.caption(16.2, "EFFECTS · UNEQUIP", "", 0.9);
  });

  // ---------- console: focus ring, glyphs, LB / RB, A / X / B ----------
  K.demo("console", 12.6, (S) => {
    capAt(250);
    const ui = IV.build(S.stage, { mode: "console", closed: true });
    ui.open(0.2);
    S.tag(0.3, "Gamepad · TV · the board at 92 % (title-safe)");
    S.caption(0.4, "Console", "pad glyphs on the tabs, the button and X; the focus ring starts on the selected item", 1.6);
    ui.focus(1.2, ui.cardEl(0));
    S.key(1.9, ["▶"], "Next item", true); ui.focus(1.9, ui.cardEl(1));
    S.key(2.5, ["A"], "Select", true); ui.select(2.5, 1); ui.focus(2.75, ui.cardEl(1));
    S.key(3.3, ["◀"], "Back", true); ui.focus(3.3, ui.cardEl(0));
    S.key(3.9, ["A"], "Select", true); ui.select(3.9, 0); ui.focus(4.15, ui.cardEl(0));
    S.key(4.7, ["X"], "Unequip", true); ui.action(4.7);
    S.key(5.5, ["X"], "Equip", true); ui.action(5.5);
    S.key(6.4, ["RB"], "Next tab", true); ui.tabTo(6.4, 4); ui.focus(6.9, ui.cardEl(2));
    S.key(7.5, ["◀"], "", true); ui.focus(7.5, ui.cardEl(1));
    S.key(8.0, ["A"], "Select", true); ui.select(8.0, 1); ui.focus(8.25, ui.cardEl(1));
    S.key(8.7, ["X"], "Equip", true); ui.action(8.7);
    S.key(9.6, ["LB"], "Previous tab", true); ui.tabTo(9.6, 3); ui.focus(10.1, ui.cardEl(0));
    S.key(11.2, ["B"], "Close", true); ui.unfocus(11.2); ui.closePress(11.2); ui.close(11.2);
  });

  // ---------- phone (in its device frame): the lobby, INVENTORY, taps ----------
  K.demo("phone", 12.6, (S) => {
    capAt(18, 380, 1160);
    const dev = IV.device(S.stage, "phone", "Phone 19.5:9 · 844 × 390 pt · touch");
    const lob = IV.lobby(dev.el, dev.W, dev.H, true);
    const ui = IV.build(dev.el, { mode: "phone", W: dev.W, H: dev.H, closed: true });
    S.cursor.touch(true); S.cursor.show(0.2, 1250, 520);
    S.tap(1.0, () => [dev.x + lob.btn[0] * dev.zoom, dev.y + lob.btn[1] * dev.zoom], null, 600);
    const w = IV.wipe(dev.el, dev.W, dev.H, 1.05);
    K.at(w.coverAt, () => lob.n.a.set(0));
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "Phone · one screen", "the grid left, your avatar centre, the item right; card names ≥ 14 pt, tabs padded to 44 pt", 1.9);
    S.tap(3.2, ui.cardPt(1), null, 500); ui.select(3.2, 1);
    S.tap(4.1, ui.cardPt(0), null, 500); ui.select(4.1, 0);
    S.tap(4.9, ui.btnEl, null, 500); ui.action(4.9);
    S.tap(5.6, ui.btnEl, null, 300); ui.action(5.6);
    S.tap(6.5, ui.tabEl(1), null, 550); ui.tabTo(6.5, 1);
    S.caption(6.55, "A drag scrolls the grid", "momentum and soft ends; a tap presses on touch-down", 1.6);
    ui.scrollTo(7.6, 140); ui.scrollTo(8.5, 0);
    S.tap(9.4, ui.tabEl(4), null, 550); ui.tabTo(9.4, 4);
    S.tap(10.9, ui.closeEl, null, 550); ui.closePress(10.9); ui.close(10.9);
    K.at(11.25, () => { lob.n.a.set(0); lob.n.a.to(1, 240, "outQuad"); });
    S.cursor.hide(12.2);
  });

  // ---------- scaling: the same screen on PC, ultrawide, tablet, phone and TV ----------
  K.demo("scaling", 13.0, (S) => {
    capAt(16);
    const scenes = [
      { kind: "pc", mode: "pc", cap: ["PC · 16:9", "the board at 100 % (1920 × 1080); AnchorPoint 0.5 / 0.5; scale = min(W / 1920, H / 1080)"] },
      { kind: "ultrawide", mode: "ultrawide", label: "Ultrawide 21:9", cap: ["Ultrawide · 21:9", "the board stays centred at full height; the lobby fills the sides (no bars)"] },
      { kind: "tablet", mode: "tablet", label: "Tablet 4:3 · touch", hits: true, cap: ["Tablet · 4:3", "the board at 56 %; the tabs get 44 pt hit frames (dashed); the line a step bigger"] },
      { kind: "phone", mode: "phone", label: "Phone 19.5:9 · touch", cap: ["Phone · 19.5:9", "re-flowed onto one screen; cards 80 %, names ≥ 14 pt"] },
      { kind: "tv", mode: "console", label: "Console · TV", cap: ["Console · TV", "the board at 92 % (title-safe), pad glyphs, a focus ring"] },
    ];
    const dur = 2.55;
    scenes.forEach((sc, k) => {
      const holder = K.h("div", "iv-abs", S.stage); holder.style.width = "1920px"; holder.style.height = "1080px"; holder.style.opacity = 0;
      const dev = IV.device(holder, sc.kind, sc.label);
      IV.HITS.on = !!sc.hits; const ui = IV.build(dev.el, { mode: sc.mode, W: dev.W, H: dev.H, closed: true }); IV.HITS.on = false;
      const t0 = 0.1 + k * dur;
      K.at(t0, () => { holder.style.opacity = 1; capAt(sc.kind === "pc" ? 236 : 16); });   // PC fills the frame: caption under the tabs, clear of the title
      if (k < scenes.length - 1) K.at(t0 + dur, () => (holder.style.opacity = 0));
      ui.open(t0 + 0.1);
      S.caption(t0 + 0.2, sc.cap[0], sc.cap[1], dur - 0.45);
      ui.select(t0 + 1.5, 1);
      if (sc.mode === "console") ui.focus(t0 + 1.0, ui.cardEl(0));
    });
  });
})();
// page stills added with the code map (11-17): the CONTENTS panel and a skin in ALL
K.demo("still_contents", 1.4, (S) => { const ui = IV.build(S.stage, { mode: "pc", tab: 1, sel: 1 }); ui.contents(0.1); });
K.demo("still_skin", 1.0, (S) => { const ui = IV.build(S.stage, { mode: "pc", tab: 0 }); ui.scrollTo(0.05, 200); ui.select(0.6, 7); });
// ★ picks round (11-17): the stand-in avatar alone on magenta (cut out for the Figma stage picture), and the frame with the picks
// for the Figma check (no Roblox top bar: the frame has none)
K.demo("avatar_key", 1.2, (S) => { const bg = K.h("div", "iv-abs", S.stage); bg.style.width = "1920px"; bg.style.height = "1080px"; bg.style.background = "#ff00ff";
  const av = IV.avatar(S.stage, 985, 1012); av.play("default"); });
K.demo("figma_picks", 1.2, (S) => { const ui = IV.build(S.stage, { mode: "pc" }); S.stage.querySelectorAll(".iv-img").forEach((e) => { if (e.src.includes("topbar")) e.style.display = "none"; }); });
["black", "white"].forEach((c) => K.demo("avatar_" + c, 1.2, (S) => { const bg = K.h("div", "iv-abs", S.stage); bg.style.width = "1920px"; bg.style.height = "1080px"; bg.style.background = c;
  const av = IV.avatar(S.stage, 985, 1012); av.play("default"); }));
