# Remove Ranked (round 4): Lobby/GamemodesScreen.spec (the InkShot binder) follows the switch as the binder reads it
# (GamemodesModel.rankedShown): without ranked the Ranked card is hidden and unbound (no "Soon!"), shown again at Stop.
PATH = "ServerStorage.Tests.Lobby.GamemodesScreen.spec"
HUNKS = [
    (
        "local Model = require(Controllers.GamemodesController.GamemodesModel) :: any\n",
        "local Model = require(Controllers.GamemodesController.GamemodesModel) :: any\n"
        "-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false (as the model reads it): the binder hides the Ranked\n"
        "-- card and leaves it unbound; the cases expect what the live switch says\n"
        "local RANKED = type(Model.rankedShown) ~= \"function\" or Model.rankedShown()\n",
    ),
    (
        "\t\t\tlocal r = rig()\n"
        "\t\t\tController:Press(\"RankedCard\")\n"
        "\t\t\tt.expect(has(r.Calls, \"Soon RankedCard\")).toBe(true)\n",
        "\t\t\tlocal r = rig()\n"
        "\t\t\tif RANKED then\n"
        "\t\t\t\tController:Press(\"RankedCard\")\n"
        "\t\t\t\tt.expect(has(r.Calls, \"Soon RankedCard\")).toBe(true)\n"
        "\t\t\telse -- (2026-11-13, round 4, Remove Ranked) the Ranked card is hidden and not bound: nothing to press\n"
        "\t\t\t\tt.expect(Controller:Press(\"RankedCard\")).toBe(false)\n"
        "\t\t\t\tt.expect(has(r.Calls, \"Soon RankedCard\")).toBe(false)\n"
        "\t\t\t\tt.expect(card(r, \"RankedCard\").Visible).toBe(false)\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tbinder():SetHover(\"RankedCard\", true)\n",
        "\t\t\tbinder():SetHover(if RANKED then \"RankedCard\" else \"Squad4v4Card\", true) -- (round 4, Remove Ranked) a bound card\n",
    ),
]
