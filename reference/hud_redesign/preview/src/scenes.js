/* INKWAVE Gameplay HUD redesign preview — scenes.
   Each scene is a list of timed game events; the state at time T is rebuilt by applying every event up to T, so any
   frame can be drawn on its own (recording, scrubbing, stills). */
"use strict";

const PLAYERS = [
  // name, team, starting kills, avatar
  ["matt766", "enemy", 9], ["Yeti_og", "mine", 8], ["theRealSanti", "enemy", 7], ["Liam", "mine", 6, true],
  ["wild_spark", "mine", 5], ["levi", "enemy", 4], ["Salty_Alt", "mine", 4], ["rainBanana16", "enemy", 3],
  ["cosmicfox", "mine", 2], ["redmoon", "enemy", 1],
];

function baseState(F, T, opts = {}) {
  const roster = PLAYERS.map(([name, team, kills, local], i) => ({
    name, team, kills: opts.zeroKills ? 0 : kills, avatar: name, local: !!local, alive: true,
    deadAt: -1e9, aliveAt: -1e9, punchAt: -1e9, slot: i, slotFrom: i, slotAt: -1e9,
  }));
  // intro order: from the middle of the bar outward
  const cardOrder = [8, 6, 4, 2, 0, 1, 3, 5, 7, 9];
  return {
    T, F, goal: "FIRST TO 100!", modeName: "TEAM DEATHMATCH",
    clock: { at: 0, value: opts.clock === undefined ? 196 : opts.clock }, timeLeft: 0,
    scores: { L: opts.scores ? opts.scores[0] : 25, R: opts.scores ? opts.scores[1] : 24 },
    scoreAt: { L: -1e9, R: -1e9 }, leadShineAt: { L: -1e9, R: -1e9 },
    clockPunchAt: -1e9, countdownOn: false, countdownAt: -1e9,
    roster, cardOrder,
    feed: [], banner: null, callout: null, prompt: null,
    shots: [], hits: [], killAt: -1e9,
    mag: { frac: 1, shownAt: -1e9, lastShotAt: -1e9, reloadAt: -1e9, reloadDur: 1.6, reloadFrom: 0 },
    health: { frac: opts.hp === undefined ? 1 : opts.hp, max: 200, hitAt: -1e9, ghostFrom: 1, healAt: -1e9, healDur: 1, healFrom: 1, healTo: 1 },
    abilities: [
      { readyAt: -1e9, usedAt: -1e9, cdStart: -1e9, cdDur: 5, chargeReadyAt: opts.specialAt },
      { readyAt: -1e9, usedAt: -1e9, cdStart: -1e9, cdDur: 5 },
      { readyAt: -1e9, usedAt: -1e9, cdStart: -1e9, cdDur: 5 },
    ],
    weapon: { active: 0, prev: 0, switchAt: -1e9 },
    guns: ["InkAK", "InkPistol", "InkGrenade"],
    keys: {}, grenade: { ok: true, changedAt: -1e9 }, grenadeThrowAt: -1e9,
    points: [], dmg: [], arrows: [], enemyInk: null, sprays: [],
    intro: null, dryAt: null, relandAt: null, wipe: null, caption: null,
  };
}

// ---------------------------------------------------------------------------------------------- reducer
const who = (st, name) => st.roster.find((e) => e.name === name);
function rerank(st, t) {
  const order = st.roster.slice().sort((a, b) => b.kills - a.kills || a.slot - b.slot);
  order.forEach((e, i) => {
    if (e.slot !== i) { e.slotFrom = e.slot; e.slot = i; e.slotAt = t; }
  });
}
const SCORE_BOX_C = { L: [727, 70], R: [1190, 70] };
const EV = {
  intro(st, e) { st.intro = e.t; },
  clock(st, e) { st.clock = { at: e.t, value: e.value }; },
  feedOld(st, e) { st.feed.push({ killer: e.killer, kTeam: e.kTeam, gun: e.gun, victim: e.victim, vTeam: e.vTeam, at: e.t, mine: false }); const v = who(st, e.victim); if (v) { v.alive = false; v.deadAt = -1e9; } },
  shots(st, e) {
    for (let i = 0; i < e.n; i++) {
      const t = e.t + i * e.every;
      if (t > st.T) break;
      st.shots.push(t);
      st.mag.frac = Math.max(0, st.mag.frac - 1 / 30);
      const lastUse = Math.max(st.mag.lastShotAt, st.mag.reloadAt + st.mag.reloadDur);
      if (st.mag.shownAt < -1e8 || t - lastUse > 2.45) st.mag.shownAt = t;
      st.mag.lastShotAt = t;
    }
  },
  dmgOn(st, e) {
    // a damage number on one enemy (world space): hits = [[t, value, gold?]...]
    st.dmg.push({ x: e.x, y: e.y, hits: e.hits.map(([t, v, gold]) => ({ t: e.t + t, v, gold })), killAt: e.killAt === undefined ? undefined : e.t + e.killAt });
    for (const [t] of e.hits) if (e.t + t <= st.T) st.hits.push(e.t + t);
  },
  kill(st, e) {
    // someone splats someone: feed row, roster, score, and — when it's you — the reticle, points and banner
    const k = who(st, e.killer), v = who(st, e.victim);
    st.feed.push({ killer: e.killer, kTeam: k.team, gun: e.gun, victim: e.victim, vTeam: v.team, at: e.t, mine: k.local });
    st.feed.forEach((r, i, arr) => { r._slotAt = e.t; });
    v.alive = false; v.deadAt = e.t; v.killerTeam = k.team;
    k.kills += 1; k.punchAt = e.t;
    rerank(st, e.t);
    const side = k.team === "mine" ? "L" : "R";
    const before = st.scores.L - st.scores.R;
    st.scores[side] += 1; st.scoreAt[side] = e.t;
    const after = st.scores.L - st.scores.R;
    if (Math.sign(before) !== Math.sign(after) && after !== 0) st.leadShineAt[after > 0 ? "L" : "R"] = e.t + 0.3;
    {
      // live today (GameplayScreen._stepSplats): 6 droplets off the score box, 4 off the scorer's card
      const [cx, cy] = SCORE_BOX_C[side];
      st.sprays.push({ t0: e.t, cx, cy, radius: 181 * 0.45, color: k.team === "mine" ? INK.mine : INK.enemy, count: 6, o: { Distance: [0.15, 0.55], Size: [10, 22] }, seed: 11 + st.sprays.length });
      const ks = k.slot;
      st.sprays.push({ t0: e.t, cx: CARD_X[ks] + 53, cy: 197, radius: 106 * 0.45, color: k.team === "mine" ? INK.mine : INK.enemy, count: 4, o: { Distance: [0.1, 0.45], Size: [8, 16] }, seed: 23 + st.sprays.length });
    }
    if (st.F.motion) {
      // new: the splatted player's card throws droplets in the splatter's ink
      const vs = v.slot;
      st.sprays.push({ t0: e.t + 0.05, cx: CARD_X[vs] + 53, cy: 197, radius: 106 * 0.4, color: k.team === "mine" ? INK.mine : INK.enemy, count: 4, o: { Distance: [0.1, 0.5], Size: [7, 14] }, seed: 41 + st.sprays.length });
    }
    if (k.local) {
      st.killAt = e.t;
      st.points.push({ at: e.t, vTeam: v.team, rows: e.rows || [{ pts: 5, label: "Eliminated " + e.victim }] });
      if (e.banner) {
        if (st.banner && e.t - st.banner.at < 2.6) st.banner.chainAt = e.t, st.banner.title = e.banner;
        else st.banner = { title: e.banner, at: e.t, chainAt: -1e9 };
        st.sprays.push({ t0: e.t + 0.1, cx: 960, cy: 372, radius: 215, color: [150, 230, 40], count: 8, o: { Distance: [0.1, 0.35], Size: [12, 22], Squash: 0.34 }, seed: 77 });
      }
    }
  },
  respawn(st, e) { const p = who(st, e.name); p.alive = true; p.aliveAt = e.t; },
  reload(st, e) { st.mag.reloadAt = e.t; st.mag.reloadDur = e.dur; st.mag.reloadFrom = st.mag.frac; if (st.T >= e.t + e.dur) st.mag.frac = 1; st.mag.shownAt = st.mag.shownAt > -1e8 ? st.mag.shownAt : e.t; },
  hit(st, e) {
    const h = st.health;
    const now = h.frac;
    h.ghostFrom = Math.max(h.hitAt > -1e9 && e.t - h.hitAt < 0.6 ? h.ghostFrom : now, now);
    h.frac = Math.max(0, now - e.dmg / h.max);
    h.hitAt = e.t;
    st.arrows.push({ at: e.t, angle: e.angle, color: e.color || INK.enemy, k: Math.min(1, e.dmg / 60) });
  },
  heal(st, e) { const h = st.health; h.healAt = e.t; h.healDur = e.dur; h.healFrom = h.frac; h.healTo = e.to; if (st.T >= e.t + e.dur) h.frac = e.to; else h.frac = e.to; },
  special(st, e) {
    const a = st.abilities[0]; a.readyAt = e.t; a.chargeReadyAt = e.t;
    st.prompt = { text: "Special Ability! Press F", at: e.t + 0.1, until: e.t + 20, shine: true };
    if (st.F.motion) st.sprays.push({ t0: e.t, cx: (st.F.abilities ? 960 + (778.5 - 960) * 0.85 : 778.5), cy: st.F.abilities ? 1042 - (1042 - 967) * 0.85 : 967, radius: 70, color: WHITE, count: 5, o: { Distance: [0.2, 0.6], Size: [8, 15] }, seed: 91 });
  },
  useSpecial(st, e) {
    const a = st.abilities[0]; a.usedAt = e.t; a.cdStart = e.t + 0.08; a.cdDur = e.cd || 5; a.readyAt = -1e9;
    a.chargeReadyAt = e.t + 34; // the special recharges from empty after the 5 s lock
    if (st.prompt) st.prompt.until = Math.min(st.prompt.until, e.t);
    st.keys.F = { at: e.t, dur: 0.14 };
  },
  lockAll(st, e) { for (const a of st.abilities) { a.cdStart = e.t; a.cdDur = e.dur; a.readyAt = -1e9; } st.abilities[0].chargeReadyAt = e.specialAt; },
  readyAll(st, e) { for (const a of st.abilities.slice(1)) a.readyAt = e.t; },
  weapon(st, e) { st.weapon = { active: e.slot, prev: st.weapon.active, switchAt: e.t }; },
  key(st, e) { st.keys[e.key] = { at: e.t, dur: e.dur || 0.14 }; },
  grenade(st, e) { st.keys.G = { at: e.t, dur: 0.14 }; st.grenadeThrowAt = e.t; },
  grenadeOk(st, e) { st.grenade = { ok: e.ok, changedAt: e.t }; },
  enemyInk(st, e) { if (e.on) st.enemyInk = { on: e.t }; else if (st.enemyInk) st.enemyInk.off = e.t; },
  callout(st, e) { st.callout = { text: e.text, at: e.t }; st.clockPunchAt = e.t; },
  countdown(st, e) { st.countdownOn = true; st.countdownAt = e.t; },
  prompt(st, e) { st.prompt = { text: e.text, at: e.t, until: e.t + e.dur, shine: false }; },
  dry(st, e) { st.dryAt = e.t; },
  reland(st, e) { st.relandAt = e.t; },
  wipe(st, e) { st.wipe = { at: e.t, cover: e.cover || 1.2 }; },
  caption(st, e) { st.caption = e.t + (e.dur || 0) > st.T ? { text: e.text, at: e.t, until: e.t + e.dur } : null; },
  hp(st, e) { st.health.frac = e.frac; },
  flag(st, e) { st[e.key] = e.value; },
};
function stateAt(scene, T, F) {
  const st = baseState(F, T, scene.opts || {});
  for (const e of scene.events) {
    if (e.t > T) break;
    EV[e.type](st, e);
  }
  // the clock runs from its last set value
  st.timeLeft = st.clock.value - (T - st.clock.at);
  if (st.timeLeft <= 0) st.timeLeft = 0;
  return st;
}

// ---------------------------------------------------------------------------------------------- scenes
const ENEMY_X = 846, ENEMY_Y = 418; // the red-outlined enemy in the background capture
const sortEvents = (list) => list.sort((a, b) => a.t - b.t);
const SCENES = {
  intro: {
    title: "Match start", dur: 6.2, bg: "bg_third_person_1",
    opts: { zeroKills: true, scores: [0, 0], clock: 300, specialAt: 40 },
    events: sortEvents([
      { t: 0.35, type: "intro" },
      { t: 0.35, type: "flag", key: "clockHold", value: true },
      { t: 3.1, type: "prompt", text: "GO!", dur: 2.0 },
    ]),
  },
  fight: {
    title: "Firefight", dur: 19.0, bg: "bg_third_person_1",
    opts: { specialAt: 9.0 },
    events: sortEvents([
      { t: -2.6, type: "feedOld", killer: "Yeti_og", kTeam: "mine", gun: "InkSniper", victim: "rainBanana16", vTeam: "enemy" },
      { t: -1.2, type: "feedOld", killer: "theRealSanti", kTeam: "enemy", gun: "InkShotgun", victim: "cosmicfox", vTeam: "mine" },
      { t: 0.6, type: "shots", n: 15, every: 0.12 },
      { t: 0.6, type: "dmgOn", x: ENEMY_X, y: ENEMY_Y, hits: [[0.05, 22], [0.29, 22], [0.53, 22], [0.89, 22], [1.4, 44, true]], killAt: 1.8 },
      { t: 2.4, type: "kill", killer: "Liam", victim: "levi", gun: "InkAK", rows: [{ pts: 5, label: "Eliminated levi" }, { pts: 3, label: "Headshot" }] },
      { t: 2.9, type: "respawn", name: "rainBanana16" },
      { t: 3.15, type: "shots", n: 8, every: 0.11 },
      { t: 3.15, type: "dmgOn", x: ENEMY_X + 150, y: ENEMY_Y + 10, hits: [[0.05, 22], [0.27, 22], [0.49, 22], [0.71, 22], [0.82, 22]], killAt: 0.85 },
      { t: 4.0, type: "kill", killer: "Liam", victim: "redmoon", gun: "InkAK", banner: "Double Splat", rows: [{ pts: 5, label: "Eliminated redmoon" }, { pts: 5, label: "Dominating!" }] },
      { t: 4.7, type: "reload", dur: 1.6 },
      { t: 5.3, type: "kill", killer: "matt766", victim: "wild_spark", gun: "InkRPG" },
      { t: 5.9, type: "respawn", name: "cosmicfox" },
      { t: 6.6, type: "hit", dmg: 44, angle: -72 },
      { t: 6.95, type: "hit", dmg: 40, angle: -64 },
      { t: 7.3, type: "hit", dmg: 46, angle: -58 },
      { t: 7.75, type: "hit", dmg: 26, angle: 150 },
      { t: 8.1, type: "enemyInk", on: true },
      { t: 8.5, type: "respawn", name: "levi" },
      { t: 9.0, type: "special" },
      { t: 9.8, type: "enemyInk", on: false },
      { t: 10.2, type: "respawn", name: "redmoon" },
      { t: 11.0, type: "useSpecial", cd: 5 },
      { t: 11.6, type: "heal", to: 1.0, dur: 1.8 },
      { t: 12.0, type: "respawn", name: "wild_spark" },
      { t: 13.3, type: "weapon", slot: 1 },
      { t: 14.5, type: "grenade" },
      { t: 14.75, type: "grenadeOk", ok: false },
      { t: 15.4, type: "key", key: "V", dur: 0.18 },
      { t: 16.6, type: "grenadeOk", ok: true },
      { t: 17.3, type: "weapon", slot: 0 },
    ]),
  },
  clock: {
    title: "The clock", dur: 21.5, bg: "bg_third_person_2",
    opts: { clock: 63.2, scores: [61, 58], specialAt: 1e9 },
    events: sortEvents([
      { t: 3.2, type: "callout", text: "1 Minute Left!" },
      { t: 7.4, type: "clock", value: 32.6 },
      { t: 7.4, type: "caption", text: "skip to 0:32", dur: 1.4 },
      { t: 10.0, type: "callout", text: "30 Seconds Left!" },
      { t: 14.2, type: "clock", value: 11.4 },
      { t: 14.2, type: "caption", text: "skip to 0:11", dur: 1.4 },
      { t: 15.4, type: "countdown" },
    ]),
  },
  respawn: {
    title: "Splatted & respawn", dur: 12.0, bg: "bg_third_person_1",
    opts: { hp: 0.42, specialAt: 1e9 },
    events: sortEvents([
      { t: 0.7, type: "hit", dmg: 40, angle: 95 },
      { t: 1.05, type: "hit", dmg: 44, angle: 100 },
      { t: 1.1, type: "kill", killer: "theRealSanti", victim: "Liam", gun: "InkSniper" },
      { t: 1.15, type: "dry" },
      { t: 1.9, type: "caption", text: "your death screen plays here (unchanged)", dur: 4.3 },
      { t: 6.4, type: "wipe", cover: 1.25 },
      { t: 7.55, type: "respawn", name: "Liam" },
      { t: 7.55, type: "hp", frac: 1 },
      { t: 7.6, type: "reland" },
      { t: 7.6, type: "lockAll", dur: 5, specialAt: 1e9 },
    ]),
  },
};
