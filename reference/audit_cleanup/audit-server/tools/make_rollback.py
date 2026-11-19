#!/usr/bin/env python3
"""Builds audit-server's rollback: every script this session edited goes back to its exact before text, all or none.

Each script's forward hunks (the live data Highs, batches A-E from make_batch.py's BATCHES, batch F from
<scratchpad>/batch_F_specfix.lua) are reversed (new -> old, last hunk first) and checked here: applied to after/<path>.lua
they must give the original text (pull/, tests/ or pulled_2112/) byte for byte, every reverse hunk matching once.

Writes ../rollback/rollback_<n>.lua (n = 1..N, run in order, one execute_luau each) and ../rollback/rollback_run.lua:
  rollback_1.lua installs the edit helper (ServerStorage.DevTools.AuditServerEditLib, non-Archivable) and every part
  stores its reverse jobs as text in a non-Archivable StringValue under ServerStorage.DevTools.AuditServerRollback
  (nothing is changed yet); rollback_run.lua loads all parts, checks every live checksum is the after-checksum (and that
  ReplicatedStorage.Shared.Config.SecurityConfig exists again, 1549596653, when batch D's readers go back to it),
  dry-runs every job and only then applies them all.
Kept (no deletions): the server SecurityConfig module and ServerStorage.Tests.Audit.Server (12 specs): the run lists them.
"""
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
OUTDIR = os.path.join(ROOT, "rollback")
TAB = "⇥"
PART_LIMIT = 30000

# make_batch.py's BATCHES (its top part only: no files are written)
src = open(os.path.join(HERE, "make_batch.py"), encoding="utf-8").read()
ns: dict = {"__file__": os.path.join(HERE, "make_batch.py")}
exec(src[: src.index("\ndef checksum")], ns)
BATCHES, HUNKS = ns["BATCHES"], ns["HUNKS"]


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def long_strings(text):
    out, pos = [], 0
    opener = re.compile(r"\[(=*)\[")
    while True:
        m = opener.search(text, pos)
        if not m:
            return out
        close = "]" + m.group(1) + "]"
        end = text.find(close, m.end())
        body = text[m.end():end]
        if body.startswith("\n"):
            body = body[1:]
        out.append(body)
        pos = end + len(close)


CREATED: dict = {}  # path -> source of a module this session created (M / R batches, live drafts), as created


def original(path):
    for d in ("pull", "tests", "pulled_2112", "pulled_w2", "before"):  # before/: specs this session created, as created
        p = os.path.join(ROOT, d, path + ".lua")
        if os.path.exists(p):
            return open(p, "rb").read().decode("utf-8")
    if path in CREATED:  # a module a later batch edits (D6: RankedStoreNames, PurchaseLog.spec): back to its created text
        return CREATED[path]
    raise SystemExit("no original copy for " + path)


forward: dict = {}  # path -> [(old, new)] in application order (⇥ form)
order: list = []
for _name, jobs in BATCHES:
    for path, files in jobs:
        if path not in forward:
            forward[path] = []
            order.append(path)
        for f in files:
            hk = open(os.path.join(HUNKS, f), encoding="utf-8").read()
            strs = long_strings(hk[hk.index("return {"):])
            forward[path] += [(strs[i], strs[i + 1]) for i in range(0, len(strs), 2)]

ftext = open(os.path.join(SCRATCH, "batch_F_specfix.lua"), encoding="utf-8").read()
for m in re.finditer(r'^\{ "([^"]+)", (\d+), (\d+), \{\n(.*?)\n\} \},$', ftext, re.S | re.M):
    path = m.group(1)
    strs = long_strings(m.group(4))
    if path not in forward:
        forward[path] = []
        order.append(path)
    forward[path] += [(strs[i], strs[i + 1]) for i in range(0, len(strs), 2)]

# batch G (window 2, 22:2xZ): StoreService Lows + client_ui_hud#9; its hunks as pushed (the Store #28 gap in its final form)
gsrc = open(os.path.join(HERE, "make_batch_g.py"), encoding="utf-8").read()
gns: dict = {"__file__": os.path.join(HERE, "make_batch_g.py")}
exec(gsrc[: gsrc.index("\nlua = [")], gns)
for path, _base, hunks in gns["JOBS"]:
    if path not in forward:
        forward[path] = []
        order.append(path)
    forward[path] += list(hunks)

# shared #3 (window 3, 03:4xZ): its hunks as pushed (the new ValidationConfig module stays: no deletions; the Audit spec
# FutureClientTime keeps reading it). Bases: pulled_w2/ (the live copies of 22:27Z).
ssrc = open(os.path.join(HERE, "make_batch_s3.py"), encoding="utf-8").read()
sns: dict = {"__file__": os.path.join(HERE, "make_batch_s3.py")}
exec(ssrc[: ssrc.index("\n# my own Audit/Server spec")], sns)
for path, hunks in sns["JOBS"]:
    if path not in forward:
        forward[path] = []
        order.append(path)
    forward[path] += [(o.replace("\t", TAB), n.replace("\t", TAB)) for o, n in hunks]

# Modular (MODULAR.md, 2026-11-13): batches M and M2 from make_batch_m.py, in order (M2 sits on top of M). Only with
# --modular, once both are live and after/ holds their live copies. Their new modules stay (no deletions).
import sys

KEPT = ["ServerScriptService.Server.Services.SecurityService.SecurityConfig",
        "ServerScriptService.Server.Services.SecurityService.ValidationConfig"]
if "--modular" in sys.argv:
    msrc = open(os.path.join(HERE, "make_batch_m.py"), encoding="utf-8").read()
    mns: dict = {"__file__": os.path.join(HERE, "make_batch_m.py")}
    exec(msrc[: msrc.index("\ndef build(")], mns)
    for _tag, _stage, _batch, mjobs, new_modules, _gates in mns["BATCHES"]:
        for path, _base, hunks in mjobs:
            if path not in forward:
                forward[path] = []
                order.append(path)
            forward[path] += list(hunks)
        KEPT += [f"{parent}.{name}" for parent, name, _source in new_modules if not parent.startswith("ServerStorage.Tests")]
        for parent, name, source in new_modules:
            CREATED[f"{parent}.{name}"] = str.__str__(source).replace(TAB, "\t")

# Rules + scale and overnight decisions (2026-11-13): make_batch_r.py's BATCHES (R1, R2), then each live draft in the order
# it was pushed (tools/draft_*.py: NAME, JOBS, NEW_MODULES). Only with --rules, after --modular.
LIVE_DRAFTS = ["draft_r3_telemetry.py", "draft_d4_small.py", "draft_d5_rewards.py", "draft_d1_purchase_log.py", "draft_d2_admin_roles.py", "draft_d3_movement.py", "draft_d6_ranked_profile.py",
               "draft_l1_money.py", "draft_l2_data.py", "draft_l3_admin.py", "draft_l4_avatar.py", "draft_l5_match.py",
               "draft_l6_social.py", "draft_l7_queue.py", "draft_l8_gameplay.py",
               # round 4 (2026-11-13), window A 13:23-13:33Z, in push order
               "draft_r4e_bundle.py", "draft_r4a_ranked.py", "draft_r4c_killreward.py", "draft_r4d_codes_missions.py",
               # window B 13:43:57-13:50:50Z
               "draft_r4b_reserve.py", "draft_r4f_ms.py",
               # round 4 resumed (2026-11-13 evening): Remove Ranked, the product ids, shared #16 #33 #32 #23, in push order
               "draft_r5a_ranked.py", "draft_r5b_products.py", "draft_r5c_throws.py", "draft_r5d_limits.py",
               "draft_r5e_shutdown.py", "draft_r5f_exists.py", "draft_r5g_bootspec.py"]
if "--rules" in sys.argv:
    import importlib.util

    rsrc = open(os.path.join(HERE, "make_batch_r.py"), encoding="utf-8").read()
    rns: dict = {"__file__": os.path.join(HERE, "make_batch_r.py")}
    exec(rsrc[: rsrc.index('\nif __name__ == "__main__":')], rns)
    sets = [(jobs, new_modules) for _tag, _stage, _batch, jobs, new_modules, _gates in rns["BATCHES"]]
    for name in LIVE_DRAFTS:
        spec = importlib.util.spec_from_file_location(name[:-3], os.path.join(HERE, name))
        draft = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(draft)  # type: ignore
        sets.append((draft.JOBS, getattr(draft, "NEW_MODULES", [])))
    for rjobs, new_modules in sets:
        for path, _base, hunks in rjobs:
            path = str.__str__(path)  # a draft may name a path with a str subclass (D1's specs/ copy): use the plain name
            if path not in forward:
                forward[path] = []
                order.append(path)
            forward[path] += list(hunks)
        KEPT += [f"{parent}.{name}" for parent, name, _source in new_modules if not parent.startswith("ServerStorage.Tests")]
        for parent, name, source in new_modules:
            CREATED[f"{parent}.{name}"] = str.__str__(source).replace(TAB, "\t")


import difflib


def diff_reverse(final: str, base: str, path: str):
    a, b = final.splitlines(keepends=True), base.splitlines(keepends=True)
    for context in range(1, 12):
        hunks = []
        ok = True
        sm = difflib.SequenceMatcher(a=a, b=b, autojunk=False)
        for group in sm.get_grouped_opcodes(context):
            i1, i2 = group[0][1], group[-1][2]
            j1, j2 = group[0][3], group[-1][4]
            old, new = "".join(a[i1:i2]), "".join(b[j1:j2])
            if old == "" or final.count(old) != 1 or old.startswith("\n") or new.startswith("\n"):
                ok = False
                break
            hunks.append((old.replace("\t", TAB), new.replace("\t", TAB)))
        if ok:
            return hunks
    raise SystemExit(path + ": no unique context-diff hunks")

# --staged (offline check before the Modular window): the final text is the staged M2 / M copy where there is one, and
# the parts go to the scratchpad, not ../rollback/.
STAGED = "--staged" in sys.argv
if STAGED:
    OUTDIR = os.path.join(SCRATCH, "rollback_staged")


def final_path(path):
    if STAGED:
        for d in ("staged_m2", "staged_m"):
            p = os.path.join(ROOT, d, path + ".lua")
            if os.path.exists(p):
                return p
    return os.path.join(ROOT, "after", path + ".lua")


jobs_lua = []
shared_needed = []
for path in order:
    base = original(path)
    final = open(final_path(path), "rb").read().decode("utf-8")
    text = final
    rev = []
    reversible = all(new != "" for _old, new in forward[path])
    if reversible:
        for old, new in reversed(forward[path]):
            o, n = new.replace(TAB, "\t"), old.replace(TAB, "\t")
            a = text.find(o)
            assert a >= 0, (path, "reverse hunk not found")
            assert text.find(o, a + len(o)) < 0, (path, "reverse hunk matches twice")
            text = text[:a] + n + text[a + len(o):]
            rev.append((new, old))
    else:
        # a pure deletion (new == "") has no anchor to reverse: use context-diff hunks from the final text back to the
        # original instead (each old unique in the running text, every group with enough context lines)
        rev = diff_reverse(final, base, path)
        for o_t, n_t in rev:
            o, n = o_t.replace(TAB, "\t"), n_t.replace(TAB, "\t")
            a = text.find(o)
            assert a >= 0 and text.find(o, a + len(o)) < 0, (path, "diff hunk not unique")
            text = text[:a] + n + text[a + len(o):]
    assert text == base, (path, "reverse does not give the original")
    assert TAB not in final
    if "Shared.Config.SecurityConfig" in base and "Shared.Config.SecurityConfig" not in final.replace(
        "ReplicatedStorage.Shared.Config to", ""
    ):
        shared_needed.append(path)
    a_sum, b_sum = checksum(final.encode("utf-8")), checksum(base.encode("utf-8"))
    lines = [f'{{ "{path}", {a_sum}, {b_sum}, {{']
    for o, n in rev:
        assert "]==]" not in o and "]==]" not in n and not o.startswith("\n") and not n.startswith("\n")
        lines.append(f"\t{{ [==[{o}]==], [==[{n}]==] }},")
    lines.append("} },")
    jobs_lua.append("\n".join(lines))
    print(f"{path}: {a_sum} -> {b_sum} ({len(rev)} hunks)")

# Round 4 window A (2026-11-13 13:2xZ): the Lobby spec lines that pinned "TEST BUNDLE" (R4E; owner audit-lobby-ui, the lead
# OK'd the cross-owner edit). No local copies of these specs: hand reverse jobs, gated like every job on the live
# after-checksum, and the dry-run asserts the before-checksum after the reverse, so a mismatch stops the whole run first.
HAND_JOBS = [
    ("ServerStorage.Tests.Lobby.WeaponsModel.spec", 2065361253, 3415055618, [
        (".Text).toBe(\"GET IT IN THE KOI SKIN BUNDLE\") -- (audit 2026-11-13, round 4) the catalog's name",
         ".Text).toBe(\"GET IT IN THE TEST BUNDLE\")"),
    ]),
    ("ServerStorage.Tests.Lobby.WeaponsFinalModel.spec", 4261987687, 2164916106, [
        ("SourceText).toBe(\"KOI SKIN BUNDLE\") -- (audit 2026-11-13, round 4) the catalog's name",
         "SourceText).toBe(\"TEST BUNDLE\")"),
        ("(the Koi Crate, the KOI SKIN BUNDLE)", "(the Koi Crate, the TEST BUNDLE)"),
    ]),
]
if "--rules" in sys.argv:
    for path, a_sum, b_sum, rev in HAND_JOBS:
        lines = [f'{{ "{path}", {a_sum}, {b_sum}, {{']
        for o, n in rev:
            assert "]==]" not in o and "]==]" not in n
            lines.append(f"\t{{ [==[{o}]==], [==[{n}]==] }},")
        lines.append("} },")
        jobs_lua.append("\n".join(lines))
        print(f"{path}: {a_sum} -> {b_sum} ({len(rev)} hand hunks)")

os.makedirs(OUTDIR, exist_ok=True)
for f in os.listdir(OUTDIR):
    if f.startswith("rollback_") and f.endswith(".lua"):
        os.remove(os.path.join(OUTDIR, f))

parts, cur = [], []
for j in jobs_lua:
    if cur and sum(len(x) for x in cur) + len(j) > PART_LIMIT:
        parts.append(cur)
        cur = []
    cur.append(j)
parts.append(cur)

editlib = open(os.path.join(SCRATCH, "verify.lua"), encoding="utf-8").read()
editlib = editlib[: editlib.index("local H = loadstring(lib.Value)()")]  # the install part only
for k, part in enumerate(parts, 1):
    body = "return {\n" + "\n".join(part) + "\n}\n"
    assert "]======]" not in body
    head = editlib if k == 1 else ""
    chunk = (
        f"-- audit-server rollback part {k} of {len(parts)} (2026-11-12): stores reverse jobs only, changes no script\n"
        + head
        + "local SS = game:GetService(\"ServerStorage\")\n"
        + "local holder = SS.DevTools:FindFirstChild(\"AuditServerRollback\")\n"
        + "if holder == nil then\n\tholder = Instance.new(\"Folder\")\n\tholder.Name = \"AuditServerRollback\"\n"
        + "\tholder.Archivable = false\n\tholder.Parent = SS.DevTools\nend\n"
        + f"local part = holder:FindFirstChild(\"Part{k}\") or Instance.new(\"StringValue\")\n"
        + f"part.Name = \"Part{k}\"\npart.Archivable = false\n"
        + "part.Value = [======[\n" + body + "]======]\n"
        + "part.Parent = holder\n"
        + "assert(loadstring(part.Value) ~= nil, \"part does not compile\")\n"
        + f"return \"stored part {k} of {len(parts)}: \" .. #(loadstring(part.Value) :: any)() .. \" jobs\"\n"
    )
    with open(os.path.join(OUTDIR, f"rollback_{k}.lua"), "w", encoding="utf-8") as fh:
        fh.write(chunk)
    print(f"rollback_{k}.lua {len(chunk.encode())} bytes, {len(part)} jobs")

run = f"""-- audit-server rollback, last step (2026-11-12): run rollback_1..{len(parts)}.lua first (they only store the jobs).
-- WeaponService (back to 833221792) is restored only inside this all-or-none run, with the Shared SecurityConfig readers
-- (and the shared #3 Shared fields): never alone. Weapon-inspect's rollback runs only AFTER this one.
-- All or none: every live checksum must be this session's after-checksum, then every job dry-runs, then all apply.
local SS = game:GetService("ServerStorage")
local H = loadstring(SS.DevTools.AuditServerEditLib.Value)()
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
assert(holder ~= nil, "run rollback_1..{len(parts)}.lua first")
local jobs = {{}}
for k = 1, {len(parts)} do
	local part = holder:FindFirstChild("Part" .. k)
	assert(part ~= nil, "part " .. k .. " missing: run rollback_" .. k .. ".lua")
	for _, j in (loadstring(part.Value) :: any)() do
		table.insert(jobs, j)
	end
end
assert(#jobs == {len(jobs_lua)}, "expected {len(jobs_lua)} jobs, got " .. #jobs)
-- batch D's readers go back to the Shared copy: it must exist again (the lead's backup), unchanged
local shared = H.resolve("ReplicatedStorage.Shared.Config.SecurityConfig") :: any
assert(shared ~= nil and H.sum(shared.Source) == 1549596653,
	"restore ReplicatedStorage.Shared.Config.SecurityConfig (1549596653) from the lead's backup first")
local out = {{}}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, "kept (no deletions; the lead removes them): {', '.join(KEPT)}, ServerStorage.Tests.Audit.Server (every Audit/Server spec: they fail once rolled back)")
holder:Destroy() -- the non-Archivable job store (never saved with the place)
return table.concat(out, "\\n")
"""
with open(os.path.join(OUTDIR, "rollback_run.lua"), "w", encoding="utf-8") as fh:
    fh.write(run)
print(f"rollback_run.lua: {len(jobs_lua)} jobs; readers back on the Shared SecurityConfig: {len(shared_needed)}")
