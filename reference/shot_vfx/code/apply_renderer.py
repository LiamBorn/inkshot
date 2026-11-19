# Re-apply the shot VFX edits to ProjectileRenderer: python3 -I apply_renderer.py <in.lua> <out.lua>
# Every anchor must match exactly once (it stops otherwise, so a changed source is never half-patched).
import sys

s = open(sys.argv[1]).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        raise SystemExit("anchor count %d != %d for:\n%s" % (n, count, old[:300]))
    s = s.replace(old, new)


def cut(start, end):
    return s[s.index(start):s.index(end)]


# --- header
rep("""	Ink RPG (2026-10-03, additive): Spawn kind "Rocket" draws the round as a pooled rocket (ivory body,
	ink-coloured nose, fins, flame + smoke trail, glow); :PlayExplosion(position, color, radius) plays a
	fireball (ink core, fire, smoke, sparks, ink globs, shockwave ring, light flash) and fires
	Exploded(position, radius) (FXController shakes the camera).
]]""", """	Ink RPG (2026-10-03, additive): Spawn kind "Rocket" draws the round as a pooled rocket (ivory body,
	ink-coloured nose, fins, flame + smoke trail, glow); :PlayExplosion(position, color, radius) plays a
	fireball (ink core, fire, smoke, sparks, ink globs, shockwave ring, light flash) and fires
	Exploded(position, radius) (FXController shakes the camera).
	Shot VFX (2026-10-08, the user's commSplats2 pack + reference video; ShotVfx, Shared/Config/ShotVfxConfig,
	reference/shot_vfx/CHANGES.md): an ink round is the pack's trail behind a smaller copy of the old ink blob,
	shedding ink-mesh drips; the trail fades out where the round ended. :PlayImpact plays the pack's ground
	splat (or, for a round that hit a body, its burst) + ink-mesh globs instead of the flat droplet;
	:PlayBeam draws the charger shot as a fading ribbon in the trail's style. Same API, same pooling.
]]""")

# --- requires
rep("""local Types = require(ReplicatedStorage.Shared.Types.Core)
""", """local Types = require(ReplicatedStorage.Shared.Types.Core)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local ShotVfx = require(script.ShotVfx)
""")

# --- Visual fields
rep("""	Part: BasePart,
	Rocket: Rocket?, -- "Rocket" kind: the pooled rocket drawn instead of Part
	Alive: boolean,
}""", """	Part: BasePart,
	Rocket: Rocket?, -- "Rocket" kind: the pooled rocket drawn instead of Part
	Alive: boolean,
	-- (shot VFX) the round's width (drips), whether it was drawn yet (its trail runs from then), the studs
	-- of flight toward its next drip, and where it ended (the trail's last point)
	Width: number,
	Drawn: boolean,
	DripCounter: number,
	Finish: Vector3?,
}""")

# --- the Beam type goes (the charger ribbon is ShotVfx's now)
rep("""-- Chat 12: a charger streak (a stretched cylinder fading out).
type Beam = {
	Part: BasePart,
	Age: number,
	Duration: number,
	Width: number,
	From: Vector3,
	To: Vector3,
}

""", "")

# --- constants
rep("""local MAX_ROUNDS = 160
local MAX_BURSTS = 48
local BURST_DURATION = 0.22
local ROUND_STRETCH = 2.4 -- visual length / width of a round
local MIN_ROUND_WIDTH = 0.6""", """local MAX_ROUNDS = 160
local MAX_BURSTS = 48
local ROUND_STRETCH = 2.4 -- visual length / width of a round
local MIN_ROUND_WIDTH = 0.6
local HEAD_SCALE = ShotVfxConfig.Head.Scale -- (shot VFX) the ink blob rides at the head of its trail, smaller
local DRIP = ShotVfxConfig.Drip""")

rep("""local counters = { Spawned = 0, Impacts = 0, Bursts = 0, Beams = 0 }
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
-- Chat 12 visuals.
local beams: { Beam } = {}
local beamPool: { BasePart } = {}
local lasers: { [string]: Laser } = {}
local MAX_BEAMS = 12
local MAX_LASERS = 24
local BEAM_DURATION = 0.2
local EXPLOSION_DURATION = 0.32""", """local counters = { Spawned = 0, Impacts = 0, Bursts = 0, Beams = 0 }
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
-- Chat 12 visuals.
local lasers: { [string]: Laser } = {}
local MAX_LASERS = 24
local EXPLOSION_DURATION = 0.32
-- (shot VFX) trails, drips, impact particles and charger ribbons
local vfx: ShotVfx.ShotVfx? = nil
local vfxTierAge = math.huge
-- the combatant hit by the round whose impact is playing (PlayImpact plays the body burst for it)
local impactBody: number? = nil""")

# --- the graphics tier (FXController's rules, read on demand)
rep("""local function getQuery(): WorldQuery.Query
	local current = query
	if current == nil then
		local created = WorldQuery.new({ getFolder() :: Instance })
		query = created
		return created
	end
	return current
end
""", """local function getQuery(): WorldQuery.Query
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
local function graphicsTier(): string
	local ok, tier = pcall(function(): string
		local controllers = script.Parent.Parent:FindFirstChild("Controllers")
		local fx = controllers and controllers:FindFirstChild("FXController")
		local qualityModule = fx and fx:FindFirstChild("Quality")
		local settingsModule = controllers and controllers:FindFirstChild("SettingsController")
		if qualityModule == nil then
			return "Medium"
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
		return Quality.resolve(setting, saved)
	end)
	return if ok and type(tier) == "string" then tier else "Medium"
end
""")

# --- round parts get the trail; ShotVfx returns retired parts to the pool
rep("""local function newRoundPart(): BasePart
	local part = Instance.new("Part")
	part.Name = "Round"
	configurePart(part)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = getFolder()
	return part
end""", """local getVfx: () -> ShotVfx.ShotVfx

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
end""")

rep("""local function releaseRoundPart(part: BasePart)
	part.CFrame = HIDDEN_CFRAME
	if #roundPool < MAX_ROUNDS then
		table.insert(roundPool, part)
	else
		part:Destroy()
	end
end""", """local function releaseRoundPart(part: BasePart)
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
end""")

# --- bursts are spheres only now (PlayBurst / PlayExplosion)
rep("""	return { Part = part, Mesh = mesh, Age = 0, Duration = BURST_DURATION, Size = 1, CFrame = HIDDEN_CFRAME, Sphere = false }""",
    """	return { Part = part, Mesh = mesh, Age = 0, Duration = EXPLOSION_DURATION, Size = 1, CFrame = HIDDEN_CFRAME, Sphere = true }""")

# --- PlayImpact
rep(cut("function ProjectileRenderer:PlayImpact(", "-- Chat 12: a spherical ink explosion"), """function ProjectileRenderer:PlayImpact(position: Vector3, normal: Vector3, color: Color3, size: number)
	if typeof(position) ~= "Vector3" or typeof(normal) ~= "Vector3" or typeof(color) ~= "Color3" or type(size) ~= "number" then
		error("ProjectileRenderer:PlayImpact: expected (Vector3, Vector3, Color3, number)", 2)
	end
	-- (shot VFX) the pack's ground splat on the surface (+ ink globs), or its burst where a round hit a body
	counters.Impacts += 1
	getVfx():Impact(position, normal, color, math.max(size, 0.5), impactBody ~= nil)
end

""")

# --- stepBursts: the droplet branch is gone
rep("""		elseif burst.Sphere then
			burst.Mesh.Scale = Vector3.one * burst.Size * (0.3 + 0.7 * math.sqrt(t))
			burst.Part.Transparency = 0.1 + 0.9 * t * t
			table.insert(moveParts, burst.Part)
			table.insert(moveCFrames, burst.CFrame)
			index += 1
		else
			local grow = 0.35 + 0.65 * math.sqrt(t)
			burst.Mesh.Scale = Vector3.new(grow, 0.18 * (1 - t) + 0.04, grow) * burst.Size
			burst.Part.Transparency = t * t
			table.insert(moveParts, burst.Part)
			table.insert(moveCFrames, burst.CFrame)
			index += 1
		end""", """		else
			burst.Mesh.Scale = Vector3.one * burst.Size * (0.3 + 0.7 * math.sqrt(t))
			burst.Part.Transparency = 0.1 + 0.9 * t * t
			table.insert(moveParts, burst.Part)
			table.insert(moveCFrames, burst.CFrame)
			index += 1
		end""")

# --- PlayBeam (+ stepBeams goes)
rep(cut("function ProjectileRenderer:PlayBeam(", "function ProjectileRenderer:SetLaser("), """function ProjectileRenderer:PlayBeam(from: Vector3, to: Vector3, color: Color3, width: number)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or typeof(color) ~= "Color3" or type(width) ~= "number" then
		error("ProjectileRenderer:PlayBeam: expected (Vector3, Vector3, Color3, number)", 2)
	end
	-- The streak stops at the first wall on its way (shot rules).
	local hit = if (to - from).Magnitude > 1e-3 then getQuery():Cast(from, to - from) else nil
	if hit ~= nil then
		to = hit.Position
		ProjectileRenderer:PlayImpact(hit.Position, hit.Normal, color, math.max(width * 8, 1.5))
	end
	-- (shot VFX) a ribbon in the trail's style: head at the target, thinning and fading, dripping ink
	counters.Beams += 1
	getVfx():Beam(from, to, color, math.max(width, 0.05))
end

""")

# --- impact(): where the round ended, and whether it hit a body
rep("""local function impact(visual: Visual, position: Vector3, normal: Vector3, combatantId: number?, direction: Vector3?)
	local info: ImpactInfo = {
		Position = position,
		Normal = normal,
		HitCombatantId = combatantId,
		Predicted = visual.Predicted,
	}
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
end""", """local function impact(visual: Visual, position: Vector3, normal: Vector3, combatantId: number?, direction: Vector3?)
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
end""")

# --- drips while flying
rep("""				local ok, problem = pcall(onTrail :: any, current - direction * visual.TrailCounter, direction)
				if not ok then
					log:Warn("OnTrail callback failed: %s", tostring(problem))
				end
			end
		end
	end""", """				local ok, problem = pcall(onTrail :: any, current - direction * visual.TrailCounter, direction)
				if not ok then
					log:Warn("OnTrail callback failed: %s", tostring(problem))
				end
			end
		end
		-- (shot VFX) an ink-mesh drip falls off the round every DRIP.Every studs (drawn rounds only: a remote
		-- round's fast-forward drops none)
		if visual.Drawn and visual.Rocket == nil then
			visual.DripCounter += length
			if visual.DripCounter >= DRIP.Every then
				visual.DripCounter = visual.DripCounter % DRIP.Every
				getVfx():Drip(current, state.Velocity, visual.Color, visual.Width)
			end
		end
	end""")

# --- a round's trail fades out where it ended
rep("""local function releaseVisualParts(visual: Visual)
	local rocket = visual.Rocket
	if rocket ~= nil then
		visual.Rocket = nil
		releaseRocket(rocket)
	else
		releaseRoundPart(visual.Part)
	end
end""", """local function releaseVisualParts(visual: Visual)
	local rocket = visual.Rocket
	if rocket ~= nil then
		visual.Rocket = nil
		releaseRocket(rocket)
	else
		-- (shot VFX) the head goes, its trail fades out from where the round ended, then the part is pooled
		getVfx():RetireRound(visual.Part, visual.Finish or visual.State.Position)
	end
end""")

# --- the trail starts on the round's first drawn frame
rep("""			else
				table.insert(moveParts, visual.Part)
				table.insert(moveCFrames, cframe)
			end
			index += 1""", """			else
				if not visual.Drawn then
					visual.Drawn = true
					getVfx():StartTrail(visual.Part, cframe)
				end
				table.insert(moveParts, visual.Part)
				table.insert(moveCFrames, cframe)
			end
			index += 1""")

# --- Spawn: the smaller head, the trail's colours, the new fields
rep("""	local part = if rocket ~= nil then rocket.Parts[1] else takeRoundPart()
	if rocket == nil then
		local width = math.max(MIN_ROUND_WIDTH, radius * 2)
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh ~= nil then
			mesh.Scale = Vector3.new(width, width, width * ROUND_STRETCH)
		end
		part.Color = color
		part.Transparency = 0
	end""", """	local part = if rocket ~= nil then rocket.Parts[1] else takeRoundPart()
	local width = math.max(MIN_ROUND_WIDTH, radius * 2)
	if rocket == nil then
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh ~= nil then
			mesh.Scale = Vector3.new(width, width, width * ROUND_STRETCH) * HEAD_SCALE
		end
		part.Color = color
		part.Transparency = 0
		getVfx():PrepareRound(part, radius, color) -- (shot VFX) the trail's width and ink colours
	end""")
rep("""		Part = part,
		Rocket = rocket,
		Alive = true,
	}
	counters.Spawned += 1""", """		Part = part,
		Rocket = rocket,
		Alive = true,
		Width = width * HEAD_SCALE,
		Drawn = false,
		-- the first drip after DRIP.First studs of flight, then every DRIP.Every
		DripCounter = DRIP.Every - DRIP.First,
		Finish = nil,
	}
	counters.Spawned += 1""")

# --- Clear
rep("""	for _, beam in beams do
		beam.Part.CFrame = HIDDEN_CFRAME
		table.insert(beamPool, beam.Part)
	end
	table.clear(beams)
	for key, laser in lasers do""", """	local current = vfx
	if current ~= nil then
		current:Clear()
	end
	for key, laser in lasers do""")

# --- stats
rep("""	Rockets: number, -- Ink RPG: live rockets
	Fireballs: number, -- Ink RPG: PlayExplosion calls
}""", """	Rockets: number, -- Ink RPG: live rockets
	Fireballs: number, -- Ink RPG: PlayExplosion calls
	Vfx: ShotVfx.Stats?, -- (shot VFX) trails / drips / impact particles / ribbons
}""")
rep("""		Rockets = rocketsLive,
		Fireballs = fireballs,
	}
end""", """		Rockets = rocketsLive,
		Fireballs = fireballs,
		Vfx = if vfx ~= nil then (vfx :: ShotVfx.ShotVfx):GetStats() else nil,
	}
end""")

# --- the frame
rep("""		stepVisuals(dt)
		stepBursts(dt)
		stepBeams(dt)
		stepLasers()
		stepFlares(dt)
		if #moveParts > 0 then""", """		stepVisuals(dt)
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
		effects:Step(dt, moveParts, moveCFrames)
		if #moveParts > 0 then""")

# --- teardown
rep("""	maid:Add(function()
		ProjectileRenderer:Clear()
		local current = folder
		folder = nil
		if current ~= nil then
			current:Destroy()
		end
	end)""", """	maid:Add(function()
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
	end)""")

open(sys.argv[2], "w").write(s)
print("patched", len(s))
