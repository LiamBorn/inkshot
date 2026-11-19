--!strict
--[[
	Showroom.Range.Input — the Test Range's controls (FinalWeapons PLAN §5f + §6, wf-range 2026-11-04). While bound, the
	range's keys go through ContextActionService at Priority (the showroom room's 3090: above the lobby's routing, below the
	settings panel's Back) and are SUNK, so the lobby never sees them (F / Q / E / 1 / 2 / 3 do nothing there meanwhile).
	  Keyboard + mouse   LMB Fire · RMB Zoom (hold) · R Reload · G Grenade · X Ability · T Reset · B / Backspace / Esc Exit
	                     WASD / arrows move, Space jumps, 1 / 2 / 3 switch guns, hold Alt = a free cursor (EXIT / BUY by click)
	  Gamepad            RT Fire · LT Zoom · X Reload · LB Grenade · RB Ability · Y Reset · B Exit · A Jump · D-pad up BUY
	                     (the match's own binds, PLAN §6), left stick moves, right stick looks
	  Touch              the Range frame's buttons (FIRE, ZOOM, JUMP, G, X, R, T, EXIT, BUY) call SetVirtual; a finger
	                     down on the left 40 % of the screen is the move stick, any other drag looks
	Look speeds are the match's: InputConfig Mouse / Touch DegreesPerPixel x the MouseSensitivity / TouchSensitivity
	setting, the pad's YawRate / PitchRate x GamepadSensitivity (dead zone 0.11), InvertY.

	  Input.new(handlers) -> Binding     handlers = { Action: (name, began) -> (), Settings: ((name) -> any)? }
	  binding:Bind()   binding:Unbind()   binding:IsBound()   binding:Read(dt) -> Frame
	  binding:SetVirtual(name, down)   binding:GetDevice()   binding:GetStick() -> (origin?, offset?)   binding:IsCursorFree()
	  Input.actionOf(keyCode) -> string?   Input.keysFor(device) -> { { Key, Label } }   (pure)
	Actions: Fire, Zoom, Reload, Grenade, Ability, Reset, Exit, Jump, Slot1, Slot2, Slot3, Buy, Cursor.
	Owner: wf-range (FinalWeapons build).
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)

export type Frame = { Move: Vector2, Look: Vector2, Jump: boolean }
export type Binding = {
	Bind: (self: Binding) -> (),
	Unbind: (self: Binding) -> (),
	IsBound: (self: Binding) -> boolean,
	Read: (self: Binding, dt: number) -> Frame,
	SetVirtual: (self: Binding, name: string, down: boolean) -> (),
	GetDevice: (self: Binding) -> string,
	GetStick: (self: Binding) -> (Vector2?, Vector2?),
	IsCursorFree: (self: Binding) -> boolean,
}

local Input = {}

Input.ActionName = "Inkwave.TestRange"
Input.Priority = 3090
Input.StickZone = 0.4 -- touch: the left share of the screen that starts the move stick
Input.StickRadius = 70 -- px for a full push
Input.PadDeadZone = 0.11
Input.MoveDeadZone = 0.15

Input.Keys = table.freeze({
	Fire = { Enum.KeyCode.ButtonR2 },
	Zoom = { Enum.KeyCode.ButtonL2 },
	Reload = { Enum.KeyCode.R, Enum.KeyCode.ButtonX },
	Grenade = { Enum.KeyCode.G, Enum.KeyCode.ButtonL1 },
	Ability = { Enum.KeyCode.X, Enum.KeyCode.ButtonR1 },
	Reset = { Enum.KeyCode.T, Enum.KeyCode.ButtonY },
	Exit = { Enum.KeyCode.B, Enum.KeyCode.Backspace, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB },
	Jump = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA },
	Slot1 = { Enum.KeyCode.One },
	Slot2 = { Enum.KeyCode.Two },
	Slot3 = { Enum.KeyCode.Three },
	Buy = { Enum.KeyCode.DPadUp },
	Favorite = { Enum.KeyCode.F, Enum.KeyCode.DPadLeft }, -- (2026-11-08, FiringRangeUI)
	Edit = { Enum.KeyCode.E, Enum.KeyCode.DPadRight },
	Cursor = { Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt },
	-- sunk and ignored: movement (read with IsKeyDown) and the lobby's own hotkeys (F = SPAWN must never deploy from the
	-- range, as the room sinks it); P stays free (the CAMERA VIEW toggle works in the range)
	Block = {
		Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
		Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
		Enum.KeyCode.Q, Enum.KeyCode.V, Enum.KeyCode.C,
		Enum.KeyCode.L, Enum.KeyCode.M, Enum.KeyCode.K, Enum.KeyCode.Tab,
	},
} :: { [string]: { Enum.KeyCode } })

local BY_KEY: { [Enum.KeyCode]: string } = {}
local ALL_KEYS: { Enum.KeyCode } = {}
for action, list in Input.Keys do
	for _, key in list do
		BY_KEY[key] = action
		table.insert(ALL_KEYS, key)
	end
end

function Input.actionOf(keyCode: Enum.KeyCode): string?
	return BY_KEY[keyCode]
end

-- The key bar for a device (PLAN §5f: LMB Fire · RMB Zoom · R Reload · G Grenade · X Ability · T Reset · B Exit).
function Input.keysFor(device: string): { { Key: string, Label: string } }
	if device == "Touch" then
		return {}
	elseif device == "Gamepad" then
		return {
			{ Key = "RT", Label = "Fire" },
			{ Key = "LT", Label = "Zoom" },
			{ Key = "X", Label = "Reload" },
			{ Key = "LB", Label = "Grenade" },
			{ Key = "RB", Label = "Ability" },
			{ Key = "Y", Label = "Reset" },
			{ Key = "B", Label = "Back" },
			{ Key = "D-Left", Label = "Favorite" },
			{ Key = "D-Right", Label = "Edit" },
		}
	end
	return {
		{ Key = "LMB", Label = "Fire" },
		{ Key = "RMB", Label = "Zoom" },
		{ Key = "R", Label = "Reload" },
		{ Key = "G", Label = "Grenade" },
		{ Key = "X", Label = "Ability" },
		{ Key = "T", Label = "Reset" },
		{ Key = "B", Label = "Back" },
		{ Key = "F", Label = "Favorite" },
		{ Key = "E", Label = "Edit" },
		{ Key = "Alt", Label = "Cursor" },
	}
end

-- the pad's look curve (InputConfig.Gamepad: dead zone, knee, exponent)
local function padCurve(value: number): number
	local pad = (InputConfig :: any).Gamepad or {}
	local dead = pad.LookDeadZone or Input.PadDeadZone
	local outer = pad.LookOuterDeadZone or 0.96
	local m = math.abs(value)
	if m <= dead then
		return 0
	end
	local t = math.clamp((m - dead) / (outer - dead), 0, 1)
	local knee = pad.LookCurveKnee or 0.75
	local kneeOut = pad.LookCurveKneeOutput or 0.62
	local exponent = pad.LookCurveExponent or 1.6
	local out = if t <= knee then kneeOut * (t / knee) ^ exponent else kneeOut + (1 - kneeOut) * (t - knee) / (1 - knee)
	return if value < 0 then -out else out
end

function Input.new(handlers: { Action: (name: string, began: boolean) -> (), Settings: ((name: string) -> any)? }): Binding
	local bound = false
	local connections: { RBXScriptConnection } = {}
	local virtual: { [string]: boolean } = {}
	local device = "KeyboardMouse"
	local cursorFree = false
	local stickTouch: InputObject? = nil
	local stickOrigin: Vector2? = nil
	local stickOffset = Vector2.zero
	local lookTouches: { [InputObject]: Vector2 } = {}
	local touchLook = Vector2.zero
	local jumpQueued = false

	local self = {} :: Binding

	local function setting(name: string, fallback: number): number
		local reader = handlers.Settings
		if reader == nil then
			return fallback
		end
		local ok, value = pcall(reader, name)
		return if ok and type(value) == "number" and value == value then value else fallback
	end

	local function invert(): number
		local reader = handlers.Settings
		if reader == nil then
			return 1
		end
		local ok, value = pcall(reader, "InvertY")
		return if ok and value == true then -1 else 1
	end

	local function fire(name: string, began: boolean)
		if name == "Jump" and began then
			jumpQueued = true
		end
		if name == "Cursor" then
			cursorFree = began
		end
		local ok, problem = pcall(handlers.Action, name, began)
		if not ok then
			warn("[TestRange] input handler failed: " .. tostring(problem))
		end
	end

	local function onAction(_name: string, state: Enum.UserInputState, inputObject: InputObject): Enum.ContextActionResult
		local action = BY_KEY[inputObject.KeyCode]
		if action == nil then
			return Enum.ContextActionResult.Pass
		end
		if action == "Block" then
			return Enum.ContextActionResult.Sink
		end
		if state == Enum.UserInputState.Begin then
			fire(action, true)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			fire(action, false)
		end
		return Enum.ContextActionResult.Sink
	end

	local function noteDevice(inputObject: InputObject)
		local kind = inputObject.UserInputType
		if kind == Enum.UserInputType.Touch then
			device = "Touch"
		elseif kind.Name:sub(1, 7) == "Gamepad" then
			device = "Gamepad"
		elseif kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseMovement then
			device = "KeyboardMouse"
		end
	end

	function self.Bind(_self: Binding)
		if bound then
			return
		end
		bound = true
		device = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			then "Touch"
			elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "Gamepad"
			else "KeyboardMouse"
		ContextActionService:BindActionAtPriority(Input.ActionName, onAction, false, Input.Priority, table.unpack(ALL_KEYS))
		table.insert(connections, UserInputService.InputBegan:Connect(function(inputObject: InputObject, processed: boolean)
			noteDevice(inputObject)
			local kind = inputObject.UserInputType
			if kind == Enum.UserInputType.MouseButton1 and not processed and not cursorFree then
				fire("Fire", true)
			elseif kind == Enum.UserInputType.MouseButton2 and not processed then
				fire("Zoom", true)
			elseif kind == Enum.UserInputType.Touch and not processed then
				local at = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
				local camera = Workspace.CurrentCamera
				local width = if camera ~= nil then camera.ViewportSize.X else 1920
				if stickTouch == nil and at.X < width * Input.StickZone then
					stickTouch = inputObject
					stickOrigin = at
					stickOffset = Vector2.zero
				else
					lookTouches[inputObject] = at
				end
			end
		end))
		table.insert(connections, UserInputService.InputChanged:Connect(function(inputObject: InputObject, _processed: boolean)
			if inputObject.UserInputType == Enum.UserInputType.Touch then
				local at = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
				if inputObject == stickTouch and stickOrigin ~= nil then
					local offset = at - (stickOrigin :: Vector2)
					if offset.Magnitude > Input.StickRadius then
						offset = offset.Unit * Input.StickRadius
					end
					stickOffset = offset
				elseif lookTouches[inputObject] ~= nil then
					touchLook += at - lookTouches[inputObject]
					lookTouches[inputObject] = at
				end
			elseif inputObject.UserInputType.Name:sub(1, 7) == "Gamepad" then
				local magnitude = Vector2.new(inputObject.Position.X, inputObject.Position.Y).Magnitude
				if magnitude > 0.3 then
					device = "Gamepad"
				end
			elseif inputObject.UserInputType == Enum.UserInputType.MouseMovement then
				if inputObject.Delta.Magnitude > 2 then
					device = "KeyboardMouse"
				end
			end
		end))
		table.insert(connections, UserInputService.InputEnded:Connect(function(inputObject: InputObject, _processed: boolean)
			local kind = inputObject.UserInputType
			if kind == Enum.UserInputType.MouseButton1 then
				fire("Fire", false)
			elseif kind == Enum.UserInputType.MouseButton2 then
				fire("Zoom", false)
			elseif kind == Enum.UserInputType.Touch then
				if inputObject == stickTouch then
					stickTouch = nil
					stickOrigin = nil
					stickOffset = Vector2.zero
				end
				lookTouches[inputObject] = nil
			end
		end))
		table.insert(connections, UserInputService.WindowFocusReleased:Connect(function()
			for name in Input.Keys do
				if name ~= "Exit" and name ~= "Buy" then
					fire(name, false)
				end
			end
			fire("Fire", false)
			fire("Zoom", false)
		end))
	end

	function self.Unbind(_self: Binding)
		if not bound then
			return
		end
		bound = false
		ContextActionService:UnbindAction(Input.ActionName)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		table.clear(virtual)
		table.clear(lookTouches)
		stickTouch, stickOrigin, stickOffset = nil, nil, Vector2.zero
		cursorFree = false
		touchLook = Vector2.zero
	end

	function self.IsBound(_self: Binding): boolean
		return bound
	end

	function self.SetVirtual(_self: Binding, name: string, down: boolean)
		if virtual[name] == down then
			return
		end
		virtual[name] = down
		fire(name, down)
	end

	function self.GetDevice(_self: Binding): string
		return device
	end

	function self.GetStick(_self: Binding): (Vector2?, Vector2?)
		return stickOrigin, if stickOrigin ~= nil then stickOffset else nil
	end

	function self.IsCursorFree(_self: Binding): boolean
		return cursorFree
	end

	function self.Read(_self: Binding, dt: number): Frame
		local move = Vector2.zero
		local look = Vector2.zero
		if bound then
			-- keyboard
			local x, y = 0, 0
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
				y += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
				y -= 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
				x += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
				x -= 1
			end
			move = Vector2.new(x, y)
			-- mouse look (the centre-locked mouse)
			if not cursorFree and device == "KeyboardMouse" and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
				local delta = UserInputService:GetMouseDelta()
				local scale = math.rad((InputConfig :: any).Mouse.DegreesPerPixel) * setting("MouseSensitivity", 1)
				look += Vector2.new(-delta.X * scale, -delta.Y * scale * invert())
			end
			-- the pad
			if UserInputService.GamepadEnabled then
				local ok = pcall(function()
					for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
						if state.KeyCode == Enum.KeyCode.Thumbstick1 then
							local v = Vector2.new(state.Position.X, state.Position.Y)
							if v.Magnitude > Input.MoveDeadZone then
								move += v
							end
						elseif state.KeyCode == Enum.KeyCode.Thumbstick2 then
							local pad = (InputConfig :: any).Gamepad or {}
							local sensitivity = setting("GamepadSensitivity", 1)
							local yawRate = math.rad(pad.YawRate or 206.26) * sensitivity
							local pitchRate = math.rad(pad.PitchRate or 137.5) * sensitivity
							look += Vector2.new(-padCurve(state.Position.X) * yawRate * dt, padCurve(state.Position.Y) * pitchRate * dt * invert())
						end
					end
				end)
				if not ok then
					move = move
				end
			end
			-- touch: the stick and the look drags
			if stickOrigin ~= nil then
				local v = stickOffset / Input.StickRadius
				move += Vector2.new(v.X, -v.Y)
			end
			if touchLook.Magnitude > 0 then
				local scale = math.rad((InputConfig :: any).Touch.DegreesPerPixel) * setting("TouchSensitivity", 1)
				look += Vector2.new(-touchLook.X * scale, -touchLook.Y * scale * invert())
				touchLook = Vector2.zero
			end
		end
		if move.Magnitude > 1 then
			move = move.Unit
		end
		local jump = jumpQueued or (bound and UserInputService:IsKeyDown(Enum.KeyCode.Space)) or virtual.Jump == true
		jumpQueued = false
		return { Move = move, Look = look, Jump = jump }
	end

	return self
end

return table.freeze(Input)
