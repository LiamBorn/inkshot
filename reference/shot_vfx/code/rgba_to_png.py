# Joins base64 chunks of an EditableImage RGBA buffer (posted from Studio) and writes a PNG.
#   python3 -I rgba_to_png.py <received dir> <prefix> <width> <height> <out.png>
# Chunks: <prefix>_0.b64, <prefix>_1.b64, ... in order. Pure stdlib (zlib + struct).
import base64
import os
import struct
import sys
import zlib

folder, prefix, width, height, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
parts = []
index = 0
while True:
    path = os.path.join(folder, "%s_%d.b64" % (prefix, index))
    if not os.path.isfile(path):
        break
    parts.append(open(path, "rb").read().strip())
    index += 1
raw = base64.b64decode(b"".join(parts))
expected = width * height * 4
if len(raw) != expected:
    raise SystemExit("got %d bytes, expected %d (%d chunks)" % (len(raw), expected, index))

stride = width * 4
rows = b"".join(b"\x00" + raw[y * stride:(y + 1) * stride] for y in range(height))


def chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


png = b"\x89PNG\r\n\x1a\n"
png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
png += chunk(b"IDAT", zlib.compress(rows, 9))
png += chunk(b"IEND", b"")
open(out, "wb").write(png)
alpha = sum(1 for i in range(3, len(raw), 4 * 97) if raw[i] > 0)
print("wrote", out, width, "x", height, "from", index, "chunks; sampled opaque-ish pixels:", alpha)
