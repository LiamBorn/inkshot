# Skips re-read (2026-11-13, the lead after the final playtest): client_ui_lobby#39's range part. The range's BUY said
# "BUYING..." after every press, also when LobbyController's buy(entry) dropped the sending press (its 1 s purchase
# spacing, or a failed send) and the purchase went back to Idle: nothing was bought. Now a press that ends Idle plays the
# error cue and says the lobby's own spacing line ("Please wait a moment"); a sent one (Pending) still says BUYING...
# A hook without a Phase keeps today's BUYING... (LobbyController's TryOutHooks always carry it).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
HUNKS = [
    (
        "\t\tcurrentHud:Notice(\"BUYING...\")\n",
        "\t\t-- (2026-11-13, audit client_ui_lobby#39) BUYING... only for a buy that went out: the lobby drops a press inside\n"
        "\t\t-- its purchase spacing (or a failed send) back to Idle, and then the range says so instead\n"
        "\t\tlocal _, _, sent = readOwned()\n"
        "\t\tif sent ~= nil and sent.Phase == \"Idle\" then\n"
        "\t\t\tplayCue(\"UiError\")\n"
        "\t\t\tcurrentHud:Deny(\"Please wait a moment\")\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tcurrentHud:Notice(\"BUYING...\")\n",
    ),
]
