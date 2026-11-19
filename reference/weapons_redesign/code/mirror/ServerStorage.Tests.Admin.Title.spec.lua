--!strict
--[[
	Admin/Title (titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §6, reference/titles/PLAN.md §5;
	reference/admin_panel/CONTRACT.md §4.2 / §4.5 / §4.6 / §5): the `title` command (alias givetitle).

	The command runs against a TitleService made of the real TitleService/TitleCore over Data.Support's ProfileManager on
	a MockDataStore (titles granted through the real InventoryService/Inventory), with fake players and a detached
	records folder, and a fake ctx like Admin/QuestCommands.spec. Nothing here reaches the real TitleService,
	DataService, a remote or the Studio profile store. The "pipeline" test runs it through an isolated AdminService.new
	runtime (every effect replaced), so the arg types, the guards and the admin check apply too.
	Covers: grant + equip, already owned, none, the Developer guard (guard and Run), bots record-only (no store write),
	the Studio store note, failures, the catalog entry, no remote of its own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ServicesFolder = ServerScriptService.Server.Services
local AdminFolder = ServicesFolder.AdminService
local Commands = AdminFolder.Commands
local TitleCore = require(ServicesFolder.TitleService.TitleCore)

local PLAYER_TITLE = Keys.PlayerAttributes.TitleId
local RECORD = Keys.CombatantAttributes
local DEV_ID = 2353469988
local BOT_ID = 7
local DEVELOPERS_ONLY = "The Developer title is for developers only"

local function fakePlayer(userId: number, name: string): any
	local player = Support.fakePlayer(userId, name)
	player.DisplayName = name
	player.Attrs = {}
	function player.SetAttribute(self: any, key: string, value: any)
		self.Attrs[key] = value
	end
	function player.GetAttribute(self: any, key: string): any
		return self.Attrs[key]
	end
	return player
end

local function target(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

local function botTarget(): any
	return { Kind = "Bot", CombatantId = BOT_ID, Name = "Bot Ana" }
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

type World = {
	Server: Support.Harness,
	Core: TitleCore.Core,
	Title: any,
	Data: any,
	Records: Folder,
	Bot: Folder,
	Saves: { any },
	Caller: any,
	Alice: any,
	Bob: any,
	Dev: any,
}

-- A TitleService over the real TitleCore (mock store); Caller, Alice and Dev are loaded, Bob is not.
local function world(storeKind: string?): World
	local env = Support.inventory()
	local saves: { any } = {}
	local records = Instance.new("Folder")
	local bot = Instance.new("Folder")
	bot.Name = tostring(BOT_ID)
	bot:SetAttribute(RECORD.Id, BOT_ID)
	bot:SetAttribute(RECORD.Kind, "Bot")
	bot.Parent = records
	local core = TitleCore.new({
		Data = Support.dataAdapter(env.Server.Manager, nil, saves),
		Grant = function(player: any, id: string, source: string): (boolean, string?)
			return env.Inventory:GrantItem(player, id, source)
		end,
		IsDeveloper = function(userId: number): boolean
			return userId == DEV_ID
		end,
		Records = function(): Instance?
			return records
		end,
	})
	local title = {
		GiveAndEquip = function(_self: any, player: any, id: string, source: string): (boolean, string?, boolean)
			return core:GiveAndEquip(player, id, source)
		end,
		SetBotTitle = function(_self: any, combatantId: number, id: string?): (boolean, string?)
			return core:SetBotTitle(combatantId, id)
		end,
		IsDeveloper = function(_self: any, player: any): boolean
			return core:IsDeveloper(player)
		end,
	}
	local data = {
		GetStoreKind = function(_self: any): string
			return storeKind or "DataStore"
		end,
	}
	local w = {
		Server = env.Server,
		Core = core,
		Title = title,
		Data = data,
		Records = records,
		Bot = bot,
		Saves = saves,
		Caller = fakePlayer(1001, "Boss"),
		Alice = fakePlayer(3001, "Alice"),
		Bob = fakePlayer(3002, "Bob"),
		Dev = fakePlayer(DEV_ID, "LiamBorn"),
	} :: any
	for _, player in { w.Caller, w.Alice, w.Dev } do
		local profile, reason = env.Server.Manager:LoadAsync(player)
		assert(profile ~= nil, "load failed: " .. tostring(reason))
		core:Load(player)
	end
	table.clear(saves) -- the developer's load-time grant
	return w :: World
end

local function stored(w: World, player: any): any
	return w.Server.Manager:GetData(player)
end

-- A fake ctx (admin CONTRACT §4.5), as in Admin/QuestCommands.spec.
local function newCtx(w: World, fields: { [string]: any }?): any
	local extra: { [string]: any } = fields or {}
	local ctx: any = {
		Caller = extra.Caller or w.Caller,
		Args = extra.Args or {},
		IsStudio = extra.IsStudio == true,
		DryRun = false,
		Services = extra.Services or { TitleService = w.Title, DataService = w.Data },
		Effects = {},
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
			return if list[1].Player ~= nil and list[1].Player == ctx.Caller then "you" else list[1].Name
		end
		return string.format("%d players", #list)
	end
	function ctx.CombatantOf(t: any): number?
		return if t.Kind == "Bot" then t.CombatantId else nil
	end
	function ctx.Log(fmt: string, ...: any)
		table.insert(ctx.Logs, format(fmt, ...))
	end
	return ctx
end

local function command(): any
	return require(Commands:FindFirstChild("title") :: any)
end

local function noop() end

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	local def = command()

	t.describe("definition", function()
		t.it("is title (alias givetitle) in the Data group at Order 435, as CONTRACT §6 says", function()
			t.expect(def.Name).toBe("title")
			t.expect(def.Aliases).toEqual({ "givetitle" })
			t.expect(def.Group).toBe("Data")
			t.expect(def.Order).toBe(435)
			t.expect(def.Description).toBe("Give and equip a title (none = take it off)")
			t.expect(type(def.Run)).toBe("function")
		end)

		t.it("asks for a title (every TitleConfig id, then none) and players (optional, me, bots allowed)", function()
			local first, second = def.Args[1], def.Args[2]
			t.expect(first.Name).toBe("title")
			t.expect(first.Type).toBe("Choice")
			local expected: { string } = {}
			for _, entry in TitleConfig.List do
				table.insert(expected, entry.Id)
			end
			table.insert(expected, "none")
			t.expect(first.Options.Choices).toEqual(expected)
			t.expect(second.Name).toBe("players")
			t.expect(second.Type).toBe("Players")
			t.expect(second.Optional).toBe(true)
			t.expect(second.Default).toBe("me")
			t.expect(second.Options.Bots).toBe(true)
			t.expect(#def.Args).toBe(2)
		end)

		t.it("passes the registry and ArgWalk checks", function()
			local okRegistry, Registry = pcall(require, AdminFolder:FindFirstChild("Registry") :: any)
			if not okRegistry or ArgTypes == nil then
				t.fail("needs AdminService.Registry and Shared.Admin.ArgTypes")
			end
			local ok, why = (Registry :: any).validate(def, ArgTypes, 8, "Admin.")
			if not ok then
				t.fail(tostring(why))
			end
			if ArgWalk ~= nil then
				local problem = ArgWalk.validate(def.Args or {}, ArgTypes)
				if problem ~= nil then
					t.fail(problem)
				end
			end
		end)

		t.it("never fires a remote or opens a store itself (it rides the existing DebugCommand)", function()
			local source = (Commands:FindFirstChild("title") :: any).Source
			t.expect(string.find(source, "Fire%(") == nil).toBe(true)
			t.expect(string.find(source, "Shared%.Networking") == nil).toBe(true)
			t.expect(string.find(source, "DataStoreService") == nil).toBe(true)
		end)
	end)

	t.describe("players", function()
		t.it("grants a missing title and puts it on (saved, published)", function()
			local w = world()
			local result = def.Run(newCtx(w), "FrostGlint", { target(w.Alice) })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Gave Alice Frost Glint and put it on")
			t.expect(table.find(stored(w, w.Alice).OwnedCosmetics, "FrostGlint")).never.toBeNil()
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("FrostGlint")
			t.expect(w.Alice:GetAttribute(PLAYER_TITLE)).toBe("FrostGlint")
			t.expect(#w.Saves >= 1).toBe(true)
			local mine = def.Run(newCtx(w), "GoldVolt", { target(w.Caller) })
			t.expect(mine.Text).toBe("Gave you Gold Volt and put it on")
		end)

		t.it("puts an owned title on without granting it again", function()
			local w = world()
			def.Run(newCtx(w), "FrostGlint", { target(w.Alice) })
			def.Run(newCtx(w), "GoldVolt", { target(w.Alice) })
			local result = def.Run(newCtx(w), "FrostGlint", { target(w.Alice) })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Put Frost Glint on Alice")
			local count = 0
			for _, id in stored(w, w.Alice).OwnedCosmetics do
				if id == "FrostGlint" then
					count += 1
				end
			end
			t.expect(count).toBe(1)
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("FrostGlint")
		end)

		t.it("none takes the title off and keeps it owned", function()
			local w = world()
			def.Run(newCtx(w), "Inferno", { target(w.Alice) })
			local result = def.Run(newCtx(w), "none", { target(w.Alice) })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Took the title off Alice")
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("")
			t.expect(table.find(stored(w, w.Alice).OwnedCosmetics, "Inferno")).never.toBeNil()
			t.expect(w.Alice:GetAttribute(PLAYER_TITLE)).toBeNil()
		end)

		t.it("names the Studio store in Studio, like give", function()
			local mock = world("Mock")
			local result = def.Run(newCtx(mock, { IsStudio = true }), "HoloFoil", { target(mock.Alice) })
			t.expect(result.Text).toBe("Gave Alice Holo Foil and put it on (Studio mock store)")
			local real = world()
			local inProfileStore = def.Run(newCtx(real, { IsStudio = true }), "HoloFoil", { target(real.Alice) })
			t.expect(inProfileStore.Text).toContain("(Studio profile store)")
		end)

		t.it("reports players it couldn't change (no profile) and lists mixed results", function()
			local w = world()
			local single = def.Run(newCtx(w), "GoldVolt", { target(w.Bob) })
			t.expect(single.Ok).toBe(false)
			t.expect(single.Text).toBe("Couldn't give Bob Gold Volt: profile isn't loaded yet")
			local mixed = def.Run(newCtx(w), "GoldVolt", { target(w.Alice), target(w.Bob) })
			t.expect(mixed.Ok).toBe(true)
			t.expect(mixed.Text).toBe("Put Gold Volt on 1 of 2")
			t.expect(mixed.Lines).toEqual({ "Bob: profile isn't loaded yet", "Alice: given and worn" })
			t.expect(def.Run(newCtx(w, { Services = {} }), "GoldVolt", { target(w.Alice) }).Ok).toBe(false)
			t.expect(def.Run(newCtx(w), "Nope", { target(w.Alice) }).Ok).toBe(false)
		end)
	end)

	t.describe("the Developer title", function()
		t.it("the guard refuses it for anyone who isn't a developer, and for bots (reopens the title prompt)", function()
			local w = world()
			local guard = def.Guards[2]
			local refused, index = guard(newCtx(w, { Args = { "Developer", { target(w.Alice) } } }))
			t.expect(refused).toBe(DEVELOPERS_ONLY)
			t.expect(index).toBe(1)
			t.expect((guard(newCtx(w, { Args = { "Developer", { target(w.Dev), botTarget() } } })))).toBe(DEVELOPERS_ONLY)
			t.expect((guard(newCtx(w, { Args = { "Developer", { target(w.Dev) } } })))).toBeNil()
			t.expect((guard(newCtx(w, { Args = { "GoldVolt", { target(w.Alice) } } })))).toBeNil()
		end)

		t.it("Run refuses it too, changing nothing; a developer gets it back", function()
			local w = world()
			local refused = def.Run(newCtx(w), "Developer", { target(w.Alice) })
			t.expect(refused.Ok).toBe(false)
			t.expect(refused.Text).toBe(DEVELOPERS_ONLY)
			t.expect(table.find(stored(w, w.Alice).OwnedCosmetics, "Developer")).toBeNil()
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("")
			def.Run(newCtx(w, { Caller = w.Dev }), "GoldVolt", { target(w.Dev) })
			local back = def.Run(newCtx(w, { Caller = w.Dev }), "Developer", { target(w.Dev) })
			t.expect(back.Ok).toBe(true)
			t.expect(back.Text).toBe("Put Developer on you")
			t.expect(stored(w, w.Dev).EquippedTitle).toBe("Developer")
		end)
	end)

	t.describe("bots", function()
		t.it("set only the bot's record for this round: no profile, no store write, no store note", function()
			local w = world("Mock")
			local result = def.Run(newCtx(w, { IsStudio = true }), "GoldVolt", { botTarget() })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Bot Ana wears Gold Volt for this round")
			t.expect(w.Bot:GetAttribute(RECORD.TitleId)).toBe("GoldVolt")
			t.expect(#w.Saves).toBe(0)
			local off = def.Run(newCtx(w), "none", { botTarget() })
			t.expect(off.Ok).toBe(true)
			t.expect(off.Text).toBe("Took the title off Bot Ana")
			t.expect(w.Bot:GetAttribute(RECORD.TitleId)).toBeNil()
			local gone = def.Run(newCtx(w), "GoldVolt", { { Kind = "Bot", CombatantId = 99, Name = "Bot Gone" } })
			t.expect(gone.Ok).toBe(false)
			t.expect(gone.Text).toBe("Couldn't give Bot Gone Gold Volt: isn't in the round")
			w.Records:Destroy()
		end)
	end)

	t.describe("pipeline", function()
		local okAdmin, AdminService = pcall(require, AdminFolder :: any)
		if not okAdmin or type(AdminService) ~= "table" or type((AdminService :: any).new) ~= "function" then
			t.skip("runs through an isolated AdminService.new runtime (needs AdminService.new)", noop)
			return
		end

		local function runtime(w: World): any
			local players = { w.Caller, w.Alice, w.Bob, w.Dev }
			return (AdminService :: any).new({
				Admins = { w.Caller.UserId, DEV_ID },
				Commands = { command() },
				Services = {
					TitleService = w.Title,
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
						return 1791500000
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
							Bots = { { Id = BOT_ID, Name = "Bot Ana", TeamId = 1 } },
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

		t.it("runs from the wire args: me by default, a player, a bot; Developer and non-admins refused", function()
			local w = world()
			local admin = runtime(w)
			t.expect(admin:Dispatch(w.Caller, "title", { "FrostGlint" }).Ok).toBe(true) -- players defaults to me
			t.expect(stored(w, w.Caller).EquippedTitle).toBe("FrostGlint")
			t.expect(admin:Dispatch(w.Caller, "title", { "GoldVolt", "u:3001" }).Ok).toBe(true)
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("GoldVolt")
			t.expect(admin:Dispatch(w.Caller, "title", { "ShadowAura", "b:7" }).Ok).toBe(true)
			t.expect(w.Bot:GetAttribute(RECORD.TitleId)).toBe("ShadowAura")
			local refused = admin:Dispatch(w.Caller, "title", { "Developer", "u:3001" })
			t.expect(refused.Ok).toBe(false)
			t.expect(refused.Text).toContain("developers only")
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("GoldVolt")
			t.expect(admin:Dispatch(w.Dev, "title", { "Developer" }).Ok).toBe(true)
			t.expect(admin:Dispatch(w.Caller, "title", { "Sparkly", "u:3001" }).Ok).toBe(false) -- not a choice
			t.expect(admin:Dispatch(w.Alice, "title", { "none" }).Ok).toBe(false) -- not an admin
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("GoldVolt")
			t.expect(admin:Dispatch(w.Caller, "givetitle", { "none", "u:3001" }).Ok).toBe(false) -- aliases are the panel's
			t.expect(admin:Dispatch(w.Caller, "title", { "none", "u:3001" }).Ok).toBe(true)
			t.expect(stored(w, w.Alice).EquippedTitle).toBe("")
			w.Records:Destroy()
		end)
	end)
end
