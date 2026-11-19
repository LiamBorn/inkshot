--!strict
-- ProgressionService/Rewards: INKWAVE XP maths for win/loss/draw, outcomes, sanitising, mode
-- overrides and the level curve across multiple levels (Chat 20); the base scaled by time played (Chat 49).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Rewards = require(ServerScriptService.Server.Services.ProgressionService.Rewards)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TEAM_ALPHA_WINS = { Kind = "Team", TeamId = 1, Reason = "Most turf" }

local function result(fields: { [string]: any }?): any
	local base: { [string]: any } = {
		CombatantId = 1,
		TeamId = 1,
		Score = 0,
		Kills = 3,
		Deaths = 2,
		Assists = 0, -- (2026-10-08) assists pay coins now (PerAssist); the totals below leave them out
		TurfPoints = 812.4,
		Medals = {},
	}
	local extra: { [string]: any } = fields or {}
	for key, value in extra do
		base[key] = value
	end
	return base
end

local function amounts(reward: Rewards.Reward): { [string]: number }
	local byLabel = {}
	for _, line in reward.Lines do
		byLabel[line.Label] = line.Amount
	end
	return byLabel
end

return function(t: TestKit.Context)
	t.describe("XP", function()
		t.it("pays a win 1200 + turf + 40 per splat (INKWAVE)", function()
			local reward = Rewards.compute(result(), TEAM_ALPHA_WINS, "TurfWar")
			t.expect(reward.Outcome).toBe("Win")
			t.expect(reward.Xp).toBe(1200 + 812 + 3 * 40)
			t.expect(amounts(reward)).toEqual({ Win = 1200, Turf = 812, Splats = 120 })
			t.expect(#reward.Lines).toBe(3)
		end)

		t.it("pays a loss 500 + turf + 40 per splat", function()
			local reward = Rewards.compute(result({ TeamId = 2 }), TEAM_ALPHA_WINS, "TurfWar")
			t.expect(reward.Outcome).toBe("Loss")
			t.expect(reward.Xp).toBe(500 + 812 + 120)
			t.expect(amounts(reward)).toEqual({ Match = 500, Turf = 812, Splats = 120 })
		end)

		t.it("pays a draw half the win base (GAMEPLAY.md Q2)", function()
			local reward = Rewards.compute(result(), { Kind = "Draw", Reason = "Exact tie" }, "TurfWar")
			t.expect(reward.Outcome).toBe("Draw")
			t.expect(reward.Xp).toBe(600 + 812 + 120)
			t.expect(amounts(reward)).toEqual({ Draw = 600, Turf = 812, Splats = 120 })
		end)

		t.it("gives the participation base when the match is a no contest", function()
			local reward = Rewards.compute(result(), { Kind = "Team", TeamId = 1, Reason = "Error" }, "TurfWar")
			t.expect(reward.Outcome).toBe("NoContest")
			t.expect(reward.Xp).toBe(500 + 812 + 120)
		end)

		t.it("matches INKWAVE for empty matches", function()
			local zero = result({ Kills = 0, TurfPoints = 0 })
			t.expect(Rewards.compute(zero, TEAM_ALPHA_WINS).Xp).toBe(1200)
			t.expect(Rewards.compute(result({ Kills = 0, TurfPoints = 0, TeamId = 2 }), TEAM_ALPHA_WINS).Xp).toBe(500)
		end)

		t.it("makes the XP lines add up to the total", function()
			for _, fields in { {}, { TurfPoints = 0.5 }, { TurfPoints = 1234.5, Kills = 17 }, { TeamId = 2 } } do
				local reward = Rewards.compute(result(fields), TEAM_ALPHA_WINS)
				local total = 0
				for _, line in reward.Lines do
					total += line.Amount
				end
				t.expect(total).toBe(reward.Xp)
			end
		end)
	end)

	t.describe("outcomes", function()
		t.it("decides free-for-all wins by combatant", function()
			local winner = { Kind = "Combatant", CombatantId = 7, Reason = "Most splats" }
			t.expect(Rewards.outcome(result({ CombatantId = 7, TeamId = 0 }), winner)).toBe("Win")
			t.expect(Rewards.outcome(result({ CombatantId = 8, TeamId = 0 }), winner)).toBe("Loss")
		end)

		t.it("treats malformed winners as no contest", function()
			t.expect(Rewards.outcome(result(), nil)).toBe("NoContest")
			t.expect(Rewards.outcome(result(), { Kind = "Mystery" })).toBe("NoContest")
			t.expect(Rewards.outcome(result({ TeamId = 0 }), { Kind = "Team", TeamId = 0, Reason = "?" })).toBe("Loss")
		end)
	end)

	t.describe("sanitising", function()
		t.it("never trusts non-finite, negative or huge numbers", function()
			local stats = Rewards.sanitizeStats({
				TurfPoints = 0 / 0,
				Kills = -5,
				Deaths = math.huge,
				Assists = 2.7,
				Medals = { "MVP", 5 :: any, "", string.rep("x", 40), "TurfKing" },
			})
			t.expect(stats.TurfPoints).toBe(0)
			t.expect(stats.Kills).toBe(0)
			t.expect(stats.Deaths).toBe(0)
			t.expect(stats.Assists).toBe(2)
			t.expect(stats.Medals).toEqual({ "MVP", "TurfKing" })

			local capped = Rewards.sanitizeStats({ TurfPoints = 10 ^ 9, Kills = 10 ^ 9 })
			t.expect(capped.TurfPoints).toBe(ProgressionConfig.MatchStatCaps.TurfPoints)
			t.expect(capped.Kills).toBe(ProgressionConfig.MatchStatCaps.Kills)
		end)

		t.it("caps the XP a single match can pay", function()
			local reward = Rewards.compute(result({ TurfPoints = 10 ^ 12, Kills = 10 ^ 12 }), TEAM_ALPHA_WINS)
			local caps = ProgressionConfig.MatchStatCaps
			t.expect(reward.Xp).toBe(1200 + caps.TurfPoints + caps.Kills * 40)
		end)
	end)

	t.describe("currency", function()
		t.it("pays base + turf + splats + medals, rounded", function()
			local win = Rewards.compute(result({ Medals = { "TurfKing", "MVP" } }), TEAM_ALPHA_WINS)
			-- 200 + 812.4 * 0.05 (40.62) + 3 * 5 + 2 * 20 = 295.62
			t.expect(win.Currency).toBe(296)
			local loss = Rewards.compute(result({ TeamId = 2 }), TEAM_ALPHA_WINS)
			t.expect(loss.Currency).toBe(136) -- 80 + 40.62 + 15
			local draw = Rewards.compute(result(), { Kind = "Draw", Reason = "Exact tie" })
			t.expect(draw.Currency).toBe(156) -- 100 + 40.62 + 15
		end)

		t.it("(2026-10-08) pays PerAssist coins per assist, never scaled, and no XP line for them", function()
			local rate = ProgressionConfig.Currency.PerAssist
			t.expect(rate).toBeGreaterThan(0)
			local none = Rewards.compute(result(), TEAM_ALPHA_WINS)
			local two = Rewards.compute(result({ Assists = 2 }), TEAM_ALPHA_WINS)
			t.expect(two.Currency - none.Currency).toBe(2 * rate)
			t.expect(two.Xp).toBe(none.Xp)
			t.expect(two.Lines).toEqual(none.Lines)
			local late = Rewards.compute(result({ Assists = 2, Participation = 0.2, PlayedSeconds = 120 }), TEAM_ALPHA_WINS)
			local lateNone = Rewards.compute(result({ Participation = 0.2, PlayedSeconds = 120 }), TEAM_ALPHA_WINS)
			t.expect(late.Currency - lateNone.Currency).toBe(2 * rate)
		end)

		t.it("(2026-10-07, Gameplay Polishing) adds the kill bonuses: head-hit splats and Dominating streaks", function()
			local rates = ProgressionConfig.Currency
			local plain = Rewards.compute(result(), TEAM_ALPHA_WINS)
			local bonus = Rewards.compute(result({ Headshots = 2, Dominations = 1 }), TEAM_ALPHA_WINS)
			t.expect(bonus.Currency - plain.Currency).toBe(2 * rates.PerHeadshot + rates.PerDominating)
			t.expect(bonus.Xp).toBe(plain.Xp) -- coins only
			t.expect(bonus.Stats.Headshots).toBe(2)
			t.expect(bonus.Stats.Dominations).toBe(1)
			local junk = Rewards.sanitizeStats({ Headshots = -3, Dominations = 10 ^ 9 })
			t.expect(junk.Headshots).toBe(0)
			t.expect(junk.Dominations).toBe(ProgressionConfig.MatchStatCaps.Dominations)
			-- rows from older producers (no fields): nothing added
			t.expect(Rewards.sanitizeStats(result()).Headshots).toBe(0)
		end)
	end)

	t.describe("mode overrides", function()
		t.it("applies per-mode rates only to that mode", function()
			local config = table.clone(ProgressionConfig) :: any
			config.ModeOverrides = { ZoneControl = { Xp = { PerTurfPoint = 0.6, Bogus = 5 } } }
			local zone = Rewards.compute(result({ TurfPoints = 1000, Kills = 0 }), TEAM_ALPHA_WINS, "ZoneControl", config)
			t.expect(zone.Xp).toBe(1200 + 600)
			local turf = Rewards.compute(result({ TurfPoints = 1000, Kills = 0 }), TEAM_ALPHA_WINS, "TurfWar", config)
			t.expect(turf.Xp).toBe(1200 + 1000)
		end)
	end)

	t.describe("time played (Chat 49)", function()
		-- A row with MatchService's time-played fields (Participation = PlayedSeconds / DurationPlayed).
		local function played(participation: any, seconds: any, fields: { [string]: any }?): any
			local row = result(fields)
			row.Participation = participation
			row.PlayedSeconds = seconds
			return row
		end
		local DRAW = { Kind = "Draw", Reason = "Exact tie" }

		t.it("a whole round (Participation 1) or a row without the fields pays exactly the old numbers", function()
			local winners: { any } = { TEAM_ALPHA_WINS, DRAW }
			for _, winner in winners do
				for _, teamId in { 1, 2 } do
					local plain = Rewards.compute(result({ TeamId = teamId }), winner)
					local whole = Rewards.compute(played(1, 600, { TeamId = teamId }), winner)
					t.expect(plain.Share).toBe(1)
					t.expect(whole.Share).toBe(1)
					t.expect(whole.Xp).toBe(plain.Xp)
					t.expect(whole.Currency).toBe(plain.Currency)
					t.expect(whole.Lines).toEqual(plain.Lines)
				end
			end
			local win = Rewards.compute(played(1, 600), TEAM_ALPHA_WINS)
			t.expect(win.Xp).toBe(1200 + 812 + 120) -- INKWAVE: win + turf + 40 per splat
			t.expect(win.Currency).toBe(256) -- 200 + 40.62 + 15
			t.expect(win.PlayedSeconds).toBe(600)
		end)

		t.it("scales only the base part by the share of the round played", function()
			-- 2 minutes of a 10-minute round: 20 %
			local win = Rewards.compute(played(0.2, 120), TEAM_ALPHA_WINS)
			t.expect(win.Share).toBe(0.2)
			t.expect(amounts(win)).toEqual({ Win = 240, Turf = 812, Splats = 120 })
			t.expect(win.Xp).toBe(240 + 812 + 120)
			t.expect(win.Currency).toBe(96) -- 200 * 0.2 + 40.62 + 15 = 95.62
			local loss = Rewards.compute(played(0.2, 120, { TeamId = 2 }), TEAM_ALPHA_WINS)
			t.expect(amounts(loss)).toEqual({ Match = 100, Turf = 812, Splats = 120 })
			t.expect(loss.Currency).toBe(72) -- 80 * 0.2 + 40.62 + 15 = 71.62
			local draw = Rewards.compute(played(0.5, 300), DRAW)
			t.expect(amounts(draw)).toEqual({ Draw = 300, Turf = 812, Splats = 120 })
			t.expect(draw.Currency).toBe(106) -- 100 * 0.5 + 40.62 + 15 = 105.62
			local noContest = Rewards.compute(played(0.5, 300), { Kind = "Team", TeamId = 1, Reason = "Error" })
			t.expect(noContest.Outcome).toBe("NoContest")
			t.expect(amounts(noContest).Match).toBe(250) -- the no-contest (loss) base is scaled too
		end)

		t.it("per-action parts stay as earned: turf, splats and medals are never scaled", function()
			local late = Rewards.compute(played(0.3, 180, { Kills = 10, TurfPoints = 400, Medals = { "MVP" } }), TEAM_ALPHA_WINS)
			t.expect(amounts(late)).toEqual({ Win = 360, Turf = 400, Splats = 400 })
			t.expect(late.Currency).toBe(150) -- 200 * 0.3 + 400 * 0.05 + 10 * 5 + 1 medal * 20 = 60 + 20 + 50 + 20
		end)

		t.it("the floor: under 10 % of the round or under 30 s of play pays no base, only what was earned", function()
			local rules = ProgressionConfig.Participation
			t.expect(rules.MinShare).toBe(0.1)
			t.expect(rules.MinSeconds).toBe(30)
			-- SPAWN pressed in the last second of a 10-minute round
			local lastSecond = Rewards.compute(played(1 / 600, 1, { Kills = 0, TurfPoints = 0 }), TEAM_ALPHA_WINS)
			t.expect(lastSecond.Share).toBe(0)
			t.expect(amounts(lastSecond)).toEqual({ Win = 0, Turf = 0, Splats = 0 })
			t.expect(lastSecond.Xp).toBe(0)
			t.expect(lastSecond.Currency).toBe(0)
			-- 50 s of a 10-minute round: 8.3 %
			t.expect(Rewards.compute(played(50 / 600, 50), TEAM_ALPHA_WINS).Share).toBe(0)
			-- exactly 10 % with 60 s: paid
			t.expect(Rewards.compute(played(0.1, 60), TEAM_ALPHA_WINS).Share).toBe(0.1)
			-- a short round (an early score-limit end after 200 s): 25 s is 12.5 % but under 30 s
			t.expect(Rewards.compute(played(25 / 200, 25), TEAM_ALPHA_WINS).Share).toBe(0)
			t.expect(Rewards.compute(played(30 / 200, 30), TEAM_ALPHA_WINS).Share).toBe(0.15)
			-- what was earned is still paid under the floor
			local quick = Rewards.compute(played(0.05, 30, { Kills = 2, TurfPoints = 100 }), TEAM_ALPHA_WINS)
			t.expect(amounts(quick)).toEqual({ Win = 0, Turf = 100, Splats = 80 })
			t.expect(quick.Currency).toBe(15) -- 100 * 0.05 + 2 * 5
		end)

		-- (audit 2026-11-13, decision 2 / server_match#13) reversed behind RewardPolicy.MinRewardSeconds (30): under it a whole
		-- round pays no base either (Chat 49 floored only partial rounds; MinRewardSeconds = 0 restores that)
		t.it("a whole round under the minimum play time pays no base; at the minimum it pays it all", function()
			local short = Rewards.compute(played(1, 12), TEAM_ALPHA_WINS)
			t.expect(short.Share).toBe(0)
			t.expect(amounts(short).Win or 0).toBe(0)
			local enough = Rewards.compute(played(1, 30), TEAM_ALPHA_WINS)
			t.expect(enough.Share).toBe(1)
			t.expect(amounts(enough).Win).toBe(1200)
		end)

		t.it("rounds the scaled base like every other line; the lines still add up to the total", function()
			local third = Rewards.compute(played(0.3333, 200), TEAM_ALPHA_WINS)
			t.expect(amounts(third).Win).toBe(400) -- 1200 * 0.3333 = 399.96
			t.expect(third.Currency).toBe(122) -- 66.66 + 40.62 + 15 = 122.28
			local thirdLoss = Rewards.compute(played(0.3333, 200, { TeamId = 2 }), TEAM_ALPHA_WINS)
			t.expect(amounts(thirdLoss).Match).toBe(167) -- 500 * 0.3333 = 166.65
			for _, share in { 0.1, 0.123456, 0.5, 0.75, 0.999 } do
				local reward = Rewards.compute(played(share, 600 * share, { TurfPoints = 0.5 }), TEAM_ALPHA_WINS)
				local total = 0
				for _, line in reward.Lines do
					total += line.Amount
				end
				t.expect(total).toBe(reward.Xp)
				t.expect(amounts(reward).Win).toBe(math.floor(1200 * share + 0.5))
			end
		end)

		t.it("clamps the share, refuses malformed values (no base) and reads a missing one as the whole round", function()
			t.expect(Rewards.share(played(1.7, 900))).toBe(1)
			t.expect(Rewards.share(played(-0.2, 10))).toBe(0)
			t.expect(Rewards.share(played(0 / 0, 100))).toBe(0)
			t.expect(Rewards.share(played(math.huge, 100))).toBe(0)
			t.expect(Rewards.share(played("half", 100))).toBe(0)
			t.expect(Rewards.share(played(0.5, 0 / 0))).toBe(0)
			t.expect(Rewards.share(played(0.5, nil))).toBe(0.5) -- no seconds: only the share floor applies
			t.expect(Rewards.share(result())).toBe(1)
		end)

		t.it("reads the floor from the config", function()
			local config = table.clone(ProgressionConfig) :: any
			config.Participation = { MinShare = 0, MinSeconds = 0 }
			t.expect(Rewards.share(played(0.01, 6), config)).toBe(0.01)
			t.expect(amounts(Rewards.compute(played(0.01, 6), TEAM_ALPHA_WINS, nil, config)).Win).toBe(12)
		end)
	end)

	t.describe("level curve", function()
		t.it("needs 800 + 350 * level XP per level", function()
			local level, xp, levels = Rewards.applyXp(1, 0, 1149)
			t.expect({ level, xp, levels }).toEqual({ 1, 1149, 0 })
			level, xp, levels = Rewards.applyXp(1, 0, 1150)
			t.expect({ level, xp, levels }).toEqual({ 2, 0, 1 })
			level, xp, levels = Rewards.applyXp(2, 1499, 1)
			t.expect({ level, xp, levels }).toEqual({ 3, 0, 1 })
		end)

		t.it("levels up several times at once and carries the remainder", function()
			-- 100 + 5000 = 5100: -1150 (L1) -1500 (L2) -1850 (L3) = 600 left at L4 (needs 2200)
			local level, xp, levels = Rewards.applyXp(1, 100, 5000)
			t.expect({ level, xp, levels }).toEqual({ 4, 600, 3 })
			-- one capped match (1200 + 20000 turf) from level 1
			level, xp, levels = Rewards.applyXp(1, 0, 21200)
			t.expect({ level, xp, levels }).toEqual({ 9, 2200, 8 })
		end)

		t.it("stops at the max level", function()
			local max = ProgressionConfig.Level.Max
			local level, xp, levels = Rewards.applyXp(max - 1, 0, 10 ^ 9)
			t.expect(level).toBe(max)
			t.expect(levels).toBe(1)
			t.expect(xp).toBe(ProgressionConfig.XpToNextLevel(max))
			level, xp, levels = Rewards.applyXp(max, xp, 5000)
			t.expect({ level, levels }).toEqual({ max, 0 })
		end)

		t.it("ignores garbage inputs", function()
			local level, xp, levels = Rewards.applyXp(0 / 0, -50, 0 / 0)
			t.expect({ level, xp, levels }).toEqual({ 1, 0, 0 })
		end)

		t.it("sums lifetime XP per level", function()
			t.expect(Rewards.totalXpToReach(1)).toBe(0)
			t.expect(Rewards.totalXpToReach(4)).toBe(1150 + 1500 + 1850)
		end)
	end)
end
