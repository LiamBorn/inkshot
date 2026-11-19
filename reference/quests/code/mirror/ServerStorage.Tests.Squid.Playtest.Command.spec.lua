--!strict
--[[
	Playtest command runner for the manual squid milestone (Chat 06). It does NOTHING unless its own
	ModuleScript carries a `Command` attribute (set from execute_luau on the Server datamodel during a
	playtest; the play datamodel is discarded when the playtest stops):

		local spec = game.ServerStorage.Tests.Squid.Playtest["Command.spec"]
		spec:SetAttribute("Command", "PaintCourse")      -- + optional "Args" (JSON)
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Squid/Playtest" })
		return spec:GetAttribute("Result")              -- JSON

	Commands (first player's combatant): PaintCourse, PaintEnemy {X, Z}, SetInk {Value}, Place {X, Y,
	Z, Yaw} (server move with grace), Status, Clear; BotDemo {Mode = "Swim" | "Wall", LaneOffset}
	starts a server-driven squid bot in its own inked lane beside the course (what other players see
	of a swimmer / wall swimmer), BotStop removes it. Paint goes through the real PaintService.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local MovementValidationService = require(ServerScriptService.Server.Services.MovementValidationService)
local RespawnService = require(ServerScriptService.Server.Services.RespawnService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local TurfGridService = require(ServerScriptService.Server.Services.TurfGridService)
local Course = require(script.Parent.Parent.Integration.Course)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

type Handler = (combatantId: number, player: Player, args: { [string]: any }) -> { [string]: any }

local function round(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

-- The running demo bot (module state persists in the game VM's require cache between runs).
local demo: { BotId: number?, Driver: CharacterDriver.Driver?, Connection: RBXScriptConnection?, RespawnsWereEnabled: boolean? } =
	{}

local function stopDemo()
	local connection = demo.Connection
	if connection ~= nil then
		connection:Disconnect()
	end
	local driver = demo.Driver
	if driver ~= nil then
		driver:Destroy()
	end
	local botId = demo.BotId
	if botId ~= nil then
		CharacterService:UnregisterBot(botId)
	end
	if demo.RespawnsWereEnabled == true then
		RespawnService:SetEnabled(true)
	end
	demo.Connection, demo.Driver, demo.BotId, demo.RespawnsWereEnabled = nil, nil, nil, nil
end

local function startDemo(args: { [string]: any }): { [string]: any }
	stopDemo()
	local geometry, why = Course.Find()
	assert(geometry ~= nil, why)
	-- The demo bot is placed by hand: suspend RespawnService (it spawns every new combatant).
	demo.RespawnsWereEnabled = RespawnService:IsEnabled()
	RespawnService:SetEnabled(false)
	local bot = CharacterService:RegisterBot("SquidDemo")
	demo.BotId = bot.Id
	local deadline = os.clock() + 2
	while bot.PaintOwnerId == 0 and os.clock() < deadline do
		task.wait()
	end
	assert(bot.PaintOwnerId ~= 0, "TeamService gave the demo bot no PaintOwnerId")
	local owner = bot.PaintOwnerId
	local laneZ = geometry.CenterZ + (tonumber(args.LaneOffset) or 8)
	local x = geometry.InkStartX
	while x <= geometry.WallX + 0.5 do
		Course.PaintAt(Vector3.new(x, geometry.FloorY, laneZ), Vector3.yAxis, owner)
		x += 2.5
	end
	local y = geometry.FloorY + 1
	while y <= geometry.TopY - 1 do
		Course.PaintAt(Vector3.new(geometry.WallX, y, laneZ), -Vector3.xAxis, owner)
		y += 2.5
	end
	local startX = (geometry.InkStartX + geometry.WallX) / 2 - 4
	CharacterService:SpawnCharacter(bot.Id, CFrame.new(startX, geometry.FloorY + CharacterRig.GetFeetOffset(), laneZ))
	task.wait(0.3)
	local model = CharacterService:GetCharacter(bot.Id)
	local root = CharacterService:GetRootPart(bot.Id)
	assert(model ~= nil and root ~= nil, "demo bot has no character")
	local driver = CharacterDriver.new(model, root)
	MovementEnvironment.BindInk(driver.Environment, function(part: BasePart, position: Vector3, normal: Vector3)
		return TurfGridService:GetOwnerOnSurface(part, position, normal)
	end, function(ownerId: number)
		return MovementEnvironment.RelationOf(ownerId, owner)
	end)
	demo.Driver = driver
	local mode = if args.Mode == "Wall" then "Wall" else "Swim"
	local elapsed = 0
	demo.Connection = RunService.PreSimulation:Connect(function(dt: number)
		elapsed += dt
		local motor = driver.Motor
		local move: Vector3
		if mode == "Swim" then
			-- Back and forth in the middle of the lane.
			move = if math.floor(elapsed / 0.45) % 2 == 0 then Vector3.xAxis else -Vector3.xAxis
		else
			-- Swim to the wall, climb to mid height, then cling there.
			move = if motor.Climbing and motor.Position.Y > geometry.FloorY + 6 then Vector3.zero else Vector3.xAxis
		end
		driver:Step(dt, { Move = move, JumpPressed = false, Squid = elapsed > 0.2 })
		if motor.State ~= CharacterService:GetState(bot.Id) then
			if (MovementValidationService:ValidateStateRequest(bot.Id, motor.State)) then
				CharacterService:SetState(bot.Id, motor.State, "Demo")
			end
		end
	end)
	return { Bot = bot.Id, Owner = owner, LaneZ = laneZ, StartX = startX }
end

local COMMANDS: { [string]: Handler } = {
	PaintCourse = function(id: number, _player: Player, _args: { [string]: any }): { [string]: any }
		local geometry, why = Course.Find()
		assert(geometry ~= nil, why)
		local combatant = CharacterService:GetCombatant(id)
		assert(combatant ~= nil and combatant.PaintOwnerId ~= 0, "the player has no PaintOwnerId")
		Course.Paint(geometry, combatant.PaintOwnerId)
		return {
			Owner = combatant.PaintOwnerId,
			Start = { geometry.Start.X, geometry.Start.Y, geometry.Start.Z },
			InkStartX = geometry.InkStartX,
			WallX = geometry.WallX,
			TopY = geometry.TopY,
		}
	end,
	PaintEnemy = function(id: number, _player: Player, args: { [string]: any }): { [string]: any }
		local geometry, why = Course.Find()
		assert(geometry ~= nil, why)
		local combatant = CharacterService:GetCombatant(id)
		assert(combatant ~= nil, "no combatant")
		local enemy = Course.EnemyOf(combatant.PaintOwnerId)
		local center = Vector3.new(tonumber(args.X) or 0, geometry.FloorY, tonumber(args.Z) or 0)
		Course.PaintPatch(center, enemy)
		return { Enemy = enemy, Center = { center.X, center.Y, center.Z } }
	end,
	SetInk = function(id: number, _player: Player, args: { [string]: any }): { [string]: any }
		local value = tonumber(args.Value) or 0
		local function apply()
			CharacterService:AddInk(id, value - CharacterService:GetInk(id))
			CharacterService:MarkInkUse(id) -- like a shot: the kid refill waits its delay
		end
		local delay = tonumber(args.Delay)
		if delay ~= nil and delay > 0 then
			task.delay(delay, apply) -- runs in the game VM (a scripted client run can wait for it)
			return { Scheduled = delay }
		end
		apply()
		return { Ink = CharacterService:GetInk(id) }
	end,
	Place = function(id: number, _player: Player, args: { [string]: any }): { [string]: any }
		local model = CharacterService:GetCharacter(id)
		assert(model ~= nil, "no character")
		local feet = Vector3.new(tonumber(args.X) or 0, tonumber(args.Y) or 0, tonumber(args.Z) or 0)
		MovementValidationService:GrantGrace(id, 2)
		local yaw = math.rad(tonumber(args.Yaw) or 0)
		model:PivotTo(CFrame.new(feet + Vector3.new(0, CharacterRig.GetFeetOffset(), 0)) * CFrame.Angles(0, yaw, 0))
		return { Placed = { feet.X, feet.Y, feet.Z } }
	end,
	Status = function(id: number, player: Player, _args: { [string]: any }): { [string]: any }
		local sample = MovementValidationService:GetGroundSample(id)
		local position = CharacterService:GetPosition(id)
		local counts: { [string]: number } = {}
		for _, category in { "Movement.State", "Movement.Speed", "Movement.Teleport", "Movement.Flight", "Character.Transition" } do
			counts[category] = SecurityService:GetViolationCount(player, category)
		end
		return {
			State = CharacterState.GetName(CharacterService:GetState(id)),
			Ink = round(CharacterService:GetInk(id)),
			Grounded = sample.Grounded,
			Relation = sample.Relation,
			OwnerId = sample.OwnerId,
			OnEnemyInk = MovementValidationService:IsOnEnemyInk(id),
			Feet = if position then { round(position.X), round(position.Y - CharacterRig.GetFeetOffset()), round(position.Z) } else nil,
			Violations = counts,
		}
	end,
	Clear = function(_id: number, _player: Player, _args: { [string]: any }): { [string]: any }
		Course.Clear()
		return { Cleared = true }
	end,
	BotDemo = function(_id: number, _player: Player, args: { [string]: any }): { [string]: any }
		return startDemo(args)
	end,
	BotStatus = function(_id: number, _player: Player, _args: { [string]: any }): { [string]: any }
		local botId = demo.BotId
		if botId == nil then
			return { Running = false }
		end
		local position = CharacterService:GetPosition(botId)
		return {
			Running = true,
			State = CharacterState.GetName(CharacterService:GetState(botId)),
			Feet = if position then { round(position.X), round(position.Y - CharacterRig.GetFeetOffset()), round(position.Z) } else nil,
		}
	end,
	BotStop = function(_id: number, _player: Player, _args: { [string]: any }): { [string]: any }
		stopDemo()
		return { Stopped = true }
	end,
}

return function(t: TestKit.Context)
	local command = script:GetAttribute("Command")
	if type(command) ~= "string" or not CharacterService:IsStarted() then
		t.skip("playtest helper: runs only with a Command attribute inside the game VM", function() end)
		return
	end
	t.it("runs the playtest command " .. command, function()
		script:SetAttribute("Command", nil)
		local handler = COMMANDS[command]
		assert(handler ~= nil, "unknown command " .. command)
		local player = Players:GetPlayers()[1]
		assert(player ~= nil, "no player in the playtest")
		local combatant = CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the player has no combatant")
		local rawArgs = script:GetAttribute("Args")
		local args: { [string]: any } = if type(rawArgs) == "string" then HttpService:JSONDecode(rawArgs) else {}
		script:SetAttribute("Args", nil)
		local result = handler(combatant.Id, player, args)
		script:SetAttribute("Result", HttpService:JSONEncode(result))
	end)
end
