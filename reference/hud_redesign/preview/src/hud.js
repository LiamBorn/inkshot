/* INKWAVE Gameplay HUD redesign preview — the HUD itself.
   Positions are the live template's (StarterGui.UI.GameplayHUDScreen, dumped from Studio 2026-10-11) in 1920x1080
   design px. F (flags) switches each redesign change on or off, so "before" and "after" come from the same code. */
"use strict";

const REDESIGN = {
  labels: true,      // R2 goal / mode labels 37 -> 30 px tall: the scores and the clock lead
  keyPills: true,    // R1 the right key column sits on the same dark pills as the bottom key bar
  deadGrey: true,    // R3 a splatted player's whole card greys out (not just the photo)
  youRing: true,     // R3 your own card: white ring + a little bigger
  abilities: true,   // R2 ability plates x0.85 (the biggest dark blocks on screen)
  idleGuns: true,    // R3 guns not in hand: white at 60 % with a dark edge (were grey at 35 % see-through)
  feedMax: 4,        // R5 kill feed rows (5 today)
  scrims: true,      // R4 soft dark fades behind the top bar and the bottom row (white text over bright sky)
  grenadeState: true,// R3 "Grenade" greys out while you can't afford it (no notice)
  lowHp: true,       // R6 low health: number pulses + red ink edges
  motion: true,      // the new motion (entrances, reactions, keycaps); off = today's
};
const BEFORE = Object.assign({}, REDESIGN, {
  labels: false, keyPills: false, deadGrey: false, youRing: false, abilities: false, idleGuns: false,
  feedMax: 5, scrims: false, grenadeState: false, lowHp: false, motion: false,
});

const HEALTH_STOPS = [
  [0, [226, 40, 66]], [0.2, [244, 78, 52]], [0.4, [255, 150, 44]], [0.6, [250, 214, 64]], [0.8, [170, 232, 84]], [1, [96, 226, 118]],
];
function healthColor(f) {
  f = clamp(f, 0, 1);
  for (let i = 1; i < HEALTH_STOPS.length; i++) {
    const [a, ca] = HEALTH_STOPS[i - 1], [b, cb] = HEALTH_STOPS[i];
    if (f <= b) return mix(ca, cb, (f - a) / (b - a));
  }
  return HEALTH_STOPS[HEALTH_STOPS.length - 1][1];
}
const GOLD = [[0, [255, 232, 119]], [0.45, [255, 210, 58]], [1, [240, 165, 22]]];
const REDNUM = [[0, [253, 182, 186]], [0.5, [251, 71, 84]], [1, [235, 15, 35]]];
const GUN_NAMES = { InkAK: "Ink AK", InkPistol: "Ink Pistol", InkGrenade: "Ink Grenade", InkSniper: "Ink Sniper", InkShotgun: "Ink Shotgun", InkRPG: "Ink RPG", InkBurstRifle: "Ink Burst" };

// ---------------------------------------------------------------------------------------------- presence
/* Where each part is in its life: the match-start assembly (intro), the splat (dry) and the respawn (reland).
   Delays are real seconds after the cue; landings use the kit's presets at its TimeScale. */
const INTRO = {
  timer: [0.0, "Splat", 1], scoreL: [0.16, "Splat", 1], scoreR: [0.16, "Splat", -1], goal: [0.34, "Stamp", 1], mode: [0.34, "Stamp", -1],
  feed: [0.5, "Panel", 1], health: [0.56, "Panel", 1], ab0: [0.64, "Panel", 1], ab1: [0.72, "Panel", -1], ab2: [0.8, "Panel", 1],
  weapons: [0.7, "Panel", -1], keybar: [0.86, "Panel", 1], key0: [0.92, "Panel", -1], key1: [1.0, "Panel", -1], key2: [1.08, "Panel", -1],
  map: [0.96, "Panel", 1], reticle: [1.22, "Dot", 1], points: [0, "Panel", 1],
};
const ME_GROUP = { health: 0.0, ab0: 0.1, ab1: 0.16, ab2: 0.22, weapons: 0.06, keybar: 0.14, reticle: 0.0 };
function presence(st, key) {
  const T = st.T;
  let p = { s: 1, r: 0, a: 1 };
  if (st.intro !== null && st.F.motion) {
    const d = INTRO[key] || INTRO.card;
    const delay = key.startsWith("card") ? 0.4 + st.cardOrder[+key.slice(4)] * 0.05 : (d ? d[0] : 0);
    const preset = key.startsWith("card") ? "Dot" : d[1];
    const age = T - (st.intro + delay);
    if (age < Kit.landEnd(Kit.Presets[preset]) + 0.01) p = Kit.land(age, Kit.Presets[preset], key.startsWith("card") ? 1 : d[2]);
  }
  if (ME_GROUP[key] !== undefined && st.F.motion) {
    if (st.dryAt !== null && T >= st.dryAt && (st.relandAt === null || T < st.relandAt)) {
      const d = Kit.dry(T - st.dryAt - ME_GROUP[key] * 0.5);
      p = { s: p.s * d.s, r: p.r, a: p.a * d.a };
    }
    if (st.relandAt !== null && T >= st.relandAt) {
      const age = T - st.relandAt - ME_GROUP[key] * 1.6;
      const preset = key === "reticle" ? "Dot" : "Panel";
      if (age < Kit.landEnd(Kit.Presets[preset]) + 0.01) {
        const l = Kit.land(age, Kit.Presets[preset], key === "ab1" ? -1 : 1);
        p = { s: l.s, r: l.r, a: l.a };
      }
    }
  }
  return p;
}

// ---------------------------------------------------------------------------------------------- top bar
const SCORE_BOX = { L: [637.48, 9.40, 181.22, 122.06], R: [1099.6, 8.72, 181.22, 122.06] };
const SCORE_DRIPS = {
  L: [[64.6, 100.64], [119, 100.64], [134.64, 14.28], [6.8, 76.84]],
  R: [[8.16, 80.92], [69.36, 99.96], [112.88, 100.64], [136.68, 14.96]],
};
function drawScore(st, side) {
  const T = st.T, F = st.F;
  const [x, y, w, h] = SCORE_BOX[side];
  const color = side === "L" ? INK.mine : INK.enemy;
  const cx = x + w / 2, cy = y + h / 2;
  const at = st.scoreAt[side];
  const age = T - at;
  // the burst behind the box (the game's _stepSplats)
  if (at > -1e9) drawBurst(T, { t0: at, cx, cy, size: w * 1.25, color, art: side === "L" ? "splat2" : "splat4", rot: side === "L" ? -12 : 14 });
  const p = presence(st, side === "L" ? "scoreL" : "scoreR");
  const punch = Kit.punch(age, 1.12);
  pose(cx, cy, { s: p.s * punch, r: p.r, a: p.a }, () => {
    img(shade("score_plate", lighten(color, 0.08)), x, y, w, h);
    img("score_gloss", x + 2.04, y + 2.04, 177.14, 117.98);
    for (const [dx, dy] of SCORE_DRIPS[side]) img(shade("droplet", color), x + dx, y + dy, 10.88, 10.54);
    // lead change: one shine across the new leader's splat
    const ls = st.leadShineAt[side];
    if (F.motion && ls > -1e9) drawShine(T, { t0: ls, dur: 0.7, width: 0.18, strength: 0.7 }, shade("score_plate", lighten(color, 0.08)), x, y, w, h);
    // the number stamps on a point (from x1.5)
    let ns = 1;
    if (age >= 0 && age < Kit.landEnd(Kit.Presets.Stamp)) ns = Kit.land(age, Kit.Presets.Stamp, 1, 1.5).s;
    const tx = x + 29.11, ty = y + 35.33;
    around(tx + 61, ty + 26, ns, 0, 1, () => text(String(st.scores[side]), tx, ty, 122.07, 51.84, { stroke: 5.03, shadow: 3 }));
  });
}
function drawTimer(st) {
  const T = st.T, F = st.F;
  const x = 849.84, y = 9.40, w = 218.28, h = 121.72;
  const left = Math.max(0, st.timeLeft);
  const p = presence(st, "timer");
  let s = p.s;
  // the last 60 / 30 s marks punch the clock; the last 10 s stamp every second
  if (F.motion && st.clockPunchAt > -1e9) s *= Kit.punch(T - st.clockPunchAt, 1.1);
  const secs = Math.ceil(left - 1e-6);
  const urgent = left <= 10.0001 && left > 0;
  const secAge = urgent ? (Math.ceil(left) - left) : 1e9; // time since this second began
  pose(x + w / 2, y + h / 2, { s, r: p.r, a: p.a }, () => {
    img("timer_splat", x, y, w, h);
    if (F.motion && left <= 30) {
      // the clock's splat warms up toward red in the last 30 s, fully red in the last 10
      const heat = left <= 10 ? 0.55 + 0.15 * Math.max(0, 1 - secAge / 0.3) : 0.25 * (1 - (left - 10) / 20);
      img(flat("timer_splat", RED), x, y, w, h, heat * 0.9);
    }
    const label = `${Math.floor(secs / 60)}:${String(secs % 60).padStart(2, "0")}`;
    let ns = 1;
    if (F.motion && urgent && secAge < 0.72) ns = Kit.land(secAge, Kit.Presets.Stamp, 1, 1.4).s;
    around(872.47 + 86, 41.05 + 28, ns, 0, 1, () => text(label, 872.47, 41.05, 172.34, 57.02, { stroke: 5.03, shadow: 4, color: urgent && left <= 3.0001 ? [255, 120, 130] : WHITE }));
  });
}
function drawLabels(st) {
  const F = st.F;
  const h = F.labels ? 30 : 37;
  const gp = presence(st, "goal"), mp = presence(st, "mode");
  pose(462, 63.5, gp, () => text(st.goal, 301, 63.5 - h / 2 - (F.labels ? 0 : 0), 322, h, { align: "right", stroke: F.labels ? 3.2 : 3.6, shadow: 2 }));
  pose(1503, 63.5, mp, () => text(st.modeName, 1295, 64.5 - h / 2, 416, h, { align: "left", stroke: F.labels ? 3.2 : 3.6, shadow: 2 }));
}
const CARD_X = [425, 532, 639, 746, 853, 960, 1067, 1174, 1281, 1388];
function drawRoster(st) {
  const T = st.T, F = st.F;
  st.roster.slice().sort((a, b) => a.slot - b.slot).forEach((e) => {
    const i = e.slot;
    const mv = e.slotAt > -1e9 ? outCubic(clamp((T - e.slotAt) / 0.35, 0, 1)) : 1;
    const x = lerp(CARD_X[e.slotFrom], CARD_X[e.slot], mv), y = 144, w = 106, h = 106;
    const cx = x + w / 2, cy = y + h / 2;
    const color = e.team === "mine" ? INK.mine : INK.enemy;
    const p = presence(st, "card" + i);
    let s = p.s * Kit.punch(T - e.punchAt, 1.18);
    if (F.youRing && e.local) s *= 1.08;
    // death / respawn
    let grey = 0;
    if (!e.alive) grey = F.motion ? clamp((T - e.deadAt) / 0.25, 0, 1) : 1;
    else if (e.aliveAt > -1e9 && F.motion) { grey = 1 - clamp((T - e.aliveAt) / 0.3, 0, 1); s *= Kit.punch(T - e.aliveAt, 1.14); }
    const greyCard = F.deadGrey ? grey : 0;
    pose(cx, cy, { s, r: p.r, a: p.a }, () => {
      const base = mix(lighten(color, 0.1), [118, 116, 132], greyCard * 0.9);
      img(shade("card_base", base), x, y, w, h);
      img("card_gloss", x, y, w, h, 1 - greyCard * 0.5);
      // well + photo
      const wx = x + 31, wy = y + 30, ws = 45;
      ctx.save();
      ctx.beginPath(); ctx.arc(wx + ws / 2, wy + ws / 2, ws / 2 + 2.68, 0, Math.PI * 2); ctx.fillStyle = rgba(OUTLINE); ctx.fill();
      ctx.beginPath(); ctx.arc(wx + ws / 2, wy + ws / 2, ws / 2, 0, Math.PI * 2); ctx.clip();
      ctx.fillStyle = vgrad(wy, wy + ws, [[0, [11, 8, 22]], [1, [25, 20, 48]]]); ctx.fillRect(wx, wy, ws, ws);
      const photo = e.alive || grey < 1 ? "av_" + e.avatar : "av_" + e.avatar;
      img(photo, wx, wy, ws, ws);
      if (grey > 0) { ctx.globalAlpha *= 0.62 * grey; ctx.fillStyle = "rgb(60,58,74)"; ctx.fillRect(wx, wy, ws, ws); }
      ctx.restore();
      if (F.youRing && e.local) {
        ctx.beginPath(); ctx.arc(wx + ws / 2, wy + ws / 2, ws / 2 + 4.5, 0, Math.PI * 2);
        ctx.lineWidth = 3.4; ctx.strokeStyle = rgba(WHITE); ctx.stroke();
        ctx.beginPath(); ctx.arc(wx + ws / 2, wy + ws / 2, ws / 2 + 7.2, 0, Math.PI * 2);
        ctx.lineWidth = 2; ctx.strokeStyle = rgba(OUTLINE, 0.9); ctx.stroke();
      }
      // the X stamps in when splatted, dries when they're back
      if (!e.alive) {
        const age = T - e.deadAt;
        const xp = F.motion && age < Kit.landEnd(Kit.Presets.Stamp) ? Kit.land(age, Kit.Presets.Stamp, 1, 1.8) : { s: 1, r: 0, a: 1 };
        pose(x + 35 + 18.5, y + 34 + 18.5, xp, () => img("dead_x", x + 35, y + 34, 37, 37));
      } else if (e.aliveAt > -1e9 && F.motion && T - e.aliveAt < Kit.dryEnd()) {
        pose(x + 53.5, y + 52.5, Kit.dry(T - e.aliveAt), () => img("dead_x", x + 35, y + 34, 37, 37));
      }
      const tc = e.local ? YELLOW : WHITE;
      text("#" + (i + 1), x - 2, y + 1, 53, 24, { stroke: 2.33, shadow: 2, color: tc });
      text(String(e.kills), x + 30, y + 100, 53, 32, { stroke: 3.11, shadow: 2, color: tc });
    });
  });
}

// ---------------------------------------------------------------------------------------------- kill feed
function drawFeed(st) {
  const T = st.T, F = st.F;
  const rows = st.feed.filter((r) => r.at <= T).slice(-F.feedMax).reverse(); // newest on top
  const fp = presence(st, "feed");
  rows.forEach((r, slot) => {
    const age = T - r.at;
    const life = 6.0;
    let x = 1508, y = 96 + slot * 56;
    let alpha = fp.a;
    if (age < 1.2) x = springX(age, 1508 + 380 * 1.1, 1508);
    // rows step down smoothly when a newer one arrives
    const moved = r._slotAt && T - r._slotAt < 0.5 ? springX(T - r._slotAt, y - 56, y) : y;
    y = moved;
    if (age > life) alpha *= 1 - clamp((age - life) / 0.17, 0, 1);
    if (alpha <= 0.01) return;
    ctx.save(); ctx.globalAlpha *= alpha;
    panel(x, y, 380, 48, { r: 24, stroke: { w: 3 }, shadow: { dy: 4, spread: 6, a: 0.5 }, fill: vgrad(y, y + 48, [[0, [42, 34, 70], 0.5], [1, [21, 16, 41], 0.5]]) });
    img("feed_shine", x, y, 380, 48, 0.05);
    if (F.motion && age < 0.9) drawShine(T, { t0: r.at + 0.12, dur: 0.55, width: 0.2, strength: 0.55 }, "feed_shine", x, y, 380, 48);
    // the row's outline: yellow for your own splats, white otherwise
    rr(x + 2, y + 2, 376, 44, 22);
    ctx.lineWidth = r.mine ? 3 : 2; ctx.strokeStyle = r.mine ? rgba(YELLOW, 1) : rgba(WHITE, 0.5); ctx.stroke();
    // killer | gun | victim, centred as one group (GameplayScreen.feedGroup)
    const em = 27 / 1.21;
    const kw = textWidth(r.killer, em), vw = textWidth(r.victim, em);
    const gun = IMG["gun_" + r.gun];
    const gh = 30, gw = gun ? gun.width * gh / gun.height : 50;
    const total = kw + 10 + gw + 10 + vw;
    let gx = x + (380 - total) / 2;
    const kc = lighten(r.kTeam === "mine" ? INK.mine : INK.enemy, 0.25);
    const vc = lighten(r.vTeam === "mine" ? INK.mine : INK.enemy, 0.25);
    text(r.killer, gx, y + 10.5, kw, 27, { em, align: "left", stroke: 2.4, shadow: 2, color: kc });
    gx += kw + 10;
    if (gun) { img(silhouette("gun_" + r.gun, OUTLINE), gx + 2, y + 9 + 2, gw, gh, 0.55); img(gun, gx, y + 9, gw, gh); }
    gx += gw + 10;
    text(r.victim, gx, y + 10.5, vw, 27, { em, align: "left", stroke: 2.4, shadow: 2, color: vc });
    ctx.restore();
  });
}

// ---------------------------------------------------------------------------------------------- crosshair
function drawCrosshair(st) {
  const T = st.T, F = st.F;
  const p = presence(st, "reticle");
  const cx = 960, cy = 540;
  let s = 1, tint = null, glow = 0;
  for (const f of st.shots) { const a = T - f; if (a >= 0 && a < 0.09) s = Math.max(s, 1 + 0.07 * Math.sin(Math.PI * a / 0.09)); }
  for (const h of st.hits) { const a = T - h; if (a >= 0 && a < 0.16) { s = Math.max(s, 1 + 0.16 * Math.sin(Math.PI * a / 0.16)); glow = Math.max(glow, 1 - a / 0.16); } }
  if (st.killAt > -1e9) { const a = T - st.killAt; if (a >= 0 && a < 0.42) { tint = RED; s = Math.max(s, 1 + 0.26 * Math.sin(Math.PI * Math.min(1, a / 0.3))); glow = Math.max(glow, 1 - a / 0.42); } }
  if (!F.motion) { s = 1; tint = null; glow = 0; }
  pose(cx, cy, { s: p.s * s, r: 0, a: p.a }, () => {
    if (glow > 0) img(flat("reticle", tint || WHITE), 924 - 6, 504 - 6, 84, 84, glow * 0.5);
    img(tint ? flat("reticle", lighten(tint, 0.2)) : "reticle", 924, 504, 72, 72);
  });
  // magazine gauge (shown while firing / reloading, 2 s after)
  const m = st.mag;
  let ga = 0;
  if (m.shownAt > -1e9) {
    const lastUse = Math.max(m.lastShotAt, m.reloadAt + m.reloadDur);
    ga = clamp((T - m.shownAt) / 0.18, 0, 1);
    if (T > lastUse + 2) ga *= 1 - clamp((T - lastUse - 2) / 0.45, 0, 1);
  }
  if (ga > 0.01 && p.a > 0.01) {
    ctx.save(); ctx.globalAlpha *= ga * p.a;
    const x = 1000, y = 474, w = 21, h = 99;
    panel(x, y, w, h, { r: 10.5, stroke: { w: 1.92 }, fill: vgrad(y, y + h, [[0, [13, 10, 24]], [1, [27, 22, 49]]]) });
    let frac = magFrac(st);
    const low = frac < 0.25 && !(m.reloadAt <= T && T < m.reloadAt + m.reloadDur);
    let col = INK.mine;
    if (low) col = mix(INK.mine, RED, 0.5 + 0.5 * Math.sin(T * 9));
    const fh = Math.max(0, h * frac);
    if (fh > 0.5) {
      ctx.save(); rr(x, y, w, h, 10.5); ctx.clip();
      const fy = y + h - fh;
      rr(x, fy, w, fh, 10.5);
      ctx.fillStyle = vgrad(fy, y + h, [[0, col], [0.45, mix(col, BLACK, 0.08)], [1, mix(col, BLACK, 0.3)]]);
      ctx.fill();
      rr(x + 4, fy + 5, 4, Math.max(0, fh - 10), 2); ctx.fillStyle = rgba(WHITE, 0.4); ctx.fill();
      ctx.restore();
    }
    ctx.fillStyle = rgba(WHITE, 0.85); rr(x + 4, y + 17, 13, 2, 1); ctx.fill();
    ctx.restore();
  }
  // RELOADING
  if (m.reloadAt > -1e9 && T >= m.reloadAt && T < m.reloadAt + m.reloadDur + 0.2 && p.a > 0.01) {
    const age = T - m.reloadAt;
    const a = age > m.reloadDur ? 1 - (age - m.reloadDur) / 0.2 : 1;
    const ls = F.motion ? (age < Kit.landEnd(Kit.Presets.Stamp) ? Kit.land(age, Kit.Presets.Stamp, 1, 1.3).s : 1) : 1;
    around(960, 640, ls, 0, a, () => {
      text("RELOADING", 900, 624, 120, 28, { stroke: 2.6, shadow: 2 });
      rr(918, 656, 84, 6, 3); ctx.fillStyle = rgba(OUTLINE, 0.85); ctx.fill();
      rr(919, 657, 82 * clamp(age / m.reloadDur, 0, 1), 4, 2); ctx.fillStyle = rgba(WHITE); ctx.fill();
    });
  }
}
function magFrac(st) {
  const m = st.mag, T = st.T;
  if (m.reloadAt > -1e9 && T >= m.reloadAt && T < m.reloadAt + m.reloadDur) {
    const u = (T - m.reloadAt) / m.reloadDur;
    return lerp(m.reloadFrom, 1, smooth(u));
  }
  return m.frac;
}

// ---------------------------------------------------------------------------------------------- right side
const KEY_ROWS = [["Lobby", "L", 442], ["Settings", "K", 502], ["Inspect", "V", 562]];
function keyPress(st, key) {
  // 0..1: how far the cap is pushed in (held = 1, springs back over 0.12 s)
  const k = st.keys[key];
  if (!k || !st.F.motion) return 0;
  const T = st.T;
  if (T < k.at) return 0;
  if (T < k.at + k.dur) return clamp((T - k.at) / 0.04, 0, 1);
  return 1 - clamp((T - k.at - k.dur) / 0.12, 0, 1);
}
function drawControls(st) {
  const F = st.F;
  KEY_ROWS.forEach(([label, key, y], i) => {
    const p = presence(st, "key" + i);
    if (!F.keyPills) {
      pose(1802, y + 23, p, () => {
        const lb = label === "Inspect" ? [1610, 568] : [1598, y + 6];
        text(label, lb[0], y + 6, 230, 35, { align: "right", stroke: 3.3, shadow: 2 });
        keycap(1840, y, 46, 46, key, { press: keyPress(st, key) });
      });
      return;
    }
    // after: one dark pill per row, like the bottom key bar; label 28 px, cap 38 px
    const px = 1690, pw = 198, ph = 46, py = y;
    pose(px + pw / 2, py + ph / 2, p, () => {
      panel(px, py, pw, ph, { r: 23, stroke: { w: 3 }, shadow: { dy: 4, spread: 5, a: 0.45 }, inner: { w: 2, a: 0.1 }, fill: vgrad(py, py + ph, [[0, [42, 34, 70], 0.9], [1, [21, 16, 41], 0.9]]) });
      text(label, px + 14, py + 8, pw - 72, 30, { align: "right", stroke: 2.8, shadow: 2 });
      keycap(px + pw - 46, py + 5, 36, 36, key, { press: keyPress(st, key), shadowDy: 2.5 });
    });
  });
}
function drawWeapons(st) {
  const T = st.T, F = st.F;
  const p = presence(st, "weapons");
  const w = st.weapon;
  const slotY = (k) => 657 + 108 * k;
  // the plate slides to the gun in hand (Quint 0.2 s), the guns grow / shrink (Back 0.22 s), the name pops
  const su = clamp((T - w.switchAt) / 0.2, 0, 1);
  const hy = lerp(slotY(w.prev), slotY(w.active), outQuint(su));
  let enterX = 0;
  if (st.intro !== null && F.motion) { const a = T - (st.intro + INTRO.weapons[0]); enterX = a < 0 ? 400 : 400 * (1 - outQuart(clamp(a / 0.6, 0, 1))); }
  pose(1724, 816, { s: p.s, r: 0, a: p.a }, () => {
    ctx.save(); ctx.translate(enterX, 0);
    // highlight plate: the vertical plate art turned -90 degrees
    ctx.save(); ctx.translate(1564 + 160, hy + 51); ctx.rotate(-Math.PI / 2);
    img("weapon_plate", -51, -160, 102, 320); ctx.restore();
    if (F.motion && T - w.switchAt < 0.7 && w.switchAt > -1e9) drawShine(T, { t0: w.switchAt + 0.05, dur: 0.45, width: 0.22, strength: 0.35 }, platePic(), 1564, hy, 320, 102);
    st.guns.forEach((g, k) => {
      const active = k === w.active, was = k === w.prev;
      let gs;
      if (active) gs = lerp(0.85, 1, outBack(clamp((T - w.switchAt) / 0.22, 0, 1)));
      else if (was && w.prev !== w.active) gs = lerp(1, 0.85, outQuint(clamp((T - w.switchAt) / 0.22, 0, 1)));
      else gs = 0.85;
      const gx = 1641, gy = slotY(k) + 9, gw = 198, gh = 63;
      const gun = IMG["gun_" + g];
      if (gun) {
        const fit = Math.min(gw / gun.width, gh / gun.height) * (g === "InkGrenade" ? 1 : 1);
        const dw = gun.width * fit, dh = gun.height * fit;
        const dx = gx + (gw - dw) / 2, dy = gy + (gh - dh) / 2;
        around(gx + gw / 2, gy + gh / 2, gs, 0, 1, () => {
          if (active || F.idleGuns) {
            img(silhouette("gun_" + g, OUTLINE), dx + 2.5, dy + 3, dw, dh, active ? 0.55 : 0.5);
            img(gun, dx, dy, dw, dh, active ? 1 : 0.62);
          } else {
            img(silhouette("gun_" + g, OUTLINE), dx + 2, dy + 2.5, dw, dh, 0.18);
            img(flat("gun_" + g, [150, 150, 162]), dx, dy, dw, dh, 0.65);
          }
        });
      }
      const keyFlash = F.motion && active && T - w.switchAt < 0.5 && w.switchAt > -1e9 ? 1 - (T - w.switchAt) / 0.5 : 0;
      const kc = keyFlash > 0 ? mix(WHITE, YELLOW, keyFlash) : WHITE;
      const ka = active || F.idleGuns ? 1 : 0.85;
      text(String(k + 1), 1847, slotY(k) + 25, 29, 31, { stroke: 3.3, shadow: 2, color: kc, alpha: ka });
    });
    // the gun's name under it, stamped when you switch
    const nage = T - w.switchAt;
    const ns = F.motion && w.switchAt > -1e9 && nage < Kit.landEnd(Kit.Presets.Stamp) ? Kit.land(nage, Kit.Presets.Stamp, 1, 1.3).s : 1;
    const name = GUN_NAMES[st.guns[w.active]] || st.guns[w.active];
    around(1739, hy + 85, ns, 0, 1, () => text(name, 1634, hy + 71, 211, 28, { stroke: 3.3, shadow: 1 }));
    ctx.restore();
  });
}
let _plate = null;
function platePic() {
  if (_plate) return _plate;
  const c = canvasOf(320, 102), g = c.getContext("2d");
  g.translate(160, 51); g.rotate(-Math.PI / 2); g.drawImage(IMG.weapon_plate, -51, -160, 102, 320);
  return (_plate = c);
}
function drawKeyBar(st) {
  const T = st.T, F = st.F;
  const p = presence(st, "keybar");
  pose(1633.5, 1014, p, () => {
    const x = 1384, y = 989, w = 499, h = 50;
    panel(x, y, w, h, { r: 25, stroke: { w: 4 }, shadow: { dy: 6, spread: 8, a: 0.4 }, inner: { w: 2, a: 0.1, inset: 0 }, fill: vgrad(y, y + h, [[0, [42, 34, 70], 0.95], [1, [21, 16, 41], 0.95]]) });
    img("keybar_shine", x, y, w, h, 0.05);
    // Grenade: greys out while you can't afford it; a pop when it's back
    const g = st.grenade;
    let ga = 1, gs = 1;
    if (F.grenadeState) {
      const u = clamp((T - g.changedAt) / 0.25, 0, 1);
      ga = g.ok ? lerp(0.42, 1, u) : lerp(1, 0.42, u);
      if (g.ok && g.changedAt > -1e9) gs = Kit.punch(T - g.changedAt, 1.14);
    }
    if (st.grenadeThrowAt > -1e9 && F.motion) gs *= Kit.punch(T - st.grenadeThrowAt, 1.12);
    around(1487, 1014, gs, 0, ga, () => {
      text("Grenade", 1399, 996, 126, 35, { stroke: 3.3, shadow: 2, color: ga < 0.99 && F.grenadeState && !g.ok ? [190, 186, 204] : WHITE });
      keycap(1530, 999, 46, 30, "G", { press: keyPress(st, "G"), r: 10 });
    });
    text("Leaderboard", 1599, 996, 190, 35, { stroke: 3.3, shadow: 2 });
    keycap(1793, 999, 69, 30, "TAB", { press: keyPress(st, "TAB"), r: 10 });
  });
}

// ---------------------------------------------------------------------------------------------- bottom
const AB = [
  { plate: [690, 891, 177, 152], icon: [707, 907, 143, 119], art: "icon_rain", key: [754, 1018] },
  { plate: [874, 891, 177, 152], icon: [891, 899, 143, 135], art: "icon_splash", key: [938, 1018] },
  { plate: [1054, 891, 177, 152], icon: [1071, 899, 143, 135], art: "icon_splash", key: [1118, 1018] },
];
function drawAbilities(st) {
  const T = st.T, F = st.F;
  const k = F.abilities ? 0.85 : 1;
  ctx.save();
  ctx.translate(960, 1042); ctx.scale(k, k); ctx.translate(-960, -1042);
  AB.forEach((a, i) => {
    const ab = st.abilities[i];
    const p = presence(st, "ab" + i);
    const [px, py, pw, ph] = a.plate;
    const cx = px + pw / 2, cy = py + ph / 2;
    let s = p.s;
    if (ab.readyAt > -1e9 && F.motion) s *= Kit.punch(T - ab.readyAt, 1.12);
    if (ab.usedAt > -1e9 && F.motion) s *= Kit.press(T - ab.usedAt);
    if (ab.usedAt > -1e9 && F.motion) drawBurst(T, { t0: ab.usedAt + 0.04, cx, cy: cy + 4, size: pw * 1.35, color: INK.mine, art: "splat1" });
    pose(cx, cy, { s, r: p.r, a: p.a }, () => {
      img("ability_plate", px, py, pw, ph);
      const ready = abilityReady(ab, T);
      const [ix, iy, iw, ih] = a.icon;
      const icon = ready ? IMG[a.art] : flat(a.art, [120, 118, 136]);
      imgFit(icon, ix, iy, iw, ih, ready ? 1 : 0.9);
      if (ready && ab.readyAt > -1e9 && F.motion) drawShine(T, { t0: ab.readyAt + 0.1, dur: 0.6, width: 0.2, strength: 0.9 }, a.art, ix, iy, iw, ih);
      // the special's charge: a softer shade over the part still to fill
      if (i === 0 && ab.chargeReadyAt !== undefined && T < ab.chargeReadyAt && cooldownFrac(ab, T) <= 0) {
        const charge = clamp(1 - (ab.chargeReadyAt - T) / 20, 0, 1);
        ctx.save(); rr(px, py, pw, ph * (1 - charge), 0); ctx.clip();
        img(silhouette("ability_plate", BLACK), px, py, pw, ph, 0.45); ctx.restore();
      }
      // the grey shade drains with 5 ... 1
      const cd = cooldownFrac(ab, T);
      if (cd > 0) {
        ctx.save();
        rr(px, py + ph * (1 - cd), pw, ph * cd + 1, 0); ctx.clip();
        img(silhouette("ability_plate", BLACK), px, py, pw, ph, 0.62);
        ctx.restore();
        const left = Math.ceil(ab.cdStart + ab.cdDur - T);
        const secAge = (ab.cdStart + ab.cdDur - T) - Math.floor(ab.cdStart + ab.cdDur - T);
        const ss = F.motion ? Kit.land(1 - secAge, Kit.Presets.Stamp, 1, 1.45).s : 1;
        around(px + pw / 2, py + 75, ss, 0, 1, () => text(String(left), px + 54, py + 47, 70, 56, { stroke: 3.5, shadow: 0 }));
      }
    });
    if (i === 0) {
      const kp = presence(st, "ab0");
      let ks = 1;
      if (ab.readyAt > -1e9 && F.motion && T - ab.readyAt < 1.2) ks = 1 + 0.18 * Math.max(0, Math.sin(Math.PI * (T - ab.readyAt) / 0.5)) * (T - ab.readyAt < 0.5 ? 1 : 0);
      pose(a.key[0] + 24, a.key[1] + 24, { s: kp.s * ks, r: 0, a: kp.a }, () => keycap(a.key[0], a.key[1], 48, 48, "F", { press: keyPress(st, "F") }));
    }
  });
  ctx.restore();
}
function abilityReady(ab, T) {
  if (ab.locked) return false;
  if (ab.cdStart > -1e9 && T < ab.cdStart + ab.cdDur) return false;
  if (ab.chargeReadyAt !== undefined && T < ab.chargeReadyAt) return false;
  return true;
}
function cooldownFrac(ab, T) {
  if (ab.cdStart > -1e9 && T >= ab.cdStart && T < ab.cdStart + ab.cdDur) return 1 - (T - ab.cdStart) / ab.cdDur;
  return 0;
}
function hpFrac(st) {
  const h = st.health, T = st.T;
  let f = h.frac;
  if (h.healAt > -1e9 && T >= h.healAt && T < h.healAt + h.healDur) f = lerp(h.healFrom, h.healTo, smooth((T - h.healAt) / h.healDur));
  return f;
}
function drawHealth(st) {
  const T = st.T, F = st.F;
  const p = presence(st, "health");
  const x = 30, y = 1018, w = 551, h = 29;
  const frac = hpFrac(st);
  const low = frac <= 0.3 && frac > 0;
  pose(x + w / 2, y + h / 2, p, () => {
    panel(x, y, w, h, { r: 14.4, stroke: { w: 2.88 }, shadow: { dy: 3.6, spread: 5.76, a: 0.5 }, fill: vgrad(y, y + h, [[0, [13, 10, 24]], [1, [27, 22, 49]]]) });
    // intro: the bar fills from empty
    let shown = frac;
    if (st.intro !== null && F.motion) { const a = T - (st.intro + INTRO.health[0] + 0.25); shown = a < 0 ? 0 : frac * outCubic(clamp(a / 0.7, 0, 1)); }
    if (st.relandAt !== null && F.motion && T >= st.relandAt) { const a = T - st.relandAt - 0.1; shown = a < 0 ? 0 : frac * outCubic(clamp(a / 0.6, 0, 1)); }
    // ghost: the lost health stays near-white 0.35 s, then drains
    const gh = st.health;
    let ghost = 0;
    if (gh.hitAt > -1e9) {
      const a = T - gh.hitAt;
      const from = gh.ghostFrom;
      ghost = a < 0.35 ? from : lerp(from, frac, 1 - Math.exp(-(a - 0.35) * 7));
      if (ghost < frac) ghost = frac;
    }
    ctx.save(); rr(x, y, w, h, 14.4); ctx.clip();
    if (ghost > shown + 0.002) { rr(x, y, w * ghost, h, 14.4); ctx.fillStyle = rgba([255, 240, 244], 0.85); ctx.fill(); }
    if (shown > 0.002) {
      let col = healthColor(frac);
      if (low && F.motion) col = mix(col, WHITE, 0.1 * (1 + Math.sin(T * 7.5)));
      rr(x, y, w * shown, h, 14.4);
      ctx.fillStyle = vgrad(y, y + h, [[0, col], [0.45, mix(col, BLACK, 0.08)], [1, mix(col, BLACK, 0.3)]]);
      ctx.fill();
      rr(x + w * shown * 0.079, y + 5, w * shown * 0.84, 4, 2); ctx.fillStyle = rgba(WHITE, 0.4); ctx.fill();
      // heal: one shine along the fill
      if (gh.healAt > -1e9 && F.motion && T - gh.healAt < gh.healDur + 0.6) {
        const u = clamp((T - gh.healAt - gh.healDur * 0.5) / 0.6, 0, 1);
        if (u > 0 && u < 1) { const bx = x + w * shown * u; const g = ctx.createLinearGradient(bx - 40, 0, bx + 40, 0); g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.5, "rgba(255,255,255,0.75)"); g.addColorStop(1, "rgba(255,255,255,0)"); ctx.fillStyle = g; ctx.fillRect(x, y, w * shown, h); }
      }
    }
    ctx.restore();
    // the hit line at the fill's edge (fades over 0.45 s)
    if (gh.hitAt > -1e9) {
      const a = T - gh.hitAt;
      if (a >= 0 && a < 0.45) {
        const ex = x + w * frac;
        ctx.save(); ctx.globalAlpha *= 1 - a / 0.45;
        const g = ctx.createLinearGradient(ex - 28, 0, ex + 28, 0);
        g.addColorStop(0, "rgba(255,168,182,0)"); g.addColorStop(0.5, "rgba(255,168,182,0.7)"); g.addColorStop(1, "rgba(255,168,182,0)");
        ctx.fillStyle = g; ctx.fillRect(ex - 28, y - 17, 56, 63);
        ctx.fillStyle = "rgba(255,255,255,0.95)"; ctx.fillRect(ex - 7, y - 13, 14, 55);
        ctx.restore();
      }
    }
    // HP number: the user's look (white, a little see-through, no stroke), inside the bar's right end
    const hp = Math.round(Math.min(frac, shown) * st.health.max); // counts up while the bar pours in
    let ns = 1, nc = WHITE, na = 0.75;
    if (gh.hitAt > -1e9 && F.motion && T - gh.hitAt < 0.3) { const u = (T - gh.hitAt) / 0.3; nc = mix(RED, WHITE, u); na = 1; ns = 1 + 0.12 * (1 - u); }
    if (low && F.lowHp) { ns *= 1 + 0.06 * (0.5 + 0.5 * Math.sin(T * 7.5)); nc = mix(nc, [255, 150, 160], 0.5); na = 1; }
    around(x + w - 46, y + h / 2, ns, 0, 1, () => text(String(hp), x + w - 82, y + 2, 72, 25, { align: "right", alpha: na, color: nc }));
  });
}
function drawMinimap(st) {
  const T = st.T, F = st.F;
  const p = presence(st, "map");
  pose(150, 834, p, () => {
    img("map_card", 51, 688, 198, 306);
    ctx.save(); rr(62, 699, 177, 284, 22.5); ctx.clip(); img("minimap_live", 62, 699, 177, 284); ctx.restore();
    img("map_gloss", 63, 699, 32, 74);
    if (st.intro !== null && F.motion) drawShine(T, { t0: st.intro + INTRO.map[0] + 0.5, dur: 0.7, width: 0.25, strength: 0.6 }, "map_card", 51, 688, 198, 306);
    // MAP pill + M cap
    const ps = st.intro !== null && F.motion ? Kit.land(T - (st.intro + INTRO.map[0] + 0.3), Kit.Presets.Stamp, 1, 1.4) : { s: 1, r: 0, a: 1 };
    pose(152, 693, ps, () => {
      panel(87, 676, 131, 35, { r: 17.5, stroke: { w: 1.8 }, inner: { w: 0.9, a: 0.1 }, fill: vgrad(676, 711, [[0, [11, 8, 22]], [1, [25, 20, 48]]]) });
      text("MAP", 142, 679, 72, 28, { stroke: 2.8, strokeColor: BLACK });
      keycap(86, 676, 51, 35, "M", { press: keyPress(st, "M"), shadowDy: 2.1, r: 7 });
    });
  });
}

// ---------------------------------------------------------------------------------------------- centre pop-ups
function drawBanner(st) {
  const T = st.T, b = st.banner;
  if (!b) return;
  const age = T - b.at;
  const hold = 1.55 * 1 + Kit.landEnd(Kit.Presets.Splat);
  if (age < 0 || age > hold + Kit.dryEnd()) return;
  let p;
  if (age < hold) p = Kit.land(age, Kit.Presets.Splat, 1);
  else { const d = Kit.dry(age - hold); p = { s: d.s, r: 0, a: d.a }; }
  let s = p.s;
  if (b.chainAt > -1e9) s *= Kit.punch(T - b.chainAt, 1.12);
  // the banner turns in from -18 degrees (BANNER_LAND Turn 18)
  const rot = age < hold ? p.r * (18 / 24) : 0;
  pose(960, 368.5, { s, r: rot, a: p.a }, () => {
    img("banner_slash", 709, 285, 502, 169);
    const ta = T - (b.chainAt > -1e9 ? b.chainAt : b.at) - 0.06 * Kit.TimeScale * 0.25;
    const tp = ta < Kit.landEnd(Kit.Presets.Stamp) ? Kit.land(ta, Kit.Presets.Stamp, 1, 1.6) : { s: 1, r: 0, a: 1 };
    pose(965, 386, { s: tp.s, r: -4.5 + tp.r * 0.5, a: tp.a }, () => text(b.title, 804, 359, 322, 54, { stroke: 3.4, shadow: 3 }));
  });
}
function drawCallout(st) {
  const T = st.T, c = st.callout;
  if (!c) return;
  const age = T - c.at;
  const hold = 2.6 + Kit.landEnd(Kit.Presets.Panel);
  if (age < 0 || age > hold + Kit.dryEnd()) return;
  const p = age < hold ? Kit.land(age, Kit.Presets.Panel, 1) : (() => { const d = Kit.dry(age - hold); return { s: d.s, r: 0, a: d.a }; })();
  pose(960, 368.5, p, () => {
    panel(670, 312, 580, 113, { r: 56.5, stroke: { w: 2.88 }, inner: { w: 2.5, a: 0.5 }, fill: vgrad(312, 425, [[0, [13, 10, 24]], [1, [27, 22, 49]]]) });
    const ta = age - 0.08 * Kit.TimeScale * 0.5;
    const tp = ta < Kit.landEnd(Kit.Presets.Stamp) ? Kit.land(ta, Kit.Presets.Stamp, 1, 1.5) : { s: 1, r: 0, a: 1 };
    pose(960, 369.5, tp, () => text(c.text, 691, 326, 539, 87, { stroke: 8, shadow: 4 }));
  });
}
function drawCountdown(st) {
  const T = st.T;
  const left = st.timeLeft;
  if (!(left <= 10 && left > 0) || !st.countdownOn) return;
  const start = st.countdownAt;
  const pa = T - start;
  const p = pa < Kit.landEnd(Kit.Presets.Panel) ? Kit.land(pa, Kit.Presets.Panel, 1) : { s: 1, r: 0, a: 1 };
  const secAge = Math.ceil(left) - left;
  const n = Math.ceil(left);
  const red = n <= 3;
  pose(960, 379, { s: p.s * Kit.punch(secAge, 1.1), r: p.r, a: p.a }, () => {
    img(red ? flat("countdown_ring", [255, 120, 130]) : "countdown_ring", 867, 287, 185, 185);
    const ns = secAge < Kit.landEnd(Kit.Presets.Stamp) ? Kit.land(secAge, Kit.Presets.Stamp, 1, 1.45).s : 1;
    around(960, 380, ns, 0, 1, () => text(String(n), 900, 336, 120, 89, { stroke: 6.18, shadow: 3, gradient: red ? REDNUM : null }));
  });
}
function drawPrompt(st) {
  const T = st.T, F = st.F, pr = st.prompt;
  if (!pr) return;
  const age = T - pr.at;
  const end = pr.until - pr.at;
  if (age < 0 || age > end + Kit.dryEnd()) return;
  const p = age < end ? (F.motion ? Kit.land(age, Kit.Presets.Panel, 1) : { s: 1, r: 0, a: 1 }) : (() => { const d = Kit.dry(age - end); return { s: d.s, r: 0, a: d.a }; })();
  pose(960.5, 856, p, () => {
    panel(748, 831, 425, 50, { r: 25, stroke: { w: 2.57 }, inner: { w: 1.28, a: 0.1 }, fill: vgrad(831, 881, [[0, [11, 8, 22]], [1, [25, 20, 48]]]) });
    // attention: a shine every 2 s while the special waits for F
    if (pr.shine && F.motion && age > 0.6) {
      const k = Math.floor((age - 0.6) / 2.0);
      drawShine(T, { t0: pr.at + 0.6 + k * 2.0, dur: 0.6, width: 0.12, strength: 0.28 }, pillPic(), 748, 831, 425, 50);
    }
    text(pr.text, 765, 836, 391, 40, { stroke: 4, strokeColor: BLACK });
  });
}
let _pill = null;
function pillPic() {
  if (_pill) return _pill;
  const c = canvasOf(425, 50), g = c.getContext("2d");
  g.fillStyle = "#fff"; g.beginPath(); g.roundRect(0, 0, 425, 50, 25); g.fill();
  return (_pill = c);
}

// ---------------------------------------------------------------------------------------------- world-space text and arrows
function drawDamageNumbers(st) {
  const T = st.T;
  for (const d of st.dmg) {
    const hits = d.hits.filter((h) => h.t <= T);
    if (!hits.length) continue;
    const last = hits[hits.length - 1];
    const total = hits.reduce((s, h) => s + h.v, 0);
    const first = hits[0].t;
    const killed = d.killAt !== undefined && T >= d.killAt;
    const sinceLast = T - last.t;
    let alpha = 1, s = 1;
    const a0 = T - first;
    s = a0 < 0.1 ? lerp(0.5, 1.18, a0 / 0.1) : a0 < 0.22 ? lerp(1.18, 1, (a0 - 0.1) / 0.12) : 1;
    const pa = sinceLast;
    if (pa < 0.16) s *= 1 + (killed && last.t >= d.killAt ? 0.35 : 0.22) * Math.sin(Math.PI * pa / 0.16);
    if (killed) { const k = T - d.killAt; if (k > 0.8) { const u = clamp((k - 0.8) / 0.25, 0, 1); s *= 1 - u; alpha = 1 - u; } }
    else if (sinceLast > 1.0) alpha = 1 - clamp((sinceLast - 1.0) / 0.3, 0, 1);
    if (alpha <= 0.01) continue;
    const style = killed ? REDNUM : last.gold ? GOLD : null;
    around(d.x, d.y, s, 0, alpha, () => text(String(total), d.x - 60, d.y - 19.5, 120, 39, { stroke: 3.8, shadow: 2, gradient: style }));
    if (killed && st.F.motion) drawSpray(T, { t0: d.killAt, cx: d.x, cy: d.y, radius: 30, color: [235, 30, 50], count: 4, o: { Distance: [0.4, 1.0], Size: [7, 13] }, seed: 31 });
  }
}
function drawArrows(st) {
  const T = st.T;
  for (const ar of st.arrows) {
    const age = T - ar.at;
    if (age < 0 || age > 6.6) continue;
    let a = age < 0.12 ? age / 0.12 : age < 0.75 + 0.55 * ar.k ? 1 : age < 6 ? 0.8 : 0.8 * (1 - (age - 6) / 0.55);
    const s = age < 0.12 ? lerp(0.6, 1, outBack(age / 0.12)) : 1;
    const th = ar.angle * Math.PI / 180;
    const R = 210;
    const cx = 960 + Math.sin(th) * R, cy = 540 - Math.cos(th) * R;
    ctx.save(); ctx.globalAlpha *= a; ctx.translate(cx, cy); ctx.rotate(th); ctx.scale(s, s);
    img(flat("arrow_tint", ar.color), -109, -36, 218, 72);
    img("arrow_shine", -109, -36, 218, 72);
    ctx.restore();
  }
}
/* The points feed as it went LIVE on 2026-10-11 (the points feed session, reference/points_feed_motion): 0.72x, top-left
   (1100, 596) below the crosshair line, the splash in the VICTIM's ink (white art + untinted shine), plays at 1x:
   the number stamps, the splash shoots out (a clip wipe) and throws droplets off its tip, the name decodes, rows slide
   in; a splat while it shows is a combo (running total, new name, rows swap); it dims to 60 % after 0.9 s and leaves
   2.4 s after the latest event (rows slide out bottom first, then the splash dries). */
const PF = { x0: 1100, y0: 596, k: 0.72 };
const pfx = (x) => PF.x0 + (x - 1080) * PF.k, pfy = (y) => PF.y0 + (y - 490) * PF.k;
function pfBox(x, y, w, h) { return [pfx(x), pfy(y), w * PF.k, h * PF.k]; }
function drawPointsFeed(st) {
  const T = st.T;
  const evs = st.points.filter((e) => e.at <= T);
  if (!evs.length) return;
  // the session that is showing: events less than 2.4 s (+ its exit) apart belong together
  let first = 0;
  for (let i = 1; i < evs.length; i++) if (evs[i].at - evs[i - 1].at > 2.4 + 0.5) first = i;
  const ses = evs.slice(first);
  const lastEv = ses[ses.length - 1];
  const since = T - lastEv.at;
  const leaveAt = 2.4;
  if (since > leaveAt + 0.75) return;
  const t0 = ses[0].at;
  const k = Kit.TimeScale; // the feed plays at 1x: kit curves get times scaled up by TimeScale
  const at1 = (age) => age * k;
  // the running total and the count toward it
  const totals = []; let run = 0;
  for (const e of ses) { run += e.rows.reduce((a, r) => a + r.pts, 0); totals.push(run); }
  const prevTotal = ses.length > 1 ? totals[totals.length - 2] : 0;
  const total = totals[totals.length - 1];
  const countDur = ses.length > 1 ? 0.45 : 0.6;
  const cu = clamp((since - (ses.length > 1 ? 0 : 0.04)) / countDur, 0, 1);
  const shown = Math.round(lerp(prevTotal, total, cu));
  // leaving: rows slide out bottom first, then the splash dries
  const out = since - leaveAt;
  const dry = out > 0.2 ? Kit.dry(at1(out - 0.2)) : { s: 1, a: 1 };
  ctx.save();
  // the splash: white art in the victim's ink + its shine, shot out from the left with a clip, dims to 60 %
  const [ax, ay, aw, ah] = pfBox(1079, 489, 481, 92);
  const comboAge = since;
  let clip = 1;
  if (ses.length === 1) clip = outCubic(clamp((T - t0) / 0.16, 0, 1));
  else clip = lerp(0.7, 1, outCubic(clamp(comboAge / 0.14, 0, 1)));
  const dim = 1 - 0.4 * outCubic(clamp((since - 0.9) / 0.3, 0, 1));
  const landAge = ses.length === 1 ? T - t0 - 0.16 : comboAge - 0.14;
  const squash = landAge > 0 && landAge < 0.12 ? 1 - 0.05 * Math.sin(Math.PI * landAge / 0.12) : 1;
  const vInk = lastEv.vTeam === "mine" ? INK.mine : INK.enemy;
  around(ax, ay + ah / 2, dry.s, 0, dry.a, () => {
    ctx.save();
    ctx.beginPath(); ctx.rect(ax - 4, ay - 10, aw * clip + 4, ah + 20); ctx.clip();
    ctx.translate(ax, ay + ah / 2); ctx.scale(1 / squash, squash); ctx.translate(-ax, -(ay + ah / 2));
    ctx.globalAlpha *= dim;
    img(flat("pf_splash_white", vInk), ax, ay, aw, ah);
    img("pf_splash_shine", ax, ay, aw, ah);
    ctx.restore();
  });
  // droplets off the tip (4) and the tail (2); a combo throws 3
  ses.forEach((e, i) => {
    const tipX = ax + aw * 0.96, tailX = ax + aw * 0.08, cy = ay + ah / 2;
    const n = i === 0 ? 4 : 3;
    const o = { Distance: [0.2, 0.75], Size: [6, 12], Arc: 1.4, Direction: 0, Hold: 0.25, Fade: 0.2 };
    drawSprayAt1x(T, { t0: e.at + 0.1, cx: tipX, cy, radius: 26, color: vInk, count: n, o, seed: 5 + i * 13 });
    if (i === 0) drawSprayAt1x(T, { t0: e.at + 0.1, cx: tailX, cy, radius: 20, color: vInk, count: 2, o: { Distance: [0.2, 0.6], Size: [5, 10], Arc: 1.2, Direction: Math.PI, Hold: 0.25, Fade: 0.2 }, seed: 99 + i });
  });
  // the kill line: the number stamps (first event) / flashes (combo), counts up, then punches
  const [px, py, pw, ph] = pfBox(1078, 516, 103, 39);
  const stampAge = T - t0;
  let ns = stampAge < 0.18 ? Kit.land(at1(stampAge), Kit.Presets.Stamp, 1, 1.6).s : 1;
  const punchAt = (ses.length > 1 ? 0 : 0.04) + countDur;
  ns *= Kit.punch(at1(since - punchAt), 1.12);
  const flash = since < 0.35 ? 1 - since / 0.35 : 0;
  around(px + pw / 2, py + ph / 2, ns * dry.s, 0, dry.a, () => text(`+${shown}p`, px, py, pw, ph, { stroke: 2.7, shadow: 1.5, gradient: flash > 0.2 ? [[0, [255, 255, 200]], [1, [255, 220, 90]]] : GOLD }));
  // the name decodes (white letters, three dark ones ahead)
  const [lx, ly, lw, lh] = pfBox(1198, 515, 371, 39);
  const reveal = clamp((since - 0.02) / 0.2, 0, 1);
  const label = lastEv.rows[0].label;
  const nShow = Math.min(label.length, Math.floor(label.length * reveal) + 3);
  const em = fitEm(label, lw * 1.2, lh);
  text(label.slice(0, nShow), lx, ly, lw * 1.2, lh, { align: "left", stroke: 2.7, shadow: 1.5, em, reveal: reveal >= 1 ? undefined : (Math.floor(label.length * reveal) / Math.max(1, nShow)), alpha: dry.a });
  // bonus rows: the latest event's slide in; the previous event's slide out
  const rowBox = [[pfBox(1078, 581, 96, 39), pfBox(1195, 581, 178, 39)], [pfBox(1075, 639, 103, 39), pfBox(1195, 639, 213, 39)]];
  const drawRows = (rows, ageIn, leaving) => {
    rows.forEach((r, i) => {
      let dx = 0, a = 1, rs = 1;
      if (!leaving) {
        const ra = ageIn - (0.1 + 0.045 * i);
        if (ra < 0) return;
        dx = -13 * (1 - outCubic(clamp(ra / 0.16, 0, 1)));
        a = clamp(ra / 0.06, 0, 1);
        rs = ra < 0.18 ? Kit.land(at1(ra), Kit.Presets.Stamp, 1, 1.45).s : 1;
      } else {
        const order = rows.length - 1 - i; // bottom row first
        const ra = leaving.age - order * leaving.gap;
        if (ra > leaving.dur) return;
        if (ra > 0) { const u = clamp(ra / leaving.dur, 0, 1); dx = leaving.dist * outCubic(u); a = 1 - u; }
      }
      const [[nx, ny, nw, nh], [tx, ty, tw, th]] = rowBox[i];
      ctx.save(); ctx.globalAlpha *= a; ctx.translate(dx, 0);
      around(nx + nw / 2, ny + nh / 2, rs, 0, 1, () => text(`+${r.pts}p`, nx, ny, nw, nh, { stroke: 2.7, shadow: 1.5, gradient: GOLD }));
      text(r.label, tx, ty, tw * 1.4, th, { align: "left", stroke: 2.7, shadow: 1.5, em: fitEm(r.label, tw * 1.4, th) });
      ctx.restore();
    });
  };
  if (out > 0) drawRows(lastEv.rows.slice(1), 9, { age: out, gap: 0.04, dur: 0.14, dist: 16 });
  else {
    drawRows(lastEv.rows.slice(1), since, null);
    if (ses.length > 1 && since < 0.2) drawRows(ses[ses.length - 2].rows.slice(1), 9, { age: since, gap: 0.03, dur: 0.12, dist: 14 });
  }
  ctx.restore();
}
// droplets on the feed's own 1x clock (the kit's curves read plan seconds; the feed doesn't use TimeScale)
function drawSprayAt1x(T, sp) { drawSpray(sp.t0 + (T - sp.t0) * Kit.TimeScale, sp); }

// ---------------------------------------------------------------------------------------------- full-screen layers
const TILES = { r0c0: [-29, -28], r0c1: [630, -28], r0c2: [1289, -28], r1c0: [-29, 350], r1c2: [1289, 350], r2c0: [-29, 728], r2c1: [630, 728], r2c2: [1289, 728] };
function drawEnemyInk(st) {
  const T = st.T, F = st.F, e = st.enemyInk;
  if (!e || T < e.on) return;
  let s = 1, a = 1;
  const age = T - e.on;
  if (F.motion) {
    // lands from the edges like the death border: x1.3 -> x1 on the quartic ease (no overshoot)
    const u = clamp(age / (0.16 * Kit.TimeScale), 0, 1);
    s = lerp(1.3, 1, outQuart(u)); a = clamp(age / 0.12, 0, 1);
  } else a = clamp(age / 0.22, 0, 1);
  if (e.off !== undefined && T >= e.off) { const d = clamp((T - e.off) / (F.motion ? 0.3 * Kit.TimeScale * 0.5 : 0.5), 0, 1); a *= 1 - d; s *= 1 + 0.05 * d; }
  if (a <= 0.01) return;
  around(960, 540, s, 0, a, () => {
    for (const [k, [x, y]] of Object.entries(TILES)) {
      img(flat("bt_" + k, INK.enemy), x, y, 660, 379);
      img("bs_" + k, x, y, 660, 379);
    }
  });
}
function drawVignette(st) {
  const T = st.T, F = st.F;
  if (!F.lowHp) return;
  const f = hpFrac(st);
  if (!(f <= 0.3 && f > 0)) return;
  const pulse = 0.5 + 0.5 * Math.sin(T * 7.5);
  const k = (0.3 - f) / 0.3; // deeper as it drops
  const a = (0.32 + 0.22 * k) * (0.75 + 0.25 * pulse);
  const g = ctx.createRadialGradient(960, 540, 380, 960, 540, 1150);
  g.addColorStop(0, "rgba(160,10,40,0)");
  g.addColorStop(0.65, `rgba(170,12,44,${a * 0.55})`);
  g.addColorStop(1, `rgba(120,0,30,${a})`);
  ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
}
function drawScrims(st) {
  if (!st.F.scrims) return;
  let g = ctx.createLinearGradient(0, 0, 0, 300);
  g.addColorStop(0, "rgba(8,6,20,0.30)"); g.addColorStop(0.55, "rgba(8,6,20,0.12)"); g.addColorStop(1, "rgba(8,6,20,0)");
  ctx.fillStyle = g; ctx.fillRect(0, 0, W, 300);
  g = ctx.createLinearGradient(0, 860, 0, H);
  g.addColorStop(0, "rgba(8,6,20,0)"); g.addColorStop(1, "rgba(8,6,20,0.26)");
  ctx.fillStyle = g; ctx.fillRect(0, 860, W, H - 860);
}
// The respawn wipe (Client.UI.SplatWipe: five splats of your ink, then a splat-shaped hole), simplified.
function drawWipe(st) {
  const T = st.T, w = st.wipe;
  if (!w) return;
  const age = T - w.at;
  if (age < 0 || age > w.cover + 2.2) return;
  const covers = [["splat1", -92, -122, 844, 0], ["splat2", 1198, 398, 844, 35], ["splat3", 1206, -144, 788, -20], ["splat4", -94, 466, 788, 60], ["splat5", 369, -51, 1181, -10]];
  if (age < w.cover + 0.05) {
    covers.forEach(([art, x, y, s, rot], i) => {
      const a = age - i * 0.045 * Kit.TimeScale * 0.5;
      const p = Kit.land(a, Kit.Presets.Wipe, i % 2 ? -1 : 1);
      pose(x + s / 2, y + s / 2, { s: p.s, r: rot + p.r, a: p.a }, () => img(flat(art, INK.mine), x, y, s, s));
    });
    const seal = clamp((age - w.cover * 0.85) / (w.cover * 0.15), 0, 1);
    if (seal > 0) { ctx.fillStyle = rgba(INK.mine, seal); ctx.fillRect(0, 0, W, H); }
  } else {
    // the hole: Splat1 cut out of an ink sheet, growing from the centre
    const u = clamp((age - w.cover - 0.05) / 1.6, 0, 1);
    const size = lerp(60, 2900, outCubic(u));
    const c = canvasOf(W, H), g = c.getContext("2d");
    g.fillStyle = rgba(INK.mine); g.fillRect(0, 0, W, H);
    g.globalCompositeOperation = "destination-out";
    g.translate(960, 540); g.rotate(u * 0.6); g.drawImage(IMG.splat1, -size / 2, -size / 2, size, size);
    ctx.drawImage(c, 0, 0);
    const ra = u < 0.3 ? 1 - u / 0.3 : 0;
    if (ra > 0) around(960, 540, size / 1024, u * 34, ra * 0.9, () => img("wipe_rim", 960 - 512, 540 - 512, 1024, 1024));
  }
}

// ---------------------------------------------------------------------------------------------- frame
function drawHud(st) {
  drawEnemyInk(st);
  drawScrims(st);
  drawVignette(st);
  drawArrows(st);
  drawLabels(st);
  drawTimer(st);
  drawScore(st, "L");
  drawScore(st, "R");
  drawRoster(st);
  drawFeed(st);
  drawMinimap(st);
  drawHealth(st);
  drawAbilities(st);
  drawWeapons(st);
  drawKeyBar(st);
  drawControls(st);
  drawCrosshair(st);
  drawPrompt(st);
  drawBanner(st);
  drawCallout(st);
  drawCountdown(st);
  for (const sp of st.sprays) drawSpray(st.T, sp);
  // CombatTextScreen sits above the HUD (DisplayOrder 9 vs 8)
  drawDamageNumbers(st);
  drawPointsFeed(st);
  drawWipe(st);
}
