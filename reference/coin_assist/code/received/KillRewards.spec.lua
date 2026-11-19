--!strict
-- Data/KillRewards (2026-10-07, Figma "Gameplay Polishing"): the coins one splat earns (Shared/Modes/KillRewards),
-- shared by the match payout (MatchMachine counts, Rewards pays) and the HUD's points feed (CombatTextScreen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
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
			})
		end)
	end)
end
