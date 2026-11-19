local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#55 (Low): pollPictures used `loading` with no nil check (nil after cleanup)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.LoadingController", 1404320280, {
{ [==[    local action, fraction = LoadingController.picturesStep(info)
    if action == "Finish" then
        loading.Finish("Pictures")]==], [==[    local action, fraction = LoadingController.picturesStep(info)
    local current = loading -- (audit 2026-11-12, client_gameplay#55) nil once the screen is cleaned up
    if current == nil then
        return
    end
    if action == "Finish" then
        current.Finish("Pictures")]==] },
{ [==[    elseif action == "Report" then
        loading.Report("Pictures", fraction :: number)
    end]==], [==[    elseif action == "Report" then
        current.Report("Pictures", fraction :: number)
    end]==] },
}

end)()
return E(path, before, hunks, { Expect = 860025147 })
