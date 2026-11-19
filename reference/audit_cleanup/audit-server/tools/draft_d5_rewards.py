"""D5 (DECISIONS_OVERNIGHT.md row 2, server_match#13, 2026-11-13, audit-server), checked by tools/check_draft.py.

A match that ended in an error (MatchMachine's contract: a Draw with Winner.Reason "Error") pays nothing (it paid the
no-contest base); a round with less than RewardPolicy.MinRewardSeconds (30) of play pays no base, whole rounds included
(Chat 49 floored only partial rounds). Both are switches in RewardPolicy: PayFailedMatches = true / MinRewardSeconds = 0
restore the old behaviour. Reversal of the Chat 49 rule "a whole round is never floored" (stated, behind the switch).
"""

NAME = "D5"
S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."

JOBS = [
    (S + "ProgressionService.RewardPolicy", "pull", [
        ("RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })\n",
         "RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })\n\n"
         "-- (audit 2026-11-13, decision 2 / server_match#13) switches: a match that ended in an error pays nothing (true = the old\n"
         "-- no-contest base), and under MinRewardSeconds of play a round pays no base, whole rounds included (0 = the old\n"
         "-- Chat 49 rule: a whole round is never floored). Rewards.share and isNoRewardsMatch read them.\n"
         "RewardPolicy.PayFailedMatches = false\n"
         "RewardPolicy.MinRewardSeconds = 30\n\n"
         "-- (audit 2026-11-13, decision 2) True when `results` come from a failed match (MatchMachine: an error end is a Draw with\n"
         "-- Winner.Reason \"Error\") and failed matches do not pay.\n"
         "function RewardPolicy.isFailedMatch(results: any): boolean\n"
         "⇥return RewardPolicy.PayFailedMatches ~= true\n"
         "⇥⇥and type(results) == \"table\"\n"
         "⇥⇥and type(results.Winner) == \"table\"\n"
         "⇥⇥and results.Winner.Reason == \"Error\"\n"
         "end\n"),
        ("function RewardPolicy.isNoRewardsMatch(results: any, currentMatchId: string?, currentSettings: any): boolean\n",
         "function RewardPolicy.isNoRewardsMatch(results: any, currentMatchId: string?, currentSettings: any): boolean\n"
         "⇥if RewardPolicy.isFailedMatch(results) then -- (audit 2026-11-13, decision 2) a failed match pays nothing\n⇥⇥return true\n⇥end\n"),
    ]),
    (S + "ProgressionService.Rewards", "pull", [
        ("local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)\n",
         "local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)\n"
         "local RewardPolicy = require(script.Parent.RewardPolicy) -- (audit 2026-11-13, decision 2) MinRewardSeconds\n"),
        ("⇥local share = math.clamp(participation, 0, 1)\n⇥if share >= 1 then\n⇥⇥return 1\n⇥end\n",
         "⇥local share = math.clamp(participation, 0, 1)\n⇥if share >= 1 then\n"
         "⇥⇥-- (audit 2026-11-13, decision 2 / server_match#13) a whole round under RewardPolicy.MinRewardSeconds of play pays no\n"
         "⇥⇥-- base either (0 = off: as before, a whole round is never floored); partial rounds keep the config floor below\n"
         "⇥⇥local playedFor = source.PlayedSeconds\n"
         "⇥⇥if RewardPolicy.MinRewardSeconds > 0 and isFinite(playedFor) and playedFor < RewardPolicy.MinRewardSeconds then\n⇥⇥⇥return 0\n⇥⇥end\n"
         "⇥⇥return 1\n⇥end\n"),
    ]),
    (S + "MatchService.MatchMachine", "after", [
        ("local UNREWARDED_SOURCES: { [string]: boolean } = require(game:GetService(\"ServerScriptService\").Server.Services.ProgressionService.RewardPolicy).UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list\n",
         "local RewardPolicy = require(game:GetService(\"ServerScriptService\").Server.Services.ProgressionService.RewardPolicy) -- (audit 2026-11-13, decision 2)\n"
         "local UNREWARDED_SOURCES: { [string]: boolean } = RewardPolicy.UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list\n"),
        ("⇥if match.Settings.NoRewards == true or UNREWARDED_SOURCES[source] == true then\n",
         "⇥-- (audit 2026-11-13, decision 2) a failed match pays nothing either (RewardPolicy.PayFailedMatches)\n"
         "⇥if match.Settings.NoRewards == true or UNREWARDED_SOURCES[source] == true or (match.Failed == true and RewardPolicy.PayFailedMatches ~= true) then\n"),
    ]),
    (T + "Data.Rewards.spec", "tests", [
        ("⇥⇥t.it(\"a whole round is never floored, however short it was\", function()\n"
         "⇥⇥⇥local short = Rewards.compute(played(1, 12), TEAM_ALPHA_WINS)\n"
         "⇥⇥⇥t.expect(short.Share).toBe(1)\n"
         "⇥⇥⇥t.expect(amounts(short).Win).toBe(1200)\n"
         "⇥⇥end)\n",
         "⇥⇥-- (audit 2026-11-13, decision 2 / server_match#13) reversed behind RewardPolicy.MinRewardSeconds (30): under it a whole\n"
         "⇥⇥-- round pays no base either (Chat 49 floored only partial rounds; MinRewardSeconds = 0 restores that)\n"
         "⇥⇥t.it(\"a whole round under the minimum play time pays no base; at the minimum it pays it all\", function()\n"
         "⇥⇥⇥local short = Rewards.compute(played(1, 12), TEAM_ALPHA_WINS)\n"
         "⇥⇥⇥t.expect(short.Share).toBe(0)\n"
         "⇥⇥⇥t.expect(amounts(short).Win or 0).toBe(0)\n"
         "⇥⇥⇥local enough = Rewards.compute(played(1, 30), TEAM_ALPHA_WINS)\n"
         "⇥⇥⇥t.expect(enough.Share).toBe(1)\n"
         "⇥⇥⇥t.expect(amounts(enough).Win).toBe(1200)\n"
         "⇥⇥end)\n"),
    ]),
]

ROUND_REWARDS_SPEC = """--!strict
-- Audit/Server (2026-11-13) overnight decision 2 (server_match#13): a failed match (Winner.Reason "Error") pays nothing; a
-- round under RewardPolicy.MinRewardSeconds (30) of play pays no base, whole rounds included; both behind switches.

local ServerScriptService = game:GetService("ServerScriptService")

local Progression = ServerScriptService.Server.Services.ProgressionService
local RewardPolicy = require(Progression.RewardPolicy) :: any
local Rewards = require(Progression.Rewards) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function results(reason: string): any
⇥return { MatchId = "M1", Winner = { Kind = "Draw", Reason = reason }, Rows = {} }
end

return function(t: TestKit.Context)
⇥t.describe("round rewards (overnight decision 2)", function()
⇥⇥t.it("the switches are on: failed matches do not pay, the minimum is 30 s", function()
⇥⇥⇥t.expect(RewardPolicy.PayFailedMatches).toBe(false)
⇥⇥⇥t.expect(RewardPolicy.MinRewardSeconds).toBe(30)
⇥⇥end)

⇥⇥t.it("an error end is a failed match and pays nothing; other draws still count", function()
⇥⇥⇥t.expect(RewardPolicy.isFailedMatch(results("Error"))).toBe(true)
⇥⇥⇥t.expect(RewardPolicy.isNoRewardsMatch(results("Error"), nil, nil)).toBe(true)
⇥⇥⇥t.expect(RewardPolicy.isFailedMatch(results("Exact tie"))).toBe(false)
⇥⇥⇥t.expect(RewardPolicy.isNoRewardsMatch(results("Exact tie"), nil, nil)).toBe(false)
⇥⇥⇥t.expect(RewardPolicy.isFailedMatch(nil)).toBe(false)
⇥⇥end)

⇥⇥t.it("under 30 s of play a whole round has no share; 30 s or more keeps the old shares", function()
⇥⇥⇥t.expect(Rewards.share({ Participation = 1, PlayedSeconds = 12 })).toBe(0)
⇥⇥⇥t.expect(Rewards.share({ Participation = 1, PlayedSeconds = 30 })).toBe(1)
⇥⇥⇥t.expect(Rewards.share({ Participation = 1 })).toBe(1) -- no seconds: as before
⇥⇥⇥t.expect(Rewards.share({ Participation = 0.5, PlayedSeconds = 300 })).toBe(0.5)
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "RoundRewards.spec", ROUND_REWARDS_SPEC),
]
