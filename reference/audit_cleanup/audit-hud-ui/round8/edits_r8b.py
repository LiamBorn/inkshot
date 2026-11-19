# audit-hud-ui round 8 (client_ui_hud#10, ROUND8.md section F), part B: ResultsScreen + JudgingMeterScreen teardown.
#   ResultsScreen       Destroy also: the LOBBY button's UiFx handle, every fade group back at its authored transparency,
#                       the authored rows back at their homes (place, size, visibility), and the copies this binder made
#                       (rows 6+, the column headers, the Assists / YOU / tag badges, the ResultsSeq scales) go (RUNTIME marks).
#   JudgingMeterScreen  Destroy also: every fade group back at its authored transparency (the bind's Reset faded them out;
#                       a later bind took the faded values as authored and drew nothing), the fills and the markers back at
#                       their places and parents, the moved parts at their homes, the JudgeMeter scales it added go.
# Latent (MatchHud:Destroy has no live caller): nothing changes while bound. Audit/Hud/Teardown pins it.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "after")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController."
RS = U + "MatchHud.Screens.ResultsScreen"
JM = U + "MatchHud.Screens.JudgingMeterScreen"
BASES = {RS: 1146465780, JM: 2315566671}
NOTE = "(2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8)"

SW = {}
SW[RS] = [
    ('local SCALE_NAME = "ResultsSeq"\n',
     'local SCALE_NAME = "ResultsSeq"\n'
     "-- " + NOTE + " RUNTIME marks what this binder makes on the screen (Destroy\n"
     "-- removes them); ownScale is Ui.scaleOf that marks a scale it had to add\n"
     'local RUNTIME = "ResultsRuntime"\n'
     "local function mark(instance: any): any\n"
     "\tinstance:SetAttribute(RUNTIME, true)\n"
     "\treturn instance\n"
     "end\n"
     "local function ownScale(object: Instance, name: string): UIScale\n"
     "\tlocal had = object:FindFirstChild(name)\n"
     "\tlocal scale = Ui.scaleOf(object, name)\n"
     "\tif had == nil then\n"
     "\t\tmark(scale)\n"
     "\tend\n"
     "\treturn scale\n"
     "end\n"),
    ("\t\tassists.Parent = bg\n", "\t\tmark(assists)\n\t\tassists.Parent = bg\n"),
    ("\t\tlocal you = youTemplate:Clone()\n\t\tyou.Parent = frame\n", "\t\tlocal you = youTemplate:Clone()\n\t\tmark(you)\n\t\tyou.Parent = frame\n"),
    ("\t\ttag.Parent = frame\n", "\t\tmark(tag)\n\t\ttag.Parent = frame\n"),
    ("\t\t\tcopy.Visible = false\n\t\t\tcopy.Parent = frame\n", "\t\t\tcopy.Visible = false\n\t\t\tmark(copy)\n\t\t\tcopy.Parent = frame\n"),
    ("\t\theader.Parent = frame\n", "\t\tmark(header)\n\t\theader.Parent = frame\n"),
    ('\t\tcopy.Name = "Row" .. (#team.Rows + 1)\n\t\tcopy.Parent = frame\n', '\t\tcopy.Name = "Row" .. (#team.Rows + 1)\n\t\tmark(copy)\n\t\tcopy.Parent = frame\n'),
    ("\t\t\ttable.insert(view.Homes, { Position = row.Position, Size = row.Size })\n",
     "\t\t\ttable.insert(view.Homes, { Position = row.Position, Size = row.Size, Visible = row.Visible })\n"),
    ("\tHomes: { { Position: UDim2, Size: UDim2 } },\n",
     "\tHomes: { { Position: UDim2, Size: UDim2, Visible: boolean } }, -- (2026-11-14) + Visible: Destroy puts the rows back\n"),
    ("function ResultsScreen.Destroy(self: ResultsScreen)\n\tfor _, connection in self._connections do\n\t\tconnection:Disconnect()\n\tend\n\ttable.clear(self._connections)\nend\n",
     "function ResultsScreen.Destroy(self: ResultsScreen)\n\tfor _, connection in self._connections do\n\t\tconnection:Disconnect()\n\tend\n\ttable.clear(self._connections)\n"
     "\t-- " + NOTE + " a later bind on the same ScreenGui starts from the template:\n"
     "\t-- the LOBBY button's UiFx handle goes; every part is back at its authored transparency (a fade cut short would be\n"
     "\t-- the next bind's authored look); the authored rows are back at their homes; the copies this binder made go\n"
     "\tlocal lobby = self._lobby\n"
     "\tlocal handle = if lobby ~= nil then UiFx.Get(lobby) else nil\n"
     "\tif handle ~= nil then\n"
     "\t\thandle:Destroy()\n"
     "\tend\n"
     "\tfor _, group in { self._bannerGroup, self._barGroup, self._crownGroup, self._xpGroup, self._lobbyGroup } do\n"
     "\t\tsetAlpha(group, 1, true)\n"
     "\tend\n"
     "\tfor _, team in { self._left, self._right } do\n"
     "\t\tif team.HeaderGroup ~= nil then\n"
     "\t\t\tsetAlpha(team.HeaderGroup :: FadeGroup, 1, true)\n"
     "\t\tend\n"
     "\t\tfor index, row in team.Rows do\n"
     "\t\t\tsetAlpha(row.Group, 1, true)\n"
     "\t\t\tlocal home = team.Homes[index]\n"
     "\t\t\tif home ~= nil then\n"
     "\t\t\t\trow.Frame.Position = home.Position\n"
     "\t\t\t\trow.Frame.Size = home.Size\n"
     "\t\t\t\trow.Frame.Visible = home.Visible\n"
     "\t\t\tend\n"
     "\t\t\tlocal highlight, base = row.Highlight, row.HighlightBase\n"
     "\t\t\tif highlight ~= nil and base ~= nil then\n"
     "\t\t\t\thighlight.Color = base.Color\n"
     "\t\t\t\thighlight.Transparency = base.Transparency\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\tend\n"
     "\tfor _, descendant in self._gui:GetDescendants() do\n"
     "\t\tif descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then\n"
     "\t\t\tdescendant:Destroy()\n"
     "\t\tend\n"
     "\tend\n"
     "end\n"),
]
SW[JM] = [
    ('local SCALE_NAME = "JudgeMeter" -- the UIScales this module adds at bind\n',
     'local SCALE_NAME = "JudgeMeter" -- the UIScales this module adds at bind\n'
     'local RUNTIME = "JudgeMeterRuntime" -- ' + NOTE + ' on those scales (Destroy removes them)\n'),
    ("\treturn Ui.scaleOf(object, SCALE_NAME)\nend\n",
     "\tlocal had = object:FindFirstChild(SCALE_NAME)\n"
     "\tlocal scale = Ui.scaleOf(object, SCALE_NAME)\n"
     "\tif had == nil then\n"
     "\t\tscale:SetAttribute(RUNTIME, true)\n"
     "\tend\n"
     "\treturn scale\nend\n"),
    ("\t\t\ttable.insert(dots, { Object = dot, Home = dot.Position, Bob = Ui.scaleOf(dot, SCALE_NAME) })\n",
     "\t\t\ttable.insert(dots, { Object = dot, Home = dot.Position, Bob = scaleOf(dot) :: UIScale })\n"),
    ("\tMarkerGroup: FadeGroup,\n",
     "\tMarkerGroup: FadeGroup,\n"
     "\tFillHome: { [string]: any }?, -- " + NOTE + " authored, put back by Destroy\n"
     "\tMarkerHome: { [string]: any }?,\n"),
    ("\t-- the fill: its span along the track (meter scale); the rotation does not change its box\n",
     "\t-- " + NOTE + " the fill's and the marker's authored places, put back by\n"
     "\t-- Destroy (this bind re-anchors the fill and lifts the marker into the meter; a later bind reads them again)\n"
     "\tlocal fillHome = if fill ~= nil then { AnchorPoint = fill.AnchorPoint, Position = fill.Position, Size = fill.Size, Visible = fill.Visible } else nil\n"
     "\tlocal markerHome = if marker ~= nil\n"
     "\t\tthen { Parent = marker.Parent, Name = marker.Name, AnchorPoint = marker.AnchorPoint, Size = marker.Size, Position = marker.Position, ZIndex = marker.ZIndex, Visible = marker.Visible }\n"
     "\t\telse nil\n\n"
     "\t-- the fill: its span along the track (meter scale); the rotation does not change its box\n"),
    ("\t\tMarkerGroup = fadeGroup({ marker }),\n",
     "\t\tMarkerGroup = fadeGroup({ marker }),\n\t\tFillHome = fillHome,\n\t\tMarkerHome = markerHome,\n"),
    ("function JudgingMeterScreen.Destroy(self: JudgingMeterScreen)\n\tself._destroyed = true\n\tself._data = nil\n\tself._info = nil\nend\n",
     "function JudgingMeterScreen.Destroy(self: JudgingMeterScreen)\n\tself._destroyed = true\n\tself._data = nil\n\tself._info = nil\n"
     "\t-- " + NOTE + " the template as authored again, so a later bind on the\n"
     "\t-- same ScreenGui draws: this bind faded every part out (Reset) and a new bind took those faded values for the\n"
     "\t-- authored ones (nothing left to fade in: it drew nothing); the fills and markers go back to their places and\n"
     "\t-- parents, the moved parts to their homes; the scales this module added go\n"
     "\tfor _, group in self._groups do\n"
     "\t\tsetAlpha(group, 1, true)\n"
     "\tend\n"
     "\tlocal function put(object: Instance?, values: { [string]: any }?)\n"
     "\t\tif object == nil or values == nil then\n"
     "\t\t\treturn\n"
     "\t\tend\n"
     "\t\tlocal target: any = object\n"
     "\t\tif values.Parent ~= nil and target.Parent ~= values.Parent then\n"
     "\t\t\tpcall(function()\n"
     "\t\t\t\ttarget.Parent = values.Parent\n"
     "\t\t\tend)\n"
     "\t\tend\n"
     "\t\tfor property, value in values do\n"
     "\t\t\tif property ~= \"Parent\" then\n"
     "\t\t\t\tpcall(function()\n"
     "\t\t\t\t\ttarget[property] = value\n"
     "\t\t\t\tend)\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\tend\n"
     "\tfor _, side in { self._left, self._right } do\n"
     "\t\tput(side.Fill, side.FillHome)\n"
     "\t\tput(side.Marker, side.MarkerHome)\n"
     "\t\tput(side.Pill, { Position = side.PillHome })\n"
     "\t\tput(side.Value, { Size = side.ValueSize })\n"
     "\tend\n"
     "\tput(self._label, { Position = self._labelHome, Size = self._labelSize, Rotation = self._labelRotation })\n"
     "\tfor _, dot in self._dots do\n"
     "\t\tput(dot.Object, { Position = dot.Home })\n"
     "\tend\n"
     "\tput(self._scores, { Position = self._scoresHome })\n"
     "\tput(self._bar, { Position = self._barHome })\n"
     "\tput(self._meter, { Position = self._meterHome })\n"
     "\tlocal splash = self._splash\n"
     "\tif splash ~= nil then\n"
     "\t\tput(splash, { Position = UDim2.new(splash.Position.X, self._splashY) })\n"
     "\tend\n"
     "\tfor _, descendant in self._gui:GetDescendants() do\n"
     "\t\tif descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then\n"
     "\t\t\tdescendant:Destroy()\n"
     "\t\tend\n"
     "\tend\n"
     "end\n"),
]

RENAMES = {RS: [
    ("Scale = Ui.scaleOf(part, SCALE_NAME)", "Scale = ownScale(part, SCALE_NAME)", 1),
    ("Scale = Ui.scaleOf(drop, SCALE_NAME)", "Scale = ownScale(drop, SCALE_NAME)", 1),
    ("then Ui.scaleOf(winBadge, SCALE_NAME) else nil", "then ownScale(winBadge, SCALE_NAME) else nil", 1),
]}

def apply(path, out_dir):
    src = open(os.path.join(SRC, path + ".lua"), "rb").read()
    assert h(src) == BASES[path], (path, h(src))
    text = src.decode("utf8")
    for o, n in SW[path]:
        assert text.count(o) == 1, (path, o[:80], text.count(o))
        text = text.replace(o, n)
    extra = RENAMES.get(path, [])
    for o, n, c in extra:
        assert text.count(o) == c, (path, o, text.count(o))
        text = text.replace(o, n)
    if path == RS:
        assert text.count("Ui.scaleOf(") == 1, text.count("Ui.scaleOf(")
    for o, n in SW[path]:
        for line in n.split("\n"):
            assert not line.lstrip().startswith("("), line
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, out_dir), exist_ok=True)
    open(os.path.join(HERE, out_dir, path + ".lua"), "wb").write(out)
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], BASES[path], h(out), len(src), len(out)))
    return {"Path": path, "Base": BASES[path], "After": h(out), "Swaps": [[o, n, 1] for o, n in SW[path]] + [[o, n, c] for o, n, c in extra]}

if __name__ == "__main__":
    plan = [apply(p, "after_b") for p in (RS, JM)]
    json.dump(plan, open(os.path.join(HERE, "plan_r8b.json"), "w"), indent=1)
