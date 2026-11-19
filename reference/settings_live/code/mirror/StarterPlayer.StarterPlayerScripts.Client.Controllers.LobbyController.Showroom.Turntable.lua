--!strict
--[[
	Showroom.Turntable — the Item Only view's gun (weapon showroom, 2026-10-08; PLAN.md §5, S17; stream D): the
	bundle item's model (WeaponModels.clone with its skin, stream A's renderer) floating at the room's ItemPoint, first
	in profile (barrel to the screen's right, like WeaponModels.sideView).
	It handles like the loadout editor's WeaponPreview (user, 2026-10-08: "like the Loadout 1 page"), on the same
	SpinMath: a mouse / one-finger drag turns it freely about the view's axes (trackball: it flips fully over, the
	release speed carries on and decays), the gamepad right stick turns it while held, the wheel / pinch / left stick
	zoom (SpinMath.zoom), and left alone for SpinMath.Tuning.IdleDelay it eases back upright into a slow idle spin.
	There is no play / pause: a click does nothing. Celebrate adds one quick extra turn (Flourish).
	Framing (user, 2026-10-08: "fit it left of the stats card"): the camera distance and a sideways slide that fit the
	model's whole bounding sphere (any orientation, like WeaponPreview) into the HUD's free area (Turntable.fit).
	SpinMath's viewer sits on +X looking at the origin; the room's Item camera sits on the room's +Z side, so the
	model's room rotation is ViewRotation * spin.Rotation (ViewRotation turns SpinMath's view frame onto the room's).

	Pure: Turntable.ViewRotation, Turntable.ModelYaw, Turntable.fit(radius, fov, viewport, area?, margin?).
	  Turntable.new(parent, pivot) -> Turntable
	  t:SetItem(itemId, skinId)  t:Step(dt)  t:Grab()  t:Drag(dx, dy, dt)  t:Release()  t:Stick(x, y, dt)
	  t:Zoom(notches)  t:Framing(fov, viewport, area?) -> (studs, slide)  t:Flourish()  t:GetFocus() -> Vector3
	  t:GetState()  t:Destroy()
]]

local SpinMath = require(script.Parent.Parent.SpinMath)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local Turntable = {}

Turntable.FitMargin = 1.06 -- the bounding sphere's share of the free area (WeaponPreview fits with 1.04)
Turntable.MinArea = 0.25 -- a free area narrower / shorter than this share of the view is ignored (the whole view)
Turntable.FlourishTime = 0.9 -- Celebrate: one quick extra turn
Turntable.ViewRotation = CFrame.Angles(0, -math.pi / 2, 0) -- SpinMath's view (+X viewer) -> the room's (+Z viewer)
-- the arsenal guns sit yawed 16 deg inside their models (stream A, A_NOTES.md): turned back so heading 0 is an exact profile
Turntable.ModelYaw = CFrame.Angles(0, -math.rad(16), 0)

export type Area = { Min: Vector2, Max: Vector2 } -- viewport pixels (top-left origin)

-- The camera distance and sideways slide (studs: camera right, up) that fit a sphere of `radius` around the pivot
-- into `area` of the viewport (nil, or a sliver under MinArea: the whole view), the camera looking straight at the
-- pivot from the front: the pivot lands on the area's centre. Pure.
function Turntable.fit(radius: number, fov: number, viewport: Vector2, area: Area?, margin: number?): (number, Vector2)
	local size = Vector2.new(math.max(viewport.X, 1), math.max(viewport.Y, 1))
	local tanV = math.tan(math.rad(math.clamp(fov, 1, 120)) / 2)
	local tanH = tanV * size.X / size.Y
	local lo, hi = Vector2.zero, size
	if area ~= nil then
		local a = Vector2.new(math.clamp(area.Min.X, 0, size.X), math.clamp(area.Min.Y, 0, size.Y))
		local b = Vector2.new(math.clamp(area.Max.X, 0, size.X), math.clamp(area.Max.Y, 0, size.Y))
		if b.X - a.X >= size.X * Turntable.MinArea and b.Y - a.Y >= size.Y * Turntable.MinArea then
			lo, hi = a, b
		end
	end
	local halfW = (hi.X - lo.X) / size.X -- the area's half extents in NDC (the whole view is 1)
	local halfH = (hi.Y - lo.Y) / size.Y
	local centre = (lo + hi) / 2
	local ndcX = centre.X / size.X * 2 - 1
	local ndcY = 1 - centre.Y / size.Y * 2
	local distance = radius * (margin or Turntable.FitMargin) / math.min(halfW * tanH, halfH * tanV)
	return distance, Vector2.new(-ndcX * distance * tanH, -ndcY * distance * tanV)
end

export type Turntable = {
	SetItem: (self: Turntable, itemId: string?, skinId: string?) -> (),
	Step: (self: Turntable, dt: number) -> (),
	Grab: (self: Turntable) -> (),
	Drag: (self: Turntable, dx: number, dy: number, dt: number) -> (),
	Release: (self: Turntable) -> (),
	Stick: (self: Turntable, x: number, y: number, dt: number) -> boolean,
	Zoom: (self: Turntable, notches: number) -> (),
	Framing: (self: Turntable, fov: number, viewport: Vector2, area: Area?) -> (number, Vector2),
	Flourish: (self: Turntable) -> (),
	GetFocus: (self: Turntable) -> Vector3,
	GetState: (self: Turntable) -> { [string]: any },
	Destroy: (self: Turntable) -> (),
}

function Turntable.new(parent: Instance, pivot: CFrame): Turntable
	local render: WeaponModels.Render? = nil
	local spin = SpinMath.new(0) -- exact profile first, like the reference
	local stickHeld = false -- the right stick turned it this frame (WeaponPreview: no inertia step on top)
	local flourish = -1
	local current: { Item: string?, Skin: string? } = { Item = nil, Skin = nil }

	local self = {} :: Turntable

	local function place()
		local model = render
		if model ~= nil then
			model:Place(pivot * Turntable.ViewRotation * SpinMath.rotation(spin) * Turntable.ModelYaw)
		end
	end

	function self.SetItem(_self: Turntable, itemId: string?, skinId: string?)
		if render ~= nil and current.Item == itemId and current.Skin == skinId then
			return
		end
		current.Item, current.Skin = itemId, skinId
		local old = render
		render = nil
		if old ~= nil then
			old:Destroy()
		end
		local ok, result = pcall(WeaponModels.clone, itemId, skinId)
		if ok and result ~= nil then
			local created = result :: WeaponModels.Render
			created.Model.Name = "TurntableGun"
			created.Model.Parent = parent
			render = created
			place()
		end
	end

	function self.Step(_self: Turntable, dt: number)
		local step = if dt == dt and dt > 0 then math.min(dt, 0.1) else 0
		if flourish >= 0 then
			flourish += step
			spin.Rotation = SpinMath.turn(spin.Rotation, 2 * math.pi * step / Turntable.FlourishTime, 0)
			spin.Heading = SpinMath.headingOf(spin.Rotation, spin.Heading)
			if flourish >= Turntable.FlourishTime then
				flourish = -1
			end
		elseif not stickHeld then
			SpinMath.step(spin, step) -- inertia, then the idle ease upright and slow spin (the loadout's preview)
		end
		stickHeld = false
		place()
	end

	function self.Grab(_self: Turntable)
		SpinMath.grab(spin)
		flourish = -1
	end

	function self.Drag(_self: Turntable, dx: number, dy: number, dt: number)
		SpinMath.drag(spin, dx, dy, dt)
		place()
	end

	function self.Release(_self: Turntable)
		SpinMath.release(spin)
	end

	function self.Stick(_self: Turntable, x: number, y: number, dt: number): boolean
		local moved = SpinMath.stick(spin, x, y, dt)
		if moved then
			stickHeld = true
			flourish = -1
		end
		return moved
	end

	function self.Zoom(_self: Turntable, notches: number)
		SpinMath.zoom(spin, notches)
	end

	function self.Framing(_self: Turntable, fov: number, viewport: Vector2, area: Area?): (number, Vector2)
		local model = render
		local radius = if model ~= nil then model.Radius else 1.6
		local distance, slide = Turntable.fit(radius, fov, viewport, area, nil)
		return distance * spin.Zoom, slide * spin.Zoom -- the zoom keeps the gun on the area's centre
	end

	function self.Flourish(_self: Turntable)
		if not spin.Dragging then
			flourish = 0
		end
	end

	function self.GetFocus(_self: Turntable): Vector3
		return pivot.Position
	end

	function self.GetState(_self: Turntable): { [string]: any }
		return {
			Item = current.Item,
			Skin = current.Skin,
			Zoom = spin.Zoom,
			Heading = math.deg(spin.Heading),
			Look = spin.Rotation.LookVector,
			Velocity = spin.Velocity,
			Idle = spin.Idle,
			Dragging = spin.Dragging,
			Model = render ~= nil,
		}
	end

	function self.Destroy(_self: Turntable)
		local old = render
		render = nil
		if old ~= nil then
			old:Destroy()
		end
	end

	return self
end

return table.freeze(Turntable)
