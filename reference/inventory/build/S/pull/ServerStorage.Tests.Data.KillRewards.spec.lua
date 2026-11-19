--!strict
-- Data/KillRewards (2026-10-07, Figma "Gameplay Polishing"): the coins one splat earns (Shared/Modes/KillRewards),
-- shared by the match payout (MatchMachine counts, Rewards pays) and the HUD's points feed (CombatTextScreen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local Rewards = require(game:GetService("ServerScriptService").Server.Services.ProgressionService.Rewards)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	local rates = ProgressionConfig.Currency
	local dominating = ProgressionConfig.KillBonuses.DominatingStreak

	t.describe("KillRewards", function()
		t.it("pays PerSplat for a splat, + PerHeadshot when the finishing hit was a head hit", function()
			local plain = KillRewards.forSplat(false, 1, nil)
			t.expect(plain.Splat).toBe(rates.PerSplat)
			t.expect(plain.Headshot).toBe(0)
			t.expect(plain.Total).toBe(rates.PerSplat)
			t.expect(plain.Lines).toEqual({ { Kind = "Splat", Label = "Eliminated", Amount = rates.PerSplat } })
			local head = KillRewards.forSplat(true, 1, nil)
			t.expect(head.Headshot).toBe(rates.PerHeadshot)
			t.expect(head.Total).toBe(rates.PerSplat + rates.PerHeadshot)
			t.expect(head.Lines[2]).toEqual({ Kind = "Headshot", Label = "Headshot", Amount = rates.PerHeadshot })
		end)

		t.it("adds Dominating once: on the splat that brings the streak to KillBonuses.DominatingStreak", function()
			t.expect(KillRewards.isDominating(dominating)).toBe(true)
			t.expect(KillRewards.forSplat(false, dominating - 1, nil).Dominating).toBe(0)
			local reward = KillRewards.forSplat(true, dominating, nil)
			t.expect(reward.Dominating).toBe(rates.PerDominating)
			t.expect(reward.Total).toBe(rates.PerSplat + rates.PerHeadshot + rates.PerDominating)
			t.expect(reward.Lines[3]).toEqual({ Kind = "Dominating", Label = "Dominating!", Amount = rates.PerDominating })
			t.expect(KillRewards.forSplat(false, dominating + 1, nil).Dominating).toBe(0)
		end)

		t.it("reads the rates like Rewards.resolveRates (a mode without overrides: the defaults)", function()
			t.expect(KillRewards.rates("TurfWar")).toEqual({
				PerSplat = rates.PerSplat,
				PerHeadshot = rates.PerHeadshot,
				PerDominating = rates.PerDominating,
				PerAssist = rates.PerAssist,
			})
		end)

		-- (2026-10-08, user request: coins for "Assisting")
		t.it("pays PerAssist for an assist, with an Assisting line", function()
			t.expect(rates.PerAssist).toBeGreaterThan(0)
			local reward = KillRewards.forAssist(nil)
			t.expect(reward.Assist).toBe(rates.PerAssist)
			t.expect(reward.Total).toBe(rates.PerAssist)
			t.expect(reward.Lines).toEqual({ { Kind = "Assist", Label = "Assisting", Amount = rates.PerAssist } })
		end)

		t.it("an assist is a listed helper that is neither the killer nor the victim", function()
			local event = { VictimId = 2, KillerId = 1, AssistIds = { 3, 4 } }
			t.expect(KillRewards.isAssist(event, 3)).toBe(true)
			t.expect(KillRewards.isAssist(event, 4)).toBe(true)
			t.expect(KillRewards.isAssist(event, 1)).toBe(false)
			t.expect(KillRewards.isAssist(event, 2)).toBe(false)
			t.expect(KillRewards.isAssist(event, 5)).toBe(false)
			t.expect(KillRewards.isAssist({ VictimId = 2, KillerId = 3, AssistIds = { 3 } }, 3)).toBe(false)
			t.expect(KillRewards.isAssist({ VictimId = 2 }, 3)).toBe(false)
			t.expect(KillRewards.isAssist(nil, 3)).toBe(false)
			t.expect(KillRewards.isAssist(event, nil)).toBe(false)
		end)

		t.it("(2026-10-08) advanceStreak: a splat ends the victim's streak, a credited splat adds one to the killer's", function()
			local streaks: { [number]: number } = {}
			t.expect(KillRewards.advanceStreak(streaks, { VictimId = 2, KillerId = 1 })).toBe(1)
			t.expect(KillRewards.advanceStreak(streaks, { VictimId = 3, KillerId = 1 })).toBe(2)
			local third = KillRewards.advanceStreak(streaks, { VictimId = 4, KillerId = 1 })
			t.expect(third).toBe(dominating)
			t.expect(KillRewards.forSplat(false, third, nil).Dominating).toBe(rates.PerDominating)
			-- the killer is splatted: its streak starts over
			t.expect(KillRewards.advanceStreak(streaks, { VictimId = 1, KillerId = 2 })).toBe(1)
			t.expect(streaks[1]).toBe(0)
			t.expect(KillRewards.advanceStreak(streaks, { VictimId = 5, KillerId = 1 })).toBe(1)
			-- nobody credited (the sea, a self splat): the victim's streak still ends, nobody gains
			t.expect(KillRewards.advanceStreak(streaks, { VictimId = 2 })).toBe(0)
			t.expect(streaks[2]).toBe(0)
			t.expect(KillRewards.advanceStreak(streaks, { VictimId = 1, KillerId = 1 })).toBe(0)
			t.expect(streaks[1]).toBe(0)
			t.expect(KillRewards.advanceStreak(streaks, nil)).toBe(0)
			t.expect(KillRewards.advanceStreak(streaks, { KillerId = 1 })).toBe(0)
		end)

		t.it("the match payout pays the same coins per assist as the feed shows", function()
			local winner = { Kind = "Team", TeamId = 1 }
			local base = Rewards.compute({ CombatantId = 1, TeamId = 1, Kills = 0, Assists = 0 }, winner, nil)
			local helped = Rewards.compute({ CombatantId = 1, TeamId = 1, Kills = 0, Assists = 2 }, winner, nil)
			t.expect(helped.Currency - base.Currency).toBe(2 * KillRewards.forAssist(nil).Total)
		end)
	end)
end
