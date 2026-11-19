local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#16 (Medium, part): Predict took the raw frame time (after a hitch several shots left in one frame).
-- Scoped to Predict at the weapon-inspect session's request (the inspect keeps its own clock with its own clamp).
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController", 4123847596, {
{ [==[        local shots = current:Predict(dt)]==], [==[        -- (audit 2026-11-12, client_gameplay#16) a hitch never releases more than 0.1 s of shots in one frame
        local shots = current:Predict(math.min(dt, 0.1))]==] },
}

end)()
return E(path, before, hunks, { Expect = 3502172708 })
