--!strict
--[[
	SpecialVisuals — client-only visuals of the specials, driven by SpecialEvent (cosmetic only; the
	server owns every paint and damage result):
	  * Tidal Slam "Impact": an expanding ink shockwave ring to the blast radius + a flash. (VFX audit, 2026-10-09)
	    With effects.Spray the shockwave is the pack's swirl ring lying flat, as wide as the blast.
	  * Ink Tempest "Throw": the canister, re-simulated with BombSim (no bounce) until "Cloud";
	    "Cloud": a team-tinted cumulus of puffs drifting with the server's direction/speed, growing
	    and fading like InkTempestSim.VisualScale, with falling rain (ParticleEmitter; since the VFX audit the
	    pack's teardrops, ShotVfxConfig.Emitters.RainDrops);
	    "CloudEnd" removes it.
	Chat 19 (FX/audio) may replace the looks; the event hooks stay.
	(audit 2026-11-12, client_gameplay#20) A cloud whose CloudEnd never came goes CLOUD_LINGER s after its storm's end, a
	canister whose Cloud never came CANISTER_MAX_AGE s after the throw.
	(ink VFX, 2026-10-08) With `effects` (BombVisuals.Effects + Ring): the slam also throws a ring of ink-mesh
	globs; the canister trails ink and drips; the rain lays small splats where it lands under the cloud.

		SpecialVisuals.new(folder, world, effects?): SpecialVisuals
		:OnEvent(event: NetTypes.SpecialEvent, color, now)
		:Step(now, dt)
		:Clear() / :GetStats() / :Destroy()
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local InkTempestSim = require(ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local BombVisuals = require(script.Parent.BombVisuals)
local ShotVfx = require(script.Parent.Parent.Parent.Rendering.ProjectileRenderer.ShotVfx) -- (paint match) paintTint

type Shockwave = {
	Part: Part,
	Center: Vector3,
	Radius: number,
	Age: number,
}

type Canister = {
	StormId: number,
	Part: Part,
	State: BombSim.State,
	SimTime: number,
	Color: Color3, -- (ink VFX)
	DripLeft: number,
	LastDrawn: Vector3?,
	Thrown: number, -- (audit 2026-11-12) server time of the throw
}

type Cloud = {
	StormId: number,
	Model: Model,
	Puffs: { { Part: Part, Offset: Vector3, Size: number, Bob: number } },
	RainPart: Part,
	Emitter: ParticleEmitter,
	Start: Vector3,
	Direction: Vector3,
	StartTime: number, -- server time the cloud formed
	Color: Color3, -- (ink VFX)
	SplatAt: number, -- os.clock of its next rain splat
}

export type Stats = {
	Shockwaves: number,
	Canisters: number,
	Clouds: number,
}

local STORM = (SpecialConfig.Specials :: any).InkTempest
local FRAMEWORK = SpecialConfig.Framework
local STEP = FRAMEWORK.SimulationStep
local HIDDEN = CFrame.new(0, -10000, 0)
local SHOCKWAVE_TIME = 0.35
local CANISTER_SIZE = 2
-- (audit 2026-11-12, client_gameplay#20) end times of their own (the server's Cloud / CloudEnd normally come first)
local CLOUD_LINGER = 2
local CANISTER_MAX_AGE = 10

local SpecialVisuals = {}
SpecialVisuals.__index = SpecialVisuals

type Fields = {
	_folder: Folder,
	_world: BombSim.World,
	_shockwaves: { Shockwave },
	_canisters: { Canister },
	_clouds: { Cloud },
	_canisterParams: BombSim.Params,
	_effects: BombVisuals.Effects?,
	_rng: Random,
}

export type SpecialVisuals = typeof(setmetatable({} :: Fields, SpecialVisuals))

local function newPart(shape: Enum.PartType, name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

function SpecialVisuals.new(folder: Folder, world: BombSim.World, effects: BombVisuals.Effects?): SpecialVisuals
	local self: Fields = {
		_folder = folder,
		_world = world,
		_shockwaves = {},
		_canisters = {},
		_clouds = {},
		_canisterParams = InkTempestSim.CanisterParams(STORM),
		_effects = effects,
		_rng = Random.new(),
	}
	return setmetatable(self, SpecialVisuals)
end

local function removeCanister(self: SpecialVisuals, stormId: number)
	for index = #self._canisters, 1, -1 do
		local canister = self._canisters[index]
		if canister.StormId == stormId then
			if self._effects ~= nil then
				self._effects.Drop("canister:" .. stormId)
			end
			canister.Part:Destroy()
			table.remove(self._canisters, index)
		end
	end
end

local function removeCloud(self: SpecialVisuals, stormId: number)
	for index = #self._clouds, 1, -1 do
		local cloud = self._clouds[index]
		if cloud.StormId == stormId then
			cloud.Model:Destroy()
			table.remove(self._clouds, index)
		end
	end
end

-- NumberSequence from { time, value, envelope? } points.
local function numbers(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2], point[3] or 0))
	end
	return NumberSequence.new(keypoints)
end

local function buildCloud(self: SpecialVisuals, stormId: number, color: Color3, start: Vector3, direction: Vector3, startTime: number): Cloud
	local model = Instance.new("Model")
	model.Name = "InkTempestCloud"
	local rng = Random.new(stormId)
	local base = color:Lerp(Color3.new(1, 1, 1), 0.12)
	local top = color:Lerp(Color3.new(1, 1, 1), 0.55)
	local puffs = {}
	local function puff(offset: Vector3, size: number, tint: Color3)
		local part = newPart(Enum.PartType.Ball, "Puff", model)
		part.Color = tint
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0.05
		table.insert(puffs, { Part = part, Offset = offset, Size = size, Bob = rng:NextNumber() * 6.28 })
	end
	-- INKWAVE's soft cumulus (weapons.js:1066-1081) at 4 studs per metre.
	puff(Vector3.zero, 15.2, base)
	for index = 0, 7 do
		local angle = (index / 8) * math.pi * 2 + rng:NextNumber() * 0.3
		local radius = 6.8 + rng:NextNumber() * 2.4
		puff(Vector3.new(math.cos(angle) * radius, -0.4 + rng:NextNumber() * 0.8, math.sin(angle) * radius), 8.4 + rng:NextNumber() * 3.6, base)
	end
	for index = 0, 4 do
		local angle = (index / 5) * math.pi * 2 + 0.4
		local radius = 2.4 + rng:NextNumber() * 3.2
		puff(Vector3.new(math.cos(angle) * radius, 3 + rng:NextNumber() * 1.2, math.sin(angle) * radius), 7.2 + rng:NextNumber() * 3.2, top)
	end
	local rainPart = newPart(Enum.PartType.Block, "Rain", model)
	rainPart.Transparency = 1
	rainPart.Size = Vector3.new(STORM.Cloud.Radius * 2, 0.2, STORM.Cloud.Radius * 2)
	-- (VFX audit, 2026-10-09) the pack's teardrops fall from the cloud (ShotVfxConfig.Emitters.RainDrops)
	local drops = (ShotVfxConfig.Emitters :: any).RainDrops
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "RainStreaks"
	emitter.Texture = drops.Texture
	emitter.Color = ColorSequence.new(ShotVfx.paintTint(color)) -- (paint match) like the paint it lands on
	emitter.LightEmission = drops.LightEmission
	emitter.LightInfluence = drops.LightInfluence
	emitter.Brightness = drops.Brightness * ShotVfxConfig.PaintLook.Scale
	emitter.Orientation = (Enum.ParticleOrientation :: any)[drops.Orientation]
	emitter.EmissionDirection = (Enum.NormalId :: any)[drops.EmissionDirection]
	emitter.Speed = NumberRange.new(drops.Speed[1], drops.Speed[2])
	emitter.Lifetime = NumberRange.new(drops.Lifetime[1], drops.Lifetime[2])
	emitter.Rotation = NumberRange.new(drops.Rotation[1], drops.Rotation[2])
	emitter.Rate = ShotVfxConfig.Rain.DropRate
	emitter.Size = numbers(drops.Size)
	emitter.Squash = numbers(drops.Squash)
	emitter.Transparency = numbers(drops.Transparency)
	emitter.SpreadAngle = Vector2.new(drops.SpreadAngle[1], drops.SpreadAngle[2])
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Parent = rainPart
	model.Parent = self._folder
	return {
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
	}
end

function SpecialVisuals.OnEvent(self: SpecialVisuals, event: NetTypes.SpecialEvent, color: Color3, now: number)
	local phase = event.Phase
	local data: { [string]: any } = event.Data or {}
	local position = event.Position
	if phase == "Impact" and position ~= nil then
		local radius = if type(data.Radius) == "number" then data.Radius else 20.8
		local spray = if self._effects ~= nil then self._effects.Spray else nil
		if spray ~= nil then
			-- (VFX audit, 2026-10-09) the shockwave: the pack's swirl ring lying flat, as wide as the blast
			local slam = ShotVfxConfig.Slam
			spray(position + Vector3.new(0, 0.3, 0), Vector3.yAxis, color, "JumpRipple", math.min(radius * 2 / slam.SwirlSpan, slam.MaxScale), nil)
		else
			local part = newPart(Enum.PartType.Cylinder, "SlamShockwave", self._folder)
			part.Color = color
			part.Material = Enum.Material.Neon
			table.insert(self._shockwaves, { Part = part, Center = position, Radius = radius, Age = 0 })
		end
		local ring = if self._effects ~= nil then self._effects.Ring else nil
		if ring ~= nil then
			ring(position, radius, color) -- (ink VFX) globs burst out along the ground
		end
	elseif phase == "Throw" and position ~= nil and type(data.StormId) == "number" and typeof(data.Velocity) == "Vector3" then
		local part = newPart(Enum.PartType.Ball, "TempestCanister", self._folder)
		part.Size = Vector3.one * CANISTER_SIZE
		part.Color = color
		local canister: Canister = {
			StormId = data.StormId,
			Part = part,
			State = BombSim.newState(position, data.Velocity),
			SimTime = math.max(event.ServerTime, now - FRAMEWORK.RemoteFastForward),
			Color = color,
			DripLeft = ShotVfxConfig.ThrownDrip.Every,
			LastDrawn = nil,
			Thrown = event.ServerTime,
		}
		table.insert(self._canisters, canister)
	elseif phase == "Cloud" and position ~= nil and type(data.StormId) == "number" then
		removeCanister(self, data.StormId)
		removeCloud(self, data.StormId)
		local direction = if typeof(data.Direction) == "Vector3" then data.Direction else Vector3.zero
		local elapsed = if type(data.Elapsed) == "number" then data.Elapsed else 0
		table.insert(self._clouds, buildCloud(self, data.StormId, color, position, direction, event.ServerTime - elapsed))
	elseif phase == "CloudEnd" and type(data.StormId) == "number" then
		removeCanister(self, data.StormId)
		removeCloud(self, data.StormId)
	end
end

function SpecialVisuals.Step(self: SpecialVisuals, now: number, dt: number)
	for index = #self._shockwaves, 1, -1 do
		local wave = self._shockwaves[index]
		wave.Age += dt
		local k = math.clamp(wave.Age / SHOCKWAVE_TIME, 0, 1)
		if k >= 1 then
			wave.Part:Destroy()
			table.remove(self._shockwaves, index)
		else
			local radius = math.max(0.5, wave.Radius * (1 - (1 - k) ^ 3))
			wave.Part.Size = Vector3.new(0.3, radius * 2, radius * 2)
			wave.Part.Transparency = 0.25 + 0.75 * k
			wave.Part.CFrame = CFrame.new(wave.Center + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
	-- (audit 2026-11-12, client_gameplay#20) a canister or a cloud whose ending event was lost goes by itself
	for index = #self._canisters, 1, -1 do
		local canister = self._canisters[index]
		if now - canister.Thrown > CANISTER_MAX_AGE then
			if self._effects ~= nil then
				self._effects.Drop("canister:" .. canister.StormId)
			end
			canister.Part:Destroy()
			table.remove(self._canisters, index)
		end
	end
	for index = #self._clouds, 1, -1 do
		local cloud = self._clouds[index]
		if InkTempestSim.IsOver(now - cloud.StartTime - CLOUD_LINGER, STORM) then
			cloud.Model:Destroy()
			table.remove(self._clouds, index)
		end
	end
	for _, canister in self._canisters do
		local state = canister.State
		local steps = 0
		while state.Alive and canister.SimTime + STEP <= now + 1e-9 and steps < FRAMEWORK.MaxStepsPerFrame do
			BombSim.Step(state, self._canisterParams, self._world, STEP, nil)
			canister.SimTime += STEP
			steps += 1
		end
		canister.Part.CFrame = CFrame.new(state.Position) * CFrame.Angles(state.Age * 6, state.Age * 4, 0)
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
	end
	local clock = os.clock()
	for _, cloud in self._clouds do
		local elapsed = math.max(0, now - cloud.StartTime)
		local center = InkTempestSim.CloudPosition(cloud.Start, cloud.Direction, elapsed, STORM)
		local scale = InkTempestSim.VisualScale(elapsed, STORM)
		for _, puff in cloud.Puffs do
			local size = puff.Size * scale
			puff.Part.Size = Vector3.new(size, size * 0.68, size)
			local bob = math.sin(clock * 1.6 + puff.Bob) * 0.3
			puff.Part.CFrame = CFrame.new(center + puff.Offset * scale + Vector3.new(0, bob, 0))
		end
		cloud.RainPart.CFrame = CFrame.new(center - Vector3.new(0, STORM.Rain.DropBelowCloud, 0))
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
	end
end

function SpecialVisuals.Clear(self: SpecialVisuals)
	for _, wave in self._shockwaves do
		wave.Part:Destroy()
	end
	table.clear(self._shockwaves)
	for _, canister in self._canisters do
		canister.Part:Destroy()
	end
	table.clear(self._canisters)
	for _, cloud in self._clouds do
		cloud.Model:Destroy()
	end
	table.clear(self._clouds)
end

function SpecialVisuals.GetStats(self: SpecialVisuals): Stats
	return { Shockwaves = #self._shockwaves, Canisters = #self._canisters, Clouds = #self._clouds }
end

function SpecialVisuals.Destroy(self: SpecialVisuals)
	self:Clear()
end

return SpecialVisuals
