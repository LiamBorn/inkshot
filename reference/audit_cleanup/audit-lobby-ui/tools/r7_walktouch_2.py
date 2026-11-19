# Round 7 fix-up (measured in Studio 04:4xZ): IgnoreGuiInset = true already gives the touch gui DeviceSafeInsets, so JUMP
# was inside the safe area; the header now says what SafeInsets really changes (the stick's base in the gui's own space).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk.WalkTouch"
TAG = "(audit 2026-11-14, round 7, client_ui_lobby#42)"
HUNKS = [
    (
        "\t" + TAG + " the ModuleScript's attribute SafeInsets (unset = as before): the touch gui\n"
        "\tkeeps clear of a phone's notch and home bar (DeviceSafeInsets), so JUMP sits inside the safe area; the stick's base\n"
        "\tis placed in that gui's space. JUMP (92 px) and the base (140 px) are over 44 pt already.\n",
        "\t" + TAG + " the ModuleScript's attribute SafeInsets (unset = as before): the stick's\n"
        "\tbase is placed in the gui's own space (the touch position minus the gui's AbsolutePosition, as an input-to-gui\n"
        "\tconversion goes), which differs only where the gui does not start at the screen's corner. The gui is notch-safe\n"
        "\talready (IgnoreGuiInset = true gives DeviceSafeInsets; set explicitly with the switch), so JUMP is inside the safe\n"
        "\tarea either way. JUMP (92 px) and the base (140 px) are over 44 pt already.\n",
    ),
]
