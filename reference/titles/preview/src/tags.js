// The 10 name tags + the developer tag. Each draw(ctx, S) paints the tag centred on (0, 0).
// S = { t: seconds since equip (< 0 = hidden), name, size: text px, ink: team ink, cam: camera turn (-1..1),
//       row: true in the server list (fewer, smaller particles; the row clips them) }
// Timings / sizes are in tag px (scale with S.size), so the same numbers go to the Roblox config.

const INKS = ["#ff8a14", "#2f5bff", "#18d48c", "#ff3f9e", "#f2e312", "#8a3cff", "#10d2e6", "#e02cd8"];
const RARITY = {
  Common: "#b8c0d0", Rare: "#3fa9ff", Epic: "#b45cff", Legendary: "#ffb21a", Mythic: "#ff4f8b", Developer: "#2fe0a0",
};

function nameBox(ctx, S, family, tracking = 0) {
  const L = layout(ctx, S.name, family, S.size, tracking);
  return { L, W: L.width, H: S.size };
}
function fadeIn(t, d = 0.12) {
  return clamp01(t / d);
}
// Letters that drip / hop nicely (no descenders, no spaces).
function solidLetters(name) {
  const out = [];
  for (let i = 0; i < name.length; i++) if (!/[gjpqy\s_.,]/.test(name[i])) out.push(i);
  return out.length ? out : [0];
}

const TAGS = [
  // 1 ---------------------------------------------------------------------------------------------
  {
    id: "FreshInk", name: "Fresh Ink", rarity: "Common", price: "500 coins", font: "FredokaOne",
    vfx: "Team-ink drip forms under a letter every 2.6 s, stretches and falls. 6-drop splash on equip.",
    motion: "Stamp in (1.45x to 1x, back-out 0.45 s), slow 3 s bob.",
    rowNote: "Ink outline + one drip every 4 s.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.fredoka).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { L, W } = nameBox(ctx, S, FONTS.fredoka);
      const ink = S.ink || "#2f5bff";
      const e = clamp01(t / 0.45);
      const sc = t < 0.45 ? lerp(1.45, 1, E.outBack(e, 2.4)) : 1;
      const bob = Math.sin((t * TAU) / 3) * size * 0.035;
      ctx.save();
      ctx.globalAlpha *= fadeIn(t, 0.1);
      ctx.translate(0, bob);
      ctx.scale(sc, sc);
      // equip splash
      if (t < 0.6) {
        for (let i = 0; i < 6; i++) {
          const a = (i / 6) * TAU + 0.4;
          const u = inv(0.05, 0.55, t);
          const d = (W * 0.35 + size * 0.6) * E.outCubic(u);
          drop(ctx, Math.cos(a) * d, Math.sin(a) * d * 0.55, size * 0.07 * (1 - u * 0.6), 1.2, ink, 1 - u);
        }
      }
      // drips (drawn first: their tops hide under the letters)
      const letters = solidLetters(S.name);
      const period = S.row ? 4 : 2.6;
      eachEvent(t, 11, period, 1.3, 0.25, (k, u, age) => {
        const li = letters[Math.floor(hash(13, k) * letters.length)];
        const c = L.chars[li];
        const x = c.cx + (hash(17, k) - 0.5) * c.w * 0.4;
        const y = size * 0.3;
        const r = size * 0.085;
        if (age < 0.35) drip(ctx, x, y, r * 0.2, r * E.outBack(age / 0.35), ink, 1);
        else if (age < 0.85) drip(ctx, x, y, size * 0.42 * E.inOutSine((age - 0.35) / 0.5), r, ink, 1);
        else {
          const v = (age - 0.85) / 0.45;
          drip(ctx, x, y, size * 0.42 * (1 - E.outCubic(v)), r * (1 - v * 0.5), ink, 1 - v);
          drop(ctx, x, y + size * 0.42 + size * 1.1 * E.inQuad(v), r * 0.9, 1.3, ink, 1 - v);
        }
      }, 0.5);
      drawName(ctx, S.name, {
        family: FONTS.fredoka, size,
        fill: "#ffffff",
        stroke: { width: size * 0.1, color: ink },
        shadow: { dx: 0, dy: size * 0.08, color: "#0b0a18", alpha: 0.45 },
      });
      ctx.restore();
    },
  },
  // 2 ---------------------------------------------------------------------------------------------
  {
    id: "BubblegumPop", name: "Bubblegum Pop", rarity: "Rare", price: "1,500 coins", font: "FredokaOne",
    vfx: "Soap bubbles rise from behind the letters and pop with a ring. 8-bubble burst on equip.",
    motion: "Inflate pop (elastic 0.7 s). Every 3 s the letters hop in a wave.",
    rowNote: "Gradient + 2 bubbles + the letter hop.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.fredoka).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.fredoka);
      const sc = t < 0.7 ? Math.max(0, E.outElastic(t / 0.7)) : 1;
      ctx.save();
      ctx.globalAlpha *= fadeIn(t, 0.08);
      // bubbles behind
      const bub = (front) => {
        eachEvent(t, front ? 21 : 22, S.row ? 0.9 : 0.42, 2.0, 0.9, (k, u, age) => {
          if ((hash(23, k) < 0.35) !== front) return;
          const x0 = (hash(24, k) - 0.5) * (W + size * 0.6);
          const y = size * 0.15 - E.outQuad(u) * size * (S.row ? 0.7 : 1.5);
          const x = x0 + Math.sin(age * 5 + k) * size * 0.08;
          const r = size * (0.06 + 0.07 * hash(25, k)) * (S.row ? 0.8 : 1);
          if (u < 0.92) bubble(ctx, x, y, r * E.outBack(clamp01(u * 6)), "#ff7ad9", front ? 0.85 : 1);
          else ring(ctx, x, y, r * (1 + (u - 0.92) * 14), size * 0.03, "#ffd6f4", 1 - (u - 0.92) / 0.08);
        }, 0.2);
      };
      bub(false);
      if (t < 0.9) {
        for (let i = 0; i < 8; i++) {
          const a = (i / 8) * TAU;
          const u = inv(0.1, 0.85, t);
          const d = (W * 0.45 + size * 0.5) * E.outCubic(u);
          const r = size * 0.1;
          if (u < 0.9) bubble(ctx, Math.cos(a) * d, Math.sin(a) * d * 0.6, r, "#ff7ad9", 1);
          else ring(ctx, Math.cos(a) * d, Math.sin(a) * d * 0.6, r * (1 + (u - 0.9) * 10), size * 0.03, "#ffd6f4", 1 - (u - 0.9) / 0.1);
        }
      }
      ctx.scale(sc, sc);
      const hopT = (t - 1) % 3;
      drawName(ctx, S.name, {
        family: FONTS.fredoka, size,
        fill: { stops: [[0, "#ffa6ea"], [0.5, "#ff5fc8"], [1, "#b07bff"]], rotation: 90, follow: true },
        stroke: { width: size * 0.085, color: "#ffffff" },
        glow: [{ width: size * 0.24, color: "#ff6ad5", alpha: 0.16 }, { width: size * 0.15, color: "#ff6ad5", alpha: 0.2 }],
        shadow: { dx: 0, dy: size * 0.08, color: "#3a0f3a", alpha: 0.5 },
        letters: (i) => {
          if (t < 1) return null;
          const u = (hopT - i * 0.06) / 0.32;
          if (u <= 0 || u >= 1) return null;
          return { dy: -size * 0.18 * Math.sin(Math.PI * u), s: 1 + 0.1 * Math.sin(Math.PI * u) };
        },
      });
      ctx.restore();
      ctx.save();
      ctx.globalAlpha *= fadeIn(t, 0.08);
      bub(true);
      ctx.restore();
    },
  },
  // 3 ---------------------------------------------------------------------------------------------
  {
    id: "FrostGlint", name: "Frost Glint", rarity: "Rare", price: "2,000 coins", font: "Montserrat Bold",
    ref: "your reference video 1",
    vfx: "4-point star twinkles (1-3 alive, 0.75 s each) on and around the name, falling frost dust, cyan glow.",
    motion: "Frost-in (0.86x to 1x + white sweep). A shine band crosses the name every 4.5 s.",
    rowNote: "Gradient + 1 twinkle at a time + the shine.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.montserrat).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.montserrat);
      const e = clamp01(t / 0.45);
      ctx.save();
      ctx.globalAlpha *= clamp01(t / 0.3);
      const sc = lerp(0.86, 1, E.outCubic(e));
      ctx.scale(sc, sc);
      // dust behind
      eachEvent(t, 31, S.row ? 1.2 : 0.5, 2.6, 0.9, (k, u) => {
        const x = (hash(32, k) - 0.5) * (W + size);
        const y = -size * 0.7 + u * size * 1.4;
        softDot(ctx, x + Math.sin(u * 6 + k) * size * 0.1, y, size * 0.05, "#bdf2ff", Math.sin(Math.PI * u) * 0.8);
      });
      let shinePos = -1, shineA = 0;
      if (t < 0.8) { shinePos = lerp(-0.2, 1.2, inv(0.1, 0.8, t)); shineA = 0.95; }
      else {
        const p = ((t - 0.8) % 4.5) / 0.7;
        if (p < 1) { shinePos = lerp(-0.2, 1.2, E.inOutSine(p)); shineA = 0.85; }
      }
      drawName(ctx, S.name, {
        family: FONTS.montserrat, size,
        fill: { stops: [[0, "#00b8ff"], [0.4, "#1fcbff"], [0.66, "#a8eeff"], [1, "#ffffff"]], rotation: 90 },
        stroke: { width: size * 0.03, color: "#0a4a78" },
        glow: [{ width: size * 0.26, color: "#1ec8ff", alpha: 0.1 }, { width: size * 0.14, color: "#5fd8ff", alpha: 0.18 }],
        shadow: { dx: 0, dy: size * 0.06, color: "#041422", alpha: 0.5 },
        shine: { pos: shinePos, alpha: shineA, width: 0.16, rotation: 20 },
      });
      // twinkles (in front)
      eachEvent(t, 33, S.row ? 0.9 : 0.42, 0.75, 0.8, (k, u, age) => {
        const x = (hash(34, k) - 0.5) * (W + size * 0.5);
        const y = (hash(35, k) - 0.55) * size * 1.15;
        const r = size * (0.16 + 0.17 * hash(36, k)) * (S.row ? 0.75 : 1);
        const s = u < 0.33 ? E.outBack(u / 0.33) : 1 - E.inQuad((u - 0.33) / 0.67);
        star4(ctx, x, y, r * s, age * 1.2, "#7fe3ff", 1);
      }, 0.15);
      if (t < 0.9) {
        for (let i = 0; i < 5; i++) {
          const u = inv(0.05 + i * 0.08, 0.6 + i * 0.08, t);
          if (u > 0 && u < 1) star4(ctx, (hash(37, i) - 0.5) * W, (hash(38, i) - 0.5) * size, size * 0.3 * Math.sin(Math.PI * u), u * 2, "#7fe3ff", 1);
        }
      }
      ctx.restore();
    },
  },
  // 4 ---------------------------------------------------------------------------------------------
  {
    id: "TidalWave", name: "Tidal Wave", rarity: "Epic", price: "4,000 coins", font: "FredokaOne",
    vfx: "Foam spray flicks off the wave crest; a scrolling foam line rides under the name.",
    motion: "Letters roll in like a wave on equip, then ride a travelling sine wave (1.5 s) with a tilt. The water gradient scrolls.",
    rowNote: "Scrolling water gradient + small letter wave.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.fredoka).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { L, W } = nameBox(ctx, S, FONTS.fredoka);
      const n = L.chars.length;
      const amp = size * (S.row ? 0.07 : 0.14);
      const phase = (i, tt) => (TAU * tt) / 1.5 - i * 0.6;
      ctx.save();
      // foam line
      const fa = clamp01((t - 0.3) / 0.4);
      if (fa > 0) {
        ctx.save();
        ctx.globalAlpha *= fa;
        const pts = [];
        for (let x = -W / 2 - size * 0.3; x <= W / 2 + size * 0.3; x += size * 0.08) pts.push([x, size * 0.62 + Math.sin(x * (0.35 / size) * 10 - t * 4) * size * 0.06]);
        strokePath(ctx, pts, size * 0.16, "#1aa6f0", 0.35);
        strokePath(ctx, pts, size * 0.06, "#ffffff", 0.8);
        for (let j = 0; j < 7; j++) {
          const x = -W / 2 + ((j / 7 + t * 0.12) % 1) * W;
          dot(ctx, x, size * 0.62 + Math.sin(x * (0.35 / size) * 10 - t * 4) * size * 0.06 - size * 0.06, size * 0.035, "#ffffff", 0.9);
        }
        ctx.restore();
      }
      const per = (i) => {
        const st = 0.05 * i;
        const u = clamp01((t - st) / 0.45);
        const enterDy = (1 - E.outBack(u, 2)) * size * 0.9;
        const k = clamp01((t - 0.4) / 0.6);
        const ph = phase(i, t);
        return { dy: enterDy - amp * Math.sin(ph) * k, r: 0.09 * Math.cos(ph) * k * (S.row ? 0.5 : 1), a: clamp01(u * 3) };
      };
      drawName(ctx, S.name, {
        family: FONTS.fredoka, size,
        fill: { stops: [[0, "#0a3fd6"], [0.25, "#1aa6f0"], [0.5, "#9af7ff"], [0.75, "#1aa6f0"], [1, "#0a3fd6"]], rotation: 0, periodic: true, shift: t / 2.4 },
        stroke: { width: size * 0.09, color: "#04205a" },
        glow: [{ width: size * 0.22, color: "#1aa6f0", alpha: 0.14 }],
        shadow: { dx: 0, dy: size * 0.08, color: "#021030", alpha: 0.5 },
        letters: (i) => per(i),
      });
      // spray off the crest
      if (t > 0.6) {
        eachEvent(t, 41, S.row ? 0.4 : 0.12, 0.65, 0.6, (k, u, age) => {
          const t0 = t - age;
          let ci = Math.round(((TAU * t0) / 1.5 - Math.PI / 2) / 0.6);
          const span = Math.round(TAU / 0.6);
          ci = ((ci % span) + span) % span;
          if (ci >= n) return;
          const c = L.chars[ci];
          const vx = (hash(42, k) - 0.5) * size * 2.2;
          const vy = -size * (2.2 + hash(43, k) * 1.4);
          const x = c.cx + vx * age;
          const y = -size * 0.45 - amp + vy * age + size * 7 * age * age;
          dot(ctx, x, y, size * (0.04 + 0.03 * hash(44, k)), hash(45, k) < 0.5 ? "#ffffff" : "#9af7ff", 1 - u);
        }, 0.6);
      }
      if (t > 0.35 && t < 1.2) {
        for (let i = 0; i < 10; i++) {
          const age = t - 0.4;
          const vx = (hash(46, i) - 0.5) * size * 4;
          const vy = -size * (2.5 + hash(47, i) * 2);
          dot(ctx, (hash(48, i) - 0.5) * W + vx * age, size * 0.3 + vy * age + size * 9 * age * age, size * 0.05, "#bff8ff", 1 - clamp01(age / 0.8));
        }
      }
      ctx.restore();
    },
  },
  // 5 ---------------------------------------------------------------------------------------------
  {
    id: "ToxicOoze", name: "Toxic Ooze", rarity: "Epic", price: "4,000 coins", font: "Luckiest Guy",
    vfx: "Three goo drips ooze down, hang, drop a blob and snap back (the lobby's 3.9 s Ooze drip cycle). Toxic bubbles pop on top.",
    motion: "Letters plop down one by one on equip, then a slow 2.4 s wobble and a pulsing toxic glow.",
    rowNote: "Gradient + 1 short drip + glow pulse.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.luckiest).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { L, W } = nameBox(ctx, S, FONTS.luckiest);
      const goo = "#29b22e";
      ctx.save();
      ctx.globalAlpha *= fadeIn(t, 0.08);
      const settle = clamp01((t - 0.6) / 0.6);
      ctx.rotate(0.03 * Math.sin((t * TAU) / 2.4) * settle);
      // drips
      const letters = solidLetters(S.name);
      const count = S.row ? 1 : Math.min(3, letters.length);
      for (let d = 0; d < count; d++) {
        const li = letters[Math.floor(((d + 0.5) / count) * letters.length)];
        const c = L.chars[li];
        const x = c.cx + (hash(51, d) - 0.5) * c.w * 0.3;
        const tt = t - 0.6 - d * 1.3;
        if (tt < -0.6) continue;
        const L0 = size * 0.16;
        const cyc = ((tt % 3.9) + 3.9) % 3.9;
        let len, blob = -1;
        if (tt < 0) len = L0 * clamp01((tt + 0.6) / 0.6);
        else if (cyc < 0.8) len = L0;
        else if (cyc < 2.0) len = lerp(L0, L0 * (S.row ? 1.8 : 2.8), E.inOutSine((cyc - 0.8) / 1.2));
        else if (cyc < 2.6) len = L0 * (S.row ? 1.8 : 2.8) + Math.sin((cyc - 2) * 18) * size * 0.015;
        else if (cyc < 3.0) { len = lerp(L0 * (S.row ? 1.8 : 2.8), L0 * 0.7, E.outBack((cyc - 2.6) / 0.4)); }
        else len = lerp(L0 * 0.7, L0, E.inOutSine((cyc - 3) / 0.9));
        if (cyc >= 2.6 && cyc < 3.4 && tt >= 0) blob = (cyc - 2.6) / 0.8;
        drip(ctx, x, size * 0.3, len, size * 0.08, goo, 1);
        if (blob >= 0) drop(ctx, x, size * 0.3 + L0 * 2.8 + size * 1.6 * E.inQuad(blob), size * 0.08, 1.4, goo, 1 - blob);
      }
      const pulse = 0.75 + 0.25 * Math.sin(t * 3.2);
      drawName(ctx, S.name, {
        family: FONTS.luckiest, size,
        fill: { stops: [[0, "#efff5a"], [0.45, "#82f21e"], [1, "#25a82c"]], rotation: 90, follow: true },
        stroke: { width: size * 0.1, color: "#0a3a10" },
        glow: [{ width: size * 0.3, color: "#6cff2a", alpha: 0.12 * pulse }, { width: size * 0.17, color: "#9dff3a", alpha: 0.2 * pulse }],
        shadow: { dx: 0, dy: size * 0.08, color: "#04200a", alpha: 0.5 },
        letters: (i) => {
          const st = 0.06 * i;
          const u = clamp01((t - st) / 0.35);
          const land = t - st - 0.35;
          return { dy: -(1 - E.inQuad(u)) * size * 1.1, a: clamp01(u * 4), s: 1 + 0.18 * springKick(land, 2.6, 6) };
        },
      });
      // bubbles on top
      eachEvent(t, 53, S.row ? 1.4 : 0.55, 0.9, 0.8, (k, u) => {
        const x = (hash(54, k) - 0.5) * W * 0.9;
        const y = -size * 0.42 - u * size * 0.45;
        const r = size * (0.05 + 0.05 * hash(55, k));
        if (u < 0.85) bubble(ctx, x, y, r * E.outBack(clamp01(u * 4)), "#7cff3a", 1);
        else ring(ctx, x, y, r * (1 + (u - 0.85) * 10), size * 0.03, "#caff7a", 1 - (u - 0.85) / 0.15);
      }, 0.8);
      ctx.restore();
    },
  },
  // 6 ---------------------------------------------------------------------------------------------
  {
    id: "Inferno", name: "Inferno", rarity: "Epic", price: "5,000 coins", font: "Bangers",
    vfx: "Flame licks dance along the top (flipbook ImageLabels), embers rise (a 3-D ParticleEmitter on the head), flickering heat gradient.",
    motion: "Ignites left to right on equip (each letter flashes white and pops). Uneven fire 'breathing' scale.",
    rowNote: "Heat gradient flicker + 2 small flames + 3 embers.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.bangers, S.size * 0.03).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const tr = size * 0.03;
      const { L, W } = nameBox(ctx, S, FONTS.bangers, tr);
      const n = L.chars.length;
      const litAt = (i) => 0.05 + i * 0.06;
      const allLit = litAt(n - 1) + 0.15;
      const breathe = 1 + (0.012 * Math.sin(t * 5.1) + 0.008 * Math.sin(t * 8.7)) * clamp01(t - allLit);
      ctx.save();
      ctx.scale(breathe, breathe);
      // flames behind
      const fl = S.row ? 2 : 5;
      for (let i = 0; i < fl; i++) {
        const fx = -W / 2 + ((i + 0.5) / fl) * W + (hash(61, i) - 0.5) * size * 0.3;
        const ci = Math.min(n - 1, Math.max(0, Math.floor(((fx + W / 2) / W) * n)));
        const g = clamp01((t - litAt(ci)) / 0.3);
        if (g <= 0) continue;
        const H = size * (S.row ? 0.55 : 0.75 + 0.35 * hash(62, i));
        const h = H * g * (0.72 + 0.18 * Math.sin(t * 13 + i * 1.7) + 0.1 * Math.sin(t * 23 + i * 3.1));
        flame(ctx, fx, -size * 0.12, h, size * (0.36 + 0.12 * hash(63, i)), Math.sin(t * 7 + i * 2) * 0.35, 1);
      }
      const flick = 0.05 * Math.sin(t * 11) + 0.03 * Math.sin(t * 17.3);
      drawName(ctx, S.name, {
        family: FONTS.bangers, size, tracking: tr,
        fill: { stops: [[0, "#fff4a8"], [0.3, "#ffc22a"], [0.62, "#ff6a1a"], [1, "#d0161c"]], rotation: 90, offset: flick },
        stroke: { width: size * 0.09, color: "#3a0505" },
        glow: [{ width: size * 0.32, color: "#ff6a1a", alpha: 0.1 + 0.03 * Math.sin(t * 9) }, { width: size * 0.17, color: "#ff8a2a", alpha: 0.18 }],
        shadow: { dx: size * 0.03, dy: size * 0.08, color: "#200000", alpha: 0.55 },
        letters: (i) => {
          const a = t - litAt(i);
          if (a < 0) return { fill: "#3a2626", a: 0.55 };
          if (a < 0.18) return { fill: rgba(mix("#ffffff", "#ffc22a", a / 0.18)), s: 1 + 0.25 * (1 - a / 0.18) };
          return null;
        },
      });
      // embers in front
      eachEvent(t, 64, S.row ? 0.35 : 0.1, 1.3, 1, (k, u, age) => {
        const x0 = (hash(65, k) - 0.5) * W;
        const x = x0 + Math.sin(age * 4 + k) * size * 0.15;
        const y = -size * 0.2 - age * size * (S.row ? 0.9 : 1.8);
        const c = mix("#ffe27a", "#ff3a12", u);
        const fl2 = 0.6 + 0.4 * Math.sin(age * 30 + k);
        softDot(ctx, x, y, size * 0.09, c, (1 - u) * fl2 * 0.8);
        dot(ctx, x, y, size * 0.028, "#fff0b0", (1 - u) * fl2);
      }, allLit - 0.2);
      ctx.restore();
    },
  },
  // 7 ---------------------------------------------------------------------------------------------
  {
    id: "GoldVolt", name: "Gold Volt", rarity: "Legendary", price: "10,000 coins or Robux", font: "Montserrat Bold",
    ref: "your reference video 2",
    vfx: "Electric arcs crackle over and around the name (2-3 alive, re-jittered 20x/s), square pixel glints pop, the name flashes on big strikes.",
    motion: "A bolt strikes the name on equip (white flash, 1.25x pop). Micro-jolts on big strikes.",
    rowNote: "Gold gradient + 1 short arc + pixel glints.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.montserrat).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.montserrat);
      ctx.save();
      // equip strike
      const strikeEnd = 0.2;
      if (t < 0.45) {
        const a = t < strikeEnd ? 1 : 1 - (t - strikeEnd) / 0.25;
        const pts = boltPoints(size * 0.2, -size * 4, 0, -size * 0.1, 71, Math.floor(t / 0.04), 0.25, 5);
        const vis = Math.min(pts.length, Math.ceil((pts.length * clamp01(t / strikeEnd))));
        const p = pts.slice(0, vis);
        if (p.length > 1) {
          strokePath(ctx, p, size * 0.35, "#ffd21a", 0.18 * a);
          strokePath(ctx, p, size * 0.13, "#ffe45c", 0.5 * a);
          strokePath(ctx, p, size * 0.05, "#fffbe0", a);
        }
      }
      if (t < strikeEnd) { ctx.restore(); return; }
      const tt = t - strikeEnd;
      const pop = tt < 0.35 ? lerp(1.25, 1, E.outBack(tt / 0.35, 2)) : 1;
      // which bolts are alive (used for the flash and jolt too)
      const bolts = [];
      eachEvent(tt, 72, S.row ? 0.5 : 0.16, 0.22, 0.9, (k, u, age) => bolts.push({ k, u, age }), 0.25);
      let flash = tt < 0.35 ? 1 - tt / 0.35 : 0;
      let jolt = 0;
      for (const b of bolts) if (b.age < 0.06 && hash(73, b.k) > 0.65) { flash = Math.max(flash, 0.5 * (1 - b.age / 0.06)); jolt = (hash(74, b.k, Math.floor(t / 0.03)) - 0.5) * size * 0.06; }
      ctx.translate(jolt, 0);
      ctx.scale(pop, pop);
      drawName(ctx, S.name, {
        family: FONTS.montserrat, size,
        fill: { stops: [[0, "#fff07a"], [0.35, "#ffd92e"], [0.72, "#ffe56b"], [1, "#fff6c8"]], rotation: 90 },
        glow: [{ width: size * 0.22, color: "#ffd21a", alpha: 0.13 }, { width: size * 0.1, color: "#fff07a", alpha: 0.18 }],
        shadow: { dx: 0, dy: size * 0.08, color: "#2a1a00", alpha: 0.75 },
        shine: { pos: 0.5, alpha: flash, width: 0.9, rotation: 0 },
      });
      // bolts
      for (const b of bolts) {
        const k = b.k;
        const jit = Math.floor(t / 0.045);
        const kind = hash(75, k);
        let x0, y0, x1, y1;
        const reach = S.row ? 0.5 : 1;
        if (kind < 0.45) { // arc over the top
          x0 = (hash(76, k) - 0.8) * W * 0.6; y0 = -size * 0.25;
          x1 = x0 + (0.35 + hash(77, k) * 0.6) * W * reach; y1 = -size * (0.3 + 0.5 * hash(78, k) * reach);
        } else if (kind < 0.75) { // side whip
          const s = hash(79, k) < 0.5 ? -1 : 1;
          x0 = s * W * (0.15 + 0.3 * hash(80, k)); y0 = (hash(81, k) - 0.5) * size * 0.6;
          x1 = s * (W * 0.5 + size * (0.6 + 1.2 * hash(82, k)) * reach); y1 = y0 - size * (0.2 + 0.8 * hash(83, k)) * reach;
        } else { // across the letters
          x0 = -W * (0.2 + 0.35 * hash(84, k)); y0 = (hash(85, k) - 0.5) * size * 0.5;
          x1 = W * (0.2 + 0.35 * hash(86, k)); y1 = (hash(87, k) - 0.5) * size * 0.7;
        }
        const pts = boltPoints(x0, y0, x1, y1, 88 + k, jit, 0.42, 4);
        const a = 1 - b.u * b.u;
        strokePath(ctx, pts, size * 0.26, "#ffd21a", 0.14 * a);
        strokePath(ctx, pts, size * 0.1, "#ffe45c", 0.45 * a);
        strokePath(ctx, pts, size * 0.04, "#fffbe0", 0.95 * a);
        if (!S.row && hash(89, k) < 0.6) {
          const m = pts[Math.floor(pts.length * (0.3 + 0.4 * hash(90, k)))];
          const ang = Math.atan2(y1 - y0, x1 - x0) + (hash(91, k) - 0.5) * 2.4;
          const len = size * (0.4 + 0.6 * hash(92, k));
          const bp = boltPoints(m[0], m[1], m[0] + Math.cos(ang) * len, m[1] + Math.sin(ang) * len, 93 + k, jit, 0.45, 3);
          strokePath(ctx, bp, size * 0.07, "#ffe45c", 0.4 * a);
          strokePath(ctx, bp, size * 0.03, "#fffbe0", 0.9 * a);
        }
      }
      // pixel glints
      eachEvent(tt, 94, S.row ? 0.6 : 0.24, 0.5, 0.9, (k, u) => {
        const x = (hash(95, k) - 0.5) * (W + size * 0.8);
        const y = (hash(96, k) - 0.5) * size * 1.3;
        const s = size * (0.1 + 0.16 * hash(97, k)) * (S.row ? 0.7 : 1);
        const a = u < 0.6 ? 1 : 1 - (u - 0.6) / 0.4;
        softDot(ctx, x, y, s * 1.6, "#ffd21a", 0.35 * a);
        ctx.fillStyle = rgba("#fff3a6", a);
        ctx.fillRect(x - s / 2, y - s / 2, s, s);
      });
      if (tt < 0.5) {
        for (let i = 0; i < 6; i++) {
          const u = clamp01(tt / 0.5);
          const a = (i / 6) * TAU + 0.3;
          const d = (W * 0.4 + size * 0.6) * E.outCubic(u);
          const s = size * 0.18 * (1 - u);
          ctx.fillStyle = rgba("#fff3a6", 1 - u);
          ctx.fillRect(Math.cos(a) * d - s / 2, Math.sin(a) * d * 0.6 - s / 2, s, s);
        }
      }
      ctx.restore();
    },
  },
  // 8 ---------------------------------------------------------------------------------------------
  {
    id: "Glitch", name: "Glitch", rarity: "Legendary", price: "10,000 coins or Robux", font: "Builder Mono Bold",
    vfx: "RGB-split copies (cyan / magenta), slice tears every ~1.9 s, digital blocks, scanlines, a letter that flickers to a wrong glyph.",
    motion: "Boots up: types in letter by letter behind a block cursor, then a glitch burst.",
    rowNote: "RGB split + small slice tears every 3 s.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.mono, S.size * 0.04).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const tr = size * 0.04;
      const { L, W } = nameBox(ctx, S, FONTS.mono, tr);
      const n = L.chars.length;
      const typeEnd = 0.08 + n * 0.045;
      const typed = Math.min(n, Math.floor((t - 0.08) / 0.045) + 1);
      // burst windows
      let burst = 0, bk = -1;
      if (t > typeEnd && t < typeEnd + 0.3) { burst = 1; bk = 999; }
      eachEvent(t, 101, S.row ? 3 : 1.9, 0.3, 0.5, (k) => { burst = 1; bk = k; }, typeEnd + 0.4);
      const step = Math.floor(t / 0.05);
      const split = burst ? size * (0.08 + 0.1 * hash(102, step)) * (hash(103, step) < 0.5 ? -1 : 1) : size * 0.035 * (1 + 0.4 * Math.sin(t * 9));
      let swapI = -1, swapCh = "";
      eachEvent(t, 104, 0.9, 0.07, 0.8, (k) => { swapI = Math.floor(hash(105, k) * n); swapCh = "#$%&@!?01<>/"[Math.floor(hash(106, k) * 12)]; }, typeEnd + 0.4);
      const letters = (i) => {
        if (i >= typed) return { a: 0 };
        if (i === swapI) return { ch: swapCh };
        return null;
      };
      const layer = (c, dx, alpha) => ({
        family: FONTS.mono, size, tracking: tr, fill: c,
        letters: (i) => Object.assign({ dx }, letters(i) || {}, { a: i >= typed ? 0 : alpha }),
      });
      // render the three layers into an offscreen canvas so slices can be displaced
      const k = ctx.getTransform().a || 1;
      const pad = size * 1.2;
      const cw = Math.ceil((W + pad * 2) * k), ch = Math.ceil(size * 2.4 * k);
      const off = (this._off ||= document.createElement("canvas"));
      if (off.width !== cw || off.height !== ch) { off.width = cw; off.height = ch; }
      const o = off.getContext("2d");
      o.setTransform(1, 0, 0, 1, 0, 0);
      o.clearRect(0, 0, cw, ch);
      o.setTransform(k, 0, 0, k, cw / 2, ch / 2);
      o.globalCompositeOperation = "source-over";
      drawName(o, S.name, Object.assign(layer("#000000", 0, 0.55), { stroke: { width: size * 0.06, color: "#05040c" } }));
      o.globalCompositeOperation = "lighter";
      drawName(o, S.name, layer("#00e6ff", -split, 0.85));
      drawName(o, S.name, layer("#ff2bd6", split, 0.85));
      o.globalCompositeOperation = "source-over";
      drawName(o, S.name, Object.assign(layer("#f4fbff", 0, 1), { stroke: { width: size * 0.05, color: "#0d0a24" } }));
      // scanlines over the text only
      o.globalCompositeOperation = "source-atop";
      o.fillStyle = "rgba(10,0,30,0.13)";
      const gap = size * 0.12;
      const sh = (t * size * 0.6) % gap;
      for (let y = -size; y < size; y += gap) o.fillRect(-W, y + sh, W * 2, gap * 0.28);
      o.globalCompositeOperation = "source-over";
      // cursor while typing
      ctx.save();
      const bands = burst ? 5 : 1;
      let y0 = 0;
      for (let b = 0; b < bands; b++) {
        const hgt = b === bands - 1 ? ch - y0 : Math.floor(ch * (0.12 + 0.2 * hash(107, step, b)));
        const dx = burst ? (hash(108, step, b) < 0.45 ? (hash(109, step, b) - 0.5) * size * (S.row ? 0.4 : 0.9) * k : 0) : 0;
        if (hgt > 0) ctx.drawImage(off, 0, y0, cw, hgt, -cw / 2 / k + dx / k, -ch / 2 / k + y0 / k, cw / k, hgt / k);
        y0 += hgt;
        if (y0 >= ch) break;
      }
      if (t < typeEnd + 0.25 && Math.floor(t / 0.12) % 2 === 0) {
        const cx = typed > 0 ? L.chars[Math.min(n - 1, typed - 1)].cx + L.chars[Math.min(n - 1, typed - 1)].w / 2 + size * 0.12 : -W / 2;
        ctx.fillStyle = "rgba(0,240,255,0.9)";
        ctx.fillRect(cx, -size * 0.35, size * 0.32, size * 0.7);
      }
      // digital blocks
      const blocks = burst ? (S.row ? 3 : 7) : 0;
      for (let b = 0; b < blocks; b++) {
        const x = (hash(110, step, b) - 0.5) * (W + size * 1.5);
        const y = (hash(111, step, b) - 0.5) * size * 1.4;
        const w = size * (0.2 + 0.9 * hash(112, step, b));
        const h = size * (0.06 + 0.12 * hash(113, step, b));
        ctx.fillStyle = rgba(["#00e6ff", "#ff2bd6", "#ffffff"][Math.floor(hash(114, step, b) * 3)], 0.85);
        ctx.fillRect(x, y, w, h);
      }
      // pixel dust
      eachEvent(t, 115, S.row ? 0.5 : 0.18, 1.2, 1, (kk, u) => {
        const x = (hash(116, kk) - 0.5) * (W + size);
        const y = size * 0.3 - u * size * 1.2;
        const s = size * 0.06;
        ctx.fillStyle = rgba(hash(117, kk) < 0.5 ? "#00e6ff" : "#ff2bd6", (1 - u) * 0.9);
        ctx.fillRect(x, y, s, s);
      }, typeEnd);
      ctx.restore();
      void bk;
    },
  },
  // 9 ---------------------------------------------------------------------------------------------
  {
    id: "HoloFoil", name: "Holo Foil", rarity: "Legendary", price: "Robux", font: "Builder Sans ExtraBold",
    vfx: "Iridescent foil that shifts colour as the camera turns (like a holo card), prism diamond glints, drifting light motes.",
    motion: "Foil reveal on equip (0.5x to 1x with a twist and a white sweep). A rainbow sheen sweeps every 3.5 s.",
    rowNote: "Foil gradient that drifts + a sheen sweep + 1 glint.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.builderXB).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.builderXB);
      const cam = S.cam || 0;
      const e = clamp01(t / 0.55);
      ctx.save();
      ctx.globalAlpha *= fadeIn(t, 0.1);
      ctx.rotate(lerp(-0.3, 0, E.outBack(e)));
      const sc = lerp(0.5, 1, E.outBack(e, 2));
      ctx.scale(sc, sc);
      eachEvent(t, 121, S.row ? 0.8 : 0.3, 2.2, 1, (k, u) => {
        const x = (hash(122, k) - 0.5) * (W + size * 1.2);
        const y = size * 0.4 - u * size * 1.3;
        softDot(ctx, x, y, size * 0.07, HSV(hash(123, k), 0.35, 1), Math.sin(Math.PI * u) * 0.9);
      });
      const shift = cam * 0.6 + t * 0.05;
      let sheen = -1;
      const sp = (t - 0.7) % 3.5;
      if (t < 0.7) sheen = lerp(-0.2, 1.2, clamp01(t / 0.6));
      else if (sp < 0.8) sheen = lerp(-0.2, 1.2, E.inOutSine(sp / 0.8));
      drawName(ctx, S.name, {
        family: FONTS.builderXB, size,
        fill: { stops: [[0, "#ff9ae8"], [0.2, "#b9a8ff"], [0.4, "#7ce8ff"], [0.6, "#8dffc8"], [0.8, "#fff3a0"], [1, "#ff9ae8"]], rotation: 30, periodic: true, shift },
        stroke: { width: size * 0.07, color: { stops: [[0, "#ffffff"], [0.5, "#e6dcff"], [1, "#ffffff"]], rotation: 30, periodic: true, shift: -shift } },
        glow: [{ width: size * 0.22, color: "#c7b8ff", alpha: 0.14 }],
        shadow: { dx: 0, dy: size * 0.07, color: "#1a1030", alpha: 0.5 },
        shine: { pos: sheen, alpha: t < 0.7 ? 1 : 0.75, width: 0.14, rotation: 30 },
      });
      eachEvent(t, 124, S.row ? 1.1 : 0.38, 0.6, 0.9, (k, u) => {
        const x = (hash(125, k) - 0.5) * (W + size * 0.3);
        const y = (hash(126, k) - 0.5) * size * 1.0;
        const s = Math.sin(Math.PI * u);
        diamond(ctx, x, y, size * (0.14 + 0.12 * hash(127, k)) * s, 0, HSV(hash(128, k), 0.45, 1), 1);
      }, 0.3);
      ctx.restore();
    },
  },
  // 10 --------------------------------------------------------------------------------------------
  {
    id: "CosmicOrbit", name: "Cosmic Orbit", rarity: "Mythic", price: "Robux", font: "Builder Extended Bold",
    vfx: "Three stars orbit the name with comet trails (passing behind and in front), a breathing nebula, twinkling starfield; the outline gradient spins.",
    motion: "Warps in (a star streak, shockwave ring, 0 to 1.08 to 1). Glow pulses every 2.5 s.",
    rowNote: "Spinning outline + 1 orbiter riding the row + twinkles.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.builderExt).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.builderExt);
      ctx.save();
      // warp streak
      if (t < 0.32) {
        const u = clamp01(t / 0.25);
        const x = lerp(-W * 1.6, 0, E.inCubic(u));
        const g = ctx.createLinearGradient(x - W, 0, x, 0);
        g.addColorStop(0, "rgba(160,120,255,0)");
        g.addColorStop(1, "rgba(255,255,255,0.95)");
        ctx.strokeStyle = g;
        ctx.lineWidth = size * 0.08;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(x - W, 0);
        ctx.lineTo(x, 0);
        ctx.stroke();
        star4(ctx, x, 0, size * 0.35, 0, "#c79bff", 1);
      }
      const tt = t - 0.25;
      if (tt < 0) { ctx.restore(); return; }
      if (tt < 0.6) ring(ctx, 0, 0, (W * 0.85) * E.outCubic(tt / 0.6), size * 0.08 * (1 - tt / 0.6), "#d9c4ff", 1 - tt / 0.6);
      // nebula
      const neb = clamp01(tt / 0.5);
      const br = 0.8 + 0.2 * Math.sin(t * 1.6);
      ctx.save();
      ctx.scale(1, 0.45);
      softDot(ctx, -W * 0.18 + Math.sin(t * 0.7) * size * 0.2, 0, W * 0.55, "#7a3cff", 0.32 * neb * br);
      softDot(ctx, W * 0.22 + Math.cos(t * 0.6) * size * 0.2, 0, W * 0.45, "#1fd3e0", 0.22 * neb * (1.6 - br));
      ctx.restore();
      // orbiters
      const rx = W / 2 + size * (S.row ? 0.25 : 0.55), ry = size * (S.row ? 0.22 : 0.42), tilt = -0.12;
      const orbA = clamp01((tt - 0.3) / 0.5);
      const bodies = S.row ? [0] : [0, 1, 2];
      const colors = ["#ffffff", "#ff7ae0", "#7ae8ff"];
      const pos = (th) => {
        const x = rx * Math.cos(th), y = ry * Math.sin(th);
        return [x * Math.cos(tilt) - y * Math.sin(tilt), x * Math.sin(tilt) + y * Math.cos(tilt)];
      };
      const drawBody = (b, front) => {
        const th0 = t * 1.5 + (b * TAU) / 3;
        for (let j = 7; j >= 0; j--) {
          const th = th0 - j * 0.07;
          const isFront = Math.sin(th) > 0;
          if (isFront !== front) continue;
          const depth = isFront ? 1 : 0.62;
          const [x, y] = pos(th);
          const fade = (1 - j / 8) * orbA * (isFront ? 1 : 0.55);
          if (j === 0) {
            if (b === 0) star4(ctx, x, y, size * 0.26 * depth, t * 2, "#c79bff", fade);
            else { softDot(ctx, x, y, size * 0.22 * depth, colors[b], 0.6 * fade); dot(ctx, x, y, size * 0.07 * depth, "#ffffff", fade); }
          } else softDot(ctx, x, y, size * 0.1 * depth * (1 - j / 9), colors[b], 0.5 * fade);
        }
      };
      for (const b of bodies) drawBody(b, false);
      const pop = tt < 0.45 ? Math.max(0, E.outBack(tt / 0.45, 2.2)) : 1;
      const pulse = 1 + 0.4 * Math.sin((t * TAU) / 2.5);
      ctx.save();
      ctx.scale(pop, pop);
      drawName(ctx, S.name, {
        family: FONTS.builderExt, size,
        fill: { stops: [[0, "#ffffff"], [0.45, "#e0ceff"], [1, "#8a6bff"]], rotation: 90 },
        stroke: { width: size * 0.075, color: { stops: [[0, "#ff4fd8"], [0.5, "#4fd8ff"], [1, "#ff4fd8"]], rotation: (t * 60) % 360 } },
        glow: [{ width: size * 0.3, color: "#9a5cff", alpha: 0.1 * pulse }, { width: size * 0.16, color: "#c07bff", alpha: 0.18 }],
        shadow: { dx: 0, dy: size * 0.07, color: "#0b0420", alpha: 0.6 },
      });
      ctx.restore();
      for (const b of bodies) drawBody(b, true);
      eachEvent(t, 131, S.row ? 0.7 : 0.28, 0.9, 1, (k, u, age) => {
        const x = (hash(132, k) - 0.5) * (W + size * 1.6);
        const y = (hash(133, k) - 0.5) * size * 1.6;
        star4(ctx, x, y, size * (0.07 + 0.08 * hash(134, k)) * Math.sin(Math.PI * u), age, "#bfa6ff", 0.9, false);
      }, 0.5);
      ctx.restore();
    },
  },
  // 11 DEV ----------------------------------------------------------------------------------------
  {
    id: "Developer", name: "Developer", rarity: "Developer", price: "Not for sale (developers only)", font: "Builder Sans ExtraBold + Builder Mono",
    vfx: "A DEV badge with a shine, an outline that cycles through all the team inks, ink splats bursting behind letters with flung droplets.",
    motion: "Badge slams in from the left, letters pop out of an ink splat, badge shine every 3 s.",
    rowNote: "DEV badge before the name + ink-cycling outline.",
    pill(S) { return { w: S.size * 2.25, h: S.size * 0.95, gap: S.size * 0.3 }; },
    width(ctx, S) { const p = this.pill(S); return p.w + p.gap + nameBox(ctx, S, FONTS.builderXB).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { L, W } = nameBox(ctx, S, FONTS.builderXB);
      const P = this.pill(S);
      const total = P.w + P.gap + W;
      const nameX = -total / 2 + P.w + P.gap + W / 2;
      const pillX = -total / 2 + P.w / 2;
      const cyc = (tt) => {
        const f = tt / 1.6;
        const i = Math.floor(f);
        return mix(INKS[((i % INKS.length) + INKS.length) % INKS.length], INKS[(((i + 1) % INKS.length) + INKS.length) % INKS.length], E.smooth(f - i));
      };
      const ink = cyc(t);
      ctx.save();
      // splats behind the name
      ctx.save();
      ctx.translate(nameX, 0);
      const firstSplat = 0.3;
      if (t > firstSplat && t < firstSplat + 0.9) {
        const u = (t - firstSplat) / 0.9;
        splat(ctx, 0, 0, W * 0.42 * E.outBack(clamp01(u * 4)), 141, cyc(firstSplat), (1 - E.inQuad(u)) * 0.9);
      }
      eachEvent(t, 142, S.row ? 3.2 : 1.7, 1.1, 0.6, (k, u, age) => {
        const li = Math.floor(hash(143, k) * L.chars.length);
        const c = L.chars[li];
        const col = cyc(t - age);
        const r = size * (S.row ? 0.25 : 0.38);
        const g = E.outBack(clamp01(age / 0.18), 2.5);
        splat(ctx, c.cx, size * 0.05, r * g, 144 + k, col, (u < 0.7 ? 0.85 : 0.85 * (1 - (u - 0.7) / 0.3)));
        if (!S.row) {
          for (let j = 0; j < 3; j++) {
            const a = -Math.PI / 2 + (hash(145, k, j) - 0.5) * 2.6;
            const v = size * (2.4 + 1.6 * hash(146, k, j));
            const x = c.cx + Math.cos(a) * v * age;
            const y = size * 0.05 + Math.sin(a) * v * age + size * 8 * age * age;
            drop(ctx, x, y, size * 0.06, 1.1, col, 1 - u);
          }
        }
      }, 1.2);
      ctx.restore();
      // name
      ctx.save();
      ctx.translate(nameX, 0);
      drawName(ctx, S.name, {
        family: FONTS.builderXB, size,
        fill: { stops: [[0, "#ffffff"], [1, "#e4e8ff"]], rotation: 90 },
        stroke: { width: size * 0.1, color: rgba(ink) },
        glow: [{ width: size * 0.22, color: rgba(ink), alpha: 0.16 }],
        shadow: { dx: 0, dy: size * 0.08, color: "#08070f", alpha: 0.55 },
        letters: (i) => {
          const st = 0.32 + i * 0.03;
          const u = clamp01((t - st) / 0.3);
          return { s: E.outBack(u, 2.2), a: clamp01(u * 3) };
        },
      });
      ctx.restore();
      // badge
      const pu = clamp01(t / 0.35);
      ctx.save();
      ctx.translate(pillX + lerp(-size * 2.2, 0, E.outBack(pu, 1.6)), 0);
      ctx.rotate(lerp(-0.35, 0, E.outBack(pu)));
      ctx.globalAlpha *= clamp01(pu * 3);
      const bw = P.w, bh = P.h;
      ctx.save();
      ctx.shadowColor = "rgba(0,0,0,0.45)";
      ctx.shadowOffsetY = size * 0.07;
      roundRect(ctx, -bw / 2, -bh / 2, bw, bh, bh / 2);
      ctx.fillStyle = "rgba(20,18,31,0.95)";
      ctx.fill();
      ctx.restore();
      roundRect(ctx, -bw / 2, -bh / 2, bw, bh, bh / 2);
      const bg = ctx.createLinearGradient(-bw / 2, 0, bw / 2, 0);
      bg.addColorStop(0, rgba(cyc(t)));
      bg.addColorStop(0.5, rgba(cyc(t + 0.8)));
      bg.addColorStop(1, rgba(cyc(t + 1.6)));
      ctx.lineWidth = Math.max(1.5, size * 0.07);
      ctx.strokeStyle = bg;
      ctx.stroke();
      ctx.font = `${size * 0.42}px ${FONTS.mono}`;
      ctx.textAlign = "center";
      ctx.textBaseline = "middle";
      ctx.fillStyle = rgba(ink);
      ctx.fillText("</>", -bw * 0.22, size * 0.02);
      ctx.font = `${size * 0.5}px ${FONTS.builderXB}`;
      ctx.fillStyle = "#ffffff";
      ctx.fillText("DEV", bw * 0.17, size * 0.03);
      // badge shine (UiFx.Shine on the badge art)
      const sp = (t - 0.6) % 3;
      if (t > 0.6 && sp < 0.6) {
        const x = lerp(-bw * 0.8, bw * 0.8, sp / 0.6);
        ctx.save();
        roundRect(ctx, -bw / 2, -bh / 2, bw, bh, bh / 2);
        ctx.clip();
        const sg = ctx.createLinearGradient(x - bh * 0.6, 0, x + bh * 0.6, 0);
        sg.addColorStop(0, "rgba(255,255,255,0)");
        sg.addColorStop(0.5, "rgba(255,255,255,0.55)");
        sg.addColorStop(1, "rgba(255,255,255,0)");
        ctx.fillStyle = sg;
        ctx.fillRect(-bw / 2, -bh / 2, bw, bh);
        ctx.restore();
      }
      ctx.restore();
      ctx.restore();
    },
  },
];
const TAG_BY_ID = Object.fromEntries(TAGS.map((t) => [t.id, t]));
