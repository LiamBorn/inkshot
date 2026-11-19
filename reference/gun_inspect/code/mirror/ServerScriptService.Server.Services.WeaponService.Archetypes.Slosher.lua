--!strict
--[[
	Slosher behaviour (server) — Tidebucket Slosher. INKWAVE_Weapons.md §B.6 (weapons.js:804-872,
	1131-1216).

	Validate: the request must carry Charge (the normalised aim distance, see Common/SlosherRules) and
	no Variant. Resolve rebuilds the lob from Direction + Charge (the same globs the thrower predicted
	and remote players draw) and launches the 8 globs staggered by GlobLaunchDelay (spawned at once when
	that time has already passed — lag compensation — else by Step): gravity 88, no drag, 2.4 s.
	One hit per victim per throw, shared by every glob and the splash: head 70 / tail 34 on a direct
	hit (a glob touching an already-hit victim just dies); the head glob's landing — on a body or on
	geometry — splashes 26 to the others whose feet + 2.4 lie within 5.6 studs with line of sight from
	1 stud above the landing. Glob splats: r 4.2 (head) / 4.2 x (0.78 - 0.22 k) x 1.12 x U(0.85, 1.15),
	stretched 1.25 along the travel; the first 3 globs drip r 2 every 5.6 studs (first at 8.8).
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local SlosherRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SlosherRules)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)
local ServerKit = require(script.Parent.Common.ServerKit)

type ServerContext = WeaponTypes.ServerContext
type Runtime = WeaponTypes.Runtime
type WeaponDefinition = WeaponTypes.WeaponDefinition

type SlosherState = {
	Queue: { ServerKit.Scheduled },
}

local HEAD_TAGS = table.freeze({ "Direct", "Head" })
local TAIL_TAGS = table.freeze({ "Direct", "Tail" })
local SPLASH_TAGS = table.freeze({ "Splash" })

local function stateOf(runtime: Runtime): SlosherState
	return runtime.ArchetypeState :: any
end

local Slosher: WeaponTypes.Behaviour = {
	Archetype = "Slosher",

	NewState = function(_definition: WeaponDefinition): { [string]: any }
		return { Queue = {} }
	end,

	Validate = function(_context: ServerContext, _runtime: Runtime, request, _time: number): (boolean, string?, string?)
		if type(request.Charge) ~= "number" then
			return false, "Charge", "Weapon.Malformed"
		end
		if request.Variant ~= nil then
			return false, "Variant", "Weapon.Malformed"
		end
		return true, nil, nil
	end,

	Resolve = function(context: ServerContext, shot: WeaponTypes.ValidatedShot): WeaponTypes.ResolvedShot?
		local definition = shot.Definition
		local params = SlosherRules.Params(definition)
		local charge = math.clamp(shot.Request.Charge or 0, 0, 1)
		local globParams = SlosherRules.GlobParams(definition)
		local ownerId = shot.CombatantId
		local hits: { [number]: boolean } = {} -- one hit per victim per throw (direct or splash)
		local queue = stateOf(shot.Runtime).Queue

		local function splash(projectile: any, at: Vector3)
			ServerKit.Splash(context, {
				OwnerId = ownerId,
				WeaponId = definition.Id,
				Center = at,
				Radius = params.SplashRadius,
				Near = params.SplashDamage,
				Far = params.SplashDamage,
				CentreOffset = params.SplashCentreOffset,
				Time = projectile.Sim.SimTime - projectile.Sim.ViewDelay,
				LosFrom = at + Vector3.new(0, params.SplashLosLift, 0),
				Exclude = hits,
				Tags = SPLASH_TAGS,
			})
		end

		for _, glob in SlosherRules.Globs(definition, shot.Origin, shot.Direction, charge) do
			local spec: { [string]: any } = {
				OwnerId = ownerId,
				Origin = shot.Origin,
				Velocity = glob.Velocity,
				Params = globParams,
				Radius = glob.HitRadius,
				ViewDelay = shot.ViewDelay,
				Seed = ShotMath.MixSeed(shot.Seed, glob.Index + 1),
				PaintOwnerId = shot.PaintOwnerId,
				SourceKind = "Weapon",
				WeaponId = definition.Id,
				ImpactPaint = { Radius = glob.PaintRadius, JitterMin = 0.85, JitterMax = 1.15, Stretch = params.PaintStretch, Kind = "Weapon" },
				TrailPaint = if glob.Trail
					then {
						Radius = params.TrailRadius,
						Every = params.TrailEvery,
						First = params.TrailFirst,
						JitterMin = 0.8,
						JitterMax = 1.2,
						Kind = "Trail",
					}
					else nil,
				OnHitCombatant = function(projectile: any, victimId: number, position: Vector3): boolean?
					if not hits[victimId] then
						hits[victimId] = true
						context.ApplyDamage({
							VictimId = victimId,
							AttackerId = ownerId,
							Amount = glob.Damage,
							SourceKind = "Weapon",
							WeaponId = definition.Id,
							SourcePosition = shot.Origin,
							Tags = if glob.Head then HEAD_TAGS else TAIL_TAGS,
						})
					end
					if glob.Head then
						splash(projectile, position)
					end
					return nil
				end,
				OnHitWorld = function(projectile: any, impact: any): boolean?
					if glob.Head then
						splash(projectile, impact.Position)
					end
					return nil
				end,
			}
			ServerKit.Schedule(context, queue, shot.SpawnTime + glob.Delay, spec :: any)
		end
		return { Direction = shot.Direction, Seed = shot.Seed, Charge = charge }
	end,

	Step = function(context: ServerContext, runtime: Runtime, _dt: number)
		local state = stateOf(runtime)
		if #state.Queue == 0 then
			return
		end
		if not ServerKit.IsAlive(context, runtime.CombatantId) then
			table.clear(state.Queue) -- a splatted thrower's late globs never leave
			return
		end
		ServerKit.Flush(context, state.Queue)
	end,
}

return table.freeze(Slosher)
