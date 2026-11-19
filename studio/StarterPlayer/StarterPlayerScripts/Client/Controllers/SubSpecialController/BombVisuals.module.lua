--!strict
--[[
	BombVisuals — client-only bombs: the local player's predicted bomb (drawn the frame the sub button
	is released) and every server bomb (BombEvent), each re-simulated with the shared BombSim at the
	fixed step against the client's own world, so it follows the same arc, bounces and roll as the
	server's. Server events correct it (Thrown adopts the prediction, Bounced resyncs, Exploded /
	Removed end it); corrections are blended through a decaying visual offset. Telegraph (INKWAVE
	fxHooks.js:553-565): the armed bomb pulses and swells to x1.35 while a ground danger ring of the
	blast radius fills with the fuse. Cosmetic only: nothing here decides paint or damage.
	A sub with Visual.Model (the Ink Grenade, 2026-10-03) is drawn as that model
	(ReplicatedStorage.WeaponModels.<Model>, pooled) with an ink-coloured band showing the thrower's
	team; the band takes the arming glow and the whole grenade swells.
	(ink VFX, 2026-10-08) With `effects` (SubSpecialController: ProjectileRenderer's ink API) a flying bomb
	trails ink (Trails.Grenade) and drops ink-mesh drips, each real bounce of its sim lays a small splat, and
	its trail fades where it ends (ShotVfxConfig ThrownDrip / Bounce).

		BombVisuals.new(folder, world, effects?): BombVisuals
		:SpawnPredicted(ownerId, subWeaponId, origin, velocity, color, now)
		:DefinitionFor(ownerId, subWeaponId): definition?   -- (2026-10-13) with the owner's grenade passives
		:OnEvent(event: NetTypes.BombEvent, color, localId?, now): Vector3?   -- blast position on "Exploded"
		:Step(now, dt)
		:Clear() / :Count() / :GetStats() / :Destroy()
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local WeaponTuning = require(ReplicatedStorage.Shared.Weapons.WeaponTuning) -- (2026-10-13) passive effects
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

-- (ink VFX) what a flying bomb draws besides itself (all optional together).
export type Effects = {
	Carry: (key: string, position: Vector3, color: Color3, preset: string) -> (),
	Drop: (key: string) -> (),
	Drip: (position: Vector3, velocity: Vector3, color: Color3) -> (),
	Splat: (position: Vector3, normal: Vector3, color: Color3, size: number) -> (),
	Ring: ((center: Vector3, radius: number, color: Color3) -> ())?,
	-- (VFX audit, 2026-10-09) a ShotVfxConfig.Sets set at a spot (the slam's swirl ripple)
	Spray: ((position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?) -> ())?,
}

-- A pooled copy of a sub's model (Visual.Model): parts around the grenade centre.
type BombModel = {
	Name: string,
	Parts: { BasePart },
	Offsets: { CFrame },
	Sizes: { Vector3 },
	Swell: number, -- the scale its parts were last sized for
}

type VisualBomb = {
	Key: string,
	OwnerId: number,
	Definition: any,
	Params: BombSim.Params,
	State: BombSim.State,
	SimTime: number,
	Color: Color3,
	Body: Part,
	Ring: Part,
	Fill: Part,
	FuseEndsAt: number?,
	Predicted: boolean,
	CreatedAt: number,
	Offset: Vector3,
	Spin: number,
	Ended: number?, -- os.clock when the local sim ended (waiting for the server's event)
	Model: BombModel?, -- Visual.Model copy (Body is then the ink band)
	InkKey: string, -- (ink VFX) its trail's key, stable when a prediction is adopted
	DripLeft: number, -- studs of flight before its next drip
	LastDrawn: Vector3?,
	Inking: boolean, -- trailing ink now (hysteresis: on above MinSpeed, off below half of it)
}

export type Stats = {
	Active: number,
	Predicted: number,
	Adopted: number,
	Dropped: number,
	Exploded: number,
}

local FRAMEWORK = SubWeaponConfig.Framework
local STEP = FRAMEWORK.SimulationStep
local SUBS = SubWeaponConfig.Subs :: any
local HIDDEN = CFrame.new(0, -10000, 0)
local PREDICTION_TIMEOUT = 1.2 -- seconds a local bomb waits for the server's Thrown
local END_TIMEOUT = 3 -- seconds a finished local sim waits for Exploded / Removed
local OFFSET_DECAY = 12
local RING_THICKNESS = 0.08
local MODELS_FOLDER = "WeaponModels" -- ReplicatedStorage.<this>.<Visual.Model>
-- The ink band around a model grenade (a cylinder turned upright), in grenade studs.
local BAND_HEIGHT = 0.2
local BAND_DIAMETER = 1.2
local BAND_LIFT = -0.12
local BAND_TURN = CFrame.Angles(0, 0, math.rad(90))

local BombVisuals = {}
BombVisuals.__index = BombVisuals

type Fields = {
	_folder: Folder,
	_world: BombSim.World,
	_bombs: { VisualBomb },
	_pool: { Part },
	_events: { BombSim.Event },
	_localCounter: number,
	_stats: Stats,
	_models: { BombModel }, -- pooled Visual.Model copies
	_effects: Effects?,
	_inkCounter: number,
}

export type BombVisuals = typeof(setmetatable({} :: Fields, BombVisuals))

local function newPart(shape: Enum.PartType, name: string): Part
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
	return part
end

function BombVisuals.new(folder: Folder, world: BombSim.World, effects: Effects?): BombVisuals
	local self: Fields = {
		_folder = folder,
		_world = world,
		_bombs = {},
		_pool = {},
		_events = {},
		_localCounter = 0,
		_stats = { Active = 0, Predicted = 0, Adopted = 0, Dropped = 0, Exploded = 0 },
		_models = {},
		_effects = effects,
		_inkCounter = 0,
	}
	return setmetatable(self, BombVisuals)
end

local function take(self: BombVisuals, shape: Enum.PartType, name: string): Part
	for index = #self._pool, 1, -1 do
		local part = self._pool[index]
		if part.Shape == shape then
			table.remove(self._pool, index)
			part.Name = name
			part.Transparency = 0
			return part
		end
	end
	local part = newPart(shape, name)
	part.Parent = self._folder
	return part
end

local function release(self: BombVisuals, part: Part)
	part.CFrame = HIDDEN
	table.insert(self._pool, part)
end

-- A copy of the sub's model (ReplicatedStorage.WeaponModels.<name>), from the pool when possible.
local function takeModel(self: BombVisuals, name: any): BombModel?
	if type(name) ~= "string" then
		return nil
	end
	for index = #self._models, 1, -1 do
		local pooled = self._models[index]
		if pooled.Name == name and (pooled.Parts[1] :: BasePart?) ~= nil and pooled.Parts[1].Parent ~= nil then
			table.remove(self._models, index)
			return pooled
		end
	end
	local folder = ReplicatedStorage:FindFirstChild(MODELS_FOLDER)
	local template = if folder ~= nil then folder:FindFirstChild(name) else nil
	if template == nil or not template:IsA("Model") or template.PrimaryPart == nil then
		return nil
	end
	local pivot = (template.PrimaryPart :: BasePart).CFrame
	local model: BombModel = { Name = name, Parts = {}, Offsets = {}, Sizes = {}, Swell = 1 }
	for _, item in template:GetDescendants() do
		if item:IsA("BasePart") and item ~= template.PrimaryPart then
			local part = item:Clone()
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.CFrame = HIDDEN
			part.Parent = self._folder
			table.insert(model.Parts, part)
			table.insert(model.Offsets, pivot:ToObjectSpace(item.CFrame))
			table.insert(model.Sizes, item.Size)
		end
	end
	if #model.Parts == 0 then
		return nil
	end
	return model
end

local function hideModel(model: BombModel)
	for _, part in model.Parts do
		part.CFrame = HIDDEN
	end
end

local function create(self: BombVisuals, key: string, ownerId: number, definition: any, color: Color3): VisualBomb
	local diameter = definition.Visual.Diameter
	local model = takeModel(self, definition.Visual.Model)
	local body = if model ~= nil then take(self, Enum.PartType.Cylinder, "GrenadeBand") else take(self, Enum.PartType.Ball, "Bomb")
	body.Size = if model ~= nil then Vector3.new(BAND_HEIGHT, BAND_DIAMETER, BAND_DIAMETER) else Vector3.one * diameter
	body.Color = color
	body.Material = Enum.Material.SmoothPlastic
	local ring = take(self, Enum.PartType.Cylinder, "DangerRing")
	ring.Color = color
	ring.Material = Enum.Material.SmoothPlastic
	ring.Transparency = 1
	local fill = take(self, Enum.PartType.Cylinder, "DangerFill")
	fill.Color = color
	fill.Material = Enum.Material.SmoothPlastic
	fill.Transparency = 1
	self._inkCounter += 1
	return {
		Key = key,
		OwnerId = ownerId,
		Definition = definition,
		Params = BlastMath.BombParams(definition),
		State = BombSim.newState(Vector3.zero, Vector3.zero),
		SimTime = 0,
		Color = color,
		Body = body,
		Ring = ring,
		Fill = fill,
		FuseEndsAt = nil,
		Predicted = false,
		CreatedAt = os.clock(),
		Offset = Vector3.zero,
		Spin = 0,
		Ended = nil,
		Model = model,
		InkKey = "bomb:" .. self._inkCounter,
		DripLeft = ShotVfxConfig.ThrownDrip.Every,
		LastDrawn = nil,
		Inking = false,
	}
end

local function destroyBomb(self: BombVisuals, bomb: VisualBomb)
	local effects = self._effects
	if effects ~= nil then
		effects.Drop(bomb.InkKey)
	end
	release(self, bomb.Body)
	release(self, bomb.Ring)
	release(self, bomb.Fill)
	local model = bomb.Model
	if model ~= nil then
		bomb.Model = nil
		hideModel(model)
		table.insert(self._models, model)
	end
	local index = table.find(self._bombs, bomb)
	if index ~= nil then
		table.remove(self._bombs, index)
	end
end

-- Advances a bomb's sim to `now` (server time) in whole fixed steps. `live`: the steps happen now (its real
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
	end
	if not state.Alive and bomb.Ended == nil then
		bomb.Ended = os.clock()
	end
end

local function drawPosition(bomb: VisualBomb): Vector3
	return bomb.State.Position + bomb.Offset
end

-- Restarts a bomb's sim from an authoritative sample, keeping its drawn position continuous.
local function resync(self: BombVisuals, bomb: VisualBomb, position: Vector3, velocity: Vector3, time: number, fuseEndsAt: number?, now: number)
	local before = drawPosition(bomb)
	local state = BombSim.newState(position, velocity)
	if fuseEndsAt ~= nil then
		state.Armed = true
		state.FuseLeft = math.max(0, fuseEndsAt - time)
	end
	bomb.State = state
	bomb.SimTime = math.max(time, now - FRAMEWORK.RemoteFastForward)
	bomb.FuseEndsAt = fuseEndsAt
	bomb.Ended = nil
	catchUp(self, bomb, now, FRAMEWORK.MaxStepsPerFrame * 2)
	local offset = before - bomb.State.Position
	bomb.Offset = if offset.Magnitude < 12 then offset else Vector3.zero
end

-- (2026-10-13, Weapons screen) a thrower's sub with their grenade passives (the owner's record Passives_Utility, as
-- BombService reads it): the arc, fuse and danger ring follow the derived numbers.
function BombVisuals.DefinitionFor(_self: BombVisuals, ownerId: number?, subWeaponId: string): any
	if type(SUBS[subWeaponId]) ~= "table" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder) -- (audit 2026-11-12, client_gameplay#62)
	local record = if folder ~= nil and ownerId ~= nil then folder:FindFirstChild(tostring(ownerId)) else nil
	local ids = if record ~= nil then WeaponTuning.decode(record:GetAttribute(WeaponTuning.Attribute("Utility"))) else {}
	return WeaponTuning.resolve(subWeaponId, ids)
end

function BombVisuals.SpawnPredicted(self: BombVisuals, ownerId: number, subWeaponId: string, origin: Vector3, velocity: Vector3, color: Color3, now: number)
	local definition = self:DefinitionFor(ownerId, subWeaponId)
	if type(definition) ~= "table" then
		return
	end
	self._localCounter += 1
	local bomb = create(self, "local" .. self._localCounter, ownerId, definition, color)
	bomb.State = BombSim.newState(origin, velocity)
	bomb.SimTime = now
	bomb.Predicted = true
	table.insert(self._bombs, bomb)
	self._stats.Predicted += 1
end

local function findByKey(self: BombVisuals, key: string): VisualBomb?
	for _, bomb in self._bombs do
		if bomb.Key == key then
			return bomb
		end
	end
	return nil
end

local function oldestPrediction(self: BombVisuals, ownerId: number): VisualBomb?
	for _, bomb in self._bombs do
		if bomb.Predicted and bomb.OwnerId == ownerId then
			return bomb
		end
	end
	return nil
end

--[[
	Applies a server BombEvent. Returns the drawn position of the bomb for "Exploded" (FX), or nil.
	`localId` is the local player's CombatantId (its Thrown adopts the pending prediction).
]]
function BombVisuals.OnEvent(self: BombVisuals, event: NetTypes.BombEvent, color: Color3, localId: number?, now: number): Vector3?
	local key = tostring(event.BombId)
	local bomb = findByKey(self, key)
	local kind = event.Kind
	if kind == "Thrown" then
		if bomb ~= nil then
			return nil
		end
		local velocity = event.Velocity or Vector3.zero
		local predicted = if localId ~= nil and event.OwnerId == localId then oldestPrediction(self, localId) else nil
		if predicted ~= nil then
			predicted.Key = key
			predicted.Predicted = false
			resync(self, predicted, event.Position, velocity, event.ServerTime, nil, now)
			self._stats.Adopted += 1
			return nil
		end
		local definition = self:DefinitionFor(event.OwnerId, event.SubWeaponId)
		if type(definition) ~= "table" then
			return nil
		end
		local created = create(self, key, event.OwnerId, definition, color)
		created.State = BombSim.newState(event.Position, velocity)
		created.SimTime = math.max(event.ServerTime, now - FRAMEWORK.RemoteFastForward)
		table.insert(self._bombs, created)
		catchUp(self, created, now, FRAMEWORK.MaxStepsPerFrame * 2)
		return nil
	end
	if bomb == nil then
		if kind == "Exploded" then
			self._stats.Exploded += 1
			return event.Position
		end
		return nil
	end
	if kind == "Bounced" then
		resync(self, bomb, event.Position, event.Velocity or Vector3.zero, event.ServerTime, event.FuseEndsAt, now)
		return nil
	elseif kind == "Exploded" then
		self._stats.Exploded += 1
		destroyBomb(self, bomb)
		return event.Position
	end
	destroyBomb(self, bomb) -- Removed
	return nil
end

local function pulse(self: BombVisuals, bomb: VisualBomb, now: number, clock: number, dt: number)
	local definition = bomb.Definition
	local fuseEndsAt = bomb.FuseEndsAt
	local armed = bomb.State.Armed
	local k = 0
	if armed then
		local left = if fuseEndsAt ~= nil then fuseEndsAt - now else bomb.State.FuseLeft
		k = math.clamp(1 - left / definition.Fuse, 0, 1)
	end
	local position = drawPosition(bomb)
	local diameter = definition.Visual.Diameter * (1 + k * definition.Telegraph.Swell + math.sin(clock * 40) * 0.03 * k)
	local body = bomb.Body
	body.Size = Vector3.one * diameter
	if armed then
		local glow = (math.sin(clock * (10 + k * 30)) * 0.5 + 0.5) * (0.4 + k * 1.8)
		body.Color = bomb.Color:Lerp(Color3.new(1, 1, 1), math.clamp(glow * 0.35, 0, 0.7))
		body.Material = if glow > 0.9 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		local radius = definition.Blast.Radius
		local ground = position - Vector3.new(0, definition.Bounce.SurfaceOffset, 0)
		local flat = CFrame.new(ground + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
		bomb.Ring.Size = Vector3.new(RING_THICKNESS, radius * 2, radius * 2)
		bomb.Ring.Transparency = 0.82
		bomb.Ring.CFrame = flat
		local fillRadius = math.max(0.2, radius * k)
		bomb.Fill.Size = Vector3.new(RING_THICKNESS * 1.5, fillRadius * 2, fillRadius * 2)
		bomb.Fill.Transparency = 0.6
		bomb.Fill.CFrame = flat + Vector3.new(0, 0.01, 0)
	end
	bomb.Spin += (if armed then 2 else 10) * dt
	local pose = CFrame.new(position) * CFrame.Angles(bomb.Spin, bomb.Spin * 0.7, 0)
	-- (ink VFX) in flight: an ink trail and drips; once it slows down (rolling, resting) the trail fades
	local effects = self._effects
	if effects ~= nil then
		local velocity = bomb.State.Velocity
		local last = bomb.LastDrawn
		bomb.LastDrawn = position
		local speed = velocity.Magnitude
		local minSpeed = ShotVfxConfig.ThrownDrip.MinSpeed
		-- (playtest) a roll near MinSpeed flickered the trail on and off every frame: start above it, stop
		-- only below half of it
		if speed >= minSpeed then
			bomb.Inking = true
		elseif speed < minSpeed * 0.5 then
			bomb.Inking = false
		end
		if bomb.Inking then
			effects.Carry(bomb.InkKey, position, bomb.Color, "Grenade")
			if last ~= nil and speed >= minSpeed then
				bomb.DripLeft -= (position - last).Magnitude
				if bomb.DripLeft <= 0 then
					bomb.DripLeft = ShotVfxConfig.ThrownDrip.Every
					effects.Drip(position, velocity, bomb.Color)
				end
			end
		else
			effects.Drop(bomb.InkKey)
		end
	end
	local model = bomb.Model
	if model == nil then
		body.CFrame = pose
		return
	end
	-- Model grenade: the parts swell with the same factor; Body is the ink band around its middle.
	local swell = diameter / definition.Visual.Diameter
	local resize = math.abs(swell - model.Swell) > 0.004
	if resize then
		model.Swell = swell
	end
	for index, part in model.Parts do
		local offset = model.Offsets[index]
		if resize then
			part.Size = model.Sizes[index] * swell
		end
		part.CFrame = pose * (offset.Rotation + offset.Position * swell)
	end
	body.Size = Vector3.new(BAND_HEIGHT, BAND_DIAMETER, BAND_DIAMETER) * swell
	body.CFrame = pose * CFrame.new(0, BAND_LIFT * swell, 0) * BAND_TURN
end

function BombVisuals.Step(self: BombVisuals, now: number, dt: number)
	local clock = os.clock()
	local decay = math.exp(-OFFSET_DECAY * dt)
	local index = 1
	while index <= #self._bombs do
		local bomb = self._bombs[index]
		local expired = (bomb.Predicted and clock - bomb.CreatedAt > PREDICTION_TIMEOUT)
			or (bomb.Ended ~= nil and clock - (bomb.Ended :: number) > END_TIMEOUT)
		if expired then
			self._stats.Dropped += 1
			destroyBomb(self, bomb)
		else
			catchUp(self, bomb, now, FRAMEWORK.MaxStepsPerFrame, true)
			bomb.Offset *= decay
			if bomb.State.Alive or bomb.State.Armed then
				pulse(self, bomb, now, clock, dt)
			else
				-- Lost / expired locally: hide until the server's event cleans it up.
				bomb.Body.CFrame = HIDDEN
				bomb.Ring.CFrame = HIDDEN
				bomb.Fill.CFrame = HIDDEN
				if bomb.Model ~= nil then
					hideModel(bomb.Model)
				end
			end
			index += 1
		end
	end
	self._stats.Active = #self._bombs
end

function BombVisuals.Clear(self: BombVisuals)
	for index = #self._bombs, 1, -1 do
		destroyBomb(self, self._bombs[index])
	end
end

function BombVisuals.Count(self: BombVisuals): number
	return #self._bombs
end

function BombVisuals.GetStats(self: BombVisuals): Stats
	local copy = table.clone(self._stats)
	copy.Active = #self._bombs
	return copy
end

function BombVisuals.Destroy(self: BombVisuals)
	self:Clear()
	for _, part in self._pool do
		part:Destroy()
	end
	table.clear(self._pool)
	for _, model in self._models do
		for _, part in model.Parts do
			part:Destroy()
		end
	end
	table.clear(self._models)
end

return BombVisuals
