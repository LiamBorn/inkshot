"""Anchor-based edits on pulled Studio sources, turned into exact hunks for the push (third-person polish).

New code is written with 4 spaces per indent level and converted to tabs; anchors are whole lines compared after
stripping, and must be unique (or picked with nth). hunks(before, after) derives exact (old, new) pairs with enough
context lines to match once, for hunklib.build().
"""
import difflib, re


def tabs(block: str, base: int = 0) -> str:
    out = []
    for line in block.strip("\n").split("\n"):
        if line.strip() == "":
            out.append("")
            continue
        stripped = line.lstrip(" ")
        spaces = len(line) - len(stripped)
        # whole indent levels become tabs; a remainder (aligned comment text) stays as spaces
        out.append("\t" * (base + spaces // 4) + " " * (spaces % 4) + stripped)
    return "\n".join(out) + "\n"


class Source:
    def __init__(self, text: str, name: str = ""):
        self.lines = text.split("\n")
        self.name = name

    def text(self) -> str:
        return "\n".join(self.lines)

    def find(self, anchor: str, nth: int = 1, start: int = 0) -> int:
        want = anchor.strip()
        hits = [i for i in range(start, len(self.lines)) if self.lines[i].strip() == want]
        if len(hits) < nth or (nth == 1 and len(hits) != 1 and start == 0):
            raise SystemExit(f"{self.name}: anchor {anchor!r} found {len(hits)} times")
        return hits[nth - 1]

    def find_from(self, anchor: str, start: int) -> int:
        want = anchor.strip()
        for i in range(start, len(self.lines)):
            if self.lines[i].strip() == want:
                return i
        raise SystemExit(f"{self.name}: anchor {anchor!r} not found after line {start + 1}")

    def indent_of(self, index: int) -> int:
        line = self.lines[index]
        return len(line) - len(line.lstrip("\t"))

    def insert_after(self, anchor: str, block: str, base=None, nth: int = 1):
        i = self.find(anchor, nth)
        level = self.indent_of(i) if base is None else base
        self.lines[i + 1:i + 1] = tabs(block, level).rstrip("\n").split("\n")

    def insert_before(self, anchor: str, block: str, base=None, nth: int = 1):
        i = self.find(anchor, nth)
        level = self.indent_of(i) if base is None else base
        self.lines[i:i] = tabs(block, level).rstrip("\n").split("\n")

    def replace(self, first: str, last: str, block: str, base=None, nth: int = 1):
        """Replaces the lines from the one matching `first` through the next one matching `last`."""
        i = self.find(first, nth)
        j = self.find_from(last, i)
        level = self.indent_of(i) if base is None else base
        self.lines[i:j + 1] = tabs(block, level).rstrip("\n").split("\n")

    def replace_line(self, anchor: str, block: str, base=None, nth: int = 1):
        self.replace(anchor, anchor, block, base, nth)

    def sub(self, old: str, new: str):
        text = self.text()
        if text.count(old) != 1:
            raise SystemExit(f"{self.name}: text {old[:80]!r} found {text.count(old)} times")
        self.lines = text.replace(old, new).split("\n")


def hunks(before: str, after: str, name: str = "", context: int = 2):
    a, b = before.split("\n"), after.split("\n")
    sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
    regions = []
    for group in sm.get_grouped_opcodes(context):
        regions.append([group[0][1], group[-1][2], group[0][3], group[-1][4]])

    def merge(rs):
        rs.sort()
        out = [rs[0]]
        for r in rs[1:]:
            last = out[-1]
            if r[0] <= last[1]:
                # the lines between two regions are equal in both texts, so the union stays aligned
                last[1], last[3] = max(last[1], r[1]), max(last[3], r[3])
            else:
                out.append(r)
        return out

    if not regions:
        return []
    regions = merge(regions)
    for _ in range(200):
        changed = False
        for r in regions:
            old = "\n".join(a[r[0]:r[1]])
            if old == "" or before.count(old) != 1:
                if r[0] > 0:
                    r[0] -= 1
                    r[2] -= 1
                    changed = True
                if r[1] < len(a):
                    r[1] += 1
                    r[3] += 1
                    changed = True
        if not changed:
            break
        regions = merge(regions)
    result = [("\n".join(a[r[0]:r[1]]), "\n".join(b[r[2]:r[3]])) for r in regions]
    text = before
    for old, new in result:
        if text.count(old) != 1:
            raise SystemExit(f"{name}: derived hunk is not unique:\n{old[:200]}")
        text = text.replace(old, new)
    if text != after:
        raise SystemExit(f"{name}: hunks do not rebuild the edited source")
    return result
