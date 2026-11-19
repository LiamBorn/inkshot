--!strict
--[[
	Showroom.Camera — the weapon showroom's camera rig (weapon showroom, 2026-10-08; PLAN.md §§4-5, S2, S17; stream D).
	While the room is open the showroom binds InkwaveShowroomCamera at Camera+2 (LobbyView's own binding is
	suspended; CameraController stays "Scripted", it only records what is written) and writes the camera through this
	rig every frame:
	  * Shoulder: the room's ShoulderCam looking at its LookAt point: over the right shoulder like gameplay,
	    the match's FOV (the FieldOfView setting converted like CameraController) and the match's visual recoil
	    (CameraEffects: a pitch kick per shot, WeaponConfig Recoil) and trauma shake (rocket blasts). Inspect dollies
	    in a little toward the gun.
	  * Front (the room opens here, Camera.OpenView): the FrontCam three-quarter view of the character; a
	    drag orbits it about the FrontCam LookAt point, the wheel / pinch / left stick zooms.
	  * Item: the gun on its turntable at ItemPoint, seen from the room's front and slid sideways so the whole gun fits
	    the HUD's free area left of the stats card (Turntable.fit), x the turntable's zoom.
	Changing view glides there from the current pose in GlideTime seconds (Quint Out, the reference's 0.6 s glide); with
	reduced motion it cuts.

	Pure: Camera.nextView, Camera.ease, Camera.matchFov, Camera.shoulderPose, Camera.frontPose, Camera.itemPose,
	Camera.inspectPose, Camera.glide.
	  Camera.newRig() -> Rig    rig:SetView(view, instant?)  rig:Orbit(dx, dy)  rig:Zoom(notches)  rig:Kick(amount)
	  rig:Shake(amount, distance?)  rig:Step(dt, frames, input) -> (CFrame, fov)
]]

local TweenService = game:GetService("TweenService")

local CameraEffects = require(script.Parent.Parent.Parent.CameraController.CameraEffects)

local Camera = {}

export type View = "Shoulder" | "Front" | "Item"

-- The room opens in OpenView (user, 2026-10-08: Front shows the skin in full, while from behind the arm hides the
-- gun) and V / the view tile cycle from it: Front -> Shoulder (test fire) -> Item -> Front.
Camera.OpenView = "Front" :: View
Camera.Views = table.freeze({ "Front", "Shoulder", "Item" } :: { View })
Camera.RenderName = "InkwaveShowroomCamera"
Camera.GlideTime = 0.6
Camera.ReferenceAspect = 16 / 9
Camera.KickToVertical = 0.8 -- CameraConfig.Fov.KickToVertical: INKWAVE kick units -> vertical degrees
Camera.Orbit = table.freeze({
	RadiansPerPixel = 0.008,
	StickSpeed = 2.2, -- rad/s at full deflection
	MinPitch = -0.35,
	MaxPitch = 0.6,
	MinZoom = 0.6,
	MaxZoom = 1.4,
	ZoomStep = 0.08,
})
Camera.InspectDolly = 0.22 -- share of the way toward the gun at the inspect's full weight
Camera.InspectLook = 0.6 -- share of the look moved onto the gun
Camera.ItemMargin = 1.3 -- WeaponModels.fitDistance margin: the gun fills ~3/4 of the view

local O = Camera.Orbit

function Camera.nextView(view: View): View
	local at = table.find(Camera.Views, view) or 1
	return Camera.Views[at % #Camera.Views + 1]
end

-- The glide's eased weight at alpha 0..1 (Quint Out, the reference's camera glide).
function Camera.ease(alpha: number): number
	return TweenService:GetValue(math.clamp(alpha, 0, 1), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
end

-- The match camera's vertical FOV for the horizontal FieldOfView setting (CameraMath.horizontalToVerticalFov at 16:9).
function Camera.matchFov(horizontalDegrees: number): number
	local h = if horizontalDegrees == horizontalDegrees and horizontalDegrees > 0 then horizontalDegrees else 82
	return math.deg(2 * math.atan(math.tan(math.rad(h) / 2) / Camera.ReferenceAspect))
end

export type Frames = {
	Origin: CFrame,
	Shoulder: CFrame,
	ShoulderLook: Vector3,
	Front: CFrame,
	FrontLook: Vector3,
	Item: CFrame,
}

function Camera.shoulderPose(frames: Frames): CFrame
	return CFrame.lookAt(frames.Shoulder.Position, frames.ShoulderLook)
end

-- The front view orbited by (yaw, pitch) radians about its look point, its distance x zoom.
function Camera.frontPose(frames: Frames, yaw: number, pitch: number, zoom: number): CFrame
	local look = frames.FrontLook
	local offset = frames.Front.Position - look
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local distance = offset.Magnitude * math.clamp(zoom, O.MinZoom, O.MaxZoom)
	local baseYaw = math.atan2(flat.X, flat.Z)
	local basePitch = math.atan2(offset.Y, math.max(flat.Magnitude, 1e-3))
	local p = math.clamp(basePitch + pitch, O.MinPitch + basePitch, O.MaxPitch + basePitch)
	p = math.clamp(p, -1.2, 1.2)
	local y = baseYaw + yaw
	local direction = Vector3.new(math.sin(y) * math.cos(p), math.sin(p), math.cos(y) * math.cos(p))
	return CFrame.lookAt(look + direction * distance, look)
end

-- The Item Only view: from the room's front side of the turntable, `distance` studs away, level; `shift` (studs, camera
-- right / up) slides it sideways, still looking straight ahead, so the gun sits in the HUD's free area (Turntable.fit).
function Camera.itemPose(frames: Frames, distance: number, shift: Vector2?): CFrame
	local pivot = frames.Item.Position
	local back = -frames.Origin.LookVector -- toward the room's front (where the shoulder camera is)
	local pose = CFrame.lookAt(pivot + back * distance, pivot)
	if shift ~= nil then
		pose *= CFrame.new(shift.X, shift.Y, 0)
	end
	return pose
end

-- The shoulder pose dollied toward `focus` by the inspect's weight w (0..1).
function Camera.inspectPose(base: CFrame, look: Vector3, focus: Vector3, w: number): CFrame
	local k = math.clamp(w, 0, 1)
	if k <= 0 then
		return base
	end
	local position = base.Position:Lerp(focus, Camera.InspectDolly * k)
	return CFrame.lookAt(position, look:Lerp(focus, Camera.InspectLook * k))
end

-- A glide `elapsed` seconds into `duration` from one pose to the next (Quint Out); returns the pose and whether done.
function Camera.glide(from: CFrame, to: CFrame, elapsed: number, duration: number): (CFrame, boolean)
	if duration <= 0 or elapsed >= duration then
		return to, true
	end
	return from:Lerp(to, Camera.ease(elapsed / duration)), false
end

export type StepInput = {
	View: View,
	Fov: number, -- the match FOV (vertical degrees)
	FovKick: number?, -- INKWAVE kick units (the charger's zoom), < 0 zooms in
	Inspect: number?, -- 0..1: the inspect's weight (Shoulder)
	Focus: Vector3?, -- the gun (inspect dolly target)
	ItemDistance: number?, -- Item view: studs from the pivot
	ItemShift: Vector2?, -- Item view: the camera's sideways slide (studs right / up) onto the HUD's free area
	ShakeScale: number?, -- the CameraShake setting
}

export type Rig = {
	View: View,
	Step: (self: Rig, dt: number, frames: Frames, input: StepInput) -> (CFrame, number),
	SetView: (self: Rig, view: View, instant: boolean?) -> (),
	Orbit: (self: Rig, dx: number, dy: number) -> (),
	OrbitStick: (self: Rig, x: number, y: number, dt: number) -> (),
	Zoom: (self: Rig, notches: number) -> (),
	Kick: (self: Rig, amount: number) -> (),
	Shake: (self: Rig, amount: number, distance: number?) -> (),
	Reset: (self: Rig) -> (),
	GetState: (self: Rig) -> { [string]: any },
}

function Camera.newRig(): Rig
	local rig = {} :: Rig
	rig.View = "Shoulder"
	local rendered: CFrame? = nil
	local renderedFov: number? = nil
	local glideFrom: CFrame? = nil
	local glideFov: number? = nil
	local glideElapsed = 0
	local glideTime = 0
	local orbitYaw, orbitPitch, zoom = 0, 0, 1
	local recoil = CameraEffects.newRecoil()
	local shake = CameraEffects.newShake()

	function rig.SetView(_self: Rig, view: View, instant: boolean?)
		if view == rig.View then
			return
		end
		rig.View = view
		orbitYaw, orbitPitch, zoom = 0, 0, 1
		if instant or rendered == nil then
			glideFrom, glideFov, glideTime = nil, nil, 0
		else
			glideFrom = rendered
			glideFov = renderedFov
			glideElapsed = 0
			glideTime = Camera.GlideTime
		end
	end

	function rig.Orbit(_self: Rig, dx: number, dy: number)
		if dx == dx then
			orbitYaw -= dx * O.RadiansPerPixel
		end
		if dy == dy then
			orbitPitch = math.clamp(orbitPitch + dy * O.RadiansPerPixel, O.MinPitch, O.MaxPitch)
		end
	end

	function rig.OrbitStick(_self: Rig, x: number, y: number, dt: number)
		if x == x and y == y and dt == dt then
			orbitYaw -= x * O.StickSpeed * dt
			orbitPitch = math.clamp(orbitPitch - y * O.StickSpeed * dt, O.MinPitch, O.MaxPitch)
		end
	end

	function rig.Zoom(_self: Rig, notches: number)
		if notches == notches then
			zoom = math.clamp(zoom - notches * O.ZoomStep, O.MinZoom, O.MaxZoom)
		end
	end

	function rig.Kick(_self: Rig, amount: number)
		if amount == amount and amount > 0 then
			CameraEffects.addRecoil(recoil, amount)
		end
	end

	function rig.Shake(_self: Rig, amount: number, distance: number?)
		if amount == amount and amount > 0 then
			CameraEffects.addShake(shake, amount, distance)
		end
	end

	function rig.Reset(_self: Rig)
		rig.View = "Shoulder"
		rendered, renderedFov = nil, nil
		glideFrom, glideFov, glideTime = nil, nil, 0
		orbitYaw, orbitPitch, zoom = 0, 0, 1
		recoil = CameraEffects.newRecoil()
		shake = CameraEffects.newShake()
	end

	function rig.Step(_self: Rig, dt: number, frames: Frames, input: StepInput): (CFrame, number)
		local step = if dt == dt and dt > 0 then math.min(dt, 0.1) else 0
		local view = rig.View
		local target: CFrame
		local fov = input.Fov + (input.FovKick or 0) * Camera.KickToVertical
		if view == "Front" then
			target = Camera.frontPose(frames, orbitYaw, orbitPitch, zoom)
		elseif view == "Item" then
			target = Camera.itemPose(frames, input.ItemDistance or 8, input.ItemShift)
		else
			target = Camera.shoulderPose(frames)
			local w = input.Inspect or 0
			local focus = input.Focus
			if w > 0 and focus ~= nil then
				target = Camera.inspectPose(target, frames.ShoulderLook, focus, w)
			end
		end
		local pose = target
		if glideFrom ~= nil then
			glideElapsed += step
			local done: boolean
			pose, done = Camera.glide(glideFrom :: CFrame, target, glideElapsed, glideTime)
			local fromFov = glideFov or fov
			fov = fromFov + (fov - fromFov) * Camera.ease(glideElapsed / math.max(glideTime, 1e-3))
			if done then
				glideFrom, glideFov = nil, nil
			end
		end
		-- the match's visual recoil (pitch kick) and trauma shake
		local kick = CameraEffects.stepRecoil(recoil, step)
		CameraEffects.stepShake(shake, step)
		rendered, renderedFov = pose, fov
		local final = pose
		if kick ~= 0 then
			final = final * CFrame.Angles(kick, 0, 0)
		end
		final = CameraEffects.applyShake(final, shake.Time, CameraEffects.shakeIntensity(shake, input.ShakeScale or 1))
		return final, math.clamp(fov, 1, 120)
	end

	function rig.GetState(_self: Rig): { [string]: any }
		return {
			View = rig.View,
			Gliding = glideFrom ~= nil,
			OrbitYaw = orbitYaw,
			OrbitPitch = orbitPitch,
			Zoom = zoom,
			Recoil = recoil.Kick,
			Trauma = shake.Trauma,
		}
	end

	return rig
end

return table.freeze(Camera)
