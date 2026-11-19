# client_ui_lobby#20: GunPreviewScreen's gamepad A (try-out BUY) is ignored while the Test Range is up (its A is JUMP).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.GunPreviewScreen"
HUNKS = [
    (
        """        if processed or input.KeyCode ~= Enum.KeyCode.ButtonA then
            return
        end
        local run = tryOut""",
        """        if processed or input.KeyCode ~= Enum.KeyCode.ButtonA then
            return
        end
        -- (2026-11-12, audit client_ui_lobby#20) not while the Test Range is up (its HUD is this gui's Range frame): there
        -- A is JUMP, and BUY in the range has no confirm step, so only `processed` kept a jump from being a purchase
        local rangeFrame = gui:FindFirstChild("Range")
        if rangeFrame ~= nil and rangeFrame:IsA("GuiObject") and rangeFrame.Visible then
            return
        end
        local run = tryOut""",
    ),
]
