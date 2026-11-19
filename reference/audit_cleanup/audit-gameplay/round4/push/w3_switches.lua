-- audit-gameplay Round 4 window 3: cg#50 + cg#51 behind switches whose default keeps today's behaviour (attributes on the
-- CameraController module: RawFrameVelocity, NoPadAssistOnMouse; unset = off). Three scripts, each checksum-gated.
-- BEFORE sums from the live read: CameraController 321486699, InputProcessor 1941637800, InputController 4111210571.
local DRY = true
local edit = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local results = {}
local function run(path, before, hunks, expect)
	local r = edit(path, before, hunks, { Raw = true, DryRun = DRY, Expect = expect })
	table.insert(results, r)
	return string.sub(r, 1, 2) == "OK" or string.sub(r, 1, 3) == "DRY"
end
local ok = run("StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.InputProcessor", 1941637800, {
	{
		[==[<T>_menuLook: boolean, -- (2026-10-18, lobby camera) SetMenuLook: the Menu context gets the Gameplay look
]==],
		[==[<T>_menuLook: boolean, -- (2026-10-18, lobby camera) SetMenuLook: the Menu context gets the Gameplay look
<T>_lookFromMouse: boolean, -- (audit 2026-11-13, cg#51) mouse movement fed the look since the last ConsumeLookDelta
]==],
	},
	{
		[==[<T><T>_menuLook = false,
<T><T>_suppressed = {},]==],
		[==[<T><T>_menuLook = false,
<T><T>_lookFromMouse = false,
<T><T>_suppressed = {},]==],
	},
	{
		[==[<T>local scale = math.rad(InputConfig.Mouse.DegreesPerPixel) * self._settings.MouseSensitivity
<T>self._lookYaw -= delta.X * scale
<T>self._lookPitch -= delta.Y * scale * lookSign(self)
end]==],
		[==[<T>local scale = math.rad(InputConfig.Mouse.DegreesPerPixel) * self._settings.MouseSensitivity
<T>self._lookYaw -= delta.X * scale
<T>self._lookPitch -= delta.Y * scale * lookSign(self)
<T>self._lookFromMouse = true -- (audit 2026-11-13, cg#51) any size, even below the device switch's 2 px
end]==],
	},
	{
		[==[-- Look since the last call, radians (yaw, pitch), sensitivity and invert applied. Clears it.
function Processor.ConsumeLookDelta(self: InputProcessor): Vector2
<T>local delta = Vector2.new(self._lookYaw, self._lookPitch)
<T>self._lookYaw = 0
<T>self._lookPitch = 0
<T>return delta
end]==],
		[==[-- Look since the last call, radians (yaw, pitch), sensitivity and invert applied. Clears it.
-- (audit 2026-11-13, cg#51) The second value: true when mouse movement fed that look (any size, even below the device
-- switch's threshold), so pad aim assist can stand down on mouse frames. It clears too.
function Processor.ConsumeLookDelta(self: InputProcessor): (Vector2, boolean)
<T>local delta = Vector2.new(self._lookYaw, self._lookPitch)
<T>local fromMouse = self._lookFromMouse
<T>self._lookYaw = 0
<T>self._lookPitch = 0
<T>self._lookFromMouse = false
<T>return delta, fromMouse
end]==],
	},
}, EXPECT_IP)
if not ok then return table.concat(results, "\n") end
ok = run("StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController", 4111210571, {
	{
		[==[function InputController:ConsumeLookDelta(): Vector2
<T>return processor:ConsumeLookDelta()
end]==],
		[==[function InputController:ConsumeLookDelta(): (Vector2, boolean)
<T>return processor:ConsumeLookDelta() -- (audit 2026-11-13, cg#51) + whether mouse movement fed it
end]==],
	},
}, EXPECT_IC)
if not ok then return table.concat(results, "\n") end
ok = run("StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController", 321486699, {
	{
		[==[<T>SteerTimer = 0,
]==],
		[==[<T>SteerTimer = 0,
<T>MouseLook = false, -- (audit 2026-11-13, cg#51) this frame's look came (partly) from the mouse
]==],
	},
	{
		[==[local function subjectVelocity(root: BasePart, feet: Vector3, dt: number): Vector3
<T>if not root.Anchored then
<T><T>return root.AssemblyLinearVelocity
<T>end
<T>-- Kinematic motion (scripted flights) has no assembly velocity: use the frame difference.
<T>local previous = lastFeet
<T>if previous ~= nil and dt > 0 then
<T><T>return (feet - previous) / dt
<T>end
<T>return Vector3.zero
end]==],
		[==[-- (audit 2026-11-13, Round 4, cg#50) The velocity of an anchored (scripted) subject from two feet positions: over the
-- clamped step `dt` as before; with the switch "RawFrameVelocity" on this module (unset = off, today's) over the raw
-- frame time, so a frame longer than FOLLOW.MaxFrameDt (a hitch) no longer reads up to 5x too fast. Pure (specs).
local function kinematicVelocity(previous: Vector3?, feet: Vector3, dt: number, frameDt: number?, raw: boolean): Vector3
<T>local span = if raw and frameDt ~= nil then frameDt else dt
<T>if previous ~= nil and span > 0 then
<T><T>return (feet - previous) / span
<T>end
<T>return Vector3.zero
end
CameraController._kinematicVelocity = kinematicVelocity -- specs

local function subjectVelocity(root: BasePart, feet: Vector3, dt: number, frameDt: number?): Vector3
<T>if not root.Anchored then
<T><T>return root.AssemblyLinearVelocity
<T>end
<T>-- Kinematic motion (scripted flights) has no assembly velocity: use the frame difference.
<T>return kinematicVelocity(lastFeet, feet, dt, frameDt, script:GetAttribute("RawFrameVelocity") == true)
end]==],
	},
	{
		[==[<T>local strength = AimSolver.deviceStrength(device, SettingsController:GetValue("AimAssist") == true, adminAim)
]==],
		[==[<T>local strength = AimSolver.deviceStrength(device, SettingsController:GetValue("AimAssist") == true, adminAim)
<T>-- (audit 2026-11-13, Round 4, cg#51) switch "NoPadAssistOnMouse" on this module (unset = off, today's): a frame whose
<T>-- look came from the mouse gets no pad assist (with a pad plugged in, slow mouse moves under the 2 px device switch
<T>-- kept it); the admin Auto Aim power keeps its assist on mouse and keyboard, as designed
<T>if assist.MouseLook and not adminAim and script:GetAttribute("NoPadAssistOnMouse") == true then
<T><T>strength = 0
<T>end
]==],
	},
	{
		[==[local function stepFollow(dt: number, root: BasePart, lookDelta: Vector2, recoilKick: number): (CFrame, Vector3)
<T>local feet = Subject.feetPosition(root, feetOffsetOverride)
<T>local velocity = subjectVelocity(root, feet, dt)]==],
		[==[local function stepFollow(dt: number, root: BasePart, lookDelta: Vector2, recoilKick: number, frameDt: number?): (CFrame, Vector3)
<T>local feet = Subject.feetPosition(root, feetOffsetOverride)
<T>local velocity = subjectVelocity(root, feet, dt, frameDt) -- (audit 2026-11-13, cg#50) + the raw frame time]==],
	},
	{
		[==[<T>local lookDelta = InputController:ConsumeLookDelta() + scriptedLook]==],
		[==[<T>local consumedLook, mouseLook = InputController:ConsumeLookDelta()
<T>assist.MouseLook = mouseLook == true -- (audit 2026-11-13, cg#51) for applyLook's NoPadAssistOnMouse switch
<T>local lookDelta = consumedLook + scriptedLook]==],
	},
	{
		[==[<T><T><T>cframe, focusPoint = stepFollow(dt, root, lookDelta, recoilKick)]==],
		[==[<T><T><T>cframe, focusPoint = stepFollow(dt, root, lookDelta, recoilKick, frameDt)]==],
	},
}, EXPECT_CC)
return table.concat(results, "\n")
