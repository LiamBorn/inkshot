--!strict
--[[
	Admin/QuestCommands (weekly quests build, server helper, 2026-10-10; reference/quests/CONTRACT.md §3, PLAN.md §7;
	reference/admin_panel/CONTRACT.md §4.2 / §4.5 / §5): quests, quest (set / complete / reroll) and questweek.

	The commands run against a QuestService made of the real QuestService/QuestTracker over Data.Support's
	ProfileManager on a MockDataStore with a fake clock, and a fake ctx like Admin/DataCommands.spec. Nothing here
	reaches the real QuestService, DataService, a remote or the Studio profile store. The "pipeline" tests run the
	commands through an isolated AdminService.new runtime (every effect replaced), so the arg types, When and the
	admin check apply too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ServicesFolder = ServerScriptService.Server.Services
local AdminFolder = ServicesFolder.AdminService
local Commands = AdminFolder.Commands
local QuestTracker = require(ServicesFolder.QuestService.QuestTracker)

local MONDAY = 1791158400 -- 2026-10-05 00:00 UTC (week 2961)
local NOW = MONDAY + 2 * 86400
local WEEK = 2961
local CALLER = { Name = "Boss", DisplayName = "Boss", UserId = 1001 }
local ALICE = { Name = "Alice", DisplayName = "Alice", UserId = 2001 }
local BOB = { Name = "Bob", DisplayName = "Bob", UserId = 2002 }
local LIMITS = { MaxCoins = 1e6, MaxXp = 1e6, ResultLines = 8, AuditSize = 200 }
local NAMES = { "quests", "quest", "questweek" }

local function target(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	return string.format(fmt, ...)
end

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local function slot(template: string, tier: string, target: number, progress: number, amount: number, weapon: string?): { [string]: any }
	return {
		Template = template,
		Tier = tier,
		Variant = { Weapon = weapon },
		Text = (QuestDraw.render(template, tier, { Weapon = weapon })) or template,
		Target = target,
		Progress = progress,
		Reward = { Kind = "Coins", Amount = amount },
		DoneAt = 0,
		Paid = false,
	}
end

local function standard(): { [string]: any }
	return {
		Week = WEEK,
		Slots = {
			slot("Splats", "Easy", 15, 3, 250),
			slot("SplatsWith", "Medium", 25, 24, 500, "InkPistol"),
			slot("Turf", "Hard", 6000, 1200, 1000),
		},
		LastWeek = { "Assists" },
	}
end

type World = { Server: Support.Harness, Tracker: QuestTracker.Tracker, Quest: any, Data: any, Completed: { any } }

-- A QuestService (the real tracker on a mock store) and a DataService that only names its store.
local function world(storeKind: string?): World
	local clock = Support.fakeClock(NOW)
	local server = Support.harness({ Clock = clock })
	local completed: { any } = {}
	local tracker = QuestTracker.new({
		Data = Support.dataAdapter(server.Manager),
		Now = clock.Now,
		Rotation = function(): QuestTracker.Rotation
			return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
		end,
		OnCompleted = function(player: any, index: number, entry: any)
			table.insert(completed, { Player = player, Index = index, Slot = entry })
		end,
	})
	local quest = {
		GetQuests = function(_self: any, player: any): any
			return tracker:Get(player)
		end,
		SetProgress = function(_self: any, player: any, index: number, progress: number): (boolean, string?)
			return tracker:SetProgress(player, index, progress)
		end,
		Complete = function(_self: any, player: any, index: number): (boolean, string?)
			return tracker:Complete(player, index)
		end,
		Reroll = function(_self: any, player: any, index: number): (boolean, string?)
			return tracker:Reroll(player, index)
		end,
		Redraw = function(_self: any, player: any): (boolean, string?)
			return tracker:Redraw(player)
		end,
	}
	local data = {
		GetStoreKind = function(_self: any): string
			return storeKind or "DataStore"
		end,
	}
	return { Server = server, Tracker = tracker, Quest = quest, Data = data, Completed = completed }
end

-- Loads `player` into the world with `quests` (default: the standard week).
local function load(w: World, player: any, quests: { [string]: any }?)
	local profile, reason = w.Server.Manager:LoadAsync(player)
	assert(profile ~= nil, "load failed: " .. tostring(reason))
	Support.set(w.Server, player, { Quests = quests or standard() })
end

local function stored(w: World, player: any): any
	return w.Server.Manager:GetData(player)
end

-- A fake ctx (admin CONTRACT §4.5), as in Admin/DataCommands.spec.
local function newCtx(w: World, fields: { [string]: any }?): any
	local extra: { [string]: any } = fields or {}
	local ctx: any = {
		Caller = CALLER,
		Args = {},
		IsStudio = extra.IsStudio == true,
		DryRun = false,
		Services = extra.Services or { QuestService = w.Quest, DataService = w.Data },
		Effects = {
			Now = function(): number
				return NOW
			end,
		},
		Limits = LIMITS,
		Logs = {},
	}
	function ctx.Ok(fmt: string, ...: any): any
		return { Ok = true, Text = format(fmt, ...) }
	end
	function ctx.Fail(fmt: string, ...: any): any
		return { Ok = false, Text = format(fmt, ...) }
	end
	function ctx.Lines(text: string, lines: { string }, ok: boolean?): any
		return { Ok = ok ~= false, Text = text, Lines = lines }
	end
	function ctx.Describe(targets: any): string
		local list = if targets.Kind ~= nil then { targets } else targets
		if #list == 1 then
			return if list[1].Player == CALLER then "you" else list[1].Name
		end
		return string.format("%d players", #list)
	end
	function ctx.Log(fmt: string, ...: any)
		table.insert(ctx.Logs, format(fmt, ...))
	end
	return ctx
end

local function command(name: string): any
	return require(Commands:FindFirstChild(name) :: any)
end

local function noop() end

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")

	t.describe("definitions", function()
		t.it("are named after their modules, in the Data group, with a Run", function()
			for _, name in NAMES do
				local def = command(name)
				t.expect(def.Name).toBe(name)
				t.expect(def.Group).toBe("Data")
				t.expect(type(def.Run)).toBe("function")
			end
		end)

		t.it("pass the registry and ArgWalk checks", function()
			local okRegistry, Registry = pcall(require, AdminFolder:FindFirstChild("Registry") :: any)
			if not okRegistry or ArgTypes == nil then
				t.fail("needs AdminService.Registry and Shared.Admin.ArgTypes")
			end
			for _, name in NAMES do
				local def = command(name)
				local ok, why = (Registry :: any).validate(def, ArgTypes, 8, "Admin.")
				if not ok then
					t.fail(tostring(why))
				end
				if ArgWalk ~= nil then
					local problem = ArgWalk.validate(def.Args or {}, ArgTypes)
					if problem ~= nil then
						t.fail(name .. ": " .. problem)
					end
				end
			end
		end)

		t.it("target one player (no bots); quest asks for a progress only for set; slots 1..SlotsPerWeek", function()
			for _, name in NAMES do
				local first = command(name).Args[1]
				t.expect(first.Type).toBe("Player")
				t.expect(first.Options == nil or first.Options.Bots ~= true).toBe(true)
			end
			local def = command("quest")
			if ArgWalk == nil then
				t.fail("needs Shared.Admin.ArgWalk")
			end
			t.expect(#ArgWalk.active(def.Args, { "me", 1, "set" })).toBe(4)
			t.expect(#ArgWalk.active(def.Args, { "me", 1, "complete" })).toBe(3)
			t.expect(#ArgWalk.active(def.Args, { "me", 1, "reroll" })).toBe(3)
			t.expect(def.Args[2].Options.Max).toBe(QuestConfig.SlotsPerWeek)
		end)

		t.it("never fire a remote or open a store themselves", function()
			for _, name in NAMES do
				local source = (Commands:FindFirstChild(name) :: any).Source
				t.expect(string.find(source, "Fire%(") == nil).toBe(true)
				t.expect(string.find(source, "Shared%.Networking") == nil).toBe(true)
				t.expect(string.find(source, "DataStoreService") == nil).toBe(true)
			end
		end)
	end)

	t.describe("quests", function()
		local quests = command("quests")

		t.it("shows the three quests with progress, reward and done, and the time to the reset", function()
			local w = world()
			local week = standard()
			week.Slots[1].Progress = 15
			week.Slots[1].Paid = true
			week.Slots[1].DoneAt = MONDAY
			load(w, ALICE, week)
			local result = quests.Run(newCtx(w), target(ALICE))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Quests for Alice (week 2961)")
			t.expect(result.Lines).toEqual({
				"1. Easy: Splat 15 enemies, 15/15, 250 coins (done)",
				"2. Medium: Splat 25 enemies with the Ink Pistol, 24/25, 500 coins",
				"3. Hard: Ink 6,000p of turf, 1,200/6,000, 1,000 coins",
				"Resets in 5D 00H 00M",
			})
			t.expect(w.Server.Manager:Get(ALICE :: any).Revision).toBe(1) -- read only: just the set
		end)

		t.it("says when nothing is drawn yet or the profile isn't loaded", function()
			local w = world()
			load(w, ALICE, { Week = 0, Slots = {}, LastWeek = {} })
			local empty = quests.Run(newCtx(w), target(ALICE))
			t.expect(empty.Ok).toBe(true)
			t.expect(empty.Text).toBe("Alice has no quests drawn yet")
			local missing = quests.Run(newCtx(w), target(BOB))
			t.expect(missing.Ok).toBe(false)
			t.expect(missing.Text).toBe("Bob's profile isn't loaded yet")
			t.expect(quests.Run(newCtx(w, { Services = {} }), target(ALICE)).Ok).toBe(false)
		end)
	end)

	t.describe("quest", function()
		local quest = command("quest")

		t.it("sets a quest's progress (clamped) and completes it at the target, paying once", function()
			local w = world()
			load(w, ALICE)
			local set = quest.Run(newCtx(w), target(ALICE), 3, "set", 2500)
			t.expect(set.Ok).toBe(true)
			t.expect(set.Text).toBe("Set Alice's quest 3 to 2500/6000 (Ink 6,000p of turf)")
			t.expect(stored(w, ALICE).Quests.Slots[3].Progress).toBe(2500)
			local done = quest.Run(newCtx(w), target(ALICE), 2, "set", 99999)
			t.expect(done.Ok).toBe(true)
			t.expect(done.Text).toBe("Completed Alice's quest 2 (Splat 25 enemies with the Ink Pistol): +500 coins")
			t.expect(stored(w, ALICE).Currency).toBe(500)
			t.expect(#w.Completed).toBe(1)
			local again = quest.Run(newCtx(w), target(ALICE), 2, "complete")
			t.expect(again.Ok).toBe(false)
			t.expect(again.Text).toBe("Couldn't change Alice's quest 2: Alice already finished that quest")
			t.expect(stored(w, ALICE).Currency).toBe(500)
			t.expect(#w.Completed).toBe(1)
		end)

		t.it("completes a quest: the coins are paid and the completion announced", function()
			local w = world()
			load(w, ALICE)
			local result = quest.Run(newCtx(w), target(ALICE), 1, "complete")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Completed Alice's quest 1 (Splat 15 enemies): +250 coins")
			t.expect(stored(w, ALICE).Quests.Slots[1].Paid).toBe(true)
			t.expect(stored(w, ALICE).Currency).toBe(250)
			t.expect(w.Completed[1].Index).toBe(1)
		end)

		t.it("rerolls a quest into another of its tier with progress 0", function()
			local w = world()
			load(w, ALICE)
			local result = quest.Run(newCtx(w), target(ALICE), 3, "reroll")
			t.expect(result.Ok).toBe(true)
			local after = stored(w, ALICE).Quests.Slots[3]
			t.expect(after.Template).never.toBe("Turf")
			t.expect(after.Tier).toBe("Hard")
			t.expect(after.Progress).toBe(0)
			t.expect(result.Text).toBe("Rerolled Alice's quest 3: " .. after.Text)
		end)

		t.it("refuses a bad slot, a bad action, a missing progress and a player without a profile", function()
			local w = world()
			load(w, ALICE, { Week = WEEK, Slots = { slot("Splats", "Easy", 15, 0, 250) }, LastWeek = {} })
			t.expect(quest.Run(newCtx(w), target(ALICE), 0, "complete").Ok).toBe(false)
			t.expect(quest.Run(newCtx(w), target(ALICE), QuestConfig.SlotsPerWeek + 1, "complete").Ok).toBe(false)
			t.expect(quest.Run(newCtx(w), target(ALICE), 1, "explode").Ok).toBe(false)
			t.expect(quest.Run(newCtx(w), target(ALICE), 1, "set", nil).Ok).toBe(false)
			t.expect(quest.Run(newCtx(w), target(BOB), 1, "complete").Ok).toBe(false)
			t.expect(stored(w, ALICE).Currency).toBe(0)
		end)

		t.it("names the Studio store in Studio", function()
			local w = world("Mock")
			load(w, ALICE)
			local result = quest.Run(newCtx(w, { IsStudio = true }), target(ALICE), 3, "set", 10)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("(Studio mock store)")
		end)
	end)

	t.describe("questweek", function()
		local questweek = command("questweek")

		t.it("draws new quests for this week, the old ones become last week", function()
			local w = world()
			load(w, ALICE)
			local result = questweek.Run(newCtx(w), target(ALICE))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("New quests for Alice this week")
			local after = stored(w, ALICE).Quests
			t.expect(after.Week).toBe(WEEK)
			t.expect(after.LastWeek).toEqual({ "Splats", "SplatsWith", "Turf" })
			t.expect(#result.Lines).toBe(#after.Slots)
			for index, entry in after.Slots do
				t.expect(entry.Progress).toBe(0)
				t.expect(result.Lines[index]).toBe(string.format("%d. %s: %s", index, entry.Tier, entry.Text))
			end
			t.expect(questweek.Run(newCtx(w), target(BOB)).Ok).toBe(false)
		end)
	end)

	t.describe("pipeline", function()
		local okAdmin, AdminService = pcall(require, AdminFolder :: any)
		if not okAdmin or type(AdminService) ~= "table" or type((AdminService :: any).new) ~= "function" then
			t.skip("runs through an isolated AdminService.new runtime (needs AdminService.new)", noop)
			return
		end

		local function runtime(w: World): any
			local players = { CALLER, ALICE, BOB }
			return (AdminService :: any).new({
				Admins = { CALLER.UserId },
				Commands = { command("quests"), command("quest"), command("questweek") },
				Services = {
					QuestService = w.Quest,
					DataService = w.Data,
					CharacterService = {
						GetCombatantByPlayer = function()
							return nil
						end,
					},
				},
				Actions = false,
				Logger = { Info = noop, Warn = noop },
				Warn = noop,
				Effects = {
					IsStudio = function(): boolean
						return false
					end,
					Now = function(): number
						return NOW
					end,
					Kick = function()
						error("Kick must not be reached")
					end,
					Ban = function(): (boolean, string?)
						error("Ban must not be reached")
					end,
					Unban = function(): (boolean, string?)
						error("Unban must not be reached")
					end,
					FilterBroadcast = function(text: string): (boolean, string)
						return true, text
					end,
					FilterForUser = function(text: string): (boolean, string)
						return true, text
					end,
					GetUserIdFromName = function(): number?
						return nil
					end,
					Fire = noop,
					FireAll = noop,
					GetEnv = function(caller: any): any
						return {
							Caller = caller,
							Players = players,
							Teams = {},
							Bots = {},
							IsDeployed = function(): boolean
								return false
							end,
							TeamOf = function(): number?
								return nil
							end,
							ItemCatalog = ItemCatalog,
							MapInfo = {},
							ModeCatalog = {},
						}
					end,
				},
			})
		end

		t.it("runs quest set / complete / reroll and quests from the wire args, admins only", function()
			local w = world()
			load(w, ALICE)
			local admin = runtime(w)
			local set = admin:Dispatch(CALLER, "quest", { "u:2001", 1, "set", 7 })
			t.expect(set.Ok).toBe(true)
			t.expect(stored(w, ALICE).Quests.Slots[1].Progress).toBe(7)
			t.expect(admin:Dispatch(CALLER, "quest", { "u:2001", 2, "complete" }).Ok).toBe(true)
			t.expect(stored(w, ALICE).Currency).toBe(500)
			t.expect(admin:Dispatch(CALLER, "quest", { "u:2001", 4, "complete" }).Ok).toBe(false) -- out of range
			t.expect(admin:Dispatch(CALLER, "quest", { "u:2001", 1, "jump" }).Ok).toBe(false) -- not a choice
			t.expect(admin:Dispatch(ALICE, "quest", { "me", 3, "complete" }).Ok).toBe(false) -- not an admin
			t.expect(stored(w, ALICE).Quests.Slots[3].Paid).toBe(false)
			local shown = admin:Dispatch(CALLER, "quests", { "u:2001" })
			t.expect(shown.Ok).toBe(true)
			t.expect(table.concat(shown.Lines or {}, "\n")).toContain("7/15")
			t.expect(admin:Dispatch(CALLER, "questweek", { "u:2001" }).Ok).toBe(true)
			t.expect(stored(w, ALICE).Quests.LastWeek).toEqual({ "Splats", "SplatsWith", "Turf" })
		end)
	end)
end
