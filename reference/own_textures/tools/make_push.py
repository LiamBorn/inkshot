# Build the execute_luau scripts for the own-textures switch (round 8, audit shared#41) from the local before/after
# copies: push.lua (before -> after, checksum-gated, loadstring check), rollback.lua (after -> before, and the spec
# removed), switch_on.lua / switch_off.lua (the one-line OWN_TEXTURES flip, gated on its two checksums).
#   python3 -I make_push.py <own_textures dir>
import json
import os
import sys

D = sys.argv[1]
before = open(os.path.join(D, "before/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua"), encoding="utf-8", newline="").read()
after = open(os.path.join(D, "after/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua"), encoding="utf-8", newline="").read()
spec = open(os.path.join(D, "specs/OwnTextures.spec.lua"), encoding="utf-8", newline="").read()


def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    return h


def hunks(a, b):
    """Minimal (old, new) hunks: split on the common prefix / suffix of each differing region by lines."""
    al = a.split("\n")
    bl = b.split("\n")
    import difflib
    sm = difflib.SequenceMatcher(a=al, b=bl, autojunk=False)
    out = []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            continue
        # anchor each hunk on the unchanged lines before it (as many as it takes to match once in the source), so
        # pure inserts have an old text too
        k1 = max(i1 - 1, 0)
        while True:
            old = "\n".join(al[k1:i2]) + "\n"
            if a.count(old) == 1 or k1 == 0:
                break
            k1 -= 1
        new = "\n".join(al[k1:i1] + bl[j1:j2]) + "\n"
        out.append((old, new))
    return out


def lua_long(s):
    n = 1
    while ("]" + "=" * n + "]") in s or ("[" + "=" * n + "[") in s:
        n += 1
    eq = "=" * n
    # a long string drops a leading newline: start with one so the text keeps its own
    return "[" + eq + "[\n" + s + "]" + eq + "]"


CFG_PATH = "game:GetService(\"ReplicatedStorage\").Shared.Config.ShotVfxConfig"
SUM = """local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function once(s: string, old: string, new: string): string
	local i, j = string.find(s, old, 1, true)
	assert(i ~= nil and j ~= nil, "anchor missing: " .. string.sub(old, 1, 60))
	assert(string.find(s, old, j + 1, true) == nil, "anchor matches twice: " .. string.sub(old, 1, 60))
	return string.sub(s, 1, i - 1) .. new .. string.sub(s, j + 1)
end
"""


def apply_script(name, src_sum, dst_sum, pairs, note, extra="", pre=""):
    lines = ["--!strict", "-- " + note, SUM]
    lines.append("local SES = game:GetService(\"ScriptEditorService\")")
    lines.append("local target = " + CFG_PATH)
    lines.append("local FROM, TO = %d, %d" % (src_sum, dst_sum))
    lines.append("local live = target.Source")
    lines.append("local h = sum(live)")
    if pre:
        lines.append(pre)
    lines.append("if h == TO then\n\treturn \"" + name + ": already done (\" .. h .. \")\"\nend")
    lines.append("assert(h == FROM, \"" + name + ": ShotVfxConfig is \" .. h .. \", expected \" .. FROM .. \" (someone changed it: re-read first)\")")
    lines.append("local out = live")
    for old, new in pairs:
        lines.append("out = once(out, " + lua_long(old) + ", " + lua_long(new) + ")")
    lines.append("assert(sum(out) == TO, \"" + name + ": result \" .. sum(out) .. \" ~= \" .. TO)")
    lines.append("local fn, err = loadstring(out)")
    lines.append("assert(fn ~= nil, \"" + name + ": does not compile: \" .. tostring(err))")
    lines.append("SES:UpdateSourceAsync(target, function()\n\treturn out\nend)")
    lines.append("assert(sum(target.Source) == TO, \"" + name + ": write did not land\")")
    lines.append(extra)
    lines.append("return \"" + name + ": ShotVfxConfig \" .. FROM .. \" -> \" .. sum(target.Source) .. \" (\" .. #target.Source .. \" B)\"")
    return "\n".join(lines) + "\n"


b_sum, a_sum = checksum(before), checksum(after)
pairs = hunks(before, after)
# check offline that the hunks rebuild the after copy and reverse it
def apply(text, ps):
    for old, new in ps:
        assert text.count(old) == 1, ("anchor count", text.count(old), old[:60])
        text = text.replace(old, new)
    return text
assert apply(before, pairs) == after
rev = [(n, o) for o, n in reversed(pairs)]
assert apply(after, rev) == before

open(os.path.join(D, "push.lua"), "w").write(apply_script(
    "push", b_sum, a_sum, pairs,
    "own-textures push (round 8, audit shared#41): ShotVfxConfig gets the OWN_TEXTURES switch (false = today's look). Edit, under .studio_lock."))

on = after.replace("local OWN_TEXTURES = false\n", "local OWN_TEXTURES = true\n")
assert on != after and on.count("local OWN_TEXTURES = true\n") == 1
on_sum = checksum(on)
flip = [("local OWN_TEXTURES = false\n", "local OWN_TEXTURES = true\n")]
spec_sum = checksum(spec)
rollback_extra = """local tests = game:GetService("ServerStorage"):FindFirstChild("Tests")
local folder = tests and tests:FindFirstChild("Audit") and tests.Audit:FindFirstChild("Gameplay")
local specScript = folder and folder:FindFirstChild("OwnTextures.spec")
if specScript ~= nil then
	-- the spec pins the switch: it goes with it (as the audit sessions' rollbacks remove theirs)
	assert(sum((specScript :: any).Source) == %d, "OwnTextures.spec changed since the push: look before removing it")
	specScript:Destroy()
end""" % spec_sum
open(os.path.join(D, "rollback.lua"), "w").write(apply_script(
    "rollback", a_sum, b_sum, rev,
    "own-textures rollback (round 8): ShotVfxConfig back to before the switch (all or none, gated on the after checksum) and the OwnTextures.spec removed. Edit, under .studio_lock.",
    rollback_extra,
    pre=("-- switched ON? flip it back in memory first, then restore\nif h == %d then\n\tlive = once(live, \"local OWN_TEXTURES = true\\n\", \"local OWN_TEXTURES = false\\n\")\n\th = sum(live)\nend" % on_sum)))

open(os.path.join(D, "switch_on.lua"), "w").write(apply_script(
    "switch_on", a_sum, on_sum, flip,
    "own-textures: switch ON = the game's own swirl / speck / teardrop images (ShotVfxConfig OWN_TEXTURES = true). Edit, under .studio_lock."))
open(os.path.join(D, "switch_off.lua"), "w").write(apply_script(
    "switch_off", on_sum, a_sum, [(n, o) for o, n in flip],
    "own-textures: switch OFF = back to the other creators' images (OWN_TEXTURES = false). Edit, under .studio_lock."))
json.dump({"before": [b_sum, len(before.encode())], "after": [a_sum, len(after.encode())], "on": [on_sum, len(on.encode())],
           "spec": [spec_sum, len(spec.encode())], "hunks": len(pairs)},
          open(os.path.join(D, "checksums.json"), "w"), indent=1)
print(json.dumps(json.load(open(os.path.join(D, "checksums.json")))))
