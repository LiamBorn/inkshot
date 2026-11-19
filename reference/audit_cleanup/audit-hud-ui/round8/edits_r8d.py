# audit-hud-ui round 8 (client_ui_hud#10), part D: the three things window B's runs found (11-14 04:1xZ).
#   UiRestore     restore() puts the captured instances back under their parents FIRST, then destroys the marked ones
#                 (Settings lifts its template's SelectedSplat into a runtime SplatClip: destroying the clip first took
#                 the template's splat with it: Teardown "Gone 1").
#   ResultsScreen the UIScale UiFx.Button adds to the LOBBY button at bind ("UiFxScale") carries the RUNTIME mark when this
#                 bind made it (Teardown "Left 1").
#   Tests.Hud.FinalHud.spec  its "nothing it built is left behind" count (every *Runtime attribute) now runs after BOTH the
#                 HUD binders it bound are destroyed: GameplayScreen marks its own parts since window B (GameplayRuntime),
#                 and the rig's GameplayScreen was still bound when it counted (7 = its parts, not a leak).
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

UR = "StarterPlayer.StarterPlayerScripts.Client.UI.UiRestore"
RS = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.ResultsScreen"
FH = "ServerStorage.Tests.Hud.FinalHud.spec"
SOURCES = {
    UR: os.path.join(HERE, "UiRestore.lua"),
    RS: os.path.join(HERE, "..", "after", RS + ".lua"),
    FH: os.path.join(HERE, "..", "..", "dead_code", "dump", "src", "s2473840241_29467.lua"),
}
BASES = {UR: 3068645382, RS: 2000824335, FH: 2473840241}
NOTE = "(2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8)"

SW = {}
SW[UR] = [
    ("-- Destroys the marked instances, then puts the captured ones back (parent and name first, then the values).\n"
     "function UiRestore.restore(snapshot: Snapshot, attribute: string?)\n"
     "\tif attribute ~= nil then\n"
     "\t\tfor _, instance in snapshot.Root:GetDescendants() do\n"
     "\t\t\tif instance.Parent ~= nil and instance:GetAttribute(attribute) == true then\n"
     "\t\t\t\tinstance:Destroy()\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\tend\n"
     "\tfor _, entry in snapshot.Entries do\n"
     "\t\tlocal instance = entry.Instance\n"
     "\t\tif instance ~= snapshot.Root and instance.Parent ~= entry.Parent and entry.Parent ~= nil then\n"
     "\t\t\tpcall(function()\n"
     "\t\t\t\tinstance.Parent = entry.Parent\n"
     "\t\t\tend)\n"
     "\t\tend\n"
     "\tend\n",
     "-- Puts the captured instances back under their parents first (a template part a bind lifted into a part it made comes\n"
     "-- out before that part goes), then destroys the marked ones, then writes the values back.\n"
     "function UiRestore.restore(snapshot: Snapshot, attribute: string?)\n"
     "\tfor _, entry in snapshot.Entries do\n"
     "\t\tlocal instance = entry.Instance\n"
     "\t\tif instance ~= snapshot.Root and instance.Parent ~= entry.Parent and entry.Parent ~= nil then\n"
     "\t\t\tpcall(function()\n"
     "\t\t\t\tinstance.Parent = entry.Parent\n"
     "\t\t\tend)\n"
     "\t\tend\n"
     "\tend\n"
     "\tif attribute ~= nil then\n"
     "\t\tfor _, instance in snapshot.Root:GetDescendants() do\n"
     "\t\t\tif instance.Parent ~= nil and instance:GetAttribute(attribute) == true then\n"
     "\t\t\t\tinstance:Destroy()\n"
     "\t\t\tend\n"
     "\t\tend\n"
     "\tend\n"),
]
SW[RS] = [
    ("\t\tlocal handle = UiFx.Button(lobby, { Sound = UiFx.Sounds.Confirm })\n",
     "\t\tlocal hadScale = lobby:FindFirstChild(\"UiFxScale\")\n"
     "\t\tlocal handle = UiFx.Button(lobby, { Sound = UiFx.Sounds.Confirm })\n"
     "\t\t-- " + NOTE + " the scale UiFx adds to the button is this bind's: Destroy removes it\n"
     "\t\tlocal madeScale = if hadScale == nil then lobby:FindFirstChild(\"UiFxScale\") else nil\n"
     "\t\tif madeScale ~= nil then\n"
     "\t\t\tmark(madeScale)\n"
     "\t\tend\n"),
]
SW[FH] = [
    ("\t\t\t-- nothing it built is left behind\n\t\t\tr.Hud:Destroy()\n\t\t\tr.Hud = nil\n\t\t\ttask.wait() -- Destroying handlers run deferred\n\t\t\tt.expect(runtimeLeft(r.Gui)).toBe(0)\n",
     "\t\t\t-- nothing it built is left behind. " + NOTE + " GameplayScreen marks its\n"
     "\t\t\t-- own parts too (GameplayRuntime), so both HUD binders this rig bound go before the count\n"
     "\t\t\tr.Hud:Destroy()\n\t\t\tr.Hud = nil\n"
     "\t\t\tif r.Screen ~= nil then\n"
     "\t\t\t\tr.Screen:Destroy()\n"
     "\t\t\t\tr.Screen = nil\n"
     "\t\t\tend\n"
     "\t\t\ttask.wait() -- Destroying handlers run deferred\n\t\t\tt.expect(runtimeLeft(r.Gui)).toBe(0)\n"),
]

def apply(path):
    src = open(SOURCES[path], "rb").read()
    assert h(src) == BASES[path], (path, h(src))
    text = src.decode("utf8")
    for o, n in SW[path]:
        assert text.count(o) == 1, (path, o[:80], text.count(o))
        text = text.replace(o, n)
        for line in n.split("\n"):
            assert not line.lstrip().startswith("("), line
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, "after_d"), exist_ok=True)
    open(os.path.join(HERE, "after_d", path + ".lua"), "wb").write(out)
    bpath = os.path.join(HERE, "..", "before", path + ".lua")
    if path == FH and not os.path.exists(bpath):
        open(bpath, "wb").write(src)
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], BASES[path], h(out), len(src), len(out)))
    return {"Path": path, "Base": BASES[path], "After": h(out), "Swaps": [[o, n, 1] for o, n in SW[path]]}

if __name__ == "__main__":
    plan = [apply(p) for p in (UR, RS, FH)]
    json.dump(plan, open(os.path.join(HERE, "plan_r8d.json"), "w"), indent=1)
