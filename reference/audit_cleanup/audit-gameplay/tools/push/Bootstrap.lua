local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#11 (Medium): the client's boot keeps going past a unit whose Start fails
return "StarterPlayer.StarterPlayerScripts.Client.Bootstrap", 1474299444, {
{ [==[    Owner: Chat 00 (Net/Log wiring: Chat 01). Do not add game logic here; put it in a Controller.
]]]==], [==[    Owner: Chat 00 (Net/Log wiring: Chat 01). Do not add game logic here; put it in a Controller.
    (audit 2026-11-12, client_gameplay#11) A unit whose Start fails stays off and the rest still start
    (Loader ContinueOnStartError); BootError names it and BootState is still Ready. require / Init stay fail fast.
]]]==] },
{ [==[        Logger = loaderLogger,
    })
end)]==], [==[        Logger = loaderLogger,
        ContinueOnStartError = true, -- (audit 2026-11-12, client_gameplay#11)
    })
end)]==] },
{ [==[clientRoot:SetAttribute(BOOT.BootState, "Ready")
]==], [==[local startErrors = (result :: Loader.LoadReport).StartErrors
if startErrors ~= nil and #startErrors > 0 then
    clientRoot:SetAttribute(BOOT.BootError, "Start failed: " .. table.concat(startErrors, ", "))
end
clientRoot:SetAttribute(BOOT.BootState, "Ready")
]==] },
}

end)()
return E(path, before, hunks, { Expect = 1823894254 })
