--!strict
--[[
	SpinMath — the spinnable weapon preview's FREE (trackball) rotation, pure (user requirement 2026-10-04):
	  * a drag turns the model about the CAMERA's axes (never the gun's own): horizontal = yaw about the
	    view's up axis, vertical = pitch about the view's right axis, diagonal = both; no pitch limit, so the
	    gun flips fully over. Rotations compose as CFrames (quaternions underneath): no gimbal lock.
	  * releasing keeps the release velocity (2D angular velocity) and decays it smoothly
	    (exp(-Friction * dt): frame-rate independent);
	  * the gamepad right stick turns it continuously while held and leaves its rate as inertia;
	  * untouched for IdleDelay seconds (and once the inertia has died), it eases back to upright (a slerp
	    toward a rest tilt at its current heading) and into a gentle idle yaw spin (ramped: no snap);
	  * Zoom (scroll / pinch) scales the camera distance within [MinZoom, MaxZoom].
	The viewer sits on +X looking at the origin (WeaponPreview): the view's up axis is +Y and its right axis is
	-Z (screen right), so a drag to the right turns the side facing the viewer to the right, a drag down tips
	the top toward the viewer.
]]

local SpinMath = {}

export type Spin = {
	Rotation: CFrame, -- the model's orientation (rotation only)
	Velocity: Vector2, -- angular velocity in rad/s: X = yaw (about the view's up), Y = pitch (about its right)
	Dragging: boolean,
	Idle: number, -- seconds since the last input
	IdleBlend: number, -- 0..1 ramp of the idle behaviour
	Heading: number, -- the idle spin's heading (radians about the up axis)
	Zoom: number, -- camera distance multiplier
	-- (2026-10-13, Weapons screen) Sway (radians): idle sways around Rest instead of spinning (nil = the spin)
	Sway: number?,
	Rest: number,
	SwayPhase: number,
}

SpinMath.Tuning = table.freeze({
	RadiansPerPixel = 0.011,
	Friction = 2.6, -- 1/s: inertia decay
	MaxVelocity = 14, -- rad/s per axis
	StopSpeed = 0.04, -- rad/s: below this the inertia stops
	VelocitySmoothing = 0.5, -- weight of the newest drag sample
	HoldDecay = 12, -- 1/s: velocity fade while a drag is held still
	IdleDelay = 2.0, -- s without input before the idle behaviour
	IdleRamp = 1.4, -- s to reach the full idle spin
	IdleSpeed = 0.55, -- rad/s
	SwaySpeed = 0.9, -- rad/s of the sway's phase (Sway set: about 7 s per sway)
	UprightRate = 1.6, -- 1/s: how fast an idle model eases back upright
	RestTilt = math.rad(8), -- the upright pose tips its top this much toward the viewer
	StickSpeed = 3.0, -- rad/s at full deflection
	Deadzone = 0.15,
	MinZoom = 0.75,
	MaxZoom = 1.4,
	ZoomStep = 0.08, -- per scroll notch
})

local T = SpinMath.Tuning

-- The view's axes (WeaponPreview's camera on +X looking at the origin).
SpinMath.UpAxis = Vector3.yAxis
SpinMath.RightAxis = Vector3.new(0, 0, -1)

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function clampAxis(value: number): number
	if not finite(value) then
		return 0
	end
	return math.clamp(value, -T.MaxVelocity, T.MaxVelocity)
end

-- The upright pose at a heading: yaw about the up axis, then the rest tilt toward the viewer.
function SpinMath.upright(heading: number): CFrame
	return CFrame.fromAxisAngle(SpinMath.RightAxis, T.RestTilt) * CFrame.fromAxisAngle(SpinMath.UpAxis, heading)
end

function SpinMath.new(heading: number?): Spin
	local start = heading or 0
	return {
		Rotation = SpinMath.upright(start),
		Velocity = Vector2.zero,
		Dragging = false,
		Idle = 0,
		IdleBlend = 0,
		Heading = start,
		Zoom = 1,
		Sway = nil,
		Rest = start,
		SwayPhase = 0,
	}
end

-- Turns `rotation` by yaw (about the view's up) and pitch (about the view's right), in that order.
function SpinMath.turn(rotation: CFrame, yaw: number, pitch: number): CFrame
	local result = rotation
	if yaw ~= 0 and finite(yaw) then
		result = CFrame.fromAxisAngle(SpinMath.UpAxis, yaw) * result
	end
	if pitch ~= 0 and finite(pitch) then
		result = CFrame.fromAxisAngle(SpinMath.RightAxis, pitch) * result
	end
	return result:Orthonormalize()
end

-- The heading of an orientation: the angle h for which a yaw Ry(h) points the model's look direction the
-- way its horizontal projection points; `fallback` while it looks straight up / down.
function SpinMath.headingOf(rotation: CFrame, fallback: number): number
	local look = rotation.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 1e-3 then
		return math.atan2(-flat.X, -flat.Z)
	end
	return fallback
end

local function touched(spin: Spin)
	spin.Idle = 0
	spin.IdleBlend = 0
end

-- A pointer went down on the preview.
function SpinMath.grab(spin: Spin)
	spin.Dragging = true
	spin.Velocity = Vector2.zero
	touched(spin)
end

-- The pointer moved by (dx, dy) pixels (y down) in dt seconds.
function SpinMath.drag(spin: Spin, dx: number, dy: number, dt: number)
	local yaw = (if finite(dx) then dx else 0) * T.RadiansPerPixel
	local pitch = (if finite(dy) then dy else 0) * T.RadiansPerPixel
	spin.Rotation = SpinMath.turn(spin.Rotation, yaw, pitch)
	if dt > 1e-4 and finite(dt) then
		local sample = Vector2.new(clampAxis(yaw / dt), clampAxis(pitch / dt))
		spin.Velocity = spin.Velocity + (sample - spin.Velocity) * T.VelocitySmoothing
	end
	touched(spin)
end

-- The pointer went up: the model keeps its last angular velocity (inertia).
function SpinMath.release(spin: Spin)
	spin.Dragging = false
	touched(spin)
end

local function axis(value: number): number
	if not finite(value) then
		return 0
	end
	local magnitude = math.abs(value)
	if magnitude <= T.Deadzone then
		return 0
	end
	local scaled = (math.min(magnitude, 1) - T.Deadzone) / (1 - T.Deadzone)
	return if value < 0 then -scaled else scaled
end

-- Gamepad right stick (x right, y up; -1..1) held for dt seconds: turns continuously; the rate stays as
-- inertia when the stick is let go. Returns true when the stick was out of the dead zone.
function SpinMath.stick(spin: Spin, x: number, y: number, dt: number): boolean
	local ax, ay = axis(x), axis(y)
	if ax == 0 and ay == 0 then
		return false
	end
	local rate = Vector2.new(ax * T.StickSpeed, -ay * T.StickSpeed) -- stick up tips the top away
	if dt > 0 and finite(dt) then
		spin.Rotation = SpinMath.turn(spin.Rotation, rate.X * dt, rate.Y * dt)
	end
	spin.Velocity = rate
	touched(spin)
	return true
end

-- Scroll notches (positive = in) or a pinch delta: zoom within [MinZoom, MaxZoom].
function SpinMath.zoom(spin: Spin, notches: number)
	if not finite(notches) then
		return
	end
	spin.Zoom = math.clamp(spin.Zoom - notches * T.ZoomStep, T.MinZoom, T.MaxZoom)
end

function SpinMath.step(spin: Spin, dt: number)
	if not (dt > 0) or not finite(dt) then
		return
	end
	if spin.Dragging then
		-- held still: the release speed fades, so a slow release does not fling the model
		spin.Velocity *= math.exp(-T.HoldDecay * dt)
		return
	end
	local velocity = spin.Velocity
	if velocity.X ~= 0 or velocity.Y ~= 0 then
		-- the exact angle a velocity decaying as exp(-Friction t) covers in dt, and the exact decay: the
		-- same motion at any frame rate
		local decay = math.exp(-T.Friction * dt)
		local covered = (1 - decay) / T.Friction
		spin.Rotation = SpinMath.turn(spin.Rotation, velocity.X * covered, velocity.Y * covered)
		local decayed = velocity * decay
		spin.Velocity = if decayed.Magnitude < T.StopSpeed then Vector2.zero else decayed
	end
	spin.Idle += dt
	if spin.Idle < T.IdleDelay or spin.Velocity.Magnitude > 0 then
		spin.Heading = SpinMath.headingOf(spin.Rotation, spin.Heading)
		return
	end
	-- idle: ease back upright at the current heading while the heading starts to turn
	spin.IdleBlend = math.min(1, spin.IdleBlend + dt / T.IdleRamp)
	local sway = spin.Sway
	if sway ~= nil and sway > 0 then
		-- (2026-10-13, Weapons screen) a gentle sway around the rest heading: the gun never shows end-on
		spin.SwayPhase += T.SwaySpeed * spin.IdleBlend * dt
		local target = spin.Rest + sway * math.sin(spin.SwayPhase)
		local delta = ((target - spin.Heading + math.pi) % (2 * math.pi)) - math.pi
		spin.Heading += delta * (1 - math.exp(-T.UprightRate * spin.IdleBlend * dt))
	else
		spin.Heading += T.IdleSpeed * spin.IdleBlend * dt
	end
	local target = SpinMath.upright(spin.Heading)
	local alpha = 1 - math.exp(-T.UprightRate * spin.IdleBlend * dt)
	spin.Rotation = spin.Rotation:Lerp(target, alpha):Orthonormalize()
end

-- The model's rotation about its centre (WeaponPreview places the model with it).
function SpinMath.rotation(spin: Spin): CFrame
	return spin.Rotation
end

return SpinMath
