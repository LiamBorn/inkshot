# The Gamemode Selector build's finder hunks (SWAP_IMPACT.md "Hunk B": B1 baseGui(), B2 frameSource(); asked by that
# session 22:1xZ; carried in audit-lobby-ui's Remove Ranked window): after the selector swap the spec finds the parked
# rollback Drafts.GamemodesScreen_Minimal (and its Minimal frame). No-ops before that swap.
PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
HUNKS = [
    (
        "\tlocal live = ui:FindFirstChild(\"GamemodesScreen\")\n"
        "\tif live ~= nil and live:IsA(\"ScreenGui\") then\n"
        "\t\treturn live\n"
        "\tend\n"
        "\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n"
        "\t-- script parks the screen under that name again\n"
        "\treturn nil\n",
        "\tlocal live = ui:FindFirstChild(\"GamemodesScreen\")\n"
        "\tif live ~= nil and live:IsA(\"ScreenGui\") and live:GetAttribute(\"Version\") ~= \"GamemodeSelector\" then\n"
        "\t\treturn live\n"
        "\tend\n"
        "\t-- (2026-11-13, Gamemode Selector swap; reference/gamemode_selector/build/specs/SWAP_IMPACT.md) the selector is live:\n"
        "\t-- today's gui (the InkShot board + the Minimal frame) is parked as Drafts.GamemodesScreen_Minimal, the rollback\n"
        "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n"
        "\tlocal parked = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_Minimal\") else nil\n"
        "\tif parked ~= nil and parked:IsA(\"ScreenGui\") then\n"
        "\t\treturn parked\n"
        "\tend\n"
        "\t-- (2026-11-13, audit dead specs) no other draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n"
        "\t-- script parks the screen under that name again\n"
        "\treturn nil\n",
    ),
    (
        "\tlocal live = find(ui, \"GamemodesScreen.Minimal\")\n"
        "\tif live ~= nil then\n"
        "\t\treturn live\n"
        "\tend\n"
        "\treturn find(ui, \"Drafts.LobbyMinimal.GamemodesScreen.Minimal\")\n",
        "\tlocal live = find(ui, \"GamemodesScreen.Minimal\")\n"
        "\tif live ~= nil then\n"
        "\t\treturn live\n"
        "\tend\n"
        "\t-- (2026-11-13, Gamemode Selector swap) the parked rollback's own frame\n"
        "\tlocal parked = find(ui, \"Drafts.GamemodesScreen_Minimal.Minimal\")\n"
        "\tif parked ~= nil then\n"
        "\t\treturn parked\n"
        "\tend\n"
        "\treturn find(ui, \"Drafts.LobbyMinimal.GamemodesScreen.Minimal\")\n",
    ),
]
