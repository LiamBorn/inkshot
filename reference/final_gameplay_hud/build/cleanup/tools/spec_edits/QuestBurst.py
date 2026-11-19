import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Quests.QuestBurst.spec"
EDITS = [
    ("replace", C["V1_REQ"], ""),
    ("replace", C["V1_LIVE"], C["LIVE"]),
]
