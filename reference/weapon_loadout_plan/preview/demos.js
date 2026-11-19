// Demos for PLAN.md -> videos/*.mp4. Each demo builds its scene fresh and schedules every motion with K.at, so frame N is a
// pure function of time. Captions name the motion (PLAN.md §5 M#, §6; the ink demo (§5a I#) is archived: ink removed 11-17). Rows on PRIMARY: 0 Ink AK (equipped),
// 1 Ink Burst Rifle (owned), 2 Ink Shotgun (locked, 2,000), 3 Ink Sniper (locked, 3,000). The demo profile has 2,400 coins.
(() => {
  const capAt = (top, left = 560, width = 800, fs) => { const c = document.getElementById("caption"); c.style.top = top + "px"; c.style.left = left + "px"; c.style.width = width + "px"; if (fs) c.style.fontSize = fs + "px"; };

  // ---------- checks ----------
  K.demo("figma_check", 1, (S) => { WL.build(S.stage, { mode: "pc", figma: true }); });
  K.demo("rest", 1, (S) => { WL.build(S.stage, { mode: "pc" }); });
  // 11-17 ★ picks round: the frame as Figma now holds it (Burst Rifle drawn locked, no Roblox top bar) for the pixel check
  K.demo("figma_picks", 1, (S) => { WL.ITEMS.InkBurstRifle.owned = false; WL.build(S.stage, { mode: "pc", notop: true }); });
  K.demo("rest_phone", 1, (S) => { WL.build(S.stage, { mode: "phone" }); });
  K.demo("rest_console", 1, (S) => { WL.build(S.stage, { mode: "console" }); });

  // ---------- tour: lobby → LOADOUT → open → select, equip, buy → slot, loadout → SKINS, WRAPS → close ----------
  K.demo("tour", 17.2, (S) => {
    const lob = WL.lobby(S.stage, K.W, K.H);
    const ui = WL.build(S.stage, { mode: "pc", closed: true });
    S.cursor.show(0.2, 1180, 640);
    S.caption(0.3, "Lobby → LOADOUT", "WEAPONS opens behind the SPAWN splat wipe (your 10-13 pick, at its 11-06 speed)", 1.5);
    S.hover(0.95, lob.btn, () => lob.glowV.to(1, 100), 600);
    S.cursor.click(1.15);
    const w = WL.wipe(S.stage, K.W, K.H, 1.2);
    K.at(w.coverAt, () => { lob.n.a.set(0); lob.glowV.set(0); });
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "M1 · Open", "title, loadout tabs, slots, rows, then the info panel: 35–40 ms apart, ≈ 0.7 s in all", 1.9);
    // M6 select an owned gun, M8 equip it
    S.hover(2.95, ui.rowLeft(1), null, 500); ui.hoverRow(2.95, 1, true);
    S.cursor.click(3.3); ui.selectRow(3.3, 1);
    S.caption(3.35, "M6 · Select a weapon", "the card turns white and slides right; name, mastery ring and stats roll in, 35 ms apart", 1.2);
    ui.hoverRow(3.95, 1, false);
    S.hover(4.4, ui.equipEl, null, 450); ui.hover(4.4, ui.btn.equip, true);
    S.caption(4.6, "M4 · EQUIP grows when you point at it", "no ink on this screen since 11-17 (your ask): hover and focus only grow a button", 0.9);
    S.cursor.click(5.0); ui.equip(5.0);
    S.caption(5.55, "M8 · Equip", "the green check moves to the new gun and the PRIMARY slot swaps; saved into loadout 1", 1.2);
    ui.hover(5.6, ui.btn.equip, false);
    // M7 a locked gun shows BUY, M9 buy it
    S.hover(6.3, ui.rowLeft(2), null, 500); ui.hoverRow(6.3, 2, true);
    S.cursor.click(6.6); ui.selectRow(6.6, 2); ui.hoverRow(7.2, 2, false);
    S.caption(6.65, "M7 · A locked gun: EQUIP becomes BUY 2,000", "BUY shows only while a gun is locked (your 11-04 hide-until-usable rule)", 1.15);
    S.hover(7.5, ui.equipEl, null, 450); ui.hover(7.5, ui.btn.equip, true);
    S.cursor.click(7.95); ui.buy(7.95);
    S.caption(8.0, "M9 · Buy", "coins count down, the lock pops off, BUY becomes EQUIP, a toast", 1.5);
    ui.hover(8.6, ui.btn.equip, false);
    // M3 slot, M2 loadout
    S.tap(9.7, ui.thumbEl(1), null, 700); ui.slotTo(9.7, 1);
    S.caption(9.75, "M3 · Slot switch (or LB / RB)", "your gold Selected look moves; the header rolls; rows fold out and the new ones rise", 1.25);
    S.tap(11.1, ui.tabEl(1), null, 500); ui.tabTo(11.1, 1);
    S.caption(11.15, "M2 · Loadout 2 (or LT / RT)", "the open tab turns white; the slots swap to loadout 2", 1.25);
    // M10 SKINS, CHARMS / WRAPS soon
    S.tap(12.5, ui.barEl(0), null, 650); ui.barPress(12.5, 0);
    S.caption(12.55, "M10 · SKINS", "the gun's looks fill the same list; WEAR puts one on", 1.15);
    S.tap(13.75, ui.barEl(2), null, 450); ui.barPress(13.75, 2);
    S.caption(13.8, "CHARMS / WRAPS · SOON", "they don't exist in the game yet: a SOON bubble until they're built", 1.0);
    // M11 close: back to the lobby (no wipe on the way out)
    S.tap(15.0, ui.closeEl, null, 650); ui.closePress(15.0); ui.close(15.0);
    S.caption(15.05, "M11 · Close (X, B, Backspace)", "rows fold up, everything fades and shrinks a touch; no wipe on the way out", 1.5);
    K.at(15.35, () => { lob.n.a.set(0); lob.n.a.to(1, 240, "outQuad"); });
    S.cursor.hide(16.6);
  });

  // ---------- controls: hover, press, deny, equip, favorite, skins + wear, loadout, utility, soon, preview ----------
  K.demo("controls", 16.6, (S) => {
    const ui = WL.build(S.stage, { mode: "pc", coins: 1200 });
    S.cursor.show(0.1, 960, 640);
    S.caption(0.2, "M4 · Hover / pad focus", "rows, slots, tabs and buttons grow 3–7 %, 0.10 s Quad Out; no ink", 2.6);
    S.hover(0.7, ui.rowLeft(2), null, 450); ui.hoverRow(0.7, 2, true); ui.hoverRow(1.05, 2, false);
    S.hover(1.4, ui.thumbEl(1), null, 330); ui.hover(1.4, ui.thumbs[1].n, true); ui.hover(1.7, ui.thumbs[1].n, false);
    S.hover(2.0, ui.tabEl(2), null, 320); ui.hover(2.0, ui.tabs[2].n, true); ui.hover(2.3, ui.tabs[2].n, false);
    S.hover(2.65, ui.barEl(0), null, 380); ui.hover(2.65, ui.bar[0].n, true); ui.hover(2.95, ui.bar[0].n, false);
    S.tap(3.45, ui.rowLeft(3), null, 450); ui.selectRow(3.45, 3);
    S.caption(3.5, "M5 · Press", "a squash: 0.94 in 0.06 s, back in 0.14 s Back Out (no ink since 11-17)", 1.4);
    S.hover(4.35, ui.equipEl, null, 450); ui.hover(4.35, ui.btn.equip, true);
    S.cursor.click(4.85); ui.buy(4.85);
    S.caption(4.9, "M9 · Not enough coins", "a shake (±7 px, 0.25 s); nothing is spent", 1.2);
    ui.hover(5.35, ui.btn.equip, false);
    S.tap(5.95, ui.rowLeft(1), null, 450); ui.selectRow(5.95, 1);
    S.hover(6.6, ui.equipEl, null, 400); ui.hover(6.6, ui.btn.equip, true);
    S.cursor.click(7.0); ui.equip(7.0);
    S.caption(7.05, "M8 · Equip", "the check moves, the slot's picture swaps", 1.0);
    ui.hover(7.5, ui.btn.equip, false);
    S.tap(8.1, ui.favEl, null, 500); ui.favPress(8.1);
    S.caption(8.15, "FAVORITE (your 11-08 button)", "kept as a star on the card's corner (D12)", 1.1);
    S.tap(9.2, ui.barEl(0), null, 600); ui.barPress(9.2, 0);
    S.caption(9.25, "M10 · SKINS → WEAR", "pick a look from the same list; the 3-D gun wears it (today's RequestWearSkin)", 2.2);
    S.tap(10.2, ui.rowLeft(1), null, 500); ui.selectRow(10.2, 1);
    S.hover(10.75, ui.equipEl, null, 400); ui.hover(10.75, ui.btn.equip, true);
    S.cursor.click(11.15); ui.equip(11.15); ui.hover(11.6, ui.btn.equip, false);
    S.tap(12.0, ui.barEl(0), null, 500); ui.barPress(12.0, 0);
    S.tap(12.9, ui.tabEl(2), null, 600); ui.tabTo(12.9, 2);
    S.caption(12.95, "M2 · Loadout 3", "", 0.8);
    S.tap(13.8, ui.thumbEl(2), null, 450); ui.slotTo(13.8, 2);
    S.caption(13.85, "M3 · UTILITY", "the grenade, or the RPG in its place; the grenade's own stat words roll in", 1.2);
    S.tap(15.15, ui.previewEl, null, 600); ui.previewPress(15.15);
    WL.wipe(S.stage, K.W, K.H, 15.3, "#9aa0ae");
    S.caption(15.2, "PREVIEW → your Test Range", "kept from 11-04 / 11-08: the wipe in the gun's rarity colour, then the range (unchanged)", 1.2);
  });

  // ---------- ink: every splat on the frames ----------
  K.demo("ink", 11.0, (S) => {
    const ui = WL.build(S.stage, { mode: "pc", closed: true, coins: 5000 });
    ui.open(0.2);
    S.cursor.show(0.3, 960, 640);
    S.caption(0.35, "I1 · Corner splats behind the panels", "four green splats peek out of the list and stats panels; they arrive with the screen", 1.8);
    S.tap(1.6, ui.tabEl(1), null, 600); ui.tabTo(1.6, 1);
    S.caption(1.65, "I2 · The open loadout tab wears a white splat", "it stamps on open and moves with the open tab", 1.2);
    S.tap(3.0, ui.rowLeft(1), null, 600); ui.selectRow(3.0, 1);
    S.caption(3.05, "I3 · A press lands a splat at the bar's left end", "in the button's own colour (yellow = the selected card), held 0.35 s, dried in 0.2 s", 1.3);
    S.hover(4.0, ui.equipEl, null, 450); ui.hover(4.0, ui.btn.equip, true);
    S.caption(4.05, "I5 · EQUIP wears its green splat while selected", "the main action's exception", 0.9);
    S.cursor.click(4.6); ui.equip(4.6);
    S.caption(5.0, "I4 · Equipping: the check lands with green drops", "", 0.9);
    ui.hover(5.2, ui.btn.equip, false);
    S.tap(6.0, ui.rowLeft(3), null, 600); ui.selectRow(6.0, 3);
    S.caption(6.05, "I3 · A locked row splats in its rarity colour", "Epic purple here", 0.8);
    S.hover(6.8, ui.equipEl, null, 400); ui.hover(6.8, ui.btn.equip, true);
    S.cursor.click(7.2); ui.buy(7.2);
    S.caption(7.25, "I6 · BUY's yellow splat, I7 · the lock pops off with purple drops", "", 1.2);
    ui.hover(7.7, ui.btn.equip, false);
    S.tap(8.55, ui.thumbEl(1), null, 600); ui.slotTo(8.55, 1);
    S.tap(9.2, ui.barEl(0), null, 450); ui.barPress(9.2, 0);
    S.caption(8.6, "Squares splat in the middle", "slots (gold drops), SKINS / CHARMS / WRAPS (white), X (red)", 1.2);
    S.tap(9.9, ui.closeEl, null, 500); ui.closePress(9.9); ui.close(9.9);
    S.caption(9.95, "I9 · Close: the ink dries with the screen", "", 1.0);
  });

  // ---------- console: focus ring, glyphs, LB / RB, LT / RT, A / X / Y / B ----------
  K.demo("console", 13.6, (S) => {
    capAt(206);
    const ui = WL.build(S.stage, { mode: "console", closed: true });
    ui.open(0.2);
    S.tag(0.3, "Gamepad · TV · the board at 92 % (title-safe)");
    S.caption(0.4, "Console", "pad glyphs on every action; the focus ring starts on the equipped gun", 1.6);
    ui.focus(1.2, ui.rowEl(0));
    S.key(1.8, ["▼"], "Next row", true); ui.focus(1.8, ui.rowEl(1));
    S.key(2.4, ["A"], "Select", true); ui.selectRow(2.4, 1, true); ui.focus(2.65, ui.rowEl(1));
    S.key(3.2, ["X"], "Equip", true); ui.equip(3.2);
    S.key(4.1, ["▼"], "Next row", true); ui.focus(4.1, ui.rowEl(2));
    S.key(4.6, ["A"], "Select", true); ui.selectRow(4.6, 2, true); ui.focus(4.85, ui.rowEl(2));
    S.key(5.3, ["X"], "Buy", true); ui.buy(5.3);
    S.key(6.8, ["RB"], "Next slot", true); ui.slotTo(6.8, 1); ui.focus(7.3, ui.rowEl(0));
    S.key(7.9, ["LB"], "Previous slot", true); ui.slotTo(7.9, 0); ui.focus(8.4, ui.rowEl(0));
    S.key(9.0, ["RT"], "Next loadout", true); ui.tabTo(9.0, 1); ui.focus(9.4, ui.rowEl(0));
    S.key(10.1, ["Y"], "Skins", true); ui.barPress(10.1, 0); ui.focus(10.6, ui.rowEl(0));
    S.key(11.3, ["B"], "Back", true); ui.back(11.3); ui.focus(11.8, ui.rowEl(0));
    S.key(12.4, ["B"], "Close", true); ui.unfocus(12.4); ui.closePress(12.4); ui.close(12.4);
  });

  // ---------- phone (in its device frame): the lobby, LOADOUT, taps ----------
  K.demo("phone", 12.6, (S) => {
    capAt(18, 380, 1160);
    const dev = WL.device(S.stage, "phone", "Phone 19.5:9 · 844 × 390 pt · touch");
    const lob = WL.lobby(dev.el, dev.W, dev.H, true);
    const ui = WL.build(dev.el, { mode: "phone", W: dev.W, H: dev.H, closed: true });
    S.cursor.touch(true); S.cursor.show(0.2, 1250, 520);
    S.tap(1.0, () => [dev.x + lob.btn[0] * dev.zoom, dev.y + lob.btn[1] * dev.zoom], null, 600);
    const w = WL.wipe(dev.el, dev.W, dev.H, 1.05);
    K.at(w.coverAt, () => lob.n.a.set(0));
    ui.open(w.revealAt + 0.05);
    S.caption(w.revealAt + 0.1, "Phone · three columns", "rows 58 px = 45 pt, text ≥ 14 pt; a tap presses on touch-down", 1.9);
    S.tap(3.1, ui.rowLeft(1), null, 500); ui.selectRow(3.1, 1);
    S.tap(3.9, ui.equipEl, null, 500); ui.equip(3.9);
    S.tap(4.9, ui.rowLeft(2), null, 500); ui.selectRow(4.9, 2);
    S.tap(5.7, ui.equipEl, null, 500); ui.buy(5.7);
    S.caption(5.75, "M9 · Buy on a phone", "the coins sit under the title on phones", 1.2);
    S.tap(7.2, ui.thumbEl(1), null, 500); ui.slotTo(7.2, 1);
    S.tap(8.2, ui.tabEl(1), null, 500); ui.tabTo(8.2, 1);
    S.tap(9.2, ui.barEl(0), null, 550); ui.barPress(9.2, 0);
    S.tap(10.2, ui.barEl(0), null, 300); ui.barPress(10.2, 0);
    S.tap(11.1, ui.closeEl, null, 550); ui.closePress(11.1); ui.close(11.1);
    K.at(11.45, () => { lob.n.a.set(0); lob.n.a.to(1, 240, "outQuad"); });
    S.cursor.hide(12.2);
  });

  // ---------- scaling: the same screen on PC, ultrawide, tablet, phone and TV ----------
  K.demo("scaling", 13.0, (S) => {
    capAt(16);
    const scenes = [
      { kind: "pc", mode: "pc", cap: ["PC · 16:9", "the board at 100 % (1920 × 1080); AnchorPoint 0.5 / 0.5; scale = min(W / 1920, H / 1080)"] },
      { kind: "ultrawide", mode: "ultrawide", label: "Ultrawide 21:9", cap: ["Ultrawide · 21:9", "the board stays centred at full height; the lobby fills the sides (no bars)"] },
      { kind: "tablet", mode: "tablet", label: "Tablet 4:3 · touch", cap: ["Tablet · 4:3", "the board at 56 %; touch targets padded to 44 pt; no description or server line"] },
      { kind: "phone", mode: "phone", label: "Phone 19.5:9 · touch", cap: ["Phone · 19.5:9", "re-flowed into three columns; rows 58 px = 45 pt; text ≥ 14 pt"] },
      { kind: "tv", mode: "console", label: "Console · TV", cap: ["Console · TV", "the board at 92 % (title-safe), pad glyphs, a focus ring"] },
    ];
    const dur = 2.55;
    scenes.forEach((sc, k) => {
      const holder = K.h("div", "wl-abs", S.stage); holder.style.width = "1920px"; holder.style.height = "1080px"; holder.style.opacity = 0;
      const dev = WL.device(holder, sc.kind, sc.label);
      const ui = WL.build(dev.el, { mode: sc.mode, W: dev.W, H: dev.H, closed: true });
      const t0 = 0.1 + k * dur;
      K.at(t0, () => (holder.style.opacity = 1));
      if (k < scenes.length - 1) K.at(t0 + dur, () => (holder.style.opacity = 0));
      ui.open(t0 + 0.1);
      S.caption(t0 + 0.2, sc.cap[0], sc.cap[1], dur - 0.45);
      ui.selectRow(t0 + 1.5, 1);
      if (sc.mode === "console") ui.focus(t0 + 1.0, ui.rowEl(0));
    });
  });
})();
