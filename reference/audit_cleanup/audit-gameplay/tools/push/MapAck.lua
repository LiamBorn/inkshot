local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#45 (Low): a weak table keyed by map instances (an Instance key can vanish while the map lives)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController.MapAck", 2476466778, {
{ [==[    _done: { [Instance]: boolean }, -- map instances already confirmed (weak)]==], [==[    _done: { [Instance]: boolean }, -- map instances already confirmed ((audit 2026-11-12) a plain table, pruned)]==] },
{ [==[        _done = setmetatable({}, { __mode = "k" }) :: any,]==], [==[        _done = {}, -- (audit 2026-11-12, client_gameplay#45) was weak-keyed: an Instance key could vanish]==] },
{ [==[    self._done[map] = true]==], [==[    for old in self._done do
        if old.Parent == nil then
            self._done[old] = nil -- (audit 2026-11-12) maps that left the place are forgotten
        end
    end
    self._done[map] = true]==] },
}

end)()
return E(path, before, hunks, { Expect = 1329926351 })
