// Dumps a stage's blocks (oriented boxes) + bounds + spawn pads to JSON for the preview's three.js diorama.
//   node --import ./register.mjs dump_stage.mjs tidewater ../preview/art/stage_tidewater.json
import { writeFileSync } from 'node:fs';
const [, , id = 'tidewater', out = 'stage.json'] = process.argv;
const { MAP_LAYOUTS } = await import('../../inkwave/src/world/maps.js');
const { Level } = await import('../../inkwave/src/world/level.js');
const layout = MAP_LAYOUTS[id];
const L = new Level(layout);
const r = (v) => Math.round(v * 100) / 100;
const blocks = L.blocks.filter((b) => !b.hidden).map((b) => ({
  c: [r(b.center.x), r(b.center.y), r(b.center.z)], h: [r(b.half.x), r(b.half.y), r(b.half.z)],
  ax: b.aligned ? 0 : [b.axes[0].x, b.axes[0].y, b.axes[0].z, b.axes[1].x, b.axes[1].y, b.axes[1].z, b.axes[2].x, b.axes[2].y, b.axes[2].z].map((v) => Math.round(v * 1e4) / 1e4),
  col: '#' + b.color.getHexString(), p: b.paint ? 1 : 0, g: b.grate ? 1 : 0, roof: b.roof ? 1 : 0,
}));
const res = { id, name: layout.name || id, bounds: layout.bounds, spawnPads: layout.spawnPads, count: blocks.length, blocks };
writeFileSync(out, JSON.stringify(res));
console.log(id, 'blocks', blocks.length, 'of', L.blocks.length, 'bounds', JSON.stringify(layout.bounds), 'pads', JSON.stringify(layout.spawnPads), 'keys', Object.keys(layout).join(','));
