"""Stage a local text file into Studio without HTTP (CONTRACT 2.1): chunks (cut at line ends) appended to a
non-Archivable StringValue ServerStorage.ShopV2ImportStage.<name>; prints length + (h*31+byte) % 2^32 for the final check.
usage: python3 stage2.py <file> <name> [--max 23000]"""
import argparse, os
ap = argparse.ArgumentParser(); ap.add_argument("file"); ap.add_argument("name"); ap.add_argument("--max", type=int, default=23000)
a = ap.parse_args()
data = open(a.file, "rb").read(); text = data.decode("utf-8")
h = 0
for b in data: h = (h * 31 + b) % 2**32
level = 4
while ("]" + "=" * level + "]") in text: level += 1
ob, cb = "[" + "=" * level + "[", "]" + "=" * level + "]"
chunks, start = [], 0
while start < len(text):
    end = min(len(text), start + a.max)
    if end < len(text):
        cut = text.rfind("\n", start, end)
        assert cut > start
        end = cut + 1
    chunks.append(text[start:end]); start = end
os.makedirs("stage_out", exist_ok=True)
for i, c in enumerate(chunks, 1):
    lead = '"\\n" .. ' if c.startswith("\n") else ""
    first = "" if i == 1 else "v.Value .. "
    code = ('local f = game.ServerStorage:FindFirstChild("ShopV2ImportStage")\n'
            'if not f then f = Instance.new("Folder"); f.Name = "ShopV2ImportStage"; f.Archivable = false; f.Parent = game.ServerStorage end\n'
            'local v = f:FindFirstChild("%s")\n'
            'if not v then v = Instance.new("StringValue"); v.Name = "%s"; v.Archivable = false; v.Parent = f end\n'
            'v.Value = %s%s%s%s%s\nreturn "%s part %d/%d: " .. #v.Value\n') % (a.name, a.name, first, lead, ob, c, cb, a.name, i, len(chunks))
    open("stage_out/%s_%d.lua" % (a.name, i), "w", encoding="utf-8").write(code)
print(a.name, "bytes", len(data), "checksum", h, "chunks", len(chunks), [len(c.encode()) for c in chunks])
