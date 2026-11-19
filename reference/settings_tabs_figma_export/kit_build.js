// TEMP kit for the NewInkShot Settings import (2026-11-18, lead of the "Build it" build). Clones of the user's five
// Settings boards (Splatoon UI › NewInkShot 2400:367 / 728 / 1131 / 1386 / 1602) rebuilt on a TEMP page as ONE 1920 × 1080
// frame "SettingsKit" with the runtime template's names (build/CONTRACT.md §3): the window, five uniform tabs, one row
// prototype of each kind stacked in the list, the two hover outlines, the info panel with the CROSSHAIR preview box and the
// LOBBY / RESET TAB foot. Drop shadows on plates / boxes become separate "Shadow" layers (black 45 %, layer blur 1) so the
// plates export white and tint. The user's boards are only read.
const page = figma.root.children.find(p => p.id === '2214:918');
await figma.setCurrentPageAsync(page);
const fonts = [['Luckiest Guy', 'Regular'], ['Inter', 'Bold'], ['Montserrat', 'ExtraBold'], ['Montserrat', 'SemiBold']];
for (const [family, style] of fonts) await figma.loadFontAsync({ family, style });
const B = {};
for (const [k, id] of [['general', '2400:367'], ['visuals', '2400:728'], ['keybinds', '2400:1131'], ['crosshair', '2400:1386']]) {
  const n = await figma.getNodeByIdAsync(id); B[k] = { x: n.absoluteBoundingBox.x, y: n.absoluteBoundingBox.y };
}
const temp = figma.createPage(); temp.name = 'TEMP Settings kit (delete me)';
temp.backgrounds = [{ type: 'SOLID', color: { r: 0, g: 0, b: 0 }, opacity: 0 }];
const kit = figma.createFrame(); temp.appendChild(kit); kit.name = 'SettingsKit'; kit.fills = []; kit.clipsContent = false;
kit.resizeWithoutConstraints(1920, 1080); kit.x = 0; kit.y = 0;
const made = {};
// a plain holder frame at board box (x, y, w, h) inside parent (whose board origin is px, py)
function holder(name, parent, px, py, x, y, w, h) {
  const f = figma.createFrame(); parent.appendChild(f); f.name = name; f.fills = []; f.clipsContent = false;
  f.resizeWithoutConstraints(Math.max(1, w), Math.max(1, h)); f.x = x - px; f.y = y - py;
  made[name + '@' + Math.round(x) + ',' + Math.round(y)] = f.id; return f;
}
// clone a leaf into parent, keeping its board position (+ shift): board pos = abs - origin + shift
async function leaf(id, parent, px, py, org, name, sx = 0, sy = 0) {
  const o = await figma.getNodeByIdAsync(id); const c = o.clone(); parent.appendChild(c);
  c.x = (o.absoluteTransform[0][2] - org.x + sx) - px; c.y = (o.absoluteTransform[1][2] - org.y + sy) - py;
  if (name) c.name = name; c.visible = true; return c;
}
function bbox(o, org, sx = 0, sy = 0) { const b = o.absoluteBoundingBox; return [b.x - org.x + sx, b.y - org.y + sy, b.width, b.height]; }
// a black 45 % copy under a plate / box: Figma's DROP_SHADOW o(dx, dy) r1 as its own layer
function shadowOf(node, parent, dx, dy) {
  const s = node.clone(); parent.insertChild(parent.children.indexOf(node), s); s.name = 'Shadow';
  s.fills = [{ type: 'SOLID', color: { r: 0, g: 0, b: 0 }, opacity: 0.45 }]; s.strokes = [];
  s.effects = [{ type: 'LAYER_BLUR', radius: 1, visible: true }]; s.x = node.x + dx; s.y = node.y + dy; return s;
}
const WX = 385.6, WY = 130.1;
const win = holder('Window', kit, 0, 0, WX, WY, 1148.83, 819.84);
// ---- tabs: five uniform tabs (plate + white label with its shadow); the binder paints the selected look
const tabs = holder('Tabs', win, WX, WY, 385.6, 191.2, 1029, 48.3);
const tabSrc = [['2400:593', '2400:594', '2400:598'], ['2400:599', '2400:600', '2400:604'], ['2400:605', '2400:606', '2400:610'], ['2400:611', '2400:612', '2400:616'], ['2400:617', '2400:618', '2400:622']];
const labelFx = (await figma.getNodeByIdAsync('2400:604')).effects;
for (let i = 0; i < 5; i++) {
  const [gid, pid, lid] = tabSrc[i];
  const g = await figma.getNodeByIdAsync(gid); const [x, y, w, h] = bbox(g, B.general);
  const t = holder('Tab' + (i + 1), tabs, 385.6, 191.2, x, y, w, h);
  const plate = await leaf(pid, t, x, y, B.general, 'Plate'); plate.effects = [];
  if (i === 0) plate.fills = [{ type: 'SOLID', color: { r: 10 / 255, g: 5 / 255, b: 20 / 255 }, opacity: 0.42 }];
  shadowOf(plate, t, 3.8, 4.8);
  const lab = await leaf(lid, t, x, y, B.general, 'Label');
  lab.fills = [{ type: 'SOLID', color: { r: 1, g: 1, b: 1 } }]; lab.effects = labelFx;
}
// ---- the X
{ const g = await figma.getNodeByIdAsync('2400:723'); const [x, y, w, h] = bbox(g, B.general);
  const c = holder('Close', win, WX, WY, x, y, w, h);
  await leaf('2400:724', c, x, y, B.general, 'Rim'); await leaf('2400:725', c, x, y, B.general, 'Face'); await leaf('2400:726', c, x, y, B.general, 'X'); }
// ---- the list: panel, the row prototypes stacked, the thumb
const list = holder('List', win, WX, WY, 422.0, 257.8, 536.0, 692.2);
await leaf('2400:624', list, 422.0, 257.8, B.general, 'Panel');
const rows = holder('Rows', list, 422.0, 257.8, 428.6, 271.2, 521.0, 460);
const RX = 428.6, RY = 271.2;
// rebuild a row group as a frame at a new top (board y), children by name map, skipping wrapper groups listed in `flat`
const NAMES = { 'Row Face': 'Face', 'Row Rim': 'Rim', 'Minus Button': 'Minus', 'Plus Button': 'Plus', 'Glyph (−)': 'Glyph', 'Glyph (+)': 'Glyph',
  'Value Box': 'ValueBox', 'Toggle (on)': 'Toggle', 'Toggle (off)': 'Toggle', 'Knob (on · green)': 'KnobOn', 'Knob (off · pink)': 'KnobOff', 'Arrow (▼)': 'Arrow',
  'Unbind Button (trash)': 'Trash', 'X Mark': 'XMark', 'Key 1': 'Key1', 'Key 2': 'Key2', 'Dropdown': 'Dropdown' };
async function rebuild(o, parent, pbx, pby, org, sy, flat) {
  if (o.visible === false) return null;
  if (o.type === 'GROUP' && flat.has(o.name)) { for (const c of o.children) await rebuild(c, parent, pbx, pby, org, sy, flat); return null; }
  if (o.type === 'GROUP') {
    const [x, y, w, h] = bbox(o, org, 0, sy); const f = holder(NAMES[o.name] || o.name.replace(/[^A-Za-z0-9]/g, ''), parent, pbx, pby, x, y, w, h);
    for (const c of o.children) await rebuild(c, f, x, y, org, sy, flat); return f;
  }
  return await leaf(o.id, parent, pbx, pby, org, NAMES[o.name] || o.name, 0, sy);
}
async function row(id, name, org, newTop, flat) {
  const g = await figma.getNodeByIdAsync(id); const [x, y, w, h] = bbox(g, org); const sy = newTop - y;
  const f = holder(name, rows, RX, RY, x, newTop, w, h);
  for (const c of g.children) await rebuild(c, f, x, newTop, org, sy, flat);
  return f;
}
const FLAT = new Set(['Slider', 'Keybind']);
const slider = await row('2400:628', 'SliderRow', B.general, 275.5, FLAT);
const toggle = await row('2400:687', 'ToggleRow', B.general, 395.5, FLAT);
const drop = await row('2412:63', 'DropRow', B.general, 480.0, FLAT);
const key = await row('2400:1341', 'KeyRow', B.keybinds, 564.5, FLAT);
const sw = await row('2400:1570', 'SwatchRow', B.crosshair, 648.0, FLAT);
// slider: the fill becomes Fill > Art (the full-length track shape, white: the binder clips it and paints a UIGradient)
{ const old = slider.findOne(n => n.name.startsWith('Fill')); const fx = old.x, fy = old.y; old.remove();
  const track = slider.findOne(n => n.name === 'Track');
  const fill = figma.createFrame(); slider.insertChild(slider.children.indexOf(track) + 1, fill); fill.name = 'Fill'; fill.fills = []; fill.clipsContent = false;
  fill.resizeWithoutConstraints(track.width, track.height); fill.x = track.x; fill.y = track.y;
  const art = track.clone(); fill.appendChild(art); art.name = 'Art'; art.x = 0; art.y = 0; art.fills = [{ type: 'SOLID', color: { r: 1, g: 1, b: 1 } }]; }
// value box / dropdown / swatch: the drop shadow as its own layer
{ const vb = slider.findOne(n => n.name === 'ValueBox'); const box = vb.findOne(n => n.name === 'Box'); box.effects = []; shadowOf(box, vb, 3.5, 3.5); }
{ const dd = drop.findOne(n => n.name === 'Dropdown'); const box = dd.findOne(n => n.name === 'Box'); box.effects = []; shadowOf(box, dd, 3.5, 3.5); }
{ const s = sw.findOne(n => n.name.startsWith('Colour Swatch')); const holderS = figma.createFrame(); sw.insertChild(sw.children.indexOf(s), holderS);
  holderS.name = 'Swatch'; holderS.fills = []; holderS.clipsContent = false; holderS.resizeWithoutConstraints(s.width + 4.5, s.height + 4.5); holderS.x = s.x; holderS.y = s.y;
  holderS.appendChild(s); s.name = 'Box'; s.x = 0; s.y = 0; s.effects = []; shadowOf(s, holderS, 3.5, 3.5); }
// toggle: both knobs (off at the left from TOGGLE MATCH INFO, on at the right)
{ const tg = toggle.findOne(n => n.name === 'Toggle'); const k = await figma.getNodeByIdAsync('2400:702'); const c = k.clone(); tg.appendChild(c); c.name = 'KnobOff';
  const pill = await figma.getNodeByIdAsync('2400:701'); c.x = k.absoluteTransform[0][2] - pill.absoluteTransform[0][2]; c.y = k.absoluteTransform[1][2] - pill.absoluteTransform[1][2];
}
// the hover / focus outlines (73 from TOGGLE MATCH INFO, 108.5 built the same way: x offsets kept, height + 11)
{ const o = await figma.getNodeByIdAsync('2400:703');
  const o73 = o.clone(); rows.appendChild(o73); o73.name = 'Outline73'; o73.x = (433.2 - 4.6) - RX; o73.y = (395.5 - 4.3) - RY;
  const o108 = o.clone(); rows.appendChild(o108); o108.name = 'Outline108'; o108.x = (433.2 - 4.6) - RX; o108.y = (275.5 - 4.3) - RY;
  o108.vectorPaths = [{ windingRule: 'NONZERO', data: 'M 0 0 L 520.989990234375 0 L 512.3499755859375 119.48 L 3.8399999141693115 119.48 L 0 0 Z' }]; }
await leaf('2400:715', list, 422.0, 257.8, B.general, 'Thumb');
// ---- the divider and the info panel (+ CROSSHAIR's preview box, + the LOBBY / RESET TAB foot shown)
await leaf('2400:716', win, WX, WY, B.general, 'Divider');
const info = holder('Info', win, WX, WY, 974.7, 257.8, 403.2, 692.2);
await leaf('2400:718', info, 974.7, 257.8, B.general, 'Panel');
{ const pb = await figma.getNodeByIdAsync('2400:1588'); const [x, y, w, h] = bbox(pb, B.crosshair);
  const pv = holder('Preview', info, 974.7, 257.8, x, y, w, h); await leaf('2400:1588', pv, x, y, B.crosshair, 'Box'); }
await leaf('2400:720', info, 974.7, 257.8, B.general, 'Title');
await leaf('2400:721', info, 974.7, 257.8, B.general, 'Underline');
await leaf('2400:722', info, 974.7, 257.8, B.general, 'Description');
{ const foot = holder('Foot', info, 974.7, 257.8, 992.7, 875.9, 367.2, 50.0);
  for (const [gid, name] of [['2413:5', 'Lobby'], ['2413:9', 'ResetTab']]) {
    const g = await figma.getNodeByIdAsync(gid); const [x, y, w, h] = bbox(g, B.general); const p = holder(name, foot, 992.7, 875.9, x, y, w, h);
    for (const c of g.children) await leaf(c.id, p, x, y, B.general, c.name);
  } }
// report
const out = []; function walk(n, d) { const b = n.absoluteBoundingBox; out.push('  '.repeat(d) + n.id + ' ' + n.type + ' ' + n.name + (b ? ' [' + b.x.toFixed(1) + ',' + b.y.toFixed(1) + ' ' + b.width.toFixed(1) + 'x' + b.height.toFixed(1) + ']' : '')); if ('children' in n) for (const c of n.children) walk(c, d + 1); }
walk(kit, 0);
return { temp: temp.id, kit: kit.id, tree: out.join('\n') };
