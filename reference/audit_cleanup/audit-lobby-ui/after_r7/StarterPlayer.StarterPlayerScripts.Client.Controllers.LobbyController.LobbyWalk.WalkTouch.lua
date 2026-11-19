--!strict
--[[
	WalkTouch — touch controls for the lobby plate (LobbyController.LobbyWalk): a thumbstick that appears where a
	thumb lands on the open 3D area of the screen's left part, and a JUMP button low on the right (clear of the lobby's
	bottom plates). Touches on the lobby's buttons never reach it (the engine's processed flag, LobbyWalk); every other
	touch is the camera's drag.
	(2026-11-03, lobby Roblox camera; reference/lobby_camera/roblox/CHANGES.md) SetCameraSink(true) (LobbyWalk's "Roblox"
	style): an invisible Active frame over the stick zone takes the thumb itself (its InputBegan, like Roblox's own
	TouchThumbstick) and sinks it, so Roblox's touch camera never turns with the stick; every other finger drags /
	pinches Roblox's camera. The frame shows only while touch is the last input (a touch laptop's mouse keeps the
	whole screen). Off = the 2026-10-12 behaviour (LobbyWalk claims the thumb from UserInputService).
	(audit 2026-11-14, round 7, client_ui_lobby#42) the ModuleScript's attribute SafeInsets (unset = as before): the stick's
	base is placed in the gui's own space (the touch position minus the gui's AbsolutePosition, as an input-to-gui
	conversion goes), which differs only where the gui does not start at the screen's corner. The gui is notch-safe
	already (IgnoreGuiInset = true gives DeviceSafeInsets; set explicitly with the switch), so JUMP is inside the safe
	area either way. JUMP (92 px) and the base (140 px) are over 44 pt already.
	Owner: lobby plate (2026-10-12).
]]

local WalkTouch = {}

WalkTouch.Tuning = table.freeze({
	GuiName = "InkLobbyWalkTouch",
	DisplayOrder = -5, -- under the lobby's screens: their buttons stay on top
	StickZoneX = 0.45, -- a touch starting left of this (scale) and below StickZoneY is the stick
	StickZoneY = 0.25,
	StickRadius = 60, -- px: full push
	BaseSize = 140,
	KnobSize = 64,
	JumpPosition = UDim2.fromScale(0.905, 0.7),
	JumpSize = 92,
	Ink = Color3.fromRGB(178, 240, 44),
})

local T = WalkTouch.Tuning

local UserInputService = game:GetService("UserInputService")

export type Touch = {
	Move: Vector2, -- x right, y forward, magnitude <= 1
	Jump: boolean,
	Claim: (self: Touch, input: InputObject, viewport: Vector2) -> boolean,
	Changed: (self: Touch, input: InputObject) -> boolean,
	Ended: (self: Touch, input: InputObject) -> boolean,
	SetVisible: (self: Touch, visible: boolean) -> (),
	SetCameraSink: (self: Touch, on: boolean) -> (), -- (2026-11-03) the stick zone sinks its thumb (Roblox's camera)
	Destroy: (self: Touch) -> (),
}

-- The stick's push for a thumb `offset` px from where it landed (screen y down = backward).
function WalkTouch.push(offset: Vector2, radius: number): Vector2
	local length = offset.Magnitude
	if length < 1e-3 then
		return Vector2.zero
	end
	local scale = math.min(length, radius) / radius
	local unit = offset / length
	return Vector2.new(unit.X * scale, -unit.Y * scale)
end

-- Whether a touch landing at `position` (px) starts the stick.
function WalkTouch.inStickZone(position: Vector2, viewport: Vector2): boolean
	return position.X < viewport.X * T.StickZoneX and position.Y > viewport.Y * T.StickZoneY
end

local function circle(parent: Instance, name: string, size: number, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

function WalkTouch.new(parent: Instance): Touch
	local gui = Instance.new("ScreenGui")
	gui.Name = T.GuiName
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local safe = script:GetAttribute("SafeInsets") == true -- (audit 2026-11-14, round 7, client_ui_lobby#42)
	if safe then
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end
	gui.DisplayOrder = T.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local base = circle(gui, "StickBase", T.BaseSize, Color3.new(0, 0, 0), 0.6)
	base.Visible = false
	local ring = Instance.new("UIStroke")
	ring.Color = Color3.new(1, 1, 1)
	ring.Transparency = 0.35
	ring.Thickness = 3
	ring.Parent = base
	local knob = circle(base, "Knob", T.KnobSize, Color3.new(1, 1, 1), 0.15)
	knob.Position = UDim2.fromScale(0.5, 0.5)

	local jump = Instance.new("TextButton")
	jump.Name = "Jump"
	jump.AnchorPoint = Vector2.new(0.5, 0.5)
	jump.Position = T.JumpPosition
	jump.Size = UDim2.fromOffset(T.JumpSize, T.JumpSize)
	jump.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	jump.BackgroundTransparency = 0.35
	jump.AutoButtonColor = false
	jump.Selectable = false
	jump.Text = "JUMP"
	jump.Font = Enum.Font.FredokaOne
	jump.TextSize = 22
	jump.TextColor3 = Color3.new(1, 1, 1)
	local jumpCorner = Instance.new("UICorner")
	jumpCorner.CornerRadius = UDim.new(0.5, 0)
	jumpCorner.Parent = jump
	local jumpRing = Instance.new("UIStroke")
	jumpRing.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	jumpRing.Color = T.Ink
	jumpRing.Thickness = 3
	jumpRing.Parent = jump
	jump.Parent = gui

	-- (2026-11-03) the stick zone that sinks its thumb (SetCameraSink): under the base and the JUMP button
	local zone = Instance.new("Frame")
	zone.Name = "StickZone"
	zone.BackgroundTransparency = 1
	zone.BorderSizePixel = 0
	zone.Active = true
	zone.Position = UDim2.fromScale(0, T.StickZoneY)
	zone.Size = UDim2.fromScale(T.StickZoneX, 1 - T.StickZoneY)
	zone.ZIndex = 0
	zone.Visible = false
	zone.Parent = gui
	gui.Parent = parent

	local self = {} :: Touch
	self.Move = Vector2.zero
	self.Jump = false
	local stick: InputObject? = nil
	local centre = Vector2.zero
	local jumpTouch: InputObject? = nil
	local sinkOn = false
	local lastTouch = UserInputService:GetLastInputType() == Enum.UserInputType.Touch

	-- the zone shows while sinking and touch is the last input (or there is no mouse at all)
	local function refreshZone()
		zone.Visible = sinkOn and (lastTouch or not UserInputService.MouseEnabled)
	end
	local lastInputConnection = UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
		lastTouch = kind == Enum.UserInputType.Touch
		refreshZone()
	end)

	local function release()
		stick = nil
		self.Move = Vector2.zero
		base.Visible = false
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end

	jump.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			jumpTouch = input
			self.Jump = true
		end
	end)
	jump.InputEnded:Connect(function(input: InputObject)
		if input == jumpTouch then
			jumpTouch = nil
			self.Jump = false
		end
	end)

	-- the stick takes `input` (a touch landing at `position`)
	local function take(input: InputObject, position: Vector2)
		stick = input
		centre = position
		local at = if safe then position - gui.AbsolutePosition else position -- (audit 2026-11-14, round 7, client_ui_lobby#42) the inset gui's space
		base.Position = UDim2.fromOffset(at.X, at.Y)
		base.Visible = true
		self.Move = Vector2.zero
	end

	function self.Claim(_self: Touch, input: InputObject, viewport: Vector2): boolean
		if stick ~= nil or not gui.Enabled then
			return false
		end
		local position = Vector2.new(input.Position.X, input.Position.Y)
		if not WalkTouch.inStickZone(position, viewport) then
			return false
		end
		take(input, position)
		return true
	end

	-- (2026-11-03) a NEW thumb on the sinking zone (a finger sliding in from elsewhere is not one: Roblox's own rule)
	zone.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		if stick ~= nil or not gui.Enabled then
			return
		end
		take(input, Vector2.new(input.Position.X, input.Position.Y))
	end)

	function self.Changed(_self: Touch, input: InputObject): boolean
		if input ~= stick then
			return false
		end
		local offset = Vector2.new(input.Position.X, input.Position.Y) - centre
		self.Move = WalkTouch.push(offset, T.StickRadius)
		local shown = if offset.Magnitude > T.StickRadius then offset.Unit * T.StickRadius else offset
		knob.Position = UDim2.new(0.5, shown.X, 0.5, shown.Y)
		return true
	end

	function self.Ended(_self: Touch, input: InputObject): boolean
		if input ~= stick then
			return false
		end
		release()
		return true
	end

	function self.SetVisible(_self: Touch, visible: boolean)
		if gui.Enabled == visible then
			return
		end
		gui.Enabled = visible
		if not visible then
			release()
			jumpTouch = nil
			self.Jump = false
		end
	end

	function self.SetCameraSink(_self: Touch, on: boolean)
		sinkOn = on == true
		refreshZone()
	end

	function self.Destroy(_self: Touch)
		release()
		lastInputConnection:Disconnect()
		gui:Destroy()
	end

	return self
end

return WalkTouch
