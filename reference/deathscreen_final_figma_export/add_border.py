"""DeathScreenFinal import: add the slime border (Figma Group 383 › Slime Border, 1025:586) and the reused uploads.

Run after prepare.py and the upload of R1-R6 (uploads.json), before gen_build.py:
    python3 add_border.py
The border is the same art as the 2026-10-06 export (border_1_5x.png vs ../deathscreen_export/border_1_5x.png: mean
0.09/255, max 14/255 on a few anti-aliased edge pixels), so it reuses the live screen's pictures, no uploads:
  - 8 tiles (3 x 3 grid, empty centre), each a white tint picture (ImageColor3 = the design magenta 224,0,208, the
    killer's ink at runtime) + a white `Shine` child; the top row has the 9 drips cut out (DripsCut);
  - `Drips`: the 9 cut-out drips, tint + Shine each, behind the tiles (the band hides their tops).
Ids, boxes and attributes = StarterGui.UI.SplattedScreen.Screen.Border as read on 2026-10-21 (live_border.json).
The exact coloured tiles (pixel-identical to Figma) stay recorded on each tile as attribute PinkImage.
Also: R7 (KillerGun, raw 6449d453) is byte-identical to the 2026-10-17 import's R7 -> reuse its id.

Writes: plan.lua (border lines appended as i=24..), pieces.json (owner keys R7..R41), uploads.json (R7..R41),
reuse.json (every reused key: id + where it comes from), post_border.lua (Studio, run once after post_build.lua)."""
import json
import re

INK = (224, 0, 208)
DW, DH = 1920, 1080

border = json.load(open("live_border.json"))
tiles = border["tiles"]
drips = border["drips"]

plan_lines = [l.strip().rstrip(",") for l in open("plan.lua", encoding="utf-8") if l.strip() and l.strip() not in ("{", "}")]
assert not any('n="Border"' in l for l in plan_lines), "plan.lua already has the border"
last = max(int(re.match(r"\{i=(\d+),", l).group(1)) for l in plan_lines)
assert last == 23, last

uploads = json.load(open("uploads.json"))
pieces = json.load(open("pieces.json"))
reuse = {"R7": {"id": "rbxassetid://133949615351011", "part": "SplatCard/KillerGun",
                "from": "2026-10-17 import R7 (../deathscreen_inkshot_figma_export): the same file, raw/6449d453.png"}}

def g(v):
    return ("%.3f" % v).rstrip("0").rstrip(".")

lines = []
i = last
key = 7
def add(line):
    global i
    i += 1
    lines.append(line.replace("{i=?", "{i=%d" % i, 1))
    return i

def pic(name, asset, part, src):
    global key
    key += 1
    k = "R%d" % key
    reuse[k] = {"id": asset, "part": part, "from": src}
    return k

b = add('{i=?,p=0,k="F",n="Border",cx=960,cy=540,w=1920,h=1080}')
d = add('{i=?,p=%d,k="F",n="Drips",cx=960,cy=540,w=1920,h=1080}' % b)
for dr in drips:
    cx, cy = dr["P"][0] * DW, dr["P"][1] * DH
    w, h = dr["S"][0] * DW, dr["S"][1] * DH
    geo = "cx=%s,cy=%s,w=%s,h=%s" % (g(cx), g(cy), g(w), g(h))
    kt = pic(dr["Name"], dr["Tint"], "Border/Drips/" + dr["Name"], "live Border.Drips (2026-10-09 goo build, ../deathscreen_goo)")
    add('{i=?,p=%d,k="L",n="%s",tint={%d,%d,%d},img="%s",%s}' % (d, dr["Name"], *INK, kt, geo))
    ks = pic(dr["Name"] + "Shine", dr["Shine"], "Border/Drips/%sShine" % dr["Name"], "live Border.Drips (2026-10-09 goo build, ../deathscreen_goo)")
    add('{i=?,p=%d,k="L",n="%sShine",img="%s",%s}' % (d, dr["Name"], ks, geo))
for t in tiles:
    r, c = int(t["Name"][5]), int(t["Name"][7])
    src = "live Border (2026-10-06 tint split, ../deathscreen_export/tint" + (" + 2026-10-09 drips cut, ../deathscreen_goo/tiles)" if t.get("DripsCut") else ")")
    kt = pic(t["Name"], t["Tint"], "Border/" + t["Name"], src)
    ti = add('{i=?,p=%d,k="L",n="%s",tint={%d,%d,%d},img="%s",cx=%d,cy=%d,w=640,h=360}' % (b, t["Name"], *INK, kt, 320 + 640 * c, 180 + 360 * r))
    ks = pic(t["Name"] + "/Shine", t["Shine"], "Border/%s/Shine" % t["Name"], src)
    add('{i=?,p=%d,k="L",n="Shine",img="%s",cx=320,cy=180,w=640,h=360}' % (ti, ks))

open("plan.lua", "w", encoding="utf-8").write("{\n" + ",\n".join(plan_lines + lines) + "\n}\n")
for k, v in reuse.items():
    uploads[k] = v["id"]
    pieces["owner"][k] = k
json.dump(dict(sorted(uploads.items(), key=lambda kv: int(kv[0][1:]))), open("uploads.json", "w"), indent=1)
json.dump(pieces, open("pieces.json", "w"), indent=1)
json.dump(reuse, open("reuse.json", "w"), indent=1)

# ---- post_border.lua: the border on Screen (full screen, under the Board), the live 1 px tile bleed, attributes
def lua_value(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, list) and v and v[0] == "V2":
        return "Vector2.new(%s, %s)" % (v[1], v[2])
    return json.dumps(v)

def attr_block(path, attrs):
    return "".join('\tset(%s, "%s", %s)\n' % (path, k, lua_value(v)) for k, v in sorted(attrs.items()))

body = attr_block("border", border["attrs"]) + attr_block("border.Drips", border["drips_attrs"])
for dr in drips:
    body += attr_block('border.Drips["%s"]' % dr["Name"], dr["Attr"])
    body += attr_block('border.Drips["%sShine"]' % dr["Name"], dr["ShineAttr"])
for t in tiles:
    attrs = {"PinkImage": t["PinkImage"]}
    if t.get("DripsCut"):
        attrs["DripsCut"] = True
    body += attr_block('border["%s"]' % t["Name"], attrs)
    body += attr_block('border["%s"].Shine' % t["Name"], border["shine_attrs"])

post = '''-- DeathScreenFinal import post-build, part 2 (Studio Edit mode; run once after post_build.lua).
-- The border fills the whole screen like the live death screen's: Screen.Border (ZIndex 0) under the 16:9 Board
-- (ZIndex 5). Each tile overlaps its neighbours by 1 px (Size scale 1/3 + 1 px, as live) so no seam shows. The
-- live attributes (notes, NoTint, PinkImage, DripsCut, drip Grow / Start / StretchFrom / StretchTo / DH / PixelSize)
-- are copied from live_border.json. One undo step.
assert(game.PlaceId == 116196356143708, "not the WIP place")
local gui = game.StarterGui.UI.Drafts.DeathScreenFinalScreen_Import
local screen, board = gui.Screen, gui.Screen.Board
local border = board:FindFirstChild("Border") or screen:FindFirstChild("Border")
assert(border, "Border missing")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("DeathScreenFinal import: border on Screen")
local n = 0
local function set(inst, k, v)
	inst:SetAttribute(k, v)
	n += 1
end
local ok, err = pcall(function()
	border.Parent = screen
	border.AnchorPoint = Vector2.new(0.5, 0.5)
	border.Position = UDim2.fromScale(0.5, 0.5)
	border.Size = UDim2.fromScale(1, 1)
	border.ZIndex = 0
	board.ZIndex = 5
	for _, tile in border:GetChildren() do
		if tile:IsA("ImageLabel") and string.match(tile.Name, "^TileR%dC%d$") then
			tile.Size = UDim2.new(tile.Size.X.Scale, 1, tile.Size.Y.Scale, 1)
		end
	end
''' + body + '''	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › DeathScreenFinal (1025:583)")
	gui:SetAttribute("Note", "Figma import 2026-10-21 (reference/deathscreen_final_figma_export/README.md). Draft only: not bound by any game code.")
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error("post_border failed: " .. tostring(err))
end
local anchors = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		anchors += 1
	end
end
return string.format("border on %s (Z%d), board Z%d, %d attributes set, anchors not 0.5,0.5: %d", border.Parent.Name, border.ZIndex, board.ZIndex, n, anchors)
'''
open("post_border.lua", "w", encoding="utf-8").write(post)
print("plan.lua: %d + %d border lines (i=24..%d); keys R7..R%d reused; post_border.lua %d bytes" % (len(plan_lines), len(lines), i, key, len(post.encode())))
