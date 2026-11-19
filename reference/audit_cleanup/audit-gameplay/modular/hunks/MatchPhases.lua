-- Modular (audit-server's request): the server copied the set Loading / Intro / Playing / FinalPhase five times
-- (join, leave and quit rules); one helper here, next to IsLive / IsInMatch (additive)
return "ReplicatedStorage.Shared.Modes.MatchPhases", 487092014, {
{ [==[local CONTROLS_LOCKED: { [string]: boolean } =
    { Loading = true, Intro = true, Ended = true, Results = true, Resetting = true }
]==], [==[local CONTROLS_LOCKED: { [string]: boolean } =
    { Loading = true, Intro = true, Ended = true, Results = true, Resetting = true }

-- (audit 2026-11-12, Modular) The match is starting or running: from the map load to the end of play (the server's
-- join / leave / quit rules).
local UNDERWAY: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
]==] },
{ [==[function MatchPhases.ControlsLocked(phase: string?): boolean
    return phase ~= nil and CONTROLS_LOCKED[phase] == true
end
]==], [==[function MatchPhases.ControlsLocked(phase: string?): boolean
    return phase ~= nil and CONTROLS_LOCKED[phase] == true
end

-- (audit 2026-11-12, Modular) Loading, Intro, Playing or FinalPhase.
function MatchPhases.IsUnderway(phase: string?): boolean
    return phase ~= nil and UNDERWAY[phase] == true
end
]==] },
}
