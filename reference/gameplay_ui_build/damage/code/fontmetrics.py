# Minimal TTF reader: em, hhea/OS2 line metrics and the digits' glyph boxes (no fontTools on this Mac).
import struct, sys

def tables(data):
    num = struct.unpack(">H", data[4:6])[0]
    out = {}
    for i in range(num):
        tag, chk, off, ln = struct.unpack(">4sIII", data[12 + 16 * i: 28 + 16 * i])
        out[tag.decode("latin1")] = (off, ln)
    return out

def cmap4(data, t):
    off, _ = t["cmap"]
    n = struct.unpack(">H", data[off + 2: off + 4])[0]
    best = None
    for i in range(n):
        pid, eid, sub = struct.unpack(">HHI", data[off + 4 + 8 * i: off + 12 + 8 * i])
        fmt = struct.unpack(">H", data[off + sub: off + sub + 2])[0]
        if fmt == 4 and (pid, eid) in ((3, 1), (0, 3), (0, 4), (0, 1), (0, 0)):
            best = off + sub
            break
    if best is None:
        raise SystemExit("no cmap4")
    s = best
    segX2 = struct.unpack(">H", data[s + 6: s + 8])[0]
    seg = segX2 // 2
    ends = struct.unpack(">%dH" % seg, data[s + 14: s + 14 + segX2])
    starts = struct.unpack(">%dH" % seg, data[s + 16 + segX2: s + 16 + 2 * segX2])
    deltas = struct.unpack(">%dh" % seg, data[s + 16 + 2 * segX2: s + 16 + 3 * segX2])
    roff_pos = s + 16 + 3 * segX2
    roffs = struct.unpack(">%dH" % seg, data[roff_pos: roff_pos + segX2])
    def gid(cp):
        for i in range(seg):
            if starts[i] <= cp <= ends[i]:
                if roffs[i] == 0:
                    return (cp + deltas[i]) & 0xFFFF
                addr = roff_pos + 2 * i + roffs[i] + 2 * (cp - starts[i])
                g = struct.unpack(">H", data[addr: addr + 2])[0]
                return (g + deltas[i]) & 0xFFFF if g else 0
        return 0
    return gid

def main(path):
    data = open(path, "rb").read()
    t = tables(data)
    ho = t["head"][0]
    em = struct.unpack(">H", data[ho + 18: ho + 20])[0]
    locfmt = struct.unpack(">h", data[ho + 50: ho + 52])[0]
    hh = t["hhea"][0]
    asc, desc, gap = struct.unpack(">hhh", data[hh + 4: hh + 10])
    o2 = t["OS/2"][0]
    ver = struct.unpack(">H", data[o2: o2 + 2])[0]
    typoA, typoD, typoG, winA, winD = struct.unpack(">hhhHH", data[o2 + 68: o2 + 78])
    cap = struct.unpack(">h", data[o2 + 88: o2 + 90])[0] if ver >= 2 else None
    gid = cmap4(data, t)
    lo = t["loca"][0]
    go = t["glyf"][0]
    def box(g):
        if locfmt == 0:
            a, b = struct.unpack(">HH", data[lo + 2 * g: lo + 2 * g + 4]); a *= 2; b *= 2
        else:
            a, b = struct.unpack(">II", data[lo + 4 * g: lo + 4 * g + 8])
        if a == b:
            return None
        return struct.unpack(">hhhhh", data[go + a: go + a + 10])[1:]
    print(path.split("/")[-1], "em", em, "hhea asc/desc/gap", asc, desc, gap, "typo", typoA, typoD, typoG, "win", winA, winD, "cap", cap)
    tops, bots = [], []
    for ch in "0123456789":
        b = box(gid(ord(ch)))
        tops.append(b[3]); bots.append(b[1])
        print("  ", ch, "box", b, "h/em %.3f" % ((b[3] - b[1]) / em))
    hdig = (max(tops) - min(bots)) / em
    hdig_med = sorted([(tp - bt) for tp, bt in zip(tops, bots)])[5] / em
    for name, line in (("hhea asc-desc+gap", (asc - desc + gap) / em), ("hhea asc-desc", (asc - desc) / em), ("win", (winA + winD) / em), ("typo", (typoA - typoD + typoG) / em)):
        print("   digit/line via %-18s line=%.3f em  digits(max)=%.3f em -> %.3f   median -> %.3f" % (name, line, hdig, hdig / line, hdig_med / line))
    # where the digits sit in the line box (from the top), for centring: top of line = ascender
    for name, a, d in (("hhea", asc, desc), ("win", winA, -winD)):
        line = (a - d)
        print("   %s: digit top at %.3f of line, bottom at %.3f (baseline %.3f)" % (name, (a - max(tops)) / line, (a - min(bots)) / line, a / line))

for p in sys.argv[1:]:
    main(p)
