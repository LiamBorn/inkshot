"""2026-11-18 lead fixes after the live Duel (reference/gameplay_ui_build/CHANGES.md "Live playtest"):
  F1 GameplayHUDNew.RoundEnd: MATCH POINT waits RoundEnd.PointDelay (2.2 s) after its RoundStart, so MatchTripController's
     "ROUND n" stamp + GO! (RoundBeforeGo 1.15 + GoHold 0.85 + dry) no longer cover "POINT".
  F2 GameplayHUDNew.Final.Announce: while the round-end words show (RoundEndSpot), a band row they cut goes at once (no
     0.64 s dry-away under WON, no coming back after them).
  S  Tests.Hud["FinalV5Round.spec"]: the MATCH POINT case steps past PointDelay; a RoundOver during the wait drops it.
Writes lead/after/*.lua and lead/fix/push_*.lua (checksum-first Luau pushes, pasted into execute_luau)."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
LEAD = os.path.dirname(HERE)

def ck(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return len(b), h

ROUNDEND = [
 ("\t  MATCH POINT (M19, D15)  at a RoundStart while a side needs one more round win (TeamScores against ScoreLimit - 1; and\n",
  "\t  MATCH POINT (M19, D15)  PointDelay s after a RoundStart (lead, 2026-11-18: once MatchTripController's \"ROUND n\" stamp\n"
  "\t                          and its GO! are gone) while a side needs one more round win (TeamScores against ScoreLimit - 1; and\n"),
 ("RoundEnd.PointHold, RoundEnd.PointFade = 2.6, 0.3 -- held, then gone (Quad Out)\n",
  "RoundEnd.PointHold, RoundEnd.PointFade = 2.6, 0.3 -- held, then gone (Quad Out)\n"
  "-- (2026-11-18, the lead, after the live Duel) the words wait this long after the RoundStart: at once, MatchTripController's\n"
  "-- \"ROUND n\" stamp (RoundBeforeGo 1.15 s, then GO! held GoHold 0.85 s, then its dry-away) covered \"POINT\" with its splat\n"
  "RoundEnd.PointDelay = 2.2\n"),
 ("\t_roundAt: number?, -- the last RoundStart\n",
  "\t_roundAt: number?, -- the last RoundStart\n"
  "\t_pointAt: number?, -- (lead) MATCH POINT begins then (PointDelay after its RoundStart)\n"
  "\t_pointRound: number?,\n"),
 ("\t\t_roundAt = nil,\n\t\t_ended = nil,\n",
  "\t\t_roundAt = nil,\n\t\t_pointAt = nil,\n\t\t_pointRound = nil,\n\t\t_ended = nil,\n"),
 ("\ttake(self, bannerText(payload, data), now) -- (D14) the words replace the band's ROUND OVER! / ROUND DRAW!\n",
  "\tself._pointAt = nil -- (lead) a MATCH POINT still waiting is dropped\n"
  "\ttake(self, bannerText(payload, data), now) -- (D14) the words replace the band's ROUND OVER! / ROUND DRAW!\n"),
 ("\tself._roundAt = now\n\tself._splatAt = nil\n",
  "\tself._roundAt = now\n\tself._splatAt = nil\n\tself._pointAt = nil\n"),
 ("\ttake(self, bannerText(payload, data), now) -- the band's \"ROUND n\" row would sit under the words\n\tbegin(self, \"Point\", now, tonumber(data.Round))\nend\n",
  "\ttake(self, bannerText(payload, data), now) -- the band's \"ROUND n\" row would sit under the words\n"
  "\t-- (2026-11-18, the lead) the words wait PointDelay s for the \"ROUND n\" stamp and GO! (Step begins them)\n"
  "\tself._pointAt, self._pointRound = now + RoundEnd.PointDelay, tonumber(data.Round)\nend\n"),
 ("\tlocal last = self._lastStep\n\tself._lastStep = now\n\tlocal showing = self._showing\n",
  "\tlocal last = self._lastStep\n\tself._lastStep = now\n"
  "\tlocal pointAt = self._pointAt\n"
  "\tif pointAt ~= nil and now >= pointAt - 1e-9 then\n"
  "\t\tself._pointAt = nil -- (lead) MATCH POINT's wait is over: it begins at its time\n"
  "\t\tbegin(self, \"Point\", pointAt, self._pointRound)\n"
  "\tend\n"
  "\tlocal showing = self._showing\n"),
 ("\tself._roundAt = nil\n\tself._lastStep = nil\n",
  "\tself._roundAt = nil\n\tself._pointAt = nil\n\tself._lastStep = nil\n"),
 ("\t\tTook = self._took,\n",
  "\t\tTook = self._took,\n\t\tPointAt = self._pointAt, -- (lead) MATCH POINT waiting to begin\n"),
]

ANNOUNCE = [
 ("\tlocal callout, countdown = spot(self, \"SpotCallout\"), spot(self, \"SpotCountdown\")\n"
  "\tfor _, line in rows do\n"
  "\t\tif not line.Leaving and line.Kind ~= \"Flag\" and (callout or countdown) then\n"
  "\t\t\tif callout and now - line.At < Announce.MinShow then\n"
  "\t\t\t\tpush(self, line.Kind, line.Priority, line.Plain, line.Rich, now, true, line.Feat)\n"
  "\t\t\tend\n"
  "\t\t\tleave(line, now)\n",
  "\tlocal callout, countdown = spot(self, \"SpotCallout\"), spot(self, \"SpotCountdown\")\n"
  "\t-- (2026-11-18, the lead, after the live Duel) the Duel's round-end words (GameplayHUDNew.RoundEnd's RoundEndSpot, which\n"
  "\t-- HudCallouts adds to SpotCallout) take the spot at once: a row they cut goes now, without its dry-away (0.64 s under\n"
  "\t-- WON) and without coming back after them\n"
  "\tlocal roundEnd = spot(self, \"RoundEndSpot\")\n"
  "\tfor _, line in rows do\n"
  "\t\tif not line.Leaving and line.Kind ~= \"Flag\" and (callout or countdown) then\n"
  "\t\t\tif roundEnd then\n"
  "\t\t\t\tleave(line, now)\n"
  "\t\t\t\tline.ExitAt = now - InkSplat.dryEnd() - 1e-3\n"
  "\t\t\telse\n"
  "\t\t\t\tif callout and now - line.At < Announce.MinShow then\n"
  "\t\t\t\t\tpush(self, line.Kind, line.Priority, line.Plain, line.Rich, now, true, line.Feat)\n"
  "\t\t\t\tend\n"
  "\t\t\t\tleave(line, now)\n"
  "\t\t\tend\n"),
]

SPEC = [
 ("\t\tt.it(\"shows MATCH POINT at a round start that can decide the duel (ScoreLimit - 1, sudden death), 2.6 s + 0.3 s\", function()\n",
  "\t\tt.it(\"shows MATCH POINT 2.2 s into a round that can decide the duel (ScoreLimit - 1, sudden death), 2.6 s + 0.3 s\", function()\n"),
 ("\t\t\troundStart(x, 4)\n"
  "\t\t\tt.expect(root:GetAttribute(\"RoundEndTook\")).toBe(\"ROUND 4\") -- its band row would sit under the words\n"
  "\t\t\trun(x, DT)\n"
  "\t\t\tlocal v = view(x)\n",
  "\t\t\troundStart(x, 4)\n"
  "\t\t\tt.expect(root:GetAttribute(\"RoundEndTook\")).toBe(\"ROUND 4\") -- its band row would sit under the words\n"
  "\t\t\t-- (lead, 2026-11-18) the words wait PointDelay s for MatchTripController's \"ROUND n\" stamp and GO!\n"
  "\t\t\tt.expect(RoundEnd.PointDelay).toBeCloseTo(2.2, 1e-9)\n"
  "\t\t\trun(x, RoundEnd.PointDelay - 0.1)\n"
  "\t\t\tt.expect(view(x).Kind).toBeNil()\n"
  "\t\t\tt.expect(view(x).PointAt ~= nil).toBe(true)\n"
  "\t\t\tt.expect(x.Roster:Inspect().TopFade).toBe(1) -- the row stays until the words come\n"
  "\t\t\trun(x, 0.1)\n"
  "\t\t\trun(x, DT)\n"
  "\t\t\tlocal v = view(x)\n"),
 ("\t\t\troundStart(x, 5)\n\t\t\trun(x, DT)\n",
  "\t\t\troundStart(x, 5)\n\t\t\trun(x, RoundEnd.PointDelay + DT)\n"),
 ("\t\t\troundStart(x, 6)\n\t\t\trun(x, DT)\n",
  "\t\t\troundStart(x, 6)\n\t\t\trun(x, RoundEnd.PointDelay + DT)\n"),
 ("\t\t\troundOver(x, 1)\n"
  "\t\t\trun(x, 0.2)\n"
  "\t\t\tt.expect(view(x).Kind).toBe(\"Won\")\n"
  "\t\t\tt.expect(x.Roster:Inspect().TopFade).toBe(0)\n"
  "\t\t\tx.Roster:Destroy()\n",
  "\t\t\troundOver(x, 1)\n"
  "\t\t\trun(x, 0.2)\n"
  "\t\t\tt.expect(view(x).Kind).toBe(\"Won\")\n"
  "\t\t\tt.expect(x.Roster:Inspect().TopFade).toBe(0)\n"
  "\t\t\t-- (lead) a RoundOver while MATCH POINT still waits drops it: the new words stay\n"
  "\t\t\tscores(x.Store, 2, 1)\n"
  "\t\t\troundStart(x, 7)\n"
  "\t\t\trun(x, 1)\n"
  "\t\t\troundOver(x, 2)\n"
  "\t\t\trun(x, RoundEnd.PointDelay)\n"
  "\t\t\tt.expect(view(x).Kind).toBe(\"Lost\")\n"
  "\t\t\tt.expect(view(x).PointAt).toBeNil()\n"
  "\t\t\tx.Roster:Destroy()\n"),
]

def apply(name, hunks):
    before = open(os.path.join(LEAD, "before", name), "rb").read().decode("utf-8")
    after = before
    for old, new in hunks:
        n = after.count(old)
        assert n == 1, (name, n, old[:80])
        after = after.replace(old, new)
    open(os.path.join(LEAD, "after", name), "wb").write(after.encode("utf-8"))
    print(name, "before", ck(before.encode()), "after", ck(after.encode()))
    return before, after

def luau_push(path_expr, name, before, after, hunks):
    def lb(s):
        lvl = 1
        while ("]" + "=" * lvl + "]") in s:
            lvl += 1
        return "[" + "=" * lvl + "[" + s + "]" + "=" * lvl + "]"
    bl, bh = ck(before.encode())
    al, ah = ck(after.encode())
    parts = []
    for old, new in hunks:
        assert not old.startswith("\n") and not new.startswith("\n")
        parts.append("\t{ " + lb(old) + ",\n\t" + lb(new) + " },")
    return f"""-- push {name} (lead fix 2026-11-18): checksum-first, single-match hunks, compile check, UpdateSourceAsync
local SES = game:GetService("ScriptEditorService")
local target = {path_expr}
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = target.Source
if #src ~= {bl} or sum(src) ~= {bh} then return "before mismatch: " .. #src .. " " .. sum(src) end
local hunks = {{
{chr(10).join(parts)}
}}
for i, pair in hunks do
	local a = string.find(src, pair[1], 1, true)
	if a == nil then return "hunk " .. i .. " not found" end
	if string.find(src, pair[1], a + 1, true) ~= nil then return "hunk " .. i .. " twice" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, a + #pair[1])
end
if #src ~= {al} or sum(src) ~= {ah} then return "after mismatch: " .. #src .. " " .. sum(src) end
local ok, err = loadstring(src)
if not ok then return "compile: " .. tostring(err) end
SES:UpdateSourceAsync(target, function() return src end)
local now = target.Source
return "{name} pushed: " .. #now .. " / " .. sum(now) .. (if #now == {al} and sum(now) == {ah} then " (match)" else " (MISMATCH)")
"""

MH = "game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew"
for name, hunks, path in (("RoundEnd.lua", ROUNDEND, MH + ".RoundEnd"),
                          ("Announce.lua", ANNOUNCE, MH + ".Final.Announce"),
                          ("FinalV5Round.spec.lua", SPEC, 'game.ServerStorage.Tests.Hud["FinalV5Round.spec"]')):
    b, a = apply(name, hunks)
    code = luau_push(path, name, b, a, hunks)
    out = os.path.join(HERE, "push_" + name.replace(".lua", "").replace(".", "_") + ".lua")
    open(out, "w").write(code)
    print("  ", os.path.relpath(out, LEAD), len(code), "bytes")
