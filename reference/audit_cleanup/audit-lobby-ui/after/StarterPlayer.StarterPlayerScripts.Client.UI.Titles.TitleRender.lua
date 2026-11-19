--!strict
--[[
	TitleRender — one rendered title (titles build, helper B1, 2026-10-12; CONTRACT §3 "Render API").
	Owns a root Frame centred in `parent` (UNIT x UNIT px, transparent; everything is positioned around its centre in
	title px), a TitlePainter for the effects and a TitleText for the name, and drives the look module
	Looks.<titleId> (unknown ids fall back to a plain white name with a dark outline).

	  TitleRender.new(parent, titleId, displayName, { Size, Surface = "Overhead" | "Row" | "Preview", Ink?, Seed? })
	  Render:Step(t, dt, lod)    t = s since equip (< 0 hides); lod "Full" | "Lite" (name + motion, no painter) | "Off"
	  Render:SetCam(cam)         HoloFoil: the viewer's camera turn, -1..1
	  Render:SetWorld(world?)    { HeadTop: Attachment?, Root: BasePart? } for Rig hooks (Overhead, Full LOD only)
	  Render:SetInk(ink?)        team ink changed (extra)
	  Render.Width / .Height     laid-out name size in px (after Ready); .Ready; .LookId; .Root
	  Render:Destroy()
	  TitleRender.Bounds(titleId) -> (w, h)   billboard room a look needs at Size 1
	  TitleRender.Look(titleId) -> Look       the look module (or the fallback)
	  TitleRender.Measure(titleId, name, size) -> (w, h)   the name size at `size` before mounting (yields once)
	The parent should live in a ZIndexBehavior.Sibling LayerCollector (every game ScreenGui is). Effects use
	ZIndex = round(z * 10) inside the root; the name frame is ZIndex 100 (z 10).
]]

local TitleMath = require(script.Parent.TitleMath)
local TitlePainter = require(script.Parent.TitlePainter)
local TitleShapes = require(script.Parent.TitleShapes)
local TitleText = require(script.Parent.TitleText)

local TitleRender = {}
TitleRender.__index = TitleRender

export type Surface = "Overhead" | "Row" | "Preview"
export type Lod = "Full" | "Lite" | "Off"
export type Options = { Size: number, Surface: Surface?, Ink: Color3?, Seed: number? }
export type World = { HeadTop: Attachment?, Root: BasePart? }

export type S = {
	size: number,
	ink: Color3,
	row: boolean,
	surface: string,
	world: World?,
	cam: number,
	name: string,
	seed: number,
	t: number,
	dt: number,
}
export type Ctx = {
	P: TitlePainter.Painter,
	Name: any, -- TitleText
	S: S,
	State: { [any]: any },
	M: typeof(TitleMath),
	Sh: typeof(TitleShapes),
	Lite: boolean,
	Look: Look,
}
export type Look = {
	Id: string,
	Font: Font,
	SizeClass: string?,
	TextScale: number?,
	Tracking: number?,
	PerLetter: boolean?,
	Bounds: { number }?,
	Build: ((Ctx) -> ())?,
	Draw: ((Ctx, number) -> ())?,
	Rig: ((Ctx, World) -> (() -> ())?)?,
}

local DEFAULT_INK = TitleMath.hex("#2f5bff")
local BOUNDS = {
	Standard = { 10, 4.375 }, -- 320 x 140 px at Size 32
	Showcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32
}

-- (2026-11-13, round 4 perf, audit client_ui_meta#21) two LOOK switches for slow devices, both OFF = today's look:
--   LiteSimple     at Lite LOD (graphics 1-3; overhead titles past the Full slots / range) the name shows as its
--                  outline + fill word labels only: no glow / shadow / split / shine copies, no per-letter motion
--                  (a 20-letter Inferno: ~100 labels + 80 strokes shown -> 2 labels + 1 stroke)
--   RowWordLabels  TAB-row titles use word labels: no per-letter motion (Inferno / Glitch lose their tracking)
TitleRender.LiteSimple = false
TitleRender.RowWordLabels = false

-- Plain white name, dark outline (unknown or broken looks).
local FALLBACK: Look = {
	Id = "Fallback",
	Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,
	Build = function(ctx: Ctx)
		local size = ctx.S.size
		ctx.Name:SetFill(Color3.new(1, 1, 1))
		ctx.Name:SetStroke(size * 0.08, TitleMath.hex("#16142a"))
		ctx.Name:SetShadow(0, size * 0.06, TitleMath.hex("#0b0a18"), 0.55)
	end,
	Draw = function(ctx: Ctx, t: number)
		ctx.Name:SetTransform(0, 0, 1, 0, TitleMath.clamp01(t / 0.12))
	end,
}
TitleRender.Fallback = FALLBACK

local looksCache: { [string]: Look | false } = {}

local function isLook(value: any): boolean
	return type(value) == "table" and typeof(value.Font) == "Font"
end

function TitleRender.Look(titleId: string): Look
	local cached = looksCache[titleId]
	if cached then
		return cached
	elseif cached == false then
		return FALLBACK
	end
	local folder = script.Parent:FindFirstChild("Looks")
	local module = folder and type(titleId) == "string" and titleId ~= "" and folder:FindFirstChild(titleId)
	if module and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		if ok and isLook(value) then
			looksCache[titleId] = value :: Look
			return value :: Look
		end
		warn("[Titles] look failed to load: " .. titleId .. " " .. tostring(value))
	end
	looksCache[titleId] = false
	return FALLBACK
end

function TitleRender.Bounds(titleId: string): (number, number)
	local look = TitleRender.Look(titleId)
	if look.Bounds then
		return look.Bounds[1], look.Bounds[2]
	end
	local b = BOUNDS[look.SizeClass or "Standard"] or BOUNDS.Standard
	return b[1], b[2]
end

-- The laid-out name size (px) a title would have at `size`, without building it (yields for the text layout;
-- cached afterwards). Lets a TAB row pick a Size that fits its cell before mounting.
function TitleRender.Measure(titleId: string, displayName: string, size: number): (number, number)
	local look = TitleRender.Look(titleId)
	local em = TitleText.EmFactor(look.Font)
	local textPx = math.max(1, size) * (look.TextScale or 1) * em
	local textSize = math.clamp(math.floor(textPx + 0.5), 1, 100)
	local k = textPx / textSize
	local tracking = (look.Tracking or 0) * size / 32 / k
	local layout = TitleText.Measure(displayName, look.Font, textSize, tracking)
	return layout.Width * k, textSize * k
end

-- (coordinator, 2026-10-12) A look that draws outside the name's width (the Developer badge) can declare
-- ExtraWidth = function(size) -> px; it is added to Width so a TAB row fits the whole group, not just the name.
local function syncSize(self: any)
	local ctx = self._ctx
	if ctx and ctx.Name.Ready then
		local extra = 0
		local hook = self._look and (self._look :: any).ExtraWidth
		if type(hook) == "function" then
			local ok, value = pcall(hook, ctx.S.size)
			if ok and type(value) == "number" and value > 0 then
				extra = value
			end
		end
		self.Width = ctx.Name.Width + extra
		self.Height = ctx.Name.Height
	end
end

function TitleRender.new(parent: GuiObject | LayerCollector, titleId: string, displayName: string, opts: Options)
	local look = TitleRender.Look(titleId)
	local size = math.max(1, opts.Size or 32)
	local surface = opts.Surface or "Overhead"

	local root = Instance.new("Frame")
	root.Name = "Title"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(TitlePainter.UNIT, TitlePainter.UNIT)
	root.ClipsDescendants = false
	root.Active = false
	root.Visible = false
	root.Parent = parent

	-- TextSize is the font's line height: size (an em, like the preview's canvas px) x the font's em factor
	local em = TitleText.EmFactor(look.Font)
	local textPx = size * (look.TextScale or 1) * em
	local textSize = math.clamp(math.floor(textPx + 0.5), 1, 100)

	local self = setmetatable({
		Root = root,
		LookId = look.Id,
		TitleId = titleId,
		Surface = surface,
		Ready = false,
		Width = 0,
		Height = 0,
		_look = look,
		_ctx = (nil :: any) :: Ctx,
		_built = false,
		_dead = false,
		_shown = false,
		_rigCleanup = nil :: (() -> ())?,
		_rigOn = false,
		_lod = "Off" :: Lod,
		_errored = false,
	}, TitleRender)

	local painter = TitlePainter.new(root)
	local name = TitleText.new(root, displayName, {
		Font = look.Font,
		TextSize = textSize,
		Scale = textPx / textSize,
		Tracking = (look.Tracking or 0) * size / 32 * (textSize / textPx),
		PerLetter = look.PerLetter == true,
		ZIndex = 100,
		Em = em,
		YShift = -TitleText.BaselineShift(look.Font) * size * (look.TextScale or 1),
		ShiftEm = TitleText.BaselineShift(look.Font),
		OnReady = function()
			if self._dead then
				return
			end
			self.Ready = true
			syncSize(self)
		end,
	})
	local S: S = {
		size = size,
		ink = opts.Ink or DEFAULT_INK,
		row = surface == "Row",
		surface = surface,
		world = nil,
		cam = 0,
		name = displayName,
		seed = opts.Seed or 0,
		t = 0,
		dt = 0,
	}
	self._ctx = {
		P = painter,
		Name = name,
		S = S,
		State = {},
		M = TitleMath,
		Sh = TitleShapes,
		Lite = false,
		Look = look,
	}
	if name.Ready then
		self.Ready = true
	end
	syncSize(self)
	-- (2026-11-12, audit client_ui_meta#29) the root going takes the render (and its rig on the character) with it, also
	-- for a caller that just stops stepping it
	root.Destroying:Connect(function()
		(TitleRender :: any).Destroy(self)
	end)
	return self
end

export type Render = typeof(TitleRender.new(Instance.new("Frame"), "", "", { Size = 32 }))

local function runBuild(self: Render)
	self._built = true
	local look = self._look
	local ctx = self._ctx
	-- defaults every look starts from: white fill, no stroke / glow / shadow / shine, resting transform
	ctx.Name:SetTransform(0, 0, 1, 0, 1)
	if look.Build then
		local ok, err = pcall(look.Build, ctx)
		if not ok then
			warn("[Titles] " .. look.Id .. ".Build failed: " .. tostring(err))
			self._errored = true
		end
	end
end

local function updateRig(self: Render, wantOn: boolean)
	local look = self._look
	if wantOn == self._rigOn then
		return
	end
	if self._rigCleanup then
		local cleanup = self._rigCleanup
		self._rigCleanup = nil
		pcall(cleanup)
	end
	self._rigOn = false
	local world = self._ctx.S.world
	if wantOn and look.Rig and world then
		local ok, cleanup = pcall(look.Rig :: any, self._ctx, world)
		self._rigOn = true
		if ok and type(cleanup) == "function" then
			self._rigCleanup = cleanup
		elseif not ok then
			warn("[Titles] " .. look.Id .. ".Rig failed: " .. tostring(cleanup))
		end
	end
end

function TitleRender.Step(self: Render, t: number, dt: number, lod: Lod)
	if self._dead then
		return
	end
	local name = self._ctx.Name
	local show = lod ~= "Off" and t >= 0 and name.Ready
	if show ~= self._shown then
		self._shown = show
		self.Root.Visible = show
	end
	self._lod = lod
	updateRig(self, show and lod == "Full" and self.Surface == "Overhead" and self._ctx.S.world ~= nil)
	if not show then
		return
	end
	if not self.Ready then
		self.Ready = true
	end
	if self.Width == 0 then
		syncSize(self)
	end
	if not self._built then
		runBuild(self)
	end
	local ctx = self._ctx
	ctx.S.t = t
	ctx.S.dt = dt
	ctx.Lite = lod ~= "Full"
	-- (2026-11-13, round 4 perf, audit client_ui_meta#21) the look switches above (both off: the name flags stay false)
	local simple = ctx.Lite and TitleRender.LiteSimple == true
	name.Plain = simple
	name.WordsOnly = simple or (ctx.S.row and TitleRender.RowWordLabels == true)
	local painter = ctx.P
	painter:Begin(lod == "Full")
	local look = if self._errored then FALLBACK else self._look
	if look.Draw then
		local ok, err = pcall(look.Draw :: any, ctx, t)
		if not ok and not self._errored then
			self._errored = true
			warn("[Titles] " .. self._look.Id .. ".Draw failed: " .. tostring(err))
			if FALLBACK.Build then
				FALLBACK.Build(ctx)
			end
		end
	end
	painter:End()
	name:Flush()
end

function TitleRender.SetCam(self: Render, cam: number)
	self._ctx.S.cam = math.clamp(cam, -1, 1)
end

function TitleRender.SetInk(self: Render, ink: Color3?)
	self._ctx.S.ink = ink or DEFAULT_INK
end

function TitleRender.SetWorld(self: Render, world: World?)
	local S = self._ctx.S
	if S.world == world then
		return
	end
	-- a new world rebuilds the rig on the next Full step
	updateRig(self, false)
	S.world = world
end

-- Pooled objects (painter pools + name labels), for budgets and specs.
function TitleRender.Stats(
	self: Render
): { Painter: number, PainterVisible: number, Name: number, Total: number, GuiObjects: number }
	local p = self._ctx.P:Stats()
	local n = self._ctx.Name:InstanceCount()
	local gui = 0
	for _, d in self.Root:GetDescendants() do
		if d:IsA("GuiObject") then
			gui += 1
		end
	end
	return { Painter = p.Created, PainterVisible = p.Visible, Name = n, Total = #self.Root:GetDescendants(), GuiObjects = gui }
end

function TitleRender.Destroy(self: Render)
	if self._dead then
		return
	end
	updateRig(self, false)
	self._dead = true
	self.Ready = false
	self._ctx.P:Destroy()
	self._ctx.Name:Destroy()
	self.Root:Destroy()
	table.clear(self._ctx.State)
end

return TitleRender
