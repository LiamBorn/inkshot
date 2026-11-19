// Draws the title textures (CONTRACT §4) as transparent PNG data URLs. White art is tinted in game with ImageColor3.
function texCanvas(w, h) {
  const c = document.createElement("canvas");
  c.width = w; c.height = h;
  return [c, c.getContext("2d")];
}
function makeTextures() {
  const out = {};
  const save = (name, c) => { out[name] = c.toDataURL("image/png"); };
  let c, g;
  // Star4: 4-point twinkle with its soft glow
  [c, g] = texCanvas(128, 128); star4(g, 64, 64, 50, 0, "#ffffff", 1, true); save("Star4", c);
  // SoftDot: radial glow
  [c, g] = texCanvas(128, 128);
  { const r = g.createRadialGradient(64, 64, 0, 64, 64, 64); r.addColorStop(0, "rgba(255,255,255,1)"); r.addColorStop(0.35, "rgba(255,255,255,0.6)"); r.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = r; g.fillRect(0, 0, 128, 128); }
  save("SoftDot", c);
  // Drop: falling drop (tip up), centred so the round part is in the lower half
  [c, g] = texCanvas(128, 128); drop(g, 64, 74, 34, 1.15, "#ffffff", 1, false);
  g.fillStyle = "rgba(0,0,0,0.12)"; g.beginPath(); g.ellipse(76, 88, 18, 14, 0, 0, TAU); g.globalCompositeOperation = "source-atop"; g.fill(); g.globalCompositeOperation = "source-over";
  dot(g, 52, 70, 8, "#ffffff", 1); save("Drop", c);
  // Bubble
  [c, g] = texCanvas(128, 128); bubble(g, 64, 64, 58, "#ffffff", 1); save("Bubble", c);
  // Flame (coloured fire) and FlameWhite (greyscale for tinting): base at the bottom centre
  [c, g] = texCanvas(128, 192); flame(g, 64, 186, 180, 92, 0, 1); save("Flame", c);
  [c, g] = texCanvas(128, 192); flameC(g, 64, 186, 180, 92, 0, 1, ["#bdbdbd", "#e8e8e8", "#ffffff", "#ffffff"]); save("FlameWhite", c);
  // Diamond
  [c, g] = texCanvas(128, 128); diamond(g, 64, 64, 38, 0, "#ffffff", 1); save("Diamond", c);
  // Splats
  // (2026-10-12) blob only: the satellite drops sat past the texture edge and were cut off; looks fling their own drops
  const blob = (gg, x, y, r, seed) => {
    gg.fillStyle = "#ffffff";
    gg.beginPath();
    const n = 9;
    for (let i = 0; i <= n; i++) {
      const a = (i / n) * TAU;
      const rr = r * (0.78 + 0.32 * hash(seed, i, 3));
      const rr2 = r * (0.62 + 0.2 * hash(seed, i, 5));
      if (i === 0) gg.moveTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr);
      else gg.quadraticCurveTo(x + Math.cos(a - TAU / n / 2) * rr2 * 1.25, y + Math.sin(a - TAU / n / 2) * rr2 * 1.25, x + Math.cos(a) * rr, y + Math.sin(a) * rr);
    }
    gg.fill();
  };
  for (let i = 1; i <= 3; i++) { [c, g] = texCanvas(256, 256); blob(g, 128, 128, 78, 900 + i * 7); save("Splat" + i, c); }
  // SplatHoles: a goo splat with holes burned through and a darker rim shading
  [c, g] = texCanvas(256, 256);
  blob(g, 128, 128, 84, 931);
  g.globalCompositeOperation = "destination-out";
  [[96, 104, 12], [150, 92, 9], [120, 150, 14], [168, 140, 8], [82, 150, 7], [140, 120, 6]].forEach(([x, y, r]) => { g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill(); });
  g.globalCompositeOperation = "source-atop";
  { const r = g.createRadialGradient(110, 100, 10, 128, 128, 120); r.addColorStop(0, "rgba(255,255,255,0)"); r.addColorStop(1, "rgba(0,0,0,0.35)"); g.fillStyle = r; g.fillRect(0, 0, 256, 256); }
  g.globalCompositeOperation = "source-over";
  save("SplatHoles", c);
  // Smoke puffs (white)
  for (let i = 1; i <= 2; i++) {
    const s = makeSmoke(700 + i * 13, 256);
    save("Smoke" + i, s);
  }
  // Star5
  [c, g] = texCanvas(128, 128); star5(g, 64, 66, 34, 0, "#ffffff", 1); save("Star5", c);
  // Cards (coloured)
  const cardTex = (name, suit, back) => {
    [c, g] = texCanvas(128, 180);
    card(g, 64, 90, 116, 0, back ? -1 : 1, suit, 1);
    if (back) {
      g.save(); g.strokeStyle = "rgba(255,255,255,0.7)"; g.lineWidth = 4;
      roundRect(g, 18, 22, 92, 136, 10); g.stroke();
      g.fillStyle = "rgba(255,255,255,0.85)"; g.beginPath(); g.moveTo(64, 60); g.lineTo(84, 90); g.lineTo(64, 120); g.lineTo(44, 90); g.closePath(); g.fill(); g.restore();
    }
    save(name, c);
  };
  cardTex("CardDiamond", 0, false); cardTex("CardHeart", 1, false); cardTex("CardBack", 0, true);
  // Shard (greyscale so it tints)
  [c, g] = texCanvas(128, 128); shard(g, 64, 70, 58, 0, 1, "#ffffff", "#9a9a9a"); save("Shard", c);
  // Moon (coloured, craters baked)
  [c, g] = texCanvas(256, 256);
  { const R = 120, mx = 128, my = 128;
    const gr = g.createRadialGradient(mx - R * 0.3, my - R * 0.3, R * 0.1, mx, my, R);
    gr.addColorStop(0, "#ff5a48"); gr.addColorStop(0.5, "#c8140f"); gr.addColorStop(1, "#4a0404");
    g.fillStyle = gr; g.beginPath(); g.arc(mx, my, R, 0, TAU); g.fill();
    g.save(); g.beginPath(); g.arc(mx, my, R, 0, TAU); g.clip();
    for (let i = 0; i < 11; i++) { const a = hash(1702, i) * TAU, d = Math.sqrt(hash(1703, i)) * R * 0.85; dot(g, mx + Math.cos(a) * d, my + Math.sin(a) * d * 0.9, R * (0.06 + 0.12 * hash(1704, i)), "#6a0606", 0.5); }
    g.restore();
    g.strokeStyle = "rgba(255,120,100,0.6)"; g.lineWidth = 6; g.beginPath(); g.arc(mx, my, R * 0.97, -1.2, 0.5); g.stroke(); }
  save("Moon", c);
  // Corona: rays + inner glow ring (white, tinted orange in game)
  [c, g] = texCanvas(256, 256);
  { const r = 46, cx = 128, cy = 128;
    const cg = g.createRadialGradient(cx, cy, r * 0.9, cx, cy, r * 2.7);
    cg.addColorStop(0, "rgba(255,255,255,1)"); cg.addColorStop(0.25, "rgba(255,255,255,0.7)"); cg.addColorStop(1, "rgba(255,255,255,0)");
    g.fillStyle = cg; g.beginPath(); g.arc(cx, cy, r * 2.7, 0, TAU); g.fill();
    for (let i = 0; i < 18; i++) {
      const a = (i / 18) * TAU, L = r * (1.7 + 0.8 * hash(1802, i));
      g.fillStyle = i % 2 ? "rgba(255,255,255,0.5)" : "rgba(255,255,255,0.75)";
      g.beginPath(); g.moveTo(cx + Math.cos(a - 0.07) * r, cy + Math.sin(a - 0.07) * r); g.lineTo(cx + Math.cos(a) * L, cy + Math.sin(a) * L); g.lineTo(cx + Math.cos(a + 0.07) * r, cy + Math.sin(a + 0.07) * r); g.closePath(); g.fill();
    } }
  save("Corona", c);
  // SoftLine: horizontal tapered glow streak
  [c, g] = texCanvas(256, 32);
  { const lg = g.createLinearGradient(0, 0, 256, 0); lg.addColorStop(0, "rgba(255,255,255,0)"); lg.addColorStop(0.5, "rgba(255,255,255,1)"); lg.addColorStop(1, "rgba(255,255,255,0)");
    g.fillStyle = lg; g.fillRect(0, 0, 256, 32);
    g.globalCompositeOperation = "destination-in";
    const vg = g.createLinearGradient(0, 0, 0, 32); vg.addColorStop(0, "rgba(0,0,0,0)"); vg.addColorStop(0.5, "rgba(0,0,0,1)"); vg.addColorStop(1, "rgba(0,0,0,0)");
    g.fillStyle = vg; g.fillRect(0, 0, 256, 32); g.globalCompositeOperation = "source-over"; }
  save("SoftLine", c);
  // Scanlines tile
  [c, g] = texCanvas(64, 64);
  for (let y = 0; y < 64; y += 8) { g.fillStyle = "rgba(255,255,255,1)"; g.fillRect(0, y, 64, 3); }
  save("Scanlines", c);
  // Wings (coloured): root at the inner edge, tip at the outer edge
  const wing = (name, sd) => {
    [c, g] = texCanvas(256, 160);
    g.save();
    const rootX = sd > 0 ? 8 : 248, s = 64;
    g.translate(rootX, 80);
    const tipX = sd * 236, tipY = s * 0.6;
    const gr = g.createLinearGradient(0, 0, tipX, 0);
    gr.addColorStop(0, "#b03cff"); gr.addColorStop(0.55, "#ff5ac8"); gr.addColorStop(0.8, "#ff8a1a"); gr.addColorStop(1, "#ffe14a");
    g.fillStyle = gr;
    g.beginPath();
    g.moveTo(0, -s * 0.45);
    g.bezierCurveTo(tipX * 0.35, -s * 1.15, tipX * 0.85, -s * 0.85, tipX, tipY);
    g.bezierCurveTo(tipX * 0.82, -s * 0.0, tipX * 0.72, s * 0.25, tipX * 0.6, s * 0.12);
    g.bezierCurveTo(tipX * 0.5, s * 0.35, tipX * 0.38, s * 0.3, tipX * 0.3, s * 0.2);
    g.bezierCurveTo(tipX * 0.2, s * 0.4, tipX * 0.1, s * 0.35, 0, s * 0.25);
    g.closePath(); g.fill();
    g.lineWidth = 5; g.strokeStyle = "#2a0838"; g.stroke();
    g.strokeStyle = "rgba(255,230,180,0.75)"; g.lineWidth = 3;
    g.beginPath(); g.moveTo(tipX * 0.15, -s * 0.55); g.quadraticCurveTo(tipX * 0.6, -s * 0.8, tipX * 0.93, tipY - s * 0.2); g.stroke();
    g.restore();
    save(name, c);
  };
  wing("WingR", 1); wing("WingL", -1);
  // Crest face (coloured): dark purple head with a glow rim
  [c, g] = texCanvas(256, 200);
  { const fg = g.createRadialGradient(128, 90, 10, 128, 100, 120);
    fg.addColorStop(0, "rgba(130,48,200,1)"); fg.addColorStop(0.75, "rgba(60,14,90,1)"); fg.addColorStop(1, "rgba(42,8,56,1)");
    g.fillStyle = fg; g.beginPath(); g.ellipse(128, 100, 120, 92, 0, 0, TAU); g.fill();
    g.lineWidth = 5; g.strokeStyle = "rgba(200,120,255,0.8)"; g.stroke(); }
  save("CrestFace", c);
  // Fang: a tooth pointing down
  [c, g] = texCanvas(64, 96);
  g.fillStyle = "#ffffff"; g.beginPath(); g.moveTo(6, 4); g.quadraticCurveTo(32, 0, 58, 4); g.quadraticCurveTo(44, 50, 32, 92); g.quadraticCurveTo(20, 50, 6, 4); g.closePath(); g.fill();
  save("Fang", c);
  return out;
}
