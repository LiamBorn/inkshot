#!/usr/bin/env python3
"""Round 8 C (soft shutdown): builds the after texts, checksums, the Studio push batch and rollback.lua.

Inputs (all local, checked by checksum against the live text before anything is pushed):
  * ShutdownChain base = audit-server/r5/after6 (1327057262, R6H; = live 11-14 02:3xZ by script_read)
  * Bootstrap base     = audit-server/staged_r5e (1251568182, R5E; = live 11-14 02:3xZ by script_read)
  * staged/ServerScriptService.Server.SoftShutdown.lua and staged/ServerStorage.Tests.Audit.Server.SoftShutdown.spec.lua (new)
Outputs: before/, after/, specs/, tools/push_hunks.lua (the two splices, dry run + apply, all or none), rollback.lua.

Run: python3 tools/make_r8c.py   (from reference/audit_cleanup/soft_shutdown)
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # soft_shutdown/
AUDIT = os.path.dirname(ROOT)  # audit_cleanup/
TAB = "\u21e5"  # ⇥, the EditLib's tab marker
NOTE = "(audit 2026-11-14, round 8 C: soft shutdown)"


def h(data: bytes) -> int:
    x = 0
    for c in data:
        x = (x * 31 + c) % 4294967296
    return x


def read(path: str) -> str:
    with open(path, "rb") as f:
        return f.read().decode("utf-8")


def write(path: str, text: str):
    if os.path.dirname(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(text.encode("utf-8"))


def apply(name: str, text: str, hunks):
    for index, (old, new) in enumerate(hunks, 1):
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name} hunk {index}: matches {count} times")
        text = text.replace(old, new, 1)
    return text


CHAIN = "ServerScriptService.Server.ShutdownChain"
BOOT = "ServerScriptService.Server.Bootstrap"
SOFT = "ServerScriptService.Server.SoftShutdown"
SPEC = "ServerStorage.Tests.Audit.Server.SoftShutdown.spec"

BASES = {
    CHAIN: (os.path.join(AUDIT, "audit-server/r5/after6/ServerScriptService.Server.ShutdownChain.lua"), 1327057262),
    BOOT: (os.path.join(AUDIT, "audit-server/staged_r5e/ServerScriptService.Server.Bootstrap.lua"), 1251568182),
}

CHAIN_HUNKS = [
    # 1. header: what the chain now does at the end, and the options
    (
        "\tany Stop: MatchService settles a live match there when MatchConfig.SettleAtShutdown is on. Result.Settled lists\n"
        "\t\"<unit>: <what it did>\". \"Sequential\" runs none.\n"
        "\n"
        "\t\tShutdownChain.run(report, options?) -> { Order: { string }, Late: { string }, Waited: number }\n"
        "\t\tShutdownChain.Config  Style, SaveUnit, BeforeSave, Deadline, Poll\n"
        "\treport: the Loader's LoadReport (Context, Units in boot order). options (specs): Style, SaveUnit, BeforeSave, Deadline,\n"
        "\tPoll, Clock, Wait, Logger (Loader's logger shape; messages start \"[Loader:<Context>] \" like Loader.Stop's).\n",
        "\tany Stop: MatchService settles a live match there when MatchConfig.SettleAtShutdown is on. Result.Settled lists\n"
        "\t\"<unit>: <what it did>\". \"Sequential\" runs none.\n"
        "\t(audit 2026-11-14, round 8 C: soft shutdown; reference/audit_cleanup/soft_shutdown) SaveFloor, once every Stop has been\n"
        "\tcalled and only if the save unit's Stop (the profile saves) ran without an error: SoftShutdown (the module next to\n"
        "\tthis one) may teleport a lobby server's saved players to a fresh server, inside the same Deadline, beside the Stops\n"
        "\tstill running. Its switch, SoftShutdown.Config.Enabled, is off by default: then it is not called (today exactly).\n"
        "\toptions.Reason = BindToClose's close reason (Bootstrap passes it). Result.Soft = its result (nil when not called).\n"
        "\t\"Sequential\" runs none.\n"
        "\n"
        "\t\tShutdownChain.run(report, options?) -> { Order: { string }, Late: { string }, Waited: number, Settled: { string }, Soft: any? }\n"
        "\t\tShutdownChain.Config  Style, SaveUnit, BeforeSave, Deadline, Poll, SettleBudget\n"
        "\treport: the Loader's LoadReport (Context, Units in boot order). options: Reason (Bootstrap); for specs Style, SaveUnit,\n"
        "\tBeforeSave, Deadline, Poll, SettleBudget, Clock, Wait, Logger (Loader's logger shape; messages start \"[Loader:<Context>] \"\n"
        "\tlike Loader.Stop's), SoftShutdown (stands in for the module: called with its context, whatever the switch says).\n",
    ),
    # 2. the options and the result
    (
        "\tLogger: Logger?,\n"
        "}\n"
        "export type Result = { Order: { string }, Late: { string }, Waited: number, Settled: { string } } -- Settled: (audit 2026-11-13, round 5: server_match#14)\n",
        "\tLogger: Logger?,\n"
        f"\tReason: any?, -- {NOTE} BindToClose's close reason, for SoftShutdown\n"
        f"\tSoftShutdown: ((context: {{ [string]: any }}) -> any)?, -- {NOTE} specs: stands in for SoftShutdown\n"
        "}\n"
        "export type Result = { Order: { string }, Late: { string }, Waited: number, Settled: { string }, Soft: any? } -- Settled: (audit 2026-11-13, round 5: server_match#14); Soft: (audit 2026-11-14, round 8 C) SoftShutdown's result\n",
    ),
    # 3. the module next to this one, called only while its switch is on
    (
        "\t\tprint(message)\n"
        "\tend\n"
        "end\n"
        "\n"
        "function ShutdownChain.run(report: any, options: Options?): Result\n",
        "\t\tprint(message)\n"
        "\tend\n"
        "end\n"
        "\n"
        f"-- {NOTE} SoftShutdown, the module next to this one, called only while its switch is on\n"
        "-- (SoftShutdown.Config.Enabled; off, the default, = today exactly: not called)\n"
        "local function defaultSoft(context: { [string]: any }): any\n"
        "\tlocal found = (script.Parent :: Instance):FindFirstChild(\"SoftShutdown\")\n"
        "\tif found == nil or not found:IsA(\"ModuleScript\") then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\tlocal SoftShutdown = require(found :: ModuleScript) :: any\n"
        "\tif SoftShutdown.Config.Enabled ~= true then\n"
        "\t\treturn nil\n"
        "\tend\n"
        "\treturn SoftShutdown.run(context)\n"
        "end\n"
        "\n"
        "function ShutdownChain.run(report: any, options: Options?): Result\n",
    ),
    # 4. stopOne says whether the Stop ran without an error
    (
        "\tlocal function stopOne(unit: any)\n"
        "\t\ttable.insert(result.Order, tostring(unit.Name))\n"
        "\t\tlocal ok, err = xpcall(unit.Stop, debug.traceback, unit)\n"
        "\t\tif not ok then\n"
        "\t\t\tlog(\"Warn\", string.format(\"[Loader:%s] %s:Stop() failed: %s\", context, tostring(unit.Name), tostring(err)))\n"
        "\t\tend\n"
        "\tend\n",
        "\tlocal function stopOne(unit: any): boolean\n"
        "\t\ttable.insert(result.Order, tostring(unit.Name))\n"
        "\t\tlocal ok, err = xpcall(unit.Stop, debug.traceback, unit)\n"
        "\t\tif not ok then\n"
        "\t\t\tlog(\"Warn\", string.format(\"[Loader:%s] %s:Stop() failed: %s\", context, tostring(unit.Name), tostring(err)))\n"
        "\t\tend\n"
        f"\t\treturn ok -- {NOTE} the save unit's: SoftShutdown's gate\n"
        "\tend\n",
    ),
    # 5. remember whether the save unit's Stop ran without an error
    (
        "\tlocal running: { [string]: boolean } = {}\n"
        "\tfor index = #units, 1, -1 do\n"
        "\t\tlocal unit = units[index]\n"
        "\t\tif unit.Stop == nil then\n"
        "\t\t\tcontinue\n"
        "\t\tend\n"
        "\t\tif style ~= \"SaveFloor\" or saveIndex == nil or index <= (saveIndex :: number) then\n"
        "\t\t\tstopOne(unit) -- the save unit and every unit booted before it: inline, as Loader.Stop\n"
        "\t\t\tcontinue\n"
        "\t\tend\n",
        "\tlocal running: { [string]: boolean } = {}\n"
        f"\tlocal savedOk = false -- {NOTE} the save unit's Stop (the profile saves) ran without an error\n"
        "\tfor index = #units, 1, -1 do\n"
        "\t\tlocal unit = units[index]\n"
        "\t\tif unit.Stop == nil then\n"
        "\t\t\tcontinue\n"
        "\t\tend\n"
        "\t\tif style ~= \"SaveFloor\" or saveIndex == nil or index <= (saveIndex :: number) then\n"
        "\t\t\tlocal stopped = stopOne(unit) -- the save unit and every unit booted before it: inline, as Loader.Stop\n"
        "\t\t\tif index == saveIndex then\n"
        "\t\t\t\tsavedOk = stopped\n"
        "\t\t\tend\n"
        "\t\t\tcontinue\n"
        "\t\tend\n",
    ),
    # 6. the soft shutdown, before the final wait for the Stops still running
    (
        "\twhile next(running) ~= nil and clock() - started < deadline do\n"
        "\t\twait(poll)\n"
        "\tend\n",
        f"\t-- {NOTE} SaveFloor, every Stop called and the saves done without an error:\n"
        "\t-- SoftShutdown may teleport a lobby server's saved players to a fresh server (off by default: not called), inside the\n"
        "\t-- same Deadline while the Stops still running carry on. Saved = the save unit no longer holds the player's profile.\n"
        "\tif style == \"SaveFloor\" and savedOk then\n"
        "\t\tlocal saveUnitTable = units[saveIndex :: number]\n"
        "\t\tlocal ran, soft = xpcall(o.SoftShutdown or defaultSoft, debug.traceback, {\n"
        "\t\t\tReason = o.Reason,\n"
        "\t\t\tStarted = started,\n"
        "\t\t\tDeadline = deadline,\n"
        "\t\t\tClock = clock,\n"
        "\t\t\tWait = wait,\n"
        "\t\t\tPoll = poll,\n"
        "\t\t\tLogger = log,\n"
        "\t\t\tContext = context,\n"
        "\t\t\tIsSaved = function(player: Player): boolean\n"
        "\t\t\t\tlocal isLoaded = saveUnitTable.IsLoaded\n"
        "\t\t\t\treturn type(isLoaded) == \"function\" and isLoaded(saveUnitTable, player) ~= true\n"
        "\t\t\tend,\n"
        "\t\t})\n"
        "\t\tif ran then\n"
        "\t\t\tresult.Soft = soft\n"
        "\t\telse\n"
        "\t\t\tlog(\"Warn\", string.format(\"[Loader:%s] SoftShutdown failed: %s\", context, tostring(soft)))\n"
        "\t\tend\n"
        "\tend\n"
        "\twhile next(running) ~= nil and clock() - started < deadline do\n"
        "\t\twait(poll)\n"
        "\tend\n",
    ),
]

BOOT_HUNKS = [
    (
        "\t\tlocal ran, problem = pcall(chain.run, report, { Logger = loaderLogger })\n",
        "\t\tlocal ran, problem = pcall(chain.run, report, { Logger = loaderLogger, Reason = reason }) -- "
        f"{NOTE} the close reason, for ShutdownChain's SoftShutdown (off by default)\n",
    ),
]

SKIP_SPEC = (
    "--!strict\n"
    "-- (soft-shutdown rollback) the soft shutdown this spec pinned was rolled back (ShutdownChain and Bootstrap restored);\n"
    "-- kept as a skip (no deletions). SoftShutdown itself stays, unused.\n"
    "local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)\n"
    "return function(t: TestKit.Context)\n"
    "\tt.skip(\"SoftShutdown.spec: the soft shutdown was rolled back\", function() end)\n"
    "end\n"
)


def lua_long(text: str) -> str:
    level = 5
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def tabs(text: str) -> str:
    return text.replace("\t", TAB)


def splice_jobs(jobs):
    """Lua source of a jobs table for H.splice: { path, before, after, { { old, new }, ... } }."""
    out = ["local jobs = {"]
    for path, before, after, hunks in jobs:
        out.append(f'{{ "{path}", {before}, {after}, {{')
        for old, new in hunks:
            out.append(f"\t{{ {lua_long(tabs(old))}, {lua_long(tabs(new))} }},")
        out.append("} },")
    out.append("}")
    return "\n".join(out)


def main():
    os.chdir(ROOT)
    texts = {}
    for name, (path, want) in BASES.items():
        text = read(path)
        got = h(text.encode("utf-8"))
        if got != want:
            sys.exit(f"{name}: base checksum {got}, expected {want}")
        texts[name] = text
    after = {
        CHAIN: apply(CHAIN, texts[CHAIN], CHAIN_HUNKS),
        BOOT: apply(BOOT, texts[BOOT], BOOT_HUNKS),
    }
    soft = read("staged/" + SOFT + ".lua")
    spec = read("staged/" + SPEC + ".lua")
    for name, text in [(SOFT, soft), (SPEC, spec)]:
        if TAB in text:
            sys.exit(f"{name}: holds the tab marker")
        if not text.startswith("--!strict"):
            sys.exit(f"{name}: no --!strict")
    for name, text in after.items():
        if not text.startswith("--!strict"):
            sys.exit(f"{name}: lost --!strict")

    sums = {}
    for name, text in texts.items():
        write(f"before/{name}.lua", text)
        sums[name] = [h(text.encode("utf-8")), h(after[name].encode("utf-8")), len(after[name].encode("utf-8"))]
        write(f"after/{name}.lua", after[name])
    for name, text in [(SOFT, soft), (SPEC, spec)]:
        write(f"after/{name}.lua", text)
        sums[name] = [None, h(text.encode("utf-8")), len(text.encode("utf-8"))]
    write(f"specs/SoftShutdown.spec.lua", spec)
    write("after/" + SPEC + ".skip.lua", SKIP_SPEC)

    # reverse hunks must give the base back byte for byte
    for name, hunks in [(CHAIN, CHAIN_HUNKS), (BOOT, BOOT_HUNKS)]:
        back = apply(name + " (reverse)", after[name], [(new, old) for old, new in reversed(hunks)])
        if back != texts[name]:
            sys.exit(f"{name}: the reverse hunks do not give the base back")

    editlib = read(os.path.join(AUDIT, "audit-server/tools/editlib.lua"))
    # The push/rollback scripts carry the EditLib inline (the Studio copy is a non-Archivable value that may be gone).
    lib_body = editlib[editlib.index("local ScriptEditorService"):]
    lib_body = lib_body[: lib_body.rindex("return H")] + "return H"
    inline_lib = "local H = (function()\n" + lib_body + "\nend)()\n"

    push_jobs = [
        (CHAIN, sums[CHAIN][0], sums[CHAIN][1], CHAIN_HUNKS),
        (BOOT, sums[BOOT][0], sums[BOOT][1], BOOT_HUNKS),
    ]
    push = (
        "-- soft-shutdown round 8 C: the ShutdownChain + Bootstrap hunks (checksum-gated, compiled, all or none).\n"
        "-- APPLY = false: dry run only. Generated by tools/make_r8c.py.\n"
        "local APPLY = false\n" + inline_lib + splice_jobs(push_jobs) + "\n"
        "local only = ...\n"
        "local out = {}\n"
        "for _, j in jobs do\n"
        "\tif only == nil or only == j[1] then\n"
        "\t\tlocal r = H.splice(j[1], j[2], j[4], false)\n"
        "\t\tlocal want = \"-> \" .. tostring(j[3])\n"
        "\t\tassert(string.sub(r, -#want) == want, \"unexpected: \" .. r)\n"
        "\t\ttable.insert(out, r)\n"
        "\tend\n"
        "end\n"
        "if APPLY then\n"
        "\tout = {}\n"
        "\tfor _, j in jobs do\n"
        "\t\tif only == nil or only == j[1] then\n"
        "\t\t\ttable.insert(out, H.splice(j[1], j[2], j[4], true))\n"
        "\t\tend\n"
        "\tend\n"
        "end\n"
        "return table.concat(out, \"\\n\")\n"
    )
    write("tools/push_hunks.lua", push)

    undo_jobs = [
        (CHAIN, sums[CHAIN][1], sums[CHAIN][0], [(new, old) for old, new in reversed(CHAIN_HUNKS)]),
        (BOOT, sums[BOOT][1], sums[BOOT][0], [(new, old) for old, new in reversed(BOOT_HUNKS)]),
    ]
    rollback = (
        "-- soft-shutdown (round 8 C) ROLLBACK: restores ShutdownChain and Bootstrap to their texts before this round\n"
        f"-- (ShutdownChain {sums[CHAIN][1]} -> {sums[CHAIN][0]}, Bootstrap {sums[BOOT][1]} -> {sums[BOOT][0]}), gated on the\n"
        "-- after-checksums: all or none (every job dry-runs first). The new Tests.Audit.Server[\"SoftShutdown.spec\"] becomes a skip\n"
        "-- (no deletions); ServerScriptService.Server.SoftShutdown stays, unused (the old ShutdownChain never calls it).\n"
        "-- Only switching it off? Set SoftShutdown.Config.Enabled = false (the default) instead: no rollback needed.\n"
        "-- Run in Studio's command bar (Edit) or execute_luau. Order: run this BEFORE audit-server's undo_R5E / rollback_run.lua\n"
        "-- (they gate Bootstrap / ShutdownChain on the texts this restores). Generated by tools/make_r8c.py.\n"
        + inline_lib + splice_jobs(undo_jobs) + "\n"
        "local out = {}\n"
        "for _, j in jobs do\n"
        "\tlocal r = H.splice(j[1], j[2], j[4], false)\n"
        "\tlocal want = \"-> \" .. tostring(j[3])\n"
        "\tassert(string.sub(r, -#want) == want, \"unexpected: \" .. r)\n"
        "end\n"
        "local spec = H.resolve(\"ServerStorage.Tests.Audit.Server.SoftShutdown.spec\")\n"
        f"assert(spec == nil or H.sum((spec :: any).Source) == {sums[SPEC][1]}, \"SoftShutdown.spec changed since round 8: not touched\")\n"
        "for _, j in jobs do\n"
        "\ttable.insert(out, H.splice(j[1], j[2], j[4], true))\n"
        "end\n"
        "if spec ~= nil then\n"
        "\ttable.insert(out, H.write(\"ServerStorage.Tests.Audit.Server\", \"SoftShutdown.spec\", \"ModuleScript\", "
        + lua_long(tabs(SKIP_SPEC))
        + ", true))\n"
        "end\n"
        "return table.concat(out, \"\\n\")\n"
    )
    write("rollback.lua", rollback)

    with open("tools/sums.tsv", "w") as f:
        f.write("script\tbefore\tafter\tbytes_after\n")
        for name, (before, after_sum, size) in sums.items():
            f.write(f"{name}\t{before if before is not None else 'NEW'}\t{after_sum}\t{size}\n")
    for name, (before, after_sum, size) in sums.items():
        print(f"{name}: {before if before is not None else 'NEW'} -> {after_sum} ({size} B)")
    print("push_hunks.lua", len(push.encode("utf-8")), "B; rollback.lua", len(rollback.encode("utf-8")), "B")


if __name__ == "__main__":
    main()
