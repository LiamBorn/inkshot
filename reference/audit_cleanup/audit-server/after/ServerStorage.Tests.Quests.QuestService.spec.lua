--!strict
--[[
	Quests/QuestService (weekly quests build, server helper, 2026-10-10; reference/quests/PLAN.md §9, CONTRACT.md §2-§4):
	the server side of the weekly quests on Data.Support's ProfileManager (a MockDataStore, a fake clock, fake players):
	  * the draw: a new week draws, the same week keeps (no write), a reset while online redraws, an impossible quest
	    is swapped, a dropped tier is drawn again, a done but unpaid quest is paid;
	  * the payout: a completion pays exactly once (also two finishing events in one frame), in the same write as the
	    Paid mark, then asks for a save, fires the completion and builds the CONTRACT §4 Notify;
	  * counting: filters, Round scope (the best round), damage batching, the round end (MinRoundSeconds, leavers,
	    coins), QuestService/QuestFeats (double splats, Dominating, revenge, assists, bot victims) and
	    QuestService/QuestGate (bots, NoRewards / Custom / Test rounds, phases, the Dummy mode);
	  * the admin / dev calls (set, complete, reroll, redraw) and QuestService's public API.
	Nothing here touches the real DataService, a remote or the Studio profile store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local ProfileSchema = require(Services.DataService.ProfileSchema)
local QuestFeats = require(Services.QuestService.QuestFeats)
local QuestGate = require(Services.QuestService.QuestGate)
local QuestTracker = require(Services.QuestService.QuestTracker)

local MONDAY = 1791158400 -- 2026-10-05 00:00 UTC: week 2961 starts
local WEEK = 2961
local ALL_MODES = { TeamDeathmatch = true, CaptureTheFlag = true }

type Env = {
	Server: Support.Harness,
	Tracker: QuestTracker.Tracker,
	Clock: Support.FakeClock,
	Saves: { any },
	Completed: { { Player: any, Index: number, Slot: any, Week: number } },
	Notes: { any },
	Rotation: QuestTracker.Rotation,
	Config: { [string]: any },
}

local function newEnv(overrides: { [string]: any }?): Env
	local clock = Support.fakeClock(MONDAY + 3600)
	local server = Support.harness({ Clock = clock })
	local config = table.clone(QuestConfig) :: any
	for key, value in overrides or {} do
		config[key] = value
	end
	local env = {
		Server = server,
		Clock = clock,
		Saves = {},
		Completed = {},
		Notes = {},
		Rotation = { Modes = table.clone(ALL_MODES), JumpPads = true },
		Config = config,
	} :: any
	env.Tracker = QuestTracker.new({
		Data = Support.dataAdapter(server.Manager, nil, env.Saves),
		Now = clock.Now,
		Rotation = function(): QuestTracker.Rotation
			return env.Rotation
		end,
		OnCompleted = function(player: any, index: number, slot: any, week: number)
			table.insert(env.Completed, { Player = player, Index = index, Slot = slot, Week = week })
			table.insert(env.Notes, QuestTracker.notifyPayload(player.UserId, 77, index, slot, week))
		end,
		Config = config,
	})
	return env :: Env
end

local function slot(template: string, tier: string, target: number, progress: number, amount: number, weapon: string?): { [string]: any }
	local text = QuestDraw.render(template, tier, { Weapon = weapon })
	return {
		Template = template,
		Tier = tier,
		Variant = { Weapon = weapon },
		Text = text or template,
		Target = target,
		Progress = progress,
		Reward = { Kind = "Coins", Amount = amount },
		DoneAt = 0,
		Paid = false,
	}
end

-- This week's quests, set directly (Easy Splats 15, Medium Ink Pistol splats 25, Hard turf 6,000).
local function standard(): { [string]: any }
	return {
		Week = WEEK,
		Slots = {
			slot("Splats", "Easy", 15, 0, 250),
			slot("SplatsWith", "Medium", 25, 0, 500, "InkPistol"),
			slot("Turf", "Hard", 6000, 0, 1000),
		},
		LastWeek = {},
	}
end

local function join(env: Env, userId: number?, quests: { [string]: any }?): any
	local player = Support.load(env.Server, userId or 4001)
	if quests ~= nil then
		Support.set(env.Server, player, { Quests = quests })
	end
	return player
end

local function data(env: Env, player: any): any
	return env.Server.Manager:GetData(player)
end

local function revision(env: Env, player: any): number
	local profile = env.Server.Manager:Get(player)
	return if profile ~= nil then profile.Revision else -1
end

local function templates(quests: any): { string }
	local list: { string } = {}
	for _, entry in quests.Slots do
		table.insert(list, entry.Template)
	end
	return list
end

local function splat(weapon: string?, extra: { [string]: any }?): { [string]: any }
	local event: { [string]: any } = { Source = "Splat", WeaponId = weapon or "InkAK" }
	for key, value in extra or {} do
		event[key] = value
	end
	return event
end

local function elimination(victim: number, killer: number?, fields: { [string]: any }?): { [string]: any }
	local event: { [string]: any } = { VictimId = victim, KillerId = killer, AssistIds = {}, WeaponId = "InkAK", Position = Vector3.zero }
	for key, value in fields or {} do
		event[key] = value
	end
	return event
end

local function sources(credits: { any }, id: number): { string }
	local list: { string } = {}
	for _, credit in credits do
		if credit.CombatantId == id then
			for _, event in credit.Events do
				table.insert(list, event.Source)
			end
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("weekly draw", function()
		t.it("draws one quest per tier for a new player's first load, the same draw as QuestDraw", function()
			local env = newEnv()
			local player = join(env)
			t.expect(data(env, player).Quests).toEqual({ Week = 0, Slots = {}, LastWeek = {} })
			local ok, why = env.Tracker:Ensure(player)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			local quests = env.Tracker:Get(player) :: any
			t.expect(quests.Week).toBe(WEEK)
			t.expect(quests.ResetsAt).toBe(QuestWeek.resetsAt(WEEK))
			t.expect(#quests.Slots).toBe(QuestConfig.SlotsPerWeek)
			for index, entry in quests.Slots do
				t.expect(entry.Tier).toBe(QuestConfig.Tiers[index])
				t.expect(entry.Progress).toBe(0)
				t.expect(entry.Paid).toBe(false)
			end
			t.expect(quests.LastWeek).toEqual({})
			local context = QuestTracker.contextOf(data(env, player), env.Rotation)
			context.LastWeek = {}
			t.expect(quests.Slots).toEqual(QuestDraw.draw(player.UserId, WEEK, context, env.Config))
			t.expect((ProfileSchema.validate(data(env, player)))).toBe(true)
		end)

		t.it("keeps the same week's quests and writes nothing", function()
			local env = newEnv()
			local player = join(env)
			env.Tracker:Ensure(player)
			local before = env.Tracker:Get(player)
			local rev = revision(env, player)
			env.Clock.Time += 3 * 86400
			t.expect((env.Tracker:Ensure(player))).toBe(true)
			t.expect(revision(env, player)).toBe(rev)
			t.expect(env.Tracker:Get(player)).toEqual(before)
		end)

		t.it("draws a new week with last week's templates remembered (and avoided) and progress from zero", function()
			local env = newEnv()
			local player = join(env, nil, standard())
			env.Tracker:Feed(player, { splat("InkPistol") })
			t.expect(data(env, player).Quests.Slots[1].Progress).toBe(1)
			env.Clock.Time = QuestWeek.resetsAt(WEEK) + 5
			env.Tracker:Ensure(player)
			local quests = env.Tracker:Get(player) :: any
			t.expect(quests.Week).toBe(WEEK + 1)
			t.expect(quests.LastWeek).toEqual({ "Splats", "SplatsWith", "Turf" })
			for _, entry in quests.Slots do
				t.expect(entry.Progress).toBe(0)
				t.expect(table.find(quests.LastWeek, entry.Template)).toBeNil()
			end
		end)

		t.it("redraws when the week turns while online: the next write (or the reset's Ensure) uses the new quests", function()
			local env = newEnv()
			local player = join(env, nil, standard())
			env.Clock.Time = QuestWeek.resetsAt(WEEK) + 1 -- the reset passed during a round
			env.Tracker:Feed(player, { splat("InkPistol") })
			local quests = env.Tracker:Get(player) :: any
			t.expect(quests.Week).toBe(WEEK + 1)
			t.expect(quests.LastWeek).toEqual({ "Splats", "SplatsWith", "Turf" })
			-- the reset timer's Ensure for a player who did nothing
			local other = join(env, 4002, standard())
			t.expect((env.Tracker:Ensure(other))).toBe(true)
			t.expect((env.Tracker:Get(other) :: any).Week).toBe(WEEK + 1)
		end)

		t.it("swaps an unpaid quest that became impossible for one of the same tier; a paid one stays", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[2] = slot("CtfWins", "Medium", 3, 1, 500)
			local player = join(env, nil, quests)
			env.Rotation = { Modes = { TeamDeathmatch = true }, JumpPads = false } -- Capture the Flag left the rotation
			env.Tracker:Ensure(player)
			local after = data(env, player).Quests
			t.expect(after.Slots[2].Template).never.toBe("CtfWins")
			t.expect(after.Slots[2].Tier).toBe("Medium")
			t.expect(after.Slots[2].Progress).toBe(0)
			t.expect(after.Slots[1]).toEqual(quests.Slots[1])
			t.expect(after.Slots[3]).toEqual(quests.Slots[3])
			-- a paid quest whose mode left is kept (it is done)
			local paid = standard()
			paid.Slots[2] = slot("CtfWins", "Medium", 3, 3, 500)
			paid.Slots[2].Paid = true
			paid.Slots[2].DoneAt = MONDAY
			local second = join(env, 4003, paid)
			env.Tracker:Ensure(second)
			t.expect(data(env, second).Quests.Slots[2].Template).toBe("CtfWins")
		end)

		t.it("draws a dropped tier again (a broken slot was dropped on load) and keeps the tier order", function()
			local env = newEnv()
			local quests = standard()
			table.remove(quests.Slots, 1) -- the Easy quest was unreadable
			local player = join(env, nil, quests)
			env.Tracker:Ensure(player)
			local after = data(env, player).Quests
			t.expect(#after.Slots).toBe(3)
			t.expect(after.Slots[1].Tier).toBe("Easy")
			t.expect(after.Slots[2].Template).toBe("SplatsWith")
			t.expect(after.Slots[3].Template).toBe("Turf")
			t.expect((ProfileSchema.validate(data(env, player)))).toBe(true)
		end)

		t.it("pays a quest that is done but unpaid on the next load (never twice)", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[1].Progress = 15
			local player = join(env, nil, quests)
			env.Tracker:Ensure(player)
			t.expect(data(env, player).Currency).toBe(250)
			t.expect(#env.Completed).toBe(1)
			env.Tracker:Ensure(player)
			t.expect(data(env, player).Currency).toBe(250)
			t.expect(#env.Completed).toBe(1)
		end)

		t.it("draws, counts and pays nothing while QuestConfig.Enabled is false", function()
			local env = newEnv({ Enabled = false })
			local player = join(env)
			t.expect(select(2, env.Tracker:Ensure(player))).toBe("Disabled")
			env.Tracker:Feed(player, { splat() })
			t.expect(data(env, player).Quests.Week).toBe(0)
			t.expect(select(2, env.Tracker:Complete(player, 1))).toBe("Disabled")
		end)
	end)

	t.describe("payout", function()
		t.it("pays a completion once, in the write that marks it paid, then saves and announces it", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[1].Progress = 14
			local player = join(env, nil, quests)
			local completions = env.Tracker:Feed(player, { splat() })
			t.expect(#completions).toBe(1)
			local stored = data(env, player)
			t.expect(stored.Currency).toBe(250)
			t.expect(stored.Quests.Slots[1].Paid).toBe(true)
			t.expect(stored.Quests.Slots[1].Progress).toBe(15)
			t.expect(stored.Quests.Slots[1].DoneAt).toBe(env.Clock.Now())
			t.expect(env.Saves).toEqual({ player })
			t.expect(#env.Completed).toBe(1)
			t.expect(env.Completed[1].Index).toBe(1)
			t.expect(env.Completed[1].Week).toBe(WEEK)
			t.expect(env.Completed[1].Slot.Text).toBe("Splat 15 enemies")
			-- CONTRACT §4: the message every client gets
			t.expect(env.Notes[1]).toEqual({
				Kind = "QuestComplete",
				Text = "Splat 15 enemies",
				Data = {
					UserId = player.UserId,
					CombatantId = 77,
					Slot = 1,
					Tier = "Easy",
					Week = WEEK,
					Reward = { Kind = "Coins", Amount = 250 },
				},
			})
			-- more splats after it is done count for nothing
			env.Tracker:Feed(player, { splat(), splat() })
			t.expect(data(env, player).Currency).toBe(250)
			t.expect(#env.Completed).toBe(1)
			t.expect(#env.Saves).toBe(1)
		end)

		t.it("pays once when two finishing events come in one frame (two writes back to back, or one write)", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[1].Progress = 14
			local player = join(env, nil, quests)
			env.Tracker:Feed(player, { splat() })
			env.Tracker:Feed(player, { splat() })
			t.expect(data(env, player).Currency).toBe(250)
			t.expect(#env.Completed).toBe(1)
			local second = join(env, 4002, quests)
			local completions = env.Tracker:Feed(second, { splat(), splat(), splat() })
			t.expect(#completions).toBe(1)
			t.expect(data(env, second).Currency).toBe(250)
		end)

		t.it("pays both quests one splat finishes, in slot order", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[1].Progress = 14
			quests.Slots[2].Progress = 24
			local player = join(env, nil, quests)
			local completions = env.Tracker:Feed(player, { splat("InkPistol") })
			t.expect(#completions).toBe(2)
			t.expect(completions[1].Index).toBe(1)
			t.expect(completions[2].Index).toBe(2)
			t.expect(data(env, player).Currency).toBe(750)
			t.expect(#env.Notes).toBe(2)
			t.expect(env.Saves).toEqual({ player })
		end)

		t.it("clamps the coins at CurrencyMax", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[1].Progress = 14
			local player = join(env, nil, quests)
			Support.set(env.Server, player, { Currency = ProgressionConfig.CurrencyMax - 100 })
			env.Tracker:Feed(player, { splat() })
			t.expect(data(env, player).Currency).toBe(ProgressionConfig.CurrencyMax)
			t.expect(data(env, player).Quests.Slots[1].Paid).toBe(true)
		end)

		t.it("counts with the template's filters: the weapon, head hits, grenades, distance", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[1] = slot("HeadHits", "Easy", 5, 0, 250)
			quests.Slots[3] = slot("LongShots", "Hard", 15, 0, 1000)
			local player = join(env, nil, quests)
			env.Tracker:Feed(player, { splat("InkAK") })
			env.Tracker:Feed(player, { splat("InkPistol", { Headshot = true, Distance = 41 }) })
			env.Tracker:Feed(player, { { Source = "Splat", SubWeaponId = "InkGrenade", Distance = 12 } })
			local slots = data(env, player).Quests.Slots
			t.expect(slots[1].Progress).toBe(1) -- one head hit
			t.expect(slots[2].Progress).toBe(1) -- one Ink Pistol splat (the grenade splat is not a Pistol splat)
			t.expect(slots[3].Progress).toBe(1) -- one from 40+ studs
		end)

		t.it("skips the write when no quest counts the event", function()
			local env = newEnv()
			local player = join(env, nil, standard())
			env.Tracker:Ensure(player)
			local rev = revision(env, player)
			env.Tracker:Feed(player, { { Source = "Special" }, { Source = "JumpPad" } })
			t.expect(revision(env, player)).toBe(rev)
		end)

		t.it("keeps the best single round for Round-scoped quests", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[2] = slot("RoundSplats", "Medium", 10, 0, 500)
			local player = join(env, nil, quests)
			env.Tracker:RoundStarted()
			for _ = 1, 4 do
				env.Tracker:Feed(player, { splat() })
			end
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(4)
			t.expect(env.Tracker:RoundValue(player, 2)).toBe(4)
			env.Tracker:RoundStarted()
			env.Tracker:Feed(player, { splat(), splat(), splat() })
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(4) -- 3 this round: the best is still 4
			t.expect(env.Tracker:RoundValue(player, 2)).toBe(3)
			env.Tracker:Feed(player, { splat(), splat() })
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(5)
			-- the round score quest adds the round's score once at the end
			local scored = standard()
			scored.Slots[2] = slot("RoundScore", "Medium", 1500, 900, 500)
			local second = join(env, 4002, scored)
			env.Tracker:RoundStarted()
			env.Tracker:RoundEnd(second, { PlayedSeconds = 300, Score = 700 })
			t.expect(data(env, second).Quests.Slots[2].Progress).toBe(900) -- 700 < the best round, 900
			env.Tracker:RoundStarted()
			env.Tracker:RoundEnd(second, { PlayedSeconds = 300, Score = 1600 })
			t.expect(data(env, second).Quests.Slots[2].Paid).toBe(true)
		end)

		t.it("sums damage in memory and writes it as one event per flush (whole HP, the fraction waits)", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[3] = slot("Damage", "Hard", 15000, 0, 1000)
			local player = join(env, nil, quests)
			env.Tracker:Ensure(player)
			local rev = revision(env, player)
			env.Tracker:AddDamage(player, 40.5)
			env.Tracker:AddDamage(player, 30)
			env.Tracker:AddDamage(player, -5)
			env.Tracker:AddDamage(player, 0 / 0)
			t.expect(revision(env, player)).toBe(rev) -- nothing written yet
			env.Tracker:FlushDamage()
			t.expect(revision(env, player)).toBe(rev + 1) -- one write
			t.expect(data(env, player).Quests.Slots[3].Progress).toBe(70)
			t.expect(env.Tracker:PendingDamage(player)).toBe(0.5)
			env.Tracker:AddDamage(player, 0.25)
			env.Tracker:FlushDamage(player)
			t.expect(revision(env, player)).toBe(rev + 1) -- under 1 HP: still waiting
		end)
	end)

	t.describe("round end", function()
		local function roundQuests(): { [string]: any }
			return {
				Week = WEEK,
				Slots = {
					slot("Rounds", "Easy", 2, 0, 250),
					slot("TdmWins", "Medium", 3, 0, 500),
					slot("Turf", "Hard", 6000, 0, 1000),
				},
				LastWeek = {},
			}
		end

		t.it("needs MinRoundSeconds in the round", function()
			local env = newEnv()
			local player = join(env, nil, roundQuests())
			env.Tracker:RoundEnd(player, { PlayedSeconds = QuestConfig.MinRoundSeconds - 1, TurfPoints = 500, Win = true, ModeId = "TeamDeathmatch" })
			t.expect(templates(data(env, player).Quests)).toEqual({ "Rounds", "TdmWins", "Turf" })
			for _, entry in data(env, player).Quests.Slots do
				t.expect(entry.Progress).toBe(0)
			end
			env.Tracker:RoundEnd(player, { PlayedSeconds = QuestConfig.MinRoundSeconds, TurfPoints = 500, Win = true, ModeId = "TeamDeathmatch" })
			local slots = data(env, player).Quests.Slots
			t.expect(slots[1].Progress).toBe(1)
			t.expect(slots[2].Progress).toBe(1)
			t.expect(slots[3].Progress).toBe(500)
		end)

		t.it("counts wins only in the quest's mode", function()
			local env = newEnv()
			local player = join(env, nil, roundQuests())
			env.Tracker:RoundEnd(player, { PlayedSeconds = 600, Win = true, ModeId = "CaptureTheFlag" })
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(0)
			env.Tracker:RoundEnd(player, { PlayedSeconds = 600, Win = false, ModeId = "TeamDeathmatch" })
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(0)
		end)

		t.it("counts only turf and score for a leaver (its work so far), never a played round or a win", function()
			local env = newEnv()
			local player = join(env, nil, roundQuests())
			env.Tracker:RoundEnd(player, { PlayedSeconds = 300, Left = true, TurfPoints = 812.6, Win = true, ModeId = "TeamDeathmatch" })
			local slots = data(env, player).Quests.Slots
			t.expect(slots[1].Progress).toBe(0)
			t.expect(slots[2].Progress).toBe(0)
			t.expect(slots[3].Progress).toBe(812)
		end)

		t.it("counts top 5, MVP, positive rounds and the round's coins", function()
			local env = newEnv()
			local player = join(env, nil, {
				Week = WEEK,
				Slots = {
					slot("CoinsEarned", "Easy", 500, 0, 250),
					slot("TopFive", "Medium", 2, 0, 500),
					slot("Mvp", "Hard", 1, 0, 1000),
				},
				LastWeek = {},
			})
			env.Tracker:RoundEnd(player, { PlayedSeconds = 600, TopFive = true, Mvp = true, Kills = 9, Deaths = 2 })
			local slots = data(env, player).Quests.Slots
			t.expect(slots[2].Progress).toBe(1)
			t.expect(slots[3].Paid).toBe(true)
			env.Tracker:RoundCoins(player, 320, 600, false)
			env.Tracker:RoundCoins(player, 900, 60, false) -- too short a round
			env.Tracker:RoundCoins(player, 900, 600, true) -- left: paid nothing anyway
			t.expect(data(env, player).Quests.Slots[1].Progress).toBe(320)
			local positive = join(env, 4002, {
				Week = WEEK,
				Slots = { slot("PositiveRounds", "Medium", 3, 0, 500) },
				LastWeek = {},
			})
			env.Tracker:RoundEnd(positive, { PlayedSeconds = 600, Kills = 3, Deaths = 3 })
			env.Tracker:RoundEnd(positive, { PlayedSeconds = 600, Kills = 4, Deaths = 3 })
			local entry: any = nil
			for _, candidate in data(env, positive).Quests.Slots do
				if candidate.Template == "PositiveRounds" then
					entry = candidate
				end
			end
			t.expect(entry.Progress).toBe(1)
		end)

		t.it("reads a result row like the round-end show (QuestGate.roundInfo)", function()
			local results = {
				MatchId = "m-1",
				ModeId = "CaptureTheFlag",
				DurationPlayed = 600,
				Winner = { Kind = "Team", TeamId = 1 },
				Combatants = {},
				ModeData = { Players = { { CombatantId = 12, Captures = 2 } } },
				Showcase = {
					Version = 1,
					Mvp = 11,
					Top = { { CombatantId = 11, Score = 2300 } },
					Teams = {},
				},
			}
			local top = QuestGate.roundInfo({ CombatantId = 11, TeamId = 1, Kills = 20, Deaths = 2, Assists = 6, TurfPoints = 900, PlayedSeconds = 590, Left = false }, results)
			t.expect(top.Win).toBe(true)
			t.expect(top.TopFive).toBe(true)
			t.expect(top.Mvp).toBe(true)
			t.expect(top.Score).toBe(2300)
			t.expect(top.PlayedSeconds).toBe(590)
			t.expect(top.ModeId).toBe("CaptureTheFlag")
			local other = QuestGate.roundInfo({ CombatantId = 12, TeamId = 2, Kills = 3, Deaths = 5, Assists = 2, TurfPoints = 100 }, results)
			t.expect(other.Win).toBe(false)
			t.expect(other.TopFive).toBe(false)
			t.expect(other.Mvp).toBe(false)
			t.expect(other.PlayedSeconds).toBe(600) -- no PlayedSeconds: the whole round
			-- MatchScore: 100 a splat, 50 an assist, 300 a flag, -25 a death
			t.expect(other.Score).toBe(3 * 100 + 2 * 50 + 2 * 300 - 5 * 25)
		end)
	end)

	t.describe("who and which rounds count (QuestGate)", function()
		local queue = { ModeId = "TeamDeathmatch", MapId = "SpecArena" }

		t.it("counts live phases of rewarded rounds only", function()
			t.expect(QuestGate.liveRound("Playing", queue, "Queue", true)).toBe(true)
			-- (audit 2026-11-13, Lows: server_meta#35) a rewarded source: an unknown (nil) one no longer counts
			t.expect(QuestGate.liveRound("FinalPhase", queue, "Queue", true)).toBe(true) -- overtime included
			for _, phase in { "Waiting", "Lobby", "Loading", "Intro", "Ended", "Results", "Resetting" } do
				t.expect(QuestGate.liveRound(phase, queue, "Queue", true)).toBe(false)
			end
			t.expect(QuestGate.liveRound("Playing", { ModeId = "TeamDeathmatch", NoRewards = true }, "Queue", true)).toBe(false)
			t.expect(QuestGate.liveRound("Playing", queue, "Custom", true)).toBe(false)
			t.expect(QuestGate.liveRound("Playing", queue, "Test", true)).toBe(false)
			t.expect(QuestGate.liveRound("Playing", { ModeId = "Dummy" }, "Queue", true)).toBe(false)
			t.expect(QuestGate.liveRound("Playing", nil, "Queue", true)).toBe(false)
			t.expect(QuestGate.liveRound("Playing", queue, "Queue", false)).toBe(false)
		end)

		t.it("counts results as the payout does (NoRewards, Custom and Test rounds and the Dummy mode never)", function()
			local results = { MatchId = "m-1", ModeId = "TeamDeathmatch" }
			t.expect(QuestGate.resultsCount(results, "m-1", queue, "Queue", true)).toBe(true)
			t.expect(QuestGate.resultsCount(results, "m-1", { ModeId = "TeamDeathmatch", NoRewards = true }, "Queue", true)).toBe(false)
			t.expect(QuestGate.resultsCount(results, "m-1", queue, "Custom", true)).toBe(false)
			t.expect(QuestGate.resultsCount({ MatchId = "m-1", ModeId = "TeamDeathmatch", Source = "Test" }, "m-1", queue, nil, true)).toBe(false)
			t.expect(QuestGate.resultsCount({ MatchId = "m-1", ModeId = "Dummy" }, "m-1", queue, "Queue", true)).toBe(false)
			t.expect(QuestGate.resultsCount(results, "m-1", queue, "Queue", false)).toBe(false)
		end)

		t.it("counts real players deployed in the round with a loaded profile, never bots", function()
			local player = Support.fakePlayer(1)
			t.expect(QuestGate.player({ Kind = "Player", Player = player }, true, true)).toBe(true)
			t.expect(QuestGate.player({ Kind = "Bot" }, true, true)).toBe(false)
			t.expect(QuestGate.player({ Kind = "Player", Player = player }, false, true)).toBe(false) -- in the lobby
			t.expect(QuestGate.player({ Kind = "Player", Player = player }, true, false)).toBe(false)
			t.expect(QuestGate.player(nil, true, true)).toBe(false)
			t.expect(QuestGate.victimCounts("Player", false)).toBe(true)
			t.expect(QuestGate.victimCounts("Bot", true)).toBe(true)
			t.expect(QuestGate.victimCounts("Bot", false)).toBe(false)
			t.expect(QuestGate.victimCounts("Bot")).toBe(QuestConfig.CountBotVictims)
		end)
	end)

	t.describe("splats (QuestFeats)", function()
		t.it("credits the killer's splat with its weapon, head hit and distance, and every assist", function()
			local feats = QuestFeats.new()
			local credits = feats:Eliminated(
				elimination(2, 1, { WeaponId = "InkSniper", Headshot = true, AssistIds = { 3, 1, 2, 3 } }),
				true,
				52,
				0
			)
			t.expect(sources(credits, 1)).toEqual({ "Splat" })
			t.expect(credits[1].Events[1]).toEqual({ Source = "Splat", WeaponId = "InkSniper", Headshot = true, Distance = 52 })
			t.expect(sources(credits, 3)).toEqual({ "Assist" })
			t.expect(#credits).toBe(2)
			-- a self-splat or an environment death credits nobody
			t.expect(#feats:Eliminated(elimination(2, 2), true, nil, 1)).toBe(0)
			t.expect(#feats:Eliminated(elimination(2, nil), true, nil, 1)).toBe(0)
		end)

		t.it("gives a double splat when the chain reaches two within ChainWindow, once per chain", function()
			local feats = QuestFeats.new()
			local window = QuestConfig.ChainWindow
			t.expect(sources(feats:Eliminated(elimination(2, 1), true, nil, 0), 1)).toEqual({ "Splat" })
			t.expect(sources(feats:Eliminated(elimination(3, 1), true, nil, window - 0.1), 1)).toEqual({ "Splat", "DoubleSplat" })
			t.expect(sources(feats:Eliminated(elimination(4, 1), true, nil, window + 1), 1)).toEqual({ "Splat", "Dominating" }) -- a triple
			-- too slow: a new chain
			t.expect(sources(feats:Eliminated(elimination(5, 1), true, nil, 3 * window), 1)).toEqual({ "Splat" })
			-- being splatted ends the chain
			feats:Eliminated(elimination(1, 9), true, nil, 3 * window + 1)
			t.expect(sources(feats:Eliminated(elimination(6, 1), true, nil, 3 * window + 2), 1)).toEqual({ "Splat" }) -- a new chain
		end)

		t.it("goes Dominating at KillRewards' streak and gets revenge on the last enemy who splatted it", function()
			local feats = QuestFeats.new()
			local streak = ProgressionConfig.KillBonuses.DominatingStreak
			feats:Eliminated(elimination(1, 7), true, nil, 0) -- 7 splats 1: 7 is 1's revenge target
			local last: { string } = {}
			for index = 1, streak do
				last = sources(feats:Eliminated(elimination(10 + index, 1), true, nil, index * 100), 1)
			end
			t.expect(table.find(last, "Dominating")).never.toBeNil()
			t.expect(sources(feats:Eliminated(elimination(7, 1), true, nil, 5000), 1)).toEqual({ "Splat", "Revenge" })
			t.expect(sources(feats:Eliminated(elimination(7, 1), true, nil, 6000), 1)).toEqual({ "Splat" }) -- once
		end)

		t.it("credits nothing for a victim that does not count (bots while CountBotVictims is off), streaks still move", function()
			local feats = QuestFeats.new()
			t.expect(#feats:Eliminated(elimination(2, 1, { AssistIds = { 3 } }), false, nil, 0)).toBe(0)
			feats:Eliminated(elimination(4, 1), false, nil, 100)
			-- the payout's streak counted both: the third splat is Dominating (when the streak is 3)
			local third = sources(feats:Eliminated(elimination(5, 1), true, nil, 200), 1)
			if ProgressionConfig.KillBonuses.DominatingStreak == 3 then
				t.expect(table.find(third, "Dominating")).never.toBeNil()
			end
			feats:Captured(1)
			feats:Captured(1)
			t.expect(feats:Captures(1)).toBe(2)
			feats:Reset()
			t.expect(feats:Captures(1)).toBe(0)
		end)
	end)

	t.describe("admin and dev calls", function()
		t.it("sets progress (clamped), completing and paying at the target, and refuses a paid quest", function()
			local env = newEnv()
			local player = join(env, nil, standard())
			t.expect((env.Tracker:SetProgress(player, 2, 7.9))).toBe(true)
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(7)
			t.expect((env.Tracker:SetProgress(player, 2, -3))).toBe(true)
			t.expect(data(env, player).Quests.Slots[2].Progress).toBe(0)
			t.expect((env.Tracker:SetProgress(player, 2, 999))).toBe(true)
			t.expect(data(env, player).Quests.Slots[2].Paid).toBe(true)
			t.expect(data(env, player).Currency).toBe(500)
			t.expect(select(2, env.Tracker:SetProgress(player, 2, 1))).toBe("AlreadyDone")
			t.expect(select(2, env.Tracker:Complete(player, 2))).toBe("AlreadyDone")
			t.expect(select(2, env.Tracker:Complete(player, 4))).toBe("NoQuest")
			t.expect(select(2, env.Tracker:SetProgress(player, 1.5, 1))).toBe("BadArgs")
			t.expect((env.Tracker:Complete(player, 3))).toBe(true)
			t.expect(data(env, player).Currency).toBe(1500)
			t.expect(#env.Completed).toBe(2)
		end)

		t.it("rerolls one quest into another of its tier (progress 0) and redraws the week avoiding the current ones", function()
			local env = newEnv()
			local quests = standard()
			quests.Slots[3].Progress = 1200
			local player = join(env, nil, quests)
			t.expect((env.Tracker:Reroll(player, 3))).toBe(true)
			local after = data(env, player).Quests
			t.expect(after.Slots[3].Template).never.toBe("Turf")
			t.expect(after.Slots[3].Tier).toBe("Hard")
			t.expect(after.Slots[3].Progress).toBe(0)
			t.expect(after.Slots[1]).toEqual(quests.Slots[1])
			t.expect(select(2, env.Tracker:Reroll(player, 9))).toBe("NoQuest")
			local current = templates(after)
			t.expect((env.Tracker:Redraw(player))).toBe(true)
			local redrawn = data(env, player).Quests
			t.expect(redrawn.Week).toBe(WEEK)
			t.expect(redrawn.LastWeek).toEqual(current)
			t.expect(#redrawn.Slots).toBe(3)
			for _, entry in redrawn.Slots do
				t.expect(table.find(current, entry.Template)).toBeNil()
			end
			t.expect((ProfileSchema.validate(data(env, player)))).toBe(true)
		end)

		t.it("answers NotLoaded for a player without a profile", function()
			local env = newEnv()
			local stranger = Support.fakePlayer(999)
			t.expect(select(2, env.Tracker:Ensure(stranger))).toBe("NotLoaded")
			t.expect(env.Tracker:Get(stranger)).toBeNil()
			t.expect((env.Tracker:Complete(stranger, 1))).toBe(false)
		end)

		t.it("QuestService exposes the CONTRACT §3 API", function()
			local QuestService = require(Services.QuestService) :: any
			t.expect(QuestService.Name).toBe("QuestService")
			t.expect(type(QuestService.Completed.Connect)).toBe("function")
			for _, name in { "GetQuests", "Feed", "SetProgress", "Complete", "Reroll", "Redraw", "SetClock", "Ensure", "DevCommand" } do
				t.expect(type(QuestService[name])).toBe("function")
			end
			for _, dependency in { "DataService", "MatchService", "ProgressionService", "MovementValidationService" } do
				t.expect(QuestService.Dependencies).toContain(dependency)
			end
		end)

		t.it("starts every new profile with the shop's starter weapons owned (so the weapon quests can be drawn)", function()
			local context = QuestTracker.contextOf(ProfileSchema.new(MONDAY), { Modes = {}, JumpPads = false })
			for _, id in ItemCatalog.StarterItems do
				t.expect(context.Owned[id]).toBe(true)
			end
			t.expect(context.JumpPads).toBe(false)
		end)
	end)
end
