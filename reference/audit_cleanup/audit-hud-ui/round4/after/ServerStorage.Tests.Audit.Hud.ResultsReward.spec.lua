--!strict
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
