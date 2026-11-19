# Round 7, client_ui_meta #8 (the lobby screens): PassScreen is the only lobby screen with ScreenInsets = None (24 of 27
# use DeviceSafeInsets), and its phone layout puts DAILY / RESET / BACK 14 units from the screen's left edge, under a
# landscape phone's notch. The attribute SafeInsets on the Missions ModuleScript (unset = the template's None) sets the
# bound PassScreen to DeviceSafeInsets, like the other lobby screens: the whole screen (its dark panel too) then sits
# inside the safe area. The template is not touched.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
TAG = "(audit 2026-11-14, round 7, client_ui_meta#8)"
HUNKS = [
    (
        "\tAPI (PassController binds it lazily when the gui has a Missions frame; specs too)\n",
        "\t" + TAG + " the ModuleScript's attribute SafeInsets (unset = the template's None): bind\n"
        "\tsets the PassScreen to DeviceSafeInsets, as the other lobby screens are, so its phone layout's DAILY / RESET / BACK\n"
        "\tsit 14 units from the safe edge, not under a notch.\n\n"
        "\tAPI (PassController binds it lazily when the gui has a Missions frame; specs too)\n",
    ),
    (
        "function Missions.bind(gui: ScreenGui, actions: any): any\n\tlocal root = gui:FindFirstChild(\"Missions\")\n",
        "function Missions.bind(gui: ScreenGui, actions: any): any\n"
        "\tif script:GetAttribute(\"SafeInsets\") == true then\n"
        "\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- " + TAG + "\n"
        "\tend\n"
        "\tlocal root = gui:FindFirstChild(\"Missions\")\n",
    ),
]
