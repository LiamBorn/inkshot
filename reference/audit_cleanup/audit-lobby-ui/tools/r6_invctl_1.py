# Round 6 (ROUND6.md "audit-lobby-ui" 3), client_ui_meta#32 client half: audit-server's CrateResult now carries Balance
# (the opener's coins after a successful open, duplicate refunds included). The opening keeps it and hands it to the
# crate frame with its request; the frame's coin chip counts to it instead of the client-side sum (CrateOpenScreen).
# No Balance in the answer (an older server, its rollback) = the request has none = the chip as before.
# The refusal wording ("Couldn't open it. Nothing was spent") stays the user's (Flow, untouched).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#32)"
HUNKS = [
    (
        "\tHudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show\n}\n",
        "\tHudHidden: boolean, -- (HideLobbyHud) the lobby HUD went away for the show\n"
        "\tBalance: number?, -- " + TAG + " the server's coins after the open (CrateResult Balance)\n"
        "}\n",
    ),
    (
        "\t\tGems = state.Gems,\n\t\tActions = {\n",
        "\t\tGems = state.Gems,\n"
        "\t\tBalance = current.Balance, -- " + TAG + " nil = not in the answer\n"
        "\t\tActions = {\n",
    ),
    (
        "\tcurrent.WasShown = env.IsShown()\n\tif openFrame(current) then\n",
        "\tcurrent.WasShown = env.IsShown()\n"
        "\tlocal balance = data.Balance -- " + TAG + "\n"
        "\tcurrent.Balance = if type(balance) == \"number\" and balance == balance then balance else nil\n"
        "\tif openFrame(current) then\n",
    ),
]
