#!/usr/bin/env python3
"""Draft R9G (round 8 C follow-up, soft-shutdown's note): ShutdownNotice's header said "No soft-shutdown teleport: that is a
decision for the user". Since round 8 C it is built, off (SoftShutdown.Config.Enabled, the soft-shutdown chat's
ShutdownChain / SoftShutdown). Comment only, no behaviour change. Base: after/ (1780619920; verified live before the push).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9g_noticeheader.py
"""

NAME = "R9G"

JOBS = [
    ("ServerScriptService.Server.Services.AdminService.ShutdownNotice", "after", [
        ("⇥No soft-shutdown teleport: that is a decision for the user.\n",
         "⇥(audit 2026-11-14, round 8 C) The soft-shutdown teleport (a lobby server sends its players to a fresh server of the\n"
         "⇥new version) is built behind SoftShutdown.Config.Enabled, OFF by default (ServerScriptService.Server.SoftShutdown, run\n"
         "⇥by ShutdownChain with Bootstrap's close reason). This notice is unchanged either way.\n"),
    ]),
]

NEW_MODULES: list = []
