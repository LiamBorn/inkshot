#!/usr/bin/env python3
"""Draft R5G (round 4, found by the window's spec run): Rotation/MatchServerBoot read MatchmakingService's source for
`registry:Close(queueId, privateServerId)` inside the match server's BindToClose. R4F (window B, server_match#7) keys that
Close by the record's ReservedServerId (`key`, else the PrivateServerId), so the source line is now
`registry:Close(queueId, key)`: the spec looks for that. Same check, the new text.
"""

NAME = "R5G"

JOBS = [
    ("ServerStorage.Tests.Rotation.MatchServerBoot.spec", "r5/pulled", [
        ("⇥⇥⇥local close = string.find(source, \"registry:Close(queueId, privateServerId)\", bind, true)\n",
         "⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) keyed by the record's ReservedServerId (`key`), else the PrivateServerId\n"
         "⇥⇥⇥local close = string.find(source, \"registry:Close(queueId, key)\", bind, true)\n"),
    ]),
]

NEW_MODULES: list = []
