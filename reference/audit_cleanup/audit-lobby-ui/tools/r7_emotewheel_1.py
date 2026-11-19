# Round 7, client_ui_meta #24: the emote wheel's six options draw at ~55 x 23 px on a phone (150 x 64 design px x the
# board's factor), under the 44 px tap minimum. The attribute TouchTargets on the EmoteWheel ModuleScript (unset = today)
# gives each option, on a touch screen, an invisible "Hit" button over it that is at least 44 px each way
# (EmoteWheel.hitExtra; Resize keeps it so), the same pick as a tap on the option (EmoteController wires it). The look
# stays: nothing visible is added or moved. EmoteWheel.ForceTouch (specs / previews) makes them on any screen.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController.EmoteWheel"
TAG = "(audit 2026-11-14, round 7, client_ui_meta#24)"
HUNKS = [
    (
        "\twheel:Destroy(). Options[i] are TextButtons (their Activated / MouseEnter / MouseLeave are EmoteController's).\n",
        "\twheel:Destroy(). Options[i] are TextButtons (their Activated / MouseEnter / MouseLeave are EmoteController's).\n"
        "\t" + TAG + " the ModuleScript's attribute TouchTargets (unset = as before): on a touch\n"
        "\tscreen each option gets an invisible Options[i].Hit button over it, at least 44 px each way (EmoteWheel.hitExtra),\n"
        "\tthe same pick (EmoteController wires its Activated too). EmoteWheel.ForceTouch (specs, previews): on any screen.\n",
    ),
    (
        "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n\nlocal EmoteConfig",
        "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n"
        "local UserInputService = game:GetService(\"UserInputService\") -- " + TAG + "\n"
        "\nlocal EmoteConfig",
    ),
    (
        "\tNameStroke: UIStroke,\n}\n",
        "\tNameStroke: UIStroke,\n"
        "\tHit: TextButton?, -- " + TAG + " the 44 px touch area (TouchTargets)\n"
        "}\n",
    ),
    (
        "\tgui:SetAttribute(\"DesignWidth\", DW)\n\tgui:SetAttribute(\"DesignHeight\", DH)\n",
        "\tgui:SetAttribute(\"DesignWidth\", DW)\n\tgui:SetAttribute(\"DesignHeight\", DH)\n"
        "\t-- " + TAG + " the touch areas: the attribute, on a touch screen (or ForceTouch)\n"
        "\tlocal touchTargets = script:GetAttribute(\"TouchTargets\") == true\n"
        "\t\tand (UserInputService.TouchEnabled or (EmoteWheel :: any).ForceTouch == true)\n",
    ),
    (
        "\t\tlocal nameStroke = outline(W.OptionStroke, name)\n\t\toptions[index] = {\n",
        "\t\tlocal nameStroke = outline(W.OptionStroke, name)\n"
        "\t\tlocal hit: TextButton? = nil\n"
        "\t\tif touchTargets then -- " + TAG + " invisible, over the option (Resize sizes it)\n"
        "\t\t\thit = new(\"TextButton\", {\n"
        "\t\t\t\tName = \"Hit\",\n"
        "\t\t\t\tText = \"\",\n"
        "\t\t\t\tBackgroundTransparency = 1,\n"
        "\t\t\t\tAutoButtonColor = false,\n"
        "\t\t\t\tSelectable = false,\n"
        "\t\t\t\tAnchorPoint = Vector2.new(0.5, 0.5),\n"
        "\t\t\t\tPosition = UDim2.fromScale(0.5, 0.5),\n"
        "\t\t\t\tSize = UDim2.fromScale(1, 1),\n"
        "\t\t\t\tZIndex = 2,\n"
        "\t\t\t}, button)\n"
        "\t\tend\n"
        "\t\toptions[index] = {\n",
    ),
    (
        "\t\t\tName = name,\n\t\t\tNameStroke = nameStroke,\n\t\t}\n\tend\n",
        "\t\t\tName = name,\n\t\t\tNameStroke = nameStroke,\n"
        "\t\t\tHit = hit,\n"
        "\t\t}\n\tend\n",
    ),
    (
        "\t\toption.NameStroke.Thickness = math.max(W.OptionStroke * f, 0.75)\n\tend\n",
        "\t\toption.NameStroke.Thickness = math.max(W.OptionStroke * f, 0.75)\n"
        "\t\tlocal hit = option.Hit\n"
        "\t\tif hit ~= nil then -- " + TAG + " at least 44 px each way at this factor\n"
        "\t\t\tlocal extra = EmoteWheel.hitExtra(f)\n"
        "\t\t\thit.Size = UDim2.new(1, extra.X, 1, extra.Y)\n"
        "\t\tend\n"
        "\tend\n",
    ),
    (
        "\t\tbutton.Active = alpha > 0.5\n\tend\nend\n",
        "\t\tbutton.Active = alpha > 0.5\n"
        "\t\tif option.Hit ~= nil then\n"
        "\t\t\t(option.Hit :: TextButton).Active = alpha > 0.5 -- " + TAG + "\n"
        "\t\tend\n"
        "\tend\nend\n",
    ),
    (
        "-- Draws the wheel at pop `scale` and opacity `alpha` (0..1), option `picked` ringed white, option `focus` (hover or\n",
        "-- " + TAG + " how much an option's touch area grows (px each way) so it is\n"
        "-- at least 44 px wide and tall at `f` px per design px (0 where the option is that big already)\n"
        "function EmoteWheel.hitExtra(f: number): Vector2\n"
        "\treturn Vector2.new(math.max(0, 44 - W.OptionWidth * f), math.max(0, 44 - W.OptionHeight * f))\n"
        "end\n\n"
        "-- Draws the wheel at pop `scale` and opacity `alpha` (0..1), option `picked` ringed white, option `focus` (hover or\n",
    ),
]
