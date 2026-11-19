--!strict
-- Audit/Server (2026-11-12) match-flow Mediums:
--   server_match#12 a splat on someone outside the roster counts for nothing (kills, assists, streaks, the mode);
--   server_match#8  one player opens at most one room per 5 s when room codes are claimed in MemoryStore;
--   server_match#9  no kick while a room's match is starting; the launch teleports only players still in the game;
--   server_match#21 a non-finite sampled position is a teleport (reported, pulled back, never recorded);
--   server_match#26 the rotation fallback is a real mode (Turf War), not the Studio test mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Matchmaking = Services.MatchmakingService
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local Catalog = require(Matchmaking.Catalog)
local CodeRegistry = require(Matchmaking.CodeRegistry)
local CustomLobbyCore = require(Matchmaking.CustomLobbyCore)
local Launcher = require(Matchmaking.Launcher)
local TeleportAdapter = require(Matchmaking.TeleportAdapter)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function catalog(): Catalog.Catalog
⇥return Catalog.static({
⇥⇥Modes = { TurfWar = { TeamCount = 2, MaxPerTeam = 4, MaxPlayers = 8 } },
⇥⇥Maps = { TurfWar = { "SpecArena" } },
⇥⇥Weapons = {},
⇥})
end

local function lobbyCore(clock: SocialFakes.Clock, codes: CodeRegistry.CodeRegistry, launch: any?): any
⇥return CustomLobbyCore.new({
⇥⇥Now = clock.Now,
⇥⇥Rng = Random.new(11),
⇥⇥Catalog = catalog(),
⇥⇥Codes = codes,
⇥⇥Publish = function() end,
⇥⇥Launch = launch or function(): (boolean, string?, boolean?)
⇥⇥⇥return false, "unused", nil
⇥⇥end,
⇥⇥Log = SocialFakes.silentLog(),
⇥})
end

local function ground(time: number): MovementValidator.Sample
⇥return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

return function(t: TestKit.Context)
⇥t.describe("kill credit (server_match#12)", function()
⇥⇥t.it("a splat on someone outside the roster counts for nothing; a roster victim counts as before", function()
⇥⇥⇥local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot") } })
⇥⇥⇥h:Run(0.1)
⇥⇥⇥h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
⇥⇥⇥h:Run(1.05)
⇥⇥⇥h:Run(4.25)
⇥⇥⇥t.expect(h:Phase()).toBe("Playing")
⇥⇥⇥local function splat(victimId: number, killerId: number, assists: { number })
⇥⇥⇥⇥h.Fake.Signals.Eliminated:Fire({
⇥⇥⇥⇥⇥VictimId = victimId,
⇥⇥⇥⇥⇥KillerId = killerId,
⇥⇥⇥⇥⇥AssistIds = assists,
⇥⇥⇥⇥⇥SourceKind = "Weapon",
⇥⇥⇥⇥⇥WeaponId = "InkAK",
⇥⇥⇥⇥⇥Position = Vector3.zero,
⇥⇥⇥⇥⇥ServerTime = h.Fake.Time,
⇥⇥⇥⇥})
⇥⇥⇥⇥h:Run(0.1)
⇥⇥⇥end
⇥⇥⇥splat(99, 1, { 2 }) -- 99: a combatant outside the match (a stray bot)
⇥⇥⇥t.expect(h.Machine:GetStat(1, "Kills")).toBe(0)
⇥⇥⇥t.expect(h.Machine:GetStat(2, "Assists")).toBe(0)
⇥⇥⇥splat(2, 1, {})
⇥⇥⇥t.expect(h.Machine:GetStat(1, "Kills")).toBe(1)
⇥⇥end)
⇥end)

⇥t.describe("custom rooms (server_match#8 #9)", function()
⇥⇥t.it("one player opens at most one room per 5 s when codes are claimed in MemoryStore; a local registry has no wait", function()
⇥⇥⇥local clock = SocialFakes.clock()
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥local host = players.Add(1)
⇥⇥⇥local core = lobbyCore(
⇥⇥⇥⇥clock,
⇥⇥⇥⇥CodeRegistry.newMemoryStore({
⇥⇥⇥⇥⇥Store = MockMemoryStore.new(clock.Now),
⇥⇥⇥⇥⇥JobId = "A",
⇥⇥⇥⇥⇥PlaceId = 1,
⇥⇥⇥⇥⇥Ttl = 100,
⇥⇥⇥⇥⇥Log = SocialFakes.silentLog(),
⇥⇥⇥⇥})
⇥⇥⇥)
⇥⇥⇥t.expect(core:Create(host)).never.toBeNil()
⇥⇥⇥t.expect((core:Close(host))).toBe(true)
⇥⇥⇥local code, reason = core:Create(host)
⇥⇥⇥t.expect(code).toBeNil()
⇥⇥⇥t.expect(reason).toBe("CreateCooldown")
⇥⇥⇥clock.Advance(5)
⇥⇥⇥t.expect(core:Create(host)).never.toBeNil()
⇥⇥⇥local localCore = lobbyCore(clock, CodeRegistry.newLocal())
⇥⇥⇥local guest = players.Add(2)
⇥⇥⇥t.expect(localCore:Create(guest)).never.toBeNil()
⇥⇥⇥t.expect((localCore:Close(guest))).toBe(true)
⇥⇥⇥t.expect(localCore:Create(guest)).never.toBeNil()
⇥⇥end)

⇥⇥t.it("refuses a kick while the room's match is starting", function()
⇥⇥⇥local clock = SocialFakes.clock()
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥local host, guest = players.Add(1), players.Add(2)
⇥⇥⇥local kick: { any } = {}
⇥⇥⇥local core: any = nil
⇥⇥⇥core = lobbyCore(clock, CodeRegistry.newLocal(), function(_lobby: any, _settings: any, _players: { Player }): (boolean, string?, boolean?)
⇥⇥⇥⇥kick = { core:Kick(host, 2) } -- the host tries to kick while the launch runs
⇥⇥⇥⇥return true, "M-START", false
⇥⇥⇥end)
⇥⇥⇥local code = core:Create(host, { ModeId = "TurfWar", MapId = "SpecArena" }) :: string
⇥⇥⇥t.expect((core:Join(guest, code))).toBe(true)
⇥⇥⇥core:HandleAction(guest, { Action = "AssignTeam", TeamId = 2 })
⇥⇥⇥core:SetReady(guest, true)
⇥⇥⇥t.expect((core:Start(host))).toBe(true)
⇥⇥⇥t.expect(kick[1]).toBe(false)
⇥⇥⇥t.expect(kick[2]).toBe("MatchInProgress")
⇥⇥⇥t.expect(#(core:GetLobby(code) :: any).Members).toBe(2)
⇥⇥end)

⇥⇥t.it("teleports only the room's players still in the game", function()
⇥⇥⇥local clock = SocialFakes.clock(1000)
⇥⇥⇥local adapter = TeleportAdapter.mock()
⇥⇥⇥local launcher = Launcher.reservedServer({
⇥⇥⇥⇥Teleport = adapter,
⇥⇥⇥⇥Store = MockMemoryStore.new(clock.Now),
⇥⇥⇥⇥MatchPlaceId = 777,
⇥⇥⇥⇥RecordTtl = 600,
⇥⇥⇥⇥Now = clock.Now,
⇥⇥⇥⇥Log = SocialFakes.silentLog(),
⇥⇥⇥})
⇥⇥⇥local players = SocialFakes.players()
⇥⇥⇥local here = players.Add(1)
⇥⇥⇥local gone = Instance.new("Folder") -- stands in for a Player who left while the launch yielded (Parent nil)
⇥⇥⇥local ok = launcher:Launch({
⇥⇥⇥⇥Kind = "Custom",
⇥⇥⇥⇥MatchId = "M-CUSTOM",
⇥⇥⇥⇥Settings = {
⇥⇥⇥⇥⇥ModeId = "TurfWar",
⇥⇥⇥⇥⇥MapId = "TidewaterPlaza",
⇥⇥⇥⇥⇥BotFill = false,
⇥⇥⇥⇥⇥BotDifficulty = "Fresh",
⇥⇥⇥⇥⇥TimeOfDay = "Day",
⇥⇥⇥⇥⇥Ranked = false,
⇥⇥⇥⇥⇥TeamAssignments = { [1] = 1 },
⇥⇥⇥⇥⇥TeamSize = 4,
⇥⇥⇥⇥},
⇥⇥⇥⇥UserIds = { 1, 2 },
⇥⇥⇥⇥Players = { here, gone :: any },
⇥⇥⇥})
⇥⇥⇥gone:Destroy()
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(adapter.Teleports[#adapter.Teleports].UserIds).toEqual({ 1 })
⇥⇥end)
⇥end)

⇥t.describe("movement (server_match#21)", function()
⇥⇥t.it("a non-finite position is a teleport: reported, pulled back to the last recorded position", function()
⇥⇥⇥local reports: { string } = {}
⇥⇥⇥local validator = MovementValidator.new(function(_id: number, category: string, _severity: any, _detail: string)
⇥⇥⇥⇥table.insert(reports, category)
⇥⇥⇥end)
⇥⇥⇥local kid = CharacterState.Id.KidGround
⇥⇥⇥local time, position = 0, Vector3.zero
⇥⇥⇥for _ = 1, 30 do
⇥⇥⇥⇥time += 1 / 30
⇥⇥⇥⇥position += Vector3.new(10 / 30, 0, 0)
⇥⇥⇥⇥validator:Observe(7, time, position, ground(time), kid)
⇥⇥⇥end
⇥⇥⇥t.expect(#reports).toBe(0)
⇥⇥⇥local _, back = validator:Observe(7, time + 1 / 30, Vector3.new(0 / 0, 5, 0), ground(time + 1 / 30), kid)
⇥⇥⇥t.expect(back == position).toBe(true)
⇥⇥⇥local _, again = validator:Observe(7, time + 2 / 30, Vector3.new(math.huge, 0, 0), ground(time + 2 / 30), kid)
⇥⇥⇥t.expect(again == position).toBe(true)
⇥⇥⇥t.expect(reports).toEqual({ "Movement.Teleport", "Movement.Teleport" })
⇥⇥end)
⇥end)

⇥t.describe("the rotation fallback (server_match#26)", function()
⇥⇥t.it("is Turf War, a real mode (the Dummy test mode is Studio only)", function()
⇥⇥⇥t.expect((MatchConfig.AutoRotationFallback :: any).ModeId).toBe("TurfWar")
⇥⇥⇥t.expect(ServerScriptService.Server.Modes:FindFirstChild("TurfWarMode")).never.toBeNil()
⇥⇥end)
⇥end)
end
