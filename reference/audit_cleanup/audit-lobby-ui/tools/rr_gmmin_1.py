# Remove Ranked (round 4): GamemodesMinimal hides a saved frame's parts that GamemodesModel.Minimal no longer lists (the
# RANKED section, the Ranked row and the third phone tab while RankedConfig.Enabled = false); Press("Tab_<n>") only for
# the tabs it lists. Ranked was the last section: nothing above it moves.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesMinimal"
HUNKS = [
    (
        "function GamemodesMinimal.bind(gui: ScreenGui, actions: Actions): any\n"
        "\tlocal root = need(gui, GamemodesMinimal.RootName) :: Frame\n"
        "\tlocal r = GamemodesMinimal.refs(root)\n",
        "-- (2026-11-13, round 4, Remove Ranked) a saved frame's parts that M no longer lists (the RANKED section's label, the\n"
        "-- Ranked row and the third phone tab while RankedConfig.Enabled = false): nothing binds, places or wires them, so they\n"
        "-- are hidden here (gone, not greyed). Ranked was the last section: the rows above keep their places and the phone\n"
        "-- tab bar is laid out for the sections M lists.\n"
        "function GamemodesMinimal.hideUnlisted(r: Refs)\n"
        "\tlocal listed: { [string]: boolean } = {}\n"
        "\tfor _, s in M.Sections do\n"
        "\t\tlisted[\"Sec_\" .. s.Name] = true\n"
        "\tend\n"
        "\tfor _, mode in M.Modes do\n"
        "\t\tlisted[\"Row_\" .. mode.Card] = true\n"
        "\tend\n"
        "\tfor _, holder in { r.List, r.Rows } do\n"
        "\t\tfor _, child in holder:GetChildren() do\n"
        "\t\t\tlocal kind = string.sub(child.Name, 1, 4)\n"
        "\t\t\tif (kind == \"Sec_\" or kind == \"Row_\") and not listed[child.Name] and child:IsA(\"GuiObject\") then\n"
        "\t\t\t\tchild.Visible = false\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\tend\n"
        "\tfor _, child in r.Tabs:GetChildren() do\n"
        "\t\tlocal index = tonumber(string.match(child.Name, \"^Tab_(%d+)$\"))\n"
        "\t\tif index ~= nil and index > #M.Sections and child:IsA(\"GuiObject\") then\n"
        "\t\t\tchild.Visible = false\n"
        "\t\tend\n"
        "\tend\n"
        "end\n"
        "\n"
        "function GamemodesMinimal.bind(gui: ScreenGui, actions: Actions): any\n"
        "\tlocal root = need(gui, GamemodesMinimal.RootName) :: Frame\n"
        "\tlocal r = GamemodesMinimal.refs(root)\n"
        "\tGamemodesMinimal.hideUnlisted(r) -- (2026-11-13, round 4, Remove Ranked)\n",
    ),
    (
        "\t\tlocal tab = tonumber(string.match(name, \"^Tab_(%d)$\"))\n"
        "\t\tif tab ~= nil then\n",
        "\t\tlocal tab = tonumber(string.match(name, \"^Tab_(%d)$\"))\n"
        "\t\tif tab ~= nil and tab <= #M.Sections then -- (2026-11-13, round 4, Remove Ranked) only the tabs M lists\n",
    ),
]
