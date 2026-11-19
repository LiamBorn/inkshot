--!strict
--[[
	KeyBindsController — the local player's rebound keys (2026-10-15, InkShot Settings build, session settings-rebind;
	reference/settings_inkshot/PLAN.md §5.4, build/CONTRACT.md "Key rebinding", build/rebind/CHANGES.md). The Settings
	panel's CONTROLS tab calls it; the rules (rows, defaults, the D8 clash rule, reserved keys) are Shared/Input/KeyBinds,
	and every reader (InputController, Glyphs, MatchHud, HudKeycaps, KeyHints) follows KeyBinds.Changed.

	Public API
		Actions                                   KeyBinds.Actions: the 18 rows { Id, Label, Group, Default, Hint, Source }
		Changed: Signal<(actionId: string)>       once per action whose keys changed (an edit, a reset, a server sync, the
		                                          Enabled switch)
		:IsEnabled(): boolean  :IsReadOnly()      KeyBinds' Enabled attribute (false: the shipped keys, nothing editable)
		:Get(actionId): { string }                its keys in force (main, spare?): Enum.KeyCode / Enum.UserInputType names
		:GetAll(): { [actionId]: { string } }
		:Default(actionId): { string }
		:DisplayName(keyName): string             "LMB", "SHIFT", "RSHIFT", "SPACE", "LCTRL", "TAB", "ALT", "1", "R" ...
		:IsReserved(keyName): boolean  :ReservedReason(keyName): string?
		:Set(actionId, slot: 1 | 2, keyName) -> Result       the D8 rule (KeyBinds.Set): the key moves from whoever had
		                                          it; Result = { Changed, Moved = { Action, Slot }?, Restored = { Action,
		                                          Key }?, NoKey = actionId?, Error = "ReadOnly" | "UnknownAction" |
		                                          "BadSlot" | "BadKey" | "Reserved" | "MainRequired"? }
		:Clear(actionId, slot?) -> Result         empties the spare (slot 2, the default); slot 1 empties the whole row
		                                          (2026-11-18, NewInkShot Settings D24: the trash; no key, "—")
		:Reset(actionId) -> Result  :ResetAll() -> Result
		:Capture(onKey: (keyName: string?) -> ()) -> cancel: () -> ()
		                                          listens for the next keyboard key or mouse button 1-3 for
		                                          KeyBinds.CaptureSeconds (5 s), sinking keys through ContextActionService
		                                          at 3200 (above Menus' and the Equip frame's 3100, so Q / E / Backspace /
		                                          Enter / the arrows reach the capture, not the panel). onKey gets the key's
		                                          name (reserved keys included: the panel shows RESERVED; Backspace is the
		                                          panel's "clear the spare"), or nil for Escape, the Roblox menu opening or
		                                          the time running out. cancel() stops it silently (onKey is not called).
		                                          A new Capture cancels the old one. Gamepad buttons are ignored. Read-only:
		                                          onKey(nil) at once.
		:IsCapturing(): boolean                   a capture runs, or the mouse button it took is still down (the panel
		                                          ignores its own buttons' clicks meanwhile; audit 2026-11-13: the
		                                          window losing focus ends the hold too)
		:Flush(): boolean                         (audit 2026-11-12) sends a pending debounced save now
		:Inspect()                                state for tools and specs

	Saving: every change marks the binds unsent; KeyBinds.Overrides() (only the rows that differ from the defaults) goes
	to the server as RequestSaveKeyBinds { Version, Binds } SAVE_DEBOUNCE s after the last change, once the profile has
	arrived (like SettingsController). Every PlayerDataSync applies the profile's KeyBinds, except while local edits are
	unsent (they win and are sent). (audit 2026-11-12, client_gameplay#37) For SENT_GRACE s after a save, a sync whose
	binds differ from the ones sent is ignored (the server sent it before it handled the save).
	Studio only: KeyBindsController.DevBridge (BindableFunction): "State", "Set" { Id, Slot, Key }, "Clear" { Id, Slot? },
	"Reset" Id, "ResetAll", "Save", "Capture" (the result lands in the bridge's attribute CaptureResult: the key name,
	"<nil>" for none).
	Owner: InkShot Settings build, session settings-rebind (2026-10-15).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

type Result = KeyBinds.Result

-- RequestSaveKeyBinds is rate limited to 1/s (burst 3), like RequestSaveSettings.
local SAVE_DEBOUNCE = 1
local CAPTURE_ACTION = "Inkwave.KeyCapture"
-- above Menus and the Equip frame (3100), the lobby's keys (3050) and InputController's gameplay bindings (3000)
local CAPTURE_PRIORITY = 3200

local MOUSE_TYPES: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
}

local KeyBindsController = {
	Name = "KeyBindsController",
	Dependencies = {} :: { string },
	Changed = Signal.new() :: CoreTypes.Signal<string>,
	Actions = KeyBinds.Actions,
}

local maid = Maid.new()
local connected = false
local hasProfile = false
local unsent = false
local saveThread: thread? = nil
-- (audit 2026-11-12, client_gameplay#37) the binds last sent and when: they outrank a differing sync for SENT_GRACE s
local SENT_GRACE = 3
local sentBinds: { Binds: any, At: number }? = nil

type Capture = { Finish: (name: string?, report: boolean) -> () }
local capture: Capture? = nil
local heldMouse: Enum.UserInputType? = nil -- the mouse button a capture took, until it is released

local function flushSave()
	saveThread = nil
	if not connected or not hasProfile or not unsent then
		return
	end
	unsent = false
	local binds = KeyBinds.Overrides()
	sentBinds = { Binds = binds, At = os.clock() }
	Net.Client.Fire("RequestSaveKeyBinds", { Version = KeyBinds.Version, Binds = binds })
end

-- (audit 2026-11-12) two override tables ({ [actionId] = { keyName, ... } }) hold the same keys
local function sameBinds(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for id, keys in a do
		local other = b[id]
		if type(keys) ~= "table" or type(other) ~= "table" or #keys ~= #other then
			return false
		end
		for i, key in keys do
			if other[i] ~= key then
				return false
			end
		end
	end
	for id in b do
		if a[id] == nil then
			return false
		end
	end
	return true
end

local function scheduleSave()
	if saveThread ~= nil or not connected or not hasProfile then
		return
	end
	saveThread = task.delay(SAVE_DEBOUNCE, flushSave)
end

local function readOnlyResult(): Result
	return { Changed = {}, Moved = nil, Restored = nil, NoKey = nil, Error = "ReadOnly" }
end

-- Puts `overrides` in force (KeyBinds fires Changed) and queues the save.
local function apply(overrides: KeyBinds.Binds, result: Result): Result
	if result.Error ~= nil then
		return result
	end
	KeyBinds.SetOverrides(overrides)
	unsent = true
	scheduleSave()
	return result
end

local function onPlayerDataSync(view: any)
	if type(view) ~= "table" then
		return
	end
	hasProfile = true
	if unsent then
		scheduleSave() -- local edits win and are sent
		return
	end
	local stored = view.KeyBinds
	if type(stored) == "table" then
		local mine = sentBinds
		if mine ~= nil then
			if not sameBinds(KeyBinds.sanitize(stored), mine.Binds) and os.clock() - mine.At < SENT_GRACE then
				return -- (audit 2026-11-12) a sync from before our save: our binds stay
			end
			sentBinds = nil
		end
		KeyBinds.SetOverrides(stored)
	end
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild("DevBridge")
	if existing ~= nil then
		existing:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DevBridge"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: any, argument: any): any
		local arg: any = if type(argument) == "table" then argument else {}
		if command == "State" then
			return KeyBindsController:Inspect()
		elseif command == "Set" then
			return KeyBindsController:Set(arg.Id, tonumber(arg.Slot) or 1, arg.Key)
		elseif command == "Clear" then
			return KeyBindsController:Clear(arg.Id, tonumber(arg.Slot))
		elseif command == "Reset" then
			return KeyBindsController:Reset(if type(argument) == "string" then argument else arg.Id)
		elseif command == "ResetAll" then
			return KeyBindsController:ResetAll()
		elseif command == "Save" then
			if saveThread ~= nil then
				task.cancel(saveThread)
			end
			flushSave()
			return KeyBindsController:Inspect()
		elseif command == "Capture" then
			bindable:SetAttribute("CaptureResult", nil)
			KeyBindsController:Capture(function(name: string?)
				bindable:SetAttribute("CaptureResult", name or "<nil>")
			end)
			return true
		end
		error("KeyBindsController DevBridge: unknown command " .. tostring(command), 0)
	end
	bindable.Parent = script
	maid:Add(bindable)
end

function KeyBindsController:Init()
	maid:Add(KeyBinds.Changed:Connect(function(ids: { string })
		for _, id in ids do
			KeyBindsController.Changed:Fire(id)
		end
	end))
	KeyBinds.SetOverrides(KeyBinds.Overrides()) -- watches the Enabled attribute from now on
	maid:Add(Net.Client.On("PlayerDataSync", onPlayerDataSync))
	maid:Add(function()
		local pending = saveThread
		saveThread = nil
		if pending ~= nil then
			task.cancel(pending)
		end
		local running = capture
		if running ~= nil then
			running.Finish(nil, false)
		end
	end)
	connected = true
	installDevBridge()
end

function KeyBindsController:Start() end

function KeyBindsController:IsEnabled(): boolean
	return KeyBinds.IsEnabled()
end

function KeyBindsController:IsReadOnly(): boolean
	return not KeyBinds.IsEnabled()
end

function KeyBindsController:Get(actionId: string): { string }
	if KeyBinds.ById[actionId] == nil then
		error(string.format("KeyBindsController:Get: unknown action %s", tostring(actionId)), 2)
	end
	return KeyBinds.Get(actionId)
end

function KeyBindsController:GetAll(): KeyBinds.Binds
	return KeyBinds.All()
end

function KeyBindsController:Default(actionId: string): { string }
	local row = KeyBinds.ById[actionId]
	if row == nil then
		error(string.format("KeyBindsController:Default: unknown action %s", tostring(actionId)), 2)
	end
	return table.clone(row.Default)
end

function KeyBindsController:DisplayName(keyName: string): string
	return KeyBinds.DisplayName(keyName)
end

function KeyBindsController:IsReserved(keyName: string): boolean
	return KeyBinds.IsReserved(keyName)
end

function KeyBindsController:ReservedReason(keyName: string): string?
	return KeyBinds.ReservedReason(keyName)
end

function KeyBindsController:Set(actionId: string, slot: number, keyName: string): Result
	if not KeyBinds.IsEnabled() then
		return readOnlyResult()
	end
	local overrides, result = KeyBinds.Set(KeyBinds.Overrides(), actionId, slot, keyName)
	return apply(overrides, result)
end

function KeyBindsController:Clear(actionId: string, slot: number?): Result
	if not KeyBinds.IsEnabled() then
		return readOnlyResult()
	end
	local overrides, result = KeyBinds.Clear(KeyBinds.Overrides(), actionId, slot)
	return apply(overrides, result)
end

function KeyBindsController:Reset(actionId: string): Result
	if not KeyBinds.IsEnabled() then
		return readOnlyResult()
	end
	local overrides, result = KeyBinds.Reset(KeyBinds.Overrides(), actionId)
	return apply(overrides, result)
end

function KeyBindsController:ResetAll(): Result
	if not KeyBinds.IsEnabled() then
		return readOnlyResult()
	end
	local before = KeyBinds.All()
	local result: Result = { Changed = {}, Moved = nil, Restored = nil, NoKey = nil, Error = nil }
	local after = KeyBinds.Resolve({})
	for _, row in KeyBinds.Actions do
		local a, b = before[row.Id], after[row.Id]
		if #a ~= #b or a[1] ~= b[1] or a[2] ~= b[2] then
			table.insert(result.Changed, row.Id)
		end
	end
	return apply({}, result)
end

function KeyBindsController:Capture(onKey: (keyName: string?) -> ()): () -> ()
	if type(onKey) ~= "function" then
		error("KeyBindsController:Capture: onKey must be a function", 2)
	end
	local previous = capture
	if previous ~= nil then
		previous.Finish(nil, false)
	end
	local done = false
	local connections: { RBXScriptConnection } = {}
	local timer: thread? = nil
	local state: Capture = { Finish = function() end }
	local function finish(name: string?, report: boolean)
		if done then
			return
		end
		done = true
		if capture == state then
			capture = nil
		end
		ContextActionService:UnbindAction(CAPTURE_ACTION)
		for _, connection in connections do
			connection:Disconnect()
		end
		local pending = timer
		if pending ~= nil and coroutine.running() ~= pending then
			task.cancel(pending)
		end
		if report then
			task.spawn(onKey, name)
		end
	end
	state.Finish = finish
	capture = state
	if not KeyBinds.IsEnabled() then
		task.defer(finish, nil, true) -- read-only: nothing to capture
		return function()
			finish(nil, false)
		end
	end
	local function take(input: InputObject)
		if done then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			finish(nil, true)
			return
		end
		local name = KeyBinds.NameOf(input)
		if name == nil then
			return -- a pad button, the wheel...: keep listening
		end
		if MOUSE_TYPES[input.UserInputType] then
			-- its click must not press the panel's buttons: busy until it is released
			local button = input.UserInputType
			heldMouse = button
			local release: RBXScriptConnection? = nil
			-- (audit 2026-11-13, client_gameplay#52) the window losing focus can swallow the release: the hold ends then too
			local blurred: RBXScriptConnection? = nil
			release = UserInputService.InputEnded:Connect(function(ended: InputObject)
				if ended.UserInputType == button then
					task.defer(function()
						if heldMouse == button then
							heldMouse = nil
						end
					end)
					if release ~= nil then
						release:Disconnect()
					end
					if blurred ~= nil then
						blurred:Disconnect()
					end
				end
			end)
			blurred = UserInputService.WindowFocusReleased:Connect(function()
				if heldMouse == button then
					heldMouse = nil
				end
				if release ~= nil then
					release:Disconnect()
				end
				if blurred ~= nil then
					blurred:Disconnect()
				end
			end)
		end
		finish(name, true)
	end
	ContextActionService:BindActionAtPriority(
		CAPTURE_ACTION,
		function(_name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if inputState == Enum.UserInputState.Begin then
				take(input)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		CAPTURE_PRIORITY,
		Enum.UserInputType.Keyboard,
		Enum.UserInputType.MouseButton1,
		Enum.UserInputType.MouseButton2,
		Enum.UserInputType.MouseButton3
	)
	-- a mouse button over the panel is processed by the GUI before ContextActionService: UserInputService still sees it
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			take(input)
		end)
	)
	table.insert(
		connections,
		GuiService.MenuOpened:Connect(function()
			finish(nil, true)
		end)
	)
	timer = task.delay(KeyBinds.CaptureSeconds, function()
		finish(nil, true)
	end)
	return function()
		finish(nil, false)
	end
end

function KeyBindsController:IsCapturing(): boolean
	return capture ~= nil or heldMouse ~= nil
end

function KeyBindsController:Inspect(): { [string]: any }
	return {
		Enabled = KeyBinds.IsEnabled(),
		HasProfile = hasProfile,
		Unsent = unsent,
		Capturing = KeyBindsController:IsCapturing(),
		Overrides = KeyBinds.Overrides(),
		Keys = KeyBinds.All(),
	}
end

-- (audit 2026-11-12, client_ui_hud#24 / client_gameplay#52) Sends a pending debounced save now (the Settings panel's
-- SAVE, before a leave). true = a RequestSaveKeyBinds went out.
function KeyBindsController:Flush(): boolean
	local pending = saveThread
	if pending ~= nil then
		saveThread = nil
		task.cancel(pending)
	end
	if not connected or not hasProfile or not unsent then
		return false
	end
	flushSave()
	return true
end

return KeyBindsController
