# Applies the MaxClockPause hunks (the exact multi_edit strings) to the before copies -> after copies, prints checksums.
import sys
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 4294967296
    return h
def apply(src, hunks):
    for old, new in hunks:
        n = src.count(old)
        assert n == 1, (n, old[:60])
        src = src.replace(old, new)
    return src
mm_hunks = [
("\tstill. Replicated as the attribute MatchClockPaused; a phase that is not live (the end, an abort) drops the pause.\n\tOwner: Chat 09",
 "\tstill. Replicated as the attribute MatchClockPaused; a phase that is not live (the end, an abort) drops the pause.\n\t(live check 2026-10-14, code review #1) A pause nobody lifts resumes by itself after MaxClockPause s (config key,\n\tdefault CLOCK_MAX_PAUSE = 600) and logs a warning: an admin who paused and left can't hold a round forever.\n\tOwner: Chat 09"),
("local CLOCK_TOP_MARGIN = 0.001\n",
 "local CLOCK_TOP_MARGIN = 0.001\n-- (live check 2026-10-14, code review #1) a pause nobody lifts resumes by itself after this many seconds (the config's\n-- MaxClockPause wins): a Turf War round has no other end, so a forgotten pause would hold the server's round forever\nlocal CLOCK_MAX_PAUSE = 600\n"),
("\tlocal pause = self._pause\n\tif pause ~= nil then\n\t\tif now >= pause.RefreshAt then\n\t\t\tself:_holdClock(now, false)\n\t\tend\n\t\treturn\n\tend\n",
 "\tlocal pause = self._pause\n\tif pause ~= nil then\n\t\tif now - pause.At >= ((self._config :: any).MaxClockPause or CLOCK_MAX_PAUSE) then\n\t\t\tself:_autoResume(match, now) -- (live check 2026-10-14) the safety cap\n\t\t\treturn\n\t\tend\n\t\tif now >= pause.RefreshAt then\n\t\t\tself:_holdClock(now, false)\n\t\tend\n\t\treturn\n\tend\n"),
("\tself._pause = nil\n\tself._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, false)\nend\n",
 "\tself._pause = nil\n\tself._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, false)\nend\n\n-- (live check 2026-10-14, code review #1) The safety cap: a pause older than MaxClockPause resumes by itself, the way\n-- ResumeClock does (time left, FinalPhase switch and play clock go on from where they stopped). Called from the step,\n-- which already holds the busy count, so not through ResumeClock (it would answer Busy).\nfunction MatchMachine._autoResume(self: MatchMachine, match: ActiveMatch, now: number)\n\tlocal pause = self._pause\n\tif pause == nil then\n\t\treturn\n\tend\n\tif pause.MatchId ~= match.Id then\n\t\tself:_dropPause()\n\t\treturn\n\tend\n\tlocal started = match.PlayStartedAt\n\tif started ~= nil then\n\t\tmatch.PlayStartedAt = started + math.max(0, now - pause.At)\n\tend\n\tmatch.RegulationEndsAt = now + pause.Left\n\tlocal phaseLeft = pause.PhaseLeft\n\tif phaseLeft ~= nil then\n\t\tself._phaseEndsAt = now + phaseLeft\n\tend\n\tself._pause = nil\n\tself._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, false)\n\tself:_replicateState()\n\tself._log:Warn(\"match %s: clock paused for %.0f s, resumed by itself (MaxClockPause) with %.1f s left\", match.Id, now - pause.At, pause.Left)\nend\n"),
]
src = open("before/MatchService.MatchMachine.lua", encoding="utf-8").read()
out = apply(src, mm_hunks)
open("after/MatchService.MatchMachine.lua", "w", encoding="utf-8").write(out)
print("MatchMachine before", cs(src.encode()), "after", cs(out.encode()))
