--!strict
--[[
	TeamOutline/Tracker — applies the outline rules to the puppets (client only, Chat 36):
	  * Visibility, at CharacterVisualConfig.TeamOutline.Visibility.Rate Hz, for teammates only: rays
	    from the camera to a few body points (kid: lower legs, chest, head; squid: body and top, along
	    the squid's up axis, so wall swimmers too; submerged: just above the swim mound). Only the map
	    hides anyone (Workspace.ActiveMap + Terrain): puppets, characters, projectiles and FX never do,
	    grates are see-through (the camera's GratePass group), and so are parts with Transparency >=
	    SeeThrough (glass, invisible volumes; at most MaxPierces of them per ray). The counts feed
	    TeamOutline/Visibility (hysteresis) -> Puppet.AllyHidden.
	  * The highlight budget (TeamOutline/Budget, nearest first) -> Puppet.HighlightAllowed.
	Enemies need no rays: their outline is Occluded, so the renderer only draws it where they are in
	view. Cost: at most 3 rays per teammate per sample (a clearly visible one stops after ClearPoints);
	GetStats().LastMs is the time of the last sample. The ray test is injectable (specs).

	Usage (CharacterVisualController, every render step):
		if tracker:Advance(dt) then
			tracker:Begin(cameraPosition)
			tracker:Sample(puppet)  -- every bound and display puppet
			tracker:Finish()
		end
	and tracker:Forget(puppet) when a puppet goes back to the pool.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local Budget = require(script.Parent.Budget)
local Visibility = require(script.Parent.Visibility)
local PuppetModule = require(script.Parent.Parent.Puppet)

type Puppet = PuppetModule.Puppet

-- True when something hides `target` from `origin`.
export type Cast = (origin: Vector3, target: Vector3) -> boolean

export type Options = {
	Cast: Cast?, -- default: Tracker.mapCaster()
	Rate: number?, -- samples per second (default Visibility.Rate)
	Limit: number?, -- highlights for puppets (default TeamOutline.MaxHighlights)
	Rules: Visibility.Rules?, -- hysteresis (default from the config)
}

export type Description = {
	Relation: string,
	AllyHidden: boolean,
	HighlightAllowed: boolean,
	AccentWanted: boolean,
	Visible: number, -- body points in view at the last sample (teammates)
	Points: number,
	Distance: number,
}

export type Stats = {
	Samples: number,
	Rays: number, -- since creation
	LastRays: number, -- in the last sample
	LastMs: number, -- CPU time of the last sample (rays + budget)
	Puppets: number,
	Allowed: number,
	Wanting: number,
}

export type Tracker = {
	Advance: (self: Tracker, dt: number) -> boolean,
	Begin: (self: Tracker, cameraPosition: Vector3) -> (),
	Sample: (self: Tracker, puppet: Puppet) -> (),
	Finish: (self: Tracker) -> (),
	Forget: (self: Tracker, puppet: Puppet) -> (),
	Describe: (self: Tracker, puppet: Puppet) -> Description,
	GetStats: (self: Tracker) -> Stats,
}

local OUTLINE = CharacterVisualConfig.TeamOutline
local VIS = OUTLINE.Visibility

local Tracker = {}

--[[
	The default ray test: only the map hides (ActiveMap + Terrain), grates and see-through parts do not.
	Returns the test and a refresh to call once per sample (picks up a newly loaded map and the
	GratePass collision group once the server registered it).
]]
function Tracker.mapCaster(): (Cast, () -> ())
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.IgnoreWater = true
	params.RespectCanCollide = false -- an opaque decoration hides a teammate as well as a wall
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local map: Instance? = nil
	local gratePass = false

	local function refresh()
		local current = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		if current ~= map then
			map = current
			params.FilterDescendantsInstances = if current ~= nil then { current, Workspace.Terrain } else { Workspace.Terrain }
		end
		if not gratePass and CharacterRig.IsGroupRegistered(Keys.CollisionGroups.GratePass) then
			params.CollisionGroup = Keys.CollisionGroups.GratePass
			gratePass = true
		end
	end

	local function cast(origin: Vector3, target: Vector3): boolean
		local offset = target - origin
		local remaining = offset.Magnitude
		if remaining < 0.05 then
			return false
		end
		local unit = offset / remaining
		local from = origin
		for _ = 0, VIS.MaxPierces do
			local result = Workspace:Raycast(from, unit * remaining, params)
			if result == nil then
				return false
			end
			local hit = result.Instance
			if not hit:IsA("BasePart") or hit.Transparency < VIS.SeeThrough then
				return true
			end
			local advance = result.Distance + 0.05 -- see-through: continue just past it
			from += unit * advance
			remaining -= advance
			if remaining <= 0 then
				return false
			end
		end
		return true -- a stack of see-through layers counts as a wall
	end

	return cast, refresh
end

-- Body points of a puppet the camera should see (written into `out`); 0 when nothing is shown.
function Tracker.pointsOf(puppet: Puppet, out: { Vector3 }): number
	local anim = puppet.Animator
	if anim.MoundVisible then
		local mound = anim.MoundCFrame
		out[1] = mound.Position + mound.UpVector * VIS.MoundLift
		return 1
	elseif anim.Shown == "Squid" and anim.SquidVisible then
		local base = anim.SquidBase
		for index, height in VIS.SquidPoints do
			out[index] = base.Position + base.UpVector * height
		end
		return #VIS.SquidPoints
	elseif anim.KidVisible then
		local feet = anim.Feet
		for index, height in VIS.KidPoints do
			out[index] = feet + Vector3.new(0, height, 0)
		end
		return #VIS.KidPoints
	end
	return 0
end

function Tracker.new(options: Options?): Tracker
	local opts: Options = options or {}
	local refresh: () -> () = function() end
	local cast: Cast
	if opts.Cast ~= nil then
		cast = opts.Cast
	else
		cast, refresh = Tracker.mapCaster()
	end
	local interval = 1 / math.max(opts.Rate or VIS.Rate, 1)
	local limit = opts.Limit or OUTLINE.MaxHighlights
	local rules: Visibility.Rules = opts.Rules or { HideSamples = VIS.HideSamples, ShowSamples = VIS.ShowSamples, ClearPoints = VIS.ClearPoints }

	local tracks: { [Puppet]: Visibility.Track } = setmetatable({}, { __mode = "k" }) :: any
	local distances: { [Puppet]: number } = setmetatable({}, { __mode = "k" }) :: any
	local candidates: { Budget.Candidate } = {}
	local allowed: { [any]: boolean } = {}
	local points: { Vector3 } = {}
	local count = 0
	local camera = Vector3.zero
	local accumulated = interval -- the first frame samples at once
	local started = 0
	local stats: Stats = { Samples = 0, Rays = 0, LastRays = 0, LastMs = 0, Puppets = 0, Allowed = 0, Wanting = 0 }
	local rays = 0

	local self = {} :: Tracker

	function self.Advance(_self: Tracker, dt: number): boolean
		accumulated += dt
		if accumulated < interval then
			return false
		end
		accumulated = math.min(accumulated - interval, interval)
		return true
	end

	function self.Begin(_self: Tracker, cameraPosition: Vector3)
		started = os.clock()
		camera = cameraPosition
		count = 0
		rays = 0
		refresh()
	end

	function self.Sample(_self: Tracker, puppet: Puppet)
		local anim = puppet.Animator
		local distance = (anim.Feet - camera).Magnitude
		distances[puppet] = distance
		local track = tracks[puppet]
		if puppet.Relation == "Ally" and not puppet.Culled then
			if track == nil then
				track = Visibility.newTrack()
				tracks[puppet] = track
			end
			local total = Tracker.pointsOf(puppet, points)
			if total == 0 then
				Visibility.reset(track :: Visibility.Track) -- dead / hidden: seen afresh once back
			else
				local visible = 0
				local clear = math.min(rules.ClearPoints, total)
				for index = 1, total do
					rays += 1
					if not cast(camera, points[index]) then
						visible += 1
						if visible >= clear then
							break -- clearly visible: the other points do not matter
						end
					end
				end
				Visibility.sample(track :: Visibility.Track, visible, total, rules)
			end
			puppet.AllyHidden = (track :: Visibility.Track).Hidden
		else
			if track ~= nil then
				Visibility.reset(track)
			end
			puppet.AllyHidden = false
		end
		count += 1
		local candidate = candidates[count]
		if candidate == nil then
			candidate = { Key = puppet, Distance = distance, Wants = puppet.AccentWanted }
			candidates[count] = candidate
		else
			candidate.Key = puppet
			candidate.Distance = distance
			candidate.Wants = puppet.AccentWanted
		end
	end

	function self.Finish(_self: Tracker)
		for index = #candidates, count + 1, -1 do
			candidates[index] = nil
		end
		local granted = Budget.select(candidates, limit, allowed)
		local wanting = 0
		for _, candidate in candidates do
			local puppet = candidate.Key :: Puppet
			puppet.HighlightAllowed = allowed[candidate.Key] == true
			if candidate.Wants then
				wanting += 1
			end
		end
		table.clear(allowed)
		stats.Samples += 1
		stats.Rays += rays
		stats.LastRays = rays
		stats.LastMs = (os.clock() - started) * 1000
		stats.Puppets = count
		stats.Allowed = granted
		stats.Wanting = wanting
	end

	function self.Forget(_self: Tracker, puppet: Puppet)
		tracks[puppet] = nil
		distances[puppet] = nil
	end

	function self.Describe(_self: Tracker, puppet: Puppet): Description
		local track = tracks[puppet]
		return {
			Relation = puppet.Relation,
			AllyHidden = puppet.AllyHidden,
			HighlightAllowed = puppet.HighlightAllowed,
			AccentWanted = puppet.AccentWanted,
			Visible = if track then track.Visible else 0,
			Points = if track then track.Points else 0,
			Distance = distances[puppet] or 0,
		}
	end

	function self.GetStats(_self: Tracker): Stats
		return table.clone(stats)
	end

	return self
end

return table.freeze(Tracker)
