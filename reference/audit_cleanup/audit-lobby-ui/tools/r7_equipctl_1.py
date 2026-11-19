# Round 7, client_ui_meta #36: the loadout frame's Join mode (the lobby SPAWN's frame) has BACK only on Backspace / pad B,
# a dead end on touch. Today the live lobby never opens Join (LobbyScreen SpawnAction = "Matchmaking": PLAY opens the
# Gamemode Selector), and the match server's Respawn / Prematch frames close by themselves, so nothing is stuck now; the
# attribute TouchBack on the EquipController ModuleScript (unset = today) makes the rollback path touch-safe with no new
# UI: the dimmed world behind the frame (EquipBackdropDim, already there) becomes a button, and a tap on it in Join mode
# is BACK, as Backspace / pad B are.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"
TAG = "(audit 2026-11-14, round 7, client_ui_meta#36)"
HUNKS = [
    (
        "\tAttributes on this module: Enabled (false = the frame never opens: rollback), Respawn (false = not on respawn),\n",
        "\t" + TAG + " attribute TouchBack (unset = as before): in Join mode a tap on the dimmed world\n"
        "\tbehind the frame (EquipBackdropDim) is BACK, the touch way back (no new UI).\n"
        "\tAttributes on this module: Enabled (false = the frame never opens: rollback), Respawn (false = not on respawn),\n",
    ),
    (
        "\t\tlocal frame = Instance.new(\"Frame\")\n\t\tframe.Name = \"Dim\"\n",
        "\t\t-- " + TAG + " TouchBack: under a Join frame the dim is a button and a tap\n"
        "\t\t-- on it is BACK (a Respawn / Prematch dim stays a plain frame: taps there keep reaching the world)\n"
        "\t\tlocal opening = session\n"
        "\t\tlocal touchBack = script:GetAttribute(\"TouchBack\") == true and opening ~= nil and opening.Mode == \"Join\"\n"
        "\t\tlocal frame: any = Instance.new(if touchBack then \"TextButton\" else \"Frame\")\n"
        "\t\tif touchBack then\n"
        "\t\t\tframe.Text = \"\"\n"
        "\t\t\tframe.AutoButtonColor = false\n"
        "\t\t\tframe.Selectable = false\n"
        "\t\t\tframe.Activated:Connect(function()\n"
        "\t\t\t\tlocal s = session\n"
        "\t\t\t\tif s ~= nil and s.Mode == \"Join\" and not s.Locked and not s.Hidden then\n"
        "\t\t\t\t\tEquipController:Close(\"Back\")\n"
        "\t\t\t\tend\n"
        "\t\t\tend)\n"
        "\t\tend\n"
        "\t\tframe.Name = \"Dim\"\n",
    ),
]
