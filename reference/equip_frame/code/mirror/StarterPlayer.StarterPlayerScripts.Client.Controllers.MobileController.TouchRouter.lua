--!strict
--[[
	TouchRouter — the touch state machine. Pure: fingers arrive as (id, layer position) events and
	leave as calls on a Sink (InputController's virtual API in the game, a recorder in specs), so the
	same code serves real touches, scripted Studio touches and Tests/CrossPlatform/TouchRouter.spec.

	* Every finger is tracked by its own id (the InputObject in the game) and takes ONE role when it
	  goes down, kept until it lifts: a button, the MAP target, the move stick or a look drag.
	* Hit order on touch down: buttons (nearest hit circle), MAP target, then the stick if the finger
	  is left of Layout.StickSplitX and no other finger owns the stick, else a look drag.
	* Buttons hold their action while any finger holds them (per-action hold counts, so two fingers
	  on FIRE give one press and one release). Squid toggling (ToggleSquid) is InputController's job:
	  the router always reports press/release. DragLook buttons (FIRE, SQUID, BOMB) turn the camera
	  with the same finger once it moved ButtonDragSlop pixels.
	* MAP toggles (TouchConfig.Map.Toggle) or holds.
	* Modes: "Full" (everything), "MapOnly" (splatted: only the MAP target; holds, stick and drags are
	  released), "Hidden" (menus, locked phases, other devices: everything released, map closed).
	  Fingers whose role was released stay "Ignored" until they lift.
	Owner: Chat 23 (private helper of MobileController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)
local TouchLayout = require(script.Parent.TouchLayout)
local TouchMath = require(script.Parent.TouchMath)

export type Sink = {
	SetAction: (action: string, down: boolean) -> (),
	SetMove: (vector: Vector2) -> (),
	AddLook: (pixels: Vector2) -> (),
}

export type Mode = "Hidden" | "Full" | "MapOnly"
export type Role = "Stick" | "Look" | "Button" | "Map" | "Ignored"

type Finger = {
	Role: Role,
	Button: string?,
	Origin: Vector2,
	Last: Vector2,
	Dragging: boolean,
}

export type StickState = {
	Active: boolean,
	Base: Vector2,
	Knob: Vector2,
	Vector: Vector2,
}

type RouterFields = {
	_sink: Sink,
	_layout: TouchLayout.Layout?,
	_mode: Mode,
	_fingers: { [any]: Finger },
	_order: { any }, -- finger ids in touch-down order (deterministic releases)
	_holds: { [string]: number },
	_mapOpen: boolean,
	_stickId: any,
	_stickBase: Vector2,
	_stickFinger: Vector2,
	_stickVector: Vector2,
}

local STICK = TouchConfig.Stick
local MAP_ACTION = "Map"

local Router = {}
Router.__index = Router

export type TouchRouter = typeof(setmetatable({} :: RouterFields, Router))

function Router.new(sink: Sink): TouchRouter
	local fields: RouterFields = {
		_sink = sink,
		_layout = nil,
		_mode = "Hidden",
		_fingers = {},
		_order = {},
		_holds = {},
		_mapOpen = false,
		_stickId = nil,
		_stickBase = Vector2.zero,
		_stickFinger = Vector2.zero,
		_stickVector = Vector2.zero,
	}
	return setmetatable(fields, Router)
end

local function hold(self: TouchRouter, action: string)
	local count = (self._holds[action] or 0) + 1
	self._holds[action] = count
	if count == 1 then
		self._sink.SetAction(action, true)
	end
end

local function unhold(self: TouchRouter, action: string)
	local count = self._holds[action]
	if count == nil then
		return
	end
	if count <= 1 then
		self._holds[action] = nil
		self._sink.SetAction(action, false)
	else
		self._holds[action] = count - 1
	end
end

local function setStickVector(self: TouchRouter, vector: Vector2)
	if vector ~= self._stickVector then
		self._stickVector = vector
		self._sink.SetMove(vector)
	end
end

local function releaseStick(self: TouchRouter)
	self._stickId = nil
	setStickVector(self, Vector2.zero)
end

local function setMapOpen(self: TouchRouter, open: boolean)
	if self._mapOpen ~= open then
		self._mapOpen = open
		self._sink.SetAction(MAP_ACTION, open)
	end
end

-- Undoes what a finger's role is doing (button hold, stick, map hold) and marks it Ignored.
local function releaseFinger(self: TouchRouter, id: any, finger: Finger)
	local role = finger.Role
	if role == "Button" then
		local name = finger.Button
		local layout = self._layout
		if name ~= nil and layout ~= nil then
			local button = layout.Buttons[name]
			if button ~= nil then
				unhold(self, button.Action)
			end
		end
	elseif role == "Stick" then
		if self._stickId == id then
			releaseStick(self)
		end
	elseif role == "Map" then
		if not TouchConfig.Map.Toggle then
			unhold(self, MAP_ACTION)
		end
	end
	finger.Role = "Ignored"
	finger.Button = nil
end

function Router.SetLayout(self: TouchRouter, layout: TouchLayout.Layout)
	self._layout = layout
end

function Router.GetLayout(self: TouchRouter): TouchLayout.Layout?
	return self._layout
end

function Router.GetMode(self: TouchRouter): Mode
	return self._mode
end

function Router.SetMode(self: TouchRouter, mode: Mode)
	if mode ~= "Hidden" and mode ~= "Full" and mode ~= "MapOnly" then
		error(string.format("TouchRouter:SetMode: unknown mode %s", tostring(mode)), 2)
	end
	if mode == self._mode then
		return
	end
	self._mode = mode
	if mode == "Hidden" then
		self:ReleaseAll()
	elseif mode == "MapOnly" then
		for _, id in self._order do
			local finger = self._fingers[id]
			if finger ~= nil and finger.Role ~= "Map" then
				releaseFinger(self, id, finger)
			end
		end
	end
end

--[[
	A finger went down at `position` (layer pixels). Returns the role it took, or nil when the touch
	is not ours (hidden, or nothing to hit in MapOnly mode).
]]
function Router.Began(self: TouchRouter, id: any, position: Vector2): Role?
	local layout = self._layout
	if self._mode == "Hidden" or layout == nil or not TouchMath.isFiniteVector2(position) then
		return nil
	end
	local previous = self._fingers[id]
	if previous ~= nil then
		self:Ended(id, position)
	end
	local full = self._mode == "Full"
	local hit = TouchLayout.hitTest(layout, position, full)
	local finger: Finger = { Role = "Ignored", Button = nil, Origin = position, Last = position, Dragging = false }
	if hit == "Map" then
		finger.Role = "Map"
		if TouchConfig.Map.Toggle then
			setMapOpen(self, not self._mapOpen)
		else
			hold(self, MAP_ACTION)
		end
	elseif not full then
		return nil
	elseif hit ~= nil then
		finger.Role = "Button"
		finger.Button = hit
		hold(self, layout.Buttons[hit].Action)
	elseif position.X < layout.StickSplitX and self._stickId == nil then
		finger.Role = "Stick"
		self._stickId = id
		self._stickBase = position
		self._stickFinger = position
		setStickVector(self, Vector2.zero)
	else
		finger.Role = "Look"
	end
	self._fingers[id] = finger
	table.insert(self._order, id)
	return finger.Role
end

function Router.Moved(self: TouchRouter, id: any, position: Vector2)
	local finger = self._fingers[id]
	local layout = self._layout
	if finger == nil or layout == nil or not TouchMath.isFiniteVector2(position) then
		return
	end
	local role = finger.Role
	if role == "Stick" then
		local base = self._stickBase
		if STICK.FollowFinger then
			base = TouchMath.followBase(base, position, layout.StickRadius)
			self._stickBase = base
		end
		self._stickFinger = position
		setStickVector(
			self,
			TouchMath.stickVector(position - base, layout.StickRadius, STICK.DeadZone, STICK.OuterDeadZone)
		)
	elseif role == "Look" then
		local delta = position - finger.Last
		finger.Last = position
		if delta ~= Vector2.zero then
			self._sink.AddLook(delta)
		end
	elseif role == "Button" then
		local name = finger.Button
		local button = if name ~= nil then layout.Buttons[name] else nil
		if button == nil or not button.DragLook then
			return
		end
		if not finger.Dragging then
			if TouchMath.pastSlop(finger.Origin, position, TouchConfig.Look.ButtonDragSlop) then
				finger.Dragging = true
				finger.Last = position
			end
			return
		end
		local delta = position - finger.Last
		finger.Last = position
		if delta ~= Vector2.zero then
			self._sink.AddLook(delta)
		end
	end
end

function Router.Ended(self: TouchRouter, id: any, position: Vector2?)
	local finger = self._fingers[id]
	if finger == nil then
		return
	end
	if position ~= nil and finger.Role ~= "Ignored" then
		self:Moved(id, position)
	end
	releaseFinger(self, id, finger)
	self._fingers[id] = nil
	local index = table.find(self._order, id)
	if index ~= nil then
		table.remove(self._order, index)
	end
end

-- Forgets every finger (in the order they went down) and releases what they held; the map closes.
function Router.ReleaseAll(self: TouchRouter)
	for _, id in self._order do
		local finger = self._fingers[id]
		if finger ~= nil then
			releaseFinger(self, id, finger)
		end
	end
	table.clear(self._fingers)
	table.clear(self._order)
	releaseStick(self)
	for action in table.clone(self._holds) do
		self._holds[action] = 1
		unhold(self, action)
	end
	setMapOpen(self, false)
end

-- Closes a toggled map (e.g. the map UI picked a Super Jump target).
function Router.CloseMap(self: TouchRouter)
	setMapOpen(self, false)
end

function Router.IsMapOpen(self: TouchRouter): boolean
	return self._mapOpen or (self._holds[MAP_ACTION] or 0) > 0
end

-- True while at least one finger holds the button `name`.
function Router.IsPressed(self: TouchRouter, name: string): boolean
	for _, finger in self._fingers do
		if finger.Role == "Button" and finger.Button == name then
			return true
		end
	end
	return false
end

-- The stick for drawing. Fills `into` when given (no per-frame table).
function Router.GetStick(self: TouchRouter, into: StickState?): StickState
	local layout = self._layout
	local active = self._stickId ~= nil
	local knob = self._stickFinger
	if active and layout ~= nil then
		knob = TouchMath.knobPosition(self._stickBase, self._stickFinger, layout.StickRadius)
	end
	local state: StickState = into or { Active = false, Base = Vector2.zero, Knob = Vector2.zero, Vector = Vector2.zero }
	state.Active = active
	state.Base = self._stickBase
	state.Knob = knob
	state.Vector = self._stickVector
	return state
end

function Router.GetFingerCount(self: TouchRouter): number
	local count = 0
	for _ in self._fingers do
		count += 1
	end
	return count
end

-- Role counts and held actions, for the Studio inspector.
function Router.Snapshot(self: TouchRouter): { [string]: any }
	local roles: { [string]: number } = {}
	for _, finger in self._fingers do
		roles[finger.Role] = (roles[finger.Role] or 0) + 1
	end
	local holds: { [string]: number } = {}
	for action, count in self._holds do
		holds[action] = count
	end
	return {
		Mode = self._mode,
		Fingers = self:GetFingerCount(),
		Roles = roles,
		Holds = holds,
		MapOpen = self:IsMapOpen(),
		StickActive = self._stickId ~= nil,
		StickVector = self._stickVector,
	}
end

return Router
