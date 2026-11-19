--!strict
--[[
	TitleController.TitleMount — one rendered title on one surface (titles build, helper B2, 2026-10-12;
	reference/titles/build/CONTRACT.md §3 and §5). It wraps B1's renderer (Client.UI.Titles.TitleRender, passed in
	as `Render`, so specs can hand in a stub) in the frame that surface needs, and steps it at most Rate times a second.

	  TitleMount.row(Render, cell, titleId, name, ink?, lod?) -> Handle?
	      A "Row" render in a TAB row's name cell (Row.Bar.Player). It sits on the cell's left edge like the plain name,
	      at TextSize RowSize for the cell's design height (CellDesignHeight). A UIScale ("Fit") follows the cell's
	      size on screen and shrinks a long name to the cell's width. Its effects are descendants of the row's Bar,
	      which clips them.
	  TitleMount.overhead(Render, parent?, titleId, name, ink?, sizeClass?, shell?) -> Handle?
	      An "Overhead" render on a BillboardGui (CONTRACT §5, changed 2026-10-12 by the user's requests): sized in STUDS
	      (box px / PxPerStud) so it stays pinned above the head when the camera zooms, a Zoom UIScale on Body follows
	      its on-screen size; StudsOffsetWorldSpace = Lift above the head part's top; SizeOffset puts the name's centre
	      NameRise design px above that. Box = TitleRender.Bounds(id) x OverheadSize px (Standard 320x140 / Showcase 440x220),
	      AlwaysOnTop false (walls hide it), MaxDistance 120. `shell` = a released billboard to reuse (the pool).
	      It stays disabled until SetAdornee + SetShown(true).

	Handle:
	  :SetShown(shown)   rows: animate or hold still (the row itself stays visible: the board's fade hides it);
	                     overhead: the billboard on or off (turning off steps the render once at "Off": it hides
	                     and drops its 3-D Rig; an off title is not stepped again)
	  :SetLod("Full" | "Lite" | "Off")   :SetAdornee(attachment?)   :SetWorld(world?)   (overhead: the Rig hooks)
	  :SetCam(cam?)      a fixed camera turn (-1..1); nil = automatic: overhead from the camera around the wearer's
	                     head (Holo Foil), rows a slow sweep (the preview's 0.15 per second)
	  :Step(dt)          t += dt; draws at most Rate times a second (the first step draws at once)
	  :Restart()         t back to 0 (the equip intro again: a new title, a respawn)
	  :Fit()             rows: fit the cell again (Step does it when the cell's size changes)
	  :Release() -> BillboardGui?   overhead: the render goes, the empty billboard comes back for the pool
	  :Inspect()   :Destroy()   (both idempotent; the parents may be gone already)
	Nothing yields. No per-frame Instance creation (the render pools its own objects).
]]

local Workspace = game:GetService("Workspace")

export type Lod = "Full" | "Lite" | "Off"
export type World = { HeadTop: Attachment?, Root: BasePart? }

local TitleMount = {}

TitleMount.Rate = 30 -- draws per second at most (CONTRACT §5: effects at <= 30 Hz)
TitleMount.OverheadSize = 32 -- the name's TextSize over a head (CONTRACT §3)
TitleMount.RowSize = 27 -- the name's TextSize in a row cell at its design height (the preview: 30 in a 56 px row)
TitleMount.CellDesignHeight = 40 -- Row.Bar.Player's design height (230 x 40 px at 1080p)
TitleMount.Lift = 0.65 -- studs above the top of the head part (2026-10-12 user: "right above the head", then "up more"; was 1.05 above HeadTop)
TitleMount.NameRise = 22 -- design px from that point up to the name's centre (the name's bottom edge sits at about Lift)
-- (2026-10-12 user: "stay in 1 spot when zooming") Overhead billboards are sized in STUDS, not pixels, so the title stays
-- pinned above the head and scales with the character as the camera zooms. The render keeps drawing in design px
-- (OverheadSize 32) inside a Body frame of box px, and a UIScale ("Zoom") follows the billboard's on-screen size.
TitleMount.PxPerStud = 45 -- design px per stud: the name (TextSize 32, ~39 px line) is ~0.87 studs tall over a 1.06 stud head
TitleMount.MaxDistance = 120
TitleMount.StandardBox = Vector2.new(320, 140)
TitleMount.ShowcaseBox = Vector2.new(440, 220)
TitleMount.RowSweep = 0.15 -- rows' automatic camera turn per second (Holo Foil), back and forth within -1..1

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Titles] " .. message)
end

type Fields = {
	Kind: "Row" | "Overhead",
	TitleId: string,
	Name: string,
	Ink: Color3?,
	Root: Instance, -- the row's mount Frame / the BillboardGui
	Container: GuiObject, -- the render's parent
	Cell: GuiObject?, -- rows: the name cell
	Scale: UIScale?, -- rows: the fit
	Render: any,
	T: number,
	Acc: number,
	Shown: boolean,
	Lod: Lod,
	Adornee: Attachment?,
	Cam: number?, -- a fixed camera turn (nil = automatic)
	LastCam: number,
	WorldHead: Attachment?,
	WorldRoot: BasePart?,
	HasWorld: boolean,
	FitKey: Vector2?, -- the cell size the fit was made for (rows)
	Zoom: UIScale?, -- overhead: follows the studs-sized billboard's on-screen height
	Box: Vector2?, -- overhead: the design box in px
	FitReady: boolean,
	Destroyed: boolean,
	OnDestroy: ((handle: any) -> ())?,
}

local Handle = {}
Handle.__index = Handle

export type Handle = typeof(setmetatable({} :: Fields, Handle))

local function newHandle(fields: Fields): Handle
	return setmetatable(fields, Handle)
end

-- `Render.new` guarded: a failing renderer is a bug worth one warning, never a broken screen.
local function build(Render: any, parent: GuiObject, titleId: string, name: string, opts: { [string]: any }): any
	if type(Render) ~= "table" or type(Render.new) ~= "function" then
		return nil
	end
	local ok, result = pcall(Render.new, parent, titleId, name, opts)
	if not ok then
		warnOnce("new:" .. titleId .. ":" .. tostring(opts.Surface), string.format("TitleRender.new(%s, %s) failed: %s", titleId, tostring(opts.Surface), tostring(result)))
		return nil
	end
	return result -- nil: the renderer declined (the plain name stays)
end

-- The billboard room a look needs, in px: TitleRender.Bounds(id) x OverheadSize, else by size class.
function TitleMount.box(Render: any, titleId: string, sizeClass: string?): Vector2
	if type(Render) == "table" and type(Render.Bounds) == "function" then
		local ok, w, h = pcall(Render.Bounds, titleId)
		if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 and w == w and h == h then
			return Vector2.new(math.ceil(w * TitleMount.OverheadSize), math.ceil(h * TitleMount.OverheadSize))
		end
	end
	return if sizeClass == "Showcase" then TitleMount.ShowcaseBox else TitleMount.StandardBox
end

local function transparentFrame(name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Selectable = false
	return frame
end

function TitleMount.row(Render: any, cell: GuiObject, titleId: string, name: string, ink: Color3?, lod: Lod?): Handle?
	if cell == nil then
		return nil
	end
	local mount = transparentFrame("TitleRow")
	mount.AnchorPoint = Vector2.new(0, 0.5)
	mount.Position = UDim2.fromScale(0, 0.5)
	mount.Size = UDim2.fromOffset(230, TitleMount.CellDesignHeight)
	mount.ZIndex = 2
	mount.ClipsDescendants = false
	local scale = Instance.new("UIScale")
	scale.Name = "Fit"
	scale.Scale = 1
	scale.Parent = mount
	mount.Parent = cell
	local render = build(Render, mount, titleId, name, { Size = TitleMount.RowSize, Surface = "Row", Ink = ink })
	if render == nil then
		mount:Destroy()
		return nil
	end
	local handle = newHandle({
		Kind = "Row",
		TitleId = titleId,
		Name = name,
		Ink = ink,
		Root = mount,
		Container = mount,
		Cell = cell,
		Scale = scale,
		Zoom = nil,
		Box = nil,
		Render = render,
		T = 0,
		Acc = math.huge,
		Shown = false,
		Lod = lod or "Full",
		Adornee = nil,
		Cam = nil,
		LastCam = math.huge,
		WorldHead = nil,
		WorldRoot = nil,
		HasWorld = false,
		FitKey = nil,
		FitReady = false,
		Destroyed = false,
		OnDestroy = nil,
	})
	handle:Fit()
	return handle
end

local function newShell(): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Title"
	gui.Archivable = false
	gui.SizeOffset = Vector2.new(0, 0.5) -- replaced per box in TitleMount.overhead: the name's centre NameRise px above the anchor
	gui.StudsOffsetWorldSpace = Vector3.new(0, TitleMount.Lift, 0)
	gui.AlwaysOnTop = false -- walls hide titles
	gui.MaxDistance = TitleMount.MaxDistance
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.Active = false
	gui.Enabled = false
	local container = transparentFrame("Body")
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, 0.5)
	container.Size = UDim2.fromScale(1, 1)
	container.Parent = gui
	return gui
end

-- The Body frame at the box's design px, centred, with its Zoom UIScale (made once; Release keeps neither child).
local function zoomOf(container: GuiObject, box: Vector2): UIScale
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, 0.5)
	container.Size = UDim2.fromOffset(box.X, box.Y)
	local zoom = container:FindFirstChild("Zoom")
	if zoom == nil or not zoom:IsA("UIScale") then
		local made = Instance.new("UIScale")
		made.Name = "Zoom"
		made.Scale = 1
		made.Parent = container
		return made
	end
	return zoom :: UIScale
end

function TitleMount.overhead(Render: any, parent: Instance?, titleId: string, name: string, ink: Color3?, sizeClass: string?, shell: BillboardGui?): Handle?
	local gui = if shell ~= nil and shell.Parent ~= nil then shell else newShell()
	local container = gui:FindFirstChild("Body")
	if container == nil or not container:IsA("GuiObject") then
		local made = transparentFrame("Body")
		made.Size = UDim2.fromScale(1, 1)
		made.Parent = gui
		container = made
	end
	local box = TitleMount.box(Render, titleId, sizeClass)
	gui.Size = UDim2.fromScale(box.X / TitleMount.PxPerStud, box.Y / TitleMount.PxPerStud) -- studs: pinned in the world
	gui.SizeOffset = Vector2.new(0, TitleMount.NameRise / math.max(1, box.Y)) -- the box is centred on the name
	local zoom = zoomOf(container :: GuiObject, box)
	gui.Enabled = false
	gui.Adornee = nil
	if gui.Parent ~= parent and parent ~= nil then
		gui.Parent = parent
	end
	local render = build(Render, container :: GuiObject, titleId, name, { Size = TitleMount.OverheadSize, Surface = "Overhead", Ink = ink })
	if render == nil then
		if gui ~= shell then
			gui:Destroy()
		end
		return nil
	end
	return newHandle({
		Kind = "Overhead",
		TitleId = titleId,
		Name = name,
		Ink = ink,
		Root = gui,
		Container = container :: GuiObject,
		Cell = nil,
		Scale = nil,
		Zoom = zoom,
		Box = box,
		Render = render,
		T = 0,
		Acc = math.huge,
		Shown = false,
		Lod = "Full",
		Adornee = nil,
		Cam = nil,
		LastCam = math.huge,
		WorldHead = nil,
		WorldRoot = nil,
		HasWorld = false,
		FitKey = nil,
		FitReady = false,
		Destroyed = false,
		OnDestroy = nil,
	})
end

local function call(self: Handle, method: string, ...: any)
	local render = self.Render
	if render == nil then
		return
	end
	local fn = render[method]
	if type(fn) ~= "function" then
		return
	end
	local ok, err = pcall(fn, render, ...)
	if not ok then
		warnOnce(method .. ":" .. self.TitleId .. ":" .. self.Kind, string.format("Render:%s failed for %s (%s): %s", method, self.TitleId, self.Kind, tostring(err)))
	end
end

local function billboard(self: Handle): BillboardGui?
	local root = self.Root
	return if self.Kind == "Overhead" and root:IsA("BillboardGui") then root else nil
end

local function syncEnabled(self: Handle)
	local gui = billboard(self)
	if gui == nil then
		return
	end
	local enabled = self.Shown and self.Lod ~= "Off" and self.Adornee ~= nil and not self.Destroyed
	if gui.Enabled ~= enabled then
		gui.Enabled = enabled
		if not enabled and not self.Destroyed then
			call(self, "Step", self.T, 0, "Off") -- the render hides, and its 3-D Rig goes with the billboard
		end
	end
end

function Handle.SetShown(self: Handle, shown: boolean)
	if self.Destroyed or self.Shown == shown then
		return
	end
	self.Shown = shown
	if shown then
		self.Acc = math.huge -- draw on the next step
		if self.Kind == "Row" then
			self:Fit()
		end
	end
	syncEnabled(self)
end

function Handle.SetLod(self: Handle, lod: Lod)
	if self.Destroyed or self.Lod == lod then
		return
	end
	self.Lod = lod
	self.Acc = math.huge
	syncEnabled(self)
end

function Handle.SetAdornee(self: Handle, attachment: Attachment?)
	if self.Destroyed then
		return
	end
	self.Adornee = attachment
	local gui = billboard(self)
	if gui ~= nil and gui.Adornee ~= attachment then
		gui.Adornee = attachment
	end
	if gui ~= nil then
		-- (2026-10-12) Right above the head: HeadTop / SquidTop is lifted over hair and hats; measure from the top of
		-- the part it sits on instead (+ Lift), as the user's reference shows.
		local drop = 0
		local part = if attachment ~= nil then attachment.Parent else nil
		if attachment ~= nil and part ~= nil and part:IsA("BasePart") then
			drop = math.max(0, attachment.Position.Y - part.Size.Y / 2)
		end
		local offset = Vector3.new(0, TitleMount.Lift - drop, 0)
		if gui.StudsOffsetWorldSpace ~= offset then
			gui.StudsOffsetWorldSpace = offset
		end
	end
	syncEnabled(self)
end

-- The 3-D Rig hooks' anchors (overhead, Full only; nil = none). Passed on only when they change.
function Handle.SetWorld(self: Handle, world: World?)
	if self.Destroyed or self.Kind ~= "Overhead" then
		return
	end
	local head = if world ~= nil then world.HeadTop else nil
	local root = if world ~= nil then world.Root else nil
	local has = world ~= nil
	if has == self.HasWorld and head == self.WorldHead and root == self.WorldRoot then
		return
	end
	self.HasWorld = has
	self.WorldHead = head
	self.WorldRoot = root
	call(self, "SetWorld", if has then { HeadTop = head, Root = root } else nil)
end

function Handle.SetCam(self: Handle, cam: number?)
	self.Cam = cam
end

function Handle.Restart(self: Handle)
	self.T = 0
	self.Acc = math.huge
end

-- Rows: the mount on the cell's left edge, as tall as the cell on screen, a long name shrunk to the cell's width.
function Handle.Fit(self: Handle)
	local cell = self.Cell
	local scale = self.Scale
	local mount = self.Root
	if self.Destroyed or self.Kind ~= "Row" or cell == nil or scale == nil or not mount:IsA("GuiObject") then
		return
	end
	local size = cell.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return -- not laid out (a hidden or detached screen): try again later
	end
	local render = self.Render
	local width: number? = nil
	if render ~= nil and render.Ready == true and type(render.Width) == "number" and render.Width > 0 then
		width = render.Width
	end
	local factor = size.Y / TitleMount.CellDesignHeight
	if width ~= nil and width * factor > size.X then
		factor = size.X / width
	end
	local wide = if width ~= nil then width else size.X / factor
	local wanted = UDim2.fromOffset(math.ceil(wide), TitleMount.CellDesignHeight)
	if mount.Size ~= wanted then
		mount.Size = wanted
	end
	if math.abs(scale.Scale - factor) > 1e-4 then
		scale.Scale = factor
	end
	self.FitKey = size
	self.FitReady = width ~= nil
end

local function autoCam(self: Handle): number
	if self.Kind == "Row" then
		local x = self.T * TitleMount.RowSweep
		local phase = (x + 1) % 4
		return if phase < 2 then phase - 1 else 3 - phase
	end
	local adornee = self.Adornee
	local camera = Workspace.CurrentCamera
	if adornee == nil or camera == nil then
		return 0
	end
	local relative = adornee.WorldCFrame:PointToObjectSpace(camera.CFrame.Position)
	if math.abs(relative.X) < 1e-6 and math.abs(relative.Z) < 1e-6 then
		return 0
	end
	return math.atan2(relative.X, -relative.Z) / math.pi
end

function Handle.Step(self: Handle, dt: number)
	if self.Destroyed or not self.Shown or self.Lod == "Off" or self.Render == nil then
		return
	end
	if self.Kind == "Overhead" and self.Adornee == nil then
		return
	end
	dt = math.clamp(if dt == dt then dt else 0, 0, 0.25)
	self.T += dt
	self.Acc += dt
	local zoom, box = self.Zoom, self.Box
	if zoom ~= nil and box ~= nil then
		-- every frame (not only at Rate): the title must scale smoothly with the camera zoom
		local gui = billboard(self)
		local tall = if gui ~= nil then gui.AbsoluteSize.Y else 0
		if tall > 0 then
			local want = tall / math.max(1, box.Y)
			if math.abs(zoom.Scale - want) > 1e-3 then
				zoom.Scale = want
			end
		end
	end
	if self.Kind == "Row" then
		local cell = self.Cell
		if cell ~= nil and (not self.FitReady or self.FitKey ~= cell.AbsoluteSize) then
			self:Fit()
		end
	end
	if self.Acc < 1 / TitleMount.Rate - 1e-4 then
		return
	end
	local step = if self.Acc == math.huge then dt else self.Acc
	self.Acc = 0
	local cam = self.Cam or autoCam(self)
	if math.abs(cam - self.LastCam) > 1e-3 then
		self.LastCam = cam
		call(self, "SetCam", cam)
	end
	call(self, "Step", self.T, step, self.Lod)
end

function Handle.Release(self: Handle): BillboardGui?
	if self.Destroyed then
		return nil
	end
	local gui = billboard(self)
	if gui == nil then
		self:Destroy()
		return nil
	end
	self.Destroyed = true
	call(self, "Destroy")
	self.Render = nil
	for _, child in self.Container:GetChildren() do
		child:Destroy()
	end
	gui.Enabled = false
	gui.Adornee = nil
	local done = self.OnDestroy
	self.OnDestroy = nil
	if done ~= nil then
		done(self)
	end
	return if gui.Parent ~= nil then gui else nil
end

function Handle.Destroy(self: Handle)
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	call(self, "Destroy")
	self.Render = nil
	self.Root:Destroy()
	local done = self.OnDestroy
	self.OnDestroy = nil
	if done ~= nil then
		done(self)
	end
end

function Handle.Inspect(self: Handle): { [string]: any }
	local render = self.Render
	local gui = billboard(self)
	return {
		Kind = self.Kind,
		TitleId = self.TitleId,
		Name = self.Name,
		Shown = self.Shown,
		Lod = self.Lod,
		T = self.T,
		Ready = render ~= nil and render.Ready == true,
		Width = if render ~= nil then render.Width else nil,
		Scale = if self.Scale ~= nil then (self.Scale :: UIScale).Scale else nil,
		Enabled = if gui ~= nil then gui.Enabled else nil,
		Size = if gui ~= nil then gui.Size else nil,
		Adornee = if self.Adornee ~= nil then (self.Adornee :: Attachment).Name else nil,
		World = self.HasWorld,
		Destroyed = self.Destroyed,
	}
end

TitleMount.Handle = Handle

return TitleMount
