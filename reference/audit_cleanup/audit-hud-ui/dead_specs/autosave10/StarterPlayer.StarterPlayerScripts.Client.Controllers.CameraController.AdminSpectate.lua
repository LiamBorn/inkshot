--!strict
--[[
	AdminSpectate — (admin dashboard 2026-10-14, movement helper; PLAN §5.2 N13) the `spectate` power's camera.

	While the server-written Player attribute AdminSpectate holds a UserId (a string; CONTRACT §2) and that player has a
	character in the world, the camera follows that character in the third person, in the lobby and in a match:
	  * orbit: the mouse (a locked mouse: any move; a free mouse: drag with either button on the open 3D area, measured
	    from the cursor because a free mouse reports no Delta: live check 2026-10-14), the wheel (zoom), a pad's right
	    stick, a finger drag; it starts behind the target, looking down a little;
	  * the lens stays in front of walls between the target and the camera (one ray, characters excluded);
	  * the admin's own look input is muted meanwhile (CameraController:SetLookScale(LookScaleKey, 0)), so the mouse
	    turns the spectate camera and not the admin's aim.
	Precedence: a render step bound at Camera + 10 (RenderName), after every camera writer (LobbyWalk Camera - 1,
	CameraController Camera + 1, LobbyView / Showroom / MapController / MatchEndShow / WeaponController Camera + 2,
	SubSpecialController Camera + 3), writes the camera last in each frame. No mode is changed: the lobby and match
	cameras keep running underneath, so clearing the attribute gives the camera straight back (their next frame). An
	owner that wrote the camera once (not every frame) gets its last pose back (the CFrame it wrote before the
	spectate's write, restored on release), and the CameraType is put back if this module had to change it.
	No target (a bad id, yourself, the player left, no character: e.g. in the lobby): the current camera is kept and the
	character is looked for again every RetrySeconds. A target that loses its character (splatted, respawning) is held at
	its last pose for HoldSeconds, then the camera is given back until a character shows up again.
	Pure parts for specs: parseUserId, findTarget, newTrack / track, newOrbit / turn / yawBehind, dragDelta, focusOf,
	poseAt, clearDistance. start(deps) runs it (CameraController:Start); inspect() returns its state (CameraController's
	GetDebugState().AdminSpectate).
	Owner: admin dashboard movement helper (reference/admin_dashboard/build/agents/movement/CHANGES.md).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AdminSpectate = {}

AdminSpectate.Tuning = table.freeze({
	Attribute = "AdminSpectate", -- Player attribute (server-written): the watched player's UserId as a string
	RenderName = "InkwaveAdminSpectate",
	Priority = Enum.RenderPriority.Camera.Value + 10, -- after every camera writer (Camera - 1 .. Camera + 3)
	LookScaleKey = "AdminSpectate", -- CameraController:SetLookScale key: the admin's own aim stays still meanwhile
	RetrySeconds = 1, -- the target's character is looked for again this often while there is none
	HoldSeconds = 8, -- a lost character (splatted, respawning) is held at its last pose this long
	RootName = "HumanoidRootPart",
	FocusHeight = 1.6, -- studs above the root centre that the camera orbits
	FocusRate = 18, -- 1/s: the focus eases after the root (a snap on a new character or past SnapDistance)
	SnapDistance = 30,
	Distance = 14, -- studs from the focus at the start
	MinDistance = 6,
	MaxDistance = 40,
	WheelStep = 2, -- studs per wheel notch
	Pitch = -18, -- degrees at the start (looking down a little)
	MinPitch = -75,
	MaxPitch = 45,
	MouseRadiansPerPixel = 0.0055,
	TouchRadiansPerPixel = 0.0075,
	StickRadiansPerSecond = 3.2,
	StickDeadzone = 0.2,
	CollisionMargin = 0.6, -- studs the lens stays in front of geometry between the focus and the camera
	MinCollisionDistance = 0.5,
})

local T = AdminSpectate.Tuning

export type Lookup = (userId: number) -> any -- Players:GetPlayerByUserId (or a fake in specs)
export type Cast = (origin: Vector3, direction: Vector3) -> number? -- the hit distance, or nil

export type Track = {
	UserId: number?,
	Character: Model?,
	Root: BasePart?,
	NextLookup: number, -- os.clock of the next lookup while there is no character
	LostAt: number?, -- when the followed character went away (the hold)
	Lookups: number,
}

export type Orbit = {
	Yaw: number, -- radians about +Y (positive = turn left), CameraController's convention
	Pitch: number, -- radians, positive = up
	Distance: number,
}

export type Deps = {
	SetLookScale: ((scale: number?) -> ())?, -- CameraController:SetLookScale(LookScaleKey, scale)
}

--[[
	The watched UserId from the attribute value: a non-zero whole number (a string of digits, "-" allowed for Studio's
	test players, or a number). Your own id (`localUserId`) is nil: watching yourself is off. nil = off or invalid.
]]
function AdminSpectate.parseUserId(value: any, localUserId: number?): number?
	local id: number? = nil
	if type(value) == "number" then
		id = value
	elseif type(value) == "string" then
		local digits = string.match(value, "^%s*(%-?%d+)%s*$")
		id = if digits ~= nil then tonumber(digits) else nil
	end
	if id == nil or id ~= id or math.abs(id) == math.huge or id == 0 or id % 1 ~= 0 then
		return nil
	end
	if localUserId ~= nil and id == localUserId then
		return nil
	end
	return id
end

--[[
	The root part and character of `userId` (found through `lookup`) when the character is a Model in the Workspace with
	a BasePart RootName. Otherwise nil, nil (no player, no character: the lobby).
]]
function AdminSpectate.findTarget(userId: number?, lookup: Lookup): (BasePart?, Model?)
	if userId == nil then
		return nil, nil
	end
	local player = lookup(userId)
	if player == nil then
		return nil, nil
	end
	local character = player.Character
	if typeof(character) ~= "Instance" or not character:IsA("Model") or not character:IsDescendantOf(Workspace) then
		return nil, nil
	end
	local root = character:FindFirstChild(T.RootName)
	if root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	return root, character
end

function AdminSpectate.newTrack(): Track
	return { UserId = nil, Character = nil, Root = nil, NextLookup = -math.huge, LostAt = nil, Lookups = 0 }
end

--[[
	One frame of target tracking at `now` (seconds) for `userId`. Returns
	  "Follow", root   the target's character is in the world (looked for at most every RetrySeconds while missing;
	                   at once when the followed one goes away)
	  "Hold", nil      the followed character went away less than HoldSeconds ago (keep the last pose)
	  "Idle", nil      nothing to watch: the current camera stays
	A different userId starts over.
]]
function AdminSpectate.track(track: Track, now: number, userId: number?, lookup: Lookup): (string, BasePart?)
	if userId ~= track.UserId then
		track.UserId = userId
		track.Character = nil
		track.Root = nil
		track.NextLookup = -math.huge
		track.LostAt = nil
	end
	if userId == nil then
		return "Idle", nil
	end
	local root = track.Root
	local character = track.Character
	if root ~= nil and character ~= nil then
		local player = lookup(userId)
		if
			player ~= nil
			and player.Character == character
			and root.Parent ~= nil
			and root:IsDescendantOf(character)
			and character:IsDescendantOf(Workspace)
		then
			return "Follow", root
		end
		track.Root = nil
		track.Character = nil
		track.LostAt = now
		track.NextLookup = now -- look for the new character at once
	end
	if now >= track.NextLookup then
		track.NextLookup = now + T.RetrySeconds
		track.Lookups += 1
		local found, model = AdminSpectate.findTarget(userId, lookup)
		if found ~= nil and model ~= nil then
			track.Root = found
			track.Character = model
			track.LostAt = nil
			return "Follow", found
		end
	end
	local lostAt = track.LostAt
	if lostAt ~= nil and now - lostAt < T.HoldSeconds then
		return "Hold", nil
	end
	return "Idle", nil
end

function AdminSpectate.newOrbit(): Orbit
	return { Yaw = 0, Pitch = math.rad(T.Pitch), Distance = T.Distance }
end

-- The yaw that looks along `look` (flattened): put the orbit behind a target facing `look`.
function AdminSpectate.yawBehind(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

-- Turns the orbit by `dx` radians to the right and `dy` up (pitch clamped), and moves it `zoom` studs closer (clamped).
function AdminSpectate.turn(orbit: Orbit, dx: number, dy: number, zoom: number?)
	if dx == dx and math.abs(dx) < math.huge then
		orbit.Yaw = (orbit.Yaw - dx) % (2 * math.pi)
	end
	if dy == dy and math.abs(dy) < math.huge then
		orbit.Pitch = math.clamp(orbit.Pitch + dy, math.rad(T.MinPitch), math.rad(T.MaxPitch))
	end
	if zoom ~= nil and zoom == zoom and math.abs(zoom) < math.huge then
		orbit.Distance = math.clamp(orbit.Distance - zoom, T.MinDistance, T.MaxDistance)
	end
end

-- (live check 2026-10-14) The cursor's move since `last` in pixels (zero for a drag's first sample): a free mouse's
-- InputObject.Delta stays zero, so a drag is measured from UserInputService:GetMouseLocation (as LobbyWalk does).
function AdminSpectate.dragDelta(last: Vector2?, at: Vector2): Vector2
	return if last ~= nil then at - last else Vector2.zero
end

-- The point the camera orbits: FocusHeight above the root centre.
function AdminSpectate.focusOf(root: BasePart): Vector3
	return root.Position + Vector3.new(0, T.FocusHeight, 0)
end

-- The camera looking at `focus` from the orbit's yaw / pitch, `distance` studs away (default the orbit's distance).
function AdminSpectate.poseAt(focus: Vector3, orbit: Orbit, distance: number?): CFrame
	local forward = CFrame.fromOrientation(orbit.Pitch, orbit.Yaw, 0).LookVector
	local position = focus - forward * (distance or orbit.Distance)
	return CFrame.lookAt(position, focus)
end

-- The orbit distance, shortened so the lens stays CollisionMargin in front of what `cast` hits from the focus outward.
function AdminSpectate.clearDistance(focus: Vector3, orbit: Orbit, cast: Cast?): number
	local distance = orbit.Distance
	if cast == nil then
		return distance
	end
	local forward = CFrame.fromOrientation(orbit.Pitch, orbit.Yaw, 0).LookVector
	local hit = cast(focus, -forward * (distance + T.CollisionMargin))
	if hit ~= nil and hit == hit then
		distance = math.clamp(hit - T.CollisionMargin, T.MinCollisionDistance, distance)
	end
	return distance
end

local function samePose(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 1 - 1e-6
end

local running: (() -> { [string]: any })? = nil

-- The running spectate's state (nil before start): CameraController:GetDebugState().AdminSpectate.
function AdminSpectate.inspect(): { [string]: any }?
	local inspect = running
	return if inspect ~= nil then inspect() else nil
end

--[[
	Runs the spectate camera for the local player (client only). Returns the cleanup (CameraController's maid): it gives
	the camera back and disconnects everything.
]]
function AdminSpectate.start(deps: Deps): () -> ()
	local player = Players.LocalPlayer
	if player == nil or not RunService:IsClient() then
		return function() end
	end
	local localPlayer: Player = player
	local track = AdminSpectate.newTrack()
	local orbit = AdminSpectate.newOrbit()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local state = {
		UserId = nil :: number?,
		Bound = false,
		Mode = "Idle",
		Root = nil :: BasePart?,
		Focus = nil :: Vector3?,
		AimedFor = nil :: number?, -- the UserId the orbit was put behind
		LastWritten = nil :: CFrame?,
		OwnerCFrame = nil :: CFrame?, -- the camera an owner wrote before our last write (given back on release)
		RestoreType = nil :: Enum.CameraType?,
		Stick = Vector2.zero,
		Dragging = false,
		DragLast = nil :: Vector2?, -- (live check 2026-10-14) the cursor at the drag's last sample (a free mouse)
		Muted = false,
		Writes = 0,
	}
	local inputConnections: { RBXScriptConnection } = {}

	local function lookup(id: number): any
		return Players:GetPlayerByUserId(id)
	end

	local function cast(origin: Vector3, direction: Vector3): number?
		local result = Workspace:Raycast(origin, direction, params)
		return if result ~= nil then result.Distance else nil
	end

	local function setMuted(on: boolean)
		if state.Muted == on then
			return
		end
		state.Muted = on
		local set = deps.SetLookScale
		if set ~= nil then
			pcall(set, if on then 0 else nil)
		end
	end

	-- Hands the camera back: a write-once owner gets its last pose, the CameraType is restored if we changed it.
	local function giveBack()
		local camera = Workspace.CurrentCamera
		local written = state.LastWritten
		local owner = state.OwnerCFrame
		if camera ~= nil and written ~= nil and owner ~= nil and samePose(camera.CFrame, written) then
			camera.CFrame = owner
		end
		local restoreType = state.RestoreType
		if camera ~= nil and restoreType ~= nil then
			camera.CameraType = restoreType
		end
		state.LastWritten = nil
		state.OwnerCFrame = nil
		state.RestoreType = nil
		state.Root = nil
		state.Focus = nil
		setMuted(false)
	end

	local function onInputChanged(input: InputObject, processed: boolean)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
			local k = T.MouseRadiansPerPixel
			if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
				AdminSpectate.turn(orbit, input.Delta.X * k, -input.Delta.Y * k)
			elseif state.Dragging then
				-- (live check 2026-10-14) a free mouse's Delta stays zero: the drag is measured from the cursor
				local at = UserInputService:GetMouseLocation()
				local moved = AdminSpectate.dragDelta(state.DragLast, at)
				state.DragLast = at
				AdminSpectate.turn(orbit, moved.X * k, -moved.Y * k)
			end
		elseif kind == Enum.UserInputType.MouseWheel then
			if not processed then
				AdminSpectate.turn(orbit, 0, 0, input.Position.Z * T.WheelStep)
			end
		elseif kind == Enum.UserInputType.Touch then
			if not processed then
				local k = T.TouchRadiansPerPixel
				AdminSpectate.turn(orbit, input.Delta.X * k, -input.Delta.Y * k)
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			state.Stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end

	local function onInputBegan(input: InputObject, processed: boolean)
		local kind = input.UserInputType
		if (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2) and not processed then
			state.Dragging = true
			state.DragLast = UserInputService:GetMouseLocation()
		end
	end

	local function onInputEnded(input: InputObject, _processed: boolean)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 then
			state.Dragging = state.Dragging
				and (
					UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
					or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
				)
			if not state.Dragging then
				state.DragLast = nil
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			state.Stick = Vector2.zero
		end
	end

	local function step(dt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local mode, root = AdminSpectate.track(track, os.clock(), state.UserId, lookup)
		state.Mode = mode
		if mode == "Follow" and root ~= nil then
			local wanted = AdminSpectate.focusOf(root)
			if root ~= state.Root then
				state.Root = root
				local exclude: { Instance } = {}
				if root.Parent ~= nil then
					table.insert(exclude, root.Parent :: Instance)
				end
				if localPlayer.Character ~= nil then
					table.insert(exclude, localPlayer.Character :: Instance)
				end
				params.FilterDescendantsInstances = exclude
				if state.AimedFor ~= state.UserId then
					state.AimedFor = state.UserId
					orbit.Yaw = AdminSpectate.yawBehind(root.CFrame.LookVector)
					orbit.Pitch = math.rad(T.Pitch)
				end
				state.Focus = wanted
			end
			local focus = state.Focus
			if focus == nil or (wanted - focus).Magnitude > T.SnapDistance then
				state.Focus = wanted
			else
				state.Focus = focus:Lerp(wanted, 1 - math.exp(-T.FocusRate * math.max(dt, 0)))
			end
		end
		local focus = state.Focus
		if mode == "Idle" or focus == nil then
			if state.LastWritten ~= nil or state.Muted then
				giveBack()
			end
			return
		end
		setMuted(true)
		-- an owner wrote the camera since our last write: remember its pose (given back on release)
		local written = state.LastWritten
		if written == nil or not samePose(camera.CFrame, written) then
			state.OwnerCFrame = camera.CFrame
		end
		local stick = state.Stick
		if stick.Magnitude > T.StickDeadzone then
			local k = T.StickRadiansPerSecond * math.max(dt, 0)
			AdminSpectate.turn(orbit, stick.X * k, stick.Y * k)
		end
		local pose = AdminSpectate.poseAt(focus, orbit, AdminSpectate.clearDistance(focus, orbit, cast))
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			if state.RestoreType == nil then
				state.RestoreType = camera.CameraType
			end
			camera.CameraType = Enum.CameraType.Scriptable
		end
		camera.CFrame = pose
		camera.Focus = CFrame.new(focus)
		state.LastWritten = pose
		state.Writes += 1
	end

	local function bind()
		if state.Bound then
			return
		end
		state.Bound = true
		RunService:BindToRenderStep(T.RenderName, T.Priority, step)
		table.insert(inputConnections, UserInputService.InputChanged:Connect(onInputChanged))
		table.insert(inputConnections, UserInputService.InputBegan:Connect(onInputBegan))
		table.insert(inputConnections, UserInputService.InputEnded:Connect(onInputEnded))
	end

	local function release()
		if not state.Bound then
			return
		end
		state.Bound = false
		RunService:UnbindFromRenderStep(T.RenderName)
		for _, connection in inputConnections do
			connection:Disconnect()
		end
		table.clear(inputConnections)
		giveBack()
		AdminSpectate.track(track, os.clock(), nil, lookup) -- forget the target
		state.Mode = "Idle"
		state.AimedFor = nil
		state.Stick = Vector2.zero
		state.Dragging = false
		state.DragLast = nil
	end

	local function refresh()
		local id = AdminSpectate.parseUserId(localPlayer:GetAttribute(T.Attribute), localPlayer.UserId)
		state.UserId = id
		if id ~= nil then
			bind()
		else
			release()
		end
	end

	local attributeConnection = localPlayer:GetAttributeChangedSignal(T.Attribute):Connect(refresh)
	refresh()

	running = function()
		return {
			UserId = state.UserId,
			Bound = state.Bound,
			Mode = state.Mode,
			Target = if state.Root ~= nil then state.Root:GetFullName() else nil,
			Muted = state.Muted,
			Writes = state.Writes,
			Lookups = track.Lookups,
			Yaw = math.deg(orbit.Yaw),
			Pitch = math.deg(orbit.Pitch),
			Distance = orbit.Distance,
		}
	end

	return function()
		attributeConnection:Disconnect()
		release()
		running = nil
	end
end

return AdminSpectate
