// use_figma script: compact conversion spec of a screen. Edit ROOTS / OFFSET / LIMIT, paste as `code`.
const ROOTS = __ROOTS__;          // first root's top-left is the screen origin
const OFFSET = __OFFSET__, LIMIT = __LIMIT__;
const page = figma.root.children.find(p => p.name === 'Gameplay HUD');
await figma.setCurrentPageAsync(page);
const rootNode = await figma.getNodeByIdAsync(ROOTS[0]);
const OX = rootNode.absoluteBoundingBox.x, OY = rootNode.absoluteBoundingBox.y;
const VECT = new Set(['VECTOR', 'STAR', 'POLYGON', 'LINE', 'BOOLEAN_OPERATION', 'REGULAR_POLYGON']);
const r1 = v => Math.round(v * 10) / 10;
const r3 = v => Math.round(v * 1000) / 1000;
const c255 = c => [Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)];
function hash(s) { let h = 5381; for (let i = 0; i < s.length; i++) { h = ((h << 5) + h + s.charCodeAt(i)) | 0; } return (h >>> 0).toString(36); }
const vis = p => p.visible !== false;
const fillsOf = n => ('fills' in n && Array.isArray(n.fills)) ? n.fills.filter(vis) : [];
const strokesOf = n => ('strokes' in n && Array.isArray(n.strokes)) ? n.strokes.filter(vis) : [];
function hasText(n) { return n.type === 'TEXT' || ('findOne' in n && n.findOne(c => c.type === 'TEXT') !== null); }
function sig(n) {
  let s = n.type + '|' + r1(n.width) + 'x' + r1(n.height) + '|' + (('opacity' in n) ? r3(n.opacity) : 1);
  for (const p of fillsOf(n)) s += '|f' + p.type + (p.color ? c255(p.color).join(',') : '') + (p.imageHash || '') + (p.gradientStops ? JSON.stringify(p.gradientStops.map(g => [c255(g.color), r3(g.color.a), r3(g.position)])) : '') + r3(p.opacity ?? 1);
  for (const p of strokesOf(n)) s += '|s' + (p.color ? c255(p.color).join(',') : p.type) + r3(p.opacity ?? 1) + r1(n.strokeWeight) + n.strokeAlign;
  if ('effects' in n) for (const e of n.effects) if (e.visible !== false) s += '|e' + e.type + r1(e.radius || 0) + JSON.stringify(e.offset || {}) + (e.color ? c255(e.color).join(',') + r3(e.color.a) : '');
  if (n.type === 'VECTOR' && n.vectorPaths) s += '|p' + hash(n.vectorPaths.map(v => v.data).join(';'));
  if ('cornerRadius' in n && typeof n.cornerRadius === 'number') s += '|r' + r1(n.cornerRadius);
  if (n.isMask) s += '|M';
  if ('children' in n) { const b0 = n.absoluteBoundingBox; for (const c of n.children) { const b = c.absoluteBoundingBox; s += '{' + (b ? r1(b.x - b0.x) + ',' + r1(b.y - b0.y) : '') + sig(c) + '}'; } }
  return s;
}
function kind(n) {
  if (n.type === 'TEXT') return 'T';
  if (VECT.has(n.type)) return 'R';
  const img = fillsOf(n).find(p => p.type === 'IMAGE');
  if (n.type === 'ELLIPSE') {
    const a = n.arcData;
    return (a && (a.endingAngle - a.startingAngle < 6.28 || a.innerRadius > 0)) || fillsOf(n).some(p => p.type === 'GRADIENT_RADIAL' || p.type === 'IMAGE') ? 'R' : 'E';
  }
  if (n.type === 'RECTANGLE') {
    if (img) return img.imageHash.startsWith('3fc62a1d') ? 'S' : img.imageHash.startsWith('2848974e') ? 'B' : 'R';
    if (fillsOf(n).some(p => p.type !== 'SOLID' && p.type !== 'GRADIENT_LINEAR')) return 'R';
    return 'F';
  }
  const kids = 'children' in n ? n.children : [];
  const text = hasText(n);
  if (!text && img) return 'R';
  if (!text && kids.some(c => VECT.has(c.type) || c.isMask)) return 'R';
  if (fillsOf(n).some(p => p.type !== 'SOLID' && p.type !== 'GRADIENT_LINEAR' && p.type !== 'IMAGE')) return text ? 'F' : 'R';
  return 'F';
}
function paintProps(n, p) {
  const fills = fillsOf(n);
  const solid = fills.find(f => f.type === 'SOLID');
  const grad = fills.find(f => f.type === 'GRADIENT_LINEAR');
  const img = fills.find(f => f.type === 'IMAGE');
  if (grad) p.gr = { s: grad.gradientStops.map(g => [...c255(g.color), r3(g.color.a), r3(g.position)]), t: grad.gradientTransform.map(row => row.map(r3)), o: r3(grad.opacity ?? 1) };
  else if (solid) p.fill = [...c255(solid.color), r3(solid.opacity ?? 1)];
  if (img && n.type !== 'RECTANGLE') p.imgfill = img.imageHash.slice(0, 8);
  if (fills.length > 1) p.nf = fills.length;
  const st = strokesOf(n)[0];
  if (st && st.type === 'SOLID') p.st = [...c255(st.color), r3(st.opacity ?? 1), r3(n.strokeWeight), n.strokeAlign[0]];
  if ('cornerRadius' in n && typeof n.cornerRadius === 'number' && n.cornerRadius > 0) p.r = r1(n.cornerRadius);
  const sh = ('effects' in n ? n.effects : []).filter(e => e.visible !== false && (e.type === 'DROP_SHADOW' || e.type === 'INNER_SHADOW'));
  if (sh.length) p.sh = sh.map(e => [e.type[0], ...c255(e.color), r3(e.color.a), r1(e.offset.x), r1(e.offset.y), r1(e.radius || 0), r1(e.spread || 0)]);
}
const out = [];
function emit(n, parentIdx) {
  const k = kind(n);
  const b = n.absoluteBoundingBox;
  const rec = [parentIdx, k, n.name, r1(b.x - OX), r1(b.y - OY), r1(b.width), r1(b.height)];
  const p = {};
  if (n.visible === false) p.h = 1;
  if ('opacity' in n && n.opacity < 1) p.o = r3(n.opacity);
  if (k === 'R') {
    p.id = n.id;
    const rb = n.absoluteRenderBounds;
    if (rb) p.rb = [r1(rb.x - OX), r1(rb.y - OY), r1(rb.width), r1(rb.height)];
    p.g = hash(sig(n));
  } else if (k === 'T') {
    p.s = n.characters;
    const fn = n.fontName;
    p.f = (fn && fn.family) ? fn.family + ' ' + fn.style : 'mixed';
    p.z = (typeof n.fontSize === 'number') ? r1(n.fontSize) : 'mixed';
    p.ah = n.textAlignHorizontal[0]; p.av = n.textAlignVertical[0]; p.ar = n.textAutoResize[0];
    const tf = fillsOf(n)[0];
    if (tf && tf.type === 'SOLID') p.c = [...c255(tf.color), r3(tf.opacity ?? 1)];
    const st = strokesOf(n)[0];
    if (st && st.type === 'SOLID') p.st = [...c255(st.color), r3(st.opacity ?? 1), r3(n.strokeWeight), n.strokeAlign[0]];
    const sh = n.effects.filter(e => e.visible !== false && e.type === 'DROP_SHADOW');
    if (sh.length) p.sh = sh.map(e => [...c255(e.color), r3(e.color.a), r1(e.offset.x), r1(e.offset.y), r1(e.radius || 0)]);
    if (n.lineHeight && n.lineHeight.unit !== 'AUTO') p.lh = [n.lineHeight.unit[0], r1(n.lineHeight.value)];
    if (n.letterSpacing && n.letterSpacing.value) p.ls = [n.letterSpacing.unit[0], r1(n.letterSpacing.value)];
  } else {
    paintProps(n, p);
  }
  rec.push(p);
  const idx = out.length;
  out.push(rec);
  if (k === 'F' && 'children' in n) for (const c of n.children) emit(c, idx);
}
for (const id of ROOTS) emit(await figma.getNodeByIdAsync(id), -1);
return JSON.stringify({ origin: [OX, OY], total: out.length, offset: OFFSET, n: out.slice(OFFSET, OFFSET + LIMIT) });
