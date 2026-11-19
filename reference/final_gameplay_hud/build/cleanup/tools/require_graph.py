"""Static require graph of a place dump (tools/rbxl_dump.js or tools/studio_dump.lua output).

  python3 -I require_graph.py <dumpDir> [--focus <path prefix> ...] [--json out.json]

Entry points: the client / server Bootstraps, ReplicatedFirst scripts, every direct ModuleScript child of the Loader
folders (Client.Controllers, Client.Rendering, Server.Services), and the LocalScripts / Scripts inside the LIVE
ScreenGuis of StarterGui.UI (cloned into PlayerGui at run time; Drafts are never cloned).
A module is live when a live script requires it (static path, a local alias of a path, pcall(require, path),
MatchHud's optionalModule(parent, {names}), or a FindFirstChild / WaitForChild chain with literal names).
Requires the tool cannot resolve are printed so a person can check them; a dead module whose Name appears as a
string literal in live code is flagged "name-mentioned" (possible dynamic require).
"""
import argparse
import collections
import json
import os
import re
import sys

ap = argparse.ArgumentParser()
ap.add_argument("dump")
ap.add_argument("--focus", nargs="*", default=[])
ap.add_argument("--json")
ap.add_argument("--show-unresolved", action="store_true")
a = ap.parse_args()

rows = json.load(open(os.path.join(a.dump, "tree.json")))
by_id = {r["id"]: r for r in rows}
kids = collections.defaultdict(list)
for r in rows:
    if r.get("parent") is not None:
        kids[r["parent"]].append(r)
roots = {r["name"]: r for r in rows if r.get("parent") is None}
SCRIPTS = [r for r in rows if r.get("file")]


def child(inst, name):
    if inst is None:
        return None
    for k in kids[inst["id"]]:
        if k["name"] == name:
            return k
    return None


def by_path(path):
    segs = path.split(".")
    node = roots.get(segs[0])
    for s in segs[1:]:
        node = child(node, s)
    return node


def source(r):
    return open(os.path.join(a.dump, "src", r["file"]), "rb").read().decode("utf-8", "replace")


# --- lexing: drop comments, keep strings -------------------------------------------------------------------------
LONG_OPEN = re.compile(r"\[(=*)\[")


def strip_comments(src):
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c == "-" and src.startswith("--", i):
            m = LONG_OPEN.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, m.end())
                j = n if j < 0 else j + len(close)
                out.append("\n" * src.count("\n", i, j))
                i = j
            else:
                j = src.find("\n", i)
                i = n if j < 0 else j
            continue
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == "\\":
                    j += 1
                elif src[j] == "\n":
                    break
                j += 1
            out.append(src[i:j + 1])
            i = j + 1
            continue
        if c == "`":
            j = src.find("`", i + 1)
            j = n if j < 0 else j + 1
            out.append(src[i:j])
            i = j
            continue
        if c == "[":
            m = LONG_OPEN.match(src, i)
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, m.end())
                j = n if j < 0 else j + len(close)
                out.append(src[i:j])
                i = j
                continue
        out.append(c)
        i += 1
    return "".join(out)


TOKEN = re.compile(r"\s*(?:(?P<str>\"(?:[^\"\\\n]|\\.)*\"|'(?:[^'\\\n]|\\.)*')|(?P<num>\d+(?:\.\d+)?)|(?P<id>[A-Za-z_]\w*)|(?P<op>::|[.:()\[\],{}?|&<>=-]))")


def tokens(text):
    out, i = [], 0
    while i < len(text):
        m = TOKEN.match(text, i)
        if not m or m.end() == i:
            if text[i:].strip() == "":
                break
            return None
        i = m.end()
        kind = m.lastgroup
        val = m.group(kind)
        if kind == "str":
            val = val[1:-1]
        out.append((kind, val))
    return out


def drop_casts(toks):
    """Remove `:: Type` annotations (simple, optional, generic or table types) so chains read plainly."""
    out, i = [], 0
    while i < len(toks):
        if toks[i] == ("op", "::"):
            i += 1
            depth = 0
            while i < len(toks):
                k, v = toks[i]
                if v in ("{", "(", "<"):
                    depth += 1
                elif v in ("}", ")", ">"):
                    if depth == 0:
                        break
                    depth -= 1
                elif depth == 0 and v in (",",):
                    break
                elif depth == 0 and k == "op" and v in (".", ":", "["):
                    pass
                elif depth == 0 and k == "id" and out and i > 0 and toks[i - 1][0] == "id":
                    break
                i += 1
            continue
        out.append(toks[i])
        i += 1
    return out


RUNTIME = {
    ("ReplicatedStorage", "UITemplates"): "StarterGui.UI",
}


class Unresolved(Exception):
    pass


def eval_chain(toks, script, aliases):
    """Evaluates a path chain; returns an instance row. Raises Unresolved."""
    pos = [0]

    def peek(off=0):
        j = pos[0] + off
        return toks[j] if j < len(toks) else (None, None)

    def take():
        t = peek()
        pos[0] += 1
        return t

    def primary():
        k, v = take()
        if v == "(":
            val = chain()
            if take()[1] != ")":
                raise Unresolved("paren")
            return val
        if k != "id":
            raise Unresolved("primary %r" % (v,))
        if v == "script":
            return script
        if v == "game":
            return "GAME"
        if v == "workspace":
            return roots.get("Workspace")
        if v in aliases:
            val = aliases[v]
            if val is None:
                raise Unresolved("alias %s unresolved" % v)
            return val
        raise Unresolved("name %s" % v)

    def chain():
        node = primary()
        while True:
            k, v = peek()
            if v == ".":
                take()
                k2, name = take()
                if k2 != "id":
                    raise Unresolved("dot")
                node = member(node, name)
            elif v == "[":
                take()
                k2, name = take()
                if k2 != "str" or take()[1] != "]":
                    raise Unresolved("index")
                node = member(node, name)
            elif v == ":":
                take()
                k2, meth = take()
                if take()[1] != "(":
                    raise Unresolved("call")
                args = []
                while peek()[1] != ")":
                    t = take()
                    if t[0] is None:
                        raise Unresolved("args")
                    if t[1] != ",":
                        args.append(t)
                take()
                if meth in ("WaitForChild", "FindFirstChild") and args and args[0][0] == "str":
                    node = member(node, args[0][1], strict=True)
                elif meth == "GetService" and args and args[0][0] == "str" and node == "GAME":
                    node = roots.get(args[0][1])
                elif meth == "FindFirstAncestor" and args and args[0][0] == "str":
                    cur = node
                    while cur is not None and cur != "GAME":
                        cur = by_id.get(cur.get("parent"))
                        if cur is not None and cur["name"] == args[0][1]:
                            break
                    node = cur
                else:
                    raise Unresolved("method %s" % meth)
            else:
                break
            if node is None:
                raise Unresolved("missing")
        return node

    def member(node, name, strict=False):
        if node == "GAME":
            return roots.get(name)
        if node is None:
            return None
        if name == "Parent" and not strict:
            return by_id.get(node.get("parent"))
        c = child(node, name)
        if c is not None:
            return c
        if name == "LocalPlayer" and node["name"] == "Players":
            return {"id": -100, "name": "LocalPlayer", "cls": "Player", "parent": node["id"], "path": "Players.LocalPlayer"}
        if node.get("path") == "Players.LocalPlayer" and name == "PlayerScripts":
            return by_path("StarterPlayer.StarterPlayerScripts")
        if node.get("path") == "Players.LocalPlayer" and name == "PlayerGui":
            return {"id": -101, "name": "PlayerGui", "cls": "PlayerGui", "parent": -100, "path": "Players.LocalPlayer.PlayerGui"}
        remap = RUNTIME.get((node["name"], name))
        if remap:
            return by_path(remap)
        return None

    val = chain()
    if pos[0] != len(toks):
        raise Unresolved("trailing %r" % (toks[pos[0]:pos[0] + 3],))
    return val


def balanced(text, start):
    """text[start] == '('; returns the inside and the index after the matching ')'."""
    depth = 0
    for j in range(start, len(text)):
        if text[j] == "(":
            depth += 1
        elif text[j] == ")":
            depth -= 1
            if depth == 0:
                return text[start + 1:j], j + 1
    return None, len(text)


def parse_chain(text, script, aliases):
    toks = tokens(text)
    if toks is None:
        raise Unresolved("lex")
    toks = drop_casts(toks)
    return eval_chain(toks, script, aliases)


LOCAL = re.compile(r"(?m)^[ \t]*local[ \t]+([A-Za-z_]\w*)(?:[ \t]*:[^=\n]+)?[ \t]*=[ \t]*([^\n]+)$")
REQ = re.compile(r"\brequire\b")
OPTIONAL = re.compile(r"\boptionalModule\(")

CHAIN = re.compile(r"\b[A-Za-z_]\w*(?:\s*(?:\.\s*[A-Za-z_]\w*|:\s*(?:FindFirstChild|WaitForChild)\s*\(\s*\"[^\"]+\"\s*(?:,\s*[\w.]+\s*)?\)|\[\s*\"[^\"]+\"\s*\]))+")
SIBLING = re.compile(r"\brequireSibling\s*\(\s*\{([^}]*)\}")
edges = collections.defaultdict(set)  # script id -> required module ids
soft = collections.defaultdict(set)  # script id -> module ids reached by a path reference (not a require call)
unresolved = collections.defaultdict(list)  # script path -> [text]
strings_in = {}  # script id -> set of string literals

for r in SCRIPTS:
    src = strip_comments(source(r))
    strings_in[r["id"]] = set(re.findall(r"\"([A-Za-z_][\w]*)\"", src)) | set(re.findall(r"'([A-Za-z_][\w]*)'", src))
    aliases = {}
    for m in LOCAL.finditer(src):
        name, rhs = m.group(1), m.group(2).strip()
        if name in aliases:
            continue
        if rhs.startswith("require") or "require(" in rhs:
            continue
        rhs = re.sub(r"\s*--.*$", "", rhs)
        try:
            val = parse_chain(rhs, r, aliases)
            if isinstance(val, dict):
                aliases[name] = val
        except Unresolved:
            pass
    for m in REQ.finditer(src):
        j = m.end()
        while j < len(src) and src[j] in " \t":
            j += 1
        if j < len(src) and src[j] == "(":
            inner, _ = balanced(src, j)
            arg = inner
        else:
            # pcall(require, X) / xpcall(require, h, X) / require as a value
            pre = src[max(0, m.start() - 8):m.start()]
            k = j
            if k < len(src) and src[k] == ",":
                # take the next argument up to the closing paren or comma at depth 0
                depth, s = 0, k + 1
                e = s
                while e < len(src):
                    ch = src[e]
                    if ch in "([{":
                        depth += 1
                    elif ch in ")]}":
                        if depth == 0:
                            break
                        depth -= 1
                    elif ch == "," and depth == 0:
                        break
                    e += 1
                arg = src[s:e]
            else:
                line = src[src.rfind("\n", 0, m.start()) + 1:src.find("\n", m.end())]
                unresolved[r["path"]].append("require as value: " + line.strip()[:140])
                continue
        if arg is None:
            continue
        try:
            val = parse_chain(arg.strip(), r, aliases)
            if isinstance(val, dict) and val.get("file"):
                edges[r["id"]].add(val["id"])
            else:
                unresolved[r["path"]].append("not a script: " + arg.strip()[:140])
        except Unresolved as e:
            unresolved[r["path"]].append("%s  [%s]" % (arg.strip()[:140], e))
    for m in OPTIONAL.finditer(src):
        inner, _ = balanced(src, m.end() - 1)
        if inner is None or "{" not in inner:
            continue
        base, _, names = inner.partition(",")
        try:
            node = parse_chain(base.strip(), r, aliases)
            for nm in re.findall(r"\"([^\"]+)\"", names):
                node = child(node, nm) if node else None
            if node and node.get("file"):
                edges[r["id"]].add(node["id"])
        except Unresolved:
            pass
    # Soft edges (conservative): any path chain in the code that lands on a ModuleScript counts as a require,
    # because helpers like optional(script:FindFirstChild("Trythis")) or requireSibling({..}) require it later.
    for m in CHAIN.finditer(src):
        text = m.group(0)
        for cut in range(len(text), 0, -1):
            piece = text[:cut]
            try:
                val = parse_chain(piece, r, aliases)
            except Unresolved:
                continue
            if isinstance(val, dict) and val.get("cls") == "ModuleScript" and val["id"] != r["id"]:
                soft[r["id"]].add(val["id"])
            break
    for m in SIBLING.finditer(src):
        names = re.findall(r"\"([^\"]+)\"", m.group(1))
        node = r
        for nm in names:
            node = by_id.get(node.get("parent")) if nm == ".." else child(node, nm)
            if node is None:
                break
        if node is not None and node.get("cls") == "ModuleScript":
            soft[r["id"]].add(node["id"])

# --- entry points ------------------------------------------------------------------------------------------------
entries = set()
for p in ("StarterPlayer.StarterPlayerScripts.Client.Bootstrap", "ServerScriptService.Server.Bootstrap"):
    n = by_path(p)
    if n:
        entries.add(n["id"])
for folder in ("StarterPlayer.StarterPlayerScripts.Client.Controllers", "StarterPlayer.StarterPlayerScripts.Client.Rendering",
               "ServerScriptService.Server.Services"):
    f = by_path(folder)
    for k in kids[f["id"]] if f else []:
        if k["cls"] == "ModuleScript":
            entries.add(k["id"])
for r in SCRIPTS:
    p = r["path"]
    if r["cls"] in ("Script", "LocalScript"):
        if p.startswith("ReplicatedFirst.") or p.startswith("StarterPlayer.StarterCharacterScripts."):
            entries.add(r["id"])
        elif p.startswith("StarterGui.UI.") and not p.startswith("StarterGui.UI.Drafts."):
            entries.add(r["id"])
        elif p.startswith("ServerScriptService.") or p.startswith("Workspace."):
            entries.add(r["id"])

live = set()
stack = list(entries)
while stack:
    i = stack.pop()
    if i in live:
        continue
    live.add(i)
    stack.extend(edges[i])
    stack.extend(soft[i])

rev = collections.defaultdict(set)
for s, ts in list(edges.items()) + list(soft.items()):
    for t in ts:
        rev[t].add(s)

live_strings = set()
for i in live:
    live_strings |= strings_in.get(i, set())


def focused(p):
    return not a.focus or any(p.startswith(f) for f in a.focus)


dead = [r for r in SCRIPTS if r["id"] not in live and focused(r["path"])]
print("scripts %d, entries %d, live %d, dead (in focus) %d" % (len(SCRIPTS), len(entries), len(live), len(dead)))
for r in sorted(dead, key=lambda x: x["path"]):
    req_by = sorted(by_id[s]["path"] for s in rev[r["id"]])
    flag = "name-mentioned" if r["name"] in live_strings else ""
    print("DEAD %-6s %7s %s %s" % (r["cls"][:6], r.get("bytes"), r["path"], flag))
    for s in req_by:
        print("        required by", s, "(live)" if s in live else "")
if a.show_unresolved:
    print("\nUNRESOLVED requires in live scripts (check by hand):")
    for r in SCRIPTS:
        if r["id"] in live and unresolved.get(r["path"]) and focused(r["path"]):
            for u in unresolved[r["path"]]:
                print("  %s: %s" % (r["path"], u))
if a.json:
    json.dump({
        "live": sorted(by_id[i]["path"] for i in live if i in by_id),
        "dead": [{"path": r["path"], "cls": r["cls"], "bytes": r.get("bytes"),
                  "requiredBy": sorted(by_id[s]["path"] for s in rev[r["id"]])} for r in dead],
        "edges": {by_id[s]["path"]: sorted(by_id[t]["path"] for t in ts) for s, ts in edges.items()},
        "unresolved": unresolved,
    }, open(a.json, "w"), indent=1)
