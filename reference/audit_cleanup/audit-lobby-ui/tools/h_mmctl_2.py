# client_ui_lobby#29 (the MatchmakingController part): publish compares the state field by field, so the session-long
# render step builds no table and no string.format key each frame while nothing changed. Applied on after/ (round 2).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController"
HUNKS = [
    (
        """local lastPublic = ""
""",
        """local lastPublic: { State: any, QueueId: any, StartedAt: any, Reason: any }? = nil -- the last state published
""",
    ),
    (
        """    local state = Model.public(model)
    local key = string.format("%s|%s|%s|%s", state.State, tostring(state.QueueId), tostring(state.StartedAt), tostring(state.Reason))
    if key == lastPublic then
        return
    end
    lastPublic = key
    MatchmakingController.StateChanged:Fire(state)""",
        """    -- (2026-11-12, audit client_ui_lobby#29) field by field: no table or string built per frame while nothing changed
    -- (the step runs for the whole session, match servers too)
    local last = lastPublic
    if last ~= nil and last.State == model.State and last.QueueId == model.QueueId and last.StartedAt == model.StartedAt
        and last.Reason == model.Reason then
        return
    end
    lastPublic = { State = model.State, QueueId = model.QueueId, StartedAt = model.StartedAt, Reason = model.Reason }
    MatchmakingController.StateChanged:Fire(Model.public(model))""",
    ),
    (
        """    table.clear(menusUp)
    lastPublic = ""
""",
        """    table.clear(menusUp)
    lastPublic = nil
""",
    ),
]
