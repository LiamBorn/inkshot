--!strict
--[[
	FakeServer — a WeaponTypes.ServerContext stand-in for the Chat 12 behaviour specs (Edit mode):
	records projectiles, hitscans, damage, paint and telegraphs; states, ink, targets, line of sight and
	the ground are controllable.

		local fake = FakeServer.new()
		local runtime = FakeServer.Runtime(fake, behaviour, "InkAK" | definition)   -- id or ArchetypeFixtures table
		local shot = FakeServer.Shot(fake, runtime, request)      -- a ValidatedShot for Resolve
		fake.Spawned / .Damage / .Paint / .Telegraphs / .Hitscans / .States / .Ink / .Targets
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

local FakeServer = {}

FakeServer.SHOOTER = 5
FakeServer.PAINT_OWNER = 1

function FakeServer.new(): any
	local fake: any = {
		Now = 100,
		States = { [FakeServer.SHOOTER] = CharacterState.Id.KidGround },
		Ink = { [FakeServer.SHOOTER] = 100 },
		Roots = {},
		Aims = {},
		Spawned = {},
		Hitscans = {},
		HitscanResult = nil,
		Damage = {},
		Paint = {},
		Telegraphs = {},
		StateChanges = {},
		Targets = {},
		Blocked = false,
		Ground = true,
		GroundY = 0,
	}
	fake.Roots[FakeServer.SHOOTER] = {
		Position = Vector3.new(0, 3, 0),
		CFrame = CFrame.lookAt(Vector3.new(0, 3, 0), Vector3.new(0, 3, -1)),
		AssemblyLinearVelocity = Vector3.zero,
	}
	fake.Projectiles = {
		Spawn = function(_self: any, spec: any): number
			table.insert(fake.Spawned, spec)
			return #fake.Spawned
		end,
		Hitscan = function(_self: any, ownerId: number, origin: Vector3, direction: Vector3, maxDistance: number, radius: number, viewDelay: number?)
			table.insert(fake.Hitscans, {
				OwnerId = ownerId,
				Origin = origin,
				Direction = direction,
				MaxDistance = maxDistance,
				Radius = radius,
				ViewDelay = viewDelay,
			})
			return fake.HitscanResult
		end,
		IsLineBlocked = function(_self: any)
			return fake.Blocked
		end,
	}
	fake.Context = {
		Now = function(): number
			return fake.Now
		end,
		Projectiles = fake.Projectiles,
		ApplyDamage = function(request: any): any
			table.insert(fake.Damage, request)
			return { Applied = request.Amount, Blocked = false, Killed = false, VictimHealth = 100 - request.Amount }
		end,
		GetPosition = function(id: number): Vector3?
			local root = fake.Roots[id]
			return if root ~= nil then root.Position else nil
		end,
		GetRootPart = function(id: number): any
			return fake.Roots[id]
		end,
		GetState = function(id: number): number
			return fake.States[id] or CharacterState.Id.None
		end,
		SetState = function(id: number, state: number, reason: string): boolean
			local current = fake.States[id] or CharacterState.Id.None
			if current ~= state and not CharacterState.CanTransition(current, state) then
				return false
			end
			fake.States[id] = state
			table.insert(fake.StateChanges, { Id = id, State = state, Reason = reason, Time = fake.Now })
			return true
		end,
		GetPaintOwnerId = function(_id: number): number
			return FakeServer.PAINT_OWNER
		end,
		GetInk = function(id: number): number
			return fake.Ink[id] or 0
		end,
		ConsumeInk = function(id: number, amount: number): boolean
			local ink = fake.Ink[id] or 0
			if ink < amount then
				return false
			end
			fake.Ink[id] = ink - amount
			return true
		end,
		Paint = function(source: any, splat: any): number
			table.insert(fake.Paint, { Source = source, Splat = splat, Time = fake.Now })
			return 10
		end,
		Cast = function(origin: Vector3, displacement: Vector3): any
			if not fake.Ground or displacement.Y >= 0 then
				return nil
			end
			local y = fake.GroundY
			if origin.Y < y or origin.Y + displacement.Y > y then
				return nil
			end
			local fraction = (origin.Y - y) / -displacement.Y
			return { Position = Vector3.new(origin.X, y, origin.Z), Normal = Vector3.yAxis, Instance = nil, Fraction = fraction }
		end,
		IsLineBlocked = function(_from: Vector3, _to: Vector3): boolean
			return fake.Blocked
		end,
		GetTargets = function(_ownerId: number, center: Vector3, reach: number, _time: number): { any }
			local list = {}
			for _, target in fake.Targets do
				if math.abs(target.Feet.X - center.X) <= reach and math.abs(target.Feet.Z - center.Z) <= reach then
					table.insert(list, target)
				end
			end
			return list
		end,
		GetAim = function(id: number): (number?, number?)
			local aim = fake.Aims[id]
			if aim == nil then
				return nil, nil
			end
			return aim.Yaw, aim.Pitch
		end,
		SendTelegraph = function(id: number, payload: any)
			table.insert(fake.Telegraphs, { Id = id, Payload = payload, Time = fake.Now })
		end,
	}
	return fake
end

function FakeServer.Runtime(_fake: any, behaviour: any, weapon: string | { [string]: any }, id: number?): any
	local definition: any = if type(weapon) == "table" then weapon else WeaponData.Require(weapon)
	return {
		CombatantId = id or FakeServer.SHOOTER,
		Loadout = { WeaponId = definition.Id, SubWeaponId = "", SpecialId = "" },
		Definition = definition,
		Behaviour = behaviour,
		ArchetypeState = behaviour.NewState(definition),
	}
end

-- The ValidatedShot WeaponService would hand to Resolve for `request` (no lag, grounded).
function FakeServer.Shot(_fake: any, runtime: any, request: any, overrides: { [string]: any }?): any
	local shot = {
		CombatantId = runtime.CombatantId,
		Player = nil,
		Request = request,
		Definition = runtime.Definition,
		Runtime = runtime,
		Origin = request.Origin,
		Direction = request.Direction.Unit,
		ClientTime = request.ClientTime,
		SpawnTime = request.ClientTime,
		ViewDelay = 0,
		Seed = request.Seed or 12345,
		Grounded = true,
		PaintOwnerId = FakeServer.PAINT_OWNER,
	}
	if overrides ~= nil then
		for key, value in overrides do
			(shot :: any)[key] = value
		end
	end
	return shot
end

-- Builds a server-side view of a client ShotSpec (what the request would carry).
function FakeServer.FromShotSpec(fake: any, runtime: any, spec: any, overrides: { [string]: any }?): any
	local request = {
		Seq = spec.Seq,
		WeaponId = spec.WeaponId,
		Origin = spec.Origin,
		Direction = spec.Direction,
		ClientTime = spec.ClientTime,
		Charge = spec.Charge,
		Variant = spec.Variant,
	}
	local shot = FakeServer.Shot(fake, runtime, request, overrides)
	shot.Seed = spec.Seed
	return shot
end

return FakeServer
