--!strict
--[[
	Showroom.Range.Body — you in the Test Range (FinalWeapons PLAN §5f R1, R6, D27; wf-range 2026-11-04): a client-only
	walker (nothing goes to the server) and the camera.
	  * Walker: camera-relative WASD / stick at RunSpeed (the gun's own move speed while firing or zoomed), the match's
	    gravity and jump (PlayerConfig.Movement), kept inside the hall (Frames.Bounds), out of the pillars / crates (it can
	    stand on a crate) and out of the dummies. The body faces where you aim (a shooter's strafe).
	  * Camera, third person: the preview's shoulder rig (pivot 4.4 over the feet, 3.3 right, 1.7 up, 10.5 back), pulled
	    in front of walls; first person (the CAMERA VIEW setting, D27): the eye at EyeHeight. Mouse / stick / touch look
	    come in as radians (Range.Input applies the match's sensitivities); pitch inside the match's limits.
	  * Zoom (R6, RMB / LT): 0.22 s Cubic Out in, 0.18 s out; the FOV narrows by the gun's Zoom.FovKick (INKWAVE units x
	    0.8, the match's), the boom shortens by its Zoom.Boom; the sniper's scope pulls the camera to the eye.
	  * Recoil and shake: the match's CameraEffects (WeaponConfig Recoil, rocket blasts), the CameraShake setting.
	  * Arrival (R1): a Super Jump landing: the feet fall from Fall.Height (46 studs) onto the pad in 0.55 s Quad In,
	    and the camera blends from the hall's wide shot to the shoulder in 1.1 s InOut Cubic.

	  Body.new({ Frames, Character? }) -> Body
	  body:Place(feet)   body:Arrive(landAt, blendAt)   body:Step(dt, now, input) -> (CFrame, fov)
	  body:GetFeet()   body:GetFacing() -> CFrame   body:GetVelocity()   body:IsGrounded()   body:GetZoom() -> 0..1
	  body:GetAimRay() -> (origin, direction)   body:Kick(amount)   body:Shake(amount, distance?)   body:IsArriving()
	  body:Describe()
	Pure: Body.moveDirection(yaw, move), Body.rigPose(pivot, yaw, pitch, zoom, rig, scope).
	Owner: wf-range (FinalWeapons build).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CameraEffects = require(script.Parent.Parent.Parent.Parent.CameraController.CameraEffects)

export type Input = {
	Move: Vector2, -- x right, y forward (|v| <= 1)
	Jump: boolean,
	Look: Vector2, -- radians to add: x yaw (+ = left), y pitch (+ = up)
	Zoom: boolean,
	Scope: boolean?, -- the sniper's scope pose while zoomed
	ZoomFov: number?, -- vertical degrees the zoom takes off
	ZoomBoom: number?, -- studs the zoom takes off the boom (WeaponConfig Zoom.Boom, negative)
	Speed: number?, -- the move speed now (nil = RunSpeed)
	View: string?, -- "First" | "Third"
	Fov: number, -- vertical degrees at rest (the FieldOfView setting, Camera.matchFov)
	ShakeScale: number?, -- the CameraShake setting
	Blockers: { Vector3 }?, -- the dummies' feet
	Frozen: boolean?, -- no walking (the arrival, a menu)
	Driven: Vector3?, -- the feet this frame, set by a move that carries you (Tidal Slam's leap)
}

export type Body = {
	Place: (self: Body, feet: CFrame) -> (),
	Arrive: (self: Body, landAt: number, blendAt: number) -> (),
	Step: (self: Body, dt: number, now: number, input: Input) -> (CFrame, number),
	GetFeet: (self: Body) -> Vector3,
	GetFacing: (self: Body) -> CFrame,
	GetVelocity: (self: Body) -> Vector3,
	IsGrounded: (self: Body) -> boolean,
	GetZoom: (self: Body) -> number,
	GetYawPitch: (self: Body) -> (number, number),
	GetAimRay: (self: Body) -> (Vector3, Vector3),
	GetCamera: (self: Body) -> CFrame,
	Kick: (self: Body, amount: number) -> (),
	Shake: (self: Body, amount: number, distance: number?) -> (),
	IsArriving: (self: Body, now: number) -> boolean,
	Describe: (self: Body) -> { [string]: any },
}

local MOVE = PlayerConfig.Movement

local Body = {}

Body.RunSpeed = 22 -- studs/s (the lobby plate walks at 20)
Body.Accel = 140 -- studs/s^2 toward the wanted velocity on the ground
Body.AirAccel = 60
Body.Gravity = MOVE.Gravity -- 100
Body.FallGravity = MOVE.Gravity * (MOVE.FallGravityMultiplier or 1)
Body.JumpVelocity = MOVE.JumpVelocity -- 33.6
Body.Radius = 1.3 -- the walker against props and dummies
Body.DummyRadius = 1.6
Body.StepUp = 0.6 -- a crate edge this low is stepped onto
Body.Pivot = 4.4
Body.Rig = table.freeze({ Right = 3.3, Up = 1.7, Back = 10.5 }) -- preview/range.js shoulder rig
Body.ScopeRig = table.freeze({ Right = 1.0, Up = 0.6, Back = 0.5 })
Body.EyeHeight = 4.9 -- first person: the eye over the feet
Body.PitchMin = math.rad(CameraConfig.Pitch.Min)
Body.PitchMax = math.rad(CameraConfig.Pitch.Max)
Body.PitchStart = math.rad(CameraConfig.Pitch.Initial)
Body.ZoomIn = 0.22
Body.ZoomOut = 0.18
Body.Fall = table.freeze({ Height = 46, Time = 0.55 })
Body.Blend = 1.1
Body.CameraGap = 0.6 -- studs the camera keeps in front of a wall
Body.MinFov = 8

-- The ground direction a move stick points at, for a camera at `yaw` (CameraController: forward (-sin, 0, -cos)).
function Body.moveDirection(yaw: number, move: Vector2): Vector3
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	local v = right * move.X + forward * move.Y
	return if v.Magnitude > 1 then v.Unit else v
end

type Rig = { Right: number, Up: number, Back: number }

-- The third-person camera at zoom 0..1: the shoulder rig blending to the zoomed rig.
function Body.rigPose(pivot: Vector3, yaw: number, pitch: number, zoom: number, rest: Rig, zoomed: Rig): CFrame
	local z = math.clamp(zoom, 0, 1)
	local right = rest.Right + (zoomed.Right - rest.Right) * z
	local up = rest.Up + (zoomed.Up - rest.Up) * z
	local back = rest.Back + (zoomed.Back - rest.Back) * z
	return CFrame.new(pivot) * CFrame.fromOrientation(pitch, yaw, 0) * CFrame.new(right, up, back)
end

local function ease(style: Enum.EasingStyle, direction: Enum.EasingDirection, u: number): number
	return TweenService:GetValue(math.clamp(u, 0, 1), style, direction)
end

function Body.new(options: { Frames: any, Character: any? }): Body
	local frames = options.Frames
	local character = options.Character
	local floor: number = frames.Floor
	local feet: Vector3 = frames.Spawn.Position
	local velocity = Vector3.zero
	local grounded = true
	local yaw = select(2, frames.Spawn:ToOrientation()) :: number
	local pitch = Body.PitchStart
	local zoom = 0
	local zoomFrom, zoomTo, zoomAt, zoomTime = 0, 0, 0, Body.ZoomIn
	local recoil = CameraEffects.newRecoil()
	local shake = CameraEffects.newShake()
	local camera = frames.Wide :: CFrame
	local landAt: number? = nil
	local blendAt: number? = nil
	local arrived = false -- waiting for Arrive (the range opens under the wipe's cover): the wide shot, no walking
	local view = "Third"
	local lastFov = 70
	local query = RaycastParams.new()
	query.FilterType = Enum.RaycastFilterType.Include
	query.FilterDescendantsInstances = { frames.Model }
	query.RespectCanCollide = true

	local self = {} :: Body

	local function groundAt(position: Vector3): number
		local ground = floor
		for _, solid in frames.Solids do
			local localPoint = solid.CFrame:PointToObjectSpace(position)
			local half = solid.Size / 2
			if math.abs(localPoint.X) <= half.X and math.abs(localPoint.Z) <= half.Z then
				local top = solid.Position.Y + half.Y
				if top > ground and position.Y >= top - Body.StepUp then
					ground = top
				end
			end
		end
		return ground
	end

	-- out of the props (unless standing on them), the dummies and the walls
	local function resolve(position: Vector3, blockers: { Vector3 }?): Vector3
		local p = position
		for _, solid in frames.Solids do
			local half = solid.Size / 2
			local top = solid.Position.Y + half.Y
			if p.Y >= top - Body.StepUp then
				continue -- on top of it
			end
			local localPoint = solid.CFrame:PointToObjectSpace(p)
			local ex, ez = half.X + Body.Radius, half.Z + Body.Radius
			if math.abs(localPoint.X) < ex and math.abs(localPoint.Z) < ez then
				local px, pz = ex - math.abs(localPoint.X), ez - math.abs(localPoint.Z)
				if px < pz then
					localPoint = Vector3.new(math.sign(localPoint.X) * ex, localPoint.Y, localPoint.Z)
				else
					localPoint = Vector3.new(localPoint.X, localPoint.Y, math.sign(localPoint.Z) * ez)
				end
				p = solid.CFrame:PointToWorldSpace(localPoint)
			end
		end
		if blockers ~= nil then
			local reach = Body.Radius + Body.DummyRadius
			for _, at in blockers do
				local flat = Vector3.new(p.X - at.X, 0, p.Z - at.Z)
				local d = flat.Magnitude
				if d < reach and math.abs(p.Y - at.Y) < 5.8 then
					local push = if d > 1e-3 then flat / d else Vector3.new(0, 0, 1)
					p = Vector3.new(at.X, p.Y, at.Z) + push * reach
				end
			end
		end
		local bounds = frames.Bounds
		return Vector3.new(math.clamp(p.X, bounds.Min.X, bounds.Max.X), p.Y, math.clamp(p.Z, bounds.Min.Z, bounds.Max.Z))
	end

	local function facing(): CFrame
		return CFrame.new(feet) * CFrame.fromOrientation(0, yaw, 0)
	end

	local function pushCharacter()
		if character ~= nil then
			pcall(function()
				character:SetFeet(facing())
			end)
		end
	end

	function self.Place(_self: Body, at: CFrame)
		feet = at.Position
		yaw = select(2, at:ToOrientation()) :: number
		velocity = Vector3.zero
		grounded = true
		pushCharacter()
	end

	function self.Arrive(_self: Body, land: number, blend: number)
		landAt = land
		blendAt = blend
		arrived = false
		feet = Vector3.new(feet.X, floor + Body.Fall.Height, feet.Z)
		velocity = Vector3.zero
		grounded = false
		camera = frames.Wide
		if character ~= nil then
			pcall(function()
				character:SetAirborne(true)
			end)
		end
		pushCharacter()
	end

	function self.IsArriving(_self: Body, now: number): boolean
		if arrived then
			return false
		end
		return landAt == nil or now < (landAt :: number) or (blendAt ~= nil and now < (blendAt :: number) + Body.Blend)
	end

	local function setZoom(want: boolean, now: number)
		local target = if want then 1 else 0
		if target ~= zoomTo then
			zoomFrom = zoom
			zoomTo = target
			zoomAt = now
			zoomTime = if want then Body.ZoomIn else Body.ZoomOut
		end
		local u = (now - zoomAt) / math.max(zoomTime, 1e-3)
		zoom = zoomFrom + (zoomTo - zoomFrom) * ease(Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, u)
	end

	function self.Step(_self: Body, dt: number, now: number, input: Input): (CFrame, number)
		local step = if dt == dt and dt > 0 then math.min(dt, 0.1) else 0
		view = if input.View == "First" then "First" else "Third"
		-- look
		yaw += input.Look.X
		pitch = math.clamp(pitch + input.Look.Y, Body.PitchMin, Body.PitchMax)
		-- the arrival: the fall, then walking
		local land = landAt
		local falling = not arrived and land ~= nil and now < (land :: number)
		local driven = input.Driven
		if driven ~= nil and not falling then
			feet = driven
			velocity = Vector3.zero
			grounded = driven.Y <= groundAt(driven) + 0.05
			falling = true -- no walking this frame
		end
		if not arrived and land ~= nil then
			local u = 1 - math.clamp(((land :: number) - now) / Body.Fall.Time, 0, 1)
			if now >= (land :: number) then
				feet = Vector3.new(feet.X, floor, feet.Z)
				grounded = true
				velocity = Vector3.zero
				if character ~= nil then
					pcall(function()
						character:SetAirborne(false)
					end)
				end
				if blendAt == nil or now >= (blendAt :: number) + Body.Blend then
					arrived = true
				end
			else
				local height = Body.Fall.Height * (1 - ease(Enum.EasingStyle.Quad, Enum.EasingDirection.In, u))
				feet = Vector3.new(feet.X, floor + height, feet.Z)
			end
		end
		if not falling then
			local wanted = Vector3.zero
			if input.Frozen ~= true then
				wanted = Body.moveDirection(yaw, input.Move) * (input.Speed or Body.RunSpeed)
			end
			local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
			local accel = (if grounded then Body.Accel else Body.AirAccel) * step
			local delta = wanted - horizontal
			if delta.Magnitude > accel then
				delta = delta.Unit * accel
			end
			horizontal += delta
			local vy = velocity.Y
			if grounded and input.Jump and input.Frozen ~= true then
				vy = Body.JumpVelocity
				grounded = false
				if character ~= nil then
					pcall(function()
						character:SetAirborne(true)
					end)
				end
			end
			if not grounded then
				vy -= (if vy > 0 then Body.Gravity else Body.FallGravity) * step
				vy = math.max(vy, -MOVE.TerminalVelocity)
			end
			velocity = Vector3.new(horizontal.X, vy, horizontal.Z)
			local moved = resolve(feet + velocity * step, input.Blockers)
			local ground = groundAt(moved)
			if moved.Y <= ground then
				if not grounded and character ~= nil then
					pcall(function()
						character:SetAirborne(false)
					end)
				end
				moved = Vector3.new(moved.X, ground, moved.Z)
				grounded = true
				velocity = Vector3.new(velocity.X, 0, velocity.Z)
			elseif grounded and moved.Y > ground + 0.05 then
				-- walked off a crate
				grounded = false
				if character ~= nil then
					pcall(function()
						character:SetAirborne(true)
					end)
				end
			end
			feet = moved
		end
		pushCharacter()
		-- zoom, recoil, shake
		setZoom(input.Zoom == true and arrived, now)
		local kick = CameraEffects.stepRecoil(recoil, step)
		CameraEffects.stepShake(shake, step)
		-- the pose
		local zoomed: Rig = if input.Scope == true
			then Body.ScopeRig
			else { Right = Body.Rig.Right * 0.6, Up = Body.Rig.Up * 0.7, Back = math.max(2.5, Body.Rig.Back + (input.ZoomBoom or -6)) }
		local pose: CFrame
		local aimPitch = pitch + kick
		if view == "First" then
			pose = CFrame.new(feet + Vector3.new(0, Body.EyeHeight, 0)) * CFrame.fromOrientation(aimPitch, yaw, 0)
		else
			local pivot = feet + Vector3.new(0, Body.Pivot, 0)
			pose = Body.rigPose(pivot, yaw, aimPitch, zoom, Body.Rig, zoomed)
			-- in front of walls (the hall only)
			local reach = pose.Position - pivot
			if reach.Magnitude > 1e-3 then
				local hit = Workspace:Raycast(pivot, reach, query)
				if hit ~= nil then
					local d = math.max(0.4, hit.Distance - Body.CameraGap)
					pose = pose.Rotation + (pivot + reach.Unit * d)
				end
			end
		end
		-- the arrival's wide shot blends into it
		local blend = blendAt
		if not arrived and blend ~= nil then
			local u = ease(Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut, (now - (blend :: number)) / Body.Blend)
			local wide = CFrame.lookAt((frames.Wide :: CFrame).Position, frames.WideLook)
			pose = wide:Lerp(pose, u)
		elseif not arrived then
			pose = CFrame.lookAt((frames.Wide :: CFrame).Position, frames.WideLook)
		end
		local intensity = CameraEffects.shakeIntensity(shake, input.ShakeScale or 1)
		pose = CameraEffects.applyShake(pose, shake.Time, intensity)
		camera = pose
		local fov = math.max(Body.MinFov, input.Fov - (input.ZoomFov or 0) * zoom)
		lastFov = fov
		return pose, fov
	end

	function self.GetFeet(_self: Body): Vector3
		return feet
	end

	function self.GetFacing(_self: Body): CFrame
		return facing()
	end

	function self.GetVelocity(_self: Body): Vector3
		return velocity
	end

	function self.IsGrounded(_self: Body): boolean
		return grounded
	end

	function self.GetZoom(_self: Body): number
		return zoom
	end

	function self.GetYawPitch(_self: Body): (number, number)
		return yaw, pitch
	end

	-- the rendered camera's centre ray (recoil and shake included, as the match's GetAimRay)
	function self.GetAimRay(_self: Body): (Vector3, Vector3)
		return camera.Position, camera.LookVector
	end

	function self.GetCamera(_self: Body): CFrame
		return camera
	end

	function self.Kick(_self: Body, amount: number)
		if type(amount) == "number" and amount > 0 then
			CameraEffects.addRecoil(recoil, amount)
		end
	end

	function self.Shake(_self: Body, amount: number, distance: number?)
		CameraEffects.addShake(shake, amount, distance)
	end

	function self.Describe(_self: Body): { [string]: any }
		return {
			Feet = feet,
			Velocity = velocity,
			Grounded = grounded,
			Yaw = math.deg(yaw),
			Pitch = math.deg(pitch),
			Zoom = zoom,
			View = view,
			Arrived = arrived,
			Fov = lastFov,
			Camera = camera.Position,
		}
	end

	return self
end

return table.freeze(Body)
