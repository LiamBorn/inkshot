# Round 6, client_ui_meta#32 client half (with r6_invctl_1 / r6_crateopen_1): the frame's Begin info carries the
# request's Balance (InventoryController's, from audit-server's CrateResult); nil when the answer had none.
# Applied on top of r6_cratectl_1 (after_r6).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#32)"
HUNKS = [
    (
        "\t      Coins, Gems?, Actions = { Done: () -> (), Again: (n) -> (boolean, string?) } }\n",
        "\t      Coins, Gems?, Balance?, Actions = { Done: () -> (), Again: (n) -> (boolean, string?) } }\n"
        "\t      " + TAG + " Balance: the server's coins after the open, handed to the frame\n",
    ),
    (
        "\t\tCoins = request.Coins,\n\t\tGems = request.Gems,\n\t}\nend\n",
        "\t\tCoins = request.Coins,\n\t\tGems = request.Gems,\n"
        "\t\tBalance = request.Balance, -- " + TAG + " nil = not in the server's answer\n"
        "\t}\nend\n",
    ),
]
