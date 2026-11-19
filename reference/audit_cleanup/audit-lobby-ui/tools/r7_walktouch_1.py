# Round 7, client_ui_lobby #42, the lobby's touch stick: the attribute SafeInsets on the WalkTouch ModuleScript (unset =
# today) keeps the touch gui clear of a phone's notch and home bar (DeviceSafeInsets): JUMP's 0.905 / 0.7 spot is then
# inside the safe area (on an iPhone with the notch on the right it reached 35 px from the glass, inside the 59 pt band).
# The stick's base is placed in that gui's space (the touch's screen position minus the gui's AbsolutePosition). JUMP
# (92 px) and the base (140 px) are over 44 pt already, so no touch areas are needed here.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk.WalkTouch"
TAG = "(audit 2026-11-14, round 7, client_ui_lobby#42)"
HUNKS = [
    (
        "\twhole screen). Off = the 2026-10-12 behaviour (LobbyWalk claims the thumb from UserInputService).\n",
        "\twhole screen). Off = the 2026-10-12 behaviour (LobbyWalk claims the thumb from UserInputService).\n"
        "\t" + TAG + " the ModuleScript's attribute SafeInsets (unset = as before): the touch gui\n"
        "\tkeeps clear of a phone's notch and home bar (DeviceSafeInsets), so JUMP sits inside the safe area; the stick's base\n"
        "\tis placed in that gui's space. JUMP (92 px) and the base (140 px) are over 44 pt already.\n",
    ),
    (
        "\tgui.IgnoreGuiInset = true\n\tgui.DisplayOrder = T.DisplayOrder\n",
        "\tgui.IgnoreGuiInset = true\n"
        "\tlocal safe = script:GetAttribute(\"SafeInsets\") == true -- " + TAG + "\n"
        "\tif safe then\n"
        "\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets\n"
        "\tend\n"
        "\tgui.DisplayOrder = T.DisplayOrder\n",
    ),
    (
        "\t\tcentre = position\n\t\tbase.Position = UDim2.fromOffset(position.X, position.Y)\n",
        "\t\tcentre = position\n"
        "\t\tlocal at = if safe then position - gui.AbsolutePosition else position -- " + TAG + " the inset gui's space\n"
        "\t\tbase.Position = UDim2.fromOffset(at.X, at.Y)\n",
    ),
]
