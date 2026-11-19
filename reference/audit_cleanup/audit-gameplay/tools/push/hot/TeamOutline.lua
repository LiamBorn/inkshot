local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#40 (Low): the comments said Roblox draws at most 31 Highlights (the Library says 255, and disabled
-- Highlights count); the budget stays, the comments say so
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline", 4063388433, {
{ [==[    Roblox renders at most 31 Highlights at once: TeamOutline/Budget gives puppets at most
    TeamOutline.MaxHighlights, nearest first.]==], [==[    Highlights are budgeted: TeamOutline/Budget gives puppets at most TeamOutline.MaxHighlights, nearest first.
    (audit 2026-11-12, client_gameplay#40) The budget came from a 31-Highlight limit; Roblox's docs now say 255 and that
    disabled Highlights count too. The budget stays (it also caps the cost).]==] },
}

end)()
return E(path, before, hunks, { Expect = 2163498303 })
