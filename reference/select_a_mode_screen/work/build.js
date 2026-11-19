// Select A Mode board build (filled by scripts/fill.py -> work/build.js). Board origin X0,Y0 on InkShot 863:146.
const G = {"art": {"frame_box": [372, 422, 758, 947], "board_box": [357.12, 286.08000000000004, 370.55999999999995, 504.0]}, "quad": [[366.048, 297.6], [716.64, 287.04], [725.088, 769.152], [358.56, 787.584]], "frame": [[346.08, 272.16], [542.88, 276.48], [739.68, 272.16], [736.896, 332.16], [736.896, 808.32], [349.056, 808.32], [349.056, 332.16]], "card_dx": [0.0, 419.52, 840.0], "avatar_box": [40.32, 927.36, 89.28, 89.28], "crown": [[84.1152, 917.8751999999998], [86.7648, 917.8751999999998], [87.9552, 919.0848000000001], [87.2448, 922.9248000000001], [93.00479999999999, 937.5551999999999], [93.00479999999999, 942.1248], [59.8848, 955.0848000000001], [45.715199999999996, 958.9248000000001], [43.3152, 954.6048000000001], [37.5552, 936.5951999999999], [39.7248, 936.1151999999998], [49.5552, 939.9551999999999], [52.6848, 939.7248000000001], [55.5648, 936.8448000000001], [57.715199999999996, 929.8751999999998], [60.8448, 924.8448000000001], [70.6752, 930.3551999999999], [75.2448, 931.3151999999999], [79.56479999999999, 928.2048000000001], [83.8848, 918.1248]], "frameBox": [346.08, 272.16, 393.59999999999997, 536.1600000000001], "title": [346.56, 176.64, 476.15999999999997, 53.76], "labels": [[469.44, 489.6, 145.92, 69.12], [880.3199999999999, 488.64, 168.95999999999998, 71.03999999999999], [1295.04, 488.64, 175.68, 71.03999999999999]], "div": [344.64, 253.92, 1100.1599999999999], "close": [1480.32, 163.2, 99.84, 92.16], "htTop": [357.12, 286.08000000000004, 370.55999999999995, 80.0], "htBot": [357.12, 694.08, 370.55999999999995, 96.0], "plusPlate": [56.64, 850.56, 57.599999999999994, 54.72], "plusC": [84.96, 877.92], "plusArm": 8.8, "plusLen": 24.0, "avFrame": [32.64, 919.68, 104.64, 104.64], "gridO": [-59.432437288976985, -489.55336545461813], "gridScale": 0.44405333333333336, "gradT": [[-0.6625000000000001, 1.16015625, -0.18656249999999996], [2.0625, 0.37265625, -0.717578125]]};
const X0 = -2068, Y0 = -6045, W = 1920, H = 1080, BOT = 33.6;   // BOT: bottom-anchored parts sit 33.6 lower than the centred band
const page = await figma.getNodeByIdAsync('863:146');
await figma.setCurrentPageAsync(page);
// overlap check (other sessions place boards at the same time)
const hits = page.children.filter(n => n.visible !== false && n.x < X0 + W + 20 && n.x + n.width > X0 - 20 && n.y < Y0 + H + 20 && n.y + n.height > Y0 - 20).map(n => [n.id, n.name]);
if (hits.length) throw new Error('spot taken: ' + JSON.stringify(hits));
await Promise.all([figma.loadFontAsync({family: 'Luckiest Guy', style: 'Regular'}), figma.loadFontAsync({family: 'Titan One', style: 'Regular'}),
  figma.loadFontAsync({family: 'Montserrat', style: 'SemiBold'})]);
const created = [];
const hex = h => ({r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255});
const solid = (h, o = 1) => [{type: 'SOLID', color: hex(h), opacity: o}];
const PH = solid('#808080', 0.5);   // placeholder until the image upload
function rect(name, x, y, w, h, fills) { const r = figma.createRectangle(); page.appendChild(r); r.name = name; r.resize(w, h); r.x = X0 + x; r.y = Y0 + y; r.fills = fills; created.push(r.id); return r; }
function vec(name, pts, fills) {
  const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]); const mx = Math.min(...xs), my = Math.min(...ys);
  const v = figma.createVector(); page.appendChild(v); v.name = name;
  v.vectorPaths = [{windingRule: 'NONZERO', data: 'M ' + pts.map(p => (p[0] - mx).toFixed(2) + ' ' + (p[1] - my).toFixed(2)).join(' L ') + ' Z'}];
  v.x = X0 + mx; v.y = Y0 + my; v.fills = fills; v.strokes = []; created.push(v.id); return v;
}
function grp(name, nodes) { const g = figma.group(nodes, page); g.name = name; created.push(g.id); return g; }
async function fitText(name, chars, family, box, opts = {}) {
  // box = [x, y, w, h] of the measured glyph ink (board px). Fits size by height, letter spacing by width.
  const t = figma.createText(); page.appendChild(t); t.name = name; t.fontName = {family, style: 'Regular'};
  t.characters = chars; t.fills = solid(opts.color || '#FFFFFF'); t.textAutoResize = 'WIDTH_AND_HEIGHT';
  t.fontSize = 100; t.letterSpacing = {unit: 'PIXELS', value: 0};
  let rb = t.absoluteRenderBounds; const s = 100 * box[3] / rb.height; t.fontSize = s;
  rb = t.absoluteRenderBounds; const n = chars.length - 1;
  if (opts.fitWidth !== false && n > 0) t.letterSpacing = {unit: 'PIXELS', value: (box[2] - rb.width) / n};
  rb = t.absoluteRenderBounds;
  t.x += (X0 + box[0]) - rb.x; t.y += (Y0 + box[1]) - rb.y;
  rb = t.absoluteRenderBounds; created.push(t.id);
  return {t, fit: [+(rb.x - X0).toFixed(1), +(rb.y - Y0).toFixed(1), +rb.width.toFixed(1), +rb.height.toFixed(1), +s.toFixed(2), +t.letterSpacing.value.toFixed(2)]};
}
const fits = {};
// ---- base ----
const screenMask = rect('Screen Mask', 0, 0, W, H, solid('#000000'));
const gameView = rect('Game View (Preview Only · blurred lobby, not UI)', 0, 0, W, H, PH);
// ---- square overlay: clone of the Tasks board's (ui-resources Checkerboard Alt grid), re-phased to this frame ----
const ov = (await figma.getNodeByIdAsync('2176:42')).clone(); page.appendChild(ov); created.push(ov.id);
const grid = ov.children.find(n => n.isMask), colour = ov.children.find(n => !n.isMask);
{ const c = Math.cos(11 * Math.PI / 180), s = Math.sin(11 * Math.PI / 180);
  grid.relativeTransform = [[c, -s, X0 + G.gridO[0]], [s, c, Y0 + G.gridO[1]]];
  const f = JSON.parse(JSON.stringify(grid.fills)); f[0].scalingFactor = G.gridScale; grid.fills = f;
  colour.relativeTransform = [[1, 0, X0], [0, 1, Y0]];
  const cf = JSON.parse(JSON.stringify(colour.fills)); cf[0].gradientTransform = G.gradT; colour.fills = cf; }
ov.name = 'Square Overlay (ui-resources)';
// ---- header ----
const title = await fitText('Title', 'SELECT A MODE', 'Luckiest Guy', G.title);
fits.title = title.fit;
title.t.effects = [{type: 'DROP_SHADOW', color: {r: 0.09, g: 0.06, b: 0.06, a: 0.55}, offset: {x: 4, y: 5}, radius: 2, spread: 0, visible: true, blendMode: 'NORMAL', showShadowBehindNode: false}];
const div = figma.createVector(); page.appendChild(div); div.name = 'Divider (dashed)';
div.vectorPaths = [{windingRule: 'NONE', data: 'M 0 0 L ' + G.div[2].toFixed(2) + ' 0'}];
div.x = X0 + G.div[0]; div.y = Y0 + G.div[1]; div.strokes = solid('#00051B', 0.22); div.strokeWeight = 7.5; div.strokeCap = 'NONE';
div.dashPattern = [33.6, 4.4]; created.push(div.id);
const header = grp('Header', [div, title.t]);
// ---- mode cards ----
const tg = await figma.getNodeByIdAsync('2176:46');
const grainSrc = tg.findOne(n => 'fills' in n && Array.isArray(n.fills) && n.fills.some(f => f.type === 'IMAGE'));
const grainFill = JSON.parse(JSON.stringify(grainSrc.fills.find(f => f.type === 'IMAGE')));
const cards = [], cardIds = {};
const labels = ['1v1', '2v2', '4v4'];
for (let i = 0; i < 3; i++) {
  const dx = G.card_dx[i]; const sh = pts => pts.map(p => [p[0] + dx, p[1]]);
  const frame = vec('Frame', sh(G.frame), solid('#00051B'));
  const gm = vec('Grain Mask', sh(G.frame), solid('#000000'));
  const fr = G.frameBox; const gr = rect('Grain (ui-resources · Scratch texture)', fr[0] + dx, fr[1], fr[2], fr[3], [Object.assign({}, grainFill, {opacity: 1})]);
  gr.opacity = 0.05;
  const grain = grp('Frame Grain (ui-resources)', [gm, gr]);
  const am = vec('Art Mask', sh(G.quad), solid('#000000'));
  const ab = G.art.board_box; const art = rect('Key Art (placeholder · reference crop)', ab[0] + dx, ab[1], ab[2], ab[3], PH);
  const ht = rect('Halftone Top (ui-resources · Halftone by Sinister)', G.htTop[0] + dx, G.htTop[1], G.htTop[2], G.htTop[3], PH); ht.opacity = 0.35;
  const hb = rect('Halftone Bottom (ui-resources · Halftone by Sinister)', G.htBot[0] + dx, G.htBot[1], G.htBot[2], G.htBot[3], PH); hb.opacity = 0.5;
  const keyArt = grp('Key Art', [am, art, ht, hb]);
  const lab = await fitText('Mode Label', labels[i], 'Luckiest Guy', G.labels[i]);
  fits['label' + i] = lab.fit;
  lab.t.effects = [{type: 'DROP_SHADOW', color: {r: 0, g: 0, b: 0, a: 0.7}, offset: {x: 3, y: 4}, radius: 4, spread: 0, visible: true, blendMode: 'NORMAL', showShadowBehindNode: false}];
  const card = grp('Card · ' + labels[i], [frame, grain, keyArt, lab.t]);
  gm.isMask = true; am.isMask = true;
  cards.push(card); cardIds[labels[i]] = {card: card.id, art: art.id, ht: ht.id, hb: hb.id, label: lab.t.id};
}
const modeCards = grp('Mode Cards', cards);
// ---- close button: clone of the Tasks board's, scaled to this frame ----
const close = (await figma.getNodeByIdAsync('2176:304')).clone(); page.appendChild(close); created.push(close.id);
close.rescale(G.close[2] / close.width);
close.x = X0 + G.close[0]; close.y = Y0 + G.close[1] + (G.close[3] - close.height) / 2;
// ---- party (bottom-left, bottom-anchored) ----
const pp = G.plusPlate;
const pShadow = rect('Shadow', pp[0] + 4.5, pp[1] + BOT + 4.5, pp[2], pp[3], solid('#000000', 0.26));
const pPlate = rect('Plate', pp[0], pp[1] + BOT, pp[2], pp[3], solid('#F4F3F3'));
const dMask = rect('Dots Fade (mask)', pp[0], pp[1] + BOT, pp[2], pp[3], [{type: 'GRADIENT_LINEAR', gradientStops: [{position: 0, color: {r: 1, g: 1, b: 1, a: 0}}, {position: 0.45, color: {r: 1, g: 1, b: 1, a: 0.15}}, {position: 1, color: {r: 1, g: 1, b: 1, a: 1}}], gradientTransform: [[0, 1, 0], [-1, 0, 1]]}]);
const dots = rect('Dots (ui-resources · Halftone by Sinister)', pp[0], pp[1] + BOT, pp[2], pp[3], PH);
const dotsG = grp('Dots (ui-resources)', [dMask, dots]);
const pc = G.plusC, pa = G.plusArm / 2, pl = G.plusLen / 2;
const plus = vec('Plus', [[pc[0] - pa, pc[1] - pl], [pc[0] + pa, pc[1] - pl], [pc[0] + pa, pc[1] - pa], [pc[0] + pl, pc[1] - pa], [pc[0] + pl, pc[1] + pa], [pc[0] + pa, pc[1] + pa], [pc[0] + pa, pc[1] + pl], [pc[0] - pa, pc[1] + pl], [pc[0] - pa, pc[1] + pa], [pc[0] - pl, pc[1] + pa], [pc[0] - pl, pc[1] - pa], [pc[0] - pa, pc[1] - pa]].map(p => [p[0], p[1] + BOT]), solid('#0F1A2B'));
const invite = grp('Invite Button', [pShadow, pPlate, dotsG, plus]);
dMask.isMask = true;
const af = G.avFrame;
const avFrame = rect('Frame', af[0], af[1] + BOT, af[2], af[3], solid('#01041A'));
const ai = G.avatar_box;
const avInner = rect('Inner', ai[0], ai[1] + BOT, ai[2], ai[3], solid('#1B2134'));
const avPic = rect('Avatar Picture (placeholder · reference crop)', ai[0], ai[1] + BOT, ai[2], ai[3], PH);
const crown = vec('Crown (party leader)', G.crown.map(p => [p[0], p[1] + BOT]), solid('#FBCE09'));
const leader = grp('Party Leader', [avFrame, avInner, avPic, crown]);
const party = grp('Party', [invite, leader]);
// ---- build info (clone of the Tasks board's; bottom-anchored), Roblox top bar (clone of Inventory's) ----
const bi = (await figma.getNodeByIdAsync('2176:305')).clone(); page.appendChild(bi); created.push(bi.id);
bi.x += X0 - (-5088); bi.y += Y0 - (-6045);
const sid = bi.children.find(n => n.name === 'Server Id'); sid.characters = 'ab1ddd6b-b39a-4932-ad66-fd538c2ab79e';
const tb = (await figma.getNodeByIdAsync('2170:107')).clone(); page.appendChild(tb); created.push(tb.id);
tb.x = X0 + 17; tb.y = Y0 + 13.4;
// ---- reference (hidden, locked, on top) ----
const ref = rect('Reference (hidden · game view at 0.96, centred band y 33.6)', 0, BOT, W, 1012.8, PH);
// ---- board group ----
const board = grp('Select A Mode', [screenMask, gameView, ov, header, modeCards, close, party, bi, tb, ref]);
screenMask.isMask = true;
gameView.locked = true; ref.visible = false; ref.locked = true;
return {board: board.id, bounds: [board.x, board.y, board.width, board.height], gameView: gameView.id, ref: ref.id, cards: cardIds,
  avatar: avPic.id, dots: dots.id, close: close.id, buildInfo: bi.id, topBar: tb.id, overlay: ov.id, header: header.id, party: party.id, fits,
  grainHash: grainFill.imageHash, createdCount: created.length};
