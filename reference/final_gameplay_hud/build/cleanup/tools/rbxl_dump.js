// Reads a binary Roblox place (.rbxl) and writes the instance tree + every script's source, so the require graph can
// be traced offline (same output shape as tools/studio_dump.lua's live dump).
//   node rbxl_dump.js <place.rbxl> <outDir>
// Writes <outDir>/tree.json ([{id, cls, name, parent, path, attrs?, runContext?, disabled?, enabled?}]) and
// <outDir>/src/<path segments>.lua for every LuaSourceContainer.
"use strict";
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const [placePath, outDir] = process.argv.slice(2);
if (!placePath || !outDir) {
  console.error("usage: node rbxl_dump.js <place.rbxl> <outDir>");
  process.exit(1);
}
const file = fs.readFileSync(placePath);
if (file.toString("latin1", 0, 8) !== "<roblox!") throw new Error("not a binary place");

function lz4Block(src, outLen) {
  const out = Buffer.alloc(outLen);
  let i = 0, o = 0;
  while (i < src.length) {
    const token = src[i++];
    let lit = token >> 4;
    if (lit === 15) { let b; do { b = src[i++]; lit += b; } while (b === 255); }
    src.copy(out, o, i, i + lit); i += lit; o += lit;
    if (i >= src.length) break;
    const off = src[i] | (src[i + 1] << 8); i += 2;
    let mlen = token & 15;
    if (mlen === 15) { let b; do { b = src[i++]; mlen += b; } while (b === 255); }
    mlen += 4;
    for (let k = 0; k < mlen; k++) { out[o] = out[o - off]; o++; }
  }
  return out;
}

function chunkData(off) {
  const name = file.toString("latin1", off, off + 4);
  const clen = file.readUInt32LE(off + 4), ulen = file.readUInt32LE(off + 8);
  const start = off + 16;
  let data;
  if (clen === 0) data = file.subarray(start, start + ulen);
  else {
    const raw = file.subarray(start, start + clen);
    if (raw.readUInt32LE(0) === 0xfd2fb528) data = zlib.zstdDecompressSync(raw);
    else data = lz4Block(raw, ulen);
  }
  return { name, data, next: start + (clen || ulen) };
}

class Reader {
  constructor(buf) { this.b = buf; this.o = 0; }
  u8() { return this.b[this.o++]; }
  u32() { const v = this.b.readUInt32LE(this.o); this.o += 4; return v; }
  str() { const n = this.u32(); const s = this.b.subarray(this.o, this.o + n); this.o += n; return s; }
  interleavedU32(n) {
    const b = this.b, base = this.o, out = new Array(n);
    for (let i = 0; i < n; i++) {
      out[i] = ((b[base + i] << 24) | (b[base + n + i] << 16) | (b[base + 2 * n + i] << 8) | b[base + 3 * n + i]) >>> 0;
    }
    this.o += 4 * n;
    return out;
  }
  interleavedI32(n) { return this.interleavedU32(n).map((x) => (x >>> 1) ^ -(x & 1)); }
  refs(n) { const v = this.interleavedI32(n); for (let i = 1; i < n; i++) v[i] += v[i - 1]; return v; }
}

const classes = new Map(); // classId -> {name, refs}
const inst = new Map(); // ref -> {id, cls, props}
const shared = [];
let off = 32;
for (;;) {
  const { name, data, next } = chunkData(off);
  off = next;
  const r = new Reader(data);
  if (name === "INST") {
    const classId = r.u32(), className = r.str().toString("utf8"), fmt = r.u8(), n = r.u32();
    const refs = r.refs(n);
    classes.set(classId, { name: className, refs });
    for (const ref of refs) inst.set(ref, { id: ref, cls: className, props: {} });
  } else if (name === "SSTR") {
    r.u32();
    const n = r.u32();
    for (let i = 0; i < n; i++) { r.o += 16; shared.push(r.str()); }
  } else if (name === "PROP") {
    const classId = r.u32(), prop = r.str().toString("utf8"), type = r.u8();
    const cls = classes.get(classId);
    const want = ["Name", "Source", "AttributesSerialize", "Disabled", "Enabled", "RunContext", "LinkedSource"];
    if (!want.includes(prop)) continue;
    const n = cls.refs.length;
    let values;
    if (type === 0x01 || type === 0x1d) { values = []; for (let i = 0; i < n; i++) values.push(r.str()); }
    else if (type === 0x1c) values = r.interleavedU32(n).map((k) => shared[k]);
    else if (type === 0x02) { values = []; for (let i = 0; i < n; i++) values.push(r.u8() !== 0); }
    else if (type === 0x12) values = r.interleavedU32(n);
    else continue;
    cls.refs.forEach((ref, i) => { inst.get(ref).props[prop] = values[i]; });
  } else if (name === "PRNT") {
    r.u8();
    const n = r.u32();
    const kids = r.refs(n), parents = r.refs(n);
    for (let i = 0; i < n; i++) { const it = inst.get(kids[i]); if (it) it.parent = parents[i]; }
  } else if (name === "END\0") break;
}

// Attributes blob -> plain values (the types this place's GUI attributes use; anything else stops that blob).
function readAttrs(buf) {
  if (!buf || buf.length < 4) return undefined;
  const r = new Reader(buf), out = {};
  try {
    const n = r.u32();
    for (let i = 0; i < n; i++) {
      const key = r.str().toString("utf8"), t = r.u8();
      const f32 = () => { const v = r.b.readFloatLE(r.o); r.o += 4; return v; };
      const f64 = () => { const v = r.b.readDoubleLE(r.o); r.o += 8; return v; };
      if (t === 0x02) out[key] = r.str().toString("utf8");
      else if (t === 0x03) out[key] = r.u8() !== 0;
      else if (t === 0x05) out[key] = f32();
      else if (t === 0x06) out[key] = f64();
      else if (t === 0x09) { const s = f32(); const o = r.b.readInt32LE(r.o); r.o += 4; out[key] = { UDim: [s, o] }; }
      else if (t === 0x0a) { const v = []; for (let k = 0; k < 2; k++) { v.push(f32()); v.push(r.b.readInt32LE(r.o)); r.o += 4; } out[key] = { UDim2: v }; }
      else if (t === 0x0e) { out[key] = { BrickColor: r.u32() }; }
      else if (t === 0x0f) out[key] = { Color3: [f32(), f32(), f32()] };
      else if (t === 0x10) out[key] = { Vector2: [f32(), f32()] };
      else if (t === 0x11) out[key] = { Vector3: [f32(), f32(), f32()] };
      else if (t === 0x15) { const e = r.str().toString("utf8"); out[key] = { Enum: e, Value: r.u32() }; }
      else if (t === 0x1b) out[key] = { NumberRange: [f32(), f32()] };
      else { out[key] = { unknownType: t }; break; }
    }
  } catch (e) { out.__error = String(e); }
  return out;
}

// Paths: "game.<Service>.<A>.<B>", names with dots kept as is (display only), file paths with "/".
const byId = inst;
const rows = [];
const pathCache = new Map();
function segs(it) {
  if (pathCache.has(it.id)) return pathCache.get(it.id);
  const name = (it.props.Name || Buffer.from(it.cls)).toString("utf8");
  const p = it.parent === undefined || it.parent === -1 || !byId.has(it.parent) ? [name] : segs(byId.get(it.parent)).concat([name]);
  pathCache.set(it.id, p);
  return p;
}
fs.mkdirSync(path.join(outDir, "src"), { recursive: true });
const usedFiles = new Set();
const SCRIPT = new Set(["Script", "LocalScript", "ModuleScript"]);
for (const it of inst.values()) {
  const s = segs(it);
  const row = { id: it.id, cls: it.cls, name: s[s.length - 1], parent: it.parent === -1 ? null : it.parent, path: s.join(".") };
  const attrs = readAttrs(it.props.AttributesSerialize);
  if (attrs && Object.keys(attrs).length) row.attrs = attrs;
  if (it.props.Disabled !== undefined) row.disabled = it.props.Disabled;
  if (it.props.Enabled !== undefined) row.enabled = it.props.Enabled;
  if (it.props.RunContext !== undefined) row.runContext = it.props.RunContext;
  if (SCRIPT.has(it.cls)) {
    let rel = s.map((x) => x.replace(/[\/\\:]/g, "_")).join("/");
    let file = rel + ".lua", k = 2;
    while (usedFiles.has(file)) file = rel + "#" + k++ + ".lua";
    usedFiles.add(file);
    const src = it.props.Source || Buffer.alloc(0);
    fs.mkdirSync(path.join(outDir, "src", path.dirname(file)), { recursive: true });
    fs.writeFileSync(path.join(outDir, "src", file), src);
    row.file = file;
    row.bytes = src.length;
  }
  rows.push(row);
}
fs.writeFileSync(path.join(outDir, "tree.json"), JSON.stringify(rows));
console.log("instances", rows.length, "scripts", rows.filter((r) => r.file).length);
