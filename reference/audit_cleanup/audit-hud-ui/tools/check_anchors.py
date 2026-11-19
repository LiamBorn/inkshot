#!/usr/bin/env python3
"""Checks the anchors of an editlib payload (tools/*_drafts.lua) against local copies in live/.
Walks `E.open(<path expr>, <sum>)` then e:insertAfter/insertBefore/replaceLine/replace/sub calls; the first string
argument(s) are anchors (whole trimmed lines; sub = plain text). Reports count / order problems and checksum drift."""
import re, sys, os
PREFIX = "StarterPlayer.StarterPlayerScripts.Client."
def lua_str(s, i):
    # s[i] == '"': returns (value, next index)
    out = []; i += 1
    while s[i] != '"':
        if s[i] == '\\':
            nxt = s[i+1]
            out.append({'n': '\n', 't': '\t', '"': '"', '\\': '\\'}.get(nxt, nxt)); i += 2
        else:
            out.append(s[i]); i += 1
    return ''.join(out), i + 1
def checksum(b):
    h = 0
    for c in b: h = (h * 31 + c) % 4294967296
    return h
text = open(sys.argv[1]).read()
part = sys.argv[2] if len(sys.argv) > 2 else None
if part:
    a = text.index('-- PART ' + part); b = text.find('-------------------------------------------------------------------------------- PART', a + 10)
    text = text[a: b if b > 0 else len(text)]
vars_ = dict(re.findall(r'local (\w+) = "([^"]+)"', text))
cur = None; lines = None; src = None
for m in re.finditer(r'E\.open\(([^,]+),\s*(\d+)\)|e:(insertAfter|insertBefore|replaceLine|replace|sub)\(', text):
    if m.group(1):
        expr = m.group(1).strip(); path = ''
        for piece in expr.split('..'):
            piece = piece.strip()
            path += piece[1:-1] if piece.startswith('"') else vars_.get(piece, '?' + piece)
        f = os.path.join('live', path + '.lua')
        if not os.path.exists(f):
            print('NO LOCAL COPY', path); cur = None; continue
        raw = open(f, 'rb').read(); src = raw.decode(); lines = [l.strip() for l in src.split('\n')]
        want = int(m.group(2)); got = checksum(raw)
        print(('OPEN ' if got == want else 'OPEN (CHECKSUM DRIFT %d vs %d) ' % (got, want)) + path.replace(PREFIX, ''))
        cur = path; continue
    if cur is None: continue
    op = m.group(3); i = m.end()
    while text[i] in ' \n\t': i += 1
    if text[i] != '"':
        print('  ?', op, 'non-literal anchor'); continue
    first, i = lua_str(text, i)
    if op == 'sub':
        n = src.count(first); print(('  ok ' if n == 1 else '  BAD(%d) ' % n) + 'sub ' + first[:70]); continue
    hits = [k for k, l in enumerate(lines) if l == first.strip()]
    nth = None
    if op == 'replace':
        while text[i] in ' ,\n\t': i += 1
        last, i = lua_str(text, i)
        after = [k for k, l in enumerate(lines) if l == last.strip() and hits and k >= hits[0]]
        # nth argument (4th) for replace
        tail = text[i:i+400]
        mm = re.match(r'\s*,\s*\[(=*)\[.*?\]\1\]\s*,\s*(\d+)', tail, re.S)
        nth = int(mm.group(2)) if mm else None
        okfirst = len(hits) == 1 or (nth is not None and len(hits) >= nth)
        print(('  ok ' if okfirst and after else '  BAD ') + f'replace [{len(hits)}x first{"" if nth is None else ", nth " + str(nth)}; end at +{(after[0]-hits[0]) if after and hits else "?"}] ' + first[:60] + ' .. ' + last[:30])
        continue
    tail = text[i:i+600]
    mm = re.match(r'\s*,\s*(?:\[(=*)\[.*?\]\1\]|"(?:[^"\\]|\\.)*")\s*,\s*(\d+)', tail, re.S)
    nth = int(mm.group(2)) if mm else None
    okk = len(hits) == 1 or (nth is not None and len(hits) >= nth)
    print(('  ok ' if okk else '  BAD(%d) ' % len(hits)) + op + ' ' + first[:80])
