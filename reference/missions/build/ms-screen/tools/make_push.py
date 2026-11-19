"""Builds one execute_luau payload that turns the live script (before file, checked by sum) into the after file with
exact-string edits, checks the result's sum, compiles it, writes it (ScriptEditorService) and reads it back.
Usage: make_push.py <before> <after> <luau path expr> <out.lua>"""
import difflib, sys, re

def sm(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h

before_p, after_p, path_expr, out_p = sys.argv[1:5]
before = open(before_p, 'rb').read()
after = open(after_p, 'rb').read()
bl = before.splitlines(keepends=True)
al = after.splitlines(keepends=True)
groups = list(difflib.SequenceMatcher(None, bl, al, autojunk=False).get_grouped_opcodes(2))
edits = []
for g in groups:
    i1, i2 = g[0][1], g[-1][2]
    j1, j2 = g[0][3], g[-1][4]
    edits.append([i1, i2, j1, j2])

def widen(e, k):
    i1, i2, j1, j2 = e
    return [max(0, i1 - k), min(len(bl), i2 + k), max(0, j1 - k), min(len(al), j2 + k)]

# simulate the Luau application (first plain find, unique in the evolving source)
pairs = []
for e in edits:
    k = 0
    while True:
        i1, i2, j1, j2 = widen(e, k)
        old = b''.join(bl[i1:i2]); new = b''.join(al[j1:j2])
        pairs.append((old, new))
        cur = before
        ok = True
        for o, n in pairs:
            c = cur.count(o)
            if c != 1:
                ok = False
                break
            cur = cur.replace(o, n, 1)
        if ok:
            break
        pairs.pop()
        k += 1
        if k > 40:
            raise SystemExit('cannot make edit unique')
cur = before
for o, n in pairs:
    assert cur.count(o) == 1
    cur = cur.replace(o, n, 1)
assert cur == after, 'edits do not reproduce the after file'

def lstr(b: bytes) -> str:
    s = b.decode('utf-8')
    lvl = 2
    while (']' + '=' * lvl + ']') in s:
        lvl += 1
    return '[' + '=' * lvl + '[\n' + s + ']' + '=' * lvl + ']'

lines = []
lines.append('local SES = game:GetService("ScriptEditorService")')
lines.append('local target = ' + path_expr)
lines.append('local function sum(s: string): number local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end')
lines.append('local src = target.Source')
lines.append('if #src ~= %d or sum(src) ~= %d then return "MOVED, not written: live " .. #src .. " / " .. sum(src) end' % (len(before), sm(before)))
lines.append('local edits = {')
for o, n in pairs:
    lines.append('{ ' + lstr(o) + ',\n' + lstr(n) + ' },')
lines.append('}')
lines.append('for i, e in edits do')
lines.append('\tlocal a, b = string.find(src, e[1], 1, true)')
lines.append('\tif a == nil then return "edit " .. i .. " not found, not written" end')
lines.append('\tif string.find(src, e[1], b + 1, true) ~= nil then return "edit " .. i .. " not unique, not written" end')
lines.append('\tsrc = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)')
lines.append('end')
lines.append('if #src ~= %d or sum(src) ~= %d then return "result " .. #src .. " / " .. sum(src) .. " is not the local file, not written" end' % (len(after), sm(after)))
lines.append('local fn, err = loadstring(src)')
lines.append('if fn == nil then return "compile error, not written: " .. tostring(err) end')
lines.append('SES:UpdateSourceAsync(target, function() return src end)')
lines.append('local back = target.Source')
lines.append('return "written; read back " .. #back .. " / " .. sum(back) .. " (want %d / %d), %d edits"' % (len(after), sm(after), len(pairs)))
code = '\n'.join(lines) + '\n'
open(out_p, 'w', encoding='utf-8').write(code)
print(out_p, 'edits', len(pairs), 'payload bytes', len(code.encode('utf-8')), 'before', len(before), sm(before), 'after', len(after), sm(after))
