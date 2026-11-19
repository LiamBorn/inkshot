# Round 7, client_ui_meta #36, second part: "Phone" was decided by screen height alone (< 500 px), so a short PC window
# got the phone layout. The attribute PhoneTouchOnly on the EquipViewV5 ModuleScript (unset = today) also asks for a
# touch-first screen (EquipViewV5.touchScreen: UserInputService.PreferredInput when the engine has it, else touch with no
# mouse). ForcePhone (specs) still wins.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV5"
TAG = "(audit 2026-11-14, round 7, client_ui_meta#36)"
HUNKS = [
    (
        "\t  * phones (under PhoneHeight px tall): per section (PhoneLayout), the slots bigger, the rest shifted right of them.\n",
        "\t  * phones (under PhoneHeight px tall): per section (PhoneLayout), the slots bigger, the rest shifted right of them.\n"
        "\t    " + TAG + " the ModuleScript's attribute PhoneTouchOnly (unset = height only):\n"
        "\t    a short screen is a phone only on a touch-first device (EquipViewV5.touchScreen), so a short PC window keeps PC.\n",
    ),
    (
        "function EquipViewV5._layout(self: any, force: boolean?)\n\tlocal size = self.Gui.AbsoluteSize\n"
        "\tlocal phone = size.Y > 1 and size.Y < EquipViewV5.PhoneHeight\n",
        "-- " + TAG + " a touch-first screen: UserInputService.PreferredInput when\n"
        "-- the engine has it, else touch with no mouse\n"
        "function EquipViewV5.touchScreen(): boolean\n"
        "\tlocal UserInputService = game:GetService(\"UserInputService\")\n"
        "\tlocal ok, preferred = pcall(function(): any\n"
        "\t\treturn (UserInputService :: any).PreferredInput\n"
        "\tend)\n"
        "\tif ok and typeof(preferred) == \"EnumItem\" then\n"
        "\t\treturn (preferred :: EnumItem).Name == \"Touch\"\n"
        "\tend\n"
        "\treturn UserInputService.TouchEnabled and not UserInputService.MouseEnabled\n"
        "end\n\n"
        "function EquipViewV5._layout(self: any, force: boolean?)\n\tlocal size = self.Gui.AbsoluteSize\n"
        "\tlocal phone = size.Y > 1 and size.Y < EquipViewV5.PhoneHeight\n"
        "\tif phone and script:GetAttribute(\"PhoneTouchOnly\") == true and not EquipViewV5.touchScreen() then\n"
        "\t\tphone = false -- " + TAG + " a short PC window keeps the PC layout\n"
        "\tend\n",
    ),
]
