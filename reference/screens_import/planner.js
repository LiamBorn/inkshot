// Figma -> Roblox screen planner (read-only). Pasted into use_figma with ROOT_ID / ITEM_IDS filled in.
// Emits a compact JSON tree: k = F frame | T text | I image | R raster (exported art) | B backdrop.
// Boxes are design px relative to the parent node's box (raster boxes are render bounds).
const ROOT_ID = '%ROOT%';        // the screen (its box is the 1920x1080 design origin)
const ITEM_IDS = %ITEMS%;        // top-level nodes to emit (screen children or overlapping page groups)
const EXCLUDE = new Set(%EXCLUDE%); // nested nodes skipped inside items (each is planned as its own item)
const page = figma.root.children.find(p => p.name === 'Gameplay HUD');
await figma.setCurrentPageAsync(page);
const root = await figma.getNodeByIdAsync(ROOT_ID);
const O = root.absoluteBoundingBox;
const r1 = v => Math.round(v * 10) / 10;
const r3 = v => Math.round(v * 1000) / 1000;
const c255 = c => [Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)];
const VECTORISH = new Set(['VECTOR', 'BOOLEAN_OPERATION', 'STAR', 'POLYGON', 'ELLIPSE', 'LINE']);

function visibleFills(n) {
  return ('fills' in n && Array.isArray(n.fills)) ? n.fills.filter(p => p.visible !== false) : [];
}
function visibleStrokes(n) {
  return ('strokes' in n && Array.isArray(n.strokes)) ? n.strokes.filter(p => p.visible !== false) : [];
}
function visibleEffects(n) {
  return ('effects' in n && Array.isArray(n.effects)) ? n.effects.filter(e => e.visible !== false) : [];
}
function isArtNode(n) {
  if (VECTORISH.has(n.type)) return true;
  if ('isMask' in n && n.isMask) return true;
  for (const p of visibleFills(n)) if (p.type === 'GRADIENT_RADIAL' || p.type === 'GRADIENT_ANGULAR' || p.type === 'GRADIENT_DIAMOND') return true;
  for (const e of visibleEffects(n)) if (e.type === 'LAYER_BLUR' || e.type === 'BACKGROUND_BLUR') return true;
  return false;
}
function kids(n) {
  return ('children' in n) ? n.children.filter(c => !EXCLUDE.has(c.id)) : [];
}
function hasArt(n) {
  if (isArtNode(n)) return true;
  for (const c of kids(n)) if (hasArt(c)) return true;
  return false;
}
function hasVisuals(n) {
  return visibleFills(n).length > 0 || visibleStrokes(n).length > 0 || visibleEffects(n).length > 0;
}
function box(n, parentBox, render) {
  const b = (render && n.absoluteRenderBounds) || n.absoluteBoundingBox;
  return [r1(b.x - parentBox.x), r1(b.y - parentBox.y), r1(b.width), r1(b.height)];
}
function gradient(p) {
  // node-normalized start / end of the gradient axis (inverse of gradientTransform)
  const [[a, b, c], [d, e, f]] = p.gradientTransform;
  const det = a * e - b * d;
  const inv = (gx, gy) => [(e * (gx - c) - b * (gy - f)) / det, (-d * (gx - c) + a * (gy - f)) / det];
  const S = inv(0, 0.5), E = inv(1, 0.5);
  const dx = E[0] - S[0], dy = E[1] - S[1];
  const len = Math.hypot(dx, dy) || 1;
  const ux = dx / len, uy = dy / len;
  // unit-square corners projected on the axis (relative to the centre)
  const proj = (x, y) => (x - 0.5) * ux + (y - 0.5) * uy;
  const ps = [proj(0, 0), proj(1, 0), proj(0, 1), proj(1, 1)];
  const lo = Math.min(...ps), hi = Math.max(...ps);
  const at = t => (proj(S[0] + t * dx, S[1] + t * dy) - lo) / (hi - lo);
  const op = p.opacity === undefined ? 1 : p.opacity;
  return {
    a: r1(Math.atan2(uy, ux) * 180 / Math.PI),
    s: p.gradientStops.map(s => [...c255(s.color), r3(s.color.a * op), r3(at(s.position))]),
  };
}
function imageProps(p, o) {
  o.im = p.imageHash;
  o.m = p.scaleMode;
  if (p.opacity !== undefined && p.opacity !== 1) o.po = r3(p.opacity);
  if (p.scaleMode === 'CROP' && p.imageTransform) {
    const t = p.imageTransform.map(row => row.map(r3));
    if (!(t[0][0] === 1 && t[0][1] === 0 && t[0][2] === 0 && t[1][0] === 0 && t[1][1] === 1 && t[1][2] === 0)) o.tf = t;
  }
  if (p.scaleMode === 'TILE') o.sf = r3(p.scalingFactor || 1);
}
function fillProps(n, o) {
  const fills = visibleFills(n);
  for (let i = fills.length - 1; i >= 0; i--) { // topmost first
    const p = fills[i];
    if (p.type === 'IMAGE' && !o.im) imageProps(p, o);
    else if (p.type === 'SOLID' && !o.f && !o.g) o.f = [...c255(p.color), r3(p.opacity === undefined ? 1 : p.opacity)];
    else if (p.type === 'GRADIENT_LINEAR' && !o.f && !o.g) o.g = gradient(p);
  }
}
function strokeProps(n, o) {
  const strokes = visibleStrokes(n);
  if (strokes.length === 0 || !n.strokeWeight || n.strokeWeight === figma.mixed) return;
  const p = strokes[strokes.length - 1];
  if (p.type !== 'SOLID') return;
  o.s = [...c255(p.color), r3(p.opacity === undefined ? 1 : p.opacity), r3(n.strokeWeight), n.strokeAlign[0]];
}
function effectProps(n, o) {
  const shadows = visibleEffects(n).filter(e => e.type === 'DROP_SHADOW' || e.type === 'INNER_SHADOW');
  if (shadows.length) o.d = shadows.map(e => [r1(e.offset.x), r1(e.offset.y), r1(e.radius || 0), r1(e.spread || 0), ...c255(e.color), r3(e.color.a), e.type === 'INNER_SHADOW' ? 1 : 0]);
}
function common(n, o) {
  if (n.visible === false) o.h = 1;
  if (n.rotation && Math.abs(n.rotation) >= 0.05) { o.ro = r1(n.rotation); o.wh = [r1(n.width), r1(n.height)]; }
  if ('opacity' in n && n.opacity !== 1) o.o = r3(n.opacity);
  if ('cornerRadius' in n && n.cornerRadius && n.cornerRadius !== figma.mixed) o.r = r1(n.cornerRadius);
  else if ('cornerRadius' in n && n.cornerRadius === figma.mixed) o.r = r1(Math.max(n.topLeftRadius, n.topRightRadius, n.bottomLeftRadius, n.bottomRightRadius));
}
function signature(n) {
  // content fingerprint of an art subtree, so identical copies export once
  let s = '';
  const walk = (m, ox, oy) => {
    const b = m.absoluteBoundingBox;
    s += m.type + ':' + (b ? [r1(b.x - ox), r1(b.y - oy), r1(b.width), r1(b.height)].join(',') : '') + ':' + JSON.stringify(visibleFills(m).map(p => p.type === 'SOLID' ? c255(p.color).join('.') + '@' + r3(p.opacity === undefined ? 1 : p.opacity) : p.type === 'IMAGE' ? p.imageHash : p.type.startsWith('GRADIENT') ? p.gradientStops.map(x => c255(x.color).join('.')).join('/') : p.type)) + ':' + JSON.stringify(visibleStrokes(m).map(p => p.type === 'SOLID' ? c255(p.color).join('.') : p.type)) + ';';
    for (const c of kids(m)) walk(c, ox, oy);
  };
  const b = n.absoluteBoundingBox;
  walk(n, b.x, b.y);
  let h = 5381;
  for (let i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0;
  return h.toString(36);
}
function textNode(n, parentBox) {
  const o = { n: n.name, k: 'T', i: n.id, b: box(n, parentBox, false), t: n.characters };
  common(n, o);
  const font = n.fontName === figma.mixed ? n.getRangeFontName(0, 1) : n.fontName;
  o.fn = font.family + '|' + font.style;
  o.fs = r1(n.fontSize === figma.mixed ? n.getRangeFontSize(0, 1) : n.fontSize);
  o.ax = n.textAlignHorizontal[0];
  o.ay = n.textAlignVertical[0];
  if (n.textCase && n.textCase !== 'ORIGINAL' && n.textCase !== figma.mixed) o.tc = n.textCase;
  fillProps(n, o);
  strokeProps(n, o);
  const ds = visibleEffects(n).find(e => e.type === 'DROP_SHADOW');
  if (ds) o.sh = [r1(ds.offset.x), r1(ds.offset.y), ...c255(ds.color), r3(ds.color.a)];
  return o;
}
// Figma's stacked-copy text shadow: two equal texts, the lower one drawn first a few px off.
// The pair becomes one text with `sh` = [dx, dy, r, g, b, a] (+ `shs` = the copy's stroke).
function pairTexts(list) {
  const out = [];
  for (let i = 0; i < list.length; i++) {
    const a = list[i], b = list[i + 1];
    if (a && b && a.k === 'T' && b.k === 'T' && !a.h && !b.h && a.t.trim() === b.t.trim() && a.fn === b.fn && a.fs === b.fs) {
      const dx = r1(a.b[0] - b.b[0]), dy = r1(a.b[1] - b.b[1]);
      if (Math.abs(dx) <= 1.5 && Math.abs(dy) <= 6 && (dx !== 0 || dy !== 0)) {
        b.sh = [dx, dy, ...(a.f || [0, 0, 0, 1])];
        if (a.s) b.shs = a.s;
        b.shi = a.i;
        out.push(b);
        i++;
        continue;
      }
    }
    out.push(a);
  }
  return out;
}
// children of a node, planned; a group holding nothing but one text collapses into that text
function planChildren(n, inheritedHidden) {
  const myBox = n.absoluteBoundingBox;
  let list = [];
  for (const c of kids(n)) list.push(...plan(c, myBox, inheritedHidden || n.visible === false));
  list = pairTexts(list);
  return list.map(o => {
    if (o.grp && o.c && o.c.length === 1 && o.c[0].k === 'T' && !o.h && !o.o) {
      const t = o.c[0];
      t.b = [r1(o.b[0] + t.b[0]), r1(o.b[1] + t.b[1]), t.b[2], t.b[3]];
      return t;
    }
    return o;
  });
}
function plan(n, parentBox, inheritedHidden) {
  if (n.type === 'TEXT') return [textNode(n, parentBox)];
  const fills = visibleFills(n);
  const isImage = fills.length === 1 && fills[0].type === 'IMAGE' && kids(n).length === 0;
  if (/^(Backdrop)$/.test(n.name) && n.width >= 1900) {
    return [{ n: n.name, k: 'B', i: n.id, b: box(n, parentBox, false) }];
  }
  if (isImage) {
    const o = { n: n.name, k: 'I', i: n.id, b: box(n, parentBox, false) };
    imageProps(fills[0], o);
    common(n, o);
    strokeProps(n, o);
    effectProps(n, o);
    return [o];
  }
  const isContainer = ('children' in n);
  if (hasArt(n)) {
    const directArt = isContainer ? kids(n).some(c => isArtNode(c)) : true;
    if (!directArt && isContainer) {
      // art sits deeper: keep this node (with its own fill / stroke / shadows) and plan each part
      const o = { n: n.name, k: 'F', i: n.id, b: box(n, parentBox, false), c: [] };
      common(n, o);
      fillProps(n, o);
      strokeProps(n, o);
      effectProps(n, o);
      if ('clipsContent' in n && n.clipsContent) o.cl = 1;
      if (n.type === 'GROUP') o.grp = 1;
      o.c = planChildren(n, inheritedHidden);
      return [o];
    }
    // an art leaf: export it whole; its texts are rebuilt on top as labels
    const o = { n: n.name, k: 'R', i: n.id, b: box(n, parentBox, n.visible !== false), bb: box(n, parentBox, false), sig: signature(n) };
    common(n, o);
    if (n.visible === false || inheritedHidden) o.ex = 1; // export from a visible clone
    const texts = [];
    const findTexts = m => { for (const c of kids(m)) { if (c.visible === false) continue; if (c.type === 'TEXT') texts.push(c); else findTexts(c); } };
    if (isContainer) findTexts(n);
    if (texts.length) o.tx = texts.map(t => t.id);
    const out = [o];
    for (const t of texts) out.push(textNode(t, parentBox));
    return out;
  }
  const o = { n: n.name, k: 'F', i: n.id, b: box(n, parentBox, false) };
  common(n, o);
  fillProps(n, o);
  strokeProps(n, o);
  effectProps(n, o);
  if ('clipsContent' in n && n.clipsContent) o.cl = 1;
  if (n.type === 'GROUP') o.grp = 1;
  if (isContainer && kids(n).length) o.c = planChildren(n, inheritedHidden);
  return [o];
}
const items = [];
for (const id of ITEM_IDS) {
  const n = await figma.getNodeByIdAsync(id);
  items.push(...plan(n, O, false));
}
const MODE = '%MODE%', PAGE = %PAGE%;
if (MODE === 'exports') {
  const rasters = [], images = {};
  const walk = (o, ax, ay) => {
    const X = ax + o.b[0], Y = ay + o.b[1];
    if (o.k === 'R') rasters.push([o.i, o.n, o.sig, o.ex || 0, o.b, o.bb, o.tx || []]);
    if (o.k === 'I') { images[o.im] = images[o.im] || [o.i, o.n, o.m]; }
    (o.c || []).forEach(c => walk(c, X, Y));
  };
  items.forEach(o => walk(o, 0, 0));
  return { rasters, images };
}
const json = JSON.stringify(items);
const SIZE = 18000;
return { total: json.length, pages: Math.ceil(json.length / SIZE), page: PAGE, data: json.slice(PAGE * SIZE, (PAGE + 1) * SIZE) };
