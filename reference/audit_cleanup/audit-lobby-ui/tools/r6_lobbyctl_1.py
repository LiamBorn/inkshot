# Round 6 (ROUND6.md "audit-lobby-ui" 4), client_ui_lobby#26: the lobby (screen, keys, SPAWN) started only after five
# screen waits in a row (LobbyScreen, WeaponsScreen, WeaponShopScreen, then the bundle card and the showroom HUD);
# UiScreens binds its templates A-Z one per frame, so on a slow client the W screens came last and held the lobby.
# StartEarly (an attribute on the LobbyController ModuleScript; unset / false = today's order) starts the lobby once
# LobbyScreen is bound: the other four are waited for and bound in their own thread behind it, each one bound after
# the start through catchUp (the late-screen path the 55 s boot already uses: refreshes, the flow's screen shown
# again), then the showroom's card / HUD / gift picker / lobby entry, then the tracker's Watch for any still late.
# No LobbyScreen in time = today's order (no second wait). Base: the live source = the Gamemode Selector's after-copy
# (146966 / 1998940116): ROLLBACK ORDER rollback_r6 (this) -> the Gamemode Selector's -> audit-lobby-ui rollback.lua.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"
TAG = "(audit 2026-11-14, round 6, client_ui_lobby#26)"
HUNKS = [
    (
        "\tlocal guis: { [string]: ScreenGui } = {}\n\tfor _, name in order do\n\t\tlocal gui = tracker:Wait(name)\n",
        "\tlocal guis: { [string]: ScreenGui } = {}\n"
        "\tfor i, name in order do\n"
        "\t\t-- " + TAG + " StartEarly (this ModuleScript's attribute; unset = the order\n"
        "\t\t-- above): the lobby starts once LobbyScreen is bound; the rest are waited for and bound behind it in their own\n"
        "\t\t-- thread, each one bound after the start through catchUp (the late-screen path), so a slow Weapons / shop / card\n"
        "\t\t-- / HUD bind no longer holds SPAWN and the keys. Without a LobbyScreen in time: the order above.\n"
        "\t\tif i == 2 and guis[order[1]] ~= nil and script:GetAttribute(\"StartEarly\") == true then\n"
        "\t\t\tlocal lobbyGui = guis[order[1]]\n"
        "\t\t\tbinders[order[1]](lobbyGui)\n"
        "\t\t\ttask.spawn(function()\n"
        "\t\t\t\tfor k = 2, #order do\n"
        "\t\t\t\t\tlocal rest = order[k]\n"
        "\t\t\t\t\tlocal restGui = tracker:Wait(rest)\n"
        "\t\t\t\t\tif restGui ~= nil then\n"
        "\t\t\t\t\t\tbinders[rest](restGui)\n"
        "\t\t\t\t\t\tif started then\n"
        "\t\t\t\t\t\t\tcatchUp(rest, restGui)\n"
        "\t\t\t\t\t\tend\n"
        "\t\t\t\t\tend\n"
        "\t\t\t\tend\n"
        "\t\t\t\tbindShowroomScreens(tracker, lobbyGui, binders) -- (weapon showroom)\n"
        "\t\t\t\tif started then\n"
        "\t\t\t\t\trefreshScreens()\n"
        "\t\t\t\t\trefreshDevice()\n"
        "\t\t\t\tend\n"
        "\t\t\t\ttracker:Watch()\n"
        "\t\t\t\tfor _, late in tracker:GetLate() do\n"
        "\t\t\t\t\tlog:Warn(\"%s is not bound yet (UiScreens is still binding); it binds when it appears\", late)\n"
        "\t\t\t\tend\n"
        "\t\t\t\tlog:Info(\"lobby screens bound behind the early start (StartEarly)\")\n"
        "\t\t\tend)\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal gui = tracker:Wait(name)\n",
    ),
]
