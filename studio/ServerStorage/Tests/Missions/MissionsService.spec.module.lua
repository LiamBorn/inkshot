--!strict
--[[
	Missions/MissionsService (Missions build, ms-systems, 2026-11-04; reference/missions/build/CONTRACT.md §3-§4, PLAN.md D2
	D3 D4 D5 D7 D8): MissionsService/MissionsCore on Data.Support's ProfileManager (a MockDataStore, a fake clock, fake
	players), as MissionsService wires it (DataService/Gems for gems):
	  * the draw on Ensure (no write when nothing changes), the 00:00 UTC rollover;
	  * counting the weekly quests' events, a completion paying nothing (D3) and telling the player (MissionComplete);
	  * CLAIM: ONE write with the claimed mark + coins + Gems.add + track XP; idempotent; refusals write nothing;
	  * the specials (Daily3 counts claims, Weekly3 = this week's weekly quests), RESET (D4), the track tiers and their
	    items / crates / titles (a duplicate title pays coins);
	  * the request handlers' Notify answers, the admin / dev tools, ProfileView.Missions;
	  * the admin command `missions` run the way AdminService runs it (Run gets the active args only, in order);
	  * QuestTracker handing every counted batch to OnEvents (QuestService.Events), after its round rules.
	Nothing here touches the real DataService, a remote or the Studio profile store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)
local MissionsDraw = require(ServerScriptService.Server.Services.MissionsService.MissionsDraw) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsStore = require(ServerScriptService.Server.Services.MissionsService.MissionsStore) -- (audit 2026-11-13, round 4: shared#37) server only
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local Gems = require(Services.DataService.Gems)
local ProfileSchema = require(Services.DataService.ProfileSchema)
local MissionsCore = require(Services.MissionsService.MissionsCore)
local QuestTracker = require(Services.QuestService.QuestTracker)

local DAY0 = 1793750400 -- 2026-11-04 00:00 UTC: day 20761, quest week 2965
local DAY = 20761
local WEEK = 2965

type Env = {
	Server: Support.Harness,
	Clock: Support.FakeClock,
	Core: MissionsCore.Core,
	Saves: { any },
	Notes: { { Player: any, Kind: string, Text: string, Data: any } },
	Completed: { number },
	Claimed: { any },
	GemCalls: { number },
}

local function newEnv(overrides: { [string]: any }?): Env
	local clock = Support.fakeClock(DAY0 + 5 * 3600)
	local server = Support.harness({ Clock = clock })
	local config = table.clone(MissionsConfig) :: any
	for key, value in overrides or {} do
		config[key] = value
	end
	local env = { Server = server, Clock = clock, Saves = {}, Notes = {}, Completed = {}, Claimed = {}, GemCalls = {} } :: any
	env.Core = MissionsCore.new({
		Data = Support.dataAdapter(server.Manager, nil, env.Saves),
		Now = clock.Now,
		Rotation = function(): any
			return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
		end,
		Gems = {
			check = Gems.check,
			add = function(profile: any, amount: number): (boolean, string?)
				table.insert(env.GemCalls, amount)
				return Gems.add(profile, amount)
			end,
		},
		Fire = function(player: any, payload: any)
			table.insert(env.Notes, { Player = player, Kind = payload.Kind, Text = payload.Text, Data = payload.Data })
		end,
		Config = config,
		MaxOwnedItems = 500,
		CurrencyMax = ProgressionConfig.CurrencyMax,
		OnCompleted = function(_player: any, index: number)
			table.insert(env.Completed, index)
		end,
		OnClaimed = function(_player: any, result: any)
			table.insert(env.Claimed, result)
		end,
	})
	return env :: Env
end

local function data(env: Env, player: any): any
	return env.Server.Manager:GetData(player)
end

local function revision(env: Env, player: any): number
	local profile = env.Server.Manager:Get(player)
	return if profile ~= nil then profile.Revision else -1
end

local function slot(template: string, progress: number?, claimed: boolean?): any
	local made = MissionsDraw.makeSlot(template, nil) :: any
	made.Progress = math.min(progress or 0, made.Target)
	made.DoneAt = if made.Progress >= made.Target then DAY0 else 0
	made.Claimed = claimed == true
	return made
end

-- A player whose day is the plan's sample: Splats 15, Turf 1000, HeadHits 5, Damage 2500, CoinsEarned 500, JumpPads 10.
local function join(env: Env, userId: number?): any
	local player = Support.load(env.Server, userId or 5001)
	Support.set(env.Server, player, {
		Missions = MissionsStore.new(DAY, {
			slot("Splats"),
			slot("Turf"),
			slot("HeadHits"),
			slot("Damage"),
			slot("CoinsEarned"),
			slot("JumpPads"),
		}, {}, { Season = MissionsConfig.Track.Season, Xp = 0, Claimed = {} }),
	})
	return player
end

local function finish(env: Env, player: any, index: number)
	local ok, why = env.Core:Complete(player, index)
	assert(ok, "Complete failed: " .. tostring(why))
end

local function weeklySlot(template: string, tier: string, target: number, progress: number): any
	return {
		Template = template,
		Tier = tier,
		Variant = {},
		Text = QuestDraw.render(template, tier, {}) or template,
		Target = target,
		Progress = progress,
		Reward = { Kind = "Coins", Amount = 250 },
		DoneAt = if progress >= target then DAY0 else 0,
		Paid = progress >= target,
	}
end

local function weekly(done: number, week: number?): any
	return {
		Week = week or WEEK,
		Slots = {
			weeklySlot("Splats", "Easy", 15, if done >= 1 then 15 else 0),
			weeklySlot("Assists", "Medium", 20, if done >= 2 then 20 else 0),
			weeklySlot("Turf", "Hard", 6000, if done >= 3 then 6000 else 0),
		},
		LastWeek = {},
	}
end

local function notesOf(env: Env, kind: string): { any }
	local list = {}
	for _, note in env.Notes do
		if note.Kind == kind then
			table.insert(list, note)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("the draw", function()
		t.it("draws six Easy challenges on Ensure for a profile saved before Missions, then writes nothing", function()
			local env = newEnv()
			local player = Support.load(env.Server, 5001)
			t.expect(data(env, player).Missions).toBeNil()
			local ok = env.Core:Ensure(player)
			t.expect(ok).toBe(true)
			local stored = data(env, player).Missions
			t.expect(stored.Day).toBe(DAY)
			t.expect(#stored.Daily).toBe(6)
			t.expect(MissionsStore.validate(stored)).toBe(true)
			local rev = revision(env, player)
			t.expect((env.Core:Ensure(player))).toBe(true)
			t.expect(revision(env, player)).toBe(rev)
		end)

		t.it("rolls over at 00:00 UTC: a fresh day, yesterday's unclaimed rewards gone, the track kept", function()
			local env = newEnv()
			local player = join(env)
			finish(env, player, 1)
			env.Core:AddXp(player, 300)
			env.Clock.Time = DAY0 + 86400 + 2
			t.expect((env.Core:Ensure(player))).toBe(true)
			local stored = data(env, player).Missions
			t.expect(stored.Day).toBe(DAY + 1)
			t.expect(table.find(stored.LastDay, "Splats")).never.toBeNil()
			for _, entry in stored.Daily do
				t.expect(entry.Progress).toBe(0)
				t.expect(entry.Claimed).toBe(false)
			end
			t.expect(stored.Track.Xp).toBe(300)
		end)
	end)

	t.describe("counting (D3: done is not paid)", function()
		t.it("counts the weekly quests' events, tells the player at completion and pays nothing", function()
			local env = newEnv()
			local player = join(env)
			local before = data(env, player)
			for _ = 1, 14 do
				env.Core:Feed(player, { { Source = "Splat", WeaponId = "InkAK" } })
			end
			t.expect(data(env, player).Missions.Daily[1].Progress).toBe(14)
			t.expect(#notesOf(env, "MissionComplete")).toBe(0)
			t.expect(env.Core:Feed(player, { { Source = "Splat", WeaponId = "InkAK" } })).toEqual({ 1 })
			local after = data(env, player)
			t.expect(after.Missions.Daily[1].Progress).toBe(15)
			t.expect(after.Missions.Daily[1].DoneAt).toBe(env.Clock.Now())
			t.expect(after.Missions.Daily[1].Claimed).toBe(false)
			t.expect(after.Currency).toBe(before.Currency)
			t.expect(Gems.get(after)).toBe(Gems.get(before))
			t.expect(env.Completed).toEqual({ 1 })
			local notes = notesOf(env, "MissionComplete")
			t.expect(#notes).toBe(1)
			t.expect(notes[1].Player).toBe(player)
			t.expect(notes[1].Text).toBe("Splat 15 enemies")
			t.expect(notes[1].Data).toEqual({ Kind = "Daily", Slot = 1, Day = DAY, Title = "SPLAT 15 ENEMIES", Coins = 250, Gems = 10 })
			-- a done slot counts no more and is not announced again
			env.Core:Feed(player, { { Source = "Splat", WeaponId = "InkAK" } })
			t.expect(#notesOf(env, "MissionComplete")).toBe(1)
		end)

		t.it("skips the write when no open slot counts the batch", function()
			local env = newEnv()
			local player = join(env)
			env.Core:Ensure(player)
			local rev = revision(env, player)
			env.Core:Feed(player, { { Source = "FlagCapture" }, { Source = "Special" } })
			t.expect(revision(env, player)).toBe(rev)
			env.Core:Feed(player, { { Source = "Turf", Amount = 250 }, { Source = "Damage", Amount = 400 } })
			t.expect(revision(env, player)).toBe(rev + 1)
			local stored = data(env, player).Missions
			t.expect(stored.Daily[2].Progress).toBe(250)
			t.expect(stored.Daily[4].Progress).toBe(400)
		end)
	end)

	t.describe("CLAIM", function()
		t.it("pays coins, gems (Gems.add) and track XP in ONE write, once", function()
			local env = newEnv()
			local player = join(env)
			finish(env, player, 1)
			local before = data(env, player)
			local rev = revision(env, player)
			local ok, result = env.Core:Claim(player, "Daily", 1)
			t.expect(ok).toBe(true)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Kind).toBe("Daily")
			t.expect(result.Slot).toBe(1)
			t.expect(result.Coins).toBe(250)
			t.expect(result.Gems).toBe(10)
			t.expect(result.Xp).toBe(50)
			t.expect(revision(env, player)).toBe(rev + 1)
			local after = data(env, player)
			t.expect(after.Currency).toBe(before.Currency + 250)
			t.expect(Gems.get(after)).toBe(Gems.get(before) + 10)
			t.expect(env.GemCalls).toEqual({ 10 })
			t.expect(after.Missions.Daily[1].Claimed).toBe(true)
			t.expect(after.Missions.Track.Xp).toBe(50)
			t.expect(#env.Claimed).toBe(1)
			t.expect(#env.Saves >= 1).toBe(true)
			-- idempotent: a repeat pays nothing and writes nothing
			local again, second = env.Core:Claim(player, "Daily", 1)
			t.expect(again).toBe(false)
			t.expect(second.Reason).toBe("AlreadyClaimed")
			t.expect(revision(env, player)).toBe(rev + 1)
			t.expect(data(env, player).Currency).toBe(after.Currency)
			t.expect(env.GemCalls).toEqual({ 10 })
		end)

		t.it("refuses NotDone and BadSlot without a write", function()
			local env = newEnv()
			local player = join(env)
			env.Core:Ensure(player)
			local rev = revision(env, player)
			for _, case in {
				{ "Daily", 2, "NotDone" },
				{ "Daily", 7, "BadSlot" },
				{ "Daily", 1.5, "BadSlot" },
				{ "Special", 1, "NotDone" },
				{ "Special", 2, "NotDone" },
				{ "Special", 3, "BadSlot" },
				{ "Tier", 1, "NotDone" },
				{ "Tier", 20, "BadSlot" },
				{ "Weekly", 1, "BadSlot" },
			} do
				local ok, result = env.Core:Claim(player, case[1], case[2])
				t.expect(ok).toBe(false)
				if result.Reason ~= case[3] then
					t.fail(string.format("%s %s: %s, expected %s", tostring(case[1]), tostring(case[2]), tostring(result.Reason), case[3]))
				end
			end
			t.expect(revision(env, player)).toBe(rev)
		end)

		t.it("Daily3: three daily claims today, then 500 coins + 100 XP once a day", function()
			local env = newEnv()
			local player = join(env)
			for index = 1, 3 do
				finish(env, player, index)
				t.expect((env.Core:Claim(player, "Daily", index))).toBe(true)
			end
			local ok, result = env.Core:Claim(player, "Special", 1)
			t.expect(ok).toBe(true)
			t.expect(result.Coins).toBe(500)
			t.expect(result.Gems).toBe(0)
			t.expect(result.Xp).toBe(100)
			t.expect(data(env, player).Missions.Track.Xp).toBe(3 * 50 + 100)
			t.expect(select(2, env.Core:Claim(player, "Special", 1)).Reason).toBe("AlreadyClaimed")
			local view = env.Core:View(player)
			t.expect(view.Special[1].Claimed).toBe(true)
			-- the next day starts over
			env.Clock.Time = DAY0 + 86400 + 5
			env.Core:Ensure(player)
			view = env.Core:View(player)
			t.expect(view.Special[1].Claimed).toBe(false)
			t.expect(view.Special[1].Progress).toBe(0)
		end)

		t.it("Weekly3: all of this week's weekly quests done, 1,000 coins + 25 gems once a quest week", function()
			local env = newEnv()
			local player = join(env)
			Support.set(env.Server, player, { Quests = weekly(2) })
			t.expect(select(2, env.Core:Claim(player, "Special", 2)).Reason).toBe("NotDone")
			Support.set(env.Server, player, { Quests = weekly(3) })
			local ok, result = env.Core:Claim(player, "Special", 2)
			t.expect(ok).toBe(true)
			t.expect(result.Coins).toBe(1000)
			t.expect(result.Gems).toBe(25)
			t.expect(env.GemCalls).toEqual({ 25 })
			t.expect(data(env, player).Missions.Special.Weekly3).toBe(WEEK)
			t.expect(select(2, env.Core:Claim(player, "Special", 2)).Reason).toBe("AlreadyClaimed")
			-- a new quest week: last week's set counts nothing; this week's, all done, pays again
			env.Clock.Time = DAY0 + 7 * 86400 + 5
			t.expect(select(2, env.Core:Claim(player, "Special", 2)).Reason).toBe("NotDone")
			Support.set(env.Server, player, { Quests = weekly(3, WEEK + 1) })
			t.expect((env.Core:Claim(player, "Special", 2))).toBe(true)
		end)

		t.it("track tiers: reached every 200 XP, each claimed once with its coins, gems, item, crate or title", function()
			local env = newEnv()
			local player = join(env)
			t.expect((env.Core:AddXp(player, 100000))).toBe(true)
			t.expect(data(env, player).Missions.Track.Xp).toBe(19 * 200) -- capped
			local before = data(env, player)
			local function claim(tier: number): any
				local ok, result = env.Core:Claim(player, "Tier", tier)
				if not ok then
					t.fail(string.format("tier %d refused: %s", tier, tostring(result.Reason)))
				end
				return result
			end
			t.expect(claim(1).Coins).toBe(100)
			t.expect(claim(2).Gems).toBe(5)
			local boost = claim(3)
			t.expect(boost.ItemId).toBe("XpBoost")
			t.expect(boost.Amount).toBe(1)
			local title = claim(10)
			t.expect(title.ItemId).toBe("FreshInk")
			local crate = claim(12)
			t.expect(crate.ItemId).toBe("StreetPaint")
			local koi = claim(19)
			t.expect(koi.ItemId).toBe("KoiCrate")
			local after = data(env, player)
			t.expect(after.Currency).toBe(before.Currency + 100)
			t.expect(Gems.get(after)).toBe(Gems.get(before) + 5)
			t.expect((after.Consumables.XpBoost or 0) - (before.Consumables.XpBoost or 0)).toBe(1)
			t.expect(table.find(after.OwnedCosmetics, "FreshInk")).never.toBeNil()
			t.expect((after.Crates.StreetPaint or 0) - (before.Crates.StreetPaint or 0)).toBe(1)
			t.expect((after.Crates.KoiCrate or 0) - (before.Crates.KoiCrate or 0)).toBe(1)
			t.expect(after.Missions.Track.Claimed).toEqual({ 1, 2, 3, 10, 12, 19 })
			t.expect(select(2, env.Core:Claim(player, "Tier", 10)).Reason).toBe("AlreadyClaimed")
			t.expect(env.Core:View(player).Track.Claimable).toBe(13)
		end)

		t.it("a title the player already owns pays DuplicateTitleCoins instead", function()
			local env = newEnv()
			local player = join(env)
			local owned = table.clone(data(env, player).OwnedCosmetics)
			table.insert(owned, "TidalWave")
			Support.set(env.Server, player, { OwnedCosmetics = owned })
			env.Core:AddXp(player, 16 * 200)
			local before = data(env, player).Currency
			local ok, result = env.Core:Claim(player, "Tier", 16)
			t.expect(ok).toBe(true)
			t.expect(result.Duplicate).toBe(true)
			t.expect(result.ItemId).toBeNil()
			t.expect(result.Coins).toBe(MissionsConfig.DuplicateTitleCoins)
			t.expect(data(env, player).Currency).toBe(before + MissionsConfig.DuplicateTitleCoins)
		end)

		t.it("answers each request on Notify (MissionClaimResult: Text \"\" when paid, the refusal line otherwise)", function()
			local env = newEnv()
			local player = join(env)
			finish(env, player, 1)
			env.Core:HandleClaimRequest(player, { Kind = "Daily", Slot = 1 })
			env.Core:HandleClaimRequest(player, { Kind = "Daily", Slot = 2 })
			env.Core:HandleClaimRequest(player, "junk")
			local notes = notesOf(env, "MissionClaimResult")
			t.expect(#notes).toBe(3)
			t.expect(notes[1].Data.Ok).toBe(true)
			t.expect(notes[1].Text).toBe("")
			t.expect(notes[2].Data.Reason).toBe("NotDone")
			t.expect(notes[2].Text).toBe(MissionsConfig.Messages.NotDone)
			t.expect(notes[3].Data.Reason).toBe("BadSlot")
		end)

		t.it("Disabled pays nothing", function()
			local env = newEnv({ Enabled = false })
			local player = join(env)
			local ok, result = env.Core:Claim(player, "Daily", 1)
			t.expect(ok).toBe(false)
			t.expect(result.Reason).toBe("Disabled")
			t.expect((env.Core:Ensure(player))).toBe(false)
			t.expect(env.Core:Feed(player, { { Source = "Splat" } })).toEqual({})
		end)
	end)

	t.describe("RESET (D4)", function()
		t.it("redraws the unfinished, unclaimed slots once a UTC day; Stale, AlreadyUsed, NothingToReset", function()
			local env = newEnv()
			local player = join(env)
			finish(env, player, 1)
			env.Core:Claim(player, "Daily", 1)
			finish(env, player, 2)
			env.Core:Feed(player, { { Source = "Splat", WeaponId = "InkAK", Headshot = true } })
			local before = data(env, player).Missions
			local stale, staleResult = env.Core:Reset(player, DAY - 1)
			t.expect(stale).toBe(false)
			t.expect(staleResult.Reason).toBe("Stale")
			local rev = revision(env, player)
			local ok, result = env.Core:Reset(player, DAY)
			t.expect(ok).toBe(true)
			t.expect(result.Slots).toEqual({ 3, 4, 5, 6 })
			t.expect(revision(env, player)).toBe(rev + 1)
			local after = data(env, player).Missions
			t.expect(after.ResetDay).toBe(DAY)
			t.expect(after.Daily[1]).toEqual(before.Daily[1])
			t.expect(after.Daily[2]).toEqual(before.Daily[2])
			local old: { string } = {}
			for _, entry in before.Daily do
				table.insert(old, entry.Template)
			end
			for index = 3, 6 do
				t.expect(table.find(old, after.Daily[index].Template)).toBeNil()
				t.expect(after.Daily[index].Progress).toBe(0)
			end
			t.expect(env.Core:View(player).ResetUsed).toBe(true)
			local again, second = env.Core:Reset(player, DAY)
			t.expect(again).toBe(false)
			t.expect(second.Reason).toBe("AlreadyUsed")
			t.expect(revision(env, player)).toBe(rev + 1)
			env.Core:HandleResetRequest(player, { Day = DAY })
			local notes = notesOf(env, "MissionsResetResult")
			t.expect(notes[#notes].Data.Reason).toBe("AlreadyUsed")
			t.expect(notes[#notes].Text).toBe(MissionsConfig.Messages.AlreadyUsed)
			-- the next day RESET is back
			env.Clock.Time = DAY0 + 86400 + 5
			t.expect((env.Core:Reset(player, DAY + 1))).toBe(true)
		end)

		t.it("refuses NothingToReset when every slot is done or claimed (no write)", function()
			local env = newEnv()
			local player = join(env)
			for index = 1, 6 do
				finish(env, player, index)
			end
			local rev = revision(env, player)
			local ok, result = env.Core:Reset(player, DAY)
			t.expect(ok).toBe(false)
			t.expect(result.Reason).toBe("NothingToReset")
			t.expect(revision(env, player)).toBe(rev)
		end)
	end)

	t.describe("admin / dev tools", function()
		t.it("set clamps, complete announces once, newday and resetuse start over", function()
			local env = newEnv()
			local player = join(env)
			t.expect((env.Core:SetProgress(player, 2, 99999))).toBe(true)
			t.expect(data(env, player).Missions.Daily[2].Progress).toBe(1000)
			t.expect(#notesOf(env, "MissionComplete")).toBe(1)
			t.expect((env.Core:SetProgress(player, 2, 10))).toBe(true)
			t.expect(data(env, player).Missions.Daily[2].DoneAt).toBe(0)
			t.expect(select(2, env.Core:SetProgress(player, 9, 1))).toBe("BadSlot")
			finish(env, player, 1)
			env.Core:Claim(player, "Daily", 1)
			t.expect(select(2, env.Core:Complete(player, 1))).toBe("AlreadyClaimed")
			env.Core:Reset(player, DAY)
			t.expect((env.Core:ResetUse(player))).toBe(true)
			t.expect(data(env, player).Missions.ResetDay).toBe(0)
			t.expect((env.Core:NewDay(player))).toBe(true)
			local stored = data(env, player).Missions
			t.expect(stored.Day).toBe(DAY)
			for _, entry in stored.Daily do
				t.expect(entry.Claimed).toBe(false)
				t.expect(entry.Progress).toBe(0)
			end
		end)
	end)

	t.describe("admin command `missions`, run the way AdminService runs it", function()
		-- AdminService keeps the ACTIVE args (Shared/Admin/ArgWalk) and calls Run with their values only, in order
		-- (admin CONTRACT §4.3 steps 4 + 8). `slot` is active for complete / set and `amount` for set / xp, so
		-- "missions me xp 100" is Run(ctx, target, "xp", 100): the amount comes where set's slot does (live bug,
		-- 2026-11-05).
		local adminFolder = ReplicatedStorage.Shared:FindFirstChild("Admin")
		local walkModule = if adminFolder ~= nil then adminFolder:FindFirstChild("ArgWalk") else nil
		local adminService = Services:FindFirstChild("AdminService")
		local commands = if adminService ~= nil then adminService:FindFirstChild("Commands") else nil
		local commandModule = if commands ~= nil then commands:FindFirstChild("missions") else nil
		local ArgWalk: any = if walkModule ~= nil then require(walkModule :: any) else nil
		local Command: any = if commandModule ~= nil then require(commandModule :: any) else nil

		local function ready(): boolean
			if ArgWalk == nil or Command == nil then
				t.fail("needs ReplicatedStorage.Shared.Admin.ArgWalk and AdminService.Commands.missions")
				return false
			end
			return true
		end

		local function adminTarget(player: any): any
			return { Kind = "Player", Player = player, UserId = player.UserId, Name = tostring(player.Name) }
		end

		-- A ctx like AdminService's Context (admin CONTRACT §4.5): Ok / Fail results, Describe ("you" for the caller).
		local function adminCtx(env: Env, caller: any): any
			local ctx: any = { Caller = caller, IsStudio = false, Services = { MissionsService = env.Core } }
			function ctx.Ok(fmt: string, ...: any): any
				return { Ok = true, Text = string.format(fmt, ...) }
			end
			function ctx.Fail(fmt: string, ...: any): any
				return { Ok = false, Text = string.format(fmt, ...) }
			end
			function ctx.Describe(chosen: any): string
				return if chosen.Player == caller then "you" else chosen.Name
			end
			return ctx
		end

		-- "missions me <values>" as AdminService runs it: ArgWalk picks the active args, Run gets exactly their values.
		local function admin(env: Env, player: any, ...: any): any
			local values = { adminTarget(player), ... }
			local count = 1 + select("#", ...)
			local active = ArgWalk.active(Command.Args, values)
			if #active ~= count then
				error(string.format("AdminService would refuse %d values for %d active args", count, #active), 2)
			end
			return Command.Run(adminCtx(env, player), table.unpack(values, 1, #active))
		end

		local function xpLine(added: number, total: number): string
			local tiers = MissionsConfig.Track.Tiers
			local tier = math.min(math.floor(total / MissionsConfig.Track.TierXp), tiers)
			return string.format("Added %d track XP to you: tier %d/%d, %d claimable", added, tier, tiers, tier)
		end

		t.it("xp 100 arrives as (target, \"xp\", 100) and adds 100 track XP (a nil slot first works too)", function()
			if not ready() then
				return
			end
			local env = newEnv()
			local player = join(env)
			t.expect(#ArgWalk.active(Command.Args, { "me", "xp", 100 })).toBe(3)
			local result = Command.Run(adminCtx(env, player), adminTarget(player), "xp", 100)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe(xpLine(100, 100))
			t.expect(data(env, player).Missions.Track.Xp).toBe(100)
			local more = admin(env, player, "xp", 400)
			t.expect(more.Ok).toBe(true)
			t.expect(more.Text).toBe(xpLine(400, 500))
			t.expect(data(env, player).Missions.Track.Xp).toBe(500)
			t.expect(Command.Run(adminCtx(env, player), adminTarget(player), "xp", nil, 50).Ok).toBe(true)
			t.expect(data(env, player).Missions.Track.Xp).toBe(550)
		end)

		t.it("complete n, set n v, newday and resetuse get their values in the right places", function()
			if not ready() then
				return
			end
			local env = newEnv()
			local player = join(env)
			t.expect(#ArgWalk.active(Command.Args, { "me", "complete", 3 })).toBe(3)
			t.expect(#ArgWalk.active(Command.Args, { "me", "set", 4, 5 })).toBe(4)
			t.expect(#ArgWalk.active(Command.Args, { "me", "newday" })).toBe(2)
			local done = admin(env, player, "complete", 3)
			local third = data(env, player).Missions.Daily[3]
			t.expect(done.Ok).toBe(true)
			t.expect(third.Progress).toBe(third.Target)
			local doneLine = "Set your daily mission 3 to %d/%d (%s): done, claim it in Missions"
			t.expect(done.Text).toBe(string.format(doneLine, third.Target, third.Target, third.Text))
			t.expect(#notesOf(env, "MissionComplete")).toBe(1)
			local set = admin(env, player, "set", 4, 5)
			local fourth = data(env, player).Missions.Daily[4]
			t.expect(set.Ok).toBe(true)
			t.expect(fourth.Progress).toBe(5)
			t.expect(set.Text).toBe(string.format("Set your daily mission 4 to 5/%d (%s)", fourth.Target, fourth.Text))
			t.expect(admin(env, player, "xp", 250).Ok).toBe(true)
			env.Core:Reset(player, DAY)
			t.expect(admin(env, player, "resetuse").Text).toBe("RESET is usable again for you today")
			t.expect(data(env, player).Missions.ResetDay).toBe(0)
			t.expect(admin(env, player, "newday").Ok).toBe(true)
			for _, entry in data(env, player).Missions.Daily do
				t.expect(entry.Progress).toBe(0)
			end
			t.expect(data(env, player).Missions.Track.Xp).toBe(250) -- the track stays
		end)

		t.it("refuses XP outside 1..100000, a missing progress or slot, writing nothing", function()
			if not ready() then
				return
			end
			local env = newEnv()
			local player = join(env)
			local rev = revision(env, player)
			t.expect(admin(env, player, "xp", 0).Text).toBe("Pick an amount of XP from 1 to 100000")
			t.expect(admin(env, player, "xp", 100001).Ok).toBe(false)
			local ctx = adminCtx(env, player)
			t.expect(Command.Run(ctx, adminTarget(player), "set", 2).Text).toBe("Pick a progress from 0 to 1000000")
			local slots = string.format("Pick a daily slot from 1 to %d", MissionsConfig.SlotsPerDay)
			t.expect(Command.Run(ctx, adminTarget(player), "complete").Text).toBe(slots)
			t.expect(revision(env, player)).toBe(rev)
		end)
	end)

	t.describe("ProfileView.Missions", function()
		t.it("ProfileSchema carries the view (nil before the first draw) and keeps the field through reconcile", function()
			local env = newEnv()
			local player = Support.load(env.Server, 5002)
			t.expect((ProfileSchema.toView(data(env, player)) :: any).Missions).toBeNil()
			env.Core:Ensure(player)
			local stored = data(env, player)
			local view = (ProfileSchema.toView(stored) :: any).Missions
			t.expect(view.Day).toBe(DAY)
			t.expect(view.ResetsAt).toBe(DAY0 + 86400)
			t.expect(#view.Daily).toBe(6)
			t.expect(#view.Special).toBe(2)
			t.expect(#view.Track.Rows).toBe(19)
			local reconciled, repairs = ProfileSchema.reconcile(stored, DAY0)
			t.expect(table.find(repairs, "Missions")).toBeNil()
			t.expect(reconciled.Missions).toEqual(stored.Missions)
			local old = table.clone(stored)
			old.Missions = nil
			local _, oldRepairs = ProfileSchema.reconcile(old, DAY0)
			t.expect(table.find(oldRepairs, "Missions")).toBeNil()
		end)
	end)

	t.describe("QuestTracker.OnEvents (QuestService.Events)", function()
		t.it("hands every counted batch on, after the round rules, even with the weekly quests off", function()
			local clock = Support.fakeClock(DAY0 + 3600)
			local server = Support.harness({ Clock = clock })
			local batches: { { any } } = {}
			local config = table.clone(QuestConfig) :: any
			config.Enabled = false
			local tracker = QuestTracker.new({
				Data = Support.dataAdapter(server.Manager, nil, {}),
				Now = clock.Now,
				Config = config,
				OnEvents = function(_player: any, events: { any })
					table.insert(batches, events)
				end,
			})
			local player = Support.load(server, 5003)
			tracker:Feed(player, { { Source = "Splat", WeaponId = "InkAK" } })
			t.expect(#batches).toBe(1)
			tracker:AddDamage(player, 120.5)
			tracker:FlushDamage()
			t.expect(batches[2]).toEqual({ { Source = "Damage", Amount = 120 } })
			tracker:RoundEnd(player, { PlayedSeconds = QuestConfig.MinRoundSeconds - 1, Win = true })
			t.expect(#batches).toBe(2) -- too short a round: nothing
			tracker:RoundEnd(player, { PlayedSeconds = QuestConfig.MinRoundSeconds + 5, Win = true, ModeId = "TeamDeathmatch" })
			local sources: { string } = {}
			for _, event in batches[3] do
				table.insert(sources, event.Source)
			end
			t.expect(table.find(sources, "RoundPlayed")).never.toBeNil()
			t.expect(table.find(sources, "Win")).never.toBeNil()
			tracker:Feed(player, {})
			t.expect(#batches).toBe(3)
		end)

		t.it("leaves a weekly payout exactly as before: no hook, a hook, a hook that errors", function()
			local function run(onEvents: any): any
				local clock = Support.fakeClock(DAY0 + 3600)
				local server = Support.harness({ Clock = clock })
				local completed = {}
				local tracker = QuestTracker.new({
					Data = Support.dataAdapter(server.Manager, nil, {}),
					Now = clock.Now,
					Config = table.clone(QuestConfig),
					Rotation = function(): any
						return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
					end,
					OnCompleted = function(_player: any, index: number, done: any, week: number, item: string?)
						table.insert(completed, { Index = index, Text = done.Text, Amount = done.Reward.Amount, Week = week, Item = item })
					end,
					OnEvents = onEvents,
				})
				local player = Support.load(server, 5004)
				Support.set(server, player, { Quests = weekly(0) }) -- Easy Splats 15, Medium Assists 20, Hard Turf 6,000
				local before = server.Manager:GetData(player)
				for _ = 1, 15 do
					tracker:Feed(player, { { Source = "Splat", WeaponId = "InkAK" } })
				end
				tracker:AddDamage(player, 300)
				tracker:FlushDamage()
				tracker:RoundEnd(player, { PlayedSeconds = QuestConfig.MinRoundSeconds + 10, TurfPoints = 700, Win = true })
				local after = server.Manager:GetData(player)
				return {
					Coins = after.Currency - before.Currency,
					Quests = after.Quests,
					Consumables = after.Consumables,
					Completed = completed,
				}
			end
			local plain = run(nil)
			t.expect(plain.Coins).toBe(250) -- the Easy quest paid at completion, once (QuestConfig.Rewards.Easy)
			t.expect(#plain.Completed).toBe(1)
			t.expect(plain.Quests.Slots[1].Paid).toBe(true)
			t.expect(plain.Quests.Slots[3].Progress).toBe(700)
			local seen = 0
			t.expect(run(function()
				seen += 1
			end)).toEqual(plain)
			t.expect(seen).toBe(17) -- 15 splats, 1 damage flush, 1 round end
			t.expect(run(function()
				error("a broken missions hook")
			end)).toEqual(plain)
		end)
	end)
end
