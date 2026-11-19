const PARAMS = {"root":"1598:738","tint":true,"dedupe":true,"skip":["1598:981","2037:160","1598:740","2019:38"],"move":{"1598:1017":"1598:738","1598:1071":"1598:738","2020:310":"1598:738","2020:583":"1598:738","1598:982":"1598:738","2037:83":"1598:738","2037:135":"1598:738","2037:143":"1598:738","2037:156":"1598:738","2037:159":"1598:738","2014:60":"1598:982","2014:61":"1598:982"},"keep":["1613:47"],"flatten":["1598:1127","1598:1134","2020:82","2020:129","2020:179","2020:238","2020:303","2020:355","2020:402","2020:452","2020:511","2020:576","2013:116"],"rename":{"1598:739":"BaseColor","1598:740":"Pattern","2019:38":"PatternLower","1613:47":"SplatsBehind","1613:40":"Splat1","1613:43":"Splat2","1613:46":"Splat3","2019:41":"Splat4","2019:44":"Splat5","2019:47":"Splat6","1598:982":"Featured","1598:983":"Border","1598:984":"Art","1613:51":"SplatOnBorder","2014:60":"KoiAK","2014:61":"KoiPistol","1598:987":"FeaturedTag","1598:988":"Shape","1598:990":"Heading","1598:991":"Title","1598:992":"Subtitle","1598:993":"RarityTag","1598:994":"Tag","1598:995":"Shape","1598:1004":"Price","1598:1007":"BuyBtn","1598:1008":"Face","1598:1011":"Panel","2025:92":"GiftBtn","2025:93":"Face","2025:94":"Icon","1649:38":"OldPrice","1598:1005":"Label","1598:1013":"Discount","1598:1014":"Sticker","1598:1015":"Shape","1598:1125":"Gems","1598:1126":"Holder","1598:1127":"PlusBtn","1598:1130":"Count","1598:1131":"Icon","1598:1132":"Coins","1598:1133":"Holder","1598:1134":"PlusBtn","1598:1137":"Count","1598:1138":"Icon","2037:163":"ScrollBar","1598:1140":"BackBtn","1598:1141":"Face","2037:43":"Tile","2037:41":"Plate","2037:42":"Item","2037:48":"Price","2037:46":"GemIcon","2037:75":"Odds","2037:74":"Title","2037:53":"Row1","2037:58":"Row2","2037:63":"Row3","2037:68":"Row4","2037:73":"Row5","2037:78":"CancelBtn","2037:76":"Face","2037:82":"BuyBtn","2037:79":"Face","2037:80":"GemIcon","2037:93":"Search","2037:90":"Box","2037:91":"Icon","2037:103":"Row1","2037:113":"Row2","2037:123":"Row3","2037:131":"Row4","2037:134":"CancelBtn","2037:132":"Face","2037:139":"OpenBtn","2037:137":"Face","2037:136":"Icon","2037:144":"Icon","2037:141":"Line1","2037:142":"Line2","2037:154":"Line1","2037:155":"Line2","2037:157":"Shape","1598:1017":"DailyDeals","1598:1018":"Header","1598:1019":"Shape","1598:1022":"Cards","1639:2301":"Card1","1639:2324":"Card2","1639:2343":"Card3","1598:1071":"CratesBoosts","1598:1072":"Header","1598:1073":"Shape","1598:1075":"Cards","1639:2387":"Card1","1639:2406":"Card2","1639:2430":"Card3","2020:310":"GemPacks","2019:50":"Header","2019:51":"Shape","2020:309":"Cards","2020:38":"Card1","2020:83":"Card2","2020:130":"Card3","2020:185":"Card4","2020:239":"Card5","2020:583":"CoinPacks","2019:53":"Header","2019:54":"Shape","2020:582":"Cards","2020:311":"Card1","2020:356":"Card2","2020:403":"Card3","2020:458":"Card4","2020:512":"Card5","2037:83":"GemConfirm","2037:135":"GiftPicker","2037:143":"ToastCrate","2037:156":"ToastGift","2037:159":"NotEnough"},"scoped":[{"roots":["1598:1022","1598:1075","2020:309","2020:582"],"map":{"RaritiesBackground":"Plate","RaritiesMain":"Main","Card Texture":"Texture","Item (skin picture)":"Item","Item":"Item","Subtitle":"Sub","Buy":"BuyBtn","Buy/Panel":"Face","Buy/Gem Icon":"GemIcon","Gift":"GiftBtn","Gift/Panel":"Face","Gift Icon":"Icon","Tag EPIC":"Tag","Tag NEW":"Tag","Tag POPULAR":"Tag","Tag BEST VALUE":"Tag","Tag NEW/Tag EPIC":"Inner","Tag POPULAR/Tag EPIC":"Inner","Tag BEST VALUE/Tag EPIC":"Inner","Featured/Panel":"Shape","Featured":"Sticker","Count Splat":"CountSplat","Item (gem pile \u00d71)":"Item","Item (gem pile \u00d73)":"Item","Item (gem pile \u00d76)":"Item","Item (gem pile \u00d710)":"Item","Item (gem pile \u00d721)":"Item","Item (coin pile \u00d71)":"Item","Item (coin pile \u00d73)":"Item","Item (coin pile \u00d76)":"Item","Item (coin pile \u00d710)":"Item","Item (coin pile \u00d721)":"Item"}},{"roots":["2037:83","2037:135","2037:143","2037:156","2037:159"],"map":{"Panel":"Panel","Subtitle":"Sub","Dot":"Dot","Rarity":"Rarity","Chance":"Percent","Bar":"Bar","Row":"Bg","Avatar":"Avatar","Circle":"Circle","Initial":"Initial","Username":"Handle","Gift":"GiftBtn","Gift/Panel":"Face","Gift Icon":"Glyph","Icon (gift)/Panel":"Face","Placeholder":"Placeholder","Lens":"Lens","Handle":"Stick","Bubble":"Shape"}}],"store":true};

const r2 = v => Math.round(v * 100) / 100;
const col = c => [Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)];
const deg = M => Math.atan2(M[1][0], M[0][0]) * 180 / Math.PI;
const apply = (M, x, y) => [M[0][0] * x + M[0][1] * y + M[0][2], M[1][0] * x + M[1][1] * y + M[1][2]];
function inv(M) {
  const a = M[0][0], c = M[0][1], tx = M[0][2], b = M[1][0], d = M[1][1], ty = M[1][2];
  const det = a * d - b * c;
  return [[d / det, -c / det, (c * ty - d * tx) / det], [-b / det, a / det, (b * tx - a * ty) / det]];
}
const visFills = n => ('fills' in n && Array.isArray(n.fills)) ? n.fills.filter(f => f.visible !== false && (f.opacity === undefined || f.opacity > 0)) : [];
const visStrokes = n => ('strokes' in n && Array.isArray(n.strokes)) ? n.strokes.filter(s => s.visible !== false) : [];
const visEffects = n => ('effects' in n && Array.isArray(n.effects)) ? n.effects.filter(e => e.visible !== false) : [];
const CONTAINER = new Set(['FRAME', 'GROUP', 'COMPONENT', 'INSTANCE', 'COMPONENT_SET', 'SECTION']);
const hasText = n => n.type === 'TEXT' || kidsOf(n).some(hasText);
const hasImageFill = n => visFills(n).some(f => f.type === 'IMAGE');
// a linear gradient whose stops all have the same colour is drawn as a plain fill
const flat = p => p.type === 'GRADIENT_LINEAR' && p.gradientStops.every(s => col(s.color).join() === col(p.gradientStops[0].color).join() && Math.abs(s.color.a - p.gradientStops[0].color.a) < 1e-3);
const asSolid = p => flat(p) ? { type: 'SOLID', color: p.gradientStops[0].color, opacity: (p.opacity === undefined ? 1 : p.opacity) * p.gradientStops[0].color.a } : p;

function ownNative(n) {
  if ('isMask' in n && n.isMask) return false;
  if ('blendMode' in n && !['NORMAL', 'PASS_THROUGH'].includes(n.blendMode)) return false;
  if ([...visFills(n), ...visStrokes(n)].some(p => p.blendMode && p.blendMode !== 'NORMAL')) return false;
  if (!CONTAINER.has(n.type) && n.type !== 'RECTANGLE' && n.type !== 'ELLIPSE') return false;
  if (n.type === 'ELLIPSE') {
    const a = n.arcData;
    if (a && (a.innerRadius > 0 || Math.abs((a.endingAngle - a.startingAngle) - 2 * Math.PI) > 1e-3)) return false;
    if (Math.abs(n.width - n.height) > 1) return false;
  }
  let paints = 0;
  for (const f of visFills(n)) {
    if (f.type === 'SOLID' || f.type === 'GRADIENT_LINEAR') paints++;
    else if (f.type !== 'IMAGE') return false;
  }
  if (paints > 1) return false;
  const strokes = visStrokes(n);
  if (strokes.length > 1) return false;
  if (strokes.length === 1 && (strokes[0].type !== 'SOLID' || (n.dashPattern && n.dashPattern.length))) return false;
  for (const e of visEffects(n)) if (e.type !== 'DROP_SHADOW' && e.type !== 'INNER_SHADOW') return false;
  return true;
}
const hasOwnVisuals = n => visFills(n).length > 0 || visStrokes(n).length > 0 || visEffects(n).length > 0;
function nonNativeInside(n) {
  if (n.type === 'TEXT') return false;
  if (!ownNative(n)) return true;
  for (const c of kidsOf(n)) if (c.visible !== false && nonNativeInside(c)) return true;
  return false;
}
function cornerOf(n) {
  if (!('cornerRadius' in n)) return 0;
  if (typeof n.cornerRadius === 'number') return n.cornerRadius;
  return ((n.topLeftRadius || 0) + (n.topRightRadius || 0) + (n.bottomLeftRadius || 0) + (n.bottomRightRadius || 0)) / 4;
}
function strokeWeightOf(n) {
  if (typeof n.strokeWeight === 'number') return n.strokeWeight;
  const sides = ['strokeTopWeight', 'strokeRightWeight', 'strokeBottomWeight', 'strokeLeftWeight'].map(k => n[k] || 0);
  return Math.max(...sides);
}
function gradient(p, n) {
  const Ti = inv(p.gradientTransform);
  const s0 = apply(Ti, 0, 0.5), s1 = apply(Ti, 1, 0.5);
  const W = n.width || 1, H = n.height || 1;
  const dx = (s1[0] - s0[0]) * W, dy = (s1[1] - s0[1]) * H;
  const len2 = dx * dx + dy * dy || 1;
  let tmin = Infinity, tmax = -Infinity;
  for (const [x, y] of [[0, 0], [W, 0], [0, H], [W, H]]) {
    const t = ((x - s0[0] * W) * dx + (y - s0[1] * H) * dy) / len2;
    tmin = Math.min(tmin, t); tmax = Math.max(tmax, t);
  }
  const span = (tmax - tmin) || 1;
  const pts = p.gradientStops.map(s => ({ t: (s.position - tmin) / span, c: col(s.color), a: s.color.a * (p.opacity === undefined ? 1 : p.opacity) }));
  const at = t => {
    if (t <= pts[0].t) return pts[0];
    for (let i = 1; i < pts.length; i++) if (t <= pts[i].t) {
      const A = pts[i - 1], B = pts[i], k = (t - A.t) / ((B.t - A.t) || 1);
      return { t, c: A.c.map((v, j) => Math.round(v + (B.c[j] - v) * k)), a: A.a + (B.a - A.a) * k };
    }
    return pts[pts.length - 1];
  };
  const times = [...new Set([0, ...pts.map(q => r2(q.t)).filter(t => t > 0 && t < 1), 1])];
  const keys = times.map(t => { const q = at(t); return [t, ...q.c, r2(1 - q.a)]; });
  return { rot: r2(Math.atan2(dy, dx) * 180 / Math.PI), keys };
}

// Names: PARAMS.rename by id, then "Shadow" / "Text" for a duplicate text stacked under its twin,
// then PARAMS.scoped maps, then the Figma name without spaces.
const RENAME = PARAMS.rename || {};
const SCOPED = PARAMS.scoped || [];
const PAIRS = new Map();
function markPairs(kids) {
  for (let i = 0; i + 1 < kids.length; i++) {
    const a = kids[i], b = kids[i + 1];
    if (a.type === 'TEXT' && b.type === 'TEXT' && a.characters.trim() === b.characters.trim()) {
      const alone = kids.length === 2, base = a.name.replace(/\s+/g, '');
      PAIRS.set(a.id, alone ? 'Shadow' : base + 'Shadow');
      PAIRS.set(b.id, alone ? 'Text' : base);
      i++;
    }
  }
}
function nameOf(node) {
  if (RENAME[node.id]) return RENAME[node.id];
  if (PAIRS.has(node.id)) return PAIRS.get(node.id);
  for (const s of SCOPED) {
    let a = node.parent;
    while (a && !s.roots.includes(a.id)) a = a.parent;
    if (!a) continue;
    const hit = s.map[(node.parent ? node.parent.name : '') + '/' + node.name] || s.map[node.name];
    if (hit) return hit;
  }
  return node.name.replace(/\s+/g, '');
}

// The one solid colour a picture is painted in (fills and strokes, no effects), or null.
function oneColour(node) {
  let colour = null;
  const check = (n, top) => {
    if (!top && n.visible === false) return true;
    if (visEffects(n).length) return false;
    for (const p of [...visFills(n), ...visStrokes(n)].map(asSolid)) {
      if (p.type !== 'SOLID') return false;
      const c = col(p.color).join();
      if (colour === null) colour = c;
      else if (colour !== c) return false;
    }
    return !('children' in n) || n.children.every(c => check(c, false));
  };
  return check(node, true) && colour ? colour.split(',').map(Number) : null;
}
function whiten(n) {
  const white = p => (p.type === 'SOLID' || flat(p)) ? { type: 'SOLID', color: { r: 1, g: 1, b: 1 }, opacity: asSolid(p).opacity === undefined ? 1 : asSolid(p).opacity, visible: p.visible !== false } : p;
  if ('fills' in n && Array.isArray(n.fills)) n.fills = n.fills.map(white);
  if ('strokes' in n && Array.isArray(n.strokes)) n.strokes = n.strokes.map(white);
  if ('children' in n) for (const c of n.children) whiten(c);
}

const root = await figma.getNodeByIdAsync(PARAMS.root);
const ROOTM = root.absoluteTransform;
const SKIP = new Set(PARAMS.skip || []);
const MOVE = PARAMS.move || {};
const CUT = new Set(PARAMS.cut || []);
const BUTTONS = new Set(PARAMS.buttons || []);
const GROUPS = PARAMS.groups || [];
const GROUPED = new Set(GROUPS.flatMap(g => g.members));
const FLATTEN = new Set(PARAMS.flatten || []);
const KEEP = new Set(PARAMS.keep || []);
const MOVED_IN = {}, MOVED_NODES = {};
for (const [id, to] of Object.entries(MOVE)) {
  (MOVED_IN[to] = MOVED_IN[to] || []).push(id);
  MOVED_NODES[id] = await figma.getNodeByIdAsync(id);
}
// layers that must not appear where they sit in Figma (also cut out of pictures that contain them)
const AWAY = new Set([...Object.keys(MOVE), ...CUT, ...SKIP]);
function kidsOf(node) {
  return [
    ...('children' in node ? node.children : []).filter(c => !AWAY.has(c.id)),
    ...(MOVED_IN[node.id] || []).map(id => MOVED_NODES[id]),
  ];
}
const isButton = n => /(btn|button)\d*$/i.test(nameOf(n)) || BUTTONS.has(n.id);
const hasButtonInside = n => kidsOf(n).some(c => isButton(c) || hasButtonInside(c));
const elements = [];
const jobs = [];

function geom(node, parentNode, rect, parentEl) {
  const M = node.absoluteTransform;
  const PM = parentNode ? parentNode.absoluteTransform : ROOTM;
  const [x, y, w, h] = rect || [0, 0, node.width, node.height];
  const c = apply(inv(PM), ...apply(M, x + w / 2, y + h / 2));
  const off = parentEl && parentEl._off ? parentEl._off : [0, 0];
  return { cx: r2(c[0] - off[0]), cy: r2(c[1] - off[1]), w: r2(w), h: r2(h), r: r2(deg(M) - deg(PM)) };
}
// The box of the layers a container holds, in its own coordinates.
function contentBox(node, kids) {
  const Mi = inv(node.absoluteTransform);
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const k of kids) {
    const b = k.visible === false ? null : k.absoluteBoundingBox;
    if (!b) continue;
    for (const [x, y] of [[b.x, b.y], [b.x + b.width, b.y], [b.x, b.y + b.height], [b.x + b.width, b.y + b.height]]) {
      const q = apply(Mi, x, y);
      x0 = Math.min(x0, q[0]); y0 = Math.min(y0, q[1]); x1 = Math.max(x1, q[0]); y1 = Math.max(y1, q[1]);
    }
  }
  return x0 < x1 ? [x0, y0, x1 - x0, y1 - y0] : null;
}
function emit(k, node, parentEl, parentNode, extra) {
  const el = Object.assign({ i: elements.length + 1, p: parentEl ? parentEl.i : 0, k, n: nameOf(node), v: node.visible === false ? 0 : 1 }, extra);
  Object.defineProperty(el, '_node', { value: node, enumerable: false });
  Object.defineProperty(el, '_parent', { value: parentNode, enumerable: false });
  Object.defineProperty(el, '_parentEl', { value: parentEl, enumerable: false });
  elements.push(el);
  return el;
}
function nativeStyle(n) {
  const s = {};
  const op = 'opacity' in n ? n.opacity : 1;
  const fills = visFills(n).map(asSolid);
  const paint = fills.find(f => f.type === 'SOLID' || f.type === 'GRADIENT_LINEAR');
  const image = fills.find(f => f.type === 'IMAGE');
  if (paint && !image) {
    if (paint.type === 'SOLID') s.bg = [...col(paint.color), r2(1 - (paint.opacity === undefined ? 1 : paint.opacity) * op)];
    else { s.grad = gradient(paint, n); s.bg = [255, 255, 255, r2(1 - op)]; }
  }
  if (image) s.imgT = r2(1 - op * (image.opacity === undefined ? 1 : image.opacity));
  const st = visStrokes(n).map(asSolid)[0];
  if (st) s.stroke = [...col(st.color), r2(1 - (st.opacity === undefined ? 1 : st.opacity) * op), r2(strokeWeightOf(n)), n.strokeAlign === 'INSIDE' ? 'I' : n.strokeAlign === 'CENTER' ? 'C' : 'O'];
  if (n.type === 'ELLIPSE') s.corner = -1;
  else { const rad = cornerOf(n); if (rad > 0) s.corner = r2(rad); }
  const fx = visEffects(n).filter(e => e.type === 'DROP_SHADOW' || e.type === 'INNER_SHADOW');
  if (fx.length) s.shadows = fx.map(e => [r2(e.offset.x), r2(e.offset.y), r2(e.radius || 0), r2(e.spread || 0), ...col(e.color), r2(1 - e.color.a * op), e.type === 'INNER_SHADOW' ? 1 : 0]);
  if ('clipsContent' in n && n.clipsContent) s.clip = 1;
  if (op < 0.999 && !s.bg && !image && CONTAINER.has(n.type)) s.op = r2(op);
  return s;
}
function emitText(n, parentEl, parentNode) {
  const segs = n.getStyledTextSegments(['fontName', 'fontSize', 'fills', 'textCase']);
  const f0 = segs[0];
  const fam = f0.fontName.family, style = f0.fontName.style;
  const font = /fredoka/i.test(fam) ? 'FredokaOne' : /montserrat/i.test(fam) ? 'Montserrat:' + style : 'Other:' + fam + ':' + style;
  const factor = /fredoka/i.test(fam) ? 1.155 : /montserrat/i.test(fam) ? 1.219 : 1.2;
  const size = f0.fontSize, ts = r2(size * factor), op = n.opacity;
  const cased = (s, tc) => tc === 'UPPER' ? s.toUpperCase() : tc === 'LOWER' ? s.toLowerCase() : tc === 'TITLE' ? s.replace(/(^|\s)(\S)/g, (m, a, b) => a + b.toUpperCase()) : s;
  const solid = fills => fills.filter(f => f.visible !== false).map(asSolid)[0];
  const first = solid(f0.fills);
  const x = {};
  if (first && first.type === 'SOLID') x.color = [...col(first.color), r2(1 - (first.opacity === undefined ? 1 : first.opacity) * op)];
  else if (first && first.type === 'GRADIENT_LINEAR') { x.grad = gradient(first, n); x.color = [255, 255, 255, r2(1 - op)]; }
  else x.color = [255, 255, 255, r2(1 - op)];
  const multiColour = segs.length > 1 && segs.some(s => { const f = solid(s.fills); return !f || !first || f.type !== 'SOLID' || first.type !== 'SOLID' || col(f.color).join() !== col(first.color).join(); });
  const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  if (multiColour) {
    x.rich = 1;
    x.t = segs.map(s => { const f = solid(s.fills); const c = f && f.type === 'SOLID' ? col(f.color) : [255, 255, 255]; return '<font color="rgb(' + c.join(',') + ')">' + esc(cased(s.characters, s.textCase)) + '</font>'; }).join('');
  } else x.t = segs.map(s => cased(s.characters, s.textCase)).join('');
  const st = visStrokes(n).map(asSolid)[0];
  if (st && st.type === 'SOLID') x.tstroke = [...col(st.color), r2(1 - (st.opacity === undefined ? 1 : st.opacity) * op), r2(strokeWeightOf(n) * (n.strokeAlign === 'CENTER' ? 0.5 : n.strokeAlign === 'INSIDE' ? 0 : 1))];
  const ds = visEffects(n).find(e => e.type === 'DROP_SHADOW');
  if (ds) x.tshadow = [r2(ds.offset.x), r2(ds.offset.y), ...col(ds.color), r2(1 - ds.color.a * op)];
  const lh = (n.lineHeight && n.lineHeight.unit === 'PIXELS') ? n.lineHeight.value : (n.lineHeight && n.lineHeight.unit === 'PERCENT') ? size * n.lineHeight.value / 100 : size * 1.21;
  const multi = /\n/.test(n.characters) || n.height > lh * 1.9; // two lines need about 2 line heights
  const align = n.textAlignHorizontal;
  let rect;
  if (multi) rect = [0, 0, n.width, n.height];
  else {
    const w = n.width * 1.06 + 4;
    const left = align === 'LEFT' ? 0 : align === 'RIGHT' ? n.width - w : (n.width - w) / 2;
    const va = n.textAlignVertical;
    // "vertical trim: cap height" boxes only span cap top to baseline: the line sits centred on the box
    const trimmed = n.leadingTrim === 'CAP_HEIGHT';
    const cy = trimmed ? n.height / 2 : va === 'TOP' ? lh / 2 : va === 'BOTTOM' ? n.height - lh / 2 : n.height / 2;
    rect = [left, cy - ts / 2, w, ts];
  }
  emit('T', n, parentEl, parentNode, Object.assign(geom(n, parentNode, rect, parentEl), { font, ts, ax: align === 'LEFT' ? 'L' : align === 'RIGHT' ? 'R' : 'C', multi: multi ? 1 : 0 }, x));
}
// The first non-normal blend mode drawn inside a picture (node or paint), or null.
function blendOf(n, top) {
  if (!top && n.visible === false) return null;
  if ('isMask' in n && n.isMask) return null;
  if ('blendMode' in n && !['NORMAL', 'PASS_THROUGH'].includes(n.blendMode)) return n.blendMode;
  for (const p of [...visFills(n), ...visStrokes(n)]) if (p.blendMode && p.blendMode !== 'NORMAL') return p.blendMode;
  for (const c of kidsOf(n)) { const b = blendOf(c, false); if (b) return b; }
  return null;
}
// An image-fill part: fill="<first 8 hex of the imageHash>:<FILL|FIT|SHEET>". prepare.py uses the full-size source image
// (download_assets rawImages, file name = SHA-1 = imageHash) for FILL / FIT; SHEET = use the sheet export (tiled,
// cropped, rotated or filtered images that the source file alone doesn't reproduce).
function fillTag(n) {
  const f = visFills(n).find(p => p.type === 'IMAGE');
  if (!f || !f.imageHash) return null;
  const plainFilters = !f.filters || Object.values(f.filters).every(v => !v);
  const mode = (f.scaleMode === 'FILL' || f.scaleMode === 'FIT') && plainFilters && !f.rotation ? f.scaleMode : 'SHEET';
  return f.imageHash.slice(0, 8) + ':' + mode;
}
function rasterJob(node, parentEl, parentNode, hide) {
  const el = emit('L', node, parentEl, parentNode, { imgT: r2(1 - ('opacity' in node ? node.opacity : 1)) });
  const blend = blendOf(node, true);
  if (blend) el.blend = blend;
  const tint = PARAMS.tint && hide.length === 0 && !blend ? oneColour(node) : null;
  if (tint) el.tint = tint;
  jobs.push({ el, node, mode: 'raster', hide, tint });
}
function visit(node, parentEl, parentNode) {
  if (SKIP.has(node.id)) return;
  if (node.type === 'TEXT') return emitText(node, parentEl, parentNode);
  if (node.name === 'Backdrop' && Math.abs(node.width - 1920) < 2 && Math.abs(node.height - 1080) < 2) {
    emit('D', node, parentEl, parentNode, geom(node, parentNode, undefined, parentEl));
    return;
  }
  if (FLATTEN.has(node.id)) { // a container with one picture of the artwork and the texts on top
    const btn = /(btn|button)\d*$/i.test(nameOf(node)) || BUTTONS.has(node.id);
    const el = emit(btn ? 'B' : 'F', node, parentEl, parentNode, geom(node, parentNode, undefined, parentEl));
    // texts, and any layer `move`d into it (an icon), stay their own parts on top of the Art
    const movedIn = new Set(MOVED_IN[node.id] || []);
    const textKids = kidsOf(node).filter(c => hasText(c) || movedIn.has(c.id));
    const art = emit('L', node, el, node, { imgT: 0 });
    art.n = 'Art';
    jobs.push({ el: art, node, mode: 'raster', hide: textKids.map(c => c.id), tint: null });
    markPairs(textKids);
    for (const c of textKids) visit(c, el, node);
    return;
  }
  const kids = kidsOf(node);
  const native = ownNative(node);
  const text = hasText(node);
  if (native && CONTAINER.has(node.type)) {
    const btn = isButton(node);
    const states = kids.some(c => /^state/i.test(c.name));
    // a plain holder of non-native art becomes one picture, unless it holds buttons (a grid of slots)
    if (!text && !btn && !states && !KEEP.has(node.id) && !hasOwnVisuals(node) && !hasButtonInside(node) && nonNativeInside(node)) return rasterJob(node, parentEl, parentNode, []);
    const image = hasImageFill(node);
    const plain = !btn && !image && !hasOwnVisuals(node) && !('clipsContent' in node && node.clipsContent);
    const box = plain ? contentBox(node, kids) : null;
    const el = emit(btn ? 'B' : image ? 'L' : 'F', node, parentEl, parentNode, Object.assign(geom(node, parentNode, box || undefined, parentEl), nativeStyle(node)));
    if (box) Object.defineProperty(el, '_off', { value: [box[0], box[1]], enumerable: false });
    if (image) { const tag = fillTag(node); if (tag) el.fill = tag; jobs.push({ el, node, mode: 'fill' }); }
    markPairs(kids);
    for (const c of kids) visit(c, el, node);
    return;
  }
  if (native) {
    const image = hasImageFill(node);
    const el = emit(image ? 'L' : 'F', node, parentEl, parentNode, Object.assign(geom(node, parentNode, undefined, parentEl), nativeStyle(node)));
    if (image) { const tag = fillTag(node); if (tag) el.fill = tag; jobs.push({ el, node, mode: 'fill' }); }
    return;
  }
  if (!text) return rasterJob(node, parentEl, parentNode, []);
  const raw = 'children' in node ? node.children : [];
  const textKids = kids.filter(c => hasText(c));
  rasterJob(node, parentEl, parentNode, raw.filter(c => hasText(c)).map(c => c.id));
  markPairs(textKids);
  for (const c of textKids) visit(c, parentEl, parentNode);
}
markPairs(kidsOf(root));
for (const c of kidsOf(root)) if (!GROUPED.has(c.id)) visit(c, null, root);
for (const id of PARAMS.extra || []) if (!GROUPED.has(id)) visit(await figma.getNodeByIdAsync(id), null, root);
const GROUP_EL = {};
for (const g of GROUPS) { // a section that is not a layer in Figma: sized to its members
  const members = [], boxNodes = [];
  for (const id of g.members) members.push(await figma.getNodeByIdAsync(id));
  for (const id of g.boxAlso || []) boxNodes.push(await figma.getNodeByIdAsync(id));
  const box = contentBox(root, [...members, ...boxNodes]);
  const parentG = g.parent ? GROUP_EL[g.parent] : null;
  const off = parentG ? parentG._off : [0, 0];
  const el = emit('F', root, parentG, root, { cx: r2(box[0] + box[2] / 2 - off[0]), cy: r2(box[1] + box[3] / 2 - off[1]), w: r2(box[2]), h: r2(box[3]), r: 0 });
  el.n = g.name;
  Object.defineProperty(el, '_off', { value: [box[0], box[1]], enumerable: false });
  GROUP_EL[g.name] = el;
  markPairs(members);
  for (const m of members) visit(m, el, root);
}


// PARAMS.dedupe (shop2-import 2026-11-11): identical pictures share one sheet slot + key.
const hashStr = s => { let h = 0; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0; return h.toString(36); };
const mul = (A, B) => [[A[0][0] * B[0][0] + A[0][1] * B[1][0], A[0][0] * B[0][1] + A[0][1] * B[1][1], A[0][0] * B[0][2] + A[0][1] * B[1][2] + A[0][2]],
  [A[1][0] * B[0][0] + A[1][1] * B[1][0], A[1][0] * B[0][1] + A[1][1] * B[1][1], A[1][0] * B[0][2] + A[1][1] * B[1][2] + A[1][2]]];
function paintSig(p, tint) {
  const o = [p.type, r2(p.opacity === undefined ? 1 : p.opacity), p.blendMode || ''];
  if (p.type === 'SOLID') { if (!tint) o.push(col(p.color).join()); }
  else if (p.type === 'IMAGE') o.push(p.imageHash, p.scaleMode, JSON.stringify(p.imageTransform || null), p.scalingFactor, p.rotation, JSON.stringify(p.filters || null));
  else if (p.gradientStops) o.push(JSON.stringify(p.gradientStops.map(s => [r2(s.position), col(s.color).join(), r2(s.color.a)])), JSON.stringify(p.gradientTransform.map(r => r.map(r2))));
  return o.join(':');
}
function sigOf(job) {
  const drop = new Set([...(job.hide || []), ...AWAY]);
  const T0 = inv(job.node.absoluteTransform);
  const parts = [job.mode, job.tint ? 'T' : 'C'];
  const walk = (n, top) => {
    if (!top && (n.visible === false || drop.has(n.id))) return;
    const s = [n.type, r2(n.width), r2(n.height)];
    if (!top) s.push(mul(T0, n.absoluteTransform).flat().map(v => Math.round(v * 20) / 20).join(','), 'opacity' in n ? r2(n.opacity) : 1);
    if ('isMask' in n && n.isMask) s.push('mask' + (n.maskType || ''));
    if ('blendMode' in n) s.push(n.blendMode);
    if ('fills' in n && Array.isArray(n.fills)) s.push(visFills(n).map(p => paintSig(p, job.tint)).join('|'));
    if (job.mode !== 'fill') {
      if ('strokes' in n && Array.isArray(n.strokes)) s.push(visStrokes(n).map(p => paintSig(p, job.tint)).join('|') + '/' + (typeof n.strokeWeight === 'number' ? n.strokeWeight : 'mx') + (n.strokeAlign || ''));
      if ('effects' in n) s.push(JSON.stringify(visEffects(n).map(e => [e.type, e.radius, e.spread, e.offset, e.color && col(e.color).join(), e.color && r2(e.color.a)])));
      if ('vectorPaths' in n) { try { s.push(hashStr(JSON.stringify(n.vectorPaths))); } catch (err) { s.push('vp' + n.id); } }
      if (n.type === 'BOOLEAN_OPERATION') s.push(n.booleanOperation);
      if ('cornerRadius' in n) s.push(typeof n.cornerRadius === 'number' ? n.cornerRadius : [n.topLeftRadius, n.topRightRadius, n.bottomLeftRadius, n.bottomRightRadius].join());
      if (n.type === 'ELLIPSE') s.push(JSON.stringify(n.arcData));
      if (n.type === 'TEXT') s.push(n.characters + JSON.stringify(n.fontName) + String(n.fontSize));
      if ('clipsContent' in n) s.push(n.clipsContent ? 'clip' : '');
    }
    parts.push(s.join(';'));
    if (job.mode !== 'fill' && 'children' in n) for (const c of n.children) walk(c, false);
  };
  walk(job.node, true);
  return parts.join('\n');
}
const UNIQUE = [];            // canonical job per sheet slot
if (PARAMS.dedupe) {
  const seen = new Map();
  for (const job of jobs) {
    const sig = sigOf(job);
    if (seen.has(sig)) job.dupOf = seen.get(sig);
    else { seen.set(sig, job); job.slot = UNIQUE.length; UNIQUE.push(job); }
  }
} else jobs.forEach(job => { job.slot = UNIQUE.length; UNIQUE.push(job); });

if (PARAMS.mode === 'tree') {
  const depth = e => e.p ? depth(elements[e.p - 1]) + 1 : 0;
  const KIND = { F: 'Frame', B: 'ImageButton', L: 'ImageLabel', T: 'TextLabel', D: 'Backdrop' };
  return { elements: elements.length, pictures: jobs.length, unique: UNIQUE.length, tree: elements.map(e => '  '.repeat(depth(e)) + e.n + '  ' + KIND[e.k] +
    ' ' + Math.round(e.w === undefined ? e._node.width : e.w) + 'x' + Math.round(e.h === undefined ? e._node.height : e.h) + (e.t ? ' "' + e.t.slice(0, 24) + '"' : '') + (e.blend ? ' [' + e.blend + ']' : '') + (e.fill ? ' {' + e.fill + '}' : '') +
    (e.v === 0 ? ' [hidden]' : '')).join('\n') };
}
// Sprite sheet. Mode "sheet" (default) lays the pictures out on a new TEMP page; mode "plan" reads
// them back from PARAMS.sheet (read-only) so the element list can be fetched in chunks (from / to).
// PARAMS.replaceIf: child names of an earlier sheet of this import, whose TEMP page is removed first.
let temp, sheet;
const removed = [];
if (PARAMS.mode === 'plan') {
  sheet = await figma.getNodeByIdAsync(PARAMS.sheet);
  temp = sheet.parent;
  await figma.setCurrentPageAsync(temp);
} else {
  if (PARAMS.replaceIf) {
    for (const page of figma.root.children.filter(p => p.name === 'TEMP import sheet (delete me)')) {
      await page.loadAsync();
      const old = page.children.length === 1 ? page.children[0] : null;
      if (old && old.name === 'Sheet' && 'children' in old && old.children.map(c => c.name).join('|') === PARAMS.replaceIf.join('|')) {
        removed.push(page.id);
        page.remove();
      }
    }
  }
  temp = figma.createPage();
  temp.name = 'TEMP import sheet (delete me)';
  temp.backgrounds = [{ type: 'SOLID', color: { r: 0, g: 0, b: 0 }, opacity: 0 }];
  await figma.setCurrentPageAsync(temp);
  sheet = figma.createFrame();
  sheet.name = 'Sheet';
  sheet.fills = [];
  sheet.clipsContent = false; // a clipping frame would also clip the render bounds measured below
  temp.appendChild(sheet);
}
const PAD = PARAMS.pad || 8, MAXW = PARAMS.sheetWidth || 1900;
let cx = 0, cy = 0, rowH = 0, maxX = 0;
const rects = [];
const sb = sheet.absoluteBoundingBox;
UNIQUE.forEach((job, index) => {
  const key = 'R' + (index + 1);
  job.el.img = key;
  if (PARAMS.mode === 'plan') {
    const clone = sheet.children[index];
    const box = clone.absoluteBoundingBox, rb = clone.absoluteRenderBounds || box;
    const rw = Math.ceil(rb.width) + 2, rh = Math.ceil(rb.height) + 2;
    // an image fill is cut to exactly its node (the element has the node's size; a 1 px margin shrank icons)
    if (job.mode === 'fill') rects.push([key, r2(box.x - sb.x), r2(box.y - sb.y), r2(box.width), r2(box.height)].join(' '));
    else rects.push([key, r2(rb.x - sb.x - 1), r2(rb.y - sb.y - 1), rw, rh].join(' '));
    if (job.mode === 'raster') Object.assign(job.el, geom(job.node, job.el._parent, [rb.x - box.x - 1, rb.y - box.y - 1, rw, rh], job.el._parentEl));
    job.inNode = [rb.x - box.x - 1, rb.y - box.y - 1, rw, rh];
    return;
  }
  let clone = job.node.clone();
  if (clone.type === 'INSTANCE') clone = clone.detachInstance();
  sheet.appendChild(clone);
  if ('constraints' in clone) clone.constraints = { horizontal: 'MIN', vertical: 'MIN' }; // the sheet's resize must not move it
  clone.rotation = 0;
  clone.visible = true;
  if ('opacity' in clone) clone.opacity = 1;
  if (job.mode === 'fill') {
    if ('children' in clone) for (const c of [...clone.children]) c.remove();
    if ('strokes' in clone) clone.strokes = [];
    if ('effects' in clone) clone.effects = [];
    clone.fills = clone.fills.map(f => Object.assign({}, f, { opacity: 1 }));
  } else {
    const drop = new Set([...job.hide, ...AWAY]);
    const pairs = (o, c, out) => { out.push([o, c]); if ('children' in o) o.children.forEach((k, i) => pairs(k, c.children[i], out)); return out; };
    for (const [o, c] of pairs(job.node, clone, []).slice(1)) if (drop.has(o.id) && !c.removed) c.remove();
  }
  if (job.tint) whiten(clone);
  clone.x = 0; clone.y = 0;
  const box = clone.absoluteBoundingBox, rb = clone.absoluteRenderBounds || box;
  const off = [rb.x - box.x, rb.y - box.y];
  const rw = Math.ceil(rb.width) + 2, rh = Math.ceil(rb.height) + 2;
  if (cx > 0 && cx + rw > MAXW) { cx = 0; cy += rowH + PAD; rowH = 0; }
  clone.x = cx + 1 - off[0];
  clone.y = cy + 1 - off[1];
  // a group whose masked layers stick out may land elsewhere: move it until it renders in its slot
  for (let pass = 0; pass < 3; pass++) {
    const r = clone.absoluteRenderBounds;
    if (!r) break;
    const dx = (sb.x + cx + 1) - r.x, dy = (sb.y + cy + 1) - r.y;
    if (Math.abs(dx) < 0.3 && Math.abs(dy) < 0.3) break;
    clone.x += dx; clone.y += dy;
  }
  // an image fill is cut to exactly its node (the element has the node's size; a 1 px margin shrank icons)
  if (job.mode === 'fill') rects.push([key, cx + 1, cy + 1, r2(clone.width), r2(clone.height)].join(' '));
  else rects.push([key, cx, cy, rw, rh].join(' '));
  const inNode = [off[0] - 1, off[1] - 1, rw, rh];
  if (job.mode === 'raster') Object.assign(job.el, geom(job.node, job.el._parent, inNode, job.el._parentEl));
  job.inNode = inNode;
  cx += rw + PAD; rowH = Math.max(rowH, rh); maxX = Math.max(maxX, cx);
});
for (const job of jobs) if (job.dupOf) {
  const c = job.dupOf;
  job.el.img = c.el.img;
  if (job.mode === 'raster' && c.inNode) Object.assign(job.el, geom(job.node, job.el._parent, c.inNode, job.el._parentEl));
}
if (PARAMS.mode !== 'plan') {
  sheet.resizeWithoutConstraints(Math.max(1, maxX), Math.max(1, cy + rowH)); // resize() would apply the clones' constraints
  sheet.clipsContent = true;
}

function lua(v) {
  if (v === null || v === undefined) return 'nil';
  if (typeof v === 'number') return String(v);
  if (typeof v === 'string') return JSON.stringify(v).replace(/\\u([0-9a-fA-F]{4})/g, '\\u{$1}');
  if (Array.isArray(v)) return '{' + v.map(lua).join(',') + '}';
  return '{' + Object.keys(v).map(k => k + '=' + lua(v[k])).join(',') + '}';
}
// Defaults are left out (builder.lua fills them in): v=1, r=0, imgT=0, multi=0, font FredokaOne,
// ax C, white text, the white base under a gradient. Geometry is rounded to 0.1 px.
const GEOM = new Set(['cx', 'cy', 'w', 'h', 'ts', 'r']);
function compact(e) {
  const o = {};
  for (const k of Object.keys(e)) {
    const v = e[k];
    if ((k === 'v' && v === 1) || (k === 'r' && Math.abs(v) < 0.05) || (k === 'imgT' && v === 0) || (k === 'multi' && v === 0) || (k === 'font' && v === 'FredokaOne') || (k === 'ax' && v === 'C')) continue;
    if (k === 'color' && e.k === 'T' && v.join() === '255,255,255,0') continue;
    if (k === 'bg' && e.grad && v.join() === '255,255,255,0') continue;
    o[k] = GEOM.has(k) ? Math.round(v * 10) / 10 : v;
  }
  return o;
}
const lo = PARAMS.from || 1, hi = Math.min(PARAMS.to || elements.length, elements.length);
let stored = null;
if (PARAMS.store) {
  const all = elements.map(e => lua(compact(e))).join(',\n');
  for (const old of temp.children.filter(c => c.name.startsWith('{i=1,'))) old.remove();
  const holder = figma.createFrame();
  holder.resize(1, 1);
  holder.visible = false;
  temp.appendChild(holder);
  holder.x = -100;
  holder.name = all;
  let h = 0;
  for (let i = 0; i < all.length; i++) h = (h * 31 + all.charCodeAt(i)) >>> 0;
  stored = { id: holder.id, len: all.length, hash: h, check: holder.name.length === all.length };
}
const meta = { pictures: jobs.length, unique: UNIQUE.length, elements: elements.length, sheet: { id: sheet.id, w: sheet.width, h: sheet.height }, rects: rects.join(';'), temp: temp.id, stored };
if (PARAMS.mode !== 'plan') Object.assign(meta, { removed, createdNodeIds: [temp.id, sheet.id] });
if (PARAMS.mode === 'plan' || PARAMS.from) Object.assign(meta, { from: lo, to: hi, plan: elements.filter(e => e.i >= lo && e.i <= hi).map(e => lua(compact(e))).join(',\n') });
return meta;
