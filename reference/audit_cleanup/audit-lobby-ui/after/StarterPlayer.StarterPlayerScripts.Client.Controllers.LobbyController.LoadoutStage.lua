--!strict
--[[
	LoadoutStage — the big gun in the middle of the InkShot Loadout (the WeaponsScreen V2 binder's Render frame) and
	the stats card's small picture. InkShot Loadout build, Stage session, 2026-10-15: reference/loadout_inkshot/
	PLAN.md D16 ★A (the real 3D model, drag to spin, skins applied), §6 M4 swap / M5 lock / M6 unlock burst /
	M13 idle; build/CONTRACT.md "LoadoutStage"; the motion is preview/src/loadout.js's, time for time. Reuses
	WeaponPreview (drag / stick spin, wheel / pinch zoom, its 14° idle sway), WeaponModels and SkinLook unchanged.

	  local stage = LoadoutStage.new(host, opts?)
	      host = the template's Render frame. opts = { LockImage: string? (the padlock picture's asset id; nil draws
	      a placeholder padlock), Layout: { WeaponPreview layout overrides }?, Icons: { [itemId]: assetId }?,
      Calm: boolean? (2026-10-30, Lobby Minimal: still unless dragged, a 0.15 s cross-fade on a swap, no padlock,
      no burst; pass Layout.Sway = 0 too for WeaponPreview's own idle sway) }
	  stage:Show(itemId?, skinId?, state?, how?)
	      state = { Locked: boolean?, Soon: boolean?, Kind: "Gun" | "Utility" | "Ability" | "Soon" }, how = "Swap"
	      (default) | "Instant". The same item, skin and state again does nothing (safe to call from every Refresh).
	      Instant (the first fill; the very first Show is always Instant) moves nothing: no ghost, slide, tilt, pop,
	      fade or padlock drop, the dim at its end value, and an unlock burst still playing is cut off. Only the
	      idle bob / sway (M13) keeps running from Step.
	      Guns and the grenade: the live 3D model (WeaponPreview, the skin's look on). Abilities and Soon: their 2D
	      icon (LoadoutStage.Icons). Swap: the old picture slides 60 px left and fades (0.12 s) while the new one
	      comes in from +70 px with an 8° tilt and a pop 0.9 -> 1 (0.34 s in all). Locked: greyed (75 %) and
	      darkened (45 %) over 0.22 s, the padlock drops 90 px onto it with a bounce (0.36 s), again for every new
	      locked item. Soon: dimmed to 60 % of that, no padlock.
	  stage:Unlock() -> boolean
	      The buy moment: the padlock grows x1.5, turns 18° and fades (0.3 s), 8 white shards fly out (0.5 s), the gun
	      flashes white (0.4 s) and gets its colour back (0.3 s). Also bursts when a Refresh already cleared the lock
	      of the same item up to 0.5 s before. false = nothing was locked (no burst).
	  stage:Step(dt)
	      Advances the stage's own clock: everything above, the idle bob (6 px, 3.2 s) and sway (1.6°, 4.4 s), and
	      WeaponPreview's spin. No TweenService: deterministic, and it runs while Studio isn't drawing.
	  stage.Preview                                        the WeaponPreview while a 3D gun shows; nil while an icon (or
	                                                       nothing) shows. LobbyController's DevBridge "Drag" drives its
	                                                       :Grab() / :Drag(x, y, dt) / :Release() / :GetState()
	  stage:SetFrame({ Position: UDim2?, Size: UDim2? })   optional setter for the host. Nothing else here ever writes
	                                                       the host's Size / Position (the binder tweens it, Home <-> list)
	  stage:GetPreview() -> WeaponPreview.Preview?         the WeaponPreview object even while hidden (nil until a gun
	                                                       was shown)
	  stage:Inspect() -> { ItemId, SkinId, Kind, Visual = "Model" | "Icon" | "None", Locked, Soon, Swapping, Dim,
	      Flash, Padlock = { Visible, Drop, Alpha, Scale, Rotation }, Bursting, Shards, Bob, Sway, Tilt, Roll, Slide,
	      Pop, Alpha, Ghost, Tint, HasModel, Look, Icon, Now }
	  stage:Destroy()
	  LoadoutStage.picture(host, itemId?, skinId?) -> Picture
	      The card's small picture: a static render (WeaponModels.icon, tilted LoadoutStage.PictureTilt) or the
	      ability's icon. picture:Set(itemId?, skinId?), :Inspect() -> { ItemId, SkinId, Visual, Icon }, :Destroy().

	What it builds (every GuiObject: AnchorPoint 0.5, 0.5 and Scale sizes; "px" are design px of the Select page's
	render box, LoadoutStage.Design 451 x 426, turned into host scale):
	  host.LoadoutStage   the root; the idle bob moves it
	    Ghost             a copy of the old picture while it slides out (gone after 0.12 s)
	    Live              WeaponPreview's frame (Splat, Viewport) + StagePop (UIScale) + Tint: a second ViewportFrame
	                      with an untextured copy of the gun (grey halves; white for the flash), kept on the live
	                      model's pivot and camera every Step and blended over it. ImageColor3 / Ambient alone darken
	                      but can't desaturate a textured gun. The 2D sway + the swap tilt roll the model about the
	                      camera's view axis (the same picture as a GuiObject.Rotation, whatever ViewportFrames do
	                      with Rotation)
	    Icon              the 2D art + StagePop
	    Padlock           Art (opts.LockImage) or the placeholder (Body, ShackleL, ShackleR, ShackleTop, Keyhole)
	                      + PadlockScale (UIScale) + an aspect constraint
	    Shard1 .. Shard8  the burst's white squares
	Screen fades restore the transparencies they recorded (UiScreens.Transitions): Step writes every transparency (and
	colour) each frame, so a restored value never sticks. (2026-11-13, round 4 perf, audit client_ui_lobby#33) This module's
	own frames' Position / Scale / Visible and the tint copy's part colours are written on a change only (no other writer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinLook = require(ReplicatedStorage.Shared.Weapons.SkinLook)
local WeaponModels = require(script.Parent.WeaponModels)
local WeaponPreview = require(script.Parent.WeaponPreview)

export type State = {
	Locked: boolean?,
	Soon: boolean?,
	Kind: string?, -- "Gun" | "Utility" | "Ability" | "Soon"
}

export type Options = {
	LockImage: string?,
	Layout: { [string]: any }?,
	Icons: { [string]: string }?,
	Calm: boolean?, -- (2026-10-30, Lobby Minimal W9) no idle bob / sway, no slide / tilt / pop on a swap (a 0.15 s
	-- cross-fade), no padlock and no unlock burst (the minimal screen draws its own static lock badge)
}

export type Stage = {
	Host: GuiObject,
	Root: Frame,
	Preview: WeaponPreview.Preview?, -- (lead, 2026-10-15) the shown 3D preview; nil while an icon / nothing shows
	Show: (self: Stage, itemId: string?, skinId: string?, state: State?, how: string?) -> (),
	Unlock: (self: Stage) -> boolean,
	Step: (self: Stage, dt: number) -> (),
	SetFrame: (self: Stage, rect: { Position: UDim2?, Size: UDim2? }) -> (),
	GetPreview: (self: Stage) -> WeaponPreview.Preview?,
	Inspect: (self: Stage) -> { [string]: any },
	Destroy: (self: Stage) -> (),
}

export type Picture = {
	Set: (self: Picture, itemId: string?, skinId: string?) -> (),
	Inspect: (self: Picture) -> { [string]: any },
	Destroy: (self: Picture) -> (),
}

local LoadoutStage = {}

-- The Select page's render box (design px): px distances below become fractions of the host
LoadoutStage.Design = Vector2.new(451, 426)

-- preview/src/loadout.js's numbers (seconds, design px, degrees)
LoadoutStage.Motion = table.freeze({
	Swap = 0.34, -- the whole swap
	OldOut = 0.35, -- the old picture's share of it (slides + fades)
	NewFrom = 0.15, -- the new picture starts here (share of the swap) ...
	NewSpan = 0.85, -- ... and takes the rest
	NewFade = 0.3, -- its fade-in (share of its part)
	SlideOut = 60,
	SlideIn = 70,
	Tilt = 8,
	PopFrom = 0.9,
	PopBack = 1.8, -- outBack overshoot
	Dim = 0.22, -- locking / unlocking by a Show
	UnlockDim = 0.3, -- the colour coming back on Unlock
	Grey = 0.75, -- desaturation when locked
	Dark = 0.45, -- darkening when locked
	SoonDim = 0.6, -- Soon items: this much of the locked look
	Drop = 0.36,
	DropHeight = 90,
	DropBack = 2.2,
	DropFade = 0.1,
	Burst = 0.3,
	BurstLife = 0.4,
	BurstGrow = 0.5,
	BurstSpin = 18,
	FlashDelay = 0.05,
	Flash = 0.35,
	FlashStrength = 0.9,
	Shards = 8,
	ShardDelay = 0.02,
	ShardFly = 0.5,
	ShardLife = 0.6,
	ShardSize = 18,
	ShardReachX = 190,
	ShardReachY = 160,
	ShardSpin = 220,
	ShardStep = 40,
	ShardShrink = 0.6,
	ShardAngle = 0.3,
	Bob = 6,
	BobPeriod = 3.2,
	Sway = 1.6,
	SwayPeriod = 4.4,
	LockWidth = 150,
	LockHeight = 168,
	Late = 0.5, -- Unlock still bursts this long after a Show cleared the same item's lock
})

-- 2D art (white): the specials as Equip v2 draws them (EquipViewV2.Images, the Figma export: Tidal Slam = splash,
-- Ink Tempest = rain cloud, as the plan's preview), the two coming-soon slots as the match HUD's AbilityBar draws
-- its slots 1 and 2-3 (rain cloud, splash; EquipViewV1.Images). Not frozen: the binder may point an entry at the
-- template's own pictures (or pass opts.Icons).
LoadoutStage.Icons = {
	TidalSlam = "rbxassetid://124187274230405",
	InkTempest = "rbxassetid://117359846651815",
	Soon1 = "rbxassetid://91607049072825",
	Soon2 = "rbxassetid://77976707559129",
}
LoadoutStage.SoonIds = { Soon1 = true, Soon2 = true } -- WeaponsModel.SoonAbilities (the picture dims them)
LoadoutStage.IconCenter = 0.44 -- the big icon's centre (Y scale) and size, as the preview's 64 % box
LoadoutStage.IconSize = 0.64
LoadoutStage.PictureTilt = -6 -- degrees: the card picture's gun, as the Weapons screen's
LoadoutStage.PictureIconSize = 0.84
LoadoutStage.PreviewSway = math.rad(14) -- WeaponPreview's idle sway around its -28° rest (never end-on)

local WHITE = Color3.new(1, 1, 1)
local DARK_AMBIENT = Color3.fromRGB(92, 92, 108)
local GREY_IVORY = Color3.fromRGB(196, 196, 204)
local GREY_DARK = Color3.fromRGB(70, 70, 80)
local GREY_TEXTURED = Color3.fromRGB(140, 140, 148)
local SOON_PICTURE = Color3.fromRGB(150, 146, 172)
local LOCK_INK = Color3.fromRGB(8, 6, 14)
local LOCK_HOLE = Color3.fromRGB(70, 62, 96)
local CENTER = Vector2.new(0.5, 0.5)
local NEVER = -math.huge
local CALM_FADE = 0.15 -- (Lobby Minimal) the Calm swap's cross-fade (K3)

local function clamp01(u: number): number
	return math.clamp(u, 0, 1)
end

local function seg(t: number, start: number, duration: number): number
	return clamp01((t - start) / duration)
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function outBack(u: number, s: number): number
	return 1 + (s + 1) * (u - 1) ^ 3 + s * (u - 1) ^ 2
end

LoadoutStage.outBack = outBack
LoadoutStage.outCubic = outCubic

-- A runtime GuiObject: centred anchor, scale size, no background unless asked
local function make(className: string, name: string, parent: Instance?, zIndex: number): any
	local object = Instance.new(className) :: any
	object.Name = name
	object.AnchorPoint = CENTER
	object.Position = UDim2.fromScale(0.5, 0.5)
	object.Size = UDim2.fromScale(1, 1)
	object.BackgroundTransparency = 1
	object.BorderSizePixel = 0
	object.ZIndex = zIndex
	if parent ~= nil then
		object.Parent = parent
	end
	return object
end

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.Parent = parent
end

-- The grey a part shows when locked: textured halves by their name (the palette atlas is light Ivory / dark Dark),
-- flat-coloured parts by their own luminance
local function greyOf(part: BasePart): Color3
	local textured = part:FindFirstChildOfClass("SurfaceAppearance") ~= nil
		or (part:IsA("MeshPart") and (part :: MeshPart).TextureID ~= "")
	if textured then
		if part.Name == "Ivory" then
			return GREY_IVORY
		elseif part.Name == "Dark" then
			return GREY_DARK
		end
		return GREY_TEXTURED
	end
	local c = part.Color
	local l = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	return Color3.new(l, l, math.min(1, l * 1.04))
end

type TintPart = { Part: BasePart, Grey: Color3 }
-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Flash: the flash its part colours were last written for (nil: not yet)
type Tint = { Viewport: ViewportFrame, Camera: Camera, Model: Model, Source: Model, Parts: { TintPart }, Flash: number? }

local function buildTint(source: Model, viewport: ViewportFrame, parent: Instance): Tint
	local tintViewport = make("ViewportFrame", "Tint", nil, viewport.ZIndex + 1) :: ViewportFrame
	tintViewport.Active = false
	tintViewport.ImageTransparency = 1
	tintViewport.Ambient = viewport.Ambient
	tintViewport.LightColor = viewport.LightColor
	tintViewport.LightDirection = viewport.LightDirection
	local camera = Instance.new("Camera")
	camera.Parent = tintViewport
	tintViewport.CurrentCamera = camera
	local model = source:Clone()
	local parts: { TintPart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, { Part = d, Grey = greyOf(d) })
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d:IsA("MeshPart") then
				(d :: MeshPart).TextureID = ""
			end
			d.Material = Enum.Material.SmoothPlastic
			d.MaterialVariant = ""
			d.Reflectance = 0
		elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") then
			d:Destroy()
		end
	end
	model.Parent = tintViewport
	tintViewport.Parent = parent
	return { Viewport = tintViewport, Camera = camera, Model = model, Source = source, Parts = parts }
end

-- The placeholder padlock (no picture given): a black body with a keyhole under a three-bar shackle
local function placeholderLock(holder: Frame, z: number): { [GuiObject]: number }
	local parts: { [GuiObject]: number } = {}
	local function bar(name: string, x: number, y: number, w: number, h: number, color: Color3, round: number, zi: number)
		local f = make("Frame", name, holder, zi) :: Frame
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 0
		corner(f, round)
		parts[f] = 0
	end
	bar("ShackleL", 0.27, 0.31, 0.13, 0.36, LOCK_INK, 0.5, z)
	bar("ShackleR", 0.73, 0.31, 0.13, 0.36, LOCK_INK, 0.5, z)
	bar("ShackleTop", 0.5, 0.14, 0.59, 0.12, LOCK_INK, 0.5, z)
	bar("Body", 0.5, 0.69, 0.86, 0.56, LOCK_INK, 0.16, z + 1)
	bar("Keyhole", 0.5, 0.69, 0.13, 0.27, LOCK_HOLE, 0.5, z + 2)
	return parts
end

function LoadoutStage.new(host: GuiObject, opts: Options?): Stage
	local options: Options = opts or {}
	local calm = options.Calm == true
	local M = LoadoutStage.Motion
	local D = LoadoutStage.Design
	local baseZ = host.ZIndex + 1

	local root = make("Frame", "LoadoutStage", nil, baseZ) :: Frame
	root.Active = false
	root:SetAttribute("LobbyRuntime", true)

	-- the 2D art
	local icon = make("ImageLabel", "Icon", root, baseZ + 3) :: ImageLabel
	icon.Position = UDim2.fromScale(0.5, LoadoutStage.IconCenter)
	icon.Size = UDim2.fromScale(LoadoutStage.IconSize, LoadoutStage.IconSize)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Visible = false
	local iconPop = Instance.new("UIScale")
	iconPop.Name = "StagePop"
	iconPop.Parent = icon

	-- the padlock
	local padlock = make("Frame", "Padlock", root, baseZ + 5) :: Frame
	padlock.Size = UDim2.fromScale(M.LockWidth / D.X, M.LockHeight / D.Y)
	padlock.Visible = false
	aspect(padlock, M.LockWidth / M.LockHeight)
	local padlockScale = Instance.new("UIScale")
	padlockScale.Name = "PadlockScale"
	padlockScale.Parent = padlock
	local lockArt: ImageLabel? = nil
	local lockParts: { [GuiObject]: number } = {}
	if type(options.LockImage) == "string" and options.LockImage ~= "" then
		local art = make("ImageLabel", "Art", padlock, baseZ + 5) :: ImageLabel
		art.Image = options.LockImage :: string
		art.ScaleType = Enum.ScaleType.Fit
		lockArt = art
	else
		lockParts = placeholderLock(padlock, baseZ + 5)
	end

	-- the burst's shards
	local shards: { Frame } = {}
	for i = 1, M.Shards do
		local shard = make("Frame", "Shard" .. i, root, baseZ + 8) :: Frame
		shard.BackgroundColor3 = WHITE
		shard.BackgroundTransparency = 0
		shard.Size = UDim2.fromScale(M.ShardSize / D.X, M.ShardSize / D.Y)
		shard.Visible = false
		corner(shard, 0.17)
		aspect(shard, 1)
		table.insert(shards, shard)
	end

	root.Parent = host

	-- state
	local now = 0
	local destroyed = false
	local itemId: string? = nil
	local skinId: string? = nil
	local kind = "None"
	local visual = "None"
	local locked = false
	local soon = false
	local swapAt = NEVER
	local lockFrom, lockTo, lockAt, lockDur = 0, 0, NEVER, 1e-4
	local lockOnAt = NEVER
	local unlockAt = NEVER
	local clearedAt = NEVER -- a Show cleared the same item's lock (Unlock may still burst)
	local roll = 0
	local live: WeaponPreview.Preview? = nil
	local livePop: UIScale? = nil
	local baseAmbient = Color3.fromRGB(125, 125, 140)
	local tint: Tint? = nil
	local ghost: Frame? = nil
	local ghostBase: { [GuiObject]: number } = {}
	local last: { [string]: any } = {}

	local function iconOf(id: string?): string?
		if id == nil then
			return nil
		end
		local overrides = options.Icons
		local own = if overrides ~= nil then overrides[id] else nil
		return own or (LoadoutStage.Icons :: { [string]: string })[id]
	end

	local function ensureLive(): WeaponPreview.Preview
		local current = live
		if current ~= nil then
			return current
		end
		local layout: { [string]: any } = {
			Name = "Live",
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			AnchorPoint = CENTER,
			ZIndex = baseZ + 1,
			Splat = nil,
			Sway = LoadoutStage.PreviewSway,
		}
		for key, value in options.Layout or {} do
			layout[key] = value
		end
		local made = WeaponPreview.new(root, layout :: any)
		-- WeaponPreview's viewport fills its frame from the corner: the same box, centred like every other part here
		made.Viewport.AnchorPoint = CENTER
		made.Viewport.Position = UDim2.fromScale(0.5, 0.5)
		baseAmbient = made.Viewport.Ambient
		local pop = Instance.new("UIScale")
		pop.Name = "StagePop"
		pop.Parent = made.Frame
		livePop = pop
		live = made
		return made
	end

	local function liveModel(): Model?
		local current = live
		if current == nil then
			return nil
		end
		local world = current.Viewport:FindFirstChildOfClass("WorldModel")
		local model = if world ~= nil then world:FindFirstChildOfClass("Model") else nil
		return model
	end

	local function destroyTint()
		local current = tint
		if current ~= nil then
			current.Viewport:Destroy()
			tint = nil
		end
	end

	local function destroyGhost()
		local current = ghost
		if current ~= nil then
			current:Destroy()
			ghost = nil
			table.clear(ghostBase)
		end
	end

	-- a still copy of what shows now, to slide out
	local function makeGhost()
		destroyGhost()
		local frame = make("Frame", "Ghost", nil, baseZ) :: Frame
		frame.Active = false
		local any = false
		local current = live
		if visual == "Model" and current ~= nil and liveModel() ~= nil then
			local copies: { ViewportFrame } = { current.Viewport }
			local currentTint = tint
			if currentTint ~= nil and currentTint.Viewport.ImageTransparency < 1 then
				table.insert(copies, currentTint.Viewport)
			end
			for _, source in copies do
				local copy = source:Clone()
				copy.AnchorPoint = CENTER
				copy.Position = UDim2.fromScale(0.5, 0.5)
				copy.Size = UDim2.fromScale(1, 1)
				copy.CurrentCamera = copy:FindFirstChildOfClass("Camera")
				copy.ZIndex = baseZ
				copy.Parent = frame
				ghostBase[copy] = copy.ImageTransparency
				any = true
			end
		elseif visual == "Icon" and icon.Visible then
			local copy = icon:Clone()
			copy.ZIndex = baseZ
			copy.Parent = frame
			ghostBase[copy] = copy.ImageTransparency
			any = true
		end
		if any then
			frame.Parent = root
			ghost = frame
		else
			frame:Destroy()
		end
	end

	local function lockValue(t: number): number
		return lerp(lockFrom, lockTo, outCubic(seg(t, lockAt, lockDur)))
	end

	local function setLock(target: number, duration: number?)
		if duration == nil then
			lockFrom, lockTo, lockAt, lockDur = target, target, now, 1e-4
		else
			lockFrom, lockTo, lockAt, lockDur = lockValue(now), target, now, duration
		end
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) values() refills these tables (it built 11 new ones every frame: the
	-- frame, the padlock, the shard list and 8 shards); apply reads them at once and `last` (Inspect copies it) only ever holds
	-- the newest
	local frameV: { [string]: any } = {}
	local framePad: { [string]: any } = {}
	local frameShards: { { [string]: any } } = {}
	for i = 1, M.Shards do
		frameShards[i] = {}
	end

	-- every value of the frame at time t (pure)
	local function values(t: number): { [string]: any }
		local v = frameV
		v.Bob = math.sin(t * 2 * math.pi / M.BobPeriod) * M.Bob
		v.Sway = math.sin(t * 2 * math.pi / M.SwayPeriod) * M.Sway
		local sw = seg(t, swapAt, M.Swap)
		v.Swapping = swapAt > NEVER and sw < 1
		local nu = if v.Swapping then seg(sw, M.NewFrom, M.NewSpan) else 1
		v.Slide = M.SlideIn * (1 - outCubic(nu))
		v.Tilt = M.Tilt * (1 - outCubic(nu))
		v.Pop = lerp(M.PopFrom, 1, outBack(nu, M.PopBack))
		v.Alpha = seg(nu, 0, M.NewFade)
		v.Roll = v.Sway + v.Tilt
		v.GhostOut = if v.Swapping then seg(sw, 0, M.OldOut) else 1
		v.Dim = lockValue(t)
		local ua = t - unlockAt
		v.Flash = if unlockAt > NEVER and ua >= 0 and ua < M.FlashDelay + M.Flash then 1 - seg(ua, M.FlashDelay, M.Flash) else 0
		-- the padlock
		local bursting = unlockAt > NEVER and ua >= 0 and ua < M.BurstLife
		v.Bursting = bursting
		local pad = framePad
		pad.Visible, pad.Drop, pad.Alpha, pad.Scale, pad.Rotation = false, 1, 0, 1, v.Sway
		if bursting then
			local burst = seg(ua, 0, M.Burst)
			pad.Alpha = 1 - burst
			pad.Scale = 1 + burst * M.BurstGrow
			pad.Rotation = v.Sway + burst * M.BurstSpin
			pad.Visible = pad.Alpha > 0
		elseif locked and not soon then
			local la = t - lockOnAt
			pad.Drop = if lockOnAt > NEVER then outBack(seg(la, 0, M.Drop), M.DropBack) else 1
			pad.Alpha = if lockOnAt > NEVER then math.min(seg(la, 0, M.DropFade), 1) else 1
			pad.Visible = pad.Alpha > 0
		end
		v.Padlock = pad
		-- the shards
		local shardList = frameShards
		local count = 0
		for i = 1, M.Shards do
			local a = ((i - 1) / M.Shards) * math.pi * 2 + M.ShardAngle
			local u = if unlockAt > NEVER and ua >= 0 and ua < M.ShardLife then seg(ua, M.ShardDelay, M.ShardFly) else 1
			local fly = outCubic(u)
			local shard = shardList[i]
			shard.Visible = u < 1
			shard.X = math.cos(a) * M.ShardReachX * fly
			shard.Y = math.sin(a) * M.ShardReachY * fly
			shard.Rotation = u * M.ShardSpin + (i - 1) * M.ShardStep
			shard.Size = M.ShardSize * (1 - u * M.ShardShrink)
			shard.Transparency = u
			if shard.Visible then
				count += 1
			end
		end
		v.ShardList = shardList
		if calm then
			-- (Lobby Minimal W9) nothing moves unless the player did something: a short cross-fade on a swap only
			local fade = if swapAt > NEVER then seg(t, swapAt, CALM_FADE) else 1
			v.Bob, v.Sway, v.Slide, v.Tilt, v.Pop, v.Roll = 0, 0, 0, 0, 1, 0
			v.Swapping = swapAt > NEVER and fade < 1
			v.Alpha, v.GhostOut = fade, fade
			v.Flash, v.Bursting = 0, false
			pad.Visible, pad.Drop, pad.Alpha, pad.Scale, pad.Rotation = false, 1, 0, 1, 0 -- (2026-11-13, round 4 perf) refilled
			v.Padlock = pad
			for _, shard in shardList do
				shard.Visible = false
			end
			count = 0
		end
		v.Shards = count
		return v
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) what apply last wrote to this module's own frames: the root's and the
	-- live frame's Position, the StagePop scale, the padlock's and the shards' Visible (nothing else writes those: WeaponPreview
	-- sets its frame's Position once, the binders move the host). Written on a change only; transparencies and colours are
	-- still written every frame (UiScreens.Transitions writes back the transparencies it recorded when a screen fade ends)
	local drawnBob: number? = nil
	local drawnSlide: number? = nil
	local drawnPop: number? = nil
	local drawnPadlock: boolean? = nil
	local drawnShards: { boolean } = {}

	-- writes the frame (and keeps the tint on the live model)
	local function apply(v: { [string]: any })
		last = v
		if v.Bob ~= drawnBob then
			drawnBob = v.Bob
			root.Position = UDim2.fromScale(0.5, 0.5 + v.Bob / D.Y)
		end
		local dimV = 1 - M.Dark * v.Dim
		local dimColor = Color3.new(dimV, dimV, math.min(1, dimV * 1.04))
		-- the ghost
		local currentGhost = ghost
		if currentGhost ~= nil then
			if v.GhostOut >= 1 then
				destroyGhost()
			else
				local out = outCubic(v.GhostOut)
				currentGhost.Position = UDim2.fromScale(0.5 - M.SlideOut * out / D.X, 0.5)
				for object, base in ghostBase do
					(object :: any).ImageTransparency = 1 - (1 - base) * (1 - v.GhostOut)
				end
			end
		end
		-- the picture now
		local current = live
		if visual == "Model" and current ~= nil then
			if v.Slide ~= drawnSlide then
				drawnSlide = v.Slide
				current.Frame.Position = UDim2.fromScale(0.5 + v.Slide / D.X, 0.5)
			end
			local pop = livePop
			if pop ~= nil and v.Pop ~= drawnPop then
				drawnPop = v.Pop
				pop.Scale = v.Pop
			end
			local viewport = current.Viewport
			viewport.ImageTransparency = 1 - v.Alpha
			viewport.ImageColor3 = dimColor:Lerp(WHITE, v.Flash)
			viewport.Ambient = baseAmbient:Lerp(DARK_AMBIENT, v.Dim)
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the live model is looked up only when a tint is wanted or shown (an
			-- unlocked gun did two FindFirstChildOfClass a frame for nothing)
			local wantTint = v.Dim > 0.001 or v.Flash > 0.001
			local model = if wantTint or tint ~= nil then liveModel() else nil
			local needTint = model ~= nil and wantTint
			local currentTint = tint
			if currentTint ~= nil and (not needTint or currentTint.Source ~= model) then
				destroyTint()
				currentTint = nil
			end
			if needTint and currentTint == nil and model ~= nil then
				currentTint = buildTint(model, viewport, current.Frame)
				tint = currentTint
			end
			if currentTint ~= nil and model ~= nil then
				local liveCamera = viewport.CurrentCamera
				if liveCamera ~= nil then
					currentTint.Camera.CFrame = liveCamera.CFrame
					currentTint.Camera.FieldOfView = liveCamera.FieldOfView
				end
				currentTint.Model:PivotTo(model:GetPivot())
				-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the grey copy's part colours change only with the flash (this
				-- private copy has no other writer): rewritten when v.Flash moved, not every frame
				if currentTint.Flash ~= v.Flash then
					currentTint.Flash = v.Flash
					for _, entry in currentTint.Parts do
						entry.Part.Color = entry.Grey:Lerp(WHITE, v.Flash)
					end
				end
				currentTint.Viewport.Ambient = baseAmbient:Lerp(WHITE, v.Flash)
				currentTint.Viewport.ImageColor3 = dimColor:Lerp(WHITE, v.Flash)
				currentTint.Viewport.ImageTransparency = 1 - math.max(M.Grey * v.Dim, M.FlashStrength * v.Flash) * v.Alpha
			end
		else
			destroyTint()
		end
		if visual == "Icon" then
			icon.Position = UDim2.fromScale(0.5 + v.Slide / D.X, LoadoutStage.IconCenter)
			icon.Rotation = v.Roll
			iconPop.Scale = v.Pop
			icon.ImageTransparency = 1 - v.Alpha
			icon.ImageColor3 = dimColor
		end
		-- the padlock
		local pad = v.Padlock
		if pad.Visible ~= drawnPadlock then
			drawnPadlock = pad.Visible
			padlock.Visible = pad.Visible
		end
		if pad.Visible then
			padlock.Position = UDim2.fromScale(0.5, 0.5 - (1 - pad.Drop) * M.DropHeight / D.Y)
			padlock.Rotation = pad.Rotation
			padlockScale.Scale = pad.Scale
			local art = lockArt
			if art ~= nil then
				art.ImageTransparency = 1 - pad.Alpha
			end
			for part, base in lockParts do
				part.BackgroundTransparency = 1 - pad.Alpha * (1 - base)
			end
		end
		-- the shards
		for i, shard in shards do
			local s = v.ShardList[i]
			if drawnShards[i] ~= s.Visible then
				drawnShards[i] = s.Visible
				shard.Visible = s.Visible
			end
			if s.Visible then
				shard.Position = UDim2.fromScale(0.5 + s.X / D.X, 0.5 + s.Y / D.Y)
				shard.Rotation = s.Rotation
				shard.Size = UDim2.fromScale(s.Size / D.X, s.Size / D.Y)
				shard.BackgroundTransparency = s.Transparency
			end
		end
	end

	local self = {} :: Stage
	self.Host = host
	self.Root = root
	self.Preview = nil

	function self.Show(_self: Stage, newItem: string?, newSkin: string?, state: State?, how: string?)
		if destroyed then
			return
		end
		local s: State = state or {}
		local newKind = s.Kind or "Gun"
		local newSoon = s.Soon == true or newKind == "Soon"
		local newLocked = s.Locked == true and not newSoon
		local same = newItem == itemId and newSkin == skinId
		if same and newLocked == locked and newSoon == soon and newKind == kind then
			return
		end
		local instant = how == "Instant" or (itemId == nil and visual == "None")
		if not same then
			if instant then
				destroyGhost()
				swapAt = NEVER
			else
				makeGhost()
				swapAt = now
			end
			-- the new picture
			local image = iconOf(newItem)
			local hasModel = newItem ~= nil and WeaponModels.source(newItem) ~= nil
			local useIcon = newKind == "Ability" or newKind == "Soon" or not hasModel
			if newItem ~= nil and not useIcon then
				visual = "Model"
				icon.Visible = false
				destroyTint()
				local preview = ensureLive()
				preview:SetItem(newItem, newSkin)
				preview:SetVisible(true)
			else
				visual = if newItem ~= nil and image ~= nil then "Icon" else "None"
				local current = live
				if current ~= nil then
					destroyTint()
					current:SetItem(nil, nil)
					current:SetVisible(false)
				end
				icon.Image = image or ""
				icon.Visible = visual == "Icon"
			end
			clearedAt = NEVER
		end
		self.Preview = if visual == "Model" then live else nil
		-- the lock
		local target = if newLocked then 1 elseif newSoon then M.SoonDim else 0
		if instant then
			setLock(target, nil)
			unlockAt = NEVER -- Instant settles everything: no burst, shards or flash left over
		elseif target ~= lockTo then
			setLock(target, M.Dim)
		end
		if newLocked and (not same or not locked) then
			lockOnAt = if instant then NEVER else now
		end
		if same and locked and not newLocked then
			clearedAt = now
		end
		itemId, skinId, kind, locked, soon = newItem, newSkin, newKind, newLocked, newSoon
		apply(values(now))
	end

	function self.Unlock(_self: Stage): boolean
		if destroyed then
			return false
		end
		local late = clearedAt > NEVER and now - clearedAt <= M.Late
		if not locked and not late then
			return false
		end
		locked = false
		clearedAt = NEVER
		unlockAt = now
		setLock(if soon then M.SoonDim else 0, M.UnlockDim)
		apply(values(now))
		return true
	end

	function self.Step(_self: Stage, dt: number)
		if destroyed then
			return
		end
		now += math.max(dt, 0)
		local v = values(now)
		roll = v.Roll
		local current = live
		if visual == "Model" and current ~= nil then
			current:Step(math.max(dt, 0))
			-- the 2D sway + the swap tilt: roll the model about the camera's view axis (clockwise for +)
			-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) looked up only when there is a roll to apply (Calm: never)
			if roll ~= 0 then
				local model = liveModel()
				local camera = current.Viewport.CurrentCamera
				if model ~= nil and camera ~= nil then
					model:PivotTo(CFrame.fromAxisAngle(camera.CFrame.LookVector, math.rad(roll)) * model:GetPivot())
				end
			end
		end
		apply(v)
	end

	function self.SetFrame(_self: Stage, rect: { Position: UDim2?, Size: UDim2? })
		if rect.Position ~= nil then
			host.Position = rect.Position
		end
		if rect.Size ~= nil then
			host.Size = rect.Size
		end
	end

	function self.GetPreview(_self: Stage): WeaponPreview.Preview?
		return live
	end

	function self.Inspect(_self: Stage): { [string]: any }
		local v = last
		local model = liveModel()
		local pad = v.Padlock or {}
		return {
			ItemId = itemId,
			SkinId = skinId,
			Kind = kind,
			Visual = visual,
			Locked = locked,
			Soon = soon,
			Swapping = v.Swapping == true,
			Dim = v.Dim or 0,
			Flash = v.Flash or 0,
			Padlock = { Visible = pad.Visible == true, Drop = pad.Drop, Alpha = pad.Alpha, Scale = pad.Scale, Rotation = pad.Rotation },
			Bursting = v.Bursting == true,
			Shards = v.Shards or 0,
			Bob = v.Bob or 0,
			Sway = v.Sway or 0,
			Tilt = v.Tilt or 0,
			Roll = v.Roll or 0,
			Slide = v.Slide or 0,
			Pop = v.Pop or 1,
			Alpha = v.Alpha or 1,
			Ghost = ghost ~= nil,
			Tint = tint ~= nil,
			HasModel = visual == "Model" and model ~= nil,
			Look = if visual == "Model" and model ~= nil then SkinLook.current(model) else nil,
			Icon = if visual == "Icon" then icon.Image else nil,
			PlaceholderLock = lockArt == nil,
			Now = now,
		}
	end

	function self.Destroy(_self: Stage)
		if destroyed then
			return
		end
		destroyed = true
		destroyGhost()
		destroyTint()
		local current = live
		if current ~= nil then
			current:Destroy()
			live = nil
		end
		self.Preview = nil
		root:Destroy()
	end

	apply(values(now))
	return self
end

--[[
	The card's small picture: a static WeaponModels.icon render for a gun / the grenade, the 2D art for abilities
	(Soon dimmed). Same item again = nothing redone (WeaponModels.icon keys its render).
]]
function LoadoutStage.picture(host: GuiObject, itemId: string?, skinId: string?): Picture
	local art: ImageLabel? = nil
	local shownItem: string? = nil
	local shownSkin: string? = nil
	local shownVisual = "None"
	local destroyed = false

	local function dropArt()
		local current = art
		if current ~= nil then
			current:Destroy()
			art = nil
		end
	end

	local self = {} :: Picture

	function self.Set(_self: Picture, newItem: string?, newSkin: string?)
		if destroyed then
			return
		end
		shownItem, shownSkin = newItem, newSkin
		local image = if newItem ~= nil then (LoadoutStage.Icons :: { [string]: string })[newItem] else nil
		if newItem ~= nil and image ~= nil and WeaponModels.source(newItem) == nil then
			WeaponModels.icon(host, nil)
			local current = art
			if current == nil then
				local made = make("ImageLabel", "StagePicture", host, host.ZIndex + 1) :: ImageLabel
				made.Size = UDim2.fromScale(LoadoutStage.PictureIconSize, LoadoutStage.PictureIconSize)
				made.ScaleType = Enum.ScaleType.Fit
				current = made
				art = made
			end
			local label = current :: ImageLabel
			label.Image = image
			label.ImageColor3 = if (LoadoutStage.SoonIds :: { [string]: boolean })[newItem] then SOON_PICTURE else WHITE
			shownVisual = "Icon"
		else
			dropArt()
			local viewport = WeaponModels.icon(host, newItem, newSkin, LoadoutStage.PictureTilt)
			shownVisual = if viewport ~= nil then "Model" else "None"
		end
	end

	function self.Inspect(_self: Picture): { [string]: any }
		local current = art
		return {
			ItemId = shownItem,
			SkinId = shownSkin,
			Visual = shownVisual,
			Icon = if current ~= nil then current.Image else nil,
		}
	end

	function self.Destroy(_self: Picture)
		if destroyed then
			return
		end
		destroyed = true
		dropArt()
		WeaponModels.icon(host, nil)
	end

	self:Set(itemId, skinId)
	return self
end

return LoadoutStage
