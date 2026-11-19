# Round 7, client_ui_meta #24 (with r7_emotewheel_1): a tap on an option's 44 px touch area (Options[i].Hit, only with
# the EmoteWheel attribute TouchTargets on a touch screen) is the same pick as a tap on the option itself.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController"
TAG = "(audit 2026-11-14, round 7, client_ui_meta#24)"
HUNKS = [
    (
        "\t\tbutton.MouseLeave:Connect(function()\n\t\t\tif hover == index then\n\t\t\t\thover = nil\n\t\t\tend\n\t\tend)\n\tend\n\twheel = built\n",
        "\t\tbutton.MouseLeave:Connect(function()\n\t\t\tif hover == index then\n\t\t\t\thover = nil\n\t\t\tend\n\t\tend)\n"
        "\t\tlocal hit = option.Hit -- " + TAG + " the option's 44 px touch area: the same pick\n"
        "\t\tif hit ~= nil then\n"
        "\t\t\thit.Activated:Connect(function()\n"
        "\t\t\t\tif isOpen then\n"
        "\t\t\t\t\tEmoteController:Pick(index)\n"
        "\t\t\t\tend\n"
        "\t\t\tend)\n"
        "\t\tend\n"
        "\tend\n\twheel = built\n",
    ),
]
