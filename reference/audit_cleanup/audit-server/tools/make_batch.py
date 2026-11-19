#!/usr/bin/env python3
"""Builds the Studio push chunks (one execute_luau call each) from tools/hunks, chaining every script from its pulled
copy through the batches in order, so each job carries the exact live-before and expected-after checksum.

usage: make_batch.py            writes <scratchpad>/batch_<name>.lua for every batch and checks the final text of every
                                script against after/<path>.lua
Each chunk: dry-runs every job (H.splice ... false, asserting the after checksum), and only when all pass applies them
all (H.splice ... true). Batch D first builds the server SecurityConfig from the live Shared copy + its hunks.
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HUNKS = os.path.join(ROOT, "tools", "hunks")
OUT = "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad"
TAB = "⇥"

S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
READERS = sorted(os.listdir(os.path.join(HUNKS, "D4_readers")))

BATCHES = [
    # already LIVE (pushed 12:4x-13:0xZ): computed only, so the jobs below chain from the live text
    ("_live_data_highs", [
        (S + "DataService.ProfileSchema", ["ProfileSchema.lua"]),
        (S + "DataService.DataConfig", ["DataConfig.lua"]),
        (S + "DataService.ProfileManager", ["ProfileManager.lua"]),
        (S + "DataService", ["DataService.lua"]),
        (S + "AdminService.Commands.resetdata", ["resetdata.lua"]),
        (T + "Admin.DataCommands.spec", ["DataCommandsSpec.lua"]),
        (T + "Data.ProfileSchema.spec", ["ProfileSchemaSpec.lua"]),
        (T + "Data.Migrations.spec", ["MigrationsSpec.lua"]),
    ]),
    ("A_highs", [
        (S + "MatchmakingService.MatchPlaceReceiver", ["MatchPlaceReceiver.lua"]),
        (S + "MatchmakingService.QueueRules", ["QueueRules.lua"]),
        (S + "RankedService", ["RankedService.lua"]),
        (S + "MatchmakingService.MatchVote", ["MatchVote.lua"]),
        ("ServerStorage.DevTools.MapBuilders.SpecArena", ["SpecArena.lua"]),
        (T + "Social.MatchVote.spec", ["MatchVoteSpec.lua"]),
    ]),
    ("B_d2", [
        (S + "WeaponService", ["D2_WeaponService.lua"]),
        (S + "WeaponService.Archetypes.Charger", ["D2_Charger.lua"]),
        (S + "WeaponService.Archetypes.Roller", ["D2_Roller.lua"]),
        (S + "WeaponService.Archetypes.Splatling", ["D2_Splatling.lua"]),
        (T + "Security.WeaponTiming.spec", ["D2_WeaponTimingSpec.lua"]),
        (T + "Weapons.Archetypes.Charger.spec", ["D2_ChargerSpec.lua"]),
        (T + "Weapons.Archetypes.Roller.spec", ["D2_RollerSpec.lua"]),
        (T + "Weapons.Archetypes.Splatling.spec", ["D2_SplatlingSpec.lua"]),
    ]),
    ("C_d3d5", [
        (S + "AdminService.Powers", ["D3_Powers.lua"]),
        (S + "AdminService.Actions", ["D3_Actions.lua"]),
        (S + "AdminService", ["D3_AdminService.lua", "D3_11_AdminService.lua"]),
        (S + "AdminService.Audit", ["D3_11_Audit.lua"]),
        (S + "DataService.DataConfig", ["D3_11_DataConfig.lua"]),
        (S + "DataService.ProfileManager", ["D3_11_ProfileManager.lua"]),
        (S + "DataService", ["D3_11_DataService.lua"]),
        (S + "AdminService.Commands.craterig", ["D3_craterig.lua"]),
        (S + "AdminService.Commands.quest", ["D3_quest.lua"]),
        (S + "QuestService.QuestTracker", ["D3_QuestTracker.lua"]),
        (S + "CrateService", ["D3_CrateService.lua", "D5_CrateService.lua"]),
        ("ReplicatedStorage.Shared.Config.CrateConfig", ["D5_CrateConfig.lua"]),
        (S + "CrateService.CrateRoll", ["D5_CrateRoll.lua"]),
        (S + "CrateService.CrateCore", ["D5_CrateCore.lua"]),
        (T + "Crates.CrateAdmin.spec", ["D3_CrateAdminSpec.lua"]),
        (T + "Data.AdminRewards.spec", ["D3_AdminRewardsSpec.lua"]),
    ]),
    ("D_d4", [
        (S + "SecurityService.SuspicionModel", ["D4_SuspicionModel.lua"]),
    ] + [
        (r[:-4], ["D4_readers/" + r] + (["D4_SuspicionModelSpec.lua"] if r.startswith(T + "Security.SuspicionModel") else []))
        for r in READERS
    ]),
    ("E_mediums", [
        (S + "MatchService.MatchMachine", ["M12_MatchMachine.lua"]),
        (S + "BotService", ["M11_BotService.lua"]),
        (S + "MatchmakingService.MatchReconnect", ["M3_MatchReconnect.lua"]),
        (S + "MatchmakingService.MatchPlaceReceiver", ["M3_MatchPlaceReceiver.lua"]),
        (T + "Social.Teleport.spec", ["M3_TeleportSpec.lua"]),
        (S + "RankedService.ResultResolver", ["M15_ResultResolver.lua"]),
        (T + "Ranked.MatchResolution.spec", ["M15_MatchResolutionSpec.lua"]),
        (S + "MovementValidationService.MovementValidator", ["M21_MovementValidator.lua"]),
        (S + "ModeService", ["M26_ModeService.lua"]),
        ("ReplicatedStorage.Shared.Config.MatchConfig", ["M26_MatchConfig.lua"]),
        (S + "QuestService.QuestTracker", ["S17_QuestTracker.lua"]),
        ("ServerScriptService.Server.Bootstrap", ["S9_Bootstrap.lua"]),
        (S + "MatchmakingService.CustomLobbyCore", ["M8_CustomLobbyCore.lua"]),
        (S + "MatchmakingService.Launcher", ["M9_Launcher.lua"]),
        (S + "MatchmakingService.MatchVote", ["L40_MatchVote.lua"]),
        (S + "DataService", ["L16_DataService.lua"]),
        (S + "InventoryService.Inventory", ["L36_Inventory.lua"]),
    ]),
]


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


def table_body(text):
    start = text.index("return {") + len("return {")
    end = text.rindex("}")
    return text[start:end].strip("\n") + "\n"


def base_text(path):
    for d in ("pull", "tests"):
        p = os.path.join(ROOT, d, path + ".lua")
        if os.path.exists(p):
            return open(p, "rb").read().decode("utf-8")
    raise SystemExit("no base copy for " + path)


current = {}
finals = {}
for name, jobs in BATCHES:
    lines = [
        "local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()",
        "local APPLY = true",
        "local out = {}",
    ]
    if name == "D_d4":
        shared = base_text("ReplicatedStorage.Shared.Config.SecurityConfig")
        hk = open(os.path.join(HUNKS, "D4_SecurityConfigServer.lua"), encoding="utf-8").read()
        strs = long_strings(hk[hk.index("return {"):])
        src = shared
        for i in range(0, len(strs), 2):
            old, new = strs[i].replace(TAB, "\t"), strs[i + 1].replace(TAB, "\t")
            assert src.count(old) == 1, ("SecurityConfig", i)
            src = src.replace(old, new)
        want = checksum(src.encode("utf-8"))
        module_lines = [
            "-- the server SecurityConfig: the live Shared copy + its hunks (checksum-gated), created before any reader moves",
            "do",
            "\tlocal shared = H.resolve(\"ReplicatedStorage.Shared.Config.SecurityConfig\") :: any",
            f"\tassert(shared ~= nil and H.sum(shared.Source) == {checksum(shared.encode('utf-8'))}, \"Shared SecurityConfig changed\")",
            "\tassert(H.resolve(\"ServerScriptService.Server.Services.SecurityService.SecurityConfig\") == nil, \"server SecurityConfig already exists\")",
            "\tlocal src = shared.Source",
            "\tfor i, hk in {",
            table_body(hk).rstrip("\n"),
            "\t} do",
            "\t\tlocal old, new = H.tabs(hk[1]), H.tabs(hk[2])",
            "\t\tlocal a, b = string.find(src, old, 1, true)",
            "\t\tassert(a ~= nil and string.find(src, old, b + 1, true) == nil, \"SecurityConfig hunk \" .. i)",
            "\t\tsrc = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)",
            "\tend",
            f"\tassert(H.sum(src) == {want}, \"server SecurityConfig checksum \" .. H.sum(src))",
            "\ttable.insert(out, H.write(\"ServerScriptService.Server.Services.SecurityService\", \"SecurityConfig\", \"ModuleScript\", src, APPLY))",
            "\tif APPLY then",
            "\t\tlocal ok, err = pcall(require, H.resolve(\"ServerScriptService.Server.Services.SecurityService.SecurityConfig\") :: any)",
            "\t\tassert(ok, \"server SecurityConfig does not load: \" .. tostring(err))",
            "\tend",
            "end",
        ]
        print(f"{name}: server SecurityConfig {len(src.encode())} bytes {want}")
    else:
        module_lines = []
    lines.append("local jobs = {")
    for path, files in jobs:
        text = current.get(path) or base_text(path)
        before = checksum(text.encode("utf-8"))
        bodies = []
        for f in files:
            hk = open(os.path.join(HUNKS, f), encoding="utf-8").read()
            m = re.search(r"--\s*path:\s*(\S+)", hk)
            assert m and m.group(1) == path, (f, m and m.group(1), path)
            strs = long_strings(hk[hk.index("return {"):])
            for i in range(0, len(strs), 2):
                old, new = strs[i].replace(TAB, "\t"), strs[i + 1].replace(TAB, "\t")
                c = text.count(old)
                assert c == 1, (path, f, i // 2 + 1, c)
                text = text.replace(old, new)
            bodies.append(table_body(hk))
        after = checksum(text.encode("utf-8"))
        current[path] = text
        finals[path] = text
        lines.append(f"{{ \"{path}\", {before}, {after}, {{")
        for b in bodies:
            lines.append(b.rstrip("\n"))
        lines.append("} },")
        print(f"{name}: {path} {before} -> {after} ({len(text.encode())} bytes)")
    lines += [
        "}",
        "for _, j in jobs do",
        "\tlocal r = H.splice(j[1], j[2], j[4], false)",
        "\tlocal want = \"-> \" .. tostring(j[3])",
        "\tassert(string.sub(r, -#want) == want, \"unexpected: \" .. r)",
        "\tif not APPLY then table.insert(out, r) end",
        "end",
    ] + module_lines + [
        "if APPLY then",
        "\tfor _, j in jobs do",
        "\t\ttable.insert(out, H.splice(j[1], j[2], j[4], true))",
        "\tend",
        "end",
        "return table.concat(out, \"\\n\")",
    ]
    if name.startswith("_live"):
        continue
    chunk = "\n".join(lines) + "\n"
    with open(os.path.join(OUT, f"batch_{name}.lua"), "w", encoding="utf-8") as fh:
        fh.write(chunk)
    print(f"{name}: chunk {len(chunk.encode())} bytes")

bad = 0
for path, text in finals.items():
    p = os.path.join(ROOT, "after", path + ".lua")
    if not os.path.exists(p) or open(p, "rb").read() != text.encode("utf-8"):
        bad += 1
        print("MISMATCH with after/:", path)
print("final texts match after/:", bad == 0, f"({len(finals)} scripts)")
