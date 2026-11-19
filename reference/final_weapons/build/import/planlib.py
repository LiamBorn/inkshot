"""A tiny reader / writer for the planner's plan lines (a Lua subset: {k=v,...} tables, numbers, strings, arrays), with
absolute board boxes so a fix script can move parts between parents without changing where they draw.

Board coordinates: px of the 1920 x 1080 board (origin = Figma `Base Color` 1639:2456). The planner measured the
top-level parts from the group FinalWeapons 1639:2455, whose origin is 59 px left of the board (ROOT_X = -59)."""
import re

ROOT_X, ROOT_Y = -59.0, 0.0

_num = re.compile(r"-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?")
_ident = re.compile(r"[A-Za-z_]\w*")


def _string(s, i):
    assert s[i] == '"'
    i += 1
    out = []
    while s[i] != '"':
        c = s[i]
        if c == "\\":
            n = s[i + 1]
            if n == "u":
                j = s.index("}", i)
                out.append(chr(int(s[i + 3:j], 16)))
                i = j + 1
                continue
            out.append({"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\"}[n])
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out), i + 1


def _value(s, i):
    if s[i] == "{":
        return _table(s, i)
    if s[i] == '"':
        return _string(s, i)
    m = _num.match(s, i)
    assert m, s[i:i + 40]
    t = m.group(0)
    v = float(t)
    return (int(v) if re.fullmatch(r"-?\d+", t) else v), m.end()


def _table(s, i):
    assert s[i] == "{"
    i += 1
    keyed, items = {}, []
    while s[i] != "}":
        m = _ident.match(s, i)
        if m and s[m.end()] == "=":
            v, i = _value(s, m.end() + 1)
            keyed[m.group(0)] = v
        else:
            v, i = _value(s, i)
            items.append(v)
        if s[i] == ",":
            i += 1
    assert not (keyed and items), s
    return (keyed if keyed or not items else items), i + 1


def parse(line):
    v, i = _table(line.strip().rstrip(","), 0)
    return v


def num(v):
    if isinstance(v, int):
        return str(v)
    r = round(v, 2)
    if abs(r - round(r)) < 1e-9:
        return str(int(round(r)))
    return ("%.2f" % r).rstrip("0").rstrip(".")


def _str(v):
    out = []
    for c in v:
        if c == "\\":
            out.append("\\\\")
        elif c == '"':
            out.append('\\"')
        elif c == "\n":
            out.append("\\n")
        elif ord(c) < 32:
            out.append("\\u{%x}" % ord(c))
        else:
            out.append(c)
    return '"' + "".join(out) + '"'


def ser(v):
    if isinstance(v, dict):
        return "{" + ",".join("%s=%s" % (k, ser(x)) for k, x in v.items()) + "}"
    if isinstance(v, list):
        return "{" + ",".join(ser(x) for x in v) + "}"
    if isinstance(v, str):
        return _str(v)
    if isinstance(v, bool):
        return "1" if v else "0"
    return num(v)


ORDER = ["i", "p", "k", "n", "v", "img", "tint", "imgT", "cx", "cy", "w", "h", "r", "fill", "blend", "bg", "grad", "stroke",
         "corner", "shadows", "clip", "op", "ts", "ax", "multi", "font", "rich", "color", "t", "tstroke", "tshadow"]


class Plan:
    """Elements in build order; each keeps its absolute top-left (X, Y) while the tree is edited."""

    def __init__(self, path, root=(ROOT_X, ROOT_Y)):
        """root: where p == 0 coordinates start in board px: the group origin for the planner's plan_raw.lua,
        (0, 0) for plan_fixed.lua / plan.lua (already on the board)."""
        lines = [l.strip().rstrip(",") for l in open(path, encoding="utf-8") if l.strip() and l.strip() not in ("{", "}")]
        self.els = [parse(l) for l in lines]
        self.by = {e["i"]: e for e in self.els}
        for e in self.els:  # parents come before children
            assert abs(e.get("r", 0)) < 1e-6 or not self.children(e["i"]), "rotated container %s" % e["n"]
            px, py = root if e["p"] == 0 else self.origin(e["p"])
            e["X"] = px + e["cx"] - e["w"] / 2
            e["Y"] = py + e["cy"] - e["h"] / 2
        self.next_i = max(self.by) + 1

    def origin(self, p):
        """Top-left of a part in board px (the Board itself for p == 0: the builder places top-level parts on it)."""
        if p == 0:
            return 0.0, 0.0
        q = self.by[p]
        return q["X"], q["Y"]

    def children(self, i):
        return [e for e in self.els if e["p"] == i]

    def find(self, path, root=0):
        """'Grid/Card2/Tag' -> element (names along the parent chain; the first match at each step)."""
        cur = root
        for name in path.split("/"):
            hits = [e for e in self.els if e["p"] == cur and e["n"] == name]
            assert hits, "no %s under %s" % (name, cur)
            cur = hits[0]["i"]
        return self.by[cur]

    def box(self, e):
        return (e["X"], e["Y"], e["w"], e["h"])

    def set_box(self, e, x, y, w, h):
        """New box for a part; its children keep their absolute boxes."""
        e["X"], e["Y"], e["w"], e["h"] = x, y, w, h

    def new(self, after, parent, **fields):
        """Insert a new element right after element `after` (or as the first child when after == parent)."""
        e = {"i": self.next_i, "p": parent["i"] if parent else 0}
        self.next_i += 1
        e.update(fields)
        idx = self.els.index(after) + 1
        self.els.insert(idx, e)
        self.by[e["i"]] = e
        return e

    def reparent(self, e, parent):
        e["p"] = parent["i"] if parent else 0

    def move_after(self, e, anchor):
        """Move e (and its whole subtree) so it is built right after anchor's subtree."""
        sub = self.subtree(e)
        for s in sub:
            self.els.remove(s)
        tail = self.subtree(anchor)[-1]
        idx = self.els.index(tail) + 1
        self.els[idx:idx] = sub

    def move_first(self, e, parent):
        """Move e (and its subtree) to be the first child built under parent."""
        sub = self.subtree(e)
        for s in sub:
            self.els.remove(s)
        idx = self.els.index(parent) + 1
        self.els[idx:idx] = sub

    def subtree(self, e):
        out, ids = [], {e["i"]}
        start = self.els.index(e)
        out.append(e)
        for x in self.els[start + 1:]:
            if x["p"] in ids:
                out.append(x)
                ids.add(x["i"])
        # also catch children listed before e (shouldn't happen, parents first)
        return out

    def delete(self, e):
        assert not self.children(e["i"]), "delete %s: has children" % e["n"]
        self.els.remove(e)
        del self.by[e["i"]]

    def absorb(self, holder, pic, kind=None):
        """holder (a Frame / ImageButton) takes pic's picture as its own image: box = pic's box, img / tint / imgT copied;
        pic is deleted. kind: new k for the holder ("L" ImageLabel, "B" ImageButton)."""
        for key in ("img", "tint", "imgT", "fill", "blend"):
            if key in pic:
                holder[key] = pic[key]
        holder["X"], holder["Y"], holder["w"], holder["h"] = pic["X"], pic["Y"], pic["w"], pic["h"]
        if kind:
            holder["k"] = kind
        self.delete(pic)

    def collapse(self, wrapper):
        """Children of wrapper move up to wrapper's parent (same absolute boxes); wrapper is deleted."""
        for c in self.children(wrapper["i"]):
            c["p"] = wrapper["p"]
        self.delete(wrapper)

    def renumber_check(self):
        seen = set()
        for e in self.els:
            assert e["p"] == 0 or e["p"] in seen, "parent after child: %s" % e["n"]
            seen.add(e["i"])

    def lines(self):
        self.renumber_check()
        out = []
        for e in self.els:
            px, py = self.origin(e["p"])
            d = {}
            e["cx"] = round(e["X"] + e["w"] / 2 - px, 2)
            e["cy"] = round(e["Y"] + e["h"] / 2 - py, 2)
            for k in ORDER:
                if k in e:
                    d[k] = e[k]
            for k in e:
                if k not in d and k not in ("X", "Y"):
                    d[k] = e[k]
            if d.get("v") == 1:
                del d["v"]
            out.append(ser(d))
        return out

    def save(self, path):
        open(path, "w", encoding="utf-8").write(",\n".join(self.lines()) + "\n")
