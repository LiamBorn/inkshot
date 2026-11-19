// Packs every art layer (planner raster) of the given screens onto one transparent sheet on a TEMP page
// for a single PNG export; returns each layer's slot on the sheet and its render offset from its box.
// Identical layers (same signature) are packed once. Delete the TEMP page afterwards.
const SCREENS = %SCREENS%; // [{ root: id, items: [ids] }]
const EXCLUDE = new Set(%EXCLUDE%); // nested nodes left out of their parents (planned as their own items)
const PAGE_NAME = %PAGENAME%;
const SKIP_SIGS = new Set(%SKIP%); // signatures already exported earlier
const SHEET_W = %WIDTH%, PAD = 10;
const home = figma.root.children.find(p => p.name === 'Gameplay HUD');
await figma.setCurrentPageAsync(home);
const r1 = v => Math.round(v * 10) / 10;
const r3 = v => Math.round(v * 1000) / 1000;
const c255 = c => [Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)];
const VECTORISH = new Set(['VECTOR', 'BOOLEAN_OPERATION', 'STAR', 'POLYGON', 'ELLIPSE', 'LINE']);
function visibleFills(n) { return ('fills' in n && Array.isArray(n.fills)) ? n.fills.filter(p => p.visible !== false) : []; }
function visibleStrokes(n) { return ('strokes' in n && Array.isArray(n.strokes)) ? n.strokes.filter(p => p.visible !== false) : []; }
function visibleEffects(n) { return ('effects' in n && Array.isArray(n.effects)) ? n.effects.filter(e => e.visible !== false) : []; }
function isArtNode(n) {
  if (VECTORISH.has(n.type)) return true;
  if ('isMask' in n && n.isMask) return true;
  for (const p of visibleFills(n)) if (p.type === 'GRADIENT_RADIAL' || p.type === 'GRADIENT_ANGULAR' || p.type === 'GRADIENT_DIAMOND') return true;
  for (const e of visibleEffects(n)) if (e.type === 'LAYER_BLUR' || e.type === 'BACKGROUND_BLUR') return true;
  return false;
}
function kids(n) { return ('children' in n) ? n.children.filter(c => !EXCLUDE.has(c.id)) : []; }
function hasArt(n) { if (isArtNode(n)) return true; for (const c of kids(n)) if (hasArt(c)) return true; return false; }
function signature(n) {
  let s = '';
  const walk = (m, ox, oy) => {
    const b = m.absoluteBoundingBox;
    s += m.type + ':' + (b ? [r1(b.x - ox), r1(b.y - oy), r1(b.width), r1(b.height)].join(',') : '') + ':' + JSON.stringify(visibleFills(m).map(p => p.type === 'SOLID' ? c255(p.color).join('.') + '@' + r3(p.opacity === undefined ? 1 : p.opacity) : p.type === 'IMAGE' ? p.imageHash : p.type.startsWith('GRADIENT') ? p.gradientStops.map(x => c255(x.color).join('.')).join('/') : p.type)) + ':' + JSON.stringify(visibleStrokes(m).map(p => p.type === 'SOLID' ? c255(p.color).join('.') : p.type)) + ';';
    for (const c of kids(m)) walk(c, ox, oy);
  };
  const b = n.absoluteBoundingBox; walk(n, b.x, b.y);
  let h = 5381; for (let i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0;
  return h.toString(36);
}
const found = []; // [node, sig]
function collect(n) {
  if (n.type === 'TEXT') return;
  const fills = visibleFills(n);
  if (n.name === 'Backdrop' && n.width >= 1900) return;
  if (fills.length === 1 && fills[0].type === 'IMAGE' && kids(n).length === 0) return;
  const isContainer = ('children' in n);
  if (hasArt(n)) {
    const directArt = isContainer ? kids(n).some(c => isArtNode(c)) : true;
    if (!directArt && isContainer) { for (const c of kids(n)) collect(c); return; }
    found.push([n, signature(n)]);
    return;
  }
  for (const c of kids(n)) collect(c);
}
for (const s of SCREENS) for (const id of s.items) collect(await figma.getNodeByIdAsync(id));
const unique = new Map();
for (const [n, sig] of found) if (!SKIP_SIGS.has(sig) && !unique.has(sig)) unique.set(sig, n);

const temp = figma.createPage();
temp.name = PAGE_NAME;
temp.backgrounds = [{ type: 'SOLID', color: { r: 0, g: 0, b: 0 }, opacity: 0 }];
await figma.setCurrentPageAsync(temp);
const sheet = figma.createFrame();
sheet.name = 'Sheet';
sheet.fills = [];
sheet.clipsContent = false;
temp.appendChild(sheet);
const placed = [];
for (const [sig, n] of unique) {
  const clone = n.clone();
  sheet.appendChild(clone);
  clone.visible = true;
  const paths = [];
  const findExcluded = (m, path) => { if ('children' in m) m.children.forEach((c, i) => { if (EXCLUDE.has(c.id)) paths.push([...path, i]); else findExcluded(c, [...path, i]); }); };
  findExcluded(n, []);
  for (const path of paths.reverse()) { let m = clone; for (const i of path) m = m.children[i]; m.remove(); }
  for (const t of ('findAll' in clone ? clone.findAll(m => m.type === 'TEXT') : [])) t.visible = false;
  placed.push([sig, n, clone]);
}
// shelf packing by render bounds, tallest first
placed.sort((a, b) => (b[2].absoluteRenderBounds || b[2].absoluteBoundingBox).height - (a[2].absoluteRenderBounds || a[2].absoluteBoundingBox).height);
let x = PAD, y = PAD, rowH = 0, maxX = 0;
const slots = [];
for (const [sig, n, clone] of placed) {
  const rb = clone.absoluteRenderBounds || clone.absoluteBoundingBox;
  const bb = clone.absoluteBoundingBox;
  const offX = rb.x - bb.x, offY = rb.y - bb.y;
  const w = Math.ceil(rb.width), h = Math.ceil(rb.height);
  if (x + w + PAD > SHEET_W && x > PAD) { x = PAD; y += rowH + PAD; rowH = 0; }
  // put the render box's top-left on (x, y) of the sheet (a rotated clone's x / y is not its box corner)
  clone.x += (sheet.absoluteBoundingBox.x + x - offX) - bb.x;
  clone.y += (sheet.absoluteBoundingBox.y + y - offY) - bb.y;
  const nb = clone.absoluteRenderBounds || clone.absoluteBoundingBox;
  slots.push([sig, n.id, n.name, r1(nb.x - sheet.absoluteBoundingBox.x), r1(nb.y - sheet.absoluteBoundingBox.y), r1(rb.width), r1(rb.height), r1(offX), r1(offY)]);
  x += w + PAD;
  rowH = Math.max(rowH, h);
  maxX = Math.max(maxX, x);
}
sheet.resizeWithoutConstraints(Math.max(maxX, 10), y + rowH + PAD);
return { pageId: temp.id, sheetId: sheet.id, size: [sheet.width, sheet.height], count: slots.length, found: found.length, slots, all: found.map(([n, sig]) => [n.id, sig]) };
