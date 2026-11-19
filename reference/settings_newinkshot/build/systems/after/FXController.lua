--!strict
--[[
	FXController — the client's gameplay feedback director (Chat 19): particles, screen effects,
	camera shake and the world sounds that need characters or paint (through AudioController).
	Event-driven only; it never changes a gameplay number and nothing runs before an event.

	Sources (all contract APIs):
	  * PaintController.RecordApplied   impact splat + SplatSmall / InkHitWall / SplatBig at the record
	  * Net CombatFeedback               hit sparks + InkHitBody at the hit (immune sparks when Blocked)
	  * Net DamageTaken                  camera shake for heavy hits (>= 40) + hurt contrast pulse
	  * Net CombatantEliminated +        death burst in the KILLER's ink (the burst paint is credited
	    CharacterVisualController.Burst  to the killer) + SplatBig; kill edge flash / punch for my kills;
	                                     (2026-10-07) my splats also drop coins (CoinDrop: a gold burst,
	                                     coins in arcs, then they fly into my character when I come near);
	                                     (2026-10-08) my assists drop coins too, and coins splat gold on the
	                                     ground where they land (CoinSplat drops + a soft SplatSmall); a
	                                     splat's Headshot / Dominating bonus coins burst as a second fountain
	                                     (streaks tracked here with KillRewards.advanceStreak)
	  * CharacterVisualController        FormChanged (remote squid in/out + splash), AnimationEvent
	                                     (remote jump/land, respawn pop after a death)
	  * MovementController (local)       FormChanged, Dived, Emerged, LedgePopped, Jumped(swimJump),
	                                     Landed(speed), SwimWake(feet, velocity), state -> swim / climb /
	                                     sizzle loops, the submerged tint and the swim speed lines (SpeedLines;
	                                     FormChanged -> Squid adds a short burst); (GameplayNew slide 2026-10-14)
	                                     SlideChanged: a slide's start bursts the speed lines and kicks up my ink
	                                     at the feet (SlideConfig.Fx); my puppet holds the low "Slide" pose meanwhile
	  * combatant records                HP drops (remote hit splash + body sound), SpecialReady
	                                     (sparkles, local chime, glow trickle), local ink (low-ink hint,
	                                     refill full), State (remote swim wakes, footsteps)
	  * WeaponController (local)         LocalShot (shot cue by archetype + muzzle puff), EmptyClicked
	                                     (dry-fire wisp + click)
	  * (muzzle shot, 2026-10-11) every local and remote gun shot hints ProjectileRenderer with the shooter's
	    visible barrel (its puppet's "Muzzle" attachment): the shot's muzzle shot rides it (reference/muzzle_vfx)
	  * Net ShotFired / BombEvent / SpecialEvent / SuperJumpEvent (Chats 07 / 11 / 13, when they fire)
	  * ProjectileRenderer.Exploded       camera shake for Ink RPG fireballs (the renderer draws them);
	                                     shot cues follow the weapon's Sound family (FeedbackMap.soundOf)
	  * Net Notify (GO pop) / MatchStateChanged (reset)

	No-cycle rule: FX listens to the units it depends on; they must never depend on FXController.
	Weapon / movement code that wants a sound calls AudioController (a leaf) instead.

	Public API: FXController:Play(effect, data?) (CONTRACTS §7) — effect = a recipe of
	Shared/Config/FXConfig.Recipes (data { Position, Normal?, Direction?, Color? | OwnerId? |
	CombatantId?, Radius?, Scale?, Predicted?, Silent?, Local?, Volume? }) or "Shake" { Amount,
	Position? }, "KillFlash" { Color? }, "HurtPulse" { Amount }, "BlurPulse" { Strength }, "LowInk".
	Additive: GetStats(), GetTier(). Studio only: FXController.DevBridge (BindableFunction):
	"Ping", "Stats", "Trace", "ClearTrace", "Play", "Freeze", "FreezeOn", "Unfreeze", "SetTier", "Screen", "SpeedLines",
	"Coins", "QuestBurst".
	(weekly quests, client helper 2026-10-10; reference/quests) Notify "QuestComplete": the quest's reward eruption
	(the child QuestBurst: its own CoinDrop copies and limits, the queue rules of PLAN.md §5.2; the splat coins are
	untouched). Public FXController:QuestBurst(data) queues one ({ Amount, Kind?, Text?, UserId?, CombatantId?,
	Owner?, Position? }); DevBridge "QuestBurst" { Amount, Owner?, Text?, Position? (Vector3 | "Camera"), CombatantId? } |
	"State" | "Clear".
	(2026-11-02, FinalSettings; reference/final_settings/build/systems) The PARTICLES setting caps the tier's particle
	fields (Quality.capParams; High = the tier alone) and applies live.
	Owner: Chat 19.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserSettings_ = UserSettings()
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)
local Gait = require(ReplicatedStorage.Shared.Characters.Gait)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local ShotCodec = require(ReplicatedStorage.Shared.Weapons.ShotCodec)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local MovementController = require(script.Parent.MovementController)
local PaintController = require(script.Parent.PaintController)
local SettingsController = require(script.Parent.SettingsController)
local WeaponController = require(script.Parent.WeaponController)
local ProjectileRenderer = require(script.Parent.Parent.Rendering.ProjectileRenderer)

local CoinDrop = require(script.CoinDrop)
local QuestBurst = require(script.QuestBurst) -- (weekly quests, 2026-10-10) the quest reward eruption
local FeedbackMap = require(script.FeedbackMap)
local Particles = require(script.Particles)
local Quality = require(script.Quality)
local ScreenFx = require(script.ScreenFx)
local SpeedLines = require(script.SpeedLines)

type Recipe = FXConfig.Recipe
type TierParams = FXConfig.TierParams

export type Stats = {
	Tier: string,
	Played: { [string]: number },
	Skipped: { [string]: number },
	Particles: Particles.Stats,
	Records: number,
	Wakes: number,
	Loops: { [string]: number },
}

local FXController = {
	Name = "FXController",
	Dependencies = {
		"AudioController",
		"CameraController",
		"CharacterController",
		"CharacterVisualController",
		"MovementController",
		"PaintController",
		"SettingsController",
		"WeaponController",
		-- (Chat 39) required for its Exploded signal (Ink RPG camera shake); ProjectileRenderer has no
		-- dependencies, so the graph stays acyclic
		"ProjectileRenderer",
	},
}

local FOLDER_NAME = "InkFx"
local TRACE_SIZE = 256
local SPAWN_FRESH = 0.35 -- INKWAVE fxHooks._fresh: no form pops right after a spawn
local EMERGE_DRIP_TIME = 0.5 -- the kid comes up wet: drips for half a second
local EMERGE_DRIP_INTERVAL = 0.1
-- (squid VFX, 2026-10-08) a squid's splash lies on its ink: the floor this far under it, else a wall this far around
local SQUID_FLOOR_REACH = 3.5
local SQUID_WALL_REACH = 4
local DEATH_FLOOR_REACH = 6 -- (death goo) a kid's chest (UpperTorso ~3.3 over the feet) + its swell: the floor ray reaches this far
local DEATH_CHEST_LIFT = 3 -- (death goo) an elimination's own position is the feet: a burst there starts at the chest
local SQUID_KID_SCALE = 0.6 -- back to kid form: a smaller splash than the dive
local LOCAL_SPLASH_GAP = 0.15 -- seconds: one local squid splash per moment
local SQUID_NEAR = 40 -- studs: other players' squid splashes throw all their globs this close, fewer further out
local SQUID_FAR_GLOBS = 0.3 -- ... down to this share at the tier's EffectDistance
local WALL_PROBES = {
	Vector3.xAxis,
	-Vector3.xAxis,
	Vector3.zAxis,
	-Vector3.zAxis,
	Vector3.new(1, 0, 1).Unit,
	Vector3.new(1, 0, -1).Unit,
	Vector3.new(-1, 0, 1).Unit,
	Vector3.new(-1, 0, -1).Unit,
}
local LOW_INK_REARM = 10 -- ink points above the threshold before the low-ink hint re-arms
local REFILL_FROM = 0.97 -- the refill chime needs the tank to have been below this fraction
local SPAWN_QUIET = 1 -- no refill chime this long after a spawn
local GROUND_PROBE = 30 -- studs: reaches the pad under a character dropping in from the respawn height
local ANCHOR_SPEED_SMOOTH = 10
local LOOP_LINGER = 0.6
local RAIN_MAX_SECONDS = 12 -- Ink Tempest lasts 6.5 s
local ROCKET_SHAKE = 0.75 -- Ink RPG fireball (CameraController:AddShake fades it with distance)

local RECIPES = FXConfig.Recipes :: { [string]: Recipe }
local ATTR = Keys.CombatantAttributes
local STATE = CharacterState.Id
local IMPACTS = FXConfig.Impacts
local HITS = FXConfig.Hits
local DEATHS = FXConfig.Deaths
local SHAKE = FXConfig.Shake
local COLORS = FXConfig.Colors
local COIN = FXConfig.CoinDrop
local GAIT = CharacterVisualConfig.Gait
-- (Chat 28) seconds after the last CharacterVisualController "Footstep" event during which the
-- puppet's real foot contacts drive the footsteps (longer than one step of a slow walk, ~0.85 s);
-- past it (culled / far LOD / no puppet) the Gait-cadence phase keeps the rhythm.
local PUPPET_STEP_FRESH = 1.0

local log = Log.new("FXController")
local maid = Maid.new()

type RecordState = {
	Id: number,
	Folder: Instance,
	Maid: any,
	HP: number?,
	Alive: boolean,
	SpecialReady: boolean,
	HasDied: boolean,
	SpawnedAt: number,
	LastHitAt: number,
	LastFeedbackAt: number,
	StepPhase: number,
	-- (Chat 28) CharacterVisualController "Footstep" events (the puppet's real foot contacts)
	PuppetStepAt: number,
	PendingStep: boolean,
	StepPosition: Vector3?,
	WakeAcc: number,
	GlowAcc: number,
	LastAnchor: Vector3?,
	Speed: number,
	Velocity: Vector3,
}

type PendingDeath = { Event: any, At: number, KillerColor: Color3?, Consumed: boolean }
type AwaitingBurst = { Position: Vector3, VictimColor: Color3, At: number }
type Mark = { Position: Vector3, At: number }
type TraceEntry = { Effect: string, At: number, Position: Vector3?, Detail: string? }
type LoopEntry = { Handle: any?, Volume: number, WantedAt: number }

local started = false
local fxFolder: Folder? = nil

local particles: Particles.Particles? = nil
local screen: ScreenFx.ScreenFx? = nil
local speedLines: SpeedLines.SpeedLines? = nil
local coins: CoinDrop.CoinDrop? = nil
local questBurst: QuestBurst.QuestBurst? = nil -- (weekly quests, 2026-10-10) its own CoinDrop copies and limits
-- elimination events that already dropped their coins (a death can reach playDeathBurst twice)
local coinEvents: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- (2026-10-08) splats in a row per combatant this round (KillRewards.advanceStreak, like the server's
-- KillBonus): my splat that reaches the Dominating streak drops its bonus coins
local coinStreaks: { [number]: number } = {}
-- (2026-10-08) the coins an elimination earns me, worked out when it arrives (the streak at that moment):
-- Total and the bonus part of it (Headshot + Dominating)
type CoinEarned = { Total: number, Bonus: number }
local coinEarned: { [any]: CoinEarned } = setmetatable({}, { __mode = "k" }) :: any
local coinMap: Instance? = nil
local coinParams = RaycastParams.new()
coinParams.FilterType = Enum.RaycastFilterType.Include
coinParams.RespectCanCollide = true
local tier: string = "Medium"
local tierOverride: string? = nil
local params: TierParams = Quality.params("Medium")
local records: { [number]: RecordState } = {}
local pendingDeaths: { [number]: PendingDeath } = {}
local awaitingBursts: { [number]: AwaitingBurst } = {}
local recentBursts: { Mark } = {}
local predictedImpacts: { Mark } = {}
local frameBudget = 0
local played: { [string]: number } = {}
local skipped: { [string]: number } = {}
local trace: { TraceEntry } = {}
local traceHead = 0
local traceEnabled = RunService:IsStudio()
local rng = Random.new()
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.RespectCanCollide = true
local loops: { [string]: LoopEntry } = {
	SwimLoop = { Handle = nil, Volume = 0, WantedAt = -math.huge },
	ClimbLoop = { Handle = nil, Volume = 0, WantedAt = -math.huge },
	EnemyInkSizzle = { Handle = nil, Volume = 0, WantedAt = -math.huge },
}
local localEmergedAt = -math.huge
local firstLandingPending = true -- the session's first spawn drop lands silently
local lastEmergeDrip = -math.huge
local lastLocalSplashAt = -math.huge -- (squid VFX) the last local FormSplash / DiveSplash
local lowInkArmed = true
local lastInk: number? = nil
local punchThread: thread? = nil
local rainLoops: { [number]: any } = {}
local freezeTrigger: { Effect: string, Delay: number }? = nil -- Studio DevBridge "FreezeOn" (screenshots)

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function count(map: { [string]: number }, key: string)
	map[key] = (map[key] or 0) + 1
end

local function recordTrace(effect: string, position: Vector3?, detail: string?)
	if not traceEnabled then
		return
	end
	traceHead = traceHead % TRACE_SIZE + 1
	trace[traceHead] = { Effect = effect, At = os.clock(), Position = position, Detail = detail }
end

local function isFiniteVector(value: any): boolean
	return typeof(value) == "Vector3" and value.X == value.X and value.Y == value.Y and value.Z == value.Z
		and math.abs(value.X) < 1e7 and math.abs(value.Y) < 1e7 and math.abs(value.Z) < 1e7
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function distanceToCamera(position: Vector3): number
	local camera = cameraPosition()
	return if camera then (position - camera).Magnitude else 0
end

local function localId(): number?
	local controller = CharacterController :: any
	if type(controller.GetCombatantId) == "function" then
		local ok, id = pcall(controller.GetCombatantId, controller)
		if ok and type(id) == "number" then
			return id
		end
	end
	local player = Players.LocalPlayer
	local id = if player then player:GetAttribute(Keys.PlayerAttributes.CombatantId) else nil
	return if type(id) == "number" then id else nil
end

local function recordFolder(id: number?): Instance?
	if id == nil then
		return nil
	end
	local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	return if combatants then combatants:FindFirstChild(tostring(id)) else nil
end

local function attribute(id: number?, name: string): any
	local folder = recordFolder(id)
	return if folder then folder:GetAttribute(name) else nil
end

local function ownerColor(ownerId: any): Color3
	if type(ownerId) ~= "number" or ownerId <= 0 then
		return COLORS.Neutral
	end
	local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = if owners then owners:FindFirstChild(tostring(ownerId)) else nil
	if value and value:IsA("Color3Value") then
		return value.Value
	end
	return COLORS.Neutral
end

local function combatantColor(id: number?): Color3?
	local owner = attribute(id, ATTR.PaintOwnerId)
	if type(owner) == "number" and owner > 0 then
		return ownerColor(owner)
	end
	return nil
end

local function localColor(): Color3
	return combatantColor(localId()) or COLORS.Neutral
end

local function hostileColor(victimId: number?): Color3?
	local owner = FeedbackMap.hostileOwner(attribute(victimId, ATTR.TeamId))
	return if owner then ownerColor(owner) else nil
end

local function stateOf(id: number?): number
	local value = attribute(id, ATTR.State)
	return if type(value) == "number" and CharacterState.IsValidId(value) then value else STATE.None
end

-- Where a combatant's puppet is (chest in kid form, mantle in squid form).
local function anchorOf(id: number): Vector3?
	local visuals = CharacterVisualController :: any
	if type(visuals.GetAttachment) ~= "function" then
		return nil
	end
	local form = CharacterState.GetInfo(stateOf(id)).Form
	local name = if form == "Squid" then "SquidBody" else "Chest"
	local ok, attachment = pcall(visuals.GetAttachment, visuals, id, name)
	if ok and attachment ~= nil then
		return (attachment :: Attachment).WorldPosition
	end
	return nil
end

local function groundBelow(position: Vector3): Vector3?
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil then
		return nil
	end
	groundParams.FilterDescendantsInstances = { map }
	local result = Workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -GROUND_PROBE, 0), groundParams)
	return if result then result.Position else nil
end

local function settingNumber(key: string, fallback: number): number
	local settings = SettingsController :: any
	local ok, value = pcall(settings.GetValue, settings, key)
	return if ok and type(value) == "number" then value else fallback
end

local function play(cue: string, position: Vector3?, volume: number?, pitch: number?)
	local ok, err = pcall(AudioController.Play, AudioController, cue, position, { Volume = volume, Pitch = pitch })
	if not ok then
		log:Warn("audio %s failed: %s", cue, tostring(err))
	end
end

local function shake(amount: number, position: Vector3?)
	if amount <= 0 then
		return
	end
	local camera = CameraController :: any
	if type(camera.AddShake) == "function" then
		pcall(camera.AddShake, camera, amount, position)
		recordTrace("Shake", position, string.format("%.3f", amount))
	end
end

-- A short FOV punch (INKWAVE screenfx kickPunch), scaled by the CameraShake setting.
local function punch(amount: number)
	local camera = CameraController :: any
	if type(camera.SetFovKick) ~= "function" then
		return
	end
	local scaled = amount * settingNumber("CameraShake", 1)
	if math.abs(scaled) < 0.05 then
		return
	end
	pcall(camera.SetFovKick, camera, "FxPunch", scaled)
	if punchThread then
		pcall(task.cancel, punchThread)
	end
	punchThread = task.delay(SHAKE.PunchTime, function()
		punchThread = nil
		pcall(camera.SetFovKick, camera, "FxPunch", nil)
	end)
end

local function takeBudget(): boolean
	if frameBudget >= params.EffectsPerFrame then
		return false
	end
	frameBudget += 1
	return true
end

local function pruneMarks(list: { Mark }, window: number, now: number)
	for index = #list, 1, -1 do
		if now - list[index].At > window then
			table.remove(list, index)
		end
	end
end

local function nearMark(list: { Mark }, position: Vector3, radius: number, window: number, now: number): boolean
	for _, mark in list do
		if now - mark.At <= window and (mark.Position - position).Magnitude <= radius then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------
-- Recipes
------------------------------------------------------------------------------------------------

type PlayOptions = {
	Color: Color3,
	Normal: Vector3?,
	Direction: Vector3?,
	Radius: number?,
	Scale: number?,
	Silent: boolean?,
	Local: boolean?,
	Volume: number?,
	Critical: boolean?,
	NoShake: boolean?,
	Surface: boolean?, -- (squid VFX) the position is on its surface already (Normal = its normal): no floor raycast
	Count: number?, -- (squid VFX) multiplies the Ink lines' glob counts only (far remote splashes)
	GroundAt: Vector3?, -- (death goo) Ground lines play here (the floor or wall the caller found), no raycast
	Airborne: boolean?, -- (death goo) nothing near: goo strings spread every way
	AltColor: Color3?, -- (death goo) the goo strings' second ink (the victim's own)
	CameraSafe: boolean?, -- (death goo) the victim's own view: goo kept off the lens
}

local function lineDirection(kind: string?, options: PlayOptions): Vector3
	if kind == "Up" then
		return Vector3.yAxis
	elseif kind == "Down" then
		return -Vector3.yAxis
	elseif kind == "Forward" then
		return if options.Direction then options.Direction else Vector3.yAxis
	elseif kind == "Back" then
		return if options.Direction then -options.Direction else Vector3.yAxis
	end
	return options.Normal or Vector3.yAxis
end

-- (VFX audit, 2026-10-09) One `Ink` line of a recipe: the new ink look (the user's commSplats2 pack) through
-- ProjectileRenderer's ink VFX. Cosmetic: a failure is logged, never raised.
local function playInk(line: FXConfig.InkLine, origin: Vector3, direction: Vector3, options: PlayOptions, radius: number, isLocal: boolean)
	if line.Chance ~= nil and rng:NextNumber() >= line.Chance then
		return -- (squid VFX) a line drawn on a share of the plays (per-frame wakes)
	end
	local color = options.Color
	local scale = (line.Scale or 1) * (options.Scale or 1)
	local kind = line.Kind
	local ok, err = pcall(function()
		if kind == "Set" and line.Set ~= nil then
			local range = if isLocal then math.huge else params.EffectDistance + 1
			ProjectileRenderer:PlayInkSet(origin, direction, color, line.Set :: string, scale, range)
		elseif kind == "Splat" then
			local size = ((line.Size or 0) + (line.SizePerRadius or 0) * radius) * (options.Scale or 1)
			ProjectileRenderer:PlayInkSplat(origin, direction, color, math.max(size, 0.5), line.Body)
		elseif kind == "Globs" then
			local total = Quality.scaleCount(line.Count or 1, params.CountScale * (options.Scale or 1) * (options.Count or 1))
			ProjectileRenderer:PlayInkGlobs(origin, direction, color, total, scale, line.Speed, line.Spread, line.Land)
		elseif kind == "Ring" then
			ProjectileRenderer:PlayInkRing(origin, (line.Radius or 5) * scale, color)
		elseif kind == "Goo" and line.Preset ~= nil then
			-- (death goo) strings of goo around the surface's normal (in the air: every way)
			local axis = if options.Airborne then nil else direction
			ProjectileRenderer:PlayInkGoo(origin, axis, color, options.AltColor, line.Preset :: string, scale, options.CameraSafe)
		elseif kind == "Drip" then
			local speed = line.Speed or { 0, 0 }
			for _ = 1, Quality.scaleCount(line.Count or 1, params.CountScale) do
				local velocity = direction * (speed[1] + (speed[2] - speed[1]) * rng:NextNumber())
				ProjectileRenderer:DripInk(origin, velocity, color, (line.Width or 0.6) * scale, line.DripStyle)
			end
		end
	end)
	if not ok then
		log:Debug("ink line %s failed: %s", tostring(kind), tostring(err))
	end
end

-- Plays a recipe; returns false when culled (distance / budget / quality).
local function playRecipe(name: string, position: Vector3, options: PlayOptions): boolean
	local recipe = RECIPES[name]
	local system = particles
	if recipe == nil or system == nil or not started then
		return false
	end
	local isLocal = options.Local == true
	if not Quality.inRange(distanceToCamera(position), params.EffectDistance, isLocal) then
		count(skipped, name)
		return false
	end
	if not (recipe.Critical or options.Critical or isLocal) and not takeBudget() then
		count(skipped, name)
		return false
	end
	local radius = options.Radius or 0
	local scale = params.CountScale * (options.Scale or 1)
	local ground: Vector3? = nil
	local groundChecked = false
	for _, line in recipe.Lines do
		if Quality.lineAllowed(line.MinQuality, params) then
			local total = Quality.scaleCount(line.Count + (line.CountPerRadius or 0) * radius, scale)
			if total > 0 then
				local direction = lineDirection(line.Direction, options)
				local origin = position
				if line.Ground and options.GroundAt ~= nil then
					origin = options.GroundAt :: Vector3
				elseif line.Ground and not options.Surface then
					if not groundChecked then
						groundChecked = true
						ground = groundBelow(position)
					end
					origin = ground or position
				end
				if line.Offset then
					origin += direction * line.Offset
				end
				system:Emit(line.Style, origin, direction, options.Color, total, line.Speed, line.Spread)
			end
		end
	end
	-- (VFX audit, 2026-10-09) the recipe's new ink look
	local inkLines = recipe.Ink
	if inkLines ~= nil then
		for _, line in inkLines do
			if Quality.lineAllowed(line.MinQuality, params) then
				local direction = lineDirection(line.Direction, options)
				local origin = position
				if line.Ground and options.GroundAt ~= nil then
					origin = options.GroundAt :: Vector3
				elseif line.Ground and not options.Surface then
					if not groundChecked then
						groundChecked = true
						ground = groundBelow(position)
					end
					origin = ground or position
				end
				if line.Offset then
					origin += direction * line.Offset
				end
				playInk(line, origin, direction, options, radius, isLocal)
			end
		end
	end
	if recipe.Sound and not options.Silent then
		play(recipe.Sound, if isLocal then nil else position, options.Volume or recipe.SoundVolume)
	end
	if recipe.Shake and not options.NoShake then
		shake(recipe.Shake, position)
	end
	local blurStrength = recipe.Blur
	if blurStrength and screen then
		local proximity = 1 - distanceToCamera(position) / FXConfig.Screen.Blur.Radius
		if proximity > 0 then
			(screen :: ScreenFx.ScreenFx):BlurPulse(blurStrength * proximity)
		end
	end
	count(played, name)
	recordTrace(name, position)
	local trigger = freezeTrigger
	if trigger and trigger.Effect == name then
		freezeTrigger = nil
		task.delay(trigger.Delay, function()
			if particles then
				(particles :: Particles.Particles):SetTimeScale(0)
			end
		end)
	end
	return true
end

-- (squid VFX, 2026-10-08; deaths since 2026-10-09) Where a squid's ink splash or a death burst sits: the floor
-- within SQUID_FLOOR_REACH under `position`, else (a wall swimmer, when `walls`) the nearest wall within
-- SQUID_WALL_REACH around it. Returns the point and the surface's normal, or nil when neither is near.
-- `floorReach`: how far below it looks for the floor (default SQUID_FLOOR_REACH; deaths DEATH_FLOOR_REACH).
local function squidSurface(position: Vector3, velocity: Vector3?, walls: boolean, floorReach: number?): (Vector3?, Vector3?)
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil or not isFiniteVector(position) then
		return nil, nil
	end
	groundParams.FilterDescendantsInstances = { map }
	local floor = Workspace:Raycast(position + Vector3.new(0, 0.5, 0), Vector3.new(0, -((floorReach or SQUID_FLOOR_REACH) + 0.5), 0), groundParams)
	if floor ~= nil then
		return floor.Position, floor.Normal
	end
	if not walls then
		return nil, nil
	end
	local probes = table.clone(WALL_PROBES)
	local flat = if velocity ~= nil and isFiniteVector(velocity) then Vector3.new(velocity.X, 0, velocity.Z) else Vector3.zero
	if flat.Magnitude > 1e-3 then
		table.insert(probes, flat.Unit)
	end
	local best: RaycastResult? = nil
	for _, direction in probes do
		local hit = Workspace:Raycast(position, direction * SQUID_WALL_REACH, groundParams)
		if hit ~= nil and math.abs(hit.Normal.Y) < 0.7 and (best == nil or hit.Distance < (best :: RaycastResult).Distance) then
			best = hit
		end
	end
	if best ~= nil then
		return (best :: RaycastResult).Position, (best :: RaycastResult).Normal
	end
	return nil, nil
end

------------------------------------------------------------------------------------------------
-- Deaths: the elimination event (killer) and the puppet's Burst (position) are joined here
------------------------------------------------------------------------------------------------

-- (coin drop) The coins of a splat burst out of the victim, a little above the ground under it: `earned` coins
-- (KillRewards: the splat's, or since 2026-10-08 an assist's), drawn as CoinDrop.pieces(earned) pieces; the
-- pieces of `bonusEarned` of them (2026-10-08: Headshot / Dominating) leave as the second, bonus fountain.
local function spawnCoins(position: Vector3, earned: number, bonusEarned: number?): number
	local drop = coins
	if drop == nil or not isFiniteVector(position) then
		return 0
	end
	local count = CoinDrop.pieces(earned)
	if count <= 0 then
		return 0
	end
	local bonusCoins = math.max(bonusEarned or 0, 0)
	local bonus = if bonusCoins > 0 then math.max(count - CoinDrop.pieces(earned - bonusCoins), 0) else 0
	local ground = groundBelow(position)
	local origin = if ground then ground + Vector3.new(0, COIN.OriginLift, 0) else position + Vector3.new(0, 1, 0)
	local spawned = drop:Spawn(origin, count, if ground then ground.Y else nil, bonus)
	if spawned > 0 then
		playRecipe("CoinBurst", origin, { Color = COIN.ParticleColor, Critical = true, Local = true })
		recordTrace("CoinDrop", origin, string.format("%d (+%d bonus)", spawned, bonus))
		if bonus > 0 then
			-- the bonus fountain's own sparkle burst, bigger, when it leaves
			task.delay(CoinDrop.bonusDelay(spawned - bonus), function()
				if started then
					playRecipe("CoinBurst", origin, { Color = COIN.ParticleColor, Critical = true, Local = true, Scale = COIN.Launch.Bonus.Sparkle })
				end
			end)
		end
	end
	return spawned
end

-- (2026-10-08) Works out, as an elimination arrives, the coins it earns me: my splat (KillRewards.forSplat with my
-- streak after it: the Headshot / Dominating bonuses) or my assist (forAssist). Every elimination moves the streaks.
local function noteCoins(event: any)
	local streakAfter = KillRewards.advanceStreak(coinStreaks, event)
	local me = localId()
	if me == nil or event.VictimId == me then
		return
	end
	if event.KillerId == me then
		local reward = KillRewards.forSplat(event.Headshot == true, streakAfter, nil)
		coinEarned[event] = { Total = reward.Total, Bonus = reward.Headshot + reward.Dominating }
	elseif KillRewards.isAssist(event, me) then
		coinEarned[event] = { Total = KillRewards.forAssist(nil).Total, Bonus = 0 }
	end
end

-- `event` (the CombatantEliminated payload, when known): my splats drop coins (KillRewards.forSplat: the splat,
-- and since 2026-10-08 its Headshot / Dominating bonus as a second fountain) and so do my assists
-- (KillRewards.forAssist), once per event (noteCoins worked the amounts out when the event arrived).
-- (death goo, 2026-10-09) `altColor`: the victim's own ink, a third of the goo strings (when someone splatted them).
-- The burst finds the floor or wall the victim was on: the goo bursts out of it and the ripple lies on it (none: a
-- death in the air, the strings spread every way); the victim's own view keeps the goo off the lens.
-- (2026-11-18, NewInkShot Settings: SHOW DEATH EFFECTS; reference/settings_newinkshot/build/systems) the player's
-- ShowDeathEffects off: no goo burst for anyone's splat (the coins still drop); on (the default) = the burst as before.
local function playDeathBurst(victimId: number, position: Vector3, color: Color3, event: any?, altColor: Color3?)
	table.insert(recentBursts, { Position = position, At = os.clock() })
	local settings = SettingsController :: any
	local okShow, shown = pcall(settings.GetValue, settings, "ShowDeathEffects")
	if not okShow or shown ~= false then
		local isLocal = victimId == localId()
		local surface, normal = squidSurface(position, nil, true, DEATH_FLOOR_REACH)
		playRecipe("DeathBurst", position, {
			Color = color,
			Critical = true,
			Local = isLocal,
			Normal = normal,
			GroundAt = surface,
			Airborne = surface == nil,
			AltColor = if altColor ~= nil and altColor ~= color then altColor else nil,
			CameraSafe = isLocal,
		})
	else
		recordTrace("DeathBurstOff", nil) -- (2026-11-18) the DevBridge trace shows the skip
	end
	if type(event) == "table" and not coinEvents[event] then
		local earned = coinEarned[event]
		if earned ~= nil then
			coinEvents[event] = true
			spawnCoins(position, earned.Total, earned.Bonus)
		end
	end
end

local function onBurst(victimId: number, position: Vector3, victimColor: Color3)
	if not started or not isFiniteVector(position) then
		return
	end
	local now = os.clock()
	local pending = pendingDeaths[victimId]
	if pending and not pending.Consumed and now - pending.At <= DEATHS.EventWindow then
		pending.Consumed = true
		local altColor = if pending.KillerColor ~= nil then victimColor else nil
		playDeathBurst(victimId, position, FeedbackMap.deathColor(pending.KillerColor, hostileColor(victimId), victimColor), pending.Event, altColor)
		return
	end
	if pending and pending.Consumed and now - pending.At <= DEATHS.EventWindow then
		return -- (death goo) this death already burst where the elimination said (its puppet's Burst came late)
	end
	-- The puppet died before the elimination reached us: wait a moment for the killer's colour.
	awaitingBursts[victimId] = { Position = position, VictimColor = victimColor, At = now }
	task.delay(DEATHS.BurstDeferral, function()
		local waiting = awaitingBursts[victimId]
		if waiting and waiting.At == now then
			awaitingBursts[victimId] = nil
			playDeathBurst(victimId, waiting.Position, FeedbackMap.deathColor(nil, hostileColor(victimId), waiting.VictimColor))
		end
	end)
end

local function onEliminated(event: any)
	if type(event) ~= "table" or type(event.VictimId) ~= "number" then
		return
	end
	noteCoins(event) -- (2026-10-08) before any death burst of this event
	local victimId = event.VictimId
	local killerId = if type(event.KillerId) == "number" then event.KillerId else nil
	local killerColor = combatantColor(killerId)
	local now = os.clock()
	local record = records[victimId]
	if record then
		record.HasDied = true
	end
	local me = localId()
	if killerId ~= nil and killerId == me and victimId ~= me then
		if screen then
			(screen :: ScreenFx.ScreenFx):KillFlash(localColor())
			recordTrace("KillFlash", nil)
		end
		punch(SHAKE.KillPunch)
	end
	if victimId == me then
		shake(SHAKE.Splatted)
	end

	local waiting = awaitingBursts[victimId]
	if waiting then
		awaitingBursts[victimId] = nil
		local altColor = if killerColor ~= nil then waiting.VictimColor else nil
		playDeathBurst(victimId, waiting.Position, FeedbackMap.deathColor(killerColor, hostileColor(victimId), waiting.VictimColor), event, altColor)
		pendingDeaths[victimId] = { Event = event, At = now, KillerColor = killerColor, Consumed = true }
		return
	end
	if isFiniteVector(event.Position) then
		table.insert(recentBursts, { Position = event.Position, At = now })
	end
	local pending: PendingDeath = { Event = event, At = now, KillerColor = killerColor, Consumed = false }
	pendingDeaths[victimId] = pending
	-- No puppet Burst (puppet culled, streamed out, never bound): burst at the event position.
	task.delay(DEATHS.BurstWait, function()
		if pending.Consumed or pendingDeaths[victimId] ~= pending then
			return
		end
		pending.Consumed = true
		local position = event.Position
		if isFiniteVector(position) then
			local altColor = if killerColor ~= nil then combatantColor(victimId) else nil
			local chest = position + Vector3.new(0, DEATH_CHEST_LIFT, 0) -- (death goo) the event's position is the feet
			playDeathBurst(victimId, chest, FeedbackMap.deathColor(killerColor, hostileColor(victimId), COLORS.Neutral), event, altColor)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- Paint impacts
------------------------------------------------------------------------------------------------

local function impact(
	position: Vector3,
	normal: Vector3?,
	radius: number,
	color: Color3,
	isLocal: boolean,
	stretch: number?,
	shape: string?
): boolean
	local feedback = FeedbackMap.splat(radius, normal, stretch, shape)
	if feedback == nil then
		return false
	end
	if not Quality.inRange(distanceToCamera(position), params.ImpactDistance, isLocal) then
		count(skipped, "PaintImpact")
		return false
	end
	local shown = playRecipe(feedback.Recipe, position, {
		Color = color,
		Normal = normal,
		Radius = radius,
		Local = isLocal,
	})
	if shown then
		play(feedback.Cue, position, feedback.Volume)
	end
	return shown
end

local function onRecordApplied(record: any)
	if not started or type(record) ~= "table" or not isFiniteVector(record.Position) then
		return
	end
	local radius = record.Radius
	if type(radius) ~= "number" or radius < IMPACTS.MinRadius then
		return
	end
	local now = os.clock()
	local position = record.Position :: Vector3
	if nearMark(predictedImpacts, position, IMPACTS.PredictedRadius, IMPACTS.PredictedWindow, now) then
		count(skipped, "PaintImpactPredicted")
		return
	end
	if nearMark(recentBursts, position, IMPACTS.BurstRadius, IMPACTS.BurstWindow, now) then
		count(skipped, "PaintImpactBurst")
		return
	end
	local normal = if isFiniteVector(record.Normal) then record.Normal :: Vector3 else nil
	local stretch = if type(record.Stretch) == "number" then record.Stretch else nil
	local shape = if type(record.Shape) == "string" then record.Shape else nil
	impact(position, normal, radius, ownerColor(record.OwnerId), false, stretch, shape)
end

------------------------------------------------------------------------------------------------
-- Records (HP drops, special ready, local ink, lives)
------------------------------------------------------------------------------------------------

-- A remote combatant lost HP (any hit near the camera, INKWAVE fxHooks._hit). The HP attribute can
-- replicate in the same frame as, and before, the attacker's CombatFeedback; the splash waits one
-- short beat so a CombatFeedback for the same victim (the precise hit point) wins the dedupe.
local function onHpChanged(state: RecordState, value: any)
	local previous = state.HP
	state.HP = if type(value) == "number" then value else nil
	if type(value) ~= "number" or previous == nil or value >= previous or value <= 0 then
		return
	end
	local id = state.Id
	if id == localId() then
		return -- DamageTaken covers the local victim
	end
	local amount = previous - value
	if not FeedbackMap.isHitDrop(amount, stateOf(id)) then
		return -- enemy-ink damage ticks, not a hit
	end
	local changedAt = os.clock()
	task.delay(HITS.FeedbackWait, function()
		local now = os.clock()
		if not started or records[id] ~= state or not state.Alive then
			return
		end
		if state.LastFeedbackAt >= changedAt - HITS.FeedbackSuppress or now - state.LastHitAt < HITS.MinInterval then
			return
		end
		state.LastHitAt = now
		local position = anchorOf(id)
		if position == nil then
			return
		end
		local color = hostileColor(id) or COLORS.Neutral
		local camera = cameraPosition()
		local away = if camera then (position - camera) else Vector3.zAxis
		local direction = Vector3.new(away.X, 0, away.Z)
		direction = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.zAxis
		recordTrace("HpDrop", position, string.format("id=%d %s->%s", id, tostring(previous), tostring(value)))
		if playRecipe("HitSplash", position, { Color = color, Direction = direction + Vector3.new(0, 0.4, 0) }) then
			local volume, pitch = FeedbackMap.bodyHit(amount)
			play("InkHitBody", position, volume, pitch)
		end
	end)
end

local function onSpecialReady(state: RecordState, value: any)
	local ready = value == true
	local was = state.SpecialReady
	state.SpecialReady = ready
	if not ready or was or not state.Alive then
		return
	end
	local id = state.Id
	local isLocal = id == localId()
	local position = anchorOf(id)
	if position then
		playRecipe("SpecialReady", position, { Color = combatantColor(id) or COLORS.Neutral, Local = isLocal })
	end
	if isLocal then
		play("SpecialReady")
	end
end

local function onLocalInk(value: any)
	local maxInk = attribute(localId(), ATTR.MaxInk)
	local tank = if type(maxInk) == "number" and maxInk > 0 then maxInk else PlayerConfig.Ink.Max
	if type(value) ~= "number" then
		return
	end
	local previous = lastInk
	lastInk = value
	local record = records[localId() or -1]
	local alive = record ~= nil and record.Alive
	if not alive or previous == nil then
		return
	end
	local threshold = PlayerConfig.Ink.LowInkThreshold
	local kid = CharacterState.GetInfo(stateOf(localId())).Form == "Kid"
	if value < threshold and previous >= threshold and lowInkArmed and kid then
		lowInkArmed = false
		play("LowInk", nil, 0.7)
	elseif value >= threshold + LOW_INK_REARM then
		lowInkArmed = true
	end
	if value >= tank and previous < tank * REFILL_FROM and os.clock() - (record :: RecordState).SpawnedAt > SPAWN_QUIET then
		play("RefillFull", nil, 0.5)
	end
end

local function onAlive(state: RecordState, value: any)
	local alive = value == true
	if state.Alive and not alive then
		state.HasDied = true
	elseif alive and not state.Alive then
		state.SpawnedAt = os.clock()
		if state.Id == localId() then
			lastInk = nil
			lowInkArmed = true
		end
	end
	state.Alive = alive
end

local function watchRecord(folder: Instance)
	local id = tonumber(folder.Name)
	if id == nil or records[id] ~= nil then
		return
	end
	local recordMaid = Maid.new()
	local state: RecordState = {
		Id = id,
		Folder = folder,
		Maid = recordMaid,
		HP = folder:GetAttribute(ATTR.HP) :: any,
		Alive = folder:GetAttribute(ATTR.Alive) == true,
		SpecialReady = folder:GetAttribute(ATTR.SpecialReady) == true,
		HasDied = false,
		SpawnedAt = os.clock(),
		LastHitAt = -math.huge,
		LastFeedbackAt = -math.huge,
		StepPhase = rng:NextNumber(),
		PuppetStepAt = -math.huge,
		PendingStep = false,
		StepPosition = nil,
		WakeAcc = 0,
		GlowAcc = rng:NextNumber(),
		LastAnchor = nil,
		Speed = 0,
		Velocity = Vector3.zero,
	}
	records[id] = state
	recordMaid:Add(folder:GetAttributeChangedSignal(ATTR.HP):Connect(function()
		onHpChanged(state, folder:GetAttribute(ATTR.HP))
	end))
	recordMaid:Add(folder:GetAttributeChangedSignal(ATTR.SpecialReady):Connect(function()
		onSpecialReady(state, folder:GetAttribute(ATTR.SpecialReady))
	end))
	recordMaid:Add(folder:GetAttributeChangedSignal(ATTR.Alive):Connect(function()
		onAlive(state, folder:GetAttribute(ATTR.Alive))
	end))
	recordMaid:Add(folder:GetAttributeChangedSignal(ATTR.Ink):Connect(function()
		if id == localId() then
			onLocalInk(folder:GetAttribute(ATTR.Ink))
		end
	end))
end

local function unwatchRecord(folder: Instance)
	local id = tonumber(folder.Name)
	local state = if id then records[id] else nil
	if state and state.Folder == folder then
		state.Maid:Destroy()
		records[state.Id] = nil
	end
end

local function hookCombatants(container: Instance)
	for _, child in container:GetChildren() do
		watchRecord(child)
	end
	maid:Add(container.ChildAdded:Connect(watchRecord))
	maid:Add(container.ChildRemoved:Connect(unwatchRecord))
end

------------------------------------------------------------------------------------------------
-- Character visual events (remote combatants) and local movement events
------------------------------------------------------------------------------------------------

local function isFresh(state: RecordState?): boolean
	return state ~= nil and os.clock() - state.SpawnedAt < SPAWN_FRESH
end

local function inkColorAt(feet: Vector3): Color3?
	local paint = PaintController :: any
	if type(paint.GetOwnerAt) ~= "function" then
		return nil
	end
	local ok, sample = pcall(paint.GetOwnerAt, paint, feet, Vector3.yAxis, 3)
	if ok and type(sample) == "table" and type(sample.OwnerId) == "number" and sample.OwnerId > 0 then
		return ownerColor(sample.OwnerId)
	end
	return nil
end

-- (squid VFX) A squid splash recipe (FormSplash / DiveSplash: the reference video's burst of ink globs, swirl rings and
-- bubbles) on the ink under or beside `position`, a wall's too: the recipe's Ground lines take the surface found
-- instead of the floor below. One local splash per moment (back to kid form in ink also emerges; a ledge pop also
-- emerges): the first one plays. Other players' splashes throw fewer globs the further they are (SQUID_NEAR).
local function playSquidSplash(name: string, position: Vector3, velocity: Vector3?, options: PlayOptions): boolean
	if options.Local then
		local now = os.clock()
		if now - lastLocalSplashAt < LOCAL_SPLASH_GAP then
			return false
		end
		lastLocalSplashAt = now
	else
		local beyond = (distanceToCamera(position) - SQUID_NEAR) / math.max(1, params.EffectDistance - SQUID_NEAR)
		options.Count = math.clamp(1 - beyond * (1 - SQUID_FAR_GLOBS), SQUID_FAR_GLOBS, 1)
	end
	local point, normal = squidSurface(position, velocity, true)
	options.Normal = normal
	options.Surface = true
	return playRecipe(name, point or position, options)
end

-- (squid VFX) A swimmer's wake: rings and globs on floor ink (SwimWake); on a wall, no floor under it, the teardrops
-- kicked back (WallWake).
local function playWake(position: Vector3, velocity: Vector3, color: Color3, isLocal: boolean)
	local direction = if velocity.Magnitude > 1e-3 then velocity.Unit else Vector3.zAxis
	local point, normal = squidSurface(position, nil, false)
	if point ~= nil then
		playRecipe("SwimWake", point, { Color = color, Direction = direction, Normal = normal, Surface = true, Local = isLocal })
	else
		playRecipe("WallWake", position, { Color = color, Direction = direction, Local = isLocal })
	end
end

local function onVisualFormChanged(id: number, form: string)
	if not started or id == localId() then
		return -- the local player's swap comes from MovementController (predicted, instant)
	end
	local state = records[id]
	if state == nil or not state.Alive or isFresh(state) then
		return
	end
	local position = anchorOf(id)
	if position == nil then
		return
	end
	local options: PlayOptions = {
		Color = combatantColor(id) or COLORS.Neutral,
		Scale = if form == "Kid" then SQUID_KID_SCALE else nil,
	}
	if playSquidSplash("FormSplash", position, state.Velocity, options) then
		play(FeedbackMap.formCue(form), position, 0.5)
	end
end

local function onAnimationEvent(id: number, event: string, data: { [string]: any }?)
	if not started then
		return
	end
	local isLocal = id == localId()
	local state = records[id]
	if event == "Footstep" then
		-- (Chat 28) the puppet's real foot contact: played by footstep() in the next update
		if state ~= nil then
			state.PuppetStepAt = os.clock()
			state.PendingStep = true
			local position = if data ~= nil then data.Position else nil
			state.StepPosition = if typeof(position) == "Vector3" then position else nil
		end
		return
	end
	if event == "Spawned" then
		if state == nil then
			return
		end
		state.SpawnedAt = os.clock()
		if not state.HasDied then
			return -- first spawn of the session: no pop, no sound at playtest start
		end
		state.HasDied = false
		local position = anchorOf(id)
		if position then
			playRecipe("RespawnPop", position, { Color = combatantColor(id) or COLORS.Neutral, Local = isLocal })
		end
		if isLocal then
			play("Respawn")
			if screen then
				(screen :: ScreenFx.ScreenFx):RespawnPop()
				recordTrace("RespawnFlash", nil)
			end
		end
		return
	end
	if isLocal then
		return -- local jump / land come from MovementController
	end
	local position = anchorOf(id)
	if position == nil then
		return
	end
	if event == "Jumped" then
		play("Jump", position, 0.6)
		local ink = inkColorAt(position - Vector3.new(0, 3, 0))
		if ink then
			playRecipe("JumpSplash", position, { Color = ink })
		end
	elseif event == "Landed" then
		local speed = if data and type(data.Speed) == "number" then data.Speed else 0
		local volume = FeedbackMap.landing(speed)
		if volume then
			play("Land", position, volume)
			local ink = inkColorAt(position - Vector3.new(0, 3, 0))
			if ink then
				playRecipe("LandSplash", position, { Color = ink })
			end
		end
	end
end

local function localFeet(): Vector3?
	local controller = CharacterController :: any
	local ok, root = pcall(controller.GetRootPart, controller)
	if ok and root ~= nil then
		return (root :: BasePart).Position - Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
	end
	return nil
end

local function localVelocity(): Vector3
	local movement = MovementController :: any
	if type(movement.GetVelocity) == "function" then
		local ok, velocity = pcall(movement.GetVelocity, movement)
		if ok and typeof(velocity) == "Vector3" then
			return velocity
		end
	end
	return Vector3.zero
end

local function localState(): number
	local movement = MovementController :: any
	if type(movement.GetState) == "function" then
		local ok, value = pcall(movement.GetState, movement)
		if ok and type(value) == "number" and CharacterState.IsValidId(value) then
			return value
		end
	end
	return stateOf(localId())
end

local function onLocalFormChanged(form: string)
	if not started then
		return
	end
	if form == "Squid" and speedLines then
		(speedLines :: SpeedLines.SpeedLines):Burst()
	end
	play(FeedbackMap.formCue(form), nil, 0.8)
	local feet = localFeet()
	if feet then
		playSquidSplash("FormSplash", feet, localVelocity(), {
			Color = localColor(),
			Local = true,
			Scale = if form == "Kid" then SQUID_KID_SCALE else nil,
		})
	end
end

local function onLocalDived()
	local feet = localFeet()
	local speed = localVelocity().Magnitude / 4 -- m/s for the INKWAVE volume curve
	play("SwimSplash", nil, 0.5 * math.min(1, 0.55 + speed / 16))
	if feet then
		playSquidSplash("DiveSplash", feet, localVelocity(), { Color = localColor(), Local = true })
	end
end

local function onLocalEmerged()
	localEmergedAt = os.clock()
	local feet = localFeet()
	if feet then
		playSquidSplash("DiveSplash", feet, localVelocity(), { Color = localColor(), Local = true, Scale = 0.7 })
	end
end

local function onLocalLedgePopped()
	play("SwimSplash", nil, 0.45)
	local feet = localFeet()
	if feet then
		playSquidSplash("DiveSplash", feet, localVelocity(), { Color = localColor(), Local = true })
	end
end

local function onLocalJumped(swimJump: boolean)
	play(if swimJump then "SwimSplash" else "Jump", nil, 0.6)
	local feet = localFeet()
	if swimJump and feet then
		playRecipe("JumpSplash", feet, { Color = localColor(), Local = true })
	end
end

local function onLocalLanded(speed: number)
	if firstLandingPending then
		firstLandingPending = false
		local record = records[localId() or -1]
		if record == nil or not record.HasDied then
			return -- the first spawn drop of the session: nothing plays at playtest start
		end
	end
	local volume = FeedbackMap.landing(speed)
	if volume == nil then
		return
	end
	local submerged = CharacterState.GetInfo(localState()).Submerged
	play(if submerged then "SwimSplash" else "Land", nil, volume)
	local feet = localFeet()
	if feet then
		local ink = inkColorAt(feet)
		if ink then
			playRecipe("LandSplash", feet, { Color = ink, Local = true })
		end
	end
end

local function onLocalSwimWake(feet: Vector3, velocity: Vector3)
	if not started or not isFiniteVector(feet) or typeof(velocity) ~= "Vector3" then
		return
	end
	playWake(feet, velocity, localColor(), true)
end

------------------------------------------------------------------------------------------------
-- Remote messages
------------------------------------------------------------------------------------------------

local function onCombatFeedback(payload: any)
	if not started or type(payload) ~= "table" or not isFiniteVector(payload.Position) then
		return
	end
	local position = payload.Position :: Vector3
	local victim = if type(payload.VictimId) == "number" then records[payload.VictimId] else nil
	if victim then
		victim.LastFeedbackAt = os.clock()
	end
	local camera = cameraPosition()
	local shot = if camera then position - camera else Vector3.zAxis
	local direction = if shot.Magnitude > 1e-3 then shot.Unit else Vector3.zAxis
	if payload.Blocked == true then
		playRecipe("ImmuneSpark", position, { Color = COLORS.Immune, Direction = direction, Critical = true })
		return
	end
	local amount = if type(payload.Amount) == "number" then payload.Amount else 0
	if amount <= 0 then
		return
	end
	playRecipe("HitSpark", position, { Color = localColor(), Direction = direction, Critical = true })
	local volume, pitch = FeedbackMap.bodyHit(amount)
	play("InkHitBody", position, volume, pitch)
end

local function onDamageTaken(payload: any)
	if not started or type(payload) ~= "table" or type(payload.Amount) ~= "number" or payload.Amount <= 0 then
		return
	end
	local amount = payload.Amount :: number
	shake(FeedbackMap.hurtShake(amount))
	if screen then
		(screen :: ScreenFx.ScreenFx):HurtPulse(math.clamp(amount / 60, 0.1, 1))
		recordTrace("HurtPulse", nil, string.format("%.1f", amount))
	end
	if amount >= SHAKE.HeavyHitDamage then
		punch(SHAKE.HitPunch)
	end
end

local weaponConfig: any = nil
local weaponConfigChecked = false

local function getWeaponConfig(): any
	if not weaponConfigChecked then
		weaponConfigChecked = true
		local module = ReplicatedStorage.Shared.Config:FindFirstChild("WeaponConfig")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			weaponConfig = if ok then result else nil
		end
	end
	return weaponConfig
end

-- Remote chargers: a positional "ChargerCharge" loop from the laser telegraphs (Begin / Hold every
-- 0.5 s) until ChargeEnd, the real shot, or silence (a lost ChargeEnd never leaves a loop running).
local REMOTE_CHARGE_TIMEOUT = 1.2
local remoteChargeLoops: { [number]: { Handle: any, Seen: number } } = {}

local function stopRemoteCharge(shooterId: number)
	local entry = remoteChargeLoops[shooterId]
	if entry ~= nil then
		remoteChargeLoops[shooterId] = nil
		pcall(function()
			entry.Handle:Stop(0.1)
		end)
	end
end

-- (audit 2026-11-13, Round 5, client_gameplay#58) AudioController:CanRestartLoop (its switch VoicePriority on and a voice
-- free); false when the switch is off or the controller has no such method (an older one, a spec's stand-in), so the
-- handles are not even asked then
local function canRestartLoop(cue: string): boolean
	local audio = AudioController :: any
	if type(audio.CanRestartLoop) ~= "function" then
		return false
	end
	local ok, yes = pcall(audio.CanRestartLoop, audio, cue)
	return ok and yes == true
end

local function onChargeTelegraph(shooterId: number, variant: string, origin: Vector3)
	if variant == "ChargeEnd" then
		stopRemoteCharge(shooterId)
		return
	end
	local now = os.clock()
	local entry = remoteChargeLoops[shooterId]
	if entry ~= nil then
		entry.Seen = now
		-- (audit 2026-11-13, Round 5, client_gameplay#58) a charge loop another charger's took starts again once a voice
		-- is free (AudioController's switch VoicePriority; off = it stays silent, as before)
		local okPlaying, playing = true, true
		if canRestartLoop("ChargerCharge") then
			okPlaying, playing = pcall(function(): boolean
				return entry.Handle:IsPlaying()
			end)
		end
		if okPlaying and not playing then
			local okStart, fresh = pcall(AudioController.StartLoop, AudioController, "ChargerCharge", origin, { Volume = 0.5 })
			if okStart and fresh ~= nil then
				entry.Handle = fresh
			end
			return
		end
		pcall(function()
			entry.Handle:Set({ Position = origin })
		end)
		return
	end
	local ok, handle = pcall(AudioController.StartLoop, AudioController, "ChargerCharge", origin, { Volume = 0.5 })
	if not ok or handle == nil then
		return
	end
	local created = { Handle = handle, Seen = now }
	remoteChargeLoops[shooterId] = created
	task.spawn(function()
		while remoteChargeLoops[shooterId] == created do
			task.wait(0.5)
			if remoteChargeLoops[shooterId] == created and os.clock() - created.Seen > REMOTE_CHARGE_TIMEOUT then
				stopRemoteCharge(shooterId)
			end
		end
	end)
end

-- (muzzle shot, 2026-10-11) The shot of combatant `id` leaving `origin` comes out of its visible barrel (its puppet's
-- "Muzzle" attachment: the held gun's tip, the first-person view gun's too): ProjectileRenderer plays the shot's
-- muzzle shot there. Returns the barrel when it's that shot's (near `origin`).
local function hintBarrel(id: number?, origin: Vector3): Attachment?
	local visuals = CharacterVisualController :: any
	if id == nil or type(visuals.GetAttachment) ~= "function" then
		return nil
	end
	local ok, attachment = pcall(visuals.GetAttachment, visuals, id, "Muzzle")
	if not ok or typeof(attachment) ~= "Instance" or not (attachment :: Instance):IsA("Attachment") then
		return nil
	end
	local barrel = attachment :: Attachment
	if (barrel.WorldPosition - origin).Magnitude > ShotVfxConfig.MuzzleShot.MaxGap then
		return nil -- not where this shot left (a parked puppet)
	end
	local renderer = ProjectileRenderer :: any
	if type(renderer.HintMuzzle) == "function" then
		pcall(renderer.HintMuzzle, renderer, origin, barrel)
	end
	return barrel
end

local function onShotFired(payload: any)
	if not started or type(payload) ~= "table" or not isFiniteVector(payload.Origin) then
		return
	end
	if payload.ShooterId == localId() then
		return -- local shots are played by the weapon itself (Chat 07 hooks)
	end
	local origin = payload.Origin :: Vector3
	local archetype = FeedbackMap.archetypeOf(payload.WeaponId, getWeaponConfig())
	local seed = if type(payload.Seed) == "number" then payload.Seed else nil
	local charge = if type(payload.Charge) == "number" then payload.Charge else nil
	local variant = if type(payload.Variant) == "string" then payload.Variant else nil
	local shooterId = if type(payload.ShooterId) == "number" then payload.ShooterId else nil
	if FeedbackMap.isChargeTelegraph(variant) then
		if shooterId ~= nil then
			onChargeTelegraph(shooterId, variant :: string, origin)
		end
		return
	end
	if archetype == "Charger" and shooterId ~= nil then
		stopRemoteCharge(shooterId) -- the real shot ends the charge
	end
	if archetype ~= "Roller" and archetype ~= "Slosher" then
		hintBarrel(shooterId, origin) -- (muzzle shot) a gun's shot leaves the shooter's visible barrel
	end
	for _, shot in FeedbackMap.shotCues(FeedbackMap.soundOf(payload.WeaponId, getWeaponConfig()), variant, charge, seed) do
		local ok = pcall(AudioController.Play, AudioController, shot.Cue, origin, {
			Volume = shot.Volume,
			Pitch = shot.Pitch,
			Delay = if shot.Delay > 0 then shot.Delay else nil,
		})
		if not ok then
			break
		end
	end
end

local function colorForEvent(payload: any): Color3
	local id = if type(payload.OwnerId) == "number" then payload.OwnerId
		elseif type(payload.CombatantId) == "number" then payload.CombatantId
		else nil
	return combatantColor(id) or COLORS.Neutral
end

local function onBombEvent(payload: any)
	if not started or type(payload) ~= "table" or not isFiniteVector(payload.Position) then
		return
	end
	local position = payload.Position :: Vector3
	local mine = payload.OwnerId == localId()
	if payload.Kind == "Thrown" then
		play("BombThrow", if mine then nil else position, 0.7)
	elseif payload.Kind == "Bounced" then
		play("SplatSmall", position, 0.5, 1.3)
	elseif payload.Kind == "Exploded" then
		playRecipe("Explosion", position, { Color = colorForEvent(payload), Critical = true })
	end
end

local function onSpecialEvent(payload: any)
	if not started or type(payload) ~= "table" or type(payload.Phase) ~= "string" then
		return
	end
	local id = if type(payload.CombatantId) == "number" then payload.CombatantId else nil
	local position = if isFiniteVector(payload.Position) then payload.Position :: Vector3 else (if id then anchorOf(id) else nil)
	local mine = id ~= nil and id == localId()
	local color = combatantColor(id) or COLORS.Neutral
	local phase = payload.Phase
	if phase == "Activate" then
		play("SpecialActivate", if mine or position == nil then nil else position, if mine then 1 else 0.7)
	elseif phase == "Slam" then
		if position then
			playRecipe("Explosion", position, { Color = color, Critical = true, Silent = true, Scale = 1.3 })
			play("SpecialSlam", position)
			shake(1, position)
		end
	elseif phase == "Cloud" or phase == "Storm" then
		if position and id then
			play("StormThunder", position)
			if rainLoops[id] == nil then
				local ok, handle = pcall(AudioController.StartLoop, AudioController, "StormRain", position, { Volume = 0.6 })
				if ok then
					rainLoops[id] = handle
					-- never outlive the storm if its End / Cancel phase is lost (combatant left, match reset)
					task.delay(RAIN_MAX_SECONDS, function()
						if rainLoops[id] == handle then
							rainLoops[id] = nil
							handle:Stop(0.6)
						end
					end)
				end
			end
		end
	elseif phase == "End" or phase == "Cancel" then
		local handle = if id then rainLoops[id] else nil
		if handle and id then
			handle:Stop(0.6)
			rainLoops[id] = nil
		end
	end
end

-- Super Jump (Chat 13). MapController already plays "super_jump" at the charge and, for the local
-- jumper, "super_jump_land" + a 0.35 shake at the landing; FX adds the visuals, and the landing
-- sound + positional shake for OTHER jumpers only.
local function onSuperJumpEvent(payload: any)
	if not started or type(payload) ~= "table" or type(payload.Phase) ~= "string" then
		return
	end
	local id = if type(payload.CombatantId) == "number" then payload.CombatantId else nil
	local mine = id ~= nil and id == localId()
	local color = combatantColor(id) or COLORS.Neutral
	local from = if isFiniteVector(payload.From) then payload.From :: Vector3 else nil
	local to = if isFiniteVector(payload.To) then payload.To :: Vector3 else nil
	if payload.Phase == "Launch" and from then
		playRecipe("SuperJumpLaunch", from, { Color = color, Silent = true, Local = mine })
	elseif payload.Phase == "Land" and to then
		playRecipe("SuperJumpLand", to, { Color = color, Local = mine, Silent = mine, NoShake = mine })
	end
end

-- My own shot (WeaponController.LocalShot, predicted): the shot sound (2D) and a muzzle puff.
local function onLocalShot(shot: any)
	if not started or type(shot) ~= "table" then
		return
	end
	local archetype = FeedbackMap.archetypeOf(shot.WeaponId, getWeaponConfig())
	local charge = if type(shot.Charge) == "number" then shot.Charge else nil
	local variant = if type(shot.Variant) == "string" then shot.Variant else nil
	local seed = if type(shot.Seed) == "number" then shot.Seed else nil
	for _, cue in FeedbackMap.shotCues(FeedbackMap.soundOf(shot.WeaponId, getWeaponConfig()), variant, charge, seed, true) do
		pcall(AudioController.Play, AudioController, cue.Cue, nil, {
			Volume = cue.Volume,
			Pitch = cue.Pitch,
			Delay = if cue.Delay > 0 then cue.Delay else nil,
		})
	end
	if archetype ~= "Roller" and archetype ~= "Slosher" and isFiniteVector(shot.Origin) and isFiniteVector(shot.Direction) then
		local direction = shot.Direction :: Vector3
		if direction.Magnitude > 1e-3 then
			-- (muzzle shot) the shot leaves the visible barrel: the renderer's muzzle shot rides it, the puff sits there
			local barrel = hintBarrel(localId(), shot.Origin :: Vector3)
			local at = if barrel ~= nil then barrel.WorldPosition else shot.Origin
			playRecipe("MuzzleSplash", at, { Color = localColor(), Direction = direction.Unit, Local = true })
		end
	end
end

-- Out-of-ink trigger (WeaponController.EmptyClicked, guarded 0.45 s by the weapon): wisp + click.
local function onEmptyClicked()
	if not started then
		return
	end
	local id = localId()
	local visuals = CharacterVisualController :: any
	local position: Vector3? = nil
	if id and type(visuals.GetAttachment) == "function" then
		local ok, attachment = pcall(visuals.GetAttachment, visuals, id, "Muzzle")
		if ok and attachment then
			position = (attachment :: Attachment).WorldPosition
		end
	end
	position = position or (if id then anchorOf(id) else nil)
	local camera = Workspace.CurrentCamera
	local forward = if camera then camera.CFrame.LookVector else Vector3.zAxis
	if position then
		playRecipe("DryFire", position, { Color = COLORS.Immune, Direction = forward, Local = true })
	else
		play("EmptyClick")
	end
end

local function onNotify(payload: any)
	if type(payload) == "table" and payload.Kind == "QuestComplete" then
		-- (weekly quests, 2026-10-10) a quest paid: its eruption (queued: after a respawn, the round-end show, in the lobby)
		if questBurst then
			(questBurst :: QuestBurst.QuestBurst):Notify(payload)
		end
		return
	end
	if type(payload) ~= "table" or payload.Kind ~= "Callout" or type(payload.Data) ~= "table" then
		return
	end
	if payload.Data.Id == "Go" and screen then
		(screen :: ScreenFx.ScreenFx):GoPop()
		recordTrace("GoPop", nil)
		punch(SHAKE.GoPunch)
	end
end

local function onMatchState(payload: any)
	if type(payload) ~= "table" then
		return
	end
	if (payload.Phase == "Intro" or payload.Phase == "Loading") and screen then
		(screen :: ScreenFx.ScreenFx):Reset()
	end
	if (payload.Phase == "Intro" or payload.Phase == "Loading") and speedLines then
		(speedLines :: SpeedLines.SpeedLines):Reset()
	end
	if coins then
		-- (coin drop) the round's end pulls every coin in; a new round starts with none
		local phase = payload.Phase
		if phase == "Ended" then
			(coins :: CoinDrop.CoinDrop):CollectAll()
		elseif phase == "Intro" or phase == "Loading" or phase == "Results" or phase == "Lobby" then
			(coins :: CoinDrop.CoinDrop):Clear()
		end
	end
	if payload.Phase == "Intro" or payload.Phase == "Loading" then
		table.clear(coinStreaks) -- (2026-10-08) streaks are per round, like the server's
	end
end

------------------------------------------------------------------------------------------------
-- Per-frame: loops, tint, wakes, footsteps, glow
------------------------------------------------------------------------------------------------

-- A local loop follows its target volume with INKWAVE's smoothing; it keeps running silently for
-- LOOP_LINGER seconds after the target drops so state flicker (mixed ink) does not restart it.
local function setLoop(cue: string, volume: number, pitch: number, dt: number)
	local entry = loops[cue]
	local now = os.clock()
	if volume > 0 then
		entry.WantedAt = now
	end
	local LOOPS = FXConfig.Loops
	local lambda = if volume > entry.Volume then LOOPS.Attack else LOOPS.Release
	entry.Volume = volume + (entry.Volume - volume) * math.exp(-lambda * dt)
	if volume > 0 and entry.Handle == nil then
		local ok, handle = pcall(AudioController.StartLoop, AudioController, cue, nil, { Volume = 0, Pitch = pitch })
		entry.Handle = if ok then handle else nil
	end
	local handle = entry.Handle
	if handle == nil then
		return
	end
	-- (audit 2026-11-13, Round 5, client_gameplay#58) a loop another voice took starts again once a voice is free
	-- (AudioController's switch VoicePriority; off = it stays silent until the loop is wanted again, as before)
	if volume > 0 and canRestartLoop(cue) and not handle:IsPlaying() then
		local ok, fresh = pcall(AudioController.StartLoop, AudioController, cue, nil, { Volume = 0, Pitch = pitch })
		entry.Handle = if ok then fresh else nil
		if entry.Handle == nil then
			return
		end
		handle = entry.Handle :: any
	end
	if volume <= 0 and entry.Volume < 0.01 and now - entry.WantedAt > LOOP_LINGER then
		handle:Stop(0.05)
		entry.Handle = nil
		entry.Volume = 0
		return
	end
	handle:Set({ Volume = entry.Volume, Pitch = pitch })
end

local function updateLocal(dt: number, now: number)
	local id = localId()
	local record = if id then records[id] else nil
	local alive = record ~= nil and record.Alive
	local state = localState()
	local velocity = localVelocity()
	local targets = FeedbackMap.loopTargets(state, velocity, alive)
	setLoop("SwimLoop", targets.Swim.Volume, targets.Swim.Pitch, dt)
	setLoop("ClimbLoop", targets.Climb.Volume, targets.Climb.Pitch, dt)
	setLoop("EnemyInkSizzle", targets.Sizzle.Volume, targets.Sizzle.Pitch, dt)
	if screen then
		(screen :: ScreenFx.ScreenFx):SetSwim(alive and CharacterState.GetInfo(state).Submerged, localColor())
	end
	if speedLines then
		-- Swim speed lines: horizontal speed in floor ink (INKWAVE), the full speed on walls (wall
		-- swimming is mostly vertical); scaled by the CameraShake setting like INKWAVE's streaks.
		local info = CharacterState.GetInfo(state)
		local speed = if info.Speed == "WallSwim" then velocity.Magnitude else Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local lines = speedLines :: SpeedLines.SpeedLines
		lines:SetScale(settingNumber("CameraShake", 1))
		lines:SetMotion(alive and info.Submerged, speed, localColor())
	end
	-- Wet drips after popping out of ink.
	if alive and now - localEmergedAt < EMERGE_DRIP_TIME and now - lastEmergeDrip >= EMERGE_DRIP_INTERVAL then
		lastEmergeDrip = now
		local feet = localFeet()
		if feet then
			playRecipe("InkDrip", feet + Vector3.new(0, 2.6 + rng:NextNumber() * 1.2, 0), { Color = localColor(), Local = true })
		end
	end
end

local function footstep(state: RecordState, isLocal: boolean, speed: number, feet: Vector3?, dt: number)
	local stepped: boolean
	if os.clock() - state.PuppetStepAt < PUPPET_STEP_FRESH then
		-- (Chat 28) the puppet reports its real foot contacts ("Footstep"): frame-exact with the feet
		stepped = state.PendingStep
		state.PendingStep = false
		if not isLocal and state.StepPosition ~= nil then
			feet = state.StepPosition
		end
	else
		-- no puppet events (culled / far LOD / not bound): the Gait-cadence phase keeps the rhythm
		local phase, advanced = FeedbackMap.advanceSteps(state.StepPhase, speed, dt, Gait.cycleLength(speed, GAIT :: any))
		state.StepPhase = phase
		stepped = advanced
	end
	if not stepped then
		return
	end
	local relation: string? = nil
	if isLocal then
		local movement = MovementController :: any
		if type(movement.GetGroundSample) == "function" then
			local ok, sample = pcall(movement.GetGroundSample, movement)
			relation = if ok and type(sample) == "table" then sample.Relation else nil
		end
	elseif feet then
		local paint = PaintController :: any
		local ok, sample = pcall(paint.GetOwnerAt, paint, feet, Vector3.yAxis, 3)
		if ok and type(sample) == "table" and type(sample.OwnerId) == "number" and sample.OwnerId > 0 then
			relation = if sample.OwnerId == state.Folder:GetAttribute(ATTR.PaintOwnerId) then "Friendly" else "Hostile"
		end
	end
	local cue = FeedbackMap.footstepCue(relation)
	play(cue, if isLocal then nil else feet, FeedbackMap.footstepVolume(isLocal, speed))
end

local function updateRemote(dt: number)
	local me = localId()
	local camera = cameraPosition()
	-- Measure every combatant's puppet speed; collect wake / footstep / glow candidates.
	local swimmers: { { State: RecordState, Distance: number, Position: Vector3 } } = {}
	local walkers: { { State: RecordState, Distance: number, Position: Vector3 } } = {}
	for id, state in records do
		if not state.Alive then
			state.LastAnchor = nil
			continue
		end
		local position = anchorOf(id)
		if position == nil then
			state.LastAnchor = nil
			continue
		end
		if state.LastAnchor and dt > 0 then
			local velocity = (position - state.LastAnchor :: Vector3) / dt
			local k = 1 - math.exp(-ANCHOR_SPEED_SMOOTH * dt)
			state.Velocity = state.Velocity:Lerp(velocity, k)
			state.Speed = Vector3.new(state.Velocity.X, 0, state.Velocity.Z).Magnitude
		end
		state.LastAnchor = position
		local distance = if camera then (position - camera).Magnitude else 0
		local stateId = if id == me then localState() else stateOf(id)
		local info = CharacterState.GetInfo(stateId)
		if id ~= me and info.Submerged and distance <= params.WakeDistance then
			table.insert(swimmers, { State = state, Distance = distance, Position = position })
		end
		if info.Form == "Kid" and info.Grounded then
			if id == me then
				footstep(state, true, Vector3.new(localVelocity().X, 0, localVelocity().Z).Magnitude, nil, dt)
			elseif distance <= params.FootstepDistance then
				table.insert(walkers, { State = state, Distance = distance, Position = position })
			end
		end
		-- Special-ready glow trickle.
		if state.SpecialReady and params.GlowRate > 0 and distance <= params.EffectDistance then
			state.GlowAcc += dt * params.GlowRate
			if state.GlowAcc >= 1 then
				state.GlowAcc -= 1
				playRecipe("SpecialGlow", position, {
					Color = combatantColor(id) or COLORS.Neutral,
					Local = id == me,
				})
			end
		end
	end
	table.sort(swimmers, function(a, b)
		return a.Distance < b.Distance
	end)
	for index, entry in swimmers do
		if index > math.max(0, params.MaxWakes - 1) then
			break
		end
		local state = entry.State
		local k = math.min(1, state.Speed / FXConfig.Loops.SwimFullSpeed)
		if state.Speed >= PlayerConfig.Squid.WakeMinSpeed then
			state.WakeAcc += dt * params.WakeRate * k
			if state.WakeAcc >= 1 then
				state.WakeAcc -= 1
				playWake(entry.Position, state.Velocity, combatantColor(state.Id) or COLORS.Neutral, false)
			end
		end
	end
	table.sort(walkers, function(a, b)
		return a.Distance < b.Distance
	end)
	for index, entry in walkers do
		if index > params.MaxFootstepSources then
			break
		end
		footstep(entry.State, false, entry.State.Speed, entry.Position - Vector3.new(0, 2.8, 0), dt)
	end
end

-- (coin drop) Where the coins fly to: my character's body while I am alive, else nowhere (they wait).
local function coinTarget(): Vector3?
	local id = localId()
	local record = if id then records[id] else nil
	if id == nil or record == nil or not record.Alive then
		return nil
	end
	local anchor = anchorOf(id)
	if anchor then
		return anchor
	end
	local feet = localFeet()
	return if feet then feet + Vector3.new(0, COIN.OriginLift, 0) else nil
end

-- (coin drop) The coins' collision: a segment against the active map's collidable parts.
local function coinGround(from: Vector3, to: Vector3): (Vector3?, Vector3?)
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil then
		return nil, nil
	end
	if map ~= coinMap then
		coinMap = map
		coinParams.FilterDescendantsInstances = { map }
	end
	local delta = to - from
	if delta.Magnitude < 1e-4 then
		return nil, nil
	end
	local result = Workspace:Raycast(from, delta, coinParams)
	if result then
		return result.Position, result.Normal
	end
	return nil, nil
end

-- (2026-10-08) A coin's first landing: gold drops off its ground splat and a soft splat.
local function onCoinLanded(position: Vector3, normal: Vector3)
	if not started then
		return
	end
	playRecipe("CoinSplat", position, { Color = COIN.ParticleColor, Normal = normal, Critical = true, Local = true })
	play("SplatSmall", position, COIN.SplatVolume)
end

local function onCoinCollected(position: Vector3, chain: number)
	if not started then
		return
	end
	playRecipe("CoinPickup", position, { Color = COIN.ParticleColor, Critical = true, Local = true })
	play(COIN.Sound.Cue, nil, COIN.Sound.Volume, CoinDrop.chainPitch(chain))
	recordTrace("CoinPickup", position, tostring(chain))
end

local function onHeartbeat(dt: number)
	if not started then
		return
	end
	frameBudget = 0
	local now = os.clock()
	pruneMarks(recentBursts, IMPACTS.BurstWindow, now)
	pruneMarks(predictedImpacts, IMPACTS.PredictedWindow, now)
	for id, pending in pendingDeaths do
		if now - pending.At > DEATHS.EventWindow + 1 then
			pendingDeaths[id] = nil
		end
	end
	local ok, err = pcall(function()
		-- (audit 2026-11-12, client_gameplay#60) the wake / glow emission accumulators take at most 0.1 s per frame (a
		-- hitch no longer releases a second's worth of particles at once)
		updateLocal(math.min(dt, 0.1), now)
		updateRemote(math.min(dt, 0.1))
		if coins then
			(coins :: CoinDrop.CoinDrop):Step(dt, coinTarget())
		end
		if questBurst then
			(questBurst :: QuestBurst.QuestBurst):Step(dt) -- (weekly quests)
		end
	end)
	if not ok then
		log:Warn("frame update failed: %s", tostring(err))
	end
	if screen then
		(screen :: ScreenFx.ScreenFx):Step(dt)
	end
	if speedLines then
		(speedLines :: SpeedLines.SpeedLines):Step(dt)
	end
end

------------------------------------------------------------------------------------------------
-- Quality
------------------------------------------------------------------------------------------------

local function applyTier()
	local setting = SettingsController :: any
	local ok, value = pcall(setting.GetValue, setting, "GraphicsQuality")
	local saved: number? = nil
	pcall(function()
		saved = Quality.levelFromSaved(UserSettings_:GetService("UserGameSettings").SavedQualityLevel)
	end)
	tier = tierOverride or Quality.resolve(if ok then value else "Auto", saved, nil, Quality.sharedDevice()) -- (cg#8) nil = off
	-- (2026-11-02, FinalSettings) the Particles setting caps the particle fields (High = the tier alone)
	local okParticles, particlesSetting = pcall(setting.GetValue, setting, "Particles")
	params = Quality.capParams(Quality.params(tier), if okParticles then particlesSetting else "High")
	if particles then
		(particles :: Particles.Particles):SetMaxBanks(params.MaxBanks)
	end
	if screen then
		(screen :: ScreenFx.ScreenFx):SetQuality(params.ScreenGrade, params.Blur)
	end
	if speedLines then
		(speedLines :: SpeedLines.SpeedLines):SetTier(tier)
	end
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

local function resolveColor(data: { [string]: any }): Color3
	local color = data.Color
	if typeof(color) == "Color3" then
		return color
	end
	if type(data.OwnerId) == "number" then
		return ownerColor(data.OwnerId)
	end
	if type(data.CombatantId) == "number" then
		return combatantColor(data.CombatantId) or COLORS.Neutral
	end
	return COLORS.Neutral
end

--[[
	Plays a named effect (see the header). Unknown names warn once and return false; malformed data
	raises. Returns whether anything was shown.
]]
function FXController:Play(effect: string, data: { [string]: any }?): boolean
	if type(effect) ~= "string" then
		error(string.format("FXController:Play: effect must be a string (got %s)", typeof(effect)), 2)
	end
	if data ~= nil and type(data) ~= "table" then
		error(string.format("FXController:Play: data must be a table or nil (got %s)", typeof(data)), 2)
	end
	local info: { [string]: any } = data or {}
	if not started then
		return false
	end
	if effect == "Shake" then
		local amount = info.Amount
		if type(amount) ~= "number" then
			error("FXController:Play(\"Shake\"): data.Amount must be a number", 2)
		end
		shake(amount, if isFiniteVector(info.Position) then info.Position else nil)
		return true
	elseif effect == "KillFlash" then
		if screen then
			(screen :: ScreenFx.ScreenFx):KillFlash(if typeof(info.Color) == "Color3" then info.Color else localColor())
		end
		return true
	elseif effect == "HurtPulse" then
		if screen and type(info.Amount) == "number" then
			(screen :: ScreenFx.ScreenFx):HurtPulse(math.clamp(info.Amount / 60, 0, 1))
		end
		return true
	elseif effect == "BlurPulse" then
		if screen and type(info.Strength) == "number" then
			(screen :: ScreenFx.ScreenFx):BlurPulse(info.Strength)
		end
		return true
	elseif effect == "LowInk" then
		play("LowInk")
		return true
	end
	if RECIPES[effect] == nil then
		warn(string.format("[FXController] unknown effect %q (see Shared/Config/FXConfig.Recipes)", effect))
		return false
	end
	local position = info.Position
	if not isFiniteVector(position) then
		error(string.format("FXController:Play(%q): data.Position must be a finite Vector3", effect), 2)
	end
	local normal = if isFiniteVector(info.Normal) and (info.Normal :: Vector3).Magnitude > 1e-3 then (info.Normal :: Vector3).Unit else nil
	local direction = if isFiniteVector(info.Direction) and (info.Direction :: Vector3).Magnitude > 1e-3
		then (info.Direction :: Vector3).Unit
		else nil
	local color = resolveColor(info)
	local radius = if type(info.Radius) == "number" and info.Radius == info.Radius then info.Radius else nil
	if effect == "PaintImpact" or effect == "PaintImpactBig" then
		if info.Predicted == true then
			table.insert(predictedImpacts, { Position = position, At = os.clock() })
		end
		if radius then
			-- a hook call is always an impact: pass a stretch so small radii are not taken for trail drips
			return impact(position, normal, radius, color, info.Local == true, 1, nil)
		end
	end
	return playRecipe(effect, position, {
		Color = color,
		Normal = normal,
		Direction = direction,
		Radius = radius,
		Scale = if type(info.Scale) == "number" then info.Scale else nil,
		Silent = info.Silent == true,
		Local = info.Local == true,
		Volume = if type(info.Volume) == "number" then info.Volume else nil,
	})
end

function FXController:GetTier(): string
	return tier
end

function FXController:GetStats(): Stats
	local recordCount = 0
	for _ in records do
		recordCount += 1
	end
	local loopVolumes: { [string]: number } = {}
	for cue, entry in loops do
		loopVolumes[cue] = if entry.Handle then entry.Volume else 0
	end
	return {
		Tier = tier,
		Played = table.clone(played),
		Skipped = table.clone(skipped),
		Particles = if particles then (particles :: Particles.Particles):GetStats() else {
			Banks = 0,
			Slots = 0,
			Emitters = 0,
			Emitted = 0,
			Calls = 0,
			Evicted = 0,
			Overflow = 0,
		},
		Records = recordCount,
		Wakes = (played.SwimWake or 0) + (played.WallWake or 0),
		Loops = loopVolumes,
	}
end

------------------------------------------------------------------------------------------------
-- Studio DevBridge
------------------------------------------------------------------------------------------------

local function countInstances(): number
	local n = 0
	if fxFolder then
		n += #(fxFolder :: Folder):GetDescendants() + 1
	end
	local player = Players.LocalPlayer
	local gui = if player then player:FindFirstChildOfClass("PlayerGui") else nil
	local screenGui = if gui then gui:FindFirstChild("InkFxScreen") else nil
	if screenGui then
		n += #screenGui:GetDescendants() + 1
	end
	local linesGui = if gui then gui:FindFirstChild("InkFxSpeedLines") else nil
	if linesGui then
		n += #linesGui:GetDescendants() + 1
	end
	return n + 2 -- the two camera post effects
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing then
		existing:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, a: any, b: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "Stats" then
			local result = FXController:GetStats() :: any
			result.Instances = countInstances()
			return result
		elseif command == "Trace" then
			local now = os.clock()
			local window = if type(a) == "number" then a else math.huge
			local list = {}
			for _, entry in trace do
				if now - entry.At <= window then
					table.insert(list, { Effect = entry.Effect, Ago = now - entry.At, Position = entry.Position, Detail = entry.Detail })
				end
			end
			table.sort(list, function(x, y)
				return x.Ago > y.Ago
			end)
			return list
		elseif command == "ClearTrace" then
			table.clear(trace)
			traceHead = 0
			table.clear(played)
			table.clear(skipped)
			return true
		elseif command == "Play" then
			return FXController:Play(a, b)
		elseif command == "Freeze" then
			if particles then
				(particles :: Particles.Particles):SetTimeScale(0)
			end
			return true
		elseif command == "FreezeOn" then
			-- freeze every particle `b` seconds after the next play of effect `a`
			freezeTrigger = if type(a) == "string" then { Effect = a, Delay = if type(b) == "number" then b else 0.1 } else nil
			return true
		elseif command == "Unfreeze" then
			if particles then
				(particles :: Particles.Particles):SetTimeScale(1)
			end
			return true
		elseif command == "SetTier" then
			tierOverride = if a == "Low" or a == "Medium" or a == "High" then a else nil
			applyTier()
			return tier
		elseif command == "Screen" then
			return if screen then (screen :: ScreenFx.ScreenFx):GetState() else nil
		elseif command == "SpeedLines" then
			-- previews: a number holds the lines at that strength (0.55 = full swim speed), false
			-- releases them, no argument only reads the state
			if speedLines == nil then
				return nil
			end
			local lines = speedLines :: SpeedLines.SpeedLines
			if a ~= nil then
				lines:Force(if type(a) == "number" then a else nil)
			end
			return lines:GetState()
		elseif command == "Instances" then
			return countInstances()
		elseif command == "Coins" then
			-- (coin drop) previews: "Spawn" drops a splat's coins at `b` (a Vector3; default 12 studs in
			-- front of the camera) as if I splatted someone there ("SpawnHeadshot": a head-hit splat's,
			-- "SpawnDominating": a Dominating splat's, "SpawnBoth": a Dominating head-hit splat's, "SpawnAssist":
			-- an assist's), "Collect" pulls every coin in, "Clear" removes them, "List" returns each coin; always
			-- returns the state
			local drop = coins
			if drop == nil then
				return nil
			end
			if a == "Spawn" or a == "SpawnHeadshot" or a == "SpawnDominating" or a == "SpawnBoth" or a == "SpawnAssist" then
				local position = b
				if typeof(position) ~= "Vector3" then
					local camera = Workspace.CurrentCamera
					position = if camera then camera.CFrame.Position + camera.CFrame.LookVector * 12 else Vector3.zero
				end
				if a == "SpawnAssist" then
					spawnCoins(position, KillRewards.forAssist(nil).Total, 0)
				else
					local dominating = a == "SpawnDominating" or a == "SpawnBoth"
					local streak = if dominating then ProgressionConfig.KillBonuses.DominatingStreak else 1
					local reward = KillRewards.forSplat(a == "SpawnHeadshot" or a == "SpawnBoth", streak, nil)
					spawnCoins(position, reward.Total, reward.Headshot + reward.Dominating)
				end
			elseif a == "Collect" then
				drop:CollectAll()
			elseif a == "Clear" then
				drop:Clear()
			elseif a == "List" then
				return drop:GetCoins()
			end
			return drop:GetState()
		elseif command == "QuestBurst" then
			-- (weekly quests, 2026-10-10) previews: a table queues an eruption { Amount (250 / 500 / 1000), Owner? (default
			-- true: mine, with pickup ticks; a preview never holds the lobby counter), Text?, Position? (a Vector3: a fixed
			-- spot; "Camera": 12 studs ahead of the camera; nil: the queue rules, from my character or the lobby puppet),
			-- CombatantId? (someone else's character) }; "Clear" stops them; "State" (or anything else) only reads.
			-- Always returns the state
			local burst = questBurst
			if burst == nil then
				return nil
			end
			if a == "Clear" then
				burst:Clear()
			elseif type(a) == "table" then
				local position = a.Position
				local owner = a.Owner ~= false
				if position == "Camera" then
					local camera = Workspace.CurrentCamera
					position = if camera then camera.CFrame.Position + camera.CFrame.LookVector * 12 else Vector3.zero
				end
				burst:Queue({
					Amount = if type(a.Amount) == "number" then a.Amount else 500,
					Kind = if type(a.Kind) == "string" then a.Kind else "Coins",
					Text = if type(a.Text) == "string" then a.Text else "Splat 25 enemies with the Ink Pistol",
					Owner = owner,
					UserId = if owner then nil else -1,
					CombatantId = if type(a.CombatantId) == "number" then a.CombatantId else nil,
					Position = if typeof(position) == "Vector3" then position else nil,
				})
			end
			return burst:GetState()
		end
		error("FXController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function FXController:Init()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	local part = Instance.new("Part")
	part.Name = "Anchor"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.identity
	part.Parent = folder
	folder.Parent = Workspace
	fxFolder = folder

	particles = Particles.new(part, params.MaxBanks)
	maid:Add(function()
		if particles then
			(particles :: Particles.Particles):Destroy()
		end
	end)
	local coinFolder = Instance.new("Folder")
	coinFolder.Name = "Coins"
	coinFolder.Parent = folder
	local drop = CoinDrop.new({ Parent = coinFolder, Ground = coinGround, OnCollect = onCoinCollected, OnLand = onCoinLanded })
	coins = drop
	maid:Add(function()
		drop:Destroy()
		if coins == drop then
			coins = nil
		end
	end)
	-- (weekly quests, 2026-10-10) the quest reward eruption: its own folder, CoinDrop copies and limits (QuestBurst)
	local questFolder = Instance.new("Folder")
	questFolder.Name = "QuestCoins"
	questFolder.Parent = folder
	local controllers = script.Parent
	-- a lifecycle unit's public API, looked up when used (FXController doesn't depend on them; all booted by then)
	local function unit(name: string): any
		local module = controllers:FindFirstChild(name)
		if module == nil or not module:IsA("ModuleScript") then
			return nil
		end
		local ok, result = pcall(require, module)
		return if ok then result else nil
	end
	local function shown(ui: any, name: string?): boolean
		if ui == nil or name == nil then
			return false
		end
		local ok, result = pcall(ui.IsShown, ui, name)
		return ok and result == true
	end
	local SCREENS = Keys.UiScreens
	local burst = QuestBurst.new({
		Parent = questFolder,
		Effects = {
			Now = os.clock,
			LocalUserId = function(): number?
				local player = Players.LocalPlayer
				return if player then player.UserId else nil
			end,
			LocalId = localId,
			Deployed = function(): boolean
				local player = Players.LocalPlayer
				return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) == true
			end,
			ShowRunning = function(): boolean
				local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
				if phase == "Ended" or phase == "Results" then
					return true
				end
				local ui = unit("UiScreens")
				return shown(ui, SCREENS.MVPWinnerScreen) or shown(ui, SCREENS.JudgingMeterScreen)
					or shown(ui, SCREENS.Top5PlayersScreen) or shown(ui, SCREENS.ResultsScreen) or shown(ui, SCREENS.JudgingScreen)
			end,
			Alive = function(id: number): boolean
				local record = records[id]
				return record ~= nil and record.Alive
			end,
			Anchor = function(id: number): Vector3?
				local anchor = anchorOf(id)
				if anchor == nil and id == localId() then
					local feet = localFeet()
					anchor = if feet then feet + Vector3.new(0, COIN.OriginLift, 0) else nil
				end
				return anchor
			end,
			LobbyAnchor = function(): Vector3?
				-- the lobby's display puppet (LobbyView: Workspace.InkLobbyStage) while the main lobby screen shows
				local player = Players.LocalPlayer
				if player == nil or player:GetAttribute(Keys.PlayerAttributes.Deployed) == true then
					return nil
				end
				local lobby = unit("LobbyController")
				if lobby == nil then
					return nil
				end
				local ok, onMain = pcall(function(): boolean
					return lobby:IsInLobby() and lobby:GetScreen() == SCREENS.LobbyScreen
				end)
				if not (ok and onMain) then
					return nil
				end
				local ui = unit("UiScreens")
				if shown(ui, SCREENS.MonetizationPackScreen) or shown(ui, SCREENS.GunPreviewScreen) then
					return nil
				end
				local stage = Workspace:FindFirstChild("InkLobbyStage")
				local top = if stage then stage:FindFirstChild("PedestalTop") else nil
				local camera = cameraPosition()
				if top == nil or not top:IsA("BasePart") or camera == nil or (top.Position - camera).Magnitude > 80 then
					return nil -- no pedestal, or dropped out of sight under a screen with its own preview
				end
				return top.Position + Vector3.new(0, 3.2, 0) -- the puppet's chest
			end,
			Camera = cameraPosition,
			Floor = function(position: Vector3): number?
				local ground = groundBelow(position)
				return if ground then ground.Y else nil
			end,
			Ground = coinGround,
			Pop = function(position: Vector3, owner: boolean)
				if not started then
					return
				end
				playRecipe("CoinBurst", position, { Color = COIN.ParticleColor, Critical = true, Local = owner, Scale = 1.6 })
				-- a ring of gold splash at the feet (the floor under the chest, else the lobby pedestal's height)
				local ground = groundBelow(position)
				local ring = if ground and position.Y - ground.Y < 6 then ground + Vector3.new(0, 0.1, 0) else position - Vector3.new(0, 3.1, 0)
				pcall(function()
					ProjectileRenderer:PlayInkRing(ring, 4.5, COIN.ParticleColor)
				end)
				play(COIN.Sound.Cue, if owner then nil else position, COIN.Sound.Volume, 1.3)
			end,
			Pickup = function(position: Vector3, chain: number)
				onCoinCollected(position, chain)
			end,
			Land = onCoinLanded,
			Trace = recordTrace,
		},
	})
	questBurst = burst
	maid:Add(function()
		burst:Destroy()
		if questBurst == burst then
			questBurst = nil
		end
	end)
	maid:Add(folder)
end

local function connect(signal: any, handler: (...any) -> ())
	if type(signal) == "table" and type(signal.Connect) == "function" then
		maid:Add(signal:Connect(handler))
	end
end

function FXController:Start()
	local player = Players.LocalPlayer
	local playerGui = if player then player:FindFirstChildOfClass("PlayerGui") else nil
	if playerGui then
		local created = ScreenFx.new(playerGui)
		screen = created
		maid:Add(function()
			created:Destroy()
		end)
		local lines = SpeedLines.new(playerGui)
		speedLines = lines
		maid:Add(function()
			lines:Destroy()
		end)
	end
	applyTier()
	connect((SettingsController :: any).Changed, function(key: string)
		if key == "GraphicsQuality" or key == "Particles" then -- (2026-11-02) + the Particles setting
			applyTier()
		end
	end)
	pcall(function()
		maid:Add(UserSettings_:GetService("UserGameSettings"):GetPropertyChangedSignal("SavedQualityLevel"):Connect(applyTier))
	end)

	local paint = PaintController :: any
	connect(paint.RecordApplied, onRecordApplied)
	local visuals = CharacterVisualController :: any
	connect(visuals.Burst, onBurst)
	connect(visuals.FormChanged, onVisualFormChanged)
	connect(visuals.AnimationEvent, onAnimationEvent)
	local movement = MovementController :: any
	connect(movement.FormChanged, onLocalFormChanged)
	connect(movement.Dived, onLocalDived)
	connect(movement.Emerged, onLocalEmerged)
	connect(movement.LedgePopped, onLocalLedgePopped)
	connect(movement.Jumped, onLocalJumped)
	connect(movement.Landed, onLocalLanded)
	connect(movement.SwimWake, onLocalSwimWake)
	-- (GameplayNew slide 2026-10-14; reference/gameplay_new_live/slide) my slide: its start bursts the speed lines and kicks
	-- up my ink at the feet (SlideConfig.Fx); my puppet holds the low "Slide" pose while it runs. Inline, with SlideConfig
	-- required here: this module's top level is at Luau's 200-local limit.
	connect(movement.SlideChanged, function(sliding: boolean)
		if not started then
			return
		end
		local id = localId()
		if id ~= nil then
			CharacterVisualController:PlayAction(id, "Slide" :: any, { Active = sliding == true })
		end
		if sliding ~= true then
			return
		end
		local fx = (require(ReplicatedStorage.Shared.Config.SlideConfig) :: any).Fx
		if speedLines and fx.SpeedLineBurst > 0 then
			(speedLines :: SpeedLines.SpeedLines):Burst(fx.SpeedLineBurst)
		end
		local feet = if fx.InkKick then localFeet() else nil
		if feet then
			playRecipe("JumpSplash", feet, { Color = localColor(), Local = true, Scale = fx.InkKickScale })
		end
		recordTrace("Slide", feet)
	end)
	local weapon = WeaponController :: any
	connect(weapon.LocalShot, onLocalShot)
	connect(weapon.EmptyClicked, onEmptyClicked)
	connect((ProjectileRenderer :: any).Exploded, function(position: Vector3, _radius: number)
		if started and isFiniteVector(position) then
			shake(ROCKET_SHAKE, position)
		end
	end)
	-- (charge beam, 2026-11-05, user: the sniper's charge beam "comes from the barrel of the gun") a charger's laser
	-- sight leaves its shooter's visible barrel: the puppet's "Muzzle" (the held gun; the first-person view gun too).
	-- Inline: this module's top level is at Luau's 200-local limit.
	local laserRenderer = ProjectileRenderer :: any
	if type(laserRenderer.SetLaserBarrels) == "function" and type(laserRenderer.LaserShooter) == "function" then
		laserRenderer:SetLaserBarrels(function(key: string): Attachment?
			local id = laserRenderer.LaserShooter(key, localId())
			if id == nil or type(visuals.GetAttachment) ~= "function" then
				return nil
			end
			local ok, attachment = pcall(visuals.GetAttachment, visuals, id, "Muzzle")
			if ok and typeof(attachment) == "Instance" and attachment:IsA("Attachment") then
				return attachment
			end
			return nil
		end)
		maid:Add(function()
			pcall(laserRenderer.SetLaserBarrels, laserRenderer, nil)
		end)
	end

	local function on(name: string, handler: (any) -> ())
		local ok, connection = pcall(Net.Client.On, name, handler)
		if ok then
			maid:Add(connection)
		else
			log:Warn("cannot listen to %s: %s", name, tostring(connection))
		end
	end
	on("CombatFeedback", onCombatFeedback)
	on("DamageTaken", onDamageTaken)
	on("CombatantEliminated", onEliminated)
	on("ShotFired", onShotFired)
	-- Chat 25: batched shots (ShotsFired) decode into regular ShotFired payloads.
	on("ShotsFired", function(payload: any)
		if type(payload) == "table" then
			for _, shot in ShotCodec.Decode(payload.Data) do
				onShotFired(shot)
			end
		end
	end)
	on("BombEvent", onBombEvent)
	on("SpecialEvent", onSpecialEvent)
	on("SuperJumpEvent", onSuperJumpEvent)
	on("Notify", onNotify)
	on("MatchStateChanged", onMatchState)
	-- (audit 2026-11-12, client_gameplay#20) once the match is over (Results and after) the storm rain and the remote
	-- charger loops stop, even when their End / ChargeEnd was lost. Inline: this module's top level is at Luau's
	-- 200-local limit.
	maid:Add(ReplicatedStorage:GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase):Connect(function()
		local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
		if phase == "Results" or phase == "Resetting" or phase == "Lobby" or phase == "Waiting" or phase == "Loading" then
			for id, handle in rainLoops do
				rainLoops[id] = nil
				pcall(function()
					handle:Stop(0.6)
				end)
			end
			for shooterId in remoteChargeLoops do
				stopRemoteCharge(shooterId)
			end
		end
	end))

	local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if combatants then
		hookCombatants(combatants)
	else
		local connection: RBXScriptConnection
		connection = ReplicatedStorage.ChildAdded:Connect(function(child)
			if child.Name == Keys.Instances.CombatantsFolder then
				connection:Disconnect()
				hookCombatants(child)
			end
		end)
		maid:Add(connection)
	end
	maid:Add(function()
		for _, state in records do
			state.Maid:Destroy()
		end
		table.clear(records)
		for _, entry in loops do
			if entry.Handle then
				entry.Handle:Stop(0.05)
				entry.Handle = nil
			end
		end
		for id, handle in rainLoops do
			handle:Stop(0.1)
			rainLoops[id] = nil
		end
	end)

	maid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap("FXController", onHeartbeat)))
	-- (2026-10-08) a particle bank slot is free again once the frame it emitted in has drawn
	-- (Particles; reference/particle_slots). PreRender runs after every BindToRenderStep callback
	-- (CharacterVisualController / WeaponController emit at Camera + 1..2) and every RenderStepped
	-- connection, right before the draw, so every emission between two draws is one frame.
	maid:Add(RunService.PreRender:Connect(function()
		if particles then
			(particles :: Particles.Particles):Step()
		end
	end))
	installDevBridge()
	started = true
end

-- (weekly quests, 2026-10-10) Queues a quest reward eruption (QuestBurst): { Amount, Kind?, Text?, UserId?,
-- CombatantId?, Owner? (default: UserId is mine), Position? (a fixed spot) }. The server's Notify QuestComplete plays
-- through here too (with the lobby counter's hold). Returns whether it was queued.
function FXController:QuestBurst(data: { [string]: any }): boolean
	local burst = questBurst
	if burst == nil or type(data) ~= "table" then
		return false
	end
	return burst:Queue(data :: any)
end

function FXController:Stop()
	started = false
	maid:Cleanup()
end

return FXController
