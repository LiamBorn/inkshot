// Video scenes: one per tag (in-match close-up + the server list row), an overview grid and a full server list.
const IMG = {};
const COBALT = "#2f5bff", TANGERINE = "#ff8a14";

// ---------- backdrop + avatar ----------
function backdrop(ctx, blur = 5, dark = 0.18) {
  const im = IMG.bg_third_person_1;
  ctx.save();
  ctx.filter = `blur(${blur}px)`;
  ctx.drawImage(im, 60, 130, 1100, 619, -20, -20, 1960, 1120);
  ctx.filter = "none";
  ctx.fillStyle = `rgba(8,6,20,${dark})`;
  ctx.fillRect(0, 0, 1920, 1080);
  const v = ctx.createRadialGradient(620, 560, 200, 620, 560, 1100);
  v.addColorStop(0, "rgba(0,0,0,0)");
  v.addColorStop(1, "rgba(0,0,0,0.45)");
  ctx.fillStyle = v;
  ctx.fillRect(0, 0, 1920, 1080);
  ctx.restore();
}
function block(ctx, x0, y0, x1, y1, front, d, r = 0) {
  const side = rgba(mix(front, "#000000", 0.32));
  const top = rgba(mix(front, "#ffffff", 0.18));
  ctx.fillStyle = top;
  ctx.beginPath();
  ctx.moveTo(x0, y0); ctx.lineTo(x0 + d, y0 - d * 0.5); ctx.lineTo(x1 + d, y0 - d * 0.5); ctx.lineTo(x1, y0); ctx.closePath();
  ctx.fill();
  ctx.fillStyle = side;
  ctx.beginPath();
  ctx.moveTo(x1, y0); ctx.lineTo(x1 + d, y0 - d * 0.5); ctx.lineTo(x1 + d, y1 - d * 0.5); ctx.lineTo(x1, y1); ctx.closePath();
  ctx.fill();
  const g = ctx.createLinearGradient(0, y0, 0, y1);
  g.addColorStop(0, rgba(mix(front, "#ffffff", 0.08)));
  g.addColorStop(1, rgba(mix(front, "#000000", 0.12)));
  ctx.fillStyle = g;
  if (r > 0) { roundRect(ctx, x0, y0, x1 - x0, y1 - y0, r); ctx.fill(); } else ctx.fillRect(x0, y0, x1 - x0, y1 - y0);
}
// A blocky avatar (front 3/4) wearing the ink tank's straps; returns the head-top point.
function avatar(ctx, cx, feetY, H, t, shirt = COBALT) {
  const u = H / 5.3;
  const d = u * 0.3;
  const bob = Math.sin(t * 2.2) * u * 0.03;
  const skin = "#f3c89c", pants = "#262a40", shoe = "#15161f";
  ctx.save();
  ctx.fillStyle = "rgba(0,0,0,0.35)";
  ctx.beginPath();
  ctx.ellipse(cx + d * 0.5, feetY, u * 1.9, u * 0.33, 0, 0, TAU);
  ctx.fill();
  ctx.translate(0, bob);
  // right arm (screen right), legs, torso, left arm, head
  block(ctx, cx + 1.04 * u, feetY - 4 * u, cx + 1.98 * u, feetY - 2.05 * u, skin, d);
  block(ctx, cx + 1.04 * u, feetY - 4 * u, cx + 1.98 * u, feetY - 3.3 * u, shirt, d);
  block(ctx, cx - 0.98 * u, feetY - 2 * u, cx - 0.03 * u, feetY, pants, d);
  block(ctx, cx + 0.03 * u, feetY - 2 * u, cx + 0.98 * u, feetY, pants, d);
  ctx.fillStyle = shoe;
  ctx.fillRect(cx - 0.98 * u, feetY - 0.28 * u, 0.95 * u, 0.28 * u);
  ctx.fillRect(cx + 0.03 * u, feetY - 0.28 * u, 0.95 * u, 0.28 * u);
  block(ctx, cx - u, feetY - 4 * u, cx + u, feetY - 2 * u, shirt, d);
  // ink splash print + tank straps
  splat(ctx, cx - 0.2 * u, feetY - 2.9 * u, 0.42 * u, 7, "#ffffff", 0.9);
  ctx.fillStyle = "#1a1c2a";
  ctx.fillRect(cx - 0.75 * u, feetY - 4 * u, 0.26 * u, 1.9 * u);
  ctx.fillRect(cx + 0.49 * u, feetY - 4 * u, 0.26 * u, 1.9 * u);
  ctx.fillStyle = "#e8eaf2";
  ctx.fillRect(cx - 0.78 * u, feetY - 3.05 * u, 0.32 * u, 0.2 * u);
  ctx.fillRect(cx + 0.46 * u, feetY - 3.05 * u, 0.32 * u, 0.2 * u);
  block(ctx, cx - 1.98 * u, feetY - 4 * u, cx - 1.04 * u, feetY - 2.05 * u, skin, d);
  block(ctx, cx - 1.98 * u, feetY - 4 * u, cx - 1.04 * u, feetY - 3.3 * u, shirt, d);
  const hy0 = feetY - 5.25 * u, hy1 = feetY - 4.05 * u;
  block(ctx, cx - 0.62 * u, hy0, cx + 0.62 * u, hy1, skin, d * 0.8, u * 0.14);
  ctx.fillStyle = "#1a1416";
  ctx.beginPath(); ctx.ellipse(cx - 0.22 * u, hy0 + 0.47 * u, 0.075 * u, 0.13 * u, 0, 0, TAU); ctx.fill();
  ctx.beginPath(); ctx.ellipse(cx + 0.22 * u, hy0 + 0.47 * u, 0.075 * u, 0.13 * u, 0, 0, TAU); ctx.fill();
  ctx.strokeStyle = "#1a1416"; ctx.lineWidth = 0.06 * u; ctx.lineCap = "round";
  ctx.beginPath(); ctx.arc(cx, hy0 + 0.6 * u, 0.26 * u, 0.18 * Math.PI, 0.82 * Math.PI); ctx.stroke();
  ctx.restore();
  return { x: cx + d * 0.4, y: hy0 + bob - d * 0.4, u };
}

// ---------- server list rows (the live TAB board's look) ----------
function boardPanel(ctx, x, y, w, h) {
  ctx.save();
  ctx.shadowColor = "rgba(0,0,0,0.5)";
  ctx.shadowBlur = 30;
  roundRect(ctx, x, y, w, h, 26);
  ctx.fillStyle = "#211c3a";
  ctx.fill();
  ctx.restore();
  ctx.save();
  roundRect(ctx, x, y, w, h, 26);
  ctx.clip();
  ctx.fillStyle = "rgba(255,255,255,0.035)";
  for (let i = -4; i < 14; i++) {
    ctx.beginPath();
    const sx = x + i * 150;
    ctx.moveTo(sx, y); ctx.lineTo(sx + 60, y); ctx.lineTo(sx + 60 + h * 0.5, y + h); ctx.lineTo(sx + h * 0.5, y + h); ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
  ctx.save();
  roundRect(ctx, x, y, w, h, 26);
  ctx.lineWidth = 5;
  ctx.strokeStyle = "#141127";
  ctx.stroke();
  ctx.restore();
}
function rowBar(ctx, x, y, w, h, fill = ["#2d2750", "#231e3e"]) {
  ctx.save();
  roundRect(ctx, x, y, w, h, 12);
  const g = ctx.createLinearGradient(0, y, 0, y + h);
  g.addColorStop(0, Array.isArray(fill) ? fill[0] : fill);
  g.addColorStop(1, Array.isArray(fill) ? fill[1] : fill);
  ctx.fillStyle = g;
  ctx.fill();
  ctx.lineWidth = 4;
  ctx.strokeStyle = "#110e22";
  ctx.stroke();
  roundRect(ctx, x + 3, y + 3, w - 6, h - 6, 10);
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = "rgba(255,255,255,0.06)";
  ctx.stroke();
  ctx.restore();
}
// cols: [{x, align}] relative to row x; cells: [name(tag), ...stats]
function boardRow(ctx, x, y, w, h, row, cols, t, opts = {}) {
  const ink = row.ink || COBALT;
  rowBar(ctx, x, y, w, h);
  ctx.save();
  roundRect(ctx, x, y, w, h, 12);
  ctx.clip();
  const nameSize = opts.nameSize || 30;
  const maxW = opts.nameMax || 260;
  if (row.tag) {
    const tag = TAG_BY_ID[row.tag];
    const S0 = { name: row.name, size: nameSize, ink, row: true, cam: t * 0.15 };
    const w0 = tag.width(ctx, S0);
    const size = Math.min(nameSize, (nameSize * maxW) / w0);
    const S = Object.assign({}, S0, { size, t: t - (row.tagStart || 0) });
    const tw = tag.width(ctx, S);
    ctx.save();
    ctx.translate(x + cols[0].x + tw / 2, y + h / 2 + 1);
    tag.draw(ctx, S);
    ctx.restore();
  } else {
    gameText(ctx, row.name, x + cols[0].x, y + h / 2, nameSize, { color: row.you ? rgba(mix(ink, "#ffffff", 0.35)) : "#ffffff" });
  }
  ctx.restore();
  for (let i = 1; i < cols.length; i++) gameText(ctx, String(row.stats[i - 1]), x + cols[i].x, y + h / 2, nameSize, { align: "center" });
  if (row.you) {
    ctx.save();
    roundRect(ctx, x + 2, y + 2, w - 4, h - 4, 11);
    ctx.lineWidth = 3;
    ctx.strokeStyle = rgba(mix(ink, "#ffffff", 0.35));
    ctx.stroke();
    ctx.restore();
  }
}
function teamBar(ctx, x, y, w, h, label, color, stats, cols, size = 28) {
  ctx.save();
  roundRect(ctx, x, y, w, h, 10);
  const g = ctx.createLinearGradient(0, y, 0, y + h);
  g.addColorStop(0, rgba(mix(color, "#ffffff", 0.18)));
  g.addColorStop(1, rgba(mix(color, "#000000", 0.08)));
  ctx.fillStyle = g;
  ctx.fill();
  ctx.lineWidth = 3;
  ctx.strokeStyle = rgba(mix(color, "#000000", 0.5));
  ctx.stroke();
  ctx.restore();
  gameText(ctx, label, x + cols[0].x, y + h / 2, size, { stroke: size * 0.07 });
  for (let i = 1; i < cols.length; i++) gameText(ctx, String(stats[i - 1]), x + cols[i].x, y + h / 2, size, { align: "center", stroke: size * 0.07 });
}

// ---------- captions ----------
function wrapText(ctx, text, x, y, maxW, lineH) {
  const words = text.split(" ");
  let line = "";
  let yy = y;
  for (const w of words) {
    const test = line ? line + " " + w : w;
    if (ctx.measureText(test).width > maxW && line) {
      ctx.fillText(line, x, yy);
      line = w;
      yy += lineH;
    } else line = test;
  }
  if (line) ctx.fillText(line, x, yy);
  return yy + lineH;
}
function chip(ctx, x, y, text, color, size = 22) {
  ctx.save();
  ctx.font = `${size}px ${FONTS.builderXB}`;
  const w = ctx.measureText(text).width + size * 1.1;
  const h = size * 1.55;
  roundRect(ctx, x, y - h / 2, w, h, h / 2);
  ctx.fillStyle = color;
  ctx.fill();
  ctx.fillStyle = "#15122a";
  ctx.textBaseline = "middle";
  ctx.fillText(text, x + size * 0.55, y + 1);
  ctx.restore();
  return w;
}

// ---------- numbering: 01..23 for the shop tags, DEV for the developer tag ----------
function tagNumber(tag) {
  if (tag.dev) return "DEV";
  return String(TAGS.filter((x) => !x.dev).indexOf(tag) + 1).padStart(2, "0");
}
const SHOP_COUNT = () => TAGS.filter((x) => !x.dev).length;

// ---------- the per-tag video ----------
const TAG_DUR = 9;
function tagScene(ctx, tag, idx, t) {
  backdrop(ctx);
  // camera push-in on the tag
  const feetY = 960, cx = 620;
  const k = E.inOutCubic(inv(3.4, 4.7, t));
  const Z = 2.45;
  const u = 330 / 5.3;
  const focus = { x: cx + u * 0.12, y: feetY - 5.25 * u - u * 1.25 };
  const target = { x: 620, y: 420 };
  const z = lerp(1, Z, k);
  const sx = lerp(focus.x, target.x, k), sy = lerp(focus.y, target.y, k);
  ctx.save();
  ctx.translate(sx, sy);
  ctx.scale(z, z);
  ctx.translate(-focus.x, -focus.y);
  const top = avatar(ctx, cx, feetY, 330, t, COBALT);
  const tagY = top.y - top.u * 1.05;
  ctx.save();
  ctx.translate(top.x, tagY);
  tag.draw(ctx, { t: t - 0.8, name: "Liam", size: 32, ink: COBALT, cam: 0.6 * Math.sin(t * 0.7), world: { u: top.u } });
  ctx.restore();
  ctx.restore();
  // "in match" label
  ctx.save();
  ctx.globalAlpha = 0.9;
  chip(ctx, 40, 52, k < 0.5 ? "IN MATCH  ·  above a teammate" : "IN MATCH  ·  close-up", "rgba(255,255,255,0.88)", 22);
  ctx.restore();
  // right column
  const px = 1236, pw = 650;
  ctx.save();
  ctx.fillStyle = "rgba(14,11,30,0.82)";
  roundRect(ctx, px, 28, pw, 1024, 30);
  ctx.fill();
  ctx.restore();
  ctx.save();
  ctx.font = `21px ${FONTS.builderB}`;
  ctx.fillStyle = "#a9a3c9";
  ctx.textBaseline = "middle";
  ctx.fillText(`${tag.dev ? "DEVELOPER TITLE" : "TITLE " + tagNumber(tag) + " / " + SHOP_COUNT()}${tag.set === 2 ? "   ·   SET 2" : ""}${tag.ref ? "   ·   " + tag.ref : ""}`, px + 34, 78, pw - 68);
  ctx.restore();
  gameText(ctx, tag.name, px + 32, 140, 62, { stroke: 4 });
  const cw = chip(ctx, px + 34, 210, tag.rarity.toUpperCase(), RARITY[tag.rarity], 21);
  ctx.save();
  ctx.font = `22px ${FONTS.builderB}`;
  ctx.fillStyle = "#d8d3f0";
  ctx.textBaseline = "middle";
  ctx.fillText(tag.price, px + 34 + cw + 16, 211, pw - cw - 84);
  ctx.restore();
  // server list block
  ctx.save();
  ctx.font = `21px ${FONTS.builderB}`;
  ctx.fillStyle = "#a9a3c9";
  ctx.textBaseline = "middle";
  ctx.fillText("SERVER LIST  ·  hold TAB", px + 34, 282);
  ctx.restore();
  const bx = px + 22, bw = pw - 44, by = 306;
  const ra = (i) => clamp01((t - 1.0 - i * 0.06) / 0.3);
  boardPanel(ctx, bx, by, bw, 400);
  const cols = [{ x: 18 }, { x: 352 }, { x: 452 }, { x: 534 }];
  gameText(ctx, "Player", bx + 26 + 14, by + 40, 27);
  gameText(ctx, "Score", bx + 26 + 352, by + 40, 27, { align: "center" });
  gameText(ctx, "K", bx + 26 + 452, by + 40, 27, { align: "center" });
  gameText(ctx, "D", bx + 26 + 534, by + 40, 27, { align: "center" });
  const rx = bx + 16, rw = bw - 32;
  teamBar(ctx, rx, by + 72, rw, 40, "COBALT", COBALT, ["1,100", 10, 6], cols, 26);
  const rows = [
    { name: "SleepyOfficial", stats: [500, 4, 2] },
    { name: "Liam", stats: [300, 3, 0], tag: tag.id, you: true, tagStart: 1.6 },
    { name: "BunnyGirl", stats: [250, 2, 2] },
    { name: "ixo391", stats: [50, 1, 4] },
  ];
  rows.forEach((r, i) => {
    const a = ra(i);
    if (a <= 0) return;
    ctx.save();
    ctx.globalAlpha = a;
    ctx.translate((1 - E.outCubic(a)) * 40, 0);
    boardRow(ctx, rx, by + 124 + i * 66, rw, 56, r, cols, t, { nameSize: 30, nameMax: 300 });
    ctx.restore();
  });
  // spec lines (font shrinks until all three notes fit the panel)
  const spec = [["VFX", tag.vfx, "#7fe3ff"], ["Motion", tag.motion, "#ffd21a"], ["Server list", tag.rowNote, "#ff7ad9"]];
  const countLines = (text, fs) => {
    ctx.save();
    ctx.font = `${fs}px ${FONTS.builderR}`;
    let n = 1, line = "";
    for (const w of text.split(" ")) {
      const test = line ? line + " " + w : w;
      if (ctx.measureText(test).width > pw - 100 && line) { n++; line = w; } else line = test;
    }
    ctx.restore();
    return n;
  };
  let fs = 21;
  while (fs > 16) {
    const lh = fs * 1.33;
    const h = spec.reduce((acc, [, text]) => acc + 30 + countLines(text, fs) * lh + 14, 0);
    if (h <= 1030 - 742) break;
    fs -= 1;
  }
  const lh = fs * 1.33;
  let y = 742;
  for (const [label, text, col] of spec) {
    ctx.save();
    ctx.fillStyle = col;
    ctx.beginPath(); ctx.arc(px + 42, y - 7, 6, 0, TAU); ctx.fill();
    ctx.font = `22px ${FONTS.builderXB}`;
    ctx.fillStyle = "#ffffff";
    ctx.fillText(label, px + 58, y);
    ctx.font = `${fs}px ${FONTS.builderR}`;
    ctx.fillStyle = "#d8d3f0";
    y = wrapText(ctx, text, px + 58, y + 30, pw - 100, lh) + 14 - lh + lh;
    ctx.restore();
  }
  // fade in from black
  if (t < 0.35) {
    ctx.fillStyle = `rgba(0,0,0,${1 - t / 0.35})`;
    ctx.fillRect(0, 0, 1920, 1080);
  }
}

// ---------- overview grids ----------
function gridScene(ctx, t, list, cols, rows, span, title, sub) {
  backdrop(ctx, 14, 0.78);
  const gx = 18, gy = 20, x0 = 60, y0 = 70;
  const cw = (1920 - x0 * 2 - gx * (cols - 1)) / cols, ch = (1080 - y0 * 2 - gy * (rows - 1)) / rows;
  const tsize = Math.min(60, ch * 0.2);
  // title block across the first `span` cells
  const tw = cw * span + gx * (span - 1);
  let ts = 62;
  ctx.save();
  for (; ts > 30; ts -= 2) { ctx.font = `${ts}px ${FONTS.fredoka}`; if (ctx.measureText(title).width <= tw - 30) break; }
  ctx.restore();
  gameText(ctx, title, x0 + 8, y0 + ch * 0.3, ts, { stroke: 5 });
  ctx.save();
  ctx.font = `26px ${FONTS.builderB}`;
  ctx.fillStyle = "#d8d3f0";
  sub.forEach((line, i) => ctx.fillText(line, x0 + 12, y0 + ch * 0.3 + 66 + i * 36, tw - 24));
  ctx.restore();
  list.forEach((tag, i) => {
    const c = i + span;
    const col = c % cols, rowI = Math.floor(c / cols);
    const x = x0 + col * (cw + gx), y = y0 + rowI * (ch + gy);
    ctx.save();
    roundRect(ctx, x, y, cw, ch, 24);
    ctx.fillStyle = "rgba(20,16,40,0.72)";
    ctx.fill();
    ctx.lineWidth = 2;
    ctx.strokeStyle = "rgba(255,255,255,0.07)";
    ctx.stroke();
    ctx.clip();
    ctx.translate(x + cw / 2, y + ch / 2 - 22);
    tag.draw(ctx, { t: t - 0.4 - i * 0.14, name: "Liam", size: tsize, ink: i % 2 ? COBALT : TANGERINE, cam: 0.6 * Math.sin(t * 0.8 + i) });
    ctx.restore();
    const lsize = Math.min(28, cw * 0.075);
    gameText(ctx, `${tagNumber(tag)}  ${tag.name}`, x + 20, y + ch - 32, lsize, { stroke: 3 });
    ctx.save();
    ctx.font = `${lsize * 0.68}px ${FONTS.builderXB}`;
    const label = tag.rarity.toUpperCase();
    const w = ctx.measureText(label).width + lsize * 0.75;
    ctx.restore();
    if (cw > 380) chip(ctx, x + cw - w - 18, y + ch - 32, label, RARITY[tag.rarity], lsize * 0.68);
    else chip(ctx, x + 20, y + 30, label, RARITY[tag.rarity], lsize * 0.62);
  });
  if (t < 0.3) {
    ctx.fillStyle = `rgba(0,0,0,${1 - t / 0.3})`;
    ctx.fillRect(0, 0, 1920, 1080);
  }
}
function overviewScene(ctx, t) {
  gridScene(ctx, t, TAGS.filter((x) => x.set === 1), 4, 3, 1, "TITLES · SET 1", ["10 titles + the developer title", "above heads · in the server list"]);
}
function overview2Scene(ctx, t) {
  gridScene(ctx, t, TAGS.filter((x) => x.set === 2), 5, 3, 2, "TITLES · SET 2", ["13 titles from your 12:05-12:06", "reference videos (original art)"]);
}

// ---------- the full server list ----------
function serverListScene(ctx, t, lines0, rowH = 56, rowStep = 65, teamStep = 58) {
  backdrop(ctx, 10, 0.55);
  const x = 410, w = 1100, y = 70, h = 960;
  boardPanel(ctx, x, y, w, h);
  const cols = [{ x: 24 }, { x: 520 }, { x: 680 }, { x: 830 }, { x: 975 }];
  const hx = x + 20;
  ctx.save();
  roundRect(ctx, hx, y + 24, w - 40, 64, 14);
  ctx.fillStyle = "#1a1630";
  ctx.fill();
  ctx.lineWidth = 3;
  ctx.strokeStyle = "#0f0c20";
  ctx.stroke();
  ctx.restore();
  gameText(ctx, "Player", hx + 24, y + 57, 36);
  ["Score", "Kills", "Deaths", "Assists"].forEach((s, i) => gameText(ctx, s, hx + cols[i + 1].x, y + 57, 36, { align: "center" }));
  const lines = lines0 || [
    { team: "COBALT", color: COBALT, stats: ["1,400", 14, 12, 6] },
    { name: "Liam", tag: "Developer", you: true, stats: [520, 5, 1, 2], ink: COBALT },
    { name: "SleepyOfficial", tag: "GoldVolt", stats: [500, 4, 2, 3], ink: COBALT },
    { name: "wild_spark", tag: "FrostGlint", stats: [310, 2, 3, 1], ink: COBALT },
    { name: "coralboss", tag: "TidalWave", stats: [300, 2, 2, 0], ink: COBALT },
    { name: "BunnyGirl", tag: "HoloFoil", stats: [250, 1, 2, 2], ink: COBALT },
    { name: "redmoon", tag: "FreshInk", stats: [120, 0, 2, 1], ink: COBALT },
    { team: "TANGERINE", color: TANGERINE, stats: ["1,650", 14, 14, 12] },
    { name: "cosmicfox", tag: "CosmicOrbit", stats: [675, 5, 1, 4], ink: TANGERINE },
    { name: "itsJake", tag: "Inferno", stats: [420, 4, 3, 2], ink: TANGERINE },
    { name: "ixo391", tag: "Glitch", stats: [330, 2, 4, 1], ink: TANGERINE },
    { name: "Lucy", tag: "BubblegumPop", stats: [300, 2, 2, 3], ink: TANGERINE },
    { name: "carter_og", tag: "ToxicOoze", stats: [215, 1, 4, 2], ink: TANGERINE },
  ];
  let yy = y + 108;
  lines.forEach((ln, i) => {
    const a = clamp01((t - 0.25 - i * 0.05) / 0.3);
    ctx.save();
    ctx.globalAlpha = a;
    ctx.translate((1 - E.outCubic(a)) * 50, 0);
    if (ln.team) {
      teamBar(ctx, hx, yy, w - 40, 48, ln.team, ln.color, ln.stats, cols, 32);
      yy += teamStep;
    } else {
      boardRow(ctx, hx, yy, w - 40, rowH, Object.assign({ tagStart: 0.55 + i * 0.06 }, ln), cols, t, { nameSize: Math.min(34, rowH * 0.6), nameMax: 380 });
      yy += rowStep;
    }
    ctx.restore();
  });
  ctx.save();
  ctx.globalAlpha = 0.95;
  chip(ctx, 40, 40, "SERVER LIST  ·  every row wears its title", "rgba(255,255,255,0.9)", 22);
  ctx.restore();
  if (t < 0.25) {
    ctx.fillStyle = `rgba(0,0,0,${1 - t / 0.25})`;
    ctx.fillRect(0, 0, 1920, 1080);
  }
}

const SCENES = {};
TAGS.forEach((tag, i) => { SCENES["tag_" + tag.id] = { dur: TAG_DUR, draw: (ctx, t) => tagScene(ctx, tag, i, t) }; });
SCENES.overview = { dur: 10, draw: overviewScene };
SCENES.serverlist = { dur: 9, draw: (ctx, t) => serverListScene(ctx, t) };
SCENES.overview2 = { dur: 10, draw: overview2Scene };
SCENES.serverlist2 = {
  dur: 9,
  draw: (ctx, t) => serverListScene(ctx, t, [
    { team: "COBALT", color: COBALT, stats: ["1,520", 15, 11, 7] },
    { name: "Liam", tag: "ShadowAura", you: true, stats: [540, 5, 1, 2], ink: COBALT },
    { name: "NightKiller", tag: "Eclipse", stats: [510, 4, 2, 3], ink: COBALT },
    { name: "wild_spark", tag: "StormVortex", stats: [330, 2, 3, 1], ink: COBALT },
    { name: "coralboss", tag: "NebulaDrift", stats: [300, 2, 2, 0], ink: COBALT },
    { name: "BunnyGirl", tag: "RoyalFireworks", stats: [250, 1, 2, 2], ink: COBALT },
    { name: "redmoon", tag: "BloodMoon", stats: [180, 1, 1, 1], ink: COBALT },
    { name: "ixo391", tag: "SwampGas", stats: [120, 0, 2, 1], ink: COBALT },
    { team: "TANGERINE", color: TANGERINE, stats: ["1,610", 14, 15, 10] },
    { name: "cosmicfox", tag: "FangCrest", stats: [690, 6, 1, 4], ink: TANGERINE },
    { name: "SleepyOfficial", tag: "HighRoller", stats: [480, 4, 3, 2], ink: TANGERINE },
    { name: "itsJake", tag: "GoldRush", stats: [350, 3, 4, 1], ink: TANGERINE },
    { name: "Lucy", tag: "VoidShards", stats: [300, 2, 2, 3], ink: TANGERINE },
    { name: "carter_og", tag: "Hexfire", stats: [215, 1, 4, 2], ink: TANGERINE },
    { name: "matt766", tag: "AcidSplat", stats: [140, 0, 3, 1], ink: TANGERINE },
  ], 49, 56, 52),
};
const STILLS = Object.assign(
  Object.fromEntries(TAGS.map((tag) => ["tag_" + tag.id, { scene: "tag_" + tag.id, t: 6.2 }])),
  { overview: { scene: "overview", t: 6 }, serverlist: { scene: "serverlist", t: 6 }, overview2: { scene: "overview2", t: 6 }, serverlist2: { scene: "serverlist2", t: 6 } },
);

// debug: every tag's entrance at fixed times (not a video)
function entranceSheet(ctx, from, to) {
  ctx.fillStyle = "#2a2f45";
  ctx.fillRect(0, 0, 1920, 1080);
  const times = [0.05, 0.15, 0.3, 0.5, 0.8, 1.2, 2.4];
  const rows = TAGS.slice(from, to);
  rows.forEach((tag, r) => {
    times.forEach((tt, c) => {
      ctx.save();
      ctx.translate(140 + c * 270, 90 + r * 170);
      tag.draw(ctx, { t: tt, name: "Liam", size: 30, ink: COBALT, cam: 0 });
      ctx.restore();
      if (r === 0) gameText(ctx, "t=" + tt, 140 + c * 270, 20, 20, { align: "center" });
    });
  });
}
SCENES.debug_a = { dur: 1, draw: (ctx) => entranceSheet(ctx, 0, 6) };
SCENES.debug_b = { dur: 1, draw: (ctx) => entranceSheet(ctx, 6, 12) };
SCENES.debug_c = { dur: 1, draw: (ctx) => entranceSheet(ctx, 12, 18) };
SCENES.debug_d = { dur: 1, draw: (ctx) => entranceSheet(ctx, 18, 24) };
