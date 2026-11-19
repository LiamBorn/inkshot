# (all guns and utilities, 2026-10-08) ink effects for the grenade and the specials.
#   python3 -I apply_utilities.py <before dir> <out dir>   (BombVisuals.lua, SpecialVisuals.lua, SubSpecialController.lua)
import os
import sys

src, dst = sys.argv[1], sys.argv[2]


def patch(name, pairs):
    s = open(os.path.join(src, name)).read()
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            raise SystemExit("%s: anchor count %d for:\n%s" % (name, n, old[:300]))
        s = s.replace(old, new)
    open(os.path.join(dst, name), "w").write(s)
    print("patched", name, len(s))


# ------------------------------------------------------------------------------------------- BombVisuals
patch("BombVisuals.lua", [
("""	A sub with Visual.Model (the Ink Grenade, 2026-10-03) is drawn as that model
	(ReplicatedStorage.WeaponModels.<Model>, pooled) with an ink-coloured band showing the thrower's
	team; the band takes the arming glow and the whole grenade swells.

		BombVisuals.new(folder, world): BombVisuals""", """	A sub with Visual.Model (the Ink Grenade, 2026-10-03) is drawn as that model
	(ReplicatedStorage.WeaponModels.<Model>, pooled) with an ink-coloured band showing the thrower's
	team; the band takes the arming glow and the whole grenade swells.
	(ink VFX, 2026-10-08) With `effects` (SubSpecialController: ProjectileRenderer's ink API) a flying bomb
	trails ink (Trails.Grenade) and drops ink-mesh drips, each real bounce of its sim lays a small splat, and
	its trail fades where it ends (ShotVfxConfig ThrownDrip / Bounce).

		BombVisuals.new(folder, world, effects?): BombVisuals"""),
("""local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)""", """local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

-- (ink VFX) what a flying bomb draws besides itself (all optional together).
export type Effects = {
	Carry: (key: string, position: Vector3, color: Color3, preset: string) -> (),
	Drop: (key: string) -> (),
	Drip: (position: Vector3, velocity: Vector3, color: Color3) -> (),
	Splat: (position: Vector3, normal: Vector3, color: Color3, size: number) -> (),
	Ring: ((center: Vector3, radius: number, color: Color3) -> ())?,
}"""),
("""	Ended: number?, -- os.clock when the local sim ended (waiting for the server's event)
	Model: BombModel?, -- Visual.Model copy (Body is then the ink band)
}""", """	Ended: number?, -- os.clock when the local sim ended (waiting for the server's event)
	Model: BombModel?, -- Visual.Model copy (Body is then the ink band)
	InkKey: string, -- (ink VFX) its trail's key, stable when a prediction is adopted
	DripLeft: number, -- studs of flight before its next drip
	LastDrawn: Vector3?,
}"""),
("""	_stats: Stats,
	_models: { BombModel }, -- pooled Visual.Model copies
}""", """	_stats: Stats,
	_models: { BombModel }, -- pooled Visual.Model copies
	_effects: Effects?,
	_inkCounter: number,
}"""),
("""function BombVisuals.new(folder: Folder, world: BombSim.World): BombVisuals
	local self: Fields = {""", """function BombVisuals.new(folder: Folder, world: BombSim.World, effects: Effects?): BombVisuals
	local self: Fields = {"""),
("""		_stats = { Active = 0, Predicted = 0, Adopted = 0, Dropped = 0, Exploded = 0 },
		_models = {},
	}""", """		_stats = { Active = 0, Predicted = 0, Adopted = 0, Dropped = 0, Exploded = 0 },
		_models = {},
		_effects = effects,
		_inkCounter = 0,
	}"""),
("""	local fill = take(self, Enum.PartType.Cylinder, "DangerFill")
	fill.Color = color
	fill.Material = Enum.Material.SmoothPlastic
	fill.Transparency = 1
	return {""", """	local fill = take(self, Enum.PartType.Cylinder, "DangerFill")
	fill.Color = color
	fill.Material = Enum.Material.SmoothPlastic
	fill.Transparency = 1
	self._inkCounter += 1
	return {"""),
("""		Ended = nil,
		Model = model,
	}
end""", """		Ended = nil,
		Model = model,
		InkKey = "bomb:" .. self._inkCounter,
		DripLeft = ShotVfxConfig.ThrownDrip.Every,
		LastDrawn = nil,
	}
end"""),
("""local function destroyBomb(self: BombVisuals, bomb: VisualBomb)
	release(self, bomb.Body)""", """local function destroyBomb(self: BombVisuals, bomb: VisualBomb)
	local effects = self._effects
	if effects ~= nil then
		effects.Drop(bomb.InkKey)
	end
	release(self, bomb.Body)"""),
("""-- Advances a bomb's sim to `now` (server time) in whole fixed steps.
local function catchUp(self: BombVisuals, bomb: VisualBomb, now: number, maxSteps: number)
	local steps = 0
	local state = bomb.State
	while state.Alive and bomb.SimTime + STEP <= now + 1e-9 and steps < maxSteps do
		table.clear(self._events)
		BombSim.Step(state, bomb.Params, self._world, STEP, self._events)
		bomb.SimTime += STEP
		steps += 1
	end""", """-- Advances a bomb's sim to `now` (server time) in whole fixed steps. `live`: the steps happen now (its real
-- bounces lay ink splats), not a fast-forward.
local function catchUp(self: BombVisuals, bomb: VisualBomb, now: number, maxSteps: number, live: boolean?)
	local steps = 0
	local state = bomb.State
	local effects = if live then self._effects else nil
	while state.Alive and bomb.SimTime + STEP <= now + 1e-9 and steps < maxSteps do
		table.clear(self._events)
		BombSim.Step(state, bomb.Params, self._world, STEP, self._events)
		bomb.SimTime += STEP
		steps += 1
		if effects ~= nil then
			for _, event in self._events do
				local hit = event :: any
				if hit.Kind == "Bounce" and type(hit.Speed) == "number" and hit.Speed >= ShotVfxConfig.Bounce.MinSpeed and typeof(hit.Position) == "Vector3" then
					effects.Splat(hit.Position, if typeof(hit.Normal) == "Vector3" then hit.Normal else Vector3.yAxis, bomb.Color, ShotVfxConfig.Bounce.Size)
				end
			end
		end
	end"""),
("""	bomb.Spin += (if armed then 2 else 10) * dt
	local pose = CFrame.new(position) * CFrame.Angles(bomb.Spin, bomb.Spin * 0.7, 0)""", """	bomb.Spin += (if armed then 2 else 10) * dt
	local pose = CFrame.new(position) * CFrame.Angles(bomb.Spin, bomb.Spin * 0.7, 0)
	-- (ink VFX) in flight: an ink trail and drips; once it slows down (rolling, resting) the trail fades
	local effects = self._effects
	if effects ~= nil then
		local velocity = bomb.State.Velocity
		local last = bomb.LastDrawn
		bomb.LastDrawn = position
		if velocity.Magnitude >= ShotVfxConfig.ThrownDrip.MinSpeed then
			effects.Carry(bomb.InkKey, position, bomb.Color, "Grenade")
			if last ~= nil then
				bomb.DripLeft -= (position - last).Magnitude
				if bomb.DripLeft <= 0 then
					bomb.DripLeft = ShotVfxConfig.ThrownDrip.Every
					effects.Drip(position, velocity, bomb.Color)
				end
			end
		else
			effects.Drop(bomb.InkKey)
		end
	end"""),
("""local function pulse(bomb: VisualBomb, now: number, clock: number, dt: number)""", """local function pulse(self: BombVisuals, bomb: VisualBomb, now: number, clock: number, dt: number)"""),
("""			catchUp(self, bomb, now, FRAMEWORK.MaxStepsPerFrame)
			bomb.Offset *= decay
			if bomb.State.Alive or bomb.State.Armed then
				pulse(bomb, now, clock, dt)""", """			catchUp(self, bomb, now, FRAMEWORK.MaxStepsPerFrame, true)
			bomb.Offset *= decay
			if bomb.State.Alive or bomb.State.Armed then
				pulse(self, bomb, now, clock, dt)"""),
])

# ------------------------------------------------------------------------------------------- SpecialVisuals
patch("SpecialVisuals.lua", [
("""	Chat 19 (FX/audio) may replace the looks; the event hooks stay.

		SpecialVisuals.new(folder, world): SpecialVisuals""", """	Chat 19 (FX/audio) may replace the looks; the event hooks stay.
	(ink VFX, 2026-10-08) With `effects` (BombVisuals.Effects + Ring): the slam also throws a ring of ink-mesh
	globs; the canister trails ink and drips; the rain lays small splats where it lands under the cloud.

		SpecialVisuals.new(folder, world, effects?): SpecialVisuals"""),
("""local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local InkTempestSim = require(ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim)""", """local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local InkTempestSim = require(ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local BombVisuals = require(script.Parent.BombVisuals)"""),
("""type Canister = {
	StormId: number,
	Part: Part,
	State: BombSim.State,
	SimTime: number,
}""", """type Canister = {
	StormId: number,
	Part: Part,
	State: BombSim.State,
	SimTime: number,
	Color: Color3, -- (ink VFX)
	DripLeft: number,
	LastDrawn: Vector3?,
}"""),
("""	Start: Vector3,
	Direction: Vector3,
	StartTime: number, -- server time the cloud formed
}""", """	Start: Vector3,
	Direction: Vector3,
	StartTime: number, -- server time the cloud formed
	Color: Color3, -- (ink VFX)
	SplatAt: number, -- os.clock of its next rain splat
}"""),
("""	_clouds: { Cloud },
	_canisterParams: BombSim.Params,
}""", """	_clouds: { Cloud },
	_canisterParams: BombSim.Params,
	_effects: BombVisuals.Effects?,
	_rng: Random,
}"""),
("""function SpecialVisuals.new(folder: Folder, world: BombSim.World): SpecialVisuals
	local self: Fields = {
		_folder = folder,
		_world = world,
		_shockwaves = {},
		_canisters = {},
		_clouds = {},
		_canisterParams = InkTempestSim.CanisterParams(STORM),
	}""", """function SpecialVisuals.new(folder: Folder, world: BombSim.World, effects: BombVisuals.Effects?): SpecialVisuals
	local self: Fields = {
		_folder = folder,
		_world = world,
		_shockwaves = {},
		_canisters = {},
		_clouds = {},
		_canisterParams = InkTempestSim.CanisterParams(STORM),
		_effects = effects,
		_rng = Random.new(),
	}"""),
("""		local canister = self._canisters[index]
		if canister.StormId == stormId then
			canister.Part:Destroy()""", """		local canister = self._canisters[index]
		if canister.StormId == stormId then
			if self._effects ~= nil then
				self._effects.Drop("canister:" .. stormId)
			end
			canister.Part:Destroy()"""),
("""	return {
		StormId = stormId,
		Model = model,
		Puffs = puffs,
		RainPart = rainPart,
		Emitter = emitter,
		Start = start,
		Direction = direction,
		StartTime = startTime,
	}""", """	return {
		StormId = stormId,
		Model = model,
		Puffs = puffs,
		RainPart = rainPart,
		Emitter = emitter,
		Start = start,
		Direction = direction,
		StartTime = startTime,
		Color = color,
		SplatAt = 0,
	}"""),
("""		part.Color = color
		part.Material = Enum.Material.Neon
		table.insert(self._shockwaves, { Part = part, Center = position, Radius = radius, Age = 0 })""", """		part.Color = color
		part.Material = Enum.Material.Neon
		table.insert(self._shockwaves, { Part = part, Center = position, Radius = radius, Age = 0 })
		local ring = if self._effects ~= nil then self._effects.Ring else nil
		if ring ~= nil then
			ring(position, radius, color) -- (ink VFX) globs burst out along the ground
		end"""),
("""		local canister: Canister = {
			StormId = data.StormId,
			Part = part,
			State = BombSim.newState(position, data.Velocity),
			SimTime = math.max(event.ServerTime, now - FRAMEWORK.RemoteFastForward),
		}""", """		local canister: Canister = {
			StormId = data.StormId,
			Part = part,
			State = BombSim.newState(position, data.Velocity),
			SimTime = math.max(event.ServerTime, now - FRAMEWORK.RemoteFastForward),
			Color = color,
			DripLeft = ShotVfxConfig.ThrownDrip.Every,
			LastDrawn = nil,
		}"""),
("""		canister.Part.CFrame = CFrame.new(state.Position) * CFrame.Angles(state.Age * 6, state.Age * 4, 0)
	end""", """		canister.Part.CFrame = CFrame.new(state.Position) * CFrame.Angles(state.Age * 6, state.Age * 4, 0)
		-- (ink VFX) the canister trails ink and drips while it flies
		local effects = self._effects
		if effects ~= nil and state.Alive then
			effects.Carry("canister:" .. canister.StormId, state.Position, canister.Color, "Canister")
			local last = canister.LastDrawn
			canister.LastDrawn = state.Position
			if last ~= nil and state.Velocity.Magnitude >= ShotVfxConfig.ThrownDrip.MinSpeed then
				canister.DripLeft -= (state.Position - last).Magnitude
				if canister.DripLeft <= 0 then
					canister.DripLeft = ShotVfxConfig.ThrownDrip.Every
					effects.Drip(state.Position, state.Velocity, canister.Color)
				end
			end
		end
	end"""),
("""		cloud.RainPart.CFrame = CFrame.new(center - Vector3.new(0, STORM.Rain.DropBelowCloud, 0))
		cloud.Emitter.Enabled = InkTempestSim.IsRaining(elapsed, STORM)
	end""", """		cloud.RainPart.CFrame = CFrame.new(center - Vector3.new(0, STORM.Rain.DropBelowCloud, 0))
		local raining = InkTempestSim.IsRaining(elapsed, STORM)
		cloud.Emitter.Enabled = raining
		-- (ink VFX) small splats where the rain lands
		local effects = self._effects
		if effects ~= nil and raining and clock >= cloud.SplatAt then
			local rain = ShotVfxConfig.Rain
			cloud.SplatAt = clock + rain.Every
			local angle = self._rng:NextNumber() * math.pi * 2
			local reach = math.sqrt(self._rng:NextNumber()) * STORM.Cloud.Radius * scale
			local from = center - Vector3.new(0, STORM.Rain.DropBelowCloud, 0) + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
			local hit = self._world.Raycast(from, Vector3.new(0, -rain.Probe, 0))
			if hit ~= nil then
				effects.Splat(hit.Position, hit.Normal, cloud.Color, rain.Size)
			end
		end
	end"""),
])

# ------------------------------------------------------------------------------------------- SubSpecialController
patch("SubSpecialController.lua", [
("""	bombs = BombVisuals.new(created, world)
	specials = SpecialVisuals.new(created, world)""", """	-- (ink VFX, 2026-10-08) grenades and specials draw ink through ProjectileRenderer's ink API
	local inkEffects: BombVisuals.Effects = {
		Carry = function(key: string, position: Vector3, color: Color3, preset: string)
			ProjectileRenderer:CarryInk(key, position, color, preset)
		end,
		Drop = function(key: string)
			ProjectileRenderer:DropInk(key)
		end,
		Drip = function(position: Vector3, velocity: Vector3, color: Color3)
			ProjectileRenderer:DripInk(position, velocity, color)
		end,
		Splat = function(position: Vector3, normal: Vector3, color: Color3, size: number)
			ProjectileRenderer:PlayImpact(position, normal, color, size)
		end,
		Ring = function(center: Vector3, radius: number, color: Color3)
			ProjectileRenderer:PlayInkRing(center, radius, color)
		end,
	}
	bombs = BombVisuals.new(created, world, inkEffects)
	specials = SpecialVisuals.new(created, world, inkEffects)"""),
])
