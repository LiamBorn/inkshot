local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#20 (Medium): the storm rain and remote charger loops ended only on a server event (or a 12 s cap);
-- #60 (Low, part): raw dt into the wake / glow accumulators
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController", 4259015231, {
{ [==[    on("MatchStateChanged", onMatchState)
]==], [==[    on("MatchStateChanged", onMatchState)
    -- (audit 2026-11-12, client_gameplay#20) once the match is over (Results and after) the storm rain and the remote
    -- charger loops stop, even when their End / ChargeEnd was lost. Inline: this module's top level is at Luau's
    -- 200-local limit.
    maid:Add(ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(function()
        local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
        if phase == "Results" or phase == "Resetting" or phase == "Lobby" or phase == "Waiting" or phase == "Loading" then
            for id, handle in rainLoops do
                rainLoops[id] = nil
                pcall(function()
                    handle:Stop(0.6)
                end)
            end
            for shooterId in remoteChargeLoops do
                stopRemoteCharge(shooterId)
            end
        end
    end))
]==] },
{ [==[        updateLocal(dt, now)
        updateRemote(dt)]==], [==[        -- (audit 2026-11-12, client_gameplay#60) the wake / glow emission accumulators take at most 0.1 s per frame (a
        -- hitch no longer releases a second's worth of particles at once)
        updateLocal(math.min(dt, 0.1), now)
        updateRemote(math.min(dt, 0.1))]==] },
}

end)()
return E(path, before, hunks, { Expect = 962378362 })
