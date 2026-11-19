local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#20 (bombs / specials cleared when the match is over) + #24 (one sub definition per aim frame)
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController", 483383927, {
{ [==[local QUERY_REFRESH_INTERVAL = 1
]==], [==[local QUERY_REFRESH_INTERVAL = 1
-- (audit 2026-11-12, client_gameplay#20) match phases after which nothing of the match's bombs and specials stays drawn
local CLEAR_PHASES: { [string]: boolean } = { Results = true, Resetting = true, Lobby = true, Waiting = true, Loading = true }
]==] },
{ [==[local function canAimBomb(): boolean
    if not (aimHeld or slotAimHeld) or not gameplayAllowed() or subDefinition() == nil then
        return false
    end
    if MovementController:GetForm() ~= "Kid" then
        return false
    end
    local info = CharacterState.GetInfo(MovementController:GetState())
    return info.CanThrowBomb
end]==], [==[-- (audit 2026-11-12, client_gameplay#24) also returns the sub's definition, so the aim resolves it once per frame
local function canAimBomb(): (boolean, any)
    if not (aimHeld or slotAimHeld) or not gameplayAllowed() then
        return false, nil
    end
    local definition = subDefinition()
    if definition == nil then
        return false, nil
    end
    if MovementController:GetForm() ~= "Kid" then
        return false, nil
    end
    local info = CharacterState.GetInfo(MovementController:GetState())
    return info.CanThrowBomb, definition
end]==] },
{ [==[    local wanted = canAimBomb()
    setAiming(wanted)
    if not wanted then
        return
    end
    local definition = subDefinition()]==], [==[    local wanted, definition = canAimBomb()
    setAiming(wanted)
    if not wanted then
        return
    end]==] },
{ [==[    RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 3, PerfProbe.Wrap("SubSpecialController", onRenderStep))
    maid:Add(function()
        RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
    end)
    installDevBridge()
end]==], [==[    RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 3, PerfProbe.Wrap("SubSpecialController", onRenderStep))
    maid:Add(function()
        RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
    end)
    -- (audit 2026-11-12, client_gameplay#20) once the match is over (Results and after), its bombs, clouds and
    -- canisters go even when their ending event was lost
    maid:Add(ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(function()
        local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
        if type(phase) == "string" and CLEAR_PHASES[phase] then
            if bombs ~= nil then
                bombs:Clear()
            end
            if specials ~= nil then
                specials:Clear()
            end
        end
    end))
    installDevBridge()
end]==] },
}

end)()
return E(path, before, hunks, { Expect = 2686674084 })
