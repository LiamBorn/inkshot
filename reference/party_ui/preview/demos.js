// Demos for PLAN.md -> videos/*.mp4 (each builds its scene fresh and schedules every motion with K.at, so frame N is a pure
// function of time). Captions name the motion (PLAN.md §5 / §6).
(() => {
  const { N } = PU;
  const P = (id) => ({ ...PU.person(id) });
  const at = PU.at;
  // a focus ring on the stage around any element (the lobby's pad focus), measured when it fires
  const stageRing = (S) => {
    const r = N(S.stage, 0, 0, 10, 10, { a: 0 }); r.e.className = "pu-abs pu-ring"; r.e.style.zIndex = 60;
    const x = K.val(0), y = K.val(0), w = K.val(10), h = K.val(10);
    K.onRender(() => { Object.assign(r.e.style, { left: x.v - 7 + "px", top: y.v - 7 + "px", width: w.v + 14 + "px", height: h.v + 14 + "px" }); });
    const rect = (el) => { const s = K.stage.getBoundingClientRect(), b = (el.e || el).getBoundingClientRect(), k = s.width / K.W; return [(b.left - s.left) / k, (b.top - s.top) / k, b.width / k, b.height / k]; };
    return {
      to: (t, el, first) => K.at(t, () => { const [a, b, c, d] = rect(el); if (first) { x.set(a); y.set(b); w.set(c); h.set(d); r.a.to(1, 120, "linear"); } else { x.to(a, 120, "outQuad"); y.to(b, 120, "outQuad"); w.to(c, 120, "outQuad"); h.to(d, 120, "outQuad"); } }),
      off: (t) => K.at(t, () => r.a.to(0, 100, "linear")),
    };
  };
  // the lobby's "+" press, then the OpenWipe and the screen's entrance; returns the reveal time
  const openFromPlus = (S, L, ui, t, parent = S.stage, W = 1920, H = 1080) => {
    K.at(t, () => { L.party.plus.s.to(0.92, 60, "outQuad"); L.party.plus.s.to(1, 140, "outBack", 60); });
    const rev = PU.FX.wipe ? PU.wipe(parent, t + 0.05, W, H) : t + 0.05;
    L.dim(rev - 0.1, true, 100);
    ui.open(rev);
    return rev;
  };

  // ---------- 1. Tour (PC): open from +, invite a friend, they accept, tabs, scroll, search, BACK ----------
  K.demo("tour", 22, (S) => {
    const L = PU.lobby(S.stage, { kind: "pc" });
    const ui = PU.build(S.stage, { kind: "pc", tab: "friends" });
    S.caption(0.2, "The lobby today", "your party squares sit next to PLAY: your headshot and +", 1.5);
    S.cursor.show(0.4, 1350, 640);
    S.hover(1.2, at(L.party.plus), null, 650);
    K.at(1.2, () => L.party.plus.s.to(1.08, 120, "outQuad"));
    S.cursor.click(1.45);
    const rev = openFromPlus(S, L, ui, 1.45);
    S.caption(rev + 0.05, "M1 · Open", "the OpenWipe (Speed 3, Hold 0.1), then the columns slide in and the cards cascade row by row: ≈ 0.5 s", 2.3);
    // hover two cards (M4), invite InkDasher + SplatQueen (M5)
    S.hover(3.0, ui.cardEl("ink"), null, 520); ui.hover(3.0, "ink");
    ui.hover(3.45, "ink", false); S.hover(3.5, ui.cardEl("sq"), null, 400); ui.hover(3.5, "sq");
    ui.hover(3.95, "sq", false); S.hover(4.25, ui.tagEl("ink"), null, 420); ui.hover(4.25, "ink");
    S.cursor.click(4.45); ui.invite(4.45, "ink");
    S.caption(4.55, "M4 hover · M5 invite", "the card lifts 3 px; a click lands a green splat at the tag's LEFT end, the tag reads INVITE SENT and its line drains for 60 s", 2.8);
    ui.hover(4.9, "ink", false);
    S.hover(5.4, ui.tagEl("sp"), null, 420); ui.hover(5.4, "sp"); S.cursor.click(5.6); ui.invite(5.6, "sp"); ui.hover(6.0, "sp", false);
    // picture-in-picture: InkDasher's screen gets the notification and accepts
    const pip = N(S.stage, 1218, 552, 662, 400, { a: 0, s: 0.9, origin: "100% 100%" }); pip.e.style.zIndex = 70;
    const frame = N(pip.e, 0, 34, 662, 372.4); frame.e.style.cssText += "background:#000;border-radius:10px;box-shadow:0 0 0 4px #fff,0 12px 30px rgba(0,0,0,.6);overflow:hidden;";
    const lbl = N(pip.e, 0, 0, 662, 30); lbl.e.className = "pu-abs pu-t"; Object.assign(lbl.e.style, { fontSize: "24px", color: "#fff", textShadow: "0 2px 0 rgba(0,0,0,.7)" }); lbl.e.textContent = "InkDasher's screen";
    const inner = K.h("div", "pu-abs", frame.e); K.box(inner, 0, 0, 1920, 1080); inner.style.transformOrigin = "0 0"; inner.style.transform = `scale(${662 / 1920})`;
    const L2 = PU.lobby(inner, { kind: "pc", party: [P("ink")] });
    K.at(6.3, () => { pip.a.to(1, 140, "linear"); pip.s.to(1, 220, "outCubic"); });
    const tA = L2.toast(6.7, { from: PU.ME });
    tA.hover(7.9, "accept"); tA.press(8.35, "accept");
    L2.party.add(8.8, { ...PU.ME }); L2.party.crown(8.8, "me");
    K.at(10.1, () => { pip.a.to(0, 160, "linear"); pip.s.to(0.92, 160, "inCubic"); });
    S.caption(6.4, "Meanwhile on InkDasher's screen", "the invite arrives under the leaderboard (M15); they press ACCEPT", 2.2);
    ui.answer(8.5, "ink", "accept");
    S.caption(8.7, "M6 · Accepted", "the card leaves the grid and lands in your PARTY column (M7); the count stamps 2/4", 2.2);
    ui.answer(10.4, "sp", "decline");
    S.caption(10.5, "Declined (or no answer)", "the tag turns red DECLINED (grey NO ANSWER) for 1.4 s, then you can invite again", 2.0);
    // ALL tab (M2) + scroll (M12)
    S.tap(12.0, at(ui.tabEl(0)), null, 520); ui.tabTo(12.0, "all");
    S.caption(12.1, "M2 · Tabs", "ALL = everyone in this lobby server (friends first); the list swaps in 0.25 s", 1.9);
    S.hover(13.0, [1250, 640], null, 450);
    ui.scrollBy(13.2, 1); ui.scrollBy(13.4, 1); ui.scrollBy(13.6, 1);
    S.caption(13.3, "M12 · Scroll", "one wheel tick = one row (0.15 s Quad Out); the thumb follows", 1.6);
    ui.scrollTo(14.4, 0);
    // search (M3), invite Glimmer, clear
    S.tap(15.0, at(ui.searchEl), null, 520); const te = ui.type(15.0, "glim", 130);
    S.caption(15.2, "M3 · Search", "the list filters as you type: leavers fade 0.1 s, the rest glide 0.18 s", 2.0);
    S.hover(te + 0.55, ui.tagEl("glim"), null, 450); ui.hover(te + 0.55, "glim"); S.cursor.click(te + 0.75); ui.invite(te + 0.75, "glim"); ui.hover(te + 1.1, "glim", false);
    S.tap(te + 1.75, at(ui.clearEl), null, 450); ui.clear(te + 1.75);
    // BACK (M13) and the lobby's party row (M14)
    S.hover(19.0, at(ui.backEl), null, 600); K.at(19.0, () => ui.backEl.s.to(1.04, 120, "outQuad"));
    S.cursor.click(19.3); ui.back(19.3); L.dim(19.4, false, 150);
    S.caption(19.35, "M13 · BACK", "red splat at its left end; the screen fades out in 0.16 s (Back plays no wipe, your 10-13 rule)", 1.5);
    L.party.add(19.75, P("ink")); L.party.crown(19.75, "me");
    S.caption(20.0, "M14 · Your party in the lobby", "InkDasher's head pops into the row next to PLAY; your crown marks the leader", 1.9);
    S.cursor.hide(21.4);
  });

  // ---------- 2. Getting invited (the notification under the leaderboard) ----------
  K.demo("invite", 18, (S) => {
    const L = PU.lobby(S.stage, { kind: "pc" });
    S.caption(0.2, "Getting a party invite", "it lands under the leaderboard, built from the leaderboard's own bars", 1.5);
    const t1 = L.toast(0.8, { from: P("ink") });
    S.caption(1.8, "M15 · The invite slides in", "three bars 40 ms apart (0.26 s Cubic Out) and a small punch; the line under the name is its 60 s timer", 2.4);
    S.cursor.show(2.6, 1250, 700);
    S.hover(3.6, at(t1.accept), null, 700); t1.hover(3.6, "accept");
    S.cursor.click(4.1); t1.press(4.1, "accept");
    S.caption(4.2, "Accept", "a green splat at ACCEPT's left end; keyboard J, pad Y, or a tap", 1.9);
    L.party.add(4.7, P("ink")); L.party.crown(4.7, "ink");
    L.news(4.8, "You joined <span style='color:#49f365;margin:0 .3em'>InkDasher</span>'s party");
    S.caption(6.2, "M14 + M16", "their head joins your row with the crown; a one-bar news line confirms it (3 s)", 2.0);
    const t2 = L.toast(8.6, { from: P("turf") });
    S.hover(9.9, at(t2.decline), null, 650); t2.hover(9.9, "decline");
    S.cursor.click(10.4); t2.press(10.4, "decline");
    S.caption(10.5, "Decline", "a red splat at DECLINE's left end; keyboard N (on a pad: D-pad to it, A)", 1.6);
    S.hover(12.2, at(L.play), null, 700); S.cursor.click(12.6); L.playBubble(12.6);
    S.caption(12.7, "M18 · PLAY in someone's party", "only the leader starts matches, so a member's PLAY shows this bubble", 1.6);
    const t3 = L.toast(14.4, { from: P("glim"), timeout: 3 });
    S.caption(14.6, "No answer", "when the timer runs out the invite fades away (60 s in game, 3 s here)", 2.6);
    t3.expire(17.4);
    S.cursor.hide(17.3);
  });

  // ---------- 3. The party queues together (split view: leader + member) ----------
  K.demo("party_queue", 13, (S) => {
    const bg = N(S.stage, 0, 0, 1920, 1080); bg.e.style.background = "radial-gradient(circle at 50% 30%, #262a35, #0d0e12)";
    const side = (x, label) => {
      const l = N(S.stage, x, 128, 930, 40); l.e.className = "pu-abs pu-t"; Object.assign(l.e.style, { fontSize: "30px", color: "#fff", textAlign: "center" }); l.e.innerHTML = label;
      const f = N(S.stage, x, 182, 930, 523.1); f.e.style.cssText += "overflow:hidden;border-radius:12px;box-shadow:0 0 0 4px rgba(255,255,255,.9),0 12px 30px rgba(0,0,0,.6);";
      const inner = K.h("div", "pu-abs", f.e); K.box(inner, 0, 0, 1920, 1080); inner.style.transformOrigin = "0 0"; inner.style.transform = `scale(${930 / 1920})`;
      return inner;
    };
    const A = side(20, "InkDasher · <span style='color:#ffd21f'>party leader</span>"), B = side(970, "Liam · party member");
    const ink = { ...P("ink"), leader: true }, me = { ...PU.ME }, sq = P("sq");
    const LA = PU.lobby(A, { kind: "pc", party: [ink, me, sq] }), LB = PU.lobby(B, { kind: "pc", party: [me, ink, sq] });
    LA.party.crown(0, "ink"); LB.party.crown(0, "ink");
    S.cursor.show(0.3, 700, 560);
    S.caption(0.3, "A party of three", "the leader's PLAY queues everyone; members' screens follow on their own", 2.2);
    // leader: PLAY -> Gamemodes (shown as a card here) -> Team Deathmatch
    S.hover(1.2, at(LA.play), null, 700); S.cursor.click(1.55); K.at(1.55, () => { LA.play.s.to(0.93, 60, "outQuad"); LA.play.s.to(1, 140, "outBack", 60); });
    const gm = N(A, 560, 330, 800, 300, { a: 0, s: 0.92, origin: "50% 50%" }); gm.e.style.cssText += "border-radius:18px;background:rgba(18,20,24,.96);box-shadow:0 10px 40px rgba(0,0,0,.6);";
    PU.TB(gm.e, "GAMEMODES · TEAM DEATHMATCH", 0, 30, 800, 70, 44, "#fff", { raw: true });
    PU.TB(gm.e, "party of 3 fits: up to 4 per team", 0, 100, 800, 50, 30, "rgba(255,255,255,.7)", { raw: true });
    const join = N(gm.e, 270, 180, 260, 80, { origin: "50% 50%" }); PU.shape(join.e, "back", 0, 0, 260, 80, PU.C.green); PU.TB(join.e, "JOIN", 0, 0, 260, 80, 46, "#141418", { raw: true });
    K.at(1.75, () => { gm.a.to(1, 120, "linear"); gm.s.to(1, 200, "outCubic"); });
    S.caption(2.6, "The leader picks a mode", "in the Gamemodes screen, as today (cards the party is too big for show PARTY TOO BIG)", 1.8);
    S.hover(3.4, at(join), null, 600); S.cursor.click(3.7); K.at(3.7, () => { join.s.to(0.93, 60, "outQuad"); join.s.to(1, 140, "outBack", 60); PU.inkLeft(gm.e, join.e, 270, 180, 80, PU.C.green); });
    K.at(4.0, () => { gm.a.to(0, 140, "inQuad"); gm.s.to(0.95, 140, "inQuad"); });
    const mA = LA.matchBar({ cancel: true, mode: "TDM", leader: ink, sub: "PARTY · 3 PLAYERS" }), mB = LB.matchBar({ cancel: true, mode: "TDM", leader: ink, sub: "PARTY · 3 PLAYERS" });
    mA.show(4.2); mB.show(4.2);
    S.caption(4.3, "M17 · Everyone searches together", "the Matching Bar drops on every party screen at the same moment; any member's ✖ cancels for everyone (the live rule)", 2.4);
    S.cursor.hide(5.2);
    mA.found(7.0); mB.found(7.0);
    S.caption(7.1, "Match found", "the ✖ spins out and the ✓ pops in on every screen", 1.6);
    const cover = (inner) => { const c = N(inner, 0, 0, 1920, 1080, { a: 0 }); c.e.style.background = "#0d0e12"; PU.TB(c.e, "TELEPORTING TOGETHER…", 0, 440, 1920, 120, 86, "#fff", { raw: true }); [ink, me, sq].forEach((p, i) => PU.avatar(c.e, p.av, 780 + i * 130, 590, 110, 110, { sw: 4 })); return c; };
    const cA = cover(A), cB = cover(B);
    K.at(8.6, () => { cA.a.to(1, 250, "linear"); cB.a.to(1, 250, "linear"); });
    S.caption(8.9, "One teleport for the whole party", "into the same reserved match server, on the same team (your 10-05 pick: friends on one team)", 3.2);
    const end = N(S.stage, 460, 760, 1000, 120, { a: 0 }); end.e.style.cssText += "border-radius:16px;background:rgba(0,0,0,.6);";
    PU.TB(end.e, "Team Alpha: InkDasher · Liam · SquidKid_7 · + 1 player", 0, 0, 1000, 120, 34, "#fff", { raw: true });
    K.at(10.4, () => end.a.to(1, 200, "linear"));
  });

  // ---------- 4. Managing the party (leader): remove, make leader, leave ----------
  K.demo("members", 14, (S) => {
    const L = PU.lobby(S.stage, { kind: "pc" });
    const full = [{ ...PU.ME, leader: true }, P("ink"), P("sq"), P("sp")];
    const ui = PU.build(S.stage, { kind: "pc", tab: "friends", party: full });
    L.dim(0, true, 1); K.at(0, () => { ui.rest(); ui.cards().forEach((c) => c.tg.a.set(0)); });
    S.caption(0.2, "A full party (4/4)", "the invite tags hide while the party is full (hide until usable)", 1.8);
    S.cursor.show(0.6, 900, 600);
    S.hover(2.0, ui.memberEl("sp"), null, 600); S.cursor.click(2.3); ui.options(2.3, "sp");
    S.caption(2.4, "M9 · Member options (leader only)", "click a member: MAKE LEADER and REMOVE slide out of the card (0.16 s, 30 ms apart)", 2.2);
    S.hover(3.4, ui.optEl("sp", 1), null, 500); S.cursor.click(3.7); ui.optPress(3.7, "sp", 1);
    ui.removeMember(4.0, "sp");
    S.caption(4.1, "M8 · Remove", "the card leaves to the left; the rest move up; 3/4, and the invite tags come back", 2.0);
    S.hover(5.8, ui.memberEl("sq"), null, 600); S.cursor.click(6.1); ui.options(6.1, "sq");
    S.hover(6.9, ui.optEl("sq", 0), null, 500); S.cursor.click(7.2); ui.optPress(7.2, "sq", 0);
    ui.options(7.45, "sq", false); ui.passCrown(7.5, "sq"); ui.showLeave(8.0, true);
    S.caption(7.4, "M10 · Make leader", "the crown hops to SquidKid_7; you're a member now, so LEAVE PARTY pops in (M11)", 2.4);
    S.hover(9.6, at(ui.leaveBtn), null, 600); S.cursor.click(9.9); ui.leavePress(9.9);
    ui.removeMember(10.2, "sq"); ui.removeMember(10.32, "ink"); ui.showLeave(10.3, false); ui.passCrown(10.6, "me");
    S.caption(10.3, "Leave party", "you're on your own again (1/4) and lead your own party", 2.2);
    S.cursor.hide(13.4);
  });

  // ---------- 5. Console / TV ----------
  K.demo("console", 19, (S) => {
    const L = PU.lobby(S.stage, { kind: "tv" });
    const ui = PU.build(S.stage, { kind: "tv", tab: "friends" });
    const R = stageRing(S);
    S.tag(0.1, "Gamepad · TV (90 % title-safe)");
    R.to(0.5, L.play, true);
    S.key(1.1, ["▶"], "D-pad: to the party +", true); R.to(1.1, L.party.plus);
    S.key(1.8, ["A"], "Open the party", true); R.off(1.9);
    const rev = openFromPlus(S, L, ui, 1.9);
    ui.focus(rev + 0.55, { card: "ink" }, true);
    S.caption(rev + 0.6, "Focus starts on the first card", "every tag reads Ⓐ INVITE on a pad; the ring glides 0.12 s", 2.0);
    S.key(4.3, ["▶"], "", true); ui.focus(4.3, { card: "sq" });
    S.key(4.9, ["▼"], "", true); ui.focus(4.9, { card: "il" });
    S.key(5.6, ["A"], "Invite", true); ui.invite(5.6, "il");
    S.key(7.0, ["RB"], "Next tab", true); ui.tabTo(7.0, "all"); ui.focus(7.15, { card: "ink" });
    S.caption(7.1, "LB / RB switch tabs", "the focus returns to the first card", 1.6);
    S.key(8.3, ["LB"], "", true); ui.tabTo(8.3, "friends"); ui.focus(8.45, { card: "ink" });
    S.key(9.3, ["Y"], "Search", true); ui.focus(9.3, { search: true });
    // Roblox's on-screen keyboard (drawn simply)
    const kb = N(S.stage, 360, 1080, 1200, 300, { a: 0 }); kb.e.style.cssText += "border-radius:18px 18px 0 0;background:rgba(24,25,30,.97);box-shadow:0 -10px 40px rgba(0,0,0,.5);z-index:65;";
    "QWERTYUIOP".split("").forEach((c, i) => PU.TB(kb.e, c, 60 + i * 108, 40, 92, 70, 34, "#fff", { raw: true }).e.style.cssText += "background:#33353d;border-radius:10px;");
    "ASDFGHJKL".split("").forEach((c, i) => PU.TB(kb.e, c, 114 + i * 108, 124, 92, 70, 34, "#fff", { raw: true }).e.style.cssText += "background:#33353d;border-radius:10px;");
    PU.TB(kb.e, "Roblox on-screen keyboard", 0, 220, 1200, 50, 26, "rgba(255,255,255,.55)", { raw: true });
    K.at(9.5, () => { kb.a.to(1, 120, "linear"); kb.dy.to(-300, 220, "outCubic"); });
    const te = ui.type(9.8, "sq", 260);
    K.at(te + 0.6, () => { kb.dy.to(0, 200, "inCubic"); kb.a.to(0, 200, "linear", 100); });
    ui.focus(te + 0.8, { card: "sq" });
    S.key(te + 1.4, ["B"], "Close search", true); ui.clear(te + 1.4); ui.focus(te + 1.5, { card: "ink" });
    S.key(13.3, ["◀"], "To your party", true); ui.focus(13.3, { member: "me" });
    S.caption(13.3, "◀ from the first column reaches your party", "A on a member opens their options (leader); B goes back", 1.8);
    S.key(14.6, ["B"], "Back", true); ui.focusOff(14.6); ui.back(14.6); L.dim(14.7, false, 150);
    const t = L.toast(15.6, { from: P("ink"), hint: "pad" });
    S.caption(16.0, "An invite on a pad", "Y accepts (X is Deploy in the lobby, so DECLINE is one D-pad press away)", 2.0);
    S.key(17.4, ["Y"], "Accept", true); t.press(17.4, "accept"); L.party.add(17.9, P("ink")); L.party.crown(17.9, "ink");
  });

  // ---------- 6. Phone (touch layout) ----------
  K.demo("phone", 17, (S) => {
    const d = PU.device(S.stage, "phone", "Phone · 844 × 390 pt (19.5:9) · touch layout");
    const L = PU.lobby(d.el, { kind: "phone", W: d.W, H: d.H });
    const ui = PU.build(d.el, { kind: "phone", W: d.W, H: d.H, tab: "friends" });
    S.cursor.touch(true);
    S.caption(0.2, "Phone", "the leaderboard starts tucked (▶), so invites land under the arrow", 1.6);
    S.cursor.show(0.6, 1300, 760);
    S.tap(1.4, at(L.party.plus), null, 600);
    K.at(1.4, () => { L.party.plus.s.to(0.92, 60, "outQuad"); L.party.plus.s.to(1, 140, "outBack", 60); });
    const rev = PU.wipe(d.el, 1.45, d.W, d.H); L.dim(rev - 0.1, true, 100); ui.open(rev);
    S.caption(rev + 0.1, "Touch layout", "two columns of bigger cards, tags ≥ 14 pt, every card a ≥ 44 pt target; the list fades at its edges", 2.4);
    S.tap(4.4, ui.tagEl("sq"), null, 600); ui.invite(4.4, "sq");
    // swipe up to scroll
    S.cursor.move(5.5, ui.cardEl("zap"), 450); S.cursor.down(6.0);
    ui.scrollTo(6.05, 180, 420); K.at(6.05, () => {}); S.cursor.move(6.05, () => { const [x, y] = K.centre(ui.card("zap").n.e); return [x, y - 230]; }, 420); S.cursor.up(6.5);
    S.caption(6.0, "Swipe to scroll", "the grid scrolls; the thumb is 4 pt at the right edge", 1.6);
    ui.scrollTo(7.4, 0, 300);
    S.tap(8.3, at(ui.tabEl(0)), null, 550); ui.tabTo(8.3, "all");
    S.tap(9.7, at(ui.backEl), null, 600); ui.back(9.7); L.dim(9.8, false, 150);
    const t = L.toast(10.8, { from: P("ink"), hint: "touch" });
    S.caption(11.0, "The invite on a phone", "same bars, scaled with the players list (×2 on phones); buttons get invisible 44 pt touch areas", 2.4);
    S.tap(13.2, at(t.accept), null, 650); t.press(13.2, "accept");
    L.party.add(13.7, P("ink")); L.party.crown(13.7, "ink");
    L.news(13.9, "You joined <span style='color:#49f365;margin:0 .3em'>InkDasher</span>'s party");
    S.cursor.hide(16.4);
  });

  // ---------- 7. Scaling: PC, ultrawide, TV, tablet, phone (the screen at rest) ----------
  K.demo("scaling", 13, (S) => {
    const kinds = [["pc", "PC · 1920 × 1080 (16:9) · the Figma board 1 : 1"], ["ultrawide", "Ultrawide 21:9 · the board stays 16:9 and centred; the dark backdrop fills the sides"],
      ["tv", "TV · the board × 0.92 inside the title-safe area, pad glyphs on the tags"], ["tablet", "Tablet 4:3 · touch layout, 2 columns"], ["phone", "Phone 19.5:9 · touch layout, 2 columns, edges fade"]];
    kinds.forEach(([k, label], i) => {
      const t0 = i * 2.6;
      const box = N(S.stage, 0, 0, 1920, 1080, { a: i === 0 ? 1 : 0 });
      const dev = k === "pc" || k === "tv" ? { el: box.e, W: 1920, H: 1080 } : PU.device(box.e, k, label);
      const L = PU.lobby(dev.el, { kind: k === "ultrawide" ? "pc" : k, W: dev.W, H: dev.H });
      const ui = PU.build(dev.el, { kind: k === "ultrawide" ? "pc" : k, W: dev.W, H: dev.H, tab: "friends", party: [{ ...PU.ME, leader: true }, P("ink")] });
      L.dim(0, true, 1); K.at(0, () => ui.rest());
      if (k === "tv") ui.focus(0.01, { card: "sq" }, true);
      if (k === "pc" || k === "tv") S.caption(t0 + 0.1, label.split(" · ")[0], label.split(" · ").slice(1).join(" · "), 2.3);
      if (i > 0) K.at(t0, () => box.a.to(1, 200, "linear"));
      if (i < kinds.length - 1) K.at(t0 + 2.6 + 0.2, () => box.a.to(0, 1, "linear"));
    });
  });

  // ---------- stills for the page ----------
  K.demo("still_screen", 1, (S) => { const L = PU.lobby(S.stage, { kind: "pc" }); const ui = PU.build(S.stage, { kind: "pc", tab: "friends", party: [{ ...PU.ME, leader: true }, P("ink")] }); L.dim(0, true, 1); K.at(0, () => ui.rest()); ui.invite(0.05, "sq"); });
  K.demo("still_all", 1, (S) => { const L = PU.lobby(S.stage, { kind: "pc" }); const ui = PU.build(S.stage, { kind: "pc", tab: "all" }); L.dim(0, true, 1); K.at(0, () => ui.rest()); });
  K.demo("still_lobby", 2, (S) => { const L = PU.lobby(S.stage, { kind: "pc" }); L.toast(0.1, { from: P("ink") }); });
  K.demo("still_member", 1, (S) => { const L = PU.lobby(S.stage, { kind: "pc", party: [{ ...PU.ME }, { ...P("ink"), leader: true }, P("sq")] }); const ui = PU.build(S.stage, { kind: "pc", tab: "friends", role: "member", party: [{ ...P("ink"), leader: true }, { ...PU.ME }, P("sq")] }); L.dim(0, true, 1); K.at(0, () => ui.rest()); });
  K.demo("still_phone", 1, (S) => { const d = PU.device(S.stage, "phone", "Phone · touch layout"); const L = PU.lobby(d.el, { kind: "phone", W: d.W, H: d.H }); const ui = PU.build(d.el, { kind: "phone", W: d.W, H: d.H, tab: "friends", party: [{ ...PU.ME, leader: true }, P("ink")] }); L.dim(0, true, 1); K.at(0, () => ui.rest()); });
  K.demo("still_phone_lobby", 2, (S) => { const d = PU.device(S.stage, "phone", "Phone · the invite under the tucked list"); const L = PU.lobby(d.el, { kind: "phone", W: d.W, H: d.H }); L.toast(0.1, { from: P("ink"), hint: "touch" }); });
  K.demo("still_tv", 1, (S) => { const L = PU.lobby(S.stage, { kind: "tv" }); const ui = PU.build(S.stage, { kind: "tv", tab: "friends" }); L.dim(0, true, 1); K.at(0, () => ui.rest()); ui.focus(0.01, { card: "ink" }, true); });
})();
