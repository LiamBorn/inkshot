// PARTY INVITE demos (videos + stills). Every time below is the plan's (PLAN.md §5); captions name the motion.
(() => {
  const set = (o) => (PI.COPY = { region: "Los Angeles", version: "Version 0.41" }, Object.assign(PI.FX, { world: "lobby", sweep: true, status: true, sheen: true, crown: true, devices: true, firstTab: "friends", glyphs: false, ink: false }, o || {}));
  const blur = () => { PU.FX.blur = true; PU.FX.blurPx = 8; PU.FX.blurMs = 220; PU.FX.ink = false; };
  const P = (name) => PI.PLAYERS.find((p) => p.name === name);
  const id = (name) => P(name).id;
  const plusPress = (L, t) => K.at(t, () => { const n = L.party.plus; n.s.to(0.92, 60, "outQuad"); n.s.to(1.06, 100, "outQuad", 60); n.s.to(1, 100, "outQuad", 160); });
  // hover a card, then leave it at `off`
  const hoverCard = (S, ui, t, name, off, ms = 450) => { S.hover(t, ui.cardAt(id(name)), () => ui.hoverCard(K.t, id(name), true), ms); if (off) ui.hoverCard(off, id(name), false); };
  const pointInvite = (S, ui, t, name, ms = 450) => S.hover(t, ui.inviteAt(id(name)), () => { ui.hoverCard(K.t, id(name), true); ui.hoverInvite(K.t, id(name), true); }, ms);
  const leave = (ui, t, name) => { ui.hoverInvite(t, id(name), false); ui.hoverCard(t, id(name), false); };
  PI.demoKit = { set, blur, P, id };

  // ---------- 1. tour (PC): lobby → + → wipe → open → hover → INVITE → accepted → ALL → scroll → search → slot → X ----------
  K.demo("tour", 21.5, (S) => {
    set(); blur();
    const { L, ui } = PI.scene(S.stage, "pc");
    S.caption(0.2, "Today's lobby", "the + next to PLAY (your party row) opens the party screen · P does too", 1.5);
    S.cursor.show(0.3, 1300, 690);
    S.tap(1.45, PU.at(L.party.plus), () => plusPress(L, K.t), 650);
    ui.openWipe(1.5);
    S.caption(1.95, "M1 · Your SPAWN wipe (menu speed), then it opens", "the lobby blurs, the squares sweep in · YOUR PARTY drops in and its dashes draw · your card slides in, the slots follow · SEARCH, the tabs and the X pop · the cards rise row by row, faces pop, INVITE slides in · ≈ 0.7 s", 2.6);
    hoverCard(S, ui, 3.95, "Dar", 4.75);
    S.caption(3.95, "M2 · Hover a card", "it lifts 4 px, grows 3 % and wears your white outline (0.12 s Quad Out) · the face grows 6 %", 1.7);
    hoverCard(S, ui, 5.05, "Hazu", 5.6, 420);
    pointInvite(S, ui, 6.0, "Potato");
    S.caption(6.0, "M3 · Hover INVITE", "the button grows 6 % (0.10 s) and a sheen crosses it once (E3, 0.32 s)", 1.0);
    S.cursor.click(6.85); ui.invite(6.85, id("Potato"));
    S.caption(6.95, "M4 · INVITE → SENT", "squash 0.92 → 1.06 → 1 · the label flips to SENT in green · a line drains for the invite's 60 s (the live InviteTtl)", 1.7);
    leave(ui, 8.25, "Potato"); S.cursor.move(8.25, [1010, 760], 500);
    ui.answer(8.4, id("Potato"), "accept");
    L.party.add(9.1, { ...P("Potato") }); L.party.crown(9.2, "me");
    S.caption(8.45, "E6 · Potato accepts", "JOINED! · their face flies into your first free slot (0.34 s) · the slot fills and flashes white · your crown pops on (leader, live since 11-08) · the grid closes the gap (0.22 s)", 2.5);
    S.tap(11.05, ui.tabAt(0), () => ui.tabTo(K.t, 0), 520);
    S.caption(11.1, "M5 · ALL", "the white plate slides over (0.18 s Cubic Out), the labels swap colour · the list swaps at once and rises in (25 ms apart)", 1.8);
    S.cursor.move(12.4, [1130, 700], 400);
    S.key(12.85, ["Wheel ▼"], "one row per tick"); ui.scrollBy(12.85, 1); ui.scrollBy(13.2, 1);
    S.caption(12.85, "M7 · Scroll", "one card row per wheel tick (0.18 s Quad Out) · the bottom row runs under the screen's edge, as drawn", 1.6);
    ui.scrollTo(14.0, 0, 240);
    S.tap(14.75, ui.searchAt, () => ui.searchFocus(K.t), 520);
    ui.type(15.05, "ma", 130);
    S.caption(14.8, "M6 · SEARCH", "a click shows your white outline and a caret · the grid filters as you type: misses fade (0.12 s), the rest slide into place (0.22 s)", 2.0);
    S.tap(16.45, ui.clearAt, () => ui.searchClear(K.t), 450); ui.searchBlur(16.7);
    S.hover(17.35, ui.slotAt(1), () => ui.hoverSlot(K.t, 1, true), 520); ui.hoverSlot(18.0, 1, false);
    S.caption(17.35, "M9 · An empty slot", "a + appears · a click opens FRIENDS with SEARCH ready", 1.2);
    S.hover(18.45, ui.closeAt, () => ui.hoverClose(K.t, true), 420);
    S.cursor.click(18.95); ui.close(18.95, "x");
    S.caption(19.0, "M8 + M10 · The X closes it", "hover grows it 8 % · press squash · the cards drop away, your party slides out, the blur lifts · no wipe on the way out (your 10-13 rule)", 1.5);
    S.caption(20.4, "Back in the lobby", "Potato is in your row next to PLAY, your crown on", 1.0);
    S.cursor.hide(20.3);
  });

  // ---------- 2. invites up close (x1.3): every INVITE state ----------
  K.demo("invite", 16, (S) => {
    set(); blur();
    const wrap = K.h("div", "pu-abs", S.stage); Object.assign(wrap.style, { width: "1920px", height: "1080px", transformOrigin: "1130px 470px", transform: "scale(1.3)" });
    const { ui } = PI.scene(wrap, "pc");
    ui.openNow();
    S.tag(0.1, "Shown ×1.3 so the details read", 0.9);
    S.cursor.show(0.2, 1240, 860);
    pointInvite(S, ui, 0.9, "Dar", 500);
    S.caption(0.9, "M3 · Hover INVITE", "grows 6 % · the label lifts 2 px · the sheen crosses once", 1.2);
    S.cursor.click(1.6); ui.invite(1.6, id("Dar"));
    S.caption(1.7, "M4 · SENT", "the label flips (0.08 s out, 0.14 s Back Out in) · green · the 60 s line drains", 1.4);
    leave(ui, 2.9, "Dar");
    ui.answer(3.3, id("Dar"), "decline");
    S.caption(3.3, "E5 · Declined", "DECLINED in red with a short shake (±5 px, 0.24 s) · after 1.4 s it is INVITE again", 1.8);
    pointInvite(S, ui, 5.0, "Hazu", 600);
    S.cursor.click(5.6); ui.invite(5.6, id("Hazu")); leave(ui, 6.4, "Hazu");
    ui.answer(7.2, id("Hazu"), "timeout");
    S.caption(6.6, "No answer (60 s later)", "the line ran out: NO ANSWER in grey for 1.4 s, then INVITE again · the invite also leaves your friend's screen", 2.0);
    pointInvite(S, ui, 8.9, "Toff", 600);
    S.cursor.click(9.5); ui.invite(9.5, id("Toff")); leave(ui, 10.3, "Toff");
    ui.answer(10.6, id("Toff"), "accept");
    S.caption(10.6, "E6 · Accepted", "JOINED! · the face flies into your party · the grid closes the gap", 1.9);
    S.cursor.move(12.6, ui.cardAt(id("Kelpie")), 600);
    S.caption(12.7, "Friends elsewhere (FRIENDS tab)", "IN A MATCH: no INVITE (your hide-until-usable rule) · ON ROBLOX: INVITE sends Roblox's game invite instead", 2.4);
    ui.scrollTo(12.2, 1, 260);
    S.cursor.hide(15.3);
  });

  // ---------- 3. your party: options, remove, fill up (INVITEs hide at 4 / 4), MAKE LEADER ----------
  K.demo("party", 17, (S) => {
    set(); blur();
    const { ui } = PI.scene(S.stage, "pc", { party: [{ ...PI.ME }, { ...P("Potato") }] });
    ui.fillSlotNow(0, id("Potato")); ui.openNow();
    S.cursor.show(0.2, 760, 900);
    S.hover(0.9, ui.slotAt(-1), () => ui.hoverSlot(K.t, -1, true), 500); ui.hoverSlot(1.6, -1, false);
    S.caption(0.9, "M9 · Your party", "your card and your members' cards wear the same white outline on hover", 1.4);
    S.tap(2.3, ui.slotAt(0), () => { ui.pressSlot(K.t, 0); ui.options(K.t + 0.06, 0, true); }, 600);
    S.caption(2.35, "M11 · Member options (leader only)", "MAKE LEADER and REMOVE slide out beside the slot (0.20 s Cubic Out, 40 ms apart)", 1.8);
    S.hover(3.55, ui.optAt("remove"), () => ui.hoverOpt(K.t, "remove", true), 450);
    S.cursor.click(4.05); ui.removeMember(4.05, 0);
    S.caption(4.1, "REMOVE", "the slot empties (0.18 s) and Potato is back in the list", 1.4);
    // three friends join → 4 / 4: every INVITE hides
    [["Dar", 5.4], ["Hazu", 6.9], ["Toff", 8.4]].forEach(([nm, t]) => { pointInvite(S, ui, t, nm, 550); S.cursor.click(t + 0.45); ui.invite(t + 0.45, id(nm)); leave(ui, t + 0.9, nm); ui.answer(t + 1.15, id(nm), "accept"); });
    S.caption(5.4, "Filling up", "each join flies into the next free slot", 2.0);
    S.caption(9.9, "E7 · Full party (4 / 4)", "every INVITE pops away (0.16 s, 15 ms apart) · they come back when a slot frees", 1.9);
    S.tap(12.2, ui.slotAt(0), () => { ui.pressSlot(K.t, 0); ui.options(K.t + 0.06, 0, true); }, 600);
    S.hover(13.3, ui.optAt("lead"), () => ui.hoverOpt(K.t, "lead", true), 400);
    S.cursor.click(13.75); ui.makeLeader(13.75, 0);
    S.caption(13.8, "MAKE LEADER", "the crown hops to Dar (0.30 s arc) · leaders start matches; you keep LEAVE PARTY on your card", 2.2);
    S.cursor.hide(16.4);
  });

  // ---------- 4. console (TV): pad focus, LB / RB, Y search, A invite, ◀ to the party, B ----------
  K.demo("console", 17, (S) => {
    set({ glyphs: true }); blur();
    const { L, ui } = PI.scene(S.stage, "tv");
    S.tag(0.1, "Console / TV · board ×0.92 in the title-safe area", 16);
    S.caption(0.3, "From the lobby", "D-pad to your party's +, then A", 1.3);
    S.key(1.2, ["A"], "Party", true); plusPress(L, 1.2);
    ui.openWipe(1.3, { focus: { card: id("Dar") } });
    S.caption(2.2, "M12 · Pad focus: the first card", "the focused card wears its hover look · an A glyph pops on its INVITE (0.18 s Back Out) · no extra ring", 2.2);
    const path = [[3.4, "▶", "Potato"], [4.1, "▶", "Hazu"], [4.8, "▼", "Kali"]];
    path.forEach(([t, k, nm]) => { S.key(t, [k], "", true, 0.5); ui.focus(t, { card: id(nm) }); });
    S.key(5.6, ["A"], "Invite", true); ui.invite(5.6, id("Kali"));
    S.caption(5.6, "A · INVITE", "the same press and SENT flip as a click", 1.4);
    S.key(7.2, ["RB"], "Next tab", true); ui.tabTo(7.2, 0); ui.focus(7.5, { card: id("Dar") });
    S.caption(7.2, "LB / RB · tabs", "the white plate slides · focus goes back to the first card", 1.6);
    S.key(9.0, ["Y"], "Search", true); ui.focus(9.0, { search: 1 }); ui.searchFocus(9.1);
    S.caption(9.0, "Y · SEARCH", "Roblox's on-screen keyboard opens for the text box", 1.4);
    ui.type(9.7, "to", 160); K.at(10.6, () => {}); S.key(10.7, ["B"], "Done", true); ui.searchBlur(10.7); ui.focus(10.75, { card: id("Potato") });
    S.key(11.6, ["◀"], "", true, 0.5); ui.focus(11.6, { slot: -1 });
    S.caption(11.6, "◀ from the first column", "focus jumps to your party column (your card, then the slots)", 1.6);
    S.key(12.4, ["▼"], "", true, 0.5); ui.focus(12.4, { slot: 0 });
    S.key(14.0, ["B"], "Close", true); ui.close(14.0, "key");
    S.caption(14.0, "B · close", "glyphs: LB / RB on the tabs, Y on SEARCH, B on the X", 1.8);
  });

  // ---------- 5. phone (touch layout inside a phone frame) ----------
  K.demo("phone", 15, (S) => {
    set(); blur();
    const { L, ui, dev } = PI.scene(S.stage, "phone", { label: "Phone · 844 × 390 pt" });
    S.cursor.touch(true);
    S.cursor.show(0.2, 1300, 700);
    S.tap(1.2, PU.at(L.party.plus), () => plusPress(L, K.t), 600);
    ui.openWipe(1.25);
    S.caption(1.8, "Phone: the touch layout", "your party column on the left · two bigger columns of cards (≥ 11 pt usernames) · SEARCH, the tabs and the X across the top · tap targets ≥ 44 pt", 2.6);
    S.tap(4.4, ui.inviteAt(id("Potato")), () => { ui.hoverInvite(K.t, id("Potato"), true); ui.invite(K.t, id("Potato")); }, 600); ui.hoverInvite(4.9, id("Potato"), false);
    S.caption(4.45, "Tap INVITE", "press on touch-down · the whole bottom-right of the card is the button's hit area", 1.6);
    // swipe up = scroll (a drag that follows the finger, then settles on a row)
    S.cursor.move(6.2, () => { const c = K.centre(ui.cards[id("Kali")].plate.e); return [c[0], c[1]]; }, 400);
    S.cursor.down(6.7); S.cursor.move(6.75, () => { const p = S.cursor.pos(); return [p[0], p[1] - 260]; }, 420); S.cursor.up(7.2);
    ui.scrollTo(6.75, 1, 420, "outCubic");
    S.caption(6.7, "Swipe to scroll", "the list follows your finger and settles on a row (0.18 s)", 1.6);
    S.tap(8.7, ui.tabAt(0), () => ui.tabTo(K.t, 0), 600);
    S.caption(8.75, "Tap ALL", "the same plate slide and list swap", 1.4);
    S.tap(10.6, ui.searchAt, () => ui.searchFocus(K.t), 600); ui.type(11.0, "ka", 160);
    S.caption(10.6, "Tap SEARCH", "the phone keyboard opens · the grid filters", 1.6);
    ui.searchBlur(12.0);
    S.tap(12.8, ui.closeAt, () => { ui.hoverClose(K.t, true); ui.close(K.t + 0.05, "x"); }, 600);
    S.caption(12.85, "Tap the X", "the same close", 1.4);
    S.cursor.hide(14.4);
  });

  // ---------- 6. scaling: PC 16:9, ultrawide 21:9, TV, tablet 4:3, phone ----------
  K.demo("scaling", 13, (S) => {
    set(); blur();
    const kinds = [["pc", "PC 16:9 · the board at 100 %, centred"], ["ultrawide", "Ultrawide 21:9 · the board centred, the lobby and squares fill the sides"],
      ["tv", "Console / TV · the board ×0.92 inside the title-safe area"], ["tablet", "Tablet 4:3 · touch layout: party column + two columns of cards"], ["phone", "Phone 19.5:9 · touch layout, ≥ 44 pt targets"]];
    kinds.forEach(([k, label], i) => {
      const box = K.h("div", "pu-abs", S.stage); Object.assign(box.style, { width: "1920px", height: "1080px" });
      const sc = PI.scene(box, k, { label: k === "pc" || k === "tv" ? null : label, party: [{ ...PI.ME }, { ...P("Potato") }] });
      sc.ui.fillSlotNow(0, id("Potato")); sc.ui.openNow();
      if (k === "tv") { const safe = K.h("div", "pu-abs", box); Object.assign(safe.style, { left: "96px", top: "54px", width: "1728px", height: "972px", border: "3px dashed rgba(255,255,255,.55)", zIndex: 80 }); }
      box.style.display = i === 0 ? "" : "none";
      K.at(i * 2.6, () => { box.style.display = ""; }); K.at((i + 1) * 2.6, () => { if (i < kinds.length - 1) box.style.display = "none"; });
      S.caption(i * 2.6 + 0.15, label.split(" · ")[0], label.split(" · ").slice(1).join(" · "), 2.3);
    });
  });

  // ---------- stills ----------
  // your frame as drawn (ALL selected, no crown, the frame's background): the Figma check
  K.demo("still_figma", 2, (S) => {
    set({ world: "figma", firstTab: "all", crown: false });
    const ui = PI.build(S.stage, { kind: "pc" });
    ui.openNow();
  });
  // ★ picks applied (11-17): your frame with the D20 World layer and the D5 / D7 status words (the Figma check after the picks)
  K.demo("still_figma_picks", 2, (S) => {
    set({ world: "figmaPicks", firstTab: "all", crown: false }); PI.COPY = { region: "United States", version: "Version 1345" };
    const ui = PI.build(S.stage, { kind: "pc" }); ui.openNow();
  });
  K.demo("still_open", 2, (S) => { set(); blur(); const { ui } = PI.scene(S.stage, "pc"); ui.openNow(); });
})();
