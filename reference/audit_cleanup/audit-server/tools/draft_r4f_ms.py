#!/usr/bin/env python3
"""Draft R4F (round 4, server_match#7, with R4B): MatchmakingService's two arcade-entry keys follow the record's
ReservedServerId when it has one (the GUID the lobby listed the open-match entry under; in the ReservedServerId flow this
server's PrivateServerId may not be that GUID), else the PrivateServerId as before. In the default "AccessCode" flow
record.ReservedServerId is nil, so nothing changes. Base: R4D's MatchmakingService (staged_r4d, pushed before this).
Hunks by the R4B drafting agent (scratchpad r4b/ms_hunks.py), checked against that base here.
"""
import importlib.util, os

NAME = "R4F"
_spec = importlib.util.spec_from_file_location(
    "ms_hunks", "/private/tmp/claude-501/-Users-liamsantos-Roblox-Splatoon/933a5989-e70f-4325-a4b1-a40ffe02880c/scratchpad/r4b/ms_hunks.py")
_m = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_m)  # type: ignore

JOBS = [("ServerScriptService.Server.Services.MatchmakingService", "staged_r4d", list(_m.MS_HUNKS))]
NEW_MODULES: list = []
