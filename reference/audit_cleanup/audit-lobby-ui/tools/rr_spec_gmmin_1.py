# Remove Ranked (round 4): Lobby/GamemodesMinimal.spec follows RankedConfig.Enabled (RANKED): without it there is no Ranked
# row, RANKED section or third phone tab, RB stops at Duels, and nothing can select or queue ranked. Plus one case that
# pins GamemodesMinimal.hideUnlisted on a saved frame whatever the switch says.
PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
HUNKS = [
    (
        "local ORDER = { \"CaptureTheFlagCard\", \"TeamDeathmatchCard\", \"FreeForAllCard\", \"Duel1v1Card\", \"Duo2v2Card\", \"Trio3v3Card\", \"Squad4v4Card\", \"RankedCard\" }\n",
        "local ORDER = { \"CaptureTheFlagCard\", \"TeamDeathmatchCard\", \"FreeForAllCard\", \"Duel1v1Card\", \"Duo2v2Card\", \"Trio3v3Card\", \"Squad4v4Card\", \"RankedCard\" }\n"
        "-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false takes the Ranked row, the RANKED section and its\n"
        "-- phone tab off the screen: the cases expect what the live switch says (RANKED false = what players see while it's off)\n"
        "local RANKED = (require(ReplicatedStorage.Shared.Config.RankedConfig) :: any).Enabled ~= false\n"
        "if not RANKED then\n"
        "\t(QUEUES :: any).RankedCard = nil\n"
        "\ttable.remove(ORDER, table.find(ORDER, \"RankedCard\") :: number)\n"
        "end\n"
        "local LAST_TAB = if RANKED then \"Tab_3\" else \"Tab_2\"\n",
    ),
    (
        "\t\t\t\t\t\"Content.List.Tabs.Tab_3\", \"Content.List.Sec_Duels.Sub\" } do\n",
        "\t\t\t\t\t\"Content.List.Tabs.\" .. LAST_TAB, \"Content.List.Sec_Duels.Sub\" } do -- (round 4, Remove Ranked) the last tab M lists\n",
    ),
    (
        "\t\t\tlocal _, back = Kit.size(refs.Row.TeamDeathmatchCard)\n"
        "\t\t\tt.expect(back).toBe(76)\n"
        "\t\tend)\n",
        "\t\t\tlocal _, back = Kit.size(refs.Row.TeamDeathmatchCard)\n"
        "\t\t\tt.expect(back).toBe(76)\n"
        "\t\tend)\n"
        "\n"
        "\t\t-- (2026-11-13, round 4, Remove Ranked)\n"
        "\t\tt.it(\"hides a saved frame's parts the model no longer lists; RANKED follows RankedConfig.Enabled\", function()\n"
        "\t\t\tlocal folder = Instance.new(\"Folder\")\n"
        "\t\t\tfolder.Name = FOLDER\n"
        "\t\t\tfolder.Archivable = false\n"
        "\t\t\tfolder.Parent = ServerStorage\n"
        "\t\t\tlocal root = Minimal.build(folder)\n"
        "\t\t\tlocal refs = Minimal.refs(root)\n"
        "\t\t\t-- parts a saved frame keeps after the model stops listing them (as the live frame keeps the RANKED ones)\n"
        "\t\t\tlocal retired: { GuiObject } = {}\n"
        "\t\t\tfor _, made in { { \"Frame\", \"Sec_Retired\", refs.List }, { \"TextButton\", \"Row_RetiredCard\", refs.Rows }, { \"TextButton\", \"Tab_9\", refs.Tabs } } do\n"
        "\t\t\t\tlocal part = Instance.new(made[1]) :: GuiObject\n"
        "\t\t\t\tpart.Name = made[2]\n"
        "\t\t\t\tpart.Parent = made[3]\n"
        "\t\t\t\ttable.insert(retired, part)\n"
        "\t\t\tend\n"
        "\t\t\tlocal listed = { refs.Row.TeamDeathmatchCard, refs.Row.Squad4v4Card, find(refs.List, \"Sec_Arcade\"), find(refs.Tabs, \"Tab_1\"), find(refs.Tabs, \"Tab_2\") }\n"
        "\t\t\tlocal before = {}\n"
        "\t\t\tfor i, part in listed do\n"
        "\t\t\t\tbefore[i] = part.Visible\n"
        "\t\t\tend\n"
        "\t\t\tMinimal.hideUnlisted(refs)\n"
        "\t\t\tfor _, part in retired do\n"
        "\t\t\t\tt.expect(part.Visible).toBe(false)\n"
        "\t\t\tend\n"
        "\t\t\tfor i, part in listed do\n"
        "\t\t\t\tt.expect(part.Visible).toBe(before[i])\n"
        "\t\t\tend\n"
        "\t\t\t-- the live switch: the RANKED section, the Ranked row and the third tab are built only while it is on\n"
        "\t\t\tt.expect(Model.rankedShown()).toBe(RANKED)\n"
        "\t\t\tt.expect(Model.minimalMode(\"RankedCard\") ~= nil).toBe(RANKED)\n"
        "\t\t\tt.expect(#Model.Minimal.Sections).toBe(if RANKED then 3 else 2)\n"
        "\t\t\tt.expect(find(refs.Rows, \"Row_RankedCard\") ~= nil).toBe(RANKED)\n"
        "\t\t\tt.expect(find(refs.List, \"Sec_Ranked\") ~= nil).toBe(RANKED)\n"
        "\t\t\tt.expect(find(refs.Tabs, \"Tab_3\") ~= nil).toBe(RANKED)\n"
        "\t\tend)\n",
    ),
    (
        "\t\t\tt.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ \"Locked\", \"Locked \" .. DOT .. \" level \" .. rankedLevel, \"Disabled\" })\n",
        "\t\t\tif RANKED then\n"
        "\t\t\t\tt.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ \"Locked\", \"Locked \" .. DOT .. \" level \" .. rankedLevel, \"Disabled\" })\n"
        "\t\t\telse -- (2026-11-13, round 4, Remove Ranked) no Ranked mode: the default card's action (here its search)\n"
        "\t\t\t\tt.expect({ a.Card, a.Key }).toEqual({ \"TeamDeathmatchCard\", \"Searching\" })\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tt.expect(Model.sectionStep(\"Duo2v2Card\", 1)).toBe(\"RankedCard\")\n"
        "\t\t\tt.expect(Model.sectionStep(\"RankedCard\", 1)).toBe(\"RankedCard\")\n",
        "\t\t\t-- (2026-11-13, round 4, Remove Ranked) without the RANKED section, Duels is the last one\n"
        "\t\t\tt.expect(Model.sectionStep(\"Duo2v2Card\", 1)).toBe(if RANKED then \"RankedCard\" else \"Duo2v2Card\")\n"
        "\t\t\tif RANKED then\n"
        "\t\t\t\tt.expect(Model.sectionStep(\"RankedCard\", 1)).toBe(\"RankedCard\")\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tController:Press(\"Row_RankedCard\")\n"
        "\t\t\tsteps(r, 0.2)\n"
        "\t\t\tv = view()\n"
        "\t\t\tt.expect(v.Body.Lock).toBe(true)\n"
        "\t\t\tt.expect(v.Body.LockSub).toBe((Model.levelLine(23))) -- (2026-11-13, overnight decision) the level owner's line\n"
        "\t\t\tt.expect(v.Action.Primary).toBe(\"Locked \" .. DOT .. \" level \" .. Model.Minimal.RankedLevel)\n"
        "\t\t\tt.expect(v.Action.PrimaryKind).toBe(\"Disabled\")\n",
        "\t\t\tif RANKED then\n"
        "\t\t\t\tController:Press(\"Row_RankedCard\")\n"
        "\t\t\t\tsteps(r, 0.2)\n"
        "\t\t\t\tv = view()\n"
        "\t\t\t\tt.expect(v.Body.Lock).toBe(true)\n"
        "\t\t\t\tt.expect(v.Body.LockSub).toBe((Model.levelLine(23))) -- (2026-11-13, overnight decision) the level owner's line\n"
        "\t\t\t\tt.expect(v.Action.Primary).toBe(\"Locked \" .. DOT .. \" level \" .. Model.Minimal.RankedLevel)\n"
        "\t\t\t\tt.expect(v.Action.PrimaryKind).toBe(\"Disabled\")\n"
        "\t\t\telse -- (2026-11-13, round 4, Remove Ranked) no Ranked row to press; a saved frame's one stays hidden\n"
        "\t\t\t\tt.expect(Controller:Press(\"Row_RankedCard\")).toBe(false)\n"
        "\t\t\t\tt.expect(view().Selected).toBe(\"Duo2v2Card\")\n"
        "\t\t\t\tfor _, path in { \"Rows.Row_RankedCard\", \"Sec_Ranked\", \"Tabs.Tab_3\" } do\n"
        "\t\t\t\t\tlocal part = find(r.Gui, \"Minimal.Canvas.Shell.Content.List.\" .. path)\n"
        "\t\t\t\t\tt.expect(part == nil or part.Visible == false).toBe(true)\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tController:Press(\"Row_RankedCard\")\n"
        "\t\t\tController:Press(\"Play\")\n"
        "\t\t\tbinder():Key(\"Play\")\n"
        "\t\t\tt.expect(has(r.Calls, \"Join QuickTeamDeathmatch\")).toBe(false)\n"
        "\t\t\tt.expect(#r.Calls).toBe(0)\n",
        "\t\t\tif RANKED then\n"
        "\t\t\t\tController:Press(\"Row_RankedCard\")\n"
        "\t\t\t\tController:Press(\"Play\")\n"
        "\t\t\t\tbinder():Key(\"Play\")\n"
        "\t\t\t\tt.expect(has(r.Calls, \"Join QuickTeamDeathmatch\")).toBe(false)\n"
        "\t\t\t\tt.expect(#r.Calls).toBe(0)\n"
        "\t\t\telse -- (2026-11-13, round 4, Remove Ranked) no Ranked row to select, so nothing can queue ranked\n"
        "\t\t\t\tt.expect(Controller:Press(\"Row_RankedCard\")).toBe(false)\n"
        "\t\t\t\tt.expect(view().Selected).toBe(\"TeamDeathmatchCard\")\n"
        "\t\t\t\tt.expect(#r.Calls).toBe(0)\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tb:Key(\"Next\")\n"
        "\t\t\tt.expect(view().Selected).toBe(\"RankedCard\")\n"
        "\t\t\tb:Key(\"Prev\")\n"
        "\t\t\tt.expect(view().Selected).toBe(\"Duel1v1Card\")\n",
        "\t\t\tb:Key(\"Next\")\n"
        "\t\t\t-- (2026-11-13, round 4, Remove Ranked) without the RANKED section, Duels is the last one: RB stays put\n"
        "\t\t\tt.expect(view().Selected).toBe(if RANKED then \"RankedCard\" else \"Duel1v1Card\")\n"
        "\t\t\tif RANKED then\n"
        "\t\t\t\tb:Key(\"Prev\")\n"
        "\t\t\t\tt.expect(view().Selected).toBe(\"Duel1v1Card\")\n"
        "\t\t\tend\n",
    ),
]
