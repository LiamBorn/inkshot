--!strict
--[[
	WeaponService/Melee — Quick Melee on the server (GameplayNew melee, 2026-10-14; rules in Shared/Weapons/MeleeMath,
	numbers in Shared/Config/MeleeConfig, records in reference/gameplay_new_live/melee/CHANGES.md). WeaponService wires
	it: the RequestMelee remote (Net's validator drops a malformed payload as Net.Schema before it gets here), the
	Heartbeat (Step), CombatantRemoving (Remove) and the dependencies below.

	Submit(combatantId, player, request): the shape (Malformed, Weapon.Malformed) -> the combatant -> clock skew (ClockSkew,
	Weapon.ClockSkew; before the Seq, so it never commits one) -> Seq (stream "Melee": Duplicate / SequenceJump, reported
	Weapon.Sequence) -> MeleeMath.judge: MeleeConfig.Enabled, the controls
	lock, an alive kid in a CanFire state, the cooldown since the last accepted start (Cooldown, reported Weapon.FireRate:
	a lag artefact class, never promoted) -> accepted: Publish (the record attribute MeleeAt = the latency-bounded start,
	so other clients play the swing) and a pending strike at start + WindUp (MeleeMath.timing: the shots' W2 / W7 bounds).
	Step(time) lands each due strike: the attacker must still be an alive kid able to fire with the controls unlocked;
	  * apexes: its newest chest and that chest carried along its observed velocity for the shots' origin lead (capped at
	    OriginLeadMaxDistance, never through a wall): the server's copy of a moving client trails it;
	  * directions: the request's aim and the relayed aim (AimRelay), when there is one;
	  * targets: every other combatant TeamService:CanDamage lets it hit (never a teammate), alive in the hit history
	    rewound by the shots' view delay (FireValidator.ViewDelay through MeleeMath.timing);
	  * MeleeMath.pick with Range + Server.RangeSlack and HalfAngle + Server.AngleSlack; a wall between drops a target.
	Each hit goes through ApplyDamage (ProjectileService:ApplyDamage -> DamageService) as a weapon hit: SourceKind
	"Weapon", WeaponId "Melee", Tags { "Melee" }, Amount = Damage, SourcePosition = the attacker's chest. CombatFeedback
	(the hit marker), splats, assists, the kill feed, points, quests and bots follow from the existing pipeline.
	Bots never swing today; Submit with player nil works (no latency: the swing starts now, victims are not rewound).
	Owner: GameplayNew melee session.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig)
local MeleeMath = require(ReplicatedStorage.Shared.Weapons.MeleeMath)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local FireValidator = require(script.Parent.FireValidator)

local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon

export type Sample = { Feet: Vector3, Height: number, Alive: boolean }

export type Deps = {
	Now: () -> number,
	Exists: (combatantId: number) -> boolean,
	GetState: (combatantId: number) -> number,
	GetInfo: (stateId: number) -> { Form: string, CanFire: boolean },
	GetRootPart: (combatantId: number) -> BasePart?,
	GetCombatantIds: () -> { number },
	GetHistorySample: (combatantId: number, time: number) -> Sample?,
	GetObservedVelocity: (combatantId: number, time: number, span: number) -> Vector3?,
	IsLineBlocked: (from: Vector3, to: Vector3) -> boolean,
	CanDamage: (attackerId: number, victimId: number) -> boolean,
	ApplyDamage: (request: Combat.DamageRequest) -> Combat.DamageResult?,
	GetAim: (combatantId: number) -> (number?, number?),
	ControlsLocked: () -> boolean,
	CheckSequence: (combatantId: number, seq: number) -> (boolean, string?),
	TimingAllowance: (player: Player) -> number,
	RewindAllowance: (player: Player) -> number,
	OriginLead: (player: Player) -> number,
	Report: (player: Player?, category: string, severity: "Info" | "Low" | "Medium" | "High", detail: string) -> (),
	Publish: (combatantId: number, startedAt: number) -> (),
	Log: ((message: string) -> ())?,
}

export type Request = { Seq: number, ClientTime: number, Direction: Vector3 }

type Swing = {
	CombatantId: number,
	Player: Player?,
	Start: number,
	StrikeAt: number,
	ViewDelay: number,
	Direction: Vector3,
}

export type Stats = {
	Accepted: number,
	Strikes: number,
	Hits: number,
	Kills: number,
	Rejected: { [string]: number },
}

export type Melee = {
	Submit: (self: Melee, combatantId: number, player: Player?, request: any) -> (boolean, string?),
	Step: (self: Melee, time: number?) -> number,
	Remove: (self: Melee, combatantId: number) -> (),
	GetLastStart: (self: Melee, combatantId: number) -> number?,
	GetPending: (self: Melee) -> number,
	GetStats: (self: Melee) -> Stats,
	ResetStats: (self: Melee) -> (),
}

local Melee = {}

local function freshStats(): Stats
	return { Accepted = 0, Strikes = 0, Hits = 0, Kills = 0, Rejected = {} }
end

function Melee.new(deps: Deps): Melee
	local lastStart: { [number]: number } = {}
	local pending: { Swing } = {}
	local stats = freshStats()

	local function reject(reason: string): (boolean, string?)
		stats.Rejected[reason] = (stats.Rejected[reason] or 0) + 1
		return false, reason
	end

	-- A root, kid form and a CanFire state (MeleeMath.judge's body rules, again at the strike).
	local function canSwing(combatantId: number): boolean
		local info = deps.GetInfo(deps.GetState(combatantId))
		return deps.GetRootPart(combatantId) ~= nil and info.CanFire and info.Form == "Kid"
	end

	local self = {} :: any

	function self.Submit(_self: Melee, combatantId: number, player: Player?, request: any): (boolean, string?)
		if type(request) ~= "table" or type(request.Seq) ~= "number" or type(request.ClientTime) ~= "number" or typeof(request.Direction) ~= "Vector3" then
			deps.Report(player, "Weapon.Malformed", "Medium", "melee request")
			return reject("Malformed")
		end
		local direction = request.Direction :: Vector3
		local length = direction.Magnitude
		if not (length > 1e-3 and length < math.huge) then
			deps.Report(player, "Weapon.Malformed", "Medium", "melee direction")
			return reject("Malformed")
		end
		if not deps.Exists(combatantId) then
			return reject("NoCombatant")
		end
		-- the clock before the sequence: a request refused for its clock never commits its Seq (RemoteFuzz's templates)
		local time = deps.Now()
		local clockOk = FireValidator.CheckClock(request.ClientTime, time)
		if not clockOk then
			deps.Report(player, "Weapon.ClockSkew", "Low", string.format("melee ClientTime off by %.3f s", request.ClientTime - time))
			return reject("ClockSkew")
		end
		local sequenceOk, sequenceReason = deps.CheckSequence(combatantId, request.Seq)
		if not sequenceOk then
			local reason = sequenceReason or "Sequence"
			deps.Report(player, "Weapon.Sequence", if reason == "Duplicate" then "Low" else "Medium", string.format("melee Seq %s (%s)", tostring(request.Seq), reason))
			return reject(reason)
		end
		local timingAllowance = if player ~= nil then deps.TimingAllowance(player) else 0
		local rewindAllowance = if player ~= nil then deps.RewindAllowance(player) else 0
		local interpolation = if player ~= nil then VALIDATION.InterpolationDelay else 0
		local start, strikeAt, viewDelay = MeleeMath.timing(
			request.ClientTime,
			time,
			timingAllowance,
			rewindAllowance,
			MeleeConfig.WindUp,
			interpolation,
			FireValidator.DefaultLimits.MaxLagCompensation
		)
		local info = deps.GetInfo(deps.GetState(combatantId))
		local ok, reason = MeleeMath.judge({
			Enabled = MeleeConfig.Enabled(),
			ControlsLocked = deps.ControlsLocked(),
			HasRoot = deps.GetRootPart(combatantId) ~= nil,
			Kid = info.Form == "Kid",
			CanFire = info.CanFire,
			Start = start,
			LastStart = lastStart[combatantId] or -math.huge,
			Cooldown = MeleeConfig.Cooldown,
			CooldownSlack = ValidationConfig.Melee.CooldownSlack,
		})
		if not ok then
			if reason == "Cooldown" then
				deps.Report(player, "Weapon.FireRate", "Low", string.format("melee %.2f s after the last swing", start - (lastStart[combatantId] or start)))
			end
			return reject(reason or "Invalid")
		end
		lastStart[combatantId] = start
		stats.Accepted += 1
		table.insert(pending, {
			CombatantId = combatantId,
			Player = player,
			Start = start,
			StrikeAt = strikeAt,
			ViewDelay = viewDelay,
			Direction = direction.Unit,
		})
		deps.Publish(combatantId, start)
		return true, nil
	end

	local function strike(swing: Swing, time: number)
		local id = swing.CombatantId
		if not deps.Exists(id) or deps.ControlsLocked() or not canSwing(id) then
			stats.Rejected.Interrupted = (stats.Rejected.Interrupted or 0) + 1
			return
		end
		local root = deps.GetRootPart(id) :: BasePart
		local chest = ShotMath.GetChest(ShotMath.GetFeet(root.Position))
		local apexes = { chest }
		local player = swing.Player
		if player ~= nil then
			local lead = deps.OriginLead(player :: Player)
			local velocity = deps.GetObservedVelocity(id, time, VALIDATION.OriginLeadVelocitySpan)
			if lead > 0 and velocity ~= nil and velocity.Magnitude > 1e-3 and velocity.Magnitude == velocity.Magnitude then
				local carry = math.min(velocity.Magnitude * lead, VALIDATION.OriginLeadMaxDistance)
				local ahead = chest + velocity.Unit * carry
				if carry > 0.05 and not deps.IsLineBlocked(chest, ahead) then
					table.insert(apexes, ahead)
				end
			end
		end
		local directions = { swing.Direction }
		local yaw, pitch = deps.GetAim(id)
		if type(yaw) == "number" and type(pitch) == "number" and yaw == yaw and pitch == pitch then
			table.insert(directions, Spread.FromYawPitch(yaw, pitch))
		end
		local seenAt = time - swing.ViewDelay
		local targets: { MeleeMath.Target } = {}
		for _, otherId in deps.GetCombatantIds() do
			if otherId ~= id then
				local sample = deps.GetHistorySample(otherId, seenAt)
				if sample ~= nil and sample.Alive then
					local okHostile, hostile = pcall(deps.CanDamage, id, otherId)
					if okHostile and hostile == true then
						table.insert(targets, { CombatantId = otherId, Feet = sample.Feet, Height = sample.Height })
					end
				end
			end
		end
		stats.Strikes += 1
		local hits = MeleeMath.pick(apexes, directions, targets, {
			Range = MeleeConfig.Range + ValidationConfig.Melee.RangeSlack,
			HalfAngle = MeleeConfig.HalfAngle + ValidationConfig.Melee.AngleSlack,
			MaxTargets = MeleeConfig.MaxTargets,
		}, deps.IsLineBlocked)
		for _, hit in hits do
			local request: Combat.DamageRequest = {
				VictimId = hit.CombatantId,
				AttackerId = id,
				Amount = MeleeConfig.Damage,
				SourceKind = "Weapon",
				WeaponId = MeleeConfig.WeaponId,
				SourcePosition = chest,
				Tags = table.clone(MeleeConfig.Tags),
			}
			local okApply, result = pcall(deps.ApplyDamage, request)
			if not okApply then
				if deps.Log ~= nil then
					deps.Log(string.format("melee damage failed for %d -> %d: %s", id, hit.CombatantId, tostring(result)))
				end
			elseif result ~= nil then
				if (result :: any).Applied ~= nil and (result :: any).Applied > 0 then
					stats.Hits += 1
				end
				if (result :: any).Killed == true then
					stats.Kills += 1
				end
			end
		end
	end

	function self.Step(_self: Melee, at: number?): number
		if #pending == 0 then
			return 0
		end
		local time = at or deps.Now()
		local landed = 0
		local index = 1
		while index <= #pending do
			local swing = pending[index]
			if time >= swing.StrikeAt then
				table.remove(pending, index)
				landed += 1
				local ok, problem = pcall(strike, swing, time)
				if not ok and deps.Log ~= nil then
					deps.Log(string.format("melee strike failed for %d: %s", swing.CombatantId, tostring(problem)))
				end
			else
				index += 1
			end
		end
		return landed
	end

	function self.Remove(_self: Melee, combatantId: number)
		lastStart[combatantId] = nil
		for index = #pending, 1, -1 do
			if pending[index].CombatantId == combatantId then
				table.remove(pending, index)
			end
		end
	end

	function self.GetLastStart(_self: Melee, combatantId: number): number?
		return lastStart[combatantId]
	end

	function self.GetPending(_self: Melee): number
		return #pending
	end

	function self.GetStats(_self: Melee): Stats
		local copy = table.clone(stats)
		copy.Rejected = table.clone(stats.Rejected)
		return copy
	end

	function self.ResetStats(_self: Melee)
		stats = freshStats()
	end

	return self :: Melee
end

return table.freeze(Melee)
