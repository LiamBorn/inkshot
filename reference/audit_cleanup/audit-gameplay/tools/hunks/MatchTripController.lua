-- client_gameplay#1 (High, audit fix 5): a trip back that never came left ReturnShown true for good
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController", 2972969455, {
{ [==[    and in Studio's trip it is not taken and the press goes on as before.
    Nothing yields in require, Init or Start.]==], [==[    and in Studio's trip it is not taken and the press goes on as before.
    (audit 2026-11-12, client_gameplay#1) A trip back that never came (no teleport ReturnGiveUp s after RETURNING TO
    LOBBY showed) clears the return: the LOBBY button and L ask again (leaveRoute / hudLeaveRoute), the same phase does
    not cover the screen again (ReturnGaveUp) and the HUD's notification pill says so (ReturnFailedText). A vote
    server's next match starts with no leave pending.
    Nothing yields in require, Init or Start.]==] },
{ [==[MatchTripController.ReturnGiveUp = 25 -- no teleport by then (a failed trip back): the screen goes, the match's screens return
]==], [==[MatchTripController.ReturnGiveUp = 25 -- no teleport by then (a failed trip back): the screen goes, the match's screens return
-- (audit 2026-11-12, client_gameplay#1) then the match HUD's notification pill (UIController:ShowCallout "Toast")
MatchTripController.ReturnFailedText = "Couldn't reach the lobby. Press LOBBY to try again."
MatchTripController._noticeUi = nil :: any -- specs: a stand-in for UIController (ShowCallout)
]==] },
{ [==[local bridge: BindableFunction? = nil
]==], [==[local bridge: BindableFunction? = nil
local uiModule: any = nil -- (audit 2026-11-12) UIController, found at Start: the return-failed notice
]==] },
{ [==[    ReturnShownAt = nil :: number?,
]==], [==[    ReturnShownAt = nil :: number?,
    -- (audit 2026-11-12, client_gameplay#1) the trip back gave up in this phase: no automatic RETURNING TO LOBBY again
    -- until the phase changes (a press of LOBBY / L still asks)
    ReturnGaveUp = false,
]==] },
{ [==[    Log = {} :: { string },
}
]==], [==[    Log = {} :: { string },
}
MatchTripController._state = state -- specs (audit 2026-11-12)
]==] },
{ [==[    state.LineAtIntro = true
    note("next match here: " .. matchId)]==], [==[    state.LineAtIntro = true
    -- (audit 2026-11-12, client_gameplay#1) a leave whose trip back never came does not carry into this match (its
    -- LOBBY, L and RETURNING TO LOBBY work again); a return screen still up keeps its ReturnGiveUp timer
    if state.ReturnShownAt == nil or TeleportScreen == nil or not TeleportScreen.IsShown() then
        state.ReturnShown = false
        state.ReturnShownAt = nil
    end
    note("next match here: " .. matchId)]==] },
{ [==[    state.Phase = phase
    if not enabled() or not inMatch() then]==], [==[    state.Phase = phase
    state.ReturnGaveUp = false -- (audit 2026-11-12, client_gameplay#1) a new phase may cover the screen again
    if not enabled() or not inMatch() then]==] },
{ [==[local function step()
    if not enabled() then]==], [==[-- (audit 2026-11-12, client_gameplay#1) the trip back gave up: the match HUD's notification pill says so (the same
-- UIController:ShowCallout "Toast" path MapController and CrateController use)
local function returnFailedNotice()
    local ui: any = MatchTripController._noticeUi or uiModule
    if type(ui) ~= "table" or type(ui.ShowCallout) ~= "function" then
        return
    end
    local ok, err = pcall(ui.ShowCallout, ui, "Toast", { Text = MatchTripController.ReturnFailedText })
    if not ok then
        log:Warn("return failed notice: %s", tostring(err))
    end
end

-- a trip back that never came: the screen goes after ReturnGiveUp s (the Studio trip hands it off long before).
-- (audit 2026-11-12, client_gameplay#1) The player is still here: the LOBBY button and L ask again (leaveRoute,
-- hudLeaveRoute), this phase does not cover the screen again, and the HUD's pill says so.
local function checkReturnGiveUp(t: number)
    if state.ReturnShownAt == nil or t - (state.ReturnShownAt :: number) < MatchTripController.ReturnGiveUp or state.Trip ~= nil then
        return
    end
    state.ReturnShownAt = nil
    state.ReturnShown = false
    state.ReturnGaveUp = true
    state.LeaveAsked = nil
    if TeleportScreen ~= nil and TeleportScreen.IsShown() then
        pcall(TeleportScreen.Hide)
        note("return gave up")
    end
    returnFailedNotice()
end
MatchTripController._checkReturnGiveUp = checkReturnGiveUp -- specs

local function step()
    if not enabled() then]==] },
{ [==[    -- a trip back that never came: the screen goes after ReturnGiveUp s (the Studio trip hands it off long before)
    if state.ReturnShownAt ~= nil and t - (state.ReturnShownAt :: number) >= MatchTripController.ReturnGiveUp and state.Trip == nil then
        state.ReturnShownAt = nil
        if TeleportScreen ~= nil and TeleportScreen.IsShown() then
            pcall(TeleportScreen.Hide)
            note("return gave up")
        end
    end]==], [==[    checkReturnGiveUp(t) -- a trip back that never came (audit 2026-11-12: it also clears the return)]==] },
{ [==[    if inMatch() and state.Phase == "Results" and not state.ReturnShown and not voteServer() then]==], [==[    if inMatch() and state.Phase == "Results" and not state.ReturnShown and not state.ReturnGaveUp and not voteServer() then]==] },
{ [==[    local ui: any = try(script.Parent, { "UIController" })
]==], [==[    local ui: any = try(script.Parent, { "UIController" })
    uiModule = ui -- (audit 2026-11-12, client_gameplay#1) the return-failed notice
]==] },
{ [==[        ReturnShown = state.ReturnShown,
        Coins = state.Coins,]==], [==[        ReturnShown = state.ReturnShown,
        ReturnGaveUp = state.ReturnGaveUp, -- (audit 2026-11-12)
        Coins = state.Coins,]==] },
}
