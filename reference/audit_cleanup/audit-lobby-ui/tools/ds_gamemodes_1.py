# Dead specs (2026-11-13, lead's "Make it tested", DEAD_SPECS.md): ServerStorage.Tests.Lobby.GamemodesScreen.spec's
# fallback Drafts.GamemodesScreen_V2 went live in the 10-19 LobbyHUDNew swap and no script parks the screen under that
# name again (the LobbyHUDNew rollback leaves the Gamemodes screen live; Drafts.GamemodesScreen_PreMatchmaking is the
# older pre-matchmaking design, which this matchmaking-era spec would fail on, so it is not a repoint target). The live
# branch (Version InkShotGamemodes) stays and is what the spec binds today.
PATH = "ServerStorage.Tests.Lobby.GamemodesScreen.spec"
HUNKS = [
    (
        "\t\"InkShotGamemodes\", else Drafts.GamemodesScreen_V2) parked in ServerStorage, with a fake environment (fake",
        "\t\"InkShotGamemodes\") parked in ServerStorage, with a fake environment (fake",
    ),
    (
        "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n"
        "\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_V2\") else nil\n"
        "\treturn if draft ~= nil and draft:IsA(\"ScreenGui\") then draft else nil\n"
        "end",
        "\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n"
        "\t-- script parks the screen under that name again (Drafts.GamemodesScreen_PreMatchmaking is the older design)\n"
        "\treturn nil\n"
        "end",
    ),
]
