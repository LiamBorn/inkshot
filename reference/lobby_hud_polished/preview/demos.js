// The plan's videos (PLAN.md §9). Each demo builds its own LobbyHud(s) and schedules what the player does.
// Times are seconds from the start of the video. Menus, the Equip frame, Settings and the match are live captures
// (stand-ins: this plan does not change them).
(() => {
  const H = window.HP;
  // a desktop capture (1920 x 945) drawn with object-fit: cover in a 1920 x 1080 view -> view px
  const cap = (x, y) => [x * (1080 / 945) - (1920 * (1080 / 945) - 1920) / 2, y * (1080 / 945)];
  const BACK = cap(217, 48), CARD_1V1 = cap(507, 442), PLAY = cap(1305, 780);
  // status line: tiny honest jitter once a second
  function ticks(hud, from, to, fps = [60, 60, 59, 60, 61, 60], ping = [62, 63, 62, 61, 62, 64]) {
    let i = 0;
    for (let t = from; t < to; t += 1) { const k = i++; K.at(t, () => hud.setStatus(t, fps[k % fps.length], ping[k % ping.length])); }
  }
  // badges already there (settled) when the video starts; open() lands them again in an opening
  const badges0 = (hud) => K.at(0, () => { hud.badge("inventory", 2, -100); hud.badge("shop", 1, -100); hud.badge("loadout", 0, -100, "!"); });
  // every demo but the phone one keeps the captions top-left
  const demo = (name, dur, fn, capTop = false) => K.demo(name, dur, (S) => { document.body.classList.toggle("cap-top", capTop); document.body.classList.remove("cap-low"); fn(S); });
  const capLow = (t, on) => K.at(t, () => document.body.classList.toggle("cap-low", on));

  // ---------------------------------------------------------------- 1. tour (PC 16:9)
  demo("tour", 20.6, (S) => {
    const hud = new LobbyHud(S.stage, { rest: false });
    badges0(hud);
    K.at(0.4, () => hud.open(0.4));
    ticks(hud, 0.5, 21);
    S.caption(0.5, "Arriving in the lobby: the full opening", "≈1.9 s · the bar rises, icons splat in, SPAWN lands, the rest follows (M1)", 2.4);
    S.caption(3.0, "At rest only SPAWN moves", "breath + a shine every 2 s · your 10-12 calm-screen rule (M3)", 2.0);
    S.cursor.show(3.2, 960, 640);
    S.caption(4.0, "Hover lights a tab", "the splat glides like goo and takes that tab's ink (D1, D2, D15)", 3.0);
    S.hover(4.2, () => hud.at("inventory"), () => hud.light2("inventory", 4.2), 420);
    S.hover(4.8, () => hud.at("shop"), () => hud.light2("shop", 4.8), 350);
    S.hover(5.4, () => hud.at("gamemodes"), () => hud.light2("gamemodes", 5.4), 350);
    S.hover(6.0, () => hud.at("pass"), () => hud.light2("pass", 6.0), 350);
    S.hover(6.7, () => hud.at("away"), null, 450);
    K.at(7.2, () => hud.light2("loadout", 7.2));
    S.caption(7.2, "Off the bar, the light goes back to LOADOUT", "the frame's own rest look", 1.6);
    S.hover(7.9, () => hud.at("spawn"), () => hud.hoverSpawn(true, 7.9), 450);
    S.caption(8.0, "SPAWN hovered: ×1.06 and the two drops drip", "your 10-12 drip pick, 1.4 s a cycle (M6)", 2.2);
    S.hover(10.3, () => hud.at("inventory"), () => { hud.hoverSpawn(false, 10.3); hud.light2("inventory", 10.3); }, 420);
    S.tap(10.8, () => hud.at("inventory"), () => hud.pressTab("inventory", 10.8));
    K.at(10.95, () => hud.showMenu(10.95, "inventory")); capLow(10.9, true); capLow(12.65, false);
    S.caption(11.0, "Menus open as they do today", "the minimal frames, no wipe (10-29) · stand-in capture", 1.8);
    S.tap(12.6, BACK, () => hud.hideMenu(12.6), 500);
    S.caption(12.7, "Back: the quick pop", "0.26 s from ×0.15 (M2)", 1.4);
    S.hover(13.6, () => hud.at("invite"), () => hud.hoverSquare("invite", true), 500);
    S.tap(14.1, () => hud.at("invite"), () => hud.pressSquare("invite", 14.1, true), 60);
    S.caption(14.2, "Party + isn't built yet: Soon!", "your 10-19 D6 bubble", 1.3);
    K.at(15.0, () => hud.hoverSquare("invite", false));
    S.hover(15.6, () => hud.at("tb_gear"), () => hud.tbHover("settings", 15.6), 600);
    S.caption(15.5, "Your top bar: the gear alone at rest", "hover says See more; a click opens the bar (your 11-02 recording)", 2.0);
    S.tap(16.2, () => hud.at("tb_gear"), () => hud.tbPress("settings", 16.2), 60);
    S.hover(16.9, () => hud.at("tb_playtime"), () => hud.tbHover("playtime", 16.9), 380);
    S.caption(16.9, "Each button's name drops below it", "the players list moves down so the name never covers it; the server line slid left", 2.2);
    S.hover(17.5, () => hud.at("tb_news"), () => hud.tbHover("news", 17.5), 300);
    S.hover(18.1, () => hud.at("tb_settings"), () => hud.tbHover("settings", 18.1), 260);
    S.tap(18.7, () => hud.at("tb_settings"), () => { hud.tbPress("settings", 18.7); const [x, y] = hud.at("tb_settings"); hud.wipe(18.75, x, y); }, 60);
    S.caption(18.7, "Settings opens Settings", "with today's open wipe (10-13); K and pad Start still work", 1.9);
    K.at(19.38, () => { hud.tbHover(null, 19.38); hud.showMenu(19.38, "settings"); S.cursor.hide(19.38); });
  });

  // ---------------------------------------------------------------- 2. matchmaking (PC)
  demo("matchmaking", 17.8, (S) => {
    const hud = new LobbyHud(S.stage, {});
    badges0(hud); ticks(hud, 0, 18);
    S.cursor.show(0.3, 960, 640);
    S.hover(0.9, () => hud.at("spawn"), () => hud.hoverSpawn(true, 0.9), 450);
    S.tap(1.4, () => hud.at("spawn"), () => hud.pressSpawn(1.4), 60);
    K.at(1.55, () => { hud.hoverSpawn(false, 1.55); hud.showMenu(1.55, "gamemodes"); });
    S.caption(1.0, "SPAWN opens Gamemodes", "today's matchmaking switch (SpawnAction = \"Matchmaking\")", 1.9); capLow(1.5, true); capLow(3.25, false); capLow(5.8, true); capLow(7.55, false);
    S.tap(2.5, CARD_1V1, null, 500);
    S.tap(3.2, PLAY, () => hud.hideMenu(3.2), 500);
    K.at(3.37, () => hud.search(3.37, "1V1"));
    S.caption(3.4, "Your Matching Bar lands as an ink splat", "card, character, 1v1, Matching… and the clock arrive in turn (B1–B2)", 2.2);
    S.tap(5.7, () => hud.at("loadout"), () => hud.pressTab("loadout", 5.7), 600);
    K.at(5.85, () => hud.showMenu(5.85, "loadout"));
    S.caption(5.9, "Over a menu the bar docks at ×0.8", "clear of the menu's header (B11)", 1.6);
    S.tap(7.5, BACK, () => hud.hideMenu(7.5), 500);
    S.hover(8.3, () => hud.at("cancel"), () => hud.hoverCancel(true), 500);
    S.tap(8.8, () => hud.at("cancel"), () => { hud.cancel(8.8); hud.hoverCancel(false); }, 60);
    S.caption(8.4, "The pink ✖ cancels", "the X turns on hover · pink splash, shake, Cancelled, it dries away (B3–B4)", 1.9);
    S.tap(10.4, () => hud.at("gamemodes"), () => hud.pressTab("gamemodes", 10.4), 600);
    K.at(10.55, () => hud.showMenu(10.55, "gamemodes"));
    S.tap(11.2, CARD_1V1, null, 450);
    S.tap(11.8, PLAY, () => hud.hideMenu(11.8), 450);
    K.at(11.97, () => { hud.search(11.97, "1V1"); hud.light2("loadout", 12.2); });
    S.hover(12.4, () => hud.at("away"), null, 400);
    K.at(13.0, () => hud.setClock(13.0, 45));
    S.caption(12.9, "…44 seconds later (sped up)", "", 1.2);
    K.at(14.6, () => hud.found(14.6));
    S.caption(14.6, "Match found!", "lime text, the ✖ turns into a lime ✓, your character hops, the outline flashes lime (B7)", 1.3);
    K.at(15.8, () => hud.teleport(15.8));
    S.caption(15.9, "Teleporting… then the lime splat wipe", "the teleport screen is unchanged (B8)", 1.9);
    K.at(16.7, () => { const [x, y] = hud.pt2("banner", 961, 168); hud.wipe(16.7, x, y, H.INK.lobby, 0.35, false); hud.exit(17.2); S.cursor.hide(16.7); });
  });

  // ---------------------------------------------------------------- 3. deploy: the Equip frame, the exit, back after a match
  demo("deploy", 14, (S) => {
    const hud = new LobbyHud(S.stage, { mode: "Deploy" });
    badges0(hud); ticks(hud, 0, 14);
    const eq = document.createElement("img"); eq.className = "hp-img"; eq.src = "art/menus/equip_crop.png";
    Object.assign(eq.style, { left: "680px", top: "140px", width: "560px", height: "345px", opacity: 0 });
    hud.menuLayer.appendChild(eq);
    const eqA = K.val(0); K.onRender(() => (eq.style.opacity = eqA.v));
    S.caption(0.3, "When SPAWN deploys", "TDM Join, or SpawnAction = \"Deploy\": the Equip frame comes first", 2.0);
    S.cursor.show(0.6, 960, 640);
    S.hover(1.2, () => hud.at("spawn"), () => hud.hoverSpawn(true, 1.2), 450);
    S.tap(1.7, () => hud.at("spawn"), () => hud.pressSpawn(1.7), 60);
    K.at(1.8, () => { hud.blurA.to(1, 300); hud.setFocus(true); eqA.to(1, 250); });
    S.caption(2.2, "The HUD steps back while the Equip frame is open", "your 10-19 D7 · SPAWN stays and pulses: it confirms (M14)", 2.6);
    S.tap(3.4, [901, 418], null, 600);
    S.tap(4.9, () => hud.at("spawn"), () => { hud.pressSpawn(4.9, "SPAWNING"); hud.exit(5.0); eqA.to(0, 200, "outCubic", 100); hud.blurA.to(0, 400, "outCubic", 100); }, 600);
    S.caption(5.0, "Deploy: tabs drop edges-first, the bar follows, SPAWN dries last", "(M15) then today's SPAWN splat wipe", 1.9);
    K.at(5.9, () => { const [x, y] = hud.at("spawn"); hud.wipe(5.9, x, y); S.cursor.hide(5.9); });
    K.at(6.52, () => { hud.bg.src = "art/bg/arena.jpg"; hud.hudA.set(0); });
    S.caption(7.4, "…the round plays…", "", 1.0);
    K.at(8.6, () => hud.wipe(8.6, 960, 540));
    K.at(9.22, () => { hud.bg.src = "art/bg/lobby_fixed.jpg"; hud.reset(); });
    K.at(9.55, () => hud.open(9.55));
    S.caption(9.6, "After a match: the full opening again", "(M1) the coins count up from 0", 2.6);
  });

  // ---------------------------------------------------------------- 4. players list + server status (zoomed)
  demo("players", 18, (S) => {
    const hud = new LobbyHud(S.stage, {});
    badges0(hud);
    const z = (t, zz, cx, cy, ms = 900) => K.at(t, () => { hud.cam.z.to(zz, ms, "inOutCubic"); hud.cam.cx.to(cx, ms, "inOutCubic"); hud.cam.cy.to(cy, ms, "inOutCubic"); });
    z(0.3, 2.2, 1484, 245);
    ticks(hud, 0, 12.8);
    S.caption(1.3, "Players: most wins first", "your row is always there, in white: top 4 + you (D7)", 1.9);
    K.at(3.0, () => hud.join(3.0, "PixelPrawn", 11));
    S.caption(3.0, "A player joins: 24 → 25", "the row slides in at its place, the count punches", 1.8);
    K.at(5.0, () => hud.setWins(5.0, "TurfLord", 13));
    S.caption(5.0, "Wins change: the number stamps lime, rows glide", "0.38 s (M12)", 1.8);
    K.at(7.0, () => hud.setWins(7.0, "LiamBorn", 15));
    S.caption(7.0, "Your row glides with your rank", "", 1.6);
    K.at(8.8, () => hud.leave(8.8, "SquidKid_7"));
    S.caption(8.8, "Someone leaves: 25 → 24", "", 1.4);
    S.cursor.show(9.8, 1600, 700);
    S.tap(10.6, () => hud.at("arrow"), () => hud.toggleList(10.6), 550);
    S.caption(10.6, "▶ slides the list away", "◀ brings it back · remembered for the session (D8)", 2.4);
    S.tap(12.0, () => hud.at("arrow"), () => hud.toggleList(12.0), 550);
    K.at(12.9, () => S.cursor.hide(12.9));
    z(13.0, 3.0, 1600, 180, 800);
    S.caption(13.1, "Server status: region · ping · FPS · version", "FPS and ping turn yellow, then red, when they get bad (D9–D11)", 3.6);
    K.at(13.9, () => hud.setStatus(13.9, 41, 188));
    K.at(15.0, () => hud.setStatus(15.0, 24, 271));
    K.at(16.0, () => hud.setStatus(16.0, 60, 63));
    z(16.8, 1, 960, 540, 900);
  });

  // ---------------------------------------------------------------- 4b. the top bar up close
  demo("topbar", 15.4, (S) => {
    const hud = new LobbyHud(S.stage, {});
    badges0(hud); ticks(hud, 0, 16);
    const z = (t, zz, cx, cy, ms = 900) => K.at(t, () => { hud.cam.z.to(zz, ms, "inOutCubic"); hud.cam.cx.to(cx, ms, "inOutCubic"); hud.cam.cy.to(cy, ms, "inOutCubic"); });
    z(0.3, 2.3, 1503, 236);
    S.cursor.show(1.3, 1500, 420);
    S.hover(1.9, () => hud.at("tb_gear"), () => hud.tbHover("settings", 1.9), 500);
    S.caption(1.9, "At rest: the gear alone", "hover: See more", 1.0);
    S.tap(2.8, () => hud.at("tb_gear"), () => hud.tbPress("settings", 2.8), 60);
    S.caption(2.9, "A click opens the bar", "the buttons pop in right to left; the server line slides left so it never touches the bar", 1.9);
    K.at(3.1, () => hud.tbHover("close", 3.1));
    S.hover(3.9, () => hud.at("tb_settings"), () => hud.tbHover("settings", 3.9), 250);
    S.hover(4.4, () => hud.at("tb_news"), () => hud.tbHover("news", 4.4), 250);
    S.hover(4.9, () => hud.at("tb_daily"), () => hud.tbHover("daily", 4.9), 250);
    S.hover(5.4, () => hud.at("tb_codes"), () => hud.tbHover("codes", 5.4), 250);
    S.hover(5.9, () => hud.at("tb_playtime"), () => hud.tbHover("playtime", 5.9), 250);
    S.caption(3.9, "Hover: the name drops below the button", "the players list moves down 24 px so it stays clear", 2.6);
    S.tap(6.7, () => hud.at("tb_codes"), () => { hud.tbHover("codes", 6.7); hud.tbPress("codes", 6.7); }, 300);
    S.caption(6.7, "Not built yet: Soon!", "Playtime Rewards, Codes, News and Daily Rewards (D22)", 1.6);
    S.hover(8.0, () => hud.at("away"), () => hud.tbHover(null, 8.0), 500);
    S.caption(8.0, "Off the bar the name hides", "and the list moves back up", 1.2);
    S.hover(9.0, () => hud.at("tb_close"), () => hud.tbHover("close", 9.0), 500);
    S.tap(9.6, () => hud.at("tb_close"), () => hud.tbPress("close", 9.6), 60);
    S.caption(9.1, "X (See less) closes it", "the server line slides back", 1.5);
    S.hover(10.6, () => hud.at("tb_gear"), () => hud.tbHover("settings", 10.6), 400);
    S.tap(11.1, () => hud.at("tb_gear"), () => hud.tbPress("settings", 11.1), 60);
    S.hover(11.8, () => hud.at("tb_settings"), () => hud.tbHover("settings", 11.8), 280);
    z(12.0, 1, 960, 540, 600);
    S.tap(12.9, () => hud.at("tb_settings"), () => { hud.tbPress("settings", 12.9); const [x, y] = hud.at("tb_settings"); hud.wipe(12.95, x, y); }, 60);
    S.caption(12.9, "Settings opens Settings", "today's open wipe (10-13)", 1.6);
    K.at(13.58, () => { hud.tbHover(null, 13.58); hud.showMenu(13.58, "settings"); S.cursor.hide(13.58); });
  });

  // ---------------------------------------------------------------- 5. coins, gems, badges, the + buttons
  demo("currency", 14.4, (S) => {
    const hud = new LobbyHud(S.stage, {});
    ticks(hud, 0, 15);
    const z = (t, zz, cx, cy, ms = 900) => K.at(t, () => { hud.cam.z.to(zz, ms, "inOutCubic"); hud.cam.cx.to(cx, ms, "inOutCubic"); hud.cam.cy.to(cy, ms, "inOutCubic"); });
    z(0.2, 1.45, 662, 708);
    K.at(1.3, () => hud.gain("coins", 250, 1.3));
    S.caption(1.3, "Coins: count up, the coin flips twice, +250 floats", "(M9) e.g. a quest reward", 1.7);
    K.at(3.1, () => hud.gain("gems", 15, 3.1));
    S.caption(3.1, "Gems: punch + a twinkle", "", 1.3);
    S.cursor.show(4.1, 700, 700);
    S.hover(4.8, () => hud.at("coinsAdd"), () => hud.hoverAdd("coins", true), 500);
    S.tap(5.3, () => hud.at("coinsAdd"), () => hud.pressAdd("coins", 5.3), 60);
    S.caption(5.3, "+ buttons: Soon! until the store exists", "your 10-19 D6", 1.6);
    K.at(6.1, () => hud.hoverAdd("coins", false));
    S.hover(6.6, () => hud.at("away"), null, 500);
    K.at(6.9, () => hud.badge("inventory", 1, 6.9));
    K.at(7.5, () => hud.badge("inventory", 2, 7.5));
    K.at(8.1, () => hud.badge("loadout", 0, 8.1, "!"));
    K.at(8.6, () => hud.badge("shop", 3, 8.6));
    S.caption(6.9, "Badges: real counts only (10-19 D12)", "they land, punch ×1.32 on a change, \"!\" = Loadout alert · full strength on dim tabs (★ D3)", 2.8);
    z(9.0, 1, 960, 540, 600);
    S.tap(9.9, () => hud.at("inventory"), () => hud.pressTab("inventory", 9.9), 600);
    K.at(10.05, () => { hud.showMenu(10.05, "inventory"); hud.badge("inventory", 0, 10.05); }); capLow(10.0, true); capLow(11.35, false);
    S.tap(11.3, BACK, () => hud.hideMenu(11.3), 500);
    S.caption(11.4, "Opened: its badge is gone", "", 1.2);
    z(11.7, 1.45, 662, 708, 700);
    K.at(12.4, () => { hud.nudge("shop", 12.4); hud.light2("loadout", 12.4); });
    S.caption(12.5, "One badge nudges every 6 s", "the only other idle motion (10-12)", 1.6);
    z(13.5, 1, 960, 540, 700);
  });

  // ---------------------------------------------------------------- 6. console / TV
  demo("console", 19.4, (S) => {
    const hud = new LobbyHud(S.stage, { device: "tv" });
    badges0(hud); ticks(hud, 0, 16);
    K.at(0.1, () => hud.search(0.1, "2V2", 18));
    K.at(0.3, () => hud.showSafe(true));
    S.caption(0.3, "Console / TV: inside the TV-safe area, ×1.12", "dashed = 90 % title-safe (D13)", 2.2);
    K.at(2.5, () => hud.showSafe(false));
    K.at(2.7, () => hud.hoverSpawn(true, 2.7));
    S.caption(2.7, "The select look is the hover look", "no button glyphs (your 10-19 D10, 10-21 D18)", 2.2);
    const pad = (t, k, fn) => { S.key(t, [k], "", true, 0.5); K.at(t, fn); };
    pad(4.0, "▼", () => { hud.hoverSpawn(false, 4.0); hud.light2("shop", 4.0); });
    pad(4.7, "◀", () => hud.light2("inventory", 4.7));
    pad(5.3, "◀", () => hud.light2("loadout", 5.3));
    pad(6.0, "▶", () => hud.light2("inventory", 6.0));
    pad(6.5, "▶", () => hud.light2("shop", 6.5));
    pad(7.0, "▶", () => hud.light2("gamemodes", 7.0));
    pad(7.5, "▶", () => hud.light2("pass", 7.5));
    S.caption(4.0, "D-pad along the bar", "▲ goes back to SPAWN", 3.8);
    pad(8.3, "▲", () => { hud.hoverSpawn(true, 8.3); });
    K.at(8.8, () => hud.light2("loadout", 8.8));
    pad(9.2, "▶", () => { hud.hoverSpawn(false, 9.2); hud.hoverSquare("invite", true); });
    pad(10.0, "▲", () => { hud.hoverSquare("invite", false); hud.hoverCancel(true); });
    S.caption(10.0, "▲ from the party + reaches the bar's ✖", "A cancels (live D18)", 2.0);
    pad(10.8, "A", () => { hud.cancel(10.8); hud.hoverCancel(false); hud.hoverSquare("invite", true); });
    pad(11.8, "◀", () => { hud.hoverSquare("invite", false); hud.hoverSpawn(true, 11.8); });
    pad(12.6, "◀", () => { hud.hoverSpawn(false, 12.6); hud.hoverAdd("coins", true); });
    pad(13.3, "▼", () => { hud.hoverAdd("coins", false); hud.hoverAdd("gems", true); });
    pad(14.0, "A", () => hud.pressAdd("gems", 14.0));
    S.caption(12.6, "◀ from SPAWN: coins +, ▼ gems +", "", 2.6);
    pad(15.0, "▶", () => { hud.hoverAdd("gems", false); hud.hoverSpawn(true, 15.0); });
    pad(15.6, "▲", () => { hud.hoverSpawn(false, 15.6); hud.tbHover("settings", 15.6); });
    S.caption(15.6, "▲ from SPAWN reaches the top bar's gear", "A opens it, ◀ ▶ move along it, B closes it", 3.6);
    pad(16.3, "A", () => hud.tbPress("settings", 16.3));
    pad(16.9, "◀", () => hud.tbHover("settings", 16.9));
    pad(17.5, "◀", () => hud.tbHover("news", 17.5));
    pad(18.1, "◀", () => hud.tbHover("daily", 18.1));
    pad(18.8, "B", () => { hud.tbClose(18.8); hud.tbHover(null, 18.8); });
  });

  // ---------------------------------------------------------------- 7. phone (19.5:9, touch layout)
  demo("phone", 18.6, (S) => {
    const W = 1920, Hh = 886, y0 = (1080 - Hh) / 2;
    const hud = new LobbyHud(S.stage, { device: "phone", y: y0, W, H: Hh, pt: W / 844, rest: false });
    badges0(hud); ticks(hud, 0.5, 16);
    S.cursor.touch(true);
    K.at(0.3, () => hud.open(0.3));
    S.caption(0.4, "Phone, 844 × 390 pt: the touch layout (★ D12)", "bottom ×1.5 · coins ×1.4 · bar ×1.25 · players ×2 · status = ping + FPS", 2.6);
    K.at(3.0, () => hud.showHits(true));
    S.caption(3.0, "Every touch area is at least 44 pt", "dashed here, invisible in game · JUMP (bottom right) is the lobby walk's", 1.9);
    K.at(4.9, () => hud.showHits(false));
    S.tap(5.6, () => hud.at("arrow"), () => hud.toggleList(5.6), 500);
    S.caption(5.6, "Players start tucked away on phones: tap ◀", "(D8)", 1.6);
    S.tap(7.4, () => hud.at("arrow"), () => hud.toggleList(7.4), 500);
    S.tap(8.6, () => hud.at("invite"), () => hud.pressSquare("invite", 8.6, true), 500);
    S.caption(8.6, "Tap = press; the light jumps to the tab you tap", "no hover on touch", 1.5);
    S.tap(10.0, () => hud.at("tb_gear"), () => hud.tbPress("settings", 10.0), 600);
    S.caption(10.0, "The top bar on a phone: ×2.4, buttons 44 pt apart", "tap the gear to open it", 1.9);
    S.tap(11.2, () => hud.at("tb_news"), () => { hud.tbHover("news", 11.2); hud.tbPress("news", 11.2); }, 500);
    K.at(12.6, () => hud.tbHover(null, 12.6));
    S.caption(11.2, "A tap shows the name for a moment", "News isn't built yet: Soon!", 1.6);
    S.tap(12.9, () => hud.at("tb_close"), () => hud.tbPress("close", 12.9), 500);
    S.tap(14.0, () => hud.at("gamemodes"), () => hud.pressTab("gamemodes", 14.0), 600);
    K.at(14.15, () => hud.showMenu(14.15, "gamemodes_phone"));
    S.caption(14.2, "Menus as today (the minimal phone layout, stand-in)", "", 1.6);
    S.tap(15.9, [520, y0 + 223], () => hud.hideMenu(15.9), 500);
    K.at(16.3, () => hud.light2("loadout", 16.3));
    S.caption(16.4, "Tap = press; the light jumps to the tab you tap", "no hover on touch", 1.8);
  }, true);

  // ---------------------------------------------------------------- still: the Matching Bar on a phone (×1.25), searching
  demo("phonebar", 1, (S) => {
    const W = 1920, Hh = 886, y0 = (1080 - Hh) / 2;
    const hud = new LobbyHud(S.stage, { device: "phone", y: y0, W, H: Hh, pt: W / 844 });
    badges0(hud); ticks(hud, 0, 1);
    K.at(0, () => { hud.search(-100, "1V1"); hud.setClock(0, 12); hud.mm.frozen = 12; hud.mm.landAt = -100; });
  }, true);

  // ---------------------------------------------------------------- check: the frame as drawn (for the Figma diff)
  demo("figmacheck", 1, (S) => {
    const hud = new LobbyHud(S.stage, { bg: "figma", topbar: false, coins: 999999, gems: 999999, curScale: 1,
      roster: [["LiamBorn", 10], ["LiamBorn ", 10], ["LiamBorn  ", 10, true], ["LiamBorn   ", 10], ["LiamBorn    ", 10]] });
    hud.maxPlayers = 25; hud.countOverride = 25;
    hud.badgeDim = true;
    K.at(0, () => { ["loadout", "inventory", "shop", "gamemodes", "pass"].forEach((k) => hud.badge(k, 2, -100)); hud.search(-100, "1V1"); hud.setClock(0, 45); hud.mm.frozen = 45; hud.mm.landAt = -100; hud.roster.forEach((r) => (r.name = "LiamBorn")); });
  });

  // ---------------------------------------------------------------- 8. scaling: the same HUD on every screen
  demo("scaling", 16.2, (S) => {
    const back = document.createElement("div"); back.className = "hp-backdrop"; S.stage.appendChild(back);
    const label = (x, y, a, b) => { const e = document.createElement("div"); e.className = "hp-devlabel"; e.innerHTML = `${a}<small>${b}</small>`; Object.assign(e.style, { left: x + "px", top: y + "px" }); S.stage.appendChild(e); return e; };
    const grid = [
      { x: 60, y: 60, W: 800, H: 450, device: "pc", a: "PC 16:9", b: "as designed, scale = height ÷ 1080" },
      { x: 900, y: 75, W: 960, H: 411, device: "pc", a: "Ultrawide 21:9", b: "corners spread, centre stays" },
      { x: 60, y: 600, W: 460, H: 345, device: "tablet", pt: 345 / 768, a: "Tablet 4:3 · touch", b: "as designed + 44 pt touch areas" },
      { x: 560, y: 600, W: 760, H: 351, device: "phone", pt: 760 / 844, a: "Phone 19.5:9 · touch", b: "the touch layout (★ D12)" },
      { x: 1360, y: 600, W: 500, H: 281, device: "tv", a: "Console / TV", b: "TV-safe area, ×1.12 (D13)" },
    ];
    const huds = grid.map((g) => {
      const fr = document.createElement("div"); fr.className = "hp-device"; Object.assign(fr.style, { left: g.x + "px", top: g.y + "px", width: g.W + "px", height: g.H + "px" }); S.stage.appendChild(fr);
      const h = new LobbyHud(fr, { W: g.W, H: g.H, device: g.device, pt: g.pt, rest: false });
      badges0(h);
      label(g.x, g.y + g.H + 14, g.a, g.b);
      return { h, fr };
    });
    huds.forEach(({ h }) => K.at(0.3, () => h.open(0.3)));
    // then each one full screen
    const full = [
      { W: 1920, H: 1080, device: "pc", tag: "PC 16:9 · 1920 × 1080" },
      { W: 1920, H: 823, device: "pc", tag: "Ultrawide 21:9 · 2520 × 1080" },
      { W: 1440, H: 1080, device: "tablet", pt: 1080 / 768, tag: "Tablet 4:3 · 1024 × 768 pt" },
      { W: 1920, H: 886, device: "phone", pt: 1920 / 844, tag: "Phone 19.5:9 · 844 × 390 pt" },
      { W: 1920, H: 1080, device: "tv", tag: "Console / TV · 1920 × 1080" },
    ];
    const views = full.map((f) => {
      const wrap = document.createElement("div"); Object.assign(wrap.style, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", background: "#000", display: "none" }); S.stage.appendChild(wrap);
      const h = new LobbyHud(wrap, { x: (1920 - f.W) / 2, y: (1080 - f.H) / 2, W: f.W, H: f.H, device: f.device, pt: f.pt, rest: true });
      badges0(h); h.visible = false;
      return { wrap, h, f };
    });
    const T0 = 3.6, D = 2.5;
    K.at(T0, () => huds.forEach(({ h }) => (h.visible = false)));
    views.forEach((v, i) => {
      K.at(T0 + i * D, () => { views.forEach((w) => { w.wrap.style.display = "none"; w.h.visible = false; }); v.wrap.style.display = "block"; v.h.visible = true; });
      S.tag(T0 + i * D, v.f.tag, D - 0.05);
      if (v.f.device === "tv") { K.at(T0 + i * D + 0.1, () => v.h.showSafe(true)); }
      if (v.f.device === "phone") { K.at(T0 + i * D + 0.1, () => v.h.toggleList(T0 + i * D + 0.1)); }
    });
    S.caption(0.4, "The same HUD on every screen", "anchored to its edges: top-right, top-centre, bottom-centre, bottom-left", 3.0);
  }, true);
})();
