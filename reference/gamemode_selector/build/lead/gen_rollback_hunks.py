"""Writes rollback_hunks.lua: puts back the lead's hunks in existing scripts (reverse exact-string edits), gated on the
after-checksums, all or none. Run in Edit (execute_luau). DRY = true only checks."""
import re, sys
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 4294967296
    return h
def lstr(s):
    lvl = 1
    while ("]" + "=" * lvl + "]") in s: lvl += 1
    eq = "=" * lvl
    pre = '"\\n" .. ' if s.startswith("\n") else ""
    return pre + "[" + eq + "[" + s + "]" + eq + "]"
def pairs_of(before, after):
    return before, after
scripts = [
    ("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController", "before/LobbyController.lua", "after/LobbyController.lua"),
    ("StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController", "before/GamemodesController.lua", "after/GamemodesController.lua"),
    ("StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController", "before/MatchmakingController.lua", "after/MatchmakingController.lua"),
    ("StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyFlow", "before/LobbyFlow.lua", "after/LobbyFlow.lua"),
]
# hunks: (old, new) as applied; reverse = (new -> old)
md = open('../binder/HUNKS_FOR_LEAD.md').read()
blocks = re.findall(r"```lua\n(.*?)```", md, re.S)
bh = [(blocks[i], blocks[i + 1]) for i in range(0, len(blocks), 2)]
disp = open('dispatcher_hunk.txt').read()
d_old = disp.split("OLD:\n", 1)[1].split("\nNEW:\n", 1)[0]
d_new = disp.split("\nNEW:\n", 1)[1]
lf_b = open('before/LobbyFlow.lua').read(); lf_a = open('after/LobbyFlow.lua').read()
lf1_old = "LobbyFlow.PullLobbyIntoRoundEnd = false\n"
lf1_new = lf_a[lf_a.index(lf1_old):lf_a.index("LobbyFlow.PartyOverGamemodes = true\n") + len("LobbyFlow.PartyOverGamemodes = true\n")]
lf2_old = "\t\tif top(state) == screen then\n\t\t\treturn false\n\t\tend\n\t\tbackToLobby(state)\n\t\ttable.insert(state.Stack, screen :: string)\n\t\treturn true\n"
i = lf_a.index("\t\tif top(state) == screen then\n"); j = lf_a.index("\t\treturn true\n", lf_a.index("\t\tbackToLobby(state)\n\t\ttable.insert(state.Stack, screen :: string)\n", i)) + len("\t\treturn true\n")
lf2_new = lf_a[i:j]
hunks = {
    0: [bh[0], bh[1]],
    1: [(d_old, d_new), bh[2], bh[3]],
    2: [bh[4], bh[5]],
    3: [(lf1_old, lf1_new), (lf2_old, lf2_new)],
}
out = ["-- rollback_hunks.lua (Gamemode Selector build, lead): puts back the lead's hunks in existing scripts.",
       "-- Gated on each script's after-checksum; all or none. Run BEFORE audit-lobby-ui's rollback.lua (it gates on the",
       "-- before-checksums of LobbyController / GamemodesController / MatchmakingController). DRY = true only checks.",
       "local DRY = true",
       "local SES = game:GetService(\"ScriptEditorService\")",
       "local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end",
       "local function at(path) local o: Instance = game for part in string.gmatch(path, \"[^%.]+\") do o = o:FindFirstChild(part) :: Instance assert(o ~= nil, \"missing \" .. path) end return o :: any end",
       "local entries = {"]
for k, (path, bf, af) in enumerate(scripts):
    b = open(bf, 'rb').read(); a = open(af, 'rb').read()
    # simulate the reverse edits locally to prove them
    s = a.decode('utf-8')
    for old, new in reversed(hunks[k]):
        assert s.count(new) == 1, (path, "reverse anchor not unique")
        s = s.replace(new, old)
    assert s.encode('utf-8') == b, (path, "reverse does not give before")
    out.append("\t{ path = %s, after = %d, before = %d, edits = {" % (lstr(path), cs(a), cs(b)))
    for old, new in reversed(hunks[k]):
        out.append("\t\t{ from = %s, to = %s }," % (lstr(new), lstr(old)))
    out.append("\t} },")
out += ["}",
        "local plan = {}",
        "for _, e in ipairs(entries) do",
        "\tlocal inst = at(e.path)",
        "\tlocal src = inst.Source",
        "\tassert(cs(src) == e.after, e.path .. \" is not at its after-checksum \" .. e.after .. \" (live \" .. cs(src) .. \"): refusing all\")",
        "\tfor _, ed in ipairs(e.edits) do",
        "\t\tlocal i, j = string.find(src, ed.from, 1, true)",
        "\t\tassert(i ~= nil and string.find(src, ed.from, j + 1, true) == nil, e.path .. \": a reverse anchor is missing or not unique\")",
        "\t\tsrc = string.sub(src, 1, i - 1) .. ed.to .. string.sub(src, j + 1)",
        "\tend",
        "\tassert(cs(src) == e.before, e.path .. \": the reverted source is not the before-checksum\")",
        "\ttable.insert(plan, { inst = inst, src = src, path = e.path, before = e.before })",
        "end",
        "if DRY then return \"DRY ok: \" .. #plan .. \" scripts would go back\" end",
        "for _, p in ipairs(plan) do",
        "\tlocal src = p.src",
        "\tSES:UpdateSourceAsync(p.inst, function() return src end)",
        "\tassert(cs(p.inst.Source) == p.before, p.path .. \" did not land\")",
        "end",
        "return \"rolled back \" .. #plan .. \" scripts\"",
        ""]
open('rollback_hunks.lua', 'w').write("\n".join(out))
open('dry/rollback_hunks.lua', 'w').write("\n".join(out))
real = "\n".join(out).replace("local DRY = true", "local DRY = false", 1)
open('rollback_hunks.lua', 'w').write(real)
for p in ['rollback_hunks.lua', 'dry/rollback_hunks.lua']:
    bb = open(p, 'rb').read(); print(p, len(bb), cs(bb))
