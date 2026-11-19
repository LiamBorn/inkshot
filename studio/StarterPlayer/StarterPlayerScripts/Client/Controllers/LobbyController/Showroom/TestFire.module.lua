--!strict
--[[
	Showroom.TestFire — client-only test fire in the weapon showroom (weapon showroom, 2026-10-08; PLAN.md §7, S7;
	stream D). Never touches WeaponController, any remote, the ink tank or damage: Showroom.Gun decides when shots
	leave (the weapon's WeaponConfig numbers), and every shot is drawn with the match's own client visuals:
	  * the round: ProjectileRenderer:Spawn ("Shot", or "Rocket" for Blaster.Rocket) from the held gun's Grip.Muzzle
	    toward the aim point (Ballistics.CorrectDirection when the projectile has BallisticSolve, the cone from
	    Spread, the pellets from ShooterRules.PelletDirections); the Ink Sniper's hitscan is ProjectileRenderer:PlayBeam
	    (with the charge's laser sight while it charges, SetLaser);
	  * FXController:Play("MuzzleSplash") at the muzzle; the shot cues FeedbackMap.shotCues(FeedbackMap.soundOf(...))
	    through AudioController (the charge loop "ChargerCharge" and "ChargerFull" for the sniper);
	  * the character's "Fire" action and the match's camera recoil (WeaponConfig Recoil, + RecoilPerCharge x charge);
	  * impacts: ProjectileRenderer:PlayImpact (the droplet) + FXController:Play("PaintImpact") (splat FX and sound);
	    on the back wall an ink splat in the player's ink (Showroom.Splats); the rocket's fireball
	    (ProjectileRenderer:PlayExplosion, "RocketBoom", a camera shake) and a big splat.
	Rounds stop on the room's walls (CanCollide + CanQuery: ProjectileRenderer's WorldQuery).

	  TestFire.new(context) -> TestFire
	  f:SetWeapon(itemId?)  f:SetTrigger(down)  f:Reload() -> boolean  f:Cancel()
	  f:Step(dt, aim) -> { Gun.Event }   (aim = the world point the shots go to)
	  f:GetGun() -> Gun?  f:GetFovKick() -> number  f:Destroy()
	(2026-11-04, FinalWeapons Test Range, wf-range) Optional context hooks, nil in the room (nothing changes there):
	HitTargets (the targets rounds can hit: ProjectileRenderer's HitTargets), CastTargets(from, to) -> (point?, id?) (a
	target on the sniper's beam before the wall stops it there), OnHit(hit) (every round / rocket / beam impact and
	every rocket blast: Kind, Position, Normal, Direction, CombatantId, From, Charge, Definition).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local ShooterRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules)

local Controllers = script.Parent.Parent.Parent
local FeedbackMap = require(Controllers.FXController.FeedbackMap) -- pure: does not load FXController

-- The match's visual units, required on first use (not at module load), so LobbyController's load order and its
-- declared dependencies stay as they were; by the time the room fires they are long started.
type Visuals = { Audio: any, FX: any, Renderer: any }
local units: Visuals? = nil
local function visuals(): Visuals
	local loaded = units
	if loaded == nil then
		local created: Visuals = {
			Audio = require(Controllers.AudioController) :: any,
			FX = require(Controllers.FXController) :: any,
			Renderer = require(Controllers.Parent.Rendering.ProjectileRenderer) :: any,
		}
		units = created
		return created
	end
	return loaded
end

local Gun = require(script.Parent.Gun)
local Splats = require(script.Parent.Splats)

local TestFire = {}

TestFire.LaserKey = "ShowroomCharger"
TestFire.RocketShake = 0.75 -- FXController's ROCKET_SHAKE (the match's fireball shake)
TestFire.RELOAD_PITCH_TIME = 1.5 -- WeaponController: seconds of reload that play at pitch 1
TestFire.RELOAD_PITCH_MIN = 0.8
TestFire.RELOAD_PITCH_MAX = 1.25

export type Context = {
	GetInk: () -> Color3,
	GetMuzzle: () -> (Vector3?, Vector3?), -- the held gun's muzzle and barrel direction
	GetChest: () -> Vector3,
	GetWall: () -> BasePart?, -- the back wall (splats)
	GetRoom: () -> Instance?, -- the room (the sniper's hitscan)
	GetSplats: () -> Splats.Layer?,
	OnShot: (charge: number?) -> (), -- the character's Fire action and the camera recoil
	OnBlast: (position: Vector3) -> (), -- a rocket blast (camera shake)
	Now: () -> number,
	-- (2026-11-04, Test Range; optional, nil in the room) targets, the beam's target test, every hit reported
	HitTargets: (() -> { any })?,
	CastTargets: ((from: Vector3, to: Vector3) -> (Vector3?, number?))?,
	OnHit: ((hit: Hit) -> ())?,
}

-- (2026-11-04, Test Range) one impact or blast reported to Context.OnHit
export type Hit = {
	Kind: "Round" | "Rocket" | "Beam" | "Blast",
	Position: Vector3,
	Normal: Vector3?,
	Direction: Vector3?, -- the travel direction at the impact
	CombatantId: number?, -- a target from HitTargets / CastTargets (nil = the world)
	From: Vector3, -- where the shot left
	Charge: number?,
	Definition: any,
}

export type TestFire = {
	SetWeapon: (self: TestFire, itemId: string?) -> (),
	SetTrigger: (self: TestFire, down: boolean) -> (),
	Reload: (self: TestFire) -> boolean,
	Cancel: (self: TestFire) -> (),
	Step: (self: TestFire, dt: number, aim: Vector3?) -> { Gun.Event },
	GetGun: (self: TestFire) -> Gun.Gun?,
	GetFovKick: (self: TestFire) -> number,
	GetStats: (self: TestFire) -> { [string]: any },
	Destroy: (self: TestFire) -> (),
}

local function playCue(cue: string, data: { [string]: any }?)
	pcall(function()
		local audio = visuals().Audio
		audio:Play(cue, nil, data)
	end)
end

-- WeaponController's reload pitch: longer reloads play lower.
function TestFire.reloadPitch(reloadTime: number): number
	return math.clamp(TestFire.RELOAD_PITCH_TIME / math.max(reloadTime, 1e-3), TestFire.RELOAD_PITCH_MIN, TestFire.RELOAD_PITCH_MAX)
end

function TestFire.new(context: Context): TestFire
	local gun: Gun.Gun? = nil
	local itemId: string? = nil
	local trigger = false
	local chargeLoop: any = nil
	local laserOn = false
	local lastAim: Vector3? = nil
	local stats = { Shots = 0, Rounds = 0, Impacts = 0, Splats = 0, Blasts = 0, Reloads = 0 }
	local seedBase = math.random(1, 1048576)

	local self = {} :: TestFire

	local function stopCharge()
		if chargeLoop ~= nil then
			local handle = chargeLoop
			chargeLoop = nil
			pcall(function()
				handle:Stop(0.1)
			end)
		end
		if laserOn then
			laserOn = false
			pcall(function()
				visuals().Renderer:SetLaser(TestFire.LaserKey, nil)
			end)
		end
	end

	local function definition(): any
		local current = gun
		return if current ~= nil then current.Definition else nil
	end

	local function origin(direction: Vector3?): Vector3
		local muzzle = context.GetMuzzle()
		if muzzle ~= nil then
			return muzzle
		end
		local chest = context.GetChest()
		return chest + (direction or Vector3.new(0, 0, -1)) * 2
	end

	local function splat(position: Vector3, diameter: number)
		local layer = context.GetSplats()
		if layer ~= nil and layer:Add(position, diameter, context.GetInk(), context.Now()) then
			stats.Splats += 1
		end
	end

	-- (2026-11-04, Test Range) a hit to the context's OnHit (nil in the room: nothing)
	local function report(kind: string, info: any, travel: Vector3?, from: Vector3, charge: number?, def: any)
		local onHit = context.OnHit
		if onHit == nil then
			return
		end
		local ok, problem = pcall(onHit :: any, {
			Kind = kind,
			Position = info.Position,
			Normal = info.Normal,
			Direction = travel,
			CombatantId = info.HitCombatantId,
			From = from,
			Charge = charge,
			Definition = def,
		})
		if not ok then
			warn("[Showroom] OnHit failed: " .. tostring(problem))
		end
	end

	-- the match's impact: the renderer's droplet, the paint splat FX + sound (the blast plays its own), our wall splat
	local function impact(position: Vector3, normal: Vector3, def: any, diameter: number, paintFx: boolean)
		stats.Impacts += 1
		local ink = context.GetInk()
		local paint = def.Paint
		local radius = if type(paint) == "table" and type(paint.ImpactRadius) == "number" then paint.ImpactRadius else 2
		pcall(function()
			visuals().Renderer:PlayImpact(position, normal, ink, radius)
		end)
		if paintFx then
			pcall(function()
				visuals().FX:Play("PaintImpact", { Position = position, Normal = normal, Radius = radius, Color = ink, Local = true })
			end)
		end
		splat(position, diameter)
	end

	local function blast(position: Vector3, def: any, from: Vector3?)
		stats.Blasts += 1
		local ink = context.GetInk()
		local block = def.Blaster
		local radius = if type(block) == "table" and type(block.ExplosionFxRadius) == "number" then block.ExplosionFxRadius else 7.6
		pcall(function()
			visuals().Renderer:PlayExplosion(position, ink, radius)
		end)
		playCue("RocketBoom")
		pcall(function()
			visuals().FX:Play("PaintImpact", {
				Position = position,
				Radius = if type(block) == "table" and type(block.BurstPaintRadius) == "number" then block.BurstPaintRadius else 8,
				Color = ink,
				Local = true,
			})
		end)
		context.OnBlast(position)
		if from ~= nil then
			report("Blast", { Position = position }, nil, from, nil, def) -- (2026-11-04, Test Range) the splash
		end
	end

	local function shotCues(def: any, shot: Gun.Shot)
		local family = FeedbackMap.soundOf(def.Id, WeaponConfig)
		for _, cue in FeedbackMap.shotCues(family, nil, shot.Charge, shot.Seed, true) do
			playCue(cue.Cue, { Volume = cue.Volume, Pitch = cue.Pitch, Delay = if cue.Delay > 0 then cue.Delay else nil })
		end
	end

	local function fireBeam(def: any, from: Vector3, direction: Vector3, charge: number)
		local range = ChargerRules.Range(def, charge)
		local params = ChargerRules.Params(def)
		local width = params.BeamWidth * (0.5 + 0.5 * math.clamp(charge, 0, 1))
		local finish = from + direction * range
		local room = context.GetRoom()
		local hit: RaycastResult? = nil
		if room ~= nil then
			local query = RaycastParams.new()
			query.FilterType = Enum.RaycastFilterType.Include
			query.FilterDescendantsInstances = { room }
			hit = Workspace:Raycast(from, direction * range, query)
			if hit ~= nil then
				finish = hit.Position
			end
		end
		-- (2026-11-04, Test Range) a target on the beam before the wall stops it there (CastTargets is nil in the room)
		local struck: number? = nil
		local cast = context.CastTargets
		if cast ~= nil then
			local ok, at, combatantId = pcall(cast :: any, from, finish)
			if ok and typeof(at) == "Vector3" then
				finish = at
				struck = if type(combatantId) == "number" then combatantId else 0
			end
		end
		if struck ~= nil then
			report("Beam", { Position = finish, Normal = -direction, HitCombatantId = struck }, direction, from, charge, def)
			stats.Impacts += 1
		elseif hit ~= nil then
			local wall = hit :: RaycastResult
			-- the beam's own droplet comes from PlayBeam; the paint FX and our splat here
			local ink = context.GetInk()
			local splatRadius = params.EndSplatRadius * (0.6 + 0.4 * math.clamp(charge, 0, 1))
			pcall(function()
				visuals().FX:Play("PaintImpact", { Position = wall.Position, Normal = wall.Normal, Radius = splatRadius, Color = ink, Local = true })
			end)
			splat(wall.Position, Splats.diameter(def, "Charge", charge))
			report("Beam", { Position = wall.Position, Normal = wall.Normal }, direction, from, charge, def)
			stats.Impacts += 1
		end
		pcall(function()
			visuals().Renderer:PlayBeam(from, finish, context.GetInk(), width)
		end)
	end

	local function fireRounds(def: any, shot: Gun.Shot, from: Vector3, direction: Vector3, aim: Vector3)
		local projectile = def.Projectile
		if projectile == nil then
			return
		end
		local rocket = gun ~= nil and (gun :: Gun.Gun).Kind == "Rocket" and type(def.Blaster) == "table" and def.Blaster.Rocket == true
		local kind = if rocket then "Rocket" else "Shot"
		local base = direction
		if projectile.BallisticSolve == true and type(def.Range) == "number" then
			base = Ballistics.CorrectDirection(from, base, aim, projectile.Speed, projectile, def.Range)
		end
		local rng = Random.new(shot.Seed)
		local deviated = if shot.Cone > 0 then Spread.Deviate(base, shot.Cone, rng) else base.Unit
		local rounds: { Vector3 } = if def.Archetype == "Shooter" then ShooterRules.PelletDirections(def, deviated, shot.Seed) else { deviated }
		local diameter = Splats.diameter(def, nil, nil)
		local ink = context.GetInk()
		for _, pellet in rounds do
			stats.Rounds += 1
			local data: { [string]: any } = {
				Params = projectile,
				Radius = projectile.Radius,
				Color = ink,
				Predicted = false,
			}
			data.HitTargets = context.HitTargets -- (2026-11-04, Test Range) the dummies; nil in the room
			if rocket then
				data.OnImpact = function(info: any, travel: Vector3?)
					report("Rocket", info, travel, from, nil, def)
					impact(info.Position, info.Normal, def, Splats.diameter(def, "Rocket", nil), false)
					blast(info.Position, def, from)
				end
				data.OnExpire = function(position: Vector3)
					blast(position, def, from)
				end
			else
				data.OnImpact = function(info: any, travel: Vector3?)
					report("Round", info, travel, from, nil, def)
					impact(info.Position, info.Normal, def, diameter, true)
				end
			end
			pcall(function()
				visuals().Renderer:Spawn(kind, from, pellet * projectile.Speed, data)
			end)
		end
	end

	local function fire(shot: Gun.Shot, aim: Vector3)
		local def = definition()
		if def == nil then
			return
		end
		stats.Shots += 1
		local guess = (aim - context.GetChest())
		local from = origin(if guess.Magnitude > 1e-3 then guess.Unit else nil)
		local toAim = aim - from
		local direction = if toAim.Magnitude > 1e-3 then toAim.Unit else Vector3.new(0, 0, -1)
		if def.Archetype == "Charger" then
			fireBeam(def, from, direction, shot.Charge or 1)
		else
			fireRounds(def, shot, from, direction, aim)
		end
		pcall(function()
			visuals().FX:Play("MuzzleSplash", { Position = from, Color = context.GetInk(), Direction = direction, Local = true })
		end)
		shotCues(def, shot)
		context.OnShot(shot.Charge)
	end

	function self.SetWeapon(_self: TestFire, id: string?)
		stopCharge()
		itemId = id
		local def = if id ~= nil then WeaponConfig.Weapons[id] else nil
		gun = if def ~= nil then Gun.new(def, seedBase) else nil
		local current = gun
		if current ~= nil then
			Gun.setTrigger(current, trigger)
		end
	end

	function self.SetTrigger(_self: TestFire, down: boolean)
		trigger = down
		local current = gun
		if current ~= nil then
			Gun.setTrigger(current, down)
		end
	end

	function self.Reload(_self: TestFire): boolean
		local current = gun
		if current == nil then
			return false
		end
		return Gun.reload(current)
	end

	function self.Cancel(_self: TestFire)
		trigger = false
		local current = gun
		if current ~= nil then
			Gun.cancel(current)
		end
		stopCharge()
	end

	function self.Step(_self: TestFire, dt: number, aim: Vector3?): { Gun.Event }
		local current = gun
		if current == nil then
			return {}
		end
		if aim ~= nil then
			lastAim = aim
		end
		local shots, events = Gun.step(current, dt)
		for _, event in events do
			if event.Kind == "ReloadStart" then
				stats.Reloads += 1
				playCue("ReloadStart", { Pitch = TestFire.reloadPitch(current.ReloadTime) })
			elseif event.Kind == "ReloadEnd" then
				playCue("ReloadEnd", { Pitch = TestFire.reloadPitch(current.ReloadTime) })
			elseif event.Kind == "Empty" then
				playCue("EmptyClick")
			elseif event.Kind == "ChargeStart" then
				stopCharge()
				local ok, handle = pcall(function(): any
					local audio = visuals().Audio
					return audio:StartLoop("ChargerCharge", nil, { Pitch = 1, Volume = 0.55 })
				end)
				chargeLoop = if ok then handle else nil
				laserOn = true
				pcall(function()
					visuals().Renderer:SetLaser(TestFire.LaserKey, function(): (Vector3?, Vector3?, number?, number?)
						local gunNow = gun
						local target = lastAim
						if gunNow == nil or not gunNow.Charging or target == nil then
							return nil, nil, nil, nil
						end
						local from = origin(nil)
						local direction = target - from
						if direction.Magnitude < 1e-3 then
							return nil, nil, nil, nil
						end
						return from, direction.Unit, ChargerRules.Range(gunNow.Definition, gunNow.Charge), ChargerRules.LaserWidth(gunNow.Definition, gunNow.Charge)
					end, context.GetInk())
				end)
			elseif event.Kind == "ChargeFull" then
				playCue("ChargerFull")
			elseif event.Kind == "ChargeEnd" then
				stopCharge()
			end
		end
		if chargeLoop ~= nil and current.Charging then
			local handle = chargeLoop
			pcall(function()
				handle:Set({ Pitch = 1 + current.Charge * 0.3, Volume = 0.55 })
			end)
		end
		local target = aim or lastAim
		if target ~= nil then
			for _, shot in shots do
				fire(shot, target :: Vector3)
			end
		end
		return events
	end

	function self.GetGun(_self: TestFire): Gun.Gun?
		return gun
	end

	-- the charge's camera zoom (INKWAVE kick units, < 0 zooms in): ChargerRules.CameraEffects while charging
	function self.GetFovKick(_self: TestFire): number
		local current = gun
		if current == nil or not current.Charging or current.Definition.Charger == nil then
			return 0
		end
		local fov = ChargerRules.CameraEffects(current.Definition, current.Charge)
		return fov
	end

	function self.GetStats(_self: TestFire): { [string]: any }
		local current = gun
		return {
			Item = itemId,
			Kind = if current ~= nil then current.Kind else nil,
			Ammo = if current ~= nil then current.Ammo else nil,
			MagSize = if current ~= nil then current.MagSize else nil,
			Reloading = if current ~= nil then current.Reloading else nil,
			Charging = if current ~= nil then current.Charging else nil,
			Trigger = trigger,
			Shots = stats.Shots,
			Rounds = stats.Rounds,
			Impacts = stats.Impacts,
			Splats = stats.Splats,
			Blasts = stats.Blasts,
			Reloads = stats.Reloads,
		}
	end

	function self.Destroy(_self: TestFire)
		stopCharge()
		gun = nil
	end

	return self
end

return table.freeze(TestFire)
