/* INKWAVE Lobby HUD motion preview — scenes.
   Each scene is a list of timed events; the state at time T is rebuilt by applying every event up to T, so any frame
   can be drawn on its own (recording, scrubbing, stills). */
"use strict";

const PLAYERS0 = [
  // name, wins, you
  ["matt766", 58], ["Yeti_og", 47], ["xX_SplatMaster2000_Xx", 41], ["Liam", 41, true], ["wild_spark", 22], ["levi", 15],
];

function baseState(F, T) {
  return {
    T, F, openAt: null, quickAt: null, exitAt: null, device: "pc",
    hovers: [], selects: [], presses: [], keys: [], bursts: [], sprays: [], nudges: [],
    spawn: { state: "ready", changedAt: -1e9 }, shineFrom: -1e9,
    coins: { value: 2229879, from: 2229879, changedAt: -1e9 },
    badges: Object.fromEntries(BUTTONS.map((b) => [b, { count: 2, from: 2, changedAt: -1e9 }])),
    players: PLAYERS0.map(([name, score, you], i) => ({
      name, score, you: !!you, slot: i, slotFrom: i, slotAt: -1e9, joinAt: -1e9, leaveAt: -1e9, scoreAt: -1e9, gone: false,
    })),
    maxRows: 6, notice: null, cover: null, vote: null,
  };
}

// ---------------------------------------------------------------------------------------------- reducer
function rerank(st, t) {
  const live = st.players.filter((r) => !r.gone);
  const order = live.slice().sort((a, b) => b.score - a.score || a.slot - b.slot);
  order.forEach((r, i) => {
    if (r.slot !== i) {
      const shown = r.slotAt > -1e8 ? lerp(r.slotFrom, r.slot, outCubic(clamp((t - r.slotAt) / 0.35, 0, 1))) : r.slot;
      r.slotFrom = shown; r.slot = i; r.slotAt = t;
    }
  });
}
const centreOf = (path) => { const p = part(path); return [p.ax, p.ay]; };
function addSpray(st, t, path, color, count, o = {}) {
  const [cx, cy] = o.at || centreOf(path);
  st.sprays.push({ t0: t, cx, cy, color, count, radius: o.radius || 50, seed: o.seed || Math.round(t * 1000) + count, o: o.kit || {} });
}
const EV = {
  open(st, e) {
    st.openAt = e.t;
    if (!st.F.motion) return;
    const hit = Kit.Presets.Splat.Hit * Kit.TimeScale;
    for (const b of BUTTONS) {
      const b0 = e.t + BTN_START[b];
      addSpray(st, b0 + hit, BTN(b) + ".Blob", BTN_INK[b], 4, { radius: 52, kit: { Size: [8, 16], Distance: [0.2, 0.6] } });
      addSpray(st, b0 + 0.62 + Kit.Presets.Dot.Hit * Kit.TimeScale, BTN(b) + ".Badge", BADGE_RED, 3, { radius: 14, kit: { Size: [5, 9], Distance: [0.3, 0.9] } });
    }
    const s0 = e.t + 0.46;
    st.bursts.push({ at: "SpawnBtn", t0: s0, cx: 952, cy: 838, size: 400, color: SPAWN_INK, art: "splat3", rot: 8 });
    addSpray(st, s0 + hit, "SpawnBtn.Blob", SPAWN_INK, 8, { radius: 150, kit: { Size: [12, 22], Squash: 0.5, Distance: [0.15, 0.45] } });
  },
  quick(st, e) { st.quickAt = e.t; },
  exit(st, e) { st.exitAt = e.t; },
  hover(st, e) { st.hovers.push({ path: e.path, from: e.t, to: e.to }); },
  select(st, e) { st.selects.push({ path: e.path, from: e.t, to: e.to }); },
  device(st, e) { st.device = e.device; },
  key(st, e) { st.keys.push({ path: e.key, t: e.t }); },
  press(st, e) {
    st.presses.push({ path: e.path, t: e.t, soon: !!e.soon });
    if (e.notice) st.notice = { t: e.t + 0.05, text: e.notice };
    if (!st.F.motion) return;
    const b = btnOf(e.path);
    if (b) {
      st.bursts.push({ at: b, t0: e.t, cx: part(BTN(b) + ".Blob").ax, cy: part(BTN(b) + ".Blob").ay, size: 200, color: BTN_INK[b], art: "splat2" });
      addSpray(st, e.t + 0.1, BTN(b) + ".Blob", BTN_INK[b], 5, { radius: 55, kit: { Size: [8, 15] } });
    } else if (/AddBtn$/.test(e.path)) {
      addSpray(st, e.t + 0.05, e.path, e.path.includes("Gems") ? INKS.Gem : INKS.Coin, 4, { radius: 26, kit: { Size: [6, 11] } });
    }
  },
  spawn(st, e) {
    // F / click / tap / X on SPAWN: the jelly presses, ink bursts, the title turns to SPAWNING..., the HUD leaves
    st.keys.push({ path: "F", t: e.t });
    st.presses.push({ path: "SpawnBtn", t: e.t });
    st.spawn = { state: "spawning", changedAt: e.t + 0.04 };
    st.exitAt = e.t + 0.28;
    st.cover = e.t + 0.9;
    if (!st.F.motion) return;
    st.bursts.push({ at: "SpawnBtn", t0: e.t, cx: 952, cy: 838, size: 400, color: SPAWN_INK, art: "splat1", rot: -6 });
    addSpray(st, e.t + 0.12, "SpawnBtn.Blob", SPAWN_INK, 10, { radius: 160, kit: { Size: [14, 26], Squash: 0.55, Distance: [0.2, 0.6] } });
  },
  coins(st, e) {
    st.coins = { from: st.coins.value, value: st.coins.value + e.add, changedAt: e.t };
    if (st.F.motion) addSpray(st, e.t + 0.1, "Currency.Coins.Icon", INKS.Coin, 5, { radius: 34, kit: { Size: [7, 13], Distance: [0.4, 1.1] } });
  },
  badge(st, e) {
    const bd = st.badges[e.btn];
    st.badges[e.btn] = { from: bd.count, count: e.to, changedAt: e.t };
    if (st.F.motion && e.to > bd.count) addSpray(st, e.t + 0.06, BTN(e.btn) + ".Badge", BADGE_RED, 3, { radius: 14, kit: { Size: [5, 9], Distance: [0.3, 0.9] } });
  },
  nudge(st, e) { st.nudges.push({ btn: e.btn, t: e.t }); },
  score(st, e) { const r = st.players.find((x) => x.name === e.name); r.score = e.value; r.scoreAt = e.t; rerank(st, e.t + 0.25); },
  leave(st, e) {
    const r = st.players.find((x) => x.name === e.name);
    r.leaveAt = e.t;
    if (st.T >= e.t + 0.45) { r.gone = true; rerank(st, e.t + 0.45); }
  },
  join(st, e) {
    const live = st.players.filter((x) => !x.gone);
    const r = { name: e.name, score: e.value, you: false, slot: live.length, slotFrom: live.length, slotAt: -1e9, joinAt: e.t, leaveAt: -1e9, scoreAt: -1e9, gone: false };
    st.players.push(r);
    rerank(st, e.t);
  },
  shineFrom(st, e) { st.shineFrom = e.t; },
  vote(st, e) { st.vote = { at: e.t, secs: e.secs }; },
};

// ---------------------------------------------------------------------------------------------- scenes
const CURSOR_Y = 1000;
const LOBBY_SCENES = {
  open: {
    title: "Opening the lobby", dur: 7.5, start: "hidden",
    events: [{ t: 0.3, ev: "open" }, { t: 5.2, ev: "nudge", btn: "ShopBtn" }],
    captions: [
      { at: 0.35, until: 3.0, text: "The hotbar lands from the middle out, then SPAWN, then the sides" },
      { at: 3.6, until: 7.3, text: "At rest only SPAWN moves: it breathes, its bubbles bob, a shine every 2 s" },
    ],
    beats: [[0.3, "plate rises"], [0.42, "hotbar, middle out"], [0.76, "SPAWN lands"], [0.86, "coins"], [0.92, "players"], [3.6, "idle"], [5.2, "badge nudge"]],
  },
  hover: {
    title: "Hover, press & gamepad", dur: 18, start: "rest",
    events: [
      { t: 0, ev: "shineFrom" },
      { t: 0.75, ev: "hover", path: BTN("LoadoutBtn"), to: 2.15 },
      { t: 2.25, ev: "hover", path: BTN("InventoryBtn"), to: 3.45 },
      { t: 3.55, ev: "hover", path: BTN("ShopBtn"), to: 4.95 },
      { t: 5.05, ev: "hover", path: BTN("GamemodesBtn"), to: 6.65 },
      { t: 5.8, ev: "press", path: BTN("GamemodesBtn"), soon: true, notice: "Game modes - coming soon" },
      { t: 6.75, ev: "hover", path: BTN("PassBtn"), to: 7.75 },
      { t: 8.25, ev: "hover", path: "Currency.Coins.AddBtn", to: 9.75 },
      { t: 8.9, ev: "press", path: "Currency.Coins.AddBtn", soon: true, notice: "Buying coins - coming soon" },
      { t: 10.25, ev: "hover", path: "SpawnBtn", to: 12.9 },
      { t: 13.6, ev: "device", device: "gamepad" },
      { t: 13.7, ev: "select", path: "SpawnBtn", to: 15.1 },
      { t: 15.1, ev: "select", path: BTN("ShopBtn"), to: 15.9 },
      { t: 15.9, ev: "select", path: BTN("GamemodesBtn"), to: 16.7 },
      { t: 16.7, ev: "select", path: BTN("PassBtn"), to: 18.1 },
    ],
    cursor: [[0, 1560, 1100], [0.75, 604, CURSOR_Y], [2.05, 604, CURSOR_Y], [2.3, 782, CURSOR_Y], [3.35, 782, CURSOR_Y], [3.6, 960, CURSOR_Y],
      [4.85, 960, CURSOR_Y], [5.1, 1138, CURSOR_Y], [6.55, 1138, CURSOR_Y], [6.8, 1316, CURSOR_Y], [7.65, 1316, CURSOR_Y], [8.3, 60, 1028],
      [9.65, 60, 1028], [10.3, 952, 846], [12.8, 952, 846], [13.5, 1300, 600]],
    clicks: [5.8, 8.9],
    cursorUntil: 13.5,
    captions: [
      { at: 0.8, until: 3.3, text: "Hover: the button lifts, its jelly wobbles, bubbles drift out, the title turns yellow" },
      { at: 5.8, until: 7.4, text: "A \"coming soon\" button wobbles and says so, as today" },
      { at: 8.3, until: 9.7, text: "The + buttons pop and turn their + on hover" },
      { at: 10.3, until: 12.9, text: "SPAWN on hover: the drops underneath keep dripping" },
      { at: 13.6, until: 17.8, text: "Gamepad: the selection gets the same look (SPAWN drips too), SPAWN's hint shows X" },
    ],
    beats: [[0.75, "Loadout"], [3.55, "Shop"], [5.8, "soon"], [8.25, "coins +"], [10.25, "SPAWN drips"], [13.7, "gamepad"]],
  },
  events: {
    title: "Coins, badges & players", dur: 13, start: "rest",
    events: [
      { t: 0, ev: "shineFrom" },
      { t: 0.8, ev: "coins", add: 500 },
      { t: 3.0, ev: "badge", btn: "PassBtn", to: 3 },
      { t: 4.8, ev: "badge", btn: "LoadoutBtn", to: 0 },
      { t: 6.5, ev: "score", name: "Liam", value: 42 },
      { t: 8.6, ev: "leave", name: "levi" },
      { t: 10.2, ev: "join", name: "cosmicfox", value: 9 },
    ],
    captions: [
      { at: 0.8, until: 2.7, text: "+500 coins: the coin spins, the number rolls up, gold drops" },
      { at: 3.0, until: 4.6, text: "Something new: the badge's number stamps" },
      { at: 4.8, until: 6.3, text: "Seen: the badge dries away" },
      { at: 6.5, until: 8.4, text: "You won: your yellow row moves up" },
      { at: 8.6, until: 10.0, text: "A player leaves" },
      { at: 10.2, until: 12.7, text: "A player joins" },
    ],
    beats: [[0.8, "+500 coins"], [3.0, "new badge"], [4.8, "badge seen"], [6.5, "rank up"], [8.6, "leave"], [10.2, "join"]],
  },
  drip: {
    title: "SPAWN hover drip", dur: 7.5, start: "rest",
    events: [{ t: 0, ev: "shineFrom" }, { t: 0.75, ev: "hover", path: "SpawnBtn", to: 5.9 }],
    cursor: [[0, 1320, 620], [0.75, 952, 846], [5.85, 952, 846], [6.6, 1320, 600]],
    cursorUntil: 7.5,
    captions: [
      { at: 0.8, until: 5.8, text: "Hovering SPAWN: the drops underneath drip the whole time, one about every 0.7 s" },
      { at: 5.95, until: 7.4, text: "Off SPAWN: the drops spring back" },
    ],
    beats: [[0.75, "hover"], [1.4, "first drop lets go"], [2.1, "second drop"], [5.9, "leave"]],
  },
  spawn: {
    title: "SPAWN", dur: 6, start: "rest",
    events: [{ t: 0, ev: "shineFrom" }, { t: 1.2, ev: "spawn" }],
    captions: [
      { at: 1.2, until: 2.1, text: "F: SPAWN punches, ink bursts, the lobby HUD dries away" },
      { at: 2.25, until: 5.8, text: "then today's deploy splatter (unchanged; sketched here)" },
    ],
    beats: [[1.2, "press F"], [1.48, "HUD dries"], [2.1, "deploy splatter"]],
  },
  back: {
    title: "Back from a menu", dur: 4.5, start: "hidden",
    events: [{ t: 0.5, ev: "quick" }],
    captions: [{ at: 0.55, until: 3.6, text: "Back from the Shop or Loadout: a quick pop with no splats, so menus feel instant" }],
    beats: [[0.5, "quick pop"]],
  },
  vote: {
    title: "Map vote", dur: 6, start: "rest",
    events: [
      { t: 0, ev: "shineFrom" }, { t: 0.6, ev: "vote", secs: 15 }, { t: 0.6, ev: "device", device: "gamepad" },
      { t: 0.75, ev: "select", path: BTN("GamemodesBtn"), to: 6.5 },
    ],
    captions: [{ at: 0.6, until: 5.8, text: "Map vote: Gamemodes turns into Vote, its badge counts the seconds, the selection starts on it" }],
    beats: [[0.6, "vote opens"], [1.6, "seconds stamp"]],
  },
};

function lobbyStateAt(scene, T, F) {
  const st = baseState(F, T);
  if (scene.start === "hidden" && F.motion) { st.openAt = 1e9; } // nothing shown until the open / quick event
  if (scene.start === "hidden" && !F.motion) { /* today: the screen just appears with the event */ }
  for (const e of scene.events) if (e.t <= T) EV[e.ev](st, e);
  if (st.openAt === 1e9) { st.openAt = null; if (st.quickAt === null) st.quickAt = 1e9; } // hidden until it opens
  if (scene.start === "hidden" && !F.motion) {
    const first = scene.events.find((e) => e.ev === "open" || e.ev === "quick");
    st.hiddenUntil = first ? first.t : 0;
  }
  return st;
}
