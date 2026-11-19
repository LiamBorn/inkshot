--!strict
--[[
	CrateFx — the crate show's effects (skin crates build, helper C1, 2026-10-12; build/CONTRACT.md §4, ported from
	reference/skin_crates/preview/src/fx.js). Every effect is built up front (CrateShow.play) and is a pure function
	of the show time `t` (seconds from the payload's StartAt): effect.Step(t, moves) puts it where it belongs at t,
	so a late start or a skipped frame lands on the right picture. Moving parts go into the show's one BulkMoveTo
	list (`moves`); nothing is created after the build. Particles use built-in rbxasset textures; their one-shot
	Emit()s are fired by CrateShow when their time is crossed during a Step.
	(instance budget, lead 2026-10-12: <= ~600 instances for a x10 Full show) effects that never overlap in time share
	one instance: the landing marker and the shock rings are one flat part, the fall streak and the rarity beam one
	Beam, the flashes and the charge glow one sprite; ink globs are particles from one emitter per crate (its landing
	burst, then its open burst), and confetti sits on the same attachment.

	Colours: ink that lies on the floor (splats, the landing globs) is LIT in the raw ink colour, so it renders like the
	floor paint (a lit texture) under any lighting. Unlit ink (marker, fall streak) is drawn in ShotVfx.paintTint at
	Brightness x 2, the paint-match rule of reference/vfx_color. Light (beam, flashes, rings, sparkles, the open globs)
	is the raw rarity colour, emissive.

	  CrateFx.Ease                              clamp / lerp / easeIn / easeOut / backOut (fx.js)
	  CrateFx.tierColor(order) -> Color3        Rarity.lua colours by tier order; 6 (Mythic) = gold #FFC93D
	  CrateFx.ink(color) -> Color3              ShotVfx.paintTint (identity when ShotVfx can't load)
	  CrateFx.part(name, parent, size) -> Part  an effect part: Anchored, no collide / query / touch, Massless,
	                                            InkwaveVisual, no shadow, parked far below the world (HIDDEN)
	  CrateFx.prepare(part)                     the same flags on an existing part
	  CrateFx.surface(part, face, canvas, lit?) -> SurfaceGui
	  CrateFx.frame(parent, name, center, size, color, corner?) -> Frame
	  CrateFx.rings(parent, floor, marker?) -> Rings    the landing marker (ink ring + fill tightening until impact),
	                                            then flat shock rings (:Add(spec)), on ONE part
	  CrateFx.ribbon(anchor, streak?, beam?) -> Effect the fall streak, then the rarity light beam, on ONE Beam
	  CrateFx.splat(parent, spec) -> Effect     ground ink splat (Decal of the group's white splat silhouettes)
	  CrateFx.bursts(anchor, offset) -> Bursts  one attachment + the ink-glob emitter: :Globs(spec) emits a burst
	  CrateFx.glow(anchor, offset, light) -> Glow  one glow sprite + a PointLight (in `light`): :Flash(spec) events,
	                                            :Charge(...) every frame of the charge
	  CrateFx.sparkles(part, spec) -> Burst     twinkles from a part's volume (Rate during its window; :Emit() one-shot)
	  CrateFx.confetti(holder, spec) -> Burst   confetti: one emitter per colour on `holder`, :Emit() one-shot
	Owner: skin crates build, helper C1 (reference/skin_crates/build/C1/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)

export type MoveList = { Parts: { BasePart }, CFrames: { CFrame } } -- one Step's BulkMoveTo lists
export type Effect = { Step: (t: number, moves: MoveList) -> () }
export type Burst = Effect & { Emit: () -> (), Emitters: { ParticleEmitter } }

local CrateFx = {}

CrateFx.HIDDEN = CFrame.new(0, -10000, 0)
CrateFx.MythicColor = Color3.fromHex("#FFC93D")
CrateFx.GlowImage = "rbxassetid://133418377138852" -- the coin drop's soft white glow (group-owned, billboard sprite)
-- the group's white ink-splat silhouettes (StarterGui.UI.InkSplatterScreen Splat1-5), tinted by Decal.Color3
CrateFx.SplatImages = table.freeze({
	"rbxassetid://100490368720940",
	"rbxassetid://99892032649095",
	"rbxassetid://89322531316842",
	"rbxassetid://109015510302567",
	"rbxassetid://86700261523352",
})
CrateFx.SparkleTexture = "rbxasset://textures/particles/sparkles_main.dds"
CrateFx.DotTexture = "rbxasset://textures/whiteCircle.png" -- ink globs; confetti (squashed while it flips)
CrateFx.InkBrightness = 2 -- ShotVfxConfig.PaintLook.Scale: paintTint colours are drawn at this Brightness, unlit
CrateFx.SplatCoverage = 1.25 -- the silhouettes leave a margin: the decal part is this much wider than the splat
CrateFx.Gravity = 38 -- fx.js globs

local WHITE = Color3.new(1, 1, 1)

------------------------------------------------------------------------------------------------
-- Easing (fx.js)
------------------------------------------------------------------------------------------------

local function clamp(x: number, a: number?, b: number?): number
	local lo, hi = a or 0, b or 1
	if x ~= x then
		return lo
	end
	return math.max(lo, math.min(hi, x))
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function easeOut(k: number): number
	return 1 - (1 - clamp(k)) ^ 3
end

local function easeIn(k: number): number
	return clamp(k) ^ 2
end

local function backOut(k: number, s: number?): number
	local over = s or 1.9
	local x = clamp(k) - 1
	return 1 + (over + 1) * x * x * x + over * x * x
end

CrateFx.Ease = table.freeze({ clamp = clamp, lerp = lerp, easeOut = easeOut, easeIn = easeIn, backOut = backOut })

------------------------------------------------------------------------------------------------
-- Colours
------------------------------------------------------------------------------------------------

function CrateFx.tierColor(order: number): Color3
	local id = CrateConfig.Tiers[math.clamp(math.floor(order), 1, #CrateConfig.Tiers)]
	local tier = Rarity.Tiers[id]
	if tier ~= nil then
		return tier.Color
	end
	return CrateFx.MythicColor
end

local paintTint: ((Color3) -> Color3)? = nil
local paintTried = false

-- ShotVfx (owned by the shot VFX work, under ProjectileRenderer) is looked up when first needed and never edited.
local function tintFunction(): ((Color3) -> Color3)?
	if paintTried then
		return paintTint
	end
	paintTried = true
	local client = script.Parent.Parent
	local rendering = client:FindFirstChild("Rendering")
	local renderer = if rendering ~= nil then rendering:FindFirstChild("ProjectileRenderer") else nil
	local module = if renderer ~= nil then renderer:FindFirstChild("ShotVfx") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, shotVfx = pcall(require, module)
		if ok and type(shotVfx) == "table" and type((shotVfx :: any).paintTint) == "function" then
			paintTint = (shotVfx :: any).paintTint
		end
	end
	return paintTint
end

function CrateFx.ink(color: Color3): Color3
	local tint = tintFunction()
	if tint ~= nil then
		local ok, result = pcall(tint, color)
		if ok and typeof(result) == "Color3" then
			return result
		end
	end
	return color
end

------------------------------------------------------------------------------------------------
-- Building blocks
------------------------------------------------------------------------------------------------

local collisionGroup: string? = nil
local function visualGroup(): string
	if collisionGroup == nil then
		local ok, keys = pcall(require, ReplicatedStorage.Shared.Types.Keys)
		local name = if ok and type(keys) == "table" and type((keys :: any).CollisionGroups) == "table"
			then (keys :: any).CollisionGroups.CharacterVisual
			else nil
		collisionGroup = if type(name) == "string" then name else "InkwaveVisual"
	end
	return collisionGroup :: string
end

-- A show part: client-only look, never collides, never in a raycast, never touches.
function CrateFx.prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CollisionGroup = visualGroup()
end

function CrateFx.part(name: string, parent: Instance?, size: Vector3?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size or Vector3.new(0.2, 0.2, 0.2)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = CrateFx.HIDDEN
	CrateFx.prepare(part)
	part.Parent = parent
	return part
end

function CrateFx.surface(part: BasePart, face: Enum.NormalId, canvas: Vector2, lit: boolean?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Surface" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.LightInfluence = if lit == false then 0 else 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = true
	gui.Active = false
	gui.Parent = part
	return gui
end

function CrateFx.frame(parent: Instance, name: string, center: UDim2, size: UDim2, color: Color3, corner: number?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = center
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	if corner ~= nil then
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(corner, 0)
		round.Parent = frame
	end
	frame.Parent = parent
	return frame
end

local function put(moves: MoveList, part: BasePart, cf: CFrame)
	local n = #moves.Parts + 1
	moves.Parts[n] = part
	moves.CFrames[n] = cf
end
CrateFx.put = put

-- NumberSequence of a bottom -> top fade (fx.js beamTex: alpha 1 at the bottom, 0.45 at 0.6, 0 at the top) x opacity.
local function fadeUp(opacity: number): NumberSequence
	local o = clamp(opacity)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - o),
		NumberSequenceKeypoint.new(0.6, 1 - 0.45 * o),
		NumberSequenceKeypoint.new(1, 1),
	})
end
CrateFx.fadeUp = fadeUp

------------------------------------------------------------------------------------------------
-- Marker + shock rings (fx.js Marker, Ring) on one flat part: the marker shows until the impact, then each ring
-- event (they never overlap: landing ring, open ring) takes the part.
------------------------------------------------------------------------------------------------

export type MarkerSpec = { Color: Color3, T0: number, T1: number }
export type RingSpec = { Color: Color3, T0: number, R1: number, Life: number, Y: number?, Width: number? }
export type Rings = Effect & { Add: (spec: RingSpec) -> () }

local RING_FRAME = 0.86 -- the ring frame's share of the canvas (its UIStroke sits around it)
local RING_REACH = 0.93 -- the ring's outer radius / half the part

function CrateFx.rings(parent: Instance, floor: Vector3, marker: MarkerSpec?): Rings
	local part = CrateFx.part("Rings", parent, Vector3.new(1, 0.05, 1))
	part.Transparency = 1
	local gui = CrateFx.surface(part, Enum.NormalId.Top, Vector2.new(256, 256), false)
	gui.Enabled = false
	local fill: Frame? = nil
	local tint = WHITE
	if marker ~= nil then
		tint = CrateFx.ink(marker.Color)
		local made = CrateFx.frame(gui, "Fill", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0, 0), tint, 0.5)
		made.BackgroundTransparency = 1
		fill = made
	end
	local ring = CrateFx.frame(gui, "Ring", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(RING_FRAME, RING_FRAME), WHITE, 0.5)
	ring.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = tint
	stroke.Thickness = 16
	stroke.Parent = ring
	local specs: { RingSpec } = {}
	local shown = false
	local mode = "" -- "Marker" | "Ring"
	local color: Color3? = nil
	local rings = {} :: Rings
	function rings.Add(spec: RingSpec)
		table.insert(specs, spec)
	end
	local function hide(moves: MoveList)
		if shown then
			shown = false
			gui.Enabled = false
			put(moves, part, CrateFx.HIDDEN)
		end
	end
	local function show()
		if not shown then
			shown = true
			gui.Enabled = true
		end
	end
	function rings.Step(t: number, moves: MoveList)
		if marker ~= nil then
			local m = marker :: MarkerSpec
			local k = (t - m.T0) / math.max(m.T1 - m.T0, 1e-3)
			if k > 0 and k < 1.05 then
				show()
				if mode ~= "Marker" then
					mode = "Marker"
					gui.Brightness = CrateFx.InkBrightness
					stroke.Color = tint
					stroke.Thickness = 16
					color = nil
				end
				local across = 2 * lerp(4.2, 2.1, easeIn(k)) / RING_REACH
				part.Size = Vector3.new(across, 0.05, across)
				put(moves, part, CFrame.new(floor + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, t * 2, 0))
				local alpha = clamp(k * 4)
				stroke.Transparency = 1 - 0.9 * alpha
				local f = clamp(k) * RING_FRAME
				local filler = fill :: Frame
				filler.Size = UDim2.fromScale(f, f)
				filler.BackgroundTransparency = 1 - 0.35 * alpha
				return
			end
		end
		local active: RingSpec? = nil
		local k = 0
		for _, spec in specs do
			local kk = (t - spec.T0) / spec.Life
			if kk > 0 and kk < 1 and (active == nil or spec.T0 > (active :: RingSpec).T0) then
				active = spec
				k = kk
			end
		end
		if active == nil then
			hide(moves)
			return
		end
		local spec = active :: RingSpec
		show()
		if mode ~= "Ring" then
			mode = "Ring"
			gui.Brightness = 1.5
			stroke.Thickness = 18
			if fill ~= nil then
				(fill :: Frame).BackgroundTransparency = 1
			end
		end
		if color ~= spec.Color then
			color = spec.Color
			stroke.Color = spec.Color
		end
		local across = math.max(0.05, 2 * spec.R1 * easeOut(k) / RING_REACH)
		part.Size = Vector3.new(across, 0.05, across)
		stroke.Transparency = 1 - (1 - k) * (spec.Width or 1)
		put(moves, part, CFrame.new(floor + Vector3.new(0, spec.Y or 0.12, 0)))
	end
	return rings
end

------------------------------------------------------------------------------------------------
-- Ribbon (fx.js Streak, then Beam) on one Beam between two attachments of the crate's anchor: while the crate
-- falls, an ink streak from inside it up 9 studs; once it opens (Rare+), the rarity beam rising out of it.
------------------------------------------------------------------------------------------------

export type StreakSpec = { Color: Color3, T0: number, T1: number, Height: (t: number) -> number }
export type BeamSpec = {
	Base: Vector3, -- offset from the anchor (the crate's floor point)
	Color: Color3,
	T0: number,
	T1: number, -- starts fading out
	Height: number,
	Radius: number,
	Pulse: number?,
	Opacity: number?,
}

local STREAK_LENGTH = 9

function CrateFx.ribbon(anchor: BasePart, streak: StreakSpec?, beamSpec: BeamSpec?): Effect
	local bottom = Instance.new("Attachment")
	bottom.Name = "RibbonBottom"
	bottom.Parent = anchor
	local top = Instance.new("Attachment")
	top.Name = "RibbonTop"
	top.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Name = "Beam"
	beam.Attachment0 = bottom
	beam.Attachment1 = top
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.Enabled = false
	beam.Parent = anchor
	local streakTint = if streak ~= nil then CrateFx.ink(streak.Color) else WHITE
	local mode = ""
	local level = -1
	local function setMode(name: string)
		if mode == name then
			return
		end
		mode = name
		level = -1
		if name == "Streak" then
			beam.Color = ColorSequence.new(streakTint)
			beam.LightEmission = 0.25
			beam.Brightness = CrateFx.InkBrightness
			beam.Width0 = 1.6
			beam.Width1 = 0.5
			beam.Enabled = true
		elseif name == "Beam" then
			local spec = beamSpec :: BeamSpec
			-- no separate white core (instance budget): the bottom of the colour is mixed toward white instead
			beam.Color = ColorSequence.new(spec.Color:Lerp(WHITE, 0.35), spec.Color)
			beam.LightEmission = 0.8
			beam.Brightness = 1.8
			beam.Enabled = true
		else
			beam.Enabled = false
		end
	end
	local function fade(opacity: number)
		if math.abs(opacity - level) > 0.02 then
			level = opacity
			beam.Transparency = fadeUp(opacity)
		end
	end
	return {
		Step = function(t: number, _moves: MoveList)
			if streak ~= nil then
				local s = streak :: StreakSpec
				if t > s.T0 and t < s.T1 + 0.12 then
					setMode("Streak")
					local y = s.Height(t)
					bottom.Position = Vector3.new(0, y + 1, 0)
					top.Position = Vector3.new(0, y + 1 + STREAK_LENGTH, 0)
					fade(0.75 * (1 - clamp((t - s.T1) / 0.12)))
					return
				end
			end
			if beamSpec ~= nil then
				local spec = beamSpec :: BeamSpec
				local out = 1 - clamp((t - spec.T1) / 0.5)
				if t > spec.T0 and out > 0 then
					setMode("Beam")
					local grow = easeOut(clamp((t - spec.T0) / 0.25))
					local w = grow * (1 + 0.08 * math.sin(t * 9) * (spec.Pulse or 1))
					bottom.Position = spec.Base
					top.Position = spec.Base + Vector3.new(0, math.max(0.05, spec.Height * grow), 0)
					beam.Width0 = 2 * spec.Radius * 1.15 * w
					beam.Width1 = 2 * spec.Radius * w
					fade((spec.Opacity or 0.6) * out)
					return
				end
			end
			setMode("")
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Ground ink splat (fx.js InkSplat): grows in with a little overshoot, then fades.
------------------------------------------------------------------------------------------------

export type SplatSpec = {
	Position: Vector3, -- floor point
	Color: Color3,
	T0: number,
	Radius: number,
	Image: number, -- 1..#SplatImages
	FadeAt: number,
	FadeLen: number,
	Lift: number,
	Rot: number,
}

function CrateFx.splat(parent: Instance, spec: SplatSpec): Effect
	local part = CrateFx.part("Splat", parent, Vector3.new(0.2, 0.05, 0.2))
	part.Transparency = 1
	local decal = Instance.new("Decal")
	decal.Name = "Ink"
	decal.Face = Enum.NormalId.Top
	decal.Texture = CrateFx.SplatImages[((spec.Image - 1) % #CrateFx.SplatImages) + 1]
	decal.Color3 = spec.Color
	decal.Parent = part
	local placed = CFrame.new(spec.Position + Vector3.new(0, spec.Lift, 0)) * CFrame.Angles(0, spec.Rot, 0)
	local shown = false
	local across = -1
	local faded = -1
	return {
		Step = function(t: number, moves: MoveList)
			local k = (t - spec.T0) / 0.22
			local visible = k > 0 and t < spec.FadeAt + spec.FadeLen
			if not visible then
				if shown then
					shown = false
					put(moves, part, CrateFx.HIDDEN)
				end
				return
			end
			if not shown then
				shown = true
				put(moves, part, placed)
			end
			local d = math.max(0.05, spec.Radius * 2 * CrateFx.SplatCoverage * backOut(k, 1.4))
			if math.abs(d - across) > 1e-3 then
				across = d
				part.Size = Vector3.new(d, 0.05, d)
			end
			local fadeNow = clamp((t - spec.FadeAt) / spec.FadeLen)
			if fadeNow ~= faded then
				faded = fadeNow
				decal.Transparency = fadeNow
			end
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Ink globs (fx.js Globs) as particles: one emitter per crate on its burst attachment. A burst moves the attachment
-- to its spot, sets the burst's colour / speed / spread and emits; the landing burst is over long before the open
-- burst, so the emitter's live-particle properties never mix two bursts.
------------------------------------------------------------------------------------------------

export type GlobSpec = {
	Offset: Vector3, -- from the anchor
	Color: Color3,
	Count: number,
	Speed: number, -- fx.js: horizontal speed
	Up: number, -- fx.js: upward speed
	Size: number,
	Life: number,
	Lit: boolean, -- ink on the floor (lit) or the glowing open burst
}
export type Bursts = { Holder: Attachment, Globs: ParticleEmitter, Emit: (spec: GlobSpec) -> () }

function CrateFx.bursts(anchor: BasePart, offset: Vector3): Bursts
	local holder = Instance.new("Attachment")
	holder.Name = "Burst"
	holder.Position = offset
	holder.Parent = anchor
	local globs = Instance.new("ParticleEmitter")
	globs.Name = "Globs"
	globs.Texture = CrateFx.DotTexture
	globs.Rate = 0
	globs.EmissionDirection = Enum.NormalId.Top
	globs.Acceleration = Vector3.new(0, -CrateFx.Gravity, 0)
	globs.Rotation = NumberRange.new(0, 360)
	globs.LockedToPart = false
	globs.Parent = holder
	local bursts = {} :: Bursts
	bursts.Holder = holder
	bursts.Globs = globs
	function bursts.Emit(spec: GlobSpec)
		holder.Position = spec.Offset
		globs.Color = ColorSequence.new(spec.Color)
		globs.LightInfluence = if spec.Lit then 1 else 0
		globs.LightEmission = if spec.Lit then 0 else 0.3
		globs.Brightness = if spec.Lit then 1 else 1.6
		globs.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, spec.Size * 0.95, spec.Size * 0.45),
			NumberSequenceKeypoint.new(0.6, spec.Size * 0.95, spec.Size * 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		globs.Lifetime = NumberRange.new(spec.Life * 0.7, spec.Life * 1.2)
		-- fx.js: horizontal Speed x 0.4-1, upward Up x 0.6-1.4 -> the cone and the speed range
		local angle = math.deg(math.atan2(spec.Speed * 0.7, spec.Up))
		globs.SpreadAngle = Vector2.new(angle, angle)
		local fast = math.sqrt(spec.Speed ^ 2 + (spec.Up * 1.4) ^ 2)
		local slow = math.sqrt((spec.Speed * 0.4) ^ 2 + (spec.Up * 0.6) ^ 2)
		globs.Speed = NumberRange.new(slow, fast)
		globs:Emit(spec.Count)
	end
	return bursts
end

------------------------------------------------------------------------------------------------
-- Glow (fx.js Flash + session.js charge glow): ONE soft sprite (a flash wins over the charge glow while it plays)
-- and a PointLight lighting the crate's surroundings with whichever is brighter.
------------------------------------------------------------------------------------------------

export type FlashSpec = { Color: Color3, T0: number, Size: number, Life: number, Offset: Vector3? }
export type Glow = Effect & {
	Flash: (spec: FlashSpec) -> (),
	Charge: (color: Color3?, size: number, alpha: number, height: number) -> (),
}

function CrateFx.glow(anchor: BasePart, offset: Vector3, lightParent: Instance): Glow
	local gui = Instance.new("BillboardGui")
	gui.Name = "Glow"
	gui.Adornee = anchor
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = false
	gui.Size = UDim2.new(1, 0, 1, 0)
	gui.Enabled = false
	gui.Active = false
	local image = Instance.new("ImageLabel")
	image.Name = "Sprite"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = CrateFx.GlowImage
	image.Parent = gui
	gui.Parent = anchor
	local light = Instance.new("PointLight")
	light.Name = "CrateLight"
	light.Shadows = false
	light.Brightness = 0
	light.Range = 10
	light.Enabled = false
	light.Parent = lightParent
	local flashes: { FlashSpec } = {}
	local charge: { Color: Color3?, Size: number, Alpha: number, Height: number } =
		{ Color = nil, Size = 0, Alpha = 0, Height = 0 }
	local spriteOn, lightOn = false, false
	local glow = {} :: Glow
	function glow.Flash(spec: FlashSpec)
		table.insert(flashes, spec)
	end
	function glow.Charge(color: Color3?, size: number, alpha: number, height: number)
		charge.Color = color
		charge.Size = size
		charge.Alpha = alpha
		charge.Height = height
	end
	function glow.Step(t: number, _moves: MoveList)
		local active: FlashSpec? = nil
		local k = 0
		for _, spec in flashes do
			local kk = (t - spec.T0) / spec.Life
			if kk > 0 and kk < 1 and (active == nil or spec.T0 > (active :: FlashSpec).T0) then
				active = spec
				k = kk
			end
		end
		local lightColor: Color3? = nil
		local lightPower = 0
		local lightRange = 8
		local spriteColor: Color3? = nil
		local spriteSize, spriteAlpha, spriteOffset = 0, 0, offset
		if charge.Color ~= nil and charge.Alpha > 0 then
			spriteColor = charge.Color
			spriteSize, spriteAlpha = charge.Size, charge.Alpha
			spriteOffset = Vector3.new(0, charge.Height, 0)
			lightColor = charge.Color
			lightPower = 1.6 * charge.Alpha
			lightRange = 4 + charge.Size * 1.5
		end
		if active ~= nil then
			local spec = active :: FlashSpec
			spriteColor = spec.Color
			spriteSize = spec.Size * (0.4 + 0.6 * easeOut(k))
			spriteAlpha = 1 - k
			spriteOffset = spec.Offset or offset
			local power = 4 * (1 - k)
			if power > lightPower then
				lightColor = spec.Color
				lightPower = power
				lightRange = 6 + spec.Size
			end
		end
		if spriteColor ~= nil then
			gui.Size = UDim2.new(spriteSize, 0, spriteSize, 0)
			gui.StudsOffsetWorldSpace = spriteOffset
			image.ImageColor3 = spriteColor :: Color3
			image.ImageTransparency = 1 - spriteAlpha
			if not spriteOn then
				spriteOn = true
				gui.Enabled = true
			end
		elseif spriteOn then
			spriteOn = false
			gui.Enabled = false
		end
		if lightColor ~= nil and lightPower > 0.02 then
			if not lightOn then
				lightOn = true
				light.Enabled = true
			end
			light.Color = lightColor :: Color3
			light.Brightness = lightPower
			light.Range = math.clamp(lightRange, 2, 30)
		elseif lightOn then
			lightOn = false
			light.Enabled = false
		end
		charge.Color = nil -- the show sets the charge glow again every frame it should show
	end
	return glow
end

------------------------------------------------------------------------------------------------
-- Sparkles (fx.js Sparkles): twinkles rising from a part's volume (the crate's open top) while the reveal holds.
------------------------------------------------------------------------------------------------

export type SparkleSpec = {
	Color: Color3,
	Count: number, -- alive at once
	Life: number,
	Size: number,
	Rise: number,
	Spread: number?, -- degrees
	T0: number,
	T1: number,
}

function CrateFx.sparkles(part: BasePart, spec: SparkleSpec): Burst
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Twinkle"
	emitter.Texture = CrateFx.SparkleTexture
	emitter.Color = ColorSequence.new(spec.Color:Lerp(WHITE, 0.15), spec.Color)
	emitter.LightEmission = 0.5 -- additive washes out on the white lobby floor and the sky
	emitter.LightInfluence = 0
	emitter.Brightness = 2.5
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, spec.Size, spec.Size * 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(spec.Life * 0.8, spec.Life * 1.2)
	local speed = spec.Rise / spec.Life
	emitter.Speed = NumberRange.new(speed * 0.7, speed * 1.6)
	emitter.EmissionDirection = Enum.NormalId.Top
	local spread = spec.Spread or 25
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-140, 140)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Rate = 0
	emitter.LockedToPart = false
	emitter.ZOffset = 0.5
	emitter.Parent = part
	local rate = spec.Count / spec.Life
	local current = 0
	return {
		Emitters = { emitter },
		Emit = function()
			emitter:Emit(math.ceil(spec.Count * 0.6))
		end,
		Step = function(t: number, _moves: MoveList)
			local want = if t >= spec.T0 and t < spec.T1 then rate else 0
			if want ~= current then
				current = want
				emitter.Rate = want
			end
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Confetti (fx.js Confetti): a fast rise then a drag-limited flutter down; one emitter per colour.
------------------------------------------------------------------------------------------------

export type ConfettiSpec = { Colors: { Color3 }, Count: number }

local FLUTTER = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.1, 1.2),
	NumberSequenceKeypoint.new(0.2, -0.6),
	NumberSequenceKeypoint.new(0.32, 1.2),
	NumberSequenceKeypoint.new(0.45, -0.6),
	NumberSequenceKeypoint.new(0.58, 1.2),
	NumberSequenceKeypoint.new(0.72, -0.6),
	NumberSequenceKeypoint.new(0.86, 1.2),
	NumberSequenceKeypoint.new(1, 0),
})

function CrateFx.confetti(holder: Attachment, spec: ConfettiSpec): Burst
	local emitters: { ParticleEmitter } = {}
	for i, color in spec.Colors do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "Confetti" .. i
		emitter.Texture = CrateFx.DotTexture
		emitter.Color = ColorSequence.new(color)
		emitter.LightInfluence = 0.2
		emitter.Brightness = 1.3
		emitter.Size = NumberSequence.new(0.2, 0.2)
		emitter.Squash = FLUTTER
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(2.1, 2.9)
		emitter.Speed = NumberRange.new(10, 19)
		emitter.SpreadAngle = Vector2.new(55, 55)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Acceleration = Vector3.new(0, -9, 0)
		emitter.Drag = 2.2
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-420, 420)
		emitter.Rate = 0
		emitter.LockedToPart = false
		emitter.Parent = holder
		emitters[i] = emitter
	end
	local each = math.ceil(spec.Count / math.max(1, #spec.Colors))
	return {
		Emitters = emitters,
		Emit = function()
			for _, emitter in emitters do
				emitter:Emit(each)
			end
		end,
		Step = function(_t: number, _moves: MoveList) end,
	}
end

return table.freeze(CrateFx)
