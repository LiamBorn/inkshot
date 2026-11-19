# audit-hud-ui round 7 (phone / touch layout), part B: client_ui_hud#28, the HUD's top row against Roblox's top bar.
#   GameplayHUDNew.TopBarClear (false): when the HUD binds, each top-row part whose box reaches Roblox's own top-bar buttons
#   (GuiService.TopbarInset: the band's occupied left / right ends) starts TopBarGap px below the band; parts in the band's
#   free middle keep their place. Measured 11-14 03:39Z (Play, PC): TopbarInset (208, 0)-(1464, 58), nothing at the right;
#   on a 393 pt phone only the full top-10 roster's left end reaches it.
#   ServerStatus: its phone placement keeps the home's offsets (today's template has none: no change) so a pushed status row
#   stays pushed on a phone.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
AFTER = os.path.join(HERE, "..", "after")
DUMP = os.path.join(HERE, "..", "..", "dead_code", "dump", "src")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens."
HN = U + "GameplayHUDNew"
SS = U + "GameplayHUDNew.ServerStatus"
BASES = {HN: 816128839, SS: 991531194}
SOURCES = {HN: os.path.join(AFTER, HN + ".lua"), SS: os.path.join(DUMP, "s991531194_18617.lua")}
NOTE = "(2026-11-14, audit client_ui_hud#28; DECISIONS_OVERNIGHT Round 7)"

SW = {}
SW[HN] = [
    ('local Players = game:GetService("Players")\n',
     'local GuiService = game:GetService("GuiService") -- ' + NOTE + ' TopbarInset\nlocal Players = game:GetService("Players")\n'),
    ("GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission\n",
     "GameplayHUDNew.SameGPress = true -- (2026-11-13, R5-1) the recommended option, under the user's standing permission\n"
     "-- " + NOTE + " the top row against Roblox's own top bar. The HUD ScreenGui\n"
     "-- (DeviceSafeInsets, IgnoreGuiInset) shares the top bar's band; Roblox's buttons take only its top-left corner\n"
     "-- (GuiService.TopbarInset: 208 x 58 px measured on PC, nothing at the right), so on a short screen (a phone) the full\n"
     "-- top-10 roster's left end reaches them. true: when the HUD binds, each TopRow part whose box reaches Roblox's buttons\n"
     "-- starts TopBarGap px below the band (the parts in its free middle keep their place); false (default) = today's places\n"
     "GameplayHUDNew.TopBarClear = false\n"
     "GameplayHUDNew.TopBarGap = 4\n"
     "GameplayHUDNew.TopRow = { \"Timer\", \"PointsL\", \"PointsR\", \"Top10\", \"ServerStatus\", \"TagCounter\", \"ModeLabel\" }\n"),
    ("\tif Ui.gui(root, \"Abilities.AbilityX\") == nil or (Ui.gui(root, \"AllyPoints\") == nil and not trythis) then\n\t\treturn nil\n\tend\n\tlocal self = setmetatable({\n",
     "\tif Ui.gui(root, \"Abilities.AbilityX\") == nil or (Ui.gui(root, \"AllyPoints\") == nil and not trythis) then\n\t\treturn nil\n\tend\n"
     "\t-- " + NOTE + " TopBarClear (off by default): before any part's home is\n"
     "\t-- read, the top-row parts that reach Roblox's top-bar buttons move below them (the top bar up, the screen laid out)\n"
     "\tif GameplayHUDNew.TopBarClear == true and root:IsA(\"GuiObject\") then\n"
     "\t\tlocal inset = GuiService.TopbarInset\n"
     "\t\tlocal at, size = gui.AbsolutePosition, gui.AbsoluteSize\n"
     "\t\tif inset.Max.Y > 0 and size.X > 0 and size.Y > 0 then\n"
     "\t\t\tGameplayHUDNew.clearTopBar(root, { X = at.X, Y = at.Y, W = size.X, H = size.Y }, inset)\n"
     "\t\tend\n"
     "\tend\n"
     "\tlocal self = setmetatable({\n"),
    ("function GameplayHUDNew.new(options: Options): GameplayHUDNew?\n",
     "-- " + NOTE + " a part's box (px) in its parent's box: scale + offset, its\n"
     "-- AnchorPoint, then its UIAspectRatioConstraint (as the engine lays it out; no rotation)\n"
     "type TopBox = { X: number, Y: number, W: number, H: number }\n"
     "function GameplayHUDNew.layoutBox(object: GuiObject, parent: TopBox): TopBox\n"
     "\tlocal w = parent.W * object.Size.X.Scale + object.Size.X.Offset\n"
     "\tlocal h = parent.H * object.Size.Y.Scale + object.Size.Y.Offset\n"
     "\tlocal x = parent.X + parent.W * object.Position.X.Scale + object.Position.X.Offset\n"
     "\tlocal y = parent.Y + parent.H * object.Position.Y.Scale + object.Position.Y.Offset\n"
     "\tlocal c = object:FindFirstChildOfClass(\"UIAspectRatioConstraint\")\n"
     "\tif c ~= nil and c.AspectRatio > 0 and w > 0 and h > 0 then\n"
     "\t\tlocal ratio = c.AspectRatio\n"
     "\t\tif c.AspectType == Enum.AspectType.FitWithinMaxSize then\n"
     "\t\t\tif w / h > ratio then\n"
     "\t\t\t\tw = h * ratio\n"
     "\t\t\telse\n"
     "\t\t\t\th = w / ratio\n"
     "\t\t\tend\n"
     "\t\telseif c.DominantAxis == Enum.DominantAxis.Width then\n"
     "\t\t\th = w / ratio\n"
     "\t\telse\n"
     "\t\t\tw = h * ratio\n"
     "\t\tend\n"
     "\tend\n"
     "\treturn { X = x - w * object.AnchorPoint.X, Y = y - h * object.AnchorPoint.Y, W = w, H = h }\n"
     "end\n\n"
     "-- " + NOTE + " how far down (px) a box (screen px) must move to clear\n"
     "-- Roblox's buttons: they take the band (y under inset.Max.Y) left of inset.Min.X and right of inset.Max.X; 0 when the\n"
     "-- box does not reach them (or there is no top bar)\n"
     "function GameplayHUDNew.topBarPush(box: TopBox, inset: Rect, gap: number): number\n"
     "\tlocal band = inset.Max.Y\n"
     "\tif band <= 0 or box.Y >= band then\n"
     "\t\treturn 0\n"
     "\tend\n"
     "\tif box.X >= inset.Min.X and box.X + box.W <= inset.Max.X then\n"
     "\t\treturn 0\n"
     "\tend\n"
     "\treturn band + gap - box.Y\n"
     "end\n\n"
     "-- " + NOTE + " TopBarClear: the TopRow parts of `root` that reach Roblox's\n"
     "-- buttons move below the band (their Position's Y offset; each keeps its push in a TopBarPush attribute). `screen` =\n"
     "-- the HUD ScreenGui's box in screen px (AbsolutePosition / AbsoluteSize), `inset` = GuiService.TopbarInset. Returns\n"
     "-- the pushes made (part name -> px).\n"
     "function GameplayHUDNew.clearTopBar(root: GuiObject, screen: TopBox, inset: Rect, gap: number?): { [string]: number }\n"
     "\tlocal pushed: { [string]: number } = {}\n"
     "\tlocal rootBox = GameplayHUDNew.layoutBox(root, screen)\n"
     "\tfor _, name in GameplayHUDNew.TopRow do\n"
     "\t\tlocal part = root:FindFirstChild(name)\n"
     "\t\tif part ~= nil and part:IsA(\"GuiObject\") and part.Visible then\n"
     "\t\t\tlocal push = math.ceil(GameplayHUDNew.topBarPush(GameplayHUDNew.layoutBox(part, rootBox), inset, gap or GameplayHUDNew.TopBarGap))\n"
     "\t\t\tif push > 0 then\n"
     "\t\t\t\tlocal p = part.Position\n"
     "\t\t\t\tpart.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + push)\n"
     "\t\t\t\tpart:SetAttribute(\"TopBarPush\", push)\n"
     "\t\t\t\tpushed[name] = push\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\tend\n"
     "\treturn pushed\n"
     "end\n\n"
     "function GameplayHUDNew.new(options: Options): GameplayHUDNew?\n"),
]
SW[SS] = [
    ("\t\tlocal position = UDim2.fromScale(\n"
     "\t\t\thome.X.Scale - (scale - 1) * px / 2 / math.max(parent.AbsoluteSize.X, 1),\n"
     "\t\t\thome.Y.Scale + (scale - 1) * py / 2 / math.max(parent.AbsoluteSize.Y, 1)\n"
     "\t\t)\n",
     "\t\t-- " + NOTE + " the home's offsets stay (a TopBarClear push; today's\n"
     "\t\t-- template has none, so the place is the same)\n"
     "\t\tlocal position = UDim2.new(\n"
     "\t\t\thome.X.Scale - (scale - 1) * px / 2 / math.max(parent.AbsoluteSize.X, 1),\n"
     "\t\t\thome.X.Offset,\n"
     "\t\t\thome.Y.Scale + (scale - 1) * py / 2 / math.max(parent.AbsoluteSize.Y, 1),\n"
     "\t\t\thome.Y.Offset\n"
     "\t\t)\n"),
]

def apply(path, out_dir):
    src = open(SOURCES[path], "rb").read()
    assert h(src) == BASES[path], (path, h(src))
    text = src.decode("utf8")
    for o, n in SW[path]:
        assert text.count(o) == 1, (path, o[:80], text.count(o))
        text = text.replace(o, n)
    for o, n in SW[path]:
        for line in n.split("\n"):
            assert not line.lstrip().startswith("("), line
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, out_dir), exist_ok=True)
    open(os.path.join(HERE, out_dir, path + ".lua"), "wb").write(out)
    # the before copy for the record (first time this chat touches ServerStatus)
    bdir = os.path.join(HERE, "..", "before")
    bpath = os.path.join(bdir, path + ".lua")
    if not os.path.exists(bpath):
        open(bpath, "wb").write(src)
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], BASES[path], h(out), len(src), len(out)))
    return {"Path": path, "Base": BASES[path], "After": h(out), "Swaps": [[o, n] for o, n in SW[path]]}

if __name__ == "__main__":
    plan = [apply(p, "after_b") for p in (HN, SS)]
    json.dump(plan, open(os.path.join(HERE, "plan_r7b.json"), "w"), indent=1)
