#!/usr/bin/env python3
"""Draft R9H (round 8b, the lead's A/B): ValidationConfig.Movement.BotFastPath ON (R9F's switch).

The 10v10 Team Deathmatch A/B on TestingMap (playtest_r8/RESULTS.md, Round 8b): MovementValidation fell from 1.42 to 0.62 ms per
frame at the same frame rate; bot movement per tick, kills, deaths, pathing and the base fence the same; the speed /
teleport reports about bots (sent to nobody) from 6 to 0. "Turn a switch ON only if it clearly cuts the cost and nothing
visible changes" (the lead, round 8b): it does. The spec's first case pinned the default (false): it now pins true.
Bases: r8/after9b (ValidationConfig 82580827, BotValidationFastPath.spec 289610013, both live since window 10).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9h_fastpathon.py
"""

NAME = "R9H"
NOTE = "(audit 2026-11-14, round 8b: the bot validation fast path)"

JOBS = [
    ("ServerScriptService.Server.Services.SecurityService.ValidationConfig", "r8/after9b", [
        ("⇥⇥BotFastPath = false,\n",
         f"⇥⇥-- {NOTE} ON after the 10v10 bot A/B (MovementValidation 1.42 -> 0.62 ms per\n"
         "⇥⇥-- frame, nothing visible changed: audit-server playtest_r8/RESULTS.md, row R8-9). false = the rollback.\n"
         "⇥⇥BotFastPath = true,\n"),
    ]),
    ("ServerStorage.Tests.Audit.Server.BotValidationFastPath.spec", "r8/after9b", [
        ("⇥⇥t.it(\"is off today; a validator copies the switch; SetBotFastPath sets it and nil restores it; the service wires it\", function()\n"
         "⇥⇥⇥t.expect(V.BotFastPath).toBe(false)\n"
         "⇥⇥⇥local validator: any = MovementValidator.new(function() end)\n"
         "⇥⇥⇥t.expect(validator._botFastPath).toBe(false)\n"
         "⇥⇥⇥validator:SetBotFastPath(true)\n"
         "⇥⇥⇥t.expect(validator._botFastPath).toBe(true)\n"
         "⇥⇥⇥validator:SetBotFastPath(nil)\n"
         "⇥⇥⇥t.expect(validator._botFastPath).toBe(false)\n",
         f"⇥⇥-- {NOTE} on since the round 8b A/B (row R8-9); false is the rollback\n"
         "⇥⇥t.it(\"is on; a validator copies the switch; SetBotFastPath sets it and nil restores it; the service wires it\", function()\n"
         "⇥⇥⇥t.expect(V.BotFastPath).toBe(true)\n"
         "⇥⇥⇥local validator: any = MovementValidator.new(function() end)\n"
         "⇥⇥⇥t.expect(validator._botFastPath).toBe(true)\n"
         "⇥⇥⇥validator:SetBotFastPath(false)\n"
         "⇥⇥⇥t.expect(validator._botFastPath).toBe(false)\n"
         "⇥⇥⇥validator:SetBotFastPath(nil)\n"
         "⇥⇥⇥t.expect(validator._botFastPath).toBe(true)\n"),
    ]),
]

NEW_MODULES: list = []
