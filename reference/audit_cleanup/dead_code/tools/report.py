#!/usr/bin/env python3
"""Judge every game module the running game does not reach (dead code scan, round 8 B). Offline, read-only.

  python3 -I report.py <dump>            (needs <dump>/graph.json from graph.py)

Strict liveness: from the runtime roots along
  req / ref edges (a require or a literal path chain), and
  dyn edges of :GetChildren() / :GetDescendants() scans (loader style), and
  dyn edges of :FindFirstChild(<expr>) / :WaitForChild(<expr>) / [<expr>] lookups ONLY to modules whose Name is written
  as a string literal in some game script or is a string attribute / StringValue value in the place
  (a lookup by a name the game never spells cannot reach a module).
Every game module (outside ServerStorage.Tests, ServerStorage.DevTools, StarterGui.UI.Drafts and rollback copies) that
strict liveness does not reach is listed with: owner (CONTRACT.md table), bytes / lines, who reads it (specs, DevTools,
other non-live modules, scans), every place its Name is spelled (code string, comment, attribute value), and its header.
Writes <dump>/candidates.json and prints a table.
"""
import collections, json, os, re, sys

dump = sys.argv[1]
rows = json.load(open(os.path.join(dump, "tree.json")))
g = json.load(open(os.path.join(dump, "graph.json")))
extras = json.load(open(os.path.join(dump, "extras.json")))
by_id = {r["id"]: r for r in rows}
by_path = {r["path"]: r for r in rows}
kids = collections.defaultdict(list)
for r in rows:
    if r.get("parent"):
        kids[r["parent"]].append(r)
SCRIPTS = [r for r in rows if r.get("file")]
src_cache = {}


def source(r):
    if r["id"] not in src_cache:
        src_cache[r["id"]] = open(os.path.join(dump, "src", r["file"]), "rb").read().decode("utf-8", "replace")
    return src_cache[r["id"]]


def descendants(r):
    out, stack = [], list(kids[r["id"]])
    while stack:
        d = stack.pop()
        out.append(d)
        stack.extend(kids[d["id"]])
    return out


def under(p, q):
    return p == q or p.startswith(q + ".")


TESTS, DEVTOOLS, DRAFTS = "ServerStorage.Tests", "ServerStorage.DevTools", "StarterGui.UI.Drafts"


def place(path):
    if under(path, TESTS):
        return "spec"
    if under(path, DEVTOOLS):
        return "devtools"
    if under(path, DRAFTS):
        return "draft"
    if under(path, "ServerStorage.AuditRollback") or re.search(r"(?i)rollback|backup", path):
        return "rollback"
    return "game"


# --- strings the game spells: literals in game scripts + attribute / StringValue values ----------------------------
TOKSTR = re.compile(r"\"((?:[^\"\\\n]|\\.)*)\"|'((?:[^'\\\n]|\\.)*)'|\[(=*)\[(.*?)\]\3\]", re.S)
COMMENT = re.compile(r"--\[(=*)\[.*?\]\1\]|--[^\n]*", re.S)


def split_code(src):
    """(code without comments and strings, list of string literals, comment text)"""
    out, strings, comments, i, n = [], [], [], 0, len(src)
    while i < n:
        c = src[i]
        if c == "-" and src.startswith("--", i):
            m = COMMENT.match(src, i)
            comments.append(m.group(0))
            out.append("\n" * m.group(0).count("\n"))
            i = m.end()
            continue
        if c in "\"'[":
            m = TOKSTR.match(src, i)
            if m and (c != "[" or m.group(3) is not None):
                s = m.group(1) if m.group(1) is not None else m.group(2) if m.group(2) is not None else m.group(4)
                strings.append(s)
                out.append(" \"\" " + "\n" * m.group(0).count("\n"))
                i = m.end()
                continue
        if c == "`":
            j = src.find("`", i + 1)
            j = n if j < 0 else j + 1
            strings.append(src[i + 1:j - 1])
            out.append(" `` ")
            i = j
            continue
        out.append(c)
        i += 1
    return "".join(out), strings, "\n".join(comments)


parts = {}
for r in SCRIPTS:
    parts[r["id"]] = split_code(source(r))

# string literals used as a LOOKUP (an instance / module name): a call argument (not an attribute, log, string or
# comparison call), a list element, a config value (Key = "Name") or an index key. Not: GetAttribute("X"),
# x == "X", warn("X ..."), string.format, ...
TOKL = re.compile(r"""(?P<ws>\s+)|(?P<c>--\[(?P<ce>=*)\[.*?\](?P=ce)\]|--[^\n]*)|(?P<ls>\[(?P<se>=*)\[.*?\](?P=se)\])
|(?P<s>"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')|(?P<b>`(?:[^`\\]|\\.)*`)|(?P<n>[A-Za-z_]\w*)|(?P<o>==|~=|<=|>=|\.\.|::|.)""", re.S | re.X)
NOT_LOOKUP_CALLS = {"GetAttribute", "SetAttribute", "GetAttributeChangedSignal", "GetPropertyChangedSignal", "print", "warn",
                    "error", "assert", "format", "find", "match", "gmatch", "gsub", "sub", "rep", "split", "IsA",
                    "FindFirstChildOfClass", "FindFirstChildWhichIsA", "FindFirstAncestorOfClass", "FindFirstAncestorWhichIsA",
                    "Info", "Warn", "Debug", "Error", "warnOnce", "log", "Log", "fail", "new", "byte", "char", "len", "lower",
                    "upper", "tostring", "tonumber", "HasTag", "AddTag", "RemoveTag", "GetTagged", "GetService", "Fire",
                    "FireServer", "FireClient", "FireAllClients", "InvokeServer", "Invoke", "SetCore", "GetCore", "Play"}


def lookup_strings(src):
    toks = [(m.lastgroup, m.group(0)) for m in TOKL.finditer(src) if m.lastgroup not in ("ws", "c")]
    out = set()
    for i, (k, v) in enumerate(toks):
        if k not in ("s", "ls"):
            continue
        val = v[1:-1] if k == "s" else re.sub(r"^\[=*\[|\]=*\]$", "", v)
        if not re.match(r"^[A-Za-z_]\w*$", val):
            continue
        prev = toks[i - 1][1] if i > 0 else ""
        nxt = toks[i + 1][1] if i + 1 < len(toks) else ""
        if prev in ("==", "~=") or nxt in ("==", "~=", ".."):
            continue
        if prev == "(":
            callee = toks[i - 2][1] if i > 1 else ""
            if callee in NOT_LOOKUP_CALLS:
                continue
            out.add(val)
        elif prev in ("{", ",", "=", "[", "return", "then", "else", "or", "and"):
            if prev == "," and nxt not in (",", "}", ")"):
                continue
            out.add(val)
    return out


lookups = {r["id"]: lookup_strings(source(r)) for r in SCRIPTS if place(r["path"]) == "game"}
game_strings = collections.Counter()
spelled_by = collections.defaultdict(set)  # word -> game scripts whose string literals hold it
for r in SCRIPTS:
    if place(r["path"]) == "game":
        for s in parts[r["id"]][1]:
            for w in re.findall(r"[A-Za-z_][\w]*", s):
                game_strings[w] += 1
                spelled_by[w].add(r["path"])
attr_values = {v["value"] for v in extras["values"]}
for v in list(attr_values):
    attr_values |= set(re.findall(r"[A-Za-z_]\w*", v))
spelled = set(game_strings) | attr_values

# --- strict liveness ------------------------------------------------------------------------------------------------
edges = collections.defaultdict(set)
kinds = collections.defaultdict(set)
for s, ds in g["edges"].items():
    for d, ks in ds.items():
        k = set(ks) - {"dyn"}
        if k:
            edges[s].add(d)
            kinds[(s, d)] |= k
# name edges: a game script whose string literals hold a module's exact Name may look it up by name
# (sharedModule("ArgWalk"), lazyModule("TitleRender", ...), a Version attribute value, ...)
exact = collections.defaultdict(set)  # name -> game script paths that use that exact literal as a lookup
for r in SCRIPTS:
    if place(r["path"]) == "game":
        for x in lookups.get(r["id"], ()):
            exact[x].add(r["path"])
for m in SCRIPTS:
    if m["cls"] != "ModuleScript":
        continue
    for spath in exact.get(m["name"], ()):
        if spath != m["path"] and not under(spath, m["path"]):
            edges[spath].add(m["path"])
            kinds[(spath, m["path"])].add("name")
for sc in g["scans"]:
    if sc["base"] == "game" or sc["modules"] == 0:
        continue
    base = by_path.get(sc["base"])
    if base is None:
        continue
    deep = sc["op"] == "GetDescendants" or "true" in sc["op"] or sc["op"].startswith("FindFirstDescendant")
    pool = descendants(base) if deep else kids[base["id"]]
    loader = sc["op"] in ("GetChildren", "GetDescendants")
    for m in pool:
        if not m.get("file"):
            continue
        px = sc.get("prefix")
        spelled_elsewhere = m["name"] in attr_values or any(not under(x, m["path"]) for x in exact.get(m["name"], ()))
        if loader or spelled_elsewhere or (px and m["name"].startswith(px)):
            edges[sc["script"]].add(m["path"])
            kinds[(sc["script"], m["path"])].add(("prefix:" if px and m["name"].startswith(px) else "scan:") + sc["op"] + "@" + str(sc["line"]))
# a container handed to a function (a loader such as ModeRegistry:LoadFolder(modes)): its direct module children
for cpath, uses in g["escapes"].items():
    c = by_path.get(cpath)
    if c is None:
        continue
    for u in uses:
        if place(u["script"]) != "game":
            continue
        for m in kids[c["id"]]:
            if m.get("file") and m["cls"] == "ModuleScript":
                edges[u["script"]].add(m["path"])
                kinds[(u["script"], m["path"])].add("escape@" + str(u["line"]))

roots = set(g["runtime_roots"])


def reach(start):
    """Runtime reach: never into ServerStorage.DevTools / ServerStorage.Tests (the Bootstrap loads DevTools only
    inside Studio; a live server never runs them), so a module only DevTools or specs use is not live."""
    seen, stack = set(), list(start)
    while stack:
        i = stack.pop()
        if i in seen:
            continue
        seen.add(i)
        stack.extend(d for d in edges[i] if place(d) not in ("spec", "devtools"))
    return seen


live = reach(roots)
rev = collections.defaultdict(set)
for s, ds in edges.items():
    for d in ds:
        rev[d].add(s)

# --- owners (CONTRACT.md "Who owns what") ---------------------------------------------------------------------------
C = "StarterPlayer.StarterPlayerScripts.Client."
SERVER_SHARED = ["RankedConfig", "QueueConfig", "SecurityConfig", "CrateConfig", "ShopCatalog", "BundleCatalog",
                 "MatchConfig", "GunGameConfig", "AdminDashboardConfig", "BotNames", "AvatarConfig"]
GAMEPLAY_CTRL = ["MatchTripController", "MapController", "WeaponController", "MovementController", "CameraController",
                 "CharacterVisualController", "FXController", "PaintController", "InputController", "KeyBindsController",
                 "SettingsController", "MobileController", "SubSpecialController", "AudioController",
                 "DisplaySettingsController", "LoadingController", "DiagnosticsController", "BaseFieldController",
                 "CharacterController", "RankedController"]
HUD_KIT = ["SplatWipe", "InkSplatter", "GooWipe", "UiFx", "UiScreens", "TeleportScreen", "UiPreload", "MinimalKit", "Fade",
           "SoonBubble"]
LOBBY_CTRL = ["LobbyController", "PartyController", "MatchmakingController", "GamemodesController", "ShopController",
              "InventoryController", "EquipController", "PassController", "QuestController", "TitleController",
              "CrateController", "EmoteController", "AdminController", "AdminDashboardController"]


def owner(path):
    if under(path, "ServerScriptService.Server") or under(path, "ServerStorage.DevTools.TestRunner"):
        return "audit-server"
    if under(path, "ReplicatedStorage.Shared"):
        segs = path.split(".")
        if len(segs) > 3 and segs[2] == "Config" and segs[3] in SERVER_SHARED:
            return "audit-server"
        if len(segs) > 2 and segs[2] in ("Quests", "Missions", "Admin"):
            return "audit-server"
        return "audit-gameplay"
    if under(path, "ReplicatedFirst") or under(path, C + "Bootstrap") or under(path, C + "Rendering"):
        return "audit-gameplay"
    if path.startswith(C + "Controllers."):
        ctrl = path.split(".")[4]
        if ctrl in GAMEPLAY_CTRL:
            return "audit-gameplay"
        if ctrl in ("UIController",) or ctrl in HUD_KIT:
            return "audit-hud-ui"
        if ctrl in LOBBY_CTRL:
            return "audit-lobby-ui"
        return "lead (not in the table: %s)" % ctrl
    if path.startswith(C + "UI."):
        seg = path.split(".")[4]
        if seg in HUD_KIT:
            return "audit-hud-ui"
        if seg == "Titles":
            return "audit-lobby-ui"
        return "audit-hud-ui (Client.UI kit)"
    if path.startswith(C + "Crates"):
        return "audit-lobby-ui"
    if under(path, "StarterGui.UI.Drafts") or path.startswith("ServerStorage") or path.startswith("Workspace"):
        return "lead"
    if under(path, "StarterGui.UI"):
        return "lead (UI templates)"
    return "lead (unlisted)"


# --- candidates -----------------------------------------------------------------------------------------------------
def header(r, n=8):
    src = source(r)
    m = re.match(r"\s*(?:--!\w+\s*)*(--\[(=*)\[.*?\]\2\]|(?:--[^\n]*\n\s*)+)", src, re.S)
    text = m.group(1) if m else ""
    lines = [l.strip(" \t-[]=") for l in text.splitlines() if l.strip(" \t-[]=")]
    return " / ".join(lines[:n])[:700]


WORD = re.compile(r"[A-Za-z_]\w*")
word_index = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, 0, 0]))  # word -> script id -> [strings, comments, code]
for s in SCRIPTS:
    code, strings, comments = parts[s["id"]]
    for x in strings:
        for w in WORD.findall(x):
            word_index[w][s["id"]][0] += 1
    for w in WORD.findall(comments):
        word_index[w][s["id"]][1] += 1
    for w in WORD.findall(code):
        word_index[w][s["id"]][2] += 1


def mentions(r):
    """every other script that spells this module's Name: in code strings, in comments, or as an identifier in code"""
    out = []
    own = r["path"]
    for sid, (hs, hc, hi) in sorted(word_index.get(r["name"], {}).items()):
        s = by_id[sid]
        if sid == r["id"] or under(s["path"], own):
            continue
        out.append({"script": s["path"], "place": place(s["path"]), "inStrings": hs, "inComments": hc, "inCode": hi})
    return out


cands = []
for r in SCRIPTS:
    if r["cls"] != "ModuleScript" or place(r["path"]) != "game" or r["path"] in live:
        continue
    readers = []
    for s in sorted(rev[r["path"]]):
        readers.append({"script": s, "place": place(s), "live": s in live, "kinds": sorted(kinds[(s, r["path"])])})
    attr_hits = [v for v in extras["values"] if r["name"] in re.findall(r"[A-Za-z_]\w*", v["value"])]
    cands.append({
        "path": r["path"], "bytes": r["bytes"], "lines": source(r).count("\n") + 1, "sum": r["sum"], "owner": owner(r["path"]),
        "children": [d["path"] for d in descendants(r) if d.get("file")],
        "readers": readers, "mentions": mentions(r), "attrValues": attr_hits, "header": header(r),
    })
json.dump(cands, open(os.path.join(dump, "candidates.json"), "w"), indent=1)
game_modules = [r for r in SCRIPTS if r["cls"] == "ModuleScript" and place(r["path"]) == "game"]
print("game modules %d, strictly live %d, not live %d" % (len(game_modules), sum(1 for r in game_modules if r["path"] in live), len(cands)))
for c in sorted(cands, key=lambda c: c["path"]):
    rd = collections.Counter(x["place"] + ("*" if x["live"] else "") for x in c["readers"])
    mn = collections.Counter(m["place"] for m in c["mentions"] if m["inStrings"] or m["inCode"])
    print("%6d %-95s %-14s readers %s names %s" % (c["bytes"], c["path"].replace(C, "C."), c["owner"][:14], dict(rd), dict(mn)))
