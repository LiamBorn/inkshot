"""Checksums ((h*31+byte) mod 2^32) and the push manifest for the quest banner build. Run from code/."""
import json, os, sys

def ck(path):
    h = 0
    for b in open(path, "rb").read():
        h = (h * 31 + b) % 2**32
    return h

C = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers"
ENTRIES = [
    # (short, live path, kind) kind: "edit" (old checksum from before/), "new" (created), "spec-new"
    ("QuestEvents", C + ".QuestController.QuestEvents", "edit"),
    ("QuestToast", C + ".QuestController.QuestToast", "new"),
    ("QuestController", C + ".QuestController", "edit"),
    ("HudCallouts", C + ".UIController.MatchHud.Screens.HudCallouts", "edit"),
    ("Keys", "game.ReplicatedStorage.Shared.Types.Keys", "edit"),
    ("ScreenPolicy", C + ".UiScreens.ScreenPolicy", "edit"),
    ("UiScreensSpec", "game.ServerStorage.Tests.UIKit/UiScreens.spec", "edit"),
    ("ContractsSpec", "game.ServerStorage.Tests.UIKit/Contracts.spec", "edit"),
    ("UiTemplatesLiveSpec", "game.ServerStorage.Tests.UIKit.Integration/UiTemplatesLive.spec", "edit"),
    ("QuestToastSpec", "game.ServerStorage.Tests.Quests/QuestToast.spec", "spec-new"),
]
manifest = []
for short, path, kind in ENTRIES:
    new = os.path.join("new", short + ".lua")
    entry = {"Short": short, "Path": path, "Kind": kind, "New": ck(new), "Bytes": os.path.getsize(new)}
    if kind == "edit":
        entry["Old"] = ck(os.path.join("before", short + ".lua"))
    manifest.append(entry)
json.dump(manifest, open(os.path.join("new", "manifest.json"), "w"), indent=1)
for e in manifest:
    print(f'{e["Short"]:22s} {e["Kind"]:9s} old={e.get("Old", "-")!s:>11s} new={e["New"]:>11d} bytes={e["Bytes"]}')
