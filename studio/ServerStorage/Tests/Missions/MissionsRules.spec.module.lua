--!strict
--[[
	Missions/MissionsRules (Missions build, ms-systems, 2026-11-04; reference/missions/build/CONTRACT.md §3-§4, PLAN.md D2 D4
	D5 D7): the pure Shared/Missions modules on plain tables, no services:
	  * MissionsDay: the UTC day, 00:00 UTC resets;
	  * MissionsDraw: 6 distinct Easy QuestCatalog challenges a day, deterministic per player + day, spread over
	    categories, yesterday avoided, RESET / top-up / swap streams, the catalog check;
	  * MissionsRules: prepare (first draw, rollover, season), counting (QuestMatch), claim checks, RESET rules;
	  * MissionsTrack: XP -> tiers, rewards, names, claimable, the config check;
	  * MissionsStore: reconcile (repair, never wipe) and validate (strict shape);
	  * MissionsView: the CONTRACT §3 view, claimableCount, the sample;
	  * RequestSchemas: the two requests' validators.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local QuestCatalog = require(ReplicatedStorage.Shared.Config.QuestCatalog)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Missions = ReplicatedStorage.Shared.Missions
local MissionsDay = require(Missions.MissionsDay)
local MissionsDraw = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsDraw) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsRules = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsRules) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsStore = require(game:GetService("ServerScriptService").Server.Services.MissionsService.MissionsStore) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsTrack = require(Missions.MissionsTrack)
local MissionsView = require(Missions.MissionsView)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC
local DAY = 20761
local WEEK = 2965 -- the quest week holding DAY
local OWNED = { InkAK = true, InkPistol = true, InkGrenade = true }
local ALL = { Owned = OWNED, Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }

local function templates(slots: { any }): { string }
	local list: { string } = {}
	for _, slot in slots do
		table.insert(list, slot.Template)
	end
	return list
end

local function slot(template: string, progress: number?, claimed: boolean?): any
	local made = MissionsDraw.makeSlot(template, nil) :: any
	made.Progress = math.min(progress or 0, made.Target)
	made.Claimed = claimed == true
	return made
end

-- The sample day: Splats 15, Turf 1000, HeadHits 5, Damage 2500, CoinsEarned 500, JumpPads 10.
local function sampleDay(): any
	return MissionsStore.new(DAY, {
		slot("Splats"),
		slot("Turf"),
		slot("HeadHits"),
		slot("Damage"),
		slot("CoinsEarned"),
		slot("JumpPads"),
	}, {}, { Season = 1, Xp = 0, Claimed = {} })
end

local function weekly(done: number, week: number?): any
	local slots = {}
	for i = 1, 3 do
		table.insert(slots, { Progress = if i <= done then 5 else 0, Target = 5, Paid = i <= done })
	end
	return { Week = week or WEEK, Slots = slots, LastWeek = {} }
end

return function(t: TestKit.Context)
	t.describe("MissionsDay", function()
		t.it("counts UTC days and resets at 00:00 UTC", function()
			t.expect(MissionsDay.dayOf(DAY0)).toBe(DAY)
			t.expect(MissionsDay.dayOf(DAY0 - 1)).toBe(DAY - 1)
			t.expect(MissionsDay.dayOf(DAY0 + 86399)).toBe(DAY)
			t.expect(MissionsDay.startsAt(DAY)).toBe(DAY0)
			t.expect(MissionsDay.resetsAt(DAY)).toBe(DAY0 + 86400)
			t.expect(MissionsDay.timeLeftText(19 * 3600 + 14 * 60 + 5)).toBe("19H 14M")
			t.expect(MissionsDay.timeLeftText(59)).toBe("00M 59S")
		end)
	end)

	t.describe("MissionsDraw", function()
		t.it("passes its own catalog check (every text fits; a brand-new player gets a full distinct day)", function()
			t.expect(MissionsDraw.validate()).toEqual({})
			t.expect(MissionsTrack.validate()).toEqual({})
		end)

		t.it("draws SlotsPerDay distinct templates at their Easy targets with the daily reward", function()
			local slots = MissionsDraw.draw(4001, DAY, ALL)
			t.expect(#slots).toBe(MissionsConfig.SlotsPerDay)
			local seen: { [string]: boolean } = {}
			for _, entry in slots do
				local template = QuestCatalog.Templates[entry.Template]
				t.expect(template).never.toBeNil()
				t.expect(entry.Target).toBe(template.Targets.Easy)
				t.expect(template.Scope == "Round").toBe(false)
				t.expect(seen[entry.Template] == nil).toBe(true)
				seen[entry.Template] = true
				t.expect(entry.Progress).toBe(0)
				t.expect(entry.Claimed).toBe(false)
				t.expect(entry.Coins).toBe(250)
				t.expect(entry.Gems).toBe(10)
				t.expect(MissionsStore.validSlot(entry)).toBe(true)
			end
		end)

		t.it("is deterministic per player + day and differs between players and days", function()
			local a = templates(MissionsDraw.draw(4001, DAY, ALL))
			t.expect(templates(MissionsDraw.draw(4001, DAY, ALL))).toEqual(a)
			local differs = 0
			for _, other in { templates(MissionsDraw.draw(4002, DAY, ALL)), templates(MissionsDraw.draw(4001, DAY + 1, ALL)) } do
				if table.concat(other, ",") ~= table.concat(a, ",") then
					differs += 1
				end
			end
			t.expect(differs >= 1).toBe(true)
		end)

		t.it("spreads a day over the categories before repeating one", function()
			local categories: { [string]: number } = {}
			local distinct = 0
			for _, entry in MissionsDraw.draw(4001, DAY, ALL) do
				local category = QuestCatalog.Templates[entry.Template].Category
				if categories[category] == nil then
					distinct += 1
				end
				categories[category] = (categories[category] or 0) + 1
			end
			t.expect(distinct >= 5).toBe(true) -- Splats, Weapon, Teamwork, Objective, Paint, Match, Movement: 7 here
		end)

		t.it("only draws templates whose requirements hold (modes, jump pads, owned guns)", function()
			for userId = 1, 20 do
				for _, entry in MissionsDraw.draw(userId, DAY, { Owned = OWNED, Modes = {}, JumpPads = false }) do
					local requires = QuestCatalog.Templates[entry.Template].Requires
					t.expect(requires == nil or (requires.Mode == nil and requires.JumpPads == nil)).toBe(true)
					if entry.Variant.Weapon ~= nil then
						t.expect(OWNED[entry.Variant.Weapon]).toBe(true)
					end
				end
			end
		end)

		t.it("avoids yesterday's templates while the pool allows", function()
			local yesterday = templates(MissionsDraw.draw(4001, DAY - 1, ALL))
			local ctx = { Owned = ALL.Owned, Modes = ALL.Modes, JumpPads = true, LastDay = yesterday }
			for _, entry in MissionsDraw.draw(4001, DAY, ctx) do
				t.expect(table.find(yesterday, entry.Template)).toBeNil()
			end
		end)

		t.it("RESET redraws only the given slots, never into a template of the day", function()
			local slots = MissionsDraw.draw(4001, DAY, ALL)
			local before = templates(slots)
			local fresh = MissionsDraw.redraw(slots, { 3, 5 }, 4001, DAY, ALL) :: any
			t.expect(fresh).never.toBeNil()
			t.expect(fresh[1]).toBeNil()
			for _, index in { 3, 5 } do
				t.expect(table.find(before, fresh[index].Template)).toBeNil()
			end
			t.expect(fresh[3].Template ~= fresh[5].Template).toBe(true)
			-- the same RESET on the same day is the same redraw
			local again = MissionsDraw.redraw(slots, { 3, 5 }, 4001, DAY, ALL) :: any
			t.expect(again[3].Template).toBe(fresh[3].Template)
		end)

		t.it("tops a short day up and swaps a slot, never duplicating a template", function()
			local slots = MissionsDraw.draw(4001, DAY, ALL)
			table.remove(slots, 2)
			table.remove(slots, 4)
			t.expect(MissionsDraw.fill(slots, 4001, DAY, ALL)).toBe(2)
			t.expect(#slots).toBe(6)
			local seen: { [string]: boolean } = {}
			for _, entry in slots do
				t.expect(seen[entry.Template] == nil).toBe(true)
				seen[entry.Template] = true
			end
			local swapped = MissionsDraw.swap(slots, 1, 4001, DAY, ALL) :: any
			t.expect(seen[swapped.Template] == nil).toBe(true)
		end)

		t.it("knows when a slot became impossible", function()
			t.expect(MissionsDraw.possible(slot("JumpPads"), ALL)).toBe(true)
			t.expect(MissionsDraw.possible(slot("JumpPads"), { Owned = OWNED, Modes = {}, JumpPads = false })).toBe(false)
			local gun = MissionsDraw.makeSlot("SplatsWith", { Weapon = "InkSniper" }) :: any
			t.expect(MissionsDraw.possible(gun, ALL)).toBe(false)
			t.expect(string.sub(gun.Text, 1, 26)).toBe("Splat 10 enemies with the ")
		end)
	end)

	t.describe("MissionsRules", function()
		t.it("prepare draws the first day, then keeps it (no change) until 00:00 UTC rolls it over", function()
			local profile: any = {}
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 3600, ALL)).toBe(true)
			t.expect(profile.Missions.Day).toBe(DAY)
			t.expect(#profile.Missions.Daily).toBe(6)
			t.expect(MissionsStore.validate(profile.Missions)).toBe(true)
			t.expect(MissionsRules.needsPrepare(profile.Missions, DAY0 + 3600, ALL)).toBe(false)
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 86399, ALL)).toBe(false)
			local first = templates(profile.Missions.Daily)
			profile.Missions.Daily[1].Progress = profile.Missions.Daily[1].Target -- done, never claimed: forfeited
			profile.Missions.Track.Xp = 450
			t.expect(MissionsRules.needsPrepare(profile.Missions, DAY0 + 86400, ALL)).toBe(true)
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 86400, ALL)).toBe(true)
			t.expect(profile.Missions.Day).toBe(DAY + 1)
			t.expect(profile.Missions.LastDay).toEqual(first)
			for _, entry in profile.Missions.Daily do
				t.expect(entry.Progress).toBe(0)
			end
			t.expect(profile.Missions.Track.Xp).toBe(450) -- the season track stays
		end)

		t.it("a new Track.Season starts a fresh track", function()
			local profile: any = { Missions = sampleDay() }
			profile.Missions.Track = { Season = 0 + 1, Xp = 900, Claimed = { 1, 2 } }
			local config = table.clone(MissionsConfig) :: any
			config.Track = table.clone(MissionsConfig.Track)
			config.Track.Season = 2
			t.expect(MissionsRules.prepare(profile, 4001, DAY0 + 10, ALL, config)).toBe(true)
			t.expect(profile.Missions.Track).toEqual({ Season = 2, Xp = 0, Claimed = {} })
		end)

		t.it("counts the weekly quests' events on open slots and marks the ones that finish", function()
			local stored = sampleDay()
			t.expect(MissionsRules.anyCounts(stored, { { Source = "FlagCapture" } })).toBe(false)
			t.expect(MissionsRules.anyCounts(stored, { { Source = "Splat", WeaponId = "InkAK" } })).toBe(true)
			local events = {}
			for _ = 1, 15 do
				table.insert(events, { Source = "Splat", WeaponId = "InkAK", Headshot = true })
			end
			t.expect(MissionsRules.count(stored, events, DAY0 + 50)).toEqual({ 1, 3 }) -- Splats 15/15, HeadHits 5/5
			t.expect(stored.Daily[1].DoneAt).toBe(DAY0 + 50)
			t.expect(stored.Daily[2].Progress).toBe(0)
			t.expect(MissionsRules.count(stored, { { Source = "Turf", Amount = 400 } }, DAY0 + 60)).toEqual({})
			t.expect(stored.Daily[2].Progress).toBe(400)
			-- done slots stop counting
			t.expect(MissionsRules.count(stored, events, DAY0 + 70)).toEqual({})
			t.expect(stored.Daily[1].Progress).toBe(15)
		end)

		t.it("claim checks: BadSlot, AlreadyClaimed, NotDone, then the grant", function()
			local stored = sampleDay()
			local now = DAY0 + 100
			local function check(kind: any, which: any): (boolean, string?, any)
				return MissionsRules.check(stored, weekly(0), kind, which, now)
			end
			t.expect(select(2, check("Daily", 7))).toBe("BadSlot")
			t.expect(select(2, check("Daily", 0))).toBe("BadSlot")
			t.expect(select(2, check("Weekly", 1))).toBe("BadSlot")
			t.expect(select(2, check("Special", 3))).toBe("BadSlot")
			t.expect(select(2, check("Tier", 20))).toBe("BadSlot")
			t.expect(select(2, check("Daily", 1))).toBe("NotDone")
			stored.Daily[1].Progress = 15
			local ok, _, grant = check("Daily", 1)
			t.expect(ok).toBe(true)
			t.expect(grant).toEqual({ Coins = 250, Gems = 10, Xp = 50 })
			MissionsRules.mark(stored, "Daily", 1, now)
			t.expect(stored.Daily[1].Claimed).toBe(true)
			t.expect(stored.Track.Xp).toBe(50)
			t.expect(select(2, check("Daily", 1))).toBe("AlreadyClaimed")
		end)

		t.it("Daily3 counts today's claims and is claimable once a day", function()
			local stored = sampleDay()
			local now = DAY0 + 100
			for i = 1, 3 do
				stored.Daily[i].Progress = stored.Daily[i].Target
				t.expect(select(2, MissionsRules.check(stored, nil, "Special", 1, now))).toBe("NotDone")
				MissionsRules.mark(stored, "Daily", i, now)
			end
			local ok, _, grant = MissionsRules.check(stored, nil, "Special", 1, now)
			t.expect(ok).toBe(true)
			t.expect(grant).toEqual({ Coins = 500, Gems = 0, Xp = 100 })
			MissionsRules.mark(stored, "Special", 1, now)
			t.expect(stored.Special.Daily3).toBe(DAY)
			t.expect(stored.Track.Xp).toBe(3 * 50 + 100)
			t.expect(select(2, MissionsRules.check(stored, nil, "Special", 1, now))).toBe("AlreadyClaimed")
		end)

		t.it("Weekly3 needs all of THIS week's weekly quests and is claimable once a quest week", function()
			local stored = sampleDay()
			local now = DAY0 + 100
			t.expect(select(2, MissionsRules.check(stored, weekly(2), "Special", 2, now))).toBe("NotDone")
			t.expect(select(2, MissionsRules.check(stored, weekly(3, WEEK - 1), "Special", 2, now))).toBe("NotDone")
			local ok, _, grant = MissionsRules.check(stored, weekly(3), "Special", 2, now)
			t.expect(ok).toBe(true)
			t.expect(grant).toEqual({ Coins = 1000, Gems = 25, Xp = 100 })
			MissionsRules.mark(stored, "Special", 2, now)
			t.expect(stored.Special.Weekly3).toBe(WEEK)
			t.expect(select(2, MissionsRules.check(stored, weekly(3), "Special", 2, now))).toBe("AlreadyClaimed")
			-- the next quest week, all done again: claimable again
			local nextWeek = now + 7 * 86400
			t.expect((MissionsRules.check(stored, weekly(3, WEEK + 1), "Special", 2, nextWeek))).toBe(true)
		end)

		t.it("tier checks: reached at every TierXp, claimed once, with the tier's reward", function()
			local stored = sampleDay()
			local now = DAY0 + 100
			t.expect(select(2, MissionsRules.check(stored, nil, "Tier", 1, now))).toBe("NotDone")
			stored.Track.Xp = 199
			t.expect(select(2, MissionsRules.check(stored, nil, "Tier", 1, now))).toBe("NotDone")
			stored.Track.Xp = 200
			local ok, _, grant = MissionsRules.check(stored, nil, "Tier", 1, now)
			t.expect(ok).toBe(true)
			t.expect(grant.Coins).toBe(100)
			t.expect(grant.Xp).toBe(0)
			MissionsRules.mark(stored, "Tier", 1, now)
			t.expect(select(2, MissionsRules.check(stored, nil, "Tier", 1, now))).toBe("AlreadyClaimed")
			stored.Track.Xp = MissionsTrack.maxXp()
			MissionsRules.mark(stored, "Tier", 19, now)
			MissionsRules.mark(stored, "Tier", 5, now)
			t.expect(stored.Track.Claimed).toEqual({ 1, 5, 19 }) -- ascending (MissionsStore.validate)
			t.expect(MissionsStore.validate(stored)).toBe(true)
		end)

		t.it("RESET: the unfinished, unclaimed slots, once a UTC day; Stale, AlreadyUsed, NothingToReset", function()
			local profile: any = { Missions = sampleDay() }
			local now = DAY0 + 100
			local daily = profile.Missions.Daily
			daily[1].Progress = daily[1].Target
			daily[1].Claimed = true
			daily[2].Progress = daily[2].Target -- done, not claimed: kept for its CLAIM
			daily[3].Progress = 2
			t.expect(MissionsRules.resetIndices(profile.Missions)).toEqual({ 3, 4, 5, 6 })
			t.expect(select(2, MissionsRules.reset(profile, 4001, now, ALL, DAY - 1))).toBe("Stale")
			local before = templates(daily)
			local ok, _, slots = MissionsRules.reset(profile, 4001, now, ALL, DAY)
			t.expect(ok).toBe(true)
			t.expect(slots).toEqual({ 3, 4, 5, 6 })
			t.expect(profile.Missions.ResetDay).toBe(DAY)
			t.expect(profile.Missions.Daily[1].Template).toBe(before[1])
			t.expect(profile.Missions.Daily[2].Template).toBe(before[2])
			for _, index in { 3, 4, 5, 6 } do
				t.expect(table.find(before, profile.Missions.Daily[index].Template)).toBeNil()
				t.expect(profile.Missions.Daily[index].Progress).toBe(0)
			end
			t.expect(select(2, MissionsRules.reset(profile, 4001, now, ALL, DAY))).toBe("AlreadyUsed")
			local done: any = { Missions = sampleDay() }
			for _, entry in done.Missions.Daily do
				entry.Progress = entry.Target
			end
			t.expect(select(2, MissionsRules.reset(done, 4001, now, ALL, nil))).toBe("NothingToReset")
			t.expect(done.Missions.ResetDay).toBe(0)
		end)
	end)

	t.describe("MissionsTrack", function()
		t.it("reaches a tier every TierXp, caps XP, names every reward", function()
			t.expect(MissionsTrack.maxXp()).toBe(19 * 200)
			t.expect(MissionsTrack.tierOf(0)).toBe(0)
			t.expect(MissionsTrack.tierOf(399)).toBe(1)
			t.expect(MissionsTrack.tierOf(10 ^ 6)).toBe(19)
			t.expect(MissionsTrack.addXp(3790, 50)).toBe(3800)
			local names = {}
			for tier = 13, 19 do
				table.insert(names, MissionsTrack.nameOf(MissionsTrack.rewardOf(tier)))
			end
			t.expect(names).toEqual({
				"300 COINS",
				"2× COIN BOOST",
				"15 GEMS",
				"TITLE: TIDAL WAVE",
				"500 COINS",
				"25 GEMS",
				"KOI CRATE",
			})
		end)

		t.it("the view: 18/19 with 140 XP toward the Koi Crate and 2 claimable (the plan's sample)", function()
			local claimed = {}
			for tier = 1, 16 do
				table.insert(claimed, tier)
			end
			local view = MissionsTrack.view({ Season = 1, Xp = 18 * 200 + 140, Claimed = claimed })
			t.expect(view.Tier).toBe(18)
			t.expect(view.Tiers).toBe(19)
			t.expect(view.Xp).toBe(140)
			t.expect(view.TierXp).toBe(200)
			t.expect(view.Claimable).toBe(2)
			t.expect(view.Next).toEqual({ Tier = 19, Title = "KOI CRATE", Kind = "Crate", ItemId = "KoiCrate", Amount = 1 })
			t.expect(#view.Rows).toBe(19)
			t.expect(view.Rows[1]).toEqual({
				Tier = 1,
				Title = "TIER 1 · 100 COINS",
				Name = "100 COINS",
				Kind = "Coins",
				Amount = 100,
				Reached = true,
				Claimed = true,
			})
			t.expect(view.Rows[17].Claimed).toBe(false)
			t.expect(view.Rows[19].Reached).toBe(false)
			local full = MissionsTrack.view({ Season = 1, Xp = 99999, Claimed = {} })
			t.expect(full.Tier).toBe(19)
			t.expect(full.Xp).toBe(200)
			t.expect(full.Next.Tier).toBe(19)
		end)
	end)

	t.describe("MissionsStore", function()
		t.it("accepts the field absent, and exactly its shape when present", function()
			t.expect(MissionsStore.validate(nil)).toBe(true)
			t.expect(MissionsStore.validate(sampleDay())).toBe(true)
			local bad = sampleDay()
			bad.Extra = true
			t.expect(MissionsStore.validate(bad)).toBe(false)
			local over = sampleDay()
			over.Daily[1].Progress = over.Daily[1].Target + 1
			t.expect(MissionsStore.validate(over)).toBe(false)
			local unsorted = sampleDay()
			unsorted.Track.Claimed = { 3, 1 }
			t.expect(MissionsStore.validate(unsorted)).toBe(false)
			local text = sampleDay()
			text.Daily[1].Claimed = "yes"
			t.expect(MissionsStore.validate(text)).toBe(false)
		end)

		t.it("reconcile repairs, never wipes: absent stays absent; bad numbers and slots are fixed or dropped", function()
			local value, changed = MissionsStore.reconcile(nil)
			t.expect(value).toBeNil()
			t.expect(changed).toBe(false)
			local good = sampleDay()
			local same, sameChanged = MissionsStore.reconcile(good)
			t.expect(same).toEqual(good)
			t.expect(sameChanged).toBe(false)
			local raw: any = sampleDay()
			raw.Daily[1].Progress = 99.7 -- floored and clamped to 15
			raw.Daily[2].Claimed = nil -- unreadable claim: dropped (never paid twice)
			raw.Track = { Season = "x", Xp = -5, Claimed = { 4, 2, 2, 99, 1.5 } }
			raw.Special = nil
			raw.Bogus = 1
			local fixed, fixedChanged = MissionsStore.reconcile(raw)
			t.expect(fixedChanged).toBe(true)
			t.expect(#fixed.Daily).toBe(5)
			t.expect(fixed.Daily[1].Progress).toBe(15)
			t.expect(fixed.Track).toEqual({ Season = 1, Xp = 0, Claimed = { 2, 4 } })
			t.expect(fixed.Special).toEqual({ Daily3 = 0, Weekly3 = 0 })
			t.expect(fixed.Bogus).toBeNil()
			t.expect(MissionsStore.validate(fixed)).toBe(true)
			t.expect((MissionsStore.reconcile("junk"))).toBeNil()
		end)
	end)

	t.describe("MissionsView", function()
		t.it("is nil until a day is drawn, then the CONTRACT §3 shape", function()
			t.expect(MissionsView.view(nil, nil)).toBeNil()
			t.expect(MissionsView.view(MissionsStore.new(0, {}, {}), nil)).toBeNil()
			local stored = sampleDay()
			stored.Daily[1].Progress = 15
			local view = MissionsView.view(stored, weekly(1), DAY0 + 5) :: any
			t.expect(view.Day).toBe(DAY)
			t.expect(view.ResetsAt).toBe(DAY0 + 86400)
			t.expect(view.ResetUsed).toBe(false)
			t.expect(#view.Daily).toBe(6)
			t.expect(view.Daily[1]).toEqual({
				Slot = 1,
				Id = "Splats",
				Title = "SPLAT 15 ENEMIES",
				Text = "Splat 15 enemies", -- (2026-11-19, TASKS build) the plain text TASKS draws
				Progress = 15,
				Target = 15,
				Coins = 250,
				Gems = 10,
				Done = true,
				Claimed = false,
			})
			t.expect(view.Special[1]).toEqual({
				Slot = 1,
				Id = "Daily3",
				Title = "COMPLETE 3 DAILY CHALLENGES",
				Progress = 0,
				Target = 3,
				Coins = 500,
				Gems = 0,
				Done = false,
				Claimed = false,
			})
			t.expect(view.Special[2].Title).toBe("COMPLETE ALL 3 WEEKLY QUESTS")
			t.expect(view.Special[2].Progress).toBe(1)
			t.expect(view.Special[2].Coins).toBe(1000)
			t.expect(view.Special[2].Gems).toBe(25)
			t.expect(view.Track.Tiers).toBe(19)
			t.expect(MissionsView.claimableCount(view)).toBe(1)
			-- last week's weekly set counts nothing this week
			t.expect((MissionsView.view(stored, weekly(3, WEEK - 1), DAY0 + 5) :: any).Special[2].Progress).toBe(0)
		end)

		t.it("the sample is the plan's: 18/19, 2 tiers claimable, the first daily done", function()
			local view = MissionsView.sample(DAY0 + 3600)
			t.expect(view.Day).toBe(DAY)
			t.expect(view.Daily[1].Done).toBe(true)
			t.expect(view.Daily[2].Title).toBe("INK 1,000P OF TURF")
			t.expect(view.Track.Tier).toBe(18)
			t.expect(view.Track.Claimable).toBe(2)
			t.expect(view.Special[2].Progress).toBe(1)
			t.expect(MissionsView.claimableCount(view)).toBe(3)
			t.expect(MissionsView.row(view, "Tier", 17).Claimed).toBe(false)
			t.expect(MissionsView.row(view, "Daily", 9)).toBeNil()
		end)
	end)

	t.describe("RequestSchemas", function()
		local V = RequestSchemas.Validators
		t.it("RequestClaimMission takes each kind's slot range only", function()
			t.expect((V.RequestClaimMission({ Kind = "Daily", Slot = 6 }))).toBe(true)
			t.expect((V.RequestClaimMission({ Kind = "Special", Slot = 2 }))).toBe(true)
			t.expect((V.RequestClaimMission({ Kind = "Tier", Slot = 19 }))).toBe(true)
			for _, bad in {
				{},
				{ Kind = "Daily", Slot = 7 },
				{ Kind = "Special", Slot = 3 },
				{ Kind = "Tier", Slot = 20 },
				{ Kind = "Daily", Slot = 0 },
				{ Kind = "Daily", Slot = 2.5 },
				{ Kind = "Bonus", Slot = 1 },
				{ Kind = "Daily", Slot = 1, Gems = 5 },
			} do
				t.expect((V.RequestClaimMission(bad))).toBe(false)
			end
		end)

		t.it("RequestMissionsReset takes { Day } only", function()
			t.expect((V.RequestMissionsReset({ Day = DAY }))).toBe(true)
			t.expect((V.RequestMissionsReset({}))).toBe(false)
			t.expect((V.RequestMissionsReset({ Day = -1 }))).toBe(false)
			t.expect((V.RequestMissionsReset({ Day = DAY, Slots = { 1 } }))).toBe(false)
		end)
	end)
end
