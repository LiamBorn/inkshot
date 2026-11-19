// Free-space map of Tidewater for route planning: green = walkable at deck level with body clearance, shade = height
// of the walkable top elsewhere, red = blocked. 3 px per stud. node preview/engine/tools/freemap.mjs out.png
import { readFileSync, writeFileSync } from "node:fs";
import zlib from "node:zlib";
globalThis.window = {};
const W = await import(new URL("../world.js", import.meta.url).href);
const col = new W.Collision(JSON.parse(readFileSync(new URL("../arena/collision.json", import.meta.url), "utf8")));
const S = 3, X0 = -90, X1 = 90, Z0 = -160, Z1 = 160; const w = (X1 - X0) * S, h = (Z1 - Z0) * S;
const px = Buffer.alloc(w * h * 3);
for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
  const x = X0 + i / S, z = Z0 + j / S; const g = col.groundAt(x, z, 40, 0);
  let c;
  if (!isFinite(g)) c = [20, 50, 90];
  else { const free = !col.blocked(x, z, g + 1.45, g + 5.8, 1.52); const v = Math.max(0, Math.min(255, 90 + g * 9));
    c = free ? (Math.abs(g) < 0.6 ? [70, 170, 80] : [v, v, Math.round(v * 0.8)]) : [170, 60, 60]; }
  if (Math.round(x) % 10 === 0 && Math.abs(x - Math.round(x)) < 0.2 || Math.round(z) % 10 === 0 && Math.abs(z - Math.round(z)) < 0.2) c = c.map((v) => v * 0.7);
  if (Math.abs(x) < 0.25 || Math.abs(z) < 0.25) c = [255, 255, 0];
  px.set(c.map(Math.round), (j * w + i) * 3);
}
// PNG encode
const raw = Buffer.alloc((w * 3 + 1) * h); for (let j = 0; j < h; j++) { raw[j * (w * 3 + 1)] = 0; px.copy(raw, j * (w * 3 + 1) + 1, j * w * 3, (j + 1) * w * 3); }
const crc = (b) => { let c = ~0; for (const x of b) { c ^= x; for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1)); } return ~c >>> 0; };
const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };
const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 2;
writeFileSync(process.argv[2], Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ih), chunk("IDAT", zlib.deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]));
console.log("wrote", process.argv[2], w, h);
