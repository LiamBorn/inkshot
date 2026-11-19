--!strict
--[[
	Showroom.Turntable — the Item Only view's gun (weapon showroom, 2026-10-08; PLAN.md §5, S17; stream D): the
	bundle item's model (WeaponModels.clone with its skin, stream A's renderer) floating at the room's ItemPoint in
	profile (barrel to the screen's right, like WeaponModels.sideView), turning slowly on a turntable (SpinSpeed,
	~20 deg/s). A drag turns it freely (SpinMath's trackball: inertia, no gimbal lock), the right stick turns it, the
	wheel / pinch / left stick zoom (SpinMath.zoom); a click or tap toggles the spin with a pause / play badge (fade
	in 0.1 s, hold 0.2 s, fade out 0.15 s; the reference's badge over the weapon).
	SpinMath's viewer sits on +X looking at the origin; the room's Item camera sits on the room's +Z side, so the
	model's room rotation is ViewRotation * spin.Rotation (ViewRotation turns SpinMath's view frame onto the room's).

	Pure: Turntable.badgeAlpha(t), Turntable.ViewRotation.
	  Turntable.new(parent, pivot, guiParent?) -> Turntable
	  t:SetItem(itemId, skinId)  t:Step(dt)  t:Grab()  t:Drag(dx, dy, dt)  t:Release()  t:Stick(x, y, dt)
	  t:Zoom(notches)  t:TogglePause() -> paused  t:IsPaused()  t:Distance(fov, aspect) -> studs  t:Flourish()
	  t:GetFocus() -> Vector3  t:Destroy()
]]

local SpinMath = require(script.Parent.Parent.SpinMath)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local Turntable = {}

Turntable.SpinSpeed = math.rad(20) -- rad/s
Turntable.SpinRamp = 0.8 -- s to reach the full spin (after input or an unpause)
Turntable.ResumeDelay = 1.0 -- s after the last drag before the spin comes back
Turntable.UprightRate = 1.6 -- 1/s: an untouched gun eases back upright
Turntable.Margin = 0.9 -- WeaponModels.fitDistance margin (the reference's gun fills ~36 % of the width)
Turntable.FlourishTime = 0.9 -- Celebrate: one quick extra turn
Turntable.ViewRotation = CFrame.Angles(0, -math.pi / 2, 0) -- SpinMath's view (+X viewer) -> the room's (+Z viewer)
-- the arsenal guns sit yawed 16 deg inside their models (stream A, A_NOTES.md): turned back so heading 0 is an exact profile
Turntable.ModelYaw = CFrame.Angles(0, -math.rad(16), 0)
Turntable.Badge = table.freeze({
	FadeIn = 0.1,
	Hold = 0.2,
	FadeOut = 0.15,
	Darkness = 0.45, -- the circle's BackgroundTransparency at full show
	Size = 0.12, -- share of the screen height
	DisplayOrder = 45,
	GuiName = "ShowroomBadge",
})

local B = Turntable.Badge

-- The badge's visibility 0..1, `t` seconds after a toggle.
function Turntable.badgeAlpha(t: number): number
	if t ~= t or t < 0 then
		return 0
	end
	if t < B.FadeIn then
		return t / B.FadeIn
	end
	if t < B.FadeIn + B.Hold then
		return 1
	end
	local out = t - B.FadeIn - B.Hold
	if out < B.FadeOut then
		return 1 - out / B.FadeOut
	end
	return 0
end

export type Turntable = {
	SetItem: (self: Turntable, itemId: string?, skinId: string?) -> (),
	Step: (self: Turntable, dt: number) -> (),
	Grab: (self: Turntable) -> (),
	Drag: (self: Turntable, dx: number, dy: number, dt: number) -> (),
	Release: (self: Turntable) -> (),
	Stick: (self: Turntable, x: number, y: number, dt: number) -> boolean,
	Zoom: (self: Turntable, notches: number) -> (),
	TogglePause: (self: Turntable) -> boolean,
	IsPaused: (self: Turntable) -> boolean,
	Distance: (self: Turntable, fov: number, aspect: number) -> number,
	Flourish: (self: Turntable) -> (),
	GetFocus: (self: Turntable) -> Vector3,
	GetState: (self: Turntable) -> { [string]: any },
	Destroy: (self: Turntable) -> (),
}

type Badge = { Gui: ScreenGui, Circle: Frame, Pause: Frame, Play: TextLabel }

local function buildBadge(parent: Instance): Badge
	local gui = Instance.new("ScreenGui")
	gui.Name = B.GuiName
	gui.DisplayOrder = B.DisplayOrder
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local circle = Instance.new("Frame")
	circle.Name = "Circle"
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(B.Size, B.Size)
	circle.SizeConstraint = Enum.SizeConstraint.RelativeYY
	circle.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
	circle.BackgroundTransparency = 1
	circle.BorderSizePixel = 0
	circle.Visible = false
	circle.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	-- pause: two rounded white bars
	local pause = Instance.new("Frame")
	pause.Name = "Pause"
	pause.AnchorPoint = Vector2.new(0.5, 0.5)
	pause.Position = UDim2.fromScale(0.5, 0.5)
	pause.Size = UDim2.fromScale(0.36, 0.4)
	pause.BackgroundTransparency = 1
	pause.Parent = circle
	for index, x in { 0.18, 0.82 } do
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. index
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(x, 0.5)
		bar.Size = UDim2.fromScale(0.3, 1)
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.BorderSizePixel = 0
		bar.Parent = pause
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.3, 0)
		round.Parent = bar
	end
	-- play: a right-pointing triangle glyph
	local play = Instance.new("TextLabel")
	play.Name = "Play"
	play.AnchorPoint = Vector2.new(0.5, 0.5)
	play.Position = UDim2.fromScale(0.54, 0.5)
	play.Size = UDim2.fromScale(0.6, 0.6)
	play.BackgroundTransparency = 1
	play.Text = "\u{25BA}"
	play.TextScaled = true
	play.Font = Enum.Font.Arial
	play.TextColor3 = Color3.new(1, 1, 1)
	play.Parent = circle
	gui.Parent = parent
	return { Gui = gui, Circle = circle, Pause = pause, Play = play }
end

local function setBadge(badge: Badge, alpha: number, paused: boolean)
	local shown = alpha > 0.001
	badge.Circle.Visible = shown
	if not shown then
		return
	end
	badge.Circle.BackgroundTransparency = 1 - (1 - B.Darkness) * alpha
	badge.Pause.Visible = paused
	badge.Play.Visible = not paused
	for _, bar in badge.Pause:GetChildren() do
		if bar:IsA("Frame") then
			bar.BackgroundTransparency = 1 - alpha
		end
	end
	badge.Play.TextTransparency = 1 - alpha
end

function Turntable.new(parent: Instance, pivot: CFrame, guiParent: Instance?): Turntable
	local render: WeaponModels.Render? = nil
	local spin = SpinMath.new(0) -- exact profile first, like the reference
	local paused = false
	local idle = 0
	local ramp = 0
	local heading = spin.Heading
	local badge: Badge? = if guiParent ~= nil then buildBadge(guiParent) else nil
	local badgeT = math.huge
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
		if spin.Dragging or spin.Velocity.Magnitude > 0 then
			SpinMath.step(spin, step)
			heading = SpinMath.headingOf(spin.Rotation, heading)
			idle = 0
			ramp = 0
		elseif flourish >= 0 then
			flourish += step
			local turn = 2 * math.pi * step / Turntable.FlourishTime
			spin.Rotation = SpinMath.turn(spin.Rotation, turn, 0)
			heading = SpinMath.headingOf(spin.Rotation, heading)
			if flourish >= Turntable.FlourishTime then
				flourish = -1
			end
		elseif not paused then
			idle += step
			if idle >= Turntable.ResumeDelay then
				ramp = math.min(1, ramp + step / Turntable.SpinRamp)
				heading += Turntable.SpinSpeed * ramp * step
				-- ease back upright at the turning heading (SpinMath's rest tilt)
				local alpha = 1 - math.exp(-Turntable.UprightRate * math.max(ramp, 0.2) * step)
				spin.Rotation = spin.Rotation:Lerp(SpinMath.upright(heading), alpha):Orthonormalize()
			end
		end
		spin.Heading = heading
		place()
		local shown = badge
		if shown ~= nil then
			badgeT += step
			setBadge(shown, Turntable.badgeAlpha(badgeT), paused)
		end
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
			idle = 0
			ramp = 0
			flourish = -1
		end
		return moved
	end

	function self.Zoom(_self: Turntable, notches: number)
		SpinMath.zoom(spin, notches)
	end

	function self.TogglePause(_self: Turntable): boolean
		paused = not paused
		badgeT = 0
		if not paused then
			idle = Turntable.ResumeDelay -- play: the spin ramps back in at once
			ramp = 0
		end
		return paused
	end

	function self.IsPaused(_self: Turntable): boolean
		return paused
	end

	function self.Distance(_self: Turntable, fov: number, aspect: number): number
		local model = render
		local radius = if model ~= nil then model.Radius else 1.6
		return WeaponModels.fitDistance(radius, fov, aspect, Turntable.Margin) * spin.Zoom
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
			Paused = paused,
			Zoom = spin.Zoom,
			Heading = math.deg(heading),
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
		local shown = badge
		badge = nil
		if shown ~= nil then
			shown.Gui:Destroy()
		end
	end

	return self
end

return table.freeze(Turntable)
