# Build the execute_luau scripts for the own-textures switch, final shape (round 8, audit shared#41): the switch is
# ShotVfxConfig's ATTRIBUTE "OwnTextures" (audit-gameplay's pattern; unset = off), read once at require.
#   push2.lua      step 1 (constant switch, 4160305808, live 02:58Z) -> final (attribute switch), checksum-gated
#   rollback.lua   final (or step 1, or step 1 switched ON) -> before (4040209759), the attribute cleared, the spec removed
#   switch_on.lua  attribute OwnTextures = true  (only on the final source)
#   switch_off.lua attribute OwnTextures cleared (= false; only on the final source)
#   python3 -I make_push2.py <own_textures dir>
import difflib
import json
import os
import sys

D = sys.argv[1]


def read(rel):
    return open(os.path.join(D, rel), encoding="utf-8", newline="").read()


before = read("before/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
step1 = read("step1_constant/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
final = read("after/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
spec = read("after/ServerStorage.Tests.Audit.Gameplay.OwnTextures.spec.lua")
step1_on = step1.replace("local OWN_TEXTURES = false\n", "local OWN_TEXTURES = true\n")


def checksum(text):
    h = 0
    for b in text.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    return h


def hunks(a, b):
    al, bl = a.split("\n"), b.split("\n")
    out = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(a=al, b=bl, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        k1 = max(i1 - 1, 0)
        while True:
            old = "\n".join(al[k1:i2]) + "\n"
            if a.count(old) == 1 or k1 == 0:
                break
            k1 -= 1
        out.append((old, "\n".join(al[k1:i1] + bl[j1:j2]) + "\n"))
    return out


def apply(text, pairs):
    for old, new in pairs:
        assert text.count(old) == 1, ("anchor count", text.count(old), old[:60])
        text = text.replace(old, new)
    return text


def lua_long(s):
    n = 1
    while ("]" + "=" * n + "]") in s:
        n += 1
    return "[" + "=" * n + "[\n" + s + "]" + "=" * n + "]"


HEAD = """--!strict
-- %s
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) %% 4294967296
	end
	return h
end
local function once(s: string, old: string, new: string): string
	local i, j = string.find(s, old, 1, true)
	assert(i ~= nil and j ~= nil, "anchor missing: " .. string.sub(old, 1, 60))
	assert(string.find(s, old, j + 1, true) == nil, "anchor matches twice: " .. string.sub(old, 1, 60))
	return string.sub(s, 1, i - 1) .. new .. string.sub(s, j + 1)
end
local SES = game:GetService("ScriptEditorService")
local target = game:GetService("ReplicatedStorage").Shared.Config.ShotVfxConfig
local live = target.Source
local h = sum(live)
"""


def edit_block(name, pairs, to_sum):
    lines = ["local out = live"]
    for old, new in pairs:
        lines.append("out = once(out, " + lua_long(old) + ", " + lua_long(new) + ")")
    lines.append('assert(sum(out) == %d, "%s: result " .. sum(out) .. " ~= %d")' % (to_sum, name, to_sum))
    lines.append("local fn, err = loadstring(out)")
    lines.append('assert(fn ~= nil, "%s: does not compile: " .. tostring(err))' % name)
    lines.append("SES:UpdateSourceAsync(target, function()\n\treturn out\nend)")
    lines.append('assert(sum(target.Source) == %d, "%s: write did not land")' % (to_sum, name))
    return "\n".join(lines) + "\n"


B, S1, S1ON, F, SP = checksum(before), checksum(step1), checksum(step1_on), checksum(final), checksum(spec)
p_push = hunks(step1, final)
assert apply(step1, p_push) == final
p_back = hunks(final, before)
assert apply(final, p_back) == before
p_back1 = hunks(step1, before)
assert apply(step1, p_back1) == before

# push2: step 1 -> final
push2 = HEAD % "own-textures push 2 (round 8, audit shared#41): the switch becomes ShotVfxConfig's attribute \"OwnTextures\" (audit-gameplay's pattern; unset = off = today). Edit, under .studio_lock."
push2 += 'if h == %d then\n\treturn "push2: already done (" .. h .. ")"\nend\n' % F
push2 += 'assert(h == %d, "push2: ShotVfxConfig is " .. h .. ", expected %d (re-read first)")\n' % (S1, S1)
push2 += edit_block("push2", p_push, F)
push2 += 'return "push2: ShotVfxConfig %d -> " .. sum(target.Source) .. " (" .. #target.Source .. " B), attribute OwnTextures = " .. tostring(target:GetAttribute("OwnTextures"))\n' % S1
open(os.path.join(D, "push2.lua"), "w").write(push2)

# rollback: final / step 1 / step 1 switched ON -> before; attribute cleared; spec removed
def pairs_table(name, pairs):
    rows = []
    for old, new in pairs:
        rows.append("\t{ " + lua_long(old) + ", " + lua_long(new) + " },")
    return "local " + name + " = {\n" + "\n".join(rows) + "\n}\n"


rb = HEAD % "own-textures rollback (round 8, audit shared#41): ShotVfxConfig back to before the switch (all or none), its \"OwnTextures\" attribute cleared, Audit/Gameplay OwnTextures.spec removed. Edit, under .studio_lock."
rb += 'if h == %d then\n\treturn "rollback: already done (" .. h .. ")"\nend\n' % B
rb += pairs_table("FROM_FINAL", p_back)
rb += pairs_table("FROM_STEP1", p_back1)
rb += "local chosen\n"
rb += "if h == %d then\n\tchosen = FROM_FINAL\n" % F
rb += "elseif h == %d or h == %d then\n" % (S1, S1ON)
rb += '\tif h == %d then\n\t\tlive = once(live, "local OWN_TEXTURES = true\\n", "local OWN_TEXTURES = false\\n")\n\tend\n' % S1ON
rb += "\tchosen = FROM_STEP1\n"
rb += 'else\n\terror("rollback: ShotVfxConfig is " .. h .. ", none of %d / %d / %d (re-read first)")\nend\n' % (F, S1, S1ON)
rb += "local out = live\nfor _, pair in chosen do\n\tout = once(out, pair[1], pair[2])\nend\n"
rb += 'assert(sum(out) == %d, "rollback: result " .. sum(out) .. " ~= %d")\n' % (B, B)
rb += 'local fn, err = loadstring(out)\nassert(fn ~= nil, "rollback: does not compile: " .. tostring(err))\n'
rb += "SES:UpdateSourceAsync(target, function()\n\treturn out\nend)\n"
rb += 'assert(sum(target.Source) == %d, "rollback: write did not land")\n' % B
rb += 'target:SetAttribute("OwnTextures", nil)\n'
rb += """local tests = game:GetService("ServerStorage"):FindFirstChild("Tests")
local audit = tests and tests:FindFirstChild("Audit")
local folder = audit and audit:FindFirstChild("Gameplay")
local specScript = folder and folder:FindFirstChild("OwnTextures.spec")
if specScript ~= nil then
	-- the spec pins the switch: it goes with it (as the audit sessions' rollbacks remove theirs)
	assert(sum((specScript :: any).Source) == %d, "OwnTextures.spec changed since the push: look before removing it")
	specScript:Destroy()
end
return "rollback: ShotVfxConfig -> " .. sum(target.Source) .. " (" .. #target.Source .. " B), attribute cleared, spec removed"
""" % SP
open(os.path.join(D, "rollback.lua"), "w").write(rb)


def switch(name, value, note):
    s = HEAD % note
    s += 'assert(h == %d, "%s: ShotVfxConfig is " .. h .. ", expected %d (the attribute switch; re-read first)")\n' % (F, name, F)
    s += 'target:SetAttribute("OwnTextures", %s)\n' % value
    s += 'return "%s: ShotVfxConfig attribute OwnTextures = " .. tostring(target:GetAttribute("OwnTextures")) .. " (applies from the next client start / Play)"\n' % name
    return s


open(os.path.join(D, "switch_on.lua"), "w").write(switch("switch_on", "true", "own-textures: switch ON = the game's own swirl / speck / teardrop images (ShotVfxConfig attribute OwnTextures = true; no code change). Edit."))
open(os.path.join(D, "switch_off.lua"), "w").write(switch("switch_off", "false", "own-textures: switch OFF = the other creators' images, today's look (attribute false: kept, so it stays visible in Properties). Edit."))
sums = {"before": [B, len(before.encode())], "step1_constant": [S1, len(step1.encode())], "step1_on": [S1ON, len(step1_on.encode())],
        "final": [F, len(final.encode())], "spec": [SP, len(spec.encode())]}
json.dump(sums, open(os.path.join(D, "checksums.json"), "w"), indent=1)
print(json.dumps(sums))
