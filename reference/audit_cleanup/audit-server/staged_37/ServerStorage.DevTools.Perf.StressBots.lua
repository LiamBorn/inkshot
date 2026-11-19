--!strict
--[[
	StressBots — the scripted stand-in for BotService used by the stress scenario (Driver "StressBots";
	the default driver is Chat 17's real BotService): real
	CharacterService bots on the active map that wander (one server-side CharacterDriver each, the
	same MovementCore players run; predicted states go through MovementValidationService like client
	requests), fire their weapons through WeaponService:SubmitAction / SubmitFire following
	Shared/Weapons/Archetypes/Common/BotUse (all seven archetypes), throw their sub weapon
	(BombService:SubmitThrow) and use their special (SpecialService:SubmitUse) — the same entry points
	players and BotService use. No tactics: a steady, realistic load.

		local bots = StressBots.new(services, { botIds }, { Bombs = true, Specials = true })
		bots:Start() ... bots:GetCounts() ... bots:Stop()

	Timing (PerfProbe, disjoint sections, per bot per step): "Bots.Movement" (driver + state requests),
	"Bots.Weapon" (SubmitAction/SubmitFire = WeaponService's cost for these shots; human shots show up
	as Recv.RequestWeaponFire instead), "Bots.SubWeapon", "Bots.Special", "Bots.Think" (this driver's
	own targeting, a stand-in for BotBrain).
	Owner: Chat 25 (DevTools/Perf). Runs only inside the booted game VM (DevBridge "Perf").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local SplatlingRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SplatlingRules)

local THINK_INTERVAL = 0.2 -- seconds between target picks
local WANDER_MIN, WANDER_MAX = 3.5, 6.5 -- seconds on one wander goal
local REACHED = 6 -- studs: a wander goal counts as reached
local EDGE = 12 -- studs kept from the map's bounding box edge
local INK_LOW, INK_FULL = 18, 92 -- swim below this ink, fire again above it (InfiniteInk = false)
local INK_TOP_UP = 60 -- InfiniteInk: refill to full below this
local SWIM_EVERY, SWIM_FOR = 8, 1.5 -- InfiniteInk: seconds between swim bursts, burst length
local CHEST = Vector3.new(0, 1.2, 0)

export type Options = {
	Bombs: boolean?, -- default true
	Specials: boolean?, -- default true
	SpecialEvery: number?, -- seconds per bot between specials (the gauge is topped up), default 20
	BombEvery: number?, -- seconds per bot between throws, default 7
	InfiniteInk: boolean?, -- default true: tanks are topped up so bots keep firing; they still swim in bursts
	Move: boolean?, -- default true: false = bots stand still (no driver steps; measures movement replication)
	Seed: number?,
}

export type Counts = {
	Shots: number,
	ShotRejects: { [string]: number },
	Actions: number,
	Throws: number,
	ThrowRejects: { [string]: number },
	Specials: number,
	SpecialRejects: { [string]: number },
	StateRequests: number,
	StateRejects: number,
	Respawns: number,
}

export type StressBots = {
	Start: (self: StressBots) -> (),
	Stop: (self: StressBots) -> (),
	GetCounts: (self: StressBots) -> Counts,
}

type Bot = {
	Id: number,
	WeaponId: string,
	Profile: BotUse.Profile,
	Model: Model?,
	Root: BasePart?,
	Driver: CharacterDriver.Driver?,
	Goal: Vector3,
	GoalUntil: number,
	LastProgress: number,
	LastDistance: number,
	Target: Vector3?, -- enemy chest in range
	NextThink: number,
	Refilling: boolean,
	SwimUntil: number,
	NextSwimAt: number,
	Holding: boolean,
	Phase: string, -- archetype cycle: "Idle", "Charging", "Windup", "Rolling", "Stream", "Cooldown"
	PhaseUntil: number,
	StreamCharge: number,
	ShotsLeft: number,
	NextShotAt: number,
	NextBombAt: number,
	NextSpecialAt: number,
	Hand: string,
	Seq: { Fire: number, Action: number, Bomb: number, Special: number },
}

local StressBots = {}

local function bump(map: { [string]: number }, key: string?)
	local name = key or "?"
	map[name] = (map[name] or 0) + 1
end

function StressBots.new(services: { [string]: any }, botIds: { number }, options: Options?): StressBots
	local opts: Options = options or {}
	local CharacterService = services.CharacterService
	local WeaponService = services.WeaponService
	local BombService = services.BombService
	local SpecialService = services.SpecialService
	local MovementValidationService = services.MovementValidationService
	local TurfGridService = services.TurfGridService
	local TeamService = services.TeamService
	local DamageService = services.DamageService

	local random = Random.new(opts.Seed or 25)
	local bombsOn = opts.Bombs ~= false
	local specialsOn = opts.Specials ~= false
	local specialEvery = opts.SpecialEvery or 20
	local bombEvery = opts.BombEvery or 7
	local infiniteInk = opts.InfiniteInk ~= false
	local moving = opts.Move ~= false

	local counts: Counts = {
		Shots = 0,
		ShotRejects = {},
		Actions = 0,
		Throws = 0,
		ThrowRejects = {},
		Specials = 0,
		SpecialRejects = {},
		StateRequests = 0,
		StateRejects = 0,
		Respawns = 0,
	}
	local bots: { Bot } = {}
	local connections: { RBXScriptConnection } = {}
	local running = false

	local mapCentre = Vector3.zero
	local mapHalf = Vector3.new(40, 0, 40)
	local function readMap()
		local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		if map ~= nil and map:IsA("Model") then
			local cframe, size = map:GetBoundingBox()
			mapCentre = cframe.Position
			mapHalf = Vector3.new(math.max(size.X / 2 - EDGE, 4), 0, math.max(size.Z / 2 - EDGE, 4))
		end
	end

	local function randomGoal(): Vector3
		return Vector3.new(
			mapCentre.X + random:NextNumber(-mapHalf.X, mapHalf.X),
			mapCentre.Y,
			mapCentre.Z + random:NextNumber(-mapHalf.Z, mapHalf.Z)
		)
	end

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function stateInfo(id: number): CharacterState.StateInfo
		return CharacterState.GetInfo(CharacterService:GetState(id))
	end

	local function dropDriver(bot: Bot)
		local driver = bot.Driver
		if driver ~= nil then
			driver:Destroy()
		end
		bot.Driver = nil
		bot.Model = nil
		bot.Root = nil
	end

	local function ensureDriver(bot: Bot): CharacterDriver.Driver?
		local model = CharacterService:GetCharacter(bot.Id)
		local root = CharacterService:GetRootPart(bot.Id)
		if model == nil or root == nil or not DamageService:IsAlive(bot.Id) then
			if bot.Driver ~= nil then
				dropDriver(bot)
			end
			return nil
		end
		if bot.Driver ~= nil and bot.Model == model then
			return bot.Driver
		end
		if bot.Driver ~= nil then
			dropDriver(bot)
			counts.Respawns += 1
		end
		local driver = CharacterDriver.new(model, root)
		local id = bot.Id
		MovementEnvironment.BindInk(driver.Environment, function(part: BasePart, position: Vector3, normal: Vector3)
			return TurfGridService:GetOwnerOnSurface(part, position, normal)
		end, function(ownerId: number)
			local combatant = CharacterService:GetCombatant(id)
			return MovementEnvironment.RelationOf(ownerId, if combatant ~= nil then combatant.PaintOwnerId else 0)
		end)
		bot.Driver = driver
		bot.Model = model
		bot.Root = root
		bot.Goal = randomGoal()
		bot.GoalUntil = os.clock() + random:NextNumber(WANDER_MIN, WANDER_MAX)
		bot.Holding = false
		bot.Phase = "Idle"
		return driver
	end

	-- The nearest living enemy chest within the weapon's reach (nil = paint the floor instead).
	local function pickTarget(bot: Bot, position: Vector3): Vector3?
		local myTeam = TeamService:GetTeam(bot.Id)
		local best: Vector3? = nil
		local bestDistance = bot.Profile.MaxRange
		for _, other in bots do
			if other.Id ~= bot.Id and TeamService:GetTeam(other.Id) ~= myTeam and DamageService:IsAlive(other.Id) then
				local otherPosition = CharacterService:GetPosition(other.Id)
				if otherPosition ~= nil then
					local distance = (otherPosition - position).Magnitude
					if distance < bestDistance then
						bestDistance = distance
						best = otherPosition + CHEST
					end
				end
			end
		end
		return best
	end

	local function stepMovement(bot: Bot, dt: number)
		local driver = ensureDriver(bot)
		local root = bot.Root
		if driver == nil or root == nil then
			return
		end
		if root.Anchored or not moving then
			-- scripted motion (specials, super jump): the server moves the root
			driver:SetPassive(true)
			return
		end
		driver:SetPassive(false)
		local position = root.Position
		local flat = Vector3.new(bot.Goal.X - position.X, 0, bot.Goal.Z - position.Z)
		local distance = flat.Magnitude
		local clock = os.clock()
		if distance < REACHED or clock > bot.GoalUntil then
			bot.Goal = randomGoal()
			bot.GoalUntil = clock + random:NextNumber(WANDER_MIN, WANDER_MAX)
			bot.LastDistance = math.huge
			bot.LastProgress = clock
		elseif distance < bot.LastDistance - 1 then
			bot.LastDistance = distance
			bot.LastProgress = clock
		elseif clock - bot.LastProgress > 1.5 then
			bot.Goal = randomGoal() -- stuck against something
			bot.LastDistance = math.huge
			bot.LastProgress = clock
		end
		local move = if distance > 0.5 then flat.Unit else Vector3.zero
		local aim = bot.Target
		local aimYaw: number? = nil
		if aim ~= nil and not bot.Refilling then
			local toward = aim - position
			aimYaw = math.atan2(-toward.X, -toward.Z)
		end
		driver:Step(dt, { Move = move, JumpPressed = false, AimYaw = aimYaw, Squid = bot.Refilling })
		local motorState = driver.Motor.State
		if motorState ~= CharacterService:GetState(bot.Id) then
			counts.StateRequests += 1
			local ok = MovementValidationService:ValidateStateRequest(bot.Id, motorState)
			if ok then
				CharacterService:SetState(bot.Id, motorState, "Bot")
			else
				counts.StateRejects += 1
			end
		end
	end

	local function direction(bot: Bot, position: Vector3): Vector3
		local target = bot.Target
		if target ~= nil then
			local toward = target - position
			if toward.Magnitude > 0.1 then
				return toward.Unit
			end
		end
		-- no enemy in reach: paint the floor ahead along the wander heading
		local flat = Vector3.new(bot.Goal.X - position.X, 0, bot.Goal.Z - position.Z)
		local forward = if flat.Magnitude > 0.5 then flat.Unit else Vector3.zAxis
		return (forward * 3 - Vector3.yAxis).Unit
	end

	local function action(bot: Bot, kind: string, time: number)
		bot.Seq.Action += 1
		WeaponService:SubmitAction(bot.Id, BotUse.Action(bot.WeaponId, bot.Seq.Action, kind :: any, time))
		counts.Actions += 1
	end

	local function fire(bot: Bot, position: Vector3, time: number, charge: number?, variant: string?, origin: Vector3?)
		local aim = direction(bot, position)
		if bot.Profile.Style == "Lob" then
			local target = bot.Target or (position + Vector3.new(aim.X, 0, aim.Z) * 20)
			local lobDirection, lobCharge = BotUse.SlosherAim(bot.WeaponId, WeaponService:GetMuzzlePosition(bot.Id, aim), target)
			aim = lobDirection
			charge = lobCharge
		end
		bot.Seq.Fire += 1
		local request = BotUse.Fire(
			bot.WeaponId,
			bot.Seq.Fire,
			origin or WeaponService:GetMuzzlePosition(bot.Id, aim),
			aim,
			time,
			charge,
			variant
		)
		local ok, reason = WeaponService:SubmitFire(bot.Id, request)
		if ok then
			counts.Shots += 1
		else
			bump(counts.ShotRejects, reason)
		end
	end

	local function release(bot: Bot, time: number)
		if bot.Holding then
			action(bot, "EndPrimary", time)
			bot.Holding = false
		end
		bot.Phase = "Idle"
	end

	local function stepWeapon(bot: Bot, position: Vector3, time: number)
		local profile = bot.Profile
		local style = profile.Style
		local definition = WeaponData.Require(bot.WeaponId)
		if style == "Auto" or style == "Lob" then
			if profile.StreamsActions and not bot.Holding then
				action(bot, "BeginPrimary", time)
				bot.Holding = true
			end
			if time >= bot.NextShotAt then
				-- Like WeaponController: ClientTime is the moment the cooldown crossed zero, so shots are
				-- exactly one interval apart whatever the frame timing (a long pause restarts the clock).
				local shotTime = if time - bot.NextShotAt > profile.FireInterval then time else bot.NextShotAt
				bot.NextShotAt = shotTime + profile.FireInterval
				local variant: string? = nil
				if profile.Archetype == "Dualies" then
					bot.Hand = if bot.Hand == "L" then "R" else "L"
					variant = bot.Hand
				end
				fire(bot, position, shotTime, nil, variant)
			end
		elseif style == "Charge" then
			if bot.Phase == "Idle" then
				action(bot, "BeginPrimary", time)
				bot.Holding = true
				bot.Phase = "Charging"
				bot.PhaseUntil = time + ChargerRules.Params(definition).ChargeTime * 1.02 + 0.05
			elseif bot.Phase == "Charging" and time >= bot.PhaseUntil then
				fire(bot, position, time, 1, nil)
				release(bot, time)
				bot.Phase = "Cooldown"
				bot.PhaseUntil = time + 0.35
			elseif bot.Phase == "Cooldown" and time >= bot.PhaseUntil then
				bot.Phase = "Idle"
			end
		elseif style == "Flick" then
			if bot.Phase == "Idle" then
				action(bot, "BeginPrimary", time)
				bot.Holding = true
				bot.Phase = "Windup"
				bot.PhaseUntil = time + RollerRules.Params(definition).FlickWindup + 0.03
			elseif bot.Phase == "Windup" and time >= bot.PhaseUntil then
				local driver = bot.Driver
				local feet = if driver ~= nil then driver:GetFeetPosition() else position
				local aim = direction(bot, position)
				fire(bot, position, time, nil, "Flick", BotUse.FlickOrigin(bot.WeaponId, feet, aim))
				bot.Phase = "Rolling" -- keep the trigger held: the server rolls while the bot moves
				bot.PhaseUntil = time + 1.6
			elseif bot.Phase == "Rolling" and time >= bot.PhaseUntil then
				release(bot, time)
				bot.Phase = "Cooldown"
				bot.PhaseUntil = time + 0.4
			elseif bot.Phase == "Cooldown" and time >= bot.PhaseUntil then
				bot.Phase = "Idle"
			end
		elseif style == "Spin" then
			if bot.Phase == "Idle" then
				action(bot, "BeginPrimary", time)
				bot.Holding = true
				bot.Phase = "Charging"
				bot.PhaseUntil = time + 0.9
			elseif bot.Phase == "Charging" and time >= bot.PhaseUntil then
				local charge = SplatlingRules.ChargeAt(definition, 0.9)
				action(bot, "EndPrimary", time)
				bot.Holding = false
				bot.StreamCharge = charge
				bot.ShotsLeft = SplatlingRules.MaxShots(definition, charge)
				bot.NextShotAt = time + SplatlingRules.Params(definition).FirstShotDelay
				bot.Phase = "Stream"
			elseif bot.Phase == "Stream" and time >= bot.NextShotAt then
				fire(bot, position, bot.NextShotAt, bot.StreamCharge, nil)
				bot.ShotsLeft -= 1
				bot.NextShotAt += profile.FireInterval
				if bot.ShotsLeft <= 0 then
					bot.Phase = "Cooldown"
					bot.PhaseUntil = time + 0.3
				end
			elseif bot.Phase == "Cooldown" and time >= bot.PhaseUntil then
				bot.Phase = "Idle"
			end
		end
	end

	local function stepSubWeapon(bot: Bot, position: Vector3, time: number)
		if time < bot.NextBombAt then
			return
		end
		bot.NextBombAt = time + bombEvery * random:NextNumber(0.8, 1.2)
		local origin = BombService:GetThrowOrigin(bot.Id)
		if origin == nil then
			return
		end
		local flat = direction(bot, position)
		local throw = (Vector3.new(flat.X, 0, flat.Z).Unit + Vector3.new(0, 0.45, 0)).Unit
		bot.Seq.Bomb += 1
		local loadout = WeaponService:GetLoadout(bot.Id)
		local ok, reason = BombService:SubmitThrow(bot.Id, {
			Seq = bot.Seq.Bomb,
			SubWeaponId = if loadout ~= nil then loadout.SubWeaponId else "InkGrenade",
			Origin = origin,
			Direction = throw,
			ClientTime = time,
		})
		if ok then
			counts.Throws += 1
		else
			bump(counts.ThrowRejects, reason)
		end
	end

	local function stepSpecial(bot: Bot, position: Vector3, time: number)
		if time < bot.NextSpecialAt then
			return
		end
		bot.NextSpecialAt = time + specialEvery * random:NextNumber(0.85, 1.15)
		if not SpecialService:IsReady(bot.Id) then
			SpecialService:SetCharge(bot.Id, 1)
		end
		local loadout = WeaponService:GetLoadout(bot.Id)
		local specialId = if loadout ~= nil then loadout.SpecialId else "TidalSlam"
		local aim = direction(bot, position)
		release(bot, time)
		bot.Seq.Special += 1
		local ok, reason = SpecialService:SubmitUse(bot.Id, {
			Seq = bot.Seq.Special,
			SpecialId = specialId,
			ClientTime = time,
			AimDirection = if specialId == "InkTempest" then (Vector3.new(aim.X, 0, aim.Z).Unit - Vector3.yAxis * 0.2).Unit else nil,
		})
		if ok then
			counts.Specials += 1
		else
			bump(counts.SpecialRejects, reason)
		end
	end

	local function stepActions()
		local time = now()
		local clock = os.clock()
		for _, bot in bots do
			local started = os.clock()
			local root = bot.Root
			if root == nil or bot.Driver == nil or not DamageService:IsAlive(bot.Id) then
				bot.Holding = false
				bot.Phase = "Idle"
				PerfProbe.Record("Bots.Think", os.clock() - started)
				continue
			end
			local position = root.Position
			if clock >= bot.NextThink then
				bot.NextThink = clock + THINK_INTERVAL
				bot.Target = pickTarget(bot, position)
			end
			local ink = CharacterService:GetInk(bot.Id)
			if infiniteInk then
				if ink < INK_TOP_UP then
					CharacterService:AddInk(bot.Id, 100)
				end
				-- short swim bursts keep the kid/squid state traffic realistic
				if clock >= bot.NextSwimAt then
					bot.NextSwimAt = clock + SWIM_EVERY * random:NextNumber(0.8, 1.2)
					bot.SwimUntil = clock + SWIM_FOR
				end
				bot.Refilling = clock < bot.SwimUntil
			elseif bot.Refilling and ink >= INK_FULL then
				bot.Refilling = false
			elseif not bot.Refilling and ink < INK_LOW then
				bot.Refilling = true
			end
			local info = stateInfo(bot.Id)
			PerfProbe.Record("Bots.Think", os.clock() - started)

			started = os.clock()
			if bot.Refilling or not info.CanFire then
				release(bot, time)
			else
				stepWeapon(bot, position, time)
			end
			PerfProbe.Record("Bots.Weapon", os.clock() - started)

			if bombsOn and info.CanThrowBomb and not bot.Refilling then
				started = os.clock()
				stepSubWeapon(bot, position, time)
				PerfProbe.Record("Bots.SubWeapon", os.clock() - started)
			end
			if specialsOn and info.CanUseSpecial then
				started = os.clock()
				stepSpecial(bot, position, time)
				PerfProbe.Record("Bots.Special", os.clock() - started)
			end
		end
	end

	local api = {} :: StressBots

	function api.Start(_self: StressBots)
		if running then
			return
		end
		running = true
		readMap()
		local time = now()
		for index, id in botIds do
			local loadout = WeaponService:GetLoadout(id)
			local weaponId = if loadout ~= nil then loadout.WeaponId else "InkAK"
			table.insert(bots, {
				Id = id,
				WeaponId = weaponId,
				Profile = BotUse.Profile(weaponId),
				Goal = randomGoal(),
				GoalUntil = 0,
				LastProgress = os.clock(),
				LastDistance = math.huge,
				NextThink = 0,
				Refilling = false,
				SwimUntil = 0,
				NextSwimAt = os.clock() + 2 + index * 0.7,
				Holding = false,
				Phase = "Idle",
				PhaseUntil = 0,
				StreamCharge = 0,
				ShotsLeft = 0,
				NextShotAt = time,
				-- stagger throws and specials so they do not all land on the same frame
				NextBombAt = time + 2 + (index - 1) * bombEvery / math.max(#botIds, 1),
				NextSpecialAt = time + 4 + (index - 1) * specialEvery / math.max(#botIds, 1),
				Hand = "R",
				Seq = {
					Fire = WeaponService:GetFireSequence(id),
					Action = 0,
					Bomb = 0,
					Special = SpecialService:GetUseSequence(id),
				},
			})
		end
		table.insert(
			connections,
			RunService.PreSimulation:Connect(function(dt: number)
				for _, bot in bots do
					local started = os.clock()
					stepMovement(bot, dt)
					PerfProbe.Record("Bots.Movement", os.clock() - started)
				end
			end)
		)
		table.insert(connections, RunService.Heartbeat:Connect(stepActions))
	end

	function api.Stop(_self: StressBots)
		running = false
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		local time = now()
		for _, bot in bots do
			if bot.Holding and DamageService:IsAlive(bot.Id) then
				pcall(action, bot, "EndPrimary", time)
			end
			dropDriver(bot)
		end
		table.clear(bots)
	end

	function api.GetCounts(_self: StressBots): Counts
		return {
			Shots = counts.Shots,
			ShotRejects = table.clone(counts.ShotRejects),
			Actions = counts.Actions,
			Throws = counts.Throws,
			ThrowRejects = table.clone(counts.ThrowRejects),
			Specials = counts.Specials,
			SpecialRejects = table.clone(counts.SpecialRejects),
			StateRequests = counts.StateRequests,
			StateRejects = counts.StateRejects,
			Respawns = counts.Respawns,
		}
	end

	return api
end

return StressBots
