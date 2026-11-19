// Read-only reader for a binary .rbxl: lists every script (path, class, bytes, checksum)
// and a few instance facts (names, Visible, attribute blobs). Usage:
//   node rbxl_scripts.mjs <file.rbxl> <out.json>
import fs from "node:fs";
import zlib from "node:zlib";

const [, , inPath, outPath] = process.argv;
const file = fs.readFileSync(inPath);

if (file.subarray(0, 8).toString("latin1") !== "<roblox!") throw new Error("not a binary rbxl");
const classCount = file.readInt32LE(16);
const instanceCount = file.readInt32LE(20);

function lz4(src, outLen) {
	const dst = Buffer.allocUnsafe(outLen);
	let s = 0, d = 0;
	const n = src.length;
	while (s < n) {
		const token = src[s++];
		let lit = token >>> 4;
		if (lit === 15) { let b; do { b = src[s++]; lit += b; } while (b === 255); }
		src.copy(dst, d, s, s + lit); s += lit; d += lit;
		if (s >= n) break;
		const off = src[s] | (src[s + 1] << 8); s += 2;
		let ml = token & 15;
		if (ml === 15) { let b; do { b = src[s++]; ml += b; } while (b === 255); }
		ml += 4;
		let m = d - off;
		for (let i = 0; i < ml; i++) dst[d++] = dst[m++];
	}
	if (d !== outLen) throw new Error(`lz4 size ${d} != ${outLen}`);
	return dst;
}

function chunkData(pos) {
	const name = file.subarray(pos, pos + 4).toString("latin1");
	const clen = file.readUInt32LE(pos + 4);
	const ulen = file.readUInt32LE(pos + 8);
	const start = pos + 16;
	let data, how;
	if (clen === 0) { data = file.subarray(start, start + ulen); how = "raw"; }
	else {
		const raw = file.subarray(start, start + clen);
		if (raw.length >= 4 && raw.readUInt32LE(0) === 0xfd2fb528) { data = zlib.zstdDecompressSync(raw); how = "zstd"; }
		else { data = lz4(raw, ulen); how = "lz4"; }
		if (data.length !== ulen) throw new Error(`chunk ${name} size ${data.length} != ${ulen}`);
	}
	return { name, data, next: start + (clen === 0 ? ulen : clen), how };
}

function str(buf, pos) {
	const len = buf.readUInt32LE(pos);
	return [buf.subarray(pos + 4, pos + 4 + len), pos + 4 + len];
}

function interleavedI32(buf, pos, count) {
	const out = new Int32Array(count);
	for (let i = 0; i < count; i++) {
		const v = ((buf[pos + i] << 24) | (buf[pos + count + i] << 16) | (buf[pos + 2 * count + i] << 8) | buf[pos + 3 * count + i]) >>> 0;
		out[i] = (v >>> 1) ^ -(v & 1);
	}
	return out;
}

function referents(buf, pos, count) {
	const out = interleavedI32(buf, pos, count);
	let acc = 0;
	for (let i = 0; i < count; i++) { acc += out[i]; out[i] = acc; }
	return out;
}

const classes = new Map(); // classId -> { name, refs }
const inst = new Map(); // referent -> { cls, name, parent, source, attrs, visible }
const how = {};
const propTypes = {};

let pos = 32;
let chunks = 0;
for (;;) {
	const c = chunkData(pos);
	pos = c.next;
	chunks++;
	how[c.how] = (how[c.how] || 0) + 1;
	const d = c.data;
	if (c.name === "INST") {
		const classId = d.readUInt32LE(0);
		const [nameBuf, p1] = str(d, 4);
		const count = d.readUInt32LE(p1 + 1);
		const refs = referents(d, p1 + 5, count);
		const cls = nameBuf.toString("utf8");
		classes.set(classId, { name: cls, refs });
		for (const r of refs) inst.set(r, { cls, name: "?", parent: -1 });
	} else if (c.name === "PROP") {
		const classId = d.readUInt32LE(0);
		const [propBuf, p1] = str(d, 4);
		const prop = propBuf.toString("latin1");
		const type = d[p1];
		const cl = classes.get(classId);
		if (!cl) continue;
		if (prop === "Name" || prop === "Source" || prop === "AttributesSerialize") {
			propTypes[prop] = propTypes[prop] || {};
			propTypes[prop][type] = (propTypes[prop][type] || 0) + 1;
			if (type !== 0x01) continue;
			let p = p1 + 1;
			for (const r of cl.refs) {
				const [v, np] = str(d, p);
				p = np;
				const rec = inst.get(r);
				if (prop === "Name") rec.name = v.toString("utf8");
				else if (prop === "Source") rec.source = Buffer.from(v);
				else if (v.length > 0) rec.attrs = Buffer.from(v);
			}
		} else if (prop === "Visible" && type === 0x02) {
			let p = p1 + 1;
			for (const r of cl.refs) inst.get(r).visible = d[p++] !== 0;
		}
	} else if (c.name === "PRNT") {
		const count = d.readUInt32LE(1);
		const kids = referents(d, 5, count);
		const parents = referents(d, 5 + 4 * count, count);
		for (let i = 0; i < count; i++) {
			const rec = inst.get(kids[i]);
			if (rec) rec.parent = parents[i];
		}
	} else if (c.name === "END\0") break;
	if (pos >= file.length) break;
}

const pathCache = new Map();
function pathOf(r) {
	if (pathCache.has(r)) return pathCache.get(r);
	const rec = inst.get(r);
	let p;
	if (!rec) p = "?";
	else if (rec.parent === -1 || !inst.has(rec.parent)) p = rec.name;
	else p = pathOf(rec.parent) + "." + rec.name;
	pathCache.set(r, p);
	return p;
}

function checksum(buf) {
	let h = 0;
	for (let i = 0; i < buf.length; i++) h = (Math.imul(h, 31) + buf[i]) >>> 0;
	return h;
}

const kidsOf = new Map();
for (const [r, rec] of inst) {
	if (!kidsOf.has(rec.parent)) kidsOf.set(rec.parent, []);
	kidsOf.get(rec.parent).push(r);
}

const scripts = [];
const nodes = [];
for (const [r, rec] of inst) {
	const path = pathOf(r);
	if (rec.source !== undefined) scripts.push({ path, cls: rec.cls, bytes: rec.source.length, sum: checksum(rec.source) });
	nodes.push({
		path, cls: rec.cls,
		kids: (kidsOf.get(r) || []).length,
		visible: rec.visible,
		attrs: rec.attrs ? rec.attrs.toString("base64") : undefined,
	});
}

fs.writeFileSync(outPath, JSON.stringify({ classCount, instanceCount, chunks, how, propTypes, scripts, nodes }));
console.log(JSON.stringify({ classCount, instanceCount, parsedInstances: inst.size, chunks, how, propTypes, scripts: scripts.length }));

// Optional: node rbxl_scripts.mjs in out.json dumpDir suffix...  -> writes the matching scripts' sources ("*" = every script)
const dumpDir = process.argv[4];
if (dumpDir) {
	fs.mkdirSync(dumpDir, { recursive: true });
	const wanted = process.argv.slice(5);
	for (const [r, rec] of inst) {
		if (rec.source === undefined) continue;
		const p = pathOf(r);
		if (wanted.includes("*") || wanted.some((w) => p === w || p.endsWith("." + w))) fs.writeFileSync(`${dumpDir}/${p}.lua`, rec.source);
	}
}
