"""Applies a strip stage's edits: strip/<stage>/before/<path>.lua -> strip/<stage>/after/<path>.lua.

  python3 -I patch_stage.py <stage> [<edit name> ...]   (re-creates each after file from its before copy + the stage's
                                                          strip/<stage>/edits/*.py; names = only those edit files)

Each strip/<stage>/edits/<name>.py defines PATH (dotted instance path) and EDITS: a list of
  ("replace", old, new)          old must occur exactly once
  ("drop_case", title_start)     removes the whole t.it("<title_start>...", function() ... end) block (by indentation)
  ("drop_describe", title_start) same for a t.describe block
Prints bytes + (h*31+byte) % 2^32 before / after for CHANGES.md.
"""
import glob
import os
import re
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def csum(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h


def drop_block(src, kind, title):
    """Removes `t.<kind>("<title>..." , function() ... end)` (+ its leading comment lines at the same indent).
    kind "it" / "describe" = t.it / t.describe; any other kind is a bare call name (e.g. "test", "it", "itNew")."""
    if kind.startswith("bare:"):
        call = re.escape(kind[5:])
    else:
        call = ("t\\." + kind) if kind in ("it", "describe") else re.escape(kind)
    pat = re.compile(r"(?m)^([ \t]*)%s\(\"%s" % (call, re.escape(title)))
    hits = list(pat.finditer(src))
    if len(hits) != 1:
        raise SystemExit("drop %s %r: %d matches" % (kind, title, len(hits)))
    m = hits[0]
    indent = m.group(1)
    start = m.start()
    # the block ends at the first line that is exactly "<indent>end)" after the start
    end_pat = re.compile(r"(?m)^%send(?:,[^\n]*)?\)[ \t]*\n" % re.escape(indent))
    e = end_pat.search(src, m.end())
    if e is None:
        raise SystemExit("drop %s %r: no closing end)" % (kind, title))
    # take the comment lines right above it (same indent), and one blank line after when the block sits between blanks
    lines_before = src[:start].split("\n")
    cut = start
    i = len(lines_before) - 2
    while i >= 0 and lines_before[i].startswith(indent + "--"):
        cut -= len(lines_before[i]) + 1
        i -= 1
    head, rest = src[:cut], src[e.end():]
    # one blank line between neighbours, none right after "function()" or right before the closing "end)"
    while rest.startswith("\n") and (head.endswith("\n\n") or head.endswith("function()\n")):
        rest = rest[1:]
    nxt = rest.lstrip("\n").split("\n", 1)[0]
    if re.match(r"^[ \t]*end\)", nxt):
        rest = rest.lstrip("\n")
        while head.endswith("\n\n"):
            head = head[:-1]
    return head + rest


def apply(path, edits):
    name = path + ".lua"
    before = open(os.path.join(STAGE, "before", name), "rb").read()
    src = before.decode("utf-8")
    for edit in edits:
        op = edit[0]
        if op == "replace":
            old, new = edit[1], edit[2]
            n = src.count(old)
            if n != 1:
                raise SystemExit("%s: replace %r occurs %d times" % (name, old[:80], n))
            src = src.replace(old, new)
        elif op == "replace_all":
            old, new, want = edit[1], edit[2], edit[3]
            n = src.count(old)
            if n != want:
                raise SystemExit("%s: replace_all %r occurs %d times, expected %d" % (name, old[:80], n, want))
            src = src.replace(old, new)
        elif op == "drop_case":
            src = drop_block(src, "it", edit[1])
        elif op == "drop_describe":
            src = drop_block(src, "describe", edit[1])
        elif op == "drop_call":
            src = drop_block(src, edit[1], edit[2])
        else:
            raise SystemExit("unknown op " + op)
    after = src.encode("utf-8")
    os.makedirs(os.path.join(STAGE, "after"), exist_ok=True)
    open(os.path.join(STAGE, "after", name), "wb").write(after)
    print("%-58s before %7d %10d  after %7d %10d" % (path, len(before), csum(before), len(after), csum(after)))


def before_lines(path):
    """The before copy's lines (keepends), so an edit file can quote exact ranges: B = before(PATH); L(a, b)."""
    return open(os.path.join(STAGE, "before", path + ".lua"), encoding="utf-8").read().splitlines(True)


def tabs(text):
    """New text written with 4-space indents -> the specs' tab indents (leading groups of 4 spaces only)."""
    out = []
    for line in text.split("\n"):
        stripped = line.lstrip(" ")
        n = (len(line) - len(stripped)) // 4
        out.append("\t" * n + " " * ((len(line) - len(stripped)) % 4) + stripped)
    return "\n".join(out)


STAGE = os.path.join(ROOT, "strip", sys.argv[1])
only = set(sys.argv[2:])
for f in sorted(g for g in glob.glob(os.path.join(STAGE, "edits", "*.py")) if not os.path.basename(g).startswith("_")):
    if only and os.path.basename(f)[:-3] not in only:
        continue
    ns = runpy.run_path(f, init_globals={"before": before_lines, "T": tabs})
    apply(ns["PATH"], ns["EDITS"])
