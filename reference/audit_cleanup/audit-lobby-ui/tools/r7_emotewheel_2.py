# Round 7 fix-up (measured in Studio 04:4xZ): GUI offsets are whole px (20.7 became 20, a 43.3 px area); hitExtra rounds up.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController.EmoteWheel"
TAG = "(audit 2026-11-14, round 7, client_ui_meta#24)"
HUNKS = [
    (
        "\treturn Vector2.new(math.max(0, 44 - W.OptionWidth * f), math.max(0, 44 - W.OptionHeight * f))\n",
        "\t-- rounded up: GUI offsets are whole px\n"
        "\treturn Vector2.new(math.ceil(math.max(0, 44 - W.OptionWidth * f)), math.ceil(math.max(0, 44 - W.OptionHeight * f)))\n",
    ),
]
