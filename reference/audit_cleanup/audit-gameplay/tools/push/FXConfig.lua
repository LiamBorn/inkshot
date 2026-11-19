local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#25 (Medium): on Low only 4 colour banks: a team match uses 5 ink colours, so banks were evicted
-- (their live particles vanished) all match long
return "ReplicatedStorage.Shared.Config.FXConfig", 4120294952, {
{ [==[            GlowRate = 0,
            MaxBanks = 4,]==], [==[            GlowRate = 0,
            MaxBanks = 6, -- (audit 2026-11-12, client_gameplay#25) was 4: a team match already has 5 ink colours]==] },
}

end)()
return E(path, before, hunks, { Expect = 4142395065 })
