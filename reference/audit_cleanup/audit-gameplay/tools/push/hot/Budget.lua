local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#40 (Low): comment only
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline.Budget", 2828225826, {
{ [==[Roblox renders at most 31 Highlights at once (more are silently not drawn), so]==], [==[Roblox drew at most 31 Highlights at once when this was written (audit 2026-11-12: its docs now say
    255, and disabled Highlights count too); the budget stays, so]==] },
}

end)()
return E(path, before, hunks, { Expect = 53732864 })
