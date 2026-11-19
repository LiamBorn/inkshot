# Remove Ranked (round 4): the InkShot Gamemodes binder (the "InkShotGamemodes" design, today a rollback) hides its Ranked
# card and leaves it unbound while RankedConfig.Enabled = false (GamemodesModel.rankedShown); Destroy shows it again.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesScreen"
HUNKS = [
    (
        "\tlocal join: Card? = nil\n"
        "\tfor index, spec in Model.Cards do\n"
        "\t\tlocal button = need(screen, spec.Section .. \".\" .. spec.Name, \"GuiButton\") :: GuiButton\n",
        "\tlocal join: Card? = nil\n"
        "\t-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false: the Ranked card is hidden and not bound (gone,\n"
        "\t-- not greyed; the template keeps its place, so no other card moves); Destroy shows it again\n"
        "\tlocal rankedShown = type((Model :: any).rankedShown) ~= \"function\" or (Model :: any).rankedShown()\n"
        "\tlocal hiddenRanked: GuiButton? = nil\n"
        "\tfor index, spec in Model.Cards do\n"
        "\t\tlocal button = need(screen, spec.Section .. \".\" .. spec.Name, \"GuiButton\") :: GuiButton\n"
        "\t\tif spec.ModeId == \"Ranked\" and not rankedShown then\n"
        "\t\t\tbutton.Visible = false\n"
        "\t\t\thiddenRanked = button\n"
        "\t\t\tcontinue\n"
        "\t\tend\n",
    ),
    (
        "\t\tspray:Destroy()\n\t\tring:Destroy()\n\t\tlayer:Destroy()\n",
        "\t\tspray:Destroy()\n\t\tring:Destroy()\n\t\tlayer:Destroy()\n"
        "\t\tif hiddenRanked ~= nil then -- (2026-11-13, round 4, Remove Ranked) the gui as it was\n"
        "\t\t\thiddenRanked.Visible = true\n"
        "\t\tend\n",
    ),
]
