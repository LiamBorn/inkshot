--!strict
-- SocialKit (Chat 21): Validate, the Net schemas of the five social client messages, NetPort over an
-- isolated real Net endpoint (validator -> handler, schema and rate-limit rejects, contained handler
-- errors, sends) and Deployment.

local ServerScriptService = game:GetService("ServerScriptService")

local SocialKit = ServerScriptService.Server.Services.PartyService.SocialKit
local Deployment = require(SocialKit.Deployment)
local NetPort = require(SocialKit.NetPort)
local SocialSchemas = require(SocialKit.SocialSchemas)
local Validate = require(SocialKit.Validate)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

-- A Log.Logger stand-in that records lines instead of printing them.
local function recordingLogger(lines: { string }): any
	local logger = { Tag = "Spec" }
	local function record(level: string)
		return function(_self: any, format: string, ...: any)
			local ok, text = pcall(string.format, format, ...)
			table.insert(lines, level .. ": " .. (if ok then text else format))
		end
	end
	logger.Debug = record("Debug")
	logger.Info = record("Info")
	logger.Warn = record("Warn")
	logger.Error = record("Error")
	logger.IsEnabled = function(): boolean
		return true
	end
	return logger
end

local function passes(validator: (any) -> (boolean, string?), payload: any): boolean
	local ok = validator(payload)
	return ok
end

local FULL_SETTINGS = {
	ModeId = "TurfWar",
	MapId = "SpecArena",
	Duration = 180,
	ScoreLimit = 0,
	BotFill = true,
	BotDifficulty = "Fresh",
	FriendlyFire = false,
	TimeOfDay = "Dusk",
	WeaponRestrictions = { "InkAK" },
	SpecialsEnabled = true,
	Ranked = false,
}

local function withSettings(changes: { [string]: any }): { [string]: any }
	local settings = table.clone(FULL_SETTINGS) :: { [string]: any }
	for key, value in changes do
		settings[key] = value
	end
	return settings
end

return function(t: TestKit.Context)
	t.describe("Validate", function()
		t.it("accepts only real user ids", function()
			for _, good in { 1, 123456789, -1, -7 } do
				t.expect(Validate.isUserId(good)).toBe(true)
			end
			for _, bad in { 0, 0 / 0, math.huge, -math.huge, 1.5, "1", 2 ^ 60, nil, true } :: { any } do
				t.expect(Validate.isUserId(bad)).toBe(false)
			end
		end)

		t.it("checks identifiers, enums, key counts and arrays", function()
			t.expect(Validate.isId("QuickTurfWar", 64)).toBe(true)
			t.expect(Validate.isId("a-b_c9", 64)).toBe(true)
			t.expect(Validate.isId("", 64)).toBe(false)
			t.expect(Validate.isId("has space", 64)).toBe(false)
			t.expect(Validate.isId(string.rep("a", 65), 64)).toBe(false)
			t.expect(Validate.isOneOf("Day", { "Day", "Dusk" })).toBe(true)
			t.expect(Validate.isOneOf("Night", { "Day", "Dusk" })).toBe(false)
			t.expect(Validate.countKeys({ a = 1, b = 2 }, 5)).toBe(2)
			t.expect(Validate.countKeys({ a = 1, b = 2, c = 3 }, 2)).toBeNil()
			t.expect(Validate.isArrayOf({ 1, 2 }, 5, Validate.isUserId)).toBe(true)
			t.expect(Validate.isArrayOf({ 1, 0 }, 5, Validate.isUserId)).toBe(false)
			t.expect(Validate.isArrayOf({ [1] = 1, [3] = 3 }, 5, Validate.isUserId)).toBe(false)
			t.expect(Validate.isArrayOf({ 1, 2, 3 }, 2, Validate.isUserId)).toBe(false)
		end)
	end)

	t.describe("schemas", function()
		t.it("RequestPartyAction", function()
			local schema = SocialSchemas.PartyAction
			for _, good in {
				{ Action = "Create" },
				{ Action = "Invite", TargetUserId = 5 },
				{ Action = "Kick", TargetUserId = -2 },
				{ Action = "Accept", PartyId = "abc-123" },
				{ Action = "Decline" },
			} :: { any } do
				t.expect(passes(schema, good)).toBe(true)
			end
			for _, bad in {
				"Create",
				{},
				{ Action = "Explode" },
				{ Action = "Invite", TargetUserId = 1.5 },
				{ Action = "Invite", TargetUserId = 0 / 0 },
				{ Action = "Invite", TargetUserId = "5" },
				{ Action = "Accept", PartyId = string.rep("x", 65) },
				{ Action = "Accept", PartyId = "" },
				{ Action = "Create", Extra = true },
			} :: { any } do
				t.expect(passes(schema, bad)).toBe(false)
			end
		end)

		t.it("RequestSetReady, RequestJoinQueue and RequestLeaveQueue", function()
			t.expect(passes(SocialSchemas.SetReady, { Ready = true })).toBe(true)
			t.expect(passes(SocialSchemas.SetReady, { Ready = "yes" })).toBe(false)
			t.expect(passes(SocialSchemas.SetReady, {})).toBe(false)
			t.expect(passes(SocialSchemas.JoinQueue, { QueueId = "QuickTurfWar" })).toBe(true)
			t.expect(passes(SocialSchemas.JoinQueue, { QueueId = "" })).toBe(false)
			t.expect(passes(SocialSchemas.JoinQueue, { QueueId = 5 })).toBe(false)
			t.expect(passes(SocialSchemas.JoinQueue, { QueueId = "Q", Extra = 1 })).toBe(false)
			t.expect(passes(SocialSchemas.LeaveQueue, {})).toBe(true)
			t.expect(passes(SocialSchemas.LeaveQueue, { ClientVersion = "1.0" })).toBe(true)
			t.expect(passes(SocialSchemas.LeaveQueue, { Queue = "x" })).toBe(false)
		end)

		t.it("RequestCustomLobbyAction with full MatchSettings", function()
			local schema = SocialSchemas.CustomLobbyAction
			for _, good in {
				{ Action = "Create", Settings = FULL_SETTINGS },
				{ Action = "Create" },
				{ Action = "UpdateSettings", Settings = { ModeId = "Duel", MapId = "DuelBox" } },
				{ Action = "AssignTeam", TeamId = 2 },
				{ Action = "AssignTeam", TargetUserId = 7, TeamId = 0 },
				{ Action = "Start" },
				{ Action = "Join", Code = "bcefg" },
				{ Action = "Kick", TargetUserId = 3 },
			} :: { any } do
				t.expect(passes(schema, good)).toBe(true)
			end
			local weapons: { string } = {}
			for _ = 1, 17 do
				table.insert(weapons, "InkAK")
			end
			for _, bad in {
				{ Action = "Launch" },
				{ Action = "AssignTeam", TeamId = 9 },
				{ Action = "AssignTeam", TeamId = 1.5 },
				{ Action = "Join", Code = string.rep("B", 40) },
				{ Action = "Create", Settings = { ModeId = "TurfWar" } },
				{ Action = "Create", Settings = withSettings({ TeamAssignments = { [1] = 2 } }) },
				{ Action = "Create", Settings = withSettings({ BotDifficulty = "Impossible" }) },
				{ Action = "Create", Settings = withSettings({ TimeOfDay = "Night" }) },
				{ Action = "Create", Settings = withSettings({ WeaponRestrictions = weapons }) },
				{ Action = "Create", Settings = withSettings({ Duration = 0 / 0 }) },
				{ Action = "Create", Settings = withSettings({ Sneaky = true }) },
			} :: { any } do
				t.expect(passes(schema, bad)).toBe(false)
			end
		end)
	end)

	t.describe("NetPort over a real (isolated) Net endpoint", function()
		t.it("registers the validator and the handler, and schema rejects never reach the handler", function()
			local harness = SocialFakes.netServer()
			local players = SocialFakes.players()
			local port = NetPort.fromServer(harness.Server, SocialFakes.silentLog())
			local received: { any } = {}
			local connection = port:On("RequestJoinQueue", function(_player: Player, payload: any)
				table.insert(received, payload)
			end, SocialSchemas.JoinQueue)
			local player = players.Add(1)
			harness.Server._Dispatch(player, "RequestJoinQueue", { QueueId = "QuickTurfWar" })
			harness.Server._Dispatch(player, "RequestJoinQueue", { QueueId = 5 })
			t.expect(#received).toBe(1)
			t.expect(received[1].QueueId).toBe("QuickTurfWar")
			t.expect(#harness.Violations).toBe(1)
			t.expect(harness.Violations[1].Reason).toBe("Schema")
			t.expect(harness.Violations[1].Name).toBe("RequestJoinQueue")
			t.expect(connection.Connected).toBe(true)
			connection:Disconnect()
			t.expect(connection.Connected).toBe(false)
			harness.Destroy()
		end)

		t.it("is behind Net's per-player rate limit from Remotes", function()
			local harness = SocialFakes.netServer()
			local players = SocialFakes.players()
			local port = NetPort.fromServer(harness.Server, SocialFakes.silentLog())
			local count = 0
			port:On("RequestJoinQueue", function()
				count += 1
			end, SocialSchemas.JoinQueue)
			local player = players.Add(1)
			for _ = 1, 4 do -- Remotes: burst 3, 1/s
				harness.Server._Dispatch(player, "RequestJoinQueue", { QueueId = "QuickTurfWar" })
			end
			t.expect(count).toBe(3)
			t.expect(harness.Violations[1].Reason).toBe("RateLimit")
			harness.Advance(1)
			harness.Server._Dispatch(player, "RequestJoinQueue", { QueueId = "QuickTurfWar" })
			t.expect(count).toBe(4)
			harness.Destroy()
		end)

		t.it("contains handler errors and send failures", function()
			local harness = SocialFakes.netServer()
			local players = SocialFakes.players()
			local lines: { string } = {}
			local port = NetPort.fromServer(harness.Server, recordingLogger(lines))
			port:On("RequestLeaveQueue", function()
				error("kaboom")
			end, SocialSchemas.LeaveQueue)
			harness.Server._Dispatch(players.Add(1), "RequestLeaveQueue", {})
			t.expect(#lines).toBe(1)
			t.expect(lines[1]).toContain("kaboom")
			port:Fire("NotAMessage", players.Add(2), {})
			t.expect(#lines).toBe(2)
			t.expect(lines[2]).toContain("Warn")
			harness.Destroy()
		end)

		t.it("sends updates through Net", function()
			local harness = SocialFakes.netServer()
			local players = SocialFakes.players()
			local port = NetPort.fromServer(harness.Server, SocialFakes.silentLog())
			local a, b = players.Add(1), players.Add(2)
			port:Fire("QueueStatus", a, { State = "Idle" })
			port:FireList("MatchFound", { a, b }, { MatchId = "M", ModeId = "TurfWar", MapId = "SpecArena", Teleporting = false })
			port:FireList("PartyUpdated", {}, { Members = {} })
			t.expect(#harness.Sent).toBe(3)
			t.expect(harness.Sent[1].Name).toBe("QueueStatus")
			t.expect(harness.Sent[1].Player).toBe(a)
			t.expect(harness.Sent[3].Name).toBe("MatchFound")
			t.expect(harness.Sent[3].Player).toBe(b)
			t.expect(type(NetPort.live(SocialFakes.silentLog()).On)).toBe("function")
			harness.Destroy()
		end)
	end)

	t.describe("Deployment", function()
		-- (matchmaking 2026-10-20) phase 2 on reserved servers of THIS place; Studio is a lobby (Social/ServerRole)
		t.it("describes the phase 2 deployment: same place, a lobby here", function()
			t.expect(Deployment.IsLobbyAndMatch()).toBe(true)
			t.expect(Deployment.IsMatchServer()).toBe(false)
			t.expect(Deployment.Role()).toBe("Lobby")
			local here = if game.PlaceId ~= 0 then game.PlaceId else 1
			t.expect(Deployment.GetMatchPlaceId()).toBe(here)
			t.expect(Deployment.GetLobbyPlaceId()).toBe(here)
			local jobId = Deployment.GetJobId()
			t.expect(#jobId).toBeGreaterThan(0)
			t.expect(Deployment.GetJobId()).toBe(jobId)
			t.expect(Deployment.GetMemoryStore()).never.toBeNil()
		end)
	end)
end
