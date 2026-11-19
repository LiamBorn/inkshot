local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#11 (Medium): one Start that throws (or yields) stopped every later unit of the client boot
return "ReplicatedStorage.Shared.Core.Loader", 1189576815, {
{ [==[    Loader.Stop calls Stop() in reverse order (server shutdown). Stop may yield briefly.
]]]==], [==[    Loader.Stop calls Stop() in reverse order (server shutdown). Stop may yield briefly.
    (audit 2026-11-12, client_gameplay#11) options.ContinueOnStartError (the client's Bootstrap): a Start that throws or
    yields is logged (Warn) and listed in report.StartErrors, and the later units still start. require and Init stay
    fail fast; the server's boot is unchanged.
]]]==] },
{ [==[    Quiet: boolean?, -- suppress the success summary line
}]==], [==[    Quiet: boolean?, -- suppress the success summary line
    ContinueOnStartError: boolean?, -- (audit 2026-11-12) a failing Start is logged and the boot goes on
}]==] },
{ [==[    StartMs: { [string]: number },
    TotalMs: number,
}]==], [==[    StartMs: { [string]: number },
    TotalMs: number,
    StartErrors: { string }, -- (audit 2026-11-12) units whose Start failed (ContinueOnStartError only)
}]==] },
{ [==[        InitMs = {},
        StartMs = {},
        TotalMs = 0,
    }]==], [==[        InitMs = {},
        StartMs = {},
        TotalMs = 0,
        StartErrors = {},
    }]==] },
{ [==[                local phaseStarted = os.clock()
                callNoYield(string.format("%s:%s()", unit.Name, phase), hook, unit)
                timings[unit.Name] = (os.clock() - phaseStarted) * 1000]==], [==[                local phaseStarted = os.clock()
                local label = string.format("%s:%s()", unit.Name, phase)
                if phase == "Start" and options.ContinueOnStartError == true then
                    -- (audit 2026-11-12, client_gameplay#11) this unit stays off; the rest of the boot goes on
                    local ok, problem = pcall(callNoYield, label, hook, unit)
                    if not ok then
                        table.insert(report.StartErrors, unit.Name)
                        local log: Logger = options.Logger or defaultLogger
                        log("Warn", string.format("[Loader:%s] %s (the boot goes on)", options.Context, tostring(problem)))
                    end
                else
                    callNoYield(label, hook, unit)
                end
                timings[unit.Name] = (os.clock() - phaseStarted) * 1000]==] },
}

end)()
return E(path, before, hunks, { Expect = 3067929205 })
