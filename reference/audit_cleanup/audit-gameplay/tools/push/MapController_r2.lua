local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#67 (Low, part): the pad cursor moved by the raw frame time (a hitch threw it across the map)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController", 1237640052, {
{ [==[        local x, y = MapCursor.stepStick(position.X, position.Y, gamepadStick(), dt, viewport.X, viewport.Y)]==], [==[        -- (audit 2026-11-12, client_gameplay#67) at most 0.1 s of stick per frame (a hitch never throws the cursor)
        local x, y = MapCursor.stepStick(position.X, position.Y, gamepadStick(), math.min(dt, 0.1), viewport.X, viewport.Y)]==] },
}

end)()
return E(path, before, hunks, { Expect = 4090128864 })
