local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#37: a profile sync the server sent before it handled our save put the old binds back
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController", 3892378412, {
{ [==[    unsent (they win and are sent).
]==], [==[    unsent (they win and are sent). (audit 2026-11-12, client_gameplay#37) For SENT_GRACE s after a save, a sync whose
    binds differ from the ones sent is ignored (the server sent it before it handled the save).
]==] },
{ [==[local unsent = false
local saveThread: thread? = nil
]==], [==[local unsent = false
local saveThread: thread? = nil
-- (audit 2026-11-12, client_gameplay#37) the binds last sent and when: they outrank a differing sync for SENT_GRACE s
local SENT_GRACE = 3
local sentBinds: { Binds: any, At: number }? = nil
]==] },
{ [==[    unsent = false
    Net.Client.Fire("RequestSaveKeyBinds", { Version = KeyBinds.Version, Binds = KeyBinds.Overrides() })
end
]==], [==[    unsent = false
    local binds = KeyBinds.Overrides()
    sentBinds = { Binds = binds, At = os.clock() }
    Net.Client.Fire("RequestSaveKeyBinds", { Version = KeyBinds.Version, Binds = binds })
end

-- (audit 2026-11-12) two override tables ({ [actionId] = { keyName, ... } }) hold the same keys
local function sameBinds(a: any, b: any): boolean
    if type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    for id, keys in a do
        local other = b[id]
        if type(keys) ~= "table" or type(other) ~= "table" or #keys ~= #other then
            return false
        end
        for i, key in keys do
            if other[i] ~= key then
                return false
            end
        end
    end
    for id in b do
        if a[id] == nil then
            return false
        end
    end
    return true
end
]==] },
{ [==[    local stored = view.KeyBinds
    if type(stored) == "table" then
        KeyBinds.SetOverrides(stored)
    end]==], [==[    local stored = view.KeyBinds
    if type(stored) == "table" then
        local mine = sentBinds
        if mine ~= nil then
            if not sameBinds(KeyBinds.sanitize(stored), mine.Binds) and os.clock() - mine.At < SENT_GRACE then
                return -- (audit 2026-11-12) a sync from before our save: our binds stay
            end
            sentBinds = nil
        end
        KeyBinds.SetOverrides(stored)
    end]==] },
{ [==[        :Inspect()]==], [==[        :Flush(): boolean                         (audit 2026-11-12) sends a pending debounced save now
        :Inspect()]==] },
{ [==[return KeyBindsController
]==], [==[-- (audit 2026-11-12, client_ui_hud#24 / client_gameplay#52) Sends a pending debounced save now (the Settings panel's
-- SAVE, before a leave). true = a RequestSaveKeyBinds went out.
function KeyBindsController:Flush(): boolean
    local pending = saveThread
    if pending ~= nil then
        saveThread = nil
        task.cancel(pending)
    end
    if not connected or not hasProfile or not unsent then
        return false
    end
    flushSave()
    return true
end

return KeyBindsController
]==] },
}

end)()
return E(path, before, hunks, { Expect = 1067045808 })
