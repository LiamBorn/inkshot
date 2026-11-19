--!strict
--[[
	QA playtest command runner (Chat 26): server-side steps of the scripted "manual" playtests with
	the Studio player. It does NOTHING unless its own ModuleScript carries a `Command` attribute (set
	from execute_luau on the Server datamodel during a playtest; the play datamodel is discarded when
	the playtest stops):

		local spec = game.ServerStorage.Tests.QA.Playtest["Command.spec"]
		spec:SetAttribute("Command", "Status")          -- + optional "Args" (JSON)
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Playtest" })
		return spec:GetAttribute("Result")              -- JSON

	Commands (the first player's combatant):
	  Status                      state, form flags, HP/ink, position, match phase, movement reports
	  Place {X, Y, Z, Yaw?}        server move of the player's character (movement grace first)
	  PaintHere {Radius?}          the player's own ink under their feet (real PaintService)
	  PaintAt {X,Y,Z,NX?,NY?,NZ?,Radius?}  the player's ink at a point / surface normal (walls)
	  PaintStorm {Count?, Seed?}   seeded random splats of owners 1/2 over the scoreable floors
	  LoadMap {MapId}              loads a map in the lobby (restore with "SpecArena")
	  PaintHash                    server grid hash / layout / session / last sequence (vs the client replica)
	  SetInk {Value}               tank level
	  StartMatch {ModeId, Duration?, Bots?}
	                              a match WITH the Studio player (MatchSettings.NoRewards = true, so
	                              nothing is granted) plus `Bots` fresh bots, short phase durations
	  EndMatch                     ends the running match
	  Bot {Team, X, Y?, Z}         a held bot on a team (e.g. a Super Jump target); removed by Cleanup
	  Team                         the player's TeamId
	  SuperJump {Target?}          the player's Super Jump (to a combatant, else the pad) via SubmitJump
	  Kill                         splats the player (Environment)
	  Equip {WeaponId, SpecialId?} runtime weapon switch (WeaponService:Equip; the saved loadout stays)
	  Charge {Value}               special gauge fraction
	  TestMode {On}                ProgressionService test mode (grants become dry runs)
	  Profile                      the player's persisted Level / Xp / Currency / Matches / Wins
	  Respawns {Count?}            respawns the player Count times (waits for each landing) and returns
	                              the movement reports it caused (Movement.State "NotGrounded" watch)
	  Cleanup                      ends a match, removes the QA bots, restores phase durations
	Owner: Chat 26 (QA).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Handler = (S: { [string]: any }, id: number, player: Player, args: { [string]: any }) -> { [string]: any }

local SHORT_PHASES = { Loading = 0.5, Intro = 1, Ended = 2, Results = 3, Resetting = 0.5 }
local MOVEMENT_CATEGORIES = { "Movement.State", "Movement.Teleport", "Movement.Speed", "Movement.Flight" }

-- Bots made by StartMatch (module state persists in the game VM's require cache between runs).
local qaBots: { number } = {}

local function round(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

local function movementReports(S: { [string]: any }, player: Player): { [string]: number }
	local counts: { [string]: number } = {}
	for _, category in MOVEMENT_CATEGORIES do
		counts[category] = S.SecurityService:GetViolationCount(player, category)
	end
	return counts
end

local function removeBots(S: { [string]: any })
	for _, id in qaBots do
		if S.CharacterService:GetCombatant(id) ~= nil then
			S.CharacterService:UnregisterBot(id)
		end
	end
	table.clear(qaBots)
end

local HANDLERS: { [string]: Handler } = {
	Status = function(S, id, player, _args)
		local position = S.CharacterService:GetPosition(id)
		local state = S.CharacterService:GetState(id)
		return {
			Id = id,
			State = CharacterState.GetName(state),
			HP = round(S.DamageService:GetHealth(id)),
			Ink = round(S.CharacterService:GetInk(id)),
			Position = if position ~= nil then { round(position.X), round(position.Y), round(position.Z) } else nil,
			Phase = S.MatchService:GetPhase(),
			Protected = S.CharacterService:HasModifier(id, CharacterState.Modifier.SpawnProtected),
			Reports = movementReports(S, player),
			Problems = QaKit.recordProblems(id),
		}
	end,

	Place = function(S, id, _player, args)
		S.MovementValidationService:GrantGrace(id, 3)
		local model = S.CharacterService:GetCharacter(id) :: Model
		local feet = Vector3.new(args.X or 0, args.Y or 0, args.Z or 0)
		local root = feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)
		model:PivotTo(CFrame.new(root) * CFrame.Angles(0, math.rad(args.Yaw or 0), 0))
		return { Placed = { feet.X, feet.Y, feet.Z } }
	end,

	PaintHere = function(S, id, _player, args)
		local position = S.CharacterService:GetPosition(id) :: Vector3
		local result = S.PaintService:Paint(
			{ OwnerId = S.TeamService:GetPaintOwnerId(id), CombatantId = nil, Kind = "System" },
			{ Position = position - Vector3.new(0, CharacterRig.GetFeetOffset() - 0.3, 0), Radius = args.Radius or 8, Normal = Vector3.yAxis }
		)
		return { Claimed = result.CellsClaimed }
	end,

	-- The player's own ink at a point with a surface normal (walls: e.g. SpecArena ClimbWall's +Z face
	-- at (-36, 6, -67.9) with normal (0, 0, 1)).
	PaintAt = function(S, id, _player, args)
		local result = S.PaintService:Paint(
			{ OwnerId = S.TeamService:GetPaintOwnerId(id), CombatantId = nil, Kind = "System" },
			{
				Position = Vector3.new(args.X or 0, args.Y or 0, args.Z or 0),
				Radius = args.Radius or 8,
				Normal = Vector3.new(args.NX or 0, args.NY or 1, args.NZ or 0).Unit,
			}
		)
		return { Claimed = result.CellsClaimed }
	end,

	-- Loads a map in the lobby (no match; the paint grid follows it). Restore with MapId = "SpecArena".
	LoadMap = function(S, _id, _player, args)
		S.MapService:LoadMap(tostring(args.MapId or "SpecArena"))
		return { MapId = S.MapService:GetActiveMapId(), Surfaces = #S.TurfGridService:GetSurfaces() }
	end,

	-- The authoritative grid identity, to compare with the client's PaintController.DevBridge
	-- "PaintState" (replica hash) before and after a "Resync" (the late-join snapshot path).
	PaintHash = function(S, _id, _player, _args)
		return {
			Hash = string.format("%08x", S.TurfGridService:GetGridHash()),
			Layout = string.format("%08x", S.TurfGridService:GetLayoutHash()),
			Geometry = string.format("%08x", S.TurfGridService:GetGrid():GetGeometryHash()),
			Session = S.TurfGridService:GetSession(),
			LastSequence = S.PaintService:GetLastSequence(),
			Pending = S.PaintService:GetPendingCount(),
		}
	end,

	-- Count random splats (seeded) of owners 1 and 2 over the loaded map's scoreable floors, through
	-- the real PaintService (then compare PaintHash with the client replica, before / after Resync).
	PaintStorm = function(S, _id, _player, args)
		local rng = Random.new(tonumber(args.Seed) or 26)
		local floors = {}
		for _, surface: any in S.TurfGridService:GetSurfaces() do
			if surface.Scoreable and surface.Kind == "Floor" then
				table.insert(floors, surface)
			end
		end
		local claimed = 0
		for _ = 1, tonumber(args.Count) or 300 do
			local surface = floors[rng:NextInteger(1, #floors)]
			local point = surface.Frame:PointToWorldSpace(
				Vector3.new(rng:NextNumber(0, surface.SizeU), rng:NextNumber(0, surface.SizeV), 0)
			)
			local result = S.PaintService:Paint(
				{ OwnerId = rng:NextInteger(1, 2), CombatantId = nil, Kind = "System" },
				{ Position = point, Radius = rng:NextNumber(1, 8), Normal = surface.Normal }
			)
			claimed += result.CellsClaimed
		end
		return { Floors = #floors, Claimed = claimed, LastSequence = S.PaintService:GetLastSequence() }
	end,

	SetInk = function(S, id, _player, args)
		local current = S.CharacterService:GetInk(id)
		local target = math.clamp(tonumber(args.Value) or 100, 0, 100)
		if target < current then
			S.CharacterService:TryConsumeInk(id, current - target)
		else
			S.CharacterService:AddInk(id, target - current)
		end
		return { Ink = S.CharacterService:GetInk(id) }
	end,

	StartMatch = function(S, _id, _player, args)
		removeBots(S)
		for index = 1, tonumber(args.Bots) or 1 do
			table.insert(qaBots, S.CharacterService:RegisterBot("QaPlaytestBot" .. index).Id)
		end
		S.MatchService:SetPhaseDurations(SHORT_PHASES)
		local matchId = S.MatchService:StartMatch({
			ModeId = args.ModeId or "TurfWar",
			MapId = "SpecArena",
			Duration = tonumber(args.Duration) or 30,
			NoRewards = true,
		})
		return { MatchId = matchId, Bots = qaBots }
	end,

	EndMatch = function(S, _id, _player, _args)
		return { Ended = S.MatchService:EndMatch("QA playtest") }
	end,

	-- A held bot on a team at (X, Z) (feet on the floor at Y), e.g. a Super Jump target.
	Bot = function(S, _id, _player, args)
		local bot = S.CharacterService:RegisterBot("QaPlaytestMate" .. (#qaBots + 1))
		table.insert(qaBots, bot.Id)
		S.TeamService:SetTeam(bot.Id, tonumber(args.Team) or 1)
		QaKit.waitFor(function(): boolean
			return S.CharacterService:GetRootPart(bot.Id) ~= nil
		end, 8)
		local root = S.CharacterService:GetRootPart(bot.Id) :: BasePart
		root.Anchored = true
		local model = S.CharacterService:GetCharacter(bot.Id) :: Model
		local feet = Vector3.new(args.X or 0, args.Y or 0, args.Z or 0)
		S.MovementValidationService:GrantGrace(bot.Id, 3)
		model:PivotTo(CFrame.new(feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)))
		S.CharacterService:SetState(bot.Id, CharacterState.Id.KidGround, "QaPlaytest")
		return { BotId = bot.Id, Team = S.TeamService:GetTeam(bot.Id) }
	end,

	-- The player's team (so a Bot can be put on it).
	Team = function(S, id, _player, _args)
		return { Team = S.TeamService:GetTeam(id) }
	end,

	-- A Super Jump for the player through the same SubmitJump its RequestSuperJump reaches.
	SuperJump = function(S, id, _player, args)
		local ok, reason = S.SuperJumpService:SubmitJump(id, {
			TargetKind = if args.Target ~= nil then "Combatant" else "Spawn",
			TargetCombatantId = args.Target,
		})
		return { Ok = ok, Reason = reason }
	end,

	Kill = function(S, id, _player, _args)
		S.DamageService:Kill(id, "Environment", nil)
		return { Alive = S.DamageService:IsAlive(id) }
	end,

	-- Runtime weapon switch only (WeaponService:Equip; the saved loadout is not touched).
	Equip = function(S, id, _player, args)
		local current = S.WeaponService:GetLoadout(id)
		local loadout = {
			WeaponId = args.WeaponId or "InkAK",
			SubWeaponId = if current ~= nil then current.SubWeaponId else "InkGrenade",
			SpecialId = args.SpecialId or (if current ~= nil then current.SpecialId else "TidalSlam"),
		}
		return { Ok = S.WeaponService:Equip(id, loadout), Loadout = loadout }
	end,

	-- The Studio player's persisted progress (to prove a test match granted nothing).
	Profile = function(S, _id, player, _args)
		local view = S.DataService:GetView(player)
		if view == nil then
			return { Loaded = false }
		end
		return {
			Loaded = true,
			Level = view.Level,
			Xp = view.Xp,
			Currency = view.Currency,
			Matches = view.Stats.Matches,
			Wins = view.Stats.Wins,
		}
	end,

	-- ProgressionService test mode (every grant a dry run): ON before any menu flow that may start
	-- a real match with the Studio player (quick play, rooms), OFF afterwards.
	TestMode = function(S, _id, _player, args)
		S.ProgressionService:SetTestMode(args.On == true)
		return { TestMode = args.On == true }
	end,

	Charge = function(S, id, _player, args)
		S.SpecialService:SetCharge(id, math.clamp(tonumber(args.Value) or 1, 0, 1))
		return { Charge = S.SpecialService:GetCharge(id), Ready = S.SpecialService:IsReady(id) }
	end,

	Respawns = function(S, id, player, args)
		local before = movementReports(S, player)
		local notGrounded = 0
		local connection = game:GetService("LogService").MessageOut:Connect(function(message: string)
			if string.find(message, "NotGrounded", 1, true) then
				notGrounded += 1
			end
		end)
		local count = tonumber(args.Count) or 5
		local landed = 0
		for _ = 1, count do
			S.RespawnService:SpawnNow(id)
			if QaKit.waitFor(function(): boolean
				local state = S.CharacterService:GetState(id)
				return state == CharacterState.Id.KidGround
			end, 8) then
				landed += 1
			end
			task.wait(1)
		end
		connection:Disconnect()
		local after = movementReports(S, player)
		local delta: { [string]: number } = {}
		for category, value in after do
			delta[category] = value - (before[category] or 0)
		end
		return { Respawns = count, Landed = landed, ReportDelta = delta, NotGroundedLogLines = notGrounded }
	end,

	Cleanup = function(S, _id, _player, _args)
		local phase = S.MatchService:GetPhase()
		if phase ~= "Lobby" and phase ~= "Waiting" then
			S.MatchService:EndMatch("QA playtest cleanup")
			QaKit.waitFor(function(): boolean
				local now = S.MatchService:GetPhase()
				return now == "Lobby" or now == "Waiting"
			end, 15)
		end
		removeBots(S)
		pcall(function()
			S.MatchService:SetPhaseDurations(nil)
		end)
		return { Phase = S.MatchService:GetPhase() }
	end,
}

return function(t: TestKit.Context)
	local command = script:GetAttribute("Command")
	if type(command) ~= "string" or not QaKit.live() then
		return
	end
	t.it("runs the QA playtest command " .. command, function()
		local handler = HANDLERS[command]
		assert(handler ~= nil, "unknown command " .. command)
		local S = QaKit.services({
			"CharacterService",
			"DamageService",
			"DataService",
			"MapService",
			"MatchService",
			"MovementValidationService",
			"PaintService",
			"ProgressionService",
			"RespawnService",
			"SecurityService",
			"SpecialService",
			"SuperJumpService",
			"TeamService",
			"TurfGridService",
			"WeaponService",
		})
		local player = Players:GetPlayers()[1]
		assert(player ~= nil, "no player")
		local combatant = S.CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the player has no combatant")
		local rawArgs = script:GetAttribute("Args")
		local args = if type(rawArgs) == "string" and rawArgs ~= "" then HttpService:JSONDecode(rawArgs) else {}
		local ok, result = pcall(handler, S, combatant.Id, player, args)
		script:SetAttribute("Command", nil)
		script:SetAttribute("Result", HttpService:JSONEncode(if ok then result else { Error = tostring(result) }))
		assert(ok, tostring(result))
	end)
end
