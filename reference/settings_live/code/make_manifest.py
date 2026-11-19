import json, os
def ck(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 2**32
    return h
SP = ["StarterPlayer", "StarterPlayerScripts", "Client", "Controllers"]
entries = [
    # (segments, name, newfile, beforefile or None (create), class)
    (["ReplicatedStorage", "Shared", "Config"], "SettingsConfig", "ReplicatedStorage.Shared.Config.SettingsConfig"),
    (["ReplicatedStorage", "Shared", "Types"], "Player", "ReplicatedStorage.Shared.Types.Player"),
    (["ReplicatedStorage", "Shared", "Config"], "CameraConfig", "ReplicatedStorage.Shared.Config.CameraConfig"),
    (SP + ["CameraController"], "FirstPerson", "CameraController.FirstPerson", "create"),
    (SP, "CameraController", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController"),
    (SP + ["CharacterVisualController"], "Puppet", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet"),
    (SP, "CharacterVisualController", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController"),
    (SP + ["UiScreens"], "ScreenPolicy", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenPolicy"),
    (SP + ["UIController", "Menus"], "Kit", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Kit"),
    (SP + ["UIController"], "Menus", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus"),
    (SP + ["UIController", "Menus", "Model"], "SettingsLayout", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.SettingsLayout"),
    (SP + ["UIController", "Menus", "Screens"], "SettingsClassic", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsClassic", "create"),
    (SP + ["UIController", "Menus", "Screens"], "SettingsDesigner", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsDesigner", "create"),
    (SP + ["UIController", "Menus", "Screens"], "Settings", "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.Settings"),
    (["ServerStorage", "Tests", "UIKit"], "UiScreens.spec", "ServerStorage.Tests.UIKit.UiScreens.spec"),
    (["ServerStorage", "Tests", "UIKit", "Integration"], "UiTemplatesLive.spec", "ServerStorage.Tests.UIKit.Integration.UiTemplatesLive.spec"),
    (["ServerStorage", "Tests", "UIKit"], "Contracts.spec", "ServerStorage.Tests.UIKit.Contracts.spec"),
    (["ServerStorage", "Tests", "InputCamera"], "Settings.spec", "ServerStorage.Tests.InputCamera.Settings.spec"),
]
out = []
for e in entries:
    seg, name, newf = e[0], e[1], e[2]
    create = len(e) > 3
    data = open("new/" + newf + ".lua", "rb").read()
    item = {"Parent": seg, "Name": name, "File": newf + ".lua", "New": ck(data), "Len": len(data), "Create": create}
    if not create:
        item["Before"] = ck(open("before/" + newf + ".lua", "rb").read())
    out.append(item)
json.dump(out, open("new/manifest.json", "w"), indent=1)
print(len(out), "entries")
for o in out: print(o["Name"], o.get("Before"), o["New"], o["Create"])
