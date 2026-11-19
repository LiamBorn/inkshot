# audit-hud-ui round 6 item 0, follow-up: three existing cases pinned the pre-queue LOBBY (IN COMBAT inside the lock; a server
# "InCombat" shown as a refusal). With SplattedScreenV2.LeaveQueue on (the default since 02:15Z) those presses queue, so the
# cases now pin LeaveQueue OFF (set inside, restored by a pcall wrapper: nothing leaks into later specs of a suite run). The
# queue itself is Audit/Hud/LeaveTiming's. Tests.Hud.DeathLeave.spec (2 cases), Tests.Hud.SplattedScreenV2.spec (1 case).
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
DUMP = os.path.join(HERE, "..", "dead_specs", "autosave10")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

def wrap(text, title, card_expr):
    start = text.index('\t\tt.it("' + title)
    head_end = text.index("\n", start) + 1
    end = text.index("\n\t\tend)\n", head_end) + 1  # the case's own closing line
    head = text[start:head_end]
    body = text[head_end:end]
    lines = body.split("\n")
    body2 = "\n".join(("\t" + l) if l.strip() else l for l in lines)
    new = (head
           + "\t\t\t-- (2026-11-14, round 6 item 0) pins SplattedScreenV2.LeaveQueue OFF (before 11-14): the queue is Audit/Hud/LeaveTiming's\n"
           + "\t\t\tlocal QueueCard = " + card_expr + " :: any\n"
           + "\t\t\tlocal wasQueue = QueueCard.LeaveQueue\n"
           + "\t\t\tQueueCard.LeaveQueue = false\n"
           + "\t\t\tlocal okQueue, problemQueue = pcall(function()\n"
           + body2
           + "\t\t\tend)\n"
           + "\t\t\tQueueCard.LeaveQueue = wasQueue\n"
           + "\t\t\tif not okQueue then\n"
           + "\t\t\t\terror(problemQueue, 0)\n"
           + "\t\t\tend\n")
    old = text[start:end]
    return old, new

DL = "ServerStorage.Tests.Hud.DeathLeave.spec"
SV = "ServerStorage.Tests.Hud.SplattedScreenV2.spec"
plan = []
for path, cases, expr in (
    (DL, ["the server's answer: a refusal shows on the card", "L / pad Y while splatted press the card's LOBBY (PressDeathLobby)"], "require(MatchHudFolder.Screens.SplattedScreenV2)"),
    (SV, ["(2026-10-21) Final: a LOBBY press during the lock is refused"], "V2"),
):
    src = open(os.path.join(DUMP, path + ".lua"), "rb").read()
    text = src.decode("utf8")
    swaps = []
    for title in cases:
        old, new = wrap(text, title, expr)
        assert text.count(old) == 1, (path, title)
        swaps.append([old, new])
    t = text
    for o, n in swaps:
        t = t.replace(o, n)
    for o, n in swaps:
        for line in n.split("\n"):
            assert not line.lstrip().startswith("(") or line.lstrip().startswith("(2026"), line  # only comments start with (2026 inside strings
    out = t.encode("utf8")
    os.makedirs(os.path.join(HERE, "after_e"), exist_ok=True)
    open(os.path.join(HERE, "after_e", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": h(src), "After": h(out), "Swaps": swaps})
    print("%-45s %10d -> %10d  %6d -> %6d B" % (path[-45:], h(src), h(out), len(src), len(out)))
json.dump(plan, open(os.path.join(HERE, "plan_r6e.json"), "w"), indent=1)
