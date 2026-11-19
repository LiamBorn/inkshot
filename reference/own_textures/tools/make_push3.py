# Round 8 follow-up: build the execute_luau scripts for the five-image switch.
#   push3.lua      final (141511969, three images) -> final3 (five images) + the spec v2 (whole file, my own script)
#   rollback.lua   final3 / final / step 1 (or step 1 ON) -> before (4040209759); attribute cleared; spec removed
#   switch_on.lua / switch_off.lua: the attribute true / false, gated on final3
#   python3 -I make_push3.py <own_textures dir>
import difflib
import json
import os
import sys

D = sys.argv[1]


def read(rel):
    return open(os.path.join(D, rel), encoding="utf-8", newline="").read()


before = read("before/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
step1 = read("step1_constant/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
final = read("final2_three/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
final3 = read("final3_five_bubbles/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
final4 = read("after/ReplicatedStorage.Shared.Config.ShotVfxConfig.lua")
spec1 = read("final2_three/ServerStorage.Tests.Audit.Gameplay.OwnTextures.spec.lua")
spec2 = read("after/ServerStorage.Tests.Audit.Gameplay.OwnTextures.spec.lua")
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


def pairs_table(name, pairs):
    rows = ["\t{ " + lua_long(o) + ", " + lua_long(n) + " }," for o, n in pairs]
    return "local " + name + " = {\n" + "\n".join(rows) + "\n}\n"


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
local function specScript(): Instance?
	local tests = game:GetService("ServerStorage"):FindFirstChild("Tests")
	local audit = tests and tests:FindFirstChild("Audit")
	local folder = audit and audit:FindFirstChild("Gameplay")
	return folder and folder:FindFirstChild("OwnTextures.spec")
end
"""

B, S1, S1ON, F, F3, F4 = checksum(before), checksum(step1), checksum(step1_on), checksum(final), checksum(final3), checksum(final4)
SP1, SP2 = checksum(spec1), checksum(spec2)
p_push = hunks(final, final3)
assert apply(final, p_push) == final3
p_f3 = hunks(final3, before)
assert apply(final3, p_f3) == before
p_f4 = hunks(final4, before)
assert apply(final4, p_f4) == before
p_f = hunks(final, before)
assert apply(final, p_f) == before
p_s1 = hunks(step1, before)
assert apply(step1, p_s1) == before

rb = HEAD % "own-textures rollback (round 8 + follow-up): ShotVfxConfig back to before the switch (all or none), its \"OwnTextures\" attribute cleared, Audit/Gameplay OwnTextures.spec removed. Edit, under .studio_lock."
rb += 'if h == %d then\n\treturn "rollback: already done (" .. h .. ")"\nend\n' % B
rb += pairs_table("FROM_FINAL4", p_f4) + pairs_table("FROM_FINAL3", p_f3) + pairs_table("FROM_FINAL", p_f) + pairs_table("FROM_STEP1", p_s1)
rb += "local chosen\n"
rb += "if h == %d then\n\tchosen = FROM_FINAL4\n" % F4
rb += "elseif h == %d then\n\tchosen = FROM_FINAL3\n" % F3
rb += "elseif h == %d then\n\tchosen = FROM_FINAL\n" % F
rb += "elseif h == %d or h == %d then\n" % (S1, S1ON)
rb += '\tif h == %d then\n\t\tlive = once(live, "local OWN_TEXTURES = true\\n", "local OWN_TEXTURES = false\\n")\n\tend\n' % S1ON
rb += "\tchosen = FROM_STEP1\n"
rb += 'else\n\terror("rollback: ShotVfxConfig is " .. h .. ", none of %d / %d / %d / %d / %d (re-read first)")\nend\n' % (F4, F3, F, S1, S1ON)
rb += "local out = live\nfor _, pair in chosen do\n\tout = once(out, pair[1], pair[2])\nend\n"
rb += 'assert(sum(out) == %d, "rollback: result " .. sum(out))\n' % B
rb += 'local fn, err = loadstring(out)\nassert(fn ~= nil, "rollback: does not compile: " .. tostring(err))\n'
rb += "SES:UpdateSourceAsync(target, function()\n\treturn out\nend)\n"
rb += 'assert(sum(target.Source) == %d, "rollback: write did not land")\n' % B
rb += 'target:SetAttribute("OwnTextures", nil)\n'
rb += """local spec = specScript()
if spec ~= nil then
	-- the spec pins the switch: it goes with it (as the audit sessions' rollbacks remove theirs)
	local sh = sum((spec :: any).Source)
	assert(sh == %d or sh == %d or sh == %d, "OwnTextures.spec changed since the push: look before removing it")
	spec:Destroy()
end
return "rollback: ShotVfxConfig -> " .. sum(target.Source) .. " (" .. #target.Source .. " B), attribute cleared, spec removed"
""" % (SP2, SP1, 2338088044)
open(os.path.join(D, "rollback.lua"), "w").write(rb)


def switch(name, value, note):
    s = HEAD % note
    s += 'assert(h == %d, "%s: ShotVfxConfig is " .. h .. ", expected %d (the five-image switch; re-read first)")\n' % (F4, name, F4)
    s += 'target:SetAttribute("OwnTextures", %s)\n' % value
    s += 'return "%s: ShotVfxConfig attribute OwnTextures = " .. tostring(target:GetAttribute("OwnTextures")) .. " (applies from the next client start / Play)"\n' % name
    return s


open(os.path.join(D, "switch_on.lua"), "w").write(switch("switch_on", "true", "own-textures: switch ON = the game's own splat / swirl / speck / teardrop / spark images (ShotVfxConfig attribute OwnTextures = true; no code change). Edit."))
open(os.path.join(D, "switch_off.lua"), "w").write(switch("switch_off", "false", "own-textures: switch OFF = the other creators' images, today's look (attribute false: kept, so it stays visible in Properties). Edit."))
sums = {"before": [B, len(before.encode())], "step1_constant": [S1, len(step1.encode())], "step1_on": [S1ON, len(step1_on.encode())],
        "final_three": [F, len(final.encode())], "final3_five_bubbles": [F3, len(final3.encode())],
        "final4_five": [F4, len(final4.encode())],
        "spec_v1": [SP1, len(spec1.encode())], "spec_v2": [SP2, len(spec2.encode())]}
json.dump(sums, open(os.path.join(D, "checksums.json"), "w"), indent=1)
print(json.dumps(sums))
