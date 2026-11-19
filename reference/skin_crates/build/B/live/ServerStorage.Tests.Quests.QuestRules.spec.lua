--!strict
-- Quests/QuestRules (weekly quests build, lead, 2026-10-10; reference/quests/PLAN.md §4): the pure rules —
-- QuestWeek (Monday 00:00 UTC weeks, the countdown text), QuestDraw (one quest per tier, no shared category, owned
-- guns only, rotation-only modes, last week avoided, deterministic), QuestMatch (what an event adds, Round scope)
-- and the catalog check.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local QuestCatalog = require(ReplicatedStorage.Shared.Config.QuestCatalog)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local QuestMatch = require(ReplicatedStorage.Shared.Quests.QuestMatch)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MONDAY_2026_10_05 = 1791158400 -- 2026-10-05 00:00:00 UTC

local function owned(list: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, id in list do
		set[id] = true
	end
	return set
end

local function starterContext(): QuestDraw.Context
	return { Owned = owned(ItemCatalog.StarterItems), Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
end

local function allContext(): QuestDraw.Context
	return { Owned = owned(ItemCatalog.Arsenal), Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
end

return function(t: TestKit.Context)
	t.describe("QuestWeek", function()
		t.it("turns at Monday 00:00 UTC (week 2961 = 2026-10-05 .. 2026-10-12)", function()
			t.expect(QuestConfig.WeekAnchor).toBe(345600)
			t.expect(QuestWeek.weekOf(MONDAY_2026_10_05)).toBe(2961)
			t.expect(QuestWeek.weekOf(MONDAY_2026_10_05 - 1)).toBe(2960)
			t.expect(QuestWeek.weekOf(MONDAY_2026_10_05 + 604799)).toBe(2961)
			t.expect(QuestWeek.weekOf(MONDAY_2026_10_05 + 604800)).toBe(2962)
			t.expect(QuestWeek.startsAt(2961)).toBe(MONDAY_2026_10_05)
			t.expect(QuestWeek.resetsAt(2961)).toBe(MONDAY_2026_10_05 + 604800)
			t.expect(os.date("!%A %H:%M", QuestWeek.startsAt(2961))).toBe("Monday 00:00")
		end)

		t.it("moves with ResetOffsetHours", function()
			local config = { WeekAnchor = 345600, ResetOffsetHours = 14 }
			t.expect(QuestWeek.startsAt(2961, config)).toBe(MONDAY_2026_10_05 + 14 * 3600)
			t.expect(QuestWeek.weekOf(MONDAY_2026_10_05 + 13 * 3600, config)).toBe(2960)
		end)

		t.it("writes the countdown as days/hours/minutes, then minutes/seconds", function()
			t.expect(QuestWeek.timeLeftText(604800 - 1)).toBe("6D 23H 59M")
			t.expect(QuestWeek.timeLeftText(86400 * 2 + 3 * 3600 + 5 * 60)).toBe("2D 03H 05M")
			t.expect(QuestWeek.timeLeftText(3600 * 5 + 61)).toBe("05H 01M")
			t.expect(QuestWeek.timeLeftText(3599)).toBe("59M 59S")
			t.expect(QuestWeek.timeLeftText(9)).toBe("00M 09S")
			t.expect(QuestWeek.timeLeftText(0)).toBe("00M 00S")
			t.expect(QuestWeek.timeLeftText(-5)).toBe("00M 00S")
			t.expect(QuestWeek.timeLeftText(0 / 0)).toBe("00M 00S")
		end)
	end)

	t.describe("QuestCatalog", function()
		t.it("passes the catalog check (sources, weights, targets, rewards, text length, a full starter draw)", function()
			local problems = QuestDraw.validateCatalog()
			t.expect(table.concat(problems, "\n")).toBe("")
		end)

		t.it("has the plan's pool: 27 templates, about 90 quests with the gun variants", function()
			t.expect(#QuestCatalog.Ids).toBe(27)
			local guns = #QuestDraw.weapons(allContext())
			local count = 0
			for _, id in QuestCatalog.Ids do
				local template = QuestCatalog.Templates[id]
				local tiers = 0
				for _ in template.Targets do
					tiers += 1
				end
				local variants = if template.Filter and template.Filter.Weapon == "$weapon" then guns else 1
				count += tiers * variants
			end
			t.expect(guns).toBe(6)
			t.expect(count).toBeGreaterThanOrEqual(85)
		end)

		t.it("pays Easy 250 / Medium 500 / Hard 1,000 coins (decision Q2)", function()
			t.expect(QuestConfig.Rewards.Easy).toEqual({ Kind = "Coins", Amount = 250 })
			t.expect(QuestConfig.Rewards.Medium).toEqual({ Kind = "Coins", Amount = 500 })
			t.expect(QuestConfig.Rewards.Hard).toEqual({ Kind = "Coins", Amount = 1000 })
		end)

		t.it("uses the HUD's double-splat window", function()
			local ok, KillFeats = pcall(function()
				return require(
					(StarterPlayer :: any).StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.KillFeats
				) :: any
			end)
			if ok and KillFeats ~= nil then
				t.expect(QuestConfig.ChainWindow).toBe(KillFeats.ChainWindow)
			end
		end)
	end)

	t.describe("QuestDraw", function()
		t.it("gives one quest per tier, Easy / Medium / Hard, with different categories", function()
			for userId = 1, 40 do
				local slots = QuestDraw.draw(userId * 7919, 2961, allContext())
				t.expect(#slots).toBe(3)
				local categories: { [string]: boolean } = {}
				for i, slot in slots do
					t.expect(slot.Tier).toBe(QuestConfig.Tiers[i])
					t.expect(slot.Progress).toBe(0)
					t.expect(slot.Paid).toBe(false)
					t.expect(slot.DoneAt).toBe(0)
					t.expect(slot.Reward).toEqual(QuestConfig.Rewards[slot.Tier])
					local category = QuestCatalog.Templates[slot.Template].Category
					t.expect(categories[category]).toBeNil()
					categories[category] = true
					t.expect(#slot.Text <= QuestConfig.MaxTextLength).toBe(true)
				end
			end
		end)

		t.it("is the same draw for the same player and week, and differs between players and weeks", function()
			local a = QuestDraw.draw(2353469988, 2961, allContext())
			local b = QuestDraw.draw(2353469988, 2961, allContext())
			t.expect(a).toEqual(b)
			local differs = 0
			for userId = 1, 20 do
				local x = QuestDraw.draw(userId, 2961, allContext())
				local y = QuestDraw.draw(userId, 2962, allContext())
				if x[1].Text ~= y[1].Text or x[2].Text ~= y[2].Text or x[3].Text ~= y[3].Text then
					differs += 1
				end
			end
			t.expect(differs).toBeGreaterThan(10)
		end)

		t.it("only picks guns the player owns", function()
			local context = starterContext()
			for userId = 1, 200 do
				for _, slot in QuestDraw.draw(userId, 2961, context) do
					local gun = slot.Variant.Weapon
					if gun ~= nil then
						t.expect(context.Owned[gun]).toBe(true)
						t.expect(string.find(slot.Text, ItemCatalog.Items[gun].DisplayName, 1, true) ~= nil).toBe(true)
					end
				end
			end
		end)

		t.it("only draws mode and pad quests that the rotation can host", function()
			local context: QuestDraw.Context = { Owned = owned(ItemCatalog.Arsenal), Modes = { TeamDeathmatch = true }, JumpPads = false }
			for userId = 1, 300 do
				for _, slot in QuestDraw.draw(userId, 2961, context) do
					t.expect(slot.Template ~= "FlagCaptures" and slot.Template ~= "CtfWins" and slot.Template ~= "JumpPads").toBe(true)
					t.expect(QuestDraw.possible(slot, context)).toBe(true)
				end
			end
		end)

		t.it("never draws a disabled template (Swim)", function()
			for userId = 1, 300 do
				for _, slot in QuestDraw.draw(userId, 2961, allContext()) do
					t.expect(slot.Template).never.toBe("Swim")
				end
			end
		end)

		t.it("avoids last week's templates while others are eligible", function()
			for userId = 1, 60 do
				local first = QuestDraw.draw(userId, 2961, allContext())
				local context = allContext()
				context.LastWeek = { first[1].Template, first[2].Template, first[3].Template }
				for _, slot in QuestDraw.draw(userId, 2962, context) do
					t.expect(table.find(context.LastWeek :: { string }, slot.Template)).toBeNil()
				end
			end
		end)

		t.it("replaces one slot with a different quest of the same tier and a free category", function()
			local slots = QuestDraw.draw(42, 2961, allContext())
			local fresh = QuestDraw.replace(slots, 2, 42, 2961, allContext())
			t.expect(fresh).never.toBeNil()
			local slot = fresh :: QuestDraw.Slot
			t.expect(slot.Tier).toBe("Medium")
			t.expect(slot.Template).never.toBe(slots[2].Template)
			local category = QuestCatalog.Templates[slot.Template].Category
			t.expect(category).never.toBe(QuestCatalog.Templates[slots[1].Template].Category)
			t.expect(category).never.toBe(QuestCatalog.Templates[slots[3].Template].Category)
		end)

		t.it("renders targets with thousands commas", function()
			t.expect((QuestDraw.render("Damage", "Hard"))).toBe("Deal 15,000 damage")
			t.expect((QuestDraw.render("SplatsWith", "Medium", { Weapon = "InkPistol" }))).toBe("Splat 25 enemies with the Ink Pistol")
			t.expect((QuestDraw.render("Mvp", "Hard"))).toBe("Be the MVP of a round")
			t.expect((QuestDraw.render("Wins", "Easy"))).toBe("Win a round")
			t.expect((QuestDraw.render("Wins", "Medium"))).toBe("Win 3 rounds")
			t.expect((QuestDraw.render("CtfWins", "Easy"))).toBe("Win a Capture the Flag round")
			t.expect((QuestDraw.render("TdmWins", "Easy"))).toBe("Win a Team Deathmatch round")
			t.expect(QuestDraw.commas(1234567)).toBe("1,234,567")
			t.expect(QuestDraw.commas(999)).toBe("999")
		end)
	end)

	t.describe("QuestMatch", function()
		local function slot(template: string, target: number, progress: number?, weapon: string?)
			return { Template = template, Variant = { Weapon = weapon }, Target = target, Progress = progress or 0 }
		end

		t.it("counts only its own source, with the template's filters", function()
			t.expect(QuestMatch.amount(slot("Splats", 15), { Source = "Splat" })).toBe(1)
			t.expect(QuestMatch.amount(slot("Splats", 15), { Source = "Assist" })).toBe(0)
			local pistol = slot("SplatsWith", 10, 0, "InkPistol")
			t.expect(QuestMatch.amount(pistol, { Source = "Splat", WeaponId = "InkPistol" })).toBe(1)
			t.expect(QuestMatch.amount(pistol, { Source = "Splat", WeaponId = "InkAK" })).toBe(0)
			t.expect(QuestMatch.amount(pistol, { Source = "Splat", SubWeaponId = "InkGrenade" })).toBe(0)
			t.expect(QuestMatch.amount(slot("GrenadeSplats", 5), { Source = "Splat", SubWeaponId = "InkGrenade" })).toBe(1)
			t.expect(QuestMatch.amount(slot("HeadHits", 5), { Source = "Splat", Headshot = false })).toBe(0)
			t.expect(QuestMatch.amount(slot("HeadHits", 5), { Source = "Splat", Headshot = true })).toBe(1)
			t.expect(QuestMatch.amount(slot("LongShots", 5), { Source = "Splat", Distance = 39.9 })).toBe(0)
			t.expect(QuestMatch.amount(slot("LongShots", 5), { Source = "Splat", Distance = 40 })).toBe(1)
			t.expect(QuestMatch.amount(slot("TdmWins", 1), { Source = "Win", ModeId = "CaptureTheFlag" })).toBe(0)
			t.expect(QuestMatch.amount(slot("TdmWins", 1), { Source = "Win", ModeId = "TeamDeathmatch" })).toBe(1)
			t.expect(QuestMatch.amount(slot("Wins", 1), { Source = "Win", ModeId = "CaptureTheFlag" })).toBe(1)
		end)

		t.it("adds amounts, floors them and ignores broken ones", function()
			t.expect(QuestMatch.amount(slot("Damage", 2500), { Source = "Damage", Amount = 37.8 })).toBe(37)
			t.expect(QuestMatch.amount(slot("Damage", 2500), { Source = "Damage", Amount = -5 })).toBe(0)
			t.expect(QuestMatch.amount(slot("Damage", 2500), { Source = "Damage", Amount = 0 / 0 })).toBe(0)
		end)

		t.it("caps Week progress at the target", function()
			local s = slot("Damage", 2500, 2400)
			local progress = QuestMatch.advance(s, { Source = "Damage", Amount = 300 })
			t.expect(progress).toBe(2500)
			s.Progress = progress
			t.expect(QuestMatch.done(s)).toBe(true)
		end)

		t.it("keeps the best single round for Round scope", function()
			local s = slot("RoundSplats", 10, 6)
			local progress, round = QuestMatch.advance(s, { Source = "Splat" }, 0)
			t.expect(progress).toBe(6) -- this round: 1, best so far: 6
			t.expect(round).toBe(1)
			for _ = 1, 6 do
				progress, round = QuestMatch.advance(s, { Source = "Splat" }, round)
				s.Progress = progress
			end
			t.expect(round).toBe(7)
			t.expect(s.Progress).toBe(7)
			t.expect(QuestMatch.scope(s)).toBe("Round")
		end)
	end)
end
