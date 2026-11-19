local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- shared#10 (Medium): the Match roster held the screen for an empty seat even after the Roster stage timed out
return "ReplicatedFirst.LoadingScreen.V2", 1810968039, {
{ [==[            -- (2026-10-20) a roster on show: every seat shown filled, the last label up RosterHold
            local settled = not rosterOn or (shownIn >= rosterTotal and t >= rosterLabelAt + T.RosterHold)]==], [==[            -- (2026-10-20) a roster on show: every seat shown filled, the last label up RosterHold. (audit 2026-11-12,
            -- shared#10) A Roster stage that timed out, or a match already live, never holds the screen for a seat.
            local rosterStage = progress.Stages.Roster
            local settled = not rosterOn
                or live
                or (rosterStage ~= nil and rosterStage.TimedOut)
                or (shownIn >= rosterTotal and t >= rosterLabelAt + T.RosterHold)]==] },
}

end)()
return E(path, before, hunks, { Expect = 4249180227 })
