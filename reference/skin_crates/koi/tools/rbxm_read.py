"""Minimal Roblox binary model (.rbxm) reader: instances, names, CFrames, sizes, content ids, pivots.

  python3 rbxm_read.py <file.rbxm>   -> prints JSON

Supports LZ4 block chunks (pure Python) and uncompressed chunks; zstd chunks are skipped unless the
`zstandard` module is installed. Only the property types needed to inspect a model are decoded.
"""
import json, struct, sys


def lz4_block(src: bytes, out_len: int) -> bytes:
    dst = bytearray()
    i = 0
    n = len(src)
    while i < n:
        token = src[i]; i += 1
        lit = token >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1
                lit += b
                if b != 255:
                    break
        dst += src[i:i + lit]; i += lit
        if i >= n:
            break
        off = src[i] | (src[i + 1] << 8); i += 2
        ml = token & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1
                ml += b
                if b != 255:
                    break
        ml += 4
        start = len(dst) - off
        for k in range(ml):
            dst.append(dst[start + k])
    return bytes(dst[:out_len])


def chunks(data: bytes):
    i = 32  # header: magic(14) + version(2) + classes(4) + instances(4) + reserved(8)
    while i < len(data):
        name = data[i:i + 4].decode("latin1").rstrip("\0")
        clen, ulen, _ = struct.unpack_from("<III", data, i + 4)
        i += 16
        if clen == 0:
            body = data[i:i + ulen]; i += ulen
        else:
            raw = data[i:i + clen]; i += clen
            if raw[:4] == b"\x28\xb5\x2f\xfd":
                try:
                    import zstandard
                    body = zstandard.ZstdDecompressor().decompress(raw, max_output_size=ulen)
                except ImportError:
                    body = None
            else:
                body = lz4_block(raw, ulen)
        yield name, body
        if name == "END":
            break


def untransform_i32(b: bytes, count: int):
    # interleaved big-endian, zigzag
    out = []
    for k in range(count):
        v = (b[k] << 24) | (b[count + k] << 16) | (b[2 * count + k] << 8) | b[3 * count + k]
        out.append((v >> 1) ^ -(v & 1))
    return out


def interleaved_f32(b: bytes, count: int):
    out = []
    for k in range(count):
        v = (b[k] << 24) | (b[count + k] << 16) | (b[2 * count + k] << 8) | b[3 * count + k]
        # roblox float: rotate sign bit from lsb to msb
        v = ((v >> 1) | ((v & 1) << 31)) & 0xFFFFFFFF
        out.append(struct.unpack(">f", struct.pack(">I", v))[0])
    return out


ROT_IDS = {
    0x02: (1, 0, 0, 0, 1, 0, 0, 0, 1), 0x03: (1, 0, 0, 0, 0, -1, 0, 1, 0), 0x05: (1, 0, 0, 0, -1, 0, 0, 0, -1),
    0x06: (1, 0, 0, 0, 0, 1, 0, -1, 0), 0x07: (0, 1, 0, 1, 0, 0, 0, 0, -1), 0x09: (0, 0, 1, 1, 0, 0, 0, 1, 0),
    0x0A: (0, -1, 0, 1, 0, 0, 0, 0, 1), 0x0C: (0, 0, -1, 1, 0, 0, 0, -1, 0), 0x0D: (0, 1, 0, 0, 0, 1, 1, 0, 0),
    0x0E: (0, 0, -1, 0, 1, 0, 1, 0, 0), 0x10: (0, -1, 0, 0, 0, -1, 1, 0, 0), 0x11: (0, 0, 1, 0, -1, 0, 1, 0, 0),
    0x14: (-1, 0, 0, 0, 1, 0, 0, 0, -1), 0x15: (-1, 0, 0, 0, 0, 1, 0, 1, 0), 0x17: (-1, 0, 0, 0, -1, 0, 0, 0, 1),
    0x18: (-1, 0, 0, 0, 0, -1, 0, -1, 0), 0x19: (0, 1, 0, -1, 0, 0, 0, 0, 1), 0x1B: (0, 0, -1, -1, 0, 0, 0, 1, 0),
    0x1C: (0, -1, 0, -1, 0, 0, 0, 0, -1), 0x1E: (0, 0, 1, -1, 0, 0, 0, -1, 0), 0x1F: (0, 1, 0, 0, 0, -1, -1, 0, 0),
    0x20: (0, 0, 1, 0, 1, 0, -1, 0, 0), 0x22: (0, -1, 0, 0, 0, 1, -1, 0, 0), 0x23: (0, 0, -1, 0, -1, 0, -1, 0, 0),
}


def read_cframes(b: bytes, count: int, off: int = 0):
    rots = []
    i = off
    for _ in range(count):
        rid = b[i]; i += 1
        if rid == 0:
            rots.append(struct.unpack_from("<9f", b, i)); i += 36
        else:
            rots.append(ROT_IDS.get(rid, (1, 0, 0, 0, 1, 0, 0, 0, 1)))
    xs = interleaved_f32(b[i:i + 4 * count], count); i += 4 * count
    ys = interleaved_f32(b[i:i + 4 * count], count); i += 4 * count
    zs = interleaved_f32(b[i:i + 4 * count], count); i += 4 * count
    return [{"pos": [xs[k], ys[k], zs[k]], "rot": list(rots[k])} for k in range(count)], i


def read_strings(b: bytes, count: int):
    out, i = [], 0
    for _ in range(count):
        ln = struct.unpack_from("<I", b, i)[0]; i += 4
        out.append(b[i:i + ln].decode("utf8", "replace")); i += ln
    return out


def main(path):
    data = open(path, "rb").read()
    classes = {}  # class id -> {name, refs}
    props = {}  # referent -> {prop: value}
    parents = {}
    for name, body in chunks(data):
        if body is None:
            continue
        if name == "INST":
            cid, = struct.unpack_from("<I", body, 0)
            nlen, = struct.unpack_from("<I", body, 4)
            cname = body[8:8 + nlen].decode()
            i = 8 + nlen
            i += 1  # object format
            count, = struct.unpack_from("<I", body, i); i += 4
            refs = untransform_i32(body[i:i + 4 * count], count)
            acc = 0; real = []
            for r in refs:
                acc += r; real.append(acc)
            classes[cid] = {"class": cname, "refs": real}
            for r in real:
                props.setdefault(r, {})["ClassName"] = cname
        elif name == "PROP":
            cid, = struct.unpack_from("<I", body, 0)
            plen, = struct.unpack_from("<I", body, 4)
            pname = body[8:8 + plen].decode()
            i = 8 + plen
            ptype = body[i]; i += 1
            refs = classes[cid]["refs"]; count = len(refs)
            rest = body[i:]
            vals = None
            try:
                if ptype in (0x01,):  # String
                    vals = read_strings(rest, count)
                elif ptype == 0x02:  # bool
                    vals = [bool(x) for x in rest[:count]]
                elif ptype == 0x04:  # float32
                    vals = interleaved_f32(rest, count)
                elif ptype == 0x0E:  # Vector3
                    xs = interleaved_f32(rest[0:4 * count], count)
                    ys = interleaved_f32(rest[4 * count:8 * count], count)
                    zs = interleaved_f32(rest[8 * count:12 * count], count)
                    vals = [[xs[k], ys[k], zs[k]] for k in range(count)]
                elif ptype == 0x10:  # CFrame
                    vals, _ = read_cframes(rest, count)
                elif ptype == 0x1E:  # OptionalCFrame
                    cfs, j = read_cframes(rest, count, 1)
                    vals = cfs
                elif ptype == 0x1A:  # Color3uint8
                    vals = [[rest[k], rest[count + k], rest[2 * count + k]] for k in range(count)]
                elif ptype == 0x12:  # Enum (u32 interleaved, not zigzag)
                    vals = []
                    for k in range(count):
                        vals.append((rest[k] << 24) | (rest[count + k] << 16) | (rest[2 * count + k] << 8) | rest[3 * count + k])
                elif ptype == 0x13:  # Referent
                    raw = untransform_i32(rest[:4 * count], count)
                    acc = 0; vals = []
                    for r in raw:
                        acc += r; vals.append(acc)
                elif ptype == 0x22:  # Content (newer): skip detailed
                    vals = None
            except Exception as e:  # noqa
                vals = ["<err %s>" % e]
            if vals is not None:
                for r, v in zip(refs, vals):
                    props.setdefault(r, {})[pname] = v
        elif name == "PRNT":
            count, = struct.unpack_from("<I", body, 1)
            ch = untransform_i32(body[5:5 + 4 * count], count)
            pa = untransform_i32(body[5 + 4 * count:5 + 8 * count], count)
            a = 0; b = 0
            for c, p in zip(ch, pa):
                a += c; b += p
                parents[a] = b
    for r, p in parents.items():
        props.setdefault(r, {})["Parent"] = p
    keep = ("ClassName", "Name", "Parent", "CFrame", "size", "InitialSize", "PivotOffset", "MeshId", "TextureID",
            "WorldPivotData", "PrimaryPart", "Material", "Color3uint8", "Transparency", "Anchored", "ScaleFactor",
            "SourceAssetId", "CanCollide", "DoubleSided")
    out = {str(r): {k: v for k, v in p.items() if k in keep} for r, p in props.items()}
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
