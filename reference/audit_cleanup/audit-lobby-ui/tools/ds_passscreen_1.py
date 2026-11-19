# Dead specs (2026-11-13, lead's "Make it tested", DEAD_SPECS.md): ServerStorage.Tests.Lobby.PassScreen.spec's last
# resort Drafts.PassScreen_V2 went live in the 10-19 LobbyHUDNew swap and no script parks the screen under that name
# again (the LobbyHUDNew rollback leaves the Pass screen live; the Missions swap parks it as Drafts.PassScreen_QuestsPass).
# The live branch (Version QuestsPass) and Drafts.PassScreen_QuestsPass stay; only the dead name goes. Nothing it finds
# today changes (the spec binds Drafts.PassScreen_QuestsPass).
PATH = "ServerStorage.Tests.Lobby.PassScreen.spec"
HUNKS = [
    (
        "\t    Drafts.PassScreen_V2. ScreenGui settings and gui attributes, the parts (BackBtn, Version, Backdrop, Heading,",
        "\t    Drafts.PassScreen_QuestsPass. ScreenGui settings, gui attributes, parts (BackBtn, Version, Backdrop, Heading,",
    ),
    (
        "\t-- Drafts.PassScreen_QuestsPass (the swap's rollback); Drafts.PassScreen_V2 stays the last resort\n"
        "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n"
        "\tlocal draft = if drafts ~= nil then (drafts:FindFirstChild(\"PassScreen_QuestsPass\") or drafts:FindFirstChild(\"PassScreen_V2\")) else nil",
        "\t-- Drafts.PassScreen_QuestsPass (the swap's rollback). (2026-11-13, audit dead specs) the old last resort,\n"
        "\t-- Drafts.PassScreen_V2, went live in the 10-19 swap and nothing parks it under that name again: dropped\n"
        "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n"
        "\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"PassScreen_QuestsPass\") else nil",
    ),
    (
        "t.skip(\"Lobby/PassScreen (no QuestsPass screen: neither Drafts.PassScreen_QuestsPass nor Drafts.PassScreen_V2)\", function() end)",
        "t.skip(\"Lobby/PassScreen (no QuestsPass screen, live or Drafts.PassScreen_QuestsPass)\", function() end)",
    ),
]
