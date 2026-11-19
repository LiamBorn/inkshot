local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#32 (Medium): a diorama pin's tap target shrank with the screen and the crowd (39 x 44 px on a phone)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView", 4228533857, {
{ [==[            ZIndex = 30,
            Parent = body,
        }) :: TextButton
        hit.Activated:Connect(function()]==], [==[            ZIndex = 30,
            Parent = body,
        }) :: TextButton
        -- (audit 2026-11-12, client_gameplay#32) the tap target never shrinks under 44 x 44 px (a phone's crowded map);
        -- at 1080p the marker is far bigger, so nothing changes there
        new("UISizeConstraint", { MinSize = Vector2.new(44, 44), Parent = hit })
        hit.Activated:Connect(function()]==] },
}

end)()
return E(path, before, hunks, { Expect = 2127385703 })
