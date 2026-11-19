--!strict
-- Audit/Server (2026-11-13) Lows L3: server_meta #43 (per-player watches dropped on leave: QuestService,
-- AdminDashboardService), #49 (broadcast text filtered in the public context; the admin audit and `logs` never keep free
-- text as typed), #15 (ProfileReleasing at shutdown; QuestService counts the running match's leavers at its own Stop), #50
-- (the admin shutdown asks for everyone's save before the kicks) and #44 (walkers kept off collision groups registered
-- after the lobby plate's Init). Edit mode only: fake effects, DataService and clock. What needs a running server is pinned
-- on the Source, readable only from a plugin / command-bar context (those checks are skipped elsewhere).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Admin = Services.AdminService
local AdminService = require(Admin) :: any
local shutdown = require(Admin.Commands.shutdown) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ADMIN, GUEST = 1001, 2001
local QUIET = { Debug = function() end, Info = function() end, Warn = function() end, Error = function() end }

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

-- A service script's Source, or nil where it can't be read (a running game).
local function sourceOf(name: string): string?
	local ok, source = pcall(function(): any
		return (Services:FindFirstChild(name) :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- The text from `from` up to the next `to` (plain finds), or "" without `from`.
local function between(source: string, from: string, to: string): string
	local start = string.find(source, from, 1, true)
	if start == nil then
		return ""
	end
	local finish = string.find(source, to, start + #from, true)
	return string.sub(source, start, if finish ~= nil then finish - 1 else #source)
end

-- Where `needle` starts in `text` (plain), or -1.
local function at(text: string, needle: string): number
	return string.find(text, needle, 1, true) or -1
end

local function fakePlayer(userId: number, name: string): any
	local attributes: { [string]: any } = { Deployed = true }
	return {
		Name = name,
		DisplayName = name,
		UserId = userId,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
	}
end

local function answers(text: string): (ctx: any) -> any
	return function(ctx: any): any
		return ctx.Ok(text)
	end
end

-- An isolated runtime with one admin: the real announce and logs, "note" (a Number, then an optional Span Text reason,
-- like kick's) and "pick" (an arg with When before its Span Text). Every effect is a fake; `seen` records the filter
-- calls, the banners and the warnings.
local function runtime(): (any, any, any)
	local admin = fakePlayer(ADMIN, "Boss")
	local seen = { Filtered = {} :: { any }, Fired = {} :: { any }, Warnings = {} :: { string } }
	local rt = AdminService.new({
		Admins = { ADMIN },
		Commands = {
			Admin.Commands.announce,
			Admin.Commands.logs,
			{
				Name = "note",
				Group = "Tools",
				Description = "test command note",
				Args = {
					{ Name = "count", Type = "Number" },
					{ Name = "reason", Type = "Text", Optional = true, Options = { Span = true } },
				},
				Run = answers("noted"),
			},
			{
				Name = "pick",
				Group = "Tools",
				Description = "test command pick",
				Args = {
					{ Name = "mode", Type = "Choice", Options = { Choices = { "one", "all" } } },
					{ Name = "count", Type = "Number", When = { Arg = "mode", Is = { "one" } } },
					{ Name = "text", Type = "Text", Options = { Span = true } },
				},
				Run = answers("picked"),
			},
		},
		ArgTypes = sharedModule("ArgTypes"),
		ArgWalk = sharedModule("ArgWalk"),
		Services = {
			CharacterService = {
				GetCombatantByPlayer = function(): any
					return nil
				end,
			},
			MatchService = {
				GetMatchSettings = function(_self: any): any
					return { Ranked = false }
				end,
			},
		},
		Actions = false,
		Logger = QUIET,
		Warn = function(message: string)
			table.insert(seen.Warnings, message)
		end,
		Effects = {
			IsStudio = function(): boolean
				return true
			end,
			Now = function(): number
				return 5000
			end,
			Fire = function(_target: any, _payload: any) end,
			FireAll = function(payload: any)
				table.insert(seen.Fired, payload)
			end,
			FilterBroadcast = function(text: string, fromUserId: number): (boolean, string)
				table.insert(seen.Filtered, { Text = text, From = fromUserId })
				return true, string.rep("#", #text)
			end,
			GetEnv = function(caller: any): { [string]: any }
				return { Caller = caller, Players = { admin }, Teams = {}, Bots = {} }
			end,
		},
	})
	return rt, admin, seen
end

-- The shutdown clock (CONTRACT: ShutdownClock): Delay is recorded, never the real players.
local function shutdownClock(scheduled: { any }): any
	return {
		Delay = function(seconds: number, fn: () -> ())
			table.insert(scheduled, { Seconds = seconds, Fn = fn })
		end,
		OnJoin = function(_fn: any) end,
		Players = function(): { any }
			return {} -- never the real players (Team Create lists collaborators in Edit mode)
		end,
	}
end

-- The shutdown command's ctx over fakes, two players in the server: `order` records the banner, the save requests and
-- the kicks, in order.
local function shutdownCtx(services: any, order: { string }): any
	local function format(fmt: string, ...: any): string
		return if select("#", ...) == 0 then fmt else string.format(fmt, ...)
	end
	return {
		Caller = fakePlayer(ADMIN, "Boss"),
		IsStudio = false,
		DryRun = false,
		Env = { Players = { fakePlayer(11, "Ana"), fakePlayer(12, "Bo") } },
		Services = services,
		Effects = {
			FilterBroadcast = function(text: string, _fromUserId: number): (boolean, string)
				return true, text
			end,
			FireAll = function(_payload: any)
				table.insert(order, "warn")
			end,
			Kick = function(player: any, _message: string)
				table.insert(order, "kick " .. tostring(player.UserId))
			end,
		},
		Log = function(_fmt: string, ...: any) end,
		Ok = function(fmt: string, ...: any): any
			return { Ok = true, Text = format(fmt, ...) }
		end,
		Fail = function(fmt: string, ...: any): any
			return { Ok = false, Text = format(fmt, ...) }
		end,
	}
end

return function(t: TestKit.Context)
	t.describe("the admin audit keeps no free text as typed (server_meta#49)", function()
		if sharedModule("ArgTypes") == nil or sharedModule("ArgWalk") == nil then
			t.skip("needs Shared.Admin.ArgTypes and ArgWalk", function() end)
			return
		end

		t.it("an announcement is filtered and sent filtered; the audit and logs show it only as [message]", function()
			local rt, admin, seen = runtime()
			t.expect(seen.Warnings).toEqual({})
			t.expect(rt:Dispatch(admin, "announce", { "you are all ", "noobs" }).Ok).toBe(true)
			t.expect(#seen.Filtered).toBe(1)
			t.expect(seen.Filtered[1].Text).toBe("you are all noobs")
			t.expect(seen.Filtered[1].From).toBe(ADMIN)
			t.expect(seen.Fired[1].Text).never.toContain("noobs")
			local entry = rt:GetAudit():List(1)[1]
			t.expect(entry.Command).toBe("announce")
			t.expect(entry.Args).toEqual({ "[message]" })
			local logs = rt:Dispatch(admin, "logs", {})
			t.expect(logs.Ok).toBe(true)
			local lines = logs.Lines :: { string }
			t.expect(lines[1]).toBe("0s ago Boss: announce [message], ok")
			for _, line in lines do
				t.expect(line).never.toContain("noobs")
			end
		end)

		t.it("a reason after other args becomes [reason]; the other args, a missing reason and a refused one's flag stay", function()
			local rt, admin = runtime()
			local guest = fakePlayer(GUEST, "Guest")
			t.expect(rt:Dispatch(admin, "note", { 3, "rude ", "words" }).Ok).toBe(true)
			t.expect(rt:Dispatch(admin, "note", { 4 }).Ok).toBe(true)
			t.expect(rt:Dispatch(guest, "note", { 5, "rude words", true }).Ok).toBe(false) -- not an admin: refused, still audited
			local list = rt:GetAudit():List(3) -- newest first
			t.expect(list[1].Refused).toBe(true)
			t.expect(list[1].Args).toEqual({ "5", "[reason]", "true" })
			t.expect(list[2].Args).toEqual({ "4" })
			t.expect(list[3].Args).toEqual({ "3", "[reason]" })
		end)

		t.it("starts at the first slot the text can fill when an earlier arg may be inactive", function()
			local rt, admin = runtime()
			t.expect(rt:Dispatch(admin, "pick", { "all", "secret" }).Ok).toBe(true)
			t.expect(rt:Dispatch(admin, "pick", { "one", 2, "secret" }).Ok).toBe(true)
			local list = rt:GetAudit():List(2) -- newest first
			t.expect(list[1].Args).toEqual({ "one", "2", "[text]" })
			t.expect(list[2].Args).toEqual({ "all", "[text]" })
		end)
	end)

	t.describe("broadcast text is filtered as public chat (server_meta#49)", function()
		t.it("this Studio knows the context, and FilterBroadcast passes it", function()
			t.expect((Enum :: any).TextFilterContext.PublicChat.Name).toBe("PublicChat")
			local source = sourceOf("AdminService")
			if source == nil then
				return -- Source is readable only from a plugin / command-bar context
			end
			local call = "TextService:FilterStringAsync(text, fromUserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()"
			t.expect(at(source, call)).toBeGreaterThan(0)
		end)
	end)

	t.describe("the admin shutdown asks for saves before the kicks (server_meta#50)", function()
		t.it("asks DataService:RequestSave for everyone right after the warning; the kicks keep the 10 s countdown", function()
			local order: { string } = {}
			local scheduled: { any } = {}
			local services = {
				ShutdownClock = shutdownClock(scheduled),
				DataService = {
					RequestSave = function(_self: any, player: any)
						table.insert(order, "save " .. tostring(player.UserId))
					end,
				},
			}
			local result = shutdown.Run(shutdownCtx(services, order), "Update time")
			t.expect(result).toEqual({ Ok = true, Text = "Closing the server in 10 s: everyone was warned" })
			t.expect(order).toEqual({ "warn", "save 11", "save 12" })
			t.expect(#scheduled).toBe(1)
			t.expect(scheduled[1].Seconds).toBe(10)
			scheduled[1].Fn()
			t.expect(order).toEqual({ "warn", "save 11", "save 12", "kick 11", "kick 12" })
		end)

		t.it("still warns and closes when there is no DataService to ask", function()
			local order: { string } = {}
			local scheduled: { any } = {}
			local services = setmetatable({ ShutdownClock = shutdownClock(scheduled) }, {
				__index = function(_, name: any): any
					error("not faked: " .. tostring(name))
				end,
			})
			t.expect(shutdown.Run(shutdownCtx(services, order), nil).Ok).toBe(true)
			t.expect(order).toEqual({ "warn" })
			t.expect(#scheduled).toBe(1)
			scheduled[1].Fn()
			t.expect(order).toEqual({ "warn", "kick 11", "kick 12" })
		end)
	end)

	t.describe("pinned on the Source (server_meta #43, #15, #44)", function()
		local quest = sourceOf("QuestService")
		local dashboard = sourceOf("AdminDashboardService")
		local data = sourceOf("DataService")
		local plate = sourceOf("LobbyPlateService")
		if quest == nil or dashboard == nil or data == nil or plate == nil then
			t.skip("reads Source: needs a plugin / command-bar context", function() end)
			return
		end
		local questSource = quest :: string
		local dashboardSource = dashboard :: string
		local dataSource = data :: string
		local plateSource = plate :: string

		t.it("#43 QuestService keeps one Deployed watch per player and disconnects it on leave and at Stop", function()
			t.expect(at(questSource, "table.insert(connections, player:GetAttributeChangedSignal")).toBe(-1)
			local watch = "deployedWatch[player] = player:GetAttributeChangedSignal(PLAYER_ATTRIBUTES.Deployed):Connect(update)"
			t.expect(at(questSource, watch)).toBeGreaterThan(0)
			local leave = between(questSource, "PlayerUtil.onPlayerRemoving(function(player: Player)", "function QuestService:Start()")
			t.expect(at(leave, "deployedWatch[player] = nil")).toBeGreaterThan(0)
			t.expect(at(leave, "watch:Disconnect()")).toBeGreaterThan(0)
			local stop = between(questSource, "function QuestService:Stop()", "\nend\n")
			t.expect(at(stop, "table.clear(deployedWatch)")).toBeGreaterThan(0)
		end)

		t.it("#43 AdminDashboardService keeps one IsAdmin watch per player and disconnects it on leave and at Stop", function()
			t.expect(at(dashboardSource, "table.insert(connections, player:GetAttributeChangedSignal")).toBe(-1)
			t.expect(at(dashboardSource, 'watched[player] = player:GetAttributeChangedSignal("IsAdmin"):Connect(')).toBeGreaterThan(0)
			t.expect(at(dashboardSource, "Players.PlayerRemoving:Connect(unwatch)")).toBeGreaterThan(0)
			local unwatch = between(dashboardSource, "local function unwatch(player: Player)", "\nend\n")
			t.expect(at(unwatch, "connection:Disconnect()")).toBeGreaterThan(0)
			local stop = between(dashboardSource, "function AdminDashboardService:Stop()", "\nend\n")
			t.expect(at(stop, "table.clear(watched)")).toBeGreaterThan(0)
		end)

		t.it("#15 DataService:Stop fires ProfileReleasing before the shutdown saves; the leave after it does not again", function()
			local stop = between(dataSource, "function DataService:Stop()", "\nend\n")
			local fired = at(stop, "DataService.ProfileReleasing:Fire(profile.Player)")
			t.expect(fired).toBeGreaterThan(0)
			t.expect(at(stop, "releasingAtStop[profile.Player] = true")).toBeGreaterThan(0)
			t.expect(at(stop, "current:ShutdownAsync(")).toBeGreaterThan(fired)
			local leave = between(dataSource, "PlayerUtil.onPlayerRemoving(function(player: Player)", "end))")
			local skip = at(leave, "if releasingAtStop[player] then")
			t.expect(skip).toBeGreaterThan(0)
			t.expect(at(leave, "DataService.ProfileReleasing:Fire(player)")).toBeGreaterThan(skip)
		end)

		t.it("#15 QuestService counts the running match's leavers at its own Stop, before it disconnects", function()
			local stop = between(questSource, "function QuestService:Stop()", "\nend\n")
			local count = at(stop, "pcall(onProfileReleasing, player)")
			t.expect(count).toBeGreaterThan(0)
			t.expect(at(stop, "running = false")).toBeGreaterThan(count)
		end)

		t.it("#44 the lobby plate sets the walker collisions again at Start, after the match-server return", function()
			local start = between(plateSource, "function LobbyPlateService:Start()", "\nend\n")
			local matchServer = at(start, "lobby plate off (match server)")
			t.expect(matchServer).toBeGreaterThan(0)
			t.expect(at(start, "registerGroups()")).toBeGreaterThan(matchServer)
		end)
	end)
end
