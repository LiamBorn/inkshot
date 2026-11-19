#!/usr/bin/env python3
"""Offline twin of the Studio edit helper (tools/studio_session.lua, E.*): applies one PART of a *_drafts.lua payload to
the local copies in live/ and writes the results to drafts2/<path>.lua plus a unified diff to drafts2/<path>.diff, with
the checksum the Studio draft should get. Same rules as E: whole trimmed-line anchors (unique unless nth), blocks
re-indented from 4 spaces = 1 tab on top of the anchor's tabs (or `base`), sub = unique plain text.
usage: python3 tools/sim_drafts.py tools/medium_drafts.lua 4 [6 7 ...]   (run from audit-hud-ui/)"""
import difflib, os, re, sys

LIVE, OUT = os.environ.get("SIM_BASE", "live"), "drafts2"


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def trim(s: str) -> str:
    return s.strip(" \t\n\r\v\f")


class Parser:
    def __init__(self, text: str):
        self.t, self.i = text, 0

    def ws(self):
        while self.i < len(self.t) and self.t[self.i] in " \t\r\n":
            self.i += 1

    def string(self) -> str:
        t = self.t
        if t[self.i] == '"':
            out, i = [], self.i + 1
            while t[i] != '"':
                if t[i] == "\\":
                    out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\"}.get(t[i + 1], t[i + 1]))
                    i += 2
                else:
                    out.append(t[i])
                    i += 1
            self.i = i + 1
            return "".join(out)
        m = re.match(r"\[(=*)\[", t[self.i:])
        assert m, "string expected at " + t[self.i:self.i + 40]
        close = "]" + m.group(1) + "]"
        start = self.i + m.end()
        end = t.index(close, start)
        self.i = end + len(close)
        body = t[start:end]
        return body[1:] if body.startswith("\n") else body  # Lua drops a first newline in long strings

    def arg(self, env):
        self.ws()
        t = self.t
        if t.startswith("nil", self.i):
            self.i += 3
            return None
        m = re.match(r"-?\d+", t[self.i:])
        if m:
            self.i += m.end()
            return int(m.group(0))
        parts = []
        while True:
            self.ws()
            if t[self.i] == '"' or t[self.i] == "[":
                parts.append(self.string())
            else:
                m = re.match(r"[A-Za-z_]\w*", t[self.i:])
                assert m, "arg expected at " + t[self.i:self.i + 40]
                parts.append(env[m.group(0)])
                self.i += m.end()
            self.ws()
            if t.startswith("..", self.i):
                self.i += 2
                continue
            return "".join(parts)

    def args(self, env):
        assert self.t[self.i] == "("
        self.i += 1
        out = []
        while True:
            self.ws()
            if self.t[self.i] == ")":
                self.i += 1
                return out
            out.append(self.arg(env))
            self.ws()
            if self.t[self.i] == ",":
                self.i += 1


class Doc:
    def __init__(self, path, expect):
        f = os.path.join(LIVE, path + ".lua")
        raw = open(f, "rb").read()
        self.path, self.live = path, checksum(raw)
        assert expect is None or self.live == expect, "%s: live %d, expected %d" % (path, self.live, expect)
        self.lines = raw.decode("utf-8").split("\n")
        self.log = []

    def tabs(self, block, base):
        block = re.sub(r"^\n+", "", block)
        block = re.sub(r"\n+$", "", block)
        out = []
        for line in block.split("\n"):
            if trim(line) == "":
                out.append("")
            else:
                stripped = re.sub(r"^ +", "", line)
                spaces = len(line) - len(stripped)
                out.append("\t" * (base + spaces // 4) + " " * (spaces % 4) + stripped)
        return out

    def find(self, anchor, nth=None, start=0):
        want = trim(anchor)
        hits = [i for i in range(start, len(self.lines)) if trim(self.lines[i]) == want]
        if nth is None:
            assert len(hits) == 1, "%s: anchor %r found %d times" % (self.path, anchor, len(hits))
            return hits[0]
        assert len(hits) >= nth, "%s: anchor %r found %d times, wanted %d" % (self.path, anchor, len(hits), nth)
        return hits[nth - 1]

    def find_from(self, anchor, start):
        want = trim(anchor)
        for i in range(start, len(self.lines)):
            if trim(self.lines[i]) == want:
                return i
        raise AssertionError("%s: anchor %r not found after line %d" % (self.path, anchor, start + 1))

    def indent(self, i):
        line = self.lines[i]
        return len(line) - len(line.lstrip("\t"))

    def splice(self, first, last, new):  # 0-based, inclusive last; first = last + 1 inserts
        self.lines = self.lines[:first] + new + self.lines[last + 1:]

    def insertAfter(self, anchor, block, nth=None, base=None):
        i = self.find(anchor, nth)
        self.splice(i + 1, i, self.tabs(block, self.indent(i) if base is None else base))
        self.log.append("after %d" % (i + 1))

    def insertBefore(self, anchor, block, nth=None, base=None):
        i = self.find(anchor, nth)
        self.splice(i, i - 1, self.tabs(block, self.indent(i) if base is None else base))
        self.log.append("before %d" % (i + 1))

    def replace(self, first, last, block, nth=None, base=None):
        i = self.find(first, nth)
        j = self.find_from(last, i)
        self.splice(i, j, self.tabs(block, self.indent(i) if base is None else base))
        self.log.append("replace %d-%d" % (i + 1, j + 1))

    def replaceLine(self, anchor, block, nth=None, base=None):
        self.replace(anchor, anchor, block, nth, base)

    def sub(self, old, new):
        text = "\n".join(self.lines)
        assert text.count(old) == 1, "%s: text %r found %d times" % (self.path, old, text.count(old))
        self.lines = text.replace(old, new).split("\n")
        self.log.append("sub")

    def save(self):
        out = "\n".join(self.lines).encode("utf-8")
        os.makedirs(OUT, exist_ok=True)
        open(os.path.join(OUT, self.path + ".lua"), "wb").write(out)
        before = open(os.path.join(LIVE, self.path + ".lua"), encoding="utf-8").read().split("\n")
        diff = difflib.unified_diff(before, self.lines, "live/" + self.path, "draft/" + self.path, n=4, lineterm="")
        open(os.path.join(OUT, self.path + ".diff"), "w").write("\n".join(diff) + "\n")
        short = self.path.replace("StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController", "UIController")
        print("DRAFT %s %d -> %d (%d B) [%s]" % (short, self.live, checksum(out), len(out), ", ".join(self.log)))


def run_part(text, part):
    a = text.index("-- PART " + part)
    b = text.find("-------------------------------------------------------------------------------- PART", a + 10)
    body = text[a: b if b > 0 else len(text)]
    env = dict(re.findall(r'local (\w+) = "([^"]+)"', body))
    doc = None
    for m in re.finditer(r"E\.open\(|e:(insertAfter|insertBefore|replaceLine|replace|sub)\(|e:save\(\)", body):
        p = Parser(body)
        p.i = m.end() - 1
        if m.group(0) == "e:save()":
            doc.save()
        elif m.group(0) == "E.open(":
            path, expect = p.args(env)
            doc = Doc(path, expect)
        else:
            getattr(doc, m.group(1))(*p.args(env))


if __name__ == "__main__":
    src = open(sys.argv[1]).read()
    for part in sys.argv[2:]:
        print("-- PART", part)
        run_part(src, part)
