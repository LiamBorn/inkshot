--!strict
--[[
	Showroom.Input — the weapon showroom's own input while it is open (weapon showroom, 2026-10-08; PLAN.md §7, S9;
	stream D). Keys go through ContextActionService at Priority (above the lobby's routing at 3050 and
	InputController at 3000, below the settings panel's Back at 3100) and are SUNK, so the lobby never sees them while
	the room is open (F is the lobby's SPAWN key: inspecting must never deploy):
	  Fire     LMB (UserInputService, so clicks on GUI buttons, which the engine marks processed, never fire) / RT
	  Reload   R / X        Inspect  F / Y        View  V / D-pad up        Items  Q / E, LB / RB
	  Exit     Esc / Backspace / B  (-> Showroom.ExitRequested; Escape also opens Roblox's own menu, Backspace and B
	           are the reliable ones)
	Touch players use the HUD's FIRE / RELOAD / INSPECT buttons (stream C calls Showroom:SetFiring / Reload / Inspect).
	While a GUI object holds the gamepad selection (the gift picker over the room), every key but Exit passes to the
	GUI so the D-pad and A/X/Y work there; a held trigger is still released (routeWhileSelected, lead 2026-10-08).
	Pointers (mouse button 1 / touch on the 3D area), the wheel and pinches are reported to the handlers; a held
	pointer's movement is measured from its positions like the loadout's WeaponPreview (Input.pointerDelta). The
	gamepad sticks are polled by the showroom every frame.

	  Input.actionOf(keyCode) -> Action?      pure
	  Input.pointerDelta(position, last, engineDelta) -> Vector2   pure
	  Input.new(handlers) -> Binding           binding:Bind()  binding:Unbind()  binding:IsBound()
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Input = {}

export type Action = "Fire" | "Reload" | "Inspect" | "View" | "Prev" | "Next" | "Exit"

Input.ActionName = "Inkwave.Showroom"
Input.Priority = 3090

Input.Keys = table.freeze({
	Fire = table.freeze({ Enum.KeyCode.ButtonR2 }),
	Reload = table.freeze({ Enum.KeyCode.R, Enum.KeyCode.ButtonX }),
	Inspect = table.freeze({ Enum.KeyCode.F, Enum.KeyCode.ButtonY }),
	View = table.freeze({ Enum.KeyCode.V, Enum.KeyCode.DPadUp }),
	Prev = table.freeze({ Enum.KeyCode.Q, Enum.KeyCode.ButtonL1 }),
	Next = table.freeze({ Enum.KeyCode.E, Enum.KeyCode.ButtonR1 }),
	Exit = table.freeze({ Enum.KeyCode.Escape, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB }),
} :: { [Action]: { Enum.KeyCode } })

Input.Actions = table.freeze({ "Fire", "Reload", "Inspect", "View", "Prev", "Next", "Exit" } :: { Action })

local BY_KEY: { [Enum.KeyCode]: Action } = {}
for _, action in Input.Actions do
	for _, key in Input.Keys[action] do
		BY_KEY[key] = action
	end
end

function Input.actionOf(keyCode: Enum.KeyCode): Action?
	return BY_KEY[keyCode]
end

-- A held pointer's movement in pixels: the change of its position, as the loadout's WeaponPreview measures drags,
-- or the engine's Delta when the position didn't move (a mouse locked to the centre).
function Input.pointerDelta(position: Vector3, last: Vector3, engineDelta: Vector3): Vector2
	local moved = position - last
	if moved.X ~= 0 or moved.Y ~= 0 then
		return Vector2.new(moved.X, moved.Y)
	end
	return Vector2.new(engineDelta.X, engineDelta.Y)
end

export type Route = "Room" | "Gui" | "ReleaseAndGui"

-- What a room key does while a GUI object holds the gamepad selection (the gift picker over the room): Exit stays
-- the room's (it closes the picker first), a trigger release still reaches the room so the gun never keeps
-- firing, everything else is the GUI's (D-pad navigation, A/X/Y). Pure.
function Input.routeWhileSelected(action: Action, began: boolean): Route
	if action == "Exit" then
		return "Room"
	end
	if action == "Fire" and not began then
		return "ReleaseAndGui"
	end
	return "Gui"
end

export type Handlers = {
	Action: (action: Action, began: boolean) -> (), -- began = pressed (false = released; Fire uses both)
	PointerDown: ((input: InputObject) -> ())?, -- mouse button 1 / a touch that started on the 3D area
	PointerMove: ((input: InputObject, delta: Vector2) -> ())?, -- while that pointer is held
	PointerUp: ((input: InputObject) -> ())?,
	Hover: ((position: Vector2) -> ())?, -- the mouse moved (viewport position, no inset)
	Wheel: ((notches: number) -> ())?, -- + = forward (zoom in)
	Pinch: ((delta: number) -> ())?, -- + = fingers apart (zoom in)
}

export type Binding = {
	Bind: (self: Binding) -> (),
	Unbind: (self: Binding) -> (),
	IsBound: (self: Binding) -> boolean,
}

function Input.new(handlers: Handlers): Binding
	local bound = false
	local connections: { RBXScriptConnection } = {}
	local pointer: InputObject? = nil
	local lastPinch = 1
	local lastPosition = Vector3.zero -- the held pointer's last position

	local binding = {} :: Binding

	local function onAction(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if UserInputService:GetFocusedTextBox() ~= nil then
			return Enum.ContextActionResult.Pass
		end
		local action = Input.actionOf(input.KeyCode)
		if action == nil then
			return Enum.ContextActionResult.Pass
		end
		if GuiService.SelectedObject ~= nil then
			local route = Input.routeWhileSelected(action, state == Enum.UserInputState.Begin)
			if route == "ReleaseAndGui" then
				handlers.Action(action, false)
			end
			if route ~= "Room" then
				return Enum.ContextActionResult.Pass
			end
		end
		if state == Enum.UserInputState.Begin then
			handlers.Action(action, true)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			if action == "Fire" then
				handlers.Action(action, false)
			end
		end
		return Enum.ContextActionResult.Sink
	end

	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end

	function binding.Bind(_self: Binding)
		if bound then
			return
		end
		bound = true
		local keys: { Enum.KeyCode } = {}
		for _, action in Input.Actions do
			for _, key in Input.Keys[action] do
				table.insert(keys, key)
			end
		end
		ContextActionService:BindActionAtPriority(Input.ActionName, onAction, false, Input.Priority, table.unpack(keys))
		table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or pointer ~= nil or not isPointer(input) then
				return
			end
			pointer = input
			lastPosition = input.Position
			if handlers.PointerDown ~= nil then
				handlers.PointerDown(input)
			end
		end))
		table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				if handlers.Hover ~= nil then
					handlers.Hover(UserInputService:GetMouseLocation())
				end
				local held = pointer
				if held ~= nil and held.UserInputType == Enum.UserInputType.MouseButton1 and handlers.PointerMove ~= nil then
					local delta = Input.pointerDelta(input.Position, lastPosition, input.Delta)
					lastPosition = input.Position
					handlers.PointerMove(held, delta)
				end
			elseif input.UserInputType == Enum.UserInputType.Touch then
				if input == pointer and handlers.PointerMove ~= nil then
					local delta = Input.pointerDelta(input.Position, lastPosition, input.Delta)
					lastPosition = input.Position
					handlers.PointerMove(input, delta)
				end
			elseif input.UserInputType == Enum.UserInputType.MouseWheel then
				if not processed and handlers.Wheel ~= nil then
					handlers.Wheel(input.Position.Z)
				end
			end
		end))
		table.insert(connections, UserInputService.InputEnded:Connect(function(input: InputObject)
			local held = pointer
			if held == nil then
				return
			end
			local mouseUp = held.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			if input == held or mouseUp then
				pointer = nil
				if handlers.PointerUp ~= nil then
					handlers.PointerUp(held)
				end
			end
		end))
		table.insert(connections, UserInputService.TouchPinch:Connect(function(_positions: { any }, scale: number, _velocity: number, state: Enum.UserInputState, processed: boolean)
			if processed then
				return
			end
			if state == Enum.UserInputState.Begin then
				lastPinch = scale
				return
			end
			if handlers.Pinch ~= nil and scale == scale then
				handlers.Pinch((scale - lastPinch) * 8)
			end
			lastPinch = scale
		end))
	end

	function binding.Unbind(_self: Binding)
		if not bound then
			return
		end
		bound = false
		ContextActionService:UnbindAction(Input.ActionName)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		local held = pointer
		pointer = nil
		if held ~= nil and handlers.PointerUp ~= nil then
			handlers.PointerUp(held)
		end
	end

	function binding.IsBound(_self: Binding): boolean
		return bound
	end

	return binding
end

return table.freeze(Input)
