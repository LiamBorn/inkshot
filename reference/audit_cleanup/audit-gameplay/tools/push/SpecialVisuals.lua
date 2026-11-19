local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#20: the Ink Tempest cloud and its canister ended only on a server event
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController.SpecialVisuals", 4138220150, {
{ [==[    Chat 19 (FX/audio) may replace the looks; the event hooks stay.
]==], [==[    Chat 19 (FX/audio) may replace the looks; the event hooks stay.
    (audit 2026-11-12, client_gameplay#20) A cloud whose CloudEnd never came goes CLOUD_LINGER s after its storm's end, a
    canister whose Cloud never came CANISTER_MAX_AGE s after the throw.
]==] },
{ [==[    DripLeft: number,
    LastDrawn: Vector3?,
]==], [==[    DripLeft: number,
    LastDrawn: Vector3?,
    Thrown: number, -- (audit 2026-11-12) server time of the throw
]==] },
{ [==[local CANISTER_SIZE = 2
]==], [==[local CANISTER_SIZE = 2
-- (audit 2026-11-12, client_gameplay#20) end times of their own (the server's Cloud / CloudEnd normally come first)
local CLOUD_LINGER = 2
local CANISTER_MAX_AGE = 10
]==] },
{ [==[            DripLeft = ShotVfxConfig.ThrownDrip.Every,
            LastDrawn = nil,
]==], [==[            DripLeft = ShotVfxConfig.ThrownDrip.Every,
            LastDrawn = nil,
            Thrown = event.ServerTime,
]==] },
{ [==[    for _, canister in self._canisters do
        local state = canister.State
        local steps = 0]==], [==[    -- (audit 2026-11-12, client_gameplay#20) a canister or a cloud whose ending event was lost goes by itself
    for index = #self._canisters, 1, -1 do
        local canister = self._canisters[index]
        if now - canister.Thrown > CANISTER_MAX_AGE then
            if self._effects ~= nil then
                self._effects.Drop("canister:" .. canister.StormId)
            end
            canister.Part:Destroy()
            table.remove(self._canisters, index)
        end
    end
    for index = #self._clouds, 1, -1 do
        local cloud = self._clouds[index]
        if InkTempestSim.IsOver(now - cloud.StartTime - CLOUD_LINGER, STORM) then
            cloud.Model:Destroy()
            table.remove(self._clouds, index)
        end
    end
    for _, canister in self._canisters do
        local state = canister.State
        local steps = 0]==] },
}

end)()
return E(path, before, hunks, { Expect = 2310300100 })
