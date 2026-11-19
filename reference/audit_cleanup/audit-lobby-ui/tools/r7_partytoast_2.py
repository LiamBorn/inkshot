# Round 7 fix-up (measured in Studio 04:4xZ): IgnoreGuiInset = true already gives a ScreenGui DeviceSafeInsets, so the
# toast was notch-safe; the header now says what SafeTouch really adds (the 44 pt areas; the no-lobby spot measured in
# the gui, not the whole viewport). GUI offsets are whole px (UDim2.fromOffset(122.2) = 122): hitBoxes rounds up.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast"
TAG = "(audit 2026-11-14, round 7, client_ui_lobby#42)"
HUNKS = [
    (
        "\t" + TAG + " the ModuleScript's attribute SafeTouch (unset = as before): the toast's\n"
        "\tgui keeps clear of a phone's notch and home bar (DeviceSafeInsets) and ACCEPT / DECLINE get invisible 44 pt touch\n"
        "\tareas on touch screens (PartyToast.hitBoxes); the no-lobby spot is measured in that gui.\n",
        "\t" + TAG + " the ModuleScript's attribute SafeTouch (unset = as before): ACCEPT /\n"
        "\tDECLINE get invisible 44 pt touch areas on touch screens (PartyToast.hitBoxes), and the no-lobby spot is measured\n"
        "\tin the toast's gui (the whole viewport overshot an inset gui's edge). The gui is notch-safe already: IgnoreGuiInset\n"
        "\t= true gives DeviceSafeInsets (SafeTouch sets it explicitly).\n",
    ),
    (
        "\tlocal need = 44 / math.max(k, 0.05)\n",
        "\tlocal need = math.ceil(44 / math.max(k, 0.05)) -- whole design px: GUI offsets are integers\n",
    ),
]
