local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#37: a profile sync the server sent before it handled our save carried the old values back
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.SettingsController", 1723198352, {
{ [==[    only once the profile has arrived (DataService ignores saves before the profile is loaded).
    Owner: Chat 02.]==], [==[    only once the profile has arrived (DataService ignores saves before the profile is loaded).
    (audit 2026-11-12, client_gameplay#37) For SENT_GRACE s after a save, a sync that still carries an older value of a
    key that save sent is ignored for that key (a sync the server sent before it handled the save); the server's own
    value for it is taken once it matches what was sent or the grace is over.
    Owner: Chat 02.]==] },
{ [==[local SAVE_DEBOUNCE = 1
]==], [==[local SAVE_DEBOUNCE = 1
-- (audit 2026-11-12, client_gameplay#37) how long a sent value outranks a differing value in a sync
local SENT_GRACE = 3
]==] },
{ [==[local unsent: { [string]: boolean } = {} -- local edits not yet sent to the server
]==], [==[local unsent: { [string]: boolean } = {} -- local edits not yet sent to the server
local sent: { [string]: { Value: any, At: number } } = {} -- (audit 2026-11-12) local edits sent, not yet echoed back
]==] },
{ [==[    table.clear(unsent)
    local payload: { [string]: any } = {}]==], [==[    local t = os.clock()
    for key in unsent do
        sent[key] = { Value = current[key], At = t }
    end
    table.clear(unsent)
    local payload: { [string]: any } = {}]==] },
{ [==[    local incoming: { [string]: any } = {}
    for key, value in view.Settings do
        if type(key) == "string" and not unsent[key] then
            incoming[key] = value
        end
    end]==], [==[    local incoming: { [string]: any } = {}
    local t = os.clock()
    for key, value in view.Settings do
        if type(key) == "string" and not unsent[key] then
            local mine = sent[key]
            if mine ~= nil then
                if value ~= mine.Value and t - mine.At < SENT_GRACE then
                    continue -- (audit 2026-11-12) a sync from before our save: our value stays
                end
                sent[key] = nil
            end
            incoming[key] = value
        end
    end]==] },
{ [==[        :ApplyProfileSettings(settings)]==], [==[        :Flush(): boolean                            (audit 2026-11-12) sends a pending debounced save now
        :ApplyProfileSettings(settings)]==] },
{ [==[return SettingsController
]==], [==[-- (audit 2026-11-12, client_ui_hud#24 / client_gameplay#52) Sends a pending debounced save now (the Settings panel's
-- SAVE, before a leave). true = a RequestSaveSettings went out.
function SettingsController:Flush(): boolean
    local pending = saveThread
    if pending ~= nil then
        saveThread = nil
        task.cancel(pending)
    end
    if not connected or not hasProfile or next(unsent) == nil then
        return false
    end
    flushSave()
    return true
end

return SettingsController
]==] },
}

end)()
return E(path, before, hunks, { Expect = 1397022980 })
