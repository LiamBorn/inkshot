#!/usr/bin/env python3
"""Draft R9B (round 8, ROUND8.md "A. audit-server" item 2): BotConfig.QuirkFixes ON (R6-4's switch, server_match #46).

The brief: A/B the switch in the 10v10 bot playtest (stuck bots, grenade spam, spawn-protected targets) and turn it ON if it is
clearly better and nothing breaks (the user's permission, 02:2xZ: "do everything that is left"). BotConfig is deep-frozen, so the
A/B is two Plays in one hold: today's value first, then this batch, then the same probe again. Kept only if the second Play is
better; else undo_R9B runs in the same window.
The spec's first case pinned the default (false): it now pins true. Bases: r6/after8 (BotConfig 1707721788, BotQuirks.spec
1759896333, both live since window E8).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9b_quirkson.py
"""

NAME = "R9B"
NOTE = "(audit 2026-11-14, round 8: server_match#46)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.BotConfig", "r6/after8", [
        ("⇥-- tactic modes already could). false (the default, today) = the bots as before. It changes how bots play.\n"
         "⇥QuirkFixes = false,\n",
         "⇥-- tactic modes already could). false = the bots as before (the rollback). It changes how bots play.\n"
         f"⇥-- {NOTE} ON after the 10v10 bot A/B on TestingMap (audit-server CHANGES.md, Round 8; the user's\n"
         "⇥-- go-ahead for what is left).\n"
         "⇥QuirkFixes = true,\n"),
    ]),
    ("ServerStorage.Tests.Audit.Server.BotQuirks.spec", "r6/after8", [
        ("⇥⇥t.it(\"are off today; BotService wires the switch (the throw gate, the brain's world flag)\", function()\n"
         "⇥⇥⇥t.expect(BotConfig.QuirkFixes).toBe(false)\n",
         f"⇥⇥-- {NOTE} on since round 8 (the 10v10 A/B); false is the rollback\n"
         "⇥⇥t.it(\"are on; BotService wires the switch (the throw gate, the brain's world flag)\", function()\n"
         "⇥⇥⇥t.expect(BotConfig.QuirkFixes).toBe(true)\n"),
    ]),
]

NEW_MODULES: list = []
