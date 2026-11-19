// Demos for PLAN.md -> videos/*.mp4 and the page stills. Each demo builds its scene fresh and schedules every motion with
// K.at, so frame N is a pure function of time. Captions name the motion (PLAN.md §5 / §6).
(() => {
  // what the vote offers after a Capture the Flag match on Tidewater (PLAN §4): the mode just played keeps its map
  // and wears REPLAY!, the other two classic modes take their maps; order CTF · TDM · FFA (10-22 D18)
  // arcade match servers today (MatchVote.listedMaps, 11-12): CTF and TDM on Tidewater (real maps before test maps), FFA on Testing Map
  const OPTS = () => PM.OPTS || [
    { map: "TIDEWATER PLAZA", mode: "CTF", replay: true, art: "tide_ctf" },   // the match just played keeps its map: REPLAY!
    { map: "TIDEWATER PLAZA", mode: "TDM", art: "tide_tdm" },
    { map: "TESTING MAP", mode: "FFA", art: "test_ffa" },                     // FFA = Testing Map only (QueueConfig, 11-07)
  ];
  // lobby rotation: CTF / TDM take the map the last round didn't use (REPLAY keeps it), FFA Testing Map
  const OPTS_LOBBY = () => [
    { map: "TIDEWATER PLAZA", mode: "CTF", replay: true, art: "tide_ctf" },
    { map: "TESTING MAP", mode: "TDM", art: "test_tdm" },
    { map: "TESTING MAP", mode: "FFA", art: "test_ffa" },
  ];
  // the Top 3 still reads "+340 XP · LEVEL UP!": level 4 needs 2,200 XP (800 + 350 × 4), 2,000 + 340 -> level 5, 140 / 2,550
  const LVL = () => PM.LVL || { n: 4, xp: 2000, gain: 340 };
  const YOU_SLOT = [200, 128];
  const AWAY = [1480, 880];
  const sel = (ui, t, i) => ui.select(t, i);
  const click = (S, ui, t, i, moveMs = 420) => { S.tap(t, () => ui.card(i), null, moveMs); ui.press(t, i); ui.select(t, i); ui.vote(t + 0.05, i, YOU_SLOT); };
  const hover = (S, ui, t, i, moveMs = 420) => { S.hover(t, () => ui.card(i), null, moveMs); ui.select(t, i); };

  // the Figma frame exactly as drawn (card 3 selected, the drawn voter splats, the build lines): the pixel check
  K.demo("figma", 1, (S) => {
    const ui = PM.build(S.stage, { kind: "pc", bg: "world", figma: true,
      options: [{ map: "TIDEWATER PLAZA" }, { map: "TESTING MAP" }, { map: "TIDEWATER PLAZA" }] });
    ui.atRest(); ui.figmaVoters(); ui.cards[2].sel.set(1); ui.HD.fill.set(0);
  });

  // the Figma frame with the ★ picks applied (11-17): tags, REPLAY!, the timer at 60 %, LEVEL 1 at 40 %, the version line,
  // 44 px round headshots and your splat on the Selected card — the pixel check against the updated frame
  K.demo("figma_picks", 1, (S) => {
    const ui = PM.build(S.stage, { kind: "pc", bg: "world", figma: true, picks: true, level: { n: 1, xp: 460, gain: 0 },
      options: [{ map: "TIDEWATER PLAZA", mode: "CTF", replay: true }, { map: "TESTING MAP", mode: "TDM" }, { map: "TIDEWATER PLAZA", mode: "FFA" }] });
    ui.atRest(); ui.figmaVoters(true, 2); ui.cards[2].sel.set(1); ui.HD.fill.set(0.6);
  });

  // ---------------------------------------------------------------- tour: after a match -> vote -> next match
  K.demo("tour", 16.8, (S) => {
    const ui = PM.build(S.stage, { kind: "pc", bg: "top3", options: OPTS(), level: LVL() });
    S.caption(0.15, "After a match", "the Top 3 show plays as today; the vote opens as it ends (no wipe)", 1.15);
    ui.blurIn(1.25);
    ui.open(1.4);
    S.caption(1.45, "M1 · Open (≈ 0.7 s)", "title drops in · the timer underline draws out · cards rise in, 70 ms apart", 2.2);
    ui.levelGain(1.95);
    ui.timer(2.2, 10);                                     // the 10 s vote: lock at 12.2
    ui.idle(2.6, 12.2);
    [[2.5, 0, 11, 1], [2.9, 1, 12, 0], [3.3, 2, 13, 0], [3.8, 0, 14, 2], [4.9, 2, 15, 2], [5.6, 1, 16, 3], [6.4, 2, 17, 4], [7.5, 0, 18, 3], [8.3, 2, 19, 5], [9.4, 1, 20, 1], [10.6, 2, 21, 6]]
      .forEach(([t, i, seed, slot]) => ui.ballot(t, i, seed, slot));
    S.cursor.show(3.0, 1480, 900);
    hover(S, ui, 3.9, 0);
    S.caption(3.75, "M2 · Hover", "the card takes your Selected look: white outline, slant, ×1.09 (0.16 s)", 1.5);
    hover(S, ui, 4.75, 1);
    click(S, ui, 5.45, 1);
    S.caption(5.35, "M3 · Press · M4 · Your vote", "0.93 → 1.06 → 1 (0.26 s) · your splat lands, ×1.15 with a white ring", 1.9);
    S.cursor.move(6.35, AWAY, 450);
    S.caption(7.3, "Hover another card", "it previews; when the pointer leaves, the look goes back to your vote", 1.7);
    hover(S, ui, 7.35, 2);
    S.cursor.move(8.0, AWAY, 380); sel(ui, 8.38, 1);
    click(S, ui, 9.15, 2);
    S.caption(9.05, "M5 · Change your vote", "your splat flies over on an arc (0.42 s)", 1.6);
    S.cursor.move(9.9, AWAY, 450);
    S.caption(10.7, "M7 · The underline is the timer", "it fills from the middle; the last 3 s pulse", 1.5);
    ui.lock(12.2); S.cursor.hide(12.3);
    S.caption(12.2, "M8 · Lock (0 s)", "the bar flashes and pops; the cards stop taking votes", 1.0);
    ui.reveal(12.35, 2);
    S.caption(13.1, "M10 · The winner", "pops ×1.06 with a white glow · the others dim · PICK A MAP → NEXT!", 1.9);
    ui.close(15.3);
    S.caption(15.35, "M11 · Out", "fades as the next match loads on this server", 1.3);
    // the next match's loading (not part of this screen): a plain fade so the clip doesn't end on the podium
    const load = K.box(K.h("div", "pm-abs", S.stage), 0, 0, 1920, 1080); load.style.background = "#07080c"; load.style.zIndex = 800;
    const la = K.val(0); K.onRender(() => { load.style.opacity = la.v; }); K.at(15.9, () => la.to(1, 450, "inOutCubic"));
  });

  // ---------------------------------------------------------------- buttons: every way to press a card
  K.demo("buttons", 14.4, (S) => {
    const ui = PM.build(S.stage, { kind: "pc", bg: "top3", blurAt0: true, options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.atRest(); ui.timer(0, 12.6, 0); ui.idle(0.8, 12.6);
    [[0.3, 0, 31, 1], [0.6, 2, 32, 0], [1.4, 1, 33, 0], [3.2, 2, 34, 2], [6.2, 0, 35, 2], [8.1, 1, 36, 3]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
    S.tag(0.1, "PC · mouse + keyboard");
    S.cursor.show(0.3, 1480, 900);
    hover(S, ui, 1.0, 0);
    S.caption(0.9, "M2 · Hover in / out", "in 0.16 s Cubic Out · out 0.14 s Quad Out", 1.6);
    S.cursor.move(1.7, AWAY, 380); sel(ui, 2.08, -1);
    hover(S, ui, 2.55, 1);
    click(S, ui, 3.15, 1);
    S.caption(3.05, "M3 · Press + M4 · Vote", "the game's press 0.93 → 1.06 → 1 · UiConfirm", 1.3);
    S.tap(4.15, () => ui.card(1), null, 300); ui.press(4.15, 1); ui.vote(4.2, 1, YOU_SLOT);
    S.caption(4.05, "Your own card again", "your splat hops (×1.2) · UiDrip", 1.2);
    hover(S, ui, 5.15, 2); click(S, ui, 5.75, 2);
    S.caption(5.65, "M5 · Change your vote", "your splat flies over (0.42 s)", 1.3);
    hover(S, ui, 7.0, 0); S.cursor.move(7.7, AWAY, 380); sel(ui, 8.08, 2);
    S.caption(6.95, "Pointer leaves", "the Selected look goes back to the card you voted for", 1.6);
    S.key(8.75, ["1"], "Vote map 1"); ui.press(8.75, 0); ui.select(8.75, 0); ui.vote(8.8, 0, YOU_SLOT);
    S.key(9.75, ["2"], "Vote map 2"); ui.press(9.75, 1); ui.select(9.75, 1); ui.vote(9.8, 1, YOU_SLOT);
    S.key(10.75, ["3"], "Vote map 3"); ui.press(10.75, 2); ui.select(10.75, 2); ui.vote(10.8, 2, YOU_SLOT);
    S.caption(8.7, "Keys 1 / 2 / 3", "vote straight away (your 10-22 pick)", 2.8);
    ui.lock(12.6);
    S.caption(12.6, "M12 · After the lock", "a press shakes the card (±6 px, 0.24 s) · UiError · nothing is sent", 1.7);
    S.tap(13.2, () => ui.card(0), null, 350); ui.refuse(13.2, 0);
  });

  // ---------------------------------------------------------------- voters: ballots, yours, leavers, a crowd
  K.demo("voters", 13.4, (S) => {
    const ui = PM.build(S.stage, { kind: "pc", bg: "top3", blurAt0: true, options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.atRest(); ui.timer(0, 30, 6); ui.idle(0.2, 13.4);
    [0.5, 0.95, 1.4, 1.85, 2.3].forEach((t, k) => ui.ballot(t, 0, 41 + k, k));
    S.caption(0.4, "V2 · A ballot lands", "the white splat pops 0.2 → 1.12 → 1 (0.3 s), the headshot 0.06 s later · no droplets", 2.4);
    S.caption(2.9, "V3 + M15 · Idle", "voters wander and nudge; a glint crosses each card every 4.5 s (your 10-22 pick)", 1.6);
    S.cursor.show(3.2, 1480, 900); hover(S, ui, 4.1, 1); click(S, ui, 4.7, 1);
    S.caption(4.6, "V6 · Yours", "×1.15, a white ring round your headshot, drawn on top", 1.6);
    S.cursor.move(5.6, AWAY, 400);
    ui.leave(6.3, 0, 1);
    S.caption(6.2, "V4 · A player leaves", "their splat fades and shrinks (0.5 s)", 1.3);
    ui.leave(7.5, 0, 3); ui.ballot(7.65, 2, 44, 0);
    S.caption(7.4, "Someone changes their vote", "their splat leaves one card and lands on the other", 1.4);
    [8.9, 9.2, 9.5, 9.8, 10.1, 10.4, 10.7, 11.0, 11.3, 11.6].forEach((t, k) => ui.ballot(t, 2, 60 + k, k + 1));
    ui.plus(11.95, 2, 3);
    S.caption(8.9, "V5 · A crowd", "≤ 5 full size · 6–8 at 86 % · 9–12 at 74 % · then a +N splat", 3.5);
  });

  // ---------------------------------------------------------------- ending: clear winner, tie, nobody voted
  K.demo("ending", 23.6, (S) => {
    const seg = (t0, t1) => { const d = K.box(K.h("div", "pm-abs", S.stage), 0, 0, 1920, 1080); d.style.opacity = 0; K.at(t0, () => { d.style.opacity = 1; }); K.at(t1, () => { d.style.opacity = 0; }); return d; };
    // A: a clear winner
    let d = seg(0, 7.6), ui = PM.build(d, { kind: "pc", bg: "top3", blurAt0: true, options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.atRest(); ui.timer(0, 10, 6.6); ui.idle(0.3, 3.4);
    [[0, 0, 71, 0], [0, 0, 72, 1], [0, 1, 73, 0], [0, 2, 74, 0], [0, 2, 75, 1], [0, 2, 76, 2], [0, 2, 77, 4]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
    ui.vote(0, 2, YOU_SLOT); ui.select(0, 2);
    S.caption(0.2, "The last 3 seconds", "each second the underline swells ×1.3 with a white flash (0.25 s) · UiVoteTick", 2.8);
    ui.lock(3.4);
    S.caption(3.4, "M8 · Lock · M10 · A clear winner", "the bar pops · the winner pops ×1.06 with a glow · its voters hop · NEXT!", 3.6);
    ui.reveal(3.55, 2);
    // B: a tie -> the roulette lands on the server's pick
    d = seg(7.6, 15.6); ui = PM.build(d, { kind: "pc", bg: "top3", blurAt0: true, options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.atRest(); ui.timer(7.6, 10, 8.2);
    [[7.6, 0, 81, 0], [7.6, 0, 82, 1], [7.6, 1, 83, 0], [7.6, 1, 84, 1], [7.6, 2, 85, 0]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
    ui.vote(7.6, 0, YOU_SLOT); ui.select(7.6, 0);
    ui.lock(9.4);
    S.caption(9.45, "M9 · A tie", "the Selected look hops between the tied cards for ~1.15 s and stops on the server's pick", 3.4);
    const endB = ui.roulette(9.5, [0, 1], 1);
    ui.reveal(endB + 0.1, 1);
    // C: nobody voted -> the roulette over all three
    d = seg(15.6, 23.6); ui = PM.build(d, { kind: "pc", bg: "top3", blurAt0: true, options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.atRest(); ui.timer(15.6, 10, 8.2);
    ui.lock(17.4);
    S.caption(17.45, "Nobody voted", "the roulette runs over all three cards", 2.6);
    const endC = ui.roulette(17.5, [0, 1, 2], 0);
    ui.reveal(endC + 0.1, 0);
  });

  // ---------------------------------------------------------------- console: a TV, the pad
  K.demo("console", 12.6, (S) => {
    const scr = PM.device(S.stage, 92, 40, 1700, 956, "", 22);
    const ui = PM.build(scr, { kind: "console", W: 1700, H: 956, bg: "top3", options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.blurIn(0); ui.open(0.15); ui.timer(0.6, 10); ui.idle(1.2, 10.6);
    ui.select(0.6, 1);
    [[1.0, 0, 91, 0], [1.6, 2, 92, 0], [2.4, 1, 93, 0], [4.4, 2, 94, 1], [6.3, 0, 95, 2]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
    S.tag(0.2, "Console · TV");
    S.caption(0.9, "Gamepad", "the board at ×0.92 (title-safe) · focus starts on the middle card · pad hints under the cards", 2.4);
    S.key(3.5, ["▶"], "Move", true); ui.select(3.5, 2);
    S.key(4.4, ["◀"], "Move", true); ui.select(4.4, 1);
    S.caption(3.45, "◀ ▶ move the Selected look", "it stops at the ends (no wrap)", 1.7);
    S.key(5.3, ["A"], "Vote", true); ui.press(5.3, 1); ui.vote(5.35, 1, YOU_SLOT);
    S.caption(5.25, "A votes", "press + your splat lands", 1.4);
    S.key(6.8, ["▶"], "Move", true); ui.select(6.8, 2);
    S.key(7.6, ["A"], "Vote", true); ui.press(7.6, 2); ui.vote(7.65, 2, YOU_SLOT);
    S.caption(7.55, "A again", "your vote moves", 1.3);
    S.caption(9.2, "On a match server there is no close", "B closes only when the vote was opened from the lobby", 1.9);
    ui.lock(10.6); ui.reveal(10.75, 2);
  });

  // ---------------------------------------------------------------- phone: a 19.5:9 phone, taps
  K.demo("phone", 12.4, (S) => {
    const k = 1.55, W = 1097, H = 507;
    const scr = PM.device(S.stage, (1920 - W * k) / 2 - 20, 70, W * k, H * k, "", 20);
    scr.style.borderRadius = "26px";
    const inner = K.box(K.h("div", "pm-abs", scr), 0, 0, W, H); inner.style.transformOrigin = "0 0"; inner.style.transform = `scale(${k})`;
    const ui = PM.build(inner, { kind: "phone", W, H, bg: "top3", options: OPTS(), level: { ...LVL(), gain: 0 } });
    ui.blurIn(0); ui.open(0.15); ui.timer(0.6, 10); ui.idle(1.2, 10.6);
    [[1.0, 0, 51, 0], [1.6, 2, 52, 0], [2.6, 1, 53, 0], [5.2, 2, 54, 1], [6.6, 0, 55, 2]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
    S.cursor.touch(true);
    S.tag(0.2, "Phone · 844 × 390 pt");
    S.caption(0.8, "Phone", "the cards fill the width (≈ 235 × 165 pt each) · LEVEL and the version line hide", 2.6);
    S.cursor.show(2.6, 1500, 950);
    S.tap(3.6, () => ui.card(0), null, 500); ui.press(3.6, 0); ui.select(3.6, 0); ui.vote(3.65, 0, YOU_SLOT);
    S.caption(3.55, "Tap = vote", "the press shows on touch-down, the vote is sent on release", 1.7);
    S.tap(5.8, () => ui.card(2), null, 600); ui.press(5.8, 2); ui.select(5.8, 2); ui.vote(5.85, 2, YOU_SLOT);
    S.caption(5.75, "Tap another card", "your vote moves", 1.4);
    S.cursor.move(6.9, [1500, 980], 450);
    ui.lock(10.6); ui.reveal(10.75, 2);
    S.caption(10.6, "Lock + the winner", "", 1.6);
  });

  // ---------------------------------------------------------------- scaling: one screen, five devices
  K.demo("scaling", 9, (S) => {
    S.stage.style.background = "#14161c";
    const devs = [
      { label: "PC 16:9 (1920 × 1080)", kind: "pc", W: 1920, H: 1080, k: 0.3, x: 70, y: 70 },
      { label: "Ultrawide 21:9 (2520 × 1080)", kind: "ultrawide", W: 2520, H: 1080, k: 0.3, x: 770, y: 70 },
      { label: "Tablet 4:3 (1440 × 1080)", kind: "tablet", W: 1440, H: 1080, k: 0.3, x: 30, y: 560 },
      { label: "Phone 19.5:9 (844 × 390 pt)", kind: "phone", W: 1097, H: 507, k: 0.62, x: 505, y: 568 },
      { label: "TV / console (×0.92 safe area)", kind: "console", W: 1920, H: 1080, k: 0.3, x: 1318, y: 560 },
    ];
    for (const d of devs) {
      const scr = PM.device(S.stage, d.x, d.y, d.W * d.k, d.H * d.k, d.label, 10);
      const inner = K.box(K.h("div", "pm-abs", scr), 0, 0, d.W, d.H); inner.style.transformOrigin = "0 0"; inner.style.transform = `scale(${d.k})`;
      const ui = PM.build(inner, { kind: d.kind, W: d.W, H: d.H, bg: "top3", blurAt0: true, options: OPTS(), level: { ...LVL(), gain: 0 } });
      ui.atRest(); ui.timer(0, 10, 3);
      [[0, 0, 101, 0], [0, 1, 102, 0], [0, 2, 103, 0], [0, 2, 104, 1]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
      ui.vote(0, 2, YOU_SLOT); ui.select(0, 2);
      ui.select(3.0, 0); ui.select(4.2, 1); ui.select(5.4, 2);
    }
    S.caption(0.3, "Scaling", "sized by screen height and centred · wider screens show more of the world · the phone re-flows", 3.2);
  });

  // ---------------------------------------------------------------- the lobby (lobby servers: open from the lobby, close)
  K.demo("lobby", 9.6, (S) => {
    const ui = PM.build(S.stage, { kind: "pc", bg: "lobby", options: OPTS_LOBBY(), level: { ...LVL(), gain: 0 }, lobby: true });
    S.caption(0.2, "In the lobby (lobby servers)", "the lobby's VOTE button opens it; the lobby isn't pulled in (10-22 D4) · 8 px blur, 12 % tint", 2.2);
    ui.blurIn(0.9); ui.open(1.0); ui.timer(1.5, 10, 2); ui.idle(2.0, 9.6);
    [[1.4, 0, 111, 0], [1.9, 2, 112, 0], [2.7, 1, 113, 0]].forEach(([t, i, s, sl]) => ui.ballot(t, i, s, sl));
    S.cursor.show(2.4, 1480, 900);
    hover(S, ui, 3.4, 1); click(S, ui, 4.0, 1);
    S.caption(3.9, "Vote", "", 1.2);
    S.cursor.move(5.3, [1660, 900], 500);
    S.tap(6.2, [1660, 900], null, 250); ui.dismiss(6.2);
    S.caption(6.15, "M14 · Close (lobby only)", "click / tap outside the cards, Esc or B · 0.17 s · the Vote button reopens it", 2.6);
  });
})();
