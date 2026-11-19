# client_ui_lobby#19, LobbyController.Screens.MonetizationPackScreen (the bundle card): the idle loops stop when the gui
# goes off (PlayClose's 0.2 s check missed a longer hide fade), and the countdown's pulse stops with the close.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.MonetizationPackScreen"
HUNKS = [
    (
        """    function self.PlayClose(_self: Binder)
        if pop ~= nil and not UiFx.IsReducedMotion() then
            TweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 }):Play()
        end""",
        """    -- (2026-11-12, audit client_ui_lobby#19) the idle loops stop when the gui goes off (PlayClose's 0.2 s check missed a
    -- longer hide fade: eight or more RepeatCount -1 tweens kept running on the hidden card until the next open)
    table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not gui.Enabled then
            stopLoops()
        end
    end))

    function self.PlayClose(_self: Binder)
        if pop ~= nil and not UiFx.IsReducedMotion() then
            TweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 }):Play()
        end
        -- (audit client_ui_lobby#19) the countdown's pulse stops with the close (the step starts it again on the next show)
        if pulsing ~= nil then
            (pulsing :: Tween):Cancel()
            pulsing = nil
            if timer ~= nil and timer:IsA("TextLabel") then
                timer.TextTransparency = timerRest
            end
        end""",
    ),
]
