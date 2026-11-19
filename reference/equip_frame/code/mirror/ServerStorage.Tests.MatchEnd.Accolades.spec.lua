--!strict
-- MatchEnd/Accolades (match end build, helper A, 2026-10-09; reference/match_end/CONTRACT.md §4, PLAN.md §7.1): the
-- top-5 award titles as data (decided D8), each rule at its bar, at most MatchEndConfig.Awards.MaxPerPlayer best first
-- (the MVP title leads, then how far past the bar), the "Top5" fallback, describe(), and the weapon classes the
-- class awards read (Sharpshooter / Demolisher / Close Quarters).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Accolades = require(ReplicatedStorage.Shared.Modes.Accolades)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type AwardStats = Accolades.AwardStats

-- Stats that earn nothing, with `overrides` on top.
local function stats(overrides: { [string]: any }?): AwardStats
	local base: { [string]: any } = {
		Kills = 0,
		Deaths = 0,
		Assists = 0,
		Captures = 0,
		Returns = 0,
		Headshots = 0,
		Dominations = 0,
		BestStreak = 0,
		Score = 0,
		IsMvp = false,
		ClassKills = {},
	}
	if overrides ~= nil then
		for key, value in overrides do
			base[key] = value
		end
	end
	return (base :: any) :: AwardStats
end

-- Every award `s` earns (no limit), best first.
local function all(s: AwardStats): ({ string }, { number })
	return Accolades.pick(s, #Accolades.List)
end

return function(t: TestKit.Context)
	t.describe("the list", function()
		t.it("holds PLAN.md §7.1's titles in order, with unique ids", function()
			local ids, titles = {}, {}
			local seen: { [string]: boolean } = {}
			for _, award in Accolades.List do
				table.insert(ids, award.Id)
				table.insert(titles, award.Title)
				t.expect(seen[award.Id]).toBeNil()
				seen[award.Id] = true
			end
			t.expect(ids).toEqual({
				"Mvp",
				"Mercenary",
				"TeamPlayer",
				"FlagRunner",
				"FlagGuardian",
				"Headhunter",
				"Unstoppable",
				"Dominator",
				"Survivor",
				"Sharpshooter",
				"Demolisher",
				"CloseQuarters",
				"Top5",
			})
			t.expect(titles).toEqual({
				"MVP",
				"Mercenary",
				"Team Player",
				"Flag Runner",
				"Flag Guardian",
				"Headhunter",
				"Unstoppable",
				"Dominator",
				"Survivor",
				"Sharpshooter",
				"Demolisher",
				"Close Quarters",
				"Top 5",
			})
			t.expect(Accolades.FallbackId).toBe("Top5")
		end)

		t.it("gives every rule a positive bar", function()
			for _, award in Accolades.List do
				if award.Min ~= nil then
					t.expect(award.Min > 0).toBe(true)
				end
				if not award.Fallback and not award.Mvp then
					t.expect(award.Min ~= nil or award.Max ~= nil).toBe(true)
				end
			end
		end)
	end)

	t.describe("rules", function()
		-- { id, the stats at the bar, the stats just under it, the value its reason shows }
		local cases: { { any } } = {
			{ "Mercenary", { Kills = 5 }, { Kills = 4 }, 5 },
			{ "TeamPlayer", { Assists = 4 }, { Assists = 3 }, 4 },
			{ "FlagRunner", { Captures = 1 }, { Captures = 0 }, 1 },
			{ "FlagGuardian", { Returns = 2 }, { Returns = 1 }, 2 },
			{ "Headhunter", { Headshots = 3 }, { Headshots = 2 }, 3 },
			{ "Unstoppable", { BestStreak = 5 }, { BestStreak = 4 }, 5 },
			{ "Dominator", { Dominations = 2 }, { Dominations = 1 }, 2 },
			{ "Sharpshooter", { ClassKills = { Sniper = 3 } }, { ClassKills = { Sniper = 2, Rocket = 9 } }, 3 },
			{ "Demolisher", { ClassKills = { Rocket = 3 } }, { ClassKills = { Rocket = 2, Shotgun = 9 } }, 3 },
			{ "CloseQuarters", { ClassKills = { Shotgun = 3 } }, { ClassKills = { Shotgun = 2, Sniper = 9 } }, 3 },
		}
		for _, case in cases do
			local id, at, under, value = case[1], case[2], case[3], case[4]
			t.it(string.format("%s qualifies at its bar and not under it", id), function()
				local ids, values = all(stats(at))
				local index = table.find(ids, id)
				t.expect(index).never.toBeNil()
				t.expect(values[index :: number]).toBe(value)
				t.expect((all(stats(under)))).never.toContain(id)
			end)
		end

		t.it("Survivor: at most 2 deaths with at least 3 kills; the reason shows the deaths", function()
			local ids, values = all(stats({ Kills = 3, Deaths = 2 }))
			t.expect(ids).toEqual({ "Survivor" })
			t.expect(values).toEqual({ 2 })
			t.expect((all(stats({ Kills = 3, Deaths = 3 })))).never.toContain("Survivor")
			t.expect((all(stats({ Kills = 2, Deaths = 0 })))).never.toContain("Survivor")
			t.expect((all(stats({ Kills = 4, Deaths = 0 })))).toContain("Survivor")
		end)

		t.it("MVP: only the MVP, always first, and the value is its score", function()
			local ids, values = Accolades.pick(stats({ IsMvp = true, Score = 2350, Kills = 40 }))
			t.expect(ids[1]).toBe("Mvp")
			t.expect(values[1]).toBe(2350)
			t.expect((all(stats({ Score = 2350, Kills = 40 })))).never.toContain("Mvp")
		end)
	end)

	t.describe("pick", function()
		t.it("keeps at most MatchEndConfig.Awards.MaxPerPlayer (3), or the max given (at least 1)", function()
			t.expect(MatchEndConfig.Awards.MaxPerPlayer).toBe(3)
			local busy = stats({
				IsMvp = true,
				Score = 3000,
				Kills = 30,
				Assists = 9,
				Headshots = 8,
				BestStreak = 12,
				Dominations = 3,
				ClassKills = { Sniper = 10 },
			})
			local ids, values = Accolades.pick(busy)
			t.expect(#ids).toBe(3)
			t.expect(#values).toBe(3)
			t.expect(#(Accolades.pick(busy, 5))).toBe(5)
			t.expect(#(Accolades.pick(busy, 0))).toBe(1)
			t.expect(#(all(busy))).toBe(8)
		end)

		t.it("puts the MVP first, then whoever went furthest past the bar, ties in list order", function()
			-- Mercenary 15/5 = 3, Unstoppable 6/5 = 1.2, Team Player 4/4 = 1, Headhunter 3/3 = 1
			local s = stats({ Kills = 15, Deaths = 9, BestStreak = 6, Assists = 4, Headshots = 3 })
			local ids, values = all(s)
			t.expect(ids).toEqual({ "Mercenary", "Unstoppable", "TeamPlayer", "Headhunter" })
			t.expect(values).toEqual({ 15, 6, 4, 3 })
			local mvpIds = Accolades.pick(stats({ IsMvp = true, Score = 1, Kills = 15, Deaths = 9, BestStreak = 6 }))
			t.expect(mvpIds).toEqual({ "Mvp", "Mercenary", "Unstoppable" })
			-- Survivor with no deaths (3/1 = 3) beats 10 kills (2)
			local clean = all(stats({ Kills = 10, Deaths = 0 }))
			t.expect(clean).toEqual({ "Survivor", "Mercenary" })
		end)

		t.it("falls back to Top5 (value 0) only when nothing else qualifies", function()
			local ids, values = Accolades.pick(stats())
			t.expect(ids).toEqual({ "Top5" })
			t.expect(values).toEqual({ 0 })
			t.expect((Accolades.pick(stats({ Kills = 5, Deaths = 3 })))).toEqual({ "Mercenary" })
			local fromNothing = Accolades.pick(nil :: any)
			t.expect(fromNothing).toEqual({ "Top5" })
		end)
	end)

	t.describe("describe", function()
		t.it("gives each title and its reason with the value", function()
			local function both(id: string, value: number): { string }
				local title, reason = Accolades.describe(id, value)
				return { title, reason }
			end
			t.expect(both("Mvp", 2350)).toEqual({ "MVP", "Top score!" })
			t.expect(both("Mercenary", 14)).toEqual({ "Mercenary", "Got 14 kills!" })
			t.expect(both("TeamPlayer", 6)).toEqual({ "Team Player", "6 assists!" })
			t.expect(both("FlagRunner", 2)).toEqual({ "Flag Runner", "Captured 2 flags!" })
			t.expect(both("FlagRunner", 1)).toEqual({ "Flag Runner", "Captured 1 flag!" })
			t.expect(both("FlagGuardian", 3)).toEqual({ "Flag Guardian", "Returned 3 flags!" })
			t.expect(both("Headhunter", 4)).toEqual({ "Headhunter", "4 headshot kills!" })
			t.expect(both("Unstoppable", 9)).toEqual({ "Unstoppable", "9 kill streak!" })
			t.expect(both("Dominator", 2)).toEqual({ "Dominator", "Dominated 2 times!" })
			t.expect(both("Survivor", 0)).toEqual({ "Survivor", "Only 0 deaths!" })
			t.expect(both("Survivor", 1)).toEqual({ "Survivor", "Only 1 death!" })
			t.expect(both("Sharpshooter", 5)).toEqual({ "Sharpshooter", "5 sniper kills!" })
			t.expect(both("Demolisher", 3)).toEqual({ "Demolisher", "3 rocket kills!" })
			t.expect(both("CloseQuarters", 7)).toEqual({ "Close Quarters", "7 shotgun kills!" })
			t.expect(both("Top5", 0)).toEqual({ "Top 5", "Top 5 finish!" })
		end)

		t.it("rounds the value and turns an unknown id into empty texts", function()
			local _, reason = Accolades.describe("Mercenary", 13.6)
			t.expect(reason).toBe("Got 14 kills!")
			local title, empty = Accolades.describe("Bruiser", 5)
			t.expect(title).toBe("")
			t.expect(empty).toBe("")
			local nilTitle = Accolades.describe(nil :: any, 1)
			t.expect(nilTitle).toBe("")
		end)

		t.it("describes every id pick can return", function()
			for _, award in Accolades.List do
				local title, reason = Accolades.describe(award.Id, 3)
				t.expect(title).toBe(award.Title)
				t.expect(#reason > 0).toBe(true)
				t.expect(string.find(reason, "%", 1, true)).toBeNil()
			end
		end)
	end)

	t.describe("weapon classes", function()
		t.it("classes today's arsenal the way the game tells its guns apart", function()
			local classes = Accolades.WeaponClasses
			t.expect(classes.InkSniper).toBe("Sniper")
			t.expect(classes.InkRPG).toBe("Rocket")
			t.expect(classes.InkShotgun).toBe("Shotgun")
			t.expect(classes.InkAK).toBe("Rifle")
			t.expect(classes.InkBurstRifle).toBe("Rifle")
			t.expect(classes.InkPistol).toBe("Pistol")
			t.expect(classes.InkGrenade).toBe("Grenade")
			t.expect(Accolades.classOf("InkSniper")).toBe("Sniper")
			t.expect(Accolades.classOf("NotAWeapon")).toBeNil()
			t.expect(Accolades.classOf(nil)).toBeNil()
		end)

		t.it("has a class for every WeaponConfig weapon and every SubWeaponConfig bomb", function()
			local missing: { string } = {}
			for id in (WeaponConfig :: any).Weapons do
				if Accolades.classOf(id) == nil then
					table.insert(missing, id)
				end
			end
			for id, entry in (SubWeaponConfig :: any).Subs do
				if entry.Kind == "Bomb" and Accolades.classOf(id) ~= "Grenade" then
					table.insert(missing, id)
				end
			end
			t.expect(missing).toEqual({})
		end)

		t.it("adds up splats per class from a row's WeaponKills", function()
			t.expect(Accolades.classKills({ InkSniper = 2, InkAK = 3, InkBurstRifle = 1, InkRPG = 4, Unknown = 9 })).toEqual({
				Sniper = 2,
				Rifle = 4,
				Rocket = 4,
			})
			t.expect(Accolades.classKills({ InkShotgun = 0, InkGrenade = 0 / 0 })).toEqual({})
			t.expect(Accolades.classKills(nil)).toEqual({})
		end)
	end)
end
