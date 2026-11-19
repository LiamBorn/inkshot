// Runs INKWAVE's own set-dressing, decor and mural builders headless and writes what Blender needs to rebuild them:
//   <out>/props.json      every dressing placement for the stage: local-space geometry per material bucket (vertex
//                         base colour + height-AO factor + atlas UVs), cloth / spinner / blinker instances
//   <out>/decor.json      spawn pads, lamps, palms, team flags (world space)
//   <out>/level.json      the Level's resolved block list (layout + prop colliders) — collision truth
//   <out>/props_atlas.png the prop sign-art atlas (2048²), murals.png (2048²), flag_cloth.png, pad_emblem.png
//
//   INKWAVE_SRC=<extracted repo @ 53b9aa3> node --import ./register-three.mjs export_inkwave_assets.mjs <out> [stage]
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createCanvas, GlobalFonts, Image } from '@napi-rs/canvas';

const SRC = process.env.INKWAVE_SRC;
const OUT = path.resolve(process.argv[2] || 'source');
const STAGE = process.argv[3] || 'tidewater';
fs.mkdirSync(OUT, { recursive: true });

// ---- browser shims: a 2D canvas for the sign atlas / murals / emblems, fonts from the repo
const FONTS = path.join(SRC, 'assets/fonts');
for (const fam of ['Titan One', 'InkwavePropsDisplay']) GlobalFonts.registerFromPath(path.join(FONTS, 'TitanOne-latin.woff2'), fam);
for (const fam of ['Rubik', 'InkwavePropsText']) GlobalFonts.registerFromPath(path.join(FONTS, 'Rubik-latin.woff2'), fam);
globalThis.document = {
  createElement: (tag) => { if (tag !== 'canvas') throw new Error('shim: ' + tag); return createCanvas(1, 1); },
  fonts: { load: async () => [], add() {} },
};
globalThis.Image = Image;
globalThis.window = globalThis;

const mod = (p) => import(pathToFileURL(path.join(SRC, 'src', p)).href);
const THREE = await import('three');
const { PropKit } = await mod('world/props.js');
const { dressingFor } = await mod('world/dressing.js');
const { MAP_LAYOUTS } = await mod('world/maps.js');
const { Level } = await mod('world/level.js');
const { Decor } = await mod('world/decor.js');
const { createMuralTexture } = await mod('world/murals.js');

const r5 = (v) => Math.round(v * 1e5) / 1e5;
const arr = (a) => Array.from(a, r5);
const savePng = (canvas, name) => fs.writeFileSync(path.join(OUT, name), canvas.toBuffer('image/png'));

// ---- the prop atlas regions (module-private in props.js: evaluate that literal block from the source)
const propsSrc = fs.readFileSync(path.join(SRC, 'src/world/props.js'), 'utf8');
const regSrc = propsSrc.slice(propsSrc.indexOf('const AW = 2048'), propsSrc.indexOf('function regUV'));
const { REG, AW, AH } = new Function(regSrc + '; return { REG, AW, AH };')();

// ---------------------------------------------------------------------------------------------------------------
// Props
// ---------------------------------------------------------------------------------------------------------------
const kit = new PropKit(null, { quality: 'high' });
const WHITE_UV = [(REG.white[0] + REG.white[2] / 2) / AW, 1 - (REG.white[1] + REG.white[3] / 2) / AH];
const placements = [];
const colliders = [];
const cloth = [], spin = [], blink = [];

function compose(pos, rotY, s) {
  return new THREE.Matrix4().compose(new THREE.Vector3(...pos), new THREE.Quaternion().setFromEuler(new THREE.Euler(0, rotY, 0, 'YXZ')), new THREE.Vector3(s, s, s));
}

// one placement's parts → local-space buffers per bucket (the same maths as props.js mergeParts, but keeping the base
// colour and the height-AO factor apart so Blender can bake them into textures)
function localParts(parts, inv) {
  const out = {};
  const v = new THREE.Vector3(), nm = new THREE.Matrix3();
  for (const { bucket, p } of parts) {
    const b = (out[bucket] ||= { pos: [], nor: [], col: [], ao: [], uv: [], idx: [] });
    const g = p.g, P = g.attributes.position, N = g.attributes.normal, U = g.attributes.uv, C = g.attributes.color;
    const m = inv.clone().multiply(p.m);
    nm.getNormalMatrix(m);
    const flip = p.m.determinant() < 0;
    const vo = b.pos.length / 3;
    for (let i = 0; i < P.count; i++) {
      v.fromBufferAttribute(P, i).applyMatrix4(p.m);
      let ao = 1;
      if (p.ao != null) { const hh = Math.max(0, v.y - p.ao); const t = Math.min(1, hh / 0.55); ao = 0.72 + 0.28 * t * t * (3 - 2 * t); }
      v.fromBufferAttribute(P, i).applyMatrix4(m);
      b.pos.push(v.x, v.y, v.z);
      v.fromBufferAttribute(N, i).applyMatrix3(nm).normalize();
      b.nor.push(v.x, v.y, v.z);
      const k = C ? C.getX(i) : 1, k2 = C ? C.getY(i) : 1, k3 = C ? C.getZ(i) : 1;
      b.col.push(p.c.r * k, p.c.g * k2, p.c.b * k3);
      b.ao.push(ao);
      if (p.uv) { const r = p.uv; b.uv.push(r[0] + U.getX(i) * (r[2] - r[0]), r[1] + U.getY(i) * (r[3] - r[1])); }
      else if (p.uvs) b.uv.push(-1, -1);                     // tiled layer (blob / chain-link): no atlas art
      else b.uv.push(WHITE_UV[0], WHITE_UV[1]);
    }
    const I = g.index ? g.index.array : null;
    const n = I ? I.length : P.count;
    for (let j = 0; j < n; j += 3) {
      const a = I ? I[j] : j, c1 = I ? I[j + 1] : j + 1, c2 = I ? I[j + 2] : j + 2;
      if (flip) b.idx.push(vo + a, vo + c2, vo + c1); else b.idx.push(vo + a, vo + c1, vo + c2);
    }
  }
  for (const b of Object.values(out)) for (const k of ['pos', 'nor', 'col', 'ao', 'uv']) b[k] = arr(b[k]);
  return out;
}

for (const it of dressingFor(STAGE)) {
  const before = new Map([...kit._buckets].map(([k, a]) => [k, a.length]));
  const n0 = { spin: kit._spin.length, blink: kit._blink.length, flags: kit._flags.length, banners: kit._banners.length };
  const r = kit.add(it.type, it);
  colliders.push(...(r.colliders || []));
  const parts = [];
  for (const [bucket, a] of kit._buckets) for (const p of a.slice(before.get(bucket) || 0)) parts.push({ bucket, p });
  const pos = it.pos || [0, 0, 0], rotY = it.rotY || 0, scale = it.scale ?? 1;
  const base = compose(pos, rotY, scale), inv = base.clone().invert();
  const idx = placements.length;
  const toLocal = (m) => Array.from(inv.clone().multiply(m).elements, r5);
  for (const s of kit._spin.slice(n0.spin)) spin.push({ placement: idx, kind: s.kind, m: toLocal(s.base) });
  for (const b of kit._blink.slice(n0.blink)) blink.push({ placement: idx, m: toLocal(b.m), color: [b.color.r, b.color.g, b.color.b] });
  for (const [list, kind] of [[kit._flags.slice(n0.flags), 'flag'], [kit._banners.slice(n0.banners), 'banner']]) {
    for (const f of list) cloth.push({ placement: idx, kind, m: toLocal(f.m), team: f.team, tint: f.tint || 0, color: [f.color.r, f.color.g, f.color.b] });
  }
  placements.push({ type: it.type, pos, rotY, scale, variant: it.variant ?? null, parts: localParts(parts, inv) });
}
kit.build();                                                  // creates the instanced templates (cloth / spin / blink geometry)
const geoOf = (g) => ({
  pos: arr(g.attributes.position.array), nor: arr(g.attributes.normal.array),
  uv: g.attributes.uv ? arr(g.attributes.uv.array) : null, col: g.attributes.color ? arr(g.attributes.color.array) : null,
  idx: g.index ? Array.from(g.index.array) : null,
});
const templates = {};
for (const mesh of kit._inst) {
  const name = mesh.name.replace('props:', '');
  templates[name] = geoOf(mesh.geometry);
}
savePng(kit.atlas.image, 'props_atlas.png');
fs.writeFileSync(path.join(OUT, 'props.json'), JSON.stringify({
  stage: STAGE, atlas: { file: 'props_atlas.png', w: AW, h: AH, regions: REG, whiteUV: WHITE_UV },
  teamDefault: ['#ff8a14', '#2f5bff'], placements, cloth, spin, blink, templates,
}));
console.log(`props: ${placements.length} placements, ${cloth.length} cloth, ${spin.length} spinners, ${blink.length} blinkers`);

// ---------------------------------------------------------------------------------------------------------------
// Level (layout + prop colliders): the exact collision boxes the game runs on
// ---------------------------------------------------------------------------------------------------------------
const level = new Level(MAP_LAYOUTS[STAGE], colliders);
const blocks = level.blocks.map((b) => ({
  id: b.id, kind: b.def?.kind ?? b.kind ?? null, tag: b.def?.tag ?? b.tag ?? null,
  center: [b.center.x, b.center.y, b.center.z].map(r5), half: [b.half.x, b.half.y, b.half.z].map(r5),
  axes: b.axes.map((a) => [a.x, a.y, a.z].map(r5)),
  paint: !!b.paint, grate: !!b.grate, rail: !!b.rail, roof: !!b.roof, perch: !!b.perch, hidden: !!b.hidden,
}));
fs.writeFileSync(path.join(OUT, 'level.json'), JSON.stringify({
  stage: STAGE, bounds: level.bounds, spawnPads: level.spawnPads.map((p) => [p.x, p.y, p.z]), spawnBarrier: level.spawnBarrier, blocks,
}));
console.log(`level: ${blocks.length} blocks (${blocks.filter((b) => b.hidden).length} prop colliders)`);

// ---------------------------------------------------------------------------------------------------------------
// Decor: spawn pads, lamps, palms, team flags
// ---------------------------------------------------------------------------------------------------------------
const scene = new THREE.Scene();
const decor = new Decor(scene, level);
scene.updateMatrixWorld(true);
const meshes = [];
decor.group.traverse((o) => {
  if (!o.isMesh || o.name === 'spawnPad:barrier') return;
  const mat = o.material, list = [];
  if (o.isInstancedMesh) {
    const im = new THREE.Matrix4();
    for (let i = 0; i < o.count; i++) { o.getMatrixAt(i, im); list.push(o.matrixWorld.clone().multiply(im)); }
  } else list.push(o.matrixWorld.clone());
  list.forEach((m, i) => {
    const g = o.geometry.clone().applyMatrix4(m);
    if (!g.attributes.normal) g.computeVertexNormals();
    meshes.push({
      name: o.name + (list.length > 1 ? ':' + i : ''), ...geoOf(g),
      mat: { color: mat.color ? [mat.color.r, mat.color.g, mat.color.b] : [1, 1, 1], rough: mat.roughness ?? 0.6, metal: mat.metalness ?? 0,
        emissive: mat.emissive ? [mat.emissive.r, mat.emissive.g, mat.emissive.b] : [0, 0, 0], vertexColors: !!mat.vertexColors },
    });
  });
});
savePng(decor.flagTex.image, 'flag_cloth.png');
savePng(decor.emblem.image, 'pad_emblem.png');
fs.writeFileSync(path.join(OUT, 'decor.json'), JSON.stringify({ meshes }));
console.log(`decor: ${meshes.length} meshes`);

// ---------------------------------------------------------------------------------------------------------------
// Murals (rows 0-3: the original tileable 8:1 strips used by this stage)
// ---------------------------------------------------------------------------------------------------------------
const mur = await createMuralTexture(STAGE);
savePng(mur.image, 'murals.png');
fs.writeFileSync(path.join(OUT, 'murals.json'), JSON.stringify({ size: [mur.image.width, mur.image.height], murals: mur.userData?.murals ?? null }));
console.log('murals: written');
