# client_ui_lobby#2 (High): a walker whose display puppet failed is tried again after 2 s, at most 5 times; warned once.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk"
HUNKS = [
    (
        """    SpectateAttribute = "AdminSpectate", -- Player attribute (CameraController.AdminSpectate): its camera has the lobby
})""",
        """    SpectateAttribute = "AdminSpectate", -- Player attribute (CameraController.AdminSpectate): its camera has the lobby
    -- (2026-11-12, audit client_ui_lobby#2) a walker whose display puppet failed is tried again after PuppetRetry
    -- seconds, at most PuppetTries times (a new look or combatant tries at once); one warning per walker
    PuppetRetry = 2,
    PuppetTries = 5,
})""",
    ),
    (
        """    Prepared: boolean,
    Connections: { RBXScriptConnection },
}""",
        """    Prepared: boolean,
    Connections: { RBXScriptConnection },
    PuppetFails: number, -- (audit client_ui_lobby#2) failed builds in a row
    PuppetRetryAt: number, -- os.clock() before which resolve() does not build again
    PuppetWarned: boolean,
}""",
    ),
    (
        """-- Whether the player with `userId` wears a title (TitleController draws that over their walker instead).""",
        """-- (2026-11-12, audit client_ui_lobby#2) a failed display puppet is remembered on its walker: resolve() builds again
-- only after T.PuppetRetry seconds and at most T.PuppetTries times (it used to rebuild and warn every frame for ever).
function LobbyWalk.mayBuildPuppet(entry: any, now: number): boolean
    return entry.Puppet == nil and entry.PuppetFails < T.PuppetTries and now >= entry.PuppetRetryAt
end

-- Notes a failed build on the walker; true the first time (the one warning).
function LobbyWalk.notePuppetFailure(entry: any, now: number): boolean
    entry.PuppetFails += 1
    entry.PuppetRetryAt = now + T.PuppetRetry
    local first = not entry.PuppetWarned
    entry.PuppetWarned = true
    return first
end

-- Whether the player with `userId` wears a title (TitleController draws that over their walker instead).""",
    ),
    (
        """        if ok then
            entry.Puppet = result
            entry.PuppetKey = lookKey(entry)
            setState(entry)
        else
            warn("[LobbyWalk] display puppet failed: " .. tostring(result))
        end""",
        """        if ok and result ~= nil then
            entry.Puppet = result
            entry.PuppetKey = lookKey(entry)
            entry.PuppetFails = 0
            setState(entry)
        elseif LobbyWalk.notePuppetFailure(entry, os.clock()) then
            warn("[LobbyWalk] display puppet failed: " .. tostring(result))
        end""",
    ),
    (
        """        if entry.Root ~= nil then
            if entry.Puppet == nil then
                buildPuppet(entry)
            end""",
        """        if entry.Root ~= nil then
            if LobbyWalk.mayBuildPuppet(entry, os.clock()) then
                buildPuppet(entry)
            end""",
    ),
    (
        """            Prepared = false,
            Connections = {},
        }""",
        """            Prepared = false,
            Connections = {},
            PuppetFails = 0,
            PuppetRetryAt = 0,
            PuppetWarned = false,
        }""",
    ),
]
