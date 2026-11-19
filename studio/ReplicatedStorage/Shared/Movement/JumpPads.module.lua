--!strict
--[[
	JumpPads — map jump pads (2026-10-09). Shared by the client (MovementController launches the local
	character when its feet stand on a pad) and the server (MovementValidationService sanctions the
	launch: MovementValidator.GrantLaunch). Tunables and the map convention: Shared/Config/JumpPadConfig.

	  IsPad(instance)          a BasePart in <map>.Interactables.JumpBoost, or tagged JumpPad
	  Describe(part) -> Pad    its launch: Rise (take-off speed up), Forward (push along its flat
	                           LookVector), Velocity, Flight (seconds back down to the take-off height)
	  RiseSpeedFor(height)     take-off speed whose apex is `height` above the start under MovementCore's
	                           gravity (Gravity, x ApexGravityMultiplier inside the ApexBand)
	  FlightTime(rise)         seconds from take-off back to the take-off height (falling: x1.2 gravity,
	                           terminal velocity)
	  Collect(map)             every pad in a map model, sorted by full name
	  Active(now?)             the pads of Workspace.ActiveMap (cached: re-read when the map instance
	                           changes and every Validation.RescanInterval seconds)
	  Touches(pad, from, to)   the feet segment passes over the pad top (server touch test)
	  Enters(pad, from, to)    the feet segment enters the pad's launch column from outside it
	Pure math apart from Collect / Active. Owner: jump pads helper (reference/jump_pads/CHANGES.md).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local JumpPadConfig = require(ReplicatedStorage.Shared.Config.JumpPadConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local CONFIG = JumpPadConfig
local VALIDATION = CONFIG.Validation
local MOVEMENT = PlayerConfig.Movement
local ACTIVE_MAP = Keys.Instances.ActiveMap -- (audit 2026-11-12, shared#29) was a copy of the name

local GRAVITY = MOVEMENT.Gravity
local BAND = MOVEMENT.ApexBand
local APEX_GRAVITY = GRAVITY * MOVEMENT.ApexGravityMultiplier
local FALL_GRAVITY = GRAVITY * MOVEMENT.FallGravityMultiplier
local FALL_APEX_GRAVITY = FALL_GRAVITY * MOVEMENT.ApexGravityMultiplier
local TERMINAL = MOVEMENT.TerminalVelocity
local BAND_RISE = BAND * BAND / (2 * APEX_GRAVITY) -- height gained inside the apex band (rising)
local BAND_FALL = BAND * BAND / (2 * FALL_APEX_GRAVITY) -- height lost inside the apex band (falling)
local EPSILON = 1e-9

export type Pad = {
	Part: BasePart,
	CFrame: CFrame, -- the part's frame (the top face is +HalfSize.Y along its UpVector)
	HalfSize: Vector3,
	Height: number, -- launch apex above the pad top (studs)
	Rise: number, -- take-off speed up (studs/s)
	Forward: number, -- push along Direction (studs/s)
	Direction: Vector3, -- the pad's flat LookVector (unit; zero when it faces straight up or down)
	Velocity: Vector3, -- the launch velocity: Rise up + Forward along Direction
	Flight: number, -- seconds from take-off back down to the pad's height
}

local JumpPads = {}

JumpPads.Config = CONFIG

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

-- A number attribute on the pad, else on its folder (all pads in it), else nil.
local function attributeNumber(part: BasePart, name: string): number?
	local value = part:GetAttribute(name)
	if finite(value) then
		return value :: number
	end
	local parent = part.Parent
	if parent ~= nil then
		local folderValue = parent:GetAttribute(name)
		if finite(folderValue) then
			return folderValue :: number
		end
	end
	return nil
end

--[[
	A BasePart in <map>.Interactables.JumpBoost, or any BasePart tagged JumpPad.
]]
function JumpPads.IsPad(instance: Instance?): boolean
	if instance == nil or not instance:IsA("BasePart") then
		return false
	end
	if instance:HasTag(CONFIG.Tag) then
		return true
	end
	local folder = instance.Parent
	if folder == nil or folder.Name ~= CONFIG.FolderName then
		return false
	end
	local interactables = folder.Parent
	return interactables ~= nil and interactables.Name == CONFIG.InteractablesName
end

--[[
	The take-off speed whose apex is `height` studs above the start (MovementCore: Gravity, times
	ApexGravityMultiplier while |vy| < ApexBand).
]]
function JumpPads.RiseSpeedFor(height: number): number
	if not (height > 0) then
		return 0
	end
	if height <= BAND_RISE then
		return math.sqrt(2 * APEX_GRAVITY * height)
	end
	return math.sqrt(2 * GRAVITY * (height - BAND_RISE) + BAND * BAND)
end

-- Apex height and time to it for a take-off speed `rise`.
local function riseOf(rise: number): (number, number)
	if rise <= BAND then
		return rise * rise / (2 * APEX_GRAVITY), rise / APEX_GRAVITY
	end
	return (rise * rise - BAND * BAND) / (2 * GRAVITY) + BAND_RISE, (rise - BAND) / GRAVITY + BAND / APEX_GRAVITY
end

-- Seconds to fall `drop` studs from rest (FallGravityMultiplier, apex band, terminal velocity).
local function fallTime(drop: number): number
	if drop <= BAND_FALL then
		return math.sqrt(2 * drop / FALL_APEX_GRAVITY)
	end
	local time = BAND / FALL_APEX_GRAVITY
	local rest = drop - BAND_FALL
	local toTerminal = (TERMINAL * TERMINAL - BAND * BAND) / (2 * FALL_GRAVITY)
	if rest <= toTerminal then
		return time + (math.sqrt(BAND * BAND + 2 * FALL_GRAVITY * rest) - BAND) / FALL_GRAVITY
	end
	return time + (TERMINAL - BAND) / FALL_GRAVITY + (rest - toTerminal) / TERMINAL
end

--[[
	Seconds from a take-off at `rise` studs/s back down to the take-off height.
]]
function JumpPads.FlightTime(rise: number): number
	if not (rise > 0) then
		return 0
	end
	local apex, up = riseOf(rise)
	return up + fallTime(apex)
end

--[[
	The launch of one pad part (config defaults, attribute overrides clamped into range).
]]
function JumpPads.Describe(part: BasePart): Pad
	local attributes = CONFIG.Attributes
	local height = math.clamp(
		attributeNumber(part, attributes.LaunchHeight) or CONFIG.LaunchHeight,
		CONFIG.MinLaunchHeight,
		CONFIG.MaxLaunchHeight
	)
	local forward = math.clamp(attributeNumber(part, attributes.ForwardSpeed) or CONFIG.ForwardSpeed, 0, CONFIG.MaxForwardSpeed)
	local frame = part.CFrame
	local look = frame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local direction = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	if direction == Vector3.zero then
		forward = 0
	end
	local rise = JumpPads.RiseSpeedFor(height)
	return {
		Part = part,
		CFrame = frame,
		HalfSize = part.Size / 2,
		Height = height,
		Rise = rise,
		Forward = forward,
		Direction = direction,
		Velocity = Vector3.new(0, rise, 0) + direction * forward,
		Flight = JumpPads.FlightTime(rise),
	}
end

local function byFullName(a: Pad, b: Pad): boolean
	return a.Part:GetFullName() < b.Part:GetFullName()
end

--[[
	Every pad in a map model: the BasePart children of Interactables.JumpBoost and the tagged parts.
]]
function JumpPads.Collect(map: Instance): { Pad }
	local pads: { Pad } = {}
	local seen: { [Instance]: boolean } = {}
	local interactables = map:FindFirstChild(CONFIG.InteractablesName)
	local folder = if interactables ~= nil then interactables:FindFirstChild(CONFIG.FolderName) else nil
	if folder ~= nil then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				seen[child] = true
				table.insert(pads, JumpPads.Describe(child))
			end
		end
	end
	for _, tagged in CollectionService:GetTagged(CONFIG.Tag) do
		if tagged:IsA("BasePart") and not seen[tagged] and tagged:IsDescendantOf(map) then
			seen[tagged] = true
			table.insert(pads, JumpPads.Describe(tagged))
		end
	end
	table.sort(pads, byFullName)
	return pads
end

local cache: { Map: Instance?, Pads: { Pad }, ReadAt: number } = { Map = nil, Pads = {}, ReadAt = -math.huge }

--[[
	The pads of Workspace.ActiveMap (empty without a map), re-read when the map changes and every
	Validation.RescanInterval seconds (`now`: os.clock() by default).
]]
function JumpPads.Active(now: number?): { Pad }
	local time = now or os.clock()
	local map = Workspace:FindFirstChild(ACTIVE_MAP)
	if map ~= cache.Map or time - cache.ReadAt >= VALIDATION.RescanInterval or time < cache.ReadAt then
		cache.Map = map
		cache.ReadAt = time
		cache.Pads = if map ~= nil then JumpPads.Collect(map) else {}
	end
	return cache.Pads
end

-- Slab step of a segment-vs-box test on one axis; nil when the segment misses.
local function slab(origin: number, delta: number, low: number, high: number, tMin: number, tMax: number): (number?, number?)
	if math.abs(delta) < EPSILON then
		if origin < low or origin > high then
			return nil, nil
		end
		return tMin, tMax
	end
	local t1 = (low - origin) / delta
	local t2 = (high - origin) / delta
	if t1 > t2 then
		t1, t2 = t2, t1
	end
	tMin = math.max(tMin, t1)
	tMax = math.min(tMax, t2)
	if tMin > tMax then
		return nil, nil
	end
	return tMin, tMax
end

-- Whether the segment a -> b (pad space, y measured from the pad top) crosses the box over the pad's
-- footprint grown by Validation.Margin, from `bottom` to `top`.
local function segmentInZone(pad: Pad, a: Vector3, b: Vector3, bottom: number, top: number): boolean
	local margin = VALIDATION.Margin
	local hx, hz = pad.HalfSize.X + margin, pad.HalfSize.Z + margin
	local d = b - a
	local tMin: number?, tMax: number? = 0, 1
	tMin, tMax = slab(a.X, d.X, -hx, hx, tMin :: number, tMax :: number)
	if tMin == nil then
		return false
	end
	tMin, tMax = slab(a.Y, d.Y, bottom, top, tMin :: number, tMax :: number)
	if tMin == nil then
		return false
	end
	tMin, tMax = slab(a.Z, d.Z, -hz, hz, tMin :: number, tMax :: number)
	return tMin ~= nil
end

-- A world point in pad space with y measured from the pad's top face.
local function toPad(pad: Pad, point: Vector3): Vector3
	local p = pad.CFrame:PointToObjectSpace(point)
	return Vector3.new(p.X, p.Y - pad.HalfSize.Y, p.Z)
end

local function inColumn(pad: Pad, p: Vector3): boolean
	local margin = VALIDATION.Margin
	return math.abs(p.X) <= pad.HalfSize.X + margin
		and math.abs(p.Z) <= pad.HalfSize.Z + margin
		and p.Y >= -VALIDATION.TouchDepth
		and p.Y <= pad.Height + VALIDATION.ColumnExtra
end

--[[
	Whether feet moving from `from` to `to` (world) pass over the pad top: within the footprint (plus
	Validation.Margin) and from TouchDepth below to TouchHeight above the top.
]]
function JumpPads.Touches(pad: Pad, from: Vector3, to: Vector3): boolean
	return segmentInZone(pad, toPad(pad, from), toPad(pad, to), -VALIDATION.TouchDepth, VALIDATION.TouchHeight)
end

--[[
	Whether feet moving from `from` to `to` (world) enter the pad's launch column (footprint plus
	Validation.Margin, up to Height + ColumnExtra above the top) from outside it: a launch whose take-off
	the server's samples skipped (a replication gap). Staying inside the column is not an entry.
]]
function JumpPads.Enters(pad: Pad, from: Vector3, to: Vector3): boolean
	return not inColumn(pad, toPad(pad, from)) and inColumn(pad, toPad(pad, to))
end

return JumpPads
