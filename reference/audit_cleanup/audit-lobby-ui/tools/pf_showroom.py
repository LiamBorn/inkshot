# client_ui_lobby#32, round 4 perf (2026-11-13): the grey room's step reads its settings and the lobby view without
# a new closure each frame (same calls, same pcalls). Look and behaviour identical.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"
HUNKS = [
    (
        "local function settingNumber(name: string, fallback: number): number\n"
        "\tlocal ok, value = pcall(function(): any\n"
        "\t\treturn SettingsController:GetValue(name)\n"
        "\tend)\n"
        "\treturn if ok and type(value) == \"number\" and value == value then value else fallback\n"
        "end\n",
        "-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the same read in the same pcall, made once instead of as a new\n"
        "-- closure on every call (the room's step reads two settings a frame)\n"
        "local function readSetting(name: string): any\n"
        "\treturn SettingsController:GetValue(name)\n"
        "end\n"
        "\n"
        "local function settingNumber(name: string, fallback: number): number\n"
        "\tlocal ok, value = pcall(readSetting, name)\n"
        "\treturn if ok and type(value) == \"number\" and value == value then value else fallback\n"
        "end\n",
    ),
    (
        "\tlocal emergencyClose: () -> ()\n"
        "\n"
        "\tlocal function stepRoom(dt: number)\n"
        "\t\tlocal current = frames\n"
        "\t\tif current == nil then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tif viewWasActive and deps.View ~= nil then\n"
        "\t\t\tlocal ok, active = pcall(function(): boolean\n"
        "\t\t\t\treturn deps.View:IsActive() == true\n"
        "\t\t\tend)\n",
        "\tlocal emergencyClose: () -> ()\n"
        "\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the lobby-view check made once (a new closure every frame\n"
        "\t-- before); the same call in the same pcall\n"
        "\tlocal function viewActive(): boolean\n"
        "\t\treturn deps.View:IsActive() == true\n"
        "\tend\n"
        "\n"
        "\tlocal function stepRoom(dt: number)\n"
        "\t\tlocal current = frames\n"
        "\t\tif current == nil then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tif viewWasActive and deps.View ~= nil then\n"
        "\t\t\tlocal ok, active = pcall(viewActive)\n",
    ),
]
