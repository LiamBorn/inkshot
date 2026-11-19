#!/usr/bin/env python3
"""Draft R9I (round 8b): MovementPullBacks.spec pinned "bots: the hover is reported" (the validator's flight check on a bot).
With ValidationConfig.Movement.BotFastPath ON (R9H) a bot's flight check is skipped by design (its reports go nowhere), so
that case now sets the fast path off for the "before" behaviour and pins the fast path's: no report, no pull-back.
Base: r8/pull (2145092419, live; no batch since touched it).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9i_pullbackspec.py
"""

NAME = "R9I"
NOTE = "(audit 2026-11-14, round 8b: the bot validation fast path)"

JOBS = [
    ("ServerStorage.Tests.Audit.Server.MovementPullBacks.spec", "r8/pull", [
        ("⇥⇥⇥local bot, botReports = setup()\n"
         "⇥⇥⇥bot:SetServerDriven(ID, true, 0)\n"
         "⇥⇥⇥local botAt, botTime = run(bot, Id.KidGround, 10, 1, Vector3.zero, 0)\n"
         "⇥⇥⇥t.expect((hover(bot, botAt, botTime, 5))).toBeNil()\n"
         "⇥⇥⇥t.expect(count(botReports, \"Movement.Flight\")).toBeGreaterThanOrEqual(2)\n"
         "⇥⇥end)\n",
         "⇥⇥⇥local bot, botReports = setup()\n"
         "⇥⇥⇥bot:SetServerDriven(ID, true, 0)\n"
         f"⇥⇥⇥bot:SetBotFastPath(false) -- {NOTE} the validator as before it\n"
         "⇥⇥⇥local botAt, botTime = run(bot, Id.KidGround, 10, 1, Vector3.zero, 0)\n"
         "⇥⇥⇥t.expect((hover(bot, botAt, botTime, 5))).toBeNil()\n"
         "⇥⇥⇥t.expect(count(botReports, \"Movement.Flight\")).toBeGreaterThanOrEqual(2)\n"
         f"⇥⇥⇥-- {NOTE} on since round 8b: a bot's hover is neither reported nor pulled back\n"
         "⇥⇥⇥local fastBot, fastReports = setup()\n"
         "⇥⇥⇥fastBot:SetServerDriven(ID, true, 0)\n"
         "⇥⇥⇥fastBot:SetBotFastPath(true)\n"
         "⇥⇥⇥local fastAt, fastTime = run(fastBot, Id.KidGround, 10, 1, Vector3.zero, 0)\n"
         "⇥⇥⇥t.expect((hover(fastBot, fastAt, fastTime, 5))).toBeNil()\n"
         "⇥⇥⇥t.expect(count(fastReports, \"Movement.Flight\")).toBe(0)\n"
         "⇥⇥end)\n"),
    ]),
]

NEW_MODULES: list = []
