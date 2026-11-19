"""Rough local Luau syntax check (no Luau compiler on this Mac): tokenises a .lua file (strings, long strings, comments,
backtick strings), checks () [] {} pairing and block pairing (function / do / repeat / statement if  vs  end / until).
A statement `if` is the first token on its line or follows a token that cannot end an expression; an `if` after = ( ,
return { [ an operator, and / or / not, or then / else of an if-expression is a Luau if-expression (no `end`).
usage: python3 luau_blocks.py file.lua [...]   -> "OK" or the first problems with line numbers."""
import re, sys

SYMS = ["...", "..=", "//=", "..", "::", "->", "==", "~=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "^=", "//"]
EXPR_PREV = {"=", "(", ",", "return", "{", "[", "and", "or", "not", "..", "+", "-", "*", "/", "%", "^", "#", "==",
             "~=", "<", ">", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "^=", "..=", "//", "//=", "in", ";"}


def tokens(src):
    i, n, line, first_on_line = 0, len(src), 1, True
    out = []
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1; i += 1; first_on_line = True; continue
        if c in " \t\r":
            i += 1; continue
        if src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, i + len(m.group(0)))
                if j < 0:
                    raise SyntaxError("line %d: unclosed long comment" % line)
                line += src.count("\n", i, j); i = j + len(close)
            else:
                j = src.find("\n", i); i = n if j < 0 else j
            continue
        m = re.match(r"\[(=*)\[", src[i:])
        if m:
            close = "]" + m.group(1) + "]"
            j = src.find(close, i + len(m.group(0)))
            if j < 0:
                raise SyntaxError("line %d: unclosed long string" % line)
            out.append(("str", '""', line, first_on_line)); first_on_line = False
            line += src.count("\n", i, j); i = j + len(close); continue
        if c in "\"'`":
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == "\\":
                    if src[j + 1] == "\n":
                        line += 1
                    j += 2; continue
                if src[j] == "\n" and c != "`":
                    raise SyntaxError("line %d: unfinished string" % line)
                if src[j] == "\n":
                    line += 1
                j += 1
            if j >= n:
                raise SyntaxError("line %d: unfinished string" % line)
            out.append(("str", '""', line, first_on_line)); first_on_line = False; i = j + 1; continue
        if c.isdigit() or (c == "." and i + 1 < n and src[i + 1].isdigit()):
            m = re.match(r"0[xX][0-9a-fA-F_]+|0[bB][01_]+|(\d[\d_]*)?(\.[\d_]*)?([eE][+-]?\d+)?", src[i:])
            out.append(("num", m.group(0), line, first_on_line)); first_on_line = False; i += max(1, len(m.group(0))); continue
        if c.isalpha() or c == "_":
            m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", src[i:])
            out.append(("name", m.group(0), line, first_on_line)); first_on_line = False; i += len(m.group(0)); continue
        for s in SYMS:
            if src.startswith(s, i):
                out.append(("sym", s, line, first_on_line)); first_on_line = False; i += len(s); break
        else:
            out.append(("sym", c, line, first_on_line)); first_on_line = False; i += 1
    return out


def check(path):
    src = open(path, encoding="utf-8").read()
    probs = []
    try:
        toks = tokens(src)
    except SyntaxError as e:
        return [str(e)]
    stack = []  # (kind, line): function / do / loop (awaiting do) / repeat / if / ifexpr
    pairs = []
    prev = None
    for kind, v, line, first in toks:
        if kind == "sym" and v in "([{":
            pairs.append((v, line))
        elif kind == "sym" and v in ")]}":
            want = {")": "(", "]": "[", "}": "{"}[v]
            if not pairs or pairs[-1][0] != want:
                probs.append("line %d: '%s' closes %s" % (line, v, pairs[-1] if pairs else "nothing"))
            else:
                pairs.pop()
        elif kind == "name":
            if v == "function":
                stack.append(("function", line))
            elif v in ("for", "while"):
                stack.append(("loop", line))
            elif v == "do":
                while stack and stack[-1][0] == "ifexpr":
                    stack.pop()
                if stack and stack[-1][0] == "loop":
                    stack[-1] = ("do", stack[-1][1])
                else:
                    stack.append(("do", line))
            elif v == "repeat":
                stack.append(("repeat", line))
            elif v == "if":
                pv = prev[1] if prev else None
                expr = False
                if not first and pv is not None:
                    if pv in EXPR_PREV:
                        expr = True
                    elif pv in ("then", "else") and stack and stack[-1][0] == "ifexpr":
                        expr = True
                if first and pv in EXPR_PREV - {";"} and pv is not None:
                    expr = True  # an if-expression continued on the next line after = ( , ...
                if not expr:
                    while stack and stack[-1][0] == "ifexpr":
                        stack.pop()
                stack.append(("ifexpr" if expr else "if", line))
            elif v in ("end", "until"):
                while stack and stack[-1][0] == "ifexpr":
                    stack.pop()
                if not stack:
                    probs.append("line %d: '%s' with no open block" % (line, v))
                else:
                    k, l0 = stack.pop()
                    if (v == "until") != (k == "repeat") or k == "loop":
                        probs.append("line %d: '%s' closes %s from line %d" % (line, v, k, l0))
            elif v in ("local", "return", "break", "continue") and first:
                while stack and stack[-1][0] == "ifexpr":
                    stack.pop()
        prev = (kind, v)
        if len(probs) > 8:
            break
    for k, l0 in stack:
        if k != "ifexpr":
            probs.append("unclosed %s from line %d" % (k, l0))
    for v, l0 in pairs:
        probs.append("unclosed '%s' from line %d" % (v, l0))
    return probs[:12]


if __name__ == "__main__":
    for p in sys.argv[1:]:
        r = check(p)
        print(p, "OK" if not r else "PROBLEMS:\n  " + "\n  ".join(r))
