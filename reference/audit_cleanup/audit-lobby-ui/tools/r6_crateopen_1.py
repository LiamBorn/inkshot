# Round 6, client_ui_meta#32 client half: the summary's coin chip counts to the server's balance after the open when
# the answer had it (info.Balance: audit-server's CrateResult Balance, duplicate refunds included), else to the coins
# at the open + the refunds as before. Same picture whenever the old sum was right; the real balance when it was not.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController.CrateOpenScreen"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#32)"
HUNKS = [
    (
        "\t  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems? }; (re)starts the\n",
        "\t  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems?, Balance? }; (re)starts the\n",
    ),
    (
        "\t\tSessionId = if type(data.SessionId) == \"string\" then data.SessionId else nil,\n\t}\n",
        "\t\tSessionId = if type(data.SessionId) == \"string\" then data.SessionId else nil,\n"
        "\t\t-- " + TAG + " the server's coins after the open (nil = not in its answer)\n"
        "\t\tBalance = if type(info.Balance) == \"number\" and info.Balance == info.Balance then math.max(0, math.floor(info.Balance)) else nil,\n"
        "\t}\n",
    ),
    (
        "\tlocal refund = Model.refund(self._items)\n\tif refund > 0 then\n\t\tself._count:To(info.Coins + refund)\n\tend\n",
        "\tlocal refund = Model.refund(self._items)\n"
        "\t-- " + TAG + " the server's balance after the open when its answer had\n"
        "\t-- it, else the coins at the open + the refunds (a client-side sum) as before\n"
        "\tlocal balance = info.Balance\n"
        "\tif balance ~= nil then\n"
        "\t\tif balance ~= info.Coins then\n"
        "\t\t\tself._count:To(balance)\n"
        "\t\tend\n"
        "\telseif refund > 0 then\n"
        "\t\tself._count:To(info.Coins + refund)\n"
        "\tend\n",
    ),
]
