--!strict
--[[
	BotWeapon — a bot's trigger finger: turns the brain's "hold / fire at this aim" into the SAME
	requests a player's client sends, for every archetype, with Chat 12's bot interface
	(Shared/Weapons/Archetypes/Common/BotUse: profiles, request builders, ChargerRules / SplatlingRules
	clocks, SlosherAim, FlickOrigin; handoffs/12-weapons.md):

	  Auto  (Shooter, Blaster, Dualies)  SubmitFire at the cadence while Fire (burst shooters: the
	        ShooterRules burst spacing, ShotInterval inside a burst, FireInterval after it; semi-auto
	        shooters pull the trigger every max(FireInterval, Weapons.SemiAutoClick)). Dualies send
	        BeginPrimary / EndPrimary around firing and SubmitDodgeRoll(BotUse.Dodge) when the brain
	        asks for a roll; an accepted roll is returned so the bot's CharacterDriver performs it
	        (MovementCore.StartRoll), then the bot stays planted for LockTime.
	  Lob   (Slosher)  SubmitFire at the cadence with (Direction, Charge) = BotUse.SlosherAim(aim point).
	  Charge (Charger) BeginPrimary while Hold; the charge follows the server's clock
	        (ChargerRules.ChargeAt from max(press, last shot + FireInterval)); the shot leaves with
	        Charge = the charge reached once it passes the release charge (fights: per bot U(0.95, 1);
	        painting: 0.7, then a pause) and Fire allows it; EndPrimary right after the shot.
	  Spin  (Splatling) BeginPrimary while Hold; release at the wanted spin (fights: beyond 0.55 x range
	        the per-bot U(0.95, 1), else 0.55 + 0.25 x that; painting 0.6, then a pause): the first
	        stream shot, EndPrimary, then one shot per FireInterval with the same Charge for
	        SplatlingRules.MaxShots(c) shots inside the stream window.
	  Flick (Roller)   BeginPrimary (a press, spaced so its flick is FireInterval after the last), the
	        flick FlickWindup later (Variant "Flick" grounded / "FlickVertical" airborne, Origin =
	        BotUse.FlickOrigin), then the held trigger rolls (the server paints and hurts while the bot
	        moves). Repress: release and press again for another flick (wall inking).

	Shots follow the bot's ACTUAL aim ray (never the target). Cadence: ClientTime is the moment the
	cooldown crossed zero (client rule), at most Framework.MaxShotsPerFrame per tick. Every request is
	validated by WeaponService exactly as a player's; rejections are counted per reason and reset the
	local trigger state. A held trigger is released ReleaseGrace after the brain stops asking. The
	upper-body aim is published with WeaponService:SetAim (throttled).
	Wave H (Chat 32): magazine weapons (the optional ports GetAmmo / SubmitReload) fire only with a round
	in the magazine and not while reloading; an empty magazine reloads (RequestReload's rules) whenever
	the tank holds a round's ink (WeaponService also starts one by itself after the emptying shot), and an
	idle bot (no Fire / Hold asked) reloads a magazine below Weapons.TacticalReload. Semi-auto shooters
	click: BeginPrimary, the shot, EndPrimary (the server holds them to one shot per press).
	Owner: Chat 17 (wave H magazines / clicks: Chat 32).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Common = ReplicatedStorage.Shared.Weapons.Archetypes.Common
local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(Common.ChargerRules)
local DualiesRules = require(Common.DualiesRules)
local RollerRules = require(Common.RollerRules)
local ShooterRules = require(Common.ShooterRules)
local SplatlingRules = require(Common.SplatlingRules)
local BotMath = require(script.Parent.BotMath)

local AIM = BotConfig.Aim
local WEAPONS = BotConfig.Weapons
local FRAMEWORK = WeaponConfig.Framework
local FIRE_BUFFER = PlayerConfig.Movement.FireBuffer

type WeaponDefinition = WeaponData.WeaponDefinition

export type Ports = {
	GetLoadout: (id: number) -> { WeaponId: string, SubWeaponId: string, SpecialId: string }?,
	GetMuzzle: (id: number, direction: Vector3) -> Vector3?,
	SubmitFire: (id: number, request: any) -> (boolean, string?),
	SubmitAction: (id: number, request: any) -> (boolean, string?),
	SubmitDodgeRoll: (id: number, request: any) -> (boolean, string?),
	GetFireSequence: (id: number) -> number,
	SetAim: (id: number, yaw: number, pitch: number) -> (),
	GetInk: (id: number) -> number,
	-- Wave H (Chat 32, optional: without them a bot ignores magazines): the active magazine (ammo, size;
	-- size 0 = none), whether a reload runs, RequestReload, and its last Reload Seq.
	GetAmmo: ((id: number) -> (number, number, number))?, -- ammo, size, active slot
	IsReloading: ((id: number) -> boolean)?,
	SubmitReload: ((id: number, request: any) -> (boolean, string?))?,
	GetReloadSequence: ((id: number) -> number)?,
}

export type Command = {
	Fire: boolean, -- a shot / flick / release may leave now (the aim is on target)
	Hold: boolean, -- keep the trigger held (charge, spin, roll, stream)
	Painting: boolean, -- charges stop at the paint charge, then pause
	Repress: boolean, -- roller: flick again rather than roll
	Yaw: number,
	Pitch: number,
	AimPoint: Vector3,
	TargetDistance: number?, -- the fight target's distance (splatling release)
	Feet: Vector3,
	Grounded: boolean,
	Dodge: Vector3?, -- dualies: roll this way
}

export type Output = {
	Held: boolean, -- the trigger is held (no squid form; the body faces the aim)
	MoveSpeed: number?, -- kid top speed while firing / charging / rolling
	MoveLocked: boolean, -- planted (dualies after a roll)
	Roll: Vector3?, -- an accepted dodge roll: the driver starts it this tick
	RollDistance: number,
	RollDuration: number,
	Rolling: boolean, -- a roller's drum is down
	Streaming: boolean, -- a splatling stream is running
}

export type Stats = {
	Shots: number,
	Rejected: number,
	Reasons: { [string]: number },
	Presses: number,
	Rolls: number,
	Flicks: number,
	Charged: number, -- charger shots / splatling streams released from a charge
	Reloads: number, -- wave H: reloads the bot requested (and the server accepted)
}

type Stream = { Charge: number, Shots: number, MaxShots: number, End: number }

export type Weapon = {
	Id: number,
	Stats: Stats,
	LastShotAt: number, -- os.clock of the last accepted shot
	Output: Output,
	_ports: Ports,
	_seq: number,
	_actionSeq: number,
	_dodgeSeq: number,
	_nextShotTime: number, -- server time the cooldown next crosses zero
	_weaponId: string?,
	_definition: WeaponDefinition?,
	_profile: BotUse.Profile?,
	_aimSentAt: number,
	_aimYaw: number,
	_aimPitch: number,
	_held: boolean, -- BeginPrimary sent, EndPrimary not yet
	_wantAt: number, -- os.clock the brain last asked to hold or fire
	_pressTime: number, -- server time of the last BeginPrimary
	_chargeStart: number?, -- charger / splatling: the server's charge clock start
	_lastShotTime: number?, -- server time of the last accepted charger shot / roller flick
	_pauseUntil: number, -- paint pause (server time)
	_flickPending: boolean,
	_pressReadyAt: number, -- roller: a press now flicks FireInterval after the last flick
	_rollFrom: number, -- roller: server time the drum may roll
	_stream: Stream?,
	_spinReadyAt: number, -- splatling: the next spin-up starts no earlier
	_rollEnd: number, -- dualies (server time)
	_lockUntil: number,
	_rollsLeft: number,
	_burstCount: number, -- burst shooters: the last accepted shot's place in its burst
	_burstLast: number?, -- ... and its ClientTime
	_chargerRelease: number,
	_splatlingRelease: number,
	_rng: Random,
	-- wave H (Chat 32): the active magazine as last read (refreshed every tick, decremented per shot)
	_magazine: boolean,
	_ammo: number,
	_magSize: number,
	_reloadSeq: number,
	_reloadTryAt: number, -- os.clock before which no new reload request is sent
}

local BotWeapon = {}

local function newOutput(): Output
	return {
		Held = false,
		MoveSpeed = nil,
		MoveLocked = false,
		Roll = nil,
		RollDistance = 0,
		RollDuration = 0,
		Rolling = false,
		Streaming = false,
	}
end

function BotWeapon.new(id: number, ports: Ports, seed: number?): Weapon
	local rng = Random.new(seed or id)
	return {
		Id = id,
		Stats = { Shots = 0, Rejected = 0, Reasons = {}, Presses = 0, Rolls = 0, Flicks = 0, Charged = 0, Reloads = 0 },
		LastShotAt = -math.huge,
		Output = newOutput(),
		_ports = ports,
		_seq = 0,
		_actionSeq = 0,
		_dodgeSeq = 0,
		_nextShotTime = -math.huge,
		_weaponId = nil,
		_definition = nil,
		_profile = nil,
		_aimSentAt = -math.huge,
		_aimYaw = 0,
		_aimPitch = 0,
		_held = false,
		_wantAt = -math.huge,
		_pressTime = -math.huge,
		_chargeStart = nil,
		_lastShotTime = nil,
		_pauseUntil = -math.huge,
		_flickPending = false,
		_pressReadyAt = -math.huge,
		_rollFrom = math.huge,
		_stream = nil,
		_spinReadyAt = -math.huge,
		_rollEnd = -math.huge,
		_lockUntil = -math.huge,
		_rollsLeft = 0,
		_burstCount = 0,
		_burstLast = nil,
		_chargerRelease = BotMath.Uniform(rng, WEAPONS.ChargerRelease),
		_splatlingRelease = BotMath.Uniform(rng, WEAPONS.SplatlingRelease),
		_rng = rng,
		_magazine = false,
		_ammo = 0,
		_magSize = 0,
		_reloadSeq = 0,
		_reloadTryAt = -math.huge,
	}
end

--[[
	Forgets the local trigger state (death, respawn, a special or super jump took the body, a new
	weapon): the server resets its archetype state in those cases, so nothing is sent.
]]
function BotWeapon.Reset(weapon: Weapon)
	weapon._held = false
	weapon._chargeStart = nil
	weapon._flickPending = false
	weapon._rollFrom = math.huge
	weapon._stream = nil
	weapon._rollEnd = -math.huge
	weapon._lockUntil = -math.huge
	weapon._rollsLeft = 0
	weapon._burstCount = 0
	weapon._pauseUntil = -math.huge
	weapon._wantAt = -math.huge
end

-- The equipped weapon's definition (cached per weapon id); nil when nothing is equipped.
function BotWeapon.Definition(weapon: Weapon): WeaponDefinition?
	local loadout = weapon._ports.GetLoadout(weapon.Id)
	local weaponId = if loadout ~= nil then loadout.WeaponId else nil
	if weaponId ~= weapon._weaponId then
		weapon._weaponId = weaponId
		weapon._definition = if weaponId ~= nil then WeaponData.Get(weaponId) else nil
		weapon._profile = if weapon._definition ~= nil then BotUse.Profile((weapon._definition :: WeaponDefinition).Id) else nil
		BotWeapon.Reset(weapon)
	end
	return weapon._definition
end

-- Chat 12's bot profile of the equipped weapon (style, preferred range, dodge rule).
function BotWeapon.Profile(weapon: Weapon): BotUse.Profile?
	BotWeapon.Definition(weapon)
	return weapon._profile
end

-- Firing (for the move speed and the facing): a shot left within FiringLinger.
function BotWeapon.IsFiring(weapon: Weapon, now: number): boolean
	return now - weapon.LastShotAt < FRAMEWORK.FiringLinger
end

-- The body faces the aim this long after a shot (Framework.FireFacingTime).
function BotWeapon.IsFacingAim(weapon: Weapon, now: number): boolean
	return now - weapon.LastShotAt < FRAMEWORK.FireFacingTime
end

function BotWeapon.IsHeld(weapon: Weapon): boolean
	return weapon._held
end

-- Publishes the upper-body aim (throttled; accepted shots update it as well).
function BotWeapon.PublishAim(weapon: Weapon, now: number, yaw: number, pitch: number)
	if now - weapon._aimSentAt < AIM.SetAimInterval then
		return
	end
	if math.abs(BotMath.AngleDiff(weapon._aimYaw, yaw)) < AIM.SetAimMinDelta and math.abs(weapon._aimPitch - pitch) < AIM.SetAimMinDelta then
		return
	end
	weapon._aimSentAt = now
	weapon._aimYaw = yaw
	weapon._aimPitch = pitch
	weapon._ports.SetAim(weapon.Id, yaw, pitch)
end

--[[
	The launch direction for a shot along the actual aim (yaw, pitch) at `aimPoint`, from `origin`.
]]
function BotWeapon.SolveDirection(definition: WeaponDefinition, origin: Vector3, aimDirection: Vector3, aimPoint: Vector3): Vector3
	local direction = ShotMath.Converge(origin, aimPoint, aimDirection)
	local projectile = definition.Projectile
	if projectile ~= nil and projectile.BallisticSolve then
		direction = Ballistics.CorrectDirection(origin, direction, aimPoint, projectile.Speed, projectile, definition.Range)
	end
	return direction
end

--------------------------------------------------------------------------------------------------
-- Requests
--------------------------------------------------------------------------------------------------

local function countReject(weapon: Weapon, what: string, reason: string?)
	local stats = weapon.Stats
	stats.Rejected += 1
	local key = what .. ":" .. (reason or "Unknown")
	stats.Reasons[key] = (stats.Reasons[key] or 0) + 1
end

local function sendAction(weapon: Weapon, definition: WeaponDefinition, action: string, serverNow: number): boolean
	weapon._actionSeq += 1
	local ok, reason = weapon._ports.SubmitAction(weapon.Id, BotUse.Action(definition.Id, weapon._actionSeq, action :: any, serverNow))
	if not ok then
		countReject(weapon, action, reason)
	end
	return ok
end

local function press(weapon: Weapon, definition: WeaponDefinition, serverNow: number): boolean
	if not sendAction(weapon, definition, "BeginPrimary", serverNow) then
		return false
	end
	weapon._held = true
	weapon._pressTime = serverNow
	weapon.Stats.Presses += 1
	return true
end

local function release(weapon: Weapon, definition: WeaponDefinition, serverNow: number)
	if not weapon._held then
		return
	end
	weapon._held = false
	weapon._chargeStart = nil
	weapon._flickPending = false
	weapon._rollFrom = math.huge
	sendAction(weapon, definition, "EndPrimary", serverNow)
end

--[[
	Wave H (Chat 32): reads the active magazine (ammo, size, slot through the GetAmmo port) into
	weapon._magazine / _ammo and returns the active slot (1 without the port).
]]
local function readMagazine(weapon: Weapon): number
	local getAmmo = weapon._ports.GetAmmo
	if getAmmo == nil then
		weapon._magazine = false
		weapon._ammo = 0
		weapon._magSize = 0
		return 1
	end
	local ammo, size, slot = getAmmo(weapon.Id)
	weapon._magazine = size > 0
	weapon._ammo = ammo
	weapon._magSize = size
	return slot
end

-- Wave H: a RequestReload of the active magazine (at most every Weapons.ReloadRetry); true when accepted.
local function tryReload(weapon: Weapon, slot: number, now: number, serverNow: number): boolean
	local submit = weapon._ports.SubmitReload
	if submit == nil or now < weapon._reloadTryAt then
		return false
	end
	weapon._reloadTryAt = now + WEAPONS.ReloadRetry
	local getSeq = weapon._ports.GetReloadSequence
	weapon._reloadSeq = math.max(weapon._reloadSeq, if getSeq ~= nil then getSeq(weapon.Id) else 0) + 1
	local ok, reason = submit(weapon.Id, { Seq = weapon._reloadSeq, Slot = slot, ClientTime = serverNow })
	if ok then
		weapon.Stats.Reloads += 1
		return true
	end
	countReject(weapon, "Reload", reason)
	return false
end

-- One fire request; true when accepted. A rejection drops the local trigger state (the server's
-- view differs: it is rebuilt from the next press).
local function submitShot(
	weapon: Weapon,
	definition: WeaponDefinition,
	now: number,
	clientTime: number,
	origin: Vector3,
	direction: Vector3,
	charge: number?,
	variant: string?
): boolean
	local ports = weapon._ports
	weapon._seq = math.max(weapon._seq, ports.GetFireSequence(weapon.Id)) + 1
	local ok, reason = ports.SubmitFire(weapon.Id, BotUse.Fire(definition.Id, weapon._seq, origin, direction, clientTime, charge, variant))
	if not ok then
		countReject(weapon, "Fire", reason)
		return false
	end
	weapon.Stats.Shots += 1
	weapon.LastShotAt = now
	if weapon._magazine then
		weapon._ammo -= 1
	end
	return true
end

--[[
	Shots at the cadence (FireInterval from the moment the cooldown crossed zero; at most
	MaxShotsPerFrame per tick). `shoot(clientTime)` returns (sent, accepted): not sent stops without
	touching the cadence, a rejection waits one interval. `spacing(clientTime)` (optional) gives the
	spacing owed after an accepted shot (burst shooters) instead of `interval`.
]]
local function cadence(
	weapon: Weapon,
	serverNow: number,
	interval: number,
	shoot: (clientTime: number) -> (boolean, boolean),
	spacing: ((clientTime: number) -> number)?
): number
	local fired = 0
	for _ = 1, FRAMEWORK.MaxShotsPerFrame do
		if serverNow < weapon._nextShotTime then
			break
		end
		local clientTime = if serverNow - weapon._nextShotTime > interval then serverNow else weapon._nextShotTime
		local sent, accepted = shoot(clientTime)
		if not sent then
			break
		end
		if not accepted then
			weapon._nextShotTime = serverNow + interval
			break
		end
		weapon._nextShotTime = clientTime + (if spacing ~= nil then spacing(clientTime) else interval)
		fired += 1
	end
	return fired
end

--------------------------------------------------------------------------------------------------
-- Styles
--------------------------------------------------------------------------------------------------

local function stepAuto(weapon: Weapon, definition: WeaponDefinition, profile: BotUse.Profile, now: number, serverNow: number, command: Command, canFire: boolean)
	local out = weapon.Output
	local ports = weapon._ports
	local dualies = profile.CanDodge and definition.Dualies ~= nil
	if dualies then
		local params = DualiesRules.Params(definition)
		-- The server refills the rolls once the trigger is up and the lock is over.
		if not weapon._held and serverNow >= weapon._lockUntil then
			weapon._rollsLeft = params.MaxRolls
		end
		local dodge = command.Dodge
		if
			dodge ~= nil
			and weapon._held
			and canFire
			and command.Grounded
			and serverNow >= weapon._rollEnd
			and weapon._rollsLeft > 0
			and ports.GetInk(weapon.Id) >= params.RollInkCost
		then
			local flat = Vector3.new(dodge.X, 0, dodge.Z)
			if flat.Magnitude > 1e-3 then
				flat = flat.Unit
				weapon._dodgeSeq += 1
				local ok, reason = ports.SubmitDodgeRoll(weapon.Id, BotUse.Dodge(weapon._dodgeSeq, flat, serverNow))
				if ok then
					weapon._rollsLeft -= 1
					weapon._rollEnd, weapon._lockUntil = DualiesRules.RollTimes(serverNow, definition)
					out.Roll = flat
					out.RollDistance = params.RollDistance
					out.RollDuration = params.RollDuration
					weapon.Stats.Rolls += 1
				else
					countReject(weapon, "Dodge", reason)
					if reason == "NoRolls" then
						weapon._rollsLeft = 0
					end
				end
			end
		end
		out.MoveLocked = serverNow < weapon._lockUntil
	end
	if not (command.Fire and canFire) then
		return
	end
	if profile.StreamsActions and not weapon._held then
		if not press(weapon, definition, serverNow) then
			return
		end
	end
	if dualies then
		if serverNow < weapon._rollEnd then
			return -- shots inside a roll are rejected ("Rolling")
		end
		weapon._nextShotTime = math.max(weapon._nextShotTime, weapon._rollEnd)
	end
	local aimDirection = BotMath.DirectionOf(command.Yaw, command.Pitch)
	-- Burst shooters: the same burst grouping as the client and the server (ShooterRules).
	local burstSpacing = if ShooterRules.Burst(definition) ~= nil
		then function(clientTime: number): number
			weapon._burstCount = ShooterRules.BurstCount(definition, weapon._burstCount, weapon._burstLast, clientTime)
			weapon._burstLast = clientTime
			return ShooterRules.SpacingAfter(definition, weapon._burstCount)
		end
		else nil
	local semiAuto = ShooterRules.SemiAuto(definition)
	local interval = if semiAuto then math.max(definition.FireInterval, WEAPONS.SemiAutoClick) else definition.FireInterval
	cadence(weapon, serverNow, interval, function(clientTime: number): (boolean, boolean)
		-- Wave H: a magazine weapon needs a round (the tank only pays reloads).
		if weapon._magazine then
			if weapon._ammo < 1 then
				return false, false
			end
		elseif ports.GetInk(weapon.Id) < definition.InkCost then
			return false, false
		end
		local origin = ports.GetMuzzle(weapon.Id, aimDirection)
		if origin == nil then
			return false, false
		end
		local direction = BotWeapon.SolveDirection(definition, origin, aimDirection, command.AimPoint)
		-- Wave H: a semi-auto shot is a click (the server holds it to one shot per press).
		if semiAuto and not sendAction(weapon, definition, "BeginPrimary", clientTime) then
			return true, false
		end
		local accepted = submitShot(weapon, definition, now, clientTime, origin, direction, nil, nil)
		if semiAuto then
			sendAction(weapon, definition, "EndPrimary", clientTime)
		end
		return true, accepted
	end, burstSpacing)
end

local function stepLob(weapon: Weapon, definition: WeaponDefinition, now: number, serverNow: number, command: Command, canFire: boolean)
	if not (command.Fire and canFire) then
		return
	end
	local ports = weapon._ports
	local aimDirection = BotMath.DirectionOf(command.Yaw, command.Pitch)
	cadence(weapon, serverNow, definition.FireInterval, function(clientTime: number): (boolean, boolean)
		if ports.GetInk(weapon.Id) < definition.InkCost then
			return false, false
		end
		local origin = ports.GetMuzzle(weapon.Id, aimDirection)
		if origin == nil then
			return false, false
		end
		local direction, charge = BotUse.SlosherAim(definition.Id, origin, command.AimPoint)
		return true, submitShot(weapon, definition, now, clientTime, origin, direction, charge, nil)
	end)
end

local function stepCharge(weapon: Weapon, definition: WeaponDefinition, now: number, serverNow: number, command: Command, canFire: boolean)
	local out = weapon.Output
	local ports = weapon._ports
	local params = ChargerRules.Params(definition)
	if not weapon._held then
		-- Wave H: a magazine sniper charges with a round in the magazine; others with the start ink.
		local loaded = if weapon._magazine
			then weapon._ammo >= 1
			else ports.GetInk(weapon.Id) >= definition.InkCost * params.StartInkFraction
		if command.Hold and canFire and serverNow >= weapon._pauseUntil and loaded then
			if press(weapon, definition, serverNow) then
				-- The server's clock: max(press, last shot + FireInterval).
				local last = weapon._lastShotTime
				weapon._chargeStart = if last ~= nil then math.max(serverNow, last + definition.FireInterval) else serverNow
			end
		end
		return
	end
	local start = weapon._chargeStart
	if start == nil then
		return
	end
	local charge = ChargerRules.ChargeAt(definition, math.max(0, serverNow - start))
	out.MoveSpeed = ChargerRules.MoveSpeed(definition, charge)
	local target = if command.Painting then WEAPONS.ChargerPaintCharge else weapon._chargerRelease
	if not (command.Fire and canFire) or serverNow < start or charge < math.min(target, 1) - 1e-6 then
		return
	end
	local shotCharge = math.clamp(charge, params.MinCharge, 1)
	if weapon._magazine then
		if weapon._ammo < 1 then
			return
		end
	elseif ports.GetInk(weapon.Id) < ChargerRules.InkCost(definition, shotCharge) then
		return
	end
	local aimDirection = BotMath.DirectionOf(command.Yaw, command.Pitch)
	local origin = ports.GetMuzzle(weapon.Id, aimDirection)
	if origin == nil then
		return
	end
	local direction = ShotMath.Converge(origin, command.AimPoint, aimDirection)
	if submitShot(weapon, definition, now, serverNow, origin, direction, shotCharge, nil) then
		weapon._lastShotTime = serverNow
		weapon.Stats.Charged += 1
		if command.Painting then
			weapon._pauseUntil = serverNow + BotMath.Uniform(weapon._rng, WEAPONS.ChargerPaintPause)
		end
	end
	release(weapon, definition, serverNow)
end

local function stepSpin(weapon: Weapon, definition: WeaponDefinition, profile: BotUse.Profile, now: number, serverNow: number, command: Command, canFire: boolean)
	local out = weapon.Output
	local ports = weapon._ports
	local params = SplatlingRules.Params(definition)
	local stream = weapon._stream
	if stream ~= nil and (stream.Shots >= stream.MaxShots or serverNow > stream.End + params.StreamTolerance) then
		weapon._stream = nil
		stream = nil
	end
	if stream ~= nil then
		-- Streaming: the remaining shots along the actual aim while the brain still wants them.
		out.Streaming = true
		out.MoveSpeed = definition.MoveSpeedFiring
		if not ((command.Hold or command.Fire) and canFire) then
			return
		end
		local current = stream :: Stream
		local aimDirection = BotMath.DirectionOf(command.Yaw, command.Pitch)
		cadence(weapon, serverNow, definition.FireInterval, function(clientTime: number): (boolean, boolean)
			if current.Shots >= current.MaxShots or clientTime > current.End + params.StreamTolerance then
				return false, false
			end
			if ports.GetInk(weapon.Id) < definition.InkCost then
				return false, false
			end
			local origin = ports.GetMuzzle(weapon.Id, aimDirection)
			if origin == nil then
				return false, false
			end
			local direction = BotWeapon.SolveDirection(definition, origin, aimDirection, command.AimPoint)
			local accepted = submitShot(weapon, definition, now, clientTime, origin, direction, current.Charge, nil)
			if accepted then
				current.Shots += 1
			else
				weapon._stream = nil
			end
			return true, accepted
		end)
		return
	end
	if not weapon._held then
		if
			command.Hold
			and canFire
			and serverNow >= weapon._pauseUntil
			and serverNow >= weapon._spinReadyAt
			and ports.GetInk(weapon.Id) >= params.StartInk
		then
			if press(weapon, definition, serverNow) then
				weapon._chargeStart = math.max(serverNow, weapon._spinReadyAt)
			end
		end
		return
	end
	local start = weapon._chargeStart
	if start == nil then
		return
	end
	local charge = SplatlingRules.ChargeAt(definition, math.max(0, serverNow - start))
	out.MoveSpeed = SplatlingRules.MoveSpeed(definition, charge)
	local target: number
	if command.Painting then
		target = WEAPONS.SplatlingPaintCharge
	elseif (command.TargetDistance or math.huge) > WEAPONS.SplatlingFarShare * profile.MaxRange then
		target = weapon._splatlingRelease
	else
		target = WEAPONS.SplatlingNearBase + WEAPONS.SplatlingNearScale * weapon._splatlingRelease
	end
	if not (command.Fire and canFire) or serverNow < start or charge < math.min(target, 1) - 1e-6 then
		return
	end
	-- Release: the stream's first shot while the trigger is still held, then EndPrimary.
	local aimDirection = BotMath.DirectionOf(command.Yaw, command.Pitch)
	local origin = ports.GetMuzzle(weapon.Id, aimDirection)
	if origin == nil or ports.GetInk(weapon.Id) < definition.InkCost then
		return
	end
	local direction = BotWeapon.SolveDirection(definition, origin, aimDirection, command.AimPoint)
	if submitShot(weapon, definition, now, serverNow, origin, direction, charge, nil) then
		local opened: Stream = {
			Charge = charge,
			Shots = 1,
			MaxShots = SplatlingRules.MaxShots(definition, charge),
			End = serverNow + SplatlingRules.StreamWindow(definition, charge),
		}
		weapon._stream = opened
		weapon._nextShotTime = serverNow + definition.FireInterval
		weapon._spinReadyAt = opened.End + params.CooldownAfterStream
		weapon.Stats.Charged += 1
		if command.Painting then
			weapon._pauseUntil = opened.End + BotMath.Uniform(weapon._rng, WEAPONS.SplatlingPaintPause)
		end
		out.Streaming = true
	end
	release(weapon, definition, serverNow)
end

local function stepFlick(weapon: Weapon, definition: WeaponDefinition, now: number, serverNow: number, command: Command, canFire: boolean)
	local out = weapon.Output
	local ports = weapon._ports
	local params = RollerRules.Params(definition)
	local afterFlick = definition.FireInterval - params.FlickWindup - params.RollStartFlickCooldown
	if weapon._held and command.Repress and not weapon._flickPending and serverNow >= weapon._pressReadyAt then
		release(weapon, definition, serverNow) -- another flick rather than a roll
	end
	if not weapon._held then
		if command.Hold and canFire and serverNow >= weapon._pressReadyAt then
			if press(weapon, definition, serverNow) then
				-- The server winds a flick up when the press has flick ink; rolling waits for it.
				weapon._flickPending = ports.GetInk(weapon.Id) >= definition.InkCost
				weapon._rollFrom = serverNow + params.FlickWindup + afterFlick
				local last = weapon._lastShotTime
				if last ~= nil then
					weapon._rollFrom = math.max(weapon._rollFrom, last + afterFlick)
				end
			end
		end
		return
	end
	if weapon._flickPending then
		local elapsed = serverNow - weapon._pressTime
		if elapsed > params.FlickWindup + FIRE_BUFFER + params.PressWindowSlack - 0.05 then
			weapon._flickPending = false -- the press window ran out: just roll
		elseif elapsed >= params.FlickWindup + WEAPONS.FlickMargin and canFire and (command.Fire or command.Painting) then
			weapon._flickPending = false
			local direction = BotMath.DirectionOf(command.Yaw, command.Pitch)
			local variant = if command.Grounded then "Flick" else "FlickVertical"
			local origin = BotUse.FlickOrigin(definition.Id, command.Feet, direction)
			if submitShot(weapon, definition, now, serverNow, origin, direction, nil, variant) then
				weapon._lastShotTime = serverNow
				weapon._pressReadyAt = serverNow + definition.FireInterval - params.FlickWindup
				weapon._rollFrom = serverNow + afterFlick
				weapon.Stats.Flicks += 1
			end
		end
	end
	local rolling = serverNow >= weapon._rollFrom and command.Grounded and canFire
	out.Rolling = rolling
	out.MoveSpeed = if rolling
		then (definition.Roller :: any).MoveSpeedRolling
		else definition.MoveSpeedFiring * (definition.Roller :: any).MoveSpeedWindupScale
end

--------------------------------------------------------------------------------------------------
-- Step
--------------------------------------------------------------------------------------------------

--[[
	One tick of the trigger. `serverNow` is Workspace:GetServerTimeNow(); `canFire` = the body may
	shoot (kid form confirmed by the server, emerge delay over, controls free). Returns the Output
	(reused table): the body's firing speed, a dodge roll to perform, whether the trigger is held.
]]
function BotWeapon.Step(weapon: Weapon, now: number, serverNow: number, command: Command, canFire: boolean): Output
	local out = weapon.Output
	out.Held = false
	out.MoveSpeed = nil
	out.MoveLocked = false
	out.Roll = nil
	out.Rolling = false
	out.Streaming = false
	local definition = BotWeapon.Definition(weapon)
	local profile = weapon._profile
	if definition == nil or profile == nil then
		return out
	end
	if command.Hold or command.Fire then
		weapon._wantAt = now
	end
	-- Wave H (Chat 32): no shot while the magazine reloads or is empty (an empty one reloads now; an idle
	-- bot also tops up a magazine below TacticalReload).
	local slot = readMagazine(weapon)
	if weapon._magazine then
		local reloading = weapon._ports.IsReloading ~= nil and (weapon._ports.IsReloading :: (number) -> boolean)(weapon.Id)
		if reloading then
			canFire = false
		elseif weapon._ammo < 1 then
			tryReload(weapon, slot, now, serverNow)
			canFire = false
		elseif not (command.Fire or command.Hold) and not weapon._held and weapon._ammo < weapon._magSize * WEAPONS.TacticalReload then
			tryReload(weapon, slot, now, serverNow)
		end
	end
	local style = profile.Style
	if style == "Charge" then
		stepCharge(weapon, definition, now, serverNow, command, canFire)
	elseif style == "Spin" then
		stepSpin(weapon, definition, profile, now, serverNow, command, canFire)
	elseif style == "Flick" then
		stepFlick(weapon, definition, now, serverNow, command, canFire)
	elseif style == "Lob" then
		stepLob(weapon, definition, now, serverNow, command, canFire)
	else
		stepAuto(weapon, definition, profile, now, serverNow, command, canFire)
	end
	-- Let go once the brain stopped asking (or the body cannot fire) for a moment.
	if weapon._held and now - weapon._wantAt > WEAPONS.ReleaseGrace then
		release(weapon, definition, serverNow)
	end
	out.Held = weapon._held
	if out.MoveSpeed == nil and (weapon._held or BotWeapon.IsFiring(weapon, now)) then
		out.MoveSpeed = definition.MoveSpeedFiring
	end
	return out
end

return table.freeze(BotWeapon)
