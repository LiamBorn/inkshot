--!strict
--[[
	Showroom.Range.Kit — the grenade (G) and the ability (X) in the Test Range (FinalWeapons PLAN §5f R7, wf-range
	2026-11-04). Client-only, through the match's own pure sims and client visuals, so they fly, bounce, blast and rain
	exactly like a match:
	  * Ink Grenade: ThrowMath (SpawnOrigin, LaunchVelocity: SubWeaponConfig Throw) -> BombSim with
	    BlastMath.BombParams (bounces, the fuse after landing) -> the blast: BlastMath.Damage on each dummy from its
	    VictimPoint (140 -> 40 by distance, full inside 2 studs), the match's impact splat + shake. Drawn by
	    SubSpecialController.BombVisuals (the grenade model, its ink trail, bounce splats).
	  * Tidal Slam: TidalSlamSim (rise, hang, fall; ~0.89 s) drives your feet (GetDriven), then TidalSlamSim.Damage on each
	    dummy (feet to feet: 220 inside 8 studs, the ring to 60 at 16); SpecialVisuals' shockwave.
	  * Ink Tempest: the canister (ThrowMath + BombSim, InkTempestSim.CanisterParams), the cloud at its contact
	    (InkTempestSim.CloudCenter, drifting), DamagePerTick every TickInterval to dummies InColumn; SpecialVisuals'
	    canister, cloud and rain.
	Practice cooldowns (Kit.Cooldowns, not the match's 10 / 20 / 16 s: a range is for trying things out).
	Nothing reaches the server.

	  Kit.new(options) -> Kit     options = { Folder, World (BombSim.World), Field (Dummies field), Ground: number,
	                                          Bounds: { Min, Max }?, GetInk, Now, OnResults?, OnShake?, Act? }
	  kit:Throw(subId, feet, direction, velocity) -> boolean       kit:Ability(specialId, feet, direction, velocity) -> boolean
	  kit:GetDriven() -> Vector3?   kit:Step(dt, now)   kit:Ready(now) -> { Grenade: number, Ability: number }
	  kit:Reset()   kit:Describe()   kit:Destroy()
	Owner: wf-range (FinalWeapons build).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local TidalSlamSim = require(ReplicatedStorage.Shared.Weapons.Specials.TidalSlamSim)
local InkTempestSim = require(ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim)

local Controllers = script.Parent.Parent.Parent.Parent

export type Options = {
	Folder: Instance,
	World: BombSim.World,
	Field: any,
	Ground: number,
	Bounds: { Min: Vector3, Max: Vector3 }?,
	GetInk: () -> Color3,
	Now: () -> number,
	OnResults: ((results: { any }, kind: string) -> ())?, -- the damage results (the meter)
	OnShake: ((amount: number, position: Vector3) -> ())?,
	Act: ((action: string) -> ())?, -- the character's "Throw" / "SpecialLeap" / "SpecialSlam"
}

export type Kit = {
	Throw: (self: Kit, subId: string, feet: Vector3, direction: Vector3, velocity: Vector3) -> boolean,
	Ability: (self: Kit, specialId: string, feet: Vector3, direction: Vector3, velocity: Vector3) -> boolean,
	GetDriven: (self: Kit) -> Vector3?,
	Step: (self: Kit, dt: number, now: number) -> (),
	Ready: (self: Kit, now: number) -> { Grenade: number, Ability: number },
	Reset: (self: Kit) -> (),
	Describe: (self: Kit) -> { [string]: any },
	Destroy: (self: Kit) -> (),
}

local Kit = {}

Kit.FixedStep = 1 / 60 -- the sims' fixed step
Kit.Cooldowns = table.freeze({ Grenade = 1.0, Ability = 2.0 }) -- practice cooldowns (s)
Kit.OwnerId = -1 -- the range's own (never a combatant)

type Bomb = { State: BombSim.State, Params: BombSim.Params, Def: any, Done: boolean }
type Slam = { State: any, Def: any, Leapt: boolean, Slammed: boolean }
type Storm = {
	Id: number,
	Def: any,
	Canister: BombSim.State?,
	Params: BombSim.Params,
	Velocity: Vector3,
	CloudAt: number?,
	Start: Vector3?,
	Direction: Vector3,
	Tick: number,
}

function Kit.new(options: Options): Kit
	local ink = options.GetInk
	local now = options.Now
	local field = options.Field
	local bombs: { Bomb } = {}
	local slam: Slam? = nil
	local storms: { Storm } = {}
	local nextStorm = 0
	local readyAt = { Grenade = -math.huge, Ability = -math.huge }
	local counts = { Grenades = 0, Blasts = 0, Abilities = 0, Ticks = 0 }
	local accumulator = 0
	local destroyed = false

	local folder = Instance.new("Folder")
	folder.Name = "RangeKit"
	folder.Parent = options.Folder

	-- the match's client visuals and ink API (required on first use, like TestFire)
	local renderer: any = nil
	local function getRenderer(): any
		if renderer == nil then
			local ok, module = pcall(function(): any
				return require(Controllers.Parent.Rendering.ProjectileRenderer)
			end)
			renderer = if ok then module else false
		end
		return if renderer ~= false then renderer else nil
	end
	local effects = {
		Carry = function(key: string, position: Vector3, color: Color3, preset: string)
			local r = getRenderer()
			if r ~= nil then
				pcall(r.CarryInk, r, key, position, color, preset)
			end
		end,
		Drop = function(key: string)
			local r = getRenderer()
			if r ~= nil then
				pcall(r.DropInk, r, key)
			end
		end,
		Drip = function(position: Vector3, velocity: Vector3, color: Color3)
			local r = getRenderer()
			if r ~= nil then
				pcall(r.DripInk, r, position, velocity, color)
			end
		end,
		Splat = function(position: Vector3, normal: Vector3, color: Color3, size: number)
			local r = getRenderer()
			if r ~= nil then
				pcall(r.PlayImpact, r, position, normal, color, size)
			end
		end,
		Ring = function(center: Vector3, radius: number, color: Color3)
			local r = getRenderer()
			if r ~= nil then
				pcall(r.PlayInkRing, r, center, radius, color)
			end
		end,
		Spray = function(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?)
			local r = getRenderer()
			if r ~= nil then
				pcall(r.PlayInkSet, r, position, direction, color, set, scale, range)
			end
		end,
	}
	local bombVisuals: any = nil
	local specialVisuals: any = nil
	pcall(function()
		local BombVisuals = require(Controllers.SubSpecialController.BombVisuals) :: any
		bombVisuals = BombVisuals.new(folder, options.World, effects)
	end)
	pcall(function()
		local SpecialVisuals = require(Controllers.SubSpecialController.SpecialVisuals) :: any
		specialVisuals = SpecialVisuals.new(folder, options.World, effects)
	end)

	local self = {} :: Kit

	local function act(action: string)
		local callback = options.Act
		if callback ~= nil then
			pcall(callback, action)
		end
	end

	local function report(results: { any }, kind: string)
		local callback = options.OnResults
		if callback ~= nil and #results > 0 then
			pcall(callback, results, kind)
		end
	end

	local function shakeAt(amount: number, position: Vector3)
		local callback = options.OnShake
		if callback ~= nil then
			pcall(callback, amount, position)
		end
	end

	-- a grenade's blast: the match's damage curve on every dummy, its impact splat and shake
	local function explode(bomb: Bomb, at: Vector3)
		counts.Blasts += 1
		local def = bomb.Def
		local blast = def.Blast
		local results = {}
		for _, dummy in field:List() do
			if dummy.Alive then
				local victim = BlastMath.VictimPoint(dummy.Feet, blast)
				local damage = BlastMath.Damage((victim - at).Magnitude, blast)
				if damage ~= nil and damage > 0 then
					local result = field:Damage(dummy.Id, damage)
					if result ~= nil then
						table.insert(results, result)
					end
				end
			end
		end
		report(results, "Grenade")
		if bombVisuals ~= nil then
			pcall(function()
				bombVisuals:Clear()
			end)
		end
		effects.Splat(at, Vector3.yAxis, ink(), (blast.Radius or 12) * 0.8)
		local camera = def.Camera
		shakeAt(if type(camera) == "table" and type(camera.Shake) == "number" then camera.Shake else 0.6, at)
		pcall(function()
			local audio = require(Controllers.AudioController) :: any
			audio:Play("BombExplode", nil, nil)
		end)
	end

	function self.Throw(_self: Kit, subId: string, feet: Vector3, direction: Vector3, velocity: Vector3): boolean
		local def = (SubWeaponConfig.Subs :: any)[subId]
		local t = now()
		if destroyed or type(def) ~= "table" or type(def.Throw) ~= "table" or t < readyAt.Grenade then
			return false
		end
		readyAt.Grenade = t + Kit.Cooldowns.Grenade
		local origin = ThrowMath.SpawnOrigin(feet, def.Throw)
		local launch = ThrowMath.LaunchVelocity(direction, def.Throw, velocity)
		local params = BlastMath.BombParams(def)
		table.insert(bombs, { State = BombSim.newState(origin, launch), Params = params, Def = def, Done = false })
		counts.Grenades += 1
		if bombVisuals ~= nil then
			pcall(function()
				bombVisuals:SpawnPredicted(Kit.OwnerId, subId, origin, launch, ink(), t)
			end)
		end
		act("Throw")
		return true
	end

	-- Tidal Slam's mover: the hall's floor (and its bounds); nothing above
	local function mover(at: Vector3, displacement: Vector3): any
		local target = at + displacement
		local bounds = options.Bounds
		if bounds ~= nil then
			target = Vector3.new(math.clamp(target.X, bounds.Min.X, bounds.Max.X), target.Y, math.clamp(target.Z, bounds.Min.Z, bounds.Max.Z))
		end
		local grounded = target.Y <= options.Ground
		if grounded then
			target = Vector3.new(target.X, options.Ground, target.Z)
		end
		return { Feet = target, Grounded = grounded, BlockedUp = false, BlockedNormal = if grounded then Vector3.yAxis else nil }
	end

	function self.Ability(_self: Kit, specialId: string, feet: Vector3, direction: Vector3, velocity: Vector3): boolean
		local def = (SpecialConfig.Specials :: any)[specialId]
		local t = now()
		if destroyed or type(def) ~= "table" or t < readyAt.Ability or slam ~= nil then
			return false
		end
		if specialId == "TidalSlam" then
			slam = { State = TidalSlamSim.new(feet, velocity, def), Def = def, Leapt = true, Slammed = false }
			act("SpecialLeap")
		elseif specialId == "InkTempest" and type(def.Throw) == "table" then
			nextStorm += 1
			local origin = ThrowMath.SpawnOrigin(feet, def.Throw)
			local launch = ThrowMath.LaunchVelocity(direction, def.Throw, velocity)
			table.insert(storms, {
				Id = nextStorm,
				Def = def,
				Canister = BombSim.newState(origin, launch),
				Params = InkTempestSim.CanisterParams(def),
				Velocity = launch,
				CloudAt = nil,
				Start = nil,
				Direction = InkTempestSim.DriftDirection(launch),
				Tick = 0,
			})
			if specialVisuals ~= nil then
				pcall(function()
					specialVisuals:OnEvent({ Phase = "Throw", SpecialId = specialId, CombatantId = Kit.OwnerId, Position = origin, ServerTime = t, Data = { StormId = nextStorm, Velocity = launch } }, ink(), t)
				end)
			end
			act("Throw")
		else
			return false
		end
		readyAt.Ability = t + Kit.Cooldowns.Ability
		counts.Abilities += 1
		return true
	end

	function self.GetDriven(_self: Kit): Vector3?
		local current = slam
		return if current ~= nil then current.State.Feet else nil
	end

	local function slamImpact(current: Slam)
		local def = current.Def
		local blast = def.Blast
		local at = current.State.ImpactPosition or current.State.Feet
		local results = {}
		for _, dummy in field:List() do
			if dummy.Alive then
				local damage = TidalSlamSim.Damage((dummy.Feet - at).Magnitude, blast)
				if damage ~= nil and damage > 0 then
					local result = field:Damage(dummy.Id, damage)
					if result ~= nil then
						table.insert(results, result)
					end
				end
			end
		end
		report(results, "TidalSlam")
		if specialVisuals ~= nil then
			pcall(function()
				specialVisuals:OnEvent({ Phase = "Impact", SpecialId = "TidalSlam", CombatantId = Kit.OwnerId, Position = at, ServerTime = now(), Data = { Radius = blast.Radius } }, ink(), now())
			end)
		end
		effects.Splat(at, Vector3.yAxis, ink(), 6)
		shakeAt(0.7, at)
	end

	local function stepFixed(dt: number, t: number)
		-- grenades
		for _, bomb in bombs do
			if bomb.Done then
				continue
			end
			local events = {}
			local alive = BombSim.Step(bomb.State, bomb.Params, options.World, dt, events)
			for _, event in events do
				if event.Kind == "Explode" then
					bomb.Done = true
					explode(bomb, event.Position)
				end
			end
			if not alive then
				bomb.Done = true
			end
		end
		-- the slam
		local current = slam
		if current ~= nil then
			local events = {}
			local running = TidalSlamSim.Step(current.State, current.Def, Vector3.zero, mover, dt, events)
			for _, event in events do
				if event == "Fall" and not current.Slammed then
					current.Slammed = true
					act("SpecialSlam")
				elseif event == "Impact" then
					slamImpact(current)
				end
			end
			if not running then
				slam = nil
			end
		end
		-- storms
		for _, storm in storms do
			local canister = storm.Canister
			if canister ~= nil then
				local events = {}
				local alive = BombSim.Step(canister, storm.Params, options.World, dt, events)
				local landed: Vector3? = nil
				for _, event in events do
					if event.Kind == "Contact" or event.Kind == "Expired" then
						landed = event.Position
					end
				end
				if landed == nil and not alive then
					landed = canister.Position
				end
				if landed ~= nil then
					storm.Canister = nil
					local center = InkTempestSim.CloudCenter(landed, options.Ground, storm.Def)
					storm.Start = center
					storm.CloudAt = t
					if specialVisuals ~= nil then
						pcall(function()
							specialVisuals:OnEvent({ Phase = "Cloud", SpecialId = "InkTempest", CombatantId = Kit.OwnerId, Position = center, ServerTime = t, Data = { StormId = storm.Id, Direction = storm.Direction, Elapsed = 0 } }, ink(), t)
						end)
					end
				end
			end
		end
	end

	local function stepStorms(t: number)
		local keep: { Storm } = {}
		for _, storm in storms do
			local cloudAt, start = storm.CloudAt, storm.Start
			if cloudAt == nil or start == nil then
				table.insert(keep, storm)
				continue
			end
			local def = storm.Def
			local elapsed = t - cloudAt
			if InkTempestSim.IsOver(elapsed, def) then
				if specialVisuals ~= nil then
					pcall(function()
						specialVisuals:OnEvent({ Phase = "CloudEnd", SpecialId = "InkTempest", CombatantId = Kit.OwnerId, ServerTime = t, Data = { StormId = storm.Id } }, ink(), t)
					end)
				end
				continue
			end
			table.insert(keep, storm)
			if InkTempestSim.IsRaining(elapsed, def) then
				local interval = def.Damage.TickInterval
				while storm.Tick * interval <= elapsed do
					storm.Tick += 1
					local cloud = InkTempestSim.CloudPosition(start, storm.Direction, elapsed, def)
					local results = {}
					for _, dummy in field:List() do
						if dummy.Alive and InkTempestSim.InColumn(cloud, dummy.Feet, def) then
							local result = field:Damage(dummy.Id, InkTempestSim.DamagePerTick(def))
							if result ~= nil then
								table.insert(results, result)
							end
						end
					end
					counts.Ticks += 1
					report(results, "InkTempest")
				end
			end
		end
		storms = keep
	end

	function self.Step(_self: Kit, dt: number, t: number)
		if destroyed then
			return
		end
		accumulator = math.min(accumulator + math.max(0, dt), 0.25)
		while accumulator >= Kit.FixedStep do
			accumulator -= Kit.FixedStep
			stepFixed(Kit.FixedStep, t)
		end
		local keep: { Bomb } = {}
		for _, bomb in bombs do
			if not bomb.Done then
				table.insert(keep, bomb)
			end
		end
		bombs = keep
		stepStorms(t)
		if bombVisuals ~= nil then
			pcall(function()
				bombVisuals:Step(t, dt)
			end)
		end
		if specialVisuals ~= nil then
			pcall(function()
				specialVisuals:Step(t, dt)
			end)
		end
	end

	function self.Ready(_self: Kit, t: number): { Grenade: number, Ability: number }
		return { Grenade = math.max(0, readyAt.Grenade - t), Ability = math.max(0, readyAt.Ability - t) }
	end

	function self.Reset(_self: Kit)
		table.clear(bombs)
		slam = nil
		for _, storm in storms do
			if specialVisuals ~= nil then
				pcall(function()
					specialVisuals:OnEvent({ Phase = "CloudEnd", SpecialId = "InkTempest", CombatantId = Kit.OwnerId, ServerTime = now(), Data = { StormId = storm.Id } }, ink(), now())
				end)
			end
		end
		table.clear(storms)
		if bombVisuals ~= nil then
			pcall(function()
				bombVisuals:Clear()
			end)
		end
		readyAt.Grenade, readyAt.Ability = -math.huge, -math.huge
	end

	function self.Describe(_self: Kit): { [string]: any }
		return {
			Grenades = counts.Grenades,
			Blasts = counts.Blasts,
			Abilities = counts.Abilities,
			Ticks = counts.Ticks,
			LiveBombs = #bombs,
			Slam = slam ~= nil,
			Storms = #storms,
			Visuals = bombVisuals ~= nil and specialVisuals ~= nil,
		}
	end

	function self.Destroy(_self: Kit)
		if destroyed then
			return
		end
		destroyed = true
		pcall(function()
			if bombVisuals ~= nil then
				bombVisuals:Destroy()
			end
			if specialVisuals ~= nil then
				specialVisuals:Destroy()
			end
		end)
		folder:Destroy()
	end

	return self
end

return table.freeze(Kit)
