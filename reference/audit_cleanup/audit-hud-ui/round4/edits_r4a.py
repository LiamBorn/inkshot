# audit-hud-ui round 4, item 3 (client_ui_hud#9): ResultsScreen counts a reward by MatchId when both carry one.
# Exact unique swap on before/ (= the 14:39Z autosave; live sum checked at landing), plus the new spec text.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

RS = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.ResultsScreen"
EDITS = {RS: (2748684679, [
("""-- The XP panel's numbers: this round's reward (never a previous round's) and the profile's level bar.
function ResultsScreen.GetXp(self: ResultsScreen): XpData
	local store = self._store
	local reward: any = store.Reward
	local fresh = reward ~= nil and reward ~= self._staleReward
""",
"""-- The XP panel's numbers: this round's reward (never a previous round's) and the profile's level bar.
-- (2026-11-13, audit client_ui_hud#9) RewardGranted names its match: when the reward and the results both carry a
-- MatchId, the reward counts exactly when they match, whichever arrived first; else the old rule (NoteResults).
function ResultsScreen.GetXp(self: ResultsScreen): XpData
	local store = self._store
	local reward: any = store.Reward
	local results: any = store.Results
	local rewardMatch = if reward ~= nil then reward.MatchId else nil
	local resultsMatch = if results ~= nil then results.MatchId else nil
	local fresh = if type(rewardMatch) == "string" and type(resultsMatch) == "string"
		then rewardMatch == resultsMatch
		else reward ~= nil and reward ~= self._staleReward
"""),
])}

SPEC = """--!strict
-- Audit/Hud/ResultsReward (2026-11-13, audit client_ui_hud#9): RewardGranted names its match (MatchId, audit-server's
-- window 2), so the results board's XP panel counts the reward exactly when it is this result's match, whichever of
-- the two arrived first; a reward or results without an id keep the old rule (a reward that came after the results).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local ResultsScreen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.ResultsScreen)

-- GetXp / NoteResults read only the store and the stale mark: a stand-in screen
local function screen(reward: any?, results: any?): any
	return {
		_store = { Reward = reward, Results = results, Profile = { Level = 7, Xp = 400, XpToNextLevel = 1000 } },
		_staleReward = nil,
	}
end

return function(t: TestKit.Context)
	t.describe("the XP panel takes its round's reward by MatchId (audit client_ui_hud#9)", function()
		t.it("a reward that arrived before its results still counts", function()
			local s = screen({ MatchId = "M2", Xp = 120, Currency = 40, LeveledUp = false }, nil)
			s._store.Results = { MatchId = "M2" }
			ResultsScreen.NoteResults(s) -- the results came second: the old rule took the reward for a previous round's
			local xp = ResultsScreen.GetXp(s)
			t.expect(xp.Fresh).toBe(true)
			t.expect(xp.Gained).toBe(120)
			t.expect(xp.Coins).toBe(40)
		end)

		t.it("another match's reward never counts", function()
			-- (a late reward of the previous match, arriving after these results)
			local s = screen({ MatchId = "M1", Xp = 999, Currency = 9, LeveledUp = false }, { MatchId = "M2" })
			local xp = ResultsScreen.GetXp(s)
			t.expect(xp.Fresh).toBe(false)
			t.expect(xp.Gained).toBe(0)
			t.expect(xp.Coins).toBe(0)
		end)

		t.it("without both ids, the old rule: only a reward that came after the results", function()
			local s = screen({ Xp = 50, Currency = 5, LeveledUp = false }, { MatchId = "M2" })
			t.expect(ResultsScreen.GetXp(s).Fresh).toBe(true)
			ResultsScreen.NoteResults(s)
			t.expect(ResultsScreen.GetXp(s).Fresh).toBe(false)
		end)
	end)
end
"""

plan = []
for path, (base_sum, swaps) in EDITS.items():
    src = open(os.path.join(HERE, "before", path + ".lua"), "rb").read()
    assert h(src) == base_sum, (path, h(src))
    text = src.decode("utf8")
    for old, new in swaps:
        assert text.count(old) == 1, (path, text.count(old), old[:70])
        text = text.replace(old, new)
    out = text.encode("utf8")
    open(os.path.join(HERE, "after", path + ".lua"), "wb").write(out)
    plan.append({"Path": path, "Base": base_sum, "After": h(out), "Swaps": [[o, n] for o, n in swaps]})
    print("%-90s %10d -> %10d  %6d -> %6d B" % (path, base_sum, h(out), len(src), len(out)))
spec = SPEC.encode("utf8")
open(os.path.join(HERE, "after", "ServerStorage.Tests.Audit.Hud.ResultsReward.spec.lua"), "wb").write(spec)
print("ResultsReward.spec %d B %d" % (len(spec), h(spec)))
json.dump({"plan": plan, "spec": {"Name": "ResultsReward.spec", "Sum": h(spec), "Bytes": len(spec)}}, open(os.path.join(HERE, "plan_r4a.json"), "w"), indent=1)
