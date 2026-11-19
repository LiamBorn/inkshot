local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#12 (Medium): MatchLoadedIn hung on the arrival screen's reveal and on showLine not throwing
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController", 4293204068, {
{ [==[    server's next match starts with no leave pending.
    Nothing yields in require, Init or Start.]==], [==[    server's next match starts with no leave pending.
    (audit 2026-11-12, client_gameplay#12) MatchLoadedIn goes once per arrival: at the Match reveal (the mode line can
    no longer stop it), at Start when that screen revealed before Start ran, or after LoadedInFallback s on a live match
    server whose screen never revealed as a Match arrival (no teleport data).
    Nothing yields in require, Init or Start.]==] },
{ [==[MatchTripController.LobbyKeysAction = "Inkwave.Lobby"
]==], [==[MatchTripController.LobbyKeysAction = "Inkwave.Lobby"
-- (audit 2026-11-12, client_gameplay#12) a live match server where no Match arrival screen revealed by then still sends
-- MatchLoadedIn (the loading screen caps at 45 s)
MatchTripController.LoadedInFallback = 50
]==] },
{ [==[    ReturnGaveUp = false,
]==], [==[    ReturnGaveUp = false,
    LoadedInSent = false, -- (audit 2026-11-12, client_gameplay#12) MatchLoadedIn went for this arrival
]==] },
{ [==[-- the arrival screen revealed the match server's world: the opening pick and the mode line
local function arrived()]==], [==[-- (2026-11-08) MatchLoadedIn: the round's countdown starts once everyone here sent it. (audit 2026-11-12,
-- client_gameplay#12) Once per arrival: from the reveal, or from Start's checks.
local function sendLoadedIn(reason: string)
    if state.LoadedInSent then
        return
    end
    state.LoadedInSent = true
    local okFire, fireProblem = pcall(Net.Client.Fire, "MatchLoadedIn", {})
    if not okFire then
        log:Warn("MatchLoadedIn: %s", tostring(fireProblem))
    end
    note("loaded in (" .. reason .. ")")
end
MatchTripController._sendLoadedIn = sendLoadedIn -- specs

-- the arrival screen revealed the match server's world: the opening pick and the mode line
local function arrived()]==] },
{ [==[    local t = now()
    showLine(matchHint(), t + MatchTripController.LineAt)
    if opened then
        task.delay(MatchTripController.BlurRelease, releaseBlur)
    else
        dryLine(t + MatchTripController.LineAt + MatchTripController.LineHold)
    end
    prepareReturn()
    -- (2026-11-08) this player is in: the round's countdown starts once everyone here is
    local okFire, fireProblem = pcall(Net.Client.Fire, "MatchLoadedIn", {})
    if not okFire then
        log:Warn("MatchLoadedIn: %s", tostring(fireProblem))
    end
    note("arrived; prematch " .. tostring(opened))]==], [==[    local t = now()
    -- (audit 2026-11-12, client_gameplay#12) the line, the blur and the return picture never stop MatchLoadedIn below
    local okShow, showProblem = pcall(function()
        showLine(matchHint(), t + MatchTripController.LineAt)
        if opened then
            task.delay(MatchTripController.BlurRelease, releaseBlur)
        else
            dryLine(t + MatchTripController.LineAt + MatchTripController.LineHold)
        end
        prepareReturn()
    end)
    if not okShow then
        log:Warn("arrival: %s", tostring(showProblem))
    end
    -- (2026-11-08) this player is in: the round's countdown starts once everyone here is
    sendLoadedIn("arrived")
    note("arrived; prematch " .. tostring(opened))]==] },
{ [==[                state.ReturnShownAt = nil
                state.CoinsAtArrival, state.TripHint, state.Stamp = nil, nil, nil]==], [==[                state.ReturnShownAt = nil
                state.LoadedInSent = false -- (audit 2026-11-12) the next trip's arrival sends its own
                state.CoinsAtArrival, state.TripHint, state.Stamp = nil, nil, nil]==] },
{ [==[    state.Phase = nil
    onPhase()
    installDevBridge()
end]==], [==[    state.Phase = nil
    onPhase()
    installDevBridge()
    -- (audit 2026-11-12, client_gameplay#12) the Match arrival screen revealed before this Start (a slow boot): the
    -- arrival runs now; a live match server whose screen never revealed as a Match arrival still says it is in
    local okEarly, revealedEarly = pcall(function(): boolean
        local screen: any = if LS ~= nil and type(LS.Get) == "function" then LS.Get() else nil
        return screen ~= nil and screen.Variant == "Match" and screen:IsDone() == true
    end)
    if okEarly and revealedEarly then
        arrived()
    end
    if matchServer() and not RunService:IsStudio() then
        task.delay(MatchTripController.LoadedInFallback, function()
            if started and enabled() and matchServer() and not state.LoadedInSent then
                sendLoadedIn("fallback")
            end
        end)
    end
end]==] },
{ [==[        ReturnGaveUp = state.ReturnGaveUp, -- (audit 2026-11-12)
]==], [==[        ReturnGaveUp = state.ReturnGaveUp, -- (audit 2026-11-12)
        LoadedInSent = state.LoadedInSent, -- (audit 2026-11-12)
]==] },
{ [==[    table.insert(connections, RunService.RenderStepped:Connect(function()
        local ok, err = pcall(step)
        if not ok then
            log:Warn("step: %s", tostring(err))
        end
    end))]==], [==[    local stepWarnedAt = -math.huge -- (audit 2026-11-12, client_gameplay#53) a failing step warns every 5 s, not every frame
    table.insert(connections, RunService.RenderStepped:Connect(function()
        local ok, err = pcall(step)
        if not ok and os.clock() - stepWarnedAt >= 5 then
            stepWarnedAt = os.clock()
            log:Warn("step: %s", tostring(err))
        end
    end))]==] },
}

end)()
return E(path, before, hunks, { Expect = 1844389971 })
