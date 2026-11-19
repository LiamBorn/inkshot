--!strict
--[[
	HudKeycaps (2026-10-11, the Gameplay HUD redesign: reference/hud_redesign/PLAN.md §2 "caps sink while held") — the
	gameplay HUD's key caps go down while their key is held. A held cap moves Depth design px down (in whole screen px,
	never past its own UIShadow) and its UIShadow's Offset comes up by the same amount, so the cap sinks into its own
	shadow: down in Down s, back up on a small spring over Back s once the key is released (a quick tap still shows the
	whole press). It is feedback, so it plays at full speed (not at the InkSplat kit's 1/4); frame-stepped, no
	TweenService. Only the cap's Position and its shadow's Offset move: GameplayScreen's bumps (SetInspecting / SetLobby:
	the cap's HudPop UIScale), AbilityBar's key text and HudMotion's poses (UIScales up the tree) keep working on top.

	  Cap (under the GameplayHUDScreen's Screen)          Action       Keys
	  Controls.LobbyKey.Keycap                            Lobby        L (MatchHud reads it itself; keyboard only)
	  Controls.SettingsKey.Keycap                         Settings     K / gamepad Start (LobbyController.InputRouting)
	  Controls.InspectKey.Keycap                          Inspect      InputConfig: V / d-pad down
	  KeyBar.GrenadeShortcut.GrenadeKey.Keycap            SubWeapon    InputConfig: G / B
	  KeyBar.LeaderboardShortcut.LeaderboardKey.Keycap    Scoreboard   Tab (MatchHud reads it; InputConfig once bound)
	  Minimap.Keycap                                      Map          InputConfig: M / View
	  Abilities.Ability1Btn.KeyHint.Keycap                Special      InputConfig (X / Y since 2026-10-16; 4, Q on the rollback)
	  KeyBar.SettingsBtn / GrenadeBtn / LobbyBtn.Keycap    Settings / SubWeapon / Lobby   (2026-10-19, the Trythis key hints)
	An action InputConfig binds presses with its Keys and pad Buttons; the others use the fallbacks above. A cap the
	screen doesn't have is skipped. Touch: no presses (no caps there). Reduced motion: nothing moves. Keys typed into a
	TextBox (Roblox chat, the admin bar) press nothing. Each cap's rest Position and its shadow's rest Offset are read
	when it binds and again on a device change (Rebind: caps may be rebuilt there); a shadow with a BaseOffset attribute
	rests where UiScale puts it (BaseOffset x the screen's factor, whole px), so a resize mid-press never fights UiScale.
	A cap at rest that someone else moved is followed (its new Position becomes its rest).
	(2026-10-15, key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md) A cap's keyboard keys are the keys in
	force (Shared/Input/KeyBinds: an action's rebound keys, Scoreboard = its "Leaderboard" row, Lobby = "Lobby"), mouse
	buttons included; pad buttons stay. On KeyBinds.Changed the caps go to rest and their keys are read again
	(:RebindKeys; only with the UserInputService listener).

	  HudKeycaps.new(root, options?) -> HudKeycaps    root = the GameplayHUDScreen clone's Screen
	    options: Clock (() -> number: what presses are stamped with; default os.clock: MatchHud gives its frame clock),
	    Factor (() -> number: screen px per design px; default UiScale.FactorOf(the screen)), Input (false: no
	    UserInputService listener; specs drive :Press / :Release)
	  :Press(action, now)  :Release(action, now)      (the UserInputService listener calls them)
	  :Step(now, device?)   moves the caps (MatchHud: every frame while the redesigned gameplay HUD shows)
	  :Rest()               every cap back at rest at once, presses forgotten (the HUD hid)
	  :Rebind()             finds the caps again and re-reads their rest places
	  :Inspect()  :Destroy()
	Pure (specs):
	  HudKeycaps.press(now, downAt?, upAt?) -> number   0 at rest .. 1 all the way down (a little under 0 on the spring)
	  HudKeycaps.offsets(press, factor, shadowRest?) -> (capDown, shadowY?)   screen px
	  HudKeycaps.keysFor(action) -> { Enum.KeyCode }     keys and pad buttons (no mouse buttons)
	  HudKeycaps.inputsFor(action) -> { EnumItem }       (2026-10-15) keys, mouse buttons and pad buttons
	  :RebindKeys()        (2026-10-15) the caps' keys read again (KeyBinds.Changed calls it)
	  HudKeycaps.Caps / Down / Back / Depth / Spring
	Owner: the HUD redesign session (2026-10-11).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (2026-10-15, key rebinding)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
-- Client/UI: HudKeycaps -> MatchHud -> UIController -> Controllers -> Client
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)
local UiScale = require(script.Parent.Parent.Parent.Parent.UI.UiScale)

local HudKeycaps = {}
HudKeycaps.__index = HudKeycaps

HudKeycaps.Down = 0.04 -- s: the cap goes all the way down
HudKeycaps.Back = 0.12 -- s: it springs back once the key is up
HudKeycaps.Depth = 2.5 -- design px it sinks (whole screen px, never past its own shadow)
HudKeycaps.Spring = 1.2 -- the spring's overshoot (a back-out ease: about 5 % past rest, then rest)

export type CapSpec = { Action: string, Path: string }

-- The caps, under the GameplayHUDScreen's Screen, and the action whose keys press each one.
HudKeycaps.Caps = table.freeze({
	table.freeze({ Action = "Lobby", Path = "Controls.LobbyKey.Keycap" }),
	table.freeze({ Action = "Settings", Path = "Controls.SettingsKey.Keycap" }),
	table.freeze({ Action = "Inspect", Path = "Controls.InspectKey.Keycap" }),
	table.freeze({ Action = "SubWeapon", Path = "KeyBar.GrenadeShortcut.GrenadeKey.Keycap" }),
	table.freeze({ Action = "Scoreboard", Path = "KeyBar.LeaderboardShortcut.LeaderboardKey.Keycap" }),
	table.freeze({ Action = "Map", Path = "Minimap.Keycap" }),
	table.freeze({ Action = "Special", Path = "Abilities.Ability1Btn.KeyHint.Keycap" }),
	-- (2026-10-14, GameplayNew) the Figma HUD's caps (skipped on a template without them, as every path here)
	table.freeze({ Action = "Emote", Path = "Controls.EmoteBtn.Keycap" }),
	table.freeze({ Action = "Settings", Path = "Controls.SettingsBtn.Keycap" }),
	table.freeze({ Action = "Slide", Path = "Controls.SlideBtn.Keycap" }),
	table.freeze({ Action = "Inspect", Path = "Controls.InspectBtn.Keycap" }),
	table.freeze({ Action = "Scoreboard", Path = "KeyBar.BoardBtn.Keycap" }),
	table.freeze({ Action = "Reload", Path = "KeyBar.ReloadBtn.Keycap" }),
	table.freeze({ Action = "Melee", Path = "KeyBar.MeleeBtn.Keycap" }),
	-- (2026-10-16, GameplayHUDNew) its two new rows (Score / Melee reuse the paths above): Emote / Drop (B) and Menu (K)
	table.freeze({ Action = "Emote", Path = "KeyBar.EmoteBtn.Keycap" }),
	table.freeze({ Action = "Settings", Path = "KeyBar.MenuBtn.Keycap" }),
	-- (2026-10-19, Trythis) its key hints (Leaderboard reuses KeyBar.BoardBtn above; M is Minimap.Keycap)
	table.freeze({ Action = "Settings", Path = "KeyBar.SettingsBtn.Keycap" }),
	table.freeze({ Action = "SubWeapon", Path = "KeyBar.GrenadeBtn.Keycap" }),
	table.freeze({ Action = "Lobby", Path = "KeyBar.LobbyBtn.Keycap" }),
}) :: { CapSpec }

-- The keys of actions InputConfig doesn't bind (their owners read them straight from UserInputService).
local FALLBACK: { [string]: { Enum.KeyCode } } = {
	Lobby = { Enum.KeyCode.L }, -- MatchHud._hookLobbyKey (keyboard only: every pad button is taken)
	Settings = { Enum.KeyCode.K, Enum.KeyCode.ButtonStart }, -- LobbyController.InputRouting.Keys.Settings
	Scoreboard = { Enum.KeyCode.Tab }, -- MatchHud's boardHeld (keyboard only until InputConfig binds "Scoreboard")
	-- (2026-10-14, GameplayNew) until InputConfig binds them (the input session's Emote / Slide / Melee)
	Emote = { Enum.KeyCode.B },
	Slide = { Enum.KeyCode.C },
	Melee = { Enum.KeyCode.F },
}

local BASE_OFFSET = Keys.UiAttributes.BaseOffset -- UiScale's attribute: the shadow's offset at 1920 x 1080

type Cap = {
	Action: string,
	Path: string,
	Frame: GuiObject?,
	Shadow: Instance?, -- the cap's UIShadow (whatever its name: "DropShadow", "UIShadow")
	Base: UDim2, -- the cap's rest Position
	ShadowBase: UDim2?, -- the shadow's Offset as read (used when it has no BaseOffset attribute)
	DownAt: number?, -- when its key went down (nil: not pressed)
	UpAt: number?, -- when it came up (nil while held)
	Shown: number, -- the press last drawn (0: at rest, nothing written since)
	Down: number, -- px the cap was last moved down (Inspect)
}

type Fields = {
	_root: Instance,
	_caps: { Cap },
	_byKey: { [EnumItem]: { string } }, -- (2026-10-15) KeyCodes and mouse buttons
	_clock: () -> number,
	_factor: () -> number,
	_device: string?,
	_active: boolean, -- stepped (shown) since the last Rest: presses count only then
	_connections: { RBXScriptConnection },
	_destroyed: boolean,
}

export type Options = {
	Clock: (() -> number)?,
	Factor: (() -> number)?,
	Input: boolean?,
}

export type HudKeycaps = typeof(setmetatable({} :: Fields, HudKeycaps))

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

-- (2026-10-15, key rebinding) cap actions MatchHud reads itself -> their Shared/Input/KeyBinds row
local REBOUND: { [string]: string } = { Scoreboard = "Leaderboard", Lobby = "Lobby" }

-- (2026-10-15, key rebinding) The keyboard keys / mouse buttons in force for `action` when rebound (KeyBinds), else nil.
local function reboundInputs(action: string): { EnumItem }?
	local keys = KeyBinds.Rebound(REBOUND[action] or action)
	if keys == nil then
		return nil
	end
	local inputs: { EnumItem } = {}
	for _, name in keys do
		local input = KeyBinds.InputOf(name)
		if input ~= nil then
			table.insert(inputs, input)
		end
	end
	return inputs
end

-- (2026-10-15, key rebinding) The keys, mouse buttons and pad buttons that press `action`'s cap: the keys in force when
-- KeyBinds rebinds it, else InputConfig's when it binds the action, else the fallbacks (pad buttons always stay).
function HudKeycaps.inputsFor(action: string): { EnumItem }
	local rebound = reboundInputs(action)
	local keys: { EnumItem } = {}
	if rebound ~= nil then
		for _, input in rebound do
			table.insert(keys, input)
		end
	end
	for _, binding in InputConfig.Actions do
		if binding.Name == action then
			if rebound == nil then
				for _, key in binding.Keys do
					table.insert(keys, key)
				end
			end
			for _, button in binding.Buttons do
				table.insert(keys, button)
			end
			return keys
		end
	end
	for _, key in FALLBACK[action] or {} do
		if rebound == nil or key.Value >= 1000 then
			table.insert(keys, key)
		end
	end
	return keys
end

-- The keys and pad buttons that press `action`'s cap: InputConfig's when it binds the action, else the fallbacks.
-- (2026-10-15, key rebinding) A rebound action's keyboard keys are the keys in force (inputsFor adds mouse buttons).
function HudKeycaps.keysFor(action: string): { Enum.KeyCode }
	local keys: { Enum.KeyCode } = {}
	for _, input in HudKeycaps.inputsFor(action) do
		if input.EnumType == Enum.KeyCode then
			table.insert(keys, input :: any)
		end
	end
	return keys
end

local function backOut(u: number, s: number): number
	local v = u - 1
	return 1 + (s + 1) * v * v * v + s * v * v
end

--[[
	How far down a cap is at `now` (0 at rest .. 1 all the way down): its key went down at `downAt` and came up at `upAt`
	(nil while held). Down over Down s (quick, soft at the bottom); held down; once the key is up — and not before the
	cap reached the bottom, so a quick tap still shows the whole press — it springs back over Back s, passing a little
	above rest (just under 0) before it settles.
]]
function HudKeycaps.press(now: number, downAt: number?, upAt: number?): number
	if downAt == nil then
		return 0
	end
	local t = now - downAt
	if t <= 0 then
		return 0
	end
	local u = math.min(t / HudKeycaps.Down, 1)
	local down = 1 - (1 - u) * (1 - u)
	if upAt == nil then
		return down
	end
	local from = math.max(upAt, downAt + HudKeycaps.Down)
	if now <= from then
		return down
	end
	local back = (now - from) / HudKeycaps.Back
	if back >= 1 then
		return 0
	end
	return 1 - backOut(back, HudKeycaps.Spring)
end

--[[
	A cap's offsets at `press` (whole screen px: a UDim's Offset is an integer): how far it moves down, and its shadow's
	Y offset (nil without a shadow). All the way down is Depth design px x `factor`, rounded, and never more than the
	shadow's own rest offset `shadowRest` (px): the cap sinks into its shadow, which stays where it was on screen.
]]
function HudKeycaps.offsets(press: number, factor: number, shadowRest: number?): (number, number?)
	local full = math.max(0, math.round(HudKeycaps.Depth * factor))
	if shadowRest ~= nil and shadowRest > 0 then
		full = math.min(full, shadowRest)
	end
	local down = math.round(press * full)
	if shadowRest == nil then
		return down, nil
	end
	return down, shadowRest - down
end

------------------------------------------------------------------------------------------------
-- Runtime
------------------------------------------------------------------------------------------------

local function find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	return current
end

local function shadowOf(frame: GuiObject): Instance?
	for _, child in frame:GetChildren() do
		if child.ClassName == "UIShadow" then
			return child
		end
	end
	return nil
end

-- Finds the cap's frame and shadow and reads their rest places.
local function bindCap(cap: Cap, root: Instance)
	local found = find(root, cap.Path)
	local frame = if found ~= nil and found:IsA("GuiObject") then found else nil
	cap.Frame = frame
	cap.Shadow = if frame ~= nil then shadowOf(frame) else nil
	if frame ~= nil then
		cap.Base = frame.Position
	end
	local shadow = cap.Shadow
	cap.ShadowBase = if shadow ~= nil then (shadow :: any).Offset else nil
	cap.Shown = 0
	cap.Down = 0
end

-- The shadow's rest Offset: where UiScale puts it (BaseOffset x factor, whole px), else as read when it bound.
local function shadowRest(cap: Cap, factor: number): UDim2?
	local shadow = cap.Shadow
	if shadow == nil then
		return nil
	end
	local base = shadow:GetAttribute(BASE_OFFSET)
	if typeof(base) == "Vector2" then
		return UDim2.fromOffset(UiScale.pixels(base.X, factor), UiScale.pixels(base.Y, factor))
	end
	return cap.ShadowBase
end

-- Draws the cap `press` of the way down (0 puts it and its shadow back at rest).
local function draw(cap: Cap, press: number, factor: number)
	local frame = cap.Frame
	if frame == nil then
		return
	end
	local rest = shadowRest(cap, factor)
	local down, shadowY = HudKeycaps.offsets(press, factor, if rest ~= nil then rest.Y.Offset else nil)
	local position = cap.Base + UDim2.fromOffset(0, down)
	if frame.Position ~= position then
		frame.Position = position
	end
	local shadow = cap.Shadow
	if shadow ~= nil and rest ~= nil and shadowY ~= nil then
		local offset = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale, shadowY)
		if (shadow :: any).Offset ~= offset then
			(shadow :: any).Offset = offset
		end
	end
	cap.Shown = press
	cap.Down = down
end

function HudKeycaps.new(root: Instance, options: Options?): HudKeycaps
	local o: Options = options or {}
	local screen: Instance = if root:IsA("LayerCollector") then root else (root:FindFirstAncestorWhichIsA("LayerCollector") or root)
	local self = setmetatable({
		_root = root,
		_caps = {},
		_byKey = {},
		_clock = o.Clock or os.clock,
		_factor = o.Factor or function(): number
			return UiScale.FactorOf(screen)
		end,
		_device = nil,
		_active = false,
		_connections = {},
		_destroyed = false,
	} :: Fields, HudKeycaps)
	for _, spec in HudKeycaps.Caps do
		local cap: Cap = {
			Action = spec.Action,
			Path = spec.Path,
			Frame = nil,
			Shadow = nil,
			Base = UDim2.new(),
			ShadowBase = nil,
			DownAt = nil,
			UpAt = nil,
			Shown = 0,
			Down = 0,
		}
		bindCap(cap, root)
		table.insert(self._caps, cap)
	end
	self:_fillKeys() -- (2026-10-15, key rebinding)
	if o.Input ~= false then
		table.insert(
			self._connections,
			UserInputService.InputBegan:Connect(function(input: InputObject)
				-- gameProcessed is not checked: InputController sinks its actions' keys (ContextActionService), which
				-- marks them processed; typing into a TextBox is what must not press anything
				local actions = self._byKey[input.KeyCode] or self._byKey[input.UserInputType] -- (2026-10-15) mouse too
				if actions == nil or UserInputService:GetFocusedTextBox() ~= nil then
					return
				end
				local now = self._clock()
				for _, action in actions do
					self:Press(action, now)
				end
			end)
		)
		table.insert(
			self._connections,
			UserInputService.InputEnded:Connect(function(input: InputObject)
				local actions = self._byKey[input.KeyCode] or self._byKey[input.UserInputType]
				if actions == nil then
					return
				end
				local now = self._clock()
				for _, action in actions do
					self:Release(action, now)
				end
			end)
		)
		-- (2026-10-15, key rebinding) the keys in force changed: read them again
		table.insert(
			self._connections,
			KeyBinds.Changed:Connect(function()
				self:RebindKeys()
			end) :: any
		)
	end
	return self
end

-- (2026-10-15, key rebinding) Which caps each key / mouse button presses (HudKeycaps.inputsFor of every cap's action).
function HudKeycaps._fillKeys(self: HudKeycaps)
	table.clear(self._byKey)
	for _, cap in self._caps do
		for _, key in HudKeycaps.inputsFor(cap.Action) do
			local list = self._byKey[key]
			if list == nil then
				list = {}
				self._byKey[key] = list
			end
			if table.find(list, cap.Action) == nil then
				table.insert(list, cap.Action)
			end
		end
	end
end

-- (2026-10-15, key rebinding) The keys in force changed: every cap goes to rest and the caps' keys are read again.
function HudKeycaps.RebindKeys(self: HudKeycaps)
	if self._destroyed then
		return
	end
	self:Rest()
	self:_fillKeys()
end

-- `action`'s key went down at `now` (only while the caps are stepped, never on touch). A cap still springing back
-- carries on down from where it is.
function HudKeycaps.Press(self: HudKeycaps, action: string, now: number)
	if self._destroyed or not self._active or self._device == "Touch" then
		return
	end
	for _, cap in self._caps do
		if cap.Action ~= action or (cap.DownAt ~= nil and cap.UpAt == nil) then
			continue
		end
		local current = math.clamp(cap.Shown, 0, 1)
		-- the down curve (1 - (1 - u)^2) reaches `current` this long after the key went down
		cap.DownAt = now - HudKeycaps.Down * (1 - math.sqrt(1 - current))
		cap.UpAt = nil
	end
end

-- `action`'s key came up at `now`.
function HudKeycaps.Release(self: HudKeycaps, action: string, now: number)
	for _, cap in self._caps do
		if cap.Action == action and cap.DownAt ~= nil and cap.UpAt == nil then
			cap.UpAt = now
		end
	end
end

-- Moves every cap to `now` on `device` (a new device re-reads the caps first; touch and reduced motion: at rest).
function HudKeycaps.Step(self: HudKeycaps, now: number, device: string?)
	if self._destroyed then
		return
	end
	if device ~= nil and device ~= self._device then
		local first = self._device == nil
		self._device = device
		if not first then
			self:Rebind()
		end
	end
	if self._device == "Touch" or UiFx.IsReducedMotion() then
		self:Rest()
		return
	end
	self._active = true
	local factor: number? = nil
	for _, cap in self._caps do
		local frame = cap.Frame
		if frame == nil then
			continue
		end
		if frame.Parent == nil then
			bindCap(cap, self._root) -- rebuilt: find it again (nil until it is back)
			frame = cap.Frame
			if frame == nil then
				continue
			end
		end
		local press = HudKeycaps.press(now, cap.DownAt, cap.UpAt)
		local downAt, upAt = cap.DownAt, cap.UpAt
		if downAt ~= nil and upAt ~= nil and now >= math.max(upAt, downAt + HudKeycaps.Down) + HudKeycaps.Back then
			cap.DownAt, cap.UpAt = nil, nil -- sprung back: done
		end
		if press == 0 and cap.Shown == 0 then
			-- at rest and untouched: follow anyone else who moved it (a re-laid cap)
			if frame.Position ~= cap.Base then
				cap.Base = frame.Position
			end
			continue
		end
		if factor == nil then
			factor = self._factor()
		end
		draw(cap, press, factor :: number)
	end
end

-- Every cap back at rest at once; presses are forgotten (a key still held presses again only when pressed afresh).
function HudKeycaps.Rest(self: HudKeycaps)
	self._active = false
	local factor: number? = nil
	for _, cap in self._caps do
		cap.DownAt, cap.UpAt = nil, nil
		if cap.Shown ~= 0 then
			if factor == nil then
				factor = self._factor()
			end
			draw(cap, 0, factor :: number)
		end
	end
end

-- Finds the caps again and re-reads their rest places (after putting them back at rest).
function HudKeycaps.Rebind(self: HudKeycaps)
	self:Rest()
	for _, cap in self._caps do
		bindCap(cap, self._root)
	end
end

function HudKeycaps.Inspect(self: HudKeycaps): { [string]: any }
	local caps: { [string]: any } = {}
	for _, cap in self._caps do
		-- (2026-10-14, GameplayNew) two templates share some actions (Settings, Inspect, Scoreboard): the cap the screen
		-- has wins
		if caps[cap.Action] ~= nil and cap.Frame == nil then
			continue
		end
		caps[cap.Action] = {
			Bound = cap.Frame ~= nil,
			Shadow = cap.Shadow ~= nil,
			Held = cap.DownAt ~= nil and cap.UpAt == nil,
			Press = math.floor(cap.Shown * 1000 + 0.5) / 1000,
			Down = math.floor(cap.Down * 100 + 0.5) / 100, -- px
		}
	end
	return { Active = self._active, Device = self._device, Caps = caps }
end

function HudKeycaps.Destroy(self: HudKeycaps)
	if self._destroyed then
		return
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Rest()
	self._destroyed = true
end

return HudKeycaps
