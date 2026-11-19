// Read-only: prints every UIGradient's Color (ColorSequence) in a binary .rbxl whose full path contains all the given
// substrings, as "path: t HEX | t HEX | ...". usage: node rbxl_gradients.js <file.rbxl> <substring> [substring ...]
"use strict";
const fs = require("fs");
const zlib = require("zlib");

const buf = fs.readFileSync(process.argv[2]);
const filters = process.argv.slice(3);
if (buf.toString("latin1", 0, 8) !== "<roblox!") throw new Error("not a binary place file");
let pos = 32;
const chunks = [];
while (pos < buf.length) {
  const name = buf.toString("latin1", pos, pos + 4);
  const clen = buf.readUInt32LE(pos + 4);
  const ulen = buf.readUInt32LE(pos + 8);
  pos += 16;
  let data;
  if (clen === 0) {
    data = buf.subarray(pos, pos + ulen);
    pos += ulen;
  } else {
    const raw = buf.subarray(pos, pos + clen);
    pos += clen;
    if (raw.readUInt32LE(0) !== 0xfd2fb528) throw new Error("LZ4 chunk not supported");
    data = zlib.zstdDecompressSync(raw);
  }
  chunks.push({ name, data });
  if (name === "END\0") break;
}
function refs(data, p, count) {
  const out = new Array(count);
  let acc = 0;
  for (let i = 0; i < count; i++) {
    const u = ((data[p + i] << 24) | (data[p + count + i] << 16) | (data[p + 2 * count + i] << 8) | data[p + 3 * count + i]) >>> 0;
    acc += (u >>> 1) ^ -(u & 1);
    out[i] = acc;
  }
  return out;
}
const classes = new Map();
const nameOf = new Map();
const parentOf = new Map();
const colorOf = new Map();
for (const c of chunks) {
  if (c.name !== "INST") continue;
  const d = c.data;
  const id = d.readUInt32LE(0);
  const n = d.readUInt32LE(4);
  const cname = d.toString("latin1", 8, 8 + n);
  const count = d.readUInt32LE(8 + n + 1);
  classes.set(id, { name: cname, refs: refs(d, 8 + n + 5, count) });
}
for (const c of chunks) {
  const d = c.data;
  if (c.name === "PROP") {
    const id = d.readUInt32LE(0);
    const n = d.readUInt32LE(4);
    const pname = d.toString("latin1", 8, 8 + n);
    const type = d[8 + n];
    let p = 8 + n + 1;
    const cls = classes.get(id);
    if (!cls) continue;
    if (pname === "Name" && type === 0x01) {
      for (const ref of cls.refs) {
        const len = d.readUInt32LE(p);
        nameOf.set(ref, d.toString("utf8", p + 4, p + 4 + len));
        p += 4 + len;
      }
    } else if (pname === "Color" && type === 0x16 && cls.name === "UIGradient") {
      for (const ref of cls.refs) {
        const k = d.readUInt32LE(p);
        p += 4;
        const stops = [];
        for (let i = 0; i < k; i++) {
          const t = d.readFloatLE(p), r = d.readFloatLE(p + 4), g = d.readFloatLE(p + 8), b = d.readFloatLE(p + 12);
          p += 20; // time, r, g, b, envelope
          const hex = [r, g, b].map((v) => Math.round(v * 255).toString(16).padStart(2, "0").toUpperCase()).join("");
          stops.push(+t.toFixed(3) + " " + hex);
        }
        colorOf.set(ref, stops.join(" | "));
      }
    }
  } else if (c.name === "PRNT") {
    const count = d.readUInt32LE(1);
    const kids = refs(d, 5, count);
    const parents = refs(d, 5 + 4 * count, count);
    for (let i = 0; i < count; i++) parentOf.set(kids[i], parents[i]);
  }
}
function fullPath(ref) {
  const parts = [];
  let cur = ref, guard = 0;
  while (cur !== undefined && cur !== -1 && guard++ < 200) {
    parts.push(nameOf.get(cur) ?? "?");
    cur = parentOf.get(cur);
  }
  return parts.reverse().join(".");
}
const rows = [];
for (const [ref, color] of colorOf) {
  const path = fullPath(ref);
  if (filters.every((f) => path.includes(f))) rows.push(path + ": " + color);
}
rows.sort();
console.log(rows.join("\n"));
