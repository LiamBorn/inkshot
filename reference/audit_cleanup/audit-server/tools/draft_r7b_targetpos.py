#!/usr/bin/env python3
"""Draft R7B (round 5, server_match #45, the server half; audit-gameplay's item, its exact hunks from
audit-gameplay/round5/edits_peer/i_sm45_server.py): the two special request schemas stop accepting TargetPosition.

Nothing reads it (window C live scan, 2,027 scripts: only these two SpecialService schemas, audit-gameplay's Types.Net
and RemoteFuzz.spec) and no client sends it. SpecialService's validateUse / validateAction lose the field, and RemoteFuzz
loses its two TargetPosition cases in the same batch, so the fuzz spec never tests a field the schema no longer has.
audit-gameplay pushes the Types.Net half (types only) on its own. Pushed here, not by audit-gameplay, because
SpecialService is gated in audit-server's main rollback (103664036): this batch's undo runs before it.
Bases: SpecialService after/ (103664036), RemoteFuzz.spec pulled_w2/ (3152063161; same text in audit-hud-ui's later copy).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r7b_targetpos.py
"""

NAME = "R7B"

JOBS = [
    ("ServerScriptService.Server.Services.SpecialService", "after", [
        ("⇥AimDirection = Schema.optional(Schema.unitVector()),\n"
         "⇥TargetPosition = Schema.optional(Schema.vector3()),\n"
         "})\n",
         "⇥AimDirection = Schema.optional(Schema.unitVector()),\n"
         "⇥-- (audit 2026-11-13, server_match#45) TargetPosition dropped: never sent or read\n"
         "})\n"),
        ("⇥AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),\n"
         "⇥TargetPosition = Schema.optional(Schema.vector3()),\n"
         "})\n",
         "⇥AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),\n"
         "})\n"),
    ]),
    ("ServerStorage.Tests.QA.Integration.RemoteFuzz.spec", "pulled_w2", [
        ("⇥⇥⇥field(\"AimDirection\", \"unit\", Vector3.new(0, 0, -1), true),\n"
         "⇥⇥⇥field(\"TargetPosition\", \"vector\", Vector3.zero, true),\n",
         "⇥⇥⇥field(\"AimDirection\", \"unit\", Vector3.new(0, 0, -1), true),\n"),
        ("⇥⇥⇥field(\"AimDirection\", \"vector\", Vector3.new(0, 0, -1), true),\n"
         "⇥⇥⇥field(\"TargetPosition\", \"vector\", Vector3.zero, true),\n",
         "⇥⇥⇥field(\"AimDirection\", \"vector\", Vector3.new(0, 0, -1), true),\n"),
    ]),
]

NEW_MODULES: list = []
