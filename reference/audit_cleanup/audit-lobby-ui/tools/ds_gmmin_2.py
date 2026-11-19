# Dead specs (2026-11-13, lead's "Make it tested", DEAD_SPECS.md), on top of ov_spec_gamemodes_1:
# ServerStorage.Tests.Lobby.GamemodesMinimal.spec's baseGui() fallback Drafts.GamemodesScreen_V2 went live in the 10-19
# LobbyHUDNew swap and no script parks the screen under that name again. The live UI.GamemodesScreen stays and is what
# the spec binds today.
PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
HUNKS = [
    (
        "\tlive StarterGui.UI.GamemodesScreen, else Drafts.GamemodesScreen_V2) holding a `Minimal` frame (the live one, else",
        "\tlive StarterGui.UI.GamemodesScreen) holding a `Minimal` frame (the live one, else",
    ),
    (
        "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n"
        "\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_V2\") else nil\n"
        "\treturn if draft ~= nil and draft:IsA(\"ScreenGui\") then draft else nil\n"
        "end",
        "\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n"
        "\t-- script parks the screen under that name again\n"
        "\treturn nil\n"
        "end",
    ),
]
