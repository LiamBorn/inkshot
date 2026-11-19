local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- shared#18 (Low): a client-to-server message with no validator reached its handler silently;
-- shared#19 (Low): a failing admission filter admitted the message silently (fail open)
return "ReplicatedStorage.Shared.Networking.Net", 1311658970, {
{ [==[        5. the handler runs as handler(player, payload). No handler yet: dropped with a warning.]==], [==[        5. the handler runs as handler(player, payload). No handler yet: dropped with a warning.
        (audit 2026-11-12, shared#18 / #19) A handled message with no validator, or a failing admission filter (still
        fail open), warns (throttled); Net.Server.MissingValidators() lists the unvalidated names for a start check.]==] },
{ [==[    SetAdmissionFilter: (filter: ((player: Player, name: string) -> boolean)?) -> (),
]==], [==[    SetAdmissionFilter: (filter: ((player: Player, name: string) -> boolean)?) -> (),
    MissingValidators: () -> { string }, -- (audit 2026-11-12, shared#18)
]==] },
{ [==[            local ran, admitted = pcall(admit, player, name)
            if ran and admitted == false then
                return -- dropped by the security policy (SecurityService); not reported again
            end
        end
        handler(player, payload)]==], [==[            local ran, admitted = pcall(admit, player, name)
            if ran and admitted == false then
                return -- dropped by the security policy (SecurityService); not reported again
            end
            if not ran then
                -- (audit 2026-11-12, shared#19) still fail open, never silently: throttle / ignore are off meanwhile
                warnThrottled("admission:" .. name, "admission filter failed on %s (admitted): %s", name, tostring(admitted))
            end
        end
        if validators[name] == nil then
            -- (audit 2026-11-12, shared#18) every client-to-server message should have a validator
            warnThrottled("novalidator:" .. name, "%s reaches its handler unvalidated (no Net.Server.SetValidator)", name)
        end
        handler(player, payload)]==] },
{ [==[        admissionFilter = filter
    end
]==], [==[        admissionFilter = filter
    end

    -- (audit 2026-11-12, shared#18) client-to-server names with a handler and no validator (a start check)
    function api.MissingValidators(): { string }
        local missing: { string } = {}
        for name, handler in handlers do
            local definition = definitions[name]
            if handler ~= nil and validators[name] == nil and definition ~= nil and definition.Direction == "ClientToServer" then
                table.insert(missing, name)
            end
        end
        table.sort(missing)
        return missing
    end
]==] },
}

end)()
return E(path, before, hunks, { Expect = 536314714 })
