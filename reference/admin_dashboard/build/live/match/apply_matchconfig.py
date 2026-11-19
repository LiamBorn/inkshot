def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 4294967296
    return h
hunks = [
("\tMaxMatchDuration: number,\n",
 "\tMaxMatchDuration: number,\n"
 "\t-- (admin dashboard live check 2026-10-14) a paused round clock resumes by itself after this many seconds\n"
 "\tMaxClockPause: number?,\n"),
("\tMaxMatchDuration = 3600,\n",
 "\tMaxMatchDuration = 3600,\n"
 "\t-- (admin dashboard live check 2026-10-14, code review #1) An admin's Pause Timer (MatchService:PauseClock) resumes by\n"
 "\t-- itself after this many seconds (MatchMachine logs it): a Turf War round has no other end, so a pause an admin\n"
 "\t-- forgot (or left) would hold the round forever. nil = MatchMachine's own 600 s.\n"
 "\tMaxClockPause = 600,\n"),
]
src = open("before/MatchConfig.lua", encoding="utf-8").read()
print("before", cs(src.encode()))
for o, n in hunks:
    assert src.count(o) == 1, o
    src = src.replace(o, n)
open("after/MatchConfig.lua", "w", encoding="utf-8").write(src)
print("after", cs(src.encode()))
