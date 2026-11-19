def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 4294967296
    return h
hunks = [
("\t* SetTimeRemaining keeps a pause; an end (EndMatch, a score limit, an abort) drops it; refusals outside play.\n]]",
 "\t* SetTimeRemaining keeps a pause; an end (EndMatch, a score limit, an abort) drops it; refusals outside play.\n\t* (live check 2026-10-14, code review #1) MaxClockPause: a pause nobody lifts resumes by itself after the cap.\n]]"),
("\t\t\tt.expect(reason).toBe(\"NotPaused\")\n\t\t\tt.expect(h.Fake.Attributes[PAUSED]).toBeNil()\n\t\tend)\n\tend)\n",
 "\t\t\tt.expect(reason).toBe(\"NotPaused\")\n\t\t\tt.expect(h.Fake.Attributes[PAUSED]).toBeNil()\n\t\tend)\n\tend)\n\n\tt.describe(\"MaxClockPause (live check 2026-10-14)\", function()\n\t\tt.it(\"a pause nobody lifts resumes by itself after the cap, from the same time left, and says so\", function()\n\t\t\tlocal h = playing({\n\t\t\t\tConfigure = function(config: any)\n\t\t\t\t\tconfig.MaxClockPause = 20\n\t\t\t\tend,\n\t\t\t})\n\t\t\th:Run(5)\n\t\t\tlocal left = h.Machine:GetTimeRemaining()\n\t\t\tt.expect(h.Machine:PauseClock()).toBe(true)\n\t\t\th:Run(19.5)\n\t\t\tt.expect(h.Machine:IsClockPaused()).toBe(true)\n\t\t\th:Run(1)\n\t\t\tt.expect(h.Machine:IsClockPaused()).toBe(false)\n\t\t\tt.expect(h.Fake.Attributes[PAUSED]).toBe(false)\n\t\t\tt.expect(h.Machine:GetTimeRemaining()).toBeCloseTo(left - 0.5, 0.15)\n\t\t\tlocal warned = 0\n\t\t\tfor _, line in h.Log do\n\t\t\t\tif string.find(line, \"MaxClockPause\", 1, true) then\n\t\t\t\t\twarned += 1\n\t\t\t\tend\n\t\t\tend\n\t\t\tt.expect(warned).toBe(1)\n\t\t\tt.expect(h:RunUntil(phaseIs(h, \"Ended\"), left + 1)).toBe(true)\n\t\tend)\n\n\t\tt.it(\"below the cap (default 600 s) nothing changes\", function()\n\t\t\tlocal h = playing()\n\t\t\th:Run(2)\n\t\t\tt.expect(h.Machine:PauseClock()).toBe(true)\n\t\t\th:Run(60)\n\t\t\tt.expect(h.Machine:IsClockPaused()).toBe(true)\n\t\t\tt.expect(h:Phase()).toBe(\"Playing\")\n\t\t\tt.expect(errors(h)).toEqual({})\n\t\tend)\n\tend)\n"),
]
src = open("before/Match.AdminMatchTools.spec.lua", encoding="utf-8").read()
for o, n in hunks:
    assert src.count(o) == 1
    src = src.replace(o, n)
open("after/Match.AdminMatchTools.spec.lua", "w", encoding="utf-8").write(src)
print("spec after", cs(src.encode()))
