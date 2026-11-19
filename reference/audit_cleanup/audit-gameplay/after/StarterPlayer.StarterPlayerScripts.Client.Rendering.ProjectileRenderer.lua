--!strict
--[[
	ProjectileRenderer — pooled visual projectiles and impact bursts for local predictions and remote
	ShotFired events. Purely cosmetic: it never paints, never damages and never decides anything.

	Visual rounds run the SAME fixed-step integrator as the server (Shared/Weapons/Ballistics) and are
	drawn interpolated between steps. They stop at world geometry (Shared/Weapons/WorldQuery rules) and,
	for local predictions, at hostile hurtboxes supplied by the weapon (predicted hits), then play an
	impact burst in the shooter's ink colour.

	Public API (CONTRACTS §7):
		:Spawn(kind, origin, velocity, data?): number
			data: Params (Ballistics.Params, required for a gravity round; default straight 1 s),
			      Radius, Color, Age (fast-forward seconds), Predicted, ImpactSize,
			      HitTargets: () -> { HitTarget }, OnImpact: (ImpactInfo) -> ()
	Additive: :Cancel(id), :PlayImpact(position, normal, color, size), :GetStats(), :Clear().
	Chat 12 visuals (additive): Spawn data `Delay` (seconds before the round leaves, e.g. staggered
	slosher globs) and `OnExpire(position)` (lifetime ended without an impact: blaster mid-air bursts);
	:PlayBurst(position, color, radius) (spherical explosion), :PlayBeam(from, to, color, width)
	(charger shot streak), :SetLaser(key, provider?, color?, ttl?) (laser sights that follow a live
	provider every frame; nil provider or `ttl` seconds without a refresh removes them).
	Instances: a client-only Workspace folder with pooled Parts (no Instance per shot).
	Owner: Chat 07.
	Ink RPG (2026-10-03, additive): Spawn kind "Rocket" draws the round as a pooled rocket (ivory body,
	ink-coloured nose, fins, flame + smoke trail, glow); :PlayExplosion(position, color, radius) plays a
	fireball (fire, smoke, sparks, white-hot flash, light; since the VFX audit of 2026-10-09 its ink is the pack's
	burst, not an ink core sphere, plain globs and a ring) and fires
	Exploded(position, radius) (FXController shakes the camera).
	Shot VFX (2026-10-08, the user's commSplats2 pack + reference video; ShotVfx, Shared/Config/ShotVfxConfig,
	reference/shot_vfx/CHANGES.md): an ink round is the pack's trail behind a smaller copy of the old ink blob,
	shedding ink-mesh drips; the trail fades out where the round ended. :PlayImpact plays the pack's ground
	splat (or, for a round that hit a body, its burst) + ink-mesh globs instead of the flat droplet;
	:PlayBeam draws the charger shot as a fading ribbon in the trail's style. Same API, same pooling.
	(all guns and utilities, 2026-10-08) every shot plays a muzzle splash where its rounds leave (rounds that
	leave together in a frame, a shotgun's pellets, are one bigger splash; the charger's beam and the rocket a
	bigger one); a charging laser sight grows an ink orb at its muzzle; rockets trail ink and drip; a fireball
	also bursts in ink (the pack's swirl, splat, sparks, specks). Additive API for the utilities
	(SubSpecialController): :CarryInk(key, position, color, preset) / :DropInk(key) (an ink trail following a
	grenade or canister), :DripInk(position, velocity, color, width?, style?), :PlayInkRing(center, radius, color),
	:PlayMuzzle(origin, direction, color, rounds?, scale?). (teleport, 2026-10-09, MapController's Super Jump)
	:PlayInkSet(position, direction, color, set, scale?, range?) and :FieldInk(key, position, radius, color, preset).
	(VFX audit, 2026-10-09, FXController's recipes) :PlayInkSplat(position, normal, color, size, body?) and
	:PlayInkGlobs(position, direction, color, count, scale?, speed?, spread?); big impacts of one ink at one spot
	within half a second are drawn once; :PlayBurst draws the pack's ink burst (no sphere).
	(2026-10-11, user request) The shooter's own (Predicted) round that leaves within ShotVfxConfig.Trail.NearSpawn studs
	of the camera (first person) draws nothing until it is Trail.NearStart studs out, then its head fades in over
	NearFade: the trail's near end never fills the screen. Third-person cameras are farther away, so nothing changes there.
	(muzzle shot, 2026-10-11, reference/muzzle_vfx) :HintMuzzle(origin, barrel) (FXController, for every local and
	remote gun shot): the frame's shot leaving `origin` comes out of `barrel`, the shooter's visible gun tip, so its
	muzzle effect is ShotVfx's muzzle shot riding that barrel; shots without a hint keep the splash where they leave.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Types = require(ReplicatedStorage.Shared.Types.Core)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local ShotVfx = require(script.ShotVfx)

type ImpactInfo = Combat.ImpactInfo
type HitTarget = WeaponClient.HitTarget

type Visual = {
	Id: number,
	Kind: string,
	State: Ballistics.State,
	Params: Ballistics.Params,
	Radius: number,
	Color: Color3,
	Predicted: boolean,
	ImpactSize: number,
	HitTargets: (() -> { HitTarget })?,
	OnImpact: ((ImpactInfo, Vector3?) -> ())?,
	OnExpire: ((position: Vector3) -> ())?,
	-- (Chat 37) trail drip events of predicted rounds, at the server's distances (Simulator: first at TrailFirst
	-- studs of flight, then every TrailEvery), for the local player's predicted ink
	TrailEvery: number?,
	TrailCounter: number,
	OnTrail: ((position: Vector3, direction: Vector3) -> ())?,
	Previous: Vector3,
	Accumulator: number,
	Part: BasePart,
	Rocket: Rocket?, -- "Rocket" kind: the pooled rocket drawn instead of Part
	Alive: boolean,
	-- (shot VFX) the round's width (drips), whether it was drawn yet (its trail runs from then), the studs
	-- of flight toward its next drip, and where it ended (the trail's last point)
	Width: number,
	Drawn: boolean,
	DripCounter: number,
	Finish: Vector3?,
	-- (2026-10-11) the shooter's own round that left near the camera (first person): drawn from Trail.NearStart
	-- studs out, its head fading in (ShotVfx.nearReveal)
	NearCamera: boolean,
}

-- Ink RPG: a pooled rocket. Parts are placed in the rocket frame (-Z = flight direction).
type Rocket = {
	Parts: { BasePart },
	Offsets: { CFrame },
	Nose: BasePart,
	Emitters: { ParticleEmitter },
	Light: PointLight,
	Trail: Trail,
	Far: boolean?, -- (audit 2026-11-13, client_gameplay#21) dark past the tier's distance (FireFollowsTier)
}

-- Ink RPG: a pooled explosion anchor (emitters fire once per explosion; particles live in the world).
type ExplosionFx = {
	Anchor: BasePart,
	Fire: ParticleEmitter,
	Smoke: ParticleEmitter,
	Sparks: ParticleEmitter,
	Light: PointLight,
	FreeAt: number,
}

type Flare = { Light: PointLight, Age: number, Duration: number, Brightness: number }

type Burst = {
	Part: BasePart,
	Mesh: SpecialMesh,
	Age: number,
	Duration: number,
	Size: number,
	CFrame: CFrame,
	Sphere: boolean, -- Chat 12: explosion (grows uniformly) instead of a flat droplet
}

-- Chat 12: a laser sight following its provider.
type Laser = {
	Part: BasePart,
	Provider: WeaponClient.LaserProvider,
	Expires: number,
}

export type Stats = {
	Active: number,
	Bursts: number,
	Spawned: number,
	Impacts: number,
	PooledRounds: number,
	PooledBursts: number,
	Explosions: number, -- Chat 12: PlayBurst calls
	Beams: number, -- Chat 12: PlayBeam calls
	Lasers: number, -- Chat 12: live laser sights
	Rockets: number, -- Ink RPG: live rockets
	Fireballs: number, -- Ink RPG: PlayExplosion calls
	MuzzleMisses: number, -- (muzzle shot) gun shots with no barrel: their splash played where they left
	Vfx: ShotVfx.Stats?, -- (shot VFX) trails / drips / impact particles / ribbons
}

local FRAMEWORK = WeaponData.Framework
local STEP = FRAMEWORK.SimulationStep
local MAX_ROUNDS = 160
local MAX_BURSTS = 48
local ROUND_STRETCH = 2.4 -- visual length / width of a round
local MIN_ROUND_WIDTH = 0.6
local HEAD_SCALE = ShotVfxConfig.Head.Scale -- (shot VFX) the ink blob rides at the head of its trail, smaller
local DRIP = ShotVfxConfig.Drip
local MUZZLE = ShotVfxConfig.Muzzle
local MUZZLE_SHOT = ShotVfxConfig.MuzzleShot
local ORB = ShotVfxConfig.Orb
local MUZZLE_MAX_AGE = 0.3 -- a remote round already this old (fast-forwarded) plays no muzzle splash
local DEFAULT_PARAMS: Ballistics.Params = { StraightTime = math.huge, Gravity = 0, Drag = 0, Lifetime = 1 }
local HIDDEN_CFRAME = CFrame.new(0, -10000, 0)
local FOLDER_NAME = "InkwaveProjectiles"

local log = Log.new("ProjectileRenderer")

local ProjectileRenderer = {
	Name = "ProjectileRenderer",
	Dependencies = {},
	-- Ink RPG: (position, radius) of every PlayExplosion (FXController adds the camera shake).
	Exploded = Signal.new() :: Types.Signal<Vector3, number>,
}

local maid = Maid.new()
local folder: Folder? = nil
local query: WorldQuery.Query? = nil
local queryAge = 0
local visuals: { Visual } = {}
local byId: { [number]: Visual } = {}
local roundPool: { BasePart } = {}
local bursts: { Burst } = {}
local burstPool: { Burst } = {}
local nextId = 0
local counters = { Spawned = 0, Impacts = 0, Bursts = 0, Beams = 0, MuzzleMisses = 0 }
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
-- Chat 12 visuals.
local lasers: { [string]: Laser } = {}
local MAX_LASERS = 24
local EXPLOSION_DURATION = 0.32
-- (shot VFX) trails, drips, impact particles and charger ribbons
local vfx: ShotVfx.ShotVfx? = nil
local vfxTierAge = math.huge
local vfxTierName = "Medium" -- (audit 2026-11-13, client_gameplay#21) the tier last given to the shot VFX
-- the combatant hit by the round whose impact is playing (PlayImpact plays the body burst for it)
local impactBody: number? = nil
-- (all guns) this frame's muzzle splashes, one per shot: rounds leaving together are grouped
type MuzzleShot = { Origin: Vector3, Direction: Vector3, Color: Color3, Rounds: number, Scale: number?, External: boolean? }
local muzzleQueue: { MuzzleShot } = {}
-- (muzzle shot, 2026-10-11) this frame's barrels: the shot leaving Origin comes out of Barrel (FXController's hints)
type BarrelHint = { Origin: Vector3, Barrel: Attachment }
local barrelHints: { BarrelHint } = {}
local MAX_BARREL_HINTS = 64 -- a frame's hints (a renderer that never steps keeps no more)
-- (charge beam, 2026-11-05) laser key -> its shooter's visible barrel (FXController: the puppet's "Muzzle" attachment)
local laserBarrels: ((key: string) -> Attachment?)? = nil
-- (charge beam) this frame's charger shots: drawn in the flush, from the hinted shooter's barrel tip
type PendingBeam = { From: Vector3, To: Vector3, Color: Color3, Width: number }
local pendingBeams: { PendingBeam } = {}
-- Ink RPG visuals.
local ROCKET_KIND = "Rocket"
local MAX_POOLED_ROCKETS = 12
local MAX_EXPLOSION_FX = 6
local EXPLOSION_FX_HOLD = 2.5 -- seconds an explosion anchor waits before reuse (its smoke lifetime)
local FLARE_DURATION = 0.45
local FLARE_BRIGHTNESS = 7
local FIREBALL_REFERENCE_RADIUS = 12 -- particle sizes are tuned for this radius and scale with it
local ROCKET_IVORY = Color3.fromRGB(236, 232, 222)
local ROCKET_DARK = Color3.fromRGB(58, 60, 74)
local FIRE_LIGHT = Color3.fromRGB(255, 170, 80)
local FX_TEXTURES = {
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	Circle = "rbxasset://textures/whiteCircle.png",
}
local FIRE_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 204)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 168, 60)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 36, 18)),
})
local SMOKE_COLORS = ColorSequence.new(Color3.fromRGB(64, 64, 70), Color3.fromRGB(150, 150, 156))
local rocketPool: { Rocket } = {}
local rocketsLive = 0
local explosionFx: { ExplosionFx } = {}
local flares: { Flare } = {}
local fireballs = 0

local function getFolder(): Folder
	local current = folder
	if current ~= nil and current.Parent ~= nil then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	-- (2026-11-04, FinalWeapons build; reference/final_weapons/build/lead/CHANGES.md) Edit-mode specs and previews make
	-- one of these per fresh loader: keep them out of a place save (no effect in a running game)
	if not game:GetService("RunService"):IsRunning() then
		created.Archivable = false
	end
	created.Parent = Workspace
	folder = created
	return created
end

local function getQuery(): WorldQuery.Query
	local current = query
	if current == nil then
		local created = WorldQuery.new({ getFolder() :: Instance })
		query = created
		return created
	end
	return current
end

-- (shot VFX) the client's graphics tier, FXController's rules (GraphicsQuality setting + Roblox level); the
-- units are read on demand (no Loader dependency: this renderer stays a leaf)
local warnedTier = false -- (audit 2026-11-13, Round 5, client_gameplay#48) a failed lookup is logged once
local function graphicsTier(): string
	local ok, tier = pcall(function(): string
		local controllers = script.Parent.Parent:FindFirstChild("Controllers")
		local fx = controllers and controllers:FindFirstChild("FXController")
		local qualityModule = fx and fx:FindFirstChild("Quality")
		local settingsModule = controllers and controllers:FindFirstChild("SettingsController")
		if qualityModule == nil then
			error("FXController.Quality not found", 0) -- (cg#48) Medium, logged once below
		end
		local Quality = require(qualityModule :: ModuleScript) :: any
		local setting: any = "Auto"
		if settingsModule ~= nil then
			local settings = require(settingsModule :: ModuleScript) :: any
			local okValue, value = pcall(settings.GetValue, settings, "GraphicsQuality")
			if okValue and value ~= nil then
				setting = value
			end
		end
		local saved: number? = nil
		pcall(function()
			saved = Quality.levelFromSaved(UserSettings():GetService("UserGameSettings").SavedQualityLevel)
		end)
		-- (audit 2026-11-13, client_gameplay#8) the screen's tier for Automatic while SharedAuto is on (nil = off)
		local device = if type(Quality.sharedDevice) == "function" then Quality.sharedDevice() else nil
		local resolved = Quality.resolve(setting, saved, nil, device)
		-- (2026-11-02, FinalSettings) the Particles setting caps the ink VFX's tier (High = the graphics tier alone)
		if settingsModule ~= nil and type(Quality.capTier) == "function" then
			local settings = require(settingsModule :: ModuleScript) :: any
			local okParticles, particles = pcall(settings.GetValue, settings, "Particles")
			if okParticles then
				resolved = Quality.capTier(resolved, particles)
			end
		end
		return resolved
	end)
	if ok and type(tier) == "string" then
		vfxTierName = tier -- (audit 2026-11-13, client_gameplay#21) the tier the shot VFX get, kept for the fireball and rockets
		return tier
	end
	if not warnedTier then
		warnedTier = true
		log:Warn("graphics tier lookup failed, using Medium: %s", tostring(tier))
	end
	vfxTierName = "Medium"
	return "Medium"
end

local function configurePart(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0.12
	part.Size = Vector3.one
	part.CFrame = HIDDEN_CFRAME
end

local getVfx: () -> ShotVfx.ShotVfx

local function newRoundPart(): BasePart
	local part = Instance.new("Part")
	part.Name = "Round"
	configurePart(part)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	getVfx():DecorateRound(part) -- (shot VFX) the trail it draws while flying
	part.Parent = getFolder()
	return part
end

local function takeRoundPart(): BasePart
	local part = table.remove(roundPool)
	if part ~= nil and part.Parent ~= nil then
		return part
	end
	return newRoundPart()
end

local function releaseRoundPart(part: BasePart)
	part.CFrame = HIDDEN_CFRAME
	if #roundPool < MAX_ROUNDS then
		table.insert(roundPool, part)
	else
		part:Destroy()
	end
end

getVfx = function(): ShotVfx.ShotVfx
	local current = vfx
	if current ~= nil then
		return current
	end
	local created = ShotVfx.new({
		Parent = getFolder(),
		ReleaseRound = releaseRoundPart,
		Camera = function(): Vector3?
			local camera = Workspace.CurrentCamera
			return if camera ~= nil then camera.CFrame.Position else nil
		end,
		Ground = function(origin: Vector3, displacement: Vector3): Vector3?
			local hit = getQuery():Cast(origin, displacement)
			return if hit ~= nil then hit.Position else nil
		end,
		Tier = graphicsTier(),
	})
	vfx = created
	vfxTierAge = 0
	return created
end

-- (all guns) a round leaving `origin` along `direction`: grouped with the frame's other rounds of the same shot.
local function queueMuzzle(origin: Vector3, direction: Vector3, color: Color3, scale: number?, external: boolean?)
	if direction.Magnitude < 1e-3 then
		return
	end
	local unit = direction.Unit
	for _, entry in muzzleQueue do
		if entry.Color == color and (entry.Origin - origin).Magnitude <= MUZZLE.Group and (entry.External == true) == (external == true) then
			entry.Rounds += 1
			entry.Direction += unit
			return
		end
	end
	table.insert(muzzleQueue, { Origin = origin, Direction = unit, Color = color, Rounds = 1, Scale = scale, External = external })
end

-- (muzzle shot) the hinted barrel of the frame's shot leaving `origin` (the nearest hint within HintRadius)
local function barrelFor(origin: Vector3): Attachment?
	local best: Attachment? = nil
	local bestGap = MUZZLE_SHOT.HintRadius
	for _, hint in barrelHints do
		local gap = (hint.Origin - origin).Magnitude
		if gap <= bestGap and hint.Barrel.Parent ~= nil then
			best = hint.Barrel
			bestGap = gap
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- Impact bursts
------------------------------------------------------------------------------------------------

local function takeBurst(): Burst
	local burst = table.remove(burstPool)
	if burst ~= nil and burst.Part.Parent ~= nil then
		return burst
	end
	local part = Instance.new("Part")
	part.Name = "ImpactBurst"
	configurePart(part)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = getFolder()
	return { Part = part, Mesh = mesh, Age = 0, Duration = EXPLOSION_DURATION, Size = 1, CFrame = HIDDEN_CFRAME, Sphere = true }
end

local function pushBurst(): Burst
	if #bursts >= MAX_BURSTS then
		return table.remove(bursts, 1) :: Burst
	end
	return takeBurst()
end

-- (VFX audit, 2026-10-09) Big ink impacts drawn lately. A bomb's or special's own splat and the PaintImpactBig of the
-- paint it lays (FXController) are one splash: a big impact of the same ink within Impact.Dedupe.Radius x its size of
-- one drawn in the last Dedupe.Window seconds is not drawn again (either may arrive first).
type RecentImpact = { Position: Vector3, Size: number, Color: Color3, At: number }
local recentImpacts: { RecentImpact } = {}

local function repeatsBigImpact(position: Vector3, size: number, color: Color3): boolean
	local dedupe = ShotVfxConfig.Impact.Dedupe
	if size < dedupe.MinSize then
		return false
	end
	local now = os.clock()
	for index = #recentImpacts, 1, -1 do
		local entry = recentImpacts[index]
		if now - entry.At > dedupe.Window then
			table.remove(recentImpacts, index)
		elseif entry.Color == color and (entry.Position - position).Magnitude <= math.max(entry.Size, size) * dedupe.Radius then
			return true
		end
	end
	table.insert(recentImpacts, { Position = position, Size = size, Color = color, At = now })
	return false
end

function ProjectileRenderer:PlayImpact(position: Vector3, normal: Vector3, color: Color3, size: number)
	if typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" or typeof(color) ~= "Color3" or type(size) ~= "number" then
		error("ProjectileRenderer:PlayImpact: expected (Vector3, Vector3, Color3, number)", 2)
	end
	-- (shot VFX) the pack's ground splat on the surface (+ ink globs), or its burst where a round hit a body
	counters.Impacts += 1
	local drawn = math.max(size, 0.5)
	if repeatsBigImpact(position, drawn, color) then
		return -- (VFX audit) the same big splash was just drawn here
	end
	getVfx():Impact(position, normal, color, drawn, impactBody ~= nil)
end

-- Chat 12: an ink explosion of `radius` studs (blaster bursts). (VFX audit, 2026-10-09) the pack's ink burst (swirl,
-- splat, sparks, specks + globs) instead of the old solid ink sphere.
function ProjectileRenderer:PlayBurst(position: Vector3, color: Color3, radius: number)
	if typeof(position) ~= "Vector3" or typeof(color) ~= "Color3" or type(radius) ~= "number" then
		error("ProjectileRenderer:PlayBurst: expected (Vector3, Color3, number)", 2)
	end
	counters.Bursts += 1
	local size = math.max(radius, 0.5)
	if not repeatsBigImpact(position, size, color) then
		getVfx():Impact(position, Vector3.yAxis, color, size, true)
	end
end

local function stepBursts(dt: number)
	local index = 1
	while index <= #bursts do
		local burst = bursts[index]
		burst.Age += dt
		local t = burst.Age / burst.Duration
		if t >= 1 then
			burst.Part.CFrame = HIDDEN_CFRAME
			table.remove(bursts, index)
			table.insert(burstPool, burst)
		else
			burst.Mesh.Scale = Vector3.one * burst.Size * (0.3 + 0.7 * math.sqrt(t))
			burst.Part.Transparency = 0.1 + 0.9 * t * t
			table.insert(moveParts, burst.Part)
			table.insert(moveCFrames, burst.CFrame)
			index += 1
		end
	end
end

------------------------------------------------------------------------------------------------
-- Chat 12: beams (charger shots) and laser sights
------------------------------------------------------------------------------------------------

local function newLinePart(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	configurePart(part)
	part.Material = Enum.Material.Neon
	part.Reflectance = 0
	part.Parent = getFolder()
	return part
end

local function lineCFrame(from: Vector3, to: Vector3): CFrame
	local middle = (from + to) / 2
	if (to - from).Magnitude < 1e-3 then
		return CFrame.new(middle)
	end
	return CFrame.lookAt(middle, to)
end

function ProjectileRenderer:PlayBeam(from: Vector3, to: Vector3, color: Color3, width: number)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or typeof(color) ~= "Color3" or type(width) ~= "number" then
		error("ProjectileRenderer:PlayBeam: expected (Vector3, Vector3, Color3, number)", 2)
	end
	-- The streak stops at the first wall on its way (shot rules).
	local hit = if (to - from).Magnitude > 1e-3 then getQuery():Cast(from, to - from) else nil
	if hit ~= nil then
		to = hit.Position
		ProjectileRenderer:PlayImpact(hit.Position, hit.Normal, color, math.max(width * 8, 1.5))
	end
	-- (shot VFX) a ribbon in the trail's style: head at the target, thinning and fading, dripping ink. (charge beam,
	-- 2026-11-05) drawn in this frame's flush so it can leave the shooter's visible barrel tip (FXController's hint)
	counters.Beams += 1
	if #pendingBeams < MAX_BARREL_HINTS then
		table.insert(pendingBeams, { From = from, To = to, Color = color, Width = math.max(width, 0.05) })
	else
		getVfx():Beam(from, to, color, math.max(width, 0.05))
	end
	queueMuzzle(from, to - from, color, MUZZLE.Beam)
end

function ProjectileRenderer:SetLaser(key: string, provider: WeaponClient.LaserProvider?, color: Color3?, ttl: number?)
	if type(key) ~= "string" then
		error("ProjectileRenderer:SetLaser: key must be a string", 2)
	end
	local existing = lasers[key]
	if provider == nil then
		if existing ~= nil then
			existing.Part:Destroy()
			lasers[key] = nil
		end
		return
	end
	if type(provider) ~= "function" then
		error("ProjectileRenderer:SetLaser: provider must be a function or nil", 2)
	end
	local expires = os.clock() + (if type(ttl) == "number" and ttl > 0 then ttl else math.huge)
	if existing == nil then
		local count = 0
		for _ in lasers do
			count += 1
		end
		if count >= MAX_LASERS then
			return
		end
		existing = { Part = newLinePart("Laser"), Provider = provider, Expires = expires }
		lasers[key] = existing
	end
	local laser = existing :: Laser
	laser.Provider = provider
	laser.Expires = expires
	if typeof(color) == "Color3" then
		laser.Part.Color = color
	end
end

-- (charge beam, 2026-11-05) The combatant whose laser sight `key` is: the Charger's own ("LocalCharger": `localId`) or
-- a remote shooter's ("Charger:<id>"); nil for any other sight (the showroom's).
function ProjectileRenderer.LaserShooter(key: string, localId: number?): number?
	if key == "LocalCharger" then
		return localId
	end
	local id = if type(key) == "string" then string.match(key, "^Charger:(.+)$") else nil
	return if id ~= nil then tonumber(id) else nil
end

-- (charge beam, 2026-11-05) Where a charger's sight or shot ribbon starts: the tip of `barrel` (the shooter's visible
-- gun: ShotVfx.barrelTip, a known gun's measured tip) when it's within MuzzleShot.MaxGap of the gameplay `origin`;
-- else `origin` (no barrel, a parked puppet, MuzzleShot.BeamFromBarrel off).
function ProjectileRenderer.beamStart(barrel: Attachment?, origin: Vector3): Vector3
	if MUZZLE_SHOT.BeamFromBarrel == false or typeof(barrel) ~= "Instance" then
		return origin
	end
	local attachment = barrel :: Attachment
	if not attachment:IsA("Attachment") or attachment.Parent == nil then
		return origin
	end
	local base, tipLocal = ShotVfx.barrelTip(attachment)
	local tip = if base ~= nil then base.CFrame:PointToWorldSpace(tipLocal) else tipLocal
	local gap = (tip - origin).Magnitude
	if not (gap <= MUZZLE_SHOT.MaxGap) then
		return origin -- too far to be this shot's gun (a NaN tip too)
	end
	return tip
end

-- (charge beam, 2026-11-05) `resolver(key)` -> the visible barrel laser `key`'s sight leaves from (nil: its origin);
-- nil removes it. FXController sets it.
function ProjectileRenderer:SetLaserBarrels(resolver: ((key: string) -> Attachment?)?)
	if resolver ~= nil and type(resolver) ~= "function" then
		error("ProjectileRenderer:SetLaserBarrels: expected a function or nil", 2)
	end
	laserBarrels = resolver
end

local function laserBarrel(key: string): Attachment?
	local resolver = laserBarrels
	if resolver == nil then
		return nil
	end
	local ok, barrel = pcall(resolver, key)
	if ok and typeof(barrel) == "Instance" and barrel:IsA("Attachment") then
		return barrel
	end
	return nil
end

local function stepLasers()
	local clock = os.clock()
	for key, laser in lasers do
		local ok, origin, direction, length, width = pcall(laser.Provider)
		if clock > laser.Expires or not ok then
			laser.Part:Destroy()
			lasers[key] = nil
		elseif
			typeof(origin) == "Vector3"
			and typeof(direction) == "Vector3"
			and type(length) == "number"
			and length > 0
			and direction.Magnitude > 1e-3
		then
			local unit = direction.Unit
			local hit = getQuery():Cast(origin, unit * length)
			local reach = if hit ~= nil then length * hit.Fraction else length
			local w = if type(width) == "number" then math.max(width, 0.03) else 0.1
			-- (charge beam, 2026-11-05, user: "make it so that the beam comes from the barrel of the gun") the sight
			-- leaves the shooter's visible barrel tip (the first-person view gun's too) and still ends where the shot lands
			local finish = origin + unit * reach
			local from = ProjectileRenderer.beamStart(laserBarrel(key), origin)
			laser.Part.Size = Vector3.new(w, w, math.max((finish - from).Magnitude, 0.05))
			laser.Part.Transparency = 0.25
			table.insert(moveParts, laser.Part)
			table.insert(moveCFrames, lineCFrame(from, finish))
			-- (all guns) ink gathering at the muzzle while it charges (the sight widens with the charge). Off since
			-- 2026-11-05 (ShotVfxConfig.Orb.Enabled; user: "Remove the ink/gooey bubble")
			if ORB.Enabled == true then
				getVfx():Orb("laser:" .. key, from, w * ORB.SizePerWidth, laser.Part.Color)
			end
		else
			laser.Part.CFrame = HIDDEN_CFRAME
		end
	end
end

------------------------------------------------------------------------------------------------
-- Ink RPG: rockets and fireball explosions
------------------------------------------------------------------------------------------------

-- (audit 2026-11-13, Round 5, client_gameplay#21) The tier numbers the fireball and rockets follow while the switch
-- FireFollowsTier is on (ShotVfxConfig.Quality: CountScale, MaxDistance from the camera); nil while it is off (unset =
-- today's: full counts at any distance). Pure: specs pass the switch and the tier.
local function fireTierFor(on: boolean, tierName: string): { CountScale: number, MaxDistance: number }?
	if not on then
		return nil
	end
	local tiers = ShotVfxConfig.Quality :: any
	return tiers[tierName] or tiers.Medium
end

local function fireTier(): { CountScale: number, MaxDistance: number }?
	return fireTierFor(script:GetAttribute("FireFollowsTier") == true, vfxTierName)
end

-- A particle count after the tier's scale (a scale of 1 or more = the count as before; at least one otherwise).
local function fireScaled(count: number, scale: number): number
	return if scale >= 1 then count else math.max(1, math.floor(count * scale + 0.5))
end

local function pastCamera(position: Vector3, maxDistance: number): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (position - camera.CFrame.Position).Magnitude > maxDistance
end

ProjectileRenderer._fireTierFor = fireTierFor -- (specs)
ProjectileRenderer._fireScaled = fireScaled -- (specs)

local ROCKET_RATES: { [string]: number } = { Flame = 90, Smoke = 70 } -- newRocket's emitter rates (cg#21)

local function numbers(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

local function newEmitter(parent: Instance, name: string, properties: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	for key, value in properties do
		(emitter :: any)[key] = value
	end
	emitter.Parent = parent
	return emitter
end

local function newRocketPiece(name: string, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	configurePart(part)
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Reflectance = 0
	part.Parent = getFolder()
	return part
end

local function newRocket(): Rocket
	-- Body: a cylinder along its X axis, turned so X points along the flight (-Z of the rocket frame).
	local body = newRocketPiece("RocketBody", Enum.PartType.Cylinder, Vector3.new(1.5, 0.44, 0.44), ROCKET_IVORY)
	local nose = newRocketPiece("RocketNose", Enum.PartType.Block, Vector3.new(0.44, 0.44, 0.8), ROCKET_DARK)
	local noseMesh = Instance.new("SpecialMesh")
	noseMesh.MeshType = Enum.MeshType.Sphere
	noseMesh.Parent = nose
	nose.Material = Enum.Material.Neon
	local finA = newRocketPiece("RocketFin", Enum.PartType.Block, Vector3.new(0.8, 0.06, 0.34), ROCKET_DARK)
	local finB = newRocketPiece("RocketFin", Enum.PartType.Block, Vector3.new(0.06, 0.8, 0.34), ROCKET_DARK)
	-- Exhaust at the back of the body (body space: -X = backwards).
	local exhaust = Instance.new("Attachment")
	exhaust.Name = "Exhaust"
	exhaust.Position = Vector3.new(-0.78, 0, 0)
	exhaust.Parent = body
	local flame = newEmitter(exhaust, "Flame", {
		Texture = FX_TEXTURES.Fire,
		Color = FIRE_COLORS,
		Size = numbers({ { 0, 0.9 }, { 1, 0.15 } }),
		Transparency = numbers({ { 0, 0.1 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.1, 0.18),
		Speed = NumberRange.new(8, 14),
		EmissionDirection = Enum.NormalId.Left,
		SpreadAngle = Vector2.new(12, 12),
		LightEmission = 1,
		LightInfluence = 0,
		Rate = 90,
	})
	local smoke = newEmitter(exhaust, "Smoke", {
		Texture = FX_TEXTURES.Smoke,
		Color = SMOKE_COLORS,
		Size = numbers({ { 0, 0.7 }, { 1, 3.2 } }),
		Transparency = numbers({ { 0, 0.35 }, { 0.6, 0.7 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.8, 1.3),
		Speed = NumberRange.new(1, 3),
		EmissionDirection = Enum.NormalId.Left,
		SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(0, 1.5, 0),
		Drag = 1.5,
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
		LightInfluence = 1,
		Rate = 70,
	})
	local light = Instance.new("PointLight")
	light.Color = FIRE_LIGHT
	light.Range = 10
	light.Brightness = 2.5
	light.Shadows = false
	light.Enabled = false
	light.Parent = exhaust
	local trailTop = Instance.new("Attachment")
	trailTop.Position = Vector3.new(-0.75, 0.16, 0)
	trailTop.Parent = body
	local trailBottom = Instance.new("Attachment")
	trailBottom.Position = Vector3.new(-0.75, -0.16, 0)
	trailBottom.Parent = body
	local trail = Instance.new("Trail")
	trail.Attachment0 = trailTop
	trail.Attachment1 = trailBottom
	trail.Lifetime = 0.35
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(235, 235, 235), Color3.fromRGB(160, 160, 166))
	trail.Transparency = numbers({ { 0, 0.35 }, { 1, 1 } })
	trail.WidthScale = numbers({ { 0, 1 }, { 1, 3 } })
	trail.LightEmission = 0.2
	trail.Enabled = false
	trail.Parent = body
	return {
		Parts = { body, nose, finA, finB },
		Offsets = {
			CFrame.Angles(0, math.pi / 2, 0),
			CFrame.new(0, 0, -0.8),
			CFrame.new(0, 0, 0.62),
			CFrame.new(0, 0, 0.62),
		},
		Nose = nose,
		Emitters = { flame, smoke },
		Light = light,
		Trail = trail,
	}
end

local function placeRocket(rocket: Rocket, cframe: CFrame)
	for index, part in rocket.Parts do
		part.CFrame = cframe * rocket.Offsets[index]
	end
end

-- A rocket from the pool, placed at `cframe` with its flame, smoke, glow and trail lit.
local function takeRocket(color: Color3, cframe: CFrame): Rocket
	local rocket = table.remove(rocketPool)
	if rocket == nil or rocket.Parts[1].Parent == nil then
		rocket = newRocket()
	end
	local taken = rocket :: Rocket
	taken.Nose.Color = color
	placeRocket(taken, cframe)
	taken.Trail:Clear()
	taken.Trail.Enabled = true
	local tierSpec = fireTier() -- (cg#21) nil = off: the rates as built
	for _, emitter in taken.Emitters do
		emitter.Enabled = true
		local base = ROCKET_RATES[emitter.Name]
		if base ~= nil then
			emitter.Rate = if tierSpec ~= nil then base * tierSpec.CountScale else base
		end
	end
	taken.Light.Enabled = true
	taken.Far = nil
	rocketsLive += 1
	return taken
end

local function releaseRocket(rocket: Rocket)
	for _, emitter in rocket.Emitters do
		emitter.Enabled = false
	end
	rocket.Light.Enabled = false
	rocket.Trail.Enabled = false
	rocket.Trail:Clear()
	placeRocket(rocket, HIDDEN_CFRAME)
	rocketsLive = math.max(rocketsLive - 1, 0)
	if #rocketPool < MAX_POOLED_ROCKETS then
		table.insert(rocketPool, rocket)
	else
		for _, part in rocket.Parts do
			part:Destroy()
		end
	end
end

local function newExplosionFx(): ExplosionFx
	local anchor = Instance.new("Part")
	anchor.Name = "ExplosionFx"
	configurePart(anchor)
	anchor.Transparency = 1
	anchor.Parent = getFolder()
	local core = Instance.new("Attachment")
	core.Name = "Core"
	core.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color = FIRE_LIGHT
	light.Shadows = false
	light.Enabled = false
	light.Parent = core
	return {
		Anchor = anchor,
		Fire = newEmitter(core, "Fire", {
			Texture = FX_TEXTURES.Fire,
			Color = FIRE_COLORS,
			Transparency = numbers({ { 0, 0 }, { 0.6, 0.25 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.35, 0.6),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 5,
			RotSpeed = NumberRange.new(-90, 90),
			Rotation = NumberRange.new(0, 360),
			LightEmission = 1,
			LightInfluence = 0,
			ZOffset = 0.5,
		}),
		Smoke = newEmitter(core, "Smoke", {
			Texture = FX_TEXTURES.Smoke,
			Color = SMOKE_COLORS,
			Transparency = numbers({ { 0, 0.3 }, { 0.5, 0.55 }, { 1, 1 } }),
			Lifetime = NumberRange.new(1.2, 2),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, 4, 0),
			Drag = 2.5,
			RotSpeed = NumberRange.new(-40, 40),
			Rotation = NumberRange.new(0, 360),
			LightInfluence = 1,
		}),
		Sparks = newEmitter(core, "Sparks", {
			Texture = FX_TEXTURES.Spark,
			Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 120, 40)),
			Size = numbers({ { 0, 0.5 }, { 1, 0 } }),
			Transparency = numbers({ { 0, 0 }, { 1, 0.4 } }),
			Lifetime = NumberRange.new(0.35, 0.8),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -70, 0),
			Drag = 1.2,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			LightEmission = 1,
			LightInfluence = 0,
			ZOffset = 1,
		}),
		Light = light,
		FreeAt = -math.huge,
	}
end

local function takeExplosionFx(): ExplosionFx
	local clock = os.clock()
	local oldest: ExplosionFx? = nil
	for _, fx in explosionFx do
		if fx.Anchor.Parent ~= nil then
			if fx.FreeAt <= clock then
				return fx
			end
			if oldest == nil or fx.FreeAt < (oldest :: ExplosionFx).FreeAt then
				oldest = fx
			end
		end
	end
	if oldest ~= nil and #explosionFx >= MAX_EXPLOSION_FX then
		return oldest :: ExplosionFx
	end
	local created = newExplosionFx()
	table.insert(explosionFx, created)
	return created
end

-- Ink RPG: a fireball of `radius` studs (ink core in `color`, fire, smoke, sparks, globs, ring, flash).
function ProjectileRenderer:PlayExplosion(position: Vector3, color: Color3, radius: number)
	if typeof(position) ~= "Vector3" or typeof(color) ~= "Color3" or type(radius) ~= "number" then
		error("ProjectileRenderer:PlayExplosion: expected (Vector3, Color3, number)", 2)
	end
	local size = math.max(radius, 1)
	local k = size / FIREBALL_REFERENCE_RADIUS
	-- (all guns) the fireball also bursts in ink: the pack's swirl, splat, sparks and specks + globs
	if not repeatsBigImpact(position, size, color) then
		getVfx():Impact(position, Vector3.yAxis, color, size, true)
	end
	-- (VFX audit, 2026-10-09) the old solid ink core sphere is gone (the ink is the burst above); the fireball keeps
	-- its white-hot flash sphere (the impact bursts' sphere animation).
	local flash = pushBurst()
	flash.CFrame = CFrame.new(position)
	flash.Age = 0
	flash.Duration = 0.2
	flash.Sphere = true
	flash.Size = size * 0.9
	flash.Part.Color = Color3.fromRGB(255, 214, 140)
	flash.Part.Material = Enum.Material.Neon
	flash.Part.Transparency = 0.05
	flash.Mesh.Scale = Vector3.one * flash.Size * 0.3
	table.insert(bursts, flash)

	-- (audit 2026-11-13, Round 5, client_gameplay#21) FireFollowsTier: nothing more past the tier's distance (the ink, the
	-- flash and the camera shake stay), the tier's counts within it; off = full counts at any distance, as before
	local tierSpec = fireTier()
	if tierSpec ~= nil and pastCamera(position, tierSpec.MaxDistance) then
		fireballs += 1
		ProjectileRenderer.Exploded:Fire(position, size)
		return
	end
	local scale = if tierSpec ~= nil then tierSpec.CountScale else 1
	local fx = takeExplosionFx()
	fx.FreeAt = os.clock() + EXPLOSION_FX_HOLD
	fx.Anchor.CFrame = CFrame.new(position)
	fx.Fire.Size = numbers({ { 0, 2.6 * k }, { 0.35, 6.5 * k }, { 1, 8 * k } })
	fx.Fire.Speed = NumberRange.new(10 * k, 26 * k)
	fx.Fire:Emit(fireScaled(22, scale))
	fx.Smoke.Size = numbers({ { 0, 4 * k }, { 1, 12 * k } })
	fx.Smoke.Speed = NumberRange.new(4 * k, 11 * k)
	fx.Smoke:Emit(fireScaled(14, scale))
	fx.Sparks.Speed = NumberRange.new(36 * k, 62 * k)
	fx.Sparks:Emit(fireScaled(26, scale))
	fx.Light.Range = math.min(size * 2.5, 60)
	fx.Light.Brightness = FLARE_BRIGHTNESS
	fx.Light.Enabled = true
	table.insert(flares, { Light = fx.Light, Age = 0, Duration = FLARE_DURATION, Brightness = FLARE_BRIGHTNESS })
	fireballs += 1
	ProjectileRenderer.Exploded:Fire(position, size)
end

local function stepFlares(dt: number)
	local index = 1
	while index <= #flares do
		local flare = flares[index]
		flare.Age += dt
		local t = flare.Age / flare.Duration
		if t >= 1 then
			flare.Light.Enabled = false
			table.remove(flares, index)
		else
			flare.Light.Brightness = flare.Brightness * (1 - t) * (1 - t)
			index += 1
		end
	end
end

------------------------------------------------------------------------------------------------
-- Rounds
------------------------------------------------------------------------------------------------

local function impact(visual: Visual, position: Vector3, normal: Vector3, combatantId: number?, direction: Vector3?)
	local info: ImpactInfo = {
		Position = position,
		Normal = normal,
		HitCombatantId = combatantId,
		Predicted = visual.Predicted,
	}
	visual.Finish = position -- (shot VFX) the trail ends here
	impactBody = combatantId
	local callback = visual.OnImpact
	if callback ~= nil then
		-- (Chat 37) the travel direction at the impact rides along (predicted ink smears along it)
		local ok, problem = pcall(callback :: any, info, direction)
		if not ok then
			log:Warn("OnImpact callback failed: %s", tostring(problem))
		end
	else
		ProjectileRenderer:PlayImpact(position, normal, visual.Color, visual.ImpactSize)
	end
	impactBody = nil
end

-- One fixed step with the world/body tests; false once the round is gone.
local function stepVisual(visual: Visual): boolean
	local state = visual.State
	local previous = state.Position
	Ballistics.Step(state, visual.Params, STEP)
	local current = state.Position
	local displacement = current - previous
	visual.Previous = previous
	local length = displacement.Magnitude
	if length > 1e-6 then
		local hit = getQuery():Cast(previous, displacement)
		local clip = if hit ~= nil then hit.Fraction else 1
		local targets = visual.HitTargets
		if targets ~= nil then
			local clippedEnd = previous + displacement * clip
			local best: HitTarget? = nil
			local bestFraction = math.huge
			local ok, list = pcall(targets)
			if ok and type(list) == "table" then
				for _, target in list do
					local fraction = Hurtbox.TestSegment(previous, clippedEnd, target.Feet, target.Height, visual.Radius)
					if fraction ~= nil and fraction < bestFraction then
						best = target
						bestFraction = fraction
					end
				end
			end
			if best ~= nil then
				local position = previous + (clippedEnd - previous) * bestFraction
				impact(visual, position, -displacement / length, best.CombatantId, displacement / length)
				return false
			end
		end
		if hit ~= nil then
			impact(visual, hit.Position, hit.Normal, nil, displacement / length)
			return false
		end
		-- (Chat 37) trail drips where the server's simulator drops them (predicted rounds only)
		local every = visual.TrailEvery
		local onTrail = visual.OnTrail
		if every ~= nil and every > 0 and onTrail ~= nil then
			visual.TrailCounter += length
			local direction = displacement / length
			while visual.TrailCounter >= every do
				visual.TrailCounter -= every
				local ok, problem = pcall(onTrail :: any, current - direction * visual.TrailCounter, direction)
				if not ok then
					log:Warn("OnTrail callback failed: %s", tostring(problem))
				end
			end
		end
		-- (shot VFX) an ink-mesh drip falls off the round every DRIP.Every studs (drawn rounds only: a remote
		-- round's fast-forward drops none)
		if visual.Drawn then
			visual.DripCounter += length
			if visual.DripCounter >= DRIP.Every then
				visual.DripCounter = visual.DripCounter % DRIP.Every
				getVfx():Drip(current, state.Velocity, visual.Color, visual.Width)
			end
		end
	end
	if state.Age >= visual.Params.Lifetime - 1e-9 or current.Y < FRAMEWORK.KillPlaneY then
		local onExpire = visual.OnExpire
		if onExpire ~= nil and current.Y >= FRAMEWORK.KillPlaneY then
			local ok, problem = pcall(onExpire :: any, current)
			if not ok then
				log:Warn("OnExpire callback failed: %s", tostring(problem))
			end
		end
		return false
	end
	return true
end

local function releaseVisualParts(visual: Visual)
	local rocket = visual.Rocket
	if rocket ~= nil then
		visual.Rocket = nil
		releaseRocket(rocket)
		getVfx():Drop("rocket:" .. visual.Id)
	else
		-- (shot VFX) the head goes, its trail fades out from where the round ended, then the part is pooled
		getVfx():RetireRound(visual.Part, visual.Finish or visual.State.Position)
	end
end

local function removeVisualAt(index: number)
	local visual = visuals[index]
	visual.Alive = false
	releaseVisualParts(visual)
	byId[visual.Id] = nil
	local last = #visuals
	visuals[index] = visuals[last]
	visuals[last] = nil
end

local function stepVisuals(dt: number)
	local index = 1
	while index <= #visuals do
		local visual = visuals[index]
		if visual.Alive then
			visual.Accumulator += dt
			local steps = 0
			while visual.Alive and visual.Accumulator >= STEP and steps < FRAMEWORK.MaxStepsPerFrame do
				visual.Accumulator -= STEP
				steps += 1
				visual.Alive = stepVisual(visual)
			end
			if steps >= FRAMEWORK.MaxStepsPerFrame then
				visual.Accumulator = 0
			end
		end
		if visual.Alive and visual.Accumulator < 0 then
			index += 1 -- still waiting out its launch delay (hidden)
		elseif visual.Alive then
			local alpha = math.clamp(visual.Accumulator / STEP, 0, 1)
			local position = visual.Previous:Lerp(visual.State.Position, alpha)
			local velocity = visual.State.Velocity
			local cframe = if velocity.Magnitude > 1e-3
				then CFrame.lookAt(position, position + velocity)
				else CFrame.new(position)
			local rocket = visual.Rocket
			if rocket ~= nil then
				for piece, part in rocket.Parts do
					table.insert(moveParts, part)
					table.insert(moveCFrames, cframe * rocket.Offsets[piece])
				end
				-- (audit 2026-11-13, client_gameplay#21) FireFollowsTier: past the tier's distance the flame, smoke and glow
				-- go dark (lit again in range); off = always lit, as before
				local tierSpec = fireTier()
				local far = tierSpec ~= nil and pastCamera(position, tierSpec.MaxDistance)
				if far ~= (rocket.Far == true) then
					rocket.Far = far
					for _, emitter in rocket.Emitters do
						emitter.Enabled = not far
					end
					rocket.Light.Enabled = not far
				end
				-- (all guns) an ink trail behind the rocket's exhaust, under its smoke
				visual.Drawn = true
				getVfx():Carry("rocket:" .. visual.Id, (cframe * CFrame.new(0, 0, 0.8)).Position, visual.Color, "Rocket")
			else
				local shown = true
				if visual.NearCamera then
					-- (2026-10-11) first person: nothing until Trail.NearStart studs from the camera, then the head
					-- fades in; the trail starts there, so its near end never fills the screen
					local camera = Workspace.CurrentCamera
					local distance = if camera ~= nil then (position - camera.CFrame.Position).Magnitude else math.huge
					local reveal, transparency = ShotVfx.nearReveal(distance)
					shown = reveal
					if reveal then
						visual.Part.Transparency = transparency
						if transparency <= 0 then
							visual.NearCamera = false -- fully in: drawn as usual from here
						end
					end
				end
				if shown then
					if not visual.Drawn then
						visual.Drawn = true
						getVfx():StartTrail(visual.Part, cframe)
					end
					table.insert(moveParts, visual.Part)
					table.insert(moveCFrames, cframe)
				end
			end
			index += 1
		else
			removeVisualAt(index)
		end
	end
end

function ProjectileRenderer:Spawn(kind: string, origin: Vector3, velocity: Vector3, data: { [string]: any }?): number
	if type(kind) ~= "string" or typeof(origin) ~= "Vector3" or typeof(velocity) ~= "Vector3" then
		error("ProjectileRenderer:Spawn: expected (string, Vector3, Vector3, table?)", 2)
	end
	local options: { [string]: any } = data or {}
	if #visuals >= MAX_ROUNDS then
		-- Oldest round makes room (cosmetic only).
		removeVisualAt(1)
	end
	nextId += 1
	local params: Ballistics.Params = if type(options.Params) == "table" then options.Params else DEFAULT_PARAMS
	local radius = if type(options.Radius) == "number" then options.Radius else 0.5
	local color = if typeof(options.Color) == "Color3" then options.Color else Color3.new(1, 1, 1)
	local rocket: Rocket? = if kind == ROCKET_KIND
		then takeRocket(color, if velocity.Magnitude > 1e-3 then CFrame.lookAt(origin, origin + velocity) else CFrame.new(origin))
		else nil
	local part = if rocket ~= nil then rocket.Parts[1] else takeRoundPart()
	local width = math.max(MIN_ROUND_WIDTH, radius * 2)
	if rocket == nil then
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh ~= nil then
			mesh.Scale = Vector3.new(width, width, width * ROUND_STRETCH) * HEAD_SCALE
		end
		part.Color = color
		part.Transparency = 0
		getVfx():PrepareRound(part, radius, color) -- (shot VFX) the trail's width and ink colours
	end
	-- (2026-10-11, user request: fade the shot trail's near end in first person) the shooter's own round leaving
	-- right by the camera shows only from Trail.NearStart studs out
	local camera = Workspace.CurrentCamera
	local nearCamera = rocket == nil
		and options.Predicted == true
		and camera ~= nil
		and (origin - camera.CFrame.Position).Magnitude < ShotVfxConfig.Trail.NearSpawn
	local visual: Visual = {
		Id = nextId,
		Kind = kind,
		State = Ballistics.newState(origin, velocity),
		Params = params,
		Radius = radius,
		Color = color,
		Predicted = options.Predicted == true,
		ImpactSize = if type(options.ImpactSize) == "number" then options.ImpactSize else math.max(2, radius * 5),
		HitTargets = if type(options.HitTargets) == "function" then options.HitTargets else nil,
		OnImpact = if type(options.OnImpact) == "function" then options.OnImpact else nil,
		OnExpire = if type(options.OnExpire) == "function" then options.OnExpire else nil,
		TrailEvery = if type(options.TrailEvery) == "number" and options.TrailEvery > 0 then options.TrailEvery else nil,
		-- the server's accumulator starts at -(First - Every): the first drip after First studs of flight
		TrailCounter = if type(options.TrailEvery) == "number" and options.TrailEvery > 0
			then -math.max(0, (if type(options.TrailFirst) == "number" then options.TrailFirst else options.TrailEvery) - options.TrailEvery)
			else 0,
		OnTrail = if type(options.OnTrail) == "function" then options.OnTrail else nil,
		Previous = origin,
		Accumulator = 0,
		Part = part,
		Rocket = rocket,
		Alive = true,
		Width = width * HEAD_SCALE,
		Drawn = false,
		-- the first drip after DRIP.First studs of flight, then every DRIP.Every
		DripCounter = DRIP.Every - DRIP.First,
		Finish = nil,
		NearCamera = nearCamera,
	}
	counters.Spawned += 1
	-- (all guns) the shot's muzzle splash (skipped for remote rounds that arrive long after they left)
	if not (type(options.Age) == "number" and options.Age > MUZZLE_MAX_AGE) then
		queueMuzzle(origin, velocity, color, if rocket ~= nil then MUZZLE.Rocket else nil)
	end
	-- Fast-forward remote rounds that already flew for `Age` seconds (a launch delay is spent first).
	local age = if type(options.Age) == "number" then math.max(options.Age, 0) else 0
	local delay = if type(options.Delay) == "number" then math.max(options.Delay, 0) else 0
	if delay > age then
		visual.Accumulator = age - delay
		age = 0
	else
		age = math.min(age - delay, params.Lifetime)
	end
	local steps = math.floor(age / STEP)
	for _ = 1, steps do
		if not visual.Alive then
			break
		end
		visual.Alive = stepVisual(visual)
	end
	if not visual.Alive then
		releaseVisualParts(visual)
		return nextId
	end
	if rocket == nil then
		part.CFrame = if visual.Accumulator < 0 then HIDDEN_CFRAME else CFrame.new(visual.State.Position)
	end
	table.insert(visuals, visual)
	byId[nextId] = visual
	return nextId
end

function ProjectileRenderer:Cancel(id: number)
	local visual = byId[id]
	if visual ~= nil then
		visual.Alive = false
	end
end

function ProjectileRenderer:Clear()
	for index = #visuals, 1, -1 do
		removeVisualAt(index)
	end
	for _, burst in bursts do
		burst.Part.CFrame = HIDDEN_CFRAME
		table.insert(burstPool, burst)
	end
	table.clear(bursts)
	local current = vfx
	if current ~= nil then
		current:Clear()
	end
	table.clear(muzzleQueue)
	table.clear(barrelHints)
	table.clear(pendingBeams)
	for key, laser in lasers do
		laser.Part:Destroy()
		lasers[key] = nil
	end
	for _, flare in flares do
		flare.Light.Enabled = false
	end
	table.clear(flares)
end

------------------------------------------------------------------------------------------------
-- (all guns and utilities, 2026-10-08) ink effects for SubSpecialController's grenades and specials
------------------------------------------------------------------------------------------------

-- An ink trail following `key` at `position` (call every frame while it flies); preset = ShotVfxConfig.Trails.
function ProjectileRenderer:CarryInk(key: string, position: Vector3, color: Color3, preset: string)
	if type(key) ~= "string" or typeof(position) ~= "Vector3" or typeof(color) ~= "Color3" or type(preset) ~= "string" then
		error("ProjectileRenderer:CarryInk: expected (string, Vector3, Color3, string)", 2)
	end
	getVfx():Carry(key, position, color, preset)
end

-- `key` landed / exploded / went: its trail fades out where it was.
function ProjectileRenderer:DropInk(key: string)
	if type(key) ~= "string" then
		error("ProjectileRenderer:DropInk: expected (string)", 2)
	end
	getVfx():Drop(key)
end

-- An ink-mesh drip falling off something flying at `position` with `velocity` (style = ShotVfxConfig.DripStyles).
function ProjectileRenderer:DripInk(position: Vector3, velocity: Vector3, color: Color3, width: number?, style: string?)
	if typeof(position) ~= "Vector3" or typeof(velocity) ~= "Vector3" or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:DripInk: expected (Vector3, Vector3, Color3, number?, string?)", 2)
	end
	getVfx():Drip(
		position,
		velocity,
		color,
		if type(width) == "number" then width else ShotVfxConfig.ThrownDrip.Width,
		if type(style) == "string" then style else nil
	)
end

-- A ring of ink-mesh globs bursting out along the ground (Tidal Slam).
function ProjectileRenderer:PlayInkRing(center: Vector3, radius: number, color: Color3)
	if typeof(center) ~= "Vector3" or type(radius) ~= "number" or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:PlayInkRing: expected (Vector3, number, Color3)", 2)
	end
	getVfx():Ring(center, radius, color)
end

-- A muzzle splash of `rounds` rounds leaving `origin` along `direction` (played with the frame's others).
function ProjectileRenderer:PlayMuzzle(origin: Vector3, direction: Vector3, color: Color3, rounds: number?, scale: number?)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:PlayMuzzle: expected (Vector3, Vector3, Color3, number?, number?)", 2)
	end
	for _ = 1, math.max(1, math.floor(if type(rounds) == "number" then rounds else 1)) do
		queueMuzzle(origin, direction, color, scale, true)
	end
end

-- (muzzle shot, 2026-10-11) The shot leaving `origin` this frame comes out of `barrel` (FXController: the shooter's
-- puppet's Muzzle attachment, the visible gun tip): its muzzle effect is the muzzle shot riding that barrel. Call it
-- in the frame its rounds spawn.
function ProjectileRenderer:HintMuzzle(origin: Vector3, barrel: Attachment)
	if typeof(origin) ~= "Vector3" or typeof(barrel) ~= "Instance" or not barrel:IsA("Attachment") then
		error("ProjectileRenderer:HintMuzzle: expected (Vector3, Attachment)", 2)
	end
	if #barrelHints < MAX_BARREL_HINTS then
		table.insert(barrelHints, { Origin = origin, Barrel = barrel })
	end
end

-- (teleport, 2026-10-09) one ShotVfxConfig.Sets set at `position`, its +Y along `direction` (scale = bank size,
-- range = studs from the camera it still plays within; nil = the graphics tier's).
function ProjectileRenderer:PlayInkSet(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?)
	if typeof(position) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(color) ~= "Color3" or type(set) ~= "string" then
		error("ProjectileRenderer:PlayInkSet: expected (Vector3, Vector3, Color3, string, number?, number?)", 2)
	end
	getVfx():PlaySet(
		position,
		direction,
		color,
		set,
		if type(scale) == "number" then scale else nil,
		if type(range) == "number" then range else nil
	)
end

-- (teleport) an area of rising ink at `position` (call every frame while it shows; preset = ShotVfxConfig.Fields).
function ProjectileRenderer:FieldInk(key: string, position: Vector3, radius: number, color: Color3, preset: string)
	if type(key) ~= "string" or typeof(position) ~= "Vector3" or type(radius) ~= "number" or typeof(color) ~= "Color3" or type(preset) ~= "string" then
		error("ProjectileRenderer:FieldInk: expected (string, Vector3, number, Color3, string)", 2)
	end
	getVfx():Field(key, position, radius, color, preset)
end

-- (VFX audit, 2026-10-09) FXController's recipes: an ink impact (the pack's splat, or its burst with `body`), unless
-- the same big splash was just drawn there.
function ProjectileRenderer:PlayInkSplat(position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?)
	if typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" or typeof(color) ~= "Color3" or type(size) ~= "number" then
		error("ProjectileRenderer:PlayInkSplat: expected (Vector3, Vector3, Color3, number, boolean?)", 2)
	end
	local drawn = math.max(size, 0.5)
	if repeatsBigImpact(position, drawn, color) then
		return
	end
	getVfx():Impact(position, normal, color, drawn, body == true)
end

-- (VFX audit) `count` ink-mesh globs thrown from `position` around `direction` (death bursts). (squid, 2026-10-08)
-- `land`: `direction` is a surface's normal, and each glob ends where it falls back into it (squid splashes).
function ProjectileRenderer:PlayInkGlobs(position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?, land: boolean?)
	if typeof(position) ~= "Vector3" or typeof(direction) ~= "Vector3" or typeof(color) ~= "Color3" or type(count) ~= "number" then
		error("ProjectileRenderer:PlayInkGlobs: expected (Vector3, Vector3, Color3, number, number?, {number}?, number?)", 2)
	end
	getVfx():Globs(position, direction, color, count, scale, speed, spread, land == true)
end

-- (death goo, 2026-10-09) A burst of goo strings (a ShotVfxConfig.GooBursts preset) out of `position`, spread around
-- `axis` (the floor's or wall's normal; nil = every way), a share of them in `altColor`; `cameraSafe`: the victim's
-- own view (no string at the camera, nothing at the lens).
function ProjectileRenderer:PlayInkGoo(position: Vector3, axis: Vector3?, color: Color3, altColor: Color3?, preset: string, scale: number?, cameraSafe: boolean?)
	if typeof(position) ~= "Vector3" or (axis ~= nil and typeof(axis) ~= "Vector3") or typeof(color) ~= "Color3" then
		error("ProjectileRenderer:PlayInkGoo: expected (Vector3, Vector3?, Color3, Color3?, string, number?, boolean?)", 2)
	end
	if (altColor ~= nil and typeof(altColor) ~= "Color3") or type(preset) ~= "string" then
		error("ProjectileRenderer:PlayInkGoo: expected (Vector3, Vector3?, Color3, Color3?, string, number?, boolean?)", 2)
	end
	getVfx():GooBurst(position, axis, color, altColor, preset, if type(scale) == "number" then scale else nil, cameraSafe == true)
end

function ProjectileRenderer:GetStats(): Stats
	local laserCount = 0
	for _ in lasers do
		laserCount += 1
	end
	return {
		Active = #visuals,
		Bursts = #bursts,
		Spawned = counters.Spawned,
		Impacts = counters.Impacts,
		PooledRounds = #roundPool,
		PooledBursts = #burstPool,
		Explosions = counters.Bursts,
		Beams = counters.Beams,
		Lasers = laserCount,
		Rockets = rocketsLive,
		Fireballs = fireballs,
		MuzzleMisses = counters.MuzzleMisses,
		Vfx = if vfx ~= nil then (vfx :: ShotVfx.ShotVfx):GetStats() else nil,
	}
end

function ProjectileRenderer:Init() end

function ProjectileRenderer:Start()
	getFolder()
	maid:Add(RunService.RenderStepped:Connect(PerfProbe.Wrap("ProjectileRenderer", function(dt: number)
		queryAge += dt
		if queryAge >= 0.5 then
			queryAge = 0
			getQuery():Refresh()
		end
		table.clear(moveParts)
		table.clear(moveCFrames)
		stepVisuals(dt)
		stepBursts(dt)
		stepLasers()
		stepFlares(dt)
		-- (shot VFX) fading trails, drips, globs and ribbons; the graphics tier now and then
		local effects = getVfx()
		vfxTierAge += dt
		if vfxTierAge >= ShotVfxConfig.TierRefresh then
			vfxTierAge = 0
			effects:SetTier(graphicsTier())
		end
		for _, shot in muzzleQueue do
			-- (muzzle shot) a hinted shot's muzzle shot rides the shooter's barrel; the rest splash where they leave
			local barrel = if shot.External then nil else barrelFor(shot.Origin)
			if barrel == nil or not effects:MuzzleShot(barrel, shot.Origin, shot.Direction, shot.Color, shot.Rounds, shot.Scale ~= nil) then
				if not shot.External then
					counters.MuzzleMisses += 1
				end
				effects:Muzzle(shot.Origin, shot.Direction, shot.Color, shot.Rounds, shot.Scale)
			end
		end
		table.clear(muzzleQueue)
		-- (charge beam, 2026-11-05) the frame's charger shots leave their hinted shooter's visible barrel tip
		for _, beam in pendingBeams do
			effects:Beam(ProjectileRenderer.beamStart(barrelFor(beam.From), beam.From), beam.To, beam.Color, beam.Width)
		end
		table.clear(pendingBeams)
		table.clear(barrelHints)
		effects:Step(dt, moveParts, moveCFrames)
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)))
	maid:Add(function()
		ProjectileRenderer:Clear()
		local effects = vfx
		vfx = nil
		if effects ~= nil then
			effects:Destroy()
		end
		table.clear(roundPool)
		local current = folder
		folder = nil
		if current ~= nil then
			current:Destroy()
		end
	end)
end

function ProjectileRenderer:Stop()
	maid:Cleanup()
end

return ProjectileRenderer
