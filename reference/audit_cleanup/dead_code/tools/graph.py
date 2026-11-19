#!/usr/bin/env python3
"""Whole-place require graph for the dead code scan (round 8 B). Read-only, offline.

  python3 -I graph.py <dump> [--json out.json] [--verbose]

<dump>/tree.json + <dump>/src/ come from tools/scan_manifest.lua (+ pull_sources.lua) via parse_manifest.py.

Every script's source is tokenized (comments dropped, strings kept). A walker follows every expression chain that starts
at `script`, `game`, `workspace` or a local alias of a chain, through `.Name`, `["Name"]`, `:FindFirstChild("Name")`,
`:WaitForChild("Name")`, `:FindFirstChild("Name", true)` (any descendant of that name), `:GetService("Name")`,
`:FindFirstAncestor("Name")`, `.Parent`, `:Clone()`, plus the run-time copies (LocalPlayer.PlayerScripts,
PlayerGui, ReplicatedStorage.UITemplates). Edges, script -> module:
  req   require(<chain>) / pcall(require, <chain>) that lands on the module
  ref   any other chain that lands on (or passes through) the module (an optional / sibling / table load, a .Source read)
  dyn   <container>:GetChildren() / :GetDescendants() / :FindFirstChild(<not a literal>) / [<not a literal>] /
        :WaitForChild(<not a literal>) on a resolved container: every module child (or descendant) of it
Roots: runtime = every enabled Script / LocalScript outside ServerStorage.Tests, ServerStorage.DevTools, rollback
folders and StarterGui.UI.Drafts, plus the Loader's folders (direct ModuleScript children of Client.Controllers,
Client.Rendering, Server.Services); devtools = everything in ServerStorage.DevTools; specs = everything in
ServerStorage.Tests. A module reached from no root is a candidate; tools/report.py judges each one.
"""
import argparse, collections, json, os, re, sys

ap = argparse.ArgumentParser()
ap.add_argument("dump")
ap.add_argument("--json")
ap.add_argument("--verbose", action="store_true")
a = ap.parse_args()

rows = json.load(open(os.path.join(a.dump, "tree.json")))
by_id = {r["id"]: r for r in rows}
kids = collections.defaultdict(list)
for r in rows:
    if r.get("parent"):
        kids[r["parent"]].append(r)
roots_by_name = {r["name"]: r for r in rows if not r.get("parent")}
SCRIPTS = [r for r in rows if r.get("file")]
MODULES = [r for r in SCRIPTS if r["cls"] == "ModuleScript"]


def child(node, name):
    if not isinstance(node, dict):
        return None
    for k in kids[node["id"]]:
        if k["name"] == name:
            return k
    return None


def by_path(path):
    segs = path.split(".")
    node = roots_by_name.get(segs[0])
    for s in segs[1:]:
        node = child(node, s)
    return node


def ancestors(r):
    out = []
    p = by_id.get(r.get("parent")) if r.get("parent") else None
    while p is not None:
        out.append(p)
        p = by_id.get(p.get("parent")) if p.get("parent") else None
    return out


def descendants(r):
    out, stack = [], list(kids[r["id"]])
    while stack:
        d = stack.pop()
        out.append(d)
        stack.extend(kids[d["id"]])
    return out


def is_under(r, prefix_paths):
    p = r["path"]
    return any(p == q or p.startswith(q + ".") for q in prefix_paths)


def source(r):
    return open(os.path.join(a.dump, "src", r["file"]), "rb").read().decode("utf-8", "replace")


# --- tokenizer ---------------------------------------------------------------------------------------------------
TOK = re.compile(r"""
 (?P<ws>\s+)
|(?P<comment>--\[(?P<ceq>=*)\[.*?\](?P=ceq)\]|--[^\n]*)
|(?P<lstr>\[(?P<seq>=*)\[.*?\](?P=seq)\])
|(?P<str>"(?:[^"\\\n]|\\.|\\\n)*"|'(?:[^'\\\n]|\\.|\\\n)*')
|(?P<bstr>`(?:[^`\\]|\\.)*`)
|(?P<num>0[xX][0-9a-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.[\d_]*)?(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)
|(?P<name>[A-Za-z_]\w*)
|(?P<op>\.\.\.|\.\.=?|::|->|[=~<>]=|\+=|-=|\*=|/=|//=?|%=|\^=|[-+*/%^\#&|<>=(){}\[\];:,.?!@$])
|(?P<bad>.)
""", re.S | re.X)


def tokenize(src):
    out, line = [], 1
    for m in TOK.finditer(src):
        kind = m.lastgroup
        text = m.group(0)
        if kind in ("ws", "comment"):
            line += text.count("\n")
            continue
        if kind == "str":
            out.append(("str", text[1:-1], line))
        elif kind == "lstr":
            eq = len(m.group("seq"))
            out.append(("str", text[2 + eq:-(2 + eq)], line))
        elif kind == "bstr":
            out.append(("bstr", text[1:-1], line))
        elif kind == "bad":
            out.append(("op", text, line))
        else:
            out.append((kind, text, line))
        line += text.count("\n")
    return out


def comment_text(src):
    return "\n".join(m.group(0) for m in TOK.finditer(src) if m.lastgroup == "comment")


# --- chain walker --------------------------------------------------------------------------------------------------
GAME = {"id": 0, "name": "game", "cls": "DataModel", "path": "game"}
UNKNOWN = None
PLAYERS_LOCAL = {"id": -100, "name": "LocalPlayer", "cls": "Player", "path": "Players.LocalPlayer", "parent": None}
RUNTIME_PATHS = {
    ("ReplicatedStorage", "UITemplates"): "StarterGui.UI",
}
DYN_METHODS = {"FindFirstChild", "WaitForChild", "FindFirstChildOfClass", "FindFirstChildWhichIsA",
               "FindFirstDescendant"}
KEEP_METHODS = {"Clone"}


def member(node, name):
    if node is GAME:
        return roots_by_name.get(name) or (by_path("Workspace") if name == "workspace" else None)
    if not isinstance(node, dict):
        return None
    if name == "Parent":
        if node["id"] == -100:
            return None
        p = node.get("parent")
        return by_id.get(p) if p else GAME
    c = child(node, name)
    if c is not None:
        return c
    if node["id"] == -100:
        if name == "PlayerScripts":
            return by_path("StarterPlayer.StarterPlayerScripts")
        if name == "PlayerGui":
            return by_path("StarterGui")
        if name == "Character":
            return by_path("StarterPlayer.StarterCharacterScripts")
        if name == "Backpack":
            return by_path("StarterPack")
        return None
    if node.get("path") == "Players" and name == "LocalPlayer":
        return PLAYERS_LOCAL
    if node.get("path") == "StarterGui":
        ui = child(node, "UI")
        if ui is not None and child(ui, name) is not None:
            return child(ui, name)  # PlayerGui.<Screen> = a clone of StarterGui.UI.<Screen>
    remap = RUNTIME_PATHS.get((node["name"], name))
    if remap:
        return by_path(remap)
    return None


class Graph:
    def __init__(self):
        self.edges = collections.defaultdict(lambda: collections.defaultdict(set))  # src id -> dst id -> {kinds}
        self.sites = collections.defaultdict(list)  # (src id, dst id) -> [(kind, line)]
        self.scans = []  # (src id, line, base id, op, n modules)
        self.unresolved_req = collections.defaultdict(list)
        self.escapes = collections.defaultdict(list)  # container id -> [(src id, line, how)]
        self.strings = {}  # script id -> set of string literal contents

    def add(self, src, dst, kind, line):
        if dst is None or not isinstance(dst, dict) or dst.get("id", 0) <= 0:
            return
        if dst["id"] == src["id"]:
            return
        if not dst.get("file"):
            return
        self.edges[src["id"]][dst["id"]].add(kind)
        if len(self.sites[(src["id"], dst["id"])]) < 6:
            self.sites[(src["id"], dst["id"])].append((kind, line))


G = Graph()


def matching(toks, i, open_, close):
    depth = 0
    for j in range(i, len(toks)):
        v = toks[j][1] if toks[j][0] == "op" else None
        if v == open_:
            depth += 1
        elif v == close:
            depth -= 1
            if depth == 0:
                return j
    return len(toks) - 1


def split_args(toks, i, j):
    """toks[i] == '(' and toks[j] == ')': the top-level argument token lists."""
    args, cur, depth = [], [], 0
    for t in toks[i + 1:j]:
        if t[0] == "op" and t[1] in "([{":
            depth += 1
        elif t[0] == "op" and t[1] in ")]}":
            depth -= 1
        if depth == 0 and t == ("op", ",", t[2]):
            args.append(cur)
            cur = []
            continue
        cur.append(t)
    if cur or args:
        args.append(cur)
    return args


def is_op(t, v):
    return t is not None and t[0] == "op" and t[1] == v


def walk_script(r):
    src = source(r)
    toks = tokenize(src)
    G.strings[r["id"]] = {t[1] for t in toks if t[0] == "str" and len(t[1]) < 120}
    aliases = {}
    strprefix = {}
    path_helper_args = set()  # token index of a container passed as f(<container>, "Name"...): a path, not a hand-off
    n = len(toks)
    helpers = {}  # local function name -> (param, token index of its body start)
    for q in range(n - 4):
        if toks[q][1] == "function" and toks[q + 1][0] == "name" and is_op(toks[q + 2], "(") and toks[q + 3][0] == "name":
            helpers[toks[q + 1][1]] = (toks[q + 3][1], q + 4)
    helper_base = {}  # helper name -> resolved container its parameter is looked up in (filled when walked)
    for q in range(n - 4):
        if toks[q][1] == "local" and toks[q + 1][0] == "name" and is_op(toks[q + 2], "=") and toks[q + 3][0] == "str" and is_op(toks[q + 4], ".."):
            strprefix[toks[q + 1][1]] = toks[q + 3][1]

    def mods_in(node, deep):
        if not isinstance(node, dict) or node.get("id", 0) <= 0:
            return []
        pool = descendants(node) if deep else kids[node["id"]]
        return [d for d in pool if d.get("file")]

    def scan(node, line, op, deep, prefix=None):
        if not isinstance(node, dict) or node.get("id", 0) <= 0 and node is not GAME:
            return
        ms = mods_in(node, deep) if node is not GAME else []
        G.scans.append((r["id"], line, node["id"] if node is not GAME else 0, op, len(ms), prefix))
        for m in ms:
            G.add(r, m, "dyn", line)

    def prefix_of(arg):
        """'"EquipView" .. x' -> "EquipView"; a local set to such a string -> its prefix"""
        if len(arg) >= 2 and arg[0][0] == "str" and is_op(arg[1], ".."):
            return arg[0][1]
        if len(arg) == 1 and arg[0][0] == "name" and arg[0][1] in strprefix:
            return strprefix[arg[0][1]]
        return None

    def chain(i):
        """toks[i] is a primary name. Returns (node, next index, consumed_as_value)."""
        k, v, line = toks[i]
        if v == "script":
            node = r
        elif v == "game":
            node = GAME
        elif v == "workspace":
            node = by_path("Workspace")
        elif v in aliases:
            node = aliases[v]
        else:
            node = UNKNOWN
        j = i + 1
        while j < n:
            t = toks[j]
            if is_op(t, ".") and j + 1 < n and toks[j + 1][0] == "name":
                nxt = member(node, toks[j + 1][1]) if node is not UNKNOWN else UNKNOWN
                if isinstance(node, dict) and node.get("cls") == "ModuleScript" and node is not r:
                    G.add(r, node, "pass" if isinstance(nxt, dict) and nxt.get("id", 0) > 0 else "ref", t[2])
                node = nxt
                j += 2
                continue
            if is_op(t, "["):
                e = matching(toks, j, "[", "]")
                inner = toks[j + 1:e]
                if len(inner) == 1 and inner[0][0] == "str":
                    nxt = member(node, inner[0][1]) if node is not UNKNOWN else UNKNOWN
                else:
                    if node is not UNKNOWN:
                        scan(node, t[2], "[expr]", False, prefix_of(inner))
                    nxt = UNKNOWN
                if isinstance(node, dict) and node.get("cls") == "ModuleScript" and node is not r:
                    G.add(r, node, "ref", t[2])
                node = nxt
                j = e + 1
                continue
            if is_op(t, ":") and j + 2 < n and toks[j + 1][0] == "name" and is_op(toks[j + 2], "("):
                meth = toks[j + 1][1]
                e = matching(toks, j + 2, "(", ")")
                args = split_args(toks, j + 2, e)
                first = args[0] if args else []
                lit = first[0][1] if len(first) == 1 and first[0][0] == "str" else None
                recursive = len(args) > 1 and len(args[1]) == 1 and args[1][0][1] == "true"
                if isinstance(node, dict) and node.get("cls") == "ModuleScript" and node is not r:
                    G.add(r, node, "ref", t[2])
                if node is UNKNOWN:
                    nxt = UNKNOWN
                elif meth in ("FindFirstChild", "WaitForChild") and lit is not None and not recursive:
                    nxt = member(node, lit)
                elif meth == "FindFirstChild" and lit is not None and recursive:
                    hits = [d for d in (descendants(node) if node is not GAME else []) if d["name"] == lit]
                    for h in hits:
                        G.add(r, h, "ref", t[2])
                        for m in mods_in(h, True):
                            G.add(r, m, "ref", t[2])
                    nxt = hits[0] if hits else None
                elif meth in DYN_METHODS:
                    hname = None
                    if len(first) == 1 and first[0][0] == "name":
                        for hn, (param, body) in helpers.items():
                            if param == first[0][1] and body <= j < body + 400:
                                hname = hn
                                break
                    if hname is not None and isinstance(node, dict) and node.get("id", 0) > 0 and not recursive:
                        helper_base[hname] = node
                        G.scans.append((r["id"], t[2], node["id"], "helper:" + hname, 0, None))
                    else:
                        scan(node, t[2], meth + ("(expr,true)" if recursive else "(expr)"), recursive or meth == "FindFirstDescendant", prefix_of(first))
                    nxt = UNKNOWN
                elif meth == "GetChildren":
                    scan(node, t[2], "GetChildren", False)
                    nxt = UNKNOWN
                elif meth == "GetDescendants":
                    scan(node, t[2], "GetDescendants", True)
                    nxt = UNKNOWN
                elif meth == "GetService" and node is GAME and lit is not None:
                    nxt = roots_by_name.get(lit)
                elif meth == "FindFirstAncestor" and lit is not None and isinstance(node, dict):
                    cur = node
                    while isinstance(cur, dict):
                        p = cur.get("parent")
                        cur = by_id.get(p) if p else None
                        if cur is not None and cur["name"] == lit:
                            break
                    nxt = cur
                elif meth in KEEP_METHODS:
                    nxt = node
                else:
                    nxt = UNKNOWN
                # walk the arguments too (they hold their own chains)
                walk_range(j + 3, e)
                node = nxt
                j = e + 1
                continue
            if is_op(t, "::"):
                # type cast: skip the type
                j += 1
                depth = 0
                while j < n:
                    tt = toks[j]
                    if tt[0] == "op" and tt[1] in "({<":
                        depth += 1
                    elif tt[0] == "op" and tt[1] in ")}>":
                        if depth == 0:
                            break
                        depth -= 1
                    elif depth == 0 and tt[0] == "op" and tt[1] not in (".", "?", "|", "&"):
                        break
                    elif depth == 0 and tt[0] == "name" and j > 0 and toks[j - 1][0] == "name":
                        break
                    j += 1
                # a cast wraps a whole chain only in parentheses; keep walking postfix ops
                continue
            break
        if isinstance(node, dict) and node.get("cls") == "ModuleScript" and node is not r:
            G.add(r, node, "ref", line)
        return node, j

    def value(i):
        """An alias value: <chain> [and <chain> | or <chain>] or if <cond> then <chain> else <chain>.
        Returns (node, index after the parsed part). Unparsed tails are walked by the caller's loop."""
        k, v, line = toks[i]
        if v == "if":
            # find 'then' at depth 0
            j, depth = i + 1, 0
            while j < n and not (depth == 0 and toks[j][0] == "name" and toks[j][1] == "then"):
                if toks[j][0] == "op" and toks[j][1] in "([{":
                    depth += 1
                elif toks[j][0] == "op" and toks[j][1] in ")]}":
                    depth -= 1
                j += 1
            walk_range(i + 1, j)
            if j + 1 < n and toks[j + 1][0] == "name":
                node, end = value(j + 1)
                if (isinstance(node, dict) or node is GAME) and node is not UNKNOWN:
                    return node, end
                if end < n and toks[end][1] == "else" and end + 1 < n and toks[end + 1][0] == "name":
                    return value(end + 1)
                return node, end
            return UNKNOWN, j + 1
        if v in ("script", "game", "workspace") or v in aliases:
            node, end = chain(i)
        else:
            node, end = UNKNOWN, i + 1
            if v in ("nil", "true", "false"):
                return UNKNOWN, i + 1
        if end < n and toks[end][0] == "name" and toks[end][1] in ("and", "or") and end + 1 < n and toks[end + 1][0] == "name":
            op = toks[end][1]
            node2, end2 = value(end + 1)
            if op == "and":
                return (node2 if (isinstance(node2, dict) or node2 is GAME) else node), end2
            return (node if (isinstance(node, dict) or node is GAME) else node2), end2
        return node, end

    def walk_range(i0, i1):
        i = i0
        while i < i1:
            t = toks[i]
            if t[0] == "name" and not (i > 0 and toks[i - 1][0] == "op" and toks[i - 1][1] in (".", ":")):
                v = t[1]
                # require(<chain>) / pcall(require, <chain>) / xpcall(require, h, <chain>)
                if v == "require" and i + 1 < n and is_op(toks[i + 1], "("):
                    e = matching(toks, i + 1, "(", ")")
                    inner = toks[i + 2:e]
                    if inner and inner[0][0] == "name":
                        node, end = chain(i + 2)
                        if end == e and isinstance(node, dict) and node.get("file"):
                            G.add(r, node, "req", t[2])
                        else:
                            G.unresolved_req[r["id"]].append((t[2], " ".join(x[1] for x in inner)[:160]))
                            walk_range(i + 2, e)
                    else:
                        G.unresolved_req[r["id"]].append((t[2], " ".join(x[1] for x in inner)[:160]))
                        walk_range(i + 2, e)
                    i = e + 1
                    continue
                if v in ("pcall", "xpcall") and i + 3 < n and is_op(toks[i + 1], "(") and toks[i + 2][1] == "require":
                    e = matching(toks, i + 1, "(", ")")
                    args = split_args(toks, i + 1, e)
                    target = args[-1] if len(args) >= 2 else []
                    if target and target[0][0] == "name":
                        # locate the target's first token index
                        k0 = i + 2
                        depth = 0
                        commas = 0
                        want = len(args) - 1
                        while k0 < e:
                            tt = toks[k0]
                            if tt[0] == "op" and tt[1] in "([{":
                                depth += 1
                            elif tt[0] == "op" and tt[1] in ")]}":
                                depth -= 1
                            elif depth == 0 and tt[0] == "op" and tt[1] == ",":
                                commas += 1
                                if commas == want:
                                    k0 += 1
                                    break
                            k0 += 1
                        node, end = chain(k0)
                        if end == e and isinstance(node, dict) and node.get("file"):
                            G.add(r, node, "req", t[2])
                        else:
                            G.unresolved_req[r["id"]].append((t[2], "pcall(require, " + " ".join(x[1] for x in target)[:140] + ")"))
                    i = e + 1
                    continue
                # local NAME [: type] = <chain>
                if v == "local" and i + 2 < n and toks[i + 1][0] == "name":
                    name = toks[i + 1][1]
                    j = i + 2
                    if is_op(toks[j], ":"):
                        depth = 0
                        while j < n and not (depth == 0 and is_op(toks[j], "=")) and toks[j][2] == t[2]:
                            if toks[j][0] == "op" and toks[j][1] in "({<":
                                depth += 1
                            elif toks[j][0] == "op" and toks[j][1] in ")}>":
                                depth -= 1
                            j += 1
                    if j < n and is_op(toks[j], "=") and j + 1 < n and toks[j + 1][0] == "name":
                        node, end = value(j + 1)
                        if isinstance(node, dict) or node is GAME:
                            aliases[name] = node
                            i = max(end, j + 1)
                        else:
                            aliases.pop(name, None)
                            i = j + 1  # not a path: walk the right-hand side itself (calls, tables, closures)
                        continue
                    i += 2
                    continue
                # NAME = <chain> (re-assignment of a known alias)
                if v in aliases and i + 2 < n and is_op(toks[i + 1], "=") and toks[i + 2][0] == "name":
                    node, end = value(i + 2)
                    if isinstance(node, dict) or node is GAME:
                        aliases[v] = node
                    i = end
                    continue
                if i + 1 < n and is_op(toks[i + 1], "("):
                    e = matching(toks, i + 1, "(", ")")
                    args = split_args(toks, i + 1, e)
                    lits = len(args) >= 2 and all(len(x) == 1 and x[0][0] == "str" for x in args[1:])
                    if len(args) >= 2 and args[0] and args[0][0][0] == "name" and args[1] and (is_op(args[1][0], "{") or lits):
                        names = [x[1] for x in args[1] if x[0] == "str"] if not lits else [x[0][1] for x in args[1:]]
                        k0 = i + 2
                        base, _ = chain(k0) if (args[0][0][1] in ("script", "game", "workspace") or args[0][0][1] in aliases) else (UNKNOWN, k0)
                        node = base
                        for nm in names:
                            node = (by_id.get(node.get("parent")) if nm == ".." and isinstance(node, dict) and node.get("parent") else member(node, nm)) if node is not UNKNOWN else UNKNOWN
                        if isinstance(node, dict) and node.get("file"):
                            G.add(r, node, "ref", t[2])
                            path_helper_args.add(k0)
                if v in ("script", "game", "workspace") or v in aliases:
                    node, end = chain(i)
                    nxt = toks[end] if end < n else None
                    prev = toks[i - 1] if i > 0 else None
                    if isinstance(node, dict) and kids[node["id"]] and node["id"] > 0:
                        BINOPS = ("==", "~=", "..", "<", ">", "<=", ">=", "+", "-", "*", "/", "and", "or", ":", ".", "[", "(")
                        ends = nxt is None or not (nxt[1] in BINOPS)
                        as_value = (nxt is not None and nxt[0] == "op" and nxt[1] in (",", ")", "}")) or (
                            ends and prev is not None and ((prev[0] == "op" and prev[1] in ("(", ",", "{", "=")) or prev[1] == "return"))
                        parent_set = i >= 3 and is_op(toks[i - 1], "=") and toks[i - 2][1] == "Parent" and is_op(toks[i - 3], ".")
                        if as_value and not parent_set and i not in path_helper_args and any(k.get("file") for k in kids[node["id"]]):
                            G.escapes[node["id"]].append((r["id"], t[2], " ".join(x[1] for x in toks[max(i - 2, 0):min(end + 2, n)])[:160]))
                    i = max(end, i + 1)
                    continue
            i += 1

    walk_range(0, n)
    for q in range(n - 3):
        hn = toks[q][1]
        if toks[q][0] == "name" and hn in helper_base and is_op(toks[q + 1], "(") and toks[q + 2][0] == "str" \
                and not (q > 0 and toks[q - 1][1] == "function"):
            target = member(helper_base[hn], toks[q + 2][1])
            if isinstance(target, dict):
                G.add(r, target, "ref", toks[q][2])


for r in SCRIPTS:
    walk_script(r)

# --- roots + reachability -----------------------------------------------------------------------------------------
TESTS, DEVTOOLS, DRAFTS = "ServerStorage.Tests", "ServerStorage.DevTools", "StarterGui.UI.Drafts"


def rollback_root(r):
    for x in [r] + ancestors(r):
        n = x["name"]
        if x["path"].startswith("ServerStorage.AuditRollback") or re.search(r"(?i)rollback|backup", n):
            return x["path"]
    return None


def category_of_place(r):
    if is_under(r, [TESTS]):
        return "spec"
    if is_under(r, [DEVTOOLS]):
        return "devtools"
    if is_under(r, [DRAFTS]):
        return "draft"
    if rollback_root(r):
        return "rollback"
    return "game"


LOADER_FOLDERS = ["StarterPlayer.StarterPlayerScripts.Client.Controllers", "StarterPlayer.StarterPlayerScripts.Client.Rendering",
                  "ServerScriptService.Server.Services"]
runtime_roots, notes = set(), {}
for r in SCRIPTS:
    place = category_of_place(r)
    if r["cls"] in ("Script", "LocalScript") and place == "game":
        if r.get("enabled") == "false":
            notes[r["id"]] = "disabled"
            continue
        runtime_roots.add(r["id"])
for fp in LOADER_FOLDERS:
    f = by_path(fp)
    for k in kids[f["id"]] if f else []:
        if k["cls"] == "ModuleScript":
            runtime_roots.add(k["id"])
dev_roots = {r["id"] for r in SCRIPTS if category_of_place(r) == "devtools"}
spec_roots = {r["id"] for r in SCRIPTS if category_of_place(r) == "spec"}


def reach(start):
    seen, stack = set(), list(start)
    while stack:
        i = stack.pop()
        if i in seen:
            continue
        seen.add(i)
        stack.extend(G.edges[i].keys())
    return seen


live = reach(runtime_roots)
dev = reach(dev_roots)
spec = reach(spec_roots)
rev = collections.defaultdict(set)
for s, ds in G.edges.items():
    for d in ds:
        rev[d].add(s)


def status(r):
    i = r["id"]
    if i in live:
        return "live"
    place = category_of_place(r)
    if place in ("draft", "rollback"):
        return place
    if i in dev:
        return "devtools"
    if i in spec:
        return "spec-only"
    return "unreached"


out = {"scripts": len(SCRIPTS), "modules": len(MODULES), "runtime_roots": len(runtime_roots), "live": 0, "by_status": {},
       "modules_by_status": collections.defaultdict(list)}
counts = collections.Counter()
for r in SCRIPTS:
    s = status(r)
    counts[(r["cls"], s)] += 1
    if r["cls"] == "ModuleScript":
        out["modules_by_status"][s].append(r["path"])
print("scripts %d (modules %d), runtime roots %d, live %d, devtools-reach %d, spec-reach %d" % (
    len(SCRIPTS), len(MODULES), len(runtime_roots), len(live), len(dev), len(spec)))
for (cls, s), c in sorted(counts.items()):
    print("  %-12s %-10s %d" % (cls, s, c))


def rel(i):
    return by_id[i]["path"]


cands = []
for r in MODULES:
    s = status(r)
    if s in ("unreached",):
        readers = sorted(rel(x) for x in rev[r["id"]])
        cands.append({"path": r["path"], "id": r["id"], "bytes": r["bytes"], "sum": r["sum"], "readers": readers})
if a.json:
    json.dump({
        "status": {r["path"]: status(r) for r in SCRIPTS},
        "ids": {r["path"]: r["id"] for r in SCRIPTS},
        "edges": {rel(s): {rel(d): sorted(k) for d, k in ds.items()} for s, ds in G.edges.items()},
        "sites": {"%s -> %s" % (rel(s), rel(d)): v for (s, d), v in G.sites.items()},
        "scans": [{"script": rel(s), "line": ln, "base": by_id[b]["path"] if b else "game", "op": op, "modules": nm, "prefix": px}
                  for (s, ln, b, op, nm, px) in G.scans],
        "escapes": {by_id[c]["path"]: [{"script": rel(s), "line": ln, "text": tx} for (s, ln, tx) in v]
                    for c, v in G.escapes.items()},
        "unresolved_req": {rel(s): v for s, v in G.unresolved_req.items()},
        "candidates": cands,
        "disabled": [rel(i) for i in notes],
        "runtime_roots": sorted(rel(i) for i in runtime_roots),
    }, open(a.json, "w"), indent=1)
print("unreached modules: %d" % len(cands))
if a.verbose:
    for c in sorted(cands, key=lambda c: c["path"]):
        print("  %7d %s %s" % (c["bytes"], c["path"], ("<- " + ", ".join(c["readers"][:3])) if c["readers"] else ""))
