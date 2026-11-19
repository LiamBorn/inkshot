"""Round 2 (2026-11-19 07:30 EST): the preview clock. Unfreezing the DevBridge clock jumped the screen from the frozen time base
(Freeze 1000 in the specs) to Studio's os.clock(), so on a freshly started Studio (os.clock() < 1000) the open looked unstarted and
the screen kept stepping ("does not step while idle" failed after the restart). The screen's clock now carries an offset that
unfreezing sets, so time continues from the frozen moment. In the game nothing is ever frozen: the offset stays 0."""
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h
E = {
 "SettingsTabs_r2.lua": [
  ("""function SettingsTabs._now(self: any): number
	return self._frozen or os.clock()
end""",
   """function SettingsTabs._now(self: any): number
	-- (lead, 2026-11-19) _clockShift: set when the DevBridge clock is unfrozen, so time continues from the frozen moment (0 in game)
	return self._frozen or (os.clock() + (self._clockShift or 0))
end"""),
 ],
 "SettingsTabs.Bridge.lua": [
  ("""		if a == false then
			self._frozen = nil
			self:_wake(os.clock() + 0.5)
		else
			self._frozen = if type(a) == "number" then a else os.clock()""",
   """		if a == false then
			-- (lead, 2026-11-19) continue from the frozen moment: Studio's os.clock() can be far from the frozen time base
			self._clockShift = (self._frozen or self:_now()) - os.clock()
			self._frozen = nil
			self:_wake(self:_now() + 0.5)
		else
			self._frozen = if type(a) == "number" then a else self:_now()"""),
  ("""		local t = (self._frozen or os.clock()) + (a or 1 / 60)""",
   """		local t = (self._frozen or self:_now()) + (a or 1 / 60)"""),
 ],
}
for f, reps in E.items():
    s = open("lead/before/" + f, encoding="utf-8").read()
    for old, new in reps:
        assert s.count(old) == 1, (f, s.count(old), old[:50])
        s = s.replace(old, new)
    b = s.encode("utf-8"); open("lead/after/" + f, "wb").write(b); print(f, len(b), cs(b))
json.dump({f: [{"old_string": o, "new_string": n} for o, n in reps] for f, reps in E.items()}, open("lead/edits_r2.json", "w"), ensure_ascii=False)
