// Restyles the mode cards in the user's working copy GROUP "Teleporting" 2205:730 to the Pick A Map card style
// (Group 549 2131:227): 1v1 = NonSelected · Common, 2v2 = NonSelected · Rare, 4v4 = Selected · Legendary.
// Every card keeps its 393.6 x 536.2 box. Shapes are re-drawn at the card size (corner cuts in px, tilt / lean angles kept).
const page = await figma.getNodeByIdAsync('863:146');
await figma.setCurrentPageAsync(page);
const get = id => figma.getNodeByIdAsync(id);
const J = o => JSON.parse(JSON.stringify(o));
const cards = [
  {id: '2205:840', frame: '2205:841', grain: '2205:842', keyArt: '2205:845', mask: '2205:846', img: '2205:847', label: '2205:850', kind: 'regular', outer: '2131:139', inner: '2131:145', name: 'Card · 1v1 (regular · Common)'},
  {id: '2205:851', frame: '2205:852', grain: '2205:853', keyArt: '2205:856', mask: '2205:857', img: '2205:858', label: '2205:861', kind: 'regular', outer: '2131:173', inner: '2131:179', name: 'Card · 2v2 (regular · Rare)'},
  {id: '2205:862', frame: '2205:863', grain: '2205:864', keyArt: '2205:867', mask: '2205:868', img: '2205:869', label: '2205:872', kind: 'selected', name: 'Card · 4v4 (selected · Legendary)'}];
// the user edits live: check every node is still where it was read
for (const c of cards) {
  const want = [['frame', 'Frame', c.id], ['grain', 'Frame Grain (ui-resources)', c.id], ['keyArt', 'Key Art', c.id], ['mask', 'Art Mask', c.keyArt], ['img', null, c.keyArt], ['label', 'Mode Label', c.id]];
  for (const [k, nm, parent] of want) { const n = await get(c[k]); if (!n || (nm && n.name !== nm) || n.parent.id !== parent) throw new Error('tree changed at ' + c[k]); }
}
const shadeFill = J((await get('2131:151')).fills);
const chk = await get('2131:158'), chkMask = await get('2131:160'), chkCol = await get('2131:161');
const selBg = await get('2131:206'), selMain = await get('2131:212');
function path(pts) { const mx = Math.min(...pts.map(p => p[0])), my = Math.min(...pts.map(p => p[1]));
  return {mx, my, d: 'M ' + pts.map(p => (p[0] - mx).toFixed(2) + ' ' + (p[1] - my).toFixed(2)).join(' L ') + ' Z'}; }
function vec(name, pts, X, Y) { const p = path(pts); const v = figma.createVector(); page.appendChild(v); v.name = name;
  v.vectorPaths = [{windingRule: 'NONZERO', data: p.d}]; v.x = X + p.mx; v.y = Y + p.my; v.strokes = []; return v; }
function reshape(v, pts, X, Y) { const p = path(pts); v.vectorPaths = [{windingRule: 'NONZERO', data: p.d}]; v.x = X + p.mx; v.y = Y + p.my; }
function inset(pts, d) {   // convex polygon offset inward by d
  const n = pts.length; let a = 0; for (let i = 0; i < n; i++) { const p = pts[i], q = pts[(i + 1) % n]; a += p[0] * q[1] - q[0] * p[1]; }
  const sg = a > 0 ? 1 : -1; const L = [];
  for (let i = 0; i < n; i++) { const p = pts[i], q = pts[(i + 1) % n]; const dx = q[0] - p[0], dy = q[1] - p[1], l = Math.hypot(dx, dy);
    const nx = -dy / l * sg, ny = dx / l * sg; L.push({px: p[0] + nx * d, py: p[1] + ny * d, dx, dy}); }
  return L.map((l2, i) => { const l1 = L[(i - 1 + n) % n]; const den = l1.dx * l2.dy - l1.dy * l2.dx;
    const t = ((l2.px - l1.px) * l2.dy - (l2.py - l1.py) * l2.dx) / den; return [l1.px + l1.dx * t, l1.py + l1.dy * t]; });
}
const bbox = pts => { const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]); return [Math.min(...xs), Math.min(...ys), Math.max(...xs) - Math.min(...xs), Math.max(...ys) - Math.min(...ys)]; };
function rectAt(name, w, h, rt, fills, op) { const r = figma.createRectangle(); page.appendChild(r); r.name = name; r.resize(w, h); r.relativeTransform = rt; r.fills = fills; if (op !== undefined) r.opacity = op; return r; }
const out = {};
for (const c of cards) {
  const card = await get(c.id), frame = await get(c.frame), keyArt = await get(c.keyArt), mask = await get(c.mask), img = await get(c.img);
  const bb = frame.absoluteBoundingBox; const X = bb.x, Y = bb.y, W = bb.width, H = bb.height;
  let outerPts, innerPts, shadePts, ix, iy;
  const made = [];
  if (c.kind === 'regular') {
    // NonSelected card: corner cuts top-right 10.35 x 8.34 and bottom-left 10.35 x 8.37; inner plate inset 7.62
    outerPts = [[0, 0], [W - 10.35, 0], [W, 8.34], [W, H], [10.35, H], [0, H - 8.37]];
    const Wi = W - 15.24, Hi = H - 15.24; ix = 7.62; iy = 7.62;
    innerPts = [[0, 0], [Wi - 7.62, 0], [Wi, 5.08], [Wi, Hi], [9.93, Hi], [0, Hi - 7.98]].map(p => [p[0] + ix, p[1] + iy]);
    shadePts = [[0, 0], [Wi - 7.62, 0], [Wi, 5.08], [Wi, Hi], [7.62, Hi], [0, Hi - 5.08]].map(p => [p[0] + ix, p[1] + iy]);
    const og = await get(c.outer), ig = await get(c.inner);
    const bgv = og.children.map(s => { const v = vec(s.name, outerPts, X, Y); v.fills = J(s.fills); v.effects = J(s.effects); v.visible = s.visible; return v; });
    const mnv = ig.children.map(s => { const v = vec(s.name, innerPts, X, Y); v.fills = J(s.fills); v.effects = J(s.effects); v.visible = s.visible; return v; });
    const g1 = figma.group(bgv, card, 0); g1.name = 'RaritiesBackgeound';
    const g2 = figma.group(mnv, card, 1); g2.name = 'RaritiesMain'; made.push(g1.id, g2.id);
  } else {
    // Selected card: tilted plate (top edge rises 5.85°, left / right edges lean 3.58° / 1.86°), corner cuts as the map card, white 7.26 outside stroke
    const sTop = 43.48 / 424.43, lL = 15.87 / 253.97, lR = 9.65 / 297.31;
    const xTR = W - 10.47, yL = sTop * xTR, yBL = H - 7.85, xBL = lL * (yBL - yL);
    outerPts = [[0, yL], [xTR, 0], [W, 7.99], [W - lR * (H - 7.99), H], [xBL + 10.29, H], [xBL, yBL]];
    innerPts = inset(outerPts, 7.3); shadePts = innerPts;
    const bg = vec('Background', outerPts, X, Y); bg.fills = J(selBg.fills); bg.strokes = J(selBg.strokes); bg.strokeWeight = selBg.strokeWeight; bg.strokeAlign = 'OUTSIDE'; bg.strokeJoin = 'MITER';
    const mn = vec('MainBackground', innerPts, X, Y); mn.fills = J(selMain.fills); mn.effects = J(selMain.effects);
    card.insertChild(0, bg); card.insertChild(1, mn); made.push(bg.id, mn.id);
  }
  // key art: re-mask to the inner plate, picture covers the plate
  reshape(mask, innerPts, X, Y);
  const ib = bbox(innerPts); img.resize(ib[2], ib[3]); img.x = X + ib[0]; img.y = Y + ib[1];
  // shade (dark toward the bottom, as the map cards)
  const shade = vec('Shade', shadePts, X, Y); shade.fills = J(shadeFill);
  card.insertChild(card.children.indexOf(keyArt) + 1, shade); made.push(shade.id);
  // card texture: ui-resources checker at 13 %, same cell size as the map cards, rows down the tall card
  const tm = vec('Art Mask', innerPts, X, Y); tm.fills = [{type: 'SOLID', color: {r: 1, g: 1, b: 1}}];
  const parts = [tm]; const S = 264.16;
  if (c.kind === 'regular') {
    for (let row = 0; row * S < ib[3]; row++) {
      const x0 = X + ib[0], y0 = Y + ib[1] + row * S;
      parts.push(rectAt('Checker Texture (ui-resources)', S, S, [[1, 0, x0], [0, 1, y0]], J(chk.fills), chk.opacity));
      const m2 = rectAt('Texture Mask', S, S, [[1, 0, x0], [0, 1, y0]], J(chkMask.fills));
      const c2 = rectAt('Colour', S, S, [[1, 0, x0], [0, 1, y0]], J(chkCol.fills));
      const sg = figma.group([m2, c2], page); sg.name = 'Checker Shade (light top)'; m2.isMask = true; parts.push(sg);
      parts.push(rectAt('Checker Texture (ui-resources)', S, S, [[-1, 0, X + ib[0] + ib[2]], [0, 1, y0]], J(chk.fills), chk.opacity));
    }
  } else {
    const cs = Math.cos(5.84 * Math.PI / 180), sn = Math.sin(5.84 * Math.PI / 180); const tl = innerPts[0];
    for (let row = 0; row * 281.19 < ib[3]; row++) {
      parts.push(rectAt('Checker Texture (ui-resources)', 281.45, 281.19, [[cs, sn, X + tl[0] + sn * 281.19 * row], [-sn, cs, Y + tl[1] + cs * 281.19 * row]], J(chk.fills), chk.opacity));
      parts.push(rectAt('Checker Texture (ui-resources)', 264, 289, [[-1, 0, X + ib[0] + ib[2] + 2.7], [0, 1, Y + ib[1] + row * 289]], J(chk.fills), chk.opacity));
    }
  }
  const tg = figma.group(parts, card, card.children.indexOf(shade) + 1); tg.name = c.kind === 'regular' ? 'Card Texture' : 'Card Texture · Sunburst';
  tm.isMask = true; tm.maskType = 'ALPHA'; made.push(tg.id);
  // old navy frame + grain (replaced by the new plates)
  const grain = await get(c.grain); frame.remove(); grain.remove();
  card.name = c.name;
  const cb = card.absoluteBoundingBox;
  out[c.id] = {name: card.name, made, kids: card.children.map(n => n.name), cardBox: [+(cb.x - X).toFixed(1), +(cb.y - Y).toFixed(1), +cb.width.toFixed(1), +cb.height.toFixed(1)], box: [X, Y, W, H],
    inner: innerPts.map(p => p.map(v => +v.toFixed(1))), outer: outerPts.map(p => p.map(v => +v.toFixed(1)))};
}
return out;
