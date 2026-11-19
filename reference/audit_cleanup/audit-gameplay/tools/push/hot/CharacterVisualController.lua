local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#16 (Medium, part): the puppets stepped by the raw frame time; #43 (Low): remote aim samples per id were
-- never cleared
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController", 3244831532, {
{ [==[local function onRenderStep(dt: number)
    if frozen then
        return
    end]==], [==[local function onRenderStep(dt: number)
    if frozen then
        return
    end
    dt = math.min(dt, 0.1) -- (audit 2026-11-12, client_gameplay#16) a hitch steps the puppets at most 0.1 s]==] },
{ [==[    active[binding.Id] = nil
    if entry.Shield ~= nil then]==], [==[    active[binding.Id] = nil
    aims[binding.Id] = nil -- (audit 2026-11-12, client_gameplay#43) a remote aim sample goes with its puppet
    if entry.Shield ~= nil then]==] },
}

end)()
return E(path, before, hunks, { Expect = 2463583659 })
