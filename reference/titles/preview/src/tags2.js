// Set 2: 13 tags drawn from the user's 12:05 reference videos (a showcase VFX pack). Original art and names; the
// big cloud / card / moon / vortex layers are 3-D ParticleEmitters or Beams in Roblox (LightEmission = additive),
// the name itself stays a BillboardGui label. Same S contract as tags.js; S.world = { u } in the in-match scene.
Object.assign(FONTS, {
  oswald: "RbxOswald", merri: "RbxMerri", titillium: "RbxTitillium", denk: "RbxDenk", grenze: "RbxGrenze",
  arimo: "RbxArimo", marker: "RbxMarker", zekton: "RbxZekton", roboto: "RbxRoboto",
});
const bez = (p0, p1, p2, p3, u) => {
  const v = 1 - u;
  return [v * v * v * p0[0] + 3 * v * v * u * p1[0] + 3 * v * u * u * p2[0] + u * u * u * p3[0], v * v * v * p0[1] + 3 * v * v * u * p1[1] + 3 * v * u * u * p2[1] + u * u * u * p3[1]];
};
const PURPLE_FIRE = ["#5a12b0", "#a03cff", "#e0a6ff", "#f6e0ff"];
const GREEN_FIRE = ["#0fa82a", "#5cff3a", "#d4ff7a", "#f0ffd0"];

const SET2 = [
  // 12 -------------------------------------------------------------------------------------------
  {
    id: "NebulaDrift", name: "Nebula Drift", rarity: "Epic", price: "4,500 coins", font: "Montserrat Black", set: 2, ref: "your 12:05:06 video (blue)",
    vfx: "A blue nebula cloud (additive smoke puffs) breathes behind the name, white five-point stars twinkle, star dust drifts.",
    motion: "The cloud blooms open (0.7 s) and the name rises 30 % of its height into place. Idle: slow cloud spin.",
    rowNote: "Small cloud inside the row + 1 star at a time.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.montBlack).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.montBlack);
      const k = S.row ? 0.55 : 1;
      puffCloud(ctx, t, { seed: 1201, n: S.row ? 5 : 10, rx: W * 0.5 + size * 0.5 * k, ry: size * 0.72 * k, size: [size * 0.95 * k, size * 1.8 * k], colors: ["#1f5fe0", "#3c8cff", "#0e2f8a", "#5fa8ff"], alpha: 0.5, spin: 0.18, add: true, grow: E.outCubic(clamp01(t / 0.7)) });
      eachEvent(t, 1202, S.row ? 0.3 : 0.07, 1.6, 1, (kk, u) => {
        const x = (hash(1204, kk) - 0.5) * (W + size * 2 * k), y = (hash(1205, kk) - 0.5) * size * 1.5 * k - u * size * 0.3;
        dot(ctx, x, y, size * 0.025, "#cfe8ff", Math.sin(Math.PI * u) * 0.9);
      });
      ctx.save();
      ctx.globalAlpha *= clamp01(t / 0.4);
      ctx.translate(0, (1 - E.outCubic(clamp01(t / 0.5))) * size * 0.3);
      drawName(ctx, S.name, {
        family: FONTS.montBlack, size,
        fill: { stops: [[0, "#f4fbff"], [0.45, "#a8d6ff"], [1, "#5b9dff"]], rotation: 90 },
        stroke: { width: size * 0.05, color: "#0b2a66" },
        glow: [{ width: size * 0.24, color: "#3c8cff", alpha: 0.14 }],
        shadow: { dx: 0, dy: size * 0.06, color: "#020a24", alpha: 0.6 },
      });
      ctx.restore();
      eachEvent(t, 1203, S.row ? 0.8 : 0.22, 0.9, 0.9, (kk, u, age) => {
        const x = (hash(1206, kk) - 0.5) * (W + size * 1.6 * k), y = (hash(1207, kk) - 0.5) * size * 1.4 * k;
        const s = u < 0.3 ? E.outBack(u / 0.3) : 1 - E.inQuad((u - 0.3) / 0.7);
        star5(ctx, x, y, size * (0.12 + 0.14 * hash(1208, kk)) * k * s, age * 0.8, "#7fb8ff", 1);
      }, 0.2);
    },
  },
  // 13 -------------------------------------------------------------------------------------------
  {
    id: "HighRoller", name: "High Roller", rarity: "Legendary", price: "10,000 coins or Robux", font: "Oswald Bold", set: 2, ref: "your 12:05:06 video (red cards)",
    vfx: "Red casino smoke behind the name; playing cards (diamonds and hearts) fly out, spin and flip; red sparks.",
    motion: "A deck bursts open on equip (12 cards fan out) and the name slams in. Every 2.2 s a 'jackpot' pulse.",
    rowNote: "Red glow + 1 card flicking through the row.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.oswald).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.oswald);
      const k = S.row ? 0.55 : 1;
      puffCloud(ctx, t, { seed: 1301, n: S.row ? 5 : 9, rx: W * 0.5 + size * 0.55 * k, ry: size * 0.75 * k, size: [size * 0.9 * k, size * 1.7 * k], colors: ["#c0120a", "#ff2a12", "#7a0806", "#ff5a1a"], alpha: 0.5, spin: 0.2, add: true, grow: E.outCubic(clamp01(t / 0.5)) });
      const cards = (front) => eachEvent(t, 1302, S.row ? 0.9 : 0.2, 1.5, 0.8, (kk, u, age) => {
        if ((hash(1303, kk) < 0.25) !== front) return;
        const side = hash(1304, kk) < 0.5 ? -1 : 1;
        const x0 = side * (W * 0.35 + hash(1305, kk) * size * 0.4), y0 = (hash(1315, kk) - 0.5) * size * 0.5;
        const vx = side * (0.4 + hash(1306, kk)) * size * 1.8 * k, vy = -(0.4 + hash(1307, kk)) * size * 1.5 * k;
        const x = x0 + vx * age, y = y0 + vy * age + size * 1.4 * age * age * k;
        const rot = (hash(1308, kk) - 0.5) * 1.4 + age * (hash(1309, kk) - 0.5) * 5;
        const flip = Math.cos(age * (3 + hash(1310, kk) * 5));
        const a = u < 0.12 ? u / 0.12 : 1 - E.inQuad((u - 0.12) / 0.88);
        card(ctx, x, y, size * (0.3 + 0.12 * hash(1311, kk)) * k, rot, flip, kk % 2, a);
      }, 0.4);
      cards(false);
      if (t < 1.1 && !S.row) {
        for (let i = 0; i < 12; i++) {
          const u = clamp01((t - 0.05) / 1.0);
          const a = (i / 12) * TAU + 0.2;
          const d = (W * 0.45 + size * 0.9) * E.outCubic(u);
          card(ctx, Math.cos(a) * d, Math.sin(a) * d * 0.55, size * 0.36, a + u * 3, Math.cos(u * 9 + i), i % 2, 1 - E.inQuad(u));
        }
      }
      const slam = t < 0.4 ? lerp(1.5, 1, E.outBack(t / 0.4, 2)) : 1;
      const jack = 1 + 0.07 * springKick(((t - 1) % 2.2 + 2.2) % 2.2, 3, 6) * (t > 1 ? 1 : 0);
      ctx.save();
      ctx.globalAlpha *= fadeIn(t, 0.08);
      ctx.scale(slam * jack, slam * jack);
      drawName(ctx, S.name, {
        family: FONTS.oswald, size: size * 1.06,
        fill: { stops: [[0, "#ffe680"], [0.4, "#ff9a1a"], [1, "#e8261a"]], rotation: 90 },
        stroke: { width: size * 0.065, color: "#ffe38a" },
        glow: [{ width: size * 0.16, color: "#5a0000", alpha: 0.85 }, { width: size * 0.3, color: "#ff2a12", alpha: 0.16 }],
        shadow: { dx: 0, dy: size * 0.07, color: "#2a0000", alpha: 0.6 },
      });
      ctx.restore();
      cards(true);
      eachEvent(t, 1312, S.row ? 0.5 : 0.12, 0.7, 1, (kk, u) => {
        const x = (hash(1313, kk) - 0.5) * (W + size * 1.6 * k), y = (hash(1314, kk) - 0.5) * size * 1.4 * k;
        softDot(ctx, x, y, size * 0.08, "#ff4a2a", (1 - u) * 0.8);
        dot(ctx, x, y, size * 0.025, "#fff0e0", 1 - u);
      });
    },
  },
  // 14 -------------------------------------------------------------------------------------------
  {
    id: "RoyalFireworks", name: "Royal Fireworks", rarity: "Epic", price: "5,000 coins", font: "Merriweather (outline-bolded)", set: 2, ref: "your 12:05:06 video (serif + gold swirl)",
    vfx: "Gold calligraphy ribbons curl around a serif name, fireworks burst beside it every 1.3 s, ember glow behind, gold sparks fall.",
    motion: "The ribbons draw themselves in (0.7 s) as the name fades up, then the first firework pops. A light glint rides each ribbon.",
    rowNote: "One ribbon under the name + small fireworks.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.merri).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.merri);
      const k = S.row ? 0.5 : 1;
      puffCloud(ctx, t, { seed: 1401, n: S.row ? 4 : 7, rx: W * 0.45 + size * 0.3 * k, ry: size * 0.6 * k, size: [size * 0.8 * k, size * 1.4 * k], colors: ["#a01208", "#ff5a12", "#5a0805"], alpha: 0.45, spin: 0.15, add: true, grow: E.outCubic(clamp01(t / 0.6)) });
      const gold = [[0, "#fff1a0"], [0.5, "#ffc12a"], [1, "#ff8a1a"]];
      const R1 = [[-W * 0.62, size * 0.12], [-W * 0.3, size * 0.95 * k + size * 0.1], [W * 0.35, size * 0.85 * k + size * 0.1], [W * 0.62, -size * 0.08]];
      const R2 = [[-W * 0.6, size * 0.25], [-W * 0.78, -size * 0.75], [-W * 0.1, -size * 0.9], [W * 0.18, -size * 0.55]];
      const u1 = E.outCubic(clamp01((t - 0.1) / 0.7)), u2 = E.outCubic(clamp01((t - 0.35) / 0.6));
      ribbon(ctx, ...R1, size * 0.13 * (S.row ? 0.7 : 1), u1, gold, 0.95);
      if (!S.row) ribbon(ctx, ...R2, size * 0.1, u2, gold, 0.9);
      ctx.save();
      ctx.globalAlpha *= clamp01(t / 0.45);
      const sc = lerp(0.9, 1, E.outCubic(clamp01(t / 0.45)));
      ctx.scale(sc, sc);
      const fill = { stops: [[0, "#ffe08a"], [0.45, "#ff8a1a"], [1, "#c8160c"]], rotation: 90 };
      drawName(ctx, S.name, {
        family: FONTS.merri, size,
        fill,
        stroke: { width: size * 0.035, color: fill },
        glow: [{ width: size * 0.12, color: "#3a0500", alpha: 0.95 }, { width: size * 0.3, color: "#ff5a1a", alpha: 0.12 }],
      });
      ctx.restore();
      if (t > 0.9) {
        for (const [R, w] of [[R1, 1], [R2, 0.8]]) {
          if (S.row && w < 1) continue;
          const p = bez(...R, ((t * 0.35 + w) % 1));
          softDot(ctx, p[0], p[1], size * 0.18 * w, "#fff6c0", 0.85);
          star4(ctx, p[0], p[1], size * 0.12 * w, t, "#ffd23a", 0.9, false);
        }
      }
      firework(ctx, W * 0.62, -size * 0.25, size * 0.75 * k, (t - 0.55) / 0.9, "#ffd23a", 1499);
      eachEvent(t, 1402, S.row ? 2.4 : 1.3, 0.9, 0.6, (kk, u) => {
        const side = hash(1403, kk) < 0.5 ? 1 : -1;
        const x = side * (W * 0.55 + size * 0.5 * hash(1404, kk) * k), y = -(size * 0.15 + hash(1405, kk) * size * 0.6 * k);
        firework(ctx, x, y, size * (0.5 + 0.3 * hash(1406, kk)) * k, u, hash(1407, kk) < 0.5 ? "#ffd23a" : "#ff7a2a", 1408 + kk);
      }, 1.6);
      eachEvent(t, 1409, S.row ? 0.5 : 0.14, 1.1, 1, (kk, u) => {
        const x = (hash(1410, kk) - 0.5) * (W + size * k), y = -size * 0.4 * k + u * size * 1.2 * k;
        dot(ctx, x, y, size * 0.03, "#ffd86a", (1 - u) * 0.9);
      }, 0.6);
    },
  },
  // 15 -------------------------------------------------------------------------------------------
  {
    id: "GoldRush", name: "Gold Rush", rarity: "Legendary", price: "10,000 coins or Robux", font: "Titillium Web Bold", set: 2, ref: "your 12:05:06 video (gold streak)",
    vfx: "A glowing molten-gold band behind the name with gold bars streaking through it at different speeds, sparks flying off the ends.",
    motion: "The band wipes open from the centre (0.4 s), then the name. A bright shine crosses the letters every 2.6 s.",
    rowNote: "A thin gold band with streaks behind the name (fits the row perfectly).",
    width(ctx, S) { return nameBox(ctx, S, FONTS.titillium).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.titillium);
      const grow = E.outCubic(clamp01(t / 0.4));
      const bw = (W + size * (S.row ? 1.2 : 2.6)) * grow, bh = size * (S.row ? 0.75 : 0.95);
      if (bw > 1) {
        ctx.save();
        ctx.globalCompositeOperation = "lighter";
        ctx.save();
        ctx.scale(1, bh / bw);
        softDot(ctx, 0, 0, bw * 0.62, "#ff9a1a", 0.35 * (0.92 + 0.08 * Math.sin(t * 13)));
        ctx.restore();
        const g = ctx.createLinearGradient(-bw / 2, 0, bw / 2, 0);
        g.addColorStop(0, "rgba(255,170,30,0)");
        g.addColorStop(0.2, "rgba(255,190,50,0.55)");
        g.addColorStop(0.5, "rgba(255,226,122,0.7)");
        g.addColorStop(0.8, "rgba(255,190,50,0.55)");
        g.addColorStop(1, "rgba(255,170,30,0)");
        ctx.fillStyle = g;
        roundRect(ctx, -bw / 2, -bh / 2, bw, bh, bh * 0.3);
        ctx.fill();
        ctx.save();
        roundRect(ctx, -bw / 2, -bh / 2, bw, bh, bh * 0.3);
        ctx.clip();
        const n = S.row ? 8 : 16;
        for (let i = 0; i < n; i++) {
          const len = size * (0.3 + 1.3 * hash(1501, i));
          const sp = size * (1.4 + 2.8 * hash(1502, i));
          const Lw = bw + len;
          const x = ((hash(1503, i) * Lw - t * sp) % Lw + Lw) % Lw - Lw / 2;
          const y = (hash(1504, i) - 0.5) * bh * 0.85;
          const h = size * (0.05 + 0.12 * hash(1505, i));
          ctx.fillStyle = rgba(hash(1506, i) < 0.3 ? "#ffffff" : "#fff1a8", 0.55);
          ctx.fillRect(x, y - h / 2, len, h);
        }
        ctx.restore();
        ctx.restore();
      }
      eachEvent(t, 1507, S.row ? 0.25 : 0.08, 0.6, 1, (kk, u, age) => {
        const side = hash(1508, kk) < 0.5 ? -1 : 1;
        const x = side * (bw / 2 - size * 0.2) + side * age * size * (1.5 + hash(1509, kk) * 2);
        const y = (hash(1510, kk) - 0.5) * bh - age * size * 0.6;
        ctx.fillStyle = rgba("#ffe27a", 1 - u);
        ctx.fillRect(x, y, size * 0.06, size * 0.06);
      }, 0.3);
      let shine = -1;
      const sp = (t - 0.6) % 2.6;
      if (t > 0.6 && sp < 0.6) shine = lerp(-0.2, 1.2, E.inOutSine(sp / 0.6));
      ctx.save();
      ctx.globalAlpha *= clamp01((t - 0.15) / 0.25);
      drawName(ctx, S.name, {
        family: FONTS.titillium, size,
        fill: { stops: [[0, "#fff7c8"], [0.4, "#ffd23a"], [0.75, "#f0a21a"], [1, "#c27410"]], rotation: 90 },
        stroke: { width: size * 0.06, color: "#4a2a00" },
        shadow: { dx: 0, dy: size * 0.07, color: "#1a0e00", alpha: 0.6 },
        shine: { pos: shine, alpha: 0.85, width: 0.14, rotation: 15 },
      });
      ctx.restore();
    },
  },
  // 16 -------------------------------------------------------------------------------------------
  {
    id: "FangCrest", name: "Fang Crest", rarity: "Mythic", price: "Robux", font: "Denk One", set: 2, ref: "your 12:05:53 video (purple crest)",
    vfx: "A purple fanged crest behind the name: flaming bat wings that fade to orange tips, a single blinking eye, fangs above and below the name, purple fire on top, embers.",
    motion: "Wings unfold (0.6 s, back-out), the fangs bite down around the name, the eye opens. Idle: wing flap, fire flicker, blink every 4 s.",
    rowNote: "Fangs above / below the name + purple glow (the wings don't fit a row).",
    width(ctx, S) { return nameBox(ctx, S, FONTS.denk).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.denk);
      const s = size;
      const row = S.row;
      ctx.save();
      // glow + face
      const fa = clamp01(t / 0.3);
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      ctx.scale(1, row ? 0.5 : 0.8);
      softDot(ctx, 0, -s * 0.1, (W * 0.55 + s * 0.6) * (row ? 0.8 : 1), "#9a2cff", 0.45 * fa * (0.9 + 0.1 * Math.sin(t * 5)));
      ctx.restore();
      if (!row) {
        // wings
        const unfold = E.outBack(clamp01(t / 0.6), 1.4);
        const flap = 0.06 * Math.sin(t * 3) * clamp01(t - 0.6);
        for (const sd of [-1, 1]) {
          ctx.save();
          ctx.translate(sd * s * 0.55, -s * 0.15);
          ctx.rotate(sd * (lerp(-1.1, 0, unfold) + flap));
          const tipX = sd * (W * 0.5 + s * 1.2), tipY = s * 0.25;
          const g = ctx.createLinearGradient(0, 0, tipX, 0);
          g.addColorStop(0, "#b03cff");
          g.addColorStop(0.55, "#ff5ac8");
          g.addColorStop(0.8, "#ff8a1a");
          g.addColorStop(1, "#ffe14a");
          ctx.fillStyle = g;
          ctx.beginPath();
          ctx.moveTo(0, -s * 0.45);
          ctx.bezierCurveTo(tipX * 0.35, -s * 1.05, tipX * 0.85, -s * 0.75, tipX, tipY);
          ctx.bezierCurveTo(tipX * 0.82, -s * 0.05, tipX * 0.72, s * 0.15, tipX * 0.6, s * 0.05);
          ctx.bezierCurveTo(tipX * 0.5, s * 0.25, tipX * 0.38, s * 0.2, tipX * 0.3, s * 0.12);
          ctx.bezierCurveTo(tipX * 0.2, s * 0.3, tipX * 0.1, s * 0.25, 0, s * 0.15);
          ctx.closePath();
          ctx.fill();
          ctx.lineWidth = s * 0.05;
          ctx.strokeStyle = "#2a0838";
          ctx.stroke();
          ctx.strokeStyle = "rgba(255,230,180,0.75)";
          ctx.lineWidth = s * 0.03;
          ctx.beginPath();
          ctx.moveTo(tipX * 0.15, -s * 0.55);
          ctx.quadraticCurveTo(tipX * 0.6, -s * 0.75, tipX * 0.93, tipY - s * 0.15);
          ctx.stroke();
          ctx.restore();
        }
        // fire crown
        for (let i = 0; i < 3; i++) {
          const fx = (i - 1) * s * 0.35;
          const h = s * (0.9 + 0.3 * (i === 1)) * (0.75 + 0.25 * Math.sin(t * 11 + i * 2)) * fa;
          ctx.save();
          ctx.globalCompositeOperation = "lighter";
          flameC(ctx, fx, -s * 0.85, h, s * 0.5, Math.sin(t * 6 + i) * 0.3, 1, PURPLE_FIRE);
          ctx.restore();
        }
        // face + eye
        ctx.save();
        const fg = ctx.createRadialGradient(0, -s * 0.2, s * 0.1, 0, -s * 0.2, s * 1.1);
        fg.addColorStop(0, "rgba(120,40,190,0.95)");
        fg.addColorStop(1, "rgba(42,8,56,0.9)");
        ctx.fillStyle = fg;
        ctx.globalAlpha *= fa;
        ctx.beginPath();
        ctx.ellipse(0, -s * 0.15, W * 0.42 + s * 0.35, s * 0.9, 0, 0, TAU);
        ctx.fill();
        ctx.restore();
        const blinkT = (t - 0.6) % 4;
        const open = t < 0.6 ? 0 : clamp01((t - 0.6) / 0.15) * (blinkT > 3.85 ? Math.abs(blinkT - 3.925) / 0.075 : 1);
        ctx.save();
        ctx.translate(0, -s * 0.78);
        ctx.scale(1, Math.max(0.05, open));
        softDot(ctx, 0, 0, s * 0.35, "#ff7ae0", 0.6);
        ctx.fillStyle = "#ffe6fb";
        ctx.beginPath();
        ctx.ellipse(0, 0, s * 0.2, s * 0.17, 0, 0, TAU);
        ctx.fill();
        ctx.fillStyle = "#5a0a6a";
        ctx.beginPath();
        ctx.ellipse(Math.sin(t * 0.8) * s * 0.05, 0, s * 0.07, s * 0.11, 0, 0, TAU);
        ctx.fill();
        ctx.restore();
      }
      // fangs
      const bite = E.outBack(clamp01((t - 0.25) / 0.3), 2);
      const fangRow = (y0, dir, n, from) => {
        const y = lerp(from, y0, bite);
        const span = W * 0.55;
        for (let i = 0; i < n; i++) {
          const x = lerp(-span / 2, span / 2, n === 1 ? 0.5 : i / (n - 1));
          const len = s * (i === 0 || i === n - 1 ? 0.36 : 0.22) * (row ? 0.6 : 1);
          ctx.fillStyle = rgba("#ffe0f6", bite);
          ctx.beginPath();
          ctx.moveTo(x - s * 0.1, y);
          ctx.lineTo(x + s * 0.1, y);
          ctx.lineTo(x, y + dir * len);
          ctx.closePath();
          ctx.fill();
        }
      };
      fangRow(-s * 0.42, 1, 5, -s * 0.95);
      fangRow(s * 0.48, -1, 5, s * 1.0);
      drawName(ctx, S.name, {
        family: FONTS.denk, size,
        fill: { stops: [[0, "#ff9ad0"], [1, "#e0287a"]], rotation: 90 },
        stroke: { width: size * 0.06, color: "#2a0420" },
        glow: [{ width: size * 0.24, color: "#c03cff", alpha: 0.18 }],
        letters: () => ({ a: clamp01((t - 0.15) / 0.3) }),
      });
      eachEvent(t, 1601, row ? 0.6 : 0.15, 1.4, 1, (kk, u, age) => {
        const x = (hash(1602, kk) - 0.5) * (W + s * 2) * (row ? 0.6 : 1);
        const y = -s * 0.2 - age * s * 0.9 + Math.sin(age * 5 + kk) * s * 0.1;
        softDot(ctx, x, y, s * 0.07, "#ff9a2a", (1 - u) * 0.8);
      }, 0.6);
      ctx.restore();
    },
  },
  // 17 -------------------------------------------------------------------------------------------
  {
    id: "BloodMoon", name: "Blood Moon", rarity: "Legendary", price: "Robux", font: "Grenze Gotisch Bold", set: 2, ref: "your 12:06:27 video (red moon)",
    vfx: "A cratered red moon rises behind the name inside a dark haze, its glow pulses and its surface slowly turns; red embers drift.",
    motion: "The moon rises from below (0.8 s) while the gothic name fades in. Idle: glow pulse every 3 s.",
    rowNote: "A small moon behind the first letters + dark haze.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.grenze).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.grenze);
      const k = S.row ? 0.5 : 1;
      puffCloud(ctx, t, { seed: 1701, n: S.row ? 4 : 8, rx: W * 0.55 + size * 0.4 * k, ry: size * 0.75 * k, size: [size * 0.9 * k, size * 1.6 * k], colors: ["#1a0508", "#2a0a12", "#120206"], alpha: 0.85, spin: 0.12, grow: E.outCubic(clamp01(t / 0.6)) });
      const R = size * 0.95 * k;
      const mx = -W * 0.28, my = -size * 0.05 * k + (1 - E.outCubic(clamp01(t / 0.8))) * size * 1.2;
      const ma = clamp01(t / 0.5);
      const pulse = 0.8 + 0.2 * Math.sin((t * TAU) / 3);
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      softDot(ctx, mx, my, R * 1.9, "#ff1a1a", 0.32 * ma * pulse);
      ctx.restore();
      ctx.save();
      ctx.globalAlpha *= ma;
      const g = ctx.createRadialGradient(mx - R * 0.3, my - R * 0.3, R * 0.1, mx, my, R);
      g.addColorStop(0, "#ff5a48");
      g.addColorStop(0.5, "#c8140f");
      g.addColorStop(1, "#4a0404");
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(mx, my, R, 0, TAU);
      ctx.fill();
      ctx.clip();
      for (let i = 0; i < 9; i++) {
        const a = hash(1702, i) * TAU + t * 0.08;
        const d = Math.sqrt(hash(1703, i)) * R * 0.85;
        const cx = mx + Math.cos(a) * d, cy = my + Math.sin(a) * d * 0.9;
        dot(ctx, cx, cy, R * (0.06 + 0.12 * hash(1704, i)), "#6a0606", 0.45);
      }
      ctx.restore();
      ctx.save();
      ctx.globalAlpha *= ma;
      ctx.strokeStyle = "rgba(255,120,100,0.6)";
      ctx.lineWidth = R * 0.05;
      ctx.beginPath();
      ctx.arc(mx, my, R * 0.97, -1.2, 0.5);
      ctx.stroke();
      ctx.restore();
      ctx.save();
      ctx.globalAlpha *= clamp01((t - 0.3) / 0.4);
      drawName(ctx, S.name, {
        family: FONTS.grenze, size: size * 1.1,
        fill: { stops: [[0, "#ff6a5a"], [1, "#a00c0c"]], rotation: 90 },
        stroke: { width: size * 0.07, color: "#0d0000" },
        glow: [{ width: size * 0.22, color: "#000000", alpha: 0.4 }],
        shadow: { dx: 0, dy: size * 0.07, color: "#000000", alpha: 0.6 },
      });
      ctx.restore();
      eachEvent(t, 1705, S.row ? 0.6 : 0.16, 1.5, 1, (kk, u, age) => {
        const x = (hash(1706, kk) - 0.5) * (W + size * 1.6 * k), y = (hash(1707, kk) - 0.3) * size * k - age * size * 0.5;
        softDot(ctx, x, y, size * 0.06, "#ff2a1a", Math.sin(Math.PI * u) * 0.8);
      }, 0.5);
    },
  },
  // 18 -------------------------------------------------------------------------------------------
  {
    id: "Eclipse", name: "Eclipse", rarity: "Mythic", price: "Robux", font: "Arimo Bold", set: 2, ref: "your 12:06:27 video (eclipse + flare)",
    vfx: "A black eclipse disc with a flickering orange corona and turning rays sits behind the name; a long lens-flare streak cuts through it; a diamond-ring sparkle flashes on the rim.",
    motion: "A bright sun appears, the dark disc slides across it (0.5 s) and the flare flashes. Idle: rays turn, flare breathes.",
    rowNote: "Small eclipse behind the name + the flare streak along the row.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.arimo).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.arimo);
      const k = S.row ? 0.55 : 1;
      const r = size * 0.62 * k;
      puffCloud(ctx, t, { seed: 1801, n: S.row ? 3 : 7, rx: W * 0.45 + size * 0.3 * k, ry: size * 0.6 * k, size: [size * 0.8 * k, size * 1.4 * k], colors: ["#140608", "#22090c"], alpha: 0.75, spin: 0.1, grow: E.outCubic(clamp01(t / 0.5)) });
      const ca = clamp01(t / 0.25);
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      const cg = ctx.createRadialGradient(0, 0, r * 0.9, 0, 0, r * 2.3);
      cg.addColorStop(0, rgba("#fff0a0", 0.95 * ca));
      cg.addColorStop(0.25, rgba("#ff9a1a", 0.7 * ca));
      cg.addColorStop(1, "rgba(255,80,10,0)");
      ctx.fillStyle = cg;
      ctx.beginPath();
      ctx.arc(0, 0, r * 2.3, 0, TAU);
      ctx.fill();
      for (let i = 0; i < 18; i++) {
        const a = (i / 18) * TAU + t * 0.15;
        const L = r * (1.5 + 0.7 * hash(1802, i) + 0.25 * Math.sin(t * 6 + i));
        ctx.fillStyle = rgba(i % 2 ? "#ffb42a" : "#ffe27a", 0.45 * ca);
        ctx.beginPath();
        ctx.moveTo(Math.cos(a - 0.06) * r, Math.sin(a - 0.06) * r);
        ctx.lineTo(Math.cos(a) * L, Math.sin(a) * L);
        ctx.lineTo(Math.cos(a + 0.06) * r, Math.sin(a + 0.06) * r);
        ctx.closePath();
        ctx.fill();
      }
      // flare
      const fl = (0.65 + 0.35 * Math.sin(t * 2.2)) * clamp01((t - 0.45) / 0.15) + (t > 0.45 && t < 0.8 ? 1 - (t - 0.45) / 0.35 : 0);
      const fw = W * (S.row ? 0.9 : 1.7) + size;
      const lg = ctx.createLinearGradient(-fw, 0, fw, 0);
      lg.addColorStop(0, "rgba(255,160,40,0)");
      lg.addColorStop(0.5, rgba("#fff6d0", Math.min(1, fl)));
      lg.addColorStop(1, "rgba(255,160,40,0)");
      ctx.fillStyle = lg;
      ctx.fillRect(-fw, -size * 0.025, fw * 2, size * 0.05);
      ctx.save();
      ctx.scale(1, 0.08);
      softDot(ctx, 0, 0, fw * 0.8, "#ff9a1a", 0.5 * Math.min(1, fl));
      ctx.restore();
      ctx.restore();
      // the disc slides in from the right
      const dx = lerp(r * 2.4, 0, E.inOutCubic(clamp01((t - 0.05) / 0.5)));
      ctx.save();
      ctx.fillStyle = "#050405";
      ctx.beginPath();
      ctx.arc(dx, 0, r, 0, TAU);
      ctx.fill();
      ctx.lineWidth = Math.max(1, r * 0.06);
      ctx.strokeStyle = rgba("#ffd27a", 0.9 * ca);
      ctx.stroke();
      ctx.restore();
      eachEvent(t, 1803, 3, 0.5, 0.3, (kk, u) => {
        const a = -0.6 + hash(1804, kk) * 1.2 - Math.PI / 2;
        star4(ctx, Math.cos(a) * r, Math.sin(a) * r, r * 0.7 * Math.sin(Math.PI * u), 0, "#ffd27a", 1);
      }, 0.8);
      drawName(ctx, S.name, {
        family: FONTS.arimo, size,
        fill: { stops: [[0, "#ffd04a"], [0.5, "#ff6a1a"], [1, "#d0161c"]], rotation: 90 },
        stroke: { width: size * 0.09, color: "#000000" },
        letters: () => ({ a: clamp01((t - 0.35) / 0.3) }),
      });
    },
  },
  // 19 -------------------------------------------------------------------------------------------
  {
    id: "Hexfire", name: "Hexfire", rarity: "Epic", price: "4,500 coins", font: "Permanent Marker", set: 2, ref: "your 12:06:27 video (green flames)",
    vfx: "Green witch-fire licks up both ends and over the top of the name, green wisps swirl around it, green embers rise.",
    motion: "A green flash ring on equip, then the flames grow up (0.4 s). Idle: flames lick at their own rates, wisps orbit.",
    rowNote: "Short green flames at each end + embers.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.marker).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.marker);
      const k = S.row ? 0.5 : 1;
      const grow = E.outCubic(clamp01((t - 0.1) / 0.4));
      if (t < 0.5) ring(ctx, 0, 0, (W * 0.6 + size * 0.5) * E.outCubic(t / 0.5), size * 0.08 * (1 - t / 0.5), "#9dff5a", 1 - t / 0.5);
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      const spots = S.row ? [[-0.55, 0.2, 0.9], [0.55, 0.2, 0.9]] : [[-0.62, 0.35, 1.5], [0.62, 0.35, 1.4], [-0.25, -0.15, 0.9], [0.1, -0.2, 1.0], [0.38, -0.12, 0.8], [-0.45, -0.05, 0.7]];
      spots.forEach(([fx, fy, fh], i) => {
        const h = size * fh * k * grow * (0.75 + 0.15 * Math.sin(t * 10 + i * 2.1) + 0.1 * Math.sin(t * 17 + i));
        flameC(ctx, fx * W, fy * size, h, size * 0.55 * k, Math.sin(t * 5 + i * 1.3) * 0.4, 1, GREEN_FIRE);
      });
      if (!S.row) {
        for (let j = 0; j < 3; j++) {
          const th0 = t * (1.2 + j * 0.3) + j * 2.1;
          const rx = W * 0.5 + size * (0.35 + 0.2 * j), ry = size * (0.45 + 0.1 * j);
          for (let s = 0; s < 14; s++) {
            const th = th0 - s * 0.08;
            const x = Math.cos(th) * rx, y = Math.sin(th) * ry - size * 0.1;
            dot(ctx, x, y, size * 0.045 * (1 - s / 14), "#8aff4a", 0.7 * (1 - s / 14) * grow);
          }
        }
      }
      ctx.restore();
      drawName(ctx, S.name, {
        family: FONTS.marker, size,
        fill: { stops: [[0, "#eaff7a"], [0.5, "#7cf21e"], [1, "#18b02a"]], rotation: 90 },
        stroke: { width: size * 0.07, color: "#062a05" },
        glow: [{ width: size * 0.26, color: "#3aff2a", alpha: 0.14 }],
        letters: () => ({ a: clamp01(t / 0.25) }),
      });
      eachEvent(t, 1901, S.row ? 0.4 : 0.1, 1.2, 1, (kk, u, age) => {
        const x = (hash(1902, kk) - 0.5) * (W + size * k), y = -size * 0.2 - age * size * 1.3 * k;
        softDot(ctx, x + Math.sin(age * 6 + kk) * size * 0.1, y, size * 0.07, "#7cff3a", (1 - u) * 0.85);
      }, 0.3);
    },
  },
  // 20 -------------------------------------------------------------------------------------------
  {
    id: "VoidShards", name: "Void Shards", rarity: "Legendary", price: "10,000 coins or Robux", font: "Zekton", set: 2, ref: "your 12:06:27 video (purple shards)",
    vfx: "A dark void cloud with a purple rim; violet crystal shards orbit through it on tilted paths, passing behind and in front of the name; purple glints.",
    motion: "The shards implode from far away into orbit (0.7 s) as the void forms. Idle: shards orbit and spin.",
    rowNote: "Dark haze + 3 small shards drifting through the row.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.zekton).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.zekton);
      const k = S.row ? 0.5 : 1;
      const grow = E.outCubic(clamp01(t / 0.6));
      puffCloud(ctx, t, { seed: 2001, n: S.row ? 4 : 9, rx: W * 0.45 + size * 0.4 * k, ry: size * 0.7 * k, size: [size * 0.9 * k, size * 1.6 * k], colors: ["#0a0418", "#1a0a33", "#120626"], alpha: 0.9, spin: 0.15, grow });
      puffCloud(ctx, t, { seed: 2002, n: S.row ? 3 : 6, rx: W * 0.55 + size * 0.5 * k, ry: size * 0.8 * k, size: [size * 0.7 * k, size * 1.2 * k], colors: ["#5a1ad8", "#8a3cff"], alpha: 0.3, spin: 0.2, add: true, grow });
      const n = S.row ? 3 : 9;
      const imp = E.outCubic(clamp01(t / 0.7));
      const shardAt = (i) => {
        const rx = (W * 0.35 + size * (0.3 + 0.7 * hash(2003, i)) * k) * lerp(4, 1, imp);
        const ry = size * (0.35 + 0.45 * hash(2004, i)) * k * lerp(4, 1, imp);
        const th = t * (0.4 + 0.5 * hash(2005, i)) * (hash(2006, i) < 0.5 ? 1 : -1) + hash(2007, i) * TAU;
        const tilt = (hash(2008, i) - 0.5) * 0.8;
        const x = Math.cos(th) * rx, y = Math.sin(th) * ry;
        return { x: x * Math.cos(tilt) - y * Math.sin(tilt), y: x * Math.sin(tilt) + y * Math.cos(tilt), front: Math.sin(th) > 0, s: size * (0.2 + 0.22 * hash(2009, i)) * k, rot: t * (hash(2010, i) - 0.5) * 3 + i };
      };
      const shards = [];
      for (let i = 0; i < n; i++) shards.push(shardAt(i));
      for (const p of shards) if (!p.front) shard(ctx, p.x, p.y, p.s * 0.8, p.rot, 0.6 * clamp01(t / 0.3));
      const vfill = { stops: [[0, "#f7e2ff"], [1, "#b56bff"]], rotation: 90 };
      drawName(ctx, S.name, {
        family: FONTS.zekton, size: size * 1.12,
        fill: vfill,
        stroke: { width: size * 0.04, color: vfill },
        glow: [{ width: size * 0.12, color: "#14002a", alpha: 0.95 }, { width: size * 0.26, color: "#8a3cff", alpha: 0.16 }],
        letters: () => ({ a: clamp01((t - 0.2) / 0.3) }),
      });
      for (const p of shards) if (p.front) {
        ctx.save();
        ctx.globalCompositeOperation = "lighter";
        softDot(ctx, p.x, p.y, p.s * 1.4, "#8a3cff", 0.35);
        ctx.restore();
        shard(ctx, p.x, p.y, p.s, p.rot, clamp01(t / 0.3));
      }
      eachEvent(t, 2011, S.row ? 0.7 : 0.25, 0.7, 1, (kk, u, age) => {
        star4(ctx, (hash(2012, kk) - 0.5) * (W + size * 1.4 * k), (hash(2013, kk) - 0.5) * size * 1.4 * k, size * 0.12 * k * Math.sin(Math.PI * u), age, "#c79bff", 0.9, false);
      }, 0.5);
    },
  },
  // 21 -------------------------------------------------------------------------------------------
  {
    id: "AcidSplat", name: "Acid Splat", rarity: "Rare", price: "2,000 coins", font: "FredokaOne", set: 2, ref: "your 12:06:27 video (lime goo)",
    vfx: "Lime acid goo splattered behind the name (blobs with holes burned through), drips that grow and fall, a new splat plops on every 2.2 s, acid specks.",
    motion: "A big splat slams in (0 to 1.15 to 1, back-out) with a spray of drops. Idle: the goo wobbles and drips.",
    rowNote: "A flat goo smear behind the name + 1 drip.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.fredoka).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.fredoka);
      const k = S.row ? 0.5 : 1;
      const tr = ctx.getTransform();
      const sc = Math.hypot(tr.a, tr.b) || 1;
      const pad = size * 2.2 * k;
      const cw = Math.ceil((W + pad * 2) * sc), ch = Math.ceil((size * 2 + pad * 2) * k * sc + size * sc);
      const off = (this._off ||= document.createElement("canvas"));
      if (off.width !== cw || off.height !== ch) { off.width = cw; off.height = ch; }
      const o = off.getContext("2d");
      o.setTransform(1, 0, 0, 1, 0, 0);
      o.clearRect(0, 0, cw, ch);
      o.setTransform(sc, 0, 0, sc, cw / 2, ch / 2);
      const slam = E.outBack(clamp01(t / 0.35), 2.2);
      const blobs = S.row ? [[-0.25, 0, 0.75], [0.25, 0.05, 0.7]] : [[-0.3, -0.05, 0.95], [0.28, 0.08, 0.85], [-0.02, -0.38, 0.7], [0.5, -0.3, 0.5], [-0.55, 0.25, 0.5]];
      blobs.forEach(([bx, by, br], i) => {
        const r = size * br * k * slam * (1 + 0.05 * Math.sin(t * 2.2 + i * 1.7));
        const g = o.createRadialGradient(bx * W, by * size * k - r * 0.3, r * 0.1, bx * W, by * size * k, r);
        g.addColorStop(0, "#e8ff6a");
        g.addColorStop(0.6, "#8fe81a");
        g.addColorStop(1, "#3a9a10");
        splat(o, bx * W, by * size * k, r, 2100 + i, "#8fe81a", 1);
        o.globalCompositeOperation = "source-atop";
        o.fillStyle = g;
        o.fillRect(bx * W - r * 2, by * size * k - r * 2, r * 4, r * 4);
        o.globalCompositeOperation = "source-over";
      });
      eachEvent(t, 2101, 2.2, 2.2, 0.4, (kk, u, age) => {
        const x = (hash(2102, kk) - 0.5) * W * 1.1, y = (hash(2103, kk) - 0.5) * size * k;
        const a = u < 0.7 ? 1 : 1 - (u - 0.7) / 0.3;
        o.globalAlpha = a;
        splat(o, x, y, size * 0.45 * k * E.outBack(clamp01(age / 0.2), 2.5), 2104 + kk, "#b6f22a", 1);
        o.globalAlpha = 1;
      }, 0.8);
      o.globalCompositeOperation = "destination-out";
      for (let i = 0; i < (S.row ? 2 : 6); i++) {
        const hx = (hash(2105, i) - 0.5) * W * 1.2, hy = (hash(2106, i) - 0.5) * size * 1.1 * k;
        dot(o, hx, hy, size * (0.07 + 0.09 * hash(2107, i)) * k * (0.85 + 0.15 * Math.sin(t * 1.5 + i)), "#000000", 1);
      }
      o.globalCompositeOperation = "source-over";
      ctx.save();
      ctx.drawImage(off, -cw / 2 / sc, -ch / 2 / sc, cw / sc, ch / sc);
      ctx.restore();
      const ndrip = S.row ? 1 : 3;
      for (let d = 0; d < ndrip; d++) {
        const x = (d - (ndrip - 1) / 2) * W * 0.4;
        const cyc = ((t - 0.4 - d * 0.7) % 2.4 + 2.4) % 2.4;
        if (t < 0.4) continue;
        const len = size * k * (cyc < 1.6 ? 0.2 + 0.7 * E.inOutSine(cyc / 1.6) : 0.9 * (1 - E.outCubic((cyc - 1.6) / 0.8)));
        drip(ctx, x, size * 0.45 * k, len, size * 0.09 * k, "#7ad81a", 1);
        if (cyc >= 1.6) drop(ctx, x, size * 0.45 * k + size * 0.9 * k + size * 1.4 * E.inQuad((cyc - 1.6) / 0.8), size * 0.09 * k, 1.3, "#7ad81a", 1 - (cyc - 1.6) / 0.8);
      }
      if (t < 0.7 && !S.row) {
        for (let i = 0; i < 10; i++) {
          const a = (i / 10) * TAU + 0.3;
          const u = clamp01(t / 0.7);
          const d = (W * 0.5 + size * 0.8) * E.outCubic(u);
          drop(ctx, Math.cos(a) * d, Math.sin(a) * d * 0.6, size * 0.07, 1.2, "#b6f22a", 1 - u);
        }
      }
      drawName(ctx, S.name, {
        family: FONTS.fredoka, size,
        fill: { stops: [[0, "#f6ff9a"], [1, "#a6ec2a"]], rotation: 90 },
        stroke: { width: size * 0.09, color: "#1f3a05" },
        shadow: { dx: 0, dy: size * 0.07, color: "#0a1a02", alpha: 0.6 },
        letters: () => ({ a: clamp01((t - 0.1) / 0.2) }),
      });
    },
  },
  // 22 -------------------------------------------------------------------------------------------
  {
    id: "SwampGas", name: "Swamp Gas", rarity: "Rare", price: "1,500 coins", font: "Builder Sans Bold", set: 2, ref: "your 12:06:27 video (green mist)",
    vfx: "A rolling green mist cloud with bubbles rising out of it and popping, plus little dark specks buzzing around.",
    motion: "The mist seeps up from below (0.7 s) and the name fades through it. Idle: the mist rolls side to side.",
    rowNote: "A low mist inside the row + 2 bubbles.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.builderB).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.builderB);
      const k = S.row ? 0.5 : 1;
      const rise = E.outCubic(clamp01(t / 0.7));
      puffCloud(ctx, t, { seed: 2201, n: S.row ? 5 : 10, rx: W * 0.55 + size * 0.55 * k, ry: size * 0.6 * k, cx: Math.sin(t * 0.6) * size * 0.25 * k, cy: (1 - rise) * size * 1.2, size: [size * 0.9 * k, size * 1.6 * k], colors: ["#2a8a1a", "#4ac82a", "#1a5a10", "#6ae04a"], alpha: 0.45, spin: 0.12, add: true, grow: rise });
      eachEvent(t, 2202, S.row ? 0.9 : 0.35, 1.6, 0.9, (kk, u, age) => {
        const x = (hash(2203, kk) - 0.5) * (W + size * k) + Math.sin(age * 4 + kk) * size * 0.08;
        const y = size * 0.3 * k - E.outQuad(u) * size * 1.2 * k;
        const r = size * (0.06 + 0.07 * hash(2204, kk)) * k;
        if (u < 0.9) bubble(ctx, x, y, r * E.outBack(clamp01(u * 5)), "#8aff5a", 1);
        else ring(ctx, x, y, r * (1 + (u - 0.9) * 12), size * 0.025, "#caff9a", 1 - (u - 0.9) / 0.1);
      }, 0.4);
      ctx.save();
      ctx.globalAlpha *= clamp01((t - 0.2) / 0.4);
      drawName(ctx, S.name, {
        family: FONTS.builderB, size: size * 1.04,
        fill: { stops: [[0, "#eeff9a"], [1, "#6ad81a"]], rotation: 90 },
        stroke: { width: size * 0.06, color: "#0e2a06" },
        glow: [{ width: size * 0.25, color: "#4ac82a", alpha: 0.15 }],
        shadow: { dx: 0, dy: size * 0.06, color: "#041202", alpha: 0.6 },
      });
      ctx.restore();
      for (let i = 0; i < (S.row ? 2 : 5); i++) {
        const bx = (hash(2205, i) - 0.5) * (W + size * 1.4 * k) + Math.sin(t * 9 + i * 3) * size * 0.15 + Math.sin(t * 23 + i) * size * 0.05;
        const by = (hash(2206, i) - 0.5) * size * 1.2 * k + Math.cos(t * 7 + i * 2) * size * 0.12;
        dot(ctx, bx, by, size * 0.035, "#0a1405", 0.85 * clamp01(t - 0.6));
      }
    },
  },
  // 23 -------------------------------------------------------------------------------------------
  {
    id: "StormVortex", name: "Storm Vortex", rarity: "Legendary", price: "Robux", font: "Roboto Bold", set: 2, ref: "your 12:06:27 video (cyan swirl)",
    vfx: "Cyan energy arcs whip around the name on tilted orbits over a dark storm core, with bright heads, tiny lightning crackles and sparks.",
    motion: "The vortex spins up from still (0.8 s) and the name pops in. Idle: constant spin, a crackle every ~0.7 s.",
    rowNote: "Two flat arcs circling the name inside the row.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.roboto).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.roboto);
      const k = S.row ? 0.5 : 1;
      const spin = E.outCubic(clamp01(t / 0.8));
      puffCloud(ctx, t, { seed: 2301, n: S.row ? 4 : 8, rx: W * 0.4 + size * 0.35 * k, ry: size * 0.6 * k, size: [size * 0.8 * k, size * 1.5 * k], colors: ["#06141a", "#0a1f26", "#041015"], alpha: 0.85, spin: 0.3, grow: spin });
      const arcs = S.row ? 2 : 5;
      const drawArcs = (front) => {
        ctx.save();
        ctx.globalCompositeOperation = "lighter";
        for (let i = 0; i < arcs; i++) {
          const rx = W * 0.45 + size * (0.35 + 0.5 * hash(2302, i)) * k, ry = size * (0.3 + 0.45 * hash(2303, i)) * k;
          const tilt = S.row ? 0 : (hash(2304, i) - 0.5) * 1.2;
          const head = t * (2.2 + 1.5 * hash(2305, i)) * spin + hash(2306, i) * TAU;
          const len = 1.3 + 0.8 * hash(2307, i);
          const N = 22;
          let prev = null;
          for (let s = 0; s <= N; s++) {
            const th = head - (s / N) * len;
            const x0 = Math.cos(th) * rx, y0 = Math.sin(th) * ry;
            const x = x0 * Math.cos(tilt) - y0 * Math.sin(tilt), y = x0 * Math.sin(tilt) + y0 * Math.cos(tilt);
            const isFront = Math.sin(th) > 0;
            if (prev && isFront === front) {
              const w = size * 0.09 * (1 - s / N) * k + 0.5;
              ctx.strokeStyle = rgba("#2fd8ff", 0.35 * (1 - s / N) * spin);
              ctx.lineWidth = w * 3;
              ctx.lineCap = "round";
              ctx.beginPath(); ctx.moveTo(prev[0], prev[1]); ctx.lineTo(x, y); ctx.stroke();
              ctx.strokeStyle = rgba("#d8ffff", 0.9 * (1 - s / N) * spin);
              ctx.lineWidth = w;
              ctx.beginPath(); ctx.moveTo(prev[0], prev[1]); ctx.lineTo(x, y); ctx.stroke();
            }
            if (s === 0 && isFront === front) softDot(ctx, x, y, size * 0.16 * k, "#bff8ff", 0.8 * spin);
            prev = [x, y];
          }
        }
        ctx.restore();
      };
      drawArcs(false);
      const pop = t < 0.6 ? E.outBack(clamp01((t - 0.2) / 0.4), 2) : 1;
      ctx.save();
      ctx.scale(pop, pop);
      drawName(ctx, S.name, {
        family: FONTS.roboto, size,
        fill: { stops: [[0, "#f0ffff"], [1, "#5fe6ff"]], rotation: 90 },
        stroke: { width: size * 0.05, color: "#002a33" },
        glow: [{ width: size * 0.24, color: "#2fd8ff", alpha: 0.15 }],
        shadow: { dx: 0, dy: size * 0.06, color: "#000a0e", alpha: 0.6 },
      });
      ctx.restore();
      drawArcs(true);
      if (!S.row) {
        eachEvent(t, 2308, 0.7, 0.15, 0.8, (kk, u) => {
          const a0 = hash(2309, kk) * TAU, a1 = a0 + 0.6 + hash(2310, kk);
          const R0 = W * 0.5 + size * 0.4, pts = boltPoints(Math.cos(a0) * R0, Math.sin(a0) * size * 0.6, Math.cos(a1) * R0, Math.sin(a1) * size * 0.6, 2311 + kk, Math.floor(t / 0.04), 0.4, 3);
          strokePath(ctx, pts, size * 0.08, "#2fd8ff", 0.3 * (1 - u));
          strokePath(ctx, pts, size * 0.03, "#e8ffff", 1 - u);
        }, 0.8);
      }
    },
  },
  // 24 -------------------------------------------------------------------------------------------
  {
    id: "ShadowAura", name: "Shadow Aura", rarity: "Mythic", price: "Robux", font: "Builder Sans ExtraBold", set: 2, ref: "your 12:06:27 video (purple aura)",
    vfx: "A rolling purple-black flame band behind the name, a ring of purple orbs circling it, and purple aura beams pouring down the body (3-D Beams from head to feet).",
    motion: "The band ignites from the centre out, the orbs spiral in, then the beams fade down the body. Idle: orbs orbit, flames roll, beams shimmer.",
    rowNote: "The flame band inside the row + 4 orbs.",
    width(ctx, S) { return nameBox(ctx, S, FONTS.builderXB).W; },
    draw(ctx, S) {
      const { t, size } = S;
      if (t < 0) return;
      const { W } = nameBox(ctx, S, FONTS.builderXB);
      const k = S.row ? 0.5 : 1;
      const ign = E.outCubic(clamp01(t / 0.5));
      if (S.world && !S.row) {
        const u = S.world.u;
        const a = clamp01((t - 0.6) / 0.6);
        for (const sd of [-1, 1]) beam(ctx, sd * W * 0.32, size * 0.3, sd * u * 1.7, u * 5.2, size * 0.5, u * 1.2, "#a03cff", a, t, sd);
        beam(ctx, 0, size * 0.3, 0, u * 4.6, size * 0.35, u * 0.9, "#7a2ad8", a * 0.6, t, 3);
      }
      puffCloud(ctx, t, { seed: 2401, n: S.row ? 4 : 7, rx: (W * 0.55 + size * 0.3 * k) * ign, ry: size * 0.42 * k, size: [size * 0.7 * k, size * 1.2 * k], colors: ["#0e0418", "#1c0730"], alpha: 0.9, spin: 0.2, grow: ign });
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      const nf = S.row ? 5 : 9;
      for (let i = 0; i < nf; i++) {
        const fx = lerp(-W * 0.6, W * 0.6, (i + 0.5) / nf) * ign;
        const h = size * (0.55 + 0.35 * hash(2402, i)) * k * (0.7 + 0.3 * Math.sin(t * 9 + i * 1.9));
        flameC(ctx, fx, size * 0.35 * k, h, size * 0.45 * k, Math.sin(t * 4 + i) * 0.4, 0.9 * ign, PURPLE_FIRE);
      }
      ctx.restore();
      const n = S.row ? 4 : 12;
      const spiral = lerp(3, 1, E.outCubic(clamp01((t - 0.2) / 0.7)));
      const orbs = [];
      for (let i = 0; i < n; i++) {
        const th = t * 0.9 + (i / n) * TAU;
        const rx = (W * 0.5 + size * 0.45 * k) * spiral, ry = size * 0.55 * k * spiral;
        orbs.push({ x: Math.cos(th) * rx, y: Math.sin(th) * ry + Math.sin(t * 3 + i) * size * 0.04, front: Math.sin(th) > 0 });
      }
      const orbA = clamp01((t - 0.2) / 0.4);
      for (const o of orbs) if (!o.front) { softDot(ctx, o.x, o.y, size * 0.12 * k, "#c060ff", 0.45 * orbA); dot(ctx, o.x, o.y, size * 0.04 * k, "#f0c8ff", 0.6 * orbA); }
      drawName(ctx, S.name, {
        family: FONTS.builderXB, size,
        fill: { stops: [[0, "#f6d6ff"], [1, "#b04bff"]], rotation: 90 },
        stroke: { width: size * 0.06, color: "#1a0030" },
        glow: [{ width: size * 0.26, color: "#a03cff", alpha: 0.16 }],
        letters: () => ({ a: clamp01((t - 0.15) / 0.3) }),
      });
      for (const o of orbs) if (o.front) { softDot(ctx, o.x, o.y, size * 0.16 * k, "#c060ff", 0.6 * orbA); dot(ctx, o.x, o.y, size * 0.055 * k, "#ffe6ff", orbA); }
    },
  },
];
for (const tg of SET2) TAGS.splice(TAGS.length - 1, 0, tg);
for (const tg of TAGS) { tg.set ||= 1; TAG_BY_ID[tg.id] = tg; }
TAG_BY_ID.Developer.dev = true;
