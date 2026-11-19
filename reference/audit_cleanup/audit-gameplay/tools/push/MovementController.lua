local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#35 (F6 overlay gated) + #36 (jump presses with no character are dropped)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController", 1874578293, {
{ [==[Debug overlay (F6 or SetDebugOverlay):]==], [==[Debug overlay (F6 in Studio / for admins, or SetDebugOverlay):]==] },
{ [==[    formTracker = SquidForm.newTracker() -- every life starts in kid form
]==], [==[    formTracker = SquidForm.newTracker() -- every life starts in kid form
    inputControllerJumps = 0 -- (audit 2026-11-12, client_gameplay#36) presses made with no character are not this life's
]==] },
{ [==[        if input.KeyCode == DEBUG_TOGGLE_KEY and UserInputService:GetFocusedTextBox() == nil then]==], [==[        -- (audit 2026-11-12, client_gameplay#35) the F6 overlay is a tester tool: Studio, or an admin (IsAdmin)
        if
            input.KeyCode == DEBUG_TOGGLE_KEY
            and UserInputService:GetFocusedTextBox() == nil
            and (RunService:IsStudio() or localPlayer:GetAttribute(Keys.PlayerAttributes.IsAdmin) == true)
        then]==] },
}

end)()
return E(path, before, hunks, { Expect = 149067462 })
