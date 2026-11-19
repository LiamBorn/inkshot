"""Stage a local text file into Studio without HTTP (CONTRACT 2.1): split it into chunks at line ends and print, per
chunk, the execute_luau code that appends it to a non-Archivable StringValue ServerStorage.ShopImportStage.<name>.
Also prints the file's length + (h*31+byte) % 2^32 checksum for the final check.
usage: python3 stage.py <file> <name> [--max 24000] [--out dir]"""
import argparse, os
ap = argparse.ArgumentParser()
ap.add_argument("file"); ap.add_argument("name")
ap.add_argument("--max", type=int, default=24000)
ap.add_argument("--out", default="stage_out")
a = ap.parse_args()
data = open(a.file, "rb").read()
text = data.decode("utf-8")
h = 0
for b in data: h = (h * 31 + b) % 2**32
level = 4
while ("]" + "=" * level + "]") in text: level += 1
open_b, close_b = "[" + "=" * level + "[", "]" + "=" * level + "]"
chunks, start = [], 0
while start < len(text):
    end = min(len(text), start + a.max)
    if end < len(text):
        cut = text.rfind("\n", start, end)
        while cut > start and cut + 1 < len(text) and text[cut + 1] == "\n":
            cut = text.rfind("\n", start, cut)
        assert cut > start, "no line break to cut at"
        end = cut + 1
    chunks.append(text[start:end]); start = end
os.makedirs(a.out, exist_ok=True)
for i, c in enumerate(chunks, 1):
    lead = '"\\n" .. ' if c.startswith("\n") else ""
    first = "" if i == 1 else "v.Value .. "
    code = ('local f = game.ServerStorage:FindFirstChild("ShopImportStage")\n'
            'if not f then f = Instance.new("Folder"); f.Name = "ShopImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end\n'
            'local v = f:FindFirstChild("%s")\n'
            'if not v then v = Instance.new("StringValue"); v.Name = "%s"; v.Archivable = true; v.Parent = f end\n'
            'v.Value = %s%s%s%s%s\nreturn "%s part %d/%d: " .. #v.Value\n') % (a.name, a.name, first, lead, open_b, c, close_b, a.name, i, len(chunks))
    open(os.path.join(a.out, "%s_%d.lua" % (a.name, i)), "w", encoding="utf-8").write(code)
print(a.name, "bytes", len(data), "checksum", h, "chunks", len(chunks), [len(c.encode()) for c in chunks], "level", level)
