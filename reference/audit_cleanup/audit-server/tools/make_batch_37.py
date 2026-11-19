#!/usr/bin/env python3
"""shared #37 (the user, 21:2xZ: "Yes, move them"): the server-only modules leave ReplicatedStorage.

usage: python3 tools/make_batch_37.py [base_dir]     (default r5/pulled37: the live pull, tools/unpull.py ASRVPULL10)

Reads every pulled script, rewrites the require paths (nothing else):
  * READERS: every reference to a moving module (its ReplicatedStorage path, a local alias of its old folder, or a
    relative path inside another moving module) becomes the module's NEW absolute path;
  * MOVED MODULES: their relative requires of modules that stay in ReplicatedStorage become absolute.
Writes staged_37/<path>.lua (the after text, at the script's path BEFORE the move), the Studio batch
<scratchpad>/batch_37.lua (gates every before-checksum, dry-runs every splice, checks every move, then: splices the moving
modules at their old paths, moves them, splices the readers, removes the emptied Shared.Objectives folder) and
<scratchpad>/undo_37.lua (the rollback: all after-checksums first, the folder back, readers back, modules moved back,
their splices undone). Prints a line per script and every line it changed.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SCRATCH = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
BASE = os.path.join(ROOT, sys.argv[1] if len(sys.argv) > 1 else "r5/pulled37")
STAGE = os.path.join(ROOT, "staged_37")
NOTE = "(audit 2026-11-13, round 4: shared#37) server only"
TAB = "⇥"

RS = "ReplicatedStorage.Shared."
SSS = "ServerScriptService.Server."
# old full path -> new parent (full path); the module keeps its name
MOVES = [
    (RS + "Config.BotNames", SSS + "Bots"),
    (RS + "Config.GunGameConfig", SSS + "Modes.GunGameMode"),
    (RS + "Maps.MapValidator", "ServerStorage.DevTools"),
    (RS + "Maps.MapReachability", "ServerStorage.DevTools"),
    (RS + "Missions.MissionsDraw", SSS + "Services.MissionsService"),
    (RS + "Missions.MissionsRules", SSS + "Services.MissionsService"),
    (RS + "Missions.MissionsStore", SSS + "Services.MissionsService"),
    (RS + "Modes.Awards", SSS + "Services.ModeService"),
    (RS + "Objectives.FlagConfig", SSS + "Services.ObjectiveService"),
    (RS + "Objectives.FlagRules", SSS + "Services.ObjectiveService"),
    (RS + "Ranked.Glicko2", SSS + "Services.RankedService"),
    (RS + "Ranked.PartyRules", SSS + "Services.RankedService"),
    (RS + "Ranked.Penalty", SSS + "Services.RankedService"),
    (RS + "Ranked.Placement", SSS + "Services.RankedService"),
    (RS + "Ranked.Search", SSS + "Services.RankedService"),
    (RS + "Ranked.Season", SSS + "Services.RankedService"),
    (RS + "Ranked.TeamRating", SSS + "Services.RankedService"),
    (RS + "Weapons.Archetypes.Common.BotUse", SSS + "Bots"),
]
MOVED = {old: new_parent + "." + old.rsplit(".", 1)[1] for old, new_parent in MOVES}
EMPTIED_FOLDER = RS[:-1] + ".Objectives"  # removed once both its modules have moved


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def service_expr(text: str, service: str) -> str:
    """`ServerScriptService` if the script has that local, else an inline GetService."""
    if re.search(r"^local %s = game:GetService\(\"%s\"\)" % (service, service), text, re.M):
        return service
    return 'game:GetService("%s")' % service


def new_expr(text: str, new_full: str) -> str:
    service, rest = new_full.split(".", 1)
    return service_expr(text, service) + "." + rest


def moved_old_of(path: str):
    """the MOVES entry a script belongs to (itself or inside a moving module, e.g. MapValidator's rules), or None"""
    for old in MOVED:
        if path == old or path.startswith(old + "."):
            return old
    return None


def rewrite(path: str, text: str):
    """(new text, [(old line, new line)]) for one script"""
    changes = []
    lines = text.split("\n")
    # local aliases of an old folder, e.g. `local Common = ReplicatedStorage.Shared.Weapons.Archetypes.Common`
    aliases = {}
    for m in re.finditer(r"^local (\w+) = (?:ReplicatedStorage|game:GetService\(\"ReplicatedStorage\"\)|game\.ReplicatedStorage)\.Shared\.([\w.]+?)\s*(?:--.*)?$", text, re.M):
        aliases[m.group(1)] = m.group(2)
    own = moved_old_of(path)  # this script moves (it, or the module it sits in)
    for i, line in enumerate(lines):
        if line.lstrip().startswith("--"):
            continue
        new = line
        # 1. absolute old paths of moving modules
        for old, new_full in MOVED.items():
            rel = old[len("ReplicatedStorage."):]  # Shared.X.Y
            pat = r"(?:game:GetService\(\"ReplicatedStorage\"\)|game\.ReplicatedStorage|\bReplicatedStorage)\." + re.escape(rel) + r"\b"
            new = re.sub(pat, lambda _m: new_expr(text, new_full), new)
        # 2. aliases of an old folder (Common.BotUse, Missions.MissionsDraw, ...)
        for alias, folder in aliases.items():
            for old, new_full in MOVED.items():
                parent, name = old.rsplit(".", 1)
                if parent == "ReplicatedStorage.Shared." + folder:
                    new = re.sub(r"\b" + re.escape(alias) + r"\." + name + r"\b", lambda _m: new_expr(text, new_full), new)
        # 3. relative requires inside a moving script: a path to a module that stays becomes absolute; a path to a module
        #    that moves to the same new parent (MissionsRules -> MissionsDraw, TeamRating -> Glicko2, FlagRules ->
        #    FlagConfig, MapValidator's GeometryRules -> MapReachability) still holds and is left as it is
        if own is not None:
            inner = path != own  # a child of the moving module (MapValidator's rules)
            base = own if inner else own.rsplit(".", 1)[0]  # what script.Parent is, before the move
            def repl_for(rel, levels):
                anchor = base
                for _ in range(levels - 1):
                    anchor = anchor.rsplit(".", 1)[0]
                target = anchor + "." + rel
                tmoved = moved_old_of(target)
                if tmoved is not None:
                    if MOVED[tmoved].rsplit(".", 1)[0] == MOVED[own].rsplit(".", 1)[0]:
                        return None  # moves alongside: the relative path still holds
                    return new_expr(text, MOVED[tmoved] + target[len(tmoved):])
                if inner and levels == 1:
                    return None  # a sibling inside the moving module: it moves too
                return new_expr(text, target)
            def sub(m):
                levels = m.group(1).count("Parent.")
                r = repl_for(m.group(2), levels)
                return m.group(0) if r is None else r
            new = re.sub(r"script\.((?:Parent\.)+)([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)", sub, new)
        if new != line:
            if "--" not in new:
                new = new + " -- " + NOTE
            changes.append((line, new))
            lines[i] = new
    return "\n".join(lines), changes


# hand hunks (applied after the automatic rewrite): lookups by name that the path rewrite can't see
EXTRA = {
    "ServerStorage.Tests.Paint.TidewaterPlaza.spec": [
        ("\t\tlocal shared = ReplicatedStorage:FindFirstChild(\"Shared\")\n"
         "\t\tlocal mapsFolder = shared and shared:FindFirstChild(\"Maps\")\n"
         "\t\tlocal validatorModule = mapsFolder and mapsFolder:FindFirstChild(\"MapValidator\")\n",
         "\t\t-- " + NOTE + ": the map validator is a dev tool now (ServerStorage.DevTools); before, a missing\n"
         "\t\t-- validator silently skipped this cross-check\n"
         "\t\tlocal devTools = game:GetService(\"ServerStorage\"):FindFirstChild(\"DevTools\")\n"
         "\t\tlocal validatorModule = devTools and devTools:FindFirstChild(\"MapValidator\")\n"),
    ],
}


def main():
    os.makedirs(STAGE, exist_ok=True)
    files = sorted(f[:-4] for f in os.listdir(BASE) if f.endswith(".lua"))
    jobs_moved, jobs_readers = [], []
    for path in files:
        raw = open(os.path.join(BASE, path + ".lua"), "rb").read()
        text = raw.decode("utf-8")
        assert TAB not in text
        new_text, changes = rewrite(path, text)
        for old, new in EXTRA.get(path, []):
            assert new_text.count(old) == 1, (path, "hand hunk not unique")
            new_text = new_text.replace(old, new)
            changes.append((old.rstrip("\n"), new.rstrip("\n")))
        if not changes:
            print(f"-- {path}: no change")
            continue
        after = new_text.encode("utf-8")
        with open(os.path.join(STAGE, path + ".lua"), "wb") as fh:
            fh.write(after)
        hunks = []
        for old, new in changes:
            o, n = old + "\n", new + "\n"
            assert text.count(o) == 1, (path, "line not unique", old)
            hunks.append((o.replace("\t", TAB), n.replace("\t", TAB)))
        job = (path, checksum(raw), checksum(after), hunks)
        (jobs_moved if moved_old_of(path) else jobs_readers).append(job)
        print(f"{path}: {checksum(raw)} -> {checksum(after)}")
        for old, new in changes:
            print("    - " + old.strip())
            print("    + " + new.strip())
    missing = [old for old in MOVED if old not in files]
    if missing:
        print("NOT PULLED (moving modules):", missing)

    def jobs_lua(jobs, at_new=False):
        out = []
        for path, a, b, hunks in jobs:
            where = path
            if at_new:
                own = moved_old_of(path)
                if own is not None:
                    where = MOVED[own] + path[len(own):]
            out.append(f'{{ "{where}", {a}, {b}, {{')
            for o, n in hunks:
                assert "]==]" not in o + n
                out.append(f"\t{{ [==[{o}]==], [==[{n}]==] }},")
            out.append("} },")
        return out

    moves_lua = [f'\t{{ "{old}", "{new_parent}" }},' for old, new_parent in MOVES]
    batch = [
        "-- audit-server shared #37 batch (tools/make_batch_37.py): splices, moves, the emptied folder; all or none",
        "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
        "local out = {}",
        "local movedJobs = {", *jobs_lua(jobs_moved), "}",
        "local readerJobs = {", *jobs_lua(jobs_readers), "}",
        "local moves = {", *moves_lua, "}",
        "-- gates: every splice dry-runs to its after-checksum; every module exists and its new parent has no such child",
        "for _, list in { movedJobs, readerJobs } do",
        "\tfor _, j in list do",
        "\t\tlocal r = H.splice(j[1], j[2], j[4], false)",
        '\t\tassert(string.sub(r, -#("-> " .. j[3])) == "-> " .. j[3], "unexpected: " .. r)',
        "\tend",
        "end",
        "for _, m in moves do",
        "\tlocal inst = H.resolve(m[1])",
        '\tassert(inst ~= nil and inst:IsA("ModuleScript"), "missing module " .. m[1])',
        "\tlocal parent = H.resolve(m[2])",
        '\tassert(parent ~= nil, "missing destination " .. m[2])',
        '\tassert(parent:FindFirstChild(inst.Name) == nil, "destination already has " .. m[2] .. "." .. inst.Name)',
        "end",
        "-- 1. the moving modules' own requires, at their old paths",
        "for _, j in movedJobs do",
        "\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
        "end",
        "-- 2. the moves (children travel with their module: MapValidator's rules)",
        "for _, m in moves do",
        "\tlocal inst = H.resolve(m[1]) :: Instance",
        "\tinst.Parent = H.resolve(m[2])",
        '\ttable.insert(out, "moved " .. m[1] .. " -> " .. inst:GetFullName())',
        "end",
        "-- 3. every reader",
        "for _, j in readerJobs do",
        "\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
        "end",
        "-- 4. the emptied old folder (nothing ships to players; no stub)",
        f'local emptied = H.resolve("{EMPTIED_FOLDER}")',
        "if emptied ~= nil and #emptied:GetChildren() == 0 then",
        "\temptied:Destroy()",
        f'\ttable.insert(out, "removed the empty {EMPTIED_FOLDER}")',
        "elseif emptied ~= nil then",
        f'\ttable.insert(out, "KEPT {EMPTIED_FOLDER}: it still has " .. #emptied:GetChildren() .. " child(ren)")',
        "end",
    ]
    spec_src = open(os.path.join(ROOT, "r5", "window", "ServerOnlyMoves.spec.lua"), encoding="utf-8").read()
    assert "]=====]" not in spec_src
    spec_sum = checksum(spec_src.replace(TAB, "\t").encode("utf-8"))
    batch += [
        "-- 5. the guard spec",
        'assert(H.resolve("ServerStorage.Tests.Audit.Server.ServerOnlyMoves.spec") == nil, "ServerOnlyMoves.spec already exists")',
        'table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ServerOnlyMoves.spec", "ModuleScript", [=====[\n' + spec_src + ']=====], true))',
        f'assert(string.find(out[#out], " {spec_sum}$") ~= nil, out[#out])',
        'return table.concat(out, "\\n")',
    ]
    print(f"NEW ServerStorage.Tests.Audit.Server.ServerOnlyMoves.spec {spec_sum}")
    open(os.path.join(SCRATCH, "batch_37.lua"), "w", encoding="utf-8").write("\n".join(batch) + "\n")

    def reverse(jobs, at_new):
        out = []
        for path, a, b, hunks in jobs:
            where = path
            if at_new:
                own = moved_old_of(path)
                if own is not None:
                    where = MOVED[own] + path[len(own):]
            out.append(f'{{ "{where}", {b}, {a}, {{')
            for o, n in reversed(hunks):
                out.append(f"\t{{ [==[{n}]==], [==[{o}]==] }},")
            out.append("} },")
        return out

    undo = [
        "-- audit-server shared #37 rollback (tools/make_batch_37.py): every after-checksum first, then the folder back,",
        "-- the readers back, the modules moved back to their old folders, their own requires back; all or none",
        "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
        "local out = {}",
        "local readerJobs = {", *reverse(jobs_readers, False), "}",
        "local movedJobsNew = {", *reverse(jobs_moved, True), "}",
        "local movedJobsOld = {", *reverse(jobs_moved, False), "}",
        "local moves = {", *moves_lua, "}",
        "for _, list in { readerJobs, movedJobsNew } do",
        "\tfor _, j in list do",
        "\t\tlocal r = H.splice(j[1], j[2], j[4], false)",
        '\t\tassert(string.sub(r, -#("-> " .. j[3])) == "-> " .. j[3], "unexpected: " .. r)',
        "\tend",
        "end",
        "for _, m in moves do",
        '\tlocal name = string.match(m[1], "([^%.]+)$")',
        '\tassert(H.resolve(m[2] .. "." .. name) ~= nil, "not at its new place: " .. m[2] .. "." .. name)',
        "end",
        f'if H.resolve("{EMPTIED_FOLDER}") == nil then',
        '\tlocal folder = Instance.new("Folder")',
        '\tfolder.Name = "Objectives"',
        '\tfolder.Parent = H.resolve("ReplicatedStorage.Shared")',
        f'\ttable.insert(out, "recreated {EMPTIED_FOLDER}")',
        "end",
        "for _, j in readerJobs do",
        "\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
        "end",
        "for _, m in moves do",
        '\tlocal name = string.match(m[1], "([^%.]+)$")',
        '\tlocal inst = H.resolve(m[2] .. "." .. name) :: Instance',
        '\tinst.Parent = H.resolve(string.match(m[1], "^(.*)%.[^%.]+$"))',
        '\ttable.insert(out, "moved back " .. inst:GetFullName())',
        "end",
        "for _, j in movedJobsOld do",
        "\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
        "end",
        # (window D, 23:3xZ) the guard spec pins the move: once the move is undone it becomes a skip (no deletions)
        'table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "ServerOnlyMoves.spec", "ModuleScript", [=====[',
        "--!strict",
        "-- (audit-server undo) the shared#37 move this spec pinned was reverted; kept as a skip (no deletions)",
        "local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)",
        "return function(t: TestKit.Context)",
        '⇥t.skip("ServerOnlyMoves.spec: the shared#37 move was reverted (audit-server undo)", function() end)',
        "end",
        "]=====], true))",
        'return table.concat(out, "\\n")',
    ]
    open(os.path.join(SCRATCH, "undo_37.lua"), "w", encoding="utf-8").write("\n".join(undo) + "\n")
    print(f"batch_37.lua: {len(jobs_moved)} moved-module jobs, {len(jobs_readers)} reader jobs, {len(MOVES)} moves")


main()
