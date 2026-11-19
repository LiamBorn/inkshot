# audit-hud-ui round 8 (client_ui_hud#10, ROUND8.md section F), part A: the teardown MatchHud's Destroy did not reach.
#   MatchHud            Destroy cancels the bind pass still waiting for screens, and tears down CombatText, StageMap and
#                       the MatchEndShow (they had no Destroy).
#   MatchEndShow        Destroy: Leave's stage teardown + a flag.
#   StageMapScreen      Destroy: the close well's handlers (now kept) end; the rim, drips, Pose / fit scales, bar segments
#                       and prototypes it made go.
#   CombatTextScreen    Destroy: numbers, shards, pool rows, PopHit, FeedWipe gradients, the scales it added (RUNTIME
#                       marks, ownScale) and the feed's droplet layer go.
# Latent (nothing calls MatchHud:Destroy in the live flow): no look or behaviour change while bound. Audit/Hud/Teardown pins it.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "after")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController."
MH = U + "MatchHud"
ME = U + "MatchHud.MatchEndShow"
SM = U + "MatchHud.Screens.StageMapScreen"
CT = U + "MatchHud.Screens.CombatTextScreen"
BASES = {MH: 28609225, ME: 1888169900, SM: 306643393, CT: 1382609662}
NOTE = "(2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8)"

SW = {}
SW[MH] = [
    ("\t_destroyed: boolean,\n}",
     "\t_destroyed: boolean,\n\t_bindThread: thread?, -- " + NOTE + " the screens' bind pass (Destroy cancels it)\n}"),
    ("\t\t_destroyed = false,\n\t}\n\tlocal self = setmetatable(fields, MatchHud)",
     "\t\t_destroyed = false,\n\t\t_bindThread = nil,\n\t}\n\tlocal self = setmetatable(fields, MatchHud)"),
    ("\ttask.spawn(function()\n\t\tself:_bindScreens()\n\tend)\n",
     "\tself._bindThread = task.spawn(function()\n\t\tself:_bindScreens()\n\tend)\n"),
    ("\tself._destroyed = true\n\tfor _, connection in self._connections do",
     "\tself._destroyed = true\n"
     "\t-- " + NOTE + " a bind pass still waiting for its screens stops here (it bound\n"
     "\t-- nothing after Destroy, but went on waiting up to 40 s per screen)\n"
     "\tlocal bindThread = self._bindThread\n"
     "\tself._bindThread = nil\n"
     "\tif bindThread ~= nil and bindThread ~= coroutine.running() and coroutine.status(bindThread) == \"suspended\" then\n"
     "\t\tpcall(task.cancel, bindThread)\n"
     "\tend\n"
     "\tfor _, connection in self._connections do"),
    ("\tif screens.EnemyBars ~= nil then\n\t\tscreens.EnemyBars:Destroy()\n\tend\nend\n\nreturn MatchHud\n",
     "\tif screens.EnemyBars ~= nil then\n\t\tscreens.EnemyBars:Destroy()\n\tend\n"
     "\t-- " + NOTE + " the combat text, the stage map and the show's 3D stage go too\n"
     "\tfor _, screen in { screens.CombatText, screens.StageMap } :: { any } do\n"
     "\t\tif screen ~= nil and type(screen.Destroy) == \"function\" then\n"
     "\t\t\tscreen:Destroy()\n"
     "\t\tend\n"
     "\tend\n"
     "\tlocal show: any = self._show\n"
     "\tself._show = nil\n"
     "\tif show ~= nil and type(show.Destroy) == \"function\" then\n"
     "\t\tshow:Destroy()\n"
     "\tend\n"
     "end\n\nreturn MatchHud\n"),
]
SW[ME] = [
    ("type Fields = {\n",
     "type Fields = {\n\t_destroyed: boolean?, -- " + NOTE + " Destroy ran\n"),
    ("\t\t_panels = nil,\n\t}\n\treturn setmetatable(fields, MatchEndShow)\nend",
     "\t\t_panels = nil,\n\t\t_destroyed = false,\n\t}\n\treturn setmetatable(fields, MatchEndShow)\nend"),
    ("\nreturn MatchEndShow\n",
     "\n-- " + NOTE + " MatchHud's teardown: the stage comes down as Leave takes it\n"
     "-- down (the puppets, the lights and post effects, the camera given back, the probe gui) and nothing of the show\n"
     "-- outlives the HUD\n"
     "function MatchEndShow.Destroy(self: MatchEndShow)\n"
     "\tif self._destroyed then\n"
     "\t\treturn\n"
     "\tend\n"
     "\tself._destroyed = true\n"
     "\tlocal ok, problem = pcall(MatchEndShow.Leave, self)\n"
     "\tif not ok then\n"
     "\t\tnoteError(self, \"Destroy\", problem)\n"
     "\tend\n"
     "\ttable.clear(self._queue)\n"
     "\tself._map = nil\n"
     "\tself._screens = nil\n"
     "end\n"
     "\nreturn MatchEndShow\n"),
]
SW[SM] = [
    ("\t_lastNow: number,\n}",
     "\t_lastNow: number,\n"
     "\t_connections: { RBXScriptConnection }, -- " + NOTE + " the close well's handlers\n"
     "\t_destroyed: boolean,\n"
     "\t_titleFit: UIScale?, -- the title's fit scale, when this binder made it\n}"),
    ("\t\t_openAt = 0,\n\t\t_lastNow = 0,\n\t}",
     "\t\t_openAt = 0,\n\t\t_lastNow = 0,\n\t\t_connections = {},\n\t\t_destroyed = false,\n\t\t_titleFit = nil,\n\t}"),
    ("\tclose.MouseEnter:Connect(function()\n\t\tself._hovered = true\n\tend)\n\tclose.MouseLeave:Connect(function()\n\t\tself._hovered = false\n\tend)\n\tclose.SelectionGained:Connect(function()\n\t\tself._hovered = true\n\tend)\n\tclose.SelectionLost:Connect(function()\n\t\tself._hovered = false\n\tend)\n\tclose.Activated:Connect(function()\n\t\tself._pressAt = os.clock()\n\tend)\n",
     "\t-- " + NOTE + " kept, so Destroy ends them\n"
     "\ttable.insert(self._connections, close.MouseEnter:Connect(function()\n\t\tself._hovered = true\n\tend))\n"
     "\ttable.insert(self._connections, close.MouseLeave:Connect(function()\n\t\tself._hovered = false\n\tend))\n"
     "\ttable.insert(self._connections, close.SelectionGained:Connect(function()\n\t\tself._hovered = true\n\tend))\n"
     "\ttable.insert(self._connections, close.SelectionLost:Connect(function()\n\t\tself._hovered = false\n\tend))\n"
     "\ttable.insert(self._connections, close.Activated:Connect(function()\n\t\tself._pressAt = os.clock()\n\tend))\n"),
    ("\t\tlocal created = Instance.new(\"UIScale\")\n\t\tcreated.Name = TITLE_SCALE_NAME\n\t\tcreated.Parent = title\n",
     "\t\tlocal created = Instance.new(\"UIScale\")\n\t\tcreated.Name = TITLE_SCALE_NAME\n\t\tcreated.Parent = title\n"
     "\t\tself._titleFit = created -- " + NOTE + " Destroy removes it\n"),
    ("\nreturn StageMapScreen\n",
     "\n-- " + NOTE + " teardown (MatchHud:Destroy): the close well's handlers end and\n"
     "-- what this binder made goes (the ink rim, its drips, the title's Pose and fit scales, the bar's segments and\n"
     "-- prototypes), so a later bind on the same ScreenGui starts from the template. It had no Destroy before.\n"
     "function StageMapScreen.Destroy(self: StageMapScreen)\n"
     "\tif self._destroyed then\n"
     "\t\treturn\n"
     "\tend\n"
     "\tself._destroyed = true\n"
     "\tfor _, connection in self._connections do\n"
     "\t\tconnection:Disconnect()\n"
     "\tend\n"
     "\ttable.clear(self._connections)\n"
     "\tfor _, segment in self._segments do\n"
     "\t\tsegment:Destroy()\n"
     "\tend\n"
     "\ttable.clear(self._segments)\n"
     "\tfor _, drip in self._closeDrips do\n"
     "\t\tdrip:Destroy()\n"
     "\tend\n"
     "\ttable.clear(self._closeDrips)\n"
     "\tfor _, made in { self._closeRim, self._titlePose, self._titleFit, self._keyProto, self._labelProto } :: { Instance? } do\n"
     "\t\tif made ~= nil then\n"
     "\t\t\tmade:Destroy()\n"
     "\t\tend\n"
     "\tend\n"
     "\tself._closeRim, self._titlePose, self._titleFit, self._keyProto, self._labelProto = nil, nil, nil, nil, nil\n"
     "end\n"
     "\nreturn StageMapScreen\n"),
]
SW[CT] = [
    ("local function popTemplate(holder: GuiObject, zIndex: number): GuiObject",
     "-- " + NOTE + " RUNTIME marks everything this binder makes on the screen\n"
     "-- (Destroy removes them); ownScale is Ui.scaleOf that marks a scale it had to add\n"
     "local RUNTIME = \"CombatTextRuntime\"\n"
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
     "end\n\n"
     "local function popTemplate(holder: GuiObject, zIndex: number): GuiObject"),
    ("\tframe.Parent = holder\n\treturn frame\nend",
     "\tmark(frame)\n\tframe.Parent = holder\n\treturn frame\nend"),
    ("made.Parent = image\n\t\t\t\t\twipe = made",
     "mark(made)\n\t\t\t\t\tmade.Parent = image\n\t\t\t\t\twipe = made"),
    ("copy.Parent = feedRoot\n",
     "mark(copy)\n\t\t\t\tcopy.Parent = feedRoot\n"),
    ("\tframe.Parent = holder\n\tlocal label = Ui.textLabel(frame)",
     "\tmark(frame)\n\tframe.Parent = holder\n\tlocal label = Ui.textLabel(frame)"),
    ("\timage.Parent = holder\n\tlocal shard: Shard = {",
     "\tmark(image)\n\timage.Parent = holder\n\tlocal shard: Shard = {"),
    ("\t_popTemplate: GuiObject?, -- (2026-11-06) the Pop look's number (built in code under DamageNumbers)\n}",
     "\t_popTemplate: GuiObject?, -- (2026-11-06) the Pop look's number (built in code under DamageNumbers)\n"
     "\t_destroyed: boolean?, -- " + NOTE + " Destroy ran\n}"),
    ("\nreturn CombatTextScreen\n",
     "\n-- " + NOTE + " teardown (MatchHud:Destroy): every number, shard and pool row\n"
     "-- this binder made goes, with the PopHit template, the FeedWipe gradients, the scales it added and the feed's\n"
     "-- droplet layer, so a later bind on the same ScreenGui starts from the template (no second set of rows). It had no\n"
     "-- Destroy before.\n"
     "function CombatTextScreen.Destroy(self: CombatTextScreen)\n"
     "\tif self._destroyed then\n"
     "\t\treturn\n"
     "\tend\n"
     "\tself._destroyed = true\n"
     "\tpcall(CombatTextScreen.Reset, self)\n"
     "\tlocal spray: any = self._spray\n"
     "\tself._spray = nil\n"
     "\tif spray ~= nil then\n"
     "\t\tpcall(function()\n"
     "\t\t\tspray:Destroy()\n"
     "\t\tend)\n"
     "\tend\n"
     "\tlocal drops = self._root:FindFirstChild(\"FeedDrops\")\n"
     "\tif drops ~= nil and drops:GetAttribute(\"InkSplatFx\") == true then\n"
     "\t\tdrops:Destroy()\n"
     "\tend\n"
     "\tfor _, descendant in self._gui:GetDescendants() do\n"
     "\t\tif descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then\n"
     "\t\t\tdescendant:Destroy()\n"
     "\t\tend\n"
     "\tend\n"
     "\ttable.clear(self._numbers)\n"
     "\ttable.clear(self._shards)\n"
     "\tself._feed = nil\n"
     "\tself._popTemplate = nil\n"
     "\tself._locate = nil\n"
     "end\n"
     "\nreturn CombatTextScreen\n"),
]

RENAMES = {CT: [
    ("Ui.scaleOf(killRow, \"FeedPunch\")", "ownScale(killRow, \"FeedPunch\")", 1),
    ("Scale = Ui.scaleOf(frame, \"HudPop\"),", "Scale = ownScale(frame, \"HudPop\"),", 1),
    ("local scale = Ui.scaleOf(inst.Points :: Instance, \"HudPop\")", "local scale = ownScale(inst.Points :: Instance, \"HudPop\")", 1),
    ("\t\t\tUi.scaleOf(points, \"HudPop\").Scale = ", "\t\t\townScale(points, \"HudPop\").Scale = ", 2),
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
    if path == CT:
        assert text.count("Ui.scaleOf(") == 1, text.count("Ui.scaleOf(")
    for o, n in SW[path]:
        for line in n.split("\n"):
            assert not line.lstrip().startswith("("), line
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, out_dir), exist_ok=True)
    open(os.path.join(HERE, out_dir, path + ".lua"), "wb").write(out)
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], BASES[path], h(out), len(src), len(out)))
    # the whole-file swap list for the gated payload: the original swaps + (CT) the scale renames as one final swap
    return {"Path": path, "Base": BASES[path], "After": h(out), "Swaps": [[o, n, 1] for o, n in SW[path]] + [[o, n, c] for o, n, c in extra]}

if __name__ == "__main__":
    plan = [apply(p, "after_a") for p in (MH, ME, SM, CT)]
    json.dump(plan, open(os.path.join(HERE, "plan_r8a.json"), "w"), indent=1)
