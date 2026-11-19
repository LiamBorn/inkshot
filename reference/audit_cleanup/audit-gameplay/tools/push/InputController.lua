local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#16 (Medium): raw frame time into the gamepad look; a 0.5-1 s hitch turned the pad view by that much
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController", 2764343693, {
{ [==[    processor:Update(dt)
end]==], [==[    -- (audit 2026-11-12, client_gameplay#16) a long frame (a hitch, an app resume) never turns the pad view by a whole
    -- second: the look integrates at most 0.1 s per frame
    processor:Update(math.min(dt, 0.1))
end]==] },
}

end)()
return E(path, before, hunks, { Expect = 4111210571 })
