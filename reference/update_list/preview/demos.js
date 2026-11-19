// Demos for PLAN.md -> videos/*.mp4 and page/stills. Each demo builds its scene fresh and schedules every motion with K.at, so frame N
// is a pure function of time. Captions name the motion (PLAN.md §5 / §6).
(() => {
  // ---------- 1. PC tour: the top bar → Update List → wipe → page 1 → hover → › → wheel → wrap → a card's detail → ✕ → Backspace ----------
  K.demo("tour", 17.4, (S) => {
    const sc = UL.scene(S.stage, "pc", { lastSeen: 4 }), { tb, ui, L } = sc;
    S.cursor.show(0.2, 1250, 560);
    S.caption(0.3, "Today's lobby: your top bar's gear (live)", "hover shows its name pill; a click opens the whole bar", 1.9);
    S.hover(1.0, tb.pt("settings"), () => tb.hover(1.0, "settings"), 600);
    S.tap(1.45, tb.pt("settings"), () => { tb.press(1.45, "settings"); tb.open(1.47); tb.hover(1.5, "close"); }); // the X is now under the pointer: "See less" (live)
    S.hover(2.25, tb.pt("updates"), () => tb.hover(2.25, "updates"), 450);
    S.caption(2.3, "D1 · Your News button becomes Update List", "the same slot, icon and look; its name pill reads “Update List” instead of “Soon!”", 1.6);
    S.tap(3.0, tb.pt("updates"), () => tb.press(3.0, "updates"));
    const w = ui.openWipe(3.06);
    K.at(w.coverAt, () => { tb.prog.set(0); tb.hover(K.t, null); });
    S.caption(3.3, "M1 · Your SPAWN wipe (menu speed), then it drops in", "title, then the cards 50 ms apart (Y −14 → 0, 0.18 s Cubic Out); each picture pops out of its card (0.22 s Back Out); pager + ✕ at +0.30", 2.1);
    S.hover(4.7, ui.cardPt(1, 0.5, 0.42), () => ui.hoverCard(4.7, 1), 650);
    S.caption(4.75, "M6 · Hover a card", "it grows 4 %, its picture lifts 8 px (0.10 s); new updates shine once (D16)", 1.4);
    S.hover(5.4, ui.cardPt(2, 0.5, 0.42), () => ui.hoverCard(5.4, 2), 380);
    S.hover(6.15, ui.boxPt(ui.next), () => { ui.hoverCard(6.15, 0, false); ui.hoverBox(6.15, ui.next); }, 500);
    S.tap(6.6, ui.boxPt(ui.next), () => ui.turn(6.6, 1, "click"), 200);
    S.caption(6.65, "M3 · Turn a page", "the strip slides 0.30 s Cubic Out; cards fade at the edges; “1/3” rolls to “2/3”; a white splat on the box you clicked", 1.6);
    S.hover(7.6, [960, 560], () => ui.hoverBox(7.4, ui.next, false), 500);
    S.key(7.9, ["Wheel ▼"], "next page", false, 0.8);
    ui.wheel(7.9, 1);
    S.caption(7.95, "M4 · The mouse wheel turns one page per notch", "page 3 has two cards: a short page is centred (D9)", 1.6);
    S.hover(9.25, ui.boxPt(ui.next), () => ui.hoverBox(9.25, ui.next), 450);
    S.tap(9.6, ui.boxPt(ui.next), () => ui.turn(9.6, 1, "click"), 150);
    S.caption(9.65, "D11 · Past the last page it wraps to page 1", "", 1.2);
    S.hover(10.7, ui.cardPt(1, 0.5, 0.42), () => { ui.hoverBox(10.5, ui.next, false); ui.hoverCard(10.7, 1); }, 550);
    S.tap(11.1, ui.cardPt(1, 0.5, 0.42), () => ui.detail(11.1, 1), 150);
    S.caption(11.15, "M7 · Click a card: it grows into the whole update (D8)", "0.24 s Cubic Out from the card; the panel opens to the full description + its date; the others dim to 30 %", 2.2);
    S.hover(13.3, ui.boxPt(ui.closeBox), () => ui.hoverBox(13.3, ui.closeBox), 600);
    S.tap(13.6, ui.boxPt(ui.closeBox), () => { ui.pressBox(13.6, ui.closeBox); ui.detailClose(13.62); }, 150);
    S.caption(13.65, "✕ (or a click outside, Backspace, B) closes the card first", "back into its slot, 0.18 s Cubic In", 1.4);
    S.hover(14.6, [1300, 860], () => ui.hoverBox(14.4, ui.closeBox, false), 500);
    S.key(15.0, ["Backspace"], "Back", false, 0.9);
    ui.close(15.0);
    S.caption(15.05, "M8 · Close: the cards fold up, the lobby comes back", "no wipe on the way out (your 10-13 rule)", 1.8);
    S.cursor.hide(16.8);
  });

  // ---------- 2. the pager in detail ----------
  K.demo("pages", 14.6, (S) => {
    const sc = UL.scene(S.stage, "pc", { lastSeen: 9 }), { ui } = sc;
    ui.openNow();
    S.cursor.show(0.2, 1200, 760);
    S.caption(0.3, "Your pager at rest: 35 %, as you drew it (D6)", "hover lights a box to full and grows it 6 % (0.10 s)", 1.7);
    S.hover(1.1, ui.boxPt(ui.prev), () => ui.hoverBox(1.1, ui.prev), 550);
    S.hover(1.7, ui.boxPt(ui.next), () => { ui.hoverBox(1.6, ui.prev, false); ui.hoverBox(1.7, ui.next); }, 450);
    S.tap(2.1, ui.boxPt(ui.next), () => ui.turn(2.1, 1, "click"), 100);
    S.tap(2.9, ui.boxPt(ui.next), () => ui.turn(2.9, 1, "click"), 100);
    S.caption(2.95, "Page 3: two cards, centred", "", 1.0);
    S.tap(3.9, ui.boxPt(ui.next), () => ui.turn(3.9, 1, "click"), 100);
    S.caption(3.95, "D11 · › on the last page wraps to page 1", "", 1.1);
    S.hover(4.7, ui.boxPt(ui.prev), () => { ui.hoverBox(4.6, ui.next, false); ui.hoverBox(4.7, ui.prev); }, 450);
    S.tap(5.1, ui.boxPt(ui.prev), () => ui.turn(5.1, -1, "click"), 100);
    S.caption(5.15, "‹ on page 1 goes to the last page", "the count rolls down for back, up for next", 1.2);
    S.hover(6.1, [960, 820], () => ui.hoverBox(6.0, ui.prev, false), 450);
    S.key(6.4, ["E"], "next page", false, 0.7); ui.turn(6.4, 1, "key");
    S.key(7.2, ["Q"], "previous page", false, 0.7); ui.turn(7.2, -1, "key");
    S.caption(6.45, "Q / E (and LB / RB) turn pages", "they already reach the open screen (InputRouting → CycleTab); the arrow they stand for lights for 0.22 s", 1.5);
    S.key(8.2, ["Wheel ▼"], "×3 quickly", false, 0.8);
    [8.2, 8.26, 8.32].forEach((t) => ui.wheel(t, 1));
    ui.wheel(8.55, 1);
    S.caption(8.25, "M4 · The wheel: at most one page per 0.18 s", "a fast flick of a trackpad can't skip three pages", 1.7);
    S.hover(9.8, ui.boxPt(ui.next), () => ui.hoverBox(9.8, ui.next), 500);
    S.tap(10.2, ui.boxPt(ui.next), () => ui.turn(10.2, 1, "click"), 100);
    S.tap(10.34, ui.boxPt(ui.next), () => ui.turn(10.34, 1, "click"), 60);
    S.caption(10.25, "Clicked again mid-slide: it carries on from where the strip is", "no queue, no jump", 1.5);
    // a one-page list: "1/1" alone; then an update arrives and the arrows pop in
    const cut = K.h("div", "ul-black", S.stage); K.box(cut, 0, 0, 1920, 1080); cut.style.opacity = 0; cut.style.zIndex = 90;
    const cv = K.val(0); K.onRender(() => { cut.style.opacity = cv.v.toFixed(3); });
    K.at(11.6, () => cv.to(1, 150, "linear"));
    K.at(11.8, () => { ui.setLog(UL.LOG.slice(6)); ui.pos.set(0); ui.openNow(); });
    K.at(11.85, () => cv.to(0, 150, "linear"));
    S.caption(11.9, "D9 · One page: “1/1” alone, no arrows", "the arrows only show once there is a page 2", 1.3);
    K.at(13.2, () => ui.setLog([...UL.LOG.slice(6), UL.NEW], true));
    S.caption(13.25, "M10 · A 5th card makes page 2: the count rolls, the arrows pop in", "0.28 s Back Out, 40 ms apart (live only with D12's admin-page option; a published update shows on the next join)", 1.3);
  });

  // ---------- 3. a new update: one block in UpdateLog → publish → the next join opens it by itself ----------
  const CODE_TOP = `<span class="cm">-- ReplicatedStorage.Shared.Config.UpdateLog   (ModuleScript)</span>
<span class="cm">-- One block per news card. Newest Update shows first; Update is the</span>
<span class="cm">-- number on the card's white panel. Image = a 700 x 672 picture.</span>
<span class="kw">return</span> {
    <span class="cm">-- … Update 3 and 4 …</span>
    { <span class="pr">Update</span> = <span class="nu">5</span>, <span class="pr">Name</span> = <span class="st">"SNIPER REBUILT"</span>,
      <span class="pr">Description</span> = <span class="st">"A brand new model, a longer laser and …"</span>,
      <span class="pr">Image</span> = <span class="st">"rbxassetid://…"</span>, <span class="pr">Date</span> = <span class="st">"2026-11-10"</span> },
    { <span class="pr">Update</span> = <span class="nu">5</span>, <span class="pr">Name</span> = <span class="st">"THIRD PERSON"</span>,
      <span class="pr">Description</span> = <span class="st">"Pick 1st or 3rd person in Settings, …"</span>,
      <span class="pr">Image</span> = <span class="st">"rbxassetid://…"</span>, <span class="pr">Date</span> = <span class="st">"2026-11-10"</span> },
`;
  const NEW_PLAIN = `    { Update = 6, Name = "TIDE POOL SKIN",
      Description = "A new skin for the Ink AK, only in the Koi Crate this week. Will you be the first to pull it?",
      Image = "rbxassetid://(your upload)", Date = "2026-11-11" },
`;
  const NEW_HTML = `<span class="new">    { <span class="pr">Update</span> = <span class="nu">6</span>, <span class="pr">Name</span> = <span class="st">"TIDE POOL SKIN"</span>,</span>
<span class="new">      <span class="pr">Description</span> = <span class="st">"A new skin for the Ink AK, only in the Koi Crate this week. Will you be the first to pull it?"</span>,</span>
<span class="new">      <span class="pr">Image</span> = <span class="st">"rbxassetid://(your upload)"</span>, <span class="pr">Date</span> = <span class="st">"2026-11-11"</span> },</span>
`;
  K.demo("new_update", 17.6, (S) => {
    // part 2 (built first, underneath): the lobby with UPDATE 6 in the log; LastSeenUpdate = 5 on this player
    const sc = UL.scene(S.stage, "pc", { log: [...UL.LOG, UL.NEW], lastSeen: 5 }), { ui } = sc;
    // part 1: the code
    const bg = K.h("div", "ul-black", S.stage); K.box(bg, 0, 0, 1920, 1080); bg.style.background = "radial-gradient(circle at 40% 30%, #2a2d36, #121318)"; bg.style.zIndex = 80;
    const ed = K.h("div", "ul-code", bg); K.box(ed, 80, 70, 1760, 780);
    ed.innerHTML = `<div class="ul-code-bar"><i style="background:#ff5f57"></i><i style="background:#febc2e"></i><i style="background:#28c840"></i><span style="margin-left:12px">UpdateLog · ReplicatedStorage.Shared.Config</span></div><pre></pre>`;
    const pre = ed.querySelector("pre");
    const typed = K.val(0), N = NEW_PLAIN.length; let done = false;
    K.onRender((t) => {
      if (done) return;
      const n = Math.round(typed.v); const caret = Math.floor(t * 2.5) % 2 === 0 ? '<span class="caret"></span>' : "";
      const esc = NEW_PLAIN.slice(0, n).replace(/&/g, "&amp;").replace(/</g, "&lt;");
      pre.innerHTML = CODE_TOP + esc + caret + (n >= N ? "" : "\n") + "}";
    });
    K.at(1.0, () => typed.to(N, 3200, "linear"));
    K.at(4.35, () => { done = true; pre.innerHTML = CODE_TOP + NEW_HTML + "}"; });
    S.caption(0.3, "Your item 2: adding an update = one block in UpdateLog", "Name, Description, Image (uploaded picture) and the Update number; nothing else to edit", 4.0);
    const badge = K.h("div", "ul-badge", bg); K.box(badge, 80, 880); badge.textContent = "File → Publish to Roblox"; badge.style.opacity = 0;
    const bv = K.val(0); K.onRender(() => { badge.style.opacity = bv.v.toFixed(3); badge.style.transform = `translateY(${((1 - bv.v) * 12).toFixed(1)}px)`; });
    K.at(4.6, () => bv.to(1, 200, "outCubic"));
    S.caption(4.65, "Publish: every new server has it", "the screen builds its cards and pages from the list; the newest update goes first", 1.8);
    const bga = K.val(1); K.onRender(() => { bg.style.opacity = bga.v.toFixed(3); bg.style.display = bga.v < 0.003 ? "none" : ""; });
    // fade through black to "a player joins"
    const blk = K.h("div", "ul-black", S.stage); K.box(blk, 0, 0, 1920, 1080); blk.style.zIndex = 85; blk.style.opacity = 0;
    const bk = K.val(0); K.onRender(() => { blk.style.opacity = bk.v.toFixed(3); blk.style.display = bk.v < 0.003 ? "none" : ""; });
    K.at(6.4, () => bk.to(1, 250, "linear"));
    K.at(6.7, () => bga.set(0));
    K.at(7.0, () => bk.to(0, 350, "linear"));
    S.caption(7.0, "M14 · A player joins after the loading screen", "LastSeenUpdate (5) < the newest Update (6), so it opens by itself, once: no wipe, the dark fades in 0.20 s", 2.3);
    ui.openJoin(7.6);
    // item 5: the update number on the white panel's right
    const hl = K.h("div", "", S.stage); hl.style.cssText = "position:absolute;border:4px solid #ffd21f;border-radius:10px;box-shadow:0 0 18px rgba(255,210,31,.7);opacity:0;z-index:70;pointer-events:none";
    const hv = K.val(0); K.onRender(() => { hl.style.opacity = hv.v.toFixed(3); });
    K.at(9.6, () => { const c = ui.cardAt(0); const r = c.tag.getBoundingClientRect(), s = K.stage.getBoundingClientRect(), kx = s.width / K.W; K.box(hl, (r.left - s.left) / kx - 10, (r.top - s.top) / kx - 10, r.width / kx + 20, r.height / kx + 20); hv.to(1, 150, "outQuad"); });
    K.at(11.4, () => hv.to(0, 200, "linear"));
    S.caption(9.6, "Your item 5: UPDATE 6 on the right of the white panel", "it comes from the block's Update number; new cards shine once (D16)", 1.9);
    S.cursor.show(11.2, 1250, 860);
    S.hover(11.9, ui.boxPt(ui.next), () => ui.hoverBox(11.9, ui.next), 600);
    S.tap(12.3, ui.boxPt(ui.next), () => ui.turn(12.3, 1, "click"), 150);
    S.caption(12.35, "Everything else moved back one place", "11 cards now: still 3 pages (4 + 4 + 3)", 1.5);
    S.hover(13.6, [1300, 860], () => ui.hoverBox(13.4, ui.next, false), 450);
    S.key(14.0, ["Backspace"], "Back", false, 0.8);
    ui.close(14.0);
    S.caption(14.05, "Closing saves LastSeenUpdate = 6", "it won't open by itself again until UPDATE 7; the top bar's Update List opens it any time", 2.4);
    S.cursor.hide(16.9);
  });

  // ---------- 4. console / TV ----------
  K.demo("console", 15.2, (S) => {
    const sc = UL.scene(S.stage, "tv", { lastSeen: 4 }), { tb, ui } = sc;
    S.tag(0.1, "Gamepad");
    S.caption(0.3, "Console: the top bar from the pad (live)", "the selection walks the open bar; everything sits in the 92 % title-safe area", 1.9);
    S.key(0.9, ["▲"], "top bar", true, 0.7); tb.open(0.95); tb.hover(1.0, "settings");
    S.key(1.8, ["◀"], "", true, 0.6); tb.hover(1.8, "updates");
    S.key(2.6, ["A"], "Update List", true, 0.8); tb.press(2.6, "updates");
    const w = ui.openWipe(2.66, { focus: true });
    K.at(w.coverAt, () => { tb.prog.set(0); tb.hover(K.t, null); });
    S.caption(2.9, "M9 · The ring starts on the newest card", "white 4 px + green glow; it glides 0.12 s (0.30 s when it rides a page turn); A on the focused card", 2.0);
    S.key(4.6, ["▶"], "", true, 0.5); ui.padMove(4.6, 1);
    S.key(5.2, ["▶"], "", true, 0.5); ui.padMove(5.2, 1);
    S.key(5.8, ["▶"], "", true, 0.5); ui.padMove(5.8, 1);
    S.key(6.5, ["▶"], "past the last card", true, 0.8); ui.padMove(6.5, 1);
    S.caption(6.55, "D13 · ▶ past the last card turns the page", "the ring rides the strip to page 2's first card", 1.5);
    S.key(7.8, ["RB"], "next page", true, 0.7); ui.turn(7.8, 1, "pad");
    S.key(8.6, ["LB"], "previous page", true, 0.7); ui.turn(8.6, -1, "pad");
    S.caption(7.85, "LB / RB turn pages", "the glyphs sit beside ‹ ›", 1.5);
    S.key(9.6, ["A"], "open", true, 0.7); K.at(9.6, () => ui.detail(K.t, ui.focused));
    S.caption(9.65, "A opens the card", "B closes the card first, then the screen", 1.8);
    S.key(11.6, ["B"], "back", true, 0.7); ui.detailClose(11.6);
    S.key(12.7, ["B"], "back", true, 0.7); ui.close(12.7);
  });

  // ---------- 5. phone ----------
  K.demo("phone", 15.6, (S) => {
    const sc = UL.scene(S.stage, "phone", { label: "Phone 19.5:9 (touch)", lastSeen: 4 }), { tb, ui, dev } = sc;
    S.cursor.touch(true); S.cursor.show(0.15, 1500, 700);
    S.caption(0.3, "Phone: tap the gear, then Update List", "the bar's touch sizes are live (44 pt); its name pill shows for 1.4 s after a tap", 2.0);
    S.tap(0.9, tb.pt("settings"), () => { tb.press(0.9, "settings"); tb.open(0.92); tb.hover(0.92, "settings"); }, 550);
    S.tap(1.9, tb.pt("updates"), () => { tb.press(1.9, "updates"); tb.hover(1.9, "updates"); }, 450);
    const w = ui.openWipe(2.0);
    K.at(w.coverAt, () => { tb.prog.set(0); tb.hover(K.t, null); });
    S.caption(2.4, "D10 · 3 cards a page, names only (≥ 14 pt)", "the description waits in the card's detail; pager boxes 44 pt", 1.9);
    // swipe 1: the strip follows the finger, flick -> page 2
    const z = dev.zoom;
    const swipe = (t, fromJ, dxCanvas, ms, flick) => {
      S.cursor.move(t - 0.45, ui.cardPt(fromJ, 0.5, 0.4), 400);
      S.cursor.down(t);
      K.at(t, () => { const [x, y] = S.cursor.pos(); S.cursor.move(K.t, [x - dxCanvas * z, y], ms); });
      ui.dragTo(t, dxCanvas, ms);
      S.cursor.up(t + ms / 1000); ui.release(t + ms / 1000, flick);
    };
    swipe(4.5, 2, 330, 300, true);
    S.caption(4.5, "M5 · Swipe: the page follows your finger", "let go past 18 % of a page (or flick) and it turns, 0.26 s; less and it settles back, 0.22 s", 2.0);
    swipe(6.3, 1, 90, 260, false);
    swipe(7.6, 2, 330, 300, true);
    S.tap(9.0, ui.cardPt(0, 0.5, 0.45), () => ui.detail(9.0, 0), 450);
    S.caption(9.05, "Tap a card: the whole update, sideways on phones", "picture left, the panel to its right; the description at 22 px (≈ 17 pt)", 2.2);
    S.tap(11.6, ui.boxPt(ui.closeBox), () => { ui.pressBox(11.6, ui.closeBox); ui.detailClose(11.62); }, 500);
    S.tap(12.8, ui.boxPt(ui.closeBox), () => { ui.pressBox(12.8, ui.closeBox); ui.close(12.85); }, 400);
    S.caption(12.85, "✕ closes the card, then the screen", "", 1.4);
    S.cursor.hide(14.8);
  });

  // ---------- 6. scaling ----------
  K.demo("scaling", 12.6, (S) => {
    const kinds = [["pc", "PC 16:9 (1920 × 1080): your board at 100 %"], ["ultrawide", "Ultrawide 21:9: the board centred, the dark fills the sides"], ["tablet", "Tablet 4:3 (touch): 3 cards a page, descriptions ≈ 14 pt"], ["phone", "Phone 19.5:9 (touch): 3 cards a page, names only, 44 pt buttons"], ["tv", "Console / TV: × 0.92 title-safe, the ring, LB / RB / B glyphs"]];
    const slot = 2.4;
    kinds.forEach(([kind, label], i) => {
      const box = K.h("div", "ul-abs", S.stage); K.box(box, 0, 0, 1920, 1080); box.style.opacity = i === 0 ? 1 : 0; box.style.zIndex = i;
      const short = { ultrawide: "Ultrawide 21:9", tablet: "Tablet 4:3 (touch)", phone: "Phone 19.5:9 (touch)" }[kind] || null;
      const sc = UL.scene(box, kind, { label: short, lastSeen: 9 });
      sc.ui.openNow(); if (kind === "tv") sc.ui.focus(0.05, 0);
      const a = K.val(i === 0 ? 1 : 0); K.onRender(() => { box.style.opacity = a.v.toFixed(3); box.style.display = a.v < 0.003 ? "none" : ""; });
      if (i > 0) K.at(i * slot, () => a.to(1, 250, "linear"));
      if (i < kinds.length - 1) K.at((i + 1) * slot + 0.3, () => a.set(0));
      S.caption(i * slot + 0.15, label, "", slot - 0.3);
    });
  });

  // ---------- stills ----------
  const rest = (name, kind, o = {}) => K.demo(name, 1.2, (S) => {
    const sc = UL.scene(S.stage, kind, { label: o.label, log: o.log, lastSeen: o.lastSeen == null ? 99 : o.lastSeen });
    if (o.pos) sc.ui.pos.set(o.pos);
    sc.ui.openNow();
    if (o.focus != null) sc.ui.focus(0.05, o.focus);
    if (o.after) o.after(sc, S);
  });
  rest("still_pc", "pc");
  rest("still_page3", "pc", { pos: 2 });
  rest("still_tv", "tv", { focus: 1 });
  rest("still_tablet", "tablet", { label: "Tablet 4:3 (touch)" });
  rest("still_phone", "phone", { label: "Phone 19.5:9 (touch)" });
  rest("still_ultra", "ultrawide", { label: "Ultrawide 21:9" });
  rest("still_hover", "pc", { after: (sc) => { sc.ui.hoverCard(0.05, 1); sc.ui.hoverBox(0.05, sc.ui.next); } });
  K.demo("still_new", 1.2, (S) => { // the new card mid-shine
    const sc = UL.scene(S.stage, "pc", { log: [...UL.LOG, UL.NEW], lastSeen: 5 }); sc.ui.openNow(); K.at(0.75, () => { sc.ui.cardAt(0).shineAt = 0.75; });
  });
  K.demo("still_figma", 1.2, (S) => {
    const L = PU.lobby(S.stage, { kind: "pc", W: 1920, H: 1080 });
    const ui = UL.build(S.stage, { kind: "pc", W: 1920, H: 1080, L, log: UL.FIGMA.map((e) => ({ ...e })) });
    ui.openNow();
  });
  K.demo("still_detail", 1.4, (S) => { const sc = UL.scene(S.stage, "pc"); sc.ui.openNow(); sc.ui.detail(0.1, 1); });
  K.demo("still_detail_phone", 1.4, (S) => { const sc = UL.scene(S.stage, "phone", { label: "Phone 19.5:9 (touch)" }); sc.ui.openNow(); sc.ui.detail(0.1, 1); });
  K.demo("still_topbar", 1.2, (S) => { const sc = UL.scene(S.stage, "pc"); sc.tb.open(0.05); sc.tb.hover(0.3, "updates"); });
})();
