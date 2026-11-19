# audit-hud-ui round 8 (client_ui_hud#10, ROUND8.md section F), part C: SettingsFinal, SplattedScreenV2, GameplayScreen,
# and the new UI kit helper Client.UI.UiRestore (capture the template at bind, mark what the bind made, put it back).
#   SettingsFinal     the template captured before the bind changes it; what the bind made marked SettingsRuntime; Destroy
#                     puts it back (the row prototypes go home into the List, every part's look and place) and clears
#                     SettingsBound (a second bind on the same ScreenGui threw "already bound" and fell back to classic).
#   SplattedScreenV2  the same around the view's build (SplattedScreenParts' drips, falls and flood panels were left);
#                     Destroy also ends SPAWN's / LOBBY's UiFx handles and the jelly's shine.
#   GameplayScreen    RUNTIME marks on its copies (Goal / Toast / Ammo texts), the InkFx layer it made, the tank's bubbles,
#                     the reticle flash and the scales it added (ownScale); Destroy removes them (the gui is shared with
#                     GameplayHUDNew: only its own marks go).
# Latent (no live caller of MatchHud:Destroy / SettingsFinal.Destroy outside teardown): nothing changes while bound.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
AFTER = os.path.join(HERE, "..", "after")
R7 = os.path.join(HERE, "..", "round7", "after_a")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController."
SF = U + "Menus.Screens.SettingsFinal"
V2 = U + "MatchHud.Screens.SplattedScreenV2"
GS = U + "MatchHud.Screens.GameplayScreen"
BASES = {SF: 209820269, V2: 3954081616, GS: 90158967}  # SettingsFinal: after round 7 (PhoneTap / PhoneEdge)
SOURCES = {SF: os.path.join(R7, SF + ".lua"), V2: os.path.join(AFTER, V2 + ".lua"), GS: os.path.join(AFTER, GS + ".lua")}
NOTE = "(2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8)"

SW = {}
SW[SF] = [
    ("local UiScale = require(Menus.Parent.Parent.Parent.UI.UiScale) -- Client.UI.UiScale (its FitLine text fitter)\n",
     "local UiScale = require(Menus.Parent.Parent.Parent.UI.UiScale) -- Client.UI.UiScale (its FitLine text fitter)\n"
     "local UiRestore = require(Menus.Parent.Parent.Parent.UI.UiRestore) -- " + NOTE + " Destroy puts the template back\n"),
    ('local LOBBY_NAME = "Lobby"\n',
     'local LOBBY_NAME = "Lobby"\n'
     'local RUNTIME = "SettingsRuntime" -- ' + NOTE + ' on what the bind made (Destroy removes it)\n'),
    ('\tif gui:GetAttribute("SettingsBound") == true then\n\t\terror("the SettingsScreen clone is already bound", 0)\n\tend\n',
     '\tif gui:GetAttribute("SettingsBound") == true then\n\t\terror("the SettingsScreen clone is already bound", 0)\n\tend\n'
     "\t-- " + NOTE + " the template as authored, before this bind changes anything\n"
     "\tlocal restoreSnap = UiRestore.capture(gui)\n"),
    ('\tgui:SetAttribute("SettingsBound", true)\n\tself:_relayout(true)\n\treturn self :: SettingsFinal\nend\n',
     '\tgui:SetAttribute("SettingsBound", true)\n\tself:_relayout(true)\n'
     "\t-- " + NOTE + " what the bind made carries RUNTIME (Destroy)\n"
     "\tUiRestore.markNew(restoreSnap, RUNTIME)\n"
     "\tself._restore = restoreSnap\n"
     "\treturn self :: SettingsFinal\nend\n"),
    ('\t\t\tlocal made = Instance.new("UIScale")\n\t\t\tmade.Name = "ViewScale"\n',
     '\t\t\tlocal made = Instance.new("UIScale")\n\t\t\tmade.Name = "ViewScale"\n\t\t\tmade:SetAttribute(RUNTIME, true) -- (2026-11-14) a preview\'s scale: Destroy removes it\n'),
    ('\tself._blank:Destroy()\n\tself.Root:Destroy()\nend\n',
     "\t-- " + NOTE + " the template as authored again: what this screen made\n"
     "\t-- goes, the row prototypes go back into the List, every part's look and place is put back, and the gui is no longer\n"
     "\t-- \"already bound\", so a later bind on the same ScreenGui works (it fell back to the classic settings before)\n"
     "\tif self._restore ~= nil then\n"
     "\t\tUiRestore.restore(self._restore, RUNTIME)\n"
     "\t\tself._restore = nil\n"
     "\tend\n"
     '\tself.Gui:SetAttribute("SettingsBound", nil)\n'
     '\tself._blank:Destroy()\n\tself.Root:Destroy()\nend\n'),
]
SW[V2] = [
    ("local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)\n",
     "local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)\n"
     "local UiRestore = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiRestore) -- " + NOTE + " Destroy puts the template back\n"),
    ("\tlocal ok, built = pcall(build, gui)\n",
     "\t-- " + NOTE + " the template before the view is built (Destroy puts it\n"
     "\t-- back); what the build makes (SplattedScreenParts' drips, falls and flood panels too) is marked RUNTIME at the end\n"
     "\tlocal restoreSnap = UiRestore.capture(gui)\n"
     "\tlocal ok, built = pcall(build, gui)\n"),
    ("\tself:SetRespawnKey(self._respawnKey)\n\tself:SetLobbyKey(self._lobbyKey)\n\treturn view\nend\n",
     "\tself:SetRespawnKey(self._respawnKey)\n\tself:SetLobbyKey(self._lobbyKey)\n"
     "\tUiRestore.markNew(restoreSnap, RUNTIME) -- " + NOTE + "\n"
     "\tlocal selfAny: any = self\n"
     "\tselfAny._restore = restoreSnap\n"
     "\treturn view\nend\n"),
    ("\t\tfor _, descendant in view.Gui:GetDescendants() do\n\t\t\tif descendant:GetAttribute(RUNTIME) == true then\n\t\t\t\tdescendant:Destroy()\n\t\t\tend\n\t\tend\n\t\tFade.forget(view.Gui)\n",
     "\t\t-- " + NOTE + " SPAWN's and LOBBY's UiFx handles and the jelly's shine\n"
     "\t\t-- go too, and once what this binder made is gone the template is put back as authored (UiRestore), so a later bind\n"
     "\t\t-- on the same ScreenGui does not draw a second set of drips, falls and flood panels\n"
     "\t\tfor _, button in { view.Button, if view.Lobby ~= nil then view.Lobby.Button else nil } :: { any } do\n"
     "\t\t\tlocal handle = if button ~= nil then UiFx.Get(button) else nil\n"
     "\t\t\tif handle ~= nil then\n"
     "\t\t\t\thandle:Destroy()\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\t\tif self._jellyShine ~= nil then\n"
     "\t\t\tself._jellyShine:Destroy()\n"
     "\t\t\tself._jellyShine = nil\n"
     "\t\tend\n"
     "\t\tfor _, descendant in view.Gui:GetDescendants() do\n\t\t\tif descendant:GetAttribute(RUNTIME) == true then\n\t\t\t\tdescendant:Destroy()\n\t\t\tend\n\t\tend\n"
     "\t\tlocal selfAny: any = self\n"
     "\t\tlocal snap = selfAny._restore\n"
     "\t\tselfAny._restore = nil\n"
     "\t\tif snap ~= nil then\n"
     "\t\t\tUiRestore.restore(snap)\n"
     "\t\tend\n"
     "\t\tFade.forget(view.Gui)\n"),
]
SW[GS] = [
    ("-- A copy of a designer text frame (Frame { Shadow, Text }) next to it, renamed.\nlocal function copyText(",
     "-- " + NOTE + " RUNTIME marks what this binder makes on the screen\n"
     "-- (Destroy removes them; the gui is shared with GameplayHUDNew, whose parts stay); ownScale is Ui.scaleOf that marks a\n"
     "-- scale it had to add\n"
     'local RUNTIME = "GameplayRuntime"\n'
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
     "-- A copy of a designer text frame (Frame { Shadow, Text }) next to it, renamed.\nlocal function copyText("),
    ("\tcopy.Parent = parent or source.Parent\n", "\tmark(copy)\n\tcopy.Parent = parent or source.Parent\n"),
    ('\t\tInkSplat.layer(root, "InkFx", 15)\n',
     '\t\tlocal hadFx = root:FindFirstChild("InkFx")\n'
     '\t\tlocal fx = InkSplat.layer(root, "InkFx", 15)\n'
     "\t\tif hadFx == nil then\n"
     "\t\t\tmark(fx) -- " + NOTE + " made here: Destroy removes it\n"
     "\t\tend\n"),
    ("\t\t\tbubble.Parent = fill\n", "\t\t\tmark(bubble)\n\t\t\tbubble.Parent = fill\n"),
    ("\t\tflash.Parent = reticle\n", "\t\tmark(flash)\n\t\tflash.Parent = reticle\n"),
    ("\tlocal strip = self._strip\n\tif strip ~= nil then\n\t\tself._strip = nil\n\t\tpcall(function()\n\t\t\tstrip:Destroy() -- (2026-10-19, Trythis) the strip rows go with the screen\n\t\tend)\n\tend\nend\n",
     "\tlocal strip = self._strip\n\tif strip ~= nil then\n\t\tself._strip = nil\n\t\tpcall(function()\n\t\t\tstrip:Destroy() -- (2026-10-19, Trythis) the strip rows go with the screen\n\t\tend)\n\tend\n"
     "\t-- " + NOTE + " what this binder made on the screen goes (the Goal, Toast\n"
     "\t-- and Ammo text copies, the InkFx layer it made, the tank's bubbles, the reticle flash, the scales it added), so a\n"
     "\t-- later bind on the same ScreenGui does not copy them a second time\n"
     "\tfor _, descendant in self._root:GetDescendants() do\n"
     "\t\tif descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then\n"
     "\t\t\tdescendant:Destroy()\n"
     "\t\tend\n"
     "\tend\n"
     "\tself._toast = nil\n"
     "end\n"),
]

RENAMES = {GS: [
    ("local scale = Ui.scaleOf(part, \"HudMotion\")", "local scale = ownScale(part, \"HudMotion\")", 1),
    ("local reticleScale = Ui.scaleOf(reticle, \"HudBloom\")", "local reticleScale = ownScale(reticle, \"HudBloom\")", 1),
    ("local scale = Ui.scaleOf(part, scaleName)", "local scale = ownScale(part, scaleName)", 1),
    ("aim.Bloom = Ui.scaleOf(reticle, \"HudBloom\").Scale", "aim.Bloom = ownScale(reticle, \"HudBloom\").Scale", 1),
    ("local bloom = Ui.scaleOf(reticle, \"HudBloom\")", "local bloom = ownScale(reticle, \"HudBloom\")", 1),
]}

def apply(path, out_dir):
    src = open(SOURCES[path], "rb").read()
    assert h(src) == BASES[path], (path, h(src))
    text = src.decode("utf8")
    for o, n in SW[path]:
        assert text.count(o) == 1, (path, o[:80], text.count(o))
        text = text.replace(o, n)
    extra = RENAMES.get(path, [])
    for o, n, c in extra:
        assert text.count(o) == c, (path, o, text.count(o))
        text = text.replace(o, n)
    if path == GS:
        assert text.count("Ui.scaleOf(") == 1
    for o, n in SW[path]:
        for line in n.split("\n"):
            assert not line.lstrip().startswith("("), line
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, out_dir), exist_ok=True)
    open(os.path.join(HERE, out_dir, path + ".lua"), "wb").write(out)
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], BASES[path], h(out), len(src), len(out)))
    return {"Path": path, "Base": BASES[path], "After": h(out), "Swaps": [[o, n, 1] for o, n in SW[path]] + [[o, n, c] for o, n, c in extra]}

if __name__ == "__main__":
    plan = [apply(p, "after_c") for p in (SF, V2, GS)]
    us = open(os.path.join(HERE, "UiRestore.lua"), "rb").read()
    for line in us.decode("utf8").split("\n"):
        assert not line.lstrip().startswith("("), line
    print("UiRestore (new) %d B, sum %d" % (len(us), h(us)))
    json.dump(plan, open(os.path.join(HERE, "plan_r8c.json"), "w"), indent=1)
