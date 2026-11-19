--!strict
-- Audit/Server (2026-11-13) overnight decision 2 (server_match#13): a failed match (Winner.Reason "Error") pays nothing; a
-- round under RewardPolicy.MinRewardSeconds (30) of play pays no base, whole rounds included; both behind switches.

local ServerScriptService = game:GetService("ServerScriptService")

local Progression = ServerScriptService.Server.Services.ProgressionService
local RewardPolicy = require(Progression.RewardPolicy) :: any
local Rewards = require(Progression.Rewards) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function results(reason: string): any
	return { MatchId = "M1", Winner = { Kind = "Draw", Reason = reason }, Rows = {} }
end

return function(t: TestKit.Context)
	t.describe("round rewards (overnight decision 2)", function()
		t.it("the switches are on: failed matches do not pay, the minimum is 30 s", function()
			t.expect(RewardPolicy.PayFailedMatches).toBe(false)
			t.expect(RewardPolicy.MinRewardSeconds).toBe(30)
		end)

		t.it("an error end is a failed match and pays nothing; other draws still count", function()
			t.expect(RewardPolicy.isFailedMatch(results("Error"))).toBe(true)
			t.expect(RewardPolicy.isNoRewardsMatch(results("Error"), nil, nil)).toBe(true)
			t.expect(RewardPolicy.isFailedMatch(results("Exact tie"))).toBe(false)
			t.expect(RewardPolicy.isNoRewardsMatch(results("Exact tie"), nil, nil)).toBe(false)
			t.expect(RewardPolicy.isFailedMatch(nil)).toBe(false)
		end)

		t.it("under 30 s of play a whole round has no share; 30 s or more keeps the old shares", function()
			t.expect(Rewards.share({ Participation = 1, PlayedSeconds = 12 })).toBe(0)
			t.expect(Rewards.share({ Participation = 1, PlayedSeconds = 30 })).toBe(1)
			t.expect(Rewards.share({ Participation = 1 })).toBe(1) -- no seconds: as before
			t.expect(Rewards.share({ Participation = 0.5, PlayedSeconds = 300 })).toBe(0.5)
		end)
	end)
end
