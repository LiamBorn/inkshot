// Read-only: list every script in a binary .rbxl (Studio autosave) with its full path, byte length and audit checksum
// h = (h*31 + byte) mod 2^32 (the same sum the audit sessions use in Studio).
// usage: node rbxl_sums.js <file.rbxl> [pathSubstring ...]  -> TSV: path \t class \t bytes \t sum
"use strict";
const fs = require("fs");
const zlib = require("zlib");

const file = process.argv[2];
const filters = process.argv.slice(3);
const buf = fs.readFileSync(file);
if (buf.toString("latin1", 0, 8) !== "<roblox!") throw new Error("not a binary place file");

let pos = 32; // magic 8 + signature 6 + version 2 + classes 4 + instances 4 + reserved 8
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
    if (raw.readUInt32LE(0) === 0xfd2fb528) data = zlib.zstdDecompressSync(raw);
    else throw new Error("LZ4 chunk not supported (" + name + ")");
  }
  chunks.push({ name, data });
  if (name === "END\0") break;
}

function reader(data) {
  let p = 0;
  return {
    u8: () => data[p++],
    u32: () => { const v = data.readUInt32LE(p); p += 4; return v; },
    str: () => { const n = data.readUInt32LE(p); p += 4; const s = data.subarray(p, p + n); p += n; return s; },
    refs: (count) => {
      // interleaved big-endian i32, zigzag, then delta-accumulated
      const out = new Array(count);
      let acc = 0;
      for (let i = 0; i < count; i++) {
        const b0 = data[p + i], b1 = data[p + count + i], b2 = data[p + 2 * count + i], b3 = data[p + 3 * count + i];
        const u = ((b0 << 24) | (b1 << 16) | (b2 << 8) | b3) >>> 0;
        const v = (u >>> 1) ^ -(u & 1);
        acc += v;
        out[i] = acc;
      }
      p += 4 * count;
      return out;
    },
    pos: () => p,
  };
}

const classes = new Map(); // classId -> { name, refs }
const nameOf = new Map(); // ref -> name
const classOf = new Map(); // ref -> class name
const sourceOf = new Map(); // ref -> Buffer
const parentOf = new Map(); // ref -> parent ref

for (const c of chunks) {
  if (c.name === "INST") {
    const r = reader(c.data);
    const id = r.u32();
    const cname = r.str().toString("latin1");
    r.u8();
    const count = r.u32();
    const refs = r.refs(count);
    classes.set(id, { name: cname, refs });
    for (const ref of refs) classOf.set(ref, cname);
  }
}
for (const c of chunks) {
  if (c.name === "PROP") {
    const r = reader(c.data);
    const id = r.u32();
    const pname = r.str().toString("latin1");
    const type = r.u8();
    const cls = classes.get(id);
    if (!cls || type !== 0x01) continue; // strings only
    if (pname !== "Name" && pname !== "Source") continue;
    for (const ref of cls.refs) {
      const s = r.str();
      if (pname === "Name") nameOf.set(ref, s.toString("utf8"));
      else sourceOf.set(ref, Buffer.from(s));
    }
  } else if (c.name === "PRNT") {
    const r = reader(c.data);
    r.u8();
    const count = r.u32();
    const kids = r.refs(count);
    const parents = r.refs(count);
    for (let i = 0; i < count; i++) parentOf.set(kids[i], parents[i]);
  }
}

function fullPath(ref) {
  const parts = [];
  let cur = ref;
  let guard = 0;
  while (cur !== undefined && cur !== -1 && guard++ < 200) {
    parts.push(nameOf.get(cur) ?? "?");
    cur = parentOf.get(cur);
  }
  return parts.reverse().join(".");
}

function sum(b) {
  let h = 0;
  for (let i = 0; i < b.length; i++) h = (Math.imul(h, 31) + b[i]) >>> 0;
  return h >>> 0;
}

const dumpDir = process.env.DUMP_DIR; // optional: also write each matched script's source to DUMP_DIR/<path>.lua
const rows = [];
for (const [ref, src] of sourceOf) {
  const path = fullPath(ref);
  if (filters.length && !filters.some((f) => path.includes(f))) continue;
  rows.push([path, classOf.get(ref), src.length, sum(src)].join("\t"));
  if (dumpDir) fs.writeFileSync(require("path").join(dumpDir, path + ".lua"), src);
}
rows.sort();
process.stdout.write(rows.join("\n") + "\n");
